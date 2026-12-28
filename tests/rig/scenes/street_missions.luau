--[[
	street_missions — the second tab of THE STREET. It needs UI/Season/Sheets in the tree and says so where that is not
	there; with sheets=0 the switch is off and there is no tab. Run with boot=0.
]]
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
B.begin()
local page, find = B.page, B.find
page:open()
run(3)
local missions, street = find("SheetsTab"), find("StreetTab")
if not missions.Visible then
	expect(
		CFG.extra.sheets == "0" or not pcall(moduleAt, "client/UI/Season/Sheets"),
		"no tab only where there are no sheets"
	)
	page:openSheets()
	run(1)
	expect(page:isOpen() and find("Card").Visible, "whoever asks for them gets the street")
	SHOT("none")
	return
end
expect(CFG.extra.sheets ~= "0", "with the switch off there is no tab")
SHOT("street")
checkGlass(B.gui(), "with tabs", { Digits = "", Gift = "", More = "" })
checkFingers(B.gui(), "with tabs", { Gift = "", More = "" })
B.press(missions)
run(1.5)
expect(
	find("Sheets").Visible and not find("Card").Visible and not find("Street").Visible,
	"MISSIONS lies on the street"
)
SHOT("missions")
checkGlass(B.gui(), "missions")
checkFingers(B.gui(), "missions")
B.sync()
run(0.3)
B.press(street)
run(0.6)
expect(
	find("Card").Visible and find("Street").Visible and not find("Sheets").Visible,
	"and the street is back"
)
if DEVICE.pad then
	pad(Enum.KeyCode.ButtonR1)
	run(0.6)
	expect(find("Sheets").Visible, "the bumper turns the page")
	pad(Enum.KeyCode.ButtonB)
	run(0.5)
	expect(not page:isOpen(), "and B leaves")
	page:openSheets()
	run(0.6)
	expect(find("Sheets").Visible, "openSheets opens on it")
end
page:close()
run(0.4)
expect(not page:isOpen(), "out")
