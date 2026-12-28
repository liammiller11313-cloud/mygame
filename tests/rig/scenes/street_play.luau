--[[
	street_play — THE STREET with the device's own hands: in from the menu's row, along all thirty lamps, a gift taken,
	one paid for, one that cannot be, an answer that never comes, codes, MISSIONS, and out again by every way there is.
	Run with boot=0.
]]
local B = loadchunk(readfile(CFG.here .. "/street_base.luau"), "=street_base")()
boot()
Registry, PA = require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
-- Nine lamps, the first six gifts taken: 7, 8 and 9 hang there.
B.watts, B.taken, B.bought, B.scrip = 640, 0, 0, 90
B.lit = B.Season.litBy(B.watts)
for lamp = 1, B.lit - 3 do
	B.taken = B.Season.with(B.taken, lamp)
end
B.begin()
local page, press, find = B.page, B.press, B.find
local lit = B.lit
local touch = not DEVICE.pad and DEVICE.touch
local function back()
	key(if DEVICE.pad then Enum.KeyCode.ButtonB else Enum.KeyCode.Backspace)
	run(0.4)
end
local function word(index: number): string
	local tape = B.acts()[index]
	return if tape then B.word(tape) else "-"
end
local function card(): (string, string)
	local under = B.gui().Scaled.Card.Sheet
	return under.Lamp.Text, under.Name.Text
end

-- ── the row ─────────────────────────────────────────────────────────────────
local entry = B.menu:spot("Season")[1]
expect(entry ~= nil and B.menu:spot("Codes")[1] == nil, "THE STREET stands in the row and CODES does not")
expect(entry:FindFirstChild("Label", true).Text == "THE STREET", "by its name")
expect(
	entry:FindFirstChild("Line", true).Text == "3  GIFTS  WAITING",
	"and says what waits: %s",
	entry:FindFirstChild("Line", true).Text
)
expect(page:hasNews(), "that is news")
press(entry)
run(4)
expect(page:isOpen() and B.gui().Enabled, "a press opens it")
local lamp, name = card()
expect(lamp == "LAMP " .. lit, "on the newest gift: %s, %s", lamp, name)
expect(word(1) == "TAKE IT", "with one thing to do: %s", word(1))

-- ── taking one ──────────────────────────────────────────────────────────────
press(B.acts()[1])
run(0.8)
local n, sent = B.sentOf("TakeGift")
expect(n == 1 and sent[1] == lit and sent[2] == nil, "the server hears the lamp and nothing else")
expect(B.Season.has(B.taken, lit), "it is taken")
expect(word(1) ~= "TAKE IT", "and not there twice: %s", word(1))
expect(page:line() == "2  GIFTS  WAITING", "two are left: %s", page:line())
local tapes = B.acts()
expect(B.word(tapes[#tapes]) == "NEXT GIFT", "the way to the next is beside it")
press(tapes[#tapes])
run(0.8)
expect(card() == "LAMP " .. (lit - 2), "and leads there: %s", (card()))

-- ── an answer that never comes, one that says no, and one that came late ────
B.deaf = true
press(B.acts()[1])
expect(word(1) == "ONE MOMENT", "it waits for the server: %s", word(1))
table.clear(B.log)
press(B.acts()[1])
expect(B.sentOf("TakeGift") == 0, "a second press meanwhile sends nothing")
run(6.5)
expect(word(1) == "TAKE IT", "and lets go: %s", word(1))
B.deaf = false
hear("GiftTaken", { lamp = lit - 2, more = false, ok = false, reason = "PLEASE WAIT A MOMENT" })
run(0.3)
expect(
	find("Card").Sheet.About.Text == "Please wait a moment",
	"a no is said: %s",
	find("Card").Sheet.About.Text
)
-- What no server sends breaks nothing.
for _, odd in { {}, { lamp = 99, ok = true }, { lamp = "9", ok = true }, { lamp = 0.5, ok = true } } do
	hear("GiftTaken", odd)
end
hear("GiftTaken", nil)
hear("GiftTaken", "x")
run(0.3)
press(B.acts()[1])
run(0.8)
expect(B.Season.has(B.taken, lit - 2), "then it is taken after all")

-- ── the second row ──────────────────────────────────────────────────────────
B.scrip = 90
B.sync()
page:open(4) -- a color for 40
run(0.8)
press(B.paper(4, true))
expect(word(1) == "\u{25C8} 40", "the second paper has its price: %s", word(1))
press(B.acts()[1])
run(0.8)
expect(B.sentOf("BuyGift") == 1 and B.scrip == 50, "it is paid for once")
expect(word(1) == "WEAR IT", "and can be worn from here: %s", word(1))
table.clear(B.log)
press(B.acts()[1])
n, sent = B.sentOf("WearLook")
expect(n == 1 and sent[1] == "Color" and sent[2] == "ColorHoney", "the server is asked to put it on")
expect(word(1) == "WORN", "and the card says so: %s", word(1))
me:SetAttribute(PA.WornColor, "ColorHoney")
run(4.5)
expect(word(1) == "WORN", "also once the server has: %s", word(1))
page:open(6) -- a light for 60
run(0.8)
press(B.paper(6, true))
table.clear(B.log)
press(B.acts()[1])
run(0.4)
expect(B.sentOf("BuyGift") == 0, "what one cannot pay is not asked for")
expect(
	string.find(find("Card").Sheet.About.Text, "10 scrip short", 1, true) ~= nil,
	"and says how much is missing: %s",
	find("Card").Sheet.About.Text
)

-- ── a lamp that is not lit ──────────────────────────────────────────────────
page:open(lit + 3)
run(0.8)
expect(word(1) == string.format("LAMP %d FIRST", lit + 3), "which lamp comes first: %s", word(1))
table.clear(B.log)
press(B.acts()[1])
expect(B.sentOf("TakeGift") == 0, "and nothing is sent")

-- ── from one end to the other ───────────────────────────────────────────────
page:open(1)
run(1)
local list = find("Street")
if DEVICE.pad then
	-- With the stick, paper by paper.
	press(B.paper(1))
	back()
	page:open(1)
	run(1)
	local selected = game:GetService("GuiService")
	for _ = 1, 33 do
		pad(Enum.KeyCode.DPadRight)
		run(0.1)
	end
	run(0.6)
	expect(card() == "LAMP 30", "the D-pad gets to the last lamp: %s", (card()))
	expect(
		selected.SelectedObject ~= nil and selected.SelectedObject:IsDescendantOf(B.gui()),
		"and the light is still on the page"
	)
	SHOT("stick")
	for _, target in { find("Act1"), find("Code"), find("Back") } do
		local steps = walk(target)
		expect(steps ~= nil, "%s can be walked to", target.Name)
	end
elseif touch then
	local x, y, w, h = absolute(list)
	for _ = 1, 16 do
		drag({ x + w * 0.75, y + h * (if h > w then 0.51 else 0.62) }, -w * 0.6, 0, 0.12)
		run(0.1)
	end
	run(0.5)
	expect(B.paper(30) ~= nil, "a finger pushes the street to its end")
	press(B.paper(30))
	expect(card() == "LAMP 30", "and the last lamp can be pressed: %s", (card()))
else
	for _ = 1, 8 do
		press(find("After"))
		run(0.5)
	end
	expect(B.paper(30) ~= nil, "the arrow gets to the end of it")
	press(B.paper(30))
	expect(card() == "LAMP 30", "and the last lamp can be pressed: %s", (card()))
end
run(0.5)
expect(find("Mount") ~= nil, "both gifts of the last lamp are on the card: %s", select(2, card()))
SHOT("last")

-- Every paper on the way, whole and large enough: four lamps on each time, which is less than one sees at once.
local small, looked = 0, {}
for at = 0, 30, 3 do
	at = math.max(at, 1)
	page:open(at)
	run(0.6)
	local lx, _, lw = absolute(list)
	for lamp = math.max(at - 2, 1), math.min(at + 2, 30) do
		for _, more in { false, true } do
			local paper = B.paper(lamp, more)
			if paper then
				local x, y, w, h = absolute(paper)
				if x > math.max(lx, DEVICE.left) - 2 and x + w < lx + lw + 2 then
					looked[lamp] = true
					if w < 42 or h < 42 or y < 0 then
						small += 1
						fail("the paper of lamp %d: %.0f, %.0f, %.0f x %.0f", lamp, x, y, w, h)
					end
				end
			end
		end
	end
	for _, each in spills(B.gui()) do
		small += 1
		fail("lamp %d: a word runs out: %s", at, tostring(each.text or each))
	end
end
for lamp = 1, 30 do
	if not looked[lamp] then
		small += 1
		fail("lamp %d is never seen whole", lamp)
	end
end
expect(small == 0, "all of them can be read and pressed")

-- ── codes ───────────────────────────────────────────────────────────────────
press(find("Code"))
run(0.8)
local codes = Registry.find("CodesController")
expect(codes:isOpen() and page:isOpen(), "codes open over the page")
SHOT("codes")
local field = playerGui.FL_Codes_Panel:FindFirstChild("Input", true)
tap(field)
type_("WALLY")
press(playerGui.FL_Codes_Panel:FindFirstChild("Redeem", true))
expect(B.sentOf("RedeemCode") == 1, "one can be typed in there")
-- Out as one goes: the first press may only be for the box one was typing in.
for _ = 1, 2 do
	if codes:isOpen() and not touch then
		back()
	end
end
if codes:isOpen() then
	press(playerGui.FL_Codes_Panel:FindFirstChild("Close", true))
end
run(0.6)
expect(page:isOpen(), "and leaving them leads back to the street")

-- ── out ─────────────────────────────────────────────────────────────────────
press(find("Back"))
expect(not page:isOpen() and not B.gui().Enabled, "BACK leaves")
if not touch then
	page:open()
	run(0.5)
	back()
	expect(not page:isOpen(), "so does the key")
end
expect(B.menu:page() == "Root", "to the menu: %s", tostring(B.menu:page()))
press(B.menu:spot("Season")[1])
run(0.5)
expect(page:isOpen(), "it opens again")
-- A round that starts for this player.
me:SetAttribute(PA.State, "Alive")
workspace:SetAttribute(require(moduleAt("shared/Net/Attributes")).Game.RoundState, "InProgress")
run(0.6)
expect(not page:isOpen(), "a round takes it down")
