--[[
	weld_late — Roblox answers a BAN or a LET BACK IN after the owner has already done the next thing with the same person (an
	act waits for the one before it for twenty seconds and no longer). What was done last stands: a BAN that fails late takes
	nothing back that a second BAN has done, and puts nobody out who was let back in; one that goes through late is lifted
	again for somebody who was let back in. The owner hears of the last act and of no other. And two Players of one person,
	after a dropped line: what stands against the old one is not lost when the new one goes as well.
]]

return {
	seconds = 900,
	run = function(S)
		local E, B = S.E, S.use("bouncer_lib")
		local owner = B.owner()
		local ana, ben, cat, dan = S.join("Ana"), S.join("Ben"), S.join("Cat"), S.join("Dan")
		S.wait(4)
		local service = S.service("BouncerService")
		local function late(down)
			E.banDelay, E.banDown = 30, down
		end
		local function soon()
			E.banDelay, E.banDown = 0.3, false
		end
		local function answers(from, id)
			local n = 0
			for index = from + 1, #owner.news do
				local one = owner.news[index]
				n += if one.kind == "Done" and one.id == id then 1 else 0
			end
			return n
		end

		-- ── BAN, no answer, BAN again; and then the first one fails ──
		late(true)
		owner.fire("BouncerAct", { what = "Ban", id = ana.userId, span = "Day" })
		S.wait(21)
		S.expect(ana.gone, "Ana is out, answer or no answer")
		soon()
		local from = #owner.news
		local done = B.act(owner, { what = "Ban", id = ana.userId, span = "Day" }, "Done")
		S.expect(done and done.ok, "the second BAN goes through: %s", done and done.line or "-")
		S.wait(12)
		S.expect(answers(from, ana.userId) == 1, "%d answers about Ana", answers(from, ana.userId))
		-- Let back in from another server, as in bouncer_lifted.
		S.wait(62)
		E.bans[ana.userId] = nil
		local page = E.peek("FL_Bans_v1", "bans")
		for index = #page.list, 1, -1 do
			if page.list[index].i == ana.userId then
				table.remove(page.list, index)
			end
		end
		E.poke("FL_Bans_v1", "bans", page)
		local back = S.join("Ana")
		S.wait(2)
		S.expect(not back.refused and not back.gone, "Ana was let back in from another server, and not here")

		-- ── BAN, no answer, LET BACK IN; and then the BAN fails ──
		late(true)
		owner.fire("BouncerAct", { what = "Ban", id = ben.userId, span = "Week" })
		S.wait(21)
		soon()
		from = #owner.news
		done = B.act(owner, { what = "Back", id = ben.userId }, "Done")
		S.expect(done and done.ok, "LET BACK IN: %s", done and done.line or "-")
		back = S.join("Ben")
		S.wait(12)
		S.expect(not back.gone and not service:isOut(ben.userId), "Ben was let back in, and put out again")
		S.expect(answers(from, ben.userId) == 1, "%d answers about Ben", answers(from, ben.userId))

		-- ── the same, and the BAN goes through after all ──
		late(false)
		owner.fire("BouncerAct", { what = "Ban", id = cat.userId, span = "Good" })
		S.wait(21)
		soon()
		from = #owner.news
		done = B.act(owner, { what = "Back", id = cat.userId }, "Done")
		S.expect(done and done.ok, "LET BACK IN: %s", done and done.line or "-")
		S.wait(20)
		S.expect(E.bans[cat.userId] == nil, "Cat was let back in, and is banned for good")
		S.expect(B.row(B.page(owner).bans, cat.userId) == nil, "and stands on the page")
		back = S.join("Cat")
		S.wait(3)
		S.expect(not back.refused and not back.gone, "Cat cannot come back")
		S.expect(answers(from, cat.userId) == 1, "%d answers about Cat", answers(from, cat.userId))

		-- ── LET BACK IN, no answer, BAN again: this server stays shut ──
		done = B.act(owner, { what = "Ban", id = dan.userId, span = "Day" }, "Done")
		S.expect(done and done.ok, "Dan is banned")
		late(false)
		owner.fire("BouncerAct", { what = "Back", id = dan.userId })
		S.wait(21)
		soon()
		done = B.act(owner, { what = "Ban", id = dan.userId, span = "Good" }, "Done")
		S.expect(done and done.ok, "Dan is banned again")
		S.wait(12)
		S.expect(service:isOut(dan.userId), "an old LET BACK IN has opened the door to Dan")
		S.expect(B.row(B.page(owner).bans, dan.userId) ~= nil, "and has taken Dan off the page")

		-- ── two Players of one person, something against each, and both go ──
		S.wait(5)
		local old = S.join("Eve")
		S.wait(2)
		B.note(old, "Air")
		S.wait(3)
		local new = S.join("Eve")
		S.wait(2)
		B.note(new, "Wall")
		S.wait(1)
		S.leave(old)
		S.wait(1)
		-- (As if MoveWatch heard of it before BouncerService, which is nobody's business.)
		S.module("Security/Watchbook").forget(new.player)
		S.leave(new)
		S.wait(1)
		local row = B.row(B.page(owner).left, new.userId)
		local kinds = {}
		for _, note in row and row.notes or {} do
			kinds[note.kind] = note.count
		end
		S.expect(
			kinds.Air == 1 and kinds.Wall == 1,
			"against Eve: FLEW %s, WALL %s",
			tostring(kinds.Air),
			tostring(kinds.Wall)
		)
		S.expect(S.errors() == 0, "%d errors", S.errors())
	end,
}
