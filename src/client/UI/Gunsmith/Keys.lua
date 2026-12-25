--!nonstrict
--[[
	Keys — the workbench by keyboard and by controller.

	Every state of the bench hands over ONE list of what can be pressed, in the order a hand would go along
	it, each with what a press does. Both ways of going along it use that list:

	  a controller   Roblox moves its selection by itself, to the nearest button, which among tapes that lie
	                 where a gun's parts happen to be is anybody's guess. So each button is told which one is
	                 next, and which one before. A is the engine's.
	  a keyboard     Nothing in this game is walked through with the arrow keys, so there is no selection to
	                 use: a ring of the bench's own goes round what ENTER would press. It is not there until
	                 somebody presses an arrow, and gone when the mouse is used.

	And the keys that do one thing wherever one is: Q and E and the bumpers for the gun before and the next
	(or the page of an open drawer), 1 to 6 for the places on the gun, R and Y to look at it, X for the big
	button. All of them only while this screen is the one in front (UI/WayBack), never while somebody types,
	and a press that was used goes no further: a round's own keys do not hear it.
]]

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.Parent.GamepadFocus)
local WayBack = require(script.Parent.Parent.WayBack)
local Widgets = require(script.Parent.Parent.Widgets)

local COLOR = UITheme.Color

local ACTION = "FL_GunsmithKeys"
-- Over the bumpers of the panels (UI/TabKeys).
local PRIORITY = Enum.ContextActionPriority.High.Value + 210

local K = Enum.KeyCode
local GO = { [K.Left] = -1, [K.Up] = -1, [K.Right] = 1, [K.Down] = 1 }
local STEP = { [K.Q] = -1, [K.E] = 1, [K.ButtonL1] = -1, [K.ButtonR1] = 1 }
local PLACE = { [K.One] = 1, [K.Two] = 2, [K.Three] = 3, [K.Four] = 4, [K.Five] = 5, [K.Six] = 6 }
local PRESS = { [K.Return] = true, [K.KeypadEnter] = true }

local Keys = {}
Keys.__index = Keys

export type Stop = { button: GuiButton, press: () -> () }

--[[ `on` has: step(by), place(index), look(), main(). ]]
function Keys.new(gui: ScreenGui, on: any)
	return setmetatable(
		{ gui = gui, on = on, list = {}, at = 0, ring = nil, taken = {}, bound = false },
		Keys
	)
end

local function scheme(): string
	local input = Registry.find("InputController")
	return if input then input:getScheme() else "Desktop"
end

function Keys._mark(self)
	local stop = self.list[self.at]
	if not stop then
		if self.ring then
			self.ring.Parent = nil
		end
		return
	end
	if not self.ring then
		local ring = Widgets.frame(stop.button, "KeyRing", COLOR.Accent, 0.88)
		ring.Position = UDim2.fromOffset(-5, -5)
		ring.Size = UDim2.new(1, 10, 1, 10)
		ring.ZIndex = 20
		Widgets.edge(ring, 8, COLOR.AccentBright, 3)
		self.ring = ring
	end
	self.ring.Parent = stop.button
end

--[[ What can be pressed now, in order. The one a controller lands on is `first`, or the first there is; when
     what it was on is still in the list it stays there. ]]
function Keys.set(self, list: { Stop }, first: GuiButton?)
	local was = self.list[self.at]
	self.list = list
	self.at = 0
	local buttons = {}
	for index, stop in list do
		buttons[stop.button] = index
		if was and was.button == stop.button then
			self.at = index
		end
	end
	for index, stop in list do
		local before = list[(index - 2) % #list + 1].button
		local after = list[index % #list + 1].button
		stop.button.NextSelectionLeft = before
		stop.button.NextSelectionUp = before
		stop.button.NextSelectionRight = after
		stop.button.NextSelectionDown = after
		stop.button.Selectable = true
	end
	if first and buttons[first] and self.at > 0 then
		self.at = buttons[first]
	end
	self:_mark()
	-- (Not from under PAUSED, which takes the bench off the screen and has the controller.)
	if scheme() == "Gamepad" and #list > 0 and self.gui.Enabled then
		local selected = game:GetService("GuiService").SelectedObject
		if first and buttons[first] then
			GamepadFocus.capture(first)
		elseif not selected or not buttons[selected] then
			GamepadFocus.capture(list[1].button)
		end
	end
end

local function take(self, key: Enum.KeyCode): boolean
	if GO[key] then
		if #self.list == 0 then
			return true
		end
		self.at = if self.at == 0
			then (if GO[key] > 0 then 1 else #self.list)
			else (self.at - 1 + GO[key]) % #self.list + 1
		self:_mark()
		return true
	elseif PRESS[key] then
		local stop = self.list[self.at]
		if stop then
			stop.press()
		end
		return true
	elseif STEP[key] then
		self.on.step(STEP[key])
		return true
	elseif PLACE[key] then
		self.on.place(PLACE[key])
		return true
	elseif key == K.R or key == K.ButtonY then
		self.on.look()
		return true
	elseif key == K.ButtonX then
		self.on.main()
		return true
	end
	return false
end

-- Only while the bench is open: nothing of a round is bound over in between.
function Keys.bind(self)
	if self.bound then
		return
	end
	self.bound = true
	local all = {}
	for _, keys in { GO, STEP, PLACE, PRESS } do
		for key in keys do
			table.insert(all, key)
		end
	end
	for _, key in { K.R, K.ButtonX, K.ButtonY } do
		table.insert(all, key)
	end
	ContextActionService:BindActionAtPriority(ACTION, function(_, inputState, input)
		local key = input.KeyCode
		if inputState ~= Enum.UserInputState.Begin then
			if self.taken[key] then
				self.taken[key] = nil
				return Enum.ContextActionResult.Sink
			end
			return Enum.ContextActionResult.Pass
		end
		--[[ An invitation's card can hang over the bench and has X and Y for itself, and hears them whatever is
		     done with them here (UI/MenuParty). ]]
		local party = if key == K.ButtonX or key == K.ButtonY then Registry.find("MenuParty") else nil
		if party and party:isAsking() then
			return Enum.ContextActionResult.Pass
		end
		if WayBack.front() ~= self.gui or not take(self, key) then
			return Enum.ContextActionResult.Pass
		end
		self.taken[key] = true
		return Enum.ContextActionResult.Sink
	end, false, PRIORITY, table.unpack(all))
	self.pointer = UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and self.at > 0 then
			self.at = 0
			self:_mark()
		end
	end)
end

-- How far the right stick is pushed, for turning what is held up. Nothing below a worn stick's own noise.
function Keys.stick(_self): Vector2
	if scheme() ~= "Gamepad" then
		return Vector2.zero
	end
	local ok, at = pcall(function()
		for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if input.KeyCode == K.Thumbstick2 then
				return Vector2.new(input.Position.X, input.Position.Y)
			end
		end
		return Vector2.zero
	end)
	return if ok and at and at.Magnitude > 0.2 then at else Vector2.zero
end

function Keys.unbind(self)
	if self.bound then
		self.bound = false
		ContextActionService:UnbindAction(ACTION)
	end
	if self.pointer then
		self.pointer:Disconnect()
		self.pointer = nil
	end
	local any = self.list[1]
	if any then
		GamepadFocus.release(any.button)
	end
	table.clear(self.taken)
	self.list, self.at = {}, 0
	self:_mark()
end

return Keys
