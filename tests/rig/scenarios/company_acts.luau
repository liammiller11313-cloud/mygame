--[[
	company_acts — the owner's buttons at the worst moments of the owner, not of the other: twice on the same person, on two
	in one frame, REMOVE while Roblox is still thinking about a BAN, a Roblox that never answers, the owner dead, on the
	floor, in the film, in the menu while the others play, and gone in the same frame. And whoever was removed knocks at
	the door again and again while the others play: nobody hears of it, no vote and no READY gate waits for them, and
	the round is not theirs any more. People who keep to the rules hear of none of it.
]]

return {
	seconds = 4000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local B = S.use("bouncer_lib")
		local owner = B.owner()
		local names = { "Ana", "Ben", "Cat", "Dan", "Eve", "Fay", "Gil" }
		local all = { owner }
		local P = {}
		for _, name in names do
			P[name] = S.join(name)
			table.insert(all, P[name])
		end
		local round, survivors = S.service("RoundService"), S.service("SurvivorService")
		local director, infected = S.service("DirectorService"), S.service("InfectedService")
		local bouncer = S.service("BouncerService")
		S.round({ clients = all, mode = "Classic", map = "Clinton" })
		S.ready(all, 100)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 100, "the first wave")
		local keep = true
		S.G.core.S.task.spawn(function()
			while keep do
				director:setActive(false)
				infected:despawnAll()
				S.wait(0.5)
			end
		end)
		local function answers(from, id, what)
			local n, last = 0, nil
			for index = from + 1, #owner.news do
				local one = owner.news[index]
				if one.kind == "Done" and one.id == id and (not what or one.what == what) then
					n, last = n + 1, one
				end
			end
			return n, last
		end

		-- ── twice, and two at once ──
		local from = #owner.news
		owner.fire("BouncerAct", { what = "Remove", id = P.Ana.userId })
		owner.fire("BouncerAct", { what = "Remove", id = P.Ana.userId })
		owner.fire("BouncerAct", { what = "Ban", id = P.Ben.userId, span = "Week" })
		S.wait(3)
		S.expect(P.Ana.gone and P.Ben.gone, "both are out")
		S.expect(S.E.bans[P.Ben.userId] and not S.E.bans[P.Ana.userId], "one of them is banned")
		S.expect(answers(from, P.Ana.userId) >= 1 and answers(from, P.Ben.userId) == 1, "an answer for each")

		-- ── REMOVE while Roblox thinks about the BAN of the same one ──
		S.E.banDelay = 9
		from = #owner.news
		owner.fire("BouncerAct", { what = "Ban", id = P.Cat.userId, span = "Day" })
		S.wait(1)
		owner.fire("BouncerAct", { what = "Remove", id = P.Cat.userId })
		S.wait(0.5)
		local n, last = answers(from, P.Cat.userId)
		S.log(
			"REMOVE after BAN, half a second later: %s, %d answers, %s",
			if P.Cat.gone then "out" else "here",
			n,
			last and last.line or "-"
		)
		S.wait(4)
		S.expect(P.Cat.gone, "Cat is still here 5 s after BAN and REMOVE")
		S.wait(6)
		n, last = answers(from, P.Cat.userId, "Ban")
		S.expect(n == 1 and last.ok, "BAN is answered: %s", last and last.line or "-")
		S.expect(S.E.bans[P.Cat.userId] ~= nil, "and Roblox has it")

		-- ── a Roblox that never answers ──
		S.E.banDelay = 100000
		from = #owner.news
		owner.fire("BouncerAct", { what = "Ban", id = P.Dan.userId, span = "Day" })
		S.wait(25)
		S.expect(P.Dan.gone, "Dan is still here")
		n, last = answers(from, P.Dan.userId)
		S.log("Roblox never answers: %d answers after 25 s, %s", n, last and last.line or "-")
		S.E.banDelay = 0.3
		from = #owner.news
		owner.fire("BouncerAct", { what = "Back", id = P.Dan.userId })
		S.wait(3)
		n, last = answers(from, P.Dan.userId, "Back")
		S.expect(
			n == 1 and last.ok,
			"LET BACK IN after a BAN that Roblox never answered: %s",
			last and last.line or "no answer"
		)
		S.expect(not bouncer:isOut(P.Dan.userId), "the door is still shut to Dan")

		-- ── the one who was removed knocks ──
		local eve = P.Eve
		local count = {}
		local open = false
		for _, name in
			{
				"Callout",
				"Subtitle",
				"Notice",
				"SurvivorStateChanged",
				"MapVoteUpdated",
				"PartyState",
				"KillFeed",
			}
		do
			pcall(function()
				eve.on(name, function(payload)
					if open then
						count[name] = (count[name] or 0) + 1
						S.log(
							"Eve hears %s: %s",
							name,
							tostring(
								type(payload) == "table" and (payload.text or payload.line or payload.state)
									or payload
							)
						)
					end
				end)
			end)
		end
		S.wait(12)
		open = true
		for _ = 1, 6 do
			local again = S.join("Ana")
			S.wait(3)
			S.expect(again.gone, "Ana is in")
		end
		open = false
		local loud = 0
		for _, value in count do
			loud += value
		end
		S.expect(loud == 0, "Eve heard %d things of somebody who may not come in", loud)
		S.expect(S.world():FindFirstChild("Ana") == nil, "Ana has a body")
		S.expect(S.attr(GA.RoundState) == "InProgress", "the round goes on")

		-- ── somebody whose line dropped is back before Roblox has taken out the Player it left behind: both go ──
		for _, how in { { what = "Remove" }, { what = "Ban", span = "Day" } } do
			local old = P.Fay
			local new = S.join("Fay")
			S.wait(2)
			S.expect(not old.gone and not new.gone, "there are two of Fay")
			S.E.banKicks = false
			how.id = old.userId
			local done = B.act(owner, how, "Done")
			S.wait(5)
			S.expect(done and done.ok and old.gone and new.gone, "%s: one of the two is still here", how.what)
			S.E.banKicks = true
			B.act(owner, { what = "Back", id = old.userId }, "Done")
			P.Fay = S.join("Fay")
			S.wait(12)
		end

		-- ── the owner on the floor, dead, and gone from the match ──
		local function acts(tag, c)
			local done = B.act(owner, { what = "Remove", id = c.userId }, "Done")
			S.expect(done and done.ok and c.gone, "%s: %s", tag, done and done.line or "no answer")
			local back = B.act(owner, { what = "Back", id = c.userId }, "Done")
			S.expect(back and back.ok, "%s: LET BACK IN", tag)
			S.wait(1)
			local again = S.join(c.name)
			S.wait(2)
			S.expect(not again.gone, "%s: %s cannot come back", tag, c.name)
			P[c.name] = again
			S.wait(10)
			return again
		end
		survivors:incapacitate(owner.player, nil)
		S.wait(1)
		acts("on the floor", P.Fay)
		survivors:kill(owner.player, nil)
		S.wait(1)
		acts("dead", P.Fay)
		owner.fire("LeaveMatch")
		S.wait(1)
		acts("in the menu", P.Fay)
		S.expect(S.attr(GA.RoundState) == "InProgress", "the round goes on without the owner")

		-- ── the owner is gone in the same frame ──
		owner.fire("BouncerAct", { what = "Ban", id = P.Gil.userId, span = "Good" })
		S.wait(0.06)
		S.leave(owner)
		S.wait(6)
		S.expect(P.Gil.gone and S.E.bans[P.Gil.userId], "the ban holds without the owner")
		owner = B.owner()
		local page = B.page(owner)
		S.expect(page and B.row(page.bans, P.Gil.userId) ~= nil, "and is on the page")

		-- ── a new round: nobody waits for whoever was removed ──
		keep = false
		for _ = 1, 30 do
			if S.attr(GA.RoundState) ~= "InProgress" then
				break
			end
			round:endRound("TeamWipe")
			S.wait(1)
		end
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 120, "the lobby")
		S.wait(3)
		local here = { owner, eve, P.Fay }
		for _, c in here do
			c.fire("RequestMode", "Campaign")
		end
		S.G.core.S.task.spawn(function()
			for _ = 1, 40 do
				S.join("Ana")
				S.wait(2)
			end
		end)
		S.till(function()
			return S.attr(GA.RoundState) ~= "Lobby"
		end, 90, "the next round while Ana knocks")
		S.wait(2)
		-- In the film.
		local fay = P.Fay
		local done = B.act(owner, { what = "Remove", id = fay.userId }, "Done")
		S.expect(done and done.ok and fay.gone, "in the film")
		S.till(function()
			return owner.root() and eve.root()
		end, 60, "their bodies")
		S.ready({ owner, eve }, 100)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 60, "the gate opens while Ana knocks")
		S.expect(S.errors() == 0, "%d errors", S.errors())
	end,
}
