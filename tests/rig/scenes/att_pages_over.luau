--[[
	att_pages_over — what comes by itself while a page is open: a badge, a level's award, something new for INVENTORY, a
	countdown that begins, an invitation, the vote. For each page: nothing that comes takes the way out away, the
	controller keeps a button, and all of it together leaves no page that cannot be left. Run with boot=0.
	shots=1 for pictures.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
local GuiService = game:GetService("GuiService")
guns()
B.begin()
local find = Registry.find
local Menu = B.menu

local PAGES = {
	{ "Shop", "FL_Shop", "Close" },
	{ "Inventory", "FL_Inventory", "Back" },
	{ "Season", "FL_Season", "Back" },
	{ "Settings", "FL_Settings", "Close" },
	{ "Career", "FL_Career", "Close" },
	{ "PlayerList", "FL_PlayerList", "Close" },
	{ "Gunsmith", "FL_Gunsmith", "Back" },
}
local COMES = {
	{
		"badge",
		function()
			hear("BadgeEarned", { ids = { "FirstLight", "SurvivedDevil" }, before = false })
		end,
	},
	{
		"award",
		function()
			hear("ProgressionAwarded", { kind = "Login", streak = 12, scrip = 15, dollars = 300 })
		end,
	},
	{
		"note",
		function()
			local own = require(moduleAt("client/UI/Inventory/Own"))
			own.arrived:fire("Weapons", { "M4A1" }, false)
		end,
	},
	{
		"invitation",
		function()
			hear("PartyState", {
				inParty = false,
				host = "",
				members = {},
				ready = {},
				invited = {},
				mode = "Classic",
				code = "",
				invitedBy = "Moth",
			})
		end,
	},
	{
		"vote",
		function()
			votes(40)
		end,
	},
}
for _, page in PAGES do
	local name, gui, way = page[1], playerGui:FindFirstChild(page[2]), page[3]
	local it = find(name .. "Controller")
	if X.only and X.only ~= name then
		continue
	end
	it:open()
	run(1.5)
	for _, come in COMES do
		local ok, why = pcall(come[2])
		expect(ok, "%s, %s: %s", name, come[1], tostring(why))
		run(2.2)
		if X.shots then
			SHOT(name .. "_" .. come[1])
		end
		if it:isOpen() then
			gui = gui or playerGui:FindFirstChild(page[2])
			-- An invitation asks for an answer, and on a phone it lies on < BACK until it has one.
			if come[1] == "invitation" and not DEVICE.pad then
				local before = #sent
				tap(playerGui.FL_PartyInvite:FindFirstChild("NotNow", true))
				run(0.4)
				expect(#sent > before, "%s: NOT NOW answers the invitation", name)
				hear("PartyState", {
					inParty = false,
					host = "",
					members = {},
					ready = {},
					invited = {},
					mode = "",
					code = "",
				})
				run(0.5)
			end
			if DEVICE.pad then
				local at = GuiService.SelectedObject
				expect(
					at ~= nil and shown(at),
					"%s, %s: the controller stands on %s",
					name,
					come[1],
					pathOf(at)
				)
			else
				-- (`tap` says it when something else would get the press. It is opened again for the next.)
				local out = gui and gui:FindFirstChild(way, true)
				if expect(out and shown(out), "%s, %s: there is a way out to press", name, come[1]) then
					tap(out)
					run(1.5)
					expect(not it:isOpen(), "%s, %s: the way out works", name, come[1])
					if come[1] ~= "vote" then
						it:open()
						run(0.8)
					end
				end
			end
		else
			print(name .. ": closed by " .. come[1])
		end
	end
	if it:isOpen() then
		if DEVICE.pad then
			pad(Enum.KeyCode.ButtonB)
		else
			it:close()
		end
		run(0.8)
	end
	expect(not it:isOpen(), "%s is left", name)
	-- The vote goes, and the menu is there again.
	hear("MapVoteResult", { winner = "Zombieville", tally = {} })
	run(9)
	expect(Menu:isOpen(), "%s: the menu is there", name)
	run(8)
end
