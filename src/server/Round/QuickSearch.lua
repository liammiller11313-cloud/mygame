--!strict
--[[
	QuickSearch — of the servers in the browser, which one somebody who is looking for
	other players should go to, if any.

	Two people press QUICK MATCH on two empty servers in the same second. Each finds
	nobody, each is listed as waiting, and each looks again and sees the other. If both
	went they would swap places, and swap again, for ever. So any two servers where
	people wait are ranked, by everybody the same way, and only the one on the worse of
	the two moves.

	Pure: no services and no state, so that it can be tested by itself. The page is
	whatever MatchmakingService read, and it decides what a server is joinable for.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)

local EVERYMAN = GameModeConfig.Modes.EveryMan

export type Entry = {
	jobId: string,
	mode: string,
	state: string,
	players: number,
	waveIndex: number?,
}

local QuickSearch = {}

local function inLobby(entry: Entry): boolean
	return entry.state == Enums.RoundState.Lobby or entry.state == Enums.RoundState.Starting
end

--[[ Whether the people on that server may be looking for somebody themselves: a lobby of
     EVERY MAN FOR THEMSELVES is what a search is listed as. Nobody in any other lobby or
     round is on the way anywhere, so going there can never be a swap. ]]
function QuickSearch.waits(entry: Entry): boolean
	return entry.mode == EVERYMAN and inLobby(entry)
end

-- The better of two listed servers: more people, then the smaller jobId.
function QuickSearch.better(a: Entry, b: Entry): boolean
	if a.players ~= b.players then
		return a.players > b.players
	end
	return a.jobId < b.jobId
end

-- What to try first: a round that has not begun, then the fuller one, then the mode that needs people most.
function QuickSearch.sooner(a: Entry, b: Entry): boolean
	if inLobby(a) ~= inLobby(b) then
		return inLobby(a)
	end
	if a.players == b.players and (a.mode == EVERYMAN) ~= (b.mode == EVERYMAN) then
		return a.mode == EVERYMAN
	end
	return QuickSearch.better(a, b)
end

--[[ Where to go from here: the first of the page that would take somebody (`canJoin`), in the
     mode `only` if one is given. nil means stay.

     `own` is this server's own entry while somebody waits on it, as the others read it, and
     nil while nobody does. Then nobody can be on the way here, and anything will do. ]]
function QuickSearch.pick(page: { Entry }, own: Entry?, only: string?, canJoin: (Entry) -> boolean): Entry?
	local best: Entry? = nil
	for _, entry in page do
		if (only == nil or entry.mode == only) and canJoin(entry) then
			local theyCome = own ~= nil
				and QuickSearch.waits(own)
				and QuickSearch.waits(entry)
				and not QuickSearch.better(entry, own)
			if not theyCome and (best == nil or QuickSearch.sooner(entry, best)) then
				best = entry
			end
		end
	end
	return best
end

return QuickSearch
