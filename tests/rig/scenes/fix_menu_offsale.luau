--[[
	fix_menu_offsale — Roblox says that a pass is off sale while somebody stands in the shop. What they were looking at
	stays under the lamp, with the thumb or the controller where it was, and only the tab with nothing in it goes. With the
	pass itself under the lamp the shop goes to the guns. Run with boot=0.
]]
local EngineCompat = require(moduleAt("shared/Util/EngineCompat"))
local own, answer = EngineCompat.method, nil :: any
EngineCompat.method = function(instance: Instance, preferred: string, fallback: string)
	if preferred ~= "GetProductInfoAsync" then
		return own(instance, preferred, fallback)
	end
	return function()
		while not answer do
			task.wait(0.1)
		end
		return answer
	end
end
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
local Pass = require(moduleAt("shared/Config/PassConfig")).Passes[1]
local GuiService = game:GetService("GuiService")
local shop, gui = Registry.find("ShopController"), playerGui.FL_Shop

local function shown(name: string): GuiObject?
	for _, each in gui:GetDescendants() do
		if each:IsA("GuiButton") and each.Name == name and ui.shown(each) then
			return each
		end
	end
	return nil
end
local function said(text: string): number
	local times = 0
	for _, each in gui:GetDescendants() do
		if each:IsA("TextLabel") and each.Text == text and ui.shown(each) then
			times += 1
		end
	end
	return times
end

menu({ passes = { [Pass.id] = { owns = false, known = true } } })
local at = CFG.extra.at or "gun"
shop:open(if at == "gun" then "PRIMARY" else "PASSES", if at == "gun" then "M249" else nil)
run(1)
expect(shown("PASSES") ~= nil, "the tab is there until Roblox has answered")
local list = shown("M249")
if at == "gun" then
	expect(list ~= nil and said("M249") == 2, "the M249 lies under the lamp")
end
local stood = GuiService.SelectedObject
SHOT(at .. "_before")
answer = { PriceInRobux = nil, IsForSale = false }
run(1)
SHOT(at .. "_after")
expect(shown("PASSES") == nil, "the tab with nothing in it is gone")
expect(said(Pass.displayName) == 0, "and so is the pass")
if at == "gun" then
	-- (Once on the wall and once under the lamp.)
	expect(said("M249") == 2, "the M249 still lies under the lamp")
	if DEVICE.pad then
		expect(
			GuiService.SelectedObject ~= nil and GuiService.SelectedObject.Name == (stood :: any).Name,
			"the controller is where it was (%s, now %s)",
			tostring(stood),
			tostring(GuiService.SelectedObject)
		)
	end
else
	expect(shown("UMP45") ~= nil, "the shop is on the guns")
end
