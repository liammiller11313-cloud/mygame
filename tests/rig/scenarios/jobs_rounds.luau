--[[
	jobs_rounds — a whole Classic round with the radio's jobs in it (Events/JobService): when they come, that each is over
	before the next boss, that nothing which would be a second thing to do runs beside one, how many
	kinds they were (one with no place is left out, and the Output says so), and that nothing is left of them after it.

	`players=`, `map=`; `do=0` for a team that ignores the radio; `off=1` with the switch turned off, to count what else
	happens in such a round (the last lines are the random events that ran). `calm=1`: a round with nobody in it but the
	team, which takes seconds instead of minutes and is about the times alone (nothing is put down in the calm, a nest
	either, so it is THE SIGNAL each time).
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Events = S.lib("Config/EventConfig")
		local Modes = S.lib("Config/GameModeConfig")
		local Classic = S.lib("Config/ClassicConfig")
		local JOBS = Classic.Jobs
		local GA = Attributes.Game
		local jobs = S.service("JobService")
		local tags = S.G.game:GetService("CollectionService")
		local round = S.service("RoundService")
		local director = S.service("RandomEventDirector")
		local infected = S.service("InfectedService")
		local off, works = S.opt("off", 0) == 1, S.opt("do", 1) == 1
		local calm = S.opt("calm", 0) == 1
		if off then
			Classic.Enabled = false
		end

		local seen, ran = {}, {}
		local job, event = nil :: any, ""
		local function look(clients)
			local id = S.attr(GA.JobId) or ""
			local active = director:getActiveId()
			if active ~= event then
				event = active
				if active ~= "" then
					ran[active] = (ran[active] or 0) + 1
				end
			end
			if jobs:isOn() and not (job and job.on) then
				job = {
					on = true,
					id = id,
					wave = round:getWaveIndex(),
					phase = S.attr(GA.WavePhase),
					from = round:getElapsed(),
					target = S.attr(GA.JobTarget),
				}
				table.insert(seen, job)
			elseif job and job.on and not jobs:isOn() then
				job.on = false
				job.to = round:getElapsed()
			end
			if not (job and job.on) then
				return
			end
			local beside = Events.get(active)
			S.expect(not beside or beside.besideJob == true, "%s runs beside %s", active, job.id)
			if not works then
				return
			end
			if job.id == "Signal" and round:getElapsed() > job.from + 8 then
				local goal = tags:GetTagged(Attributes.JobGoalTag)[1]
				for index = 1, math.min(#clients, 2) do
					local c = clients[index]
					if goal and not c.gone and c.root() then
						c.place(goal.Position + vector.create(index * 2 - 3, 0, 0))
					end
				end
			elseif job.id == "Nest" then
				for _, body in infected:getAlive() do
					if infected:isDormant(body) then
						local ctx = S.lib("Types").newDamageContext({
							attacker = clients[1].player,
							damageType = "Bullet",
							weaponId = "M9",
						})
						infected:damage(body, 9999, ctx)
						break
					end
				end
			end
		end

		local stop
		local out = bots.playRound({
			map = S.opt("map", "Zombieville"),
			players = S.opt("players", 4),
			skill = 0.6,
			limit = 1300,
			started = function(team)
				stop = checks.help(team.clients)
				if calm then
					S.expect(checks.switch("Calm:on"))
				end
			end,
			every = look,
		})
		stop()
		S.log("%s in wave %d, up to %d infected", out.outcome, out.wave, out.most)
		local starts = {}
		for index = 1, Modes.getWaveCount() do
			if #Modes.getWave(index).bosses > 0 then
				table.insert(starts, Modes.getWaveStartTime(index))
			end
		end
		local ids, kinds = {}, 0
		for _, one in seen do
			S.log(
				"%s from %.0f (wave %d, %s) to %.0f, %s asked for",
				one.id,
				one.from,
				one.wave,
				tostring(one.phase),
				one.to or -1,
				tostring(one.target)
			)
			if not ids[one.id] then
				ids[one.id] = true
				kinds += 1
			end
			S.expect(one.to ~= nil, "%s never ended", one.id)
			for _, at in starts do
				S.expect(
					not (one.from < at and (one.to or 9999) > at),
					"%s runs into the boss at %d",
					one.id,
					at
				)
			end
			S.expect(one.wave < Modes.getWaveCount(), "a job in the last wave")
		end
		local tally = jobs:tally()
		if off then
			S.expect(#seen == 0, "with the switch off there are %d jobs", #seen)
		else
			S.expect(#seen >= 1 and #seen <= #JOBS.After, "%d jobs", #seen)
			S.log("%d jobs of %d kinds", #seen, kinds)
		end
		S.expect(tally.done == 0, "the count of the round is not kept for the next (%d)", tally.done)
		S.expect(
			S.attr(GA.JobId) == "" and S.world():FindFirstChild("FL_Jobs") == nil,
			"something is left of them"
		)
		local list = {}
		for id, count in ran do
			table.insert(list, id .. " " .. count)
		end
		table.sort(list)
		S.log("EVENTS %s", table.concat(list, ", "))
		bots.stop(out.team)
	end,
}
