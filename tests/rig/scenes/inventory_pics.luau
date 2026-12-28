--[[
	inventory_pics — a picture of every page of INVENTORY. only=<Page> for one of them, pick=<name> for what is picked.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/inventory_base.luau"), "=inventory_base")()
SHOT("menu")
for _, id in B.PAGES do
	if X.only and not string.find(X.only, id, 1, true) then
		continue
	end
	B.inv:open(id)
	run(tonumber(X.wait) or 3)
	if X.pick then
		B.press(B.thing(B.page(id), X.pick))
		run(0.5)
	end
	SHOT(id)
end
