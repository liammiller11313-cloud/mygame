--[[
	bench — one round played by bots, for bench.py: prints one line `RESULT {json}` with what came of it. Run by itself
	it says a little more:

	    python3 -I tests/rig/server.py <tree> tests/rig/bench.luau mode=Classic map=Clinton players=4 skill=0.7 seed=3
]]

return {
	seconds = 5000,
	run = function(S)
		local bots = S.use("bots")
		local difficulty = S.opt("difficulty", nil)
		local r = bots.playRound({
			map = S.opt("map", "Zombieville"),
			mode = S.opt("mode", "Campaign"),
			players = S.opt("players", 3),
			skill = S.opt("skill", 0.5),
			difficulty = difficulty,
			-- 0 is somebody's first evening, with what the game does for newcomers.
			played = S.opt("played", 5),
			limit = S.opt("limit", 3600),
		})
		if difficulty then
			S.expect(S.hardness ~= nil, "this tree knows no difficulty %s", tostring(difficulty))
		end
		S.expect(r.payload ~= nil, "the round never ended")
		print("RESULT " .. jsonencode({
			seed = S.config.seed,
			won = r.won,
			outcome = r.outcome,
			wave = r.wave,
			towers = r.towers,
			towersTotal = r.towersTotal,
			powered = r.powered,
			minutes = r.minutes,
			most = r.most,
			difficulty = S.attr(S.lib("Net/Attributes").Game.Difficulty),
			played = S.opt("played", 5),
			players = r.players,
		}))
	end,
}
