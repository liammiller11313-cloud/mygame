--!nonstrict
--[[
	SurvivorService — survivor health and every rule that hangs off it.

	This is Left 4 Dead's health model, deliberately unsimplified:

	  * Permanent health is the only thing that lasts. Pills and adrenaline add a
	    white buffer that drains away, so a topped-up survivor is still a hurt
	    survivor on a clock.
	  * Going down is not dying. It is a debt the team pays in time, standing
	    still, while the horde keeps arriving.
	  * The third down kills you. That escalation is what turns "I'm at 20" from
	    a stat into a conversation, and it is the single most important rule here.

	Every number comes from GameConfig.Survivor. Nothing in this file invents a
	balance value, and nothing simplifies the incap ladder.

	PERFORMANCE: exactly one Heartbeat connection ticks every survivor. Decay,
	bleed, stamina, ledge timers, interaction holds, pin watchdogs and attribute
	publishing all ride in that single pass, and none of it allocates per frame.

	NETCODE: the HUD reads Attributes.Player.* and nothing else, so every field
	there is written here and kept true at all times. Discrete moments (a state
	flip, a hit landing) additionally go out as remotes.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")

local AudioConfig = require(Shared.Config.AudioConfig)
local Attributes = require(Shared.Net.Attributes)
local BigBody = require(Shared.Util.BigBody)
local CalloutConfig = require(Shared.Config.CalloutConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local MapConfig = require(Shared.Config.MapConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local AbilityConfig = require(Shared.Config.AbilityConfig)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Rivals = require(Shared.Util.Rivals)
local SettingsConfig = require(Shared.Config.SettingsConfig)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local WallyConfig = require(Shared.Config.WallyConfig)
local Types = require(Shared.Types)
local EngineCompat = require(Shared.Util.EngineCompat)
local ReachClear = require(Shared.Util.ReachClear)

local PlayerText = require(script.Parent.Parent.Economy.PlayerText)
local WorkHolds = require(script.Parent.Parent.Round.WorkHolds)
local Habits = require(script.Parent.Parent.Security.Habits)
local Refusal = require(script.Parent.Refusal)
local SlideRules = require(script.Parent.SlideRules)
local SpawnApart = require(script.Parent.SpawnApart)
local SurvivorColours = require(script.Parent.SurvivorColours)

local S = GameConfig.Survivor
local INTERACT_RANGE = GameConfig.Interaction.Range
local PICKUP_RANGE = GameConfig.Interaction.PickupRange
local PA = Attributes.Player
local STATE = Enums.SurvivorState

--[[
	A dead survivor's body is a defib target long after their Humanoid stops
	mattering, so it is tagged rather than looked up by class. Tags replicate, so
	the client's prompt code can find the same bodies without a remote.
]]
local BODY_TAG = "FL_SurvivorBody"

--[[ A rescue closet is any tagged model in the level. LevelService's tag table
     does not name one, so this is the tag the map builder must use. ]]
local CLOSET_TAG = "FL_RescueCloset"

-- Kinds of hold-to-complete interaction this service arbitrates.
local AMMO_CRATE_TAG = MapConfig.AmmoCrates.Tag

local INTERACT = table.freeze({
	Revive = "Revive",
	LedgePull = "LedgePull",
	HealAlly = "HealAlly",
	Defib = "Defib",
	-- A can of fuel into a light tower's box, by whoever carries it (Campaign/TowerPuzzles).
	-- Let go of, what was poured stays poured, and the can goes on from there.
	Pour = "Pour",
	Rescue = "Rescue",
	Resupply = "Resupply",
	-- What is in your hand, to a friend who has none. No hold: one press, and it is theirs.
	Give = "Give",
	-- Campaign's radio mast (or signal tower): only ever offered on the
	-- FL_CampaignPower target, which only Campaign tags.
	PowerOn = "PowerOn",
	-- Whatever else there is to work at, by whoever put it there (Round/WorkHolds).
	Work = "Work",
})

--[[ The holds that get somebody up, all of them REVIVE or PULL UP to whoever is holding. A
     Common's claw makes one stand still where anything else would start it again, and one
     let go of is kept for a while: see GameConfig.Survivor.ReviveHeldUp. ]]
local LIFTS = table.freeze({
	[INTERACT.Revive] = true,
	[INTERACT.LedgePull] = true,
	[INTERACT.Defib] = true,
})

-- What can be handed over: a medkit or a defibrillator, pills or a shot, and a bomb.
local GIVEN = table.freeze({
	[Enums.Slot.Health] = true,
	[Enums.Slot.Pills] = true,
	[Enums.Slot.Throwable] = true,
})

--[[ Two taps nearer together than this are one, whatever sent them. Nobody's thumb is
     that fast, and SHOVE has no cooldown of its own while somebody is held. ]]
local TAP_GAP = 0.06

--[[ Stamina hysteresis: without it, a survivor who empties the bar stutters
     between sprint and walk speed every single frame. ]]
--[[ How much of the bar has to come back before sprint is granted again.
     0.25 was most of why movement sawtoothed: a survivor recovered a quarter of a
     tank, spent it in a second and a half, and did that all round. At 0.8 the
     cycle is roughly seven seconds of sprint bought back over three — see the
     simulated figures on GameConfig.Survivor's speeds. ]]
local SPRINT_RECOVER_FRACTION = 0.8

--[[ A survivor is judged to be sprinting when they actually outrun their own
     walk speed by this much. The server owns WalkSpeed, so this needs no extra
     remote — the movement itself is the intent. ]]
local SPRINT_DETECT_MARGIN = 1.5

--[[ Roblox kills a Humanoid at zero health, which would bypass the entire incap
     ladder. A downed survivor's Humanoid is therefore parked just above zero;
     the real number lives in the record. ]]
local DOWNED_HUMANOID_HEALTH = 1

-- Flow distance is only ever read by the Director at human timescales.
local FLOW_PUBLISH_INTERVAL = 0.25

-- Cheap anti-spam on the interaction remotes. Not balance; just rate limiting.
local INTERACT_REQUEST_INTERVAL = 0.1

-- How long a body that has been asked for is still counted on (canTeamRecover).
local BODY_OVERDUE = 20
-- Longer than anybody pauses for, in seconds (_stepWally).
local PAUSE_IS_LONG = 1e6
-- And how long one may be out of the world before that is a death (_stepRecord).
local GONE_FOR = 1

local SurvivorService = {
	-- What has been handed over with a wall before it, so that the Output names each thing once. See _walledOff.
	_walledTold = setmetatable({}, { __mode = "k" }) :: { [Instance]: boolean },
}

SurvivorService.stateChanged = Signal.new() -- (player, newState, oldState)
SurvivorService.damaged = Signal.new() -- (player, amount, ctx)
SurvivorService.died = Signal.new() -- (player, ctx)
--[[ What one player did for another, said once each, only when a PLAYER did it. StatsService counts them, VoiceService
     gives the thanks. `how` is "Revive", "Ledge", "Defib", "Closet" or "Free" (a special shoved or shot off them, and
     then `kind` says which; once for each special, however often it takes hold). Fired once they are on their feet. ]]
SurvivorService.saved = Signal.new() -- (rescuer, rescued, how, kind?)
SurvivorService.healedOther = Signal.new() -- (healer, patient, amount) — the health that really went in
SurvivorService.gave = Signal.new() -- (giver, taker, itemId)
--[[ Somebody down or hanging has less than IncapCryAt of their time left. Once each time they go down, and `left` is
     the share there still is. VoiceService has the words. ]]
SurvivorService.fading = Signal.new() -- (player, left)

local records: { [Player]: any } = {}
local bodies: { [Model]: Player } = {} -- corpse model -> the player it belongs to
local awaitingRescue: { Player } = {} -- dead players queued for a closet, oldest first
-- The specials somebody has been got away from already. Each is worth that once.
local freedFrom: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

--[[
	── WHY A JOINING CHARACTER IS HELD STILL ───────────────────────────────────

	Players whose client has finished booting and told us so, by invoking
	RequestInitialState. Until that happens their world may not exist yet.

	The bug this exists for, reported from a PS5: a player joining an active
	match went THROUGH the floor and stuck in it. StreamingEnabled is false, so
	it is not a streaming hole — it is network ownership. The server creates the
	character and Roblox hands its root to that player's client immediately, but
	a console on a slow link can be given the character before it has received
	the map. The client then simulates a body with no floor under it, which
	falls, and the server takes that position because the client is the owner.
	By the time the map arrives the character is already inside it.

	The fix is not to fight the fall but to prevent it: hold the root still until
	the client says it is ready. That is a flag rather than a timer because the
	wait is a real event with a real signal, and the timeout below exists only so
	a client that never speaks is not frozen out of the game.

	── AND IT IS PER MAP, NOT PER SESSION ──────────────────────────────────────
	This used to be a boolean set once, at boot, on the reasoning that "a round
	start and a mid-round respawn both come through _onCharacterAdded too, and by
	then the client has long since booted". Every word of that is true and the
	conclusion was wrong, because booting is not the question. The question is
	whether the client has received THIS MAP — and the map is destroyed and
	replaced between rounds. A client that booted twenty minutes ago has not
	received a map that was cloned into Workspace four seconds ago.

	So from the second round onward nobody was held, and the exact fall the note
	above describes happened again — to whichever player's client was furthest
	behind on receiving the new map. Alone it never bit: one client, no
	contention, the map arrives long before the round starts. With three friends
	it bit somebody most rounds, and it looked like a different bug every time
	because it depends on whose link is slowest.

	It is now the map id the client has CONFIRMED it can see. A player is ready
	when that matches the map the round is actually on, which is false for exactly
	one moment — the first character handed out on a map they have not received —
	and true for every mid-round respawn, because the map has not changed.
]]
local clientMap: { [Player]: string } = {}

--[[ Player:LoadCharacter by its 2026 name, LoadCharacterAsync, where the engine
     has it. The old name still works and only warns; see EngineCompat.

     It yields, for seconds when an avatar is slow to load, and the player can
     press LEAVE MATCH in that time. leaveRound can only take away the body it
     finds, so one that arrived afterwards stood in the world with nobody in it,
     through the rest of the round and into the next. That one goes here. ]]
local function loadCharacter(player: Player, record)
	EngineCompat.method(player, "LoadCharacterAsync", "LoadCharacter")(player)

	local character = player.Character
	if character and records[player] == record and record.state == STATE.Spectating then
		player.Character = nil
		character:Destroy()
	end
end

--[[
	Leaves the body of somebody who has fallen in EVERY MAN FOR THEMSELVES lying where it is,
	while its owner goes on without it. True when it did.

	The body itself and not a copy of it. LoadCharacter takes away what Player.Character
	points at, so all it takes is to point it at nothing first: the hat, the layered clothes
	and the fall it is still in the middle of stay as they are, nothing has to be sent
	to anybody again, and if the engine should ever take it all the same there is only no body.

	Only one that GoreService has: it is what counts them, and what takes them away.
]]
local function leaveBody(player: Player, record): boolean
	local character = player.Character
	if not Rivals.isOn() or record.state ~= STATE.Dead or not character or character ~= record.character then
		return false
	end
	local gore = Registry.find("GoreService")
	if not gore or not gore:has(character) then
		return false
	end
	player.Character = nil
	return true
end

--[[ The map the round is on, or "" in the lobby. Read from the attribute rather
     than from MapService so the hold has no dependency on it: this file needs to
     compare two strings, not to know how a map is loaded. ]]
local function currentMapId(): string
	local value = Workspace:GetAttribute(Attributes.Game.CurrentMap)
	return if typeof(value) == "string" then value else ""
end

--[[
	How many times a map has been swapped in this server.

	The id alone is not enough and the case that proves it is ordinary: a team
	that plays Clinton twice in a row. The map is destroyed and cloned again, so
	every client has to receive it again — and the id never changed, so an
	acknowledgement from the first round would still match and release a body onto
	a model the client has only just started downloading.

	Bumped on Unload and on Load, which is twice per swap and does not matter:
	the number is never read as a count, only compared for equality.
]]
local mapGeneration = 0

--[[ What a confirmation has to match. The id AND the generation, joined into one
     string so there is a single value to store and a single comparison to make.
     "#0" is the lobby, where there is no map and nobody is waiting for one. ]]
local function currentMapToken(): string
	return currentMapId() .. "#" .. mapGeneration
end

--[[ Whether this client has confirmed the map the round is actually on. False
     for exactly one moment — the first character handed out on a map this client
     has not received — and true for every mid-round respawn, because a respawn
     does not swap the map. ]]
local function clientHasMap(player: Player): boolean
	return clientMap[player] == currentMapToken()
end
--[[ How long a joining character waits before it is released anyway.

     DERIVED from the client's own wait rather than written here, because the
     two only work in one order and they used to be in the other — see
     MapConfig.Handshake. Generous either way: the cost of being early is a
     player standing outside the world, and the cost of being late is a few
     seconds of standing still on a screen that is still showing a loading
     map. ]]
local READY_TIMEOUT = MapConfig.serverHoldSeconds()

--[[ When the current map went Ready, so every line can say how long AFTER the
     announcement it happened. Roblox stamps output lines with a wall clock and
     this log is about tenths of a second, which a wall clock does not resolve —
     and the whole question is one of ORDER: did the body get placed before the
     client had the floor under it, or after. Zero until the first map, which
     reads as "0.0s" in the lobby and is the truth there. ]]
local mapReadyAt = 0

local function sinceMapReady(): number
	if mapReadyAt == 0 then
		return 0
	end
	return os.clock() - mapReadyAt
end

--[[
	── THE HANDSHAKE, NARRATED ─────────────────────────────────────────────────

	Three fixes have been aimed at the spawn fall and the last one cannot be
	proved from this side: it needs a real client on a real connection, and the
	only thing that survives that trip is the log. So the handshake says what it
	did, once per player per map, and answers in the output the four things a
	fourth blind guess would have to guess at:

	  · how long the client waited, and how it stopped waiting
	  · how much of the map it actually had when it stopped
	  · whether the body was HELD at all, or waved straight through
	  · which of the two paths — the answer or the timeout — let it go

	The third is the one worth the whole exercise. The last bug was not a hold
	that ended early; it was a hold that never engaged, and from the outside
	those two look the same.

	Every line is one grep away: "[MapHandshake]". Gated on
	MapConfig.Handshake.Trace, which is the single switch to turn all of it off
	once a live round reads clean. Nothing branches on it except the printing.
]]
local function trace(format: string, ...): ()
	if not MapConfig.Handshake.Trace then
		return
	end
	print(string.format("[MapHandshake +%.2fs] ", sinceMapReady()) .. string.format(format, ...))
end

--[[ A client can fire MapReady as fast as it likes, and a log that can be
     buried is a log that answers nothing on the round it was added for. Legit
     confirmations are bounded another way — one per player per map, see
     markClientReady — so this throttle only ever covers the lines a client
     could otherwise repeat without limit. ]]
local TRACE_INTERVAL = 1
local lastTrace: { [Player]: number } = {}

local function traceThrottled(player: Player, format: string, ...): ()
	if not MapConfig.Handshake.Trace then
		return
	end
	local now = os.clock()
	if now - (lastTrace[player] or -math.huge) < TRACE_INTERVAL then
		return
	end
	lastTrace[player] = now
	trace(format, ...)
end

--[[
	Numbers and strings that came off the wire, made safe to print.

	Not paranoia for its own sake: string.format("%d", 5.5) THROWS, and this runs
	inside the MapReady handler, so a client reporting a fraction would take down
	its OWN confirmation — a diagnostic that causes the failure it is watching
	for. Floored and bounded here, infinities and NaN folded into the same -1 a
	missing field gets, and strings cut to a length that cannot flood a line.
]]
local function traceCount(value: any): number
	local number = tonumber(value)
	if not number or number ~= number then
		return -1
	end
	return math.floor(math.clamp(number, -1, 1_000_000))
end

local function traceSeconds(value: any): number
	local number = tonumber(value)
	if not number or number ~= number then
		return -1
	end
	return math.clamp(number, -1, 1_000)
end

local function traceText(value: any): string
	return string.sub(tostring(value), 1, 24)
end

--[[ What a client said about its own wait, printed beside what the server
     thought was happening. The report is shaped by the CLIENT — see
     init.client.lua's MapReport — so every field goes through the guards above
     rather than being trusted. A client that sends nothing, or sends nonsense,
     still confirms its map; it just says less about how. ]]
local function traceConfirm(player: Player, mapId: string, report: any): ()
	if not MapConfig.Handshake.Trace then
		return
	end
	if typeof(report) ~= "table" then
		trace('%s confirmed "%s" with no report', player.Name, traceText(mapId))
		return
	end
	trace(
		'%s confirmed "%s": %s after %.2fs, %d of %d parts',
		player.Name,
		traceText(mapId),
		traceText(report.reason),
		traceSeconds(report.waited),
		traceCount(report.have),
		traceCount(report.expected)
	)
end

--[[
	How long the SERVER keeps hold of a freshly spawned body before handing it
	back to the client that plays it.

	THE BUG THIS EXISTS FOR: "for them it says I'm in the map and I still get
	attacked, but I'm not in the map."

	A character's root belongs to the owning CLIENT the moment it exists, and an
	owning client's simulation is authoritative for that client. Setting the
	CFrame on the server moves the body for the server and for everybody else and
	does NOT move it for its owner — so the team, the Director and the zombies all
	agree you are on the spawn pad while your own screen has you wherever
	LoadCharacter dropped you. Split-brain, and every symptom of it is somebody
	else's report about you.

	It was invisible for a long time because _holdUntilReady anchors the root, and
	an anchored part IS server-authoritative. But that hold returns immediately
	when `clientReady[player]` is already true — which is every spawn after the
	first. So a first join worked and every round start afterwards did not, which
	is exactly the shape of "it only happens when I play with my friends": on your
	own you test a first spawn, in a session you play round after round.

	Half a second is a round trip on a bad connection and nowhere near long enough
	to feel: the body is server-simulated for the moment it takes the new position
	to reach its owner, then goes straight back. Same pattern the Tongue's drag,
	the Pogo and Versus already use — this was the one place that teleported a
	player without it.
]]
local SPAWN_OWNERSHIP_TIME = 0.5
--[[ How often somebody holding USE on a friend who already has help is told so.
     The key asks again every 0.6 s for as long as it is held. ]]
local HELPED_NOTICE_EVERY = 3
-- Where the horde and its remains stand, which no line of sight stops at.
local BODY_FOLDERS = table.freeze({ "Infected", "FL_Gore" })

local serviceTrove = Trove.new()

--[[ Squared distance without building an intermediate Vector3. Called for every
     survivor every frame, so it is worth the four lines. ]]
local function distanceSquared(a: Vector3, b: Vector3): number
	local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
	return dx * dx + dy * dy + dz * dz
end

local function playAt(definition, part: BasePart?)
	if not part then
		return
	end
	local audio = Registry.find("AudioService")
	if audio then
		audio:playOn(definition, part)
	end
end

--[[ Roblox inserts its own "Health" regeneration Script into every character.
     It would quietly heal a survivor who is supposed to be bleeding out. ]]
local function stripDefaultHealthScript(child: Instance)
	if child.Name == "Health" and child:IsA("Script") then
		child:Destroy()
	end
end

--[[
	Studio's God switch (TestSwitches, FL_DebugTest "God"): while it is on, no
	survivor takes damage, goes down or dies from anything the game does.
	Asked at the four places that can happen: damage(), the one door every
	hurt comes through, so the horde, the specials, a blast, fire and acid
	all stop at one line; the downed and hanging clocks in _stepRecord;
	ledgeHang, whose clock ends in a down; and the Humanoid.Died handler in
	_onCharacterAdded, for a body the engine kills without asking damage()
	(the void, a Brickbattle tool). There is no body left to save there, so
	that one is a respawn at a spawn point instead: a fresh body with the
	starting loadout, as after a defib, so whatever they picked up in the
	round is gone, on the permanent health they had (temp health gone, and
	1 HP if they were down).

	Looked up by name at the moment it is asked, as every service here asks
	another, and the switch is read first: one table lookup and a function
	call that returns a boolean, nothing measurable on the damage path. Then
	RunService:IsStudio(), so only while the switch is on, and never trusted
	to the switch alone: a live server is never made immortal by anything
	left in memory.
]]
local function godMode(): boolean
	local switches = Registry.find("TestSwitches")
	return switches ~= nil
		and typeof(switches.isGod) == "function"
		and switches.isGod() == true
		and RunService:IsStudio()
end

--[[ The states God's respawn may take a body out of: a survivor in the round.
     Not Dead, which the handler has already turned away, and not Spectating, which is nobody's
     survivor at all: a Versus infected player's ghost can be wearing a record
     in that state, and a ghost that fell out of the world came back as a
     survivor with a rig. ]]
local GOD_RESPAWN_STATES: { [string]: boolean } = {
	[STATE.Healthy] = true,
	[STATE.Hurt] = true,
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Pinned] = true,
}

--[[ Whether there is a round on, its prep included. Read from the attribute for
     the reason currentMapId is: this file only needs to know it, not who runs it. ]]
local function roundRunning(): boolean
	local state = Workspace:GetAttribute(Attributes.Game.RoundState)
	return state == Enums.RoundState.Starting or state == Enums.RoundState.InProgress
end

-- ─── record lifecycle ────────────────────────────────────────────────────────

function SurvivorService:_ensureRecord(player: Player)
	local record = records[player]
	if record then
		return record
	end
	--[[ Never for somebody who has already left. PlayerRemoving has torn their
	     record down and will not fire again, so one built now is never removed.
	     RoundService's round-start loop yields once per player inside
	     LoadCharacter, so a player who leaves mid-loop used to be spawned anyway:
	     a permanent Healthy survivor nobody controls, counted as alive by the
	     wipe check for the rest of the server's life, so a dead team never lost. ]]
	if player.Parent ~= Players then
		return nil
	end

	record = {
		player = player,
		trove = Trove.new(),
		charTrove = Trove.new(),
		character = nil,
		humanoid = nil,
		root = nil,

		state = STATE.Spectating,
		health = 0,
		tempHealth = 0,
		tempDecay = S.PillDecayPerSecond,
		incapHealth = 0,
		incapCount = 0,
		blackAndWhite = false,

		--[[ The round's death ledger. Reset by spawnSurvivor, which is the round
		     boundary — a defib or a closet rescue deliberately does NOT clear it,
		     since a life you were given back is exactly the thing being counted. ]]
		deaths = 0,
		eliminated = false,

		adrenalineUntil = 0,
		stamina = S.MaxStamina,
		sprintLocked = false,
		crouching = false,
		--[[ Whether this player is asking to sprint. True by default: see
		     _computeWalkSpeed for why a silent client must keep sprinting. ]]
		sprinting = true,
		slide = SlideRules.new(),
		idle = false, -- nobody at the controls, by their own screen's word
		ledgeRemaining = 0,
		--[[ Where a hanging survivor is held, and where they end up when the hang
		     ends by either route. Both are handed in by LedgeService, which is the
		     only thing that knows the geometry; this service only has to remember
		     them for as long as the state lasts. ]]
		ledgePose = nil :: CFrame?,
		ledgeRecovery = nil :: Vector3?,

		pinnedBy = nil,
		pinnedKind = "",
		letGoAt = -math.huge, -- when something last let go of them

		interaction = nil, -- what this player is performing on someone else
		helper = nil, -- the player currently working on this one
		--[[ What a hold on this one had done when it was let go of: { kind, share, till, heldUp },
		     `heldUp` as in the hold's own: until when a claw has it standing still. ]]
		lifted = nil,
		--[[ Wally getting them up, who are alone: { elapsed, paused }. See _callWally. ]]
		wally = nil,
		cried = false, -- whether `fading` has been said for this down

		taps = {}, -- when each of the last taps on SHOVE landed, while something has hold of them
		tornAt = -math.huge, -- when they last tore themselves free
		breathSound = nil,

		baseJumpPower = 50,
		baseJumpHeight = 7.2,
		appliedSpeed = -1,
		-- nil rather than false, so the first tick always publishes the gait.
		appliedSprint = nil,

		lastInteractRequest = 0,
		flowClock = 0,
		spawnCFrame = nil,
		-- When the body on its way counts as not coming (canTeamRecover).
		bodyDueAt = 0,

		-- Sentinels: the first publish must always write, whatever the value is.
		pub = {
			state = "",
			health = -1,
			temp = -1,
			incaps = -1,
			blackAndWhite = nil,
			progress = -1,
			helpedBy = -1,
			incapLeft = -1,
			tearFree = -1,
			pinned = nil,
			flow = -1,
			slideWind = nil,
		},
	}

	record.trove:add(record.charTrove)
	records[player] = record

	-- Every Attributes.Player field exists from the moment the player does; the
	-- HUD renders a teammate slot before that teammate has ever spawned.
	player:SetAttribute(PA.IsReady, false)
	player:SetAttribute(PA.Idle, false)
	player:SetAttribute(PA.FlowDistance, 0)
	record.pub.flow = 0
	self:_publish(record)
	self:_publishProgress(record, 0)
	self:_publishHelp(record)
	self:_publishTear(record, 0)

	record.trove:connect(player.CharacterAdded, function(character)
		self:_onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(function()
			self:_onCharacterAdded(player, player.Character)
		end)
	end

	return record
end

--[[ Hands out whatever colours there are to hand out (SurvivorColours, which
     has the rules). Asked again every time somebody joins the round or drops
     out of it, because those are the only moments the answer can change. ]]
function SurvivorService:_dealColours()
	SurvivorColours.deal(function(player: Player): boolean
		local record = records[player]
		return record ~= nil and record.state ~= STATE.Spectating
	end)
end

function SurvivorService:_destroyRecord(player: Player)
	local record = records[player]
	if not record then
		return
	end
	self:_cancelInteraction(record)
	self:_endWally(record)
	self:_cancelHelp(record)
	self:_endSlide(record)
	record.trove:destroy()
	records[player] = nil

	local index = table.find(awaitingRescue, player)
	if index then
		table.remove(awaitingRescue, index)
	end
	for model, owner in bodies do
		if owner == player then
			bodies[model] = nil
			if model.Parent then
				CollectionService:RemoveTag(model, BODY_TAG)
			end
		end
	end
	-- Whoever is out of the round may be holding the colour somebody in it needs.
	self:_dealColours()
end

-- ─── derived values ──────────────────────────────────────────────────────────

--[[ Permanent plus white health. This is the number the player thinks of as
     "my health", and the only one the hurt threshold is measured against. ]]
function SurvivorService:_effective(record): number
	return record.health + record.tempHealth
end

--[[ Black and white clamps the ceiling rather than the current value: a survivor
     on their last life can be topped up, just never past halfway. ]]
function SurvivorService:_cap(record): number
	return record.blackAndWhite and S.BlackAndWhiteHealth or S.MaxHealth
end

function SurvivorService:_isUpright(record): boolean
	local state = record.state
	return state == STATE.Healthy or state == STATE.Hurt
end

function SurvivorService:_hasAdrenaline(record): boolean
	return os.clock() < record.adrenalineUntil
end

--[[
	Whether anybody on the team can still turn this around.

	Upright is the obvious half. PINNED is the subtle one, and it is why this is
	not simply "is anyone standing": a pinned survivor is not down, they are
	held — and a teammate who is only INCAPACITATED can still shoot the thing
	holding them, because a downed survivor keeps a pistol. Free them and the
	team has somebody on their feet again.

	Everything else needs somebody upright to get out of, and requestInteraction
	enforces exactly that: incapacitated needs a revive, ledge-hanging needs a
	pull-up, dead needs a defibrillator, and all three are interactions only an
	upright survivor may begin.

	So a team with nobody upright and nobody pinned has not almost lost. It HAS
	lost, and what remains is a hundred and fifty seconds of bleed-out with four
	people on the floor watching. RoundService reads this to end the round there
	instead.

	Upright means a body as well. A record is Healthy from the moment its body is
	asked for, and once in a while Roblox takes a minute over an avatar or never
	finishes it: somebody still without one BODY_OVERDUE later is not coming in
	time to help anybody, and a round waiting on them would never end.

	And somebody alone whom Wally is getting up (_callWally): that is over in seconds,
	one way or the other.
]]
function SurvivorService:canTeamRecover(): boolean
	local now = os.clock()
	for _, record in records do
		local upright = self:_isUpright(record) and (record.character ~= nil or now < record.bodyDueAt)
		if upright or record.state == STATE.Pinned or record.wally then
			return true
		end
	end
	return false
end

-- ─── attribute publishing ────────────────────────────────────────────────────

--[[
	Attributes replicate on change, so every write costs bandwidth for every
	client. Values are quantised and compared before writing: temp health decaying
	at 0.55/s would otherwise produce a replication packet every single frame.
]]
function SurvivorService:_publish(record)
	local player = record.player
	local pub = record.pub

	if pub.state ~= record.state then
		pub.state = record.state
		player:SetAttribute(PA.State, record.state)
	end

	local health = math.floor(math.max(record.health, 0) * 10 + 0.5) / 10
	if pub.health ~= health then
		pub.health = health
		player:SetAttribute(PA.Health, health)
	end

	local temp = math.floor(math.max(record.tempHealth, 0) * 10 + 0.5) / 10
	if pub.temp ~= temp then
		pub.temp = temp
		player:SetAttribute(PA.TempHealth, temp)
	end

	if pub.incaps ~= record.incapCount then
		pub.incaps = record.incapCount
		player:SetAttribute(PA.IncapCount, record.incapCount)
	end

	if pub.blackAndWhite ~= record.blackAndWhite then
		pub.blackAndWhite = record.blackAndWhite
		player:SetAttribute(PA.IsBlackAndWhite, record.blackAndWhite)
	end

	if pub.deaths ~= record.deaths then
		pub.deaths = record.deaths
		player:SetAttribute(PA.Deaths, record.deaths)
	end

	if pub.eliminated ~= record.eliminated then
		pub.eliminated = record.eliminated
		player:SetAttribute(PA.Eliminated, record.eliminated)
	end

	local pinned = record.pinnedKind or ""
	if pub.pinned ~= pinned then
		pub.pinned = pinned
		player:SetAttribute(PA.PinnedBy, pinned)
	end

	-- A hang has two clocks and ends on whichever runs out first. Rounded up, so
	-- the bar still shows something for somebody who is still alive.
	local left = 1
	if record.state == STATE.Incapacitated then
		left = record.incapHealth / S.IncapHealth
	elseif record.state == STATE.LedgeHanging then
		left = math.min(record.incapHealth / S.IncapHealth, record.ledgeRemaining / S.LedgeHangTime)
	end
	left = math.ceil(math.clamp(left, 0, 1) * 50) / 50
	if pub.incapLeft ~= left then
		pub.incapLeft = left
		player:SetAttribute(PA.IncapLeft, left)
	end
end

--[[ Progress lives on both parties: the downed survivor's ring and the rescuer's
     own hold bar are the same number, and the HUD should never have to guess. ]]
function SurvivorService:_publishProgress(record, alpha: number)
	local quantised = math.floor(math.clamp(alpha, 0, 1) * 100 + 0.5) / 100
	if record.pub.progress == quantised then
		return
	end
	record.pub.progress = quantised
	record.player:SetAttribute(PA.ReviveProgress, quantised)
end

--[[ How many taps would tear this survivor out of the hold they are in, 0 for not now. ]]
function SurvivorService:_publishTear(record, left: number)
	if record.pub.tearFree ~= left then
		record.pub.tearFree = left
		record.player:SetAttribute(PA.TearFree, left)
	end
end

--[[ Who is helping this survivor and when they will be done, for the screens that
     count it down. Only on the one being helped. With no helper it is nobody, and a
     number is a helper who is no player (WallyConfig.Alone.HelperId). ]]
function SurvivorService:_publishHelp(record, helper: (Player | number)?, duration: number?)
	local userId = if typeof(helper) == "number" then helper elseif helper then helper.UserId else 0
	if record.pub.helpedBy == userId then
		return
	end
	record.pub.helpedBy = userId
	record.player:SetAttribute(PA.HelpedBy, userId)
	record.player:SetAttribute(PA.HelpHeldUntil, 0)
	record.player:SetAttribute(
		PA.HelpEndsAt,
		if helper then Workspace:GetServerTimeNow() + (duration or 0) else 0
	)
end

-- AFK, on or off. A write only when it changes: every client is sent every one.
function SurvivorService:_setIdle(record, idle: boolean)
	if record.idle ~= idle then
		record.idle = idle
		record.player:SetAttribute(PA.Idle, idle)
	end
end

-- ─── state machine ───────────────────────────────────────────────────────────

--[[
	The laboured breathing that runs the whole time a survivor is under the hurt
	threshold. AudioConfig documents this cue as looped, but every definition in
	that file is built by one constructor and arrives one-shot, so the loop is set
	here rather than by editing the frozen config.
]]
function SurvivorService:_setBreathing(record, on: boolean)
	local existing = record.breathSound
	if existing then
		record.breathSound = nil
		pcall(existing.Destroy, existing)
	end
	if not on or not record.root then
		return
	end
	local audio = Registry.find("AudioService")
	if not audio then
		return
	end
	local sound = audio:playOn(AudioConfig.Survivor.Breathing, record.root)
	if sound then
		sound.Looped = true
		record.breathSound = sound
	end
end

--[[
	Holds a hanging body still at the lip.

	Anchoring the ROOT is enough: everything else is jointed to it, so the whole
	character stops where it is put. The Humanoid keeps reporting Freefall and
	that is fine — it has nothing left to move, since _applyHumanoid has already
	taken its speed and its jump away.
]]
local function holdAtLedge(record)
	local root = record.root
	if not root or not root.Parent or not record.ledgePose then
		return
	end
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = record.ledgePose
end

--[[
	Lets go, whichever way the hang ended, and puts the body somewhere reachable.

	The recovery point is used for BOTH endings and that is deliberate. Being
	pulled up obviously belongs on the ledge. Letting go is the interesting one:
	the timer running out incapacitates rather than kills, and a body left to
	drop would finish that fall somewhere under the map with a bleed-out timer
	only the person watching it can see. They collapse at the edge instead — a
	small fiction, and the alternative is a teammate you are told to save and
	cannot reach.
]]
local function releaseLedge(record)
	record.ledgeRemaining = 0
	local root = record.root
	local pose = record.ledgePose
	local recovery = record.ledgeRecovery
	record.ledgePose = nil
	record.ledgeRecovery = nil

	if not root or not root.Parent then
		return
	end
	root.Anchored = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	if recovery then
		--[[ The pose's rotation, the recovery point's position: they come up
		     facing the way they were hanging, which is inland, rather than
		     spinning to face the drop they just came off. ]]
		local facing = if pose then pose.Rotation else CFrame.identity
		root.CFrame = CFrame.new(recovery) * facing
	end
	local watch = Registry.find("MoveWatch")
	if watch then
		watch:excuse(record.player, 1.5, "off the ledge")
	end
	--[[ Back to the client that owns it. An anchored part is server-simulated,
	     and a character left that way feels laggy to the person playing it. ]]
	pcall(function()
		root:SetNetworkOwnershipAuto()
	end)
end

function SurvivorService:_setState(record, newState: string)
	local previous = record.state
	if previous == newState then
		return
	end
	record.state = newState
	record.lifted = nil
	record.cried = false
	-- Up, dead or out of the round: whichever it is, there is nobody left for him to get up.
	self:_endWally(record)

	--[[ Every way out of a hang comes through here — pulled up, let go, killed,
	     or the round ending under them — so this is the one place that can let
	     the body go without something having to remember to. ]]
	if previous == STATE.LedgeHanging then
		releaseLedge(record)
	end

	--[[ A body that is not upright is not crouching. The client normally clears
	     this itself — releasing the key sends the release, and a menu opening
	     synthesises one — but a player who goes down or dies while still holding
	     it has nothing to release, and the clamp would follow them back up. ]]
	if record.crouching and not self:_isUpright(record) then
		record.crouching = false
		Attributes.set(record.player, Attributes.Player.IsCrouching, false)
	end
	if not self:_isUpright(record) then
		self:_endSlide(record)
	end
	-- Nor is it AFK. Every word that takes its place matters more, and nobody
	-- has much to press down there.
	if not self:_isUpright(record) then
		self:_setIdle(record, false)
	end

	-- Into the round, or out of it. Before the state goes out, so no screen ever
	-- draws somebody standing in the round without a colour.
	if previous == STATE.Spectating or newState == STATE.Spectating then
		self:_dealColours()
	end

	self:_publish(record)
	self:_applyHumanoid(record)

	-- "Hurt" is meant to be heard, by teammates and by everything hunting them.
	if newState == STATE.Hurt then
		self:_setBreathing(record, true)
	elseif previous == STATE.Hurt then
		self:_setBreathing(record, false)
	end

	Remotes.Event.SurvivorStateChanged:FireAllClients({
		player = record.player,
		state = newState,
		previousState = previous,
	})
	self.stateChanged:fire(record.player, newState, previous)
end

--[[ Healthy or Hurt, decided purely by effective health. Downed, hanging, pinned
     and dead states are set explicitly and are never overridden from here. ]]
function SurvivorService:_refreshUprightState(record)
	if not self:_isUpright(record) then
		return
	end
	local hurt = self:_effective(record) < S.HurtThreshold
	self:_setState(record, hurt and STATE.Hurt or STATE.Healthy)
end

--[[
	The speed this survivor's CONDITION implies, and whether they are limping —
	before sprint, crouch, the weapon in their hands or adrenaline's multiplier.

	Shared by _computeWalkSpeed and the sprint detector, and that is not
	tidiness. The detector decides whether somebody is sprinting by comparing
	their real velocity against this number, so two copies of it are two things
	that can disagree about what walking looks like. They did disagree once, over
	adrenaline, and the result was that the item you take to move faster deleted
	your sprint for its entire duration.

	── ADRENALINE LIFTS THE LIMP ───────────────────────────────────────────────
	Outright, for its whole fifteen seconds, whatever your health is.

	This used to be the opposite, deliberately: a limping survivor could not
	break into a run, and adrenaline's temp health was meant to be the way back
	over the threshold rather than an exception carved out here. That is a
	coherent rule and it is not Left 4 Dead's, which is what this game is. In
	L4D2 a survivor on one health who takes a shot RUNS — that single property is
	most of what the item is for, and it is why you save one for the moment
	somebody has to cross open ground to a downed teammate.

	It was also inconsistent as written. Twenty-five temp health lifts you over a
	forty-point threshold from sixteen health but not from ten, so whether the
	shot let you run depended on a number nobody can see, and it stopped working
	partway through as the buffer drained at 1.4 a second.
]]
function SurvivorService:_baseWalkSpeed(record): (number, boolean)
	if self:_hasAdrenaline(record) then
		return S.NormalWalkSpeed, false
	end
	local hurt = self:_effective(record) < S.HurtThreshold
	return (if hurt then S.LimpWalkSpeed else S.NormalWalkSpeed), hurt
end

--[[
	The one place that decides how fast a survivor moves.

	Limping below the hurt threshold is the whole point of that threshold: it is
	audible, it is visible to teammates, and it is what makes a health item worth
	arguing over. Sprinting is gated on stamina rather than on a keybind, because
	the server owns WalkSpeed and the movement itself is the intent.
]]
function SurvivorService:_computeWalkSpeed(record): number
	local state = record.state
	if
		state == STATE.Incapacitated
		or state == STATE.Pinned
		or state == STATE.LedgeHanging
		or state == STATE.Dead
		or state == STATE.Spectating
	then
		return 0
	end

	--[[ A walrus moves at the walrus's speed: slower than a sprint, faster than
	     a walk. Owned here, where every other speed is, because BecomeWalrus
	     writing WalkSpeed itself was overwritten by this within seconds. ]]
	if record.player:GetAttribute(PA.IsWalrus) == true then
		local walrus = AbilityConfig.get(Enums.Ability.BecomeWalrus)
		local tuning = walrus and (walrus :: any).tuning
		if tuning and typeof(tuning.WalkSpeed) == "number" then
			return tuning.WalkSpeed
		end
	end

	local speed, hurt = self:_baseWalkSpeed(record)

	--[[
		Sprint is now ASKED FOR rather than assumed.

		This granted SprintSpeed to anybody with stamina, so every survivor ran
		flat out for fifteen minutes and the bar emptied whether or not they
		wanted it spent. You could not move quietly, could not bank wind before a
		Charger lane, and could not tell why you had slowed down.

		`record.sprinting` defaults to TRUE so a client that never sends the remote
		— a phone, which has no room on the pad for a ninth button — behaves
		exactly as the whole game did before this line existed. Nobody loses a
		control they had; desktop and gamepad gain one.
	]]
	if not hurt and record.sprinting and not record.sprintLocked and record.stamina > 0 then
		speed = math.max(speed, S.SprintSpeed)
	end

	--[[ Crouch wins over sprint. You cannot sprint while crouched — that is the
	     trade the whole thing is built on — so this clamps rather than scales,
	     and it happens before adrenaline so a stimmed survivor still crouches
	     slowly. ]]
	if record.crouching then
		speed = math.min(speed, S.CrouchSpeed)
	end

	if self:_hasAdrenaline(record) then
		speed *= S.AdrenalineSpeedBonus
	end

	--[[
		The weapon in hand is a movement stat in this game; the number lives in
		WeaponConfig and the server owns the property, so it is applied here.

		── AND AIMING IS THE OTHER HALF OF THAT NUMBER ─────────────────────────
		Every one of the thirty-six weapons declares an `aimWalkSpeedScale`
		beside its `walkSpeedScale`, carefully and distinctly — 0.55 on a
		marksman rifle against 0.85 on an SMG — and until now NOTHING in the game
		read it. Not this file, not the client, not one line anywhere. Aiming
		down the sights has always been free: tighter spread, a narrower view,
		and no cost at all to how fast you move.

		That is a defect rather than a decision. A required field on the weapon
		type, given a considered value thirty-six times, is the design saying
		what aiming is supposed to cost; a shooter where sights are free is one
		where the correct play is to hold them permanently.

		It also settles a platform question that the mobile aim toggle would
		otherwise have opened. A phone has no sprint control — the wish is simply
		always on, see InputController.assertSprintWish — so a touch player
		cannot be made to choose between running and aiming the way a desktop
		player is, whose Shift cancels the sights. With aiming free, a toggled
		mobile aim was a permanent accuracy bonus nobody else could have. With
		aiming priced, both platforms pay the same thing for it: they move
		slower, and that is a cost a sprint cannot refund because it lands after
		the sprint floor above.
	]]
	local inventory = Registry.find("InventoryService")
	if inventory then
		local _, definition = inventory:getActiveWeapon(record.player)
		if definition then
			local ballistics = Registry.find("BallisticsService")
			local aiming = ballistics
				and typeof(ballistics.isAiming) == "function"
				and ballistics:isAiming(record.player)
			speed *= if aiming then definition.aimWalkSpeedScale else definition.walkSpeedScale
		end
	end

	--[[
		Whatever is currently dragging on their legs, from outside this service.

		One number, multiplied in last, written by anything that needs a survivor
		slowed — today that is the Bacteria Monster's colonies, which is the
		floor of the Backrooms finale going bad under them.

		── AND WHY IT IS NOT A HUMANOID WRITE ──────────────────────────────────
		The obvious version is for the creature to set WalkSpeed itself and put
		it back afterwards, and that is broken in a way that only shows up later:
		this function runs EVERY FRAME and the tick above it writes the result
		whenever it differs from what was last applied. So an outside write
		survives right up until the survivor sprints, swaps weapon or crosses
		into Hurt — and then it is silently overwritten, while the creature is
		still holding what it thinks is the "real" speed to restore. The player
		ends the fight walking at a number nothing in the game ever chose.

		The service owns this property. Anything that wants to change it asks
		here, and the multiplication happening in one place is what guarantees a
		slow can never outlive whatever applied it: the attribute goes, the next
		frame is full speed, and nobody has to remember to put anything back.
	]]
	local drag = record.player:GetAttribute(PA.SpeedDrag)
	if typeof(drag) == "number" and drag > 0 and drag < 1 then
		speed *= drag
	end

	return speed
end

-- ── the slide ────────────────────────────────────────────────────────────────

--[[ Whether this body is one that could be sliding: on its feet, in no seat, no
     walrus, and still its own player's to move. A blast, a Charger and a grapple all
     take the body away from the player for as long as they throw it about
     (Specials/Support.launch), and that is the end of a slide for everybody else too. ]]
function SurvivorService:_slidable(record): boolean
	local player, humanoid, root = record.player, record.humanoid, record.root
	if not self:_isUpright(record) or not humanoid or not root or root.Parent == nil then
		return false
	end
	if root.Anchored or humanoid.Sit then
		return false
	end
	if player:GetAttribute(PA.IsWalrus) == true or player:GetAttribute(PA.ManningTurret) == true then
		return false
	end
	local ok, owner = pcall(root.GetNetworkOwner, root)
	return not ok or owner == player
end

function SurvivorService:_beginSlide(record)
	local now = os.clock()
	if not SlideRules.due(record.slide, now) or not self:_slidable(record) then
		return
	end
	-- Adrenaline spends no wind, here for the reason it spends none on running.
	if not self:_hasAdrenaline(record) then
		if not SlideRules.affords(record.stamina, record.sprintLocked) then
			return
		end
		record.stamina -= GameConfig.Slide.StaminaCost
		if record.stamina <= 0 then
			record.sprintLocked = true
		end
	end
	SlideRules.begin(record.slide, now)
	Attributes.set(record.player, PA.IsSliding, true)
end

function SurvivorService:_endSlide(record)
	if record.slide.on then
		SlideRules.finish(record.slide, os.clock())
		Attributes.set(record.player, PA.IsSliding, false)
	end
end

--[[ Whether a slide has come to a Tank, which is the end of it. Their own machine has
     seen that first (SlideController), and this is for one that did not. Half a stud
     later than there, because nobody stands here quite where they stand on a screen. ]]
function SurvivorService:_slidInto(record): boolean
	local root = record.root
	local velocity = root.AssemblyLinearVelocity
	local going = Vector3.new(velocity.X, 0, velocity.Z)
	return going.Magnitude > 1 and BigBody.ahead(root.Position, going.Unit) < -0.5
end

function SurvivorService:isSliding(player: Player): boolean
	local record = records[player]
	return record ~= nil and record.slide.on
end

--[[ Whether a kill was made in a slide, or in the moment after one: a little more money
     (EconomyConfig.SlideKillBonus) and two words on the screen of whoever made it.

     With the weapon in their hands, and nothing else. A fire they lit, a bomb they
     threw and a turret they put down go on killing whatever they are doing by then. ]]
function SurvivorService:isSlideKill(ctx: any): boolean
	local attacker = ctx and ctx.attacker
	local record = attacker and records[attacker]
	if not record or ctx.weaponId == nil or not SlideRules.lately(record.slide, os.clock()) then
		return false
	end
	local inventory = Registry.find("InventoryService")
	return inventory ~= nil and (inventory:getActiveWeapon(attacker)) == ctx.weaponId
end

--[[ One Common more for the slide they are in, if they are in one and it has any left.
     MeleeService:tackle asks for each. ]]
function SurvivorService:spendTackle(player: Player): boolean
	local record = records[player]
	return record ~= nil and SlideRules.tackle(record.slide)
end

--[[ Pushes state onto the Humanoid: movement lockout, jump lockout, turn lockout
     while pinned, and the mirrored health value. ]]
function SurvivorService:_applyHumanoid(record)
	local humanoid = record.humanoid
	if not humanoid or humanoid.Parent == nil then
		return
	end

	local state = record.state
	local immobile = state ~= STATE.Healthy and state ~= STATE.Hurt

	-- This runs every frame for every survivor, so every write is guarded: an
	-- unchanged property assignment still costs a replication check.
	local autoRotate = state ~= STATE.Pinned
	if humanoid.AutoRotate ~= autoRotate then
		-- A pinned survivor cannot turn. Everything else that immobilises still
		-- lets you face where you are shooting from the floor.
		humanoid.AutoRotate = autoRotate
	end

	local jumpPower = immobile and 0 or record.baseJumpPower
	if humanoid.JumpPower ~= jumpPower then
		humanoid.JumpPower = jumpPower
	end
	local jumpHeight = immobile and 0 or record.baseJumpHeight
	if humanoid.JumpHeight ~= jumpHeight then
		humanoid.JumpHeight = jumpHeight
	end

	local speed = self:_computeWalkSpeed(record)
	if math.abs(speed - record.appliedSpeed) > 0.01 then
		record.appliedSpeed = speed
		humanoid.WalkSpeed = speed
	end

	--[[
		Whether that speed is a RUN, published for the footsteps.

		Derived from the same conditions _computeWalkSpeed uses rather than from
		the number it returned, because the number has already been through the
		weapon's walkSpeedScale and a heavy rifle at a sprint lands on the same
		figure as a light one at a walk. Asking the conditions is the only reading
		that stays right whatever is in somebody's hands.

		Written only on a CHANGE. Attributes.set is a bare SetAttribute and this
		runs on the humanoid tick, so an unguarded write would be a replicated
		property set several times a second per survivor for a value that changes
		a handful of times a minute. `appliedSprint` is the same trick
		appliedSpeed above it uses, with the same nil sentinel so the first tick
		always publishes.
	]]
	--[[ The hurt test comes from _baseWalkSpeed and never from a copy of it.

	     This line asked _effective directly, which is a THIRD private copy of a
	     number that has now disagreed with itself twice. _effective knows about
	     temporary health and nothing about adrenaline, so a survivor on low
	     health with a shot in them was moving at full sprint speed while this
	     published "not sprinting" — and IsSprinting had exactly one consumer then,
	     FootstepController, so the whole visible effect was a sprinting survivor
	     making walking noises, then swapping sample mid-stride when the
	     temporary health drained back under the line at no change in speed.

	     _baseWalkSpeed is the one function that knows the answer, and it returns
	     the boolean beside the speed for exactly this reason. See
	     docs/ADRENALINE.md, which describes this failure happening once already. ]]
	local _, hurt = self:_baseWalkSpeed(record)
	local sprinting = record.sprinting
		and not record.sprintLocked
		and not record.crouching
		and record.stamina > 0
		and not hurt
		and speed > 0
	if record.appliedSprint ~= sprinting then
		record.appliedSprint = sprinting
		Attributes.set(record.player, Attributes.Player.IsSprinting, sprinting)
	end

	-- The Humanoid is a mirror, never the source of truth. It is kept above zero
	-- while downed so Roblox does not "helpfully" kill a survivor mid-revive.
	local mirrored
	if state == STATE.Dead then
		mirrored = 0
	elseif state == STATE.Incapacitated or state == STATE.LedgeHanging then
		mirrored = DOWNED_HUMANOID_HEALTH
	else
		mirrored = math.max(record.health, DOWNED_HUMANOID_HEALTH)
	end
	if math.abs(humanoid.Health - mirrored) > 0.05 then
		humanoid.Health = mirrored
	end
end

-- ─── character setup ─────────────────────────────────────────────────────────

--[[
	Holds a JOINING player's body still until their client has booted.

	Anchoring rather than taking network ownership, because the two fail
	differently. A server-owned character still simulates — it just simulates
	somewhere the player cannot see yet, and their own input does not move it,
	which reads as the controls being broken. An anchored one does nothing at
	all, which is honest: there is nothing to do until the map arrives.

	Released by markClientReady, or by the timeout, whichever comes first. Both
	paths go through the same release so a client that reports ready one frame
	after the timeout cannot unanchor a body twice or strand an anchored one.
]]
function SurvivorService:_holdUntilReady(player: Player, record)
	if clientHasMap(player) then
		--[[ THE LINE TO LOOK FOR. Every version of this bug ends with a body
		     that was never held, and this is the only place that decides that.
		     Seeing it for a player who then falls through the floor means the
		     confirmation came in before the map did — which is the failure the
		     part count was added to close, arriving anyway. ]]
		trace('%s spawned with "%s" already confirmed — not held', player.Name, currentMapId())
		return
	end
	local root = record.root
	if not root then
		trace("%s spawned with no root to hold", player.Name)
		return
	end

	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	trace('%s held at spawn, waiting for "%s"', player.Name, currentMapId())

	local heldAt = os.clock()
	local released = false
	local function release(via: string?)
		if released then
			return
		end
		released = true
		local reason = via or "unknown"
		--[[ Only ever OUR anchor. Between the hold and the release the player can
		     have been caught on a ledge, which anchors the root for its own
		     reasons and owns the unanchoring — releasing that here would drop
		     somebody mid-hang. ]]
		if record.state == STATE.LedgeHanging then
			trace("%s released via %s while ledge-hanging — that anchor is not ours", player.Name, reason)
			return
		end
		trace("%s released via %s after %.2fs held", player.Name, reason, os.clock() - heldAt)
		if root.Parent and root.Anchored then
			root.Anchored = false
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		--[[ And hand the body back, because the spawn teleport took it — see
		     SPAWN_OWNERSHIP_TIME. Unanchoring alone does not undo a
		     SetNetworkOwner(nil): the root would stay server-simulated for the
		     rest of the round, which is the laggiest a character in this game
		     can feel. ]]
		if root.Parent then
			pcall(function()
				root:SetNetworkOwnershipAuto()
			end)
		end
		-- A map they still wait for: until it is there, they walk through walls and off floors they cannot see.
		local watch = Registry.find("MoveWatch")
		if watch and not clientHasMap(player) then
			watch:excuse(player, 30, "their map is late")
		end
	end

	record.releaseHold = release
	--[[ The timeout is the floor under this, not the mechanism. A client that
	     never confirms the map — one that failed to boot, one whose download
	     genuinely did not finish, or an exploiter who simply does not answer —
	     must still end up playable rather than welded to the spawn pad for the
	     rest of the round. ]]
	record.charTrove:add(task.delay(READY_TIMEOUT, function()
		if not clientHasMap(player) then
			warn(
				string.format(
					"[SurvivorService] %s was held at spawn for %ds without their client reporting "
						.. "ready; releasing anyway",
					player.Name,
					READY_TIMEOUT
				)
			)
		end
		release("timeout")
	end))
end

--[[
	Called when a client finishes booting. Releases the spawn hold above, and is
	remembered so the player's LATER characters — a respawn, the next round — are
	never held at all.
]]
--[[
	A client saying which map it can see.

	`mapId` is nil from the boot handshake, which is not the same as "no map" — a
	client that finished booting has whatever the world held at that moment, so
	nil means the CURRENT one. A client that booted in the lobby records "", which
	is what the lobby's own id is, and is correctly ready there.

	A stale id is ignored rather than argued with. An acknowledgement for the map
	before last can arrive after the next one has loaded, and taking it would
	release a body onto a map that client has not received — which is the whole
	failure this exists to prevent, arriving by a slower route.
]]
function SurvivorService:markClientReady(player: Player, mapId: string?, report: any)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	--[[ Compared against the ID, stored as the TOKEN. The client cannot know the
	     generation and does not need to: the server is the one deciding whether
	     this acknowledgement is about the map it currently has loaded, and if it
	     is, this is the generation it is about. ]]
	local id = if typeof(mapId) == "string" then mapId else currentMapId()
	if id ~= currentMapId() then
		traceThrottled(
			player,
			'%s confirmed "%s" but the round is on "%s" — ignored',
			player.Name,
			traceText(id),
			currentMapId()
		)
		return
	end
	--[[ Traced only when it is NEWS. A repeat for a map this client has already
	     confirmed says nothing the first line did not, and bounding it here is
	     what lets the line itself go unthrottled: at most one per player per
	     map, however hard the remote is pushed. ]]
	if clientMap[player] ~= currentMapToken() then
		traceConfirm(player, id, report)
	end
	clientMap[player] = currentMapToken()
	local record = records[player]
	if record and typeof(record.releaseHold) == "function" then
		record.releaseHold("confirm")
		record.releaseHold = nil
	end
end

function SurvivorService:_onCharacterAdded(player: Player, character: Model)
	-- A deferred signal can come after loadCharacter has taken the body away again.
	if player.Character ~= character then
		return
	end
	local record = self:_ensureRecord(player)
	if not record then
		return
	end
	self:_setBreathing(record, false)
	record.charTrove:clean()
	--[[ Dropped with the character it belonged to. The closure captures that
	     body's root, and a release called against a destroyed one is a no-op
	     rather than a bug — but a stale one left here reads as if this character
	     is still held, which is the kind of thing that survives a refactor. ]]
	record.releaseHold = nil
	record.character = character

	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		warn(string.format("[SurvivorService] %s spawned without a Humanoid", player.Name))
		return
	end
	record.humanoid = humanoid
	record.root = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?

	--[[
		Placed HERE, the moment the root exists, and not further down.

		LoadCharacter drops the character at whatever SpawnLocation Roblox finds
		first — which on a map-swapping game is routinely nowhere near the map
		that is actually loaded. Physics starts immediately, so by the time the
		old code reached its PivotTo at the bottom of this function the character
		had been falling for two WaitForChild yields, and teleporting a body that
		already carries velocity into map geometry is exactly how a player ends up
		flung across the world.

		So: move it as early as possible, then zero the momentum it arrived with.
		Clearing the velocity is the half that actually stops the fling — without
		it the solver resolves the overlap by converting that accumulated fall
		speed into a very fast exit.
	]]
	local spawnAt = record.spawnCFrame
	if not spawnAt then
		-- No CFrame was staged for this spawn. Ask the level rather than leaving
		-- the character wherever Roblox put it, which is the case that strands a
		-- player in the void when a map has just been swapped underneath them.
		local level = Registry.find("LevelService")
		if level and typeof(level.getSurvivorSpawnCFrame) == "function" then
			--[[
				THIS player's place in the line, not how many people are in the
				server.

				It passed the head count, which is the same number for everybody
				spawning at the same moment — so on a map with six spawn points
				laid out around it, an unstaged spawn put every survivor on the
				one pad and let the physics solver push them apart.

				The index into the player list is not stable across a join or a
				leave, and does not need to be: the only thing being asked of it
				is that two people spawning right now land on different pads.
			]]
			local slot = 1
			for index, other in Players:GetPlayers() do
				if other == player then
					slot = index
					break
				end
			end
			local ok, cframe = pcall(function()
				return level:getSurvivorSpawnCFrame(slot)
			end)
			if ok and typeof(cframe) == "CFrame" then
				spawnAt = cframe
			end
		end
	end

	if spawnAt then
		local root = record.root
		--[[ Taken BEFORE the move, not after: an owning client that has already
		     started simulating will not accept a server CFrame, and asking for
		     the body back afterwards does not retroactively make the teleport
		     land. See SPAWN_OWNERSHIP_TIME. ]]
		if root then
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
		end

		-- Beside whoever stands there already. Not in the film of the escape, and EVERY MAN sees to it itself.
		if not record.forFilm and not Rivals.isOn() then
			spawnAt = SpawnApart.beside(spawnAt, player)
		end
		record.forFilm = nil
		character:PivotTo(spawnAt)
		record.spawnCFrame = nil

		if root then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			--[[ And given straight back. On the charTrove so a player who dies or
			     respawns inside the window does not have a stale timer hand
			     ownership of a body they no longer have. ]]
			record.charTrove:add(task.delay(SPAWN_OWNERSHIP_TIME, function()
				--[[ Not while it is anchored. _holdUntilReady owns that case and
				     releases it — see release() there, which hands ownership back
				     itself. Doing it here as well would return a held body to its
				     client mid-hold. ]]
				if root.Parent and not root.Anchored then
					pcall(function()
						root:SetNetworkOwnershipAuto()
					end)
				end
			end))
		end
	end

	-- See clientReady at the top of the file: this is the console fall-through.
	self:_holdUntilReady(player, record)

	humanoid.MaxHealth = S.MaxHealth
	humanoid.BreakJointsOnDeath = false -- GoreService owns what a body does
	-- And only this file says when somebody dies. A script that breaks a neck does not.
	humanoid.RequiresNeck = false
	local gore = Registry.find("GoreService")
	if gore then
		gore:remember(character)
	end
	record.baseJumpPower = humanoid.JumpPower
	record.baseJumpHeight = humanoid.JumpHeight
	record.appliedSpeed = -1

	--[[
		A fresh body is never slowed by whatever the last one walked through.

		SpeedDrag lives on the PLAYER rather than the character, so it survives a
		respawn, a defib and a closet rescue — which is the correct lifetime for a
		thing applied continuously and cleared continuously, and exactly the wrong
		one the moment the thing applying it stops.

		Both ways it can stop are real. A survivor who goes down inside a
		Bacteria Monster's colony leaves the alive roster that clears it, so they
		would come back up still slowed; and a round that ends mid-fight despawns
		the creature, so nothing ever ticks the clear at all.

		Rather than asking every future source to remember its own teardown, the
		service that OWNS walk speed drops the drag whenever it hands out a body.
		Anything still applying one re-applies it on its next tick, which is under
		half a second away.
	]]
	player:SetAttribute(PA.SpeedDrag, nil)

	for _, child in character:GetChildren() do
		stripDefaultHealthScript(child)
	end
	record.charTrove:connect(character.ChildAdded, stripDefaultHealthScript)

	-- The collision group is registered by the bootstrap. If that has not run
	-- (or failed), assigning it throws — and a survivor with default collision is
	-- still a playable survivor, so this must not take the spawn down with it.
	local ok, err = pcall(RigUtil.setCollisionGroup, character, "Survivor")
	if not ok then
		warn(string.format("[SurvivorService] collision group not applied: %s", tostring(err)))
	end

	record.charTrove:connect(humanoid.Died, function()
		-- Anything that killed the Humanoid outside the damage funnel (the void,
		-- a stray script) still has to travel through the death path.
		if record.state ~= STATE.Dead then
			--[[ Except under God (Studio only): a fresh body at a spawn point
			     instead, on the permanent health they had. The void is the one
			     fall here that kills, and a Tank's punch can throw a tester off
			     the map even with damage off.

			     Only when _respawn will really give them that body, because a
			     death refused with no body to follow would leave a dead
			     Humanoid recorded alive. So: a survivor in the round
			     (GOD_RESPAWN_STATES), the record this body belongs to, and
			     nobody _respawn turns away. Not the eliminated, whom
			     Campaign's escape stands back up with no lives left; not
			     somebody who asked to leave; not somebody already gone, who
			     has no body to load. Everyone else dies here as they would
			     without God.

			     And first what kill() would have cleared, which _respawn does
			     not: the pin, so a Charger still alive cannot carry on
			     steering the new body, and anything they were doing for
			     somebody or somebody was doing for them (a revive, a heal). ]]
			if
				godMode()
				and GOD_RESPAWN_STATES[record.state]
				and records[player] == record
				and not record.eliminated
				and player:GetAttribute(Attributes.Player.LeftMatch) ~= true
				and player.Parent == Players
			then
				self:_clearPinFields(record)
				self:_cancelInteraction(record)
				self:_cancelHelp(record)
				local health = math.max(record.health, 1)
				self:_respawn(player, nil, health)
				return
			end
			self:kill(
				player,
				Types.newDamageContext({
					damageType = Enums.DamageType.Environment,
					hitPosition = record.root and record.root.Position or Vector3.zero,
				})
			)
		end
	end)

	self:_applyHumanoid(record)
	self:_refreshUprightState(record)
	self:_publish(record)
end

-- ─── public API ──────────────────────────────────────────────────────────────

--[[
	Spawns a survivor at full strength. A fresh spawn is a fresh life: the incap
	ledger resets, because dying already cost everything it was going to.

	── AND IT IS THE ONLY THING THAT CLEARS THE DEATH LEDGER ───────────────────
	Which is what makes GameConfig's DeathsPerRound mean anything. RoundService
	calls this for every player who has not walked out, once, when a round starts,
	and for a late arrival, who has not had a body in the round at all; every
	other way back into one — a defibrillator, a closet, the breather respawn,
	coming back after a dropped connection — goes through `_respawn` and leaves
	the count alone. A life somebody gave you back is precisely the thing being
	counted.

	StartHealth equals MaxHealth, so this is also the guarantee that a new round
	begins with the whole team upright and full: health, temp health, the incap
	ledger, black-and-white, the death ledger and the rescue queue are all put
	back, whatever state the last round left them in.
]]
function SurvivorService:spawnSurvivor(player: Player)
	--[[ The same door _respawn keeps: somebody who asked to leave is not put
	     back in a body by whichever caller forgot to ask. Every path that should
	     spawn them (picking a mode again) clears the flag first. ]]
	if player:GetAttribute(Attributes.Player.LeftMatch) == true then
		return
	end
	local record = self:_ensureRecord(player)
	if not record then
		return
	end

	self:_cancelInteraction(record)
	self:_cancelHelp(record)
	self:_releaseBody(player)

	record.health = S.StartHealth
	record.tempHealth = 0
	record.tempDecay = S.PillDecayPerSecond
	record.incapHealth = 0
	record.incapCount = 0
	record.blackAndWhite = false
	record.deaths = 0
	record.eliminated = false
	record.adrenalineUntil = 0
	record.stamina = S.MaxStamina
	record.sprintLocked = false
	record.ledgeRemaining = 0
	self:_clearPinFields(record)
	record.tornAt = -math.huge

	local index = table.find(awaitingRescue, player)
	if index then
		table.remove(awaitingRescue, index)
	end

	--[[ Let go of the old body BEFORE the reference to it is dropped.

	     _setState below does release a ledge hold, and here it would be too late:
	     record.root is nil by then, so the release finds nothing to unanchor and
	     an anchored body is left hanging at the lip for the rest of the round.
	     Respawning mid-hang is the case — a round reset under somebody who is
	     still holding on. ]]
	if record.state == STATE.LedgeHanging then
		releaseLedge(record)
	end

	-- Drop the old rig before announcing the new state, so nothing tries to push
	-- health back onto a character that is one line away from being replaced.
	record.charTrove:clean()
	record.character = nil
	record.humanoid = nil
	record.root = nil
	record.bodyDueAt = os.clock() + BODY_OVERDUE

	self:_setState(record, STATE.Healthy)
	self:_publish(record)
	self:_publishProgress(record, 0)
	-- LoadCharacter throws on a player who has left, and nothing above yields.
	if player.Parent == Players then
		loadCharacter(player, record)
	end
end

--[[ Whether a body has been asked for and is still on its way. LoadCharacter takes as long as
     the avatar does, and whoever asks for another meanwhile gets two. ]]
function SurvivorService:isBodyComing(player: Player): boolean
	local record = records[player]
	return record ~= nil
		and record.state ~= STATE.Spectating
		and record.character == nil
		and os.clock() < (record.bodyDueAt or 0)
end

--[[ Where the next LoadCharacter should put this player. Set by whatever owns
     the level, since this service knows nothing about geometry. ]]
function SurvivorService:setSpawnCFrame(player: Player, cframe: CFrame)
	local record = self:_ensureRecord(player)
	if record then
		record.spawnCFrame = cframe
	end
end

function SurvivorService:setReady(player: Player, ready: boolean)
	self:_ensureRecord(player)
	player:SetAttribute(PA.IsReady, ready == true)
end

function SurvivorService:getState(player: Player): string
	local record = records[player]
	return record and record.state or STATE.Spectating
end

--[[
	How many survivors this round is for: everybody with a record that is not
	Spectating. The dead still count, so going down never makes a wave easier;
	whoever walked out to the menu, a late joiner waiting in it, and Versus's
	infected half do not, because none of them is in the fight the horde and the
	bosses are sized against. #Players:GetPlayers() counted all of them, so two
	players left behind by two who went back to the menu fought a four-player
	round, bosses included.
]]
function SurvivorService:getRosterCount(): number
	local count = 0
	for player, record in records do
		if player.Parent == Players and record.state ~= STATE.Spectating then
			count += 1
		end
	end
	return count
end

function SurvivorService:isIncapacitated(player: Player): boolean
	local state = self:getState(player)
	-- Hanging is not a different problem from a teammate's point of view.
	return state == STATE.Incapacitated or state == STATE.LedgeHanging
end

--[[ Out of lives for this round. Asked by anything that would otherwise put
     them back in a body — the breather respawn is the caller that matters, since
     it works off the Dead state alone and announces the return out loud. ]]
function SurvivorService:isEliminated(player: Player): boolean
	local record = records[player]
	-- With neither a body nor a corpse, the lives that are gone are the last round's.
	return record ~= nil and record.eliminated == true and record.state ~= STATE.Spectating
end

function SurvivorService:isAlive(player: Player): boolean
	local state = self:getState(player)
	return state ~= STATE.Dead and state ~= STATE.Spectating
end

function SurvivorService:getEffectiveHealth(player: Player): number
	local record = records[player]
	return record and self:_effective(record) or 0
end

--[[ How much faster this survivor performs heals and revives. Adrenaline's real
     value is not the temp health, it is this. ]]
function SurvivorService:getUseSpeedMultiplier(player: Player): number
	local record = records[player]
	if record and self:_hasAdrenaline(record) then
		return S.AdrenalineUseSpeedBonus
	end
	return 1
end

--[[
	Takes a player out of the running round without taking them off the server.

	What the pause menu's LEAVE MATCH does. They stop being a survivor, their
	body goes, and they are a spectator until the next round spawns them again —
	which is exactly the state a player who joined mid-round is already in, so
	nothing downstream needs a new case for it.

	Deliberately NOT a death. A death is an outcome: it feeds the wipe check as a
	casualty, it is worth a callout, it leaves a body to defib and it counts
	against the team. Someone choosing to stop playing is none of those, and
	scoring it as one would let a player fake a team wipe by quitting.

	The wipe check still ends the round if this was the last one standing — but
	it ends it because the roster is empty, not because anybody was killed.
]]
function SurvivorService:leaveRound(player: Player): boolean
	local record = records[player]
	if not record or record.state == STATE.Spectating then
		return false
	end

	--[[ Any interaction in flight is cancelled first. A player who leaves halfway
	     through reviving a teammate must not leave a revive running against a
	     survivor who is no longer there to finish it. ]]
	-- (The golden gun is the round's, and is put down while there is a body to put it down at.)
	local inventory = Registry.find("InventoryService")
	if inventory then
		inventory:leaveGold(player)
	end
	self:_cancelInteraction(record)
	self:_cancelHelp(record)
	-- And whatever had hold of them has not: a round can end in the middle of a pin.
	self:_clearPinFields(record)

	--[[ And out of the dead queue, which this was the one exit that forgot.

	     spawnSurvivor and _respawn both do it, and _destroyRecord does it for a
	     player who leaves the SERVER — leaving the MATCH was the single door
	     that dropped a survivor to Spectating while their name sat at the head
	     of awaitingRescue. _classify keeps lighting the Rescue prompt while that
	     queue is non-empty, so a teammate holds a closet for the full rescue
	     time, spends it, and rescueFromCloset respawns somebody who is sitting
	     in the main menu. The team paid for a body that walks away again. ]]
	local queued = table.find(awaitingRescue, player)
	if queued then
		table.remove(awaitingRescue, queued)
	end

	if leaveBody(player, record) then
		record.charTrove:clean()
		record.character = nil
		record.humanoid = nil
		record.root = nil
	end
	self:_setState(record, STATE.Spectating)

	--[[ The body goes rather than being left standing. A character with no
	     player behind it is a thing the horde will path to, shoot at and pile on
	     — an unattended lure that the team then has to fight around. One still
	     on its way goes as it arrives: see loadCharacter. ]]
	local character = player.Character
	if character then
		player.Character = nil
		character:Destroy()
	end
	return true
end

function SurvivorService:getAliveSurvivors(): { Player }
	local alive = {}
	for player, record in records do
		if record.state ~= STATE.Dead and record.state ~= STATE.Spectating then
			table.insert(alive, player)
		end
	end
	return alive
end

--[[ Characters of everyone still in the fight, downed included — the Director
     must not drop a horde on top of a survivor just because they are on the
     floor. ]]
function SurvivorService:getSurvivorCharacters(): { Model }
	local characters = {}
	for _, record in records do
		if record.state ~= STATE.Dead and record.state ~= STATE.Spectating then
			local character = record.character
			if character and character.Parent then
				table.insert(characters, character)
			end
		end
	end
	return characters
end

--[[ 0-1 read on how the team is doing, weighted by effective health. Downed and
     dead survivors contribute zero, which is exactly the signal the Director
     wants when it decides whether to leave a medkit in the next room. ]]
--[[
	How healthy the team that is STILL STANDING is, and how many of them are not.

	The fraction counts upright survivors only, and that is a deliberate change
	from counting everybody with a downed player scored as zero. The Director
	reads this as "how much trouble is this team in" and eases off as it falls —
	so the old shape meant that the moment somebody went down, the game got
	easier. That is backwards. Going down is the most dramatic thing that happens
	in a round and the rescue is the drama; answering it with fewer zombies takes
	the teeth out of the one moment the whole design is pointing at.

	So the two facts are now reported separately and the Director decides what
	each one means. Health is about the people who can still shoot. Being down is
	its own thing, and it belongs to the rescue rule rather than to an average.

	`down` counts Incapacitated and Pinned — a survivor in a Hunter's claws needs
	a teammate exactly as much as one bleeding out does — and NOT Dead, because
	nobody is going to rescue those.
]]
function SurvivorService:getTeamHealthFraction(): number
	local total, count = 0, 0
	for _, record in records do
		if self:_isUpright(record) then
			count += 1
			total += math.clamp(self:_effective(record) / S.MaxHealth, 0, 1)
		end
	end
	--[[ Nobody upright is not "a perfectly healthy team", but it is also not a
	     number the Director should be leaning on: with the whole team down there
	     is no fight left to pace. 1 keeps it out of the way and lets the rescue
	     rule — which knows how many are down — own the decision. ]]
	if count == 0 then
		return 1
	end
	return total / count
end

--[[
	The WHOLE roster's health, with a downed survivor scored as zero.

	The other reading of the same question, and both are wanted — by different
	callers, for different decisions.

	`getTeamHealthFraction` above asks "how much fight has this team got left",
	which is about the people who can still shoot, and it is what the Director
	paces on. This asks "how badly does this team need supplies", which is not
	the same thing at all: somebody on the floor is coming back up on a sliver of
	health and black-and-white, and they will want a kit more than anyone still
	standing. ItemPlacer reads this one.

	Dead survivors are counted as zero too, and stay counted: a defibrillator is
	exactly the supply that team needs.
]]
function SurvivorService:getRosterHealthFraction(): number
	local total, count = 0, 0
	for _, record in records do
		if record.state ~= STATE.Spectating then
			count += 1
			if record.state ~= STATE.Dead then
				total += math.clamp(self:_effective(record) / S.MaxHealth, 0, 1)
			end
		end
	end
	if count == 0 then
		return 1
	end
	return total / count
end

--[[ How many survivors are waiting on a teammate, and how many are still up to
     go and get them. Both, because the Director's answer depends on the ratio:
     one down out of four is a rescue, three down out of four is a wipe in
     progress and grinding it out is not fun for anybody. ]]
function SurvivorService:getRescueCounts(): (number, number)
	local down, upright = 0, 0
	for _, record in records do
		if self:_isUpright(record) then
			upright += 1
		elseif record.state == STATE.Incapacitated or record.state == STATE.Pinned then
			down += 1
		end
	end
	return down, upright
end

--[[
	The only way a survivor loses health.

	`amount` arrives already scaled by region and falloff from DamageService.
	Friendly fire is scaled HERE, once — see the guard flag — because the melee
	multiplier is zero and a zero must block the hit outright rather than deliver
	a damage-free flinch to a teammate.
]]
function SurvivorService:damage(player: Player, amount: number, ctx): any
	local record = records[player]
	if not record then
		return Types.blockedResult(0)
	end
	if record.state == STATE.Dead or record.state == STATE.Spectating then
		return Types.blockedResult(0)
	end
	-- God (Studio only; see godMode): nothing gets through, downed or standing.
	if godMode() then
		return Types.blockedResult(self:_effective(record))
	end
	--[[ EVERY MAN FOR THEMSELVES: nothing hurts whoever is only just back, until they have looked
	     round, nor anybody once the round has its winner. The horde is loose until the next one. ]]
	if
		Rivals.isOn()
		and (
			player:GetAttribute(PA.Safe) == true
			or (tonumber(Workspace:GetAttribute(Attributes.Game.RivalsWinner)) or 0) ~= 0
		)
	then
		return Types.blockedResult(self:_effective(record))
	end
	--[[ Nobody is hurt while Campaign's escape plays, from the hold that stands
	     the team up to the round's end. The horde is gone by then and every
	     boarder is held still where they stood, so an acid pool or a fire
	     still burning under one would down them mid-run in the cutscene, or
	     kill them with the flight half flown. Asked through the Registry and
	     guarded, as the shield is below; false in every other mode. ]]
	local campaign = Registry.find("CampaignService")
	if campaign and typeof(campaign.isCutscene) == "function" then
		local ok, cutscene = pcall(campaign.isCutscene, campaign)
		if ok and cutscene == true then
			return Types.blockedResult(self:_effective(record))
		end
	end

	ctx = ctx or Types.newDamageContext()
	amount = tonumber(amount) or 0
	if amount <= 0 then
		return Types.blockedResult(self:_effective(record))
	end

	--[[
		Friendly fire is scaled here and only here. `friendlyFireApplied` is the
		opt-out for a caller that already scaled: set it and this leaves the
		number alone. Note this function READS the flag and never writes it — one
		DamageContext is commonly shared by all ten pellets of a shotgun blast,
		and a flag written on pellet one would let pellets two through ten through
		at full strength.
	]]
	if ctx.isFriendlyFire and not ctx.friendlyFireApplied then
		local multiplier = ctx.damageType == Enums.DamageType.Melee and S.FriendlyFireMeleeMultiplier
			or S.FriendlyFireMultiplier
		-- Melee never touches a teammate. That is not a rounding decision: melee
		-- is the answer to a crowd, and it has to stay usable in a doorway.
		if multiplier <= 0 then
			return Types.blockedResult(self:_effective(record))
		end
		amount *= multiplier
	end

	--[[
		The SHIELD ability, and it is the only thing this file knows about
		abilities.

		After friendly fire is scaled and before anything is applied, because a
		shield should eat the number that was actually going to land rather than
		the one before the rules were applied to it. AbilityService returns the
		REMAINDER — a shield with ten points left against a forty-point swing
		takes ten and lets thirty through — so a hit that is fully absorbed comes
		back as zero and stops here.

		Asked through the Registry and guarded, so a server whose ability service
		failed to boot still takes damage normally rather than becoming
		invulnerable, which is the failure mode that would be least obvious and
		most damaging.
	]]
	local abilities = Registry.find("AbilityService")
	if abilities and typeof(abilities.absorb) == "function" then
		local ok, remaining = pcall(abilities.absorb, abilities, player, amount)
		if ok and typeof(remaining) == "number" then
			amount = remaining
		end
	end
	if amount <= 0 then
		return Types.blockedResult(self:_effective(record))
	end

	--[[ Being hit interrupts anything anyone is holding on you, or you on them. A special's hit
	     and a boss's throw away what was done of it. Anybody else's only makes a revive stand
	     still for a moment. ]]
	local by = if ctx.attackerModel then ctx.attackerModel:GetAttribute(Attributes.Infected.Kind) else nil
	local attacker = if typeof(by) == "string" then InfectedConfig.get(by) else nil
	if attacker and (attacker.isSpecial or attacker.isBoss) then
		self:_breakInteractionsInvolving(player)
	else
		self:_shakeInteractionsInvolving(player)
	end
	if by == Enums.Infected.Common and record.state == STATE.Incapacitated then
		amount *= S.IncapClawScale
	end

	local dealt, killed, overkill = 0, false, 0

	if record.state == STATE.Incapacitated or record.state == STATE.LedgeHanging then
		-- Down or hanging, the incap pool is the only health there is.
		dealt = math.min(amount, record.incapHealth)
		overkill = amount - dealt
		record.incapHealth -= dealt
		if record.incapHealth <= 0 then
			record.incapHealth = 0
			self:kill(player, ctx)
			killed = true
		end
	else
		local before = self:_effective(record)
		dealt = math.min(amount, before)
		overkill = amount - dealt

		-- White health is a real buffer and burns first, exactly like L4D.
		local fromTemp = math.min(record.tempHealth, amount)
		record.tempHealth -= fromTemp
		record.health = math.max(record.health - (amount - fromTemp), 0)

		if record.health <= 0 then
			self:incapacitate(player, ctx)
			killed = record.state == STATE.Dead
		else
			self:_refreshUprightState(record)
			self:_applyHumanoid(record)
		end
	end

	self:_publish(record)

	-- DamageTaken belongs to DamageService, which is the only way into this
	-- function and which resolves the source from the attacker's own root rather
	-- than by walking back up the shot line. Firing it here as well drew the
	-- damage arrow twice, at two different places, and doubled the screen blood.

	if not killed and dealt > 0 then
		playAt(AudioConfig.Survivor.Hurt, record.root)
	end

	self.damaged:fire(player, dealt, ctx)

	local remaining = record.state == STATE.Incapacitated and record.incapHealth or self:_effective(record)
	return {
		dealt = dealt,
		blocked = false,
		killed = killed,
		overkill = overkill,
		-- GoreService, via the damage funnel, decides what a survivor's body does.
		goreLevel = Enums.GoreLevel.None,
		severedPart = nil,
		remainingHealth = remaining,
	}
end

--[[
	Adds health. `temporary` puts it in the white buffer, which decays; permanent
	health does not. Total is capped, so a black-and-white survivor can be topped
	up to BlackAndWhiteHealth and no further no matter what they drink.

	Returns what really went in, 0 for nothing. `healer` is the player whose doing it was,
	when it was one: health to keep, put into somebody else, is counted for them.
]]
function SurvivorService:heal(player: Player, amount: number, temporary: boolean, healer: Player?): number
	local record = records[player]
	if not record or amount <= 0 then
		return 0
	end
	-- Health only goes into someone who is on their feet. A downed survivor's
	-- number is the incap pool, and the only thing that changes it is a revive.
	if not self:_isUpright(record) then
		return 0
	end

	local room = math.max(self:_cap(record) - self:_effective(record), 0)
	local granted = math.min(amount, room)
	if granted <= 0 then
		return 0
	end

	if temporary then
		record.tempHealth += granted
	else
		record.health += granted
	end

	self:_refreshUprightState(record)
	self:_applyHumanoid(record)
	self:_publish(record)
	if healer and healer ~= player and not temporary then
		self.healedOther:fire(healer, player, granted)
	end
	return granted
end

--[[
	A medkit. Heals a percentage of what is MISSING, so it is worth most to the
	player who is worst off — the L4D rule that stops the healthiest survivor from
	hoarding the kit. It also wipes the incap ledger, which is the only way back
	from black and white.
]]
--[[
	Covers a survivor in bile for `seconds`.

	Deals no damage and never will. The threat a Boomer poses is that you cannot
	see and the horde is walking at you; a health bar ticking down alongside that
	reads as the real danger when it is not, and a player who takes damage from
	bile learns to fear the wrong half of it.

	Stacking EXTENDS rather than adds. Two Boomers bursting on the same survivor
	is already the worst thing that can happen to them, and summing the timers
	would take a bad moment and turn it into thirty seconds of nothing to do.

	The stamp is absolute server time so the client can render a smooth fade off
	one value, the same way the wave clock works.
]]
function SurvivorService:applyBile(player: Player, seconds: number): boolean
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player.Parent then
		return false
	end
	if typeof(seconds) ~= "number" or seconds <= 0 then
		return false
	end
	-- A dead or spectating survivor cannot be biled: there is no screen to cover.
	local state = self:getState(player)
	if state == STATE.Dead or state == STATE.Spectating then
		return false
	end

	local now = workspace:GetServerTimeNow()
	local current = tonumber(Attributes.get(player, PA.BiledUntil, 0)) or 0
	local until_ = math.max(current, now + seconds)
	Attributes.set(player, PA.BiledUntil, until_)

	--[[
		AND THE SCREEN, which is the whole of what bile does.

		This attribute is the state — it is what `isBiled` answers off and what
		the Director reads as a team in trouble — but no client watches it. The
		green wash is drawn by OverlayController off the ScreenEffect remote, and
		nothing here was sending it, so a Boomer bursting on somebody set a flag
		that only the server ever looked at. The player saw nothing. The one
		sender in the game was a thrown item, which is how the effect looked
		fine in testing and the Boomer's entire threat did not exist.

		The duration is the coating's REMAINING time rather than a fixed fade, so
		the two halves end together: `until_` is already the extended stamp, so a
		second Boomer bursting on the same survivor pushes the screen out to the
		same instant it pushes the flag, instead of leaving them lit for a
		fixed twelve seconds that agrees with neither.
	]]
	Remotes.Event.ScreenEffect:FireClient(player, {
		effect = "Bile",
		duration = until_ - now,
		intensity = 1,
	})
	return true
end

--[[
	Smoke in the eyes, for as long as they stand in it.

	Bile's smaller, quieter cousin, and deliberately built the other way round.
	Bile is a STATE: it lasts a fixed time, it survives walking away from where
	it happened, it has an attribute the Director reads as a team in trouble, and
	the horde comes. This is none of that. It is a place — a dead Tongue's cloud
	— and the only thing that decides whether you have it is whether you are
	standing in one right now.

	So there is no attribute and no flag. The cloud tops this up four times a
	second while a body is inside it and stops the moment they leave, and half a
	second later the screen is clear. The counter is "move", which is the counter
	a cloud should have, and a state nobody can read is a state nothing can drift
	out of sync with.

	Refused for the dead and the spectating for the same reason bile is: there is
	no screen to fog.
]]
function SurvivorService:applySmoke(player: Player, seconds: number): boolean
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player.Parent then
		return false
	end
	if typeof(seconds) ~= "number" or seconds <= 0 then
		return false
	end
	local state = self:getState(player)
	if state == STATE.Dead or state == STATE.Spectating then
		return false
	end

	Remotes.Event.ScreenEffect:FireClient(player, {
		effect = "Smoke",
		duration = seconds,
		intensity = 1,
	})
	return true
end

--[[ True while a survivor is still covered. For anything that wants to know
     rather than to change it — the Director reads it as a team in trouble. ]]
function SurvivorService:isBiled(player: Player): boolean
	local until_ = tonumber(Attributes.get(player, PA.BiledUntil, 0)) or 0
	return until_ > workspace:GetServerTimeNow()
end

--[[ Whether a medkit would do anything for this survivor: missing PERMANENT
     health, or a down on the ledger, or black and white. Permanent rather than
     effective, because a medkit turns temp health into the real thing — 40
     permanent plus 60 temp reads full and is not. A kit used on somebody who
     needs none of it used to be spent for nothing. ]]
function SurvivorService:wantsMedkit(player: Player): boolean
	local record = records[player]
	if not record or not self:_isUpright(record) then
		return false
	end
	return record.health < S.MaxHealth or record.incapCount > 0 or record.blackAndWhite == true
end

function SurvivorService:applyMedkitHeal(player: Player): boolean
	local record = records[player]
	if not record or not self:wantsMedkit(player) then
		return false
	end

	local cap = S.MaxHealth
	local missing = math.max(cap - record.health, 0)
	record.health = math.min(record.health + missing * S.MedkitHealPercent, cap)
	--[[ Total is capped, here as in heal(). Without this, 20 permanent plus 50
	     temp from pills became 84 plus 50 after the kit: 134 health. ]]
	record.tempHealth = math.min(record.tempHealth, math.max(cap - record.health, 0))

	record.incapCount = 0
	record.blackAndWhite = false

	self:_refreshUprightState(record)
	self:_applyHumanoid(record)
	self:_publish(record)
	playAt(AudioConfig.Survivor.HealSelf, record.root)
	return true
end

--[[
	Pills or adrenaline. Pills are a big buffer on a slow clock; adrenaline is a
	smaller one on a fast clock that also makes you quicker at everything — which
	is what actually saves the run.
]]
function SurvivorService:applyPills(player: Player, itemId: string): boolean
	local record = records[player]
	if not record or not self:_isUpright(record) then
		return false
	end

	if itemId == Enums.PillItem.Adrenaline then
		record.adrenalineUntil = os.clock() + S.AdrenalineDuration
		-- The most recent item sets the drain rate for the whole buffer; two
		-- separate decay clocks on one bar is a HUD nobody can read.
		record.tempDecay = S.AdrenalineDecayPerSecond
		self:heal(player, S.AdrenalineHealth, true)
		record.stamina = S.MaxStamina
		record.sprintLocked = false
		Remotes.Event.ScreenEffect:FireClient(player, {
			effect = "Adrenaline",
			duration = S.AdrenalineDuration,
			intensity = 1,
		})
		--[[ Its own cue, and it travels further than the pills. A teammate who
		     hears a shot go in has learned that somebody is about to move — which
		     is worth knowing, and is not what a pill bottle means. ]]
		playAt(AudioConfig.Survivor.AdrenalineUse, record.root)
		return true
	elseif itemId == Enums.PillItem.PainPills then
		--[[
			Refused when there is nowhere to put it, so the bottle is not spent.

			Temporary health is clamped to the same ceiling as real health, so a
			survivor at full gets granted nothing — and this used to return true
			anyway. InventoryService reads that as a successful use: the slot is
			cleared, the spawn point starts refilling and the pills are gone. A
			player at 100 health swallowed a bottle, heard the rattle, watched no
			number change and had nothing left to swallow later. "Pain pills do
			nothing" is that, and it is the worst version of it, because the
			single most valuable moment to be holding pills is before you take
			damage rather than after.

			Adrenaline is deliberately NOT refused the same way. Its health is
			the least interesting thing it gives you — the speed, the stamina and
			the use-rate are the item — so taking one at full health is a
			legitimate decision. Pills at full health are only ever a mistake.
		]]
		if self:_effective(record) >= self:_cap(record) then
			Remotes.Event.Notice:FireClient(player, {
				text = "ALREADY AT FULL HEALTH",
				tone = "Warn",
				no = true,
			})
			return false
		end
		record.tempDecay = S.PillDecayPerSecond
		self:heal(player, S.PillHealth, true)
		playAt(AudioConfig.Survivor.PillsUse, record.root)
		return true
	end

	return false
end

--[[
	Going down. The escalation lives here and nowhere else:
	  down 1  -> incapacitated
	  down 2  -> incapacitated, and you come back black and white
	  down 3  -> you do not come back
]]
function SurvivorService:incapacitate(player: Player, ctx)
	local record = records[player]
	if not record then
		return
	end
	if record.state == STATE.Incapacitated or record.state == STATE.Dead then
		return
	end

	ctx = ctx or Types.newDamageContext()

	--[[ Nobody goes down in EVERY MAN FOR THEMSELVES: there is nobody to pick them up. They
	     are dead at once, and that is one of their lives. ]]
	if Rivals.isOn() or record.incapCount >= S.MaxIncapsBeforeDeath then
		self:kill(player, ctx)
		return
	end

	record.incapCount += 1
	if record.incapCount >= S.MaxIncapsBeforeDeath then
		-- Flagged now, felt on stand-up: from here a single down is fatal.
		record.blackAndWhite = true
	end

	record.health = 0
	record.tempHealth = 0
	record.incapHealth = S.IncapHealth
	record.ledgeRemaining = 0
	record.adrenalineUntil = 0

	self:_clearPinFields(record)
	self:_cancelInteraction(record, true)
	self:_cancelHelp(record)

	self:_setState(record, STATE.Incapacitated)
	self:_publish(record)

	local inventory = Registry.find("InventoryService")
	if inventory then
		inventory:setIncapacitated(player, true)
	end

	playAt(AudioConfig.Survivor.Incap, record.root)
	self:_callWally(record)
end

--[[
	Somebody alone has gone down, or hangs: Wally gets them up, if he still can (WallyConfig.Alone).

	Alone at the moment of the fall, and by nobody's word but this service's own count. Whoever
	loses a friend while lying there does not get him, and whoever gets one keeps him.

	The time is counted as every hold's is, in the steps of the one loop, and stands still in a
	pause: what a paused player looks at must not get up behind the menu into a horde that
	has not moved. A claw does not hold him up, as it does a friend, because nobody is there
	to keep the claws off; being torn up on the floor still ends it.
]]
function SurvivorService:_callWally(record)
	local wally = Registry.find("WallyService")
	if
		not wally
		or record.wally
		or not record.root
		or self:getRosterCount() ~= 1
		or not self:_mayBeHelped(record)
		or not wally:mayHelp()
	then
		return
	end
	record.wally = { elapsed = 0, paused = false }
	self:_publishHelp(record, WallyConfig.Alone.HelperId, WallyConfig.Alone.Seconds)
	wally:beginHelp(record.ledgeRecovery or record.root.Position, record.root.CFrame.RightVector)
end

-- On the floor or hanging: what a friend's hands are for.
function SurvivorService:_mayBeHelped(record): boolean
	return record.state == STATE.Incapacitated or record.state == STATE.LedgeHanging
end

function SurvivorService:_endWally(record)
	if not record.wally then
		return
	end
	record.wally = nil
	self:_publishProgress(record, 0)
	self:_publishHelp(record)
	local wally = Registry.find("WallyService")
	if wally then
		wally:endHelp()
	end
end

function SurvivorService:_stepWally(record, dt: number)
	local help, wally = record.wally, Registry.find("WallyService")
	-- A round that ends in the middle of it has ended.
	if not wally or not roundRunning() or not self:_mayBeHelped(record) then
		self:_endWally(record)
		return
	end
	local seconds = WallyConfig.Alone.Seconds
	local paused = Workspace:GetAttribute(Attributes.Game.Paused) == true
	if paused ~= help.paused then
		help.paused = paused
		-- The screens count down to a moment, so in a pause that moment is put a long way off.
		local now = Workspace:GetServerTimeNow()
		local heldUntil = if paused then now + PAUSE_IS_LONG else 0
		record.player:SetAttribute(PA.HelpHeldUntil, heldUntil)
		record.player:SetAttribute(PA.HelpEndsAt, math.max(now, heldUntil) + seconds - help.elapsed)
	end
	if paused then
		return
	end
	help.elapsed += dt
	local share = math.clamp(help.elapsed / seconds, 0, 1)
	self:_publishProgress(record, share)
	wally:stepHelp(share)
	if share >= 1 then
		self:revive(record.player, nil)
		wally:gotUp(if record.root then record.root.Position else nil)
	end
end

--[[
	Hanging off a ledge: a countdown, a slow drain, and a teammate who has to
	stop shooting to pull you up. Letting go spends one of your lives.

	`pose` and `recovery` come from LedgeService, which owns the geometry — where
	the lip is and where the solid ground behind it is. Both are optional so a
	caller with no opinion (a scripted moment, a test) still gets the state; the
	body simply is not moved, and _setState still puts it back on the way out.
]]
function SurvivorService:ledgeHang(player: Player, pose: CFrame?, recovery: Vector3?)
	local record = records[player]
	if not record or not self:_isUpright(record) or Rivals.isOn() then
		return
	end
	--[[ God (Studio only; see godMode): stood straight back on the lip, where
	     a pull-up would have put them, instead of left hanging. A hang is a
	     clock that ends in a down, and a survivor hanging is not upright, so
	     one on their own would lose the round to the wipe check seconds after
	     the catch. Nothing changes state and nothing is said, and the catch's
	     own grace stops a second catch.

	     The body is TAKEN before it is moved, and handed back a moment later,
	     the way _onCharacterAdded and Support.launch move a body: it is
	     mid-fall and its owner's client is simulating it, and a CFrame set on
	     the server alone moves it for everybody but that client (see
	     SPAWN_OWNERSHIP_TIME), which would keep falling past the lip into the
	     drop the ledge exists to save it from. releaseLedge hands it straight
	     back in the same frame, so it is not used here. ]]
	if godMode() then
		local root = record.root
		if root and root.Parent and recovery then
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.CFrame = CFrame.new(recovery) * (if pose then pose.Rotation else CFrame.identity)
			local watch = Registry.find("MoveWatch")
			if watch then
				watch:excuse(player, SPAWN_OWNERSHIP_TIME + 1, "stood back on the ledge")
			end
			record.charTrove:add(task.delay(SPAWN_OWNERSHIP_TIME, function()
				if root.Parent and not root.Anchored then
					pcall(function()
						root:SetNetworkOwnershipAuto()
					end)
				end
			end))
		end
		return
	end

	self:_clearPinFields(record)
	self:_cancelInteraction(record, true)
	self:_cancelHelp(record)

	record.ledgeRemaining = S.LedgeHangTime
	record.incapHealth = S.IncapHealth
	record.ledgePose = pose
	record.ledgeRecovery = recovery
	--[[ Before the state change, so the body is already still by the time
	     _applyHumanoid and every client see it hanging. ]]
	holdAtLedge(record)
	self:_setState(record, STATE.LedgeHanging)
	self:_publish(record)
	self:_callWally(record)
end

--[[ Standing back up. Most of what a survivor comes up with is TEMP health, so a
     revive buys the team a minute rather than a reset: that clock is the point.

     ReviveOwnHealth of it is theirs and stays when the clock has run out. damage()
     puts a survivor down when they have none of their own left, whatever they have
     been lent, so on a loan alone the first scratch did it. ]]
function SurvivorService:revive(player: Player, rescuer: Player?)
	local record = records[player]
	if not record then
		return
	end
	if record.state ~= STATE.Incapacitated and record.state ~= STATE.LedgeHanging then
		return
	end

	local fromLedge = record.state == STATE.LedgeHanging
	record.incapHealth = 0
	record.ledgeRemaining = 0
	if fromLedge then
		--[[ A pull-up is not a down. ledgeHang leaves health and temp health
		     alone because the hang drains its own pool, and letting go is what
		     costs a life; being pulled up in time is the good ending. This used
		     to share the incap path below and stood the survivor up on 30
		     decaying temp health whatever they had grabbed the lip with. The
		     state is put back to upright here, and _refreshUprightState below
		     decides Healthy or Hurt from the health they kept. ]]
		self:_setState(record, STATE.Healthy)
	else
		--[[ A hair under ReviveHealth, which is HurtThreshold as well: the loan starts to
		     drain at once, and exactly on the line they were well for one frame and hurt again
		     the next, with their breathing stopped and started and every screen told twice. ]]
		record.health = S.ReviveOwnHealth
		record.tempHealth = S.ReviveHealth - S.ReviveOwnHealth - 0.01
		-- Revive health drains at the standard white-health rate; it is a loan.
		record.tempDecay = S.PillDecayPerSecond
		self:_setState(record, STATE.Hurt)
	end

	local inventory = Registry.find("InventoryService")
	if inventory then
		inventory:setIncapacitated(player, false)
	end

	self:_cancelHelp(record)
	self:_publishProgress(record, 0)
	self:_refreshUprightState(record)
	self:_applyHumanoid(record)
	self:_publish(record)

	playAt(AudioConfig.Survivor.Revived, record.root)

	-- revive() is also called directly (a scripted rescue, a debug command), so
	-- the rescuer's own hold is tidied up here rather than only on completion.
	if rescuer then
		local helperRecord = records[rescuer]
		if helperRecord then
			self:_cancelInteraction(helperRecord)
			if not fromLedge then
				self:heal(rescuer, S.RescuerHealth, true)
			end
		end
	end

	-- Last, once the record is fully consistent: a listener that reads state off
	-- this player must not see it halfway between down and standing.
	self:_announceRescue(player, rescuer, if fromLedge then "Ledge" else "Revive")
end

-- What this player's round is worth so far, by the one sum there is for it.
local function roundXp(player: Player): number
	local stats = Registry.find("StatsService")
	-- Not for somebody who has left while their defibrillator did its work: asking would make them a row.
	if not stats or typeof(stats.get) ~= "function" or player.Parent ~= Players then
		return 0
	end
	return ProgressionConfig.fieldXp(stats:get(player))
end

--[[
	A rescue, counted, paid, and said to the two people in it: the rescuer's screen
	stamps SAVED over the name of whoever they got up and what it was worth, and the
	rescued one's says who did it (LifelineController, through Remotes.Rescued).

	Only for a rescue a PLAYER finished. revive() and defibrillate() are both
	reached with nobody on the other end too — RoundService standing the downed
	back up at a breather, a debug command — and a credit with no name on it is
	not a credit. Only to those two, because no other screen draws it, and
	never to somebody who has already left the server and has no screen at all.

	The XP is what StatsService's count really added to the rescuer's round, which is
	why it is measured and not looked up: a ledge pulled twice in a minute adds
	nothing, and the stamp must not say it did. The Dollars follow it, so that nothing
	is ever paid for what is not counted. `again` is a special they were got away from
	before: said, and worth nothing.
]]
function SurvivorService:_announceRescue(
	player: Player,
	rescuer: Player?,
	how: string,
	kind: string?,
	again: boolean?
)
	if typeof(rescuer) ~= "Instance" or not rescuer:IsA("Player") or rescuer == player then
		return
	end
	local xp, dollars = 0, 0
	if not again then
		local before = roundXp(rescuer)
		self.saved:fire(rescuer, player, how, kind)
		-- (Once the round is over its card is out, and nothing that is done after it is counted or paid, as with a kill.)
		local round = Registry.find("RoundService")
		if not round or round:isRunning() then
			xp = roundXp(rescuer) - before
		end
		local economy = if xp > 0 then Registry.find("EconomyService") else nil
		if economy and typeof(economy.payRescue) == "function" then
			dollars = economy:payRescue(rescuer, player)
		end
	end
	local payload = { player = player, rescuer = rescuer, how = how, kind = kind, xp = xp, dollars = dollars }
	if player.Parent == Players then
		Remotes.Event.Rescued:FireClient(player, payload)
	end
	if rescuer.Parent == Players then
		Remotes.Event.Rescued:FireClient(rescuer, payload)
	end
end

--[[ Death. The body stays: it is a defib target, and a team that can see where
     their friend fell behaves differently from one that cannot. ]]
function SurvivorService:kill(player: Player, ctx)
	local record = records[player]
	if not record or record.state == STATE.Dead then
		return
	end
	ctx = ctx or Types.newDamageContext()

	record.health = 0
	record.tempHealth = 0
	record.incapHealth = 0
	record.ledgeRemaining = 0
	record.adrenalineUntil = 0

	self:_clearPinFields(record)
	self:_cancelInteraction(record, true)
	self:_cancelHelp(record)

	self:_setState(record, STATE.Dead)
	self:_publishProgress(record, 0)
	self:_publish(record)

	local character = record.character
	-- Not in EVERY MAN FOR THEMSELVES, where nobody brings anybody back.
	if character and character.Parent and not Rivals.isOn() then
		bodies[character] = player
		CollectionService:AddTag(character, BODY_TAG)
	end

	--[[
		THE ROUND'S DEATH LEDGER.

		Counted here rather than anywhere else because this is the one door every
		death goes through — the damage funnel, the void, a stray script that
		killed a Humanoid, all of it arrives at kill(). See GameConfig's
		DeathsPerRound for what the number is for.

		Eliminated means no way back: not queued for a closet, and defibrillate
		refuses. The body STAYS, deliberately — the team can see where they fell,
		which is the reason a death leaves one at all — but nothing will bring it
		up, and _classify stops offering a defib on it so nobody spends one
		finding that out.
	]]
	record.deaths += 1
	if
		record.deaths >= S.DeathsPerRound
		-- Once the light is on its last step a death is final, whoever has lives left.
		or (Rivals.isOn() and Workspace:GetAttribute(Attributes.Game.LightLast) == true)
	then
		record.eliminated = true
	end
	--[[ Published again for the ledger. The publish above ran before it, and a
	     bleed-out or Humanoid.Died death has no later damage() publish to carry
	     it, so FL_Deaths and FL_Eliminated never reached anyone: the spectate
	     card never said OUT. Same frame, so it replicates with the state. ]]
	self:_publish(record)

	if
		GameConfig.RespawnClosetsEnabled
		and not record.eliminated
		and not Rivals.isOn()
		and not table.find(awaitingRescue, player)
	then
		table.insert(awaitingRescue, player)
	end

	playAt(AudioConfig.Survivor.Death, record.root)

	local killerName = ""
	if ctx.attacker then
		killerName = ctx.attacker.Name
	elseif ctx.attackerModel then
		killerName = ctx.attackerModel:GetAttribute(Attributes.Infected.Kind) or ctx.attackerModel.Name
	end
	Remotes.Event.KillFeed:FireAllClients({
		killer = killerName,
		victim = player.Name,
		weaponId = ctx.weaponId or "",
		headshot = ctx.region == Enums.HitRegion.Head,
	})

	self.died:fire(player, ctx)
end

--[[
	Pinned by a Hunter, Smoker or Charger. A pinned survivor cannot move or turn,
	and that is the entire threat — so the counter has to be reliable. The pin is
	released by clearPinned (shove, damage, the special dying) and, as a backstop,
	by the heartbeat the moment the pinning model stops being alive. A pin the
	team cannot answer is a bug, not difficulty.
]]
function SurvivorService:setPinned(player: Player, by: Model?, kind: string?)
	local record = records[player]
	if not record then
		return false
	end
	if by == nil then
		self:clearPinned(player)
		return true
	end
	if not self:_isUpright(record) then
		return false
	end

	record.pinnedBy = by
	record.pinnedKind = kind or by:GetAttribute(Attributes.Infected.Kind) or ""
	self:_cancelInteraction(record, true)
	self:_setState(record, STATE.Pinned)
	self:_publish(record)
	return true
end

--[[
	Forgets the pin without touching state. Used by the paths that are about to
	set a state of their own, so the client never sees a one-frame flash of
	"standing" between being pinned and going down.

	Also the one place a pinned body is guaranteed to get its own physics back.
	Two specials take network ownership of their victim's root to move them — a
	Charger to carry, a Tongue to reel — and each hands it back on its own way
	out. That is correct and it is not enough: a special DESPAWNED rather than
	killed never runs onDeath, so its hand-back never happens, and the survivor
	spends the rest of the round server-simulated and laggy for no visible
	reason. Every pin ends here, including that one (the heartbeat drops a pin
	whose owner has gone), so this is the same argument releaseLedge makes above
	— one place that can let the body go without something having to remember to.

	Idempotent: handing an already-auto root back to auto costs nothing, so the
	specials keep their own release paths and this is only ever the backstop. The
	pcall is load-bearing rather than superstition — killing a survivor who is
	ledge-hanging reaches here while their root is still anchored, and Roblox
	refuses auto ownership on an anchored part. releaseLedge unanchors and hands
	it back a moment later, so the refusal is the correct outcome, not a failure.
]]
function SurvivorService:_clearPinFields(record)
	if record.pinnedBy ~= nil then
		record.letGoAt = os.clock()
	end
	record.pinnedBy = nil
	record.pinnedKind = ""
	table.clear(record.taps)
	self:_publishTear(record, 0)

	local root = record.root
	if root and root.Parent then
		pcall(function()
			root:SetNetworkOwnershipAuto()
		end)
	end
end

function SurvivorService:clearPinned(player: Player)
	local record = records[player]
	if not record or (record.pinnedBy == nil and record.pinnedKind == "") then
		return
	end

	self:_clearPinFields(record)
	if record.state == STATE.Pinned then
		local hurt = self:_effective(record) < S.HurtThreshold
		self:_setState(record, hurt and STATE.Hurt or STATE.Healthy)
	end
	self:_applyHumanoid(record)
	self:_publish(record)
end

function SurvivorService:getPinnedBy(player: Player): Model?
	local record = records[player]
	return record and record.pinnedBy or nil
end

-- Whether something has hold of them, or had until `within` seconds ago.
function SurvivorService:wasHeld(player: Player, within: number): boolean
	local record = records[player]
	return record ~= nil and (record.pinnedBy ~= nil or os.clock() - record.letGoAt < within)
end

-- The same of anybody at all.
function SurvivorService:isAnybodyHeld(within: number): boolean
	for player in records do
		if self:wasHeld(player, within) then
			return true
		end
	end
	return false
end

-- Whom this special has hold of, or nil.
function SurvivorService:heldBy(model: Model): Player?
	for player, record in records do
		if record.pinnedBy == model then
			return player
		end
	end
	return nil
end

--[[
	A pinned survivor is free because `rescuer` shoved or killed what had hold of them.
	Asked once the pin is off (MeleeService's shove, InfectedService's death), and nothing
	unless it left them on their feet. Each special is worth it once: shoved off, back on
	and shoved off again is still a rescue, and says so, but it is not another one.
]]
function SurvivorService:creditFree(player: Player, rescuer: Player?, by: Model)
	local record = records[player]
	if not record or not rescuer or rescuer == player or not self:_isUpright(record) then
		return
	end
	-- Whoever shoves a special off a rival did it for himself.
	if Rivals.isOn() then
		return
	end
	local again = freedFrom[by] == true
	freedFrom[by] = true
	local kind = by:GetAttribute(Attributes.Infected.Kind)
	self:_announceRescue(player, rescuer, "Free", if typeof(kind) == "string" then kind else nil, again)
end

--[[ Whether this survivor could tear themselves free just now: something has them, nobody
     on the team is on their feet to come, and it was not done a moment ago. Not in Versus,
     where what has them is a player, nor in EVERY MAN FOR THEMSELVES, where nobody ever
     comes and a pin is meant to be the end of it. ]]
function SurvivorService:_canTear(record, now: number): boolean
	-- (Sooner for somebody who plays alone, and it costs them less: GameModeConfig.Alone, TearAgain and TearCost.)
	local again = if self:getRosterCount() == 1 then GameModeConfig.Alone.TearAgain else S.TearFreeAgain
	if
		record.state ~= STATE.Pinned
		or now < record.tornAt + again
		or Rivals.isOn()
		or Workspace:GetAttribute(Attributes.Game.Mode) == GameModeConfig.Modes.Versus
	then
		return false
	end
	for _, other in records do
		if self:_isUpright(other) then
			return false
		end
	end
	return true
end

--[[ How many more taps it takes, kept true while something has them. Taps that came too long
     ago to count drop out, and the number goes back up. ]]
function SurvivorService:_stepTear(record, now: number)
	local left = 0
	if self:_canTear(record, now) then
		while record.taps[1] and now - record.taps[1] > S.TearFreeWithin do
			table.remove(record.taps, 1)
		end
		left = S.TearFreeTaps - #record.taps
	else
		table.clear(record.taps)
	end
	self:_publishTear(record, left)
end

--[[
	One tap on SHOVE by somebody who is held. Returns the special the last of them tears them
	away from, for MeleeService to throw off, and nil for every tap before it and wherever it
	cannot be done. What it costs comes off the loan first, and never the last point of their
	own: torn free and down is no way out.
]]
function SurvivorService:tapFree(player: Player): Model?
	local record = records[player]
	local now = os.clock()
	if not record or not self:_canTear(record, now) then
		return nil
	end
	local last = record.taps[#record.taps]
	if last and now - last < TAP_GAP then
		return nil
	end
	table.insert(record.taps, now)
	self:_stepTear(record, now)
	if #record.taps < S.TearFreeTaps then
		return nil
	end

	local by = record.pinnedBy
	record.tornAt = now
	local cost = if self:getRosterCount() == 1 then GameModeConfig.Alone.TearCost else S.TearFreeCost
	local lent = math.min(record.tempHealth, cost)
	record.tempHealth -= lent
	record.health = math.max(record.health - (cost - lent), math.min(record.health, 1))
	self:clearPinned(player)
	return by
end

--[[ Brings a dead survivor back on the spot, at DefibReviveHealth. A defib also
     clears the incap ledger — it is the second chance the item exists to sell.

     `by` is the survivor whose defibrillator it was, so the rescue can be
     credited to them (see _announceRescue). Optional: a defib nobody used — a
     test, a scripted moment — brings the body back and credits nobody. ]]
function SurvivorService:defibrillate(player: Player, by: Player?): boolean
	local record = records[player]
	if not record or record.state ~= STATE.Dead then
		return false
	end
	--[[ Out of lives. The prompt is already withheld by _classify, so reaching
	     here means a client asked for something it was not offered — and the
	     answer is the same either way: this one is not coming back this round. ]]
	if record.eliminated then
		return false
	end

	local cframe
	local body = record.character
	if body and body.Parent then
		cframe = body:GetPivot()
	end
	self:_releaseBody(player)
	self:_respawn(player, cframe, S.DefibReviveHealth)
	--[[ Credited only if the body really came back. _respawn still refuses
	     somebody who asked to leave the match, and a credit for a defib that
	     did not happen is the one kind of wrong a SAVED stamp must never be.
	     _respawn stands the record up before it yields to LoadCharacter, so
	     the state already says which way it went. ]]
	if record.state ~= STATE.Dead then
		self:_announceRescue(player, by, "Defib")
	end
	return true
end

--[[ Closet rescue. Everyone who died is queued in the order they fell; opening a
     closet brings back whoever has been waiting longest. `by` is who opened it, and
     has the credit, as whoever held a defibrillator does. ]]
function SurvivorService:rescueFromCloset(closet: Instance, near: BasePart?, by: Player?): Player?
	if not GameConfig.RespawnClosetsEnabled then
		return nil
	end
	local player = table.remove(awaitingRescue, 1)
	if not player or not records[player] then
		return nil
	end

	--[[ The closet MODEL's pivot, which is where its builder put the way out.
	     The interaction usually names a part instead: PlaceholderFactory tags
	     the door as well as the model, and the prompt picks the first tagged
	     thing under the crosshair, which is the door. Its CFrame is the middle
	     of a solid slab, so the survivor used to be built inside the door and
	     shoved out of it by the physics, or sealed into the closet behind it.
	     A tagged part with no tagged model above it has no way out to read, so
	     the survivor comes back beside whoever opened it. ]]
	local cframe
	local model: Instance? = closet
	while model and not (model:IsA("Model") and CollectionService:HasTag(model, CLOSET_TAG)) do
		model = model.Parent
	end
	if model and model:IsA("Model") then
		cframe = model:GetPivot()
	elseif closet:IsA("Model") then
		cframe = closet:GetPivot()
	elseif near then
		cframe = near.CFrame * CFrame.new(3, 0, 0)
	elseif closet:IsA("BasePart") then
		cframe = closet.CFrame + Vector3.new(0, closet.Size.Y * 0.5 + 3, 0)
	end

	self:_releaseBody(player)
	self:_respawn(player, cframe, S.DefibReviveHealth)
	if records[player] and records[player].state ~= STATE.Dead then
		self:_announceRescue(player, by, "Closet")
	end
	return player
end

function SurvivorService:getAwaitingRescue(): { Player }
	return table.clone(awaitingRescue)
end

-- ─── respawn / bodies ────────────────────────────────────────────────────────

function SurvivorService:_releaseBody(player: Player)
	for model, owner in bodies do
		if owner == player then
			bodies[model] = nil
			if model.Parent then
				CollectionService:RemoveTag(model, BODY_TAG)
			end
		end
	end
end

--[[ Rebuilds a character and puts the survivor back on their feet with permanent
     health. LoadCharacter yields, so this is never called from the heartbeat. ]]
--[[
	Puts a survivor back in a body mid-round: a defibrillator, a closet, or the
	breather's own respawn.

	── AND IT IS THE ONE DOOR THAT REFUSES ─────────────────────────────────────
	The eliminated check lives here rather than at each of the three callers, and
	that is the point of putting it here at all: `defibrillate` and
	`rescueFromCloset` were both easy to remember, and RoundService's breather
	loop — which respawns anybody reporting Dead, in a different file, on a rule
	of its own — is exactly the one that would have been missed. It would have
	handed a player their round back ninety seconds after taking it away.

	Anything added later that wants to revive somebody arrives through this door
	too, and gets the same answer without knowing the rule exists.

	One caller is let past the eliminated check, and only that check:
	Campaign's escape cutscene (`forCutscene`), which puts the WHOLE team on
	the helicopter, the out-of-lives included. Nothing is handed back that
	could be spent: the body is anchored where it stands the moment it
	arrives, and the round ends with the cutscene, about thirty seconds later.
	`eliminated` itself is left as it was. Every other caller passes nothing
	and is refused exactly as before; LeftMatch below still refuses everybody.
]]
function SurvivorService:_respawn(player: Player, cframe: CFrame?, health: number, forCutscene: boolean?)
	local record = self:_ensureRecord(player)
	if not record or (record.eliminated and forCutscene ~= true) then
		return
	end
	--[[ Belt to leaveRound's braces. This function's header calls itself the one
	     door where the rules that must not be forgotten live, and "somebody who
	     asked to leave does not get put back in a body" is one of them. The
	     queue removal above is what stops a rescue being aimed at them; this is
	     what stops any OTHER caller landing one anyway. ]]
	if player:GetAttribute(Attributes.Player.LeftMatch) == true then
		return
	end
	record.health = math.min(health, self:_cap(record))
	record.tempHealth = 0
	record.incapHealth = 0
	record.stamina = S.MaxStamina
	record.sprintLocked = false
	record.spawnCFrame = cframe
	record.forFilm = forCutscene == true

	--[[ The incap ledger, cleared HERE rather than at two of the three call
	     sites.

	     A fresh body is a fresh ledger — that is what "you get up again" means,
	     and the defib and the closet both said so by clearing these two lines
	     immediately before calling this. The breather's respawn goes through
	     RoundService, which deliberately does not touch survivor state ("this
	     only chooses the health and the spot"), so it was the one way back into
	     a body that handed it over still black and white with two falls already
	     against it. The next knockdown was your last, on a life you had just
	     been given. Three doors, one rule, and it lives behind the door. ]]
	record.incapCount = 0
	record.blackAndWhite = false

	local index = table.find(awaitingRescue, player)
	if index then
		table.remove(awaitingRescue, index)
	end

	-- Same reason as spawnSurvivor: the release below cannot unanchor a root the
	-- record has already let go of, and the body would hang there for the round.
	if record.state == STATE.LedgeHanging then
		releaseLedge(record)
	end

	leaveBody(player, record)
	record.charTrove:clean()
	record.character = nil
	record.humanoid = nil
	record.root = nil
	record.bodyDueAt = os.clock() + BODY_OVERDUE

	self:_setState(record, STATE.Healthy)
	self:_publish(record)
	task.spawn(function()
		if player.Parent == Players then
			loadCharacter(player, record)
		end
	end)
end

--[[
	Puts somebody back in the round their connection dropped them out of.

	A rejoin is a new Player with a new record, so everything the round had taken
	from them went with the old one. RoundService remembers it (`dropped` there)
	and hands it back here.

	The deaths go in first, so that the door above refuses somebody who has no
	lives left. The falls go in after it, because that door wipes them: it is
	written for a survivor who died, whose new body is a clean start, and a
	dropped connection is not a death. They come back as close to the edge as
	they left, black and white included, or going offline would do what only a
	medkit can.
]]
function SurvivorService:returnSurvivor(
	player: Player,
	cframe: CFrame?,
	health: number,
	deaths: number,
	falls: number
)
	local record = self:_ensureRecord(player)
	if not record then
		return
	end
	record.deaths = deaths
	record.eliminated = deaths >= S.DeathsPerRound
	self:_respawn(player, cframe, health)
	record.incapCount = falls
	record.blackAndWhite = falls >= S.MaxIncapsBeforeDeath
	self:_publish(record)
end

-- ─── interactions ────────────────────────────────────────────────────────────

local function resolvePlayerTarget(instance: Instance): Player?
	if instance:IsA("Player") then
		return instance
	end
	local model: Model? = nil
	if instance:IsA("Model") then
		model = instance
	elseif instance:IsA("BasePart") then
		model = RigUtil.getCharacterFromPart(instance)
	end
	if not model then
		return nil
	end
	return Players:GetPlayerFromCharacter(model) or bodies[model]
end

local function pivotOf(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	elseif instance:IsA("Model") then
		local ok, pivot = pcall(instance.GetPivot, instance)
		if ok then
			return pivot.Position
		end
	end
	return nil
end

--[[ Whether a friend's medkit is offered to this survivor: badly enough off for it, or with
     a fall against them that it would wipe. PromptController asks the same of what it can see. ]]
local function needsKit(record): boolean
	return record.health < S.HealAllyBelow or record.incapCount > 0
end

--[[
	What `record`'s player could hand to `other`: the slot and the item in it. Only what is in
	their hand, only to somebody on their feet with nothing in that slot, and never Wally, who
	is the team's already. Nor while either of them is a walrus, whose own things are put away.
	That they are looking straight at them is PromptController's to ask: it is a courtesy
	against accidents, and nobody gains by getting round it.
]]
local function gift(record, other, inventory): (string?, string?)
	local giver, taker = record.player, other.player
	local slot = giver:GetAttribute(Attributes.Loadout.ActiveSlot)
	if
		not inventory
		or not GIVEN[slot]
		or giver:GetAttribute(PA.IsWalrus) == true
		or taker:GetAttribute(PA.IsWalrus) == true
		or giver:GetAttribute(PA.ManningTurret) == true
	then
		return nil, nil
	end
	local itemId = inventory:getItem(giver, slot)
	if not itemId or itemId == Enums.Throwable.Wally or inventory:getItem(taker, slot) ~= nil then
		return nil, nil
	end
	return slot, itemId
end

--[[ Decides what holding the interact key on `target` actually means, given who
     is asking and what they are carrying. Returns nil when there is nothing to
     do, which is the normal case for the other handlers on this remote. ]]
function SurvivorService:_classify(record, target: Instance)
	local inventory = Registry.find("InventoryService")
	local heldHealthItem = inventory and inventory:getItem(record.player, Enums.Slot.Health) or nil

	local targetPlayer = resolvePlayerTarget(target)
	-- Nothing is done for a rival in EVERY MAN FOR THEMSELVES.
	if targetPlayer and targetPlayer ~= record.player and Rivals.isOn() then
		return nil
	end
	if targetPlayer and targetPlayer ~= record.player then
		local other = records[targetPlayer]
		if other then
			if other.state == STATE.Incapacitated then
				return INTERACT.Revive, targetPlayer, S.ReviveTime, "Revive"
			elseif other.state == STATE.LedgeHanging then
				return INTERACT.LedgePull, targetPlayer, S.LedgePullTime, "Pull Up"
			elseif other.state == STATE.Dead then
				--[[ Not for somebody who is out for the round. Offering a defib
				     that cannot work would cost a teammate the item's whole use
				     time to find out, in the middle of whatever killed the person
				     they are kneeling over. ]]
				if heldHealthItem == Enums.HealthItem.Defibrillator and not other.eliminated then
					return INTERACT.Defib, targetPlayer, S.DefibUseTime, "Revive"
				end
			elseif heldHealthItem == Enums.HealthItem.Medkit and needsKit(other) then
				return INTERACT.HealAlly, targetPlayer, S.MedkitAllyUseTime, "Heal"
			elseif self:_isUpright(other) and gift(record, other, inventory) then
				return INTERACT.Give, targetPlayer, 0, "Give"
			end
		end
	end

	-- A can of fuel at the box of a light tower that wants one: CampaignService's to say.
	if CollectionService:HasTag(target, Attributes.TowerPanelTag) then
		local campaign = Registry.find("CampaignService")
		if campaign and campaign:canPour(record.player, target) then
			return INTERACT.Pour, nil, CampaignConfig.TowerPuzzles.PourSeconds, "Pour"
		end
	end

	--[[ POWER ON at Campaign's radio mast. The tag is Campaign's alone, put on
	     the target only while it can be pressed, and CampaignService has the
	     last word (the finale unlocked, this the target, the round running),
	     so in Classic and Versus this finds nothing. Reach, uprightness and
	     the cancel on a hit are every hold's. ]]
	if CollectionService:HasTag(target, Attributes.CampaignPowerTag) then
		local campaign = Registry.find("CampaignService")
		if campaign and typeof(campaign.canPowerOn) == "function" then
			local ok, can = pcall(campaign.canPowerOn, campaign, target)
			if ok and can == true then
				local seconds = 4 -- a full team's hold, should getPowerSeconds ever fail
				if typeof(campaign.getPowerSeconds) == "function" then
					local read, value = pcall(campaign.getPowerSeconds, campaign)
					if read and typeof(value) == "number" and value > 0 then
						seconds = value
					end
				end
				return INTERACT.PowerOn, nil, seconds, "Power On"
			end
		end
	end

	if
		GameConfig.RespawnClosetsEnabled
		and #awaitingRescue > 0
		and CollectionService:HasTag(target, CLOSET_TAG)
	then
		return INTERACT.Rescue, nil, S.ClosetRescueTime, "Rescue"
	end

	--[[ An ammo crate. Asked of the service rather than of the tag alone, because
	     a spent crate keeps its tag while it is on cooldown — the ghost is still
	     there, it just has nothing to give yet. ]]
	if CollectionService:HasTag(target, AMMO_CRATE_TAG) then
		local crates = Registry.find("AmmoCrateService")
		if crates and crates:isAvailable(target) then
			return INTERACT.Resupply, nil, MapConfig.AmmoCrates.UseSeconds, "Resupply"
		end
	end

	local work = WorkHolds.of(record.player, target)
	local seconds = work and WorkHolds.can(work, record.player, target)
	if work and seconds then
		return INTERACT.Work, nil, seconds, work.verb
	end

	return nil
end

--[[
	Whether a wall is a reason to turn this press down, in which case it has been said.

	Asked for what is taken, for a crate, and for whatever is done to a friend. Not for somebody who hangs from a
	ledge, who is behind it by nature, and for no puzzle and no hold of a round's own: there is nothing to be had by
	doing those through a wall, and everything to be lost by one that cannot be done.

	It gives in. After WallRefusals times on one thing the next press goes through, and the Output names the thing
	once, so that whoever built the map can go and look at it. See GameConfig.Interaction.
]]
function SurvivorService:_walledOff(record, target: Instance, kind: string?, targetPlayer: Player?): boolean
	local rule = GameConfig.Interaction
	if not rule.WallsServer then
		return false
	end
	if kind ~= nil and not targetPlayer and kind ~= INTERACT.Resupply then
		return false
	end
	if kind == INTERACT.LedgePull then
		return false
	end
	local thing: Instance? = target
	if targetPlayer then
		thing = records[targetPlayer] and records[targetPlayer].character
	end
	local from, eyes = ReachClear.from(record.character)
	if not thing or not from or not eyes then
		return false
	end
	local wall = ReachClear.wallTo(from, eyes, thing, true)
	if not wall then
		record.walled = nil
		return false
	end
	local now = os.clock()
	local walled = record.walled
	if not walled or walled.thing ~= thing or now - walled.at > rule.WallPatience then
		walled = { thing = thing, times = 0, at = now }
		record.walled = walled
	end
	walled.at = now
	walled.times += 1
	if walled.times <= rule.WallRefusals then
		Refusal.say(record.player, "THERE IS A WALL IN BETWEEN", true)
		return true
	end
	record.walled = nil
	if not targetPlayer and not self._walledTold[thing] then
		self._walledTold[thing] = true
		print(
			string.format(
				"[SurvivorService] %s was asked for %d times through %s, and handed over. If nothing is "
					.. "wrong with the way it stands there, all is well.",
				thing:GetFullName(),
				walled.times,
				wall:GetFullName()
			)
		)
	end
	return false
end

function SurvivorService:_beginInteract(player: Player, target: Instance)
	local record = records[player]
	if not record or not self:_isUpright(record) or not record.root then
		return
	end
	if typeof(target) ~= "Instance" or not target:IsDescendantOf(game) then
		return
	end

	local now = os.clock()
	if now - record.lastInteractRequest < INTERACT_REQUEST_INTERVAL then
		return
	end
	record.lastInteractRequest = now

	--[[
		An enchantment book. Instant, and at the same range as a pickup, because
		it is one — it just does not go into a slot. See EnchantService for why it
		has its own tag rather than a Pickup.Slot: everything behind that
		attribute can be dropped again, and a book is spent the moment it is
		taken.

		Before the pickup branch rather than after, so the two can never disagree
		about a model that somehow carries both markings; a book is a book.

		A refusal is silent and the book stays on the floor — the player is
		holding a medkit or a pipe bomb, and the answer is to switch and press
		again rather than to lose a boss drop to a slot that cannot hold it.
	]]
	--[[ Wally, for the same reason a book comes first: he is not a generic
	     pickup and WallyService decides everything about taking him, range
	     included. ]]
	if CollectionService:HasTag(target, Attributes.WallyTag) then
		if self:_walledOff(record, target) then
			return
		end
		local wally = Registry.find("WallyService")
		if wally and typeof(wally.claim) == "function" then
			wally:claim(player, target)
		end
		return
	end
	-- The workbench: a screen opens, nothing is held and nothing taken. Who may and when is GunBench's.
	if CollectionService:HasTag(target, Attributes.GunBenchTag) then
		local bench = Registry.find("GunBench")
		if bench and typeof(bench.use) == "function" then
			bench:use(player, target)
		end
		return
	end
	if CollectionService:HasTag(target, Attributes.EnchantBookTag) then
		if self:_walledOff(record, target) then
			return
		end
		local enchants = Registry.find("EnchantService")
		if enchants and typeof(enchants.claimBook) == "function" then
			enchants:claimBook(player, target)
		end
		return
	end

	-- Picking something up is instant and has its own, shorter range.
	if target:GetAttribute(Attributes.Pickup.Slot) ~= nil then
		local position = pivotOf(target)
		if position and distanceSquared(record.root.Position, position) <= PICKUP_RANGE * PICKUP_RANGE then
			local inventory = Registry.find("InventoryService")
			if inventory and not self:_walledOff(record, target) then
				inventory:pickup(player, target)
			end
		elseif
			position
			and distanceSquared(record.root.Position, position) <= INTERACT_RANGE * INTERACT_RANGE
		then
			-- The prompt measures to the spot that was looked at, and this to the middle of the thing.
			Refusal.say(player, "STEP UP TO IT")
		elseif position then
			Habits.reach(player, (record.root.Position - position).Magnitude, INTERACT_RANGE)
		end
		return
	end

	local kind, targetPlayer, duration, verb = self:_classify(record, target)
	if not kind then
		return
	end

	local position = targetPlayer and records[targetPlayer].root and records[targetPlayer].root.Position
		or pivotOf(target)
	if not position or distanceSquared(record.root.Position, position) > INTERACT_RANGE * INTERACT_RANGE then
		-- (Not for a person: their own game says where they are, and a changed one can step out from under every press.)
		if position and not targetPlayer then
			Habits.reach(player, (record.root.Position - position).Magnitude, INTERACT_RANGE)
		end
		return
	end
	if self:_walledOff(record, target, kind, targetPlayer) then
		return
	end

	-- Whatever this player was holding before, they are not holding it now.
	self:_cancelInteraction(record)

	-- Handed over on the press, as a thing is picked up.
	if kind == INTERACT.Give then
		self:_give(record, records[targetPlayer])
		return
	end

	-- Two rescuers on one downed survivor would each run their own clock and the
	-- second one to finish would revive somebody already on their feet. First
	-- hold wins, and the second is told: they are holding a key under a prompt
	-- that says REVIVE, with nothing happening.
	if targetPlayer then
		local other = records[targetPlayer]
		if other.helper and other.helper ~= player and records[other.helper] then
			if now - (record.helpedNoticeAt or 0) >= HELPED_NOTICE_EVERY then
				record.helpedNoticeAt = now
				Remotes.Event.Notice:FireClient(player, {
					text = string.upper(targetPlayer.DisplayName) .. " IS ALREADY BEING HELPED",
					tone = "Warn",
					no = true,
				})
			end
			return
		end
		--[[ Wally has been at it: he steps back, and what he had done is the start they have,
		     as after anybody else who let go. ]]
		if other.wally and LIFTS[kind] then
			local share = other.wally.elapsed / WallyConfig.Alone.Seconds
			self:_endWally(other)
			other.lifted = { kind = kind, share = share, till = now + S.ReviveKept }
		end
		other.helper = player
	end

	-- Adrenaline shortens the hold itself, so the client's prompt duration and
	-- the server's clock agree without sending progress over the wire.
	local scaled = math.max(duration / self:getUseSpeedMultiplier(player), 0.05)
	--[[ And from where the last hold on them left it, if that was a moment ago: this player's
	     own, let go of to shoot something, or a friend's who had to run. ]]
	local lifted = targetPlayer and records[targetPlayer].lifted
	if lifted and (lifted.kind ~= kind or now >= lifted.till) then
		lifted = nil
	end
	local elapsed = if lifted then lifted.share * scaled else 0
	if kind == INTERACT.Pour then
		elapsed = Registry.find("CampaignService"):pourShare(player) * scaled
	end
	local work = if kind == INTERACT.Work then WorkHolds.of(player, target) else nil
	if work then
		elapsed = WorkHolds.share(work, player, target) * scaled
	end
	record.interaction = {
		kind = kind,
		work = work,
		target = target,
		targetPlayer = targetPlayer,
		duration = scaled,
		elapsed = elapsed,
	}
	if targetPlayer then
		records[targetPlayer].lifted = nil
		self:_publishHelp(records[targetPlayer], player, scaled - elapsed)
		-- A claw's half second is not got round by letting go and taking hold again.
		if lifted and lifted.heldUp and now < lifted.heldUp then
			self:_holdUp(record.interaction, lifted.heldUp - now)
		end
	end
	if kind == INTERACT.HealAlly then
		-- One kit and one pair of hands: a heal of their own stops for it.
		local inventory = Registry.find("InventoryService")
		if inventory then
			inventory:cancelUse(player)
		end
		player:SetAttribute(PA.HealSeconds, record.interaction.duration)
		player:SetAttribute(PA.Healing, "Friend")
	end

	--[[ POWER ON names what it powers, as the prompt before the hold did
	     (RADIO MAST, or SIGNAL), never the name of the part being held. ]]
	local subject = targetPlayer and targetPlayer.Name or target.Name
	if kind == INTERACT.PowerOn then
		subject = tostring(Workspace:GetAttribute(Attributes.Game.CampaignMastLabel) or subject)
	elseif kind == INTERACT.Pour then
		subject = CampaignConfig.Copy.PromptCan
	elseif work then
		subject = WorkHolds.subjectOf(work, target)
	end
	Remotes.Event.InteractPromptChanged:FireClient(player, {
		visible = true,
		verb = verb,
		subject = subject,
		duration = record.interaction.duration,
		player = targetPlayer,
		elapsed = elapsed,
	})
end

--[[ Puts what is in one survivor's hand into another's empty slot. Out of the one before it is
     in the other, so there is never a moment with two of it, and back again if it would not go. ]]
function SurvivorService:_give(record, other)
	local inventory = Registry.find("InventoryService")
	local slot, itemId = gift(record, other, inventory)
	if not slot or not itemId then
		return
	end
	local giver, taker = record.player, other.player
	-- A medkit they had begun on themselves is not theirs to go on with.
	inventory:cancelUse(giver)
	if not inventory:removeItem(giver, slot, itemId) then
		return
	end
	if not inventory:giveItem(taker, slot, itemId) then
		inventory:giveItem(giver, slot, itemId)
		return
	end
	playAt(AudioConfig.UI.Pickup, other.root)
	Remotes.Event.Notice:FireClient(taker, {
		text = string.format(
			"%s GAVE YOU %s",
			string.upper(giver.DisplayName),
			CalloutConfig.itemName(itemId)
		),
		tone = "Good",
	})
	self.gave:fire(giver, taker, itemId)
end

--[[ Ends what this player is holding. A revive keeps what it had for whoever takes hold next
     inside ReviveKept seconds, unless `lost`: a special, a boss, or going down themselves.
     `why` is told to them, for a hold they did not let go of: "Far" or "Hit". ]]
function SurvivorService:_cancelInteraction(record, lost: boolean?, why: string?)
	local interaction = record.interaction
	if not interaction then
		return
	end
	record.interaction = nil
	if interaction.kind == INTERACT.HealAlly and record.player:GetAttribute(PA.Healing) == "Friend" then
		record.player:SetAttribute(PA.Healing, "")
		record.player:SetAttribute(PA.HealSeconds, 0)
	elseif interaction.kind == INTERACT.Pour then
		Registry.find("CampaignService")
			:pourStopped(record.player, interaction.elapsed / interaction.duration)
	elseif interaction.work and not interaction.finished then
		WorkHolds.stopped(
			interaction.work,
			record.player,
			interaction.target,
			math.clamp(interaction.elapsed / interaction.duration, 0, 1)
		)
	end

	local targetPlayer = interaction.targetPlayer
	if targetPlayer then
		local other = records[targetPlayer]
		if other and other.helper == record.player then
			other.helper = nil
			other.lifted = if LIFTS[interaction.kind]
					and not lost
					and interaction.elapsed > 0
				then {
					kind = interaction.kind,
					share = interaction.elapsed / interaction.duration,
					till = os.clock() + S.ReviveKept,
					heldUp = interaction.heldUp,
				}
				else nil
			self:_publishProgress(other, 0)
			self:_publishHelp(other)
		end
	end

	self:_publishProgress(record, 0)
	Remotes.Event.InteractPromptChanged:FireClient(record.player, {
		visible = false,
		why = if GameConfig.Interaction.SayWhy then why else nil,
	})
end

--[[ Who is holding the interact key on `target` right now, or nil: `asker`, when
     they are one of two who are. A crate somebody is holding is theirs until they
     let go, so AmmoCrateService asks before it hands one to a survivor who walked
     up to it. ]]
function SurvivorService:holderOf(target: Instance, asker: Player?): Player?
	local holder: Player? = nil
	for player, record in records do
		if record.interaction and record.interaction.target == target then
			holder = player
			if player == asker then
				break
			end
		end
	end
	return holder
end

--[[ Ends this survivor's hold on `target`, if that is what they are holding: it
     has given them what it had. ]]
function SurvivorService:endHold(player: Player, target: Instance)
	local record = records[player]
	if record and record.interaction and record.interaction.target == target then
		self:_cancelInteraction(record)
	end
end

--[[ Cancels whatever someone else is doing TO this survivor. `why` as above, for whoever does it. ]]
function SurvivorService:_cancelHelp(record, why: string?)
	local helper = record.helper
	record.helper = nil
	record.lifted = nil
	-- A special's hit breaks a friend's revive. It is not a friend who has them.
	if not record.wally then
		self:_publishProgress(record, 0)
		self:_publishHelp(record)
	end
	if helper then
		local helperRecord = records[helper]
		if
			helperRecord
			and helperRecord.interaction
			and helperRecord.interaction.targetPlayer == record.player
		then
			self:_cancelInteraction(helperRecord, nil, why)
		end
	end
end

function SurvivorService:_breakInteractionsInvolving(player: Player)
	local record = records[player]
	if not record then
		return
	end
	self:_cancelInteraction(record, true, "Hit")
	self:_cancelHelp(record, "Hit")
end

--[[ A hit that is not enough to break a revive this survivor is giving or getting: it stands
     still for ReviveHeldUp seconds, on every screen that counts it down. Anything else that
     is being held still ends, as it does for any hit. ]]
function SurvivorService:_shakeInteractionsInvolving(player: Player)
	local record = records[player]
	if not record then
		return
	end
	local helping = record.interaction
	if helping and LIFTS[helping.kind] then
		self:_holdUp(helping, S.ReviveHeldUp)
	else
		self:_cancelInteraction(record, nil, "Hit")
	end
	local helper = record.helper and records[record.helper]
	local helped = helper and helper.interaction
	if helped and helped.targetPlayer == player and LIFTS[helped.kind] then
		self:_holdUp(helped, S.ReviveHeldUp)
	elseif record.helper then
		self:_cancelHelp(record, "Hit")
	end
end

function SurvivorService:_holdUp(interaction, seconds: number)
	interaction.heldUp = os.clock() + seconds
	local other = interaction.targetPlayer and records[interaction.targetPlayer]
	if other then
		local heldUntil = Workspace:GetServerTimeNow() + seconds
		other.player:SetAttribute(PA.HelpHeldUntil, heldUntil)
		other.player:SetAttribute(PA.HelpEndsAt, heldUntil + interaction.duration - interaction.elapsed)
	end
end

function SurvivorService:_completeInteraction(record)
	local interaction = record.interaction
	if not interaction then
		return
	end
	local player = record.player
	local kind = interaction.kind
	local targetPlayer = interaction.targetPlayer
	local target = interaction.target
	interaction.finished = true
	self:_cancelInteraction(record, true)

	local inventory = Registry.find("InventoryService")

	if kind == INTERACT.Revive or kind == INTERACT.LedgePull then
		if targetPlayer then
			self:revive(targetPlayer, player)
		end
	elseif kind == INTERACT.HealAlly then
		--[[ Asked before the kit is spent: the target can go down, or be healed
		     by somebody else, during the hold. ]]
		if
			targetPlayer
			and inventory
			and self:wantsMedkit(targetPlayer)
			and inventory:consumeSlot(player, Enums.Slot.Health, Enums.HealthItem.Medkit)
		then
			local before = records[targetPlayer].health
			local healed = self:applyMedkitHeal(targetPlayer)
			if healed then
				self.healedOther:fire(player, targetPlayer, records[targetPlayer].health - before)
			end
			-- Counted for whoever knelt, once the kit has really gone into somebody.
			local stats = if healed then Registry.find("StatsService") else nil
			if stats and typeof(stats.credit) == "function" then
				stats:credit(player, "heals", 1)
			end
		end
	elseif kind == INTERACT.Defib then
		if
			targetPlayer
			and inventory
			and inventory:consumeSlot(player, Enums.Slot.Health, Enums.HealthItem.Defibrillator)
		then
			-- LoadCharacter yields; the heartbeat must not. `player` is whoever
			-- held the paddles, and is who the rescue is credited to.
			task.spawn(function()
				self:defibrillate(targetPlayer, player)
			end)
		end
	elseif kind == INTERACT.Rescue then
		local near = record.root
		task.spawn(function()
			self:rescueFromCloset(target, near, player)
		end)
	elseif kind == INTERACT.Resupply then
		local crates = Registry.find("AmmoCrateService")
		if crates and target and not crates:consume(player, target) then
			-- Nothing to give, so the crate is kept. Said, or a full bar that
			-- ends in nothing reads as a crate that does not work. Not "full":
			-- an empty Flamethrower gets nothing either, having no reserve.
			Remotes.Event.Notice:FireClient(
				player,
				{ text = "NOTHING HERE FOR YOUR GUNS", tone = "Warn", no = true }
			)
		end
	elseif kind == INTERACT.Work then
		WorkHolds.done(interaction.work, player, target)
	elseif kind == INTERACT.Pour then
		Registry.find("CampaignService"):onPoured(player, target)
	elseif kind == INTERACT.PowerOn then
		--[[ Spawned: POWER ON yields in nothing today, but it hands the round
		     a new schedule, which has no business running inside the
		     heartbeat that stepped the hold. CampaignService checks again
		     first, so only the first finished hold powers the mast. ]]
		local campaign = Registry.find("CampaignService")
		if campaign and typeof(campaign.onPowerOn) == "function" then
			task.spawn(function()
				pcall(campaign.onPowerOn, campaign, player, target)
			end)
		end
	end
end

--[[ Advances one hold. Every cancellation rule from the design lives here: too
     far apart, either party hurt or shaken (handled in damage()), the subject's state
     changing under you, or the target simply going away. ]]
function SurvivorService:_stepInteraction(record, dt: number)
	local interaction = record.interaction
	if not interaction then
		return
	end

	if not self:_isUpright(record) or not record.root then
		self:_cancelInteraction(record, true)
		return
	end

	local target = interaction.target
	--[[ A crate serves one, and two players can be holding it at once. The first
	     to finish takes it; the other used to hold on to a full bar and get
	     nothing, with no word why. Asked before the target's Parent: with
	     MapConfig's LeaveGhost off a used crate leaves the world as well. ]]
	if interaction.kind == INTERACT.Resupply then
		local crates = Registry.find("AmmoCrateService")
		if not crates or not crates:isAvailable(target) then
			self:_cancelInteraction(record)
			-- One the service does not know has gone with its map, and nobody
			-- took it. The HUD shows who did take it in place of this line.
			if crates and crates:isCrate(target) then
				Remotes.Event.Notice:FireClient(record.player, {
					text = "SOMEBODY ELSE TOOK THIS CRATE",
					tone = "Warn",
				})
			end
			return
		end
	end
	if
		not target.Parent
		-- Or the can has left their hands, or somebody else's was the last it wanted.
		or (
			interaction.kind == INTERACT.Pour
			and not Registry.find("CampaignService"):canPour(record.player, target)
		)
	then
		self:_cancelInteraction(record)
		return
	end
	-- Work that is no longer to be done, or not by them: asked ten times a second, for it may have to look round.
	local work = interaction.work
	if work and os.clock() >= (interaction.askAt or 0) then
		interaction.askAt = os.clock() + 0.1
		if not WorkHolds.can(work, record.player, target) then
			self:_cancelInteraction(record)
			return
		end
	end

	local position
	local targetPlayer = interaction.targetPlayer
	if targetPlayer then
		local other = records[targetPlayer]
		if not other or not other.root then
			self:_cancelInteraction(record)
			return
		end
		-- A revive that is no longer a revive (they died, or got up) is over.
		local stillValid = (interaction.kind == INTERACT.Revive and other.state == STATE.Incapacitated)
			or (interaction.kind == INTERACT.LedgePull and other.state == STATE.LedgeHanging)
			or (interaction.kind == INTERACT.Defib and other.state == STATE.Dead)
			or (interaction.kind == INTERACT.HealAlly and self:_isUpright(other))
		if not stillValid then
			self:_cancelInteraction(record)
			return
		end
		position = other.root.Position
	else
		position = pivotOf(target)
		if not position then
			self:_cancelInteraction(record)
			return
		end
	end

	if distanceSquared(record.root.Position, position) > INTERACT_RANGE * INTERACT_RANGE then
		self:_cancelInteraction(record, nil, "Far")
		return
	end

	if not interaction.heldUp or os.clock() >= interaction.heldUp then
		interaction.elapsed += dt
	end
	if work then
		local share = WorkHolds.step(work, record.player, target, dt)
		if share then
			interaction.elapsed = share * interaction.duration
		end
		-- It may have put an end to itself, or to whoever was at it.
		if record.interaction ~= interaction then
			return
		end
	end
	local alpha = math.clamp(interaction.elapsed / interaction.duration, 0, 1)
	self:_publishProgress(record, alpha)
	if targetPlayer and records[targetPlayer] then
		self:_publishProgress(records[targetPlayer], alpha)
	end

	if alpha >= 1 then
		self:_completeInteraction(record)
	end
end

-- ─── the one loop ────────────────────────────────────────────────────────────

function SurvivorService:_stepRecord(record, dt: number, now: number)
	--[[ Ahead of everything that leaves early: a slide is over in every state, and on
	     no body at all. ]]
	if
		record.slide.on
		and (SlideRules.overdue(record.slide, now) or not self:_slidable(record) or self:_slidInto(record))
	then
		self:_endSlide(record)
	end

	local state = record.state
	if state == STATE.Spectating or state == STATE.Dead then
		return
	end

	--[[ A body that has left the world is a death. Whatever falls below the map is taken
	     apart by the engine, and with RequiresNeck off (see where a body is made) a
	     Humanoid may well live on without any of it: healthy for ever, nobody to be seen,
	     nobody to be revived, and a round that could never be lost. A body that is only
	     being changed for another has no root meanwhile, and a second is longer than that
	     takes. ]]
	local root = record.root
	if root and not root:IsDescendantOf(Workspace) then
		record.gone = (record.gone or 0) + dt
		if record.gone >= GONE_FOR then
			record.gone = 0
			self:kill(record.player, Types.newDamageContext({ damageType = Enums.DamageType.Environment }))
			return
		end
	else
		record.gone = 0
	end

	--[[ Ahead of the body as well: a round waits for him (canTeamRecover), so this has to come
	     to its end whatever has become of theirs. ]]
	if record.wally then
		self:_stepWally(record, dt)
		state = record.state
	end

	local player = record.player
	local humanoid = record.humanoid
	if not humanoid or humanoid.Parent == nil then
		return
	end

	-- A pin whose owner is gone is a softlock. Never let one survive a frame.
	local pinner = record.pinnedBy
	if pinner and (pinner.Parent == nil or not RigUtil.isAlive(pinner)) then
		self:clearPinned(player)
		state = record.state
	end
	if state == STATE.Pinned then
		self:_stepTear(record, now)
	end

	--[[ But not in a pause: whoever left the menu open for some minutes came back without what the pills had given
	     them, and that can be all but one point of what they have. ]]
	local still = (record.adrenalineUntil > 0 or record.tempHealth > 0)
		and Workspace:GetAttribute(Attributes.Game.Paused) == true
	if still and record.adrenalineUntil > 0 then
		record.adrenalineUntil += dt
	end
	if record.adrenalineUntil > 0 and now >= record.adrenalineUntil then
		record.adrenalineUntil = 0
		record.tempDecay = S.PillDecayPerSecond
	end

	-- White health always drains, in every state. It is a clock, not a resource.
	if record.tempHealth > 0 and not still then
		record.tempHealth = math.max(record.tempHealth - record.tempDecay * dt, 0)
		if self:_isUpright(record) then
			self:_refreshUprightState(record)
		end
	end

	--[[ God (Studio only; see godMode): nobody already down bleeds out, and
	     nobody already hanging lets go. Both clocks stand where they are, and
	     a teammate's revive or pull-up works as it always does. Asked only of
	     a survivor in one of those two states, so the rest pay nothing.

	     Nor does anybody bleed in a pause that Wally is waiting out with them. ]]
	local held = (state == STATE.Incapacitated or state == STATE.LedgeHanging)
		and (godMode() or (record.wally ~= nil and record.wally.paused))
	if state == STATE.Incapacitated and not held then
		record.incapHealth -= S.IncapBleedPerSecond * dt
		if record.incapHealth <= 0 then
			record.incapHealth = 0
			self:kill(player, Types.newDamageContext({ damageType = Enums.DamageType.Environment }))
			return
		end
	elseif state == STATE.LedgeHanging and not held then
		record.ledgeRemaining -= dt
		record.incapHealth -= S.LedgeHangDamagePerSecond * dt
		if record.ledgeRemaining <= 0 or record.incapHealth <= 0 then
			-- Letting go spends a life, and spends the last one for good.
			record.ledgeRemaining = 0
			self:incapacitate(player, Types.newDamageContext({ damageType = Enums.DamageType.Falling }))
			return
		end
	end

	-- Stamina. Sprinting is inferred from the survivor actually outrunning their
	-- walk speed, which keeps the whole system server-authoritative for free.
	local root = record.root
	local sprinting = false
	if root and self:_isUpright(record) and record.stamina > 0 then
		local velocity = root.AssemblyLinearVelocity
		local planar = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
		--[[
			The baseline has to carry every multiplier _computeWalkSpeed applied,
			or the test is comparing a real speed against an imaginary one. Through
			the same helper for exactly that reason — see _baseWalkSpeed.

			Adrenaline was the case that proved it. It multiplies the FINAL speed by
			1.25, so a stimmed survivor merely walking moved at 22.5 against a
			baseline of 18 + 1.5 — read as sprinting, drained to zero, set
			sprintLocked, and then could never recover, because walking still
			outran the baseline and the detector never went false. Adrenaline, the
			thing you take to move faster, deleted your sprint for its whole
			duration and left you slower than when you drank it.
		]]
		local walking = self:_baseWalkSpeed(record)
		if self:_hasAdrenaline(record) then
			walking *= S.AdrenalineSpeedBonus
		end
		sprinting = planar > walking + SPRINT_DETECT_MARGIN
		if record.appliedSprint then
			SlideRules.saw(record.slide, now, planar, record.appliedSpeed)
		end
	end
	if sprinting then
		--[[ Adrenaline does not spend wind. Without this the fifteen seconds are
		     really eight: a hundred stamina at twelve a second runs out well
		     before the effect does, and the back half of the item is spent
		     walking — which is the one thing somebody who took it did not want.
		     Stamina is this game's own axis rather than L4D2's, so making the
		     duration mean the duration is the honest translation. ]]
		if not self:_hasAdrenaline(record) then
			record.stamina = math.max(record.stamina - S.SprintStaminaDrain * dt, 0)
			if record.stamina <= 0 then
				record.sprintLocked = true
			end
		end
	elseif record.stamina < S.MaxStamina and not record.slide.on then
		-- Downed and pinned survivors get their wind back too; standing up with
		-- an empty bar just means dying two seconds later. Nobody does in a slide,
		-- the slow end of it included: it would hand back some of what it cost.
		record.stamina = math.min(record.stamina + S.SprintStaminaRegen * dt, S.MaxStamina)
		if record.sprintLocked and record.stamina >= S.MaxStamina * SPRINT_RECOVER_FRACTION then
			record.sprintLocked = false
		end
	end

	local wind = self:_hasAdrenaline(record) or SlideRules.hasWind(record.stamina, record.sprintLocked)
	if record.pub.slideWind ~= wind then
		record.pub.slideWind = wind
		Attributes.set(player, PA.SlideWind, wind)
	end

	self:_applyHumanoid(record)
	self:_stepInteraction(record, dt)

	-- Flow only ever feeds the Director, at human timescales.
	record.flowClock += dt
	if record.flowClock >= FLOW_PUBLISH_INTERVAL then
		record.flowClock = 0
		local level = Registry.find("LevelService")
		if level and root then
			local flow = level:getFlowDistance(root.Position)
			local quantised = math.floor(flow + 0.5)
			if record.pub.flow ~= quantised then
				record.pub.flow = quantised
				player:SetAttribute(PA.FlowDistance, quantised)
			end
		end
	end

	self:_publish(record)

	-- Off the number every screen has, so nobody hears it with the bar still over the line.
	if
		not record.cried
		and (record.state == STATE.Incapacitated or record.state == STATE.LedgeHanging)
		and record.pub.incapLeft <= S.IncapCryAt
	then
		record.cried = true
		self.fading:fire(player, record.pub.incapLeft)
	end
end

function SurvivorService:_step(dt: number)
	local now = os.clock()
	for _, record in records do
		self:_stepRecord(record, dt, now)
	end
end

-- ─── lifecycle ───────────────────────────────────────────────────────────────

function SurvivorService:init()
	serviceTrove:connect(Players.PlayerAdded, function(player)
		self:_ensureRecord(player)
		self:_dealColours()
	end)
	serviceTrove:connect(Players.PlayerRemoving, function(player)
		SurvivorColours.left(player, roundRunning())
		self:_destroyRecord(player)
		--[[ Not with the record, which Versus drops for whoever changes to the
		     infected: their game still has the map, and says so once a map, so
		     forgetting it there held them at the spawn for all of READY_TIMEOUT
		     when they were a survivor again. ]]
		clientMap[player] = nil
		lastTrace[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		self:_ensureRecord(player)
	end
	self:_dealColours()
end

--[[
	The shortest gap between two accepted requests on one of the two state
	remotes below.

	Both of them end in a SetAttribute on a Player, which Roblox replicates to
	EVERY client. Neither has a natural rate limit — the "did it change" guard
	only stops a repeat, not an alternation — so a crafted client toggling one
	every frame makes the server broadcast a property change to the whole server
	at frame rate. A tenth of a second is far faster than any human toggles
	crouch and ends that entirely.
]]
local STATE_REMOTE_COOLDOWN = 0.1
local lastStateRequestAt: { [Player]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

local function stateRequestAllowed(player: Player, key: string, cooldown: number): boolean
	local perPlayer = lastStateRequestAt[player]
	if not perPlayer then
		perPlayer = {}
		lastStateRequestAt[player] = perPlayer
	end
	local now = os.clock()
	if perPlayer[key] and now - perPlayer[key] < cooldown then
		return false
	end
	perPlayer[key] = now
	return true
end

-- ─── callouts ────────────────────────────────────────────────────────────────

--[[ Whether two players are on one side: everybody is outside Versus, and nobody in EVERY
     MAN FOR THEMSELVES. The mode is asked first because the sides outlive a match, and a Classic round
     after one must not split its team by them. ]]
local function sameSide(player: Player, other: Player): boolean
	if other ~= player and Rivals.isOn() then
		return false
	end
	if other == player or Workspace:GetAttribute(Attributes.Game.Mode) ~= GameModeConfig.Modes.Versus then
		return true
	end
	return other:GetAttribute(PA.VersusRole) == player:GetAttribute(PA.VersusRole)
end

local function sendCallout(player: Player, payload: { [string]: any })
	for _, other in Players:GetPlayers() do
		if sameSide(player, other) then
			Remotes.Event.Callout:FireClient(other, payload)
		end
	end
end

--[[ A line nobody pressed for (VoiceService), to everybody on this player's own side. ]]
function SurvivorService:callOut(player: Player, payload: { [string]: any })
	sendCallout(player, payload)
end

-- How long ago this player last pinged or said a line off the wheel, in seconds.
function SurvivorService:calledAgo(player: Player): number
	local record = records[player]
	return if record and record.calloutAt then os.clock() - record.calloutAt else math.huge
end

--[[ Whether this player may say something now, and if so the clock starts
     again. Pings and messages share one clock, and a message has a longer one of
     its own and is counted as well: see CalloutConfig. Somebody who is only
     watching the round has no say in it. ]]
local function mayCall(record, message: boolean?): boolean
	local now = os.clock()
	if
		record.state == STATE.Spectating
		or (record.calloutAt and now - record.calloutAt < CalloutConfig.Cooldown)
	then
		return false
	end
	if message then
		-- Nor while Roblox is still being asked about the last one (lineRefused).
		if record.lineAsked or (record.lineAt and now - record.lineAt < CalloutConfig.LineEvery) then
			return false
		end
		local sent = record.messagesAt or {}
		record.messagesAt = sent
		while sent[1] and now - sent[1] >= CalloutConfig.MessageWindow do
			table.remove(sent, 1)
		end
		if #sent >= CalloutConfig.MessageLimit then
			return false
		end
		table.insert(sent, now)
		record.lineAt = now
	end
	record.calloutAt = now
	return true
end

--[[
	Why a line off the wheel may not be said by this player, in the words they read, or
	nil when it may: what Roblox's filter makes of it for them.

	Yields the first time they say it, and has the answer from then on for as long as
	they are here. The line goes out as its number, so all the filter can change is
	whether it goes out at all; a line it has taken a word from is never said.
]]
local function lineRefused(record, player: Player, index: number): string?
	if not CalloutConfig.ByTheRules then
		return nil
	end
	local switches = Registry.find("TestSwitches")
	local testing = if switches and RunService:IsStudio() then switches.wordsAnswer() else nil
	if testing then
		return if testing == "blocked" then CalloutConfig.NotAllowed else CalloutConfig.NotSent
	end
	local allowed = record.linesAllowed or {}
	record.linesAllowed = allowed
	if allowed[index] == nil then
		local line = CalloutConfig.Phrases[index].line
		local shown = PlayerText.filtered(player, line, CalloutConfig.FilterAgain)
		if shown == nil then
			return CalloutConfig.NotSent
		end
		allowed[index] = shown == line
	end
	return if allowed[index] then nil else CalloutConfig.NotAllowed
end

--[[ Whether a spot is near enough for this player to be looking at: from their own
     body, or once they are dead and watching from a friend's, however far that has
     gone from where they fell. With no body to measure from, nothing is refused. ]]
local function withinReach(player: Player, position: Vector3): boolean
	local dead = records[player].state == STATE.Dead
	local reached = true
	for other, record in records do
		local looksOut = if dead
			then record.state ~= STATE.Dead and sameSide(player, other)
			else other == player
		if looksOut and record.root then
			if (record.root.Position - position).Magnitude <= CalloutConfig.MaxRange then
				return true
			end
			reached = false
		end
	end
	return reached
end

--[[ The part a ping says it was looking at, and the point of it nearest to the
     ping; or nil when it cannot have been: not a part, not in the world, or not
     where the ping is. Measured to the part's own box rather than to its middle,
     because a gate can be forty studs wide. ]]
local function pingedPart(target: any, position: Vector3): (BasePart?, Vector3)
	if typeof(target) ~= "Instance" or not target:IsA("BasePart") or not target:IsDescendantOf(Workspace) then
		return nil, position
	end
	local half = target.Size / 2
	local at = target.CFrame:PointToObjectSpace(position)
	local nearest = Vector3.new(
		math.clamp(at.X, -half.X, half.X),
		math.clamp(at.Y, -half.Y, half.Y),
		math.clamp(at.Z, -half.Z, half.Z)
	)
	if (at - nearest).Magnitude > CalloutConfig.TargetSlack then
		return nil, position
	end
	return target, target.CFrame:PointToWorldSpace(nearest)
end

-- Where a survivor looks out from.
local function eyeOf(record): Vector3
	local head = record.character:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head.Position else record.root.Position
end

--[[ Where every survivor has looked out from lately, four times a second for a
     little longer than a ping can be held back. A second one made in a hurry waits
     on the player's own screen for the clock (UI/CalloutController), up to 1.75 s,
     and by then what they had squarely in view may be round a corner. ]]
local TRAIL_STEP = 0.25
local TRAIL_LENGTH = 8

local function leaveTrails(now: number)
	for _, record in records do
		if record.character and record.root and now >= (record.trailAt or 0) then
			record.trailAt = now + TRAIL_STEP
			local trail = record.trail or {}
			record.trail = trail
			table.insert(trail, 1, eyeOf(record))
			trail[TRAIL_LENGTH + 1] = nil
		end
	end
end

--[[
	Whether anybody on this player's side has the spot in view, or had it in the
	last two seconds.

	A player's own game only pings what is under its crosshair, so this refuses
	next to nothing honest: only a dead player, whose camera hangs some way behind
	a friend, can see round a corner nobody has come to. It is what keeps a changed
	one from putting a name on a Tank three buildings away and having the mark
	follow it for everybody, and all it gives one is places somebody really was in.
	Anybody's eyes and not only the pinger's, because a dead player is looking
	through a friend's. From the chest as well as the head: somebody crouching or on
	the floor looks out lower than their head stands here.

	Bodies are left out of the way. The horde is never where it was when the
	ping was sent, and a Versus player who has not come into the world yet is a
	body nobody can see.
]]
local function sideSees(player: Player, position: Vector3): boolean
	local ignore: { Instance } = CollectionService:GetTagged(Attributes.VersusGhostTag)
	local eyes: { Vector3 } = {}
	local before: { Vector3 } = {}
	for other, record in records do
		local character = record.character
		local root = record.root
		if character and root then
			table.insert(ignore, character)
			if record.state ~= STATE.Dead and sameSide(player, other) then
				table.insert(eyes, eyeOf(record))
				table.insert(eyes, root.Position)
				for _, eye in record.trail or {} do
					table.insert(before, eye)
				end
			end
		end
	end
	-- As they are now first, which is nearly always the answer.
	table.move(before, 1, #before, #eyes + 1, eyes)
	for _, name in BODY_FOLDERS do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, eye in eyes do
		local offset = position - eye
		-- A stud short, so the line does not end on the very thing it is asking about.
		if offset.Magnitude <= 1 or RaycastUtil.hasLineOfSight(eye, position - offset.Unit, ignore) then
			return true
		end
	end
	return false
end

function SurvivorService:start()
	--[[ A round that has ended keeps nothing for whoever dropped out of it: the
	     next one deals to the people who are here. ]]
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		if not roundRunning() then
			SurvivorColours.roundOver()
			self:_dealColours()
		end
	end)

	--[[ The other half of the hold. MapService's own "Ready" fires when the
	     clone is parented on the SERVER; this is a client saying the model has
	     actually reached it, which is the only version that makes putting a body
	     on that map safe. ]]
	serviceTrove:connect(
		Remotes.Event.MapReady.OnServerEvent,
		function(player: Player, mapId: any, report: any)
			SurvivorService:markClientReady(player, if typeof(mapId) == "string" then mapId else nil, report)
		end
	)

	--[[ Every swap invalidates every confirmation. Watched as a PHASE rather
	     than as the map id, because the id does not change when a team replays
	     the same map and the clone very much does. ]]
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.MapPhase), function()
		local phase = Workspace:GetAttribute(Attributes.Game.MapPhase)
		if phase == "Unload" or phase == "Load" then
			mapGeneration += 1
		elseif phase == "Ready" then
			--[[ The zero every handshake line is measured from. Set here rather
			     than in MapService because this is the side that has to read it,
			     and "Ready" is the same edge the clients were told about. ]]
			mapReadyAt = os.clock()
		end
	end)

	--[[ The client asks; the server decides and publishes. Nothing here trusts
	     the request beyond "this player pressed crouch" — the speed clamp and the
	     attribute are both computed on this side. ]]
	serviceTrove:connect(Remotes.Event.SetCrouchState.OnServerEvent, function(player, wanted)
		--[[
			The PRESS is throttled. The RELEASE never is.

			That asymmetry is the whole point. Crouch rides the key's down/up
			edge, and a tap shorter than the cooldown would have its release
			swallowed — leaving the player stuck crouched at eight studs a second
			with no key held and no way to say so. Dropping a press costs a
			re-press; dropping a release costs the round.

			It still closes the spam: an alternation can only get its `false`
			through, so the attribute settles rather than broadcasting at frame
			rate.
		]]
		if wanted == true and not stateRequestAllowed(player, "crouch", STATE_REMOTE_COOLDOWN) then
			return
		end
		local record = records[player]
		if not record then
			return
		end
		local crouching = wanted == true and self:_isUpright(record)
		if record.crouching == crouching then
			return
		end
		record.crouching = crouching
		Attributes.set(player, Attributes.Player.IsCrouching, crouching)
	end)

	--[[ AFK. Only the player's own screen can know it (Client/Input
	     /IdleController), and it is only a word, so the client is believed.
	     Going away is throttled, and is only for somebody on their feet. Coming
	     back never is, or the word could stay on somebody who is standing there
	     shooting; asked for twice it writes nothing. ]]
	serviceTrove:connect(Remotes.Event.SetIdle.OnServerEvent, function(player, wanted)
		local record = records[player]
		if not record or typeof(wanted) ~= "boolean" then
			return
		end
		if wanted and not (self:_isUpright(record) and stateRequestAllowed(player, "idle", 1)) then
			return
		end
		self:_setIdle(record, wanted)
	end)

	--[[ Sprint, asked for the same way, and NOT throttled — a dropped release
	     here would pin a player at sprint speed with no key held, which is the
	     same failure the crouch handler above refuses to allow.

	     It IS published, though, which this used to deny. `record.sprinting` is
	     one of the terms behind Attributes.Player.IsSprinting, a replicated
	     attribute the footstep layer reads to choose between the walk and sprint
	     samples — so what is being decided here is audible to everybody near
	     you, not just to _computeWalkSpeed on this side. ]]
	serviceTrove:connect(Remotes.Event.SetSprintState.OnServerEvent, function(player, wanted)
		--[[ The same asymmetric throttle as crouch: presses are rate limited and
		     a release never is. Sprint feeds WalkSpeed and the replicated
		     IsSprinting attribute every Heartbeat, so a client alternating this
		     faster than the frame rate made the server broadcast both changes to
		     everybody, every frame. ]]
		if wanted == true and not stateRequestAllowed(player, "sprint", STATE_REMOTE_COOLDOWN) then
			return
		end
		local record = records[player]
		if not record then
			return
		end
		record.sprinting = wanted == true
	end)

	--[[ A slide, which the player's own game has begun already (Client/Input
	     /SlideController). Throttled like the two above: the press is, the release
	     never. Nothing goes back when the answer is no, because FL_IsSliding not
	     coming is the answer, and the client waits for it. ]]
	serviceTrove:connect(Remotes.Event.SetSlideState.OnServerEvent, function(player, wanted)
		local record = records[player]
		if not record then
			return
		end
		if wanted ~= true then
			self:_endSlide(record)
		elseif stateRequestAllowed(player, "slide", STATE_REMOTE_COOLDOWN) then
			self:_beginSlide(record)
		end
	end)

	--[[
		Personal difficulty.

		The client picks it in the options panel; the server is the only thing
		that acts on it, because a client-side "the infected hit me less" is a
		client telling the server how much damage it took. Coerced through
		SettingsConfig, so an unknown name lands on NORMAL rather than on an
		arbitrary multiplier — and every multiplier in that table is at most 1,
		which is what keeps this a comfort setting rather than a cheat.
	]]
	serviceTrove:connect(Remotes.Event.SetDifficulty.OnServerEvent, function(player, wanted)
		--[[ A second between changes. Nobody moves a settings row faster than
		     that, and this is the other remote that ends in a replicated
		     attribute write. ]]
		if not stateRequestAllowed(player, "difficulty", 1.0) then
			return
		end
		local choice = SettingsConfig.coerce("difficulty", wanted)
		if typeof(choice) ~= "string" then
			return
		end
		Attributes.set(player, Attributes.Player.Difficulty, choice)
	end)

	serviceTrove:connect(Remotes.Event.BeginInteract.OnServerEvent, function(player, target)
		-- Other systems (doors, level triggers) listen on this remote too; an
		-- unrecognised target is silently not ours.
		if typeof(target) == "Instance" and not Habits.paused(player) then
			self:_beginInteract(player, target)
		end
	end)

	serviceTrove:connect(Remotes.Event.CancelInteract.OnServerEvent, function(player)
		local record = records[player]
		if record then
			self:_cancelInteraction(record)
		end
	end)

	--[[
		Pings. A player's game says where it was looking and at which part; what
		that is and what it is called are worked out here (CalloutConfig), so a
		mark can only say what is really there. Everybody on the pinger's side is
		sent the answer and draws it themselves: a mark in the world, a sound, and
		the line of dialogue this used to be the whole of.

		Rate-limited per player, because the alternative is one bound key that can
		flood every teammate's screen and caption queue.
	]]
	serviceTrove:connect(Remotes.Event.PingLocation.OnServerEvent, function(player, payload)
		if typeof(payload) ~= "table" then
			return
		end
		local position = payload.position
		if typeof(position) ~= "Vector3" then
			return
		end
		-- Reject NaN and anything absurdly far away rather than trusting the ray.
		if position ~= position or position.Magnitude > 1e5 then
			return
		end

		local record = records[player]
		if not record or not mayCall(record) then
			return
		end

		if not withinReach(player, position) then
			return
		end

		--[[ The spot has to be in view for the thing there to be named, and so has the
		     thing, when it is not quite there: it may have walked on since, or it may
		     be behind the wall that was pinged. ]]
		local part, nearest = pingedPart(payload.target, position)
		local beside = (nearest - position).Magnitude > 1
		if part and not (sideSees(player, position) and (not beside or sideSees(player, nearest))) then
			part = nil
		end
		local found = CalloutConfig.describe(part, function(node: Instance): Player?
			local other = if node:IsA("Model") then resolvePlayerTarget(node) else nil
			return if other and other ~= player and sameSide(player, other) then other else nil
		end)
		sendCallout(player, {
			player = player,
			kind = found.kind,
			label = found.label,
			glyph = found.glyph,
			position = position,
			target = found.node,
		})
	end)

	--[[ And the message wheel. All that arrives is a place in
	     CalloutConfig.Phrases, and all that is sent on is the same number, once
	     Roblox's filter has let it through. The ten seconds until the next one count
	     from when it was said, and one that was not said costs none: only the short
	     clock it shares with the pings runs on, so that a server whose filter is
	     down is not asked by every key that is hammered. ]]
	serviceTrove:connect(Remotes.Event.SendCallout.OnServerEvent, function(player, index)
		if typeof(index) ~= "number" or CalloutConfig.Phrases[index] == nil then
			return
		end
		local record = records[player]
		if not record or not mayCall(record, true) then
			return
		end
		local asked = {}
		record.lineAsked = asked
		-- A line that was not said costs no turn, and whoever chose it reads why.
		local function unsaid(why: string?)
			record.lineAsked = nil
			record.lineAt = nil
			table.remove(record.messagesAt)
			Remotes.Event.Callout:FireClient(player, { player = player, phrase = index, refused = true })
			if why then
				Remotes.Event.Notice:FireClient(player, { text = why, tone = "Warn", no = true })
			end
		end
		-- An answer that takes too long is none: the moment has gone by, and without this one that never comes would
		-- leave them without a voice for the rest of their visit.
		task.delay(CalloutConfig.LineLate, function()
			if record.lineAsked == asked and records[player] == record then
				unsaid(CalloutConfig.NotSent)
			end
		end)
		local why = lineRefused(record, player, index)
		-- They may have left while Roblox was asked, or been told already, or be only watching by now.
		if records[player] ~= record or record.lineAsked ~= asked then
			return
		end
		if why or record.state == STATE.Spectating then
			unsaid(why)
			return
		end
		record.lineAsked = nil
		record.lineAt = os.clock()
		sendCallout(player, { player = player, phrase = index })
	end)

	serviceTrove:add(RunService.Heartbeat:Connect(function(dt)
		self:_step(dt)
		leaveTrails(os.clock())
	end))
end

Registry.register("SurvivorService", SurvivorService)

return SurvivorService
