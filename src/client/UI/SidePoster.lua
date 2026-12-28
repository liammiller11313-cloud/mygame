--!nonstrict
--[[
	SidePoster — what the end of a VERSUS half says to somebody who played it as the infected.

	The poster is MainMenuController's, and its words are the survivors': WIPED OUT in red, THE
	LIGHT WENT OUT ON WAVE 5. That half was won by whoever put it out, and they read that they had
	lost it; and SURVIVED, STILL BREATHING when nobody they were after was dead. This has their
	words for both, on the poster between the halves and on the one after the second.

	Whose they are is on their row of RoundEnded's `scores` (`infected`), as the server had it when
	the half ended. The sides change with the same half, so the attribute that says it now may
	already say the next one.

	That is about the half and not about the match: whoever puts the light out in the second one can
	have lost by points, and whoever reads WIPED OUT can have won. The server says that a moment
	later (VersusService), in a caption, and the captions are under this poster: so it is written
	where REACHED WAVE 5 OF 15 stood, for both sides (`match`).
	A plain module, called through MainMenuController, which is short of locals.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local UITheme = require(Shared.Config.UITheme)

local COLOR = UITheme.Color

local SidePoster = {}

--[[ The words, for one of the infected: true when they won the half and false when they lost it.
     Nil for everybody else, whose words stay as they are. `labels` is the poster's. ]]
function SidePoster.write(payload: any, labels: any, wave: number, waves: number, clock: string): boolean?
	local scores = if typeof(payload) == "table" then payload.scores else nil
	local mine = if typeof(scores) == "table" then scores[Players.LocalPlayer.Name] else nil
	if typeof(mine) ~= "table" or mine.infected ~= true then
		return nil
	end
	local won = payload.outcome ~= Enums.RoundState.Victory
	labels.outcome.Text = if won then "YOU GOT THEM" else "THEY HELD OUT"
	labels.outcome.TextColor3 = if won then COLOR.TextPrimary else COLOR.Danger
	labels.verdict.Text = if not won
		then string.format("%d WAVES, AND THEY ARE STILL BREATHING.", waves)
		elseif wave <= 0 then "THE HORDE TOOK THEM BEFORE THE FIRST WAVE."
		else string.format("THE HORDE TOOK THEM ON WAVE %d.", wave)
	labels.verdict.TextColor3 = if won then COLOR.AccentBright else COLOR.TextSecondary
	labels.time.Text = string.format("THEY LASTED   %s", clock)
	return won
end

-- 12,345. Points come as whole numbers, and what is none counts as 0.
local function points(value: any): string
	local number = tonumber(value)
	local text = string.format("%d", if number and number > 0 and number < 1e9 then number else 0)
	return (string.gsub(string.reverse(string.gsub(string.reverse(text), "(%d%d%d)", "%1,")), "^,", ""))
end

--[[ MATCH WON   2,368 TO 1,204, or nil where there is no match to speak of. In the poster's bright
     orange for whoever won, and never in red: the headline may be that already. ]]
function SidePoster.match(match: any): string?
	if typeof(match) ~= "table" then
		return nil
	end
	local mine, theirs = points(match.mine), points(match.theirs)
	if match.won == nil then
		return string.format("MATCH DRAWN   %s EACH", mine)
	end
	return string.format(
		'<font color="#%s">MATCH %s</font>   %s TO %s',
		(if match.won then COLOR.AccentBright else COLOR.TextPrimary):ToHex(),
		if match.won then "WON" else "LOST",
		mine,
		theirs
	)
end

return SidePoster
