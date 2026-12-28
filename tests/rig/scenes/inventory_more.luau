--[[
	inventory_more — the rest of INVENTORY.

	case=edit    the picker at the start of a round, and EDIT, which opens the editor by itself as ever
	case=leak    opened and shut thirty times: nothing is left over, and nothing goes on running
	case=figure  the avatar is turned by hand, by A and D, and rolls on
	case=vote    a map vote comes while the page is open: the way out says so
	case=tour    the way round the menu has the page as one of its steps
]]
local X = CFG.extra
local case = X.case or "leak"
local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()
local inv = B.inv
local gui = B.gui()
local loadouts = Registry.find("LoadoutController")
if case == "leak" then
	local function count(root)
		return #root:GetDescendants()
	end
	for _, id in B.PAGES do
		inv:open(id)
		run(0.4)
	end
	inv:close()
	run(0.5)
	local before = count(gui)
	local home = count(playerGui.FL_Loadouts)
	for i = 1, 30 do
		inv:open(B.PAGES[(i - 1) % 6 + 1])
		run(0.15)
		B.sync()
		run(0.05)
		inv:close()
		run(0.1)
	end
	expect(count(gui) == before, "as many pieces as before: %d, then %d", before, count(gui))
	expect(
		count(playerGui.FL_Loadouts) == home,
		"and the kits are at home, whole: %d, then %d",
		home,
		count(playerGui.FL_Loadouts)
	)
	expect(require(moduleAt("client/UI/FreeCursor")).isHeld() == true, "the menu alone has the cursor")
	loadouts:open()
	run(0.5)
	expect(loadouts:isOpen() and shown(B.find("Card1", playerGui.FL_Loadouts)), "their own panel still opens")
	checkGlass(playerGui.FL_Loadouts, "kits at home")
	SHOT("kits_home")
	loadouts:close()
elseif case == "edit" then
	local GA = require(moduleAt("shared/Net/Attributes")).Game
	B.menu:close()
	run(0.5)
	workspace:SetAttribute(GA.RoundState, "Starting")
	run(0.6)
	expect(loadouts:isPickerOpen(), "the picker comes with the round")
	if not DEVICE.pad then
		tap(B.find("Edit", playerGui.FL_LoadoutPicker))
		run(0.6)
		expect(
			loadouts:isOpen() and playerGui.FL_Loadouts.Enabled and not inv:isOpen(),
			"EDIT opens the editor by itself"
		)
		expect(shown(B.find("SlotPrimary", playerGui.FL_Loadouts)), "with its rows in it")
		loadouts:close()
	end
elseif case == "figure" then
	inv:open("Weapons")
	run(0.6)
	local figure = B.find("Figure")
	if shown(figure) then
		local camera = figure.Avatar.CurrentCamera
		local before = camera.CFrame
		drag(figure, 60, 0, 0.2)
		local after = camera.CFrame
		expect((after.Position - before.Position).Magnitude > 0.5, "a hand turns it")
		run(0.2)
		expect((camera.CFrame.Position - after.Position).Magnitude > 0.05, "and it rolls on")
		run(3)
		local still = camera.CFrame
		run(0.5)
		expect((camera.CFrame.Position - still.Position).Magnitude < 0.001, "and stands")
		if DEVICE.keyboard and not DEVICE.pad then
			key(Enum.KeyCode.D, 0.4)
			expect((camera.CFrame.Position - still.Position).Magnitude > 0.5, "D turns it")
		end
	end
elseif case == "vote" then
	inv:open("Cards")
	run(0.6)
	hear("MapVoteStarted", {
		options = {
			{ id = "Zombieville", displayName = "ZOMBIEVILLE", blurb = "" },
			{ id = "Clinton", displayName = "CLINTON", blurb = "" },
		},
		endsAt = workspace:GetServerTimeNow() + 20,
	})
	run(0.6)
	expect(
		B.find("Back", gui.Scaled.Front).Strip.Word.Text == "VOTE NOW",
		"the way out says VOTE NOW: %s",
		B.find("Back", gui.Scaled.Front).Strip.Word.Text
	)
	tap(B.find("Back", gui.Scaled.Front))
	run(0.5)
	expect(not inv:isOpen(), "and leads to it")
elseif case == "tour" then
	Registry.find("TourController"):again()
	run(4)
	expect(
		Registry.find("TourController"):showing() == "Offer",
		"it is offered: %s",
		tostring(Registry.find("TourController"):showing())
	)
	local card = playerGui.FL_Tour
	local seen = false
	for _ = 1, 30 do
		local at = Registry.find("TourController"):showing()
		if at == "Inventory" then
			seen = true
			SHOT("tour")
			break
		end
		if at == "Shop" then
			Registry.find("ShopController"):open()
			run(1)
			Registry.find("ShopController"):close()
			run(1)
			continue
		end
		local go = nil
		for _, each in buttons(card) do
			go = if each.object.Name == "Go" then each.object else go
		end
		go = go or (buttons(card)[1] or {}).object
		if not go then
			break
		end
		tap(go)
		run(1.2)
	end
	expect(seen, "INVENTORY is one of its steps")
end
