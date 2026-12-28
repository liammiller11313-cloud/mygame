--[[
	hardness_campaign — a Campaign round alone and on DEVIL, as it is voted: the vote after the map's, the round on what
	was picked, its towers and its first waves with nobody tripping over the new numbers, and no special who holds
	people. How the round goes is not looked at; the player is kept up.
]]

return {
	seconds = 900,
	run = function(S)
		local me = S.join("Ana")
		S.till(function()
			return me.loaded
		end, 20, "she has loaded")
		S.wait(1)
		-- Whoever is here for the first time and alone plays on EASY and is not asked (alone_first): she has played.
		S.service("ProfileService"):getLifetime(me.player).rounds = 5
		me.fire("RequestMode", "Campaign")
		S.till(function()
			return (me.count.MapVoteStarted or 0) > 0
		end, 5, "the vote for the map")
		S.wait(0.5)
		me.fire("CastMapVote", S.opt("map", "Crossroads"))
		S.till(function()
			local now = me.last.DifficultyVoteState
			return now and now[1].open
		end, 25, "the vote for the difficulty")
		me.fire("CastDifficultyVote", "Devil")
		S.till(function()
			return S.attr("FL_RoundState") ~= "Lobby"
		end, 60, "the round")
		S.till(function()
			return me.root() ~= nil
		end, 60, "a body")
		S.expect(
			S.attr("FL_Mode") == "Campaign" and S.attr("FL_Difficulty") == "Devil",
			"%s on %s",
			S.attr("FL_Mode"),
			S.attr("FL_Difficulty")
		)
		local survivors, infected = S.service("SurvivorService"), S.service("InfectedService")
		me.fight({ home = me.root().Position, sway = 1.5 })
		S.ready({ me }, 120)
		local waves, holding = 0, 0
		S.till(function()
			waves = math.max(waves, S.attr("FL_WaveIndex") or 0)
			for _, kind in { "Hunter", "Jockey", "Charger", "Tongue" } do
				holding = math.max(holding, infected:getCount(kind))
			end
			if me.standing() then
				survivors:heal(me.player, 25, false, nil)
			elseif me.state() == "Incapacitated" then
				survivors:revive(me.player, nil)
			end
			return waves >= 5
		end, 500, "wave 5")
		S.expect(S.attr("FL_RoundState") == "InProgress", "the round is %s", S.attr("FL_RoundState"))
		S.expect(holding == 0, "a special who holds people, before wave 8")
		S.log("wave %d, %d kills", waves, me.get("Player", "RoundKills") or 0)
	end,
}
