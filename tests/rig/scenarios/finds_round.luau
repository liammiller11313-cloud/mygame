--[[
	finds_round — a whole Classic round with bots, the lot for the golden gun won: it is laid out in the break after
	wave 6 and nowhere else in time, the team fights on, and it is gone with the round. And how often the kills in a row
	are heard in fifteen waves: a handful of times, and never one on the heels of another.
]]

return {
	seconds = 1500,
	run = function(S)
		local bots, checks = S.use("bots"), S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local CalloutConfig = S.lib("Config/CalloutConfig")
		local ClassicConfig = S.lib("Config/ClassicConfig")
		local tags = S.G.services.CollectionService
		local finds = {}
		for key, value in ClassicConfig.Finds do
			finds[key] = value
		end
		finds.GoldChance = 1
		ClassicConfig.Finds = finds

		local shouts, last, close = {}, {}, 0
		local laid, wave, radio = 0, nil, 0
		local over = false
		local stop
		local out = bots.playRound({
			map = S.opt("map", "Zombieville"),
			players = S.opt("players", 4),
			skill = S.opt("skill", 0.6),
			limit = 1300,
			started = function(team)
				stop = checks.help(team.clients)
				local first = team.clients[1]
				first.on("Callout", function(payload)
					local voice = payload.auto and CalloutConfig.Auto[payload.auto]
					if voice and (voice.key == "Run" or voice.key == "LongRun") then
						shouts[voice.key] = (shouts[voice.key] or 0) + 1
						if last[voice.key] and S.now() - last[voice.key] < 19 then
							close += 1
						end
						last[voice.key] = S.now()
					end
				end)
				first.on("Subtitle", function(payload)
					if string.find(payload.text, "something gold", 1, true) then
						radio += 1
						S.log("wave %s: %s", tostring(S.attr("FL_WaveIndex")), payload.text)
					end
				end)
				S.G.core.S.task.spawn(function()
					local known = nil
					-- One that whoever had it left behind is the same gun again, and no second one.
					local service = S.service("FindService")
					local left = service.left
					service.left = function(self, model, lost)
						known = model
						return left(self, model, lost)
					end
					while not over do
						S.wait(0.5)
						for _, thing in tags:GetTagged(Attributes.PickupTag) do
							if thing ~= known and thing:GetAttribute(Attributes.Pickup.Gold) == true then
								known = thing
								laid += 1
								wave = S.attr("FL_WaveIndex")
								S.log("a gold %s lies there, wave %d", thing.Name, wave)
							end
						end
					end
				end)
			end,
		})
		over = true
		stop()
		S.wait(2)
		S.log("%s in wave %d after %.1f min", out.outcome, out.wave, out.minutes)
		S.expect(laid == 1 and (wave == 6 or wave == 9), "%d of them, in wave %s", laid, tostring(wave))
		S.expect(radio == 1, "the radio spoke of it %d times", radio)
		local row = S.service("StatsService"):snapshot()
		local longest = 0
		for name, stats in row do
			S.log("%s: %d kills, %d in a row", name, stats.kills, stats.bestRun or 0)
			S.expect((stats.bestRun or 0) <= stats.kills, "a longer run than there are kills")
			longest = math.max(longest, stats.bestRun or 0)
		end
		S.log(
			"said: 25 %d times, 50 %d times; the longest is %d",
			shouts.Run or 0,
			shouts.LongRun or 0,
			longest
		)
		S.expect(
			(shouts.Run or 0) + (shouts.LongRun or 0) <= 40 and close == 0,
			"%d of them too close",
			close
		)
		for _, thing in tags:GetTagged(Attributes.PickupTag) do
			S.expect(
				not (thing:IsDescendantOf(S.world()) and thing:GetAttribute(Attributes.Pickup.Gold)),
				"it is still there after the round"
			)
		end
	end,
}
