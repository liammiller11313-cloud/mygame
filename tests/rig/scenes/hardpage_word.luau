--[[
	hardpage_word — how hard tonight is, on the screens that were there before: the prepare minute, the pause sheet, the
	results with what it paid, the card with the round's XP, and tonight's sheet with a round running. Not a word of it in
	VERSUS and EVERY MAN, and MEDIUM only where somebody looks for it.
]]
local H = loadchunk(readfile(CFG.here .. "/hardpage_kit.luau"), "=hardpage_kit")()
local GA = H.GA
local Menu = menu()

local function sheetText(): string
	return playerGui.FL_MainMenu:FindFirstChild("Lobby", true):FindFirstChild("Mode", true).Text
end
local function begin(mode: string, hardness: string, campaign: boolean?)
	workspace:SetAttribute(GA.CurrentMap, H.map)
	workspace:SetAttribute(GA.Mode, mode)
	workspace:SetAttribute(GA.Difficulty, hardness)
	me:SetAttribute(PA.State, "Healthy")
	me:SetAttribute(PA.LeftMatch, false)
	workspace:SetAttribute(GA.WavePhase, "Prep")
	workspace:SetAttribute(GA.WaveIndex, 0)
	workspace:SetAttribute(GA.WaveEndsAt, H.now() + 30)
	workspace:SetAttribute(GA.RoundEndsAt, H.now() + 900)
	workspace:SetAttribute(GA.RoundState, "Starting")
	H.mode = mode
	H.lobby(0, { inProgress = true })
	run(1)
end
local pause = Registry.find("PauseController")
local function resume(): string
	pause:open()
	run(0.6)
	local text = playerGui.FL_Pause:FindFirstChild("Resume", true):FindFirstChild("Line").Text
	SHOT(
		"pause_"
			.. tostring(workspace:GetAttribute(GA.Mode))
			.. "_"
			.. tostring(workspace:GetAttribute(GA.Difficulty))
	)
	pause:close()
	run(0.3)
	return text
end
local function wave(): string
	return playerGui.FL_Wave:FindFirstChild("Wave", true).Text
end

-- ── the round, and the pause sheet in it ────────────────────────────────────
begin("Classic", "Hard")
expect(string.find(wave(), "HARD", 1, true) ~= nil, "the prepare minute says HARD (%s)", wave())
SHOT("prepare")
expect(resume() == "Back to it. Tonight is HARD.", "the pause sheet too")
expect(
	sheetText() == "CLASSIC · HARD",
	"and tonight's sheet, for whoever looks in from the menu (%s)",
	sheetText()
)
begin("Classic", "Medium")
expect(string.find(wave(), "MEDIUM", 1, true) == nil, "MEDIUM is not announced (%s)", wave())
expect(sheetText() == "CLASSIC", "nor on the sheet (%s)", sheetText())
expect(resume() == "Back to it. Tonight is MEDIUM.", "but in the pause sheet")
begin("Versus", "Medium")
expect(resume() == "Back to it.", "nothing in VERSUS")
expect(sheetText() == "VERSUS", "nowhere in it (%s)", sheetText())
begin("Campaign", "Devil")
expect(string.find(wave(), "DEVIL", 1, true) ~= nil, "in Campaign as well (%s)", wave())

-- ── the results ─────────────────────────────────────────────────────────────
local gui = playerGui.FL_MainMenu
local function finish(outcome: string, night, extra, late: boolean?, mode: string?)
	workspace:SetAttribute(GA.Mode, mode or "Classic")
	workspace:SetAttribute(GA.WavePhase, "Over")
	workspace:SetAttribute(GA.RoundEndsAt, 0)
	workspace:SetAttribute(GA.RoundState, outcome)
	local scores = {
		[me.Name] = {
			state = "Healthy",
			alive = true,
			incaps = 0,
			kills = 143,
			headshots = 31,
			revives = 2,
			damage = 9000,
		},
	}
	local over = { outcome = outcome, waveReached = 15, elapsed = 912, scores = scores }
	for key, value in extra or {} do
		over[key] = value
	end
	local pay = {
		kills = 1240,
		bonus = 2860,
		waves = 15,
		victory = outcome == "Victory",
		total = 4100,
		balance = 16500,
		night = night,
	}
	if not late then
		hear("RoundPayout", pay)
	end
	hear("RoundEnded", over)
	if late then
		run(0.4)
		hear("RoundPayout", pay)
	end
	hear("ProgressionAwarded", {
		kind = "Round",
		xp = 1450,
		scrip = 45,
		levels = 1,
		level = 24,
		quests = {},
		weekly = {},
		bonuses = { { id = "firstWin", xp = 500 } },
		night = if night then { hardness = night.hardness, extra = 240, scrip = night.scrip } else nil,
	})
	run(6)
end
-- The headline, and on a phone the beginning of the line under it.
local phone = DEVICE.h < 480
local function outcomeText(): string
	local results = gui:FindFirstChild("Results", true)
	local text, under =
		results:FindFirstChild("Outcome", true).Text, results:FindFirstChild("Verdict", true).Text
	local on = string.match(under, "^(ON %u+)%.")
	expect(phone or on == nil, "only a phone needs the line under it (%s)", under)
	return if on then text .. " " .. on else text
end
local function lineText(): string
	return gui:FindFirstChild("Results", true):FindFirstChild("PayoutLine", true).Text
end
local function away()
	H.round("Lobby")
	Menu:open()
	run(1)
	workspace:SetAttribute(GA.RoundState, "InProgress")
	me:SetAttribute(PA.State, "Healthy")
	Menu:close()
	run(0.5)
end
workspace:SetAttribute(GA.RoundState, "InProgress")
Menu:close()
run(0.5)
finish("Victory", { hardness = "Hard", extra = 953, scrip = 15 })
expect(outcomeText() == "SURVIVED ON HARD", "the outcome says it (%s)", outcomeText())
expect(
	string.find(lineText(), "HARD +$953, +15 SCRIP", 1, true) ~= nil,
	"and the money (%s)",
	(string.gsub(lineText(), "\n", " / "))
)
SHOT("results")
away()
finish("Victory", { hardness = "Devil", extra = 0, scrip = 0 }, nil, true)
expect(outcomeText() == "SURVIVED ON DEVIL", "money that comes late (%s)", outcomeText())
expect(string.find(lineText(), "DEVIL", 1, true) == nil, "and nothing extra for one who was dead")
SHOT("results_late")
away()
finish("Victory", { hardness = "Easy", extra = -400, scrip = 0 })
expect(
	string.find(lineText(), "EASY -$400", 1, true) ~= nil,
	"EASY says what it took (%s)",
	(string.gsub(lineText(), "\n", " / "))
)
away()
finish("Victory", { hardness = "Medium", extra = 0, scrip = 0 })
expect(outcomeText() == "SURVIVED", "MEDIUM is quiet (%s)", outcomeText())
away()
finish("TeamWipe", { hardness = "Hard", extra = 0, scrip = 0 })
expect(outcomeText() == "WIPED OUT", "nobody survived (%s)", outcomeText())
away()
finish("Victory", nil, nil, nil, "Versus")
expect(outcomeText() == "SURVIVED", "nothing where the server says nothing (%s)", outcomeText())
away()
-- A Campaign's poster.
finish(
	"Victory",
	{ hardness = "Devil", extra = 2210, scrip = 40 },
	{ campaign = { towersLit = 3, towersTotal = 3, wave = 17, escaped = { me.Name } } },
	nil,
	"Campaign"
)
expect(string.find(outcomeText(), " ON DEVIL", 1, true) ~= nil, "ESCAPED ON DEVIL (%s)", outcomeText())
SHOT("results_campaign")

-- ── the film before a Campaign round ────────────────────────────────────────
away()
workspace:SetAttribute(GA.Mode, "Campaign")
workspace:SetAttribute(GA.Difficulty, "Devil")
workspace:SetAttribute(GA.RoundState, "Starting")
me:SetAttribute(PA.Intro, "Round")
workspace:SetAttribute(GA.IntroAt, H.now())
run(2)
local film = playerGui:FindFirstChild("FL_Intro")
if expect(film ~= nil, "the film is on") then
	expect(
		film:FindFirstChild("Place", true).Text == "ZOMBIEVILLE · DEVIL",
		"its title says it (%s)",
		film:FindFirstChild("Place", true).Text
	)
end
