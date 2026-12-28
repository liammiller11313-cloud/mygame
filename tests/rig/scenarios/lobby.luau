--[[
	lobby — two players join, load, pick Classic, vote for a map; the round starts on that map with both of them in it.
	Then both leave, and the server is an empty lobby again.
]]

return {
	seconds = 400,
	run = function(S)
		local map = S.opt("map", "Clinton")
		local clients = S.round({ map = map, players = 2 })
		local a, b = clients[1], clients[2]
		S.expect(S.attr("FL_Mode") == "Classic", "the mode is %s", tostring(S.attr("FL_Mode")))
		for _, c in clients do
			S.expect(c.state() == "Healthy", "%s is %s", c.name, tostring(c.state()))
			S.expect(
				(c.get("Loadout", "PrimaryId") or "") ~= "" or (c.get("Loadout", "SecondaryId") or "") ~= "",
				"%s has no gun",
				c.name
			)
			S.expect((c.count.RoundStateChanged or 0) > 0, "%s was never told of the round", c.name)
		end
		S.wait(10)
		S.leave(a)
		S.wait(5)
		S.expect(S.attr("FL_RoundState") ~= "Lobby", "the round ended although %s is still in it", b.name)
		S.leave(b)
		S.till(function()
			return S.attr("FL_RoundState") == "Lobby"
		end, 90, "an empty server is a lobby again")
	end,
}
