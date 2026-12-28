--[[
	inventory_off — with a part of it switched off. A switch is read as the client starts, so this is run on a copy of
	the tree in which one of them says false; it looks which, and with none of them off it has nothing to do.

		cp -r <tree> /tmp/off && sed -i 's/^InventoryConfig.Enabled = true/InventoryConfig.Enabled = false/' /tmp/off/src/shared/Config/InventoryConfig.lua
		python3 -I tests/rig/screens.py /tmp/off tests/rig/scenes/inventory_off.luau pc1080
]]
local Inventory = require(moduleAt("shared/Config/InventoryConfig"))
local Look = require(moduleAt("shared/Config/LookConfig"))
local Badge = require(moduleAt("shared/Config/BadgeConfig"))
local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()
local inv, loadouts = B.inv, Registry.find("LoadoutController")
if not Inventory.Enabled then
	local entry = B.menu:spot("Loadouts")[1]
	expect(entry ~= nil and B.menu:spot("Inventory")[1] == nil, "the row has LOADOUTS")
	expect(
		entry:FindFirstChild("Label", true).Text == "LOADOUTS"
			and entry:FindFirstChild("Line", true).Text == "THREE KITS  ONE ACTIVE",
		"in its old words"
	)
	tap(entry)
	run(0.6)
	expect(loadouts:isOpen() and not inv:isOpen(), "and opens the kits by themselves")
	loadouts:close()
	expect(B.gui() == nil and playerGui:FindFirstChild("FL_InventoryNote") == nil, "nothing else is there")
	B.owned.M249 = true
	B.sync()
	run(1)
	inv:close()
	expect(not inv:hasNews(), "nothing is new")
	run(8)
elseif not Look.Enabled or not Badge.Enabled then
	inv:open()
	run(0.6)
	local front = B.gui().Scaled.Front
	expect((front:FindFirstChild("Cards") ~= nil) == Look.Enabled, "NAME CARDS is there or not")
	expect((front:FindFirstChild("Badges") ~= nil) == Badge.Enabled, "BADGES too")
	for _, id in B.PAGES do
		inv:open(id)
		run(0.5)
		expect(inv:isOpen(), "%s", id)
		checkFingers(B.gui(), id, { Scrim = "", Figure = "", Title = "" })
	end
	SHOT("parts")
	inv:close()
end
