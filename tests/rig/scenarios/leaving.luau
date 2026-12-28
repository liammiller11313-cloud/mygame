--[[
	leaving — people go when they like. One leaves in the middle of a round and comes back into it; then everybody
	leaves at once in the middle of a wave; the server is a lobby again, with no living infected left in it (the dead lie there a while), and
	the next ones to come get a round.
]]

return {
	seconds = 900,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local clients =
			S.round({ map = S.opt("map", "Zombieville"), players = 3, mode = S.opt("mode", "Classic") })
		for _, c in clients do
			c.fight({ home = c.root().Position, sway = 0.8, aim = "Head" })
		end
		S.ready(clients)
		S.till(function()
			return (S.attr(GA.InfectedAlive) or 0) > 4
		end, 200, "a wave is on")
		local gone = clients[3]
		S.leave(gone)
		S.wait(2)
		S.expect(S.world():FindFirstChild(gone.name) == nil, "%s's body is still there", gone.name)
		S.expect(S.attr(GA.RoundState) ~= "Lobby", "the round ended because one of three left")
		S.wait(8)
		local back = S.join(gone.name)
		S.expect(back.userId == gone.userId, "another UserId")
		S.till(function()
			return back.loaded
		end, 20, "the one who came back has loaded")
		back.fire("RequestMode", S.opt("mode", "Classic"))
		S.till(function()
			return back.body() ~= nil or S.attr(GA.RoundState) == "Lobby"
		end, 200, "the one who came back has a body in the round again")

		for _, c in table.clone(S.G.clients) do
			S.leave(c)
		end
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 120, "an empty server is a lobby")
		S.wait(20)
		local alive = 0
		for _, model in S.world().Infected:GetChildren() do
			if not model:GetAttribute("FL_IsDead") then
				alive += 1
			end
		end
		S.expect(alive == 0, "%d infected are left in an empty lobby", alive)
		S.expect(#S.G.services.Players:GetPlayers() == 0, "there are players left")

		local again = S.round({ players = { "Kim", "Lou" }, mode = "Classic", map = "Crossroads" })
		S.wait(10)
		S.expect(S.attr(GA.RoundState) ~= "Lobby" and again[1].root() ~= nil, "no round for the next ones")
	end,
}
