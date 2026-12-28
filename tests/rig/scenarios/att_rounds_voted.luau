--[[
	att_rounds_voted — a round that was voted on, HARD and then DEVIL, by one player alone and after a round on another
	difficulty: it is that hard, and whoever wins it has the badge for it. (badges_rounds puts the difficulty there by
	hand, which the vote now takes away again as the round begins.)

	    all also runs it with: signals=deferred
]]

return {
	seconds = 900,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local profiles, round = S.service("ProfileService"), S.service("RoundService")
		local ana = S.join("Ana")
		S.till(function()
			return ana.loaded and profiles:isReady(ana.player)
		end, 20, "Ana has loaded")
		-- Not her first, for that one is not voted on.
		profiles:getLifetime(ana.player).rounds = 3
		for _, how in { "Medium", "Hard", "Devil" } do
			ana.fire("RequestMode", "Classic")
			S.till(function()
				ana.fire("CastMapVote", "Clinton")
				ana.fire("CastDifficultyVote", how)
				S.wait(0.5)
				return S.attr(GA.RoundState) == "Starting"
			end, 60, "a round on " .. how)
			S.expect(
				S.attr(GA.Difficulty) == how,
				"voted %s, and it is %s",
				how,
				tostring(S.attr(GA.Difficulty))
			)
			S.till(function()
				ana.fire("SetReady", true)
				S.wait(0.5)
				return S.attr(GA.WavePhase) == "Active"
			end, 120, "its first wave")
			round:endRound("Victory")
			S.wait(2)
			for id, level in { SurvivedHard = "Hard", SurvivedDevil = "Devil" } do
				local due = how == "Devil" or how == level
				S.expect(
					(profiles:getBadges(ana.player)[id] ~= nil) == due,
					"won on %s, and the badge %s is %s",
					how,
					id,
					if due then "not there" else "there"
				)
			end
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 60, "the lobby")
		end
	end,
}
