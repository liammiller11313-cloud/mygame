--!nonstrict
--[[
	TowerPuzzles — the job a Campaign light tower asks for before it will light.

	A plain module CampaignService requires, not a registered service. Nothing
	runs at require time.

	── WHAT IT IS ──────────────────────────────────────────────────────────────
	Every round deals its towers other puzzles, and each tower that is lit makes
	the next one's harder (CampaignConfig.TowerPuzzles.Ladder; the deal and the
	levels are Campaign/TowerPuzzleDeal's). By kind:
	  Fuse      its fuse is gone, a spare lies in a case nearby, and once it is in
	            its box the wires behind it have to be connected
	  Fuel      the generator is dry: one to three cans stand nearby, each carried
	            over and poured in at the box
	  Key       the box is locked, and one of the horde has the key
	  Code      the box is locked, and the code is on a note nearby (far up the
	            ladder torn in two, each half in a place of its own)
	  Switches  they go in an order printed on a tag nearby
	  Panel     one board at the box itself, dealt by Level/Generators/Pack
	A tower with a puzzle unlocks SEALED (Towers.seal): a blue-grey ring
	that takes no workers, stepped here instead of by Towers.step. Once solved,
	`step` says so once and CampaignService turns the tower Dark (Towers.solve),
	to be lit exactly as before; a relight never asks again.

	What is carried is Campaign/TowerPuzzleCarry's, the one with the key
	Campaign/TowerPuzzleKeeper's, and the small things all of them use are in
	Campaign/TowerPuzzleKit.

	── WHEN ────────────────────────────────────────────────────────────────────
	  prepare   at prep, inside CampaignService:onPrep after Finale.arm: each
	            tower's kind, and where its things go (TowerPuzzleSpots.plan,
	            which reserves the item pads under them before the restock, as
	            this does those beside the junction box). Nothing is built, so
	            nothing can be read or taken early.
	  arm       at the unlock: how hard it is (the towers lit so far), the spots
	            measured again (then their spares, whose pads are reserved once
	            one is taken, then the junction box itself), the code, the order,
	            the panel or the fuse's board rolled, the props built
	            (TowerPuzzleProps) and tagged, and an amber circle put round a
	            point near each thing.
	  onAct     a press on a tagged prop (Remotes.TowerPuzzleAct). Pouring a can
	            is held instead, by SurvivorService like any other hold, which asks
	            and tells `canPour`, `pourShare`, `pourStopped` and `onPoured`.
	  step      five times a second while the tower is Sealed: whoever carries
	            something watched, what was left lying sent home, the one with the
	            key kept, whoever connects the fuse watched, the attributes.
	  reset     at teardown: every prop, tag, pad, attribute and throttle gone.

	── WHAT A CLIENT SEES ──────────────────────────────────────────────────────
	Tags, added and removed only here and in the kit (the props never tag
	themselves), each on exactly the instance `lookup` holds, which is the
	instance a press must name as its target:
	  TowerFuseTag   the floor Model of what is to be carried, by FL_TowerThing
	                 (its PrimaryPart is the hit box)
	  TowerNoteTag   the note's or the tag's Model, with FL_ClueText on it
	  TowerPanelTag  the junction box's plate, a BasePart, with FL_TowerPuzzle
	                 (the kind), FL_TowerPuzzleStep, FL_TowerIndex and, for a
	                 code, FL_PuzzleDigits
	and TowerKeyTag, which nobody presses, on the one who has the key.
	FL_TowerIndex is on every one of them. On the tower model, each written only
	when it changes and left at Done once solved: Attributes.LightTower's Puzzle
	(the kind), PuzzleStep (Types.TowerPuzzle has the steps), PuzzleShown (the code
	or the order as said, from the first read on), PuzzleBoard, PuzzleHave and
	PuzzleWant. On the carrier's Player, FL_CarryingFuse = the tower's index and
	FL_CarryingWhat; on whoever has the fuse's board open, FL_ConnectingFuse, the
	index.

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
	Every timer (an idle carrier, a dropped fuse going home, a fuse nobody
	connects, a board nobody gets done, the one with the key) and the "Got the
	fuse." gap run on the puzzle's own clock, which only `step` advances, so a
	solo pause freezes them with the round. Cooldowns and lockouts are each
	player's own, on server time, which is all anti-spam needs.

	── THE FUSE, CONNECTED BY ANYBODY ──────────────────────────────────────────
	FIT ends the carrying: the fuse is in its box for good. The board is dealt at
	the unlock (Level/Puzzles/TowerFuse) and is the box's, not a player's. FIT hands
	it to whoever fitted the fuse at once, CONNECT to anybody after that, as it was
	last left: closing it hands back how its tiles stand (`leave`), so what is turned
	stays turned. Two at once each work their own copy and cannot get in each other's
	way; the first lamp lit is the solve. The turns a claim carries are read against
	the board dealt here, and whether they light the lamp is TowerFuse's to say.

	── THE CLEAN JOB ───────────────────────────────────────────────────────────
	Done without a wrong try, by anybody: the fuse's lamp lit within its board's
	budget of turns; no wrong code and no wrong order; no FAULT, and none of the
	misses a board counts itself (Pack.clean); no can and no key dropped on the way.
	`bonusFor` says what it is worth to the tower, CampaignService pays the rest.

	── NEVER SEALED FOR GOOD ───────────────────────────────────────────────────
	A prepare that throws gives no tower a puzzle; an arm that fails takes its
	props down again, and the tower unlocks straight to its white ring; a step
	that throws is abandoned (`abandon`) and the tower solved. CampaignService
	does all three, warned once. A fuse with no board to connect does its job by
	being fitted; a board that cannot be judged counts as right; one nobody has
	connected for FuseLetThrough, or got done for BoardLetThrough since it was first
	opened, for whatever reason, is let through; and a key nobody can be found to
	carry lies in the circle.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local GeneratorConfig = require(Shared.Config.GeneratorConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local Pack = require(script.Parent.Parent.Parent.Level.Generators.Pack)
local Habits = require(script.Parent.Parent.Parent.Security.Habits)
local TowerCode = require(script.Parent.Parent.Parent.Level.Puzzles.TowerCode)
local TowerFuse = require(script.Parent.Parent.Parent.Level.Puzzles.TowerFuse)
local TowerOrder = require(script.Parent.Parent.Parent.Level.Puzzles.TowerOrder)
local Carry = require(script.Parent.TowerPuzzleCarry)
local Deal = require(script.Parent.TowerPuzzleDeal)
local Keeper = require(script.Parent.TowerPuzzleKeeper)
local Kit = require(script.Parent.TowerPuzzleKit)
local ModelKit = require(script.Parent.ModelKit)
local TowerPuzzleProps = require(script.Parent.TowerPuzzleProps)
local TowerPuzzleSpots = require(script.Parent.TowerPuzzleSpots)
local Types = require(script.Parent.Types)

type Ctx = Types.Ctx
type Tower = Types.Tower
type PuzzlePlan = Types.PuzzlePlan
type TowerPuzzle = Types.TowerPuzzle
type Paper = Types.Paper

local PUZZLES = CampaignConfig.TowerPuzzles
local LADDER = PUZZLES.Ladder
local COPY = CampaignConfig.Copy
local NUDGE = CampaignConfig.Nudge
local DEBUG = CampaignConfig.Debug
local TA = Attributes.LightTower
local PA = Attributes.Player
local PZ = Attributes.Puzzle

local REACH, EPSILON, UPRIGHT_ONLY = Kit.REACH, Kit.EPSILON, Kit.UPRIGHT_ONLY
local warnOnce, guarded, setAttribute, playOn = Kit.warnOnce, Kit.guarded, Kit.setAttribute, Kit.playOn
local callout, notice, atMachine, plateOf = Kit.callout, Kit.notice, Kit.atMachine, Kit.plateOf
local lookup, register, retireAll, forgetAll = Kit.lookup, Kit.register, Kit.retireAll, Kit.forgetAll
local publishPuzzle, hideSearch, showSearch = Kit.publishPuzzle, Kit.hideSearch, Kit.showSearch

-- How far over the circle's centre the arrow points: about a survivor's chest.
local ARROW_LIFT = 3
--[[ With no spot left (the junction tier) the fuse's case, a can, the note or the
     tag stands on the ring's floor this far out from the box's front and this
     far along the trailer away from the Panel, so it never stands between a
     player and the box's plate, or on the Panel's supplies... ]]
local JUNCTION_OUT = 2
local JUNCTION_SIDE = 2.2
-- ...a second and a third thing this much further along...
local JUNCTION_NEXT = 2
-- ...on floor no further than this above or below the ring's.
local JUNCTION_RISE = 3
-- Two things of one tower's are at least this far apart when one of them moves to a spare.
local SPARE_APART = 4
--[[ And at prep a second circle keeps clear of the first, where there is room: this many
     points this far round the first thing are out of bounds to the next. ]]
local CLEAR_POINTS = 8
local CLEAR_OUT = 9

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
	take = { role = "load", kinds = { Fuse = true, Fuel = true, Key = true } },
	read = { role = "paper", kinds = { Code = true, Switches = true } },
	fit = { role = "plate", kinds = { Fuse = true, Key = true } },
	code = { role = "plate", kinds = { Code = true } },
	open = { role = "plate", kinds = { Fuse = true, Switches = true, Panel = true } },
	connect = { role = "plate", kinds = { Fuse = true } },
	leave = { role = "plate", kinds = { Fuse = true } },
	switches = { role = "plate", kinds = { Switches = true } },
	panel = { role = "plate", kinds = { Panel = true } },
})

-- The step a freshly armed puzzle starts on, and the step the last read moves it to.
local FIRST_STEP = table.freeze({
	Fuse = "Find",
	Fuel = "Find",
	Key = "Hunt",
	Code = "Find",
	Switches = "Find",
	Panel = "Open",
})
local READ_STEP = table.freeze({ Code = "Enter", Switches = "Throw" })
-- What is carried to the box, by the kinds that have something carried.
local CARRIED = table.freeze({ Fuse = "Fuse", Fuel = "Can", Key = "Key" })
--[[ The boards that have words of their own, by GeneratorConfig.Kind. The generators' are
     all of them WIRING FAULT, FIX THE WIRES, as they were before there were others. ]]
local NAMED = table.freeze({ Echo = true, Dial = true, Crank = true })
-- The junction box's face while each is unsolved (TowerPuzzleProps.setBox).
local BOX_LOOK = table.freeze({
	Fuse = "NoFuse",
	Fuel = "Fuel",
	Key = "NeedsKey",
	Code = "Locked",
	Switches = "SwitchFault",
	Panel = "WiringFault",
	Echo = "NoSignal",
	Dial = "OffAir",
	Crank = "EngineOff",
})
-- What the thing is called in a warning.
local THING_NAME =
	table.freeze({ Fuse = "fuse", Fuel = "fuel", Key = "key", Code = "note", Switches = "tag" })
-- By name: what Copy says goes by the map, and this file is read before there is one.
local SAY_LINE = table.freeze({
	Fuse = "SayFuse",
	Fuel = "SayFuel",
	Key = "SayKey",
	Code = "SayCode",
	Switches = "SaySwitches",
	Panel = "SayPanel",
	Echo = "SayEcho",
	Dial = "SayDial",
	Crank = "SayCrank",
})
local CLAUSE_LINE = table.freeze({
	Fuse = "ClauseFuse",
	Fuel = "ClauseFuel",
	Key = "ClauseKey",
	Code = "ClauseCode",
	Switches = "ClauseSwitches",
	Panel = "ClausePanel",
	Echo = "ClauseEcho",
	Dial = "ClauseDial",
	Crank = "ClauseCrank",
})
local FIXED_LINE =
	table.freeze({ Panel = "ReplyFixed", Echo = "ReplyEcho", Dial = "ReplyDial", Crank = "ReplyCrank" })
local ARROW_LABEL = table.freeze({
	Fuse = COPY.ArrowFuse,
	Fuel = COPY.ArrowCan,
	Key = COPY.ArrowKey,
	Code = COPY.ArrowNote,
	Switches = COPY.ArrowTag,
})

local TowerPuzzles = {}

-- serverNow() of each player's last act past the shape check: the packet floor.
local throttle: { [Player]: number } = {}
-- The keys of this round's fuse boards (TowerFuse.key), so no two are alike.
local dealtBoards: { [string]: boolean } = {}
-- What the last round on this server began with, so that this one begins with another.
local lastFirst: string? = nil
-- CampaignService's, handed over once (setHooks): its beat, the one CampaignBeat sender.
local hooks = { beat = nil :: any }
-- Studio's Puzzle switch (TestSwitches): what every tower asks for from now on. Never set in a published game.
local test = { name = nil :: string?, level = nil :: number? }

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function flatUnit(vector: Vector3, fallback: Vector3): Vector3
	local level = Kit.flat(vector)
	return if level.Magnitude > 1e-3 then level.Unit else fallback
end

-- Its puzzle by the name its words go by: the kind, or a board that has words of its own.
local function wordOf(puzzle: TowerPuzzle): string
	local board = puzzle.panelKind
	return if board and NAMED[board] then board else puzzle.kind
end

--[[ The floor beside a junction box, just out from its front and along the
     trailer away from the Panel, on the ring's floor: where a thing goes on
     the junction tier (the `place`th of them that far along), and the circle once
     the fuse is in its box. The paper faces out, so a player standing back from the
     box reads it. ]]
local function besideBox(tower: Tower, plan: PuzzlePlan, place: number?): (Vector3, CFrame)
	local mount = plan.junction
	local out = flatUnit(mount.LookVector, flatUnit(plan.front, Vector3.zAxis))
	local along = flatUnit(plan.axis, out:Cross(Vector3.yAxis))
	local panel = tower.panel
	if panel and Kit.flat(panel.Position - mount.Position):Dot(along) > 0 then
		along = -along
	end
	local side = JUNCTION_SIDE + JUNCTION_NEXT * ((place or 1) - 1)
	local point = mount.Position + out * JUNCTION_OUT + along * side
	local ringY = tower.site.position.Y
	local floor =
		ModelKit.groundBelow(Vector3.new(point.X, ringY + JUNCTION_RISE, point.Z), {}, JUNCTION_RISE * 2)
	if not floor or math.abs(floor.Y - ringY) > JUNCTION_RISE then
		floor = Vector3.new(point.X, ringY, point.Z)
	end
	return floor, Kit.facing(floor, floor + out)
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

-- Nobody carries anything of this puzzle's any more.
local function letGoAll(tower: Tower, puzzle: TowerPuzzle)
	for _, load in puzzle.loads do
		Carry.letGo(tower, puzzle, load)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Solving
-- ════════════════════════════════════════════════════════════════════════════

--[[ The box of a puzzle that is done: READY under its green lamp, the switches
     thrown, or the fuse seated with the current in it (a spark, and a hum for as
     long as the box stands), and the sounds of it. ]]
local function readyBox(puzzle: TowerPuzzle)
	local box, plate = puzzle.box, plateOf(puzzle)
	if puzzle.kind == "Fuse" then
		guarded("TowerPuzzleProps.fitFuse", TowerPuzzleProps.fitFuse, box)
	elseif puzzle.kind == "Switches" then
		guarded("TowerPuzzleProps.setSwitches", TowerPuzzleProps.setSwitches, box, puzzle.colours or {}, true)
	elseif puzzle.kind == "Key" then
		guarded("TowerPuzzleProps.turnKey", TowerPuzzleProps.turnKey, box)
	end
	guarded("TowerPuzzleProps.setBox", TowerPuzzleProps.setBox, box, "Ready")
	if puzzle.kind == "Fuse" then
		playOn(AudioConfig.Campaign.FuseSpark, plate)
		local hum = playOn(AudioConfig.Campaign.FuseHum, plate)
		if hum then
			puzzle.props:add(hum)
		end
	elseif puzzle.kind ~= "Code" and puzzle.kind ~= "Panel" then
		playOn(AudioConfig.Campaign.PuzzleClunk, plate)
	end
	playOn(AudioConfig.Campaign.PuzzleReady, plate)
end

-- What a tower's note, a half of it or its tag is called among the papers the team keeps (NotesService).
local function noteKey(tower: Tower, half: number?): string
	return "tower" .. tower.index .. (if half and half > 1 then ":" .. half else "")
end

-- Its puzzle is over, one way or the other: what its papers said opens nothing any more.
local function dropNotes(tower: Tower)
	local notes = Registry.find("NotesService")
	if notes then
		notes:drop(noteKey(tower))
		notes:drop(noteKey(tower, 2))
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
	Kit.hideAll(puzzle)
	letGoAll(tower, puzzle)
	Keeper.stop(puzzle)
	freeHands(tower, puzzle)
	readyBox(puzzle)
	publishPuzzle(tower, puzzle)
	dropNotes(tower)
end

--[[ Whether it was a clean job, for every kind but the fuse, whose board counts its own
     turns (onConnect). None with the ladder off, as it was. ]]
local function markClean(puzzle: TowerPuzzle)
	puzzle.clean = puzzle.level ~= nil and puzzle.slips == 0
end

-- A wrong answer at the box: its lamp flashes and it buzzes.
local function fault(puzzle: TowerPuzzle)
	puzzle.slips += 1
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

--[[ FIT: only the carrier. The key opens the box, and that is the solve. The fuse
     leaves them for good and stays in the box, whose wires are next: the one who
     fitted it has the board at once, the circle goes to the foot of the box and
     everybody hears what to do. Their own second press finds it in, and is anybody's
     press on the box by then. With no board to connect (none could be dealt) a fitted
     fuse is the solve. ]]
local function onFit(tower: Tower, puzzle: TowerPuzzle, player: Player)
	if puzzle.step == "Connect" then
		handBoard(tower, puzzle, player, "fit")
		return
	end
	local load = Carry.of(puzzle, player)
	local key = puzzle.kind == "Key"
	if not load then
		local reason = if Carry.holder(puzzle)
			then (if key then COPY.ReplyKeyTaken else COPY.ReplyFuseTaken)
			else (if key then COPY.ReplyNoKey else COPY.ReplyNoFuse)
		sendResult(player, "fit", tower.index, false, reason)
		notice(player, reason)
		return
	end
	if key or not puzzle.deal then
		if key then
			markClean(puzzle)
		end
		Carry.spend(tower, puzzle, load)
		solvePuzzle(tower, puzzle, player, "fit", if key then COPY.ReplyUnlocked else nil)
		return
	end
	Carry.spend(tower, puzzle, load)
	puzzle.step = "Connect"
	puzzle.connecting = 0
	handBoard(tower, puzzle, player, "fit")
	guarded("TowerPuzzleProps.fitFuse", TowerPuzzleProps.fitFuse, puzzle.box)
	guarded("TowerPuzzleProps.setBox", TowerPuzzleProps.setBox, puzzle.box, "Connect")
	playOn(AudioConfig.Campaign.PuzzleClunk, plateOf(puzzle))
	local foot = guarded("besideBox", besideBox, tower, puzzle.plan)
	if typeof(foot) == "Vector3" then
		showSearch(puzzle, puzzle, foot, PUZZLES.DroppedRadius)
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

--[[ READ: the page is already open on the reader's screen. The first read of a paper
     hides its circle and has the reader say what is on it; the last of them (there are
     two of a torn note) moves the step on and puts the code or the order on every card,
     where until then stands what is known of it. Any later read just answers. ]]
local function onRead(tower: Tower, puzzle: TowerPuzzle, player: Player, paper: Paper, thing: Instance)
	local torn = #puzzle.papers > 1
	--[[ And kept for the whole team: the box can be a street away from its note,
	     with a wave in between. Until the puzzle is solved (dropNotes). ]]
	local notes = Registry.find("NotesService")
	if notes then
		notes:keep(player, paper.key, thing, {
			headline = if torn
				then PUZZLES.Note.halfPrompt
				elseif puzzle.kind == "Code" then PUZZLES.Note.prompt
				else PUZZLES.Tag.prompt,
			place = tower.index,
		})
	end
	if not paper.read then
		paper.read = true
		setAttribute(thing, TA.Read, true)
		hideSearch(puzzle, paper)
		local read = 0
		for _, other in puzzle.papers do
			read += if other.read then 1 else 0
		end
		if torn then
			puzzle.have = read
		end
		if read == #puzzle.papers then
			puzzle.read = true
			puzzle.shown = puzzle.spoken
			puzzle.step = READ_STEP[puzzle.kind] or puzzle.step
		else
			puzzle.shown = paper.spoken
		end
		publishPuzzle(tower, puzzle)
		local line = if not puzzle.read
			then COPY.SayReadHalf
			elseif puzzle.kind == "Code" then COPY.SayReadCode
			else COPY.SayReadOrder
		callout(player, string.format(line, puzzle.shown or ""))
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
	if typeof(code) ~= "string" or #code ~= #(puzzle.answer or "") or string.match(code, "^%d+$") == nil then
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
	markClean(puzzle)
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
	puzzle.openedAt = puzzle.openedAt or puzzle.clock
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
	if not thrown or #thrown ~= #(puzzle.order or {}) then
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
	markClean(puzzle)
	solvePuzzle(tower, puzzle, player, "switches", COPY.ReplySwitchesSet)
end

--[[ A board's answer: the cooldown, then Pack.sanitise and Pack.check. A FAULT keeps
     the same deal. A check that throws counts as right: never sealed for good. What the
     board counted itself, a wrong lamp or a pull that missed, costs only the bonus. ]]
local function onPanel(tower: Tower, puzzle: TowerPuzzle, player: Player, sent: any, now: number)
	local index = tower.index
	local entry = triesOf(puzzle, player)
	if now - entry.at < PUZZLES.PanelCooldown then
		sendResult(player, "panel", index, false, COPY.ReplyWait, entry.at + PUZZLES.PanelCooldown)
		return
	end
	entry.at = now
	local given = Pack.sanitise(sent)
	local right = false
	if given then
		local ok, answer = pcall(Pack.check, puzzle.deal, given)
		if not ok then
			warnOnce("panel", "Pack.check threw, so the board counts as done: " .. tostring(answer))
		end
		right = not ok or answer == true
	end
	if not given or not right then
		fault(puzzle)
		sendResult(player, "panel", index, false, COPY.ReplyFault, now + PUZZLES.PanelCooldown)
		return
	end
	markClean(puzzle)
	local judge = (Pack :: any).clean
	if puzzle.clean and typeof(judge) == "function" then
		local ok, clean = pcall(judge, puzzle.deal, given)
		puzzle.clean = ok and clean == true
	end
	solvePuzzle(tower, puzzle, player, "panel", (COPY :: any)[FIXED_LINE[wordOf(puzzle)]])
end

-- ════════════════════════════════════════════════════════════════════════════
--  Pouring a can (held by SurvivorService)
-- ════════════════════════════════════════════════════════════════════════════

-- Whether `player` has a can to pour in at `target`, the box of a tower that wants it.
function TowerPuzzles.canPour(ctx: Ctx?, player: Player, target: Instance): boolean
	local row = lookup[target]
	if not ctx or not row or row.role ~= "plate" or not row.live then
		return false
	end
	local tower, puzzle = row.tower, row.puzzle
	return tower.puzzle == puzzle
		and tower.state == "Sealed"
		and not puzzle.solved
		and puzzle.kind == "Fuel"
		and Carry.of(puzzle, player) ~= nil
end

-- The can `player` carries, in whichever tower's puzzle, and those two.
local function canOf(ctx: Ctx?, player: Player): (any, TowerPuzzle?, Tower?)
	for _, tower in if ctx then ctx.towers else {} do
		local puzzle = tower.puzzle
		local load = if puzzle and puzzle.kind == "Fuel" then Carry.of(puzzle, player) else nil
		if load then
			return load, puzzle, tower
		end
	end
	return nil, nil, nil
end

-- How much of their can is in already, 0 to 1: where the hold begins.
function TowerPuzzles.pourShare(ctx: Ctx?, player: Player): number
	local load = canOf(ctx, player)
	return if load then load.share else 0
end

-- They let go of it, `share` of the way: what is poured stays poured.
function TowerPuzzles.pourStopped(ctx: Ctx?, player: Player, share: number)
	local load = canOf(ctx, player)
	if load and share == share then
		load.share = math.clamp(share, 0, 1)
	end
end

--[[ A can is empty: off its carrier for good and counted on the box, and the last of
     them is the solve. SurvivorService has asked canPour again the moment before. ]]
function TowerPuzzles.onPoured(ctx: Ctx?, player: Player, target: Instance)
	if not TowerPuzzles.canPour(ctx, player, target) then
		return
	end
	local row = lookup[target]
	local tower, puzzle = row.tower, row.puzzle
	Carry.spend(tower, puzzle, Carry.of(puzzle, player) :: any)
	puzzle.have = (puzzle.have or 0) + 1
	guarded("TowerPuzzleProps.setCount", TowerPuzzleProps.setCount, puzzle.box, puzzle.have, puzzle.want)
	if puzzle.have >= (puzzle.want or 1) then
		markClean(puzzle)
		solvePuzzle(tower, puzzle, player, "pour", COPY.ReplyFueled)
		return
	end
	playOn(AudioConfig.Campaign.PuzzleClunk, plateOf(puzzle))
	publishPuzzle(tower, puzzle)
	callout(player, COPY.SayPoured)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Arming
-- ════════════════════════════════════════════════════════════════════════════

local function freshPuzzle(kind: string, plan: PuzzlePlan, panelKind: string?): TowerPuzzle
	return {
		kind = kind,
		plan = plan,
		more = {},
		level = nil,
		step = "Idle",
		solved = false,
		reported = false,
		armed = false,
		clock = 0,
		props = Trove.new(),
		box = nil,
		loads = {},
		papers = {},
		have = nil,
		want = nil,
		marker = nil,
		search = nil,
		searchVersion = 0,
		keeper = nil,
		values = nil,
		answer = nil,
		order = nil,
		colours = nil,
		panelKind = panelKind,
		deal = nil,
		shown = nil,
		read = false,
		saidAt = -math.huge,
		slips = 0,
		openedAt = nil,
		tries = {},

		-- Beyond Types.TowerPuzzle (the lead's): the code or the order as said, kept here
		-- until the last read publishes it, and the tier the first thing went to at the unlock.
		spoken = nil,
		tier = plan.tier,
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

-- How many things of `kind` there are to find at `level` (nil: with the ladder off).
local function thingsAt(kind: string, level: number?): number
	if kind == "Panel" then
		return 0
	elseif kind == "Fuel" then
		return Deal.at(LADDER.Cans, level or 1)
	elseif kind == "Code" and level and level >= LADDER.CodeHalvesFrom then
		return 2
	end
	return 1
end

-- And how many this team is asked for: somebody alone is never asked for more than CansAlone.
local function thingsFor(kind: string, level: number?): number
	local count = thingsAt(kind, level)
	if kind == "Fuel" then
		local survivors = Registry.find("SurvivorService")
		local ok, roster = false, nil
		if survivors and typeof(survivors.getRosterCount) == "function" then
			ok, roster = pcall(survivors.getRosterCount, survivors)
		end
		if not ok or (tonumber(roster) or 1) <= 1 then
			count = math.min(count, LADDER.CansAlone)
		end
	end
	return count
end

--[[ The spots a later thing of `tower`'s has to keep clear of: those of the others, and
     round each of its own a ring of points, so that two circles do not lie in each
     other. Not in a maze, where there are few places and each is a corridor of its own. ]]
local function clearOf(tower: Tower, taken: { Vector3 }, own: { Vector3 }): { Vector3 }
	local out = table.clone(taken)
	for _, spot in own do
		table.insert(out, spot)
		if not tower.site.indoors then
			for point = 0, CLEAR_POINTS - 1 do
				local angle = point * (math.pi * 2 / CLEAR_POINTS)
				table.insert(out, spot + Vector3.new(math.cos(angle), 0, math.sin(angle)) * CLEAR_OUT)
			end
		end
	end
	return out
end

-- The item pads `plan` holds, given back.
local function releasePlan(plan: any)
	local placer = Registry.find("ItemPlacer")
	local pads = if typeof(plan) == "table" then plan.pads else nil
	if placer and typeof(placer.releasePad) == "function" and typeof(pads) == "table" then
		for _, pad in pads do
			pcall(placer.releasePad, placer, pad)
		end
	end
end

--[[ Plans for as many things as `count`, the first being puzzle.plan. One that cannot be
     made is left out: its thing goes beside the box (spotAtUnlock's rule). Closer
     together than two circles when there is no room for that, and never closer than any
     two spots are. ]]
local function planMore(
	ctx: Ctx,
	tower: Tower,
	puzzle: TowerPuzzle,
	count: number,
	taken: { Vector3 },
	random: Random
)
	while #puzzle.more + 1 < count do
		local own: { Vector3 } = {}
		for _, plan in { puzzle.plan, unpack(puzzle.more) } do
			if typeof(plan.spot) == "Vector3" then
				table.insert(own, plan.spot)
			end
		end
		local near = table.clone(taken)
		for _, spot in own do
			table.insert(near, spot)
		end
		local ok, plan = false, nil
		for _, clear in { clearOf(tower, taken, own), near } do
			releasePlan(if ok then plan else nil)
			ok, plan = pcall(TowerPuzzleSpots.plan, ctx, tower, puzzle.kind, clear, random, true)
			if ok and plan.tier ~= "Near" and plan.tier ~= "Junction" then
				break
			end
		end
		if not ok or typeof(plan) ~= "table" then
			warnOnce("more:" .. tower.index, "a puzzle's next thing could not be placed: " .. tostring(plan))
			return
		end
		table.insert(puzzle.more, plan)
		if typeof(plan.spot) == "Vector3" then
			table.insert(taken, plan.spot)
		end
	end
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

-- What one paper says: its print, its page, and how that is said.
type Sheet = { print: string, page: string, spoken: string }

--[[ This tower's roll, checked before anything is built: a code the keypad
     cannot take, or an order that is not a shuffle of the bank, would seal
     the tower for good. Returns true and what its papers say (none for a kind
     without), or false and why. ]]
local function rollFor(tower: Tower, puzzle: TowerPuzzle, random: Random): (boolean, any)
	local kind, level = puzzle.kind, puzzle.level
	if kind == "Code" then
		local count = if level then Deal.at(LADDER.CodeDigits, level) else PUZZLES.CodeDigits
		local values = TowerCode.generate(random, tower.index, count)
		local code = TowerCode.answer(values)
		local spoken = TowerCode.spoken(values)
		if typeof(code) ~= "string" or #code ~= count or string.match(code, "^%d+$") == nil then
			return false, string.format("TowerCode rolled no %d-digit code", count)
		end
		local sheets: { Sheet }
		if thingsAt(kind, level) > 1 then
			sheets = TowerCode.halves(values, TowerCode.tear(random, count))
		else
			local printed, page = TowerCode.surfaces(values)
			sheets = { { print = printed, page = page, spoken = spoken } }
		end
		for _, sheet in sheets do
			if not nonEmpty(sheet.spoken) or not nonEmpty(sheet.print) or not nonEmpty(sheet.page) then
				return false, "TowerCode printed no note"
			end
		end
		puzzle.values = values
		puzzle.answer = code
		puzzle.spoken = spoken
		return true, sheets
	elseif kind == "Switches" then
		local count = if level then Deal.at(LADDER.Switches, level) else PUZZLES.SwitchCount
		local values = TowerOrder.generate(random, tower.index, count)
		local order = TowerOrder.order(values)
		local colours = TowerOrder.colours(values)
		local spoken = TowerOrder.spoken(values)
		local printed, page = TowerOrder.surfaces(values)
		if not isShuffle(order, count) then
			return false, string.format("TowerOrder rolled no order of %d switches", count)
		end
		if typeof(colours) ~= "table" or #colours ~= count then
			return false, string.format("TowerOrder named no bank of %d colours", count)
		end
		for _, colour in colours do
			if not nonEmpty(colour) then
				return false, "TowerOrder named a colour with no name"
			end
		end
		if not nonEmpty(spoken) or not nonEmpty(printed) or not nonEmpty(page) then
			return false, "TowerOrder printed no tag"
		end
		puzzle.values = values
		puzzle.order = table.clone(order)
		puzzle.colours = table.clone(colours)
		puzzle.spoken = spoken
		return true, { { print = printed, page = page, spoken = spoken } }
	elseif kind == "Panel" then
		local panelKind = puzzle.panelKind
		local deal = if typeof(panelKind) == "string"
			then (Pack :: any).deal(panelKind, random, level)
			else nil
		if typeof(deal) ~= "table" or typeof(deal.kind) ~= "string" or typeof(deal.challenge) ~= "table" then
			return false, string.format("Pack dealt no %s panel", tostring(panelKind))
		end
		puzzle.deal = deal
	elseif kind == "Fuse" then
		--[[ Not a reason to fail the arm: the tower still wants its fuse, and with
		     no board FIT alone does the job (onFit). ]]
		local deal = guarded("TowerFuse.deal", TowerFuse.deal, random, dealtBoards, level)
		if typeof(deal) == "table" then
			puzzle.deal = deal
			puzzle.turns = table.create(#deal.tiles, 0)
		else
			warnOnce("board", "TowerFuse dealt no board, so a fuse connects by being fitted")
		end
	end
	return true, {}
end

--[[ Where a thing goes at the unlock: an author's marker as it was (their
     choice is never second-guessed), else the chosen spot if it is still one
     (debris, a fallen wall), else the first spare that is, else nil: the junction box
     itself. With the tier it went to. Never where another thing of this puzzle's
     already stands or is still to stand (`used`): a spare of one is often the other's
     own spot. ]]
local function spotAtUnlock(ctx: Ctx, tower: Tower, plan: PuzzlePlan, used: { Vector3 }): (Vector3?, string)
	if plan.tier == "Junction" or typeof(plan.spot) ~= "Vector3" then
		return nil, "Junction"
	end
	local function open(spot: Vector3): boolean
		for _, other in used do
			if (spot - other).Magnitude < SPARE_APART then
				return false
			end
		end
		return guarded("TowerPuzzleSpots.recheck", TowerPuzzleSpots.recheck, spot) == true
	end
	if plan.tier == "Marker" or open(plan.spot) then
		return plan.spot, plan.tier
	end
	for _, spare in plan.spares or {} do
		if typeof(spare) == "Vector3" and open(spare) then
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

--[[ The key is out (TowerPuzzleKeeper): on the ground where he fell, or in the middle of
     the circle he walked about in. ]]
local function onKeyOut(tower: Tower, puzzle: TowerPuzzle, position: Vector3?, killer: Player?)
	local load = puzzle.loads[1]
	if puzzle.solved or not load or puzzle.step ~= "Hunt" then
		return
	end
	hideSearch(puzzle, puzzle)
	-- First, or a key that could not be laid down would leave a hunt with nobody in it (Carry.step gives up on it).
	puzzle.step = "Find"
	local floor = Carry.fall(tower, puzzle, load, position)
	if floor and killer then
		callout(killer, COPY.SayKeyOut)
	end
end

--[[ arm's body, inside its pcall: the roll, the box, the things and their circles,
     the tags, the looks and the attributes, in that order, so a failure
     anywhere leaves nothing published. True, or false and why. ]]
local function build(ctx: Ctx, tower: Tower, puzzle: TowerPuzzle): (boolean, string?)
	local kind = puzzle.kind
	local plan = puzzle.plan
	local index = tower.index
	local random = Random.new()

	local rolled, sheets = rollFor(tower, puzzle, random)
	if not rolled then
		return false, sheets
	end
	-- What it says is the map's own; the code and the order in it are not touched.
	for _, sheet in sheets do
		sheet.print, sheet.page = CampaignConfig.paper(sheet.print), CampaignConfig.paper(sheet.page)
	end

	puzzle.box = TowerPuzzleProps.junction(tower, plan, puzzle.props, {
		board = puzzle.panelKind,
		switches = if puzzle.order then #puzzle.order else nil,
	})
	local plate = plateOf(puzzle)
	if not plate then
		return false, "TowerPuzzleProps.junction built no plate to press"
	end

	local count = thingsFor(kind, puzzle.level)
	if count > 1 then
		local taken = {}
		for _, other in ctx.towers do
			local spot = if other ~= tower and other.puzzle then other.puzzle.plan.spot else nil
			if typeof(spot) == "Vector3" then
				table.insert(taken, spot)
			end
		end
		planMore(ctx, tower, puzzle, count, taken, random)
		puzzle.have, puzzle.want = 0, count
	elseif kind == "Fuel" then
		puzzle.have, puzzle.want = 0, count
	end

	local used = {}
	for place = 1, count do
		local own = if place == 1 then plan else puzzle.more[place - 1]
		local spot, tier = nil, "Junction"
		if own then
			-- And clear of those that are still to be put down, which keep the spots they were planned.
			local others = table.clone(used)
			for later = place, count - 1 do
				local next = puzzle.more[later]
				if next and typeof(next.spot) == "Vector3" then
					table.insert(others, next.spot)
				end
			end
			spot, tier = spotAtUnlock(ctx, tower, own, others)
		end
		local floor, frame
		if spot then
			-- On the spot, looking flat toward the ring's centre: the paper's print faces the tower.
			floor, frame = spot, Kit.facing(spot, tower.site.position)
			table.insert(used, spot)
			if tier == "Spare" then
				-- A spare's item pads were left to the restocks at prep; from now they are held, as the spot's were.
				guarded("TowerPuzzleSpots.reserve", TowerPuzzleSpots.reserve, ctx, own, spot)
			end
		else
			floor, frame = besideBox(tower, plan, place)
		end
		if place == 1 then
			puzzle.tier = tier
		end

		-- Round a point near it, never on it; none at the junction box, where the arrow already is.
		local centre, radius = nil, PUZZLES.SearchRadius
		if spot then
			if tower.site.indoors then
				-- In a maze a middle a few studs off can be in the next corridor: here it is on the thing itself.
				centre, radius = floor, PUZZLES.DroppedRadius + 1
			else
				centre =
					guarded("TowerPuzzleSpots.searchCentre", TowerPuzzleSpots.searchCentre, floor, random)
				centre = if typeof(centre) == "Vector3" then centre else floor
			end
		end

		if CARRIED[kind] then
			local load = Carry.new(CARRIED[kind])
			load.home = frame
			table.insert(puzzle.loads, load)
			if kind == "Fuse" then
				guarded("TowerPuzzleProps.case", TowerPuzzleProps.case, frame, index, puzzle.props)
			end
			if kind == "Key" then
				-- Laid only once he is dead; until then the circle is the one he walks about in.
				showSearch(puzzle, puzzle, floor, PUZZLES.KeyRadius)
				load.homeSearch = if spot then { centre = floor, radius = PUZZLES.DroppedRadius } else nil
				Keeper.start(tower, puzzle, floor, function(position: Vector3?, killer: Player?)
					onKeyOut(tower, puzzle, position, killer)
				end)
			else
				load.homeSearch = if centre then { centre = centre, radius = radius } else nil
				if not Carry.place(tower, puzzle, load) then
					return false, string.format("TowerPuzzleProps.load built no %s", string.lower(load.what))
				end
			end
		else
			local sheet = sheets[place]
			local thing = TowerPuzzleProps.paper(
				if kind == "Code" then "Note" else "Tag",
				frame,
				index,
				sheet.print,
				sheet.page,
				puzzle.props,
				#sheets > 1
			)
			if typeof(thing) ~= "Instance" or not thing:IsA("PVInstance") then
				return false, "TowerPuzzleProps.paper built no paper"
			end
			setAttribute(thing, TA.Index, index)
			local paper: Paper = {
				thing = thing :: any,
				marker = nil,
				search = nil,
				read = false,
				spoken = sheet.spoken,
				key = noteKey(tower, place),
			}
			table.insert(puzzle.papers, paper)
			register(thing, tower, puzzle, "paper", Attributes.TowerNoteTag, paper)
			if centre then
				showSearch(puzzle, paper, centre, radius)
			end
		end
	end

	setAttribute(plate, TA.Puzzle, kind)
	setAttribute(plate, TA.PuzzleBoard, puzzle.panelKind)
	setAttribute(plate, TA.Index, index)
	if puzzle.answer then
		setAttribute(plate, PZ.Digits, #puzzle.answer)
	end
	plate.CanQuery = true
	register(plate, tower, puzzle, "plate", Attributes.TowerPanelTag, nil)

	if kind == "Switches" then
		guarded(
			"TowerPuzzleProps.setSwitches",
			TowerPuzzleProps.setSwitches,
			puzzle.box,
			puzzle.colours,
			false
		)
	elseif kind == "Fuel" then
		guarded("TowerPuzzleProps.setCount", TowerPuzzleProps.setCount, puzzle.box, 0, count)
	end
	guarded("TowerPuzzleProps.setBox", TowerPuzzleProps.setBox, puzzle.box, BOX_LOOK[wordOf(puzzle)])

	puzzle.step = FIRST_STEP[kind]
	publishPuzzle(tower, puzzle)
	return true, nil
end

-- ════════════════════════════════════════════════════════════════════════════
--  Each tick, while the tower is Sealed
-- ════════════════════════════════════════════════════════════════════════════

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

-- A board nobody has got done since it was first opened, for BoardLetThrough: the same way past, for the ladder's.
local function boardStuck(puzzle: TowerPuzzle): boolean
	local opened = puzzle.openedAt
	return puzzle.level ~= nil and opened ~= nil and puzzle.clock - opened >= LADDER.BoardLetThrough - EPSILON
end

-- ════════════════════════════════════════════════════════════════════════════
--  What CampaignService calls
-- ════════════════════════════════════════════════════════════════════════════

-- Once, from CampaignService:start: {beat = beat}, so its beat stays the one CampaignBeat sender.
function TowerPuzzles.setHooks(given: { beat: any })
	hooks.beat = if typeof(given) == "table" then given.beat else nil
	Carry.setBeat(hooks.beat)
end

--[[ `tower`'s puzzle as `pick` has it, planned but not built: its first spot, and those of
     whatever else a tower at `level` has to find. `taken` gets every one of them. Nil,
     warned, when it could not be placed. ]]
local function planFor(
	ctx: Ctx,
	tower: Tower,
	pick: Deal.Pick,
	level: number?,
	taken: { Vector3 },
	random: Random
): TowerPuzzle?
	local kind = pick.kind
	if FIRST_STEP[kind] == nil then
		if nonEmpty(kind) then
			warnOnce("kind:" .. tostring(kind), string.format("no tower puzzle is called %q", kind))
		end
		return nil
	end
	local ok, plan = pcall(TowerPuzzleSpots.plan, ctx, tower, kind, taken, random)
	if not ok or typeof(plan) ~= "table" then
		warnOnce(
			"plan:" .. tower.index,
			string.format(
				"light tower %d's puzzle could not be placed, so it has none this round: %s",
				tower.index,
				tostring(plan)
			)
		)
		return nil
	end
	local puzzle = freshPuzzle(kind, plan, pick.panel)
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
	planMore(ctx, tower, puzzle, thingsAt(kind, level), taken, random)
	return puzzle
end

--[[ Prep: the authors' Light Tower Puzzle Spot markers hidden, every tower's puzzle dealt
     (TowerPuzzleDeal) and planned, each in its own pcall, and Debug.DrawSites' cubes into
     the round's trove. Nothing is built. The towers are lit in their order, so what a
     tower's level will be is known here, and how many things it needs a place for; `arm`
     goes by the towers that are lit by then. With TowerPuzzles.Enabled off it only
     hides the markers, which go for every Campaign round as the tower markers do;
     Debug.SkipPuzzles still plans (and draws, and warns), and `needs` turns the puzzles
     down. ]]
function TowerPuzzles.prepare(ctx: Ctx)
	TowerPuzzleSpots.hideMarkers(ctx)
	if not PUZZLES.Enabled then
		return
	end
	table.clear(dealtBoards)
	local random = Random.new()
	local ladder = LADDER.Enabled
	local picks = if ladder
		then Deal.round(#ctx.towers, random, lastFirst)
		else Deal.asBefore(#ctx.towers, random)
	if ladder and picks[1] then
		lastFirst = Deal.nameOf(picks[1])
	end
	local taken = {}
	local plans = {}
	for order, tower in ctx.towers do
		local pick = picks[order]
		local level = if ladder then Deal.levelOf(order - 1) else nil
		local puzzle = if pick then planFor(ctx, tower, pick, level, taken, random) else nil
		tower.puzzle = puzzle
		if puzzle then
			table.insert(plans, puzzle.plan)
			for _, plan in puzzle.more do
				table.insert(plans, plan)
			end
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

-- Everything this puzzle has in the world, and in anybody's hands, gone.
local function takeDown(tower: Tower, puzzle: TowerPuzzle)
	pcall(Keeper.stop, puzzle)
	pcall(letGoAll, tower, puzzle)
	pcall(freeHands, tower, puzzle)
	forgetAll(puzzle)
	pcall(function()
		puzzle.props:destroy()
	end)
end

-- The item pads its plans hold, given back.
local function releasePads(puzzle: TowerPuzzle)
	for _, plan in puzzle.more do
		releasePlan(plan)
	end
	releasePlan(puzzle.plan)
end

-- The test switch: what it wants of this tower, in place of what it was dealt.
local function asTested(ctx: Ctx, tower: Tower)
	local old = tower.puzzle
	if not test.name or not old then
		return
	end
	takeDown(tower, old)
	releasePads(old)
	pcall(dropNotes, tower)
	local taken = {}
	for _, other in ctx.towers do
		local spot = if other ~= tower and other.puzzle then other.puzzle.plan.spot else nil
		if typeof(spot) == "Vector3" then
			table.insert(taken, spot)
		end
	end
	tower.puzzle = planFor(ctx, tower, Deal.pick(test.name), test.level, taken, Random.new())
end

--[[ The unlock, on a tower Towers.seal has just sealed: how hard it is (one more than the
     towers that are lit), and its props up and pressable (`build`). True, or false and
     why, and on false everything it built is down again and nothing it tagged stays
     pressable: the caller abandons the puzzle and the tower unlocks straight to its
     white ring. ]]
function TowerPuzzles.arm(ctx: Ctx, tower: Tower): (boolean, string?)
	asTested(ctx, tower)
	local puzzle = tower.puzzle
	if not puzzle or puzzle.solved then
		return false, "it has no puzzle to arm"
	end
	if puzzle.armed then
		return true, nil
	end
	if LADDER.Enabled then
		local lit = 0
		for _, other in ctx.towers do
			lit += if other.everLit then 1 else 0
		end
		puzzle.level = if test.name and test.level then test.level else Deal.levelOf(lit)
	end
	local ok, built, why = pcall(build, ctx, tower, puzzle)
	if ok and built == true then
		puzzle.armed = true
		return true, nil
	end
	takeDown(tower, puzzle)
	puzzle.box = nil
	puzzle.keeper = nil
	puzzle.loads, puzzle.papers = {}, {}
	puzzle.marker = nil
	puzzle.search = nil
	puzzle.step = "Idle"
	return false, if ok then tostring(why) else tostring(built)
end

--[[ A puzzle given up on (an arm that failed, a step that threw, a fuse or a board
     nobody got done in time), so its tower can be solved: every prop untagged, the
     circles gone, every carrier let go (and what was left lying taken away), the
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
	Kit.hideAll(puzzle)
	letGoAll(tower, puzzle)
	Keeper.stop(puzzle)
	freeHands(tower, puzzle)
	for _, load in puzzle.loads do
		Carry.lift(puzzle, load)
	end
	if puzzle.box then
		guarded("TowerPuzzleProps.setBox", TowerPuzzleProps.setBox, puzzle.box, "Ready")
	end
	if puzzle.step ~= "Idle" then
		puzzle.step = "Done"
		publishPuzzle(tower, puzzle)
	end
	dropNotes(tower)
end

--[[ One tick of a Sealed tower: the puzzle's clock, the rules of what is carried and of
     the one with the key, the attributes on a change. Returns "Solved" once, the tick
     after the solve, and "Fitted" once, the tick after the fuse goes into its box: the
     team's line has something new to say. A Sealed tower with no armed puzzle is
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
		elseif puzzle.step == "Hunt" then
			Keeper.step(tower, puzzle, dt)
		elseif boardStuck(puzzle) then
			TowerPuzzles.abandon(ctx, tower)
			readyBox(puzzle)
			return "Solved"
		else
			Carry.step(tower, puzzle, dt)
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

	-- The round stands still for them, and so does this. A board that is closed meanwhile is heard.
	if act ~= "leave" and Habits.paused(player) then
		return
	end

	-- 5. The act fits the prop and the kind.
	local fit = FITS[act]
	if row.role ~= fit.role or not fit.kinds[puzzle.kind] then
		return
	end
	--[[ One somebody took a moment ago, or that was sent home: gone, so nothing
	     to measure the reach to. The second of two presses on one frame is
	     told who won, unless the winner pressed it: their own second press (a
	     double tap on a slow link) goes unanswered, as it is on their hip. ]]
	if not row.live then
		local load = row.of
		if act == "take" and load and load.carrier and load.carrier ~= player then
			local taken = Carry.takenLine(load)
			sendResult(player, act, index, false, taken)
			notice(player, taken)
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
		local root = Kit.rootOf(player)
		if root and target:IsA("PVInstance") then
			Habits.reach(player, (root.Position - target:GetPivot().Position).Magnitude, REACH)
		end
		sendResult(player, act, index, false, COPY.ReplyStepUp)
		if act == "take" or act == "fit" or act == "open" then
			notice(player, COPY.ReplyStepUp)
		end
		return
	end

	-- 7 and 8. The act: its state first, then everything that follows from it.
	if act == "take" then
		Carry.take(tower, puzzle, row.of, player, target, function(ok: boolean, reason: string?)
			sendResult(player, "take", index, ok, reason)
		end)
	elseif act == "fit" then
		onFit(tower, puzzle, player)
	elseif act == "read" then
		onRead(tower, puzzle, player, row.of, target)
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
			local load = if Carry.DROP_STATES[newState] then Carry.of(puzzle, player) else nil
			if load then
				local root = Kit.rootOf(player)
				Carry.drop(tower, puzzle, load, if root then root.Position else load.lastAt)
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
		local load = if puzzle then Carry.of(puzzle, player) else nil
		if puzzle and load then
			Carry.drop(tower, puzzle, load, load.lastAt)
		end
	end
end

--[[ Players.PlayerRemoving, always, Campaign or not: the throttle row goes,
     and in a round the leaver's tries, and what they carried, dropped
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
			local load = Carry.of(puzzle, player)
			if load then
				Carry.drop(tower, puzzle, load, load.lastAt)
			end
		end
	end
end

-- The circle this puzzle is about now: its own, or that of the first thing that still has one.
local function searchOf(puzzle: TowerPuzzle): { centre: Vector3, radius: number }?
	if puzzle.search then
		return puzzle.search
	end
	for _, list in { puzzle.loads :: { any }, puzzle.papers } do
		for _, holder in list do
			if holder.search then
				return holder.search
			end
		end
	end
	return nil
end

--[[ Where the arrow points for this tower while an amber circle shows: its
     key (the step and the circles' version in it, so a moved circle moves the
     arrow), a point over the circle's centre and FUSE, FUEL, KEY, CODE NOTE or SWITCH
     TAG, or CONNECT THE FUSE once it is in its box. Nil otherwise, and the
     arrow points at the tower. ]]
function TowerPuzzles.arrowFor(tower: Tower): (string?, Vector3?, string?)
	local puzzle = tower.puzzle
	local search = puzzle and searchOf(puzzle)
	local label = puzzle
		and (if puzzle.step == "Connect" then COPY.ArrowConnect else ARROW_LABEL[puzzle.kind])
	if not search or not label or puzzle.solved or tower.state ~= "Sealed" then
		return nil, nil, nil
	end
	return string.format("tower%d:%s:%d", tower.index, puzzle.step, puzzle.searchVersion),
		search.centre + Vector3.yAxis * ARROW_LIFT,
		label
end

--[[ What RADIO reminds a team of that is getting nowhere with this puzzle: how far they
     have got, as a key that changes with anything they get done, and the line for it. ]]
function TowerPuzzles.stuckAt(tower: Tower): (string, string)
	local puzzle = tower.puzzle :: TowerPuzzle
	local lines: any = NUDGE.Lines
	local word = wordOf(puzzle)
	local step = if puzzle.kind == "Code"
			and puzzle.step == "Find"
			and (puzzle.have or 0) > 0
		then "Half"
		else puzzle.step
	local at = word .. ":" .. step
	local line = lines[at] or lines[word] or lines.Fix
	if puzzle.step == "Find" then
		line ..= if searchOf(puzzle) then NUDGE.Circle else NUDGE.Close
	end
	local holder = Carry.holder(puzzle)
	return string.format("%s:%d:%s", at, puzzle.have or 0, if holder then holder.Name else "nil"), line
end

-- The objective's clause while the tower is Sealed ("fit a fuse in light tower 1"), nil without a puzzle.
function TowerPuzzles.clauseFor(tower: Tower): string?
	local puzzle = tower.puzzle
	local key = puzzle and (if puzzle.step == "Connect" then "ClauseConnect" else CLAUSE_LINE[wordOf(puzzle)])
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
	local key = puzzle and SAY_LINE[wordOf(puzzle)]
	if puzzle and #puzzle.papers > 1 then
		key = "SayCodeHalves"
	end
	return string.format(if key then (COPY :: any)[key] else COPY.SayUnlock, tower.index)
end

-- What the tower's box says from its puzzle on: LIT while the tower is, READY while it is not.
function TowerPuzzles.showLit(tower: Tower, lit: boolean)
	local puzzle = tower.puzzle
	if puzzle and puzzle.box then
		guarded("TowerPuzzleProps.showLit", TowerPuzzleProps.showLit, puzzle.box, lit)
	end
end

--[[ Studio's Puzzle switch (CampaignService:testPuzzle): every tower that is armed from
     now on asks for `name` at `level`, or at its own without one; as dealt with no name.
     Returns what it did, in words. ]]
function TowerPuzzles.setTest(name: string?, level: number?): string
	test.name, test.level = name, level
	if not name then
		return "every light tower asks for what it was dealt"
	elseif not PUZZLES.Enabled or DEBUG.SkipPuzzles then
		return "kept, but the towers' puzzles are off (TowerPuzzles.Enabled, Debug.SkipPuzzles)"
	end
	return string.format(
		"the next light tower asks for %s%s",
		name,
		if level then " at level " .. level else ", as hard as it would be"
	)
end

-- And one that is sealed already: what it asks for is taken down, and the other put up.
function TowerPuzzles.askAgain(ctx: Ctx, tower: Tower): (boolean, string?)
	return TowerPuzzles.arm(ctx, tower)
end

--[[ Teardown: every prop, marker and whatever is at a hip (the puzzles' troves), every
     tag and row, every pad the plans reserved, FL_CarryingFuse, FL_CarryingWhat and
     FL_ConnectingFuse on every player and every throttle. Safe with no
     context, and twice. ]]
function TowerPuzzles.reset(ctx: Ctx?)
	if ctx then
		for _, tower in ctx.towers do
			local puzzle = tower.puzzle
			if puzzle then
				tower.puzzle = nil
				takeDown(tower, puzzle)
				releasePads(puzzle)
				pcall(dropNotes, tower)
			end
		end
	end
	Kit.reset()
	for _, player in Players:GetPlayers() do
		for _, name in { PA.CarryingFuse, PA.CarryingWhat, PA.ConnectingFuse } do
			if player:GetAttribute(name) ~= nil then
				player:SetAttribute(name, nil)
			end
		end
	end
	table.clear(throttle)
end

return TowerPuzzles
