--[[
	last_evening_versus — two VERSUS matches in one evening. After the first, two of six pick another mode while the
	others ask for VERSUS again: the second match begins without the two. They are in the menu, with no side, no body and
	no ghost in the fight, also when its second half begins, and they are let in again once they ask for it. `late=1`:
	they change their mind only while that match is being set up.
]]

return {
	seconds = 2500,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local round, versus = S.service("RoundService"), S.service("VersusService")
		local late = S.opt("late", 0) == 1
		local clients = S.round({ mode = "Versus", map = "Clinton", players = 6 })
		local function half(index: number)
			S.till(function()
				return round:isRunning() and versus:getHalf() == index
			end, 150, "half " .. index)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
			end, 150, "half " .. index .. " is on")
			S.wait(6)
		end
		half(1)
		round:endRound("TeamWipe")
		half(2)
		-- One of each side of that half.
		local others = {}
		for _, side in { "Survivor", "Infected" } do
			for _, c in clients do
				if c.attr("FL_VersusRole") == side then
					table.insert(others, c)
					break
				end
			end
		end
		S.expect(#others == 2, "%d sides have somebody on them", #others)
		round:endRound("TeamWipe")
		S.wait(3)
		for _, c in clients do
			c.fire("RequestMode", if table.find(others, c) and not late then "Campaign" else "Versus")
		end
		S.till(function()
			return S.attr(GA.RoundState) == "Starting"
		end, 150, "the second match")
		if late then
			S.wait(S.opt("after", 0))
			for _, c in others do
				c.fire("RequestMode", "Campaign")
			end
		end
		local function out(tag: string)
			S.expect(S.attr(GA.Mode) == "Versus", "%s: it is %s", tag, tostring(S.attr(GA.Mode)))
			for _, c in others do
				local left = c.get("Player", "LeftMatch") == true
				S.log(
					"%s: %s, %s, %s, side %s",
					tag,
					c.name,
					if left then "out" else "in",
					if c.body() then c.body().Name else "no body",
					tostring(versus:getSide(c.player))
				)
				-- (Whoever had a body already when they changed their mind is in it.)
				if not late or left then
					S.expect(left, "%s: %s asked for another mode and is in it", tag, c.name)
					S.expect(
						c.body() == nil,
						"%s: %s reads the menu and has a body in the fight",
						tag,
						c.name
					)
					S.expect(versus:getSide(c.player) == nil, "%s: %s has a side", tag, c.name)
				end
			end
		end
		half(1)
		out("first half")
		round:endRound("TeamWipe")
		half(2)
		out("second half")
		-- And back in.
		local one = others[1]
		one.fire("RequestMode", "Versus")
		S.wait(20)
		S.expect(
			versus:getSide(one.player) ~= nil and one.get("Player", "LeftMatch") ~= true,
			"%s asks for VERSUS and has no side",
			one.name
		)
	end,
}
