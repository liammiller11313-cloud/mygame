--!nonstrict
--[[
	ExtractionService — Last Light, the extraction at the end of the final wave.

	Forty seconds before the round ends a road flare is lit on one of the map's
	supply-drop pads, or on open ground the game has found itself where the map
	has none, far enough from the team that getting there is a
	decision; its red pillar goes up, and the arrow every survivor already
	follows reads EVAC. At fifteen seconds the horde turns toward the light. At
	ten a searchlight drops onto the pad out of the dark. When the clock hits
	zero, everybody inside the circle, on their feet or downed, is EXTRACTED.
	Everybody else who held out HELD THE LINE and wins exactly as they always
	did: this is a bonus, never a second way to lose.

	── WHERE IT HOOKS IN ─────────────────────────────────────────────────────
	RoundService calls resolve() inside endRound, on a Victory, BEFORE the
	RoundEnded remote goes out, so the results poster can say which of the two a
	player got; ProgressionService asks wasExtracted() for the XP. The pads are
	the map's own Events/SupplyDrops parts (Support.dropPoints). A map without
	any needs no work either: Events/OpenGround finds the places at the prep, and
	SearchLead seconds before the flare Roblox's pathfinder is asked for a way
	from the team to one of them. No way, no flare. Never on a map under a roof.

	The arrow is shared with the puzzle rooms (PuzzleService), so this only ever
	clears an arrow it put up itself.

	── WHAT IS ON THE GROUND ───────────────────────────────────────────────────
	Three road flares lashed into a tripod (Assets/FlareModel), burning over the
	pad's center, and a red circle round them whose outer edge is the one that
	counts (Assets/LightMarks), with EVAC written in it and light sticks stood
	along it, as a landing zone is marked in the field: a team running in can
	see where the light counts before the searchlight shows them. With nothing
	on the ground, the edge of the circle was a guess until the HUD lit. Above
	them it is light and sound: the pillar, the smoke, and at ten seconds the
	searchlight, a lamp off to one side aimed at the pad. There is no helicopter
	behind it, which is cheaper on a phone and scarier in the dark. All of it is
	parts, particles, beams and lights built in code, so there is no asset to
	upload or to go missing.

	── WHO IS IN THE LIGHT, BEFORE THE BELL ────────────────────────────────────
	The circle used to be asked about exactly once, at zero, and the answer was
	a line on the results poster: a team ran at a flare for forty seconds with
	no way to know whether where they stood would count. So from the flare on,
	the same test resolve() uses is asked five times a second for every
	survivor still in the fight, and the answer is published on each of them as
	Attributes.Player.InLight — written only when it flips. The HUD draws IN
	THE LIGHT from it (LastLightController) and the countdown's caption reads
	it; neither measures anything itself, so the box can never light for
	somebody the bell is about to call HELD THE LINE. It goes back to false the
	moment the round ends, the map changes or the server returns to the lobby.

	Numbers in GameModeConfig.Extraction. Off in Versus and in Campaign.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AbilityConfig = require(Shared.Config.AbilityConfig)
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local RigUtil = require(Shared.Util.RigUtil)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local FlareModel = require(script.Parent.Parent.Assets.FlareModel)
local LightMarks = require(script.Parent.Parent.Assets.LightMarks)
local OpenGround = require(script.Parent.Parent.Events.OpenGround)
local Support = require(script.Parent.Parent.Events.Support)

local CONFIG = GameModeConfig.Extraction
local GA = Attributes.Game
local PA = Attributes.Player

--[[ How often the circle is asked about once the flare is down: five times a
     second, so a survivor who steps over the line sees the box answer inside a
     fifth of a second plus the trip to their screen. A handful of distance
     checks and one survivor list per tick — the list is the only allocation,
     and it is the same call resolve() makes once. ]]
local LIGHT_INTERVAL = 0.2

--[[ How far from the team a supply drop on found ground lands (Events/SupplyDrop has the same
     two numbers), and so where the ways are asked for as each wave starts. ]]
local DROP_NEAR, DROP_FAR = 60, 220
--[[ Seconds after a round's prep opens before the open ground is looked for: Campaign's own finder
     runs as it opens, and the two must not land in one frame. ]]
local GROUND_AFTER = 4

local FLARE_COLOR = Color3.fromRGB(255, 70, 50)
local SEARCHLIGHT_COLOR = Color3.fromRGB(235, 242, 255)
local PILLAR_HEIGHT = 140
--[[ Low enough to reach the pad: Roblox clamps every Light's Range to 60
     studs and the light is gone at its range, so a head 60 up lit nothing. ]]
local SEARCHLIGHT_HEIGHT = 36
--[[ The searchlight's cone: its SpotLight's Angle (the whole cone, so a half
     angle of 22.5 degrees, which lights a circle about as wide as the
     extraction's on the pad), and where the visible shaft of it ends, this
     far over the pad. Not on the pad: the shaft is made of camera-facing
     Beams, flat ribbons turned toward each viewer, and run down to the floor
     it was as wide as the circle there and stood between every survivor in
     the circle and the flare, a see-through sheet across the ground, the
     horde and the team, turning as they turned. Ending it over the head of
     anybody the circle counts (RadiusHeight over the pad, plus a tall
     avatar's eye) keeps it a shaft of light coming down out of the dark;
     the light itself still reaches the pad, and the pool it throws there is
     what shows where it lands. ]]
local SEARCHLIGHT_ANGLE = 45
local SEARCHLIGHT_SHAFT_END = CONFIG.RadiusHeight + 7
--[[ What is seen of it is off to one side: this far from over the pad, a lamp
     this wide with a glare round it this wide, and the shaft slanting down out
     of it toward the pad. Straight over the pad it stood round the red pillar
     like a shade on a lamp. The light on the ground stays straight above, so
     that its pool is the circle. ]]
local SEARCHLIGHT_ASIDE = 12
local SEARCHLIGHT_LAMP = 1.5
local SEARCHLIGHT_GLARE = 10
-- How much of the cone the shaft fills: the heart of it, the only part bright enough to see in the air.
local SEARCHLIGHT_HEART = 0.66

--[[ How wide the pillar is at its foot, narrow so that it hides little of the
     fire it rises out of, and at its top, where it has faded out. Wider there on
     purpose: a beam's width runs straight from one end to the other, and a
     pillar narrow all the way up was about 40 percent fainter from across the
     map. ]]
local PILLAR_FOOT_WIDTH = 1.6
local PILLAR_TOP_WIDTH = 3.1
-- How far under the burning ends it starts, so that it has come in by the flames.
local PILLAR_SUNK = 1.4
-- The part the light, the sparks and the smoke hang in, between the burning ends.
local FLAME_SIZE = Vector3.new(0.8, 0.2, 0.8)

--[[ The floor under the pad is searched for from this far over the pad's
     centre down to this far under it. The rise is small on purpose: an awning
     or a balcony over the pad must never answer, and RaycastUtil.groundAt's
     own default starts ten studs up, higher than a shop awning. ]]
local FLOOR_RISE = 3
local FLOOR_DEPTH = 6
--[[ The steepest floor the flare leans with (the floor normal's Y): about 37
     degrees. Anything steeper reads as level, so it never leans with a wall
     or a step's edge. ]]
local FLOOR_UP = 0.8
-- At most this many parts nobody can see or stand on are looked through on the way down.
local FLOOR_GHOSTS = 6

-- The band on the ground that marks the circle: this wide inward from its edge, and this see-through.
local BAND_WIDTH = 0.8
local BAND_TRANSPARENCY = 0.4
local BAND_TICKS = 12
--[[ The word in the circle, on the side the team comes from: how far from the
     middle, how wide and how deep, all beside the circle's radius. Much deeper
     than letters are, as a road's are drawn: somebody running at them sees the
     ground almost edge on. ]]
local WORD_OUT = 0.54
local WORD_ACROSS = 0.64
local WORD_DEEP = 0.47
local WORD_COLOR = Color3.fromRGB(255, 214, 196)
local WORD_TRANSPARENCY = 0.35
--[[ The light sticks along the band: how many, how far from upright they stand
     at the most, in degrees, and how far their floor may be from the circle's.
     One that would stand further up or down marks nothing, so it is left out. ]]
local STICKS = 12
local STICK_LEAN = 7
local STICK_STEP = 2.5

-- Engine textures, which ship with every client and cannot fail to load mid-round.
local FIRE_TEXTURE = "rbxasset://textures/particles/fire_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local ExtractionService = {}

local serviceTrove = Trove.new()
local random = Random.new()

--[[ The final wave's extraction, from the flare to the result. Reset per round. ]]
local state = {
	armed = false, -- in the final wave of a co-op round
	pad = nil :: Vector3?,
	-- The look for open ground on a map with no pads: { done, spot }. See beginSearch.
	search = nil :: any,
	flared = false,
	lured = false,
	lit = false,
	effects = nil :: any, -- a Trove of the flare, its circle and the searchlight
	way = Vector3.zAxis, -- the flat way the team runs in, from when the flare went up
	extracted = {} :: { [Player]: boolean },
	happened = false, -- a flare went up this round
	lightAt = 0, -- os.clock() of the next InLight pass
}

--[[ The survivors this service has published InLight = true on, and the pass
     each one was last seen alive in. A survivor who dies in the circle drops
     out of getAliveSurvivors, so they are never asked about again — `seen`
     going stale is how their light is put out rather than left burning on a
     body. Both keyed by Player and emptied when they leave. ]]
local lit: { [Player]: boolean } = {}
local seen: { [Player]: number } = {}
local pass = 0

--[[
	A Studio test run (ExtractionService:debugRun, set off by FL_DebugTest
	"LastLight"), or nil.

	It borrows `state` and step() whole, so what a tester sees is the real
	sequence from the real code. This holds only what a test run cannot take
	from the round: its own clock in place of FL_RoundEndsAt (`endsAt`, held
	through a pause from `steppedAt`), the pad it chose up front so it could
	say where, and the arrow it found up (`arrow`, `arrowLabel`) so it can put
	that back. While it is set, resolve() and wasExtracted() answer nobody.
]]
local testRun: any = nil

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[ExtractionService] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function say(text: string, duration: number?)
	local round = Registry.find("RoundService")
	if round and typeof(round.announce) == "function" then
		round:announce("RADIO", text, duration)
	end
end

local function setWaypoint(position: Vector3?)
	if position then
		Workspace:SetAttribute(GA.WaypointPosition, position)
		Workspace:SetAttribute(GA.WaypointLabel, CONFIG.Label)
	elseif Workspace:GetAttribute(GA.WaypointLabel) == CONFIG.Label then
		-- Only our own arrow comes down; a puzzle room's is the puzzle's.
		Workspace:SetAttribute(GA.WaypointPosition, nil)
		Workspace:SetAttribute(GA.WaypointLabel, "")
	end
end

local function clearEffects()
	if state.effects then
		state.effects:destroy()
		state.effects = nil
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  The circle
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Whether `player` is standing in the light over `pad`: within Radius of its
	centre across the ground and RadiusHeight of it up or down. On their feet or
	on the floor, it is the same question — carrying a friend into the beam is
	what this exists for, and a downed body's root is where the body is.

	The ONE test. resolve() asks it at the bell and the InLight pass asks it
	five times a second before that, so what the box says and what the poster
	says cannot disagree. No character, no root: not in the light.
]]
local function inLight(player: Player, pad: Vector3): boolean
	local character = player.Character
	local root = character and RigUtil.getRoot(character)
	if not root then
		return false
	end
	local offset = root.Position - pad
	-- Across the ground only; the height has its own, looser limit.
	local flat = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
	return flat <= CONFIG.Radius and math.abs(offset.Y) <= CONFIG.RadiusHeight
end

--[[ Publishes one survivor's answer, only when it is not already the answer
     published. True is remembered in `lit` so it can be put out later. ]]
local function setInLight(player: Player, value: boolean)
	if (lit[player] == true) == value then
		return
	end
	lit[player] = if value then true else nil
	player:SetAttribute(PA.InLight, value)
end

--[[ One pass: every survivor still in the fight is asked, and anybody lit on an
     earlier pass who is no longer in the fight — dead in the circle, or gone to
     spectating — goes dark. ]]
local function refreshLight(pad: Vector3)
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return
	end
	pass += 1
	for _, player in survivors:getAliveSurvivors() do
		seen[player] = pass
		setInLight(player, inLight(player, pad))
	end
	-- Clearing a key while walking the table is the one write Lua allows mid-walk.
	for player in lit do
		if seen[player] ~= pass then
			setInLight(player, false)
		end
	end
end

--[[ Every light out. Walks the whole server rather than only `lit`, so a player
     somehow left showing true — whatever wrote it — is put back as well: false
     for everybody is what the round ending, a map change and the lobby all
     promise. A handful of reads, a few times a round. ]]
local function clearLight()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(PA.InLight) == true then
			player:SetAttribute(PA.InLight, false)
		end
	end
	table.clear(lit)
	table.clear(seen)
	state.lightAt = 0
end

local function reset()
	testRun = nil -- a test run ends here with the rest, and endDebug comes through here too
	clearEffects()
	clearLight()
	if state.flared then
		setWaypoint(nil)
	end
	state.armed = false
	state.pad = nil
	state.search = nil -- one still waiting for its path finds it is not the search any more
	state.way = Vector3.zAxis
	state.flared = false
	state.lured = false
	state.lit = false
	state.happened = false
	table.clear(state.extracted)
end

--[[ A test run's clock: the end it counts down to, held while the round is
     paused the way RoundService holds FL_RoundEndsAt for the real one, by
     adding each paused step back on. ]]
local function debugClock(run: any): number
	local now = serverNow()
	if Workspace:GetAttribute(GA.Paused) == true then
		run.endsAt += math.max(now - run.steppedAt, 0)
	end
	run.steppedAt = now
	return run.endsAt
end

--[[
	Calls off a test run's lure, for every infected still walking to `pad`.

	InfectedService:lure hands each body in range the pad and a deadline
	(InfectedBrain:lureTo), and nothing takes that back early. A run cut short
	after its lure would leave them walking to the light for the rest of it,
	into whatever cut the run short: the final wave starting, or the round
	ending.

	Only a body whose point IS the pad is touched. One that was never lured
	has no point, and one a pipe bomb or a Witch has called since has that
	point instead, so both are left exactly as they are. The deadline goes to
	zero and nothing else changes: each brain's next think takes its own
	expiry path, the one a lure that runs out takes, and picks a survivor as
	it would have done when the lure ran out.
]]
local function unlure(pad: Vector3)
	local infected = Registry.find("InfectedService")
	if not infected or typeof(infected.getAlive) ~= "function" or typeof(infected.getBrain) ~= "function" then
		return
	end
	for _, model in infected:getAlive() do
		local brain = infected:getBrain(model)
		if brain and brain.lurePosition == pad then
			brain.lureUntil = 0
		end
	end
end

--[[
	Ends a test run, at its zero or early, and puts back all it borrowed.

	reset() takes it all down, exactly as for a map change: the flare and the
	searchlight, everybody's InLight, the EVAC arrow, and every field of
	`state` step() wrote, including any added later. `extracted` is emptied
	with them and holds nothing here: resolve() fills it only at a Victory,
	never while a test run is on, and wave 1 has emptied it since the last.

	Cut short after its lure (`why` given, `state.lured` set), the horde it
	called goes back to hunting as well (unlure), asked before reset() clears
	the flag. At its zero there is nothing to call off: the lure was set for
	the time that was left, so it runs out with the run.

	Then the arrow goes back to what it pointed at before the run (a loot room,
	say) when `restoreArrow` is set, which is whenever the round goes on. When
	the round has ended it only comes down, as the real one's does:
	PuzzleService has cleared its own arrow by then, and putting a room back
	would point the scoreboard at it.
]]
local function endDebug(restoreArrow: boolean, why: string?)
	local run = testRun
	if not run then
		return
	end
	local lured = why ~= nil and state.lured
	reset()
	if lured then
		unlure(run.pad)
	end
	if
		restoreArrow
		and typeof(run.arrow) == "Vector3"
		and run.arrowLabel ~= CONFIG.Label
		and Workspace:GetAttribute(GA.WaypointPosition) == nil
	then
		Workspace:SetAttribute(GA.WaypointPosition, run.arrow)
		Workspace:SetAttribute(GA.WaypointLabel, tostring(run.arrowLabel or ""))
	end
	if why then
		print(
			string.format(
				"[ExtractionService] FL_DebugTest LastLight: ended early, %s; nothing was recorded%s and "
					.. "everything is put back",
				why,
				if lured then ", the horde it lured is let go" else ""
			)
		)
	end
end

--[[ A test run's zero. Who the bell WOULD call, by the same test resolve()
     asks, said in the Output and nowhere else: EXTRACTED for each survivor in
     the light, HELD THE LINE for every other player, which is what each one's
     results poster would read on a Victory. Then everything is put back. ]]
local function finishDebug(pad: Vector3)
	local survivors = Registry.find("SurvivorService")
	local alive = if survivors and typeof(survivors.getAliveSurvivors) == "function"
		then survivors:getAliveSurvivors()
		else {}
	local extracted, held = {}, {}
	for _, player in Players:GetPlayers() do
		if table.find(alive, player) and inLight(player, pad) then
			table.insert(extracted, player.Name)
		else
			table.insert(held, player.Name)
		end
	end
	print(
		string.format(
			"[ExtractionService] FL_DebugTest LastLight: zero. Would be EXTRACTED: %s. Would have HELD THE "
				.. "LINE: %s. A test run records nothing (no extraction, no XP, nothing in the results), "
				.. "and everything is put back",
			if #extracted > 0 then table.concat(extracted, ", ") else "nobody",
			if #held > 0 then table.concat(held, ", ") else "nobody"
		)
	)
	endDebug(true, nil)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The pad, the flare, its circle and the searchlight
-- ════════════════════════════════════════════════════════════════════════════

--[[ The one of `pads` that is a fair run from `centre`: any in the distance
     band, at random so the same map does not always send the team the same way.
     With none in the band, the one that misses it by least, within reason. ]]
local function fairRun(pads: { BasePart }, centre: Vector3): Vector3?
	local inBand: { Vector3 } = {}
	local nearest, nearestMiss = nil, math.huge
	for _, part in pads do
		local distance = (part.Position - centre).Magnitude
		if distance >= CONFIG.MinDistance and distance <= CONFIG.MaxDistance then
			table.insert(inBand, part.Position)
		end
		local miss = math.abs(distance - math.clamp(distance, CONFIG.MinDistance, CONFIG.MaxDistance))
		if miss < nearestMiss then
			nearest, nearestMiss = part.Position, miss
		end
	end
	if #inBand > 0 then
		return inBand[random:NextInteger(1, #inBand)]
	end
	--[[ None in the band: the pad that misses it by least, but not one so far
	     off it that the run is either impossible in forty seconds or free. ]]
	if nearest and nearestMiss <= CONFIG.MinDistance * 0.5 then
		return nearest
	end
	return nil
end

-- Where a supply drop's crate stands right now, or nil.
local function landedCrate(): Vector3?
	local crate = Workspace:FindFirstChild("FL_SupplyCrate")
	return if crate and crate:IsA("Model") then crate:GetPivot().Position else nil
end

--[[ Open ground for the flare on a map with no pads: in the distance band, clear of a crate that is
     lying there, and with a way to it on foot. Yields while the paths are worked out. ]]
local function findGround(): (Vector3?, string)
	local landed = landedCrate()
	return OpenGround.find(
		CONFIG.MinDistance,
		CONFIG.MaxDistance,
		if landed then { landed } else nil,
		CONFIG.Radius * 2
	)
end

--[[ Starts looking, on a thread of its own: step() runs on the frame and must not wait for a path.
     A search that a reset has overtaken finds that it is not state.search and is dropped. ]]
local function beginSearch()
	local search = { done = false, spot = nil :: Vector3?, why = "" }
	state.search = search
	task.spawn(function()
		local ok, spot, why = pcall(findGround)
		if state.search ~= search then
			return
		end
		search.spot = if ok then spot else nil
		search.why = if ok then why else tostring(spot)
		search.done = true
	end)
end

--[[ What the search came to, when the flare is due: the place; or nil with `wait` true while the
     answer is still coming. The team has had SearchLead seconds to walk since it was asked for, so
     a place that is now under their feet or out of the band is looked for once more. Past
     SearchLate the run would be too short for a new one, and what there is is taken. ]]
local function groundFound(remaining: number): (Vector3?, boolean)
	local search = state.search
	local inTime = remaining > CONFIG.FlareAt - CONFIG.SearchLate
	if not search.done then
		return nil, inTime
	end
	local centre = Support.teamCentre()
	local spot = search.spot
	if spot and centre and inTime then
		local distance = (spot - centre).Magnitude
		if
			distance < CONFIG.MinDistance * 0.5
			or distance > CONFIG.MaxDistance + CONFIG.MinDistance * 0.5
		then
			beginSearch()
			return nil, true
		end
	end
	if not spot then
		warnOnce(
			"noground",
			"no extraction this round: this map has no Events/SupplyDrops parts, and the game found no open "
				.. "ground the team can walk to ("
				.. search.why
				.. ")"
		)
	end
	return spot, false
end

--[[ The pad the flare goes up on. A supply drop lands on the same pads and can
     still be there (Events/Events/SupplyDrop), and lit on that pad the flares
     would burn inside its crate: so not that one, unless no other will do. Nil
     on a map with no pad that will. ]]
local function pickPad(): Vector3?
	local pads = Support.dropPoints()
	local centre = Support.teamCentre()
	if #pads == 0 or not centre then
		return nil
	end
	local landed = landedCrate()
	local clear, crated = {}, {}
	for _, part in pads do
		local under = landed ~= nil and (part.Position - landed).Magnitude < CONFIG.Radius
		table.insert(if under then crated else clear, part)
	end
	local pad = fairRun(clear, centre) or fairRun(crated, centre)
	if not pad then
		warnOnce(
			"band",
			"no supply-drop pad on this map is a fair run from where the team stood; no extraction this round"
		)
	end
	return pad
end

--[[ An invisible part for lights and effects to hang on; the searchlight's lamp
     is one that is made to show. Like everything else Last Light puts in the
     world (FlareModel, LightMarks) it is anchored, and it never collides, never
     answers a raycast and never registers a touch, because all of it sits in
     the middle of the last fight of the round. A flare a survivor stubs a foot
     on, a holder that stops a shot meant for the zombie behind it, or a touch
     that lands on it instead of on a body would each be a bug nobody could see
     the cause of. ]]
local function holder(name: string, size: Vector3, position: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.new(position)
	part.Parent = parent
	return part
end

--[[ What is not floor. Bodies are not: every character, the horde (alive and
     dead) and the gore, or the flare could come down on a corpse's back. Nor
     is this service's own folder, though nothing in it answers a raycast. ]]
local function notFloor(folder: Instance): { Instance }
	local ignore: { Instance } = { folder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	--[[ Asked of GoreService rather than found by name, as EnchantService does,
	     so renaming the folder cannot quietly let bodies back in. ]]
	local gore = Registry.find("GoreService")
	if gore and typeof(gore._folder) == "Instance" then
		table.insert(ignore, gore._folder)
	end
	--[[ Nor is anything lying on the pad. Every pickup's visible parts answer a
	     raycast (the TAKE prompt needs them to), so a dropped gun or a thrown
	     Wally at the pad's centre would carry the flare, and the band with it,
	     up onto its back for the whole forty seconds; a placed turret the same. ]]
	for _, tag in { Attributes.PickupTag, AbilityConfig.TurretTag } do
		for _, item in CollectionService:GetTagged(tag) do
			table.insert(ignore, item)
		end
	end
	return ignore
end

--[[
	The floor under `point`: under the pad's center, for the flare to stand on
	and the circle to lie on, and under each light stick.

	Not the pad's own center: a pad laid flush with the ground has its center
	half its thickness under the floor, and one left a little proud floats. So
	the floor is found straight down from FLOOR_RISE over the point to
	FLOOR_DEPTH under it. A part nobody can see or stand on (a zone, a marker
	left in the map) is looked through, and goes on `ignore` for the next point.

	Returns the floor, nil with none there, and its normal, with any floor
	steeper than FLOOR_UP read as level.
]]
local function floorUnder(point: Vector3, ignore: { Instance }): (Vector3?, Vector3)
	for _ = 0, FLOOR_GHOSTS do
		local floor, normal, part = RaycastUtil.groundAt(point, FLOOR_DEPTH, ignore, FLOOR_RISE)
		if not part or part.CanCollide or part.Transparency < 1 then
			return floor, if normal and normal.Y >= FLOOR_UP then normal else Vector3.yAxis
		end
		table.insert(ignore, part)
	end
	return nil, Vector3.yAxis
end

--[[ The frame the flare is built in: its origin on the floor, Y out of the
     floor, and X turned to `heading` about that. The heading is laid along the
     floor before it is used, and on a floor no steeper than FLOOR_UP what is
     left of it is never shorter than 0.8, so it always points somewhere. ]]
local function standingFrame(floor: Vector3, normal: Vector3, heading: number): CFrame
	local flat = Vector3.new(math.cos(heading), 0, math.sin(heading))
	local along = (flat - normal * flat:Dot(normal)).Unit
	return CFrame.fromMatrix(floor, along, normal)
end

--[[
	The tripod of road flares (FlareModel) on `frame`, burning. Each of the three
	burns at its own end; the sparks and the smoke come off all of them, the red
	light hangs in their flames, and the pillar rises out of the same place and
	reads through fog from across the map.
]]
local function burningFlare(frame: CFrame): Model
	local flare, burning = FlareModel.build(frame)

	--[[ In the middle of the burning ends, upright whatever the floor is doing,
	     so its Top is the sky's: the smoke climbs and the pillar stands straight
	     up. ]]
	local flame = holder("Flame", FLAME_SIZE, frame * Vector3.new(0, FlareModel.TipHeight, 0), flare)
	local light = Instance.new("PointLight")
	light.Color = FLARE_COLOR
	light.Range = 26
	light.Brightness = 3
	light.Shadows = false
	light.Parent = flame

	--[[ ParticleEmitters rather than Fires: a Fire's Size stops at 2, a bonfire
	     on a stick this thick. Quick, bright licks out of each burning end, the
	     way it points, white at the root and red at the top. ]]
	for _, tip in burning do
		local fire = Instance.new("ParticleEmitter")
		fire.Name = "Fire"
		fire.Texture = FIRE_TEXTURE
		fire.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 206, 186)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 96, 72)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 24, 20)),
		})
		fire.LightEmission = 1
		fire.LightInfluence = 0
		fire.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.42),
			NumberSequenceKeypoint.new(0.3, 0.62),
			NumberSequenceKeypoint.new(1, 0.12),
		})
		fire.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.6, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
		fire.Lifetime = NumberRange.new(0.28, 0.5)
		fire.Rate = 14
		fire.Speed = NumberRange.new(2, 3.6)
		fire.Acceleration = Vector3.new(0, 4, 0)
		fire.SpreadAngle = Vector2.new(6, 6)
		fire.Rotation = NumberRange.new(0, 360)
		fire.RotSpeed = NumberRange.new(-90, 90)
		-- Drawn a little toward the camera, so it shows in front of the end it starts inside.
		fire.ZOffset = 0.2
		fire.Parent = tip
	end

	-- Sparks spat off the ends that fall back round them, as a flare's do.
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Texture = SPARK_TEXTURE
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 236, 214), Color3.fromRGB(255, 110, 70))
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Size = NumberSequence.new(0.18, 0)
	sparks.Lifetime = NumberRange.new(0.35, 0.8)
	sparks.Rate = 34
	sparks.Speed = NumberRange.new(6, 12)
	sparks.SpreadAngle = Vector2.new(50, 50)
	sparks.Acceleration = Vector3.new(0, -35, 0)
	sparks.Drag = 2
	sparks.Parent = flame

	--[[ Smoke with the smoke texture: an emitter given none draws the sparkle
	     star. Thin and small where it leaves the fire, so it never hides the
	     flare it comes from, then thick as it climbs. ]]
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = SMOKE_TEXTURE
	smoke.Color = ColorSequence.new(Color3.fromRGB(255, 120, 100), Color3.fromRGB(90, 40, 40))
	smoke.LightEmission = 0.4
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.25, 2.2),
		NumberSequenceKeypoint.new(1, 6.5),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.25, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Rate = 10
	smoke.Speed = NumberRange.new(4, 6)
	smoke.SpreadAngle = Vector2.new(10, 10)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = flame

	--[[ The pillar, out of the fire into the sky. Its beams face the camera, so
	     from inside it, standing on the flare, it is a red sheet across the
	     lens: every screen fades it, the smoke, and the searchlight's shaft,
	     where its own camera stands in or beside them (client Effects/
	     LastLightBeams), and this is built the same for everybody. ]]
	local foot = Instance.new("Attachment")
	foot.Name = "PillarFoot"
	foot.Position = Vector3.new(0, -PILLAR_SUNK, 0)
	foot.Parent = flame
	local sky = Instance.new("Attachment")
	sky.Name = "Sky"
	sky.Position = Vector3.new(0, PILLAR_HEIGHT, 0)
	sky.Parent = flame
	LightMarks.column(foot, sky, FLARE_COLOR, PILLAR_FOOT_WIDTH, PILLAR_TOP_WIDTH)
	return flare
end

--[[
	The flare, and the circle it marks, in Workspace.FL_Extraction until
	clearEffects.

	The burning tripod (burningFlare) stands on the floor under the pad's
	center, tilted with it and turned at random.

	Round it is the circle, centered on the pad itself, the very point inLight
	measures from, and its OUTER edge is the line: inLight measures where a
	survivor's root is, and a root over any part of the band is within Radius,
	so standing on the band is standing in the light. EVAC is written in it the
	right way up for the team it is calling, and light sticks stand along the
	band, each on its own floor, so the circle still reads where a curb or a
	slope hides the band.

	One light and no shadows: about forty seconds, on every phone in the server.
]]
local function lightFlare(pad: Vector3)
	clearEffects()
	local trove = Trove.new()
	state.effects = trove

	local folder = Instance.new("Folder")
	folder.Name = "FL_Extraction"
	folder.Parent = Workspace
	trove:add(folder)

	-- With no floor under the pad, its center is the answer.
	local ignore = notFloor(folder)
	local found, normal = floorUnder(pad, ignore)
	local floor = found or pad
	local center = Vector3.new(pad.X, floor.Y, pad.Z)

	burningFlare(standingFrame(floor, normal, random:NextNumber(0, math.pi * 2))).Parent = folder

	-- The flat way the team runs in, which the word is read along.
	local team = Support.teamCentre()
	local way = if team then Vector3.new(pad.X - team.X, 0, pad.Z - team.Z) else Vector3.zAxis
	way = if way.Magnitude > 1 then way.Unit else Vector3.zAxis
	state.way = way
	local radius = CONFIG.Radius
	LightMarks.ring("Circle", center, way, {
		radius = radius,
		band = BAND_WIDTH,
		color = FLARE_COLOR,
		clear = BAND_TRANSPARENCY,
		ticks = BAND_TICKS,
	}, folder)
	LightMarks.word(CONFIG.Label, center - way * radius * WORD_OUT, way, {
		across = radius * WORD_ACROSS,
		deep = radius * WORD_DEEP,
		color = WORD_COLOR,
		clear = WORD_TRANSPARENCY,
	}, folder)

	-- Half a step round from `way`, so none stands in front of the word.
	local lean = math.rad(STICK_LEAN)
	for index = 1, STICKS do
		local bearing = CFrame.Angles(0, (index - 0.5) * math.pi * 2 / STICKS, 0)
		local at = center + bearing:VectorToWorldSpace(way) * (radius - BAND_WIDTH / 2)
		local ground = floorUnder(at, ignore)
		if ground and math.abs(ground.Y - center.Y) <= STICK_STEP then
			local tilt = CFrame.Angles(random:NextNumber(-lean, lean), 0, random:NextNumber(-lean, lean))
			local stick = FlareModel.stake(CFrame.new(ground) * tilt)
			stick.Parent = folder
		end
	end
end

--[[ A white light onto the pad from above, and out of the dark beside it the
     lamp it seems to come from, as if from something hovering there that nobody
     ever sees. ]]
local function dropSearchlight(pad: Vector3)
	local trove = state.effects
	local folder = Workspace:FindFirstChild("FL_Extraction")
	if not trove or not folder then
		return
	end
	local above = pad + Vector3.yAxis * SEARCHLIGHT_HEIGHT
	local head = holder("Searchlight", Vector3.one * 0.2, above, folder)
	-- Straight down, with an up vector that is not parallel to it.
	head.CFrame = CFrame.lookAt(head.Position, pad, Vector3.zAxis)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Color = SEARCHLIGHT_COLOR
	-- Wide enough that the lit circle covers the extraction radius: a half
	-- angle of atan(14 / 36) is about 21 degrees.
	spot.Angle = SEARCHLIGHT_ANGLE
	spot.Range = 60
	spot.Brightness = 6
	spot.Shadows = false
	spot.Parent = head

	--[[ The lamp hangs left or right of the way the team runs in, which shows
	     them its shaft from the side; or on the first side round from there with
	     open air between it and the pad's middle, so that it never shines out of
	     a wall; straight above with none. ]]
	local over = pad + Vector3.yAxis * SEARCHLIGHT_SHAFT_END
	local at = above
	local ignore = notFloor(folder)
	local across = state.way:Cross(Vector3.yAxis) * (if random:NextNumber() < 0.5 then -1 else 1)
	for side = 0, 7 do
		local turned = CFrame.Angles(0, side * math.pi / 4, 0):VectorToWorldSpace(across)
		local beside = above + turned * SEARCHLIGHT_ASIDE
		if RaycastUtil.hasLineOfSight(over, beside, ignore) then
			at = beside
			break
		end
	end
	local lamp = holder("Lamp", Vector3.one * SEARCHLIGHT_LAMP, at, folder)
	lamp.Shape = Enum.PartType.Ball
	lamp.Material = Enum.Material.Neon
	lamp.Color = SEARCHLIGHT_COLOR
	lamp.Transparency = 0

	-- Its glare: always two of them, one coming as the other goes, so that it holds steady.
	local glare = Instance.new("ParticleEmitter")
	glare.Name = "Glare"
	glare.Texture = SPARK_TEXTURE
	glare.Color = ColorSequence.new(SEARCHLIGHT_COLOR)
	glare.LightEmission = 1
	glare.LightInfluence = 0
	glare.Size = NumberSequence.new(SEARCHLIGHT_GLARE)
	glare.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	glare.Lifetime = NumberRange.new(1)
	glare.Rate = 2
	glare.Speed = NumberRange.new(0)
	glare.LockedToPart = true
	glare.ZOffset = 1 -- in front of the lamp it hangs in
	glare.Parent = lamp

	local from = Instance.new("Attachment")
	from.Parent = lamp
	--[[ Parented BEFORE the world position is set. An attachment with no parent
	     stores a world position as its local one, and the shaft would end the
	     pad's coordinates away from the lamp, hundreds of studs off. ]]
	local to = Instance.new("Attachment")
	to.Parent = lamp
	--[[ The shaft ends SEARCHLIGHT_SHAFT_END over the pad (see there), on the line
	     from the lamp to the pad, and fades out on its way down to there. ]]
	to.WorldPosition = pad + (at - pad) * (SEARCHLIGHT_SHAFT_END / SEARCHLIGHT_HEIGHT)
	local cone = 2 * (at - to.WorldPosition).Magnitude * math.tan(math.rad(SEARCHLIGHT_ANGLE / 2))
	LightMarks.shaft(from, to, SEARCHLIGHT_COLOR, SEARCHLIGHT_LAMP, cone * SEARCHLIGHT_HEART)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The final wave's clock
-- ════════════════════════════════════════════════════════════════════════════

local function step()
	if not state.armed then
		return
	end
	local endsAt = if testRun then debugClock(testRun) else Attributes.get(Workspace, GA.RoundEndsAt, 0)
	if typeof(endsAt) ~= "number" or endsAt <= 0 then
		return
	end
	local remaining = endsAt - serverNow()
	-- A test run's zero is its own to call; the real one's is the round ending.
	if testRun and remaining <= 0 then
		finishDebug(testRun.pad)
		return
	end

	if
		not testRun
		and not state.flared
		and not state.search
		and remaining <= CONFIG.FlareAt + CONFIG.SearchLead
		and #Support.dropPoints() == 0
	then
		beginSearch()
	end

	if not state.flared and remaining <= CONFIG.FlareAt then
		local found: Vector3?, wait = nil, false
		if state.search then
			found, wait = groundFound(remaining)
			if wait then
				return
			end
		end
		state.flared = true
		local pad = if testRun then testRun.pad elseif state.search then found else pickPad()
		if not pad then
			state.armed = false
			return
		end
		state.pad = pad
		state.happened = true
		lightFlare(pad)
		setWaypoint(pad)
		local audio = Registry.find("AudioService")
		if audio then
			audio:play("WeaponFire", Enums.Weapon.FlareGun, pad)
		end
		Support.play("Radio", pad)
		say(
			string.format(
				"We see your light. Get to the flare: %d seconds, then we're gone.",
				math.floor(math.max(remaining, 0))
			),
			4
		)
	end

	local pad = state.pad
	if not pad then
		return
	end

	-- Who is in the light, five times a second from the flare to the bell.
	local clock = os.clock()
	if clock >= state.lightAt then
		state.lightAt = clock + LIGHT_INTERVAL
		refreshLight(pad)
	end

	if not state.lured and remaining <= CONFIG.LureAt then
		state.lured = true
		local infected = Registry.find("InfectedService")
		if infected and typeof(infected.lure) == "function" then
			infected:lure(pad, CONFIG.LureRadius, CONFIG.LureAt)
		end
	end

	if not state.lit and remaining <= CONFIG.SearchlightAt then
		state.lit = true
		dropSearchlight(pad)
		Support.play("Siren", pad)
		say("Ten seconds! Get in the light!", 3)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  API
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Who made it into the light. Called by RoundService inside endRound, on a
	Victory, before the result goes out; anything later is too late for the
	poster. Upright and downed both count: carrying a friend into the beam is
	the moment this exists for. Returns the extracted players' names, and
	whether an extraction happened at all this round.
]]
function ExtractionService:resolve(): ({ string }, boolean)
	local names: { string } = {}
	local pad = state.pad
	-- A Studio test run extracts nobody, whoever asks while one is on.
	if testRun or not state.armed or not pad then
		return names, false
	end
	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getAliveSurvivors) == "function" then
		for _, player in survivors:getAliveSurvivors() do
			if inLight(player, pad) then
				state.extracted[player] = true
				table.insert(names, player.Name)
			end
		end
	end
	return names, state.happened
end

function ExtractionService:wasExtracted(player: Player): boolean
	return testRun == nil and state.extracted[player] == true
end

--[[
	Runs Last Light now, on its own clock, for a tester in Studio: the flare,
	the EVAC arrow, InLight, the lure at 15 s and the searchlight at 10 s, all
	from the real step(). At its zero it prints who WOULD have been EXTRACTED
	and who HELD THE LINE, then puts everything back. Nothing is recorded: no
	extraction, no XP, nothing in the round's results, and the round clock
	does not move, so the final wave still gets its own Last Light. A run the
	final wave would start inside is refused up front; one that wave starts on
	anyway (a hitch, a frame) is ended there, first, lure and all. Returns
	whether it started, and what to tell the tester either way. TestSwitches
	is the only caller (FL_DebugTest).

	The pad is the real pick, so the tester sees the choice a final wave from
	here would make. With no pad a fair run away, a real final wave would put
	up no flare at all; the test says so and uses the nearest pad instead.
]]
function ExtractionService:debugRun(): (boolean, string)
	if not RunService:IsStudio() then
		return false, "a test run of Last Light is Studio only"
	end
	if testRun then
		local left = math.max(testRun.endsAt - serverNow(), 0)
		return false, string.format("a test run is already on; it ends in %d s", math.ceil(left))
	end
	if not CONFIG.Enabled then
		return false, "GameModeConfig.Extraction.Enabled is off, so Last Light never runs"
	end
	local round = Registry.find("RoundService")
	local survivors = Registry.find("SurvivorService")
	if
		not round
		or not survivors
		or typeof(survivors.getAliveSurvivors) ~= "function"
		or Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress
		or #survivors:getAliveSurvivors() == 0
	then
		return false, "no round is in progress with a survivor up; start one and wait for wave 1"
	end
	local current = if typeof(round.getMode) == "function" then round:getMode() else ""
	if
		current == GameModeConfig.Modes.Versus
		or current == GameModeConfig.Modes.Campaign
		or current == GameModeConfig.Modes.EveryMan
	then
		return false, string.format("this is a %s round, and Last Light never runs in %s", current, current)
	end
	local wave = if typeof(round.getWaveIndex) == "function" then round:getWaveIndex() else 0
	if state.armed or wave >= GameModeConfig.getWaveCount() then
		return false,
			string.format(
				"this is the final wave, whose own Last Light owns the flare (%d s before the end)",
				CONFIG.FlareAt
			)
	end
	--[[ Nor one the final wave would cut short. Its start ends a run still
	     going, and a run cut short after its lure used to leave the horde
	     walking to the pad into the real final wave. Asked of RoundService's
	     own clock: the schedule offset of the last wave, less the round's
	     elapsed time, which a pause and the ready gate hold still together,
	     exactly as RoundService compares them to start that wave. ]]
	if typeof(round.getElapsed) == "function" then
		local untilFinal = GameModeConfig.getWaveStartTime(GameModeConfig.getWaveCount()) - round:getElapsed()
		if untilFinal <= CONFIG.FlareAt then
			return false,
				string.format(
					"the final wave starts in %d s, before a test run would end; wait for it",
					math.max(math.ceil(untilFinal), 0)
				)
		end
	end
	local pads = Support.dropPoints()
	local ground: Vector3? = nil
	local how = ""
	if #pads == 0 then
		--[[ The same search the final wave makes. It yields, so what was true above is asked again
		     where it matters: the round may have ended meanwhile, or a second run been asked for. ]]
		ground, how = findGround()
		if testRun or state.armed or Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress then
			return false, "the round moved on while the paths were being worked out; set it again"
		end
		if not ground then
			return false,
				"this map has no Events/SupplyDrops pads and the game found no open ground the team can walk to ("
					.. how
					.. "), so a real final wave from here has no Last Light either"
		end
	end
	local centre = Support.teamCentre()
	if not centre then
		return false, "no survivor has a character to measure the run from; set it again in a moment"
	end

	--[[ pickPad warns once a server, and says there is no extraction this
	     round, when no pad is a fair run. Neither is true of a test, and the
	     warning is the real final wave's to give, so it is held for this one
	     call and the test says it in its own words below. ]]
	local bandWarned = warned.band
	warned.band = true
	local pad = ground or pickPad()
	warned.band = bandWarned

	local where
	if ground then
		where = string.format(
			"%d studs from the team, on open ground the game found (%s)",
			math.floor((ground - centre).Magnitude),
			how
		)
	elseif pad then
		local distance = (pad - centre).Magnitude
		local inBand = distance >= CONFIG.MinDistance and distance <= CONFIG.MaxDistance
		where = string.format(
			"%d studs from the team%s",
			math.floor(distance),
			if inBand
				then string.format(" (in the %d-%d band)", CONFIG.MinDistance, CONFIG.MaxDistance)
				else string.format(
					" (no pad is in the %d-%d band; this one misses it by least, as the real pick allows)",
					CONFIG.MinDistance,
					CONFIG.MaxDistance
				)
		)
	else
		local nearest, best = pads[1].Position, math.huge
		for _, part in pads do
			local distance = (part.Position - centre).Magnitude
			if distance < best then
				nearest, best = part.Position, distance
			end
		end
		pad = nearest
		where = string.format(
			"%d studs from the team: no pad is a fair run (%d-%d studs), so a real final wave from here "
				.. "would put up no flare; this test uses the nearest pad instead",
			math.floor(best),
			CONFIG.MinDistance,
			CONFIG.MaxDistance
		)
	end

	--[[ From nothing, as the final wave's starts. Wave 1's reset() has already
	     run; it runs again so a run can never inherit a flare that is "already
	     up" and skip straight to the searchlight. step() does the rest, from
	     the flare on its next frame. ]]
	reset()
	local now = serverNow()
	testRun = {
		endsAt = now + CONFIG.FlareAt,
		steppedAt = now,
		pad = pad,
		arrow = Workspace:GetAttribute(GA.WaypointPosition),
		arrowLabel = Workspace:GetAttribute(GA.WaypointLabel),
	}
	state.armed = true
	return true,
		string.format(
			"flare at (%d, %d, %d), %s; ends in %d s",
			math.round(pad.X),
			math.round(pad.Y),
			math.round(pad.Z),
			where,
			CONFIG.FlareAt
		)
end

--[[ The flare as it burns, without its circle and in nothing yet, for
     Round/ModelLineup, which stands every model up to be looked at. ]]
function ExtractionService:flareModel(frame: CFrame): Model
	return burningFlare(frame)
end

function ExtractionService:init()
	reset()
end

function ExtractionService:start()
	local round = Registry.find("RoundService")
	if not round then
		warnOnce("noround", "RoundService is not registered; no extraction")
		return
	end

	if round.waveChanged then
		serviceTrove:add(round.waveChanged:connect(function(index: number)
			if index == 1 then
				reset()
			end
			-- Where a drop could land on a map with no pads: a few ways asked for, wave by wave.
			OpenGround.look(DROP_NEAR, DROP_FAR)
			if not CONFIG.Enabled or index ~= GameModeConfig.getWaveCount() then
				return
			end
			--[[ A Studio test run still going ends here, first, and puts back
			     what it borrowed: the final wave's Last Light is the round's
			     own and starts from nothing. ]]
			endDebug(true, "the final wave has started, and its own Last Light owns the flare")
			--[[ Off in Versus, and off in Campaign, whose finale's last wave
			     publishes this same index as its stage but ends in the
			     helicopter rather than on the clock. ]]
			local current = if typeof(round.getMode) == "function" then round:getMode() else ""
			if
				current == GameModeConfig.Modes.Versus
				or current == GameModeConfig.Modes.Campaign
				or current == GameModeConfig.Modes.EveryMan
			then
				return
			end
			state.armed = true
		end))
	end

	--[[ The round is over either way. The light and the arrow come down, and so
	     does everybody's InLight — resolve() has already asked its question by
	     the time this runs (endRound calls it before firing roundEnded). Who
	     got out is kept until the next round starts, because the payout reads
	     it after this handler has run. ]]
	if round.roundEnded then
		serviceTrove:add(round.roundEnded:connect(function()
			-- A test run cut short by a wipe: everything back, the arrow only down.
			endDebug(false, "the round ended")
			state.armed = false
			clearEffects()
			clearLight()
			if state.flared then
				setWaypoint(nil)
			end
		end))
	end

	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(function()
			OpenGround.forget()
			reset()
		end))
	end

	--[[ And whenever the server goes back to the lobby. A server that emptied
	     during the final forty seconds returns there without a roundEnded, and
	     the flare's pillar stood in the lobby and through the next prep. The
	     payout has long since read who got out by the time this fires. ]]
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		local now = Workspace:GetAttribute(GA.RoundState)
		if now == Enums.RoundState.Lobby then
			reset()
		elseif now == Enums.RoundState.Starting then
			--[[ The open ground of a map with no pads, once per map. Not for a round that has
			     neither a flare nor a random drop. ]]
			task.delay(GROUND_AFTER, function()
				local mode = Workspace:GetAttribute(GA.Mode)
				local running = Workspace:GetAttribute(GA.RoundState)
				if
					(mode == GameModeConfig.Modes.Classic or mode == GameModeConfig.Modes.Campaign)
					and (running == Enums.RoundState.Starting or running == Enums.RoundState.InProgress)
				then
					OpenGround.warm()
				end
			end)
		end
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		state.extracted[player] = nil
		lit[player] = nil
		seen[player] = nil
	end)

	serviceTrove:connect(RunService.Heartbeat, step)
end

function ExtractionService:destroy()
	serviceTrove:destroy()
	reset()
end

Registry.register("ExtractionService", ExtractionService)

return ExtractionService
