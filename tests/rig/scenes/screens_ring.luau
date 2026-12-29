--[[
	screens_ring — the owner's buttons and page with a controller alone (pcpad, boot=0): everything there is to press can be
	walked to, and the ring is never on nothing nor on something that cannot be seen: after a question, an answer, a
	page that comes anew, a row that goes, CLOSE and B.
]]

if not DEVICE.pad then
	return
end
local Config = require(moduleAt("shared/Config/GameConfig"))
me._p.UserId = Config.Owners[1]
me._p.Name, me.DisplayName = "spacecase201", "spacecase201"
boot()
Registry = require(moduleAt("shared/Util/Registry"))
Attributes = require(moduleAt("shared/Net/Attributes"))
PA = Attributes.Player
local KEY = Enum.KeyCode
local GuiService = game:GetService("GuiService")
menu({ rounds = 30 })
local List, Page = Registry.find("PlayerListController"), Registry.find("BouncerPage")
local people = {}
for i = 1, 9 do
	table.insert(people, E.addPlayer("Person_" .. i, 5000 + i, "Person_" .. i))
end
run(0.5)

local function ring(tag: string, of: any): any
	local on = GuiService.SelectedObject
	if expect(on ~= nil, "%s: the ring is on nothing", tag) then
		expect(ui.shown(on), "%s: the ring is on something nobody sees (%s)", tag, on and pathOf(on))
		if of then
			expect(on:IsDescendantOf(of), "%s: the ring is somewhere else (%s)", tag, on and pathOf(on))
		end
	end
	return on
end
local function reach(gui, tag: string)
	for _, each in buttons(gui) do
		if each.object.Selectable or each.object:IsA("TextBox") then
			expect(walk(each.object) ~= nil, "%s: the D-pad does not lead to %s", tag, pathOf(each.object))
		else
			expect(
				each.object.Name == "Panel" or each.object.Name == "Scrim" or not each.object:IsA("GuiButton"),
				"%s: a controller cannot stand on %s",
				tag,
				pathOf(each.object)
			)
		end
	end
end

List:open()
run(0.6)
local screen = gui("FL_PlayerList")
local list = screen:FindFirstChild("List", true)
ring("the list", screen)
reach(screen, "the list")
local function row(n: number): any
	for _, each in list:GetChildren() do
		if
			each.Name == "Row"
			and string.find(
				string.upper(each:FindFirstChild("Name", true).ContentText),
				"PERSON_" .. n,
				1,
				true
			)
		then
			return each
		end
	end
	return nil
end
GuiService.SelectedObject = row(4).Press
pad(KEY.ButtonA)
run(0.8)
ring("a row is open", row(4))
reach(screen, "a row is open")
local strip = row(4).Bouncer
GuiService.SelectedObject = strip.Bounce2
pad(KEY.ButtonA)
run(0.1)
ring("asked", strip)
run(0.7)
expect(ring("for how long", strip) == strip.Bounce4, "it is on NO")
reach(screen, "for how long")
pad(KEY.ButtonB)
run(0.5)
ring("B", screen)
expect(List:isOpen(), "B shuts the row first")
-- One is removed, and the row goes from under the ring.
GuiService.SelectedObject = row(5).Press
pad(KEY.ButtonA)
run(0.8)
strip = row(5).Bouncer
GuiService.SelectedObject = strip.Bounce1
pad(KEY.ButtonA)
run(0.8)
GuiService.SelectedObject = strip.Bounce1
pad(KEY.ButtonA)
run(0.3)
-- (ONE MOMENT stands there now, and no button. Roblox may take the ring away with the last of them.)
GuiService.SelectedObject = nil
hear(
	"BouncerNews",
	{ kind = "Done", what = "Remove", id = 5005, ok = true, line = "PERSON_5 IS OUT OF THIS SERVER." }
)
local gone = people[5]
gone.Parent = nil
E.emit(E.service("Players"), "PlayerRemoving", gone)
gone:Destroy()
run(0.8)
ring("they are gone", screen)
-- Somebody whose row has the ring leaves, with another row open.
GuiService.SelectedObject = row(6).Press
pad(KEY.ButtonA)
run(0.8)
GuiService.SelectedObject = row(7).Press
gone = people[7]
gone.Parent = nil
E.emit(E.service("Players"), "PlayerRemoving", gone)
gone:Destroy()
run(0.5)
ring("whoever it stood on has left", screen)
GuiService.SelectedObject = row(6).Press
pad(KEY.ButtonA)
run(0.5)
ring("and the row is shut", screen)
SHOT("list")

-- ── the page ──
GuiService.SelectedObject = screen:FindFirstChild("Panel", true).Bouncer
pad(KEY.ButtonA)
run(0.6)
local mine = gui("FL_BouncerPage")
expect(Page:isOpen(), "A opens the page")
ring("the page", mine)
local function page(n: number)
	local left, bans = {}, {}
	for i = 1, n do
		table.insert(left, { id = 6000 + i, name = "Gone_" .. i, display = "Gone_" .. i, ago = i * 60 })
		table.insert(bans, { id = 7000 + i, name = "Ban_" .. i, display = "Ban_" .. i, ends = -1 })
	end
	hear("BouncerNews", { kind = "Page", left = left, bans = bans })
	run(0.4)
end
page(3)
reach(mine, "the page")
local function press(name: string): any
	for _, each in mine:FindFirstChild("List", true):GetChildren() do
		if each.Name == "Row" and each:FindFirstChild("Name").Text == name then
			return each
		end
	end
	return nil
end
GuiService.SelectedObject = press("GONE_2").Press
pad(KEY.ButtonA)
run(0.8)
ring("a row of it is open", press("GONE_2"))
reach(mine, "a row of it is open")
page(4)
ring("the page came anew under it", mine)
strip = press("GONE_2").Bouncer
GuiService.SelectedObject = strip.Bounce2
pad(KEY.ButtonA)
run(0.8)
expect(ring("for how long", strip) == strip.Bounce4, "it is on NO")
page(5)
expect(ring("for how long, and a page has come", strip) == strip.Bounce4, "it is still on NO")
GuiService.SelectedObject = strip.Bounce1
pad(KEY.ButtonA)
run(0.8)
GuiService.SelectedObject = strip.Bounce1
pad(KEY.ButtonA)
run(0.2)
GuiService.SelectedObject = nil
hear(
	"BouncerNews",
	{ kind = "Done", what = "Ban", id = 6002, ok = false, line = "NO ANSWER CAME. TRY AGAIN." }
)
run(0.5)
ring("nothing came of it", mine)
page(1)
ring("a short page", mine)
SHOT("page")
pad(KEY.ButtonB)
run(0.6)
if Page:isOpen() then
	pad(KEY.ButtonB)
	run(0.6)
end
expect(not Page:isOpen() and List:isOpen(), "B leads back to the names")
ring("back at the names", screen)
pad(KEY.ButtonB)
run(0.6)
expect(not List:isOpen(), "and out of them")
ring("back in the menu", gui("FL_MainMenu"))
