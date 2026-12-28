--!strict
--[[
	BoardsController — the boards on this screen (Classic: Config/ClassicConfig.Boards, Level/BoardService).

	Four things, all of them only to look at. The holding is the prompt's (UI/PromptController), and what comes of it
	is the server's.

	── THE OFFER ───────────────────────────────────────────────────────────────
	`offer(root)`: NAIL BOARDS UP at the opening this player stands before, asked by the prompt when there is nothing
	else to do. It comes out of Shared/Util/Openings, from the player's own body, which is what the server will ask
	from as well. Where there is an opening and there may be no boards, it says so in words with nothing to press.

	── THE WORDS ON A SET AND ON THE STACK ─────────────────────────────────────
	What USE does at boards that are up depends on who asks: with a set on one's back a broken one is mended, without
	it is taken down. So the server leaves the words off (Attributes.Work) and every screen writes its own, on its own
	copy, a few times a second. The stack at the workbench has none in a wave or for somebody whose back is full, and
	the prompt is the workbench's then.

	── A KEY THAT IS STILL DOWN ────────────────────────────────────────────────
	The prompt starts a hold again by itself for as long as the key is down, which is right for a revive. Here it would
	nail a set up, take it down and nail it up again. So while USE is down nothing is offered but more of what it was
	pressed for.

	── AND TO SEE ──────────────────────────────────────────────────────────────
	Pale planks where they would go, and beside the slots a small count of what is carried.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BenchRoom = require(Shared.Util.BenchRoom)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Enums = require(Shared.Enums)
local Openings = require(Shared.Util.Openings)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local PA = Attributes.Player
local STATE = Enums.SurvivorState
local WHY = Openings.Why
local WORK = Attributes.Work

local player = Players.LocalPlayer

type Offer = { verb: string, subject: string, note: string? }

-- The server's words for the same (Level/BoardService).
local NAIL, MEND, DOWN, TAKE = "NAIL", "MEND", "TAKE DOWN", "TAKE"
local OURS: { [string]: boolean } = { [NAIL] = true, [MEND] = true, [DOWN] = true, [TAKE] = true }

local COPY = table.freeze({
	Nail = "BOARDS UP",
	Set = "THE BOARDS",
	Take = "BOARDS",
	Left = "%d LEFT",
	Takes = "%d SETS",
	Wait = "WAIT FOR",
	Body = "A CLEAR WAY",
	No = "NO BOARDS",
})
local SAYS: { [string]: string } = table.freeze({
	[WHY.Start] = "THIS NEAR THE START",
	[WHY.Goal] = "NEAR AN OBJECTIVE",
	[WHY.Bench] = "NEAR THE WORKBENCH",
	[WHY.OnlyWay] = "ON THE ONLY WAY",
	[WHY.Breaks] = "ON WALLS THAT BREAK",
	[WHY.Most] = "WHILE %d ARE UP",
})

-- Seconds between two looks at the sets and the stack, and how long an offer is good for the ghost.
local WORDS_EVERY = 0.2
local OFFER_LASTS = 0.25
-- Further off than this nobody asks what a set would say.
local NEAR = 16

local BoardsController = {}
local trove = Trove.new()

local input: any = nil
local gui: ScreenGui
local chip: Frame
local count: TextLabel

local state = {
	-- What USE went down for, until it is let go of; and what the server is running for us.
	began = nil :: string?,
	holding = false,
	offer = nil :: Offer?,
	opening = nil :: Openings.Opening?,
	offeredAt = -math.huge,
	wordsIn = 0,
	shown = -1,
	left = -1,
}

-- The sets and stacks that have words of ours on them.
local worded: { [Instance]: boolean } = {}

-- ── what there is ───────────────────────────────────────────────────────────

local function carried(): number
	return if ClassicConfig.isOn("Boards") then tonumber(player:GetAttribute(PA.Boards)) or 0 else 0
end

local function isUsing(): boolean
	return input ~= nil and input:isDown(input.Action.Interact) == true
end

-- Whether that may be offered while USE is down: only what it was pressed for.
local function goesOn(verb: string): boolean
	if not isUsing() then
		state.began = nil
		return true
	end
	return state.began == nil or state.began == verb
end

local function rootOf(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- ── the offer ───────────────────────────────────────────────────────────────

local function refusal(why: string): Offer?
	if why == WHY.Body then
		return { verb = COPY.Wait, subject = COPY.Body, note = nil }
	end
	local says = SAYS[why]
	if not says then
		return nil
	end
	return {
		verb = COPY.No,
		subject = if why == WHY.Most then string.format(says, Openings.most()) else says,
		note = nil,
	}
end

--[[ What PromptController offers at the place one stands when there is nothing else to do there: { verb, subject, note },
     or nil. Asked ten times a second, and costs nothing for somebody without boards. ]]
function BoardsController:offer(root: BasePart): Offer?
	-- A hold that runs is the server's by now, and it does not look for the place again either.
	if state.holding and state.offer then
		state.offeredAt = os.clock()
		return state.offer
	end
	state.offer, state.opening = nil, nil
	local have = carried()
	if have <= 0 or not goesOn(NAIL) then
		return nil
	end
	local opening, why = Openings.at(root, player)
	if opening then
		state.offer = { verb = NAIL, subject = COPY.Nail, note = string.format(COPY.Left, have) }
		state.opening = opening
		state.offeredAt = os.clock()
		return state.offer
	end
	return if why then refusal(why) else nil
end

-- ── words ───────────────────────────────────────────────────────────────────

local function write(thing: Instance, verb: string?, subject: string?, note: string?)
	if thing:GetAttribute(WORK.Verb) ~= verb then
		thing:SetAttribute(WORK.Verb, verb)
	end
	if thing:GetAttribute(WORK.Subject) ~= subject then
		thing:SetAttribute(WORK.Subject, subject)
	end
	if thing:GetAttribute(WORK.Note) ~= note then
		thing:SetAttribute(WORK.Note, note)
	end
	worded[thing] = if verb then true else nil
end

local VERB: { [string]: string } = { Nail = NAIL, Mend = MEND, Down = DOWN }

local function wordSet(set: Model, from: Vector3?, have: number)
	if not from or (set:GetPivot().Position - from).Magnitude > NEAR then
		write(set, nil, nil, nil)
		return
	end
	local task = Openings.task(set, have)
	local verb = VERB[task]
	if not goesOn(verb) or not Openings.reaches(set, from, task) then
		write(set, nil, nil, nil)
	elseif task == "Nail" then
		write(set, verb, COPY.Nail, nil)
	else
		write(set, verb, COPY.Set, if task == "Mend" then string.format(COPY.Left, have) else nil)
	end
end

local function wordStack(stack: Model, from: Vector3?, have: number)
	local bench = stack.Parent
	local free = ClassicConfig.Boards.Most - have
	if
		from
		and bench
		and free > 0
		and bench:GetAttribute(Attributes.GunBench.Open) == true
		and (stack:GetPivot().Position - from).Magnitude <= NEAR
		and goesOn(TAKE)
		and BenchRoom.isOpenTo(bench, from)
	then
		local takes = math.min(ClassicConfig.Boards.Take, free)
		write(stack, TAKE, COPY.Take, if takes > 1 then string.format(COPY.Takes, takes) else nil)
	else
		write(stack, nil, nil, nil)
	end
end

local function word()
	local root = if ClassicConfig.isOn("Boards") then rootOf() else nil
	local from = root and root.Position
	local have = carried()
	for _, set in CollectionService:GetTagged(Attributes.BoardsTag) do
		if set:IsA("Model") and set:IsDescendantOf(Workspace) then
			wordSet(set, from, have)
		end
	end
	for _, stack in CollectionService:GetTagged(Attributes.BoardStackTag) do
		if stack:IsA("Model") and stack:IsDescendantOf(Workspace) then
			wordStack(stack, from, have)
		end
	end
	for thing in worded do
		if not thing:IsDescendantOf(Workspace) then
			worded[thing] = nil
		elseif
			not CollectionService:HasTag(thing, Attributes.BoardsTag)
			and not CollectionService:HasTag(thing, Attributes.BoardStackTag)
		then
			-- One that has come down keeps its place for a moment, and has nothing more to say.
			write(thing, nil, nil, nil)
		end
	end
end

-- ── where they would go ─────────────────────────────────────────────────────

local GHOST = Color3.fromRGB(236, 198, 138)
local GHOST_CLEAR = 0.72

local ghost: { model: Folder, planks: { Part } }? = nil

local function buildGhost()
	local model = Instance.new("Folder")
	model.Name = "FL_BoardsGhost"
	local planks: { Part } = {}
	for _ = 1, ClassicConfig.Boards.Planks do
		local plank = Instance.new("Part")
		plank.Name = "Ghost"
		plank.Anchored = true
		plank.CanCollide = false
		plank.CanQuery = false
		plank.CanTouch = false
		plank.CastShadow = false
		plank.Color = GHOST
		plank.Material = Enum.Material.SmoothPlastic
		plank.Transparency = GHOST_CLEAR
		local line = Instance.new("SelectionBox")
		line.Adornee = plank
		line.Color3 = GHOST
		line.LineThickness = 0.02
		line.Transparency = 0.25
		line.Parent = plank
		plank.Parent = model
		table.insert(planks, plank)
	end
	return { model = model, planks = planks }
end

local function showGhost()
	local opening = state.opening
	local up = opening ~= nil and not state.holding and os.clock() - state.offeredAt < OFFER_LASTS
	if not up then
		if ghost and ghost.model.Parent then
			ghost.model.Parent = nil
		end
		return
	end
	local made = ghost
	if not made then
		made = buildGhost()
		ghost = made
	end
	-- The same seed always: it does not fidget while one looks at it. The real ones each have their own.
	for index, piece in Openings.planks(opening :: Openings.Opening, 7) do
		local plank = (made :: any).planks[index]
		plank.Size = piece.size
		plank.CFrame = piece.frame
	end
	if (made :: any).model.Parent ~= Workspace then
		(made :: any).model.Parent = Workspace
	end
end

-- ── how many ────────────────────────────────────────────────────────────────

local CHIP_WIDTH, CHIP_HEIGHT = 62, 30
local LB_HEIGHT = 26
-- The papers a team has read are a tile at the slots' left end, or on that end where there is no room beside it.
local TILE = 62
-- Whether a paper's name stands beside that tile at the moment, on the line the count has there.
local function paperNamed(): boolean
	local papers = (player:FindFirstChild("PlayerGui") :: any):FindFirstChild("FL_Notes")
	local name = if papers and papers.Enabled then papers:FindFirstChild("Say", true) else nil
	return name ~= nil and name.TextTransparency < 1
end

local WOOD, WOOD_DARK = Color3.fromRGB(176, 132, 84), Color3.fromRGB(134, 98, 60)

local function buildChip()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_BoardsHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	local layer = ScaleLayer.new(gui, "Scaled")

	chip = Widgets.frame(layer, "Boards", COLOR.Panel, 0.35)
	chip.AnchorPoint = Vector2.new(0, 1)
	chip.Size = UDim2.fromOffset(CHIP_WIDTH, CHIP_HEIGHT)
	Widgets.edge(chip, SHAPE.Tile, COLOR.BorderBright)
	for index, turn in { 24, -24 } do
		local plank = Widgets.frame(chip, "Plank", if index == 1 then WOOD_DARK else WOOD, 0)
		plank.AnchorPoint = Vector2.new(0.5, 0.5)
		plank.Position = UDim2.new(0, 19, 0.5, 0)
		plank.Size = UDim2.fromOffset(25, 6)
		plank.Rotation = turn
		Widgets.round(plank, 1)
	end
	count = Widgets.label(chip, "Count", FONT.Numeric, TEXT.Body, COLOR.TextPrimary)
	count.AnchorPoint = Vector2.new(1, 0.5)
	count.Position = UDim2.new(1, -9, 0.5, 0)
	count.Size = UDim2.new(0, 24, 1, 0)
	count.TextXAlignment = Enum.TextXAlignment.Right
end

local function showChip()
	local hud = Registry.find("HudController")
	local survivor = Attributes.get(player, PA.State, "")
	local have = if hud
			and hud:isVisible()
			and survivor ~= STATE.Dead
			and survivor ~= STATE.Spectating
		then carried()
		else 0
	if have ~= state.shown then
		state.shown = have
		gui.Enabled = have > 0
		count.Text = "x" .. tostring(have)
	end
	if have <= 0 then
		return
	end
	local left = hud:getHotbarLeft()
	--[[ Beside the slots, on their line. Over them, where it was, is the line of the captions on a phone and a
	     tablet, and the radio talks in just the break in which boards are carried. ]]
	local papers = Registry.find("NotesController")
	local out = left + LAYOUT.ItemSlotGap + 6
	if papers and papers:count() > 0 then
		out += TILE + LAYOUT.ItemSlotGap + 6
	end
	-- Where there is no room it does stand over the first slot. A controller has LB there, and the count goes over that.
	local over = if input and input:getScheme() == "Gamepad" then LB_HEIGHT else 0
	local screen = TouchLayout.now()
	if
		screen.width - out - CHIP_WIDTH
		>= math.max(screen.stickRight, LAYOUT.ScreenMargin) + LAYOUT.ElementGap
	then
		state.left = -1
		chip.Visible = not paperNamed()
		chip.Position = UDim2.new(1, -out - CHIP_WIDTH, 1, -LAYOUT.ScreenMargin)
	elseif left + over ~= state.left then
		state.left = left + over
		chip.Visible = true
		local beside = screen.width - left - LAYOUT.ItemSlotGap - 6 - TILE >= LAYOUT.ScreenMargin
		chip.Position = UDim2.new(
			1,
			-left + (if beside then 0 else TILE + LAYOUT.ElementGap),
			1,
			-(LAYOUT.ScreenMargin + LAYOUT.HotbarSlotHeight + LAYOUT.ElementGap + over)
		)
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function update(dt: number)
	state.wordsIn -= dt
	if state.wordsIn <= 0 then
		state.wordsIn = WORDS_EVERY
		word()
		showChip()
	end
	showGhost()
end

function BoardsController:init()
	buildChip()
end

function BoardsController:start()
	input = Registry.find("InputController")
	trove:connect(Remotes.Event.InteractPromptChanged.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local verb = string.upper(tostring(payload.verb or ""))
		if payload.visible then
			state.holding = OURS[verb] == true
			state.began = verb
		else
			state.holding = false
			-- At once, and not at the next look: the key may still be down.
			state.wordsIn = 0
		end
	end)
	trove:connect(RunService.RenderStepped, update)
end

function BoardsController:destroy()
	trove:destroy()
	if ghost then
		ghost.model:Destroy()
		ghost = nil
	end
end

Registry.register("BoardsController", BoardsController)

return BoardsController
