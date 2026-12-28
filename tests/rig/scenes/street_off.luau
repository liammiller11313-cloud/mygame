--[[
	street_off — no season: the menu's row, SETTINGS and everything else is what it was before there was a street. And
	with one: where codes are typed in now. Run with boot=0, once with season=0 and once without.
]]
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
B.begin()
local on = CFG.extra.season ~= "0"
local codes, settings = Registry.find("CodesController"), Registry.find("SettingsController")
local first = B.menu:spot(if on then "Season" else "Codes")[1]
expect(
	first ~= nil and B.menu:spot(if on then "Codes" else "Season")[1] == nil,
	"one of the two stands in the row"
)
local label, line = first:FindFirstChild("Label", true).Text, first:FindFirstChild("Line", true).Text
expect(label == (if on then "THE STREET" else "CODES"), "it is %s", label)
expect(on or line == "REDEEM  WHILE  THEY  LAST", "with its line: %s", line)
expect((B.gui() ~= nil) == on, "the page is only there with a season")
expect(B.page:hasNews() == on, "and so is its news")
if not on then
	-- Whoever asks for it all the same gets nothing, and nothing breaks.
	B.page:open()
	B.page:openSheets()
	B.page:close()
	expect(not B.page:isOpen(), "it does not open")
	expect(B.page:lampOf("Paint", "RainPaint") == 8, "the lamp of a thing is known all the same")
	B.press(first)
	run(0.5)
	expect(codes:isOpen(), "CODES opens from the row")
	codes:close()
	run(0.5)
end
B.press(B.menu:spot("Settings")[1])
run(1)
expect(settings:isOpen(), "SETTINGS opens")
B.press(playerGui.FL_Settings:FindFirstChild("GAMEPLAY", true))
run(0.4)
local panel
for _, each in playerGui:GetDescendants() do
	if each:IsA("TextLabel") and each.Text == "GOT A CODE?" and not each:IsDescendantOf(B.gui() or first) then
		panel = each
	end
end
expect((panel ~= nil) == on, "GOT A CODE? stands in SETTINGS only with a season")
if on and panel then
	local target = panel
	while target and not target:IsA("GuiButton") do
		target = target.Parent
	end
	if not target then
		target = panel.Parent:FindFirstChildWhichIsA("GuiButton", true)
	end
	B.press(target)
	run(0.6)
	expect(codes:isOpen() and not settings:isOpen(), "and leads to the codes")
	SHOT("codes")
	codes:close()
	run(0.5)
	expect(B.menu:page() == "Root", "and back to the menu")
	-- The row closes what it has opened when a round starts.
	B.press(B.menu:spot("Season")[1])
	run(0.6)
	expect(B.page:isOpen(), "the street opens after that")
end
