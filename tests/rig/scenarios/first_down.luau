--[[
	first_down — nobody's profile can be read (run it with datastore=down): it says 0 rounds of everybody, so nobody is
	paid for a first match or given anything to start with, nothing goes into the book, and nothing is written.
]]

return {
	seconds = 900,
	run = function(S)
		if not S.E.dataDown then
			S.log("the store works: nothing to see here (datastore=down)")
			return
		end
		S.allow("502: API Services rejected request")
		local GA = S.lib("Net/Attributes").Game
		local profiles = S.service("ProfileService")
		local ana = S.join("Ana")
		S.till(function()
			return profiles:isReady(ana.player)
		end, 150, "a profile to play with")
		S.expect(profiles:isDegraded(ana.player), "the profile was read")
		local clients = S.round({ map = "Clinton", clients = { ana } })
		S.wait(2)
		local bag = S.service("InventoryService")
		S.expect(
			not bag:getItem(ana.player, "Health") and not bag:getItem(ana.player, "Pills"),
			"there is something in the bag"
		)
		S.ready(clients)
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress" and (S.attr(GA.WaveIndex) or 0) >= 1
		end, 200, "the first wave")
		S.service("RoundService"):endRound("TeamWipe")
		S.wait(3)
		local paid = ana.last.RoundPayout and ana.last.RoundPayout[1]
		S.expect(paid and paid.first == nil, "a first match was paid to somebody nobody knows")
		S.expect(
			profiles:getLifetime(ana.player).longestRound == 0,
			"the round is in a book that is not kept"
		)
		S.leave(ana)
		S.wait(60)
		S.expect(next((S.E.data or {}).FL_Profiles_v1 or {}) == nil, "something was written")
	end,
}
