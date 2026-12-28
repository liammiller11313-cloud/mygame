--[[
	hardness_off — HardnessConfig.Enabled = false: the lobby, the round and its pay are alpha 79z's. For a copy of the tree
	in which it is off, and for 79z itself; with the vote on it has nothing to look at and says so.
]]

return {
	seconds = 900,
	run = function(S)
		local on = S.lib("Util/Registry").find("DifficultyVoteService") ~= nil
			and S.lib("Config/HardnessConfig").Enabled
		if on then
			S.log("the difficulties are on in this tree: nothing to see here")
			return
		end
		local all = { S.join("Ana"), S.join("Ben") }
		S.till(function()
			return all[1].loaded and all[2].loaded
		end, 20, "both have loaded")
		S.wait(1)
		local from = S.now()
		for _, c in all do
			c.fire("RequestMode", "Classic")
		end
		S.wait(5)
		for _, c in all do
			c.fire("CastMapVote", "Crossroads")
			c.fire("CastDifficultyVote", "Devil")
		end
		S.till(function()
			return S.attr("FL_RoundState") ~= "Lobby"
		end, 60, "the round starts")
		S.log("it started after %.1f s, on %s", S.now() - from, tostring(S.attr("FL_Difficulty")))
		S.expect(math.abs(S.now() - from - 20) < 1, "the countdown was %.1f s", S.now() - from)
		S.expect(
			S.attr("FL_Difficulty") == "Medium" or S.attr("FL_Difficulty") == "Normal",
			"it is %s",
			tostring(S.attr("FL_Difficulty"))
		)
		S.ready(all, 120)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 120, "the first wave")
		from = S.now()
		S.service("RoundService"):endRound("Victory")
		S.wait(3)
		local paid = all[1].last.RoundPayout[1]
		S.log("a win paid %d + %d", paid.kills, paid.bonus)
		S.expect(
			paid.night == nil and all[1].last.ProgressionAwarded[1].night == nil,
			"there is a night in what was paid"
		)
		S.till(function()
			return S.attr("FL_RoundState") == "Starting"
		end, 80, "the next round")
		S.log("the next one %.1f s later", S.now() - from)
		S.expect(math.abs(S.now() - from - 50) < 1.5, "the next round came %.1f s later", S.now() - from)
		S.expect((all[1].count.DifficultyVoteState or 0) == 0, "somebody was asked how hard it is to be")
	end,
}
