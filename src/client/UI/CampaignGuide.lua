--!nonstrict
--[[
	CampaignGuide — the one next thing to do in a Campaign round, for this player.

	One answer, asked by everything that says it: the card (CampaignController), the
	sign over the thing (WaypointController), the outline on the thing itself
	(OutlineController), the light towers' boards and the prompt at their box (atBox)
	and the tips (LessonController). So no two of them can ever tell a player two things.

	It owns no Instance and no loop, and remembers nothing of the round: every answer is
	worked out from what the server publishes, which is what a late joiner has too.

	    local step = CampaignGuide.read()
	    step.id      "fuse.find", "ring.stand" ... what a tip is taught by
	    step.say     the sentence, in capitals: FIND THE FUSE
	    step.sub     the line under it: IT'S IN THE ORANGE CIRCLE
	    step.goal    where, as an Instance or a Vector3; nil when there is nowhere to go
	    step.mark    what the sign over it says: FUSE
	    step.reach   how near is there, in studs

	── NEVER NOTHING ───────────────────────────────────────────────────────────
	From prep to the escape there is always an answer: with no room for a light tower in
	the map, with a tower whose model has not arrived, at a step this file has never heard
	of, for somebody who joined a second ago. Nil only outside a Campaign round and
	through its escape.

	── FOR WHOM ────────────────────────────────────────────────────────────────
	For whoever the camera is behind. Dead, or watching, that is the teammate on the
	screen: how far it is and whose circle it is are theirs, because theirs is the world
	being looked at.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local GeneratorConfig = require(Shared.Config.GeneratorConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local Glyph = require(script.Parent.Glyph)
local Identity = require(script.Parent.Identity)

local COLOR = UITheme.Color
local GA = Attributes.Game
local PA = Attributes.Player
local TA = Attributes.LightTower
local COPY = CampaignConfig.Copy
local GUIDE = CampaignConfig.Guide
local MODELS = CampaignConfig.Models
local TOWERS = CampaignConfig.Towers
local STATE = Enums.SurvivorState

local player = Players.LocalPlayer

--[[ One answer serves everybody who asks within this many seconds. The card, the sign, the
     outlines and the tips ask a few times a frame between them, and they agree because it is
     the same table they are handed: none of them may write to it. ]]
local KEEP = 0.08

--[[ How far over or under somebody a thing is before it is on another floor, which is as far as
     a circle reaches; and how far the camera is over the body it is measured from. ]]
local FLOOR = TOWERS.RadiusHeight
local EYE_HEIGHT = 1.5

-- Who has light tower n's fuse, a can for it or its key in their hands, and who has its wires open (Campaign/TowerPuzzles).
local CARRYING = PA.CarryingFuse
local CONNECTING = (PA :: any).ConnectingFuse or "FL_ConnectingFuse"

-- The light in the Backrooms' exit door (Campaign/WayOut), whose middle is what the server measures from.
local DOOR_LIGHT = "Way Out"

-- The orange circle's name in the world: the server leaves the tower's number off it (TowerPuzzleProps).
local CIRCLE = (string.gsub(MODELS.MarkerName, "%s*%%d", ""))
-- What the team arrow says while the circle's middle is what it points at, and everything it
-- ever says about the Campaign's own next thing (CampaignService's arrowTarget), on every map.
local CIRCLE_ARROWS = {
	[COPY.ArrowFuse] = true,
	[COPY.ArrowCan] = true,
	[COPY.ArrowKey] = true,
	[COPY.ArrowNote] = true,
	[COPY.ArrowTag] = true,
}
local ARROWS = table.clone(CIRCLE_ARROWS)
ARROWS[COPY.PromptSignal], ARROWS[COPY.ArrowConnect] = true, true

-- And its two words that go by the map: the switch at the end, and "LIGHT TOWER 2" or "LIGHT 2".
local arrowsFor: string? = nil
local function ownArrows(): { [string]: boolean }
	local line = COPY.ArrowTower
	if line ~= arrowsFor then
		arrowsFor = line
		ARROWS[COPY.ArrowMast] = true
		for index = 1, TOWERS.MaxTowers do
			ARROWS[string.format(line, index)] = true
		end
	end
	return ARROWS
end

export type Step = {
	id: string,
	say: string,
	sub: string,
	alone: string?, -- said instead of both while there is a way to go, where there is room for one line
	goal: any,
	mark: string,
	reach: number,
	tone: Color3, -- the sentence's colour
	warn: boolean, -- the line under it is a warning, and drawn in red
	progress: number?, -- 0 to 1 while a ring is filling
	workers: number,
	crew: number,
	inRing: boolean, -- they are there: nothing to point at
}

--[[ Whose eyes these are, where their body is, and where to measure from: the camera itself
     for somebody who has no body and is watching nobody yet. ]]
type Eyes = { who: Player, body: Vector3?, at: Vector3? }

local CampaignGuide = {}

-- ── the world as it was published ───────────────────────────────────────────

local function rootOf(who: Player): BasePart?
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function readEyes(): Eyes
	local camera = Workspace.CurrentCamera
	local subject = camera and camera.CameraSubject
	local who = player
	if subject and subject:IsA("Humanoid") and subject.Parent then
		who = Players:GetPlayerFromCharacter(subject.Parent) or player
	end
	local root = rootOf(who)
	local body = root and root.Position
	return { who = who, body = body, at = body or (camera and camera.CFrame.Position) }
end
CampaignGuide.eyes = readEyes

-- A string attribute, or "" when it is missing or something else.
local function wordsOf(instance: Instance, name: string): string
	local value = instance:GetAttribute(name)
	return if typeof(value) == "string" then value else ""
end

-- Every light tower that has replicated, by its number.
local function readTowers(): { [number]: Model }
	local found = {}
	for _, model in CollectionService:GetTagged(Attributes.LightTowerTag) do
		local index = math.floor(tonumber(model:GetAttribute(TA.Index)) or 0)
		if index >= 1 and model:IsDescendantOf(Workspace) then
			found[index] = model
		end
	end
	return found
end

--[[ Half a code, with its places further apart: `_ _ _ 8 5` is one long line and two digits
     in a card's small type, and how many are missing is what it is there to say. ]]
local function apart(code: string): string
	return if string.find(code, "_", 1, true) then "  " .. string.gsub(code, " ", "   ") else code
end

-- Where a goal is, or nil for none.
local function placeOf(goal: any): Vector3?
	if typeof(goal) == "Vector3" then
		return goal
	elseif typeof(goal) == "Instance" then
		return if goal:IsA("BasePart") then goal.Position else (goal :: any):GetPivot().Position
	end
	return nil
end
CampaignGuide.placeOf = placeOf

--[[ The prop with `tag` that belongs to light tower `index`: its fuse, its note, its box. Of
     more than one (cans, a torn note), the nearest to `at` that nobody has read yet. ]]
local function propOf(tag: string, index: number, at: Vector3?): Instance?
	local best, least = nil, math.huge
	for _, prop in CollectionService:GetTagged(tag) do
		if
			tonumber(prop:GetAttribute(TA.Index)) == index
			and prop:GetAttribute(TA.Read) ~= true
			and prop:IsDescendantOf(Workspace)
		then
			local place = if at then placeOf(prop) else nil
			local away = if at and place then (at - place).Magnitude else 0
			if away < least then
				best, least = prop, away
			end
		end
	end
	return best
end

--[[ Where the team arrow points, while it says one of `labels`. A side puzzle can take it for
     a loot room in the middle of a light tower's own, and that is nobody's next step. ]]
local function arrowAt(labels: { [string]: boolean }): Vector3?
	local position = Workspace:GetAttribute(GA.WaypointPosition)
	return if typeof(position) == "Vector3" and labels[wordsOf(Workspace, GA.WaypointLabel)]
		then position
		else nil
end

--[[ The orange circle that is up, if one is: the nearest to `at` where a tower has more than
     one thing to be found. They are all of one tower: its last is gone before the next tower
     has power. ]]
local function circle(at: Vector3?): any
	local world = Workspace:FindFirstChild(MODELS.WorldFolder)
	local props = world and (world:FindFirstChild("Props") or world)
	local best, least = nil, math.huge
	for _, prop in if props then props:GetChildren() else {} do
		if prop.Name == CIRCLE and prop:IsA("BasePart") then
			local away = if at then (at - prop.Position).Magnitude else 0
			if away < least then
				best, least = prop, away
			end
		end
	end
	return best or arrowAt(CIRCLE_ARROWS)
end

-- Whether `at` is in light tower `model`'s circle, as the server asks it.
local function inside(model: Model, at: Vector3?): boolean
	if not at then
		return false
	end
	local offset = at - model:GetPivot().Position
	local radius = tonumber(model:GetAttribute(TA.Radius)) or TOWERS.Radius
	return math.abs(offset.Y) <= TOWERS.RadiusHeight
		and offset.X * offset.X + offset.Z * offset.Z <= radius * radius
end

-- How many there are to stand in a circle: everybody in the round who is not just watching.
local function roster(): number
	local count = 0
	for _, other in Players:GetPlayers() do
		local survivor = other:GetAttribute(PA.State)
		if survivor ~= nil and survivor ~= STATE.Spectating then
			count += 1
		end
	end
	return math.max(count, 1)
end

-- Somebody besides `who` on their feet in light tower `model`'s circle, for "BEN IS IN THE CIRCLE".
local function mateIn(model: Model, who: Player): Player?
	for _, other in Players:GetPlayers() do
		local survivor = other:GetAttribute(PA.State)
		local root = other ~= who and (survivor == STATE.Healthy or survivor == STATE.Hurt) and rootOf(other)
		if root and inside(model, root.Position) then
			return other
		end
	end
	return nil
end

-- Who has `hand` (CARRYING or CONNECTING) on something of light tower `index`'s: `first` themselves, before anybody else.
local function handOn(hand: string, index: number, first: Player?): Player?
	if first and tonumber(first:GetAttribute(hand)) == index then
		return first
	end
	for _, other in Players:GetPlayers() do
		if tonumber(other:GetAttribute(hand)) == index then
			return other
		end
	end
	return nil
end

-- ── words ───────────────────────────────────────────────────────────────────

-- A teammate as every other screen names them, but never longer than the card has room for.
local function nameOf(who: Player): string
	local name = Identity.name(who)
	if (utf8.len(name) or 0) > GUIDE.NameChars then
		name = string.sub(name, 1, (utf8.offset(name, GUIDE.NameChars) or 1) - 1) .. "…"
	end
	return name
end

-- And in their own colour, which is how you find them on the panels.
local function rich(who: Player?): string
	return if who then Identity.tint(nameOf(who), Identity.color(who)) else GUIDE.Somebody
end

--[[ A switch order as it is said, each colour's name in that colour: the switches' own
     (GeneratorConfig.Wires), a little lighter, because red and violet on a dark card are
     hard to read as they are. ]]
local INK: { [string]: string } = {}
for _, wire in GeneratorConfig.Wires do
	local color = wire.color:Lerp(Color3.new(1, 1, 1), 0.25)
	INK[wire.name] = Identity.tint(wire.name, color)
end
local function inked(order: string): string
	return (string.gsub(order, "%u+", INK))
end

-- What to hold for the switch, on what they are holding: the key, the button, or the pad's own word.
local function useKey(): string
	local input = Registry.find("InputController")
	local scheme = if input and typeof(input.getScheme) == "function" then input:getScheme() else "Touch"
	local key = if scheme == "Touch" then "" else Glyph.forAction("Interact", scheme, input)
	return if key ~= "" then key else "POWER" -- what that button says over the switch (TouchController's DOES)
end

local function make(id: string, say: string, sub: string): Step
	return {
		id = id,
		say = say,
		sub = sub,
		goal = nil,
		mark = "",
		reach = GUIDE.Reach,
		tone = COLOR.TextPrimary,
		warn = false,
		progress = nil,
		workers = 0,
		crew = 1,
		inRing = false,
	}
end
-- For the guide of a Classic round (UI/ClueGuide), whose steps are drawn by the same sign.
CampaignGuide.make = make

-- ── the steps ───────────────────────────────────────────────────────────────

-- Points `step` at light tower `index` itself, whose circle is the reach of it.
local function toTower(step: Step, model: any, index: number): Step
	step.goal, step.mark = model, string.format(GUIDE.MarkTower, index)
	if typeof(model) == "Instance" then
		step.reach = tonumber(model:GetAttribute(TA.Radius)) or TOWERS.Radius
	end
	return step
end

--[[ Something that has to be found: the middle of its circle from afar, and the thing itself
     once they are near enough to be looking at it. With no room for a circle it was put down
     beside the tower's box, and is pointed at from anywhere. ]]
local function toFind(id: string, say: string, mark: string, thing: Instance?, box: any, at: Vector3?): Step
	local spot, place = circle(at), placeOf(thing)
	local step = make(id, say, if spot then GUIDE.InCircle else GUIDE.ByTower)
	local near = place ~= nil and at ~= nil and (at - place).Magnitude <= GUIDE.ThingAt
	step.goal = if thing and (near or not spot) then thing else spot or box
	step.mark = mark
	return step
end

-- Something to do at the tower's box.
local function toBox(id: string, say: string, sub: string, mark: string, box: any): Step
	local step = make(id, say, sub)
	step.goal, step.mark = box, mark
	return step
end

-- Somebody else has it: they are the one to keep alive, all the way to the tower.
local function toCover(model: Model, index: number, holder: Player?, sub: string): Step
	return toTower(make("fuse.cover", string.format(GUIDE.FuseCover, rich(holder)), sub), model, index)
end

-- How many of light tower `model`'s cans are in, and of how many.
local function cansOf(model: Model): (number, number)
	return tonumber(model:GetAttribute(TA.PuzzleHave)) or 0, tonumber(model:GetAttribute(TA.PuzzleWant)) or 1
end

--[[ The fuel. Every can is somebody's to fetch, so this goes by who is asking: whoever has one
     pours it in, everybody else gets the next, and with none left to get they cover. ]]
local function fuel(model: Model, index: number, eyes: Eyes, box: any): Step
	local have, want = cansOf(model)
	local holder = handOn(CARRYING, index, eyes.who)
	local thing = propOf(Attributes.TowerFuseTag, index, eyes.at)
	if holder == eyes.who then
		local sub = string.format(GUIDE.FuelPourSub, have, want)
		return toBox("fuel.pour", GUIDE.FuelPour, sub, GUIDE.MarkCanHere, box)
	elseif not thing and holder then
		return toCover(model, index, holder, GUIDE.FuelCoverSub)
	end
	local say = if have > 0 or holder then GUIDE.FuelMore else GUIDE.FuelFind
	local step = toFind("fuel.find", say, GUIDE.MarkCan, thing, box, eyes.at)
	step.sub = string.format(GUIDE.FuelCount, have, want)
	return step
end

--[[ The key: on one of the horde, whom the sign and the outline stay on wherever he goes; then
     on the ground, and then on its way like the fuse. ]]
local function key(model: Model, index: number, doing: string, eyes: Eyes, box: any): Step
	if doing == "Hunt" then
		local step = make("key.hunt", GUIDE.KeyHunt, GUIDE.KeyHuntSub)
		step.goal = propOf(Attributes.TowerKeyTag, index, eyes.at) or circle(eyes.at) or box
		step.mark = GUIDE.MarkKey
		return step
	elseif doing == "Carry" then
		local holder = handOn(CARRYING, index, eyes.who)
		if holder == eyes.who then
			return toBox("key.fit", GUIDE.KeyUse, GUIDE.BoxKey, GUIDE.MarkKeyHere, box)
		end
		return toCover(model, index, holder, GUIDE.KeyCoverSub)
	end
	local thing = propOf(Attributes.TowerFuseTag, index, eyes.at)
	return toFind("key.find", GUIDE.KeyFind, GUIDE.MarkKey, thing, box, eyes.at)
end

-- The boards that have words of their own; any other is the wires.
local BOARDS = table.freeze({
	Echo = { id = "echo.fix", say = "EchoFix", sub = "BoxEcho", mark = "MarkEcho" },
	Dial = { id = "dial.fix", say = "DialFix", sub = "BoxDial", mark = "MarkDial" },
	Crank = { id = "crank.fix", say = "CrankFix", sub = "BoxCrank", mark = "MarkCrank" },
})

--[[ The target while its puzzle comes first. A step this has no words for (a new one, or one
     that has not arrived yet) still says where to go and that there is something to fix. ]]
local function sealed(model: Model, index: number, eyes: Eyes): Step
	local kind = wordsOf(model, TA.Puzzle)
	local doing = wordsOf(model, TA.PuzzleStep)
	local shown = wordsOf(model, TA.PuzzleShown)
	local box: any = propOf(Attributes.TowerPanelTag, index) or model
	if doing == "Done" then
		-- Solved this instant: the circle turns white on the server's next tick.
		return toTower(make("ring.stand", GUIDE.RingStand, GUIDE.RingAlone), model, index)
	elseif kind == "Fuse" and doing == "Find" then
		local thing = propOf(Attributes.TowerFuseTag, index, eyes.at)
		return toFind("fuse.find", GUIDE.FuseFind, GUIDE.MarkFuse, thing, box, eyes.at)
	elseif kind == "Fuse" and doing == "Carry" then
		local holder = handOn(CARRYING, index)
		if holder == eyes.who then
			return toBox("fuse.fit", GUIDE.FuseFit, GUIDE.BoxFuse, GUIDE.MarkFuseHere, box)
		end
		-- Who has it is a fact, and the card says a job.
		return toCover(model, index, holder, GUIDE.FuseCoverSub)
	elseif kind == "Fuel" then
		return fuel(model, index, eyes, box)
	elseif kind == "Key" and (doing == "Hunt" or doing == "Find" or doing == "Carry") then
		return key(model, index, doing, eyes, box)
	elseif kind == "Fuse" and doing == "Connect" then
		local holder = handOn(CONNECTING, index)
		if holder == nil or holder == eyes.who then
			return toBox("fuse.connect", GUIDE.FuseConnect, GUIDE.BoxConnect, GUIDE.MarkConnect, box)
		end
		local say = string.format(GUIDE.FuseGuard, rich(holder))
		return toTower(make("fuse.cover", say, GUIDE.FuseGuardSub), model, index)
	elseif kind == "Code" and doing == "Find" then
		local thing = propOf(Attributes.TowerNoteTag, index, eyes.at)
		if shown ~= "" then
			-- One half of a torn note is read, and what is on it is the line under the sentence.
			local step = toFind("code.half", GUIDE.CodeHalf, GUIDE.MarkHalf, thing, box, eyes.at)
			step.sub = string.format(GUIDE.CodeHalfSub, apart(shown))
			return step
		end
		return toFind("code.find", GUIDE.CodeFind, GUIDE.MarkNote, thing, box, eyes.at)
	elseif kind == "Code" and doing == "Enter" and shown ~= "" then
		local say = string.format(GUIDE.CodeType, shown)
		return toBox("code.type", say, GUIDE.BoxCode, GUIDE.MarkCodeHere, box)
	elseif kind == "Switches" and doing == "Find" then
		local thing = propOf(Attributes.TowerNoteTag, index, eyes.at)
		return toFind("switch.find", GUIDE.SwitchFind, GUIDE.MarkTag, thing, box, eyes.at)
	elseif kind == "Switches" and doing == "Throw" and shown ~= "" then
		return toBox("switch.set", GUIDE.SwitchSet, inked(shown), GUIDE.MarkSwitchHere, box)
	elseif kind == "Panel" then
		local board = (BOARDS :: any)[wordsOf(model, TA.PuzzleBoard)]
		if board then
			local words: any = GUIDE
			return toBox(board.id, words[board.say], words[board.sub], words[board.mark], box)
		end
		return toBox("panel.fix", GUIDE.PanelFix, GUIDE.BoxPanel, GUIDE.MarkFixHere, box)
	end
	return toBox("tower.fix", string.format(GUIDE.TowerFix, index), GUIDE.BoxAny, GUIDE.MarkFixHere, box)
end

--[[ A light tower whose circle takes people: the target once its puzzle is done, or one that
     went out (`again`) while they stand in it. Too many of the horde in it stops the light
     for everybody, so that is said wherever they are; on a ring nobody has begun it is said
     only to whoever is standing in it. ]]
local function ring(model: Model, index: number, eyes: Eyes, again: boolean): Step
	local filling = wordsOf(model, TA.State) == "Kindling"
	local here = inside(model, eyes.body)
	local workers =
		math.clamp(math.floor(tonumber(model:GetAttribute(TA.Workers)) or 0), 0, TOWERS.MaxWorkers)
	local crew = math.max(math.min(roster(), TOWERS.MaxWorkers), workers)
	local progress = math.clamp(tonumber(model:GetAttribute(TA.Progress)) or 0, 0, 1)
	-- What helps from in there: more of them, or, with everybody in it, staying.
	local help = if crew > math.max(workers, 1) then GUIDE.RingFaster else GUIDE.RingAlone
	local step: Step
	if model:GetAttribute(TA.Contested) == true and (filling or here) then
		step = make("ring.clear", GUIDE.RingClear, GUIDE.RingClearSub)
		step.tone, step.warn = COLOR.Danger, true
	elseif again then
		step = make("ring.again", GUIDE.RingStay, string.format(GUIDE.RingAgain, index))
	elseif not filling then
		step = make("ring.stand", GUIDE.RingStand, help)
	elseif here then
		step = make("ring.stay", GUIDE.RingStay, help)
	elseif workers > 0 then
		local mate = mateIn(model, eyes.who)
		local sub = if mate then string.format(GUIDE.RingMate, rich(mate)) else GUIDE.RingFaster
		step = make("ring.help", GUIDE.RingHelp, sub)
	else
		-- Left half lit: it keeps what it has.
		local kept = string.format(GUIDE.RingKept, math.floor(progress * 100 + 0.5))
		step = make("ring.back", GUIDE.RingBack, kept)
	end
	if filling then
		step.progress, step.workers = progress, workers
	end
	step.crew, step.inRing = crew, here
	return toTower(step, model, index)
end

-- The target, from the moment it is next until it is lit. Its model may not have arrived yet.
local function tower(model: Model?, index: number, first: boolean, eyes: Eyes): Step
	local towerState = if model then wordsOf(model, TA.State) else ""
	if model and towerState == "Sealed" then
		return sealed(model, index, eyes)
	elseif model and (towerState == "Dark" or towerState == "Kindling") then
		return ring(model, index, eyes, false)
	elseif model and inside(model, eyes.body) then
		local soon = string.format(if first then GUIDE.TowerFirst else GUIDE.TowerSoon, index)
		local step = toTower(make("tower.wait", GUIDE.TowerWait, soon), model, index)
		step.inRing = true
		return step
	end
	local step = make("tower.go", string.format(GUIDE.TowerGo, index), GUIDE.TowerLook)
	return toTower(step, model or arrowAt({ [string.format(COPY.ArrowTower, index)] = true }), index)
end

--[[ The Backrooms' exit door stands open: get to it, and then the one thing that is left, which
     is the others. `switch` is the box beside it, for the moment before its light has arrived. ]]
local function door(switch: Vector3, eyes: Eyes): Step
	local world = Workspace:FindFirstChild(MODELS.WorldFolder)
	local place = placeOf(world and world:FindFirstChild(DOOR_LIGHT, true)) or switch
	local reach = CampaignConfig.Door.Reach
	local offset = if eyes.at then eyes.at - place else nil
	if offset and Vector2.new(offset.X, offset.Z).Magnitude <= reach then
		return make("door.wait", GUIDE.DoorWait, GUIDE.DoorWaitSub)
	end
	local step = make("door.go", GUIDE.DoorGo, GUIDE.DoorGoSub)
	step.goal, step.mark, step.reach = place, GUIDE.MarkMast, reach
	return step
end

--[[ Every light tower is lit: the radio mast's switch, and then the finale round it. A map
     without a mast sends a signal instead, from its last light tower, or from a switch at the
     start where there was no room for a tower either (Campaign/Finale). ]]
local function mast(finale: boolean, total: number, eyes: Eyes): Step
	local signal = wordsOf(Workspace, GA.CampaignMastLabel) == COPY.PromptSignal
	local switch = CollectionService:GetTagged(Attributes.CampaignPowerTag)[1]
	local place = placeOf(switch) or placeOf(Workspace:GetAttribute(GA.CampaignMast))
	local away = if place and eyes.at then (eyes.at - place).Magnitude else math.huge
	local mark = GUIDE.MarkMast
	if signal then
		mark = if total > 0 then string.format(GUIDE.MarkTower, total) else GUIDE.MarkSwitch
	end
	local step: Step
	if finale and Workspace:GetAttribute(GA.CampaignDoorOpen) == true and place then
		return door(place, eyes)
	elseif finale then
		local say = GUIDE.FinaleMast
		if signal then
			say = if total > 0 then string.format(GUIDE.FinaleTower, total) else GUIDE.FinaleHold
		end
		step = make("finale.hold", say, GUIDE.FinaleSub)
		-- A switch at the start is nowhere to hold: with neither mast nor tower, anywhere will do.
		if place and away > GUIDE.HoldAt and (total > 0 or not signal) then
			step.goal, step.mark = place, mark
		end
		return step
	elseif away <= GUIDE.SwitchAt then
		local sub = string.format(GUIDE.MastHoldSub, useKey())
		step = make("mast.hold", if signal then GUIDE.SignalHold else GUIDE.MastHold, sub)
		mark = GUIDE.MarkSwitch
	elseif signal then
		local say = if total > 0 then string.format(GUIDE.SignalGo, total) else GUIDE.StartGo
		step = make("mast.go", say, GUIDE.SignalGoSub)
	else
		step = make("mast.go", GUIDE.MastGo, GUIDE.MastGoSub)
	end
	step.goal, step.mark, step.reach = switch or place, mark, 3
	return step
end

-- No room for a light tower in the map: the finale comes on its own, and this says when.
local function waves(): Step
	local masted = #CollectionService:GetTagged(Attributes.CampaignBeaconTag) > 0
	return make(
		"waves.hold",
		string.format(GUIDE.WaveHold, CampaignConfig.Finale.UnlockFallbackStage),
		if masted then GUIDE.WaveMast else GUIDE.WaveSignal
	)
end

--[[ A lit tower being put out, and one that just went, under the next step and never in place
     of it: the team decides whether to turn back. Not over a warning that is there already,
     nor over the order of the switches, which is the answer they are setting. ]]
local function warnings(step: Step, towers: { [number]: Model }, total: number, standing: Model?)
	if step.warn or step.id == "switch.set" then
		return
	end
	local text = nil
	for order = 1, total do
		local model = towers[order]
		local towerState = if model then wordsOf(model, TA.State) else ""
		if towerState == "Lit" and (tonumber(model:GetAttribute(TA.Threat)) or 0) > 0 then
			text = string.format(GUIDE.UnderAttack, order)
			break
		elseif towerState == "Blown" and model ~= standing and not text then
			text = string.format(GUIDE.WentOut, order)
		end
	end
	if text then
		step.sub, step.warn = text, true
	end
end

local function work(): Step?
	if Workspace:GetAttribute(GA.Mode) ~= GameModeConfig.Modes.Campaign then
		return nil
	end
	local phase = wordsOf(Workspace, GA.CampaignState)
	local lighting = phase == "Prep" or phase == "Towers"
	if not lighting and phase ~= "Unlocked" and phase ~= "Finale" then
		return nil
	end
	local eyes = readEyes()
	local total = math.max(math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTowersTotal)) or 0), 0)
	if phase == "Finale" then
		return mast(true, total, eyes)
	elseif lighting and total <= 0 then
		return waves()
	end

	local towers = readTowers()
	-- One that went out, and they are standing in it: that is what they are doing.
	local standing: Model? = nil
	local step: Step? = nil
	-- The target, or, before wave 1 and in the breath between two towers, the one that is next.
	local index = math.floor(tonumber(Workspace:GetAttribute(GA.CampaignTarget)) or 0)
	for order = 1, total do
		local model = towers[order]
		local lit = model ~= nil and model:GetAttribute(TA.EverLit) == true
		if not lit and index <= 0 then
			index = order
		elseif model and lit and wordsOf(model, TA.State) ~= "Lit" and inside(model, eyes.body) then
			standing = model
			step = ring(model, order, eyes, true)
		end
	end
	if not step then
		step = if lighting and index > 0
			then tower(towers[index], index, phase == "Prep", eyes)
			else mast(false, total, eyes)
	end
	warnings(step :: Step, towers, total, standing)
	return step
end

-- ── public ──────────────────────────────────────────────────────────────────

local kept: Step? = nil
local keptAt = -math.huge

--[[ What to do now, or nil outside a Campaign round and through its escape. The same table to
     everybody who asks within KEEP: read it, never write to it. ]]
function CampaignGuide.read(): Step?
	local now = os.clock()
	if now - keptAt >= KEEP or now < keptAt then
		kept, keptAt = work(), now
	end
	return kept
end

--[[ Whether the team arrow, saying `label`, is about the Campaign's own next thing, which has a
     sign over it. A side puzzle's loot room is not. ]]
function CampaignGuide.owns(label: string): boolean
	return ownArrows()[label] == true
end

--[[ Which way to a step's goal and how far, as the card and the sign both say it: the turn in
     degrees clockwise from straight ahead, the studs across the ground, and the words for it:
     68m, or ABOVE or BELOW once they are at it and it is still a floor away. No words, and
     they are there, or there is nowhere to go. ]]
function CampaignGuide.wayTo(step: Step): (number, number, string)
	local goal = placeOf(step.goal)
	local camera = Workspace.CurrentCamera
	if not goal or not camera or step.inRing then
		return 0, 0, ""
	end
	local frame = camera.CFrame
	local look = frame.LookVector
	if math.abs(look.Y) > 0.99 then
		-- Looking straight up or down, what is ahead is at the top of the screen.
		look = frame.UpVector * (if look.Y < 0 then 1 else -1)
	end
	local offset = goal - frame.Position
	local away = Vector2.new(offset.X, offset.Z).Magnitude
	local turn = math.deg(math.atan2(offset.X, -offset.Z) - math.atan2(look.X, -look.Z))
	if away > step.reach then
		return turn, away, string.format("%dm", math.floor(away))
	end
	local over = offset.Y + EYE_HEIGHT
	return turn, away, if over > FLOOR then "ABOVE" elseif over < -FLOOR then "BELOW" else ""
end

--[[ What stands on light tower `index`'s keypad and switches, and in small under the prompt at
     its box: the answer once anybody has read it, and until then where it is. Plain text. ]]
function CampaignGuide.atBox(kind: string, index: number): string
	local model = readTowers()[index]
	local shown = if model then wordsOf(model, TA.PuzzleShown) else ""
	if kind == "Fuse" or kind == "Fuel" or kind == "Key" then
		local holder = handOn(CARRYING, index)
		local held = if kind == "Fuel"
			then GUIDE.FuelHeld
			elseif kind == "Key" then GUIDE.KeyHeld
			else GUIDE.FuseHeld
		if kind == "Key" and model and wordsOf(model, TA.PuzzleStep) == "Hunt" then
			return GUIDE.KeyOn
		elseif holder and not (kind == "Fuel" and propOf(Attributes.TowerFuseTag, index)) then
			return string.format(held, nameOf(holder))
		end
		return if circle() then GUIDE.InCircle else GUIDE.ByTower
	elseif kind == "Code" then
		return if shown ~= "" then string.format(GUIDE.PadKnown, apart(shown)) else GUIDE.PadUnknown
	elseif kind == "Switches" then
		return if shown ~= "" then string.format(GUIDE.SwitchKnown, shown) else GUIDE.SwitchUnknown
	end
	return ""
end

return CampaignGuide
