--!strict
--[[
	Covering — which screens are drawn over the round, asked in one place.

	── WHY THIS EXISTS ──────────────────────────────────────────────────────────
	Two things in the game need the same answer to "is something covering the
	HUD right now": the round-start picker, which must not take gamepad input
	from under a panel nobody can see past, and the orders card, whose moments
	(a pending level, a finished order, a mark) must never land on an opened
	panel. Two hand-kept lists of panel names are two lists that drift — the
	picker's list once named three of the eight panels that cover it — so the
	list lives here and both read it.

	── WHAT COUNTS AS COVERING ──────────────────────────────────────────────────
	Every full panel a player can open WHILE A ROUND IS RUNNING: the ones on the
	Settings layer, which draw above the HUD, the poster and the picker, plus the
	pause menu. Each one has a full-screen scrim of its own, so anything on the
	HUD layer underneath is out of sight while it is up.

	The main menu is asked separately, through `includeMenu`, because it is not
	a panel over the round so much as the screen instead of it: the picker hides
	behind it and the orders card stays quiet under it, but a caller that only
	wants "is a panel up over the play space" leaves it out.

	CodesController was left out as long as it was an entry on the main menu and
	nothing else, and RANKS was until PAUSE got it. SETTINGS leads to the codes while
	a season is on (UI/SeasonController), and SETTINGS opens in a round as well.

	── HOW IT ASKS ──────────────────────────────────────────────────────────────
	By method, not by flag: each screen's own isOpen, found through the Registry
	and called in a pcall. These are independent controllers, a mirrored flag per
	screen would be one more thing to keep in sync, and a controller that is not
	registered yet (or failed to load) simply counts as closed rather than taking
	the caller down with it.

	Listed rather than derived from DisplayOrder, because a controller does not
	expose the layer it drew on, and inventing that accessor across a dozen
	files to save a list here is the more expensive answer.

	Pure: no state, no loop, no ScreenGui. Required directly by its callers.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)

local Covering = {}

--[[
	The panels that cover the round, by Registry name.

	The first ten are the list LoadoutController's picker kept for itself, moved
	here unchanged. LoadoutController is added because its own panel covers the
	round too: the picker's EDIT opens it during the start window, and nothing
	closes it when the first wave lands. The picker never notices the addition —
	it asks about its own panel first and only reaches this list when that panel
	is shut, where LoadoutController's isOpen answers false — but the orders card
	needs it, or a moment could light the card under an open editor.
]]
Covering.Screens = table.freeze({
	"ShopController",
	"SettingsController",
	"PauseController",
	"BackpackController",
	"RequisitionController",
	"CareerController",
	"LeaderboardController",
	"AbilityPanelController",
	"PlayController",
	"VaultController",
	"GeneratorController",
	"LoadoutController",
	"InventoryController",
	"SeasonController",
	"CodesController",
	"BriefController",
	"GunsmithController",
	"PlayerListController",
	"BouncerPage",
	-- Its page to write on, not Wally's question on the menu; and the page where the owner reads those.
	"FeedbackController",
	"FeedbackPage",
})

--[[ One screen's own answer. Anything that is not registered, has no isOpen,
     errors, or answers with anything but true, is closed. ]]
local function isOpen(name: string): boolean
	local controller = Registry.find(name)
	if not controller or typeof(controller.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(controller.isOpen, controller)
	return ok and open == true
end

--[[ Whether any covering screen is open — and, with `includeMenu`, whether the
     main menu is. Cheap enough to ask on an event or for a few seconds of
     frames: a dozen table lookups and pcalls, and it stops at the first yes. ]]
function Covering.anyOpen(includeMenu: boolean?): boolean
	if includeMenu == true and isOpen("MainMenuController") then
		return true
	end
	for _, name in Covering.Screens do
		if isOpen(name) then
			return true
		end
	end
	return false
end

--[[
	The two questions of an evening, which come up behind whatever is open: where (the map's
	vote) and how hard (the difficulty's). Not panels over the round, so not in the list
	above, but five screens have to know about them and none should know only one.
]]
Covering.Votes = table.freeze({ "MapVoteController", "DifficultyPage" })

-- Whether either is on the screen, its answer included.
function Covering.voteUp(): boolean
	for _, name in Covering.Votes do
		if isOpen(name) then
			return true
		end
	end
	return false
end

--[[ Whether either is still waiting to be answered. The winner stays up for a moment after, and
     then there is nothing left to vote on. ]]
function Covering.voteWaiting(): boolean
	for _, name in Covering.Votes do
		if isOpen(name) then
			local ok, decided = pcall(function()
				return Registry.find(name):getDecided()
			end)
			if ok and decided == nil then
				return true
			end
		end
	end
	return false
end

return table.freeze(Covering)
