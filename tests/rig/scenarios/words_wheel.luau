--[[
	words_wheel — the message wheel on the server (SurvivorService): a line goes to everybody on this side as its number;
	ten seconds between two from one player, whatever their game sends; pings are as quick as ever and cost no line their
	turn; Roblox's filter is asked once for each line and player; and what comes of a filter that takes words out, does
	not answer, answers late, or answers when nobody is there any more.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local CalloutConfig = S.lib("Config/CalloutConfig")
		if not CalloutConfig.ByTheRules then
			S.log("the rules are off in this tree: nothing to see here")
			return
		end
		local E = S.E
		local plain = E.filter
		local asked = {}
		E.filter = function(text)
			table.insert(asked, text)
			return plain(text)
		end

		local clients = S.round({ map = "Clinton", players = 3 })
		local ana, ben, cat = clients[1], clients[2], clients[3]
		S.ready(clients)
		S.expect(checks.switch("God:on"))
		S.expect(checks.switch("Calm:on"))

		-- What each hears that somebody has pressed for.
		local heard = {}
		for _, c in clients do
			heard[c] = {}
			c.on("Callout", function(payload)
				if payload.auto == nil then
					table.insert(heard[c], {
						at = S.now(),
						who = payload.player,
						phrase = payload.phrase,
						kind = payload.kind,
						refused = payload.refused,
						payload = payload,
					})
				end
			end)
		end
		local function clear()
			for _, c in clients do
				table.clear(heard[c])
			end
			table.clear(asked)
		end
		local notices = {}
		ana.on("Notice", function(payload)
			table.insert(notices, payload)
		end)
		local function ping(c)
			local at = c.root().Position + vector.create(0, 0, -6)
			c.fire("PingLocation", { position = at })
		end

		-- ── one line, and the next ──
		clear()
		ana.fire("SendCallout", 1)
		S.wait(0.6)
		for _, c in clients do
			local one = heard[c][1]
			S.expect(
				#heard[c] == 1 and one.phrase == 1 and one.who == ana.player,
				"%s heard %d",
				c.player.Name,
				#heard[c]
			)
			S.expect(one and one.payload.line == nil and one.payload.text == nil, "words travel")
			S.expect(one and not one.refused, "it was refused")
		end
		S.expect(#asked == 1 and asked[1] == "Help", "the filter was asked %d times", #asked)

		-- Everything a changed game can send: every frame for a minute, any line.
		clear()
		local from = S.now()
		while S.now() - from < 60 do
			ana.fire("SendCallout", ({ 1, 2, 3, 5 })[math.random(1, 4)])
			S.wait(0.05)
		end
		S.wait(1)
		local last = nil
		for _, one in heard[ben] do
			S.expect(one.who == ana.player, "somebody else spoke")
			if last then
				S.expect(one.at - last >= 9.99, "only %.2f s between two lines", one.at - last)
			end
			last = one.at
		end
		S.log("a minute of hammering: %d lines", #heard[ben])
		S.expect(#heard[ben] >= 5 and #heard[ben] <= 7, "%d lines in a minute", #heard[ben])
		S.expect(#asked <= 3, "the filter was asked %d times", #asked)

		-- Nonsense.
		S.wait(11)
		clear()
		for _, bad in { 0, 9, -1, 1.5, 0 / 0, math.huge, "1", true, {} } do
			ana.fire("SendCallout", bad)
		end
		S.wait(1)
		S.expect(#heard[ben] == 0, "nonsense was said")
		ana.fire("SendCallout", 2)
		S.wait(0.6)
		S.expect(#heard[ben] == 1 and heard[ben][1].phrase == 2, "a good one after it was not")

		-- ── pings: as quick as they are, and a line in between is on their clock as before ──
		clear()
		S.wait(2)
		for _ = 1, 4 do
			ping(ana)
			S.wait(1.65)
		end
		S.expect(#heard[ben] == 4, "%d of 4 pings within the ten seconds", #heard[ben])
		S.wait(4)
		clear()
		ping(ana)
		S.wait(1.65)
		ana.fire("SendCallout", 3)
		S.wait(1.65)
		ping(ana)
		S.wait(0.5)
		S.expect(
			#heard[ben] == 3 and heard[ben][2].phrase == 3 and heard[ben][3].kind ~= nil,
			"ping, line, ping are %d",
			#heard[ben]
		)

		-- ── asked once for each ──
		clear()
		ben.fire("SendCallout", 3)
		S.wait(10.2)
		ben.fire("SendCallout", 3)
		S.wait(0.3)
		S.expect(#heard[ana] == 2, "Ben said it %d times", #heard[ana])
		S.expect(#asked == 1, "the filter was asked %d times for one line of Ben's", #asked)

		-- ── it takes words out ──
		clear()
		table.clear(notices)
		E.filter = function(text)
			table.insert(asked, text)
			return if text == "Thanks" then "######" else text
		end
		cat.fire("SendCallout", 4)
		S.wait(0.6)
		S.expect(#heard[ben] == 0 and #heard[ana] == 0, "a line with a word taken out was said")
		S.expect(#heard[cat] == 1 and heard[cat][1].refused == true, "Cat was not told")
		S.expect(
			cat.last.Notice and cat.last.Notice[1].text == CalloutConfig.NotAllowed,
			"Cat read no reason"
		)
		S.expect(cat.last.Notice[1].no == true, "without the sound of a no")
		S.expect(#notices == 0, "somebody else read it")
		-- It cost no turn: another goes out as soon as the short clock is through.
		S.wait(1.1)
		cat.fire("SendCallout", 5)
		S.wait(0.6)
		S.expect(#heard[ben] == 1 and heard[ben][1].phrase == 5, "the next line had to wait")
		S.wait(10)
		clear()
		cat.fire("SendCallout", 4)
		S.wait(0.6)
		S.expect(#asked == 0, "it was asked again about a line it had refused")
		S.expect(#heard[cat] == 1 and heard[cat][1].refused == true, "the second time")

		-- ── it does not answer ──
		clear()
		E.filterDown = true
		ana.fire("SendCallout", 6)
		S.wait(1.5)
		S.expect(#heard[ben] == 0, "a line nobody has looked at was said")
		S.expect(notices[#notices] and notices[#notices].text == CalloutConfig.NotSent, "Ana read no reason")
		E.filterDown = false
		S.wait(0.3)
		ana.fire("SendCallout", 6)
		S.wait(0.6)
		S.expect(#heard[ben] == 1 and heard[ben][1].phrase == 6, "once it answers again the line is said")
		-- A line it has let through before does not need it any more.
		S.wait(10)
		clear()
		E.filterDown = true
		ana.fire("SendCallout", 6)
		S.wait(0.3)
		S.expect(#heard[ben] == 1, "a line that is known waited for the filter")
		-- Once is not at all: the second try brings it.
		S.wait(10)
		clear()
		local tries = 0
		E.filterDown = function()
			tries += 1
			return tries == 1
		end
		ana.fire("SendCallout", 7)
		S.wait(1.2)
		S.expect(tries == 2 and #heard[ben] == 1, "%d tries, %d heard", tries, #heard[ben])
		E.filterDown = false

		-- ── the tester's switch, and its way back ──
		S.wait(10)
		clear()
		S.expect(checks.switch("Words:silent"))
		ana.fire("SendCallout", 1)
		S.wait(1.8)
		S.expect(#heard[ben] == 0 and notices[#notices].text == CalloutConfig.NotSent, "Words:silent")
		S.expect(checks.switch("Words:blocked"))
		ana.fire("SendCallout", 1)
		S.wait(1.8)
		S.expect(#heard[ben] == 0 and notices[#notices].text == CalloutConfig.NotAllowed, "Words:blocked")
		S.expect(checks.switch("Words:off"))
		ana.fire("SendCallout", 1)
		S.wait(0.5)
		S.expect(#heard[ben] == 1, "Words:off")

		-- ── gone while it is asked ──
		clear()
		cat.fire("SendCallout", 8)
		S.wait(0.07)
		S.leave(cat)
		S.wait(1)
		S.expect(#heard[ben] == 0, "somebody who has left still speaks")

		-- ── and dead they talk on, as they always could ──
		S.expect(checks.switch("God:off"))
		S.wait(10)
		clear()
		S.service("SurvivorService"):kill(ana.player)
		S.wait(1)
		S.log("Ana is %s", tostring(ana.state()))
		ana.fire("SendCallout", 1)
		S.wait(0.6)
		S.expect(#heard[ben] == 1 and heard[ben][1].phrase == 1, "the dead cannot say a line")
	end,
}
