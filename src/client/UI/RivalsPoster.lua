--!nonstrict
--[[
	RivalsPoster — what the end of EVERY MAN FOR THEMSELVES says on the results screen.

	The poster is MainMenuController's and ResultsReveal's, as after every round. This only
	has the words: your place in place of SURVIVED, who won, how often you killed another
	player, and the rows in the order everybody finished in, with their place where the others
	have STANDING and DIED. REVIVES has nothing to count here, so that column is PLAYER KILLS.

	`beaten` is not how many players somebody finished ahead of: everybody has three lives, and
	each one taken counts. BEAT 4 PLAYERS stood under 2ND OF 4.

	The zombies stay where they are after every round, in KILLS: they are not said twice.

	Everything comes from RoundEnded's `everyman` (Round/EveryManService's verdict):
	{ winner, winnerName, elapsed, places = { { userId, name, display, place, beaten, kills, left } } }.
	A plain module, called through MainMenuController, which is short of locals.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local COLOR = UITheme.Color

export type Row = { place: number, word: string, beaten: number, kills: number, left: boolean }

local RivalsPoster = {}

-- 1ST, 2ND, 3RD, 4TH.
function RivalsPoster.ordinal(place: number): string
	local tail = "TH"
	if place % 100 < 11 or place % 100 > 13 then
		tail = ({ "ST", "ND", "RD" })[place % 10] or "TH"
	end
	return place .. tail
end

--[[ How everybody finished, by username, which is what the scoreboard's rows go by. nil after a
     round of any other mode. ]]
function RivalsPoster.rows(verdict: any): { [string]: Row }?
	if typeof(verdict) ~= "table" or typeof(verdict.places) ~= "table" then
		return nil
	end
	local rows = {}
	for _, entry in verdict.places do
		if typeof(entry) == "table" and typeof(entry.name) == "string" then
			local place = math.max(math.floor(tonumber(entry.place) or 1), 1)
			rows[entry.name] = {
				place = place,
				word = RivalsPoster.ordinal(place),
				beaten = math.max(math.floor(tonumber(entry.beaten) or 0), 0),
				kills = math.max(math.floor(tonumber(entry.kills) or 0), 0),
				left = entry.left == true,
			}
		end
	end
	return rows
end

--[[ The words over the rows, and the column that changes its name; every round, for the poster
     is built once and used again. True if this player won. `labels` is the poster's. ]]
function RivalsPoster.write(verdict: any, labels: any): boolean
	local column = labels.header and labels.header:FindFirstChild("revives")
	local rows = RivalsPoster.rows(verdict)
	if column then
		column.Text = if rows then "PLAYER KILLS" else "REVIVES"
	end
	local people = labels.header and labels.header:FindFirstChild("Name")
	if people then
		people.Text = labels.tracked(if rows or labels.sides then "PLAYERS" else "SURVIVORS")
	end
	if not rows then
		return false
	end
	local me = Players.LocalPlayer
	local won = verdict.winner == me.UserId
	local mine = rows[me.Name]
	local count = #verdict.places

	labels.outcome.Text = if won
		then "YOU WON"
		elseif mine then string.format("%s OF %d", mine.word, count)
		else "IT IS OVER"
	labels.outcome.TextColor3 = COLOR.TextPrimary
	local name = string.upper(tostring(verdict.winnerName or ""))
	labels.verdict.Text = if won
		then "THE LAST ONE STANDING."
		elseif name ~= "" then name .. " WAS THE LAST ONE STANDING."
		else "NOBODY IS LEFT STANDING."
	labels.verdict.TextColor3 = if won then COLOR.AccentBright else COLOR.TextSecondary
	-- Somebody who watched has killed nobody, and no line about it.
	labels.wave.Text = if not mine
		then ""
		elseif mine.beaten == 1 then "1 PLAYER KILL"
		else string.format("%d PLAYER KILLS", mine.beaten)
	return won
end

return RivalsPoster
