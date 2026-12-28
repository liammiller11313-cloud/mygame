--[[
	fix_menu_passes — what a game pass costs is what Roblox says it costs, one that is off sale is not offered, and whoever
	owns it has it either way.

	Roblox by `shop=`:  (nothing) 199 Robux   fail  it never answers   slow  it takes ten seconds   off  it is off sale
]]
local how = CFG.extra.shop or "on"
local Pass = require(moduleAt("shared/Config/PassConfig")).Passes[1]
local shop = Registry.find("ShopController")
local gui = playerGui.FL_Shop
local ours = "R$ " .. Pass.robux
local theirs = "R$ 199"

local function said(root, text: string): boolean
	for _, each in root:GetDescendants() do
		if each:IsA("TextLabel") and each.Text == text and ui.shown(each) then
			return true
		end
	end
	return false
end
local function tab(): GuiObject?
	for _, each in gui:GetDescendants() do
		if each:IsA("GuiButton") and each.Name == "PASSES" and each.Visible then
			return each
		end
	end
	return nil
end
local function owns(value: boolean)
	hear("PassesSynced", { [Pass.id] = { owns = value, known = true } })
	run(0.3)
end

menu({ passes = { [Pass.id] = { owns = false, known = true } } })
local before = os.clock()
shop:open("PASSES")
expect(os.clock() - before < 0.05, "the shop does not wait for Roblox")
run(0.6)
SHOT(how)
if how == "off" then
	expect(
		not said(gui, Pass.displayName) and not said(gui, ours) and not said(gui, theirs),
		"it is not on the wall"
	)
	expect(tab() == nil, "and there is no tab with nothing in it")
	expect(said(gui, "PRIMARY"), "the shop stands on the guns")
	if DEVICE.pad then
		for _ = 1, 4 do
			key(Enum.KeyCode.ButtonR1)
			run(0.2)
		end
		expect(not said(gui, Pass.displayName), "RB does not find it either")
	end
	expect(not Registry.find("PassController"):promptPurchase(Pass.id), "and it cannot be bought")
	owns(true)
	expect(tab() ~= nil, "it turned out to be theirs: the tab is back")
	shop:open("PASSES", Pass.id)
	run(0.6)
	SHOT("off_owner")
	expect(said(gui, Pass.displayName) and said(gui, "YOURS"), "and it hangs there as theirs")
else
	local first = if how == "on" then theirs else ours
	expect(said(gui, Pass.displayName), "the pass is there")
	expect(said(gui, first), "its price is %s", first)
	expect(said(gui, "BUY"), "and it can be bought")
	run(12)
	if how == "slow" then
		first = theirs
	end
	expect(said(gui, first), "and later it is %s", first)
	expect(said(gui, theirs) ~= said(gui, ours), "one price and not two")
end
shop:close()
owns(false)

-- The guns of the pass, where a loadout is put together.
local loadout = Registry.find("LoadoutController")
loadout:open()
run(0.5)
loadout:_openPicker("Melee")
run(0.5)
local picker = playerGui.FL_Loadouts
local row = picker:FindFirstChild("ClassicSword", true)
expect(picker:FindFirstChild("Machete", true) ~= nil, "the list of melee weapons is there")
if how == "off" then
	expect(row == nil, "the pass's sword is not offered in the loadout")
else
	local price = "PASS · " .. (if how == "fail" then ours else theirs)
	expect(
		row and row.Status.Text == price,
		"the sword says %s: %s",
		price,
		row and row.Status.Text or "no row"
	)
end
