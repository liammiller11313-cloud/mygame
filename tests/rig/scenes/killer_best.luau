--[[
	killer_best: YOUR BEST and NEW BEST on the results poster, on every screen: where each is said, where nothing is,
	that the line runs into nothing beside it, and the one stamp a new one is heard with.
]]

menu()
round({ wave = 9, mates = 2 })

local Workspace = game:GetService("Workspace")
local GA = Attributes.Game
local career = Registry.find("ProgressionController")
local menuOf = Registry.find("MainMenuController")
local UiSound = require(moduleAt("client/UI/UiSound"))
local STAMP = require(moduleAt("shared/Config/AudioConfig")).UI.Stamp
local stamps = 0
do
	local play = UiSound.play
	UiSound.play = function(cue, ...)
		stamps += if cue == STAMP then 1 else 0
		return play(cue, ...)
	end
end

local function lifetime(row)
	hear("ProgressionSynced", {
		xp = 100,
		level = 9,
		into = 10,
		cost = 200,
		scrip = 5,
		passTier = 1,
		degraded = row.degraded == true,
		quests = {},
		weekly = {},
		login = { day = 1, streak = 1, pending = false, dollars = 0, scrip = 0 },
		day = 20000,
		week = 2850,
		lifetime = row,
	})
	run(0.1)
end

local function score(state: string, kills: number)
	return {
		kills = kills,
		revives = 1,
		headshots = 4,
		downs = 1,
		deaths = 1,
		shots = 60,
		hits = 40,
		damageTaken = 220,
		damageDealt = 5000,
		alive = state == "Healthy",
		state = state,
	}
end

local function results(changes)
	local payload = {
		outcome = "TeamWipe",
		waveReached = 9,
		elapsed = 640,
		scores = {
			[me.Name] = score("Dead", 87),
			NightOwl_77 = score("Dead", 64),
			BrickLayer = score("Incapacitated", 41),
		},
		extracted = {},
		extraction = false,
	}
	for name, value in changes or {} do
		payload[name] = value
	end
	stamps = 0
	-- From a round to its poster, whatever the one before left.
	Workspace:SetAttribute(GA.RoundState, "InProgress")
	hear("RoundStateChanged", { state = "InProgress", payload = {} })
	run(0.5)
	Workspace:SetAttribute(GA.RoundState, payload.outcome)
	hear("RoundEnded", payload)
	hear("RoundPayout", { total = 1240, kills = 640, bonus = 600, balance = 13640 })
end

local function find(name: string)
	for _, object in playerGui:GetDescendants() do
		if object.Name == name and object:IsA("TextLabel") and object:FindFirstAncestor("Results") then
			return object
		end
	end
	return nil
end

-- Every word on the poster beside every other: nothing over anything.
local function clean(tag: string, about)
	local gui = about:FindFirstAncestorWhichIsA("ScreenGui")
	for _, each in spills(gui) do
		if each.object == about then
			expect(false, "%s: '%s' runs over its box: %.0f in %.0f", tag, about.Text, each.wide, each.room)
		end
	end
	local mine
	local others = {}
	for _, each in words(gui) do
		if each.set and each.rect then
			local box = each.item.box
			local ax, ay = each.object.TextXAlignment.Name, each.object.TextYAlignment.Name
			local x = box.inX
				+ (box.inW - each.set.width)
					* (if ax == "Left" then 0 elseif ax == "Right" then 1 else 0.5)
			local y = box.inY
				+ (box.inH - each.set.height)
					* (if ay == "Top" then 0 elseif ay == "Bottom" then 1 else 0.5)
			local rect = { x, y, x + each.set.width, y + each.set.height, each.object }
			if each.object == about then
				mine = rect
			else
				table.insert(others, rect)
			end
		end
	end
	expect(mine ~= nil, "%s: the line is on the glass", tag)
	for _, other in if mine then others else {} do
		local wide = math.min(mine[3], other[3]) - math.max(mine[1], other[1])
		local high = math.min(mine[4], other[4]) - math.max(mine[2], other[2])
		expect(
			not (wide > 1 and high > 3),
			"%s: '%s' lies on '%s' by %.0f x %.0f",
			tag,
			about.Text,
			other[5].Text,
			wide,
			high
		)
	end
end

local function shown(object): boolean
	return object ~= nil and object.Visible and object.TextTransparency < 0.5
end

--[[ `want` is "new", "old" or nil. ]]
local function look(tag: string, want: string?, words_: string?)
	local best, wave = find("Best"), find("Wave")
	local compact = menuOf and wave.TextScaled
	if want == nil then
		expect(not shown(best), "%s: no line about a best (%s)", tag, if best then best.Text else "none")
		expect(not string.find(wave.Text, "BEST"), "%s: nor in what was reached (%s)", tag, wave.Text)
	elseif compact then
		expect(not shown(best), "%s: a phone has no line of its own for it", tag)
		expect(
			(string.find(wave.Text, "NEW BEST") ~= nil) == (want == "new"),
			"%s: %s in what was reached (%s)",
			tag,
			want,
			wave.Text
		)
		clean(tag, wave)
	else
		expect(shown(best) and best.Text == words_, "%s: it says %s (%s)", tag, words_ or "", best.Text)
		clean(tag, best)
	end
	SHOT(string.gsub(tag, " ", "_"))
end

lifetime({ rounds = 12, bestWave = 11 })
results()
run(6)
look("not beaten", "old", "YOUR BEST   WAVE 11")
local plain = stamps

lifetime({ rounds = 12, bestWave = 6 })
results()
run(6)
look("beaten", "new", "NEW BEST   WAVE 9")
local still = CFG.extra.reduced == "1"
expect(
	stamps == plain + (if still then 0 else 1),
	"one stamp more, and none under Reduce Motion (%d after %d)",
	stamps,
	plain
)

-- What the server has written down comes while the poster is up, and changes nothing on it.
lifetime({ rounds = 13, bestWave = 9 })
run(1)
look("beaten and synced", "new", "NEW BEST   WAVE 9")

-- A press shows everything at once, and nothing of it is heard.
lifetime({ rounds = 12, bestWave = 6 })
results()
run(0.6)
menuOf = Registry.find("MainMenuController")
do
	local w, h = ui.viewport()
	if DEVICE.pad then
		key(Enum.KeyCode.ButtonA)
	else
		input.down(w / 2, h * 0.45)
		run(0.07)
		input.up()
	end
end
run(0.3)
expect(stamps == 0, "a press past it is silent (%d)", stamps)
look("skipped", "new", "NEW BEST   WAVE 9")

results({ outcome = "Victory", waveReached = 15, extraction = true, extracted = { me.Name } })
run(6)
look("held out", "new", "NEW BEST   WAVE 15")

lifetime({ rounds = 0, bestWave = 0 })
results()
run(6)
look("first round", nil)

lifetime({ rounds = 3, bestWave = 6, degraded = true })
results()
run(6)
look("record not read", nil)

lifetime({ rounds = 12, bestWave = 6 })
results({ scores = { [me.Name] = score("Spectating", 0), NightOwl_77 = score("Dead", 64) } })
run(6)
look("only watched", nil)

results({ waveReached = 0 })
run(6)
look("no wave", nil)

-- What is no number is no best.
for _, odd in { 0 / 0, math.huge, "x", -4 } do
	lifetime({ rounds = 12, bestWave = odd })
	results()
	run(3)
	look("odd record " .. string.gsub(tostring(odd), "%p", ""), nil)
end

Workspace:SetAttribute(GA.Mode, "Versus")
lifetime({ rounds = 12, bestWave = 6, bestCampaignWave = 3 })
results()
run(6)
look("versus", nil)

Workspace:SetAttribute(GA.Mode, "Campaign")
local campaign = { towersLit = 2, towersTotal = 3, wave = 17, escaped = {}, finaleWave = 0 }
local alone = { [me.Name] = score("Dead", 87) }
results({ campaign = campaign, scores = alone })
run(6)
look("campaign alone", "new", "NEW BEST   WAVE 17")
lifetime({ rounds = 12, bestWave = 6, bestCampaignWave = 21 })
results({ campaign = campaign, scores = alone })
run(6)
look("campaign not beaten", "old", "YOUR BEST   WAVE 21")
-- Before that count was kept.
lifetime({ rounds = 12, bestWave = 6 })
results({ campaign = campaign, scores = alone })
run(6)
look("campaign no count", nil)
lifetime({ rounds = 12, bestWave = 6, bestCampaignWave = 3 })
results({ campaign = campaign })
run(6)
expect(
	menuOf ~= nil and not shown(find("Best")),
	"a team's Campaign has its own poster, and no line about a best"
)
SHOT("campaign_team")

-- And after one of those the table has it again.
Workspace:SetAttribute(GA.Mode, "Classic")
results()
run(6)
look("classic again", "new", "NEW BEST   WAVE 9")
