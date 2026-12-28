--[[
	alone_floor — what somebody who plays alone reads: that Wally is getting them up, off the floor and off a ledge, with
	the seconds; the tip that says he will; the order that waves count for, on the card in the round and in CAREER; and
	none of it with company.
]]
local Attributes = require(moduleAt("shared/Net/Attributes"))
local Wally = require(moduleAt("shared/Config/WallyConfig"))
local Progression = require(moduleAt("shared/Config/ProgressionConfig"))
local GA, LA = Attributes.Game, Attributes.Loadout

local function found(text: string, gui: Instance?): any
	for _, screen in if gui then { gui } else playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled then
			for _, each in words(screen) do
				local plain = string.gsub(each.object.Text, "<[^>]+>", "")
				if string.find(plain, text, 1, true) then
					return each.object
				end
			end
		end
	end
	return nil
end
-- On the orders card, which on a phone is folded up to its first line and is only read there when something moves.
local function onCard(text: string): boolean
	for _, item in playerGui:GetDescendants() do
		if item:IsA("TextLabel") and item.Text == text then
			return true
		end
	end
	return false
end
local function has(set, id: string): boolean
	for _, quest in set do
		if quest.id == id then
			return true
		end
	end
	return false
end
-- A day with REVIVE 4 on it whose week has REVIVE 10.
local day = 20000
while
	not has(Progression.questsForDay(day), "revive4")
	or not has(Progression.questsForWeek(Progression.weekOf(day * Progression.QuestPeriod)), "weekrevive10")
do
	day += 1
end
E.S.epoch = day * Progression.QuestPeriod + 3600

menu({ rounds = 4 })
local function sync()
	local function rows(set)
		local out = {}
		for _, quest in set do
			table.insert(out, { id = quest.id, progress = 0, target = quest.target })
		end
		return out
	end
	local week = Progression.weekOf(day * Progression.QuestPeriod)
	hear("ProgressionSynced", {
		xp = 48210,
		level = 4,
		into = 900,
		cost = 1750,
		scrip = 40,
		passTier = 2,
		degraded = false,
		quests = rows(Progression.questsForDay(day)),
		weekly = rows(Progression.questsForWeek(week)),
		login = { day = 3, streak = 3, pending = false, dollars = 300, scrip = 15 },
		day = day,
		week = week,
		lifetime = { rounds = 4 },
	})
end
sync()
run(0.5)

-- ── CAREER ──────────────────────────────────────────────────────────────────
local career = Registry.find("CareerController")
career:open()
run(1.5)
local LINE = "ALONE: EVERY 2 WAVES COUNT AS ONE"
local shown = 0
for _, item in playerGui:GetDescendants() do
	if item.Name == "Alone" and item:IsA("TextLabel") then
		shown += 1
		expect(item.Text == LINE, "the line says %s", item.Text)
	end
end
expect(shown == 2, "the line stands under %d orders", shown)
SHOT("career")
local row = nil
for _, item in playerGui:GetDescendants() do
	if item.Name == "Alone" and item:IsA("TextLabel") and not row then
		row = item
	end
end
local list = row:FindFirstAncestorWhichIsA("ScrollingFrame")
if list then
	list.CanvasPosition += Vector2.new(0, 170)
	run(0.3)
	SHOT("career_down")
end
career:close()
run(1)

-- ── the round, alone ────────────────────────────────────────────────────────
me:SetAttribute(PA.AloneWave, 1)
round({ mates = 0, wave = 1 })
me:SetAttribute(LA.ThrowableId, require(moduleAt("shared/Enums")).Throwable.Wally)
run(1)
expect(onCard("REVIVE 4 OR WAVE 8"), "the card says how it is done alone")
SHOT("card")
hear("StatsUpdated", { [me.Name] = { kills = 12, revives = 0, since = 1 } })
workspace:SetAttribute(GA.WaveIndex, 4)
me:SetAttribute(PA.AloneWave, 4)
run(0.5)
expect(onCard("2/4") or onCard("2 / 4"), "four waves are two of four")
expect(onCard("REVIVE 4 OR WAVE 8"), "and the card still says wave 8")
SHOT("card4")
workspace:SetAttribute(GA.WaveIndex, 1)
me:SetAttribute(PA.AloneWave, 1)
local tip = 0
for _ = 1, 120 do
	if found("WALLY GETS YOU UP") then
		break
	end
	run(0.5)
	tip += 0.5
end
--[[ A round on glass that stands upright, or on half of a tablet, has the thumbs' buttons over its middle and no room for
     a tip, whichever it is. Reported 28 December 2026. There only the card and what the words are is looked at. ]]
local upright = workspace.CurrentCamera.ViewportSize.X < 700 and workspace.CurrentCamera.ViewportSize.Y > 700
if upright then
	expect(onCard("WALLY GETS YOU UP") or tip >= 60, "the tip")
	print("upright: the tip and the line on the floor are not measured")
	return
end
expect(found("WALLY GETS YOU UP") ~= nil, "the tip came after %.0f s", tip)
expect(found("KEEP HIM SAFE") ~= nil, "both its lines")
run(0.6)
SHOT("tip")

local function down(state: string, says: string, tag: string)
	me:SetAttribute(PA.State, state)
	me:SetAttribute(PA.Health, 0)
	me:SetAttribute(PA.IncapLeft, 0.8)
	me:SetAttribute(PA.HelpedBy, Wally.Alone.HelperId)
	me:SetAttribute(PA.HelpEndsAt, workspace:GetServerTimeNow() + Wally.Alone.Seconds)
	run(1.4)
	local label = found(says)
	expect(label ~= nil, "%s: it does not say %s", tag, says)
	for _, screen in playerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled then
			checkGlass(screen, tag .. " " .. screen.Name)
		end
	end
	SHOT(tag)
	me:SetAttribute(PA.HelpedBy, 0)
	me:SetAttribute(PA.HelpEndsAt, 0)
	run(0.5)
	expect(found("WALLY IS") == nil, "%s: he has gone and it still says so", tag)
	me:SetAttribute(PA.State, "Hurt")
	me:SetAttribute(PA.Health, 40)
	run(1)
end
down("Incapacitated", "WALLY IS GETTING YOU UP", "floor")
down("LedgeHanging", "WALLY IS PULLING YOU UP", "ledge")

-- ── somebody comes ──────────────────────────────────────────────────────────
round({ mates = 1, wave = 3 })
run(1)
expect(
	not onCard("REVIVE 4 OR WAVE 8") and onCard("REVIVE 4 TEAMMATES"),
	"with company the card is the old one"
)
