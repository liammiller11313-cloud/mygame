--[[
	first_vote — the vote for the map of somebody new who is alone (GameModeConfig.FirstRound.Vote), on the glass: ten
	seconds beside the fuse. When a friend comes the number goes up to what a team's vote would have left, the fuse grows
	with it, nothing says DECIDED, and both burn down from there. One that was settled first stays as short as it was made.
]]

menu({ rounds = 0 })
local Vote = Registry.find("MapVoteController")
local function now(): number
	return workspace:GetServerTimeNow()
end
local function lobby(ends: number, players: number)
	hear("LobbyStateChanged", {
		mode = "Campaign",
		countdown = math.ceil(ends - now()),
		endsAt = ends,
		players = players,
		starring = { { me.UserId, me.DisplayName } },
		maxPlayers = 8,
		canStart = true,
		awaitingChoice = false,
		inProgress = false,
		waveIndex = 0,
		joinable = false,
		pickedBy = me.Name,
	})
end
local screen = playerGui.FL_MapVote
local function seconds(): number
	local label = screen:FindFirstChild("Seconds", true)
	return if label.Visible then tonumber(label.Text) or -1 else -1
end
-- How much of the fuse is left.
local function fuse(): number
	return screen:FindFirstChild("Fuse", true).Size.X.Offset
		/ screen:FindFirstChild("FuseTrack", true).Size.X.Offset
end
local function decided(): boolean
	for _, each in words(screen) do
		if each.text == "DECIDED" then
			return true
		end
	end
	return false
end
local function near(value: number, wanted: number, by: number, what: string)
	expect(math.abs(value - wanted) <= by, "%s: %.2f and not %.2f", what, value, wanted)
end

-- ── a friend comes after four seconds ───────────────────────────────────────

local from = now()
lobby(from + 10, 1)
local ids = votes(10)
run(3)
expect(Vote:isOpen(), "the vote is open")
near(seconds(), 7, 1, "alone, after three seconds")
near(fuse(), 0.7, 0.06, "and the fuse")
checkGlass(screen, "alone")
SHOT("alone")
run(1)
E.addPlayer("Bea_Bea", 3001, "Bea_Bea")
hear("MapVoteUpdated", { tally = {}, voters = 0, endsAt = from + 20 })
lobby(from + 20, 2)
run(0.1)
expect(not decided(), "nothing is decided by it")
run(1)
near(seconds(), 15, 1, "a second after she has come")
near(fuse(), 0.745, 0.05, "and the fuse has grown")
expect(not decided(), "still nothing is decided")
checkGlass(screen, "a friend")
SHOT("friend")
run(5)
near(seconds(), 10, 1, "and it burns down from there")
near(fuse(), 0.495, 0.05, "the fuse as well")
-- Settled now: it says so, and a later end is nobody's any more.
hear("MapVoteUpdated", { tally = { [ids[1]] = 2 }, voters = 2, endsAt = now() + 3 })
run(0.6)
expect(decided(), "both have picked: DECIDED")
local left = fuse()
hear("MapVoteUpdated", { tally = { [ids[1]] = 2 }, voters = 2, endsAt = from + 40 })
run(0.5)
expect(decided() and fuse() <= left + 0.01, "a settled vote does not grow again")
hear("MapVoteResult", { winner = ids[1], tally = { [ids[1]] = 2 } })
run(9.5)
expect(not Vote:isOpen(), "and the vote is gone")

-- ── and with nobody coming ──────────────────────────────────────────────────

from = now()
lobby(from + 10, 1)
votes(10)
run(8.5)
near(seconds(), 2, 1, "the last seconds of a short one")
near(fuse(), 0.15, 0.06, "with the end of the fuse")
hear("MapVoteResult", { winner = ids[2], tally = {} })
run(9.5)
expect(not Vote:isOpen(), "gone as well")
