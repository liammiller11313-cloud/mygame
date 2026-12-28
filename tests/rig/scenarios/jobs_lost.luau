--[[
	jobs_lost — a job nobody does costs nothing, and a round that ends in the middle of one leaves nothing of it. In
	between the pause of somebody alone: the count and the clock stand still for as long as it is.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Events = S.lib("Config/EventConfig")
		local JOBS = S.lib("Config/ClassicConfig").Jobs
		local GA = Attributes.Game
		local jobs = S.service("JobService")
		local tags = S.G.game:GetService("CollectionService")
		local W = S.world()
		local map = S.opt("map", "Zombieville")

		local clients = S.round({ map = map, players = 1 })
		local ana = clients[1]
		S.expect(S.attr(GA.JobId) == "", "no job before the round")
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.wait(1)
		local home = ana.root().Position
		local profiles, stats = S.service("ProfileService"), S.service("StatsService")
		local function bonus(c): number
			return stats:get(c.player).bonus or 0
		end
		local function goal(): any
			return tags:GetTagged(Attributes.JobGoalTag)[1]
		end
		local function folder(): any
			return W:FindFirstChild("FL_Jobs")
		end
		local function count(): number
			return S.attr(GA.JobCount) or -1
		end
		-- The horde's first cares are not what this is about: somebody keeps them on their feet.
		local stopHelp = checks.help(clients)

		local ok, said
		-- ── nobody does it, and the round ends in the middle of one ─────────
		ok, said = checks.switch("Job:Signal")
		S.expect(ok, "Job:Signal: %s", tostring(said))
		if ok then
			local purse = profiles:getDollars(ana.player)
			S.expect(
				S.attr(GA.JobTarget) == JOBS.Signal.Alone,
				"alone it is %s s",
				tostring(S.attr(GA.JobTarget))
			)
			local at = goal().Position - vector.create(0, 3, 0)
			ana.place(at + vector.create(2, 3, 0))
			S.wait(3)
			local left = S.attr(GA.JobEndsAt) - W:GetServerTimeNow()
			ana.fire("SetPause", true)
			S.till(function()
				return S.attr(GA.Paused) == true
			end, 3, "the pause")
			local had = count()
			S.wait(60)
			S.expect(count() == had and had >= 2, "in the pause it went from %d to %d", had, count())
			ana.fire("SetPause", false)
			S.till(function()
				return S.attr(GA.Paused) ~= true
			end, 3, "it goes on")
			ana.place(home)
			S.wait(0.5)
			local now = S.attr(GA.JobEndsAt) - W:GetServerTimeNow()
			S.expect(math.abs(left - now) < 2, "%.0f s were left before it and %.0f after", left, now)
			purse = profiles:getDollars(ana.player)
			S.wait(now + 1)
			S.expect(S.attr(GA.JobId) == "", "time is up and it is gone (%s)", tostring(S.attr(GA.JobId)))
			S.expect(goal() == nil and folder():FindFirstChild("Signal") == nil, "with its circle")
			S.expect(jobs:tally().done == jobs:tally().asked - 1, "it was not done")
			S.expect(profiles:getDollars(ana.player) <= purse + 40, "and pays nothing")
		end
		ok, said = checks.switch("Job:Signal")
		S.log("and once more: %s", tostring(said))
		stopHelp()
		S.service("RoundService"):endRound("Defeat")
		S.wait(1)
		S.expect(
			S.attr(GA.JobId) == "" and goal() == nil and folder() == nil,
			"nothing of it is left after the round"
		)
		S.expect(jobs:refuses(Events.get("BonusObjective")) == false, "and nothing waits any more")
		ok, said = checks.switch("Job:Signal")
		S.expect(not ok, "between rounds there is none")
	end,
}
