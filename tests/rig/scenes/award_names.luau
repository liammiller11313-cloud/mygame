--[[
	award_names — the season's three names in the callsign's place wherever one is shown: over a head, in WHO IS HERE, in
	RANKS and on the menu's nameplate, next to the old ones and the titles. And its five name colors, on every card.

	Whoever wears a name keeps it when the season is over, so none of this asks whether there is one.
]]
local NameCard = require(moduleAt("client/UI/NameCard"))
local Look = require(moduleAt("shared/Config/LookConfig"))
local ServiceTag = require(moduleAt("client/UI/ServiceTag"))
local GA = Attributes.Game
local Menu = menu()

local WHO = {
	{ "NameNightOwl", "NIGHT OWL", "ColorHoney" },
	{ "NameLastAwake", "LAST ONE AWAKE", "ColorSignPink" },
	{ "NameKeepsLights", "KEEPS THE LIGHTS ON", "ColorStorm" },
	{ "", "", "ColorGreenLight" },
	{ "NobodyKnowsThis", "", "ColorMoonlight" },
}
local NAMES = { "xX_SurvivorKing_99Xx", "Marcus", "Zoe", "LampLighter", "Bill" }
local others = {}
for index, each in WHO do
	local who = E.addPlayer("user_" .. index, 2000 + index, NAMES[index])
	who:SetAttribute(PA.Level, index * 19)
	who:SetAttribute(PA.Callsign, each[1])
	who:SetAttribute(PA.WornColor, each[3])
	who:SetAttribute(PA.State, "Healthy")
	who:SetAttribute(PA.RoundKills, 90 - index)
	if index == 3 then
		who:SetAttribute(PA.Idle, true)
	end
	others[index] = who
	local tag = ServiceTag.read(who)
	expect(tag.title == each[2], "%s is read as '%s'", each[1], tag.title)
end
me:SetAttribute(PA.Callsign, "NameKeepsLights")
me:SetAttribute(PA.WornColor, "ColorHoney")
run(1)

local function clean(root, where: string)
	for _, spill in spills(root) do
		-- (The menu's own words are the menu's: only what stands where a callsign does is asked about there.)
		if where == "menu" and not string.find(spill.text, "KEEPS", 1, true) then
			continue
		end
		expect(false, "%s: %s", where, tostring(spill.text or spill))
	end
end
local function find(root, text: string)
	for _, each in root:GetDescendants() do
		if each:IsA("TextLabel") and string.find(each.ContentText, text, 1, true) and each.Visible then
			return each
		end
	end
	return nil
end

-- ── the menu ────────────────────────────────────────────────────────────────
expect(find(gui("FL_MainMenu"), "KEEPS THE LIGHTS ON") ~= nil, "the menu's plate says it")
clean(gui("FL_MainMenu"), "menu")

-- ── WHO IS HERE ─────────────────────────────────────────────────────────────
local List = Registry.find("PlayerListController")
List:open()
run(1)
local screen = gui("FL_PlayerList")
local roomy = false
for index, each in WHO do
	if each[2] ~= "" then
		local label = find(screen, each[2])
		roomy = roomy or label ~= nil
	end
end
if DEVICE.w >= 900 then
	expect(roomy, "the list says them")
end
clean(screen, "list")
checkGlass(screen, "list")
SHOT("list")
if roomy then
	others[1]:SetAttribute(PA.Callsign, "")
	run(0.3)
	expect(find(screen, "NIGHT OWL") == nil, "taken off, it goes at once")
	others[1]:SetAttribute(PA.Callsign, "NameNightOwl")
	run(0.3)
	expect(find(screen, "NIGHT OWL") ~= nil, "and comes back")
end
List:close()
run(0.5)

-- ── RANKS ───────────────────────────────────────────────────────────────────
local Ranks = Registry.find("LeaderboardController")
workspace:SetAttribute(GA.RoundState, "InProgress")
Ranks:open()
run(1.5)
local ranks = gui("FL_Leaderboard") or gui("FL_Leaderboards")
expect(ranks ~= nil, "RANKS is there")
if ranks then
	SHOT("ranks")
	clean(ranks, "ranks")
end
Ranks:close()
run(0.5)

-- ── the five colors, on every card ──────────────────────────────────────────
local function channel(v: number): number
	return if v <= 0.03928 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4
end
local function light(c: Color3): number
	return 0.2126 * channel(c.R) + 0.7152 * channel(c.G) + 0.0722 * channel(c.B)
end
local sheet = newInstance("ScreenGui", "Colors", playerGui)
sheet.IgnoreGuiInset = true
sheet.DisplayOrder = 500
local back = newInstance("Frame", "Back", sheet)
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.fromRGB(26, 24, 20)
local cards = { "" }
for _, look in Look.byKind("Card") do
	table.insert(cards, look.id)
end
local five, least = {}, math.huge
for _, look in Look.byKind("Color") do
	if look.season then
		table.insert(five, look)
	end
end
expect(#five == 5, "five colors (%d)", #five)
local size = math.min(200, (DEVICE.w - 60) / 5 - 6)
for row, id in cards do
	for column, look in five do
		local card = NameCard.new(back, size)
		card:show({ name = look.name, level = 24, card = id, color = look.color })
		card.root.Position = UDim2.fromOffset(20 + (column - 1) * (size + 6), 6 + (row - 1) * (size / 4 + 4))
		local a, b = light(card.name.TextColor3), light(card.ground)
		local seen = (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
		least = math.min(least, seen)
		expect(seen >= 4.4, "%s on %s reads %.1f to 1", look.id, id, seen)
	end
end
print(string.format("least contrast of a name: %.1f to 1", least))
run(0.4)
SHOT("colors")
sheet:Destroy()

-- ── over a head ─────────────────────────────────────────────────────────────
Menu:close()
me:SetAttribute(PA.State, "Healthy")
run(1)
local seen = 0
for _, each in playerGui:GetDescendants() do
	if each:IsA("BillboardGui") and string.find(each.Name, "Nametag", 1, true) then
		local title = each:FindFirstChild("Title", true)
		if title and title.Text ~= "" then
			seen += 1
			local wide = game:GetService("TextService")
				:GetTextSize(title.ContentText, title.TextSize, title.Font, Vector2.new(2000, 100)).X
			expect(
				wide <= title.Size.X.Offset,
				"%s is %d wide over a head of %d",
				title.ContentText,
				wide,
				title.Size.X.Offset
			)
		end
	end
end
expect(seen == 3, "three of them have their name over their head (%d)", seen)
