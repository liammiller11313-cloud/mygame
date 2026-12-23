--!nonstrict
--[[
	TowerPuzzles — the job a Campaign light tower asks for before it will light.

	A plain module CampaignService requires, not a registered service. Nothing
	runs at require time.

	── WHAT IT IS ──────────────────────────────────────────────────────────────
	By tower order (CampaignConfig.TowerPuzzles.Kinds): tower 1 is missing its
	fuse, a spare lies in a case nearby, and once it is in its box the wires
	behind it have to be connected; tower 2's junction box is locked, and the
	code is on a note nearby; tower 3's switches go in an order printed on a
	tag nearby; towers 4 and 5 each want one generator panel fixed at the box.
	A tower with a puzzle unlocks SEALED (Towers.seal): a blue-grey ring
	that takes no workers, stepped here instead of by Towers.step. Once solved,
	`step` says so once and CampaignService turns the tower Dark (Towers.solve),
	to be lit exactly as before; a relight never asks again.

	── WHEN ────────────────────────────────────────────────────────────────────
	  prepare   at prep, inside CampaignService:onPrep after Finale.arm: each
	            tower's kind, and where its thing goes (TowerPuzzleSpots.plan,
	            which reserves the item pads under it before the restock, as
	            this does those beside the junction box). Nothing is built, so
	            nothing can be read or taken early.
	  arm       at the unlock: the spot measured again (then its spares, whose
	            pads are reserved once one is taken, then the junction box
	            itself), the code, the order, the panel or the fuse's board
	            rolled, the props built (TowerPuzzleProps) and tagged, and the
	            amber circle put round a point near the thing.
	  onAct     a press on a tagged prop (Remotes.TowerPuzzleAct).
	  step      five times a second while the tower is Sealed: the fuse's
	            carrier watched, a fuse left lying sent home, whoever connects
	            it watched, the attributes.
	  reset     at teardown: every prop, tag, pad, attribute and throttle gone.

	── WHAT A CLIENT SEES ──────────────────────────────────────────────────────
	Tags, added and removed only here (the props never tag themselves), each
	on exactly the instance `lookup` holds, which is the instance a press must
	name as its target:
	  TowerFuseTag   the fuse's floor Model (its PrimaryPart is the hit box)
	  TowerNoteTag   the note's or the tag's Model, with FL_ClueText on it
	  TowerPanelTag  the junction box's plate, a BasePart, with FL_TowerPuzzle
	                 (the kind), FL_TowerPuzzleStep, FL_TowerIndex and, for a
	                 code, FL_PuzzleDigits
	FL_TowerIndex is on the fuse and the paper as well. On the tower model,
	each written only when it changes and left at Done once solved:
	FL_TowerPuzzle (the kind), FL_TowerPuzzleStep (Find, Carry, Connect, Done
	for the fuse; Find, Enter, Done for the code; Find, Throw, Done for the
	switches; Open, Done for a panel) and FL_TowerPuzzleShown (the code or the
	order as said, from the first read on). On the carrier's Player,
	FL_CarryingFuse = the tower's index; on whoever has the fuse's board open,
	FL_ConnectingFuse, the same.

	── A PRESS, IN ORDER ───────────────────────────────────────────────────────
	The shape; the packet floor (silent, before anything can answer, so a
	crafted client gets no outbound amplifier); the prop, known props only;
	the tower Sealed and its puzzle unsolved (after the solve, a code, a
	switches, a panel, a connect or an open press is answered ALREADY DONE, so
	a waiting panel closes); the act fitting the prop and the kind; the player
	on their feet and in reach; then the state flips, and only after it the
	sounds, the looks, the callout and the answer. A solve answers the asker
	before it untags anything, so their panel says PANEL UNLOCKED before it
	closes. The code, the order and a panel's solution never leave this
	process: no payload and no attribute carries them, and all a client learns
	is what the paper prints. (A `leave` is no press: somebody closing the
	fuse's board, often because they went down. It is never answered, and
	needs only that they had that board open.)

	── TIME ────────────────────────────────────────────────────────────────────
	The fuse's timers (an idle carrier, a dropped fuse going home, a fuse
	nobody connects) and the "Got the fuse." gap run on the puzzle's own clock,
	which only `step` advances, so a solo pause freezes them with the round.
	Cooldowns and lockouts are each player's own, on server time, which is all
	anti-spam needs.

	── THE FUSE, CARRIED LIKE WALLY ────────────────────────────────────────────
	In no inventory slot: a Player attribute and a cartridge at the hip, so
	nothing else about the carrier changes. WallyService's exits: going down,
	pinned, dead or watching drops it where they were; a wipe or leaving the
	server, where they were last seen; no floor, or water, sends it back to
	its case, and so does lying untouched for FuseReturnSeconds. Hanging from
	a ledge keeps it. A carrier who stays put for FuseIdleSeconds puts it down.
	FIT ends all of that: the fuse is in its box for good.

	── AND CONNECTED BY ANYBODY ────────────────────────────────────────────────
	The board is dealt at the unlock (Level/Puzzles/TowerFuse) and is the box's,
	not a player's. FIT hands it to whoever fitted the fuse at once, CONNECT to
	anybody after that, as it was last left: closing it hands back how its tiles
	stand (`leave`), so what is turned stays turned. Two at once each work their
	own copy and cannot get in each other's way; the first lamp lit is the
	solve. The turns a claim carries are read against the board dealt here, and
	whether they light the lamp is TowerFuse's to say.

	── NEVER SEALED FOR GOOD ───────────────────────────────────────────────────
	A prepare that throws gives no tower a puzzle; an arm that fails takes its
	props down again, and the tower unlocks straight to its white ring; a step
	that throws is abandoned (`abandon`) and the tower solved. CampaignService
	does all three, warned once. A fuse with no board to connect does its job by
	being fitted; a board that cannot be judged counts as lit; and one nobody
	has connected for FuseLetThrough, for whatever reason, is let through.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GeneratorConfig = require(Shared.Config.GeneratorConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local Pack = require(script.Parent.Parent.Parent.Level.Generators.Pack)
local TowerCode = require(script.Parent.Parent.Parent.Level.Puzzles.TowerCode)
local TowerFuse = require(script.Parent.Parent.Parent.Level.Puzzles.TowerFuse)
local TowerOrder = require(script.Parent.Parent.Parent.Level.Puzzles.TowerOrder)
local ModelKit = require(script.Parent.ModelKit)
local TowerPuzzleProps = require(script.Parent.TowerPuzzleProps)
local TowerPuzzleSpots = require(script.Parent.TowerPuzzleSpots)
local Types = require(script.Parent.Types)

type Ctx = Types.Ctx
type Tower = Types.Tower
type PuzzlePlan = Types.PuzzlePlan
type TowerPuzzle = Types.TowerPuzzle

--[[ A prop a player can press: whose it is, what it is to its puzzle, and its
     tag. `live` goes false when it is untagged (the puzzle solved, or the fuse
     taken or put back); the row itself stays until the reset, so a press that
     crossed that moment on the wire is still known (onAct): a TAKE while
     somebody else carries the fuse is told so, a code, open, switches or
     panel press after the solve is told ALREADY DONE, and the rest go
     unanswered: the carrier's own second TAKE, a TAKE on an old fuse while
     nobody carries it (dropped or sent home since), and a TAKE, READ or FIT
     after the solve. ]]
type Row = {
	tower: Tower,
	puzzle: TowerPuzzle,
	role: string, -- "fuse" | "paper" | "plate"
	tag: string,
	live: boolean,
}

local PUZZLES = CampaignConfig.TowerPuzzles
local COPY = CampaignConfig.Copy
local DEBUG = CampaignConfig.Debug
local TA = Attributes.LightTower
local PA = Attributes.Player
local PZ = Attributes.Puzzle
local STATE = Enums.SurvivorState

-- Twice the prompt's interact range, PuzzleService's reach: generous against
-- lag, and still nowhere near from across the map.
local REACH = GameConfig.Interaction.Range * 2
-- How far down a dropped fuse looks for a floor before it goes home.
local GROUND_PROBE = 60
-- How far over the point it is given ModelKit.groundBelow starts its ray (its GROUND_RISE).
local PROBE_RISE = 3
-- The water probe starts this far over the higher of the floor and the carrier.
local WATER_RISE = 4
-- How long a player's callout holds: the radio's own.
local SAY_SECONDS = 3.2
-- How far over the circle's centre the arrow points: about a survivor's chest.
local ARROW_LIFT = 3
-- Timers are compared this far short, as Towers' are.
local EPSILON = 1e-6
--[[ With no spot left (the junction tier) the fuse's case, the note or the
     tag stands on the ring's floor this far out from the box's front and this
     far along the trailer away from the Panel, so it never stands between a
     player and the box's plate, or on the Panel's supplies... ]]
local JUNCTION_OUT = 2
local JUNCTION_SIDE = 2.2
-- ...on floor no further than this above or below the ring's.
local JUNCTION_RISE = 3

-- Not standing at anything, PuzzleService's atMachine rule.
local UPRIGHT_ONLY = table.freeze({
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Pinned] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
})
--[[ The carrier drops the fuse where they are: WallyService's DROP_STATES. Not
     LedgeHanging, as with Wally: the root hangs out over the drop then, and a
     hang that times out becomes Incapacitated at the lip, which drops it there. ]]
local DROP_STATES = table.freeze({
	[STATE.Incapacitated] = true,
	[STATE.Pinned] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
})

-- Every act a press can be; true for those answered ALREADY DONE once the puzzle is solved.
local ACTS = table.freeze({
	take = false,
	read = false,
	fit = false,
	code = true,
	open = true,
	connect = true,
	leave = false,
	switches = true,
	panel = true,
})
-- The prop each act is pressed on, and the kinds of puzzle it belongs to.
local FITS = table.freeze({
	take = { role = "fuse", kinds = { Fuse = true } },
	read = { role = "paper", kinds = { Code = true, Switches = true } },
	fit = { role = "plate", kinds = { Fuse = true } },
	code = { role = "plate", kinds = { Code = true } },
	open = { role = "plate", kinds = { Fuse = true, Switches = true, Panel = true } },
	connect = { role = "plate", kinds = { Fuse = true } },
	leave = { role = "plate", kinds = { Fuse = true } },
	switches = { role = "plate", kinds = { Switches = true } },
	panel = { role = "plate", kinds = { Panel = true } },
})

local KINDS = table.freeze({ Fuse = true, Code = true, Switches = true, Panel = true })
-- The step a freshly armed puzzle starts on, and the step the first read moves it to.
local FIRST_STEP = table.freeze({ Fuse = "Find", Code = "Find", Switches = "Find", Panel = "Open" })
local READ_STEP = table.freeze({ Code = "Enter", Switches = "Throw" })
-- The junction box's face while each kind is unsolved (TowerPuzzleProps.setBox).
local BOX_LOOK =
	table.freeze({ Fuse = "NoFuse", Code = "Locked", Switches = "SwitchFault", Panel = "WiringFault" })
-- What the thing is called in a warning.
local THING_NAME = table.freeze({ Fuse = "fuse", Code = "note", Switches = "tag" })
-- By name: what Copy says goes by the map, and this file is read before there is one.
local SAY_LINE = table.freeze({
	Fuse = "SayFuse",
	Code = "SayCode",
	Switches = "SaySwitches",
	Panel = "SayPanel",
})
local CLAUSE_LINE = table.freeze({
	Fuse = "ClauseFuse",
	Code = "ClauseCode",
	Switches = "ClauseSwitches",
	Panel = "ClausePanel",
})
local ARROW_LABEL = table.freeze({ Fuse = COPY.ArrowFuse, Code = COPY.ArrowNote, Switches = COPY.ArrowTag })

local TowerPuzzles = {}

-- Every prop a player can press, by the instance that carries its tag.
local lookup: { [Instance]: Row } = {}
-- serverNow() of each player's last act past the shape check: the packet floor.
local throttle: { [Player]: number } = {}
-- The keys of this round's fuse boards (TowerFuse.key), so no two are alike.
local dealtBoards: { [string]: boolean } = {}
-- CampaignService's, handed over once (setHooks): its beat, the one CampaignBeat sender.
local hooks = { beat = nil :: any }

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Campaign.Puzzles] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function flatUnit(vector: Vector3, fallback: Vector3): Vector3
	local level = flat(vector)
	return if level.Magnitude > 1e-3 then level.Unit else fallback
end

-- Standing at `at`, looking flat toward `toward`; just standing there when the two meet.
local function facing(at: Vector3, toward: Vector3): CFrame
	local level = Vector3.new(toward.X, at.Y, toward.Z)
	if (level - at).Magnitude < 1e-3 then
		return CFrame.new(at)
	end
	return CFrame.lookAt(at, level)
end

--[[ The floor beside a junction box, just out from its front and along the
     trailer away from the Panel, on the ring's floor: where the thing goes on
     the junction tier, and the circle once the fuse is in its box. The paper
     faces out, so a player standing back from the box reads it. ]]
local function besideBox(tower: Tower, plan: PuzzlePlan): (Vector3, CFrame)
	local mount = plan.junction
	local out = flatUnit(mount.LookVector, flatUnit(plan.front, Vector3.zAxis))
	local along = flatUnit(plan.axis, out:Cross(Vector3.yAxis))
	local panel = tower.panel
	if panel and flat(panel.Position - mount.Position):Dot(along) > 0 then
		along = -along
	end
	local point = mount.Position + out * JUNCTION_OUT + along * JUNCTION_SIDE
	local ringY = tower.site.position.Y
	local floor =
		ModelKit.groundBelow(Vector3.new(point.X, ringY + JUNCTION_RISE, point.Z), {}, JUNCTION_RISE * 2)
	if not floor or math.abs(floor.Y - ringY) > JUNCTION_RISE then
		floor = Vector3.new(point.X, ringY, point.Z)
	end
	return floor, facing(floor, floor + out)
end

local function rootOf(player: Player?): BasePart?
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function survivorStateOf(player: Player): string?
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getState) ~= "function" then
		return nil
	end
	local ok, current = pcall(survivors.getState, survivors, player)
	return if ok and typeof(current) == "string" then current else nil
end

local function setAttribute(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end

--[[ A call into another lane's module whose failure must not undo what has
     already happened: an act whose state has flipped still answers, even if
     the box's lamp could not be changed. Nil when it threw. ]]
local function guarded(label: string, fn: (...any) -> ...any, ...: any): any
	local ok, result = pcall(fn, ...)
	if not ok then
		warnOnce("call:" .. label, label .. " threw: " .. tostring(result))
		return nil
	end
	return result
end

-- The sound, for a loop its owner has to stop; nil when none was played.
local function playOn(definition: any, part: Instance?): Sound?
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or not part.Parent then
		return nil
	end
	local audio = Registry.find("AudioService")
	if audio and typeof(audio.playOn) == "function" then
		local ok, sound = pcall(audio.playOn, audio, definition, part)
		return if ok and typeof(sound) == "Instance" then sound else nil
	end
	return nil
end

-- A player's own line, through the radio's queue: their name in capitals, and what they said.
local function callout(player: Player, text: string)
	local round = Registry.find("RoundService")
	if round and typeof(round.announce) == "function" then
		pcall(round.announce, round, string.upper(player.DisplayName), text, SAY_SECONDS)
	end
end

local function notice(player: Player, text: string)
	Remotes.Event.Notice:FireClient(player, { text = text, tone = "Warn" })
end

--[[ The answer to one press, to the asker alone. Named fields only, so
     nothing the puzzle keeps can ride along: `board` is what an open press
     draws ({kind, challenge, title}) and is nil for every other answer. ]]
local function sendResult(
	player: Player,
	act: string,
	index: number,
	ok: boolean,
	reason: string?,
	retryAt: number?,
	board: { kind: string, challenge: any, title: string }?
)
	Remotes.Event.TowerPuzzleResult:FireClient(player, {
		ok = ok,
		act = act,
		index = index,
		reason = reason,
		retryAt = retryAt,
		kind = if board then board.kind else nil,
		challenge = if board then board.challenge else nil,
		title = if board then board.title else nil,
	})
end

-- Out of the puzzle's trove and out of the world, whichever holds it.
local function discard(puzzle: TowerPuzzle, instance: Instance?)
	if typeof(instance) ~= "Instance" then
		return
	end
	if not puzzle.props:remove(instance) then
		instance:Destroy()
	end
end

-- The junction box's plate, the one part of it a player aims at.
local function plateOf(puzzle: TowerPuzzle): BasePart?
	local box = puzzle.box
	local plate = if typeof(box) == "table" then box.plate else nil
	return if typeof(plate) == "Instance" and plate:IsA("BasePart") then plate else nil
end

-- ════════════════════════════════════════════════════════════════════════════
--  The props a press can name
-- ════════════════════════════════════════════════════════════════════════════

local function register(instance: Instance, tower: Tower, puzzle: TowerPuzzle, role: string, tag: string)
	lookup[instance] = { tower = tower, puzzle = puzzle, role = role, tag = tag, live = true }
	CollectionService:AddTag(instance, tag)
end

-- Untagged, so no prompt offers it any more; its row stays, dead, until the reset.
local function retire(instance: Instance)
	local row = lookup[instance]
	if row and row.live then
		row.live = false
		CollectionService:RemoveTag(instance, row.tag)
	end
end

local function retireAll(puzzle: TowerPuzzle)
	for instance, row in lookup do
		if row.puzzle == puzzle then
			retire(instance)
		end
	end
	--[[ A note or a tag stays where it stood, as scenery: its invisible hit
	     part stops taking aim, or it would go on swallowing prompts and
	     bullets for the rest of the round. (A fuse's floor model is taken
	     away, never retired in place.) ]]
	local thing = puzzle.thing
	if puzzle.kind ~= "Fuse" and typeof(thing) == "Instance" and thing:IsA("Model") then
		for _, part in thing:GetDescendants() do
			if part:IsA("BasePart") then
				part.CanQuery = false
			end
		end
	end
end

-- An arm that failed: its rows go with its props, and nothing it tagged stays pressable.
local function forgetAll(puzzle: TowerPuzzle)
	for instance, row in lookup do
		if row.puzzle == puzzle then
			lookup[instance] = nil
			CollectionService:RemoveTag(instance, row.tag)
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  What every screen reads
-- ════════════════════════════════════════════════════════════════════════════

--[[ The puzzle on the tower model, for every card: its kind, its step and,
     from the first read of the note or the tag on, the code or the order as
     said. Only once it is armed, and only what changed. ]]
local function publishPuzzle(tower: Tower, puzzle: TowerPuzzle)
	local model = tower.model
	if puzzle.step == "Idle" or not model or not model.Parent then
		return
	end
	setAttribute(model, TA.Puzzle, puzzle.kind)
	setAttribute(model, TA.PuzzleStep, puzzle.step)
	setAttribute(model, TA.PuzzleShown, puzzle.shown)
	-- On the box as well, where a prompt asks: at Connect it is anybody's to press.
	local plate = plateOf(puzzle)
	if plate then
		setAttribute(plate, TA.PuzzleStep, puzzle.step)
	end
end

-- The amber circle gone, and the arrow back on the tower at the next tick (arrowFor).
local function hideSearch(puzzle: TowerPuzzle)
	local marker = puzzle.marker
	puzzle.marker = nil
	if puzzle.search then
		puzzle.search = nil
		puzzle.searchVersion += 1
	end
	discard(puzzle, marker)
end

--[[ The amber circle round `centre`. The arrow points at its centre while it
     shows (arrowFor), keyed by searchVersion so a moved circle moves it. ]]
local function showSearch(puzzle: TowerPuzzle, centre: Vector3, radius: number)
	hideSearch(puzzle)
	puzzle.search = { centre = centre, radius = radius }
	puzzle.searchVersion += 1
	local marker = guarded("TowerPuzzleProps.marker", TowerPuzzleProps.marker, centre, radius, puzzle.props)
	if typeof(marker) == "Instance" then
		puzzle.marker = marker
	end
end

--[[ Nobody carries the fuse any more: the attribute off the player (only
     while it still names this tower) and the cartridge off their hip. ]]
local function letGo(tower: Tower, puzzle: TowerPuzzle)
	local carrier = puzzle.carrier
	puzzle.carrier = nil
	puzzle.idle = 0
	puzzle.idleFrom = nil
	if carrier and carrier:GetAttribute(PA.CarryingFuse) == tower.index then
		carrier:SetAttribute(PA.CarryingFuse, nil)
	end
	local hip = puzzle.hip
	puzzle.hip = nil
	discard(puzzle, hip)
end

--[[ `player` has the fuse's board open: said on them (FL_ConnectingFuse), for
     every card. Only while it still names this tower does it come off again. ]]
local function showConnecting(tower: Tower, player: Player, on: boolean)
	if on then
		setAttribute(player, PA.ConnectingFuse, tower.index)
	elseif player:GetAttribute(PA.ConnectingFuse) == tower.index then
		player:SetAttribute(PA.ConnectingFuse, nil)
	end
end

-- Nobody has the board open any more: it is solved, given up on or torn down.
local function freeHands(tower: Tower, puzzle: TowerPuzzle)
	for player in puzzle.hands do
		showConnecting(tower, player, false)
	end
	table.clear(puzzle.hands)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The fuse on the floor
-- ════════════════════════════════════════════════════════════════════════════

--[[ Whether a dropped fuse would lie under water. ModelKit.groundBelow looks
     through water (RaycastUtil.excluding sets IgnoreWater) and so finds a
     pond's bed; this asks the terrain alone, from above, whether there is
     water between there and that floor. ]]
local function underWater(floor: Vector3, from: Vector3?): boolean
	local top = math.max(floor.Y, if from then from.Y else floor.Y) + WATER_RISE
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = false
	local origin = Vector3.new(floor.X, top, floor.Z)
	local result = Workspace:Raycast(origin, Vector3.new(0, floor.Y + 0.05 - top, 0), params)
	return result ~= nil and result.Material == Enum.Material.Water
end

--[[ The fuse on the floor at `floor`, tagged and registered, in place of any
     fuse already lying somewhere. False when the props built nothing. ]]
local function layFuse(tower: Tower, puzzle: TowerPuzzle, floor: Vector3): boolean
	local old = puzzle.thing
	puzzle.thing = nil
	if old then
		retire(old)
		discard(puzzle, old)
	end
	local model = guarded("TowerPuzzleProps.fuse", TowerPuzzleProps.fuse, floor, tower.index, puzzle.props)
	if typeof(model) ~= "Instance" or not model:IsA("PVInstance") then
		return false
	end
	setAttribute(model, TA.Index, tower.index)
	register(model, tower, puzzle, "fuse", Attributes.TowerFuseTag)
	puzzle.thing = model
	return true
end

--[[ Back in its case, with the circle the case had (none on the junction
     tier). False when the fuse could not be built again, which `step` turns
     into a throw, so the tower is abandoned rather than sealed for good. ]]
local function sendHome(tower: Tower, puzzle: TowerPuzzle): boolean
	local home = puzzle.home
	if not home or not layFuse(tower, puzzle, home.Position) then
		return false
	end
	puzzle.atHome = true
	puzzle.onGround = 0
	puzzle.step = "Find"
	local search = puzzle.homeSearch
	if search then
		showSearch(puzzle, search.centre, search.radius)
	else
		hideSearch(puzzle)
	end
	publishPuzzle(tower, puzzle)
	return true
end

--[[ The carrier lost it at `position` (a root's; for one put down for standing
     about, sometimes PROBE_RISE under it: stepCarried), WallyService's
     putDownAt: on the floor there (the trailer's deck counts) with a
     DroppedRadius circle centred on it and the FuseDropped beat, or back in
     its case with no floor under it, a floor nothing may stand on, or water
     over it. The probe starts where groundBelow starts it, a little over the
     root, as Wally's does: any higher and a doorframe or a low ceiling over
     the carrier's head would be the floor it found. ]]
local function dropFuse(tower: Tower, puzzle: TowerPuzzle, position: Vector3?)
	letGo(tower, puzzle)
	if puzzle.solved then
		return
	end
	local floor = if position then ModelKit.groundBelow(position, {}, GROUND_PROBE, { tower.model }) else nil
	if not floor or underWater(floor, position) or not layFuse(tower, puzzle, floor) then
		sendHome(tower, puzzle)
		return
	end
	puzzle.atHome = false
	puzzle.onGround = 0
	puzzle.step = "Find"
	showSearch(puzzle, floor, PUZZLES.DroppedRadius)
	publishPuzzle(tower, puzzle)
	if typeof(hooks.beat) == "function" then
		pcall(hooks.beat, "FuseDropped", { index = tower.index, position = floor })
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Solving
-- ════════════════════════════════════════════════════════════════════════════

--[[ On their feet and in reach of the prop's pivot (PuzzleService's atMachine,
     measured from the pivot, which the props keep on the part a player aims
     at). No body, no reach: respawning is not a way round it. ]]
local function atMachine(player: Player, target: Instance, range: number): boolean
	if not target.Parent or not target:IsA("PVInstance") then
		return false
	end
	local current = survivorStateOf(player)
	if current and UPRIGHT_ONLY[current] then
		return false
	end
	local root = rootOf(player)
	if not root then
		return false
	end
	return (root.Position - (target :: PVInstance):GetPivot().Position).Magnitude <= range
end

--[[ The box of a puzzle that is done: READY under its green lamp, the switches
     thrown, or the fuse seated with the current in it (a spark, and a hum for as
     long as the box stands), and the sounds of it. ]]
local function readyBox(puzzle: TowerPuzzle)
	local box, plate = puzzle.box, plateOf(puzzle)
	if puzzle.kind == "Fuse" then
		guarded("TowerPuzzleProps.fitFuse", TowerPuzzleProps.fitFuse, box)
	elseif puzzle.kind == "Switches" then
		guarded("TowerPuzzleProps.setSwitches", TowerPuzzleProps.setSwitches, box, puzzle.colours or {}, true)
	end
	guarded("TowerPuzzleProps.setBox", TowerPuzzleProps.setBox, box, "Ready")
	if puzzle.kind == "Fuse" then
		playOn(AudioConfig.Campaign.FuseSpark, plate)
		local hum = playOn(AudioConfig.Campaign.FuseHum, plate)
		if hum then
			puzzle.props:add(hum)
		end
	elseif puzzle.kind == "Switches" then
		playOn(AudioConfig.Campaign.PuzzleClunk, plate)
	end
	playOn(AudioConfig.Campaign.PuzzleReady, plate)
end

-- What a tower's note or tag is called among the papers the team keeps (NotesService).
local function noteKey(tower: Tower): string
	return "tower" .. tower.index
end

-- Its puzzle is over, one way or the other: what the paper said opens nothing any more.
local function dropNote(tower: Tower)
	local notes = Registry.find("NotesService")
	if notes then
		notes:drop(noteKey(tower))
	end
end

--[[ Solved, by `player`'s `act`. The state is already flipped when this
     runs; the asker hears it before anything else moves, so their panel says
     so before its tag goes. Then every prop is untagged, the plate stops
     taking aim (so it never swallows the POWER ON ray of a tower that sends
     the signal), the box reads READY, and the next tick hands the tower on. ]]
local function solvePuzzle(tower: Tower, puzzle: TowerPuzzle, player: Player, act: string, reason: string?)
	puzzle.solved = true
	puzzle.step = "Done"
	sendResult(player, act, tower.index, true, reason)
	retireAll(puzzle)
	local plate = plateOf(puzzle)
	if plate then
		plate.CanQuery = false
	end
	hideSearch(puzzle)
	letGo(tower, puzzle)
	freeHands(tower, puzzle)
	readyBox(puzzle)
	publishPuzzle(tower, puzzle)
	dropNote(tower)
end

-- A wrong answer at the box: its lamp flashes and it buzzes.
local function fault(puzzle: TowerPuzzle)
	guarded("TowerPuzzleProps.flash", TowerPuzzleProps.flash, puzzle.box)
	playOn(AudioConfig.Campaign.PuzzleFault, plateOf(puzzle))
end

-- This player's run at this puzzle's box: the last try, the wrong ones in a row, the lockout.
local function triesOf(puzzle: TowerPuzzle, player: Player)
	local entry = puzzle.tries[player]
	if not entry then
		entry = { at = 0, wrong = 0, lockedUntil = 0 }
		puzzle.tries[player] = entry
	end
	return entry
end

local function sameOrder(thrown: { number }, wanted: { number }?): boolean
	if not wanted or #thrown ~= #wanted then
		return false
	end
	for position = 1, #thrown do
		if thrown[position] ~= wanted[position] then
			return false
		end
	end
	return true
end

-- TAKE: the first press wins, because the state flips before anything is handed over.
local function onTake(tower: Tower, puzzle: TowerPuzzle, player: Player, fuse: Instance)
	if puzzle.carrier or puzzle.step ~= "Find" or puzzle.thing ~= fuse then
		sendResult(player, "take", tower.index, false, COPY.ReplyFuseTaken)
		notice(player, COPY.ReplyFuseTaken)
		return
	end
	local root = rootOf(player)
	local at = if root then root.Position else nil
	puzzle.carrier = player
	puzzle.step = "Carry"
	puzzle.thing = nil
	puzzle.atHome = false
	puzzle.onGround = 0
	puzzle.idle = 0
	puzzle.idleFrom = at
	puzzle.lastAt = at
	setAttribute(player, PA.CarryingFuse, tower.index)

	retire(fuse)
	discard(puzzle, fuse)
	hideSearch(puzzle)
	local character = player.Character
	if character then
		local hip = guarded("TowerPuzzleProps.carried", TowerPuzzleProps.carried, character, puzzle.props)
		puzzle.hip = if typeof(hip) == "Instance" then hip else nil
	end
	publishPuzzle(tower, puzzle)
	playOn(AudioConfig.UI.Pickup, root)
	if puzzle.clock - puzzle.saidAt >= PUZZLES.FuseSayGap - EPSILON then
		puzzle.saidAt = puzzle.clock
		callout(player, COPY.SayGotFuse)
	end
	sendResult(player, "take", tower.index, true)
end

--[[ The fuse's board, to `player` alone, as the answer to their `act`: the
     tiles as they were dealt, and as the last to close it left them. They are
     connecting it from here on (the step's watch, and `leave`, end it). ]]
local function handBoard(tower: Tower, puzzle: TowerPuzzle, player: Player, act: string)
	local board = puzzle.deal
	puzzle.hands[player] = true
	showConnecting(tower, player, true)
	sendResult(player, act, tower.index, true, nil, nil, {
		kind = "TowerFuse",
		challenge = {
			columns = board.columns,
			rows = board.rows,
			entry = board.entry,
			exit = board.exit,
			tiles = table.clone(board.tiles),
			turns = table.clone(puzzle.turns),
			used = puzzle.used,
			budget = board.budget,
		},
		title = COPY.FuseTitle,
	})
end

--[[ FIT: only the carrier. The fuse leaves them for good and stays in the box,
     whose wires are next: the one who fitted it has the board at once, the
     circle goes to the foot of the box and everybody hears what to do. Their
     own second press finds it in, and is anybody's press on the box by then.
     With no board to connect (none could be dealt) a fitted fuse is the solve. ]]
local function onFit(tower: Tower, puzzle: TowerPuzzle, player: Player)
	if puzzle.step == "Connect" then
		handBoard(tower, puzzle, player, "fit")
		return
	end
	if puzzle.carrier ~= player then
		local reason = if puzzle.carrier then COPY.ReplyFuseTaken else COPY.ReplyNoFuse
		sendResult(player, "fit", tower.index, false, reason)
		notice(player, reason)
		return
	end
	if not puzzle.deal then
		solvePuzzle(tower, puzzle, player, "fit", nil)
		return
	end
	puzzle.step = "Connect"
	puzzle.connecting = 0
	letGo(tower, puzzle)
	handBoard(tower, puzzle, player, "fit")
	guarded("TowerPuzzleProps.fitFuse", TowerPuzzleProps.fitFuse, puzzle.box)
	guarded("TowerPuzzleProps.setBox", TowerPuzzleProps.setBox, puzzle.box, "Connect")
	playOn(AudioConfig.Campaign.PuzzleClunk, plateOf(puzzle))
	local foot = guarded("besideBox", besideBox, tower, puzzle.plan)
	if typeof(foot) == "Vector3" then
		showSearch(puzzle, foot, PUZZLES.DroppedRadius)
	end
	publishPuzzle(tower, puzzle)
	callout(player, COPY.SayFuseIn)
	if typeof(hooks.beat) == "function" then
		pcall(hooks.beat, "FuseIn", { index = tower.index, position = tower.site.position })
	end
end

--[[ How a player's tiles stand, off the wire: kept as the box's own when it is a
     board at all. `answer` is Pack.sanitise's and then TowerFuse.read's. ]]
local function keepTurns(puzzle: TowerPuzzle, sent: any): boolean
	local answer = Pack.sanitise(sent)
	local turns, used = nil, 0
	if answer then
		turns, used = TowerFuse.read(puzzle.deal, answer)
	end
	if not turns then
		return false
	end
	puzzle.turns, puzzle.used = turns, used
	return true
end

--[[ CONNECT's claim, the moment a screen lights the lamp: the turns are read
     against the board dealt here and the lamp is lit when TowerFuse says so. A
     claim that is short keeps what was turned and the board stays theirs. A
     check that throws counts as lit: never sealed for good. ]]
local function onConnect(tower: Tower, puzzle: TowerPuzzle, player: Player, sent: any, now: number)
	local index = tower.index
	if puzzle.step ~= "Connect" then
		return
	end
	local entry = triesOf(puzzle, player)
	if now - entry.at < PUZZLES.FuseCooldown then
		sendResult(player, "connect", index, false, COPY.ReplyWait, entry.at + PUZZLES.FuseCooldown)
		return
	end
	entry.at = now
	local lit = keepTurns(puzzle, sent)
	if lit then
		local ok, answer = pcall(TowerFuse.check, puzzle.deal, puzzle.turns)
		if not ok then
			warnOnce("check", "TowerFuse.check threw, so the fuse counts as connected: " .. tostring(answer))
		end
		lit = not ok or answer == true
	end
	if not lit then
		fault(puzzle)
		sendResult(player, "connect", index, false, COPY.ReplyGap, now + PUZZLES.FuseCooldown)
		return
	end
	puzzle.clean = puzzle.used <= puzzle.deal.budget
	solvePuzzle(
		tower,
		puzzle,
		player,
		"connect",
		if puzzle.clean then COPY.ReplyClean else COPY.ReplyConnected
	)
end

--[[ LEAVE: the board closed on somebody's screen, by them or because they went
     down. How its tiles stand is kept for the next to open it. ]]
local function onLeave(tower: Tower, puzzle: TowerPuzzle, player: Player, sent: any)
	if not puzzle.hands[player] then
		return
	end
	puzzle.hands[player] = nil
	showConnecting(tower, player, false)
	keepTurns(puzzle, sent)
end

--[[ READ: the page is already open on the reader's screen. The first read
     moves the step on, hides the circle, puts the code or the order on every
     card and has the reader say it; any later one just answers. ]]
local function onRead(tower: Tower, puzzle: TowerPuzzle, player: Player, paper: Instance)
	--[[ And kept for the whole team: the box can be a street away from its note,
	     with a wave in between. Until the puzzle is solved (dropNote). ]]
	local notes = Registry.find("NotesService")
	if notes then
		notes:keep(player, noteKey(tower), paper, {
			headline = if puzzle.kind == "Code" then PUZZLES.Note.prompt else PUZZLES.Tag.prompt,
			place = tower.index,
		})
	end
	if not puzzle.read then
		puzzle.read = true
		puzzle.shown = puzzle.spoken
		puzzle.step = READ_STEP[puzzle.kind] or puzzle.step
		hideSearch(puzzle)
		publishPuzzle(tower, puzzle)
		if not puzzle.calledOut then
			puzzle.calledOut = true
			local line = if puzzle.kind == "Code" then COPY.SayReadCode else COPY.SayReadOrder
			callout(player, string.format(line, puzzle.spoken or ""))
		end
	end
	sendResult(player, "read", tower.index, true)
end

--[[ A code at the keypad: the lockout, then the cooldown, then the stamp,
     then the shape, then the compare. A wrong one counts toward the lockout;
     a right one from anybody, whether they read the note or not, solves it. ]]
local function onCode(tower: Tower, puzzle: TowerPuzzle, player: Player, code: any, now: number)
	local index = tower.index
	local entry = triesOf(puzzle, player)
	if now < entry.lockedUntil then
		sendResult(player, "code", index, false, COPY.ReplyLocked, entry.lockedUntil)
		return
	end
	if now - entry.at < PUZZLES.CodeCooldown then
		sendResult(player, "code", index, false, COPY.ReplyWait, entry.at + PUZZLES.CodeCooldown)
		return
	end
	entry.at = now
	if typeof(code) ~= "string" or #code ~= PUZZLES.CodeDigits or string.match(code, "^%d+$") == nil then
		sendResult(player, "code", index, false, COPY.ReplyWrongCode, now + PUZZLES.CodeCooldown)
		return
	end
	if code ~= puzzle.answer then
		entry.wrong += 1
		local locked = entry.wrong >= PUZZLES.CodeLockAfter
		if locked then
			entry.wrong = 0
			entry.lockedUntil = now + PUZZLES.CodeLockSeconds
		end
		fault(puzzle)
		if locked then
			sendResult(player, "code", index, false, COPY.ReplyLocked, entry.lockedUntil)
		else
			sendResult(player, "code", index, false, COPY.ReplyWrongCode, now + PUZZLES.CodeCooldown)
		end
		return
	end
	entry.wrong = 0
	solvePuzzle(tower, puzzle, player, "code", COPY.ReplyUnlocked)
end

--[[ OPEN at the box: the board to draw. The fuse's once it is in (before that
     no prompt offers it, and nobody is answered); the switches' is the bank's
     colours (the box shows them anyway), drawn by the client's own TowerSwitches
     board; a panel's is its deal's drawable half, never its solution. ]]
local function onOpen(tower: Tower, puzzle: TowerPuzzle, player: Player)
	local index = tower.index
	if puzzle.kind == "Fuse" then
		if puzzle.step == "Connect" then
			handBoard(tower, puzzle, player, "open")
		end
		return
	end
	if puzzle.kind == "Switches" then
		sendResult(player, "open", index, true, nil, nil, {
			kind = "TowerSwitches",
			challenge = { colours = table.clone(puzzle.colours or {}) },
			title = string.format(COPY.SwitchTitle, index),
		})
		return
	end
	local panelKind = puzzle.deal.kind
	local drawable = puzzle.deal.challenge
	local presentation = GeneratorConfig.Presentation[panelKind]
	sendResult(player, "open", index, true, nil, nil, {
		kind = panelKind,
		challenge = drawable,
		title = string.format(COPY.PanelTitle, index, if presentation then presentation.title else ""),
	})
end

--[[ The switches thrown, as bank positions in order: as a code is checked,
     with the switch numbers, through Pack.sanitise. A wrong order snaps them
     all back and never says which switch was wrong. ]]
local function onSwitches(tower: Tower, puzzle: TowerPuzzle, player: Player, sent: any, now: number)
	local index = tower.index
	local entry = triesOf(puzzle, player)
	if now < entry.lockedUntil then
		sendResult(player, "switches", index, false, COPY.ReplyLocked, entry.lockedUntil)
		return
	end
	if now - entry.at < PUZZLES.SwitchCooldown then
		sendResult(player, "switches", index, false, COPY.ReplyWait, entry.at + PUZZLES.SwitchCooldown)
		return
	end
	entry.at = now
	local thrown = Pack.sanitise(sent)
	if not thrown or #thrown ~= PUZZLES.SwitchCount then
		sendResult(player, "switches", index, false, COPY.ReplyWrongOrder, now + PUZZLES.SwitchCooldown)
		return
	end
	if not sameOrder(thrown, puzzle.order) then
		entry.wrong += 1
		local locked = entry.wrong >= PUZZLES.SwitchLockAfter
		if locked then
			entry.wrong = 0
			entry.lockedUntil = now + PUZZLES.SwitchLockSeconds
		end
		fault(puzzle)
		guarded(
			"TowerPuzzleProps.setSwitches",
			TowerPuzzleProps.setSwitches,
			puzzle.box,
			puzzle.colours or {},
			false
		)
		if locked then
			sendResult(player, "switches", index, false, COPY.ReplyLocked, entry.lockedUntil)
		else
			sendResult(player, "switches", index, false, COPY.ReplyWrongOrder, now + PUZZLES.SwitchCooldown)
		end
		return
	end
	entry.wrong = 0
	solvePuzzle(tower, puzzle, player, "switches", COPY.ReplySwitchesSet)
end

-- A generator panel's answer: the cooldown, then Pack.sanitise and Pack.check. A FAULT keeps the same deal.
local function onPanel(tower: Tower, puzzle: TowerPuzzle, player: Player, sent: any, now: number)
	local index = tower.index
	local entry = triesOf(puzzle, player)
	if now - entry.at < PUZZLES.PanelCooldown then
		sendResult(player, "panel", index, false, COPY.ReplyWait, entry.at + PUZZLES.PanelCooldown)
		return
	end
	entry.at = now
	local given = Pack.sanitise(sent)
	if not given or not Pack.check(puzzle.deal, given) then
		fault(puzzle)
		sendResult(player, "panel", index, false, COPY.ReplyFault, now + PUZZLES.PanelCooldown)
		return
	end
	solvePuzzle(tower, puzzle, player, "panel", COPY.ReplyFixed)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Arming
-- ════════════════════════════════════════════════════════════════════════════

local function freshPuzzle(kind: string, plan: PuzzlePlan, panelKind: string?): TowerPuzzle
	return {
		kind = kind,
		plan = plan,
		step = "Idle",
		solved = false,
		reported = false,
		armed = false,
		clock = 0,
		props = Trove.new(),
		box = nil,
		home = nil,
		thing = nil,
		hip = nil,
		marker = nil,
		search = nil,
		searchVersion = 0,
		values = nil,
		answer = nil,
		order = nil,
		colours = nil,
		panelKind = panelKind,
		deal = nil,
		shown = nil,
		read = false,
		calledOut = false,
		carrier = nil,
		lastAt = nil,
		idleFrom = nil,
		idle = 0,
		onGround = 0,
		saidAt = -math.huge,
		tries = {},

		-- Beyond Types.TowerPuzzle (the lead's): the code or the order as said, kept here
		-- until the first read publishes it; the tier the thing went to at the unlock;
		-- whether the fuse lies in its case; and the circle the case had, for its return.
		spoken = nil,
		tier = plan.tier,
		atHome = false,
		homeSearch = nil,
		-- The fuse's board: how its tiles stand, how many turns that took, who has it
		-- open, how long it has waited, and what `step` and the bonus need to know.
		turns = {},
		used = 0,
		hands = {},
		connecting = 0,
		fitted = false,
		clean = false,
	}
end

local function nonEmpty(text: any): boolean
	return typeof(text) == "string" and text ~= ""
end

-- Whether `order` is the bank positions 1..count, each exactly once.
local function isShuffle(order: any, count: number): boolean
	if typeof(order) ~= "table" or #order ~= count then
		return false
	end
	local seen = {}
	for slot = 1, count do
		local position = order[slot]
		if
			typeof(position) ~= "number"
			or position % 1 ~= 0
			or position < 1
			or position > count
			or seen[position]
		then
			return false
		end
		seen[position] = true
	end
	return true
end

--[[ This tower's roll, checked before anything is built: a code the keypad
     cannot take, or an order that is not a shuffle of the bank, would seal
     the tower for good. Returns true and the paper's print and page (empty
     for a fuse or a panel), or false and why. ]]
local function rollFor(tower: Tower, puzzle: TowerPuzzle, random: Random): (boolean, string, string)
	local kind = puzzle.kind
	if kind == "Code" then
		local values = TowerCode.generate(random, tower.index)
		local code = TowerCode.answer(values)
		local spoken = TowerCode.spoken(values)
		local printed, page = TowerCode.surfaces(values)
		if typeof(code) ~= "string" or #code ~= PUZZLES.CodeDigits or string.match(code, "^%d+$") == nil then
			return false, string.format("TowerCode rolled no %d-digit code", PUZZLES.CodeDigits), ""
		end
		if not nonEmpty(spoken) or not nonEmpty(printed) or not nonEmpty(page) then
			return false, "TowerCode printed no note", ""
		end
		puzzle.values = values
		puzzle.answer = code
		puzzle.spoken = spoken
		return true, printed, page
	elseif kind == "Switches" then
		local values = TowerOrder.generate(random, tower.index)
		local order = TowerOrder.order(values)
		local colours = TowerOrder.colours(values)
		local spoken = TowerOrder.spoken(values)
		local printed, page = TowerOrder.surfaces(values)
		local count = PUZZLES.SwitchCount
		if not isShuffle(order, count) then
			return false, string.format("TowerOrder rolled no order of %d switches", count), ""
		end
		if typeof(colours) ~= "table" or #colours ~= count then
			return false, string.format("TowerOrder named no bank of %d colours", count), ""
		end
		for _, colour in colours do
			if not nonEmpty(colour) then
				return false, "TowerOrder named a colour with no name", ""
			end
		end
		if not nonEmpty(spoken) or not nonEmpty(printed) or not nonEmpty(page) then
			return false, "TowerOrder printed no tag", ""
		end
		puzzle.values = values
		puzzle.order = table.clone(order)
		puzzle.colours = table.clone(colours)
		puzzle.spoken = spoken
		return true, printed, page
	elseif kind == "Panel" then
		local panelKind = puzzle.panelKind
		local deal = if typeof(panelKind) == "string" then Pack.deal(panelKind, random) else nil
		if typeof(deal) ~= "table" or typeof(deal.kind) ~= "string" or typeof(deal.challenge) ~= "table" then
			return false, string.format("Pack dealt no %s panel", tostring(panelKind)), ""
		end
		puzzle.deal = deal
	elseif kind == "Fuse" then
		--[[ Not a reason to fail the arm: the tower still wants its fuse, and with
		     no board FIT alone does the job (onFit). ]]
		local deal = guarded("TowerFuse.deal", TowerFuse.deal, random, dealtBoards)
		if typeof(deal) == "table" then
			puzzle.deal = deal
			puzzle.turns = table.create(#deal.tiles, 0)
		else
			warnOnce("board", "TowerFuse dealt no board, so a fuse connects by being fitted")
		end
	end
	return true, "", ""
end

--[[ Where the thing goes at the unlock: an author's marker as it was (their
     choice is never second-guessed), else the chosen spot if it is still one
     (debris, a fallen wall), else the first spare that is, else nil: the
     junction box itself. With the tier it went to. ]]
local function spotAtUnlock(ctx: Ctx, tower: Tower, plan: PuzzlePlan): (Vector3?, string)
	if plan.tier == "Junction" or typeof(plan.spot) ~= "Vector3" then
		return nil, "Junction"
	end
	if
		plan.tier == "Marker"
		or guarded("TowerPuzzleSpots.recheck", TowerPuzzleSpots.recheck, plan.spot) == true
	then
		return plan.spot, plan.tier
	end
	for _, spare in plan.spares or {} do
		if
			typeof(spare) == "Vector3"
			and guarded("TowerPuzzleSpots.recheck", TowerPuzzleSpots.recheck, spare) == true
		then
			return spare, "Spare"
		end
	end
	local map = if ctx.root then ctx.root.Name else "?"
	warnOnce(
		"blocked:" .. map .. ":" .. tower.index,
		string.format(
			"light tower %d's puzzle spot and every spare were blocked by the time it unlocked, so its %s is at the junction box",
			tower.index,
			THING_NAME[plan.kind] or "puzzle"
		)
	)
	return nil, "Junction"
end

--[[ arm's body, inside its pcall: the roll, the box, the thing and its circle,
     the tags, the looks and the attributes, in that order, so a failure
     anywhere leaves nothing published. True, or false and why. ]]
local function build(ctx: Ctx, tower: Tower, puzzle: TowerPuzzle): (boolean, string?)
	local kind = puzzle.kind
	local plan = puzzle.plan
	local index = tower.index
	local random = Random.new()

	local rolled, printed, page = rollFor(tower, puzzle, random)
	if not rolled then
		return false, printed
	end
	-- What it says is the map's own; the code and the order in it are not touched.
	if typeof(CampaignConfig.paper) == "function" then
		printed, page = CampaignConfig.paper(printed), CampaignConfig.paper(page)
	end

	puzzle.box = TowerPuzzleProps.junction(tower, plan, puzzle.props)
	local plate = plateOf(puzzle)
	if not plate then
		return false, "TowerPuzzleProps.junction built no plate to press"
	end

	if kind == "Panel" then
		puzzle.tier = "Junction"
	else
		local spot, tier = spotAtUnlock(ctx, tower, plan)
		local floor, frame
		if spot then
			-- On the spot, looking flat toward the ring's centre: the paper's print faces the tower.
			floor, frame = spot, facing(spot, tower.site.position)
			if tier == "Spare" then
				-- A spare's item pads were left to the restocks at prep; from now they are held, as the spot's were.
				guarded("TowerPuzzleSpots.reserve", TowerPuzzleSpots.reserve, ctx, plan, spot)
			end
		else
			floor, frame = besideBox(tower, plan)
		end
		puzzle.tier = tier
		puzzle.home = frame
		if kind == "Fuse" then
			guarded("TowerPuzzleProps.case", TowerPuzzleProps.case, frame, index, puzzle.props)
			if not layFuse(tower, puzzle, floor) then
				return false, "TowerPuzzleProps.fuse built no fuse"
			end
			puzzle.atHome = true
		else
			local paper = TowerPuzzleProps.paper(
				if kind == "Code" then "Note" else "Tag",
				frame,
				index,
				printed,
				page,
				puzzle.props
			)
			if typeof(paper) ~= "Instance" or not paper:IsA("PVInstance") then
				return false, "TowerPuzzleProps.paper built no paper"
			end
			setAttribute(paper, TA.Index, index)
			register(paper, tower, puzzle, "paper", Attributes.TowerNoteTag)
			puzzle.thing = paper
		end
		-- Round a point near it, never on it; none at the junction box, where the arrow already is.
		if spot then
			if tower.site.indoors then
				-- In a maze a middle a few studs off can be in the next corridor: here it is on the thing itself.
				showSearch(puzzle, floor, PUZZLES.DroppedRadius + 1)
			else
				local centre =
					guarded("TowerPuzzleSpots.searchCentre", TowerPuzzleSpots.searchCentre, floor, random)
				showSearch(
					puzzle,
					if typeof(centre) == "Vector3" then centre else floor,
					PUZZLES.SearchRadius
				)
			end
			puzzle.homeSearch = puzzle.search
		end
	end

	setAttribute(plate, TA.Puzzle, kind)
	setAttribute(plate, TA.Index, index)
	if kind == "Code" then
		setAttribute(plate, PZ.Digits, PUZZLES.CodeDigits)
	end
	plate.CanQuery = true
	register(plate, tower, puzzle, "plate", Attributes.TowerPanelTag)

	if kind == "Switches" then
		guarded(
			"TowerPuzzleProps.setSwitches",
			TowerPuzzleProps.setSwitches,
			puzzle.box,
			puzzle.colours,
			false
		)
	end
	guarded("TowerPuzzleProps.setBox", TowerPuzzleProps.setBox, puzzle.box, BOX_LOOK[kind])

	puzzle.step = FIRST_STEP[kind]
	publishPuzzle(tower, puzzle)
	return true, nil
end

-- ════════════════════════════════════════════════════════════════════════════
--  Each tick, while the tower is Sealed
-- ════════════════════════════════════════════════════════════════════════════

--[[ The carrier, checked: gone, down or with no body drops it (onState and
     the rest do this as it happens; this is the backstop). Hanging from a
     ledge holds everything still. Otherwise their position is noted for the
     exits that leave no body, and a carrier who has not moved FuseIdleMove
     across in FuseIdleSeconds puts it down at their feet. Across, because a
     jump lifts the root more than FuseIdleMove: hopping on the spot is not
     moving, or an anti-idle key would hold the fuse all round. ]]
local function stepCarried(tower: Tower, puzzle: TowerPuzzle, dt: number)
	local carrier = puzzle.carrier :: Player
	if carrier.Parent ~= Players then
		dropFuse(tower, puzzle, puzzle.lastAt)
		return
	end
	local current = survivorStateOf(carrier)
	local root = rootOf(carrier)
	if not root or (current and DROP_STATES[current]) then
		dropFuse(tower, puzzle, if root then root.Position else puzzle.lastAt)
		return
	end
	if current == STATE.LedgeHanging then
		return
	end
	local position = root.Position
	puzzle.lastAt = position
	local from = puzzle.idleFrom
	if from and flat(position - from).Magnitude <= PUZZLES.FuseIdleMove then
		puzzle.idle += dt
		if puzzle.idle >= PUZZLES.FuseIdleSeconds - EPSILON then
			--[[ Where it goes down: at their feet, found as any drop is, from a
			     little over the root. If that finds no floor under the root
			     (nothing, a part nobody may stand on, or a floor over the root
			     itself: a sheet over their head that a hop lifted the probe's
			     start above), it looks again from the root's own height, which a
			     head under that sheet keeps below it. So a hop never puts the fuse
			     on an awning, a carrier on a roof (or up a ladder) is still found
			     standing on it, and the rest goes as any drop does. ]]
			local at = position
			local floor = ModelKit.groundBelow(position, {}, GROUND_PROBE, { tower.model })
			if not floor or floor.Y > position.Y then
				at = position - Vector3.yAxis * PROBE_RISE
			end
			dropFuse(tower, puzzle, at)
			notice(carrier, COPY.ReplyPutDown)
		end
	else
		puzzle.idleFrom = position
		puzzle.idle = 0
	end
end

--[[ The fuse in its box, waiting to be connected. Whoever has its board open is
     looked at: gone down or walked off, they are not connecting it any more (the
     board on their own screen has closed, and hands its turns back by itself).
     Nobody connecting it for FuseLetThrough is the way past whatever a round
     cannot see: a screen the board will not open on, or hands that cannot turn
     it. The tower is let through then, with no bonus. Returns whether it is. ]]
local function stepConnect(tower: Tower, puzzle: TowerPuzzle, dt: number): boolean
	local plate = plateOf(puzzle)
	for player in puzzle.hands do
		if
			plate
			and player:GetAttribute(PA.ConnectingFuse) ~= nil
			and not atMachine(player, plate, REACH)
		then
			showConnecting(tower, player, false)
		end
	end
	puzzle.connecting += dt
	return puzzle.connecting >= PUZZLES.FuseLetThrough - EPSILON
end

-- The fuse lying somewhere: built again at home if it went missing, home if left too long.
local function stepLying(tower: Tower, puzzle: TowerPuzzle, dt: number)
	local thing = puzzle.thing
	local missing = not thing or not thing.Parent
	if not missing and not puzzle.atHome then
		puzzle.onGround += dt
	end
	if missing or (not puzzle.atHome and puzzle.onGround >= PUZZLES.FuseReturnSeconds - EPSILON) then
		if not sendHome(tower, puzzle) then
			error(string.format("light tower %d's fuse could not be put back in its case", tower.index), 0)
		end
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  What CampaignService calls
-- ════════════════════════════════════════════════════════════════════════════

-- Once, from CampaignService:start: {beat = beat}, so its beat stays the one CampaignBeat sender.
function TowerPuzzles.setHooks(given: { beat: any })
	hooks.beat = if typeof(given) == "table" then given.beat else nil
end

--[[ Prep: the authors' Light Tower Puzzle Spot markers hidden, every tower's
     kind and plan (TowerPuzzleSpots), each in its own pcall, the panel kinds
     dealt so towers 4 and 5 never match, and Debug.DrawSites' cubes into the
     round's trove. Nothing is built. With TowerPuzzles.Enabled off it only
     hides the markers, which go for every Campaign round as the tower
     markers do; Debug.SkipPuzzles still plans (and draws, and warns), and
     `needs` turns the puzzles down. ]]
function TowerPuzzles.prepare(ctx: Ctx)
	TowerPuzzleSpots.hideMarkers(ctx)
	if not PUZZLES.Enabled then
		return
	end
	table.clear(dealtBoards)
	local random = Random.new()
	local kinds = {}
	local panels = 0
	for _, tower in ctx.towers do
		local kind = TowerPuzzleSpots.kindFor(tower.index)
		kinds[tower] = kind
		if kind == "Panel" then
			panels += 1
		end
	end
	local dealt = TowerPuzzleSpots.dealPanels(panels, random)
	if typeof(dealt) ~= "table" then
		dealt = {}
	end
	local fallback = PUZZLES.PanelKinds
	local taken = {}
	local plans = {}
	local panelsSoFar = 0
	for _, tower in ctx.towers do
		local kind = kinds[tower]
		if not KINDS[kind] then
			if nonEmpty(kind) then
				warnOnce("kind:" .. tostring(kind), string.format("no tower puzzle is called %q", kind))
			end
			continue
		end
		local panelKind = nil
		if kind == "Panel" then
			panelsSoFar += 1
			panelKind = dealt[panelsSoFar]
			if panelKind == nil and #fallback > 0 then
				panelKind = fallback[(panelsSoFar - 1) % #fallback + 1]
			end
		end
		local ok, plan = pcall(TowerPuzzleSpots.plan, ctx, tower, kind, taken, random)
		if ok and typeof(plan) == "table" then
			tower.puzzle = freshPuzzle(kind, plan, panelKind)
			if typeof(plan.spot) == "Vector3" then
				table.insert(taken, plan.spot)
			end
			--[[ Where the thing goes with no spot, or every spot blocked at the
			     unlock (besideBox): its item pads are held from now, so no
			     restock puts a medkit there first. An author's marker is never
			     blocked, so its tower never goes there. ]]
			if kind ~= "Panel" and plan.tier ~= "Marker" then
				local beside = guarded("besideBox", besideBox, tower, plan)
				if typeof(beside) == "Vector3" then
					guarded("TowerPuzzleSpots.reserve", TowerPuzzleSpots.reserve, ctx, plan, beside)
				end
			end
			table.insert(plans, plan)
		else
			warnOnce(
				"plan:" .. tower.index,
				string.format(
					"light tower %d's puzzle could not be placed, so it has none this round: %s",
					tower.index,
					tostring(plan)
				)
			)
		end
	end
	if DEBUG.DrawSites and #plans > 0 then
		local folder = ctx.folder:FindFirstChild("Debug") or ctx.folder
		local drawn, parts = pcall(TowerPuzzleSpots.draw, plans, folder)
		if drawn and typeof(parts) == "table" then
			for _, part in parts do
				ctx.trove:add(part)
			end
		elseif not drawn then
			warnOnce("draw", "TowerPuzzleSpots.draw threw: " .. tostring(parts))
		end
	end
end

-- Whether this tower unlocks Sealed: the puzzles on, not skipped, and its own still to solve.
function TowerPuzzles.needs(tower: Tower): boolean
	local puzzle = tower.puzzle
	return PUZZLES.Enabled and not DEBUG.SkipPuzzles and puzzle ~= nil and not puzzle.solved
end

--[[ The unlock, on a tower Towers.seal has just sealed: its props up and
     pressable (`build`). True, or false and why, and on false everything it
     built is down again and nothing it tagged stays pressable: the caller
     abandons the puzzle and the tower unlocks straight to its white ring. ]]
function TowerPuzzles.arm(ctx: Ctx, tower: Tower): (boolean, string?)
	local puzzle = tower.puzzle
	if not puzzle or puzzle.solved then
		return false, "it has no puzzle to arm"
	end
	if puzzle.armed then
		return true, nil
	end
	local ok, built, why = pcall(build, ctx, tower, puzzle)
	if ok and built == true then
		puzzle.armed = true
		return true, nil
	end
	forgetAll(puzzle)
	pcall(function()
		puzzle.props:destroy()
	end)
	puzzle.box = nil
	puzzle.thing = nil
	puzzle.marker = nil
	puzzle.search = nil
	puzzle.homeSearch = nil
	puzzle.step = "Idle"
	return false, if ok then tostring(why) else tostring(built)
end

--[[ A puzzle given up on (an arm that failed, a step that threw, a fuse nobody
     connected in time), so its tower can be solved: every prop untagged, the
     circle gone, the carrier let go (and a fuse left lying taken away), the
     box READY and the step Done. Nothing here can seal the tower again. ]]
function TowerPuzzles.abandon(_ctx: Ctx?, tower: Tower)
	local puzzle = tower.puzzle
	if not puzzle then
		return
	end
	puzzle.solved = true
	puzzle.reported = true
	retireAll(puzzle)
	local plate = plateOf(puzzle)
	if plate then
		plate.CanQuery = false
	end
	hideSearch(puzzle)
	letGo(tower, puzzle)
	freeHands(tower, puzzle)
	if puzzle.kind == "Fuse" and puzzle.thing then
		local fuse = puzzle.thing
		puzzle.thing = nil
		discard(puzzle, fuse)
	end
	if puzzle.box then
		guarded("TowerPuzzleProps.setBox", TowerPuzzleProps.setBox, puzzle.box, "Ready")
	end
	if puzzle.step ~= "Idle" then
		puzzle.step = "Done"
		publishPuzzle(tower, puzzle)
	end
	dropNote(tower)
end

--[[ One tick of a Sealed tower: the puzzle's clock, the fuse's rules, the
     attributes on a change. Returns "Solved" once, the tick after the solve,
     and "Fitted" once, the tick after the fuse goes into its box: the team's
     line has something new to say. A Sealed tower with no armed puzzle is
     "Solved" at once: never sealed for good. ]]
function TowerPuzzles.step(ctx: Ctx, tower: Tower, dt: number, _roster: number): string?
	local puzzle = tower.puzzle
	if not puzzle or not puzzle.armed then
		return "Solved"
	end
	if not puzzle.solved then
		puzzle.clock += dt
		if puzzle.step == "Connect" then
			if stepConnect(tower, puzzle, dt) then
				TowerPuzzles.abandon(ctx, tower)
				readyBox(puzzle)
				return "Solved"
			end
			if not puzzle.fitted then
				puzzle.fitted = true
				return "Fitted"
			end
		elseif puzzle.kind == "Fuse" then
			if puzzle.carrier then
				stepCarried(tower, puzzle, dt)
			else
				stepLying(tower, puzzle, dt)
			end
		end
		publishPuzzle(tower, puzzle)
	end
	if puzzle.solved and not puzzle.reported then
		puzzle.reported = true
		return "Solved"
	end
	return nil
end

--[[ A press (Remotes.TowerPuzzleAct), in the order the header gives. `ctx`
     is CampaignService's, which only calls this inside a live round. ]]
function TowerPuzzles.onAct(ctx: Ctx?, player: Player, payload: any)
	-- 1. The shape.
	if typeof(payload) ~= "table" then
		return
	end
	local target, act = payload.target, payload.act
	if typeof(target) ~= "Instance" or typeof(act) ~= "string" or ACTS[act] == nil then
		return
	end

	--[[ 2. The packet floor: silent, and before anything here can answer. A
	     leave neither waits for it nor counts toward it: it is never answered,
	     is heard once for each board handed out, and must not cost its player
	     the press that opens the board again. ]]
	local now = serverNow()
	if act ~= "leave" then
		local last = throttle[player]
		if last and now - last < PUZZLES.PacketFloor then
			return
		end
		throttle[player] = now
	end

	-- 3. Known props only, of this round's towers.
	local row = lookup[target]
	if not row then
		return
	end
	local tower, puzzle = row.tower, row.puzzle
	if tower.puzzle ~= puzzle or (ctx and ctx.towers[tower.index] ~= tower) then
		return
	end
	local index = tower.index

	-- 4. A Sealed tower with its puzzle unsolved; a waiting panel is told it is done.
	if tower.state ~= "Sealed" or puzzle.solved then
		if ACTS[act] then
			sendResult(player, act, index, true, COPY.ReplyDone)
		end
		return
	end

	-- 5. The act fits the prop and the kind.
	local fit = FITS[act]
	if row.role ~= fit.role or not fit.kinds[puzzle.kind] then
		return
	end
	--[[ A fuse somebody took a moment ago, or one sent home: gone, so nothing
	     to measure the reach to. The second of two presses on one frame is
	     told who won, unless the winner pressed it: their own second press (a
	     double tap on a slow link) goes unanswered, as the fuse is on their hip. ]]
	if not row.live then
		if act == "take" and puzzle.carrier and puzzle.carrier ~= player then
			sendResult(player, act, index, false, COPY.ReplyFuseTaken)
			notice(player, COPY.ReplyFuseTaken)
		end
		return
	end

	-- A board closed on their screen: no press, so nothing about where they stand or how.
	if act == "leave" then
		onLeave(tower, puzzle, player, payload.answer)
		return
	end

	-- 6. On their feet, and in reach of the prop.
	if not atMachine(player, target, if act == "take" then PUZZLES.FuseClaimRange else REACH) then
		sendResult(player, act, index, false, COPY.ReplyStepUp)
		if act == "take" or act == "fit" or act == "open" then
			notice(player, COPY.ReplyStepUp)
		end
		return
	end

	-- 7 and 8. The act: its state first, then everything that follows from it.
	if act == "take" then
		onTake(tower, puzzle, player, target)
	elseif act == "fit" then
		onFit(tower, puzzle, player)
	elseif act == "read" then
		onRead(tower, puzzle, player, target)
	elseif act == "code" then
		onCode(tower, puzzle, player, payload.code, now)
	elseif act == "open" then
		onOpen(tower, puzzle, player)
	elseif act == "connect" then
		onConnect(tower, puzzle, player, payload.answer, now)
	elseif act == "switches" then
		onSwitches(tower, puzzle, player, payload.answer, now)
	elseif act == "panel" then
		onPanel(tower, puzzle, player, payload.answer, now)
	end
end

--[[ SurvivorService.stateChanged: a carrier going down, pinned, dead or watching
     drops it where they are, and anybody off their feet is not connecting one
     (their board closes, and hands its turns back: onLeave). ]]
function TowerPuzzles.onState(ctx: Ctx?, player: Player, newState: string)
	if not ctx or not UPRIGHT_ONLY[newState] then
		return
	end
	for _, tower in ctx.towers do
		local puzzle = tower.puzzle
		if puzzle then
			showConnecting(tower, player, false)
			if puzzle.carrier == player and DROP_STATES[newState] then
				local root = rootOf(player)
				dropFuse(tower, puzzle, if root then root.Position else puzzle.lastAt)
			end
		end
	end
end

-- InventoryService.wiped (a respawn, a defib): no body to drop it from, so where they were last seen.
function TowerPuzzles.onLost(ctx: Ctx?, player: Player)
	if not ctx then
		return
	end
	for _, tower in ctx.towers do
		local puzzle = tower.puzzle
		if puzzle and puzzle.carrier == player then
			dropFuse(tower, puzzle, puzzle.lastAt)
		end
	end
end

--[[ Players.PlayerRemoving, always, Campaign or not: the throttle row goes,
     and in a round the leaver's tries, and the fuse if they had it, dropped
     where they were last seen. ]]
function TowerPuzzles.onLeft(ctx: Ctx?, player: Player)
	throttle[player] = nil
	if not ctx then
		return
	end
	for _, tower in ctx.towers do
		local puzzle = tower.puzzle
		if puzzle then
			puzzle.tries[player] = nil
			puzzle.hands[player] = nil
			if puzzle.carrier == player then
				dropFuse(tower, puzzle, puzzle.lastAt)
			end
		end
	end
end

--[[ Where the arrow points for this tower while an amber circle shows: its
     key (the step and the circle's version in it, so a moved circle moves the
     arrow), a point over the circle's centre and FUSE, CODE NOTE or SWITCH
     TAG, or CONNECT THE FUSE once it is in its box. Nil otherwise, and the
     arrow points at the tower. ]]
function TowerPuzzles.arrowFor(tower: Tower): (string?, Vector3?, string?)
	local puzzle = tower.puzzle
	local search = puzzle and puzzle.search
	local label = puzzle
		and (if puzzle.step == "Connect" then COPY.ArrowConnect else ARROW_LABEL[puzzle.kind])
	if not search or not label or puzzle.solved or tower.state ~= "Sealed" then
		return nil, nil, nil
	end
	return string.format("tower%d:%s:%d", tower.index, puzzle.step, puzzle.searchVersion),
		search.centre + Vector3.yAxis * ARROW_LIFT,
		label
end

-- The objective's clause while the tower is Sealed ("fit a fuse in light tower 1"), nil without a puzzle.
function TowerPuzzles.clauseFor(tower: Tower): string?
	local puzzle = tower.puzzle
	local key = puzzle and (if puzzle.step == "Connect" then "ClauseConnect" else CLAUSE_LINE[puzzle.kind])
	return if key then string.format((COPY :: any)[key], tower.index) else nil
end

-- How far this tower starts charged for a clean job at its puzzle (FuseCharge); nil without one, or before it is done.
function TowerPuzzles.bonusFor(tower: Tower): number?
	local puzzle = tower.puzzle
	return if puzzle and puzzle.solved and puzzle.clean then PUZZLES.FuseCharge else nil
end

-- RADIO as the tower unlocks Sealed: what is wrong with it. SayUnlock without a puzzle.
function TowerPuzzles.sayFor(tower: Tower): string
	local puzzle = tower.puzzle
	local key = puzzle and SAY_LINE[puzzle.kind]
	return string.format(if key then (COPY :: any)[key] else COPY.SayUnlock, tower.index)
end

-- What the tower's box says from its puzzle on: LIT while the tower is, READY while it is not.
function TowerPuzzles.showLit(tower: Tower, lit: boolean)
	local puzzle = tower.puzzle
	if puzzle and puzzle.box then
		guarded("TowerPuzzleProps.showLit", TowerPuzzleProps.showLit, puzzle.box, lit)
	end
end

--[[ Teardown: every prop, marker and cartridge (the puzzles' troves), every
     tag and row, every pad the plans reserved, FL_CarryingFuse and
     FL_ConnectingFuse on every player and every throttle. Safe with no
     context, and twice. ]]
function TowerPuzzles.reset(ctx: Ctx?)
	local placer = Registry.find("ItemPlacer")
	if ctx then
		for _, tower in ctx.towers do
			local puzzle = tower.puzzle
			if puzzle then
				tower.puzzle = nil
				pcall(letGo, tower, puzzle)
				pcall(function()
					puzzle.props:destroy()
				end)
				local pads = if typeof(puzzle.plan) == "table" then puzzle.plan.pads else nil
				if placer and typeof(placer.releasePad) == "function" and typeof(pads) == "table" then
					for _, pad in pads do
						pcall(placer.releasePad, placer, pad)
					end
				end
				pcall(dropNote, tower)
			end
		end
	end
	for instance, row in lookup do
		pcall(CollectionService.RemoveTag, CollectionService, instance, row.tag)
	end
	table.clear(lookup)
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(PA.CarryingFuse) ~= nil then
			player:SetAttribute(PA.CarryingFuse, nil)
		end
		if player:GetAttribute(PA.ConnectingFuse) ~= nil then
			player:SetAttribute(PA.ConnectingFuse, nil)
		end
	end
	table.clear(throttle)
end

return TowerPuzzles
