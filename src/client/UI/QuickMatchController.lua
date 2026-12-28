--!nonstrict
--[[
	QuickMatchController — QUICK MATCH: the card that says what the search is doing.

		QuickMatchController:begin(only: string?)   -- look for others; nil is any mode
		QuickMatchController:cancel()
		QuickMatchController:toggle()               -- the menu's button: begin, or call it off
		QuickMatchController:isSearching(): boolean

	The search itself is the server's (MatchmakingService:startSearch). This sends the
	press and draws what comes back, so it cannot promise anything the server has not
	said. It is up from the press on, whether the press was QUICK MATCH or the card of
	EVERY MAN FOR THEMSELVES with nobody here to fight.

	One round card, one row: how long it has been, what is going on, and CANCEL. It hangs
	in the middle under the menu's top bar, in the only strip no menu page has anything
	in, and stays there over the shop and the loadout too: somebody who waits should be
	able to use the time. On a phone that strip is the top bar itself. The workbench has
	things of its own all along the top, and leaves only the clock's place free
	(UITheme.Gunsmith.ClockWide): there the card is as small as that, how long it has been
	over one word, and CANCEL.

	A press nobody answers says so after ANSWER_WITHIN and stops. Nobody is left looking
	at a clock that counts for nothing.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Covering)
local GamepadFocus = require(script.Parent.GamepadFocus)
local LobbyClock = require(script.Parent.LobbyClock)
local MENU = require(script.Parent.MainMenuLayout)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local WIDTH, HEIGHT = 380, 68
local TIME_WIDTH = 78
-- And over the workbench.
local SMALL_WIDTH, SMALL_HEIGHT = UITheme.Gunsmith.ClockWide, 54
local BUTTON_WIDTH = 88
-- How far it comes down from as it appears, and how long it takes.
local DROP, DROP_TIME = 14, 0.18
local ANSWER_WITHIN = 4
-- A move cannot be called back once Roblox has it, so its CANCEL waits this long.
local MOVE_HOLD = 5
-- How long the last word stands: FOUND, or why it cannot be done.
local LAST_WORD = 3.5

-- The states in which somebody is being looked for.
local LOOKING = table.freeze({ Looking = true, Alone = true, Moving = true })

local QuickMatchController = {}

local trove = Trove.new()
local gui: ScreenGui
local card: Frame
local edge: UIStroke
local clock: TextLabel
local title: TextLabel
local line: TextLabel
local cancel: TextButton

--[[ `kind` is the server's word for the state, or "Note" for a last line with no search
     behind it, or "Off". `heard` is whether the server has answered the press. ]]
local state = {
	kind = "Off",
	since = 0,
	changedAt = 0,
	heard = true,
	shown = -1,
	upAt = 0,
	top = -1,
	small = false,
	heading = "",
}

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function tellMenu()
	local menu = Registry.find("MainMenuController")
	if menu and typeof(menu.setSearching) == "function" then
		menu:setSearching(LOOKING[state.kind] == true)
	end
end

local function isUp(name: string): boolean
	local screen = Registry.find(name)
	return screen ~= nil and typeof(screen.isOpen) == "function" and screen:isOpen() == true
end

-- Over the workbench, and only for the searching itself: what ends it goes away again, and is read whole.
local function isSmall(): boolean
	return state.small and LOOKING[state.kind] == true and state.kind ~= "Moving"
end

-- The votes cover the menu, and the first opens as two have found each other.
local function voting(): boolean
	return Covering.voteUp()
end

--[[ Where it hangs, in reference px: under the menu's top bar, where the player's name and
     money are. On a phone, and with a panel over the menu, that row is free. Under the
     lobby's clock while that is up here too (somebody else has started another mode). ]]
local function place()
	local camera = Workspace.CurrentCamera
	local height = if camera then camera.ViewportSize.Y / ScaleLayer.getFactor() else 900
	local top = math.max(if state.small then 4 else 8, SafeArea.read().titleSafeY)
	-- On a phone the clock has the only place there is over the bench, and under it are tapes to press. It runs
	-- for less than half a minute, and says more: the search waits out of sight.
	card.Visible = not (isSmall() and height < MENU.COMPACT_HEIGHT and LobbyClock.isShown())
	if LobbyClock.isShown() then
		local chip = LobbyClock.getRect()
		top = chip.top + chip.height + 8
	elseif
		not state.small
		and height >= MENU.COMPACT_HEIGHT
		and not LobbyClock.isCovered()
		and not voting()
	then
		top = height * UITheme.Cinema.TopBarFrac - UITheme.Cinema.TopBarLess
	end
	local t = if UiMotion.isReduced() then 1 else UiMotion.alpha(os.clock() - state.upAt, DROP_TIME)
	top = math.floor(top - DROP * (1 - UiMotion.ease.outCubic(t)) + 0.5)
	if state.top ~= top then
		state.top = top
		card.Position = UDim2.new(0.5, 0, 0, top)
	end
end

-- What the card says, large, or as small as the workbench has room for (isSmall).
local function fit()
	local looking = LOOKING[state.kind] == true
	local small = isSmall()
	card.Size = if small then UDim2.fromOffset(SMALL_WIDTH, SMALL_HEIGHT) else UDim2.fromOffset(WIDTH, HEIGHT)
	line.Visible = not small
	local left = if clock.Visible then TIME_WIDTH else 20
	local right = if looking then BUTTON_WIDTH + 14 else 20
	if small then
		title.Text = if state.kind == "Alone" then "NOBODY YET" else "LOOKING"
		title.TextSize = 15
		title.TextXAlignment = Enum.TextXAlignment.Center
		title.Position = UDim2.fromOffset(4, 31)
		title.Size = UDim2.new(1, -right, 0, 18)
		clock.Size = UDim2.new(1, -right + 4, 0, 34)
	else
		title.Text = state.heading
		title.TextSize = 25
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Position = UDim2.fromOffset(left, 3)
		title.Size = UDim2.new(1, -left - right, 0, 28)
		clock.Size = UDim2.new(0, TIME_WIDTH, 1, 0)
	end
	line.Position = UDim2.fromOffset(left, 30)
	line.Size = UDim2.new(1, -left - right, 0, 36)
end

local function drawClock()
	local whole = math.max(math.floor(now() - state.since), 0)
	if state.shown ~= whole then
		state.shown = whole
		clock.Text = string.format("%d:%02d", whole // 60, whole % 60)
	end
end

local function show(kind: string, heading: string, text: string)
	if not gui.Enabled then
		state.upAt = os.clock()
		state.top = -1
	end
	local looking = LOOKING[kind] == true
	state.kind = kind
	state.changedAt = os.clock()
	state.heading = heading
	line.Text = text
	title.TextColor3 = if kind == "Found" then COLOR.AccentBright else COLOR.TextPrimary
	edge.Color = if looking or kind == "Found" then COLOR.Accent else COLOR.Border
	clock.Visible = kind == "Looking" or kind == "Alone"
	cancel.Visible = clock.Visible
	state.small = isUp("GunsmithController")
	fit()
	drawClock()
	place()
	gui.Enabled = true
	tellMenu()
end

local function hide()
	state.kind = "Off"
	state.heard = true
	gui.Enabled = false
	GamepadFocus.release(cancel)
	tellMenu()
end

local function counted(players: number): string
	return if players == 1 then "1 PLAYER" else string.format("%d PLAYERS", players)
end

local function onState(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	state.heard = true
	state.since = tonumber(payload.since) or now()
	local text = if typeof(payload.text) == "string" then payload.text else ""
	local players = math.max(math.floor(tonumber(payload.players) or 1), 1)
	if payload.state == "Looking" then
		show("Looking", "LOOKING FOR PLAYERS", text)
	elseif payload.state == "Alone" then
		show("Alone", "NOBODY IS AROUND", text)
	elseif payload.state == "Moving" then
		show(
			"Moving",
			"TAKING YOU TO THEM",
			string.format("%s on another server.", string.lower(counted(players)))
		)
	elseif payload.state == "Found" then
		show("Found", "FOUND " .. counted(players), if text ~= "" then text else "It starts in a moment.")
	elseif text ~= "" then
		show("Note", "QUICK MATCH", text)
	else
		hide()
	end
end

function QuickMatchController:isSearching(): boolean
	return LOOKING[state.kind] == true
end

function QuickMatchController:begin(only: string?)
	UiSound.play(AudioConfig.UI.MenuConfirm)
	state.heard = false
	state.since = now()
	show("Looking", "LOOKING FOR PLAYERS", "")
	Remotes.Event.QuickMatch:FireServer(true, only)
end

function QuickMatchController:cancel()
	if state.kind == "Off" then
		return
	end
	UiSound.play(AudioConfig.UI.MenuBack)
	if LOOKING[state.kind] then
		Remotes.Event.QuickMatch:FireServer(false)
	end
	hide()
end

function QuickMatchController:toggle()
	if self:isSearching() then
		self:cancel()
	else
		self:begin()
	end
end

local function update()
	if state.kind == "Off" then
		return
	end
	if state.small ~= isUp("GunsmithController") then
		state.small = not state.small
		fit()
	end
	place()
	local age = os.clock() - state.changedAt
	if not state.heard and age >= ANSWER_WITHIN then
		-- And the server is told that nobody is waiting here, in case only the answer was lost.
		state.heard = true
		Remotes.Event.QuickMatch:FireServer(false)
		show("Note", "NO ANSWER", "Try again.")
	elseif LOOKING[state.kind] then
		drawClock()
		if state.kind == "Moving" and age >= MOVE_HOLD then
			cancel.Visible = true
		end
	elseif age >= LAST_WORD then
		hide()
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_QuickMatch"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = UITheme.DisplayOrder.LobbyClock
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local root = ScaleLayer.new(gui, "Scale")

	card = Widgets.frame(root, "Card", COLOR.Panel, 0.06)
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	card.Active = true
	edge = Widgets.edge(card, SHAPE.Card, COLOR.Accent)

	clock = Widgets.label(card, "Time", FONT.Numeric, TEXT.Heading, COLOR.AccentBright)
	clock.Position = UDim2.fromOffset(0, 0)
	clock.Size = UDim2.new(0, TIME_WIDTH, 1, 0)
	clock.TextXAlignment = Enum.TextXAlignment.Center

	title = Widgets.label(card, "Title", FONT.Heading, 25, COLOR.TextPrimary)
	title.Position = UDim2.fromOffset(TIME_WIDTH, 3)
	title.Size = UDim2.new(1, -TIME_WIDTH, 0, 28)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	line = Widgets.label(card, "Line", FONT.Body, 16, COLOR.TextSecondary)
	line.Position = UDim2.fromOffset(TIME_WIDTH, 30)
	line.Size = UDim2.new(1, -TIME_WIDTH, 0, 36)
	line.TextWrapped = true
	line.TextYAlignment = Enum.TextYAlignment.Top

	--[[ Pressed over the whole end of the card, which is what a thumb needs; what is seen
	     is the plate in it. ]]
	cancel = Widgets.button(card, "Cancel")
	cancel.AnchorPoint = Vector2.new(1, 0.5)
	cancel.Position = UDim2.new(1, -8, 0.5, 0)
	cancel.Size = UDim2.new(0, BUTTON_WIDTH, 1, -6)
	local plate = Widgets.frame(cancel, "Plate", COLOR.PanelRaised, 0.1)
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Position = UDim2.fromScale(0.5, 0.5)
	plate.Size = UDim2.new(1, 0, 0, 40)
	local rim = Widgets.edge(plate, SHAPE.Row)
	local word = Widgets.label(cancel, "Label", FONT.Heading, 21, COLOR.TextPrimary)
	word.Size = UDim2.fromScale(1, 1)
	word.TextXAlignment = Enum.TextXAlignment.Center
	word.Text = "CANCEL"
	Widgets.outlineHover(trove, cancel, rim)
	GamepadFocus.style(cancel)
	trove:connect(cancel.Activated, function()
		QuickMatchController:cancel()
	end)
end

function QuickMatchController:init()
	build()
end

function QuickMatchController:start()
	trove:connect(Remotes.Event.QuickMatchState.OnClientEvent, onState)
	trove:connect(RunService.RenderStepped, update)
	--[[ B on a pad calls it off where B has nothing else to do. On a page of the menu it is
	     the way back; there the menu's own button, which says CANCEL meanwhile, is the way. ]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if
			input.KeyCode == Enum.KeyCode.ButtonB
			and not processed
			and cancel.Visible
			and QuickMatchController:isSearching()
			and GuiService.SelectedObject == nil
			-- (On the workbench it shuts a drawer.)
			and not isUp("GunsmithController")
		then
			QuickMatchController:cancel()
		end
	end)
end

function QuickMatchController:destroy()
	trove:destroy()
	if gui then
		gui:Destroy()
	end
end

Registry.register("QuickMatchController", QuickMatchController)

return QuickMatchController
