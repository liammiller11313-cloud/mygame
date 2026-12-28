--[[
	stages_records — the longest run and the most kills of a round, in the record (LeaderboardConfig.blankLifetime,
	RecordConfig.Bests): a profile from before they existed loads and gets them, the first round shouts neither, a
	better one does and a worse one changes nothing, all the old numbers stay, and nothing is written for a profile
	that could not be read (`datastore=down`) or with the switch off.
]]
-- all also runs it with: datastore=down

local STORE = "FL_Profiles_v1"
local KEY = "player_8001"

return {
	seconds = 900,
	run = function(S)
		local Records = S.lib("Config/RecordConfig")
		local ClassicConfig = S.lib("Config/ClassicConfig")
		local E = S.E
		local down = E.dataDown
		if down then
			S.allow("502: API Services rejected request")
		else
			-- As alpha 79z left it: neither of the two is there.
			E.poke(STORE, KEY, {
				dollars = 900,
				xp = 5000,
				lifetime = { rounds = 7, kills = 900, bestRound = 40, bestRevives = 3, victories = 2 },
			})
		end
		S.service("SurvivorService").damage = function() end
		local stats = S.service("StatsService")
		local says: { [string]: number } = {}
		local snapshot = stats.snapshot
		stats.snapshot = function(self)
			local out = snapshot(self)
			for _, row in out do
				for key, value in says do
					row[key] = value
				end
			end
			return out
		end
		local profiles = S.service("ProfileService")
		local ana = S.join("Ana", { userId = 8001 })
		S.till(function()
			return profiles:isReady(ana.player)
		end, 150, "the profile")
		local function life()
			return table.clone(profiles:getLifetime(ana.player))
		end
		if not down then
			local at = life()
			S.expect(at.bestRun == 0 and at.bestKills == 0, "an old profile has them at nothing")
			S.expect(at.rounds == 7 and at.kills == 900 and at.bestRevives == 3, "and all it had")
		end
		-- One round: what it says of the two, and what is beaten by it.
		local function play(run: number, kills: number)
			local before = life()
			S.round({ clients = { ana }, players = 1 })
			S.ready({ ana })
			S.wait(3)
			says = { bestRun = run, kills = kills }
			S.service("RoundService"):endRound("TeamWipe")
			S.wait(3)
			says = {}
			local beaten = {}
			for _, each in Records.beaten(before, life()) do
				beaten[each.stat] = each.label
			end
			S.till(function()
				return S.attr("FL_RoundState") == "Lobby"
			end, 90, "the lobby")
			return beaten
		end

		local beaten = play(12, 80)
		if down then
			S.expect(life().bestRun == 0, "a profile that could not be read keeps no record")
			S.leave(ana)
			S.wait(100)
			S.expect(next(E.data) == nil or next(E.data[STORE] or {}) == nil, "and nothing is written")
			return
		end
		S.expect(
			life().bestRun == 12 and life().bestKills == 80,
			"%d and %d",
			life().bestRun,
			life().bestKills
		)
		S.expect(not beaten.bestRun and not beaten.bestKills, "the first ones are no news")
		beaten = play(41, 1212)
		S.expect(beaten.bestRun == "LONGEST RUN 41", "%s", tostring(beaten.bestRun))
		S.expect(beaten.bestKills == "MOST KILLS IN A ROUND 1,212", "%s", tostring(beaten.bestKills))
		beaten = play(9, 30)
		S.expect(not beaten.bestRun and not beaten.bestKills, "a worse round beats nothing")
		S.expect(life().bestRun == 41 and life().bestKills == 1212, "and takes nothing away")

		local runs = ClassicConfig.Runs
		ClassicConfig.Runs = { Enabled = false }
		play(99, 9999)
		S.expect(life().bestRun == 41 and life().bestKills == 1212, "with the switch off they stand still")
		ClassicConfig.Runs = runs

		S.leave(ana)
		S.wait(5)
		local kept = E.peek(STORE, KEY).lifetime
		S.expect(kept.bestRun == 41 and kept.bestKills == 1212, "they are in the store")
		S.expect(kept.rounds == 11 and kept.bestRevives == 3 and kept.victories == 2, "beside the old ones")
	end,
}
