--[[
	hardpage_kit — what the scenes about HOW HARD IS TONIGHT? have in common: a lobby that counts down to a round
	with a map that has been chosen, other people in it, and the server's word on the vote. Loaded by them:

		local H = loadchunk(readfile(CFG.here .. "/hardpage_kit.luau"), "=hardpage_kit")()
]]

local H = {}

local GA = require(moduleAt("shared/Net/Attributes")).Game
H.GA = GA
H.config = require(moduleAt("shared/Config/HardnessConfig"))
H.map = "Zombieville"
H.mode = "Classic"

-- Names as they come: short, long, with a mark in front, and one in another alphabet's width.
local NAMES =
	{ "Bea", "xX_NightCrawler_Xx", "Marcus", "The_Real_MaximilianIII", "Jo", "WWWWWWWWWWWWWWWWWWWW", "Ada" }
H.people = {}

function H.now(): number
	return workspace:GetServerTimeNow()
end

-- So many in the server, this player among them.
function H.crowd(count: number)
	for i = #H.people + 1, count - 1 do
		local name = NAMES[(i - 1) % #NAMES + 1]
		H.people[i] = E.addPlayer("Guest" .. i, 2000 + i * 7, name)
		H.people[i]:SetAttribute(PA.LeftMatch, false)
	end
	run(0.1)
end

function H.lobby(seconds: number, extra)
	local payload = {
		mode = H.mode,
		countdown = seconds,
		endsAt = if seconds > 0 then H.now() + seconds else 0,
		players = #H.people + 1,
		starring = { { me.UserId, me.DisplayName } },
		maxPlayers = 8,
		canStart = seconds > 0,
		awaitingChoice = false,
		inProgress = false,
		waveIndex = 0,
		joinable = true,
		pickedBy = me.Name,
	}
	for key, value in extra or {} do
		payload[key] = value
	end
	hear("LobbyStateChanged", payload)
end

H.votes = {} :: { any }

--[[ The server's whole word, as Round/DifficultyVoteService sends it. `votes` is a list of { userId, id }. ]]
function H.say(votes, extra)
	if votes then
		H.votes = votes
	end
	local list = {}
	for _, each in H.votes do
		table.insert(list, { userId = each[1], id = each[2] })
	end
	local count = #H.people + 1
	local payload = { open = true, endsAt = H.ends, votes = list, voters = count, alone = count == 1 }
	for key, value in extra or {} do
		payload[key] = value
	end
	hear("DifficultyVoteState", payload)
end

function H.ask(seconds: number?, votes)
	H.ends = H.now() + (seconds or H.config.Vote.Seconds)
	H.say(votes or {})
end

function H.win(id: string)
	H.say(nil, { open = false, endsAt = 0, winner = id })
end

function H.page()
	return Registry.find("DifficultyPage")
end

function H.screen()
	return playerGui:FindFirstChild("FL_Difficulty")
end

function H.sheet(id: string)
	return H.screen():FindFirstChild(id, true)
end

function H.hit(id: string)
	return H.sheet(id):FindFirstChild("Hit")
end

function H.text(id: string, name: string): string
	return H.sheet(id):FindFirstChild(name, true).Text
end

-- What was sent under this name, newest last.
function H.sentAs(name: string)
	local out = {}
	for _, each in sent do
		if each.name == name then
			table.insert(out, each.args[1])
		end
	end
	return out
end

function H.round(state: string)
	workspace:SetAttribute(GA.RoundState, state)
	step(2)
end

return H
