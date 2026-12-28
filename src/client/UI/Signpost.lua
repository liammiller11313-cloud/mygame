--!nonstrict
--[[
	Signpost — the sign over the next thing to do in a Campaign round, and over the next clue
	to the loot room in a Classic one, or over what the radio asks for there (UI/JobGuide).

	The card at the top of the screen says FIND THE FUSE (UI/CampaignController). This
	stands over the fuse and says FUSE  26m, through whatever is in between: a line of
	words says what to do, and only a mark on the thing itself says where to somebody who
	has never been there. Both draw UI/CampaignGuide's one answer. In Classic the answer is
	UI/ClueGuide's and the words are on the card at the left: FIND CLUE 2, and over the
	thing CLUE 2  26m.

	── ON THE SCREEN ───────────────────────────────────────────────────────────
	Over the thing, clear of its top, with its point on it. It never goes out for being
	looked at. In the way of the strip at the top, the big seconds or a wave's card it
	comes down to just under them, and beside a column of the HUD it stands beside the
	column with its point still over the thing. From a few steps away it is only the
	mark, a soft diamond, and once the prompt is about the thing it is nothing: the
	prompt says the rest.

	── OFF THE SCREEN ──────────────────────────────────────────────────────────
	Behind the player, or behind a column, the same sign stands beside the crosshair, on
	the side of the shorter turn, and an arrow between the two turns to the thing. Always
	at one height, over the pad's buttons and under the strip, so it is found without
	looking for it. A phone too small to have a place there, or one with a wave's card
	across it, has the two in the middle, right under whatever hangs there.

	── WHEN THERE IS NONE ──────────────────────────────────────────────────────
	In the light tower's circle, where they are to stay; with nowhere to go; under a page,
	a menu or a cinematic; and for somebody on the floor, who is going nowhere.

	WaypointController builds it, steps it and answers for where it is.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local Arrow = require(script.Parent.Arrow)
local CampaignGuide = require(script.Parent.CampaignGuide)
local ClueGuide = require(script.Parent.ClueGuide)
local Covering = require(script.Parent.Covering)
local JobGuide = require(script.Parent.JobGuide)
local KillTally = require(script.Parent.KillTally)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local SHAPE = UITheme.Shape
local STATE = Enums.SurvivorState

local player = Players.LocalPlayer

local SIGN = table.freeze({
	Height = 26,
	Text = 16,
	Pad = 9,
	Gap = 9, -- between what it is and how far
	Point = 9, -- the little point under the plate, before its quarter turn
	Diamond = 18, -- the mark on a thing a few steps away, before its quarter turn
	Arrow = 30,
	Clear = 8, -- from the strip, the big seconds, a wave's card and the HUD's columns
	Near = 8, -- this many studs past "there", the plate has nothing left to say
	Lift = 2.4, -- studs over the middle of a thing
	Tower = 13, -- how tall a light tower is taken to be while its model cannot say
	TowerLift = 3.5, -- and over its top
	ClueLift = 1.4, -- over the top of a clue, or of a machine, which may be taller than a player
	ClueMost = 8,
	Over = 34, -- px over a thing within a few steps: a height in studs there is off the screen
	-- Off the screen: how far beside the crosshair the arrow is, and how far over it.
	Aside = 104,
	Rise = 92,
	Turn = 2, -- nearer a thing than this many studs there is no way to turn
	Crosshair = 36, -- the sign stands clear of this much round the crosshair, which is being aimed through
	Settle = 24, -- px further in than out, so it does not flicker between the two places
	Every = 0.1, -- seconds between two looks at whether a page is open
	Swell = 1.08, -- RADIO's reminder, as on the card
	SwellTime = 0.45,
	Swells = 2,
})

-- Pages that stand over a round and are not among Covering's.
local PAGES = table.freeze({
	{ "LoadoutController", "isPickerOpen" },
	{ "BriefController", "isOpen" },
})

-- On the floor or held: whoever is, is going nowhere.
local HELPLESS: { [string]: boolean } = {
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Pinned] = true,
}

local Signpost = {}

local ui: any = nil
local swell: UiMotion.Punch

local state = {
	covered = false, -- a page, a menu or a cinematic is up, as last asked
	askAt = 0,
	clock = 0,
	swells = 0,
	onScreen = false, -- over the thing, and not beside the crosshair
	goal = nil :: any, -- what the lift was worked out for
	lift = SIGN.Lift,
	-- What the plate says, and half its width for it.
	label = "",
	far = "",
	half = 40,
	-- Where the plate or the mark, and the arrow, were last put, from the screen's top left; no width, not drawn.
	x = 0,
	y = 0,
	wide = 0,
	tall = 0,
	arrowX = 0,
	arrowY = 0,
	arrow = false,
}

-- ── drawing ─────────────────────────────────────────────────────────────────

function Signpost.build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_Signpost"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	-- The team arrow's layer, whose place it takes: over the HUD, under the prompt and the subtitles.
	gui.DisplayOrder = UITheme.DisplayOrder.Crosshair
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Everything is placed from the middle of this, which has no size of its own and swells about it.
	local holder = Widgets.frame(ScaleLayer.new(gui, "Scaled"), "Sign", COLOR.Panel, 1)
	holder.Size = UDim2.fromOffset(0, 0)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	swell = UiMotion.Punch.new(scale)

	-- The point first, so the plate stands on the upper half of it.
	local point = Widgets.frame(holder, "Point", COLOR.AccentBright, 0)
	point.AnchorPoint = Vector2.new(0.5, 0.5)
	point.Size = UDim2.fromOffset(SIGN.Point, SIGN.Point)
	point.Rotation = 45
	Widgets.round(point, SIGN.Point / 4)

	local plate = Widgets.frame(holder, "Plate", COLOR.Background, 0.12)
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	Widgets.edge(plate, SHAPE.Piece, COLOR.AccentBright)
	local words = Widgets.label(plate, "What", FONT.Heading, SIGN.Text, COLOR.TextPrimary)
	words.Position = UDim2.fromOffset(SIGN.Pad, 0)
	words.Size = UDim2.new(1, -SIGN.Pad * 2, 1, 0)
	local far = Widgets.label(plate, "Far", FONT.Numeric, SIGN.Text, COLOR.AccentBright)
	far.Position = UDim2.fromOffset(SIGN.Pad, 0)
	far.Size = UDim2.new(1, -SIGN.Pad * 2, 1, 0)
	far.TextXAlignment = Enum.TextXAlignment.Right

	local diamond = Widgets.frame(holder, "Diamond", COLOR.AccentBright, 0)
	diamond.AnchorPoint = Vector2.new(0.5, 0.5)
	diamond.Size = UDim2.fromOffset(SIGN.Diamond, SIGN.Diamond)
	diamond.Rotation = 45
	Widgets.edge(diamond, SIGN.Diamond / 4, COLOR.Background)

	local arrow = Arrow.new(holder, "Arrow", SIGN.Arrow, COLOR.AccentBright, true)

	ui = {
		gui = gui,
		holder = holder,
		point = point,
		plate = plate,
		words = words,
		far = far,
		diamond = diamond,
		arrow = arrow,
	}
	return gui
end

-- What the plate says, and how wide that makes it. A distance has room for three figures whatever it is.
local function write(label: string, far: string)
	if label == state.label and far == state.far then
		return
	end
	local widest = if string.find(far, "^%d") then "888m" else far
	if label ~= state.label or widest ~= state.far then
		local wide = TouchLayout.textWidth(label, SIGN.Text, FONT.Heading)
		if far ~= "" then
			wide += SIGN.Gap + TouchLayout.textWidth(widest, SIGN.Text, FONT.Numeric)
		end
		state.half = math.ceil(wide / 2) + SIGN.Pad
		ui.plate.Size = UDim2.fromOffset(state.half * 2, SIGN.Height)
	end
	state.label, state.far = label, far
	ui.words.Text, ui.far.Text = label, far
end

local function show(plated: boolean, pointed: boolean, marked: boolean, arrowed: boolean)
	ui.plate.Visible = plated
	ui.point.Visible = pointed
	ui.diamond.Visible = marked
	ui.arrow.Visible = arrowed
	ui.gui.Enabled = plated or marked or arrowed
	state.arrow = arrowed
	state.wide = if plated then state.half elseif marked then SIGN.Diamond else 0
	state.tall = if plated then SIGN.Height / 2 else SIGN.Diamond
end

local function hide()
	if ui.gui.Enabled then
		show(false, false, false, false)
	end
	state.onScreen = false
end

-- ── where ───────────────────────────────────────────────────────────────────

-- One of the things on the way to a loot room. The room itself is not: its sign is at its door.
local CLUES = table.freeze({
	PuzzleConfig.ClueTag,
	PuzzleConfig.KeypadTag,
	PuzzleConfig.GeneratorTag,
	PuzzleConfig.FuseTag,
	PuzzleConfig.BeaconTag,
})
local function isClue(thing: Instance): boolean
	for _, tag in CLUES do
		if CollectionService:HasTag(thing, tag) then
			return true
		end
	end
	return false
end

--[[ How far over its own middle a thing's sign stands. A light tower's middle is the floor
     of its circle, and the sign has to clear the lamps, however tall a model the map's
     author gave it. ]]
local function liftOf(goal: any): number
	if goal == state.goal then
		return state.lift
	end
	state.goal, state.lift = goal, SIGN.Lift
	if
		typeof(goal) == "Instance"
		and goal:IsA("Model")
		and goal:GetAttribute(Attributes.LightTower.State) ~= nil
	then
		local ok, frame, size = pcall(goal.GetBoundingBox, goal)
		local tall = if ok then frame.Position.Y + size.Y / 2 - goal:GetPivot().Position.Y else 0
		state.lift = (if tall > 1 then tall else SIGN.Tower) + SIGN.TowerLift
	elseif typeof(goal) == "Instance" and goal:IsA("Model") and isClue(goal) then
		local ok, frame, size = pcall(goal.GetBoundingBox, goal)
		local tall = if ok then frame.Position.Y + size.Y / 2 - goal:GetPivot().Position.Y else 0
		state.lift = math.clamp(tall + SIGN.ClueLift, SIGN.Lift, SIGN.ClueMost)
	end
	return state.lift
end

--[[ Where the left column ends for the sign. On a phone the team's panels are at the height of
     the crosshair, and at their ends are the numbers of how many each has killed. ]]
local function column(screen: TouchLayout.Screen): number
	local left = TouchLayout.promptRoom(screen)
	local far = if screen.short then KillTally.reach() else 0
	if far > 0 then
		left = math.max(left, LAYOUT.ScreenMargin + LAYOUT.SurvivorPanelWidth + far + SIGN.Clear)
	end
	return left
end

--[[ What the sign may stand on, for a plate whose foot is at `foot`: between the left
     column and the right edge, or the pad once it is that low, or the ammo panel under
     that. A phone's tips have the left of the screen while one is up (LessonController). ]]
local function room(screen: TouchLayout.Screen, foot: number, tipped: boolean): (number, number)
	local left, inner = column(screen), select(2, TouchLayout.promptRoom(screen))
	if tipped then
		local tips = LAYOUT.ScreenMargin + TouchLayout.loadout(screen, 3, 0, screen.height).width
		left = math.max(left, tips + SIGN.Clear)
	end
	local right = screen.width - LAYOUT.ScreenMargin
	local _, shoulder = TouchLayout.stripFloor(screen)
	if screen.touch and foot > shoulder then
		right = inner
	elseif foot > screen.height - TouchLayout.padFoot(screen) then
		right -= LAYOUT.AmmoPanelWidth + SIGN.Clear
	end
	return left, right
end

--[[ What is in the way of a piece between `left` and `right`, as heights from the top of the
     screen: the strip, the big seconds, a wave's card, which is as wide as the screen, the
     line over the crosshair while there is one, the mark of a friend who needs help, and the
     crosshair for anything that is not to stand on it. Lists used over again, since this is
     asked every frame. ]]
local tops: { number } = {}
local foots: { number } = {}
local marks: { number } = {}
local ways = 0
local function block(top: number, foot: number)
	ways += 1
	tops[ways], foots[ways] = top, foot
end
local function survey(screen: TouchLayout.Screen, left: number, right: number, aim: boolean)
	ways = 0
	block(-math.huge, TopStack.bottom())
	local middle, centre = screen.height / 2, screen.width / 2
	local wave = Registry.find("WaveController")
	if wave and typeof(wave.getCountdownRect) == "function" then
		local from, top, to, foot = wave:getCountdownRect()
		if from and right > centre + from and left < centre + to then
			block(middle + top, middle + foot)
		end
	end
	if wave and typeof(wave.getCardBand) == "function" then
		local top, foot = wave:getCardBand()
		if top then
			block(middle + top, middle + foot)
		end
	end
	local hud = Registry.find("HudController")
	if hud and typeof(hud.getNoticeRect) == "function" then
		local half, top, foot = hud:getNoticeRect()
		if half and right > centre - half and left < centre + half then
			block(top, foot)
		end
	end
	local lifeline = Registry.find("LifelineController")
	if lifeline and typeof(lifeline.getBoxes) == "function" then
		for index = 0, lifeline:getBoxes(marks) - 1 do
			local base = index * 4
			if right > marks[base + 1] and left < marks[base + 3] then
				block(marks[base + 2], marks[base + 4])
			end
		end
	end
	if aim and right > centre - SIGN.Crosshair and left < centre + SIGN.Crosshair then
		block(middle - SIGN.Crosshair, middle + SIGN.Crosshair)
	end
end

local function clear(y: number, up: number, down: number): boolean
	for way = 1, ways do
		if y - up < foots[way] + SIGN.Clear and y + down > tops[way] - SIGN.Clear then
			return false
		end
	end
	return true
end

--[[ The heights nearest `wanted`, over it and under it, with nothing in the way of a piece that
     reaches `up` over its middle and `down` under it, no lower than `lowest`; nil for none. ]]
local function freeAt(wanted: number, up: number, down: number, lowest: number): (number?, number?)
	if wanted <= lowest and clear(wanted, up, down) then
		return wanted, wanted
	end
	local over, under = -math.huge, math.huge
	for way = 1, ways do
		-- Half a pixel off either edge, or the piece that just fits is taken to touch.
		local above = tops[way] - SIGN.Clear - down - 0.5
		local below = foots[way] + SIGN.Clear + up + 0.5
		if above <= wanted and above > over and above <= lowest and clear(above, up, down) then
			over = above
		end
		if below >= wanted and below < under and below <= lowest and clear(below, up, down) then
			under = below
		end
	end
	return if over > -math.huge then over else nil, if under < math.huge then under else nil
end

local function put(x: number, y: number)
	-- On whole pixels of the glass, or its words shimmer as it moves.
	local factor = ScaleLayer.getFactor()
	x, y = math.round(x * factor) / factor, math.round(y * factor) / factor
	state.x, state.y = x, y
	ui.holder.Position = UDim2.fromOffset(x, y)
end

--[[ Over the thing, or false when it is not in front of them or a column is in the way.
     `near` leaves the plate off. ]]
local function placeOver(
	screen: TouchLayout.Screen,
	camera: Camera,
	goal: Vector3,
	lift: number,
	near: boolean,
	tipped: boolean
): boolean
	local at = camera:WorldToViewportPoint(goal + Vector3.new(0, if near then 0 else lift, 0))
	if at.Z <= 0 then
		return false
	end
	local factor = ScaleLayer.getFactor()
	local x, y = at.X / factor, at.Y / factor
	local wide = if near then SIGN.Diamond else state.half
	local tall = if near then SIGN.Diamond else SIGN.Height / 2
	y -= if near then SIGN.Over else tall + SIGN.Point
	-- The subtitles' two lines, and the hotbar under them, are the foot of what is left.
	local foot = screen.height
		- LAYOUT.ScreenMargin
		- LAYOUT.HotbarSlotHeight
		- LAYOUT.ElementGap * 3
		- UITheme.TextSize.Body * 2
	y = math.min(y, foot - tall - SIGN.Point)

	local left, right = room(screen, y + tall, tipped)
	local across = math.clamp(x, left + wide, math.max(right - wide, left + wide))
	-- The plate may stand aside of the thing for as long as its point is still over it.
	local slack = if near then 0 else wide - SIGN.Point - SHAPE.Piece
	if math.abs(across - x) > slack - (if state.onScreen then 0 else math.min(SIGN.Settle, slack / 2)) then
		return false
	end
	--[[ Far off, a thing is on the horizon, and so is the crosshair: the sign goes up until
	     it is clear of it, and stays over the thing. Down it goes only from what hangs at the
	     top. No room for either, with a wave's card across the screen: beside it, then. ]]
	local down = if near then tall else tall + SIGN.Point
	survey(screen, across - wide, across + wide, not near)
	local over, under = freeAt(y, tall, down, foot)
	if not over and under and under < screen.height / 2 then
		over = under
	end
	-- What pushed it down may have pushed it in over the pad: beside the crosshair, then, too.
	if not over or across + wide > TouchLayout.padLeft(screen, over - tall, over + down) then
		return false
	end
	put(across, over)
	ui.plate.Position = UDim2.fromOffset(0, 0)
	ui.point.Position = UDim2.fromOffset(x - across, SIGN.Height / 2 + 1)
	ui.diamond.Position = UDim2.fromOffset(0, 0)
	show(not near, not near, near, false)
	return true
end

-- Whichever of two heights is nearer to `wanted`, or the one there is.
local function nearer(wanted: number, over: number?, under: number?): number?
	return if over and under and under - wanted < wanted - over then under else over or under
end

--[[ A place beside the crosshair, on the right of it (1) or the left (-1): the middle of the
     plate, the middle of the arrow, and the height of both. Nil where there is none. `tight`
     lets it stand on the numbers at the ends of the panels, for want of any other. ]]
local function placeAside(
	screen: TouchLayout.Screen,
	side: number,
	tight: boolean?
): (number?, number?, number?)
	local middle, reach = screen.width / 2, SIGN.Arrow / 2
	local arrowAt = middle + side * SIGN.Aside
	local x = arrowAt + side * (reach + SIGN.Clear + state.half)
	local wanted, lowest = screen.height / 2 - SIGN.Rise, screen.height / 2 + SIGN.Rise
	-- How far out the plate may be: short of the cards at the left, which say the same, ...
	local edge = if tight then (TouchLayout.promptRoom(screen)) else column(screen)
	local out = if side < 0 then edge + state.half else screen.width - state.half
	if screen.touch and side > 0 then
		-- ... over the rows of the pad that are always there, and short of the buttons over those.
		local _, shoulder = TouchLayout.stripFloor(screen)
		lowest = math.min(lowest, shoulder - reach)
		wanted = math.min(wanted, lowest)
		for _, name in { "Ability2", "Heal" } do
			local inset, _, size = TouchLayout.button(screen, name)
			out = math.min(out, screen.width - inset - size - SIGN.Clear - state.half)
		end
	end
	if side * (x - out) > 0 then
		-- Nearer the crosshair, then, with the arrow, which is never to stand on it.
		x = out
		arrowAt = x - side * (state.half + SIGN.Clear + reach)
		if side * (arrowAt - middle) - reach < SIGN.Crosshair then
			return nil, nil, nil
		end
	end
	survey(
		screen,
		math.min(arrowAt - reach, x - state.half),
		math.max(arrowAt + reach, x + state.half),
		false
	)
	return x, arrowAt, nearer(wanted, freeAt(wanted, reach, reach, lowest))
end

--[[ Beside the crosshair, with the arrow. `turn` is the guide's: degrees clockwise from
     straight ahead. It is on the side the turn is to, and with no room there on the other;
     while a phone's tip has the left it is on the right. The arrow says the way in any case. ]]
local function placeBeside(screen: TouchLayout.Screen, turn: number, turnable: boolean, tipped: boolean)
	local side = if not tipped and math.sin(math.rad(turn)) < 0 then -1 else 1
	local x, arrowAt, y = placeAside(screen, side)
	if not y and side < 0 then
		x, arrowAt, y = placeAside(screen, side, true)
	elseif not y and not tipped then
		x, arrowAt, y = placeAside(screen, -side)
		if not y then
			x, arrowAt, y = placeAside(screen, -side, true)
		end
	end
	if not y and side < 0 then
		x, arrowAt, y = placeAside(screen, -side)
	end
	if not y then
		-- No place there: the two of them in the middle, side by side, and clear of the crosshair.
		local middle, reach = screen.width / 2, SIGN.Arrow / 2
		local wide = reach + SIGN.Clear / 2 + state.half
		arrowAt, x = middle - wide + reach, middle + wide - state.half
		survey(screen, middle - wide, middle + wide, true)
		local wanted = screen.height / 2 - SIGN.Rise
		y = nearer(wanted, freeAt(wanted, reach, reach, screen.height / 2))
	end
	-- With no place at all the card alone says it for a moment.
	if not (x and arrowAt and y) then
		hide()
		return
	end
	put(x, y)
	ui.plate.Position = UDim2.fromOffset(0, 0)
	arrowAt -= x
	ui.arrow.Position = UDim2.fromOffset(arrowAt, 0)
	ui.arrow.Rotation = turn
	state.arrowX, state.arrowY = state.x + arrowAt, state.y
	show(true, false, false, turnable)
end

-- ── whether ─────────────────────────────────────────────────────────────────

local function call(name: string, method: string): any
	local other = Registry.find(name)
	if other and typeof(other[method]) == "function" then
		local ok, answer = pcall(other[method], other)
		return if ok then answer else nil
	end
	return nil
end

local function pageUp(): boolean
	if call("HudController", "isVisible") == false or Covering.anyOpen(true) then
		return true
	end
	for _, page in PAGES do
		if call(page[1], page[2]) == true then
			return true
		end
	end
	return false
end

-- Whether the prompt under the crosshair is about `goal`: then it says what this would.
local function prompted(goal: any): boolean
	if typeof(goal) ~= "Instance" then
		return false
	end
	local target = call("PromptController", "getTarget")
	return typeof(target) == "Instance"
		and (target == goal or target:IsDescendantOf(goal) or goal:IsDescendantOf(target))
end

-- ── public ──────────────────────────────────────────────────────────────────

-- RADIO has reminded the team: twice a little larger, as the card is.
function Signpost.swell()
	state.swells = SIGN.Swells
end

--[[ One frame of it. Returns whether there is something to do that it is about, drawn or not,
     which is what the team's own arrow stands down for. ]]
function Signpost.step(dt: number, cinematic: boolean): boolean
	local step = CampaignGuide.read() or JobGuide.read() or ClueGuide.read()
	if not step then
		hide()
		return false
	end
	state.clock += dt
	if state.clock >= state.askAt then
		state.askAt = state.clock + SIGN.Every
		state.covered = pageUp()
	end
	if state.swells > 0 and not swell.moving then
		state.swells -= 1
		swell:kick(SIGN.Swell, SIGN.SwellTime)
	end
	swell:step(dt)

	local goal = CampaignGuide.placeOf(step.goal)
	local camera = Workspace.CurrentCamera
	if
		not goal
		or not camera
		or cinematic
		or state.covered
		or step.inRing
		or HELPLESS[Attributes.get(player, Attributes.Player.State, "")]
		or prompted(step.goal)
	then
		hide()
		return true
	end

	local turn, away, far = CampaignGuide.wayTo(step)
	write(step.mark, far)
	local screen = TouchLayout.now()
	-- (A badge's card has the tips' place.)
	local tipped = screen.short
		and (call("LessonController", "isUp") == true or call("BadgeController", "isUp") == true)
	-- With a floor between them it is not a few steps away, however near it is across the ground.
	local level = far == "" or string.find(far, "^%d") ~= nil
	local near = level and away <= step.reach + SIGN.Near
	state.onScreen = placeOver(screen, camera, goal, liftOf(step.goal), near, tipped)
	if not state.onScreen then
		placeBeside(screen, turn, away > SIGN.Turn, tipped)
	end
	return true
end

--[[ Whether a box `wide` by `tall` either side of (x, y) crosses the sign or its arrow, from
     the middle of the screen, which is what the team's own arrow is placed from. ]]
function Signpost.meets(x: number, y: number, wide: number, tall: number): boolean
	if not ui.gui.Enabled then
		return false
	end
	local screen = TouchLayout.now()
	x += screen.width / 2
	y += screen.height / 2
	local function crosses(atX: number, atY: number, halfWide: number, halfTall: number): boolean
		return math.abs(x - atX) < wide + halfWide + SIGN.Clear
			and math.abs(y - atY) < tall + halfTall + SIGN.Clear
	end
	local reach = SIGN.Arrow / 2
	return (state.wide > 0 and crosses(state.x, state.y, state.wide, state.tall))
		or (state.arrow and crosses(state.arrowX, state.arrowY, reach, reach))
end

--[[ Where the sign and its arrow are, for whoever has to stay off them: boxes in reference
     px, as WaypointController's getBoxes gives them. ]]
function Signpost.getBoxes(into: { number }, count: number): number
	if not ui.gui.Enabled then
		return count
	end
	local function add(x: number, y: number, wide: number, tall: number)
		local base = count * 4
		into[base + 1], into[base + 2] = x - wide, y - tall
		into[base + 3], into[base + 4] = x + wide, y + tall
		count += 1
	end
	if state.wide > 0 then
		add(state.x, state.y, state.wide, state.tall)
	end
	if state.arrow then
		add(state.arrowX, state.arrowY, SIGN.Arrow / 2, SIGN.Arrow / 2)
	end
	return count
end

return Signpost
