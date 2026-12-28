--[[
	jobs_signal — THE SIGNAL (Events/Jobs/Signal), measured to the second with one, with two and with nobody in the
	circle; the pay, its supply drop and how that goes again, the events that wait for a job and those that do not.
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

		-- ── THE SIGNAL ──────────────────────────────────────────────────────
		S.expect(jobs:refuses(Events.get("SupplyDrop")) == false, "nothing has to wait before there is a job")
		local ok, said = checks.switch("Job:Signal")
		S.log("Job:Signal: %s", tostring(said))
		S.expect(ok, "Job:Signal: %s", tostring(said))
		S.wait(0.3)
		S.expect(S.attr(GA.JobId) == "Signal", "the job is %s", tostring(S.attr(GA.JobId)))
		S.expect(
			S.attr(GA.JobTarget) == JOBS.Signal.Seconds,
			"%s seconds are asked for",
			tostring(S.attr(GA.JobTarget))
		)
		S.expect(jobs:isOn() and jobs:current() == "Signal", "the service says so too")
		local at = goal().Position - vector.create(0, 3, 0)
		local away = vector.magnitude((at - home) * vector.create(1, 0, 1))
		S.log("%.0f studs away, at %s", away, tostring(at))
		S.expect(away > JOBS.Near - 15 and away < JOBS.Far + 15, "it is %.0f studs away", away)
		S.expect(jobs:refuses(Events.get("SupplyDrop")), "the supply drop waits for it")
		S.expect(jobs:refuses(Events.get("BonusObjective")), "and the bonus")
		S.expect(not jobs:refuses(Events.get("HeavyRain")), "the rain does not")
		S.expect(not jobs:refuses(Events.get("Knocking")), "nor the knocking")
		local ends = S.attr(GA.JobEndsAt) - W:GetServerTimeNow()
		S.expect(ends > 60 and ends <= JOBS.Most[1], "there are %.0f s for it", ends)

		S.wait(3)
		S.expect(count() == 0, "with nobody there it counts nothing (%d)", count())
		ana.place(at + vector.create(2, 3, 0))
		S.wait(4.1)
		S.expect(count() == 4 or count() == 3, "four seconds alone in it are %d", count())
		-- Over it, on another floor, and just outside: neither is in it.
		local had = count()
		ana.place(at + vector.create(JOBS.Signal.Radius + 1.5, 3, 0))
		S.wait(2)
		S.expect(count() <= had + 1, "outside of the band nothing counts (%d after %d)", count(), had)
		had = count()
		ana.place(at + vector.create(2, 3, 0))
		ben.place(at + vector.create(-2, 3, 0))
		S.wait(4.1)
		S.expect(
			count() - had >= 5 and count() - had <= 7,
			"two in it for four seconds are %d",
			count() - had
		)
		local before = {}
		for _, c in clients do
			before[c] = { dollars = profiles:getDollars(c.player), bonus = bonus(c) }
		end
		S.till(function()
			return count() >= JOBS.Signal.Seconds
		end, 12, "it is done")
		S.wait(0.3)
		S.expect(S.attr(GA.JobId) == "Signal", "the finished count stays up a moment")
		S.expect(goal() == nil, "the sign goes at once")
		for _, c in clients do
			S.expect(
				profiles:getDollars(c.player) - before[c].dollars >= JOBS.Dollars,
				"%s got $%d",
				c.name,
				profiles:getDollars(c.player) - before[c].dollars
			)
			S.expect(bonus(c) == before[c].bonus + 1, "%s has %d bonus goals", c.name, bonus(c))
			local notice = c.last.Notice and c.last.Notice[1]
			S.expect(
				notice and string.find(notice.text, "SIGNAL DONE") ~= nil,
				"%s reads %s",
				c.name,
				tostring(notice and notice.text)
			)
		end
		S.expect(jobs:tally().done == 1 and jobs:tally().asked == 1, "one asked for and one done")
		local function near(): number
			local found = 0
			for _, pickup in tags:GetTagged(Attributes.PickupTag) do
				if vector.magnitude(pickup:GetPivot().Position - at) < 8 then
					found += 1
				end
			end
			return found
		end
		S.expect(near() >= 4, "%d things lie in the circle", near())
		S.wait(2.5)
		S.expect(S.attr(GA.JobId) == "" and not jobs:isOn(), "then the counter is free again")
		S.expect(folder() and folder():FindFirstChild("Signal") == nil, "the circle and its antenna are gone")
		S.wait(50)
		S.expect(near() >= 1, "after fifty seconds the drop is there")
		S.wait(12)
		S.expect(near() == 0, "after a minute it is not (%d)", near())

		stopHelp()
	end,
}
