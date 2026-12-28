--[[
	fix_sides — what the end of a VERSUS half says to each side, between the halves and after the second one: whoever
	played the infected and put the light out has won that half and does not read WIPED OUT in red, whoever they did not
	get reads that, the survivors' words stay, and who won the match by points is on the last poster, where the caption
	that says it cannot be seen. That poster stays longer than others, the table under it is of PLAYERS, and whoever has
	won the half hears the music of a round that was won.
]]
local W = game:GetService("Workspace")
local GA = Attributes.Game
local COLOR = require(moduleAt("shared/Config/UITheme")).Color

menu()
round({ wave = 5, mode = "Versus", mates = 3 })

local function row(infected: boolean, kills: number)
	return {
		kills = kills,
		revives = 0,
		headshots = 0,
		downs = 0,
		deaths = 0,
		damageTaken = 0,
		alive = false,
		state = if infected then "Spectating" else "Incapacitated",
		infected = if infected then true else nil,
	}
end

local function label(name: string)
	for _, object in playerGui:GetDescendants() do
		if object.Name == name and object:IsA("TextLabel") and object:FindFirstAncestor("Results") then
			return object
		end
	end
	return nil
end

local function plain(text: string): string
	return (string.gsub(text, "<[^>]+>", ""))
end

-- A half as the server ends it: the poster, then the sides change, then the match's word.
local function half(infected: boolean, won: boolean, last: any, wave: number?)
	W:SetAttribute(GA.Mode, "Versus")
	me:SetAttribute(PA.VersusRole, if infected then "Infected" else "Survivor")
	me:SetAttribute(PA.State, if infected then "Spectating" else "Healthy")
	W:SetAttribute(GA.RoundState, "InProgress")
	hear("RoundStateChanged", { state = "InProgress", payload = {} })
	run(1)
	local outcome = if won then "Victory" else "TeamWipe"
	W:SetAttribute(GA.RoundState, outcome)
	hear("RoundEnded", {
		outcome = outcome,
		waveReached = wave or 5,
		elapsed = 312,
		extracted = {},
		extraction = false,
		halfTime = last == nil,
		scores = {
			[me.Name] = row(infected, if infected then 0 else 31),
			NightOwl_77 = row(infected, 0),
			BrickLayer = row(not infected, 22),
			Moth = row(not infected, 40),
		},
	})
	if last == nil then
		me:SetAttribute(PA.VersusRole, if infected then "Survivor" else "Infected")
	else
		hear("Subtitle", { speaker = "", text = "MATCH", duration = 6, match = last })
	end
	hear("RoundPayout", { total = 1206, kills = 0, bonus = 1206, balance = 4192 })
	run(6)
end

-- What the table is of, and what plays: "Victory" or "Defeat".
local function also(tag: string, people: string, cue: string)
	local head = label("Outcome"):FindFirstAncestor("Results"):FindFirstChild("Header", true)
	local word = string.gsub(head:FindFirstChild("Name").Text, "%A", "")
	expect(word == people, "%s: the table is of %s, not %s", tag, word, people)
	local plays = Registry.find("MusicController"):getCue()
	expect(plays == cue, "%s: the music is %s, not %s", tag, plays, cue)
end

local function says(tag: string, outcome: string, verdict: string, red: boolean, more: string)
	local word, line, reached, time = label("Outcome"), label("Verdict"), label("Wave"), label("Time")
	expect(word.Text == outcome, "%s: %s", tag, word.Text)
	expect(line.Text == verdict, "%s: %s", tag, line.Text)
	expect(
		(word.TextColor3 == COLOR.Danger) == red,
		"%s: %s is %sred",
		tag,
		word.Text,
		if red then "not " else ""
	)
	local facts = plain(reached.Text) .. " " .. time.Text
	expect(string.find(facts, more, 1, true) ~= nil, "%s: %s in '%s'", tag, more, facts)
	for _, each in spills(word:FindFirstAncestorWhichIsA("ScreenGui")) do
		expect(false, "%s: '%s' runs over its box: %.0f in %.0f", tag, each.text, each.wide, each.room)
	end
	local x, _, w = absolute(word)
	expect(x + math.min(word.TextBounds.X, w) <= DEVICE.w, "%s: %s is on the glass", tag, word.Text)
	SHOT(string.gsub(tag, " ", "_"))
end

half(true, false, nil)
says("infected won half", "YOU GOT THEM", "THE HORDE TOOK THEM ON WAVE 5.", false, "THEY LASTED   5:12")
also("infected won half", "PLAYERS", "Victory")
half(false, false, nil)
says("survivor lost half", "WIPED OUT", "THE LIGHT WENT OUT ON WAVE 5.", true, "TIME SURVIVED   5:12")
also("survivor lost half", "PLAYERS", "Defeat")
half(true, true, nil, 15)
says("infected lost half", "THEY HELD OUT", "15 WAVES, AND THEY ARE STILL BREATHING.", true, "THEY LASTED")
also("infected lost half", "PLAYERS", "Defeat")
half(false, true, nil, 15)
expect(label("Outcome").Text == "SURVIVED", "who held out: %s", label("Outcome").Text)
also("who held out", "PLAYERS", "Victory")
half(true, false, nil, 0)
says("infected won early", "YOU GOT THEM", "THE HORDE TOOK THEM BEFORE THE FIRST WAVE.", false, "NO WAVES")

half(true, false, { won = false, mine = 1204, theirs = 12368 })
says(
	"infected won half and lost match",
	"YOU GOT THEM",
	"THE HORDE TOOK THEM ON WAVE 5.",
	false,
	"MATCH LOST   1,204 TO 12,368"
)
half(false, false, { won = true, mine = 2368, theirs = 1204 })
says(
	"survivor lost half and won match",
	"WIPED OUT",
	"THE LIGHT WENT OUT ON WAVE 5.",
	true,
	"MATCH WON   2,368 TO 1,204"
)
half(false, false, { mine = 900, theirs = 900 })
says("drawn", "WIPED OUT", "THE LIGHT WENT OUT ON WAVE 5.", true, "MATCH DRAWN   900 EACH")
-- What is no number, and a caption that is not about a match, break nothing.
for _, odd in { "x", { won = true, mine = 0 / 0, theirs = {} }, 7 } do
	half(true, false, odd)
end

-- And the round after it has a poster of its own again.
W:SetAttribute(GA.Mode, "Classic")
me:SetAttribute(PA.VersusRole, nil)
me:SetAttribute(PA.State, "Healthy")
W:SetAttribute(GA.RoundState, "InProgress")
hear("RoundStateChanged", { state = "InProgress", payload = {} })
run(1)
W:SetAttribute(GA.RoundState, "TeamWipe")
hear("RoundEnded", {
	outcome = "TeamWipe",
	waveReached = 4,
	elapsed = 100,
	extracted = {},
	extraction = false,
	scores = { [me.Name] = row(false, 3) },
})
run(6)
says("classic after it", "WIPED OUT", "THE LIGHT WENT OUT ON WAVE 4.", true, "REACHED   WAVE 4 OF 15")
also("classic after it", "SURVIVORS", "Defeat")
