--[[
	screens_often — the fifth invitation in a minute is not sent, and whoever asked can read why: on the menu, where PLAY's
	page is not open, and at the foot of that page. The words stand in their box and on nothing.
]]

menu({ rounds = 40 })
run(1)
for i, name in { "Marcus", "Zoe", "Bill" } do
	E.addPlayer(name, 2000 + i, name)
end
local WORDS = "YOU HAVE ASKED THEM A LOT"
local function said(gui): any
	for _, each in words(gui) do
		if string.find(each.text, WORDS, 1, true) then
			return each
		end
	end
	return nil
end
local function whole(gui, tag: string)
	local one = said(gui)
	if not expect(one ~= nil, "%s: it is said", tag) then
		return
	end
	-- (Upright the foot of PLAY's page has no room for a line this long, nor had it before for the others.)
	expect(DEVICE.h > DEVICE.w or not (one.set and one.set.cut), "%s: all of it can be read", tag)
	for _, each in spills(gui) do
		expect(each.object ~= one.object, "%s: it runs over its box, %.0f in %.0f", tag, each.wide, each.room)
	end
	if DEVICE.h < DEVICE.w then
		checkGlass(gui, tag)
	end
end
hear("LobbyResult", { action = "Invite", ok = false, reason = "often" })
run(0.6)
SHOT("menu")
whole(gui("FL_PartyInvite"), "on the menu")
expect(
	not ui.shown(gui("FL_MainMenu"):FindFirstChild("LastCall", true)),
	"and the strip about Beta has made way"
)
run(12)
Registry.find("PlayController"):open()
run(0.6)
hear("LobbyResult", { action = "Invite", ok = false, reason = "often" })
run(0.6)
SHOT("page")
whole(gui("FL_Play"), "on PLAY's page")
