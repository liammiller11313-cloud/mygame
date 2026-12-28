--[[
	power_ends — a round that is over while the generator is down (Events/Jobs/Power): the team wiped out, the round won
	by a switch, or everybody gone to the menu. At once every lamp is what it was, the sky is nobody's, the machine is
	gone and nobody holds anything; and the round that comes after a win, on whatever map, has one of its own that runs.
	`how=wipe|win|leave`, `when=dying|out|back` which moment of it is cut off.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		if typeof(S.service("JobService").test) ~= "function" then
			S.log("no JobService in this tree: nothing to ask for the generator")
			return
		end
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local GA, WORK = Attributes.Game, Attributes.Work
		local tags = S.G.game:GetService("CollectionService")
		local maps = S.service("MapService")
		local map, how, when = S.opt("map", "Clinton"), S.opt("how", "wipe"), S.opt("when", "out")

		local clients = S.round({ map = map, players = 2 })
		local ana = clients[1]
		local before = {}
		local root = maps:getCurrentRoot()
		for _, thing in root:GetDescendants() do
			if thing:IsA("Light") then
				before[thing] = { on = thing.Enabled, of = thing.Parent.Material }
			end
		end
		local function wrong(): number
			local n = 0
			for light, was in before do
				if light.Enabled ~= was.on or light.Parent.Material ~= was.of then
					n += 1
				end
			end
			return n
		end
		local function station(): any
			return tags:GetTagged(Attributes.JobStationTag)[1]
		end
		S.till(station, 40, "the generator stands on the map")
		local gen = station()
		if not gen then
			return
		end
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.wait(1)
		local ok, said = checks.switch("Job:Power")
		S.expect(ok, "Job:Power: %s", tostring(said))
		ana.place(gen.PrimaryPart.CFrame:PointToWorldSpace(vector.create(0, 1, 4)))
		if when == "dying" then
			S.wait(0.6)
		else
			S.till(function()
				return gen:GetAttribute(WORK.Verb) ~= nil
			end, 5, "it dies")
			S.expect(wrong() > 0, "the lamps are out")
			S.wait(3)
			ana.fire("BeginInteract", gen)
			S.wait(2)
			S.expect((ana.get("Player", "ReviveProgress") or 0) > 0.15, "ana is at it")
			if when == "back" then
				-- The moment it has caught: some of the lamps are still to come.
				S.till(function()
					return gen:GetAttribute(WORK.Verb) == nil
				end, 12, "it catches")
			end
		end

		if how == "leave" then
			for _, c in clients do
				c.fire("LeaveMatch")
			end
			S.till(function()
				return S.attr(GA.RoundState) ~= "InProgress"
			end, 30, "the round is over without anybody")
		else
			S.expect(checks.switch(if how == "win" then "EndRound:win" else "EndRound:wipe"))
		end
		S.wait(0.3)
		S.expect(root.Parent == nil or wrong() == 0, "%d lights are not what they were", wrong())
		S.expect(gen.Parent == nil and station() == nil, "the machine goes with the round")
		S.expect((ana.get("Player", "ReviveProgress") or 0) == 0, "nobody holds anything")
		S.wait(12)
		local sky = S.service("AtmosphereService"):getWeather()
		S.expect(sky == nil, "the sky is %s", tostring(sky))
		S.expect(S.attr(GA.JobId) == "", "no job on the counter")
		if how ~= "win" then
			return -- they are in the menu now
		end

		-- And the next round has its own.
		S.till(function()
			local next = station()
			return next ~= nil and next ~= gen
		end, 240, "the next round has a generator")
		local next = station()
		S.expect(next and next:GetAttribute(WORK.Verb) == nil, "and it runs")
	end,
}
