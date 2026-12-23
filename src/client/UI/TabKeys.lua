--!strict
--[[
	TabKeys — LB and RB through the tabs of a screen.

		trove:add(TabKeys.on(gui, tabHolder, function(step: number)
			renderCategory(TabKeys.beside(CATEGORIES, state.category, step))
			return firstRowButton
		end))

	A controller walks a screen one button at a time, so the next tab was up past
	every row of this one, along, and down again. The bumpers go there in one press
	from anywhere on the screen, which is what they do in Roblox's own menu and in
	most others, and the highlight lands on whatever the screen hands back.

	── WHOSE PRESS IT IS ───────────────────────────────────────────────────────
	The screen on top's and nobody else's (WayBack.front). With no screen up there is
	none, and the bumpers are the weapons', as they are the whole round long. With
	Roblox's own menu up they are its own. And while somebody is typing they are the
	keyboard's on a console's screen.

	Bound over InputController and sunk, not just listened to: a round can start
	under a screen that was opened in the lobby, and then one press would be the next
	tab and the next weapon both.

	── THE TWO SIGNS ───────────────────────────────────────────────────────────
	LB and RB, on a key cap at either end of the row, for as long as a controller is what
	the player is using. The row draws in to give them the room and goes back when it
	is a mouse or a thumb again, so to those it is the row it always was.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local Glyph = require(script.Parent.Glyph)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local LAYOUT = UITheme.Layout

local ACTION = "FL_TabKeys"
-- Over InputController's keymap, and over the ability layer it puts above that.
local PRIORITY = Enum.ContextActionPriority.High.Value + 200

local STEP: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.ButtonL1] = -1,
	[Enum.KeyCode.ButtonR1] = 1,
}

-- Between a sign and the row it is at the end of.
local GAP = LAYOUT.ElementGap
-- How long a sign stays lit after its button.
local LIT = 0.15

type Tabs = {
	-- What it does with a press: the button to land on, nil to leave the highlight be, false for "not now".
	go: (step: number) -> (GuiObject | boolean)?,
	signs: { [number]: Widgets.KeySign },
	litUntil: { [number]: number },
}

local TabKeys = {}

local rows: { [ScreenGui]: Tabs } = {}
-- The bumpers that went down on a screen. Their release is not the weapons' either.
local taken: { [Enum.KeyCode]: boolean } = {}
local bound = false

-- The press, answered on the sign that names it.
local function light(tabs: Tabs, step: number)
	local sign = tabs.signs[step]
	local till = os.clock() + LIT
	tabs.litUntil[step] = till
	sign.stroke.Color = COLOR.AccentBright
	sign.label.TextColor3 = COLOR.AccentBright
	task.delay(LIT, function()
		if tabs.litUntil[step] == till then
			sign.stroke.Color = COLOR.BorderBright
			sign.label.TextColor3 = COLOR.TextSecondary
		end
	end)
end

local function onGamepad(): boolean
	local input = Registry.find("InputController")
	return input ~= nil and input:getScheme() == "Gamepad"
end

local function onBumper(
	_name: string,
	inputState: Enum.UserInputState,
	input: InputObject
): Enum.ContextActionResult
	local key = input.KeyCode
	if inputState ~= Enum.UserInputState.Begin then
		if taken[key] then
			taken[key] = nil
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end

	local screen = WayBack.front()
	local tabs = if screen then rows[screen] else nil
	local landing = if tabs then tabs.go(STEP[key]) else false
	if not tabs or landing == false then
		return Enum.ContextActionResult.Pass
	end
	taken[key] = true
	light(tabs, STEP[key])
	if typeof(landing) == "Instance" then
		GamepadFocus.capture(landing)
		-- The press that picked the controller up may get here before the news of it.
		if not onGamepad() then
			task.defer(GamepadFocus.capture, landing)
		end
	end
	return Enum.ContextActionResult.Sink
end

--[[
	Gives a screen its bumpers. `row` is the Frame its tabs are in, anywhere under
	`gui`, which has to have its way back (WayBack.on) as well. `inset` is how far in
	from the ends of the row the signs stand, for one that is as wide as its panel.

	Returns what takes it off again, for a Trove.
]]
function TabKeys.on(
	gui: ScreenGui,
	row: GuiObject,
	go: (step: number) -> (GuiObject | boolean)?,
	inset: number?
): () -> ()
	local edge = inset or 0
	-- Where the row is with nothing at its ends.
	local place, size = row.Position, row.Size
	local middle = UDim2.new(0, 0, size.Y.Scale / 2, size.Y.Offset / 2)
	local signs: { [number]: Widgets.KeySign } = {}
	for key, step in STEP do
		local sign = Widgets.keySign(row.Parent :: Instance, key.Name)
		local first = step < 0
		sign.box.AnchorPoint = Vector2.new(if first then 0 else 1, 0.5)
		sign.box.Position = place
			+ middle
			+ (
				if first
					then UDim2.fromOffset(edge, 0)
					else UDim2.new(size.X.Scale, size.X.Offset - edge, 0, 0)
			)
		signs[step] = sign
	end

	local function layout()
		local pad = onGamepad()
		local room = 0
		for key, step in STEP do
			local sign = signs[step]
			sign.box.Visible = pad
			if pad then
				room = math.max(room, edge + sign.say(Glyph.forKeys({ key }, "Gamepad")) + GAP)
			end
		end
		-- As much on the one side as on the other, so the tabs stay in the middle of the panel.
		row.Position = place + UDim2.fromOffset(room, 0)
		row.Size = size - UDim2.fromOffset(room * 2, 0)
	end

	rows[gui] = { go = go, signs = signs, litUntil = {} }
	if not bound then
		bound = true
		ContextActionService:BindActionAtPriority(
			ACTION,
			onBumper,
			false,
			PRIORITY,
			Enum.KeyCode.ButtonL1,
			Enum.KeyCode.ButtonR1
		)
	end
	local input = Registry.find("InputController")
	local watch = if input then input.schemeChanged:connect(layout) else nil
	layout()

	return function()
		rows[gui] = nil
		if watch then
			watch:disconnect()
		end
		for _, sign in signs do
			sign.box:Destroy()
		end
	end
end

--[[ The one before or after `current` in a list of tabs, and round again at the ends. ]]
function TabKeys.beside<T>(list: { T }, current: T, step: number): T
	local at = table.find(list, current) or 1
	return list[(at - 1 + step) % #list + 1]
end

return TabKeys
