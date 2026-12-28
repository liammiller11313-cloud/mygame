--[[
	stages_morning — the light after a Classic round (AtmosphereService). Won: it comes without a jump, over seven
	seconds, stays through the results and the vote, and the lobby has the place's own light again to the last digit.
	Lost, everybody gone, Campaign, the switch off: the place's own light at once, as ever. A round that starts after
	one begins at dusk. Under a roof the sun stays where it is. And the last seconds before the bell pale a little.

	With `studio=true` also the test switches: Morning in the middle of a round, Stage:<n>.
]]
-- all also runs it with: studio=true

return {
	seconds = 1200,
	run = function(S)
		local ClassicConfig = S.lib("Config/ClassicConfig")
		local Lighting = S.G.game:GetService("Lighting")
		local round = S.service("RoundService")
		local sky = S.service("AtmosphereService")
		S.service("SurvivorService").damage = function() end
		-- Neither lightning nor a darker round: only the light itself is measured.
		sky.flash = function() end
		S.lib("Config/ModifierConfig").atmosphereFloor = function()
			return 0
		end

		local NUMBERS = { "ClockTime", "Brightness", "ExposureCompensation", "FogStart", "FogEnd" }
		local COLORS = { "Ambient", "OutdoorAmbient", "FogColor" }
		local function look()
			local out = {}
			for _, name in NUMBERS do
				out[name] = Lighting[name]
			end
			for _, name in COLORS do
				out[name] = Lighting[name]
			end
			for _, child in Lighting:GetChildren() do
				table.insert(out, child.ClassName .. ":" .. child.Name)
			end
			table.sort(out)
			return out
		end
		local function same(a, b): string?
			for name, value in a do
				if b[name] ~= value then
					return string.format(
						"%s is %s, not %s",
						tostring(name),
						tostring(b[name]),
						tostring(value)
					)
				end
			end
			return if #a == #b then nil else "there is something else in the light"
		end
		local function luma(color)
			return color.R * 0.3 + color.G * 0.59 + color.B * 0.11
		end
		-- The place's own, put away before anything was written: what a restore owes it.
		local place
		local restore = sky._restore
		sky._restore = function(self)
			restore(self)
			place = place or look()
			S.expect(same(place, look()) == nil, "restored: %s", tostring(same(place, look())))
		end
		local function lobby()
			S.till(function()
				return S.attr("FL_RoundState") == "Lobby"
			end, 120, "the lobby")
			S.wait(0.5)
		end
		-- How far the light moves in a tick, at most, while `seconds` pass.
		local function watch(seconds)
			local most, clocks, before = 0, 0, look()
			for _ = 1, math.floor(seconds / 0.1) do
				S.wait(0.1)
				local now = look()
				most = math.max(most, math.abs(luma(now.OutdoorAmbient) - luma(before.OutdoorAmbient)))
				most = math.max(most, math.abs(now.Brightness - before.Brightness) / 4)
				local turned = math.abs(now.ClockTime - before.ClockTime)
				clocks = math.max(clocks, math.min(turned, 24 - turned))
				before = now
			end
			return most, clocks
		end

		-- Lost first: the place's own light, at once.
		local clients = S.round({ map = "Zombieville", players = 2 })
		S.ready(clients)
		S.wait(3)
		S.expect(round:skipTo(15), "on to the last break")
		S.wait(1)
		round:endRound("TeamWipe")
		S.wait(0.4)
		S.expect(
			place ~= nil and same(place, look()) == nil,
			"lost: %s",
			tostring(place and same(place, look()))
		)
		lobby()

		-- Won.
		clients = S.round({ map = "Zombieville", clients = clients })
		S.ready(clients)
		S.expect(
			Lighting.ClockTime > 17 and Lighting.ClockTime < 18,
			"it begins at dusk (%.2f)",
			Lighting.ClockTime
		)
		S.expect(round:skipTo(15), "on to the last break")
		S.wait(1)
		local dark = Lighting.OutdoorAmbient
		S.till(function()
			return round:getTimeRemaining() < 12.5
		end, 160, "the last seconds")
		local before = luma(Lighting.OutdoorAmbient)
		S.till(function()
			return round:getTimeRemaining() < 0.4
		end, 20, "the bell")
		local paled = luma(Lighting.OutdoorAmbient)
		S.expect(paled > before + 0.01 and paled < before + 0.06, "it pales from %.3f to %.3f", before, paled)
		local chimes = clients[1].count.Subtitle
		local most, turned = watch(1.5)
		S.expect(S.attr("FL_RoundState") == "Victory", "won (%s)", tostring(S.attr("FL_RoundState")))
		S.expect(
			clients[1].last.Subtitle[1].text == "That's it. We held. It's getting light." and chimes ~= nil,
			"it is said: %s",
			clients[1].last.Subtitle[1].text
		)
		S.expect(clients[1].last.RoundEnded[1].dawn == true, "and the poster knows")
		local more, further = watch(7)
		most, turned = math.max(most, more), math.max(turned, further)
		S.expect(most < 0.03, "a step of %.3f in the light", most)
		S.expect(turned < 0.4, "a step of %.2f hours in the sky", turned)
		S.expect(
			math.abs(Lighting.ClockTime - 6.1) < 0.02 and luma(Lighting.OutdoorAmbient) > luma(dark) + 0.25,
			"it is morning: %.2f, %.2f",
			Lighting.ClockTime,
			luma(Lighting.OutdoorAmbient)
		)
		S.till(function()
			return clients[1].last.MapVoteStarted ~= nil
		end, 60, "the vote")
		S.expect(
			math.abs(Lighting.ClockTime - 6.1) < 0.02,
			"and still at the vote (%.2f)",
			Lighting.ClockTime
		)
		lobby()
		S.expect(same(place, look()) == nil, "the lobby: %s", tostring(same(place, look())))

		-- The next one begins at dusk again, and everybody leaves in the middle of the next morning.
		S.till(function()
			return S.attr("FL_RoundState") == "Starting"
		end, 90, "the next round")
		S.wait(1)
		S.expect(Lighting.ClockTime > 17 and Lighting.ClockTime < 18, "dusk again (%.2f)", Lighting.ClockTime)
		S.ready(clients)
		S.wait(2)
		round:endRound("Victory")
		S.wait(3)
		S.expect(Lighting.ClockTime ~= place.ClockTime, "a morning")
		for _, each in clients do
			S.leave(each)
		end
		lobby()
		S.expect(same(place, look()) == nil, "everybody left: %s", tostring(same(place, look())))

		-- Under a roof, in Campaign, and switched off.
		local function won(options, what)
			local team = S.round(options)
			S.ready(team)
			S.wait(2)
			local clock = Lighting.ClockTime
			round:endRound("Victory")
			S.wait(8)
			local at, light = Lighting.ClockTime, look()
			local line = team[1].last.Subtitle[1].text
			S.expect(team[1].last.RoundEnded[1].dawn == nil, "%s: the poster stays closed", what)
			S.log("%s: the clock is at %.2f, %q", what, at, line)
			lobby()
			S.expect(same(place, look()) == nil, "%s, the lobby: %s", what, tostring(same(place, look())))
			for _, each in team do
				S.leave(each)
			end
			S.wait(2)
			return clock, at, light, line
		end
		local was, at, light, line = won({ map = "Backrooms", players = 1 }, "under a roof")
		S.expect(math.abs(was - at) < 0.1, "under a roof the sun stays (%.2f, %.2f)", was, at)
		S.expect(
			same(place, light) ~= nil and not string.find(line, "light"),
			"but the rooms are lighter: %s",
			line
		)
		_, _, light = won({ map = "Crossroads", mode = "Campaign", players = 1 }, "Campaign")
		S.expect(same(place, light) == nil, "Campaign has none: %s", tostring(same(place, light)))
		local rows = ClassicConfig.Morning
		ClassicConfig.Morning = { Enabled = false, Seconds = 7 }
		_, _, light, line = won({ map = "Zombieville", players = 1 }, "switched off")
		S.expect(same(place, light) == nil, "off, none: %s", tostring(same(place, light)))
		S.expect(line == "That's it. We held.", "and nothing said of it: %s", line)
		ClassicConfig.Morning = rows

		if not S.opt("studio", false) then
			return
		end
		clients = S.round({ map = "Clinton", players = 1 })
		S.attr("FL_DebugTest", "Stage:4")
		S.wait(0.5)
		S.expect(S.attr("FL_WaveIndex") == 0, "not while it waits for READY")
		S.ready(clients)
		S.wait(2)
		S.attr("FL_DebugTest", "Stage:4")
		S.wait(0.5)
		S.expect(
			S.attr("FL_WaveIndex") == 9 and S.attr("FL_WavePhase") == "Breather",
			"the break before part 4 (wave %s, %s)",
			tostring(S.attr("FL_WaveIndex")),
			tostring(S.attr("FL_WavePhase"))
		)
		S.till(function()
			return S.attr("FL_WaveIndex") == 10
		end, 20, "and then it begins")
		S.wait(0.5)
		S.expect(clients[1].last.WaveChanged[1].stage == "SURVIVAL", "with its name on the card")
		local night = Lighting.ClockTime
		S.attr("FL_DebugTest", "Morning")
		most, turned = watch(10)
		S.expect(most < 0.03, "a step of %.3f", most)
		S.expect(math.abs(Lighting.ClockTime - 6.1) < 0.02, "morning in a round (%.2f)", Lighting.ClockTime)
		more = watch(10)
		S.expect(more < 0.07, "a step of %.3f on the way back", more)
		S.expect(math.abs(Lighting.ClockTime - night) < 0.2, "and night again (%.2f)", Lighting.ClockTime)
		S.attr("FL_DebugTest", "Morning")
		S.wait(8)
		round:endRound("TeamWipe")
		S.wait(0.5)
		S.expect(same(place, look()) == nil, "lost in the middle of one: %s", tostring(same(place, look())))
	end,
}
