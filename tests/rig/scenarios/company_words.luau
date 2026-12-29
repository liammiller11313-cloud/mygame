--[[
	company_words — eight people who all talk at once, and a filter of Roblox's that is slow, or answers not at all: a line
	that comes too late is about a moment that is over, so it is not said and its sender reads why; nobody is left without
	a voice by a question Roblox never answers; and whoever dies, leaves the match or closes the game while it is asked
	is heard as they are heard otherwise.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local CalloutConfig = S.lib("Config/CalloutConfig")
		local survivors = S.service("SurvivorService")
		local clients = S.round({ map = "Clinton", players = 8 })
		S.ready(clients)
		S.expect(checks.switch("God:on"))
		S.expect(checks.switch("Calm:on"))
		local heard, notices = {}, {}
		for _, c in clients do
			heard[c], notices[c] = {}, {}
			c.on("Callout", function(payload)
				if payload.auto == nil then
					table.insert(heard[c], {
						at = S.now(),
						who = payload.player,
						phrase = payload.phrase,
						refused = payload.refused,
					})
				end
			end)
			c.on("Notice", function(payload)
				table.insert(notices[c], payload.text)
			end)
		end
		local function clear()
			for _, c in clients do
				table.clear(heard[c])
				table.clear(notices[c])
			end
		end
		local plain = S.E.filter
		local ana, ben, cat, dan, eve = clients[1], clients[2], clients[3], clients[4], clients[5]

		-- ── all eight, all the time, for a minute ──
		clear()
		local from = S.now()
		while S.now() - from < 60 do
			for i, c in clients do
				c.fire("SendCallout", (math.floor(S.now()) + i) % 8 + 1)
			end
			S.wait(0.1)
		end
		S.wait(1)
		for _, c in clients do
			local last, lines = {}, 0
			for _, one in heard[c] do
				if not one.refused then
					lines += 1
					local before = last[one.who]
					S.expect(
						not before or one.at - before >= 9.99,
						"%.2f s between two lines of one",
						before and one.at - before or 0
					)
					last[one.who] = one.at
				end
			end
			S.expect(
				lines >= 40 and lines <= 56,
				"%s heard %d lines of eight people in a minute",
				c.name,
				lines
			)
		end
		S.wait(11)

		-- ── a filter that takes eight seconds ──
		local lag = 8
		S.E.filter = function(text)
			S.wait(lag)
			return plain(text)
		end
		-- (Lines nobody has said yet would be asked anew: this is somebody new to them.)
		local late = clients[8]
		S.leave(late)
		S.wait(1)
		late = S.join("Hal")
		clients[8] = late
		heard[late], notices[late] = {}, {}
		late.on("Callout", function(payload)
			if payload.auto == nil then
				table.insert(
					heard[late],
					{ at = S.now(), who = payload.player, phrase = payload.phrase, refused = payload.refused }
				)
			end
		end)
		late.on("Notice", function(payload)
			table.insert(notices[late], payload.text)
		end)
		S.till(function()
			return late.loaded
		end, 30, "Hal is back")
		survivors:spawnSurvivor(late.player)
		S.wait(2)
		clear()
		from = S.now()
		late.fire("SendCallout", 1)
		S.wait(9.5)
		local one = heard[ben][1]
		S.expect(one == nil, "HELP came %.1f s after it was chosen", one and one.at - from or 0)
		S.expect(
			heard[late][1] and heard[late][1].refused and #heard[late] == 1,
			"Hal was not told once that nobody heard it (%d)",
			#heard[late]
		)
		S.expect(
			#notices[late] == 1 and notices[late][1] == CalloutConfig.NotSent,
			"Hal reads: %s",
			table.concat(notices[late], ", ")
		)
		-- And now Roblox has answered, so it goes at once.
		clear()
		late.fire("SendCallout", 1)
		S.wait(0.5)
		S.expect(#heard[ben] == 1, "the second time it is not there at once")

		-- ── one that never answers ──
		S.wait(11)
		lag = 100000
		clear()
		late.fire("SendCallout", 2)
		S.wait(12)
		S.expect(#notices[late] == 1, "and never answered: Hal reads %d lines", #notices[late])
		lag = 0
		late.fire("SendCallout", 3)
		S.wait(1)
		S.expect(#heard[ben] == 1 and heard[ben][1].phrase == 3, "Hal has no voice any more")

		-- ── what happens to them while it is asked ──
		lag = 2
		local function other(name)
			local c = S.join(name)
			S.till(function()
				return c.loaded
			end, 30, name .. " is there")
			survivors:spawnSurvivor(c.player)
			S.wait(2)
			clear()
			return c
		end
		S.leave(late)
		clients[8] = nil
		S.wait(0.5)
		S.expect(checks.switch("God:off"))
		local ida = other("Ida")
		ida.fire("SendCallout", 1)
		S.wait(0.5)
		survivors:kill(ida.player, nil)
		S.wait(3)
		S.expect(#heard[ben] == 1, "whoever dies while it is asked is not heard (%d)", #heard[ben])
		S.wait(9)
		clear()
		ida.fire("SendCallout", 2)
		S.wait(0.5)
		ida.fire("LeaveMatch")
		S.wait(3)
		S.expect(#heard[ben] == 0, "whoever has left the match is heard in it")
		S.leave(ida)
		S.wait(0.5)
		local joe = other("Joe")
		joe.fire("SendCallout", 3)
		S.wait(0.5)
		S.leave(joe)
		S.wait(0.2)
		joe = other("Joe")
		S.wait(3)
		S.expect(#heard[ben] == 0, "whoever has closed the game is heard")
		joe.fire("SendCallout", 3)
		S.wait(3)
		S.expect(#heard[ben] == 1, "and back in it they are not")

		-- ── the round ends, and the next one begins, while it is asked ──
		S.wait(9)
		clear()
		lag = 3
		joe.fire("SendCallout", 4)
		S.wait(0.2)
		S.service("RoundService"):endRound("Victory")
		S.wait(4)
		local count = #heard[ben]
		S.log("over the results a line of the round is heard %d times", count)
		S.expect(S.errors() == 0, "%d errors", S.errors())
		local _ = { ana, cat, dan, eve }
	end,
}
