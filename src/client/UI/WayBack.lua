--!strict
--[[
	WayBack — one rule for "go back", and one listener for it.

		trove:add(WayBack.on(gui, function()
			ShopController:close()
		end))

	It is also where the screen on top is known, which UI/TabKeys asks: `front`.

	A pad goes back with B and a keyboard with BACKSPACE. It is not Escape:
	Escape opens Roblox's own menu whatever a game does, and a game cannot take
	it away. Every screen used to wait for it all the same, stayed up under
	that menu, and lost the next click to putting the menu away. So nothing here
	asks for Escape, and no words on a screen may promise it.

	── WHY ONE LISTENER AND NOT ONE PER SCREEN ─────────────────────────────────
	Every listener hears every press, in an order Roblox does not promise, so
	with one for each screen a press could close two: B over PAUSED shut the
	BACKPACK under it as well, and B over SETTINGS at the ready gate also put
	REQUISITIONS away, which told the server READY. Here a press is for the
	screen on top and no other hears of it. With none up, nobody does: in a
	round B is still crouch, and BACKSPACE still nothing.

	── WHAT IS NOT A WAY BACK ──────────────────────────────────────────────────
	A press while somebody is typing: BACKSPACE rubs out a letter, and B lets go
	of the box and leaves the screen it is on. One that Roblox's own menu was up
	for, the one that shut it included. And the press that opened the very
	screen it would close, which is what a verb moved on to B can do.
]]

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

-- Two things this close together, in seconds, are one press heard twice.
local SAME_PRESS = 0.1

type Screen = {
	gui: ScreenGui,
	back: (key: Enum.KeyCode) -> (),
	up: (() -> boolean)?,
	-- When its ScreenGui last came on, by os.clock().
	since: number,
}

--[[ In the order they were built, which is also the order Roblox draws two of one
     DisplayOrder in: the later is in front, and is asked first. ]]
local screens: { Screen } = {}
-- Roblox's own menu, by the events that are only ever about that one.
local menuUp = false
local menuShutAt = -math.huge

local WayBack = {}

--[[
	Gives a screen its way back. `back` is called, with the key, for a press that
	is this screen's. A screen is there to be left while its ScreenGui is on, or
	while `up` says so for one that is only a part of its ScreenGui.

	Returns what takes it off the list again, for a Trove.
]]
function WayBack.on(gui: ScreenGui, back: (key: Enum.KeyCode) -> (), up: (() -> boolean)?): () -> ()
	local screen: Screen = { gui = gui, back = back, up = up, since = -math.huge }
	local watch = gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if gui.Enabled then
			screen.since = os.clock()
		end
	end)
	table.insert(screens, screen)
	return function()
		watch:Disconnect()
		local at = table.find(screens, screen)
		if at then
			table.remove(screens, at)
		end
	end
end

local function onTop(): Screen?
	local top: Screen? = nil
	for _, screen in screens do
		local up = if screen.up then screen.up() else screen.gui.Enabled
		if up and (top == nil or screen.gui.DisplayOrder >= top.gui.DisplayOrder) then
			top = screen
		end
	end
	return top
end

-- MenuIsOpen as well, or a MenuClosed that never came would take the way back for good.
local function robloxHasIt(): boolean
	return (menuUp and GuiService.MenuIsOpen) or os.clock() - menuShutAt < SAME_PRESS
end

--[[ The ScreenGui a press made now is about: the one on top, or nil with none up, with
     somebody typing, or with Roblox's own menu over all of them. ]]
function WayBack.front(): ScreenGui?
	if robloxHasIt() or UserInputService:GetFocusedTextBox() then
		return nil
	end
	local screen = onTop()
	return if screen then screen.gui else nil
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	--[[ B whether or not something had it already: with a button selected the engine
	     says so of every B, and in a round crouch sinks its own. BACKSPACE only if
	     nothing did: what is typed into the chat is heard here too, and that is
	     all that tells it apart. ]]
	local key = input.KeyCode
	if key ~= Enum.KeyCode.ButtonB and (key ~= Enum.KeyCode.Backspace or processed) then
		return
	end
	if robloxHasIt() then
		return
	end
	local box = UserInputService:GetFocusedTextBox()
	if box then
		if key == Enum.KeyCode.ButtonB then
			box:ReleaseFocus()
		end
		return
	end
	local screen = onTop()
	if screen and os.clock() - screen.since >= SAME_PRESS then
		screen.back(key)
	end
end)

GuiService.MenuOpened:Connect(function()
	menuUp = true
end)
GuiService.MenuClosed:Connect(function()
	menuUp = false
	menuShutAt = os.clock()
end)

return WayBack
