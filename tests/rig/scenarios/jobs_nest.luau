--[[
	jobs_nest — THE NEST (Events/Jobs/Nest): laid, counted down, awake after the first of them, and paid; and one that
	is still asleep when the round ends goes with it.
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

		local clients = S.round({ map = map, players = 2 })
		local ana, ben = clients[1], clients[2]
		S.expect(S.attr(GA.JobId) == "", "no job before the round")
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		-- (Not in the calm of the test switch: nothing is put down in that, a nest either.)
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

		-- ── THE NEST ────────────────────────────────────────────────────────
		-- It lies as in the breaks it is made for; and a wave's own dead are not counted for it.
		ana.place(home)
		ben.place(home + vector.create(4, 0, 0))
		S.wait(1)
		ok, said = checks.switch("Job:Nest")
		S.log("Job:Nest: %s", tostring(said))
		if ok then
			S.wait(0.3)
			local target = S.attr(GA.JobTarget)
			S.expect(
				S.attr(GA.JobId) == "Nest" and target >= 3 and target <= JOBS.Nest.Team,
				"%s of them",
				tostring(target)
			)
			local infected = S.service("InfectedService")
			local lie = {}
			for _, body in infected:getAlive() do
				if infected:isDormant(body) then
					table.insert(lie, body)
				end
			end
			S.expect(#lie >= target, "%d are asleep", #lie)
			S.expect(goal() ~= nil, "a sign stands over them")
			local ctx = S.lib("Types")
				.newDamageContext({ attacker = ana.player, damageType = "Bullet", weaponId = "M9" })
			infected:damage(lie[1], 9999, ctx)
			S.wait(0.8)
			S.expect(count() == 1, "one down is %d", count())
			S.expect(goal() == nil, "awake they need no sign")
			-- A pause: the count and the clock stand still.
			for index = 2, #lie do
				infected:damage(lie[index], 9999, ctx)
			end
			S.till(function()
				return S.attr(GA.JobCount) == target
			end, 3, "all of them")
			S.wait(3)
			S.expect(jobs:tally().done == 1, "it is done")
		else
			S.expect(string.find(tostring(said), "no place") ~= nil, "Job:Nest: %s", tostring(said))
		end

		-- And one that nobody has touched when the round ends.
		if ok then
			S.till(function()
				return S.attr(GA.JobId) == ""
			end, 10, "the counter is free")
			ok, said = checks.switch("Job:Nest")
			S.log("another: %s", tostring(said))
		end
		stopHelp()
		S.service("RoundService"):endRound("Defeat")
		S.wait(1)
		S.expect(S.attr(GA.JobId) == "" and goal() == nil and folder() == nil, "nothing is left of it")
		S.expect(S.service("SleeperService"):getNestCount() == 0, "no nest is left")
	end,
}
