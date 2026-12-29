--[[
	stairs_studio — the same in a Studio: nothing is sent to Roblox, it stands in the Output; and FL_DebugTest "Stairs",
	which says where everybody is, "Stairs:new", which puts everybody on the first step, and "Intro:BigSkip".
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local a = S.join("Ana", { keepFilm = true })
		S.till(function()
			return a.loaded and S.service("ProfileService"):isReady(a.player)
		end, 120, "a profile")
		local function switch(word: string)
			S.world():SetAttribute("FL_DebugTest", word)
			S.wait(0.5)
		end
		S.service("ProfileService"):getLifetime(a.player).rounds = 0
		S.expect(S.printed("[Stairs] Ana: 1 Came in") ~= nil, "the first step stands in the Output")
		a.fire("MenuSeen")
		S.wait(0.5)
		switch("Stairs")
		S.expect(S.printed("Ana: 2 of 9, SEES THE MENU") ~= nil, "the switch says where she is")
		switch("Stairs:nonsense")
		S.expect(S.printed("it is Stairs, or Stairs:new") ~= nil, "and what it can be")

		-- Somebody with rounds, and how a tester gets the whole of it.
		local life = S.lib("Config/LeaderboardConfig").blankLifetime()
		life.rounds = 30
		S.E.poke("FL_Profiles_v1", "player_7009", { version = 1, dollars = 100, lifetime = life })
		local b = S.join("Ben", { userId = 7009 })
		S.till(function()
			return b.loaded and S.service("ProfileService"):isReady(b.player)
		end, 120, "a profile")
		switch("Stairs")
		S.log("%s", tostring(S.printed("Ben: ")))
		S.expect(S.printed("Ben: not counted, 30 finished rounds before they came") ~= nil, "Ben is not new")
		switch("Stairs:new")
		S.expect(S.printed("[Stairs] Ben: 2 Sees the menu") ~= nil, "and now he is counted as new")
		local clients = S.round({ mode = "Classic", map = "Clinton", clients = { a, b } })
		S.ready(clients)
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress"
		end, 200, "the first wave")
		S.wait(1.5)
		S.service("RoundService"):endRound("TeamWipe")
		S.wait(1)
		S.expect(S.printed("[Stairs] Ben: 7 First round over") ~= nil, "to the end of a round")
		S.expect(S.printed("[Stairs] Ben: RoundEnd 1 (Classic, Clinton") ~= nil, "which is there as well")
		S.expect(#S.E.charts == 0, "%d events went out of a Studio", #S.E.charts)

		switch("Intro:BigSkip")
		S.expect(a.attr("FL_Intro") == "Test:BigSkip", "the film with the large SKIP is asked for")
		switch("Intro:big")
		S.expect(S.printed("it is Intro, or Intro:BigSkip") ~= nil, "and nothing else")
	end,
}
