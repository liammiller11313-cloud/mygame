--[[
	street_look — pictures of THE STREET as somebody finds it, after its lamps have gone on (run with boot=0 draw=1).

	watts, scrip, taken and bought as in street_base. at=9 opens it at a lamp, more=1 at the second paper of it, menu=1
	takes a picture of the menu's row as well, early=0.9 one in the middle of the lamps going on.
	Looked at on the way: that everything stands on the glass, can be pressed with a finger, and no word runs out of
	its box.
]]
local X = CFG.extra
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
B.begin()
local tag = string.format("%d", B.watts)
if X.menu then
	SHOT("menu_" .. tag)
end
B.press(B.menu:spot("Season")[1])
expect(B.page:isOpen(), "THE STREET opens from the row")
if X.early then
	run(tonumber(X.early) or 0.9)
	SHOT("early_" .. tag)
end
run(5)
if X.at then
	B.page:open(tonumber(X.at))
	run(1)
	if X.more then
		B.press(B.paper(tonumber(X.at), true))
		run(0.6)
	end
end
SHOT(tag .. (X.name or ""))
local gui = B.gui()
-- A street that is pushed along is always cut off somewhere: what hangs in it is looked at in street_play, whole.
local street = { Digits = "it is pushed along", Gift = "it is pushed along", More = "it is pushed along" }
checkGlass(gui, "street " .. tag, street)
checkFingers(gui, "street " .. tag, street)
for _, each in spills(gui) do
	expect(false, "a word runs out: %s", tostring(each.text or each))
end
