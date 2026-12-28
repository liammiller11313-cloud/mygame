--[[
	fix_near_pause — somebody alone pauses and leaves the match, and their game never says that the pause is over, or
	asks for another one from the menu. The server ends the pause by itself, the round with nobody in it is over, and
	whoever comes next is not frozen.
]]

return {
	seconds = 600,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local function paused(): boolean
			return S.attr(GA.Paused) == true
		end
		local clients = S.round({ map = "Zombieville", players = 1 })
		local ana = clients[1]
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 120, "the first wave")
		S.wait(3)
		ana.fire("SetPause", true)
		S.till(paused, 3, "alone, the pause is given")
		S.wait(1)
		ana.fire("LeaveMatch")
		S.wait(0.3)
		S.expect(not paused(), "the match is left and the pause is still on")
		ana.fire("SetPause", true)
		S.wait(0.3)
		S.expect(not paused(), "somebody who has left paused the round")
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 60, "the round with nobody in it is over")

		S.round({ clients = clients, map = "Zombieville" })
		S.ready(clients)
		S.wait(5)
		ana.fire("SetPause", true)
		S.till(paused, 3, "back in a round, they can pause as before")
		ana.fire("SetPause", false)
		S.wait(0.5)
		S.expect(not paused(), "the pause stays on")
	end,
}
