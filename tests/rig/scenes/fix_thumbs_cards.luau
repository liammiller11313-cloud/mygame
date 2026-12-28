--[[
	fix_thumbs_cards — cards that come by themselves, at the worst moment and more than one at a time. A page is opened
	while an invitation is still coming down: it ends where it would have come to on that page, not where it was going.
	A second invitation to the same page looks for its place anew. An invitation, a line of the party, a badge and IN
	YOUR INVENTORY do not lie on each other on a phone, whichever was first; on a tablet the last of them keeps off the
	invitation. On a computer all of them are at the top in the middle, as ever, and nothing is asked here.

	Run with boot=0, as everything of THE STREET is.
]]

local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
guns()
B.begin()
if not DEVICE.touch then
	return
end
local PHONE = DEVICE.h < 500
local card, note, badge = playerGui.FL_PartyInvite, playerGui.FL_InventoryNote, playerGui.FL_BadgeCard
local own = require(moduleAt("client/UI/Inventory/Own"))

local function party(invitedBy: string, host: string?)
	hear("PartyState", {
		inParty = host ~= nil,
		host = host or "",
		members = if host then { host, me.Name } else {},
		ready = {},
		invited = {},
		mode = "Classic",
		code = "",
		invitedBy = invitedBy,
	})
end
local function gun()
	own.arrived:fire("Weapons", { "M4A1" }, false)
end
local function rect(object)
	local x, y, w, h = absolute(object)
	return { x, y, x + w, y + h }
end
local function apart(a, b): boolean
	return a[1] >= b[3] - 0.5 or b[1] >= a[3] - 0.5 or a[2] >= b[4] - 0.5 or b[2] >= a[4] - 0.5
end
local ask = card.Scaled.Card

if PHONE then
	for _, name in { "Season", "Inventory", "Shop" } do
		local page = Registry.find(name .. "Controller")
		page:open()
		run(2)
		party("Moth")
		run(1.5)
		local there = rect(ask)
		party("")
		page:close()
		run(1)
		for _, late in { 0.05, 0.12, 0.2 } do
			party("Moth")
			run(late)
			page:open()
			run(2)
			local now = rect(ask)
			expect(
				math.abs(now[1] - there[1]) < 2 and math.abs(now[2] - there[2]) < 2,
				"%s opened %.2f s after an invitation: it lies at %d, %d and belongs at %d, %d",
				name,
				late,
				now[1],
				now[2],
				there[1],
				there[2]
			)
			party("")
			page:close()
			run(1)
		end
	end
end

party("Moth")
run(1)
gun()
run(1)
if expect(note.Enabled and ask.Visible, "both are there") then
	expect(apart(rect(note.Scaled.Go), rect(ask)), "the note comes second and lies on the invitation")
	SHOT("note_second")
end
run(5)
party("")
run(1)
if PHONE then
	gun()
	run(0.6)
	party("Moth")
	run(1)
	if expect(note.Enabled and ask.Visible, "both are there, the other way round") then
		expect(apart(rect(note.Scaled.Go), rect(ask)), "the invitation comes second and lies on the note")
		SHOT("invitation_second")
	end
	run(5)
	hear("BadgeEarned", { ids = { "FirstLight" }, before = false })
	run(1.5)
	party("", "Moth")
	run(1)
	if expect(badge.Enabled and card.Scaled.Notice.Visible, "a badge and a line of the party are there") then
		expect(apart(rect(badge.Scaled.Badge), rect(card.Scaled.Notice)), "the line lies on the badge")
		SHOT("line_and_badge")
	end
end
