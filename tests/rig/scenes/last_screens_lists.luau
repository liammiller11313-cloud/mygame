--[[
	last_screens_lists — three things the lists of guns say and show, with the five new ones in them.

	A gun that is asked for, in the shop or in INVENTORY, is whole on the wall with its name and its price, however
	far down it hangs and however large the screen is: on a computer the CROSSBOW stood under the glass.
	What is written as FIRE RATE is what the gun does: one with a single round in it does not shoot faster than it is loaded.
	"The rest is in the SHOP" counts what is in the shop: not four guns of a pass that is off sale (shop=off).
]]

local GA = require(moduleAt("shared/Net/Attributes")).Game
local NewGuns = require(moduleAt("shared/Util/NewGuns"))
local Economy = require(moduleAt("shared/Config/EconomyConfig"))
local Pass = require(moduleAt("shared/Config/PassConfig")).Passes[1]

workspace:SetAttribute(GA.NewGuns, table.concat(NewGuns.Ids, ","))
guns()
local owned = {}
for _, entry in Economy.Catalogue do
	owned[entry.id] = entry.id ~= "Crossbow"
end
menu({
	dollars = 30000,
	owned = owned,
	passes = { [Pass.id] = { owns = false, known = true } },
	loadouts = {
		{ Primary = "M24", Secondary = "Magnum357", Melee = "FireAxe" },
		{ Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" },
		{ Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" },
	},
})
local Shop, Inventory = Registry.find("ShopController"), Registry.find("InventoryController")

local function whole(screen, id: string, where: string)
	local list
	for _, each in screen:GetDescendants() do
		if each:IsA("ScrollingFrame") and ui.shown(each) then
			local card = each:FindFirstChild(id, true)
			for _, tile in each:GetChildren() do
				if tile:GetAttribute("Key") == id then
					card = tile
				end
			end
			if card and card:IsA("GuiObject") then
				list = each
				local _, y, _, high = absolute(card)
				local _, top, _, tall = absolute(each)
				expect(
					y >= top - 1 and y + high <= top + tall + 1,
					"%s: %s hangs from %.0f to %.0f and the list goes from %.0f to %.0f",
					where,
					id,
					y,
					y + high,
					top,
					top + tall
				)
			end
		end
	end
	expect(list ~= nil, "%s: %s is in a list", where, id)
end

for _, id in { "Crossbow", "LeverAction", "M24", "P90", "M1AEBR" } do
	Shop:open("PRIMARY", id)
	run(1)
	whole(playerGui.FL_Shop, id, "shop")
	SHOT("shop_" .. id)
	Shop:close()
	run(0.6)
end

-- ── the fire rate ──
local function said(gui, text: string): boolean
	for _, each in gui:GetDescendants() do
		if each:IsA("TextLabel") and each.Text == text and ui.shown(each) then
			return true
		end
	end
	return false
end
Shop:open("PRIMARY", "Crossbow")
run(1)
expect(said(playerGui.FL_Shop, "50"), "the shop: the M24 beside it keeps its own 50")
expect(said(playerGui.FL_Shop, "40") and not said(playerGui.FL_Shop, "120"), "the shop: FIRE RATE 40")
Shop:close()
run(0.6)
local Bench = Registry.find("GunsmithController")
Bench:open("Crossbow")
run(2.5)
expect(
	said(playerGui.FL_Gunsmith, "40") and not said(playerGui.FL_Gunsmith, "120"),
	"the bench: FIRE RATE 40"
)
Bench:close()
run(1.5)

-- ── what is in the shop ──
Inventory:open("Weapons")
run(1.2)
local off = CFG.extra.shop == "off"
local have, all = 0, 0
for _, each in playerGui.FL_Inventory:GetDescendants() do
	if each:IsA("TextLabel") then
		local a, b = string.match(each.Text, "^(%d+) of (%d+)%. The rest")
		if a then
			have, all = tonumber(a) :: number, tonumber(b) :: number
		end
	end
end
expect(have > 30, "the line under the guns is there (%d of %d)", have, all)
expect(
	all - have == (if off then 1 else 7),
	"%d are still in the shop: the crossbow%s",
	all - have,
	if off then "" else ", the four of the pack and the two that are passes"
)
Inventory:close()
run(1)
-- One of them has come: the page is opened on it.
owned.Crossbow = true
who({ owned = owned })
run(1)
Inventory:open("Weapons")
run(1.2)
whole(playerGui.FL_Inventory, "Crossbow", "inventory")
SHOT("inventory")
