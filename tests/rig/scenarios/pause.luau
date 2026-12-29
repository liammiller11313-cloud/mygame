--[[
	pause — the pause menu of somebody who plays alone: the horde, the clock and the waves stand still for as long as it
	is up, and go on where they were. It is not given in company; it ends when a second player's game has loaded, when
	the one who paused leaves, and with the round. A menu opened and shut in one breath leaves nothing frozen.
]]

return {
	seconds = 1500,
	run = function(S)
		local checks = S.use("checks")
		local GA = S.lib("Net/Attributes").Game
		local function paused(): boolean
			return S.attr(GA.Paused) == true
		end
		local function left(): number
			return S.attr(GA.WaveEndsAt) - S.world():GetServerTimeNow()
		end
		local function places(): { [any]: vector }
			local out = {}
			for _, model in S.service("InfectedService"):getAlive() do
				out[model] = model:GetPivot().Position
			end
			return out
		end

		local clients = S.round({ map = "Zombieville", players = 1 })
		local ana = clients[1]
		S.ready(clients)
		local home = ana.root().Position
		ana.fight({ home = home, sway = 0.5, aim = "Head" })
		S.till(function()
			return S.attr(GA.WavePhase) == "Active" and (S.attr(GA.InfectedAlive) or 0) >= 3
		end, 120, "some of them are there")

		-- Two minutes of it.
		ana.rest() -- the menu takes the controls away, and whoever goes on shooting in a pause ends it (gates_pause)
		ana.fire("SetPause", true)
		S.till(paused, 3, "alone, the pause is given")
		S.wait(1)
		local before, clock, wave = places(), left(), S.attr(GA.WaveIndex)
		local health, alive = ana.get("Player", "Health"), S.attr(GA.InfectedAlive)
		S.wait(120)
		S.expect(paused(), "the pause ended by itself")
		local moved = 0
		for model, at in places() do
			if before[model] and vector.magnitude((at - before[model]) * vector.create(1, 0, 1)) > 1.5 then
				moved += 1
			end
			S.expect(before[model] ~= nil, "something came in the pause")
		end
		S.expect(moved == 0, "%d infected walked in the pause", moved)
		S.expect(math.abs(left() - clock) < 1.5, "the wave had %.0f s left and has %.0f", clock, left())
		S.expect(S.attr(GA.WaveIndex) == wave, "the next wave came in the pause")
		S.expect(ana.get("Player", "Health") == health, "Ana was hurt in the pause")
		S.expect(S.attr(GA.InfectedAlive) <= alive, "there are more of them than before")
		ana.fire("SetPause", false)
		ana.fight({ home = home, sway = 0.5, aim = "Head" })
		S.till(function()
			return not paused()
		end, 3, "it goes on")
		S.wait(6)
		moved = 0
		for model, at in places() do
			if before[model] and vector.magnitude(at - before[model]) > 1.5 then
				moved += 1
			end
		end
		S.expect(moved > 0 or S.attr(GA.InfectedAlive) == 0, "the horde stands still after the pause")
		S.expect(left() < clock - 3, "the clock stands still after the pause")

		-- Open and shut again at once.
		ana.fire("SetPause", true)
		ana.fire("SetPause", false)
		S.wait(1)
		S.expect(not paused(), "a menu shut at once left the round frozen")

		-- A friend comes.
		ana.rest()
		ana.fire("SetPause", true)
		S.till(paused, 3, "the pause is given again")
		local ben = S.join("Ben", { load = 12 })
		S.wait(6)
		S.expect(paused(), "the pause ended before the friend's game had loaded")
		S.till(function()
			return not paused()
		end, 20, "the friend is here and the round goes on")
		ana.fire("SetPause", true)
		S.wait(1)
		S.expect(not paused(), "the round was paused in company")
		ben.fire("SetPause", true)
		S.wait(1)
		S.expect(not paused(), "somebody in the menu paused the round of another")
		S.leave(ben)
		S.wait(2)

		-- RETURN TO MAIN MENU out of the pause menu: the client says both, in this order (PauseController).
		ana.fire("SetPause", true)
		S.till(paused, 3, "alone again, the pause is given again")
		ana.fire("LeaveMatch")
		ana.fire("SetPause", false)
		S.till(function()
			return not paused()
		end, 20, "the pause goes with the one who left the match")
		checks.menu(clients, "left")
		ana.fire("SetPause", true)
		S.wait(1)
		S.expect(not paused(), "the lobby was paused")

		-- And one who pauses and closes the game: an empty server is not frozen for the next one.
		S.round({ clients = clients, map = "Zombieville" })
		S.ready(clients)
		S.wait(10)
		ana.fire("SetPause", true)
		S.till(paused, 3, "the pause is given in the next round")
		S.leave(ana)
		S.till(function()
			return not paused()
		end, 10, "the pause goes with the one who closed the game")
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 60, "the empty server is a lobby")
	end,
}
