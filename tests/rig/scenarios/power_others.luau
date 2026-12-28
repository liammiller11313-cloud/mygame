--[[
	power_others — who else may want the lamps and the sky while THE POWER is on (Events/Jobs/Power). The radio does not
	ask for it during a blackout, and no blackout is drawn while it is on; but a tester can call for one by name, and wave
	13's walk of the lamps comes for certain. Whichever of them ends first, every light is in the end what it was. Rain
	keeps its sky, and a pause of somebody alone stops all of it. `first=job|event` which of the two ends first.
]]

return {
	seconds = 1200,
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
		local maps, atmosphere = S.service("MapService"), S.service("AtmosphereService")
		local event, first = S.opt("event", "Blackout"), S.opt("first", "job")

		local clients = S.round({ map = S.opt("map", "Clinton"), players = 1 })
		local ana = clients[1]
		local before = {}
		for _, thing in maps:getCurrentRoot():GetDescendants() do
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
		local function gen(): any
			return tags:GetTagged(Attributes.JobStationTag)[1]
		end
		local function out(): boolean
			return gen():GetAttribute(WORK.Verb) ~= nil
		end
		S.till(gen, 40, "the generator stands on the map")
		if not gen() then
			return
		end
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		local stopHelp = checks.help(clients)
		S.till(function()
			return (S.attr("FL_EventId") or "") == ""
		end, 120, "no event is on")

		local ok, said = checks.switch("Job:Power")
		S.expect(ok, "Job:Power: %s", tostring(said))
		if not ok then
			return
		end
		S.till(out, 5, "it dies")
		local mine = wrong()
		S.expect(mine > 0, "lamps are out")

		-- A pause stops the clock and the hands.
		ana.place(gen().PrimaryPart.CFrame:PointToWorldSpace(vector.create(0, 1, 4)))
		ana.fire("BeginInteract", gen())
		S.wait(1.5)
		ana.fire("SetPause", true)
		S.till(function()
			return S.attr(GA.Paused) == true
		end, 3, "the pause")
		local count = S.attr(GA.JobCount)
		S.wait(12)
		S.expect(
			S.attr(GA.JobCount) == count and out(),
			"it stands still in a pause: %s",
			tostring(S.attr(GA.JobCount))
		)
		ana.fire("SetPause", false)
		ana.fire("CancelInteract")
		S.wait(1)

		local took, line = checks.event(event)
		-- The generator has put out most of the lamps: on a map with few of them none is left for a second dark.
		local few = not took and string.find(tostring(line), "under MinLamps", 1, true) ~= nil
		S.expect(took or few, "%s: %s", event, tostring(line))
		S.wait(3)
		S.log("%s beside it: %d lights out with the generator, %d with both", event, mine, wrong())
		local function idle(): boolean
			return (S.attr("FL_EventId") or "") == ""
		end
		if first == "event" then
			-- One that is longer than the job is over after it all the same.
			S.till(function()
				return idle() or S.attr(GA.JobId) ~= "Power"
			end, 100, "one of the two ends")
			S.wait(1)
			if S.attr(GA.JobId) == "Power" then
				S.expect(wrong() == mine, "the generator still has its own: %d, were %d", wrong(), mine)
				S.expect(atmosphere:getWeather() ~= nil, "and the sky")
			end
		end
		if S.attr(GA.JobId) == "Power" then
			ana.fire("BeginInteract", gen())
			S.till(function()
				return not out()
			end, 14, "it is started")
			S.wait(3)
			S.expect(
				event ~= "HeavyRain"
					or idle()
					or atmosphere:getWeather() == "HeavyRain"
					or atmosphere:getWeather() == "Rain",
				"the rain keeps its sky: %s",
				tostring(atmosphere:getWeather())
			)
		end
		S.till(idle, 120, "the event is over")
		S.wait(4)
		S.expect(wrong() == 0, "%d lights are not what they were", wrong())
		S.wait(12)
		S.expect(
			not idle() or atmosphere:getWeather() == nil,
			"the sky is %s",
			tostring(atmosphere:getWeather())
		)

		-- And the other way round: not begun while an event has them.
		if event ~= "HeavyRain" and checks.event("Blackout") then
			S.wait(1)
			ok = checks.switch("Job:Power")
			S.expect(not ok, "the generator is not asked for in a blackout")
		end
		stopHelp()
	end,
}
