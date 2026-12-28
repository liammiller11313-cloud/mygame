--[[
	last_evening_sides — a second VERSUS match for those who are left of the first: eight have played it, the four of one
	side ask for another one and the four of the other go home. It is two against two, and not three against one.
]]

return {
	seconds = 2500,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local round, versus = S.service("RoundService"), S.service("VersusService")
		local clients = S.round({ mode = "Versus", map = "Clinton", players = 8 })
		local function half(index: number)
			S.till(function()
				return round:isRunning()
					and versus:getHalf() == index
					and S.attr(GA.RoundState) == "InProgress"
			end, 200, "half " .. index)
			S.wait(6)
		end
		local function sides(): (number, number)
			local count = { Survivor = 0, Infected = 0 }
			for _, c in clients do
				local role = c.attr("FL_VersusRole")
				if role and c.get("Player", "LeftMatch") ~= true then
					count[role] += 1
				end
			end
			return count.Survivor, count.Infected
		end
		half(1)
		local up, down = sides()
		S.expect(up == 4 and down == 4, "eight are %d against %d", up, down)
		round:endRound("TeamWipe")
		half(2)
		local side = versus:getSide(clients[1].player)
		round:endRound("TeamWipe")
		S.wait(3)
		for _, c in clients do
			c.fire(if versus:getSide(c.player) == side then "RequestMode" else "LeaveMatch", "Versus")
		end
		S.wait(1)
		half(1)
		up, down = sides()
		S.log("the four that are left: %d against %d", up, down)
		S.expect(up == 2 and down == 2, "the four that are left are %d against %d", up, down)
	end,
}
