--[[
	award_card — the card after a round, with THE LONG NIGHT and without: which words it says where, that the lamp goes on
	after the XP has counted, that all of it leaves when the card always left, and that without a season it is the card
	it was.
]]
local K = loadchunk(readfile(CFG.here .. "/award_kit.luau"), "=award_kit")()
local Menu = menu()
local card = K.card()
local award = playerGui.FL_Award
local tag, row = card:FindFirstChild("Season"), card:FindFirstChild("SeasonLine")
workspace:SetAttribute(K.GA.CurrentMap, "Zombieville")
workspace:SetAttribute(K.GA.RoundState, "InProgress")
me:SetAttribute(PA.State, "Healthy")
Menu:close()
run(0.5)

local function text(name: string, under): string
	return (under or card):FindFirstChild(name, true).Text
end
local function untilUp(): number
	local from = os.clock()
	for _ = 1, 200 do
		if card.Visible then
			break
		end
		run(0.05)
	end
	expect(card.Visible, "the card comes")
	return os.clock() - from
end
-- How long it stood, from the end of the round.
local function untilGone(since: number): number
	for _ = 1, 300 do
		if not card.Visible then
			break
		end
		run(0.05)
	end
	return os.clock() - since
end
local function anyLamp(): string?
	for _, each in award:GetDescendants() do
		if
			each:IsA("TextLabel")
			and (string.find(each.Text, "LAMP", 1, true) or string.find(each.Text, "WATT", 1, true))
		then
			local at, shown = each, true
			while at and at:IsA("GuiObject") do
				shown = shown and at.Visible
				at = at.Parent
			end
			if shown then
				return each.Text
			end
		end
	end
	return nil
end

-- ── no season ───────────────────────────────────────────────────────────────
K.season(nil)
local began = os.clock()
K.finish({ levels = 1, bonuses = { { id = "firstwin", xp = 500 } } })
untilUp()
run(2.8)
expect(anyLamp() == nil, "without a season not a word: %s", tostring(anyLamp()))
expect(not tag.Visible and not row.Visible, "and nothing beside it")
local plain = untilGone(began)
K.again(Menu)

-- A stamp is told in any case.
K.finish({ outcome = "Victory", mode = "Campaign", watts = 0, stamps = { "Clean" } })
untilUp()
run(0.6)
if DEVICE.h < 480 then
	expect(
		text("Detail") == "STAMP · NEVER DOWN",
		"a phone says the stamp while it counts: %s",
		text("Detail")
	)
end
run(2)
if DEVICE.h >= 480 then
	expect(text("Extras") == "STAMP · NEVER DOWN", "a stamp without a season: %s", text("Extras"))
end
expect(anyLamp() == nil and not tag.Visible and not row.Visible, "and still no lamp")
untilGone(os.clock())
K.again(Menu)

-- ── a season ────────────────────────────────────────────────────────────────
K.season(812)
began = os.clock()
K.finish({
	levels = 1,
	watts = 157,
	before = 655,
	stamps = { "Clean" },
	bonuses = { { id = "firstwin", xp = 500 } },
})
untilUp()
run(0.3)
expect(anyLamp() == nil, "nothing of it before the XP has counted: %s", tostring(anyLamp()))
run(2.5)
local on = if tag.Visible then tag else row
expect(on.Visible, "it is there")
local said = if on == tag
	then text("Watts", tag) .. " / " .. text("Lamp", tag) .. " / " .. text("Stamp", tag)
	else text("Word", row)
if on == tag then
	expect(said == "+157 WATTS / LAMPS 10 AND 11 ARE LIT / STAMP · NEVER DOWN", "the scrap: %s", said)
	expect(not string.find(text("Extras"), "STAMP", 1, true), "the stamp is said once: %s", text("Extras"))
else
	expect(string.find(said, "LAMPS 10 AND 11", 1, true) ~= nil, "the line: %s", said)
end
local glow = on:FindFirstChild("Glow", true)
expect(glow.BackgroundTransparency < 0.95, "the lamp is lit")
expect(
	card.AbsolutePosition.Y + card.AbsoluteSize.Y >= tag.AbsolutePosition.Y + tag.AbsoluteSize.Y - 6
		or on ~= tag,
	"the scrap ends where the card ends"
)
checkGlass(award, "award")
for _, each in spills(award) do
	expect(
		false,
		"%s runs over: %s",
		tostring(each.object or each.name or each),
		tostring(each.text or each.why)
	)
end
SHOT("season")
local with = untilGone(began)
expect(
	with <= plain + 0.3 and with <= 7.8,
	"it leaves before the vote, as it always did (%.2f and %.2f)",
	with,
	plain
)
expect(not tag.Visible and not row.Visible, "and takes it along")
K.again(Menu)

-- ── nothing lit, all lit, one lamp ──────────────────────────────────────────
for _, each in
	{
		{ watts = 20, before = 700, says = "MORE FOR LAMP" },
		{ watts = 100, before = 3850, says = "ALL 30 LAMPS ARE LIT" },
		{ watts = 60, before = 0, says = "LAMPS 2 AND 3" },
		{ watts = 90, before = 60, says = "LAMP 4" },
	}
do
	K.finish({ watts = each.watts, before = each.before, outcome = "TeamWipe", wave = 5 })
	untilUp()
	run(2.6)
	local words = if tag.Visible then text("Lamp", tag) else text("Word", row)
	expect(tag.Visible or row.Visible, "it is there with %d", each.watts)
	if tag.Visible or each.watts ~= 100 then
		expect(
			string.find(words, each.says, 1, true) ~= nil,
			"%d on %d says %s",
			each.watts,
			each.before,
			words
		)
	end
	checkGlass(award, "award")
	for _, spill in spills(award) do
		expect(
			false,
			"%s runs over: %s",
			tostring(spill.object or spill.name or spill),
			tostring(spill.text or spill.why)
		)
	end
	untilGone(os.clock())
	K.again(Menu)
end

-- ── Wally's dare, two stamps, a team's poster ───────────────────────────────
K.finish({
	outcome = "Victory",
	mode = "Campaign",
	watts = 207,
	before = 600,
	stamps = { "Out" },
	dare = true,
	mates = { "NightOwl_77", "Dana_R" },
	bonuses = { { id = "firstwin", xp = 500 }, { id = "wally", xp = 150 }, { id = "together", xp = 150 } },
	campaign = { towersLit = 3, towersTotal = 3, wave = 17, escaped = { me.Name, "NightOwl_77", "Dana_R" } },
})
untilUp()
run(2.8)
expect(row.Visible and not tag.Visible, "a poster has it on the card")
if DEVICE.h >= 480 then
	expect(
		string.find(text("Extras"), "ESCAPED", 1, true) or string.find(text("Extras"), "STAMP", 1, true),
		"with the stamp among the named XP: %s",
		text("Extras")
	)
end
checkGlass(award, "award")
for _, spill in spills(award) do
	expect(
		false,
		"%s runs over: %s",
		tostring(spill.object or spill.name or spill),
		tostring(spill.text or spill.why)
	)
end
SHOT("poster")
untilGone(os.clock())
K.again(Menu)

-- ── what a client may never fall over ───────────────────────────────────────
for _, odd in
	{
		{ watts = "a lot" },
		{ watts = -5 },
		{ watts = 0 / 0 },
		{ stamps = { "Nobody", 5 } },
		{ watts = 30, before = 9e9, after = 1 },
	}
do
	hear("ProgressionAwarded", {
		kind = "Round",
		xp = 300,
		scrip = 0,
		levels = 0,
		level = 24,
		quests = {},
		weekly = {},
		bonuses = {},
		season = odd,
	})
	run(3)
end
hear("ProgressionAwarded", { kind = "Login", streak = 12, scrip = 15, dollars = 300 })
run(1)
expect(not tag.Visible and not row.Visible, "a login card has nothing of it")

-- ── Reduce Motion ───────────────────────────────────────────────────────────
Registry.find("SettingsController"):set("reduceMotion", true)
run(2)
K.finish({ watts = 157, before = 655, levels = 1 })
untilUp()
run(1)
expect(tag.Visible or row.Visible, "with Reduce Motion it is there")
local steady = (if tag.Visible then tag else row):FindFirstChild("Glow", true)
expect(steady.BackgroundTransparency < 0.95, "and the lamp is lit from the start")
untilGone(os.clock())
expect(not tag.Visible and not row.Visible, "and goes with the card")
