--[[
	last_evening_late — a special that found no place is tried for again for some seconds (DirectorService, TRY_FOR). In
	those seconds things change: a silence begins, the wave has as many specials as it may have, the wave is over. Then
	it does not come after all, as one that is asked for in that moment would not; and with nothing changed it does.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local clients = S.round({ map = "Zombieville", players = 4 })
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 120, "the first wave")
		S.expect(S.use("checks").switch("God:on"))
		local director, infected = S.service("DirectorService"), S.service("InfectedService")
		-- Nothing by itself: only what is asked for here.
		director._updateSpecials = function() end
		local budget = director._budget
		local shut = false
		local place = director._placeFor
		director._placeFor = function(self, request, now)
			if shut and request.source == "special" then
				return nil, "shut for this test"
			end
			return place(self, request, now)
		end
		local function count(): number
			return director:_aliveSpecials()
		end
		local function clear()
			for _, body in S.K.infected() do
				body.model:Destroy()
			end
			S.wait(1)
		end
		local function try(what: string, change: () -> (), comes: boolean)
			clear()
			budget.maxSpecialsAlive = 1
			budget.isBreather = false
			S.expect(count() == 0, "%s: %d are there before", what, count())
			shut = true
			director:_enqueue("special", "Spitter", nil, nil)
			S.wait(2)
			S.expect(
				director:_queuedCount("special") == 1,
				"%s: it is not tried for any more after 2 s",
				what
			)
			change()
			local before = count()
			S.wait(0.5)
			shut = false
			S.wait(4)
			local came = count() - before
			S.log("%s: %d came", what, came)
			S.expect(came == (if comes then 1 else 0), "%s: %d came", what, came)
			S.attr(GA.HushUntil, 0)
			S.expect(director:_queuedCount("special") == 0, "%s: it is still in the queue", what)
		end
		try("nothing changes", function() end, true)
		try("a silence", function()
			director:hush(8)
		end, false)
		try("as many as the wave may have", function()
			local at = clients[1].root().Position + vector.create(20, 2, 0)
			S.expect(infected:spawn("Tongue", at) ~= nil, "no Tongue")
		end, false)
		try("nothing changes, again", function() end, true)
	end,
}
