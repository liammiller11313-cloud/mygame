--[[
	bouncer_strangers — whoever is no owner of the game, with a client of their own making, against REMOVE and BAN: every
	act there is and nonsense, two hundred of them, and nothing is answered and nobody is out. Nothing of it reaches
	anybody but the owner, whatever happens, in no message and no attribute. And the owner's own client gone mad: an
	owner stays, whoever asks, numbers that are none do nothing, and a flood is cut short. `studio=true` is the same in
	Studio, where Roblox bans nobody and nothing is written.
]]

return {
	seconds = 600,
	run = function(S)
		local E, B = S.E, S.use("bouncer_lib")
		local studio = S.opt("studio", false) == true
		local owner = B.owner()
		local ana, ben = S.join("Ana"), S.join("Ben")
		local heard = 0
		for _, c in { ana, ben } do
			c.on("BouncerNews", function()
				heard += 1
			end)
		end
		S.wait(4)
		local before = {}
		for name in ben.player:GetAttributes() do
			before[name] = true
		end
		for _, kind in { "Fast", "Far", "Air", "Wall", "Shots", "Hits", "Reach", "Flood", "Pass" } do
			B.note(ben, kind, 9)
		end
		S.wait(1)
		for name in ben.player:GetAttributes() do
			S.expect(before[name], "a note made the attribute %s", name)
		end

		-- ── a stranger ──
		local acts = {
			{ what = "Look" },
			{ what = "Page" },
			{ what = "Find", name = "Ben" },
			{ what = "Remove", id = ben.userId },
			{ what = "Ban", id = ben.userId, span = "Good" },
			{ what = "Back", id = ben.userId },
			{ what = "Remove", id = owner.userId },
		}
		for _ = 1, 30 do
			for _, act in acts do
				ana.fire("BouncerAct", act)
			end
		end
		ana.fire("BouncerAct")
		ana.fire("BouncerAct", "Remove", ben.userId)
		ana.fire("BouncerAct", owner.player, { what = "Remove", id = ben.userId })
		S.wait(5)
		S.expect(not ben.gone and not owner.gone and #E.banCalls == 0, "a stranger did something")
		S.expect(heard == 0, "a stranger was answered %d times", heard)
		S.expect(not S.service("BouncerService"):isOut(ben.userId), "Ben is out")

		-- ── the owner against themselves, and nonsense ──
		local count = #owner.news
		for _, id in { owner.userId, 0, 0 / 0, math.huge, 1.5, "1001", {}, true } do
			owner.fire("BouncerAct", { what = "Remove", id = id })
			S.wait(0.8)
			owner.fire("BouncerAct", { what = "Ban", id = id, span = "Good" })
			S.wait(0.8)
		end
		S.wait(8)
		for _, act in
			{
				{ what = "Ban", id = ben.userId },
				{ what = "Ban", id = ben.userId, span = "Year" },
				{ what = "Ban", id = ben.userId, span = -1 },
				{ what = "Shoot", id = ben.userId },
				{ id = ben.userId },
				{ what = "Find", name = 5 },
				{ what = "Find", name = string.rep("a", 5000) },
			}
		do
			owner.fire("BouncerAct", act)
		end
		S.wait(3)
		S.expect(#owner.news == count and not owner.gone and not ben.gone, "nonsense did something")
		S.expect(#E.banCalls == 0, "Roblox was asked")
		-- A negative number is nobody this server has.
		S.wait(8)
		local gone = B.act(owner, { what = "Remove", id = -5 }, "Done")
		S.expect(gone and not gone.ok, "somebody who never was is out")
		S.wait(10)
		count = #owner.news
		for _ = 1, 400 do
			owner.fire("BouncerAct", { what = "Look" })
		end
		S.wait(3)
		S.expect(#owner.news - count <= 15, "a flood was answered %d times", #owner.news - count)
		S.wait(10)

		-- ── and one real act, which nobody else hears of ──
		local done = B.act(owner, { what = "Ban", id = ben.userId, span = "Day" }, "Done")
		S.wait(6)
		S.expect(ben.gone and heard == 0, "Ben is out and nobody was told")
		if studio then
			S.expect(
				not done.ok and string.find(done.line, "STUDIO", 1, true),
				"Studio says so: %s",
				done.line
			)
			S.expect(#E.banCalls == 0 and next(E.data["FL_Bans_v1"] or {}) == nil, "Studio wrote something")
			local page = B.page(owner)
			S.expect(page.studio and #page.left == 1 and page.left[1].out, "the page in Studio")
			S.expect(B.act(owner, { what = "Back", id = ben.userId }, "Done").ok, "and back")
			S.attr("FL_DebugTest", "Bouncer")
			S.wait(1)
			page = B.page(owner)
			S.expect(#page.left == 4, "the test switch: %d have left", #page.left)
			local id = page.left[1].id
			S.wait(6)
			S.expect(B.act(owner, { what = "Remove", id = id }, "Done").ok, "one of them is removed")
			S.expect(B.act(owner, { what = "Ban", id = id, span = "Good" }, "Done").ok == false, "and banned")
		else
			S.expect(done.ok, "'%s'", done.line)
		end
		-- An owner who has left is forgotten, and no longer sent anything.
		owner.fire("BouncerAct", { what = "Look" })
		S.wait(1)
		S.leave(owner)
		B.note(ana, "Fast", 2)
		S.wait(4)
		S.expect(heard == 0, "a note went to a stranger")
	end,
}
