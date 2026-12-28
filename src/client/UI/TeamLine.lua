--!strict
--[[
	TeamLine — what a Classic team did together, in one line under the table of the results:

	    THE TEAM: 812 KILLS · 6 SAVES · 2 OF 3 JOBS

	The table is about who did what, and a round is held by all of them. The numbers are the sums of the very rows that
	stand above, so nobody can catch the two disagreeing, and the jobs are what the server says of them (JobService,
	RoundEnded.jobs), absent when the radio asked for nothing.

	Words only. UI/ResultsReveal draws the line, where its table leaves room for one: never on a phone.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClassicConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.ClassicConfig)

local TeamLine = {}

local function whole(value: any): number
	return if typeof(value) == "number" and value == value then math.max(math.floor(value), 0) else 0
end

local function commas(value: number): string
	local text = string.format("%d", value)
	while true do
		local longer, found = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		if found == 0 then
			return text
		end
		text = longer
	end
end

local function counted(value: number, one: string, many: string): string
	return commas(value) .. " " .. (if value == 1 then one else many)
end

-- Nil for anything but a Classic round of two or more.
function TeamLine.words(payload: any): string?
	if typeof(payload) ~= "table" or typeof(payload.scores) ~= "table" then
		return nil
	end
	if not ClassicConfig.Enabled or not ClassicConfig.isClassic() then
		return nil
	end
	local names, kills, saves = 0, 0, 0
	for _, row in payload.scores do
		if typeof(row) == "table" then
			names += 1
			kills += whole(row.kills)
			saves += whole(row.saves)
		end
	end
	if names < 2 then
		return nil
	end
	local line = "THE TEAM: " .. counted(kills, "KILL", "KILLS") .. " · " .. counted(saves, "SAVE", "SAVES")
	local jobs = payload.jobs
	if typeof(jobs) == "table" and whole(jobs.asked) > 0 then
		local asked = whole(jobs.asked)
		line ..= string.format(
			" · %d OF %d %s",
			math.min(whole(jobs.done), asked),
			asked,
			if asked == 1 then "JOB" else "JOBS"
		)
	end
	return line
end

return TeamLine
