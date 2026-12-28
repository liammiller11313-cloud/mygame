--[[
	fix_cards_aside — a card that comes by itself and the page it comes to. On a phone an invitation to a party lies on
	no way out, on no button of Roblox and on no lobby clock, on the menu and on every page: < BACK and CLOSE are pressed
	with it on the screen. JOIN and NOT NOW are a thumb large and on the glass. Everywhere IN YOUR INVENTORY is gone
	after four seconds, and where the glass is touched it covers nothing that is pressed.

	Run with boot=0, as everything of THE STREET is: the season begins before the game does.
]]

local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
guns()
B.begin()
local PHONE = DEVICE.touch and DEVICE.h < 500
local OUT = { Back = true, Close = true }

local function invite(by)
	hear("PartyState", {
		inParty = false,
		host = "",
		members = {},
		ready = {},
		invited = {},
		mode = if by then "Classic" else "",
		code = "",
		invitedBy = by or "",
	})
end
local function rect(object)
	local x, y, w, h = absolute(object)
	return { x, y, x + w, y + h }
end
local function over(a, b): boolean
	return a[1] < b[3] - 0.5 and b[1] < a[3] - 0.5 and a[2] < b[4] - 0.5 and b[2] < a[4] - 0.5
end

local card = playerGui.FL_PartyInvite
local function asked(screen, tag: string)
	invite("Moth")
	run(1.2)
	local frame = card:FindFirstChild("Join", true).Parent
	if not expect(card.Enabled and frame.Visible, "%s: the invitation is there", tag) then
		return
	end
	SHOT(tag)
	checkFingers(card, tag .. ", invitation")
	-- (Upright the game is not laid out: it asks Roblox to stay sideways.)
	if DEVICE.w > DEVICE.h then
		checkGlass(card, tag .. ", invitation")
	end
	if not PHONE then
		return
	end
	local mine = rect(frame)
	for _, entry in buttons(screen) do
		if OUT[entry.object.Name] then
			expect(not over(mine, entry.rect), "%s: the invitation lies on %s", tag, entry.object.Name)
		end
	end
end

asked(playerGui.FL_MainMenu, "menu")
invite()
run(0.5)
for _, page in
	{
		{ "Season", "FL_Season" },
		{ "Inventory", "FL_Inventory" },
		{ "Shop", "FL_Shop" },
		{ "AbilityPanel", "FL_Abilities_Panel" },
		{ "Career", "FL_Career" },
		{ "Leaderboard", "FL_Leaderboard" },
		{ "Settings", "FL_Settings" },
		{ "Gunsmith", "FL_Gunsmith" },
	}
do
	local panel, screen = Registry.find(page[1] .. "Controller"), playerGui:FindFirstChild(page[2])
	panel:open()
	run(2)
	asked(screen, page[1])
	if PHONE then
		local out = screen:FindFirstChild("Back", true) or screen:FindFirstChild("Close", true)
		tap(out)
		run(1.5)
		expect(not panel:isOpen(), "%s: the way out works with an invitation there", page[1])
	end
	invite()
	run(0.3)
	if panel:isOpen() then
		panel:close()
	end
	run(1)
end

-- With the lobby counting over an open page as well: the clock, the invitation and the way back, all three.
if PHONE then
	local inv = Registry.find("InventoryController")
	inv:open("Loadout")
	hear("LobbyStateChanged", {
		mode = "Classic",
		countdown = 60,
		endsAt = workspace:GetServerTimeNow() + 60,
		players = 1,
		starring = {},
		maxPlayers = 8,
		canStart = true,
		awaitingChoice = false,
		inProgress = false,
		waveIndex = 0,
		joinable = true,
		pickedBy = "",
	})
	run(1.5)
	local clock = playerGui:FindFirstChild("FL_LobbyClock")
	if expect(clock and clock.Enabled, "the lobby's clock is over the page") then
		asked(playerGui.FL_Inventory, "clock")
		local mine = rect(card:FindFirstChild("Join", true).Parent)
		local chip = rect(clock:FindFirstChild("Chip", true))
		expect(not over(mine, chip), "the invitation lies on the lobby's clock")
	end
	invite()
	inv:close()
	hear("LobbyStateChanged", {
		mode = "Classic",
		countdown = 0,
		endsAt = 0,
		players = 1,
		starring = {},
		maxPlayers = 8,
		awaitingChoice = true,
	})
	run(1)
end

local note = playerGui.FL_InventoryNote
local own = require(moduleAt("client/UI/Inventory/Own"))
for _, over_ in { "menu", "Shop" } do
	local shop = Registry.find("ShopController")
	if over_ == "Shop" then
		shop:open()
		run(1.5)
	end
	own.arrived:fire("Weapons", { "M4A1" }, false)
	run(1)
	if expect(note.Enabled, "%s: the line says where the gun is", over_) then
		SHOT(over_ .. "_note")
		local mine = rect(note:FindFirstChild("Go", true))
		if DEVICE.touch then
			for _, entry in buttons(if over_ == "Shop" then playerGui.FL_Shop else playerGui.FL_MainMenu) do
				expect(not over(mine, entry.rect), "%s: the line lies on %s", over_, entry.object.Name)
			end
		end
		run(3.6)
		expect(not note.Enabled, "%s: and it is gone after four seconds", over_)
	end
	run(4)
end
