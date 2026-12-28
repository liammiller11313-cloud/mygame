--!strict
--[[
	PlayerListConfig — WHO IS HERE, the list of everybody on this server (UI/PlayerListController).

	It stands in the place of Roblox's own, which is off for good while this is on.
]]

local PlayerListConfig = {}

--[[ Off, the list of the game is not there: no key, no button, and Roblox's own list comes and goes as it did before
     there was another (MainMenuController's applyCoreGui). ]]
PlayerListConfig.Enabled = true

-- A key let go of sooner than this, in seconds, was pressed and not held: the list stays until it is put away.
PlayerListConfig.HoldFor = 0.35

--[[ How long the list waits, in seconds, before it puts its rows in another order. Kills come several a second, and a
     row must not be gone from under a finger that is on its way to it. ]]
PlayerListConfig.SortEvery = 1

-- The button on a touch screen, in reference px: 42 points on the smallest phone. Its plate is drawn a little smaller.
PlayerListConfig.ButtonSize = 56

return table.freeze(PlayerListConfig)
