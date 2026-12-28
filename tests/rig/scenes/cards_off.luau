--[[
	cards_off — the list switched off: no key, no button, no error, and Roblox's own list comes and goes as it did. On a
	copy of the project with PlayerListConfig.Enabled = false, and with the usual start.
]]

local config = require(moduleAt("shared/Config/PlayerListConfig"))
expect(config.Enabled == false, "it is off: run this on a tree with PlayerListConfig.Enabled = false")
local StarterGui = game:GetService("StarterGui")
local own
rawset(StarterGui, "SetCoreGuiEnabled", function(_, kind, on)
	if kind == Enum.CoreGuiType.PlayerList then
		own = on
	end
end)
menu()
local List = Registry.find("PlayerListController")
expect(gui("FL_PeopleButton") == nil and gui("FL_PlayerList") == nil, "no button and no page")
key(Enum.KeyCode.Tab)
run(0.4)
expect(not List:isOpen(), "Tab opens nothing")
List:open()
expect(not List:isOpen(), "nor does anybody else")
round({ wave = 3 })
expect(own == true, "Roblox's list is there in a round")
Registry.find("MainMenuController"):open()
run(1)
expect(own == false, "and away behind the menu")
expect(#ERRORS == 0, "no errors")
