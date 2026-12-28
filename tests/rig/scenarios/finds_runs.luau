--[[
	finds_runs — kills in a row (StatsService, ClassicConfig.Runs): 25 of them 2.4 seconds apart are one line, and at 50
	there is another; 2.6 seconds apart they are none. The longest is in the row, also after a lost connection, a pause
	does not break one, and with the switch off or in another mode nobody says a word.
]]

return {
	seconds = 2500,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local ClassicConfig = S.lib("Config/ClassicConfig")
		local CalloutConfig = S.lib("Config/CalloutConfig")
		local Types = S.lib("Types")
		local infected = S.service("InfectedService")
		local stats = S.service("StatsService")
		local clients = S.round({ map = "Zombieville", players = 2 })
		local ana, ben = clients[1], clients[2]

		local lines = {}
		ben.on("Callout", function(payload)
			local voice = payload.auto and CalloutConfig.Auto[payload.auto]
			if voice then
				table.insert(
					lines,
					{ key = voice.key, who = payload.player, text = voice.lines[payload.line] }
				)
			end
		end)
		local function shouts(key)
			local count = 0
			for _, line in lines do
				if line.key == key then
					count += 1
					S.log("%s says: %s", line.who.Name, line.text)
				end
			end
			return count
		end

		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 60, "the first wave is on")
		S.expect(checks.switch("God:on"))

		-- One dies by `c`'s hand, wherever it is.
		local function kill(c)
			local body = nil
			for _ = 1, 100 do
				body = infected:getAlive()[1]
					or infected:spawn("Common", c.root().Position + vector.create(40, 0, 0))
				if body then
					break
				end
				S.wait(0.05)
			end
			S.expect(body ~= nil, "there is nothing to kill")
			infected:damage(
				body,
				100000,
				Types.newDamageContext({ attacker = c.player, damageType = "Bullet", weaponId = "M4A1" })
			)
		end
		local function row(count, gap, c)
			for _ = 1, count do
				kill(c or ana)
				S.wait(gap)
			end
		end

		-- Nobody shouts over the radio, and a job may have it on the air at any second: silent, for this.
		S.service("RoundService").captionLeft = function()
			return 0
		end

		row(3, 0.2)
		S.expect(
			stats:get(ana.player).bestRun == 3,
			"three in a row are %s",
			tostring(stats:get(ana.player).bestRun)
		)
		S.wait(3)

		-- Just inside the window.
		row(24, 2.4)
		S.wait(0)
		S.expect(shouts("Run") == 0, "24 are not 25")
		row(1, 2.4)
		S.expect(shouts("Run") == 1, "25 in a row are %d lines", shouts("Run"))
		S.expect(
			stats:get(ana.player).bestRun == 25,
			"the longest is %s",
			tostring(stats:get(ana.player).bestRun)
		)
		row(25, 0.5)
		S.wait(3)
		S.expect(shouts("LongRun") == 1, "50 in a row are %d lines", shouts("LongRun"))
		S.expect(shouts("Run") == 1, "25 is said again on the way to 50")

		-- Just outside of it, long after.
		S.wait(70)
		table.clear(lines)
		row(26, 2.6, ben)
		S.expect(#lines == 0 or shouts("Run") == 0, "2.6 seconds apart is no run")
		S.expect(
			stats:get(ben.player).bestRun == 1,
			"and counts as %s",
			tostring(stats:get(ben.player).bestRun)
		)

		-- A pause is no time.
		S.wait(3)
		row(5, 0.2, ben)
		S.attr("FL_Paused", true)
		S.wait(10)
		S.attr("FL_Paused", false)
		row(5, 0.2, ben)
		S.expect(
			stats:get(ben.player).bestRun == 10,
			"a pause broke it: %s",
			tostring(stats:get(ben.player).bestRun)
		)

		-- Off, and in the other modes: counted, and nobody says it.
		S.wait(70)
		table.clear(lines)
		local on = ClassicConfig.Runs
		ClassicConfig.Runs = { Enabled = false, Window = on.Window, Shout = on.Shout }
		row(26, 0.2)
		S.wait(4)
		ClassicConfig.Runs = on
		S.attr("FL_Mode", "Campaign")
		row(26, 0.2, ben)
		S.wait(4)
		S.attr("FL_Mode", "Classic")
		S.expect(shouts("Run") == 0, "said with the switch off or in Campaign")
		S.expect(stats:get(ben.player).bestRun == 26, "not counted in Campaign")

		-- Somebody whose connection dropped has their longest again, and not twice.
		S.leave(ben)
		S.wait(1)
		local back = S.join(ben.name, { userId = ben.player.UserId })
		S.wait(3)
		S.expect(
			stats:get(back.player).bestRun == 26,
			"back with %s",
			tostring(stats:get(back.player).bestRun)
		)
		S.expect(ana.last.StatsUpdated ~= nil, "no table came")
	end,
}
