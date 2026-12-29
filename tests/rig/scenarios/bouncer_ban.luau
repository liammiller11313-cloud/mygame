--[[
	bouncer_ban — REMOVE, BAN and LET BACK IN on the server (Security/BouncerService): who is out and for how long, what
	Roblox is asked for, what is kept of it and what the page says; brothers and sisters after a day's ban and after one
	for good; a ban that is over; Roblox refusing in every way it can; a store that is down and comes back; two servers.
	Every person is somebody who comes, plays no round and is acted on.
]]

local STORE = "FL_Bans_v1"

return {
	seconds = 2500,
	run = function(S)
		local E, B = S.E, S.use("bouncer_lib")
		local clock = S.G.core.S.os
		local function lastCall()
			return E.banCalls[#E.banCalls]
		end
		local function stored(): { any }
			local page = E.peek(STORE, "bans")
			return page and page.list or {}
		end
		local function kept(id)
			for _, one in stored() do
				if one.i == id then
					return one
				end
			end
			return nil
		end

		local owner = B.owner()
		local ana, ben, cat, dan = S.join("Ana"), S.join("Ben"), S.join("Cat"), S.join("Dan")
		S.wait(4)
		local service = S.service("BouncerService")

		-- ── what the owner reads beside a name ──
		B.note(ben, "Fast", 3.14)
		S.wait(3)
		B.note(ben, "Fast", 2)
		B.note(ben, "Air")
		local here = B.act(owner, { what = "Look" }, "Here")
		local row = here and B.row(here.list, ben.userId)
		S.expect(here and #here.list == 1 and row, "only Ben is in the book")
		local Config = S.lib("Config/BouncerConfig")
		local words = row and Config.words(row.notes) or ""
		S.expect(words == "FLEW  ·  TOO FAST ×2, UP TO 3.1 TIMES", "the words: '%s'", words)
		local before = #owner.news
		B.note(cat, "Wall")
		S.wait(2.5)
		S.expect(
			#owner.news == before + 1 and B.row(owner.news[#owner.news].list, cat.userId),
			"what is noticed while the owner looks comes by itself, once"
		)
		owner.fire("BouncerAct", { what = "Away" })
		S.wait(0.5)
		before = #owner.news
		B.note(cat, "Reach")
		S.wait(3)
		S.expect(#owner.news == before, "and not after they have looked away")

		-- ── REMOVE ──
		local done = B.act(owner, { what = "Remove", id = ana.userId }, "Done")
		S.wait(1)
		S.expect(
			done and done.ok and done.line == "ANA IS OUT OF THIS SERVER.",
			"REMOVE says '%s'",
			done and done.line
		)
		S.expect(ana.gone and ana.kicked == Config.Told, "Ana was sent away with '%s'", tostring(ana.kicked))
		S.expect(service:isOut(ana.userId) and not service:isOut(ben.userId), "isOut")
		S.expect(#E.banCalls == 0, "Roblox was asked for a ban")
		local again = S.join("Ana")
		S.wait(2)
		S.expect(again.gone and again.kicked == Config.ToldAgain, "Ana came back into this server")
		local page = B.page(owner)
		row = B.row(page.left, ana.userId)
		S.expect(row and row.out and row.name == "Ana", "Ana is on the page as removed")
		S.expect(#page.left == 1 and page.bans and #page.bans == 0, "and nobody else is")
		done = B.act(owner, { what = "Back", id = ana.userId }, "Done")
		S.expect(done and done.ok and #E.banCalls == 0, "LET BACK IN after REMOVE asks Roblox for nothing")
		again = S.join("Ana")
		S.wait(2)
		S.expect(not again.gone, "Ana may come back")
		page = B.page(owner)
		S.expect(#page.left == 0, "whoever is here is not among those who left")

		-- ── BAN for a day, a week and for good ──
		done = B.act(owner, { what = "Ban", id = ben.userId, span = "Day" }, "Done")
		S.wait(1)
		S.expect(
			done and done.ok and done.line == "BEN IS BANNED FOR 1 DAY.",
			"BAN says '%s'",
			done and done.line
		)
		S.expect(
			ben.gone and ben.kicked == Config.span("Day").told,
			"Ben is out, with '%s'",
			tostring(ben.kicked)
		)
		local call = lastCall()
		S.expect(
			call.how.duration == 86400 and call.how.universe and call.how.sparesOthers,
			"a day, everywhere"
		)
		S.expect(
			string.find(call.how.private, "TOO FAST ×2, UP TO 3.1 TIMES", 1, true) ~= nil
				and not string.find(call.how.private, "Ben", 1, true)
				and not string.find(call.how.private, tostring(ben.userId), 1, true),
			"the private reason: %s",
			call.how.private
		)
		S.expect(not string.find(string.lower(call.how.told), "cheat"), "it accuses somebody")
		S.till(function()
			return kept(ben.userId) ~= nil
		end, 5, "Ben is on the list")
		local one = kept(ben.userId)
		S.expect(one.e - one.a == 86400, "until when")
		local keys = 0
		for _ in one do
			keys += 1
		end
		S.expect(keys == 3, "%d things are kept of a ban", keys)
		S.expect(S.join("Ben").refused == Config.span("Day").told, "Roblox let Ben in")
		local brother = S.join("LittleBen", { others = { ben.userId } })
		S.wait(1)
		S.expect(not brother.gone, "the brother on the same iPad cannot play for a day")

		done = B.act(owner, { what = "Ban", id = cat.userId, span = "Week" }, "Done")
		S.expect(done.ok and lastCall().how.duration == 7 * 86400 and lastCall().how.sparesOthers, "a week")
		-- Dan left by himself a moment before.
		B.note(dan, "Far")
		-- (Whoever fills the book may have torn the page out before the bouncer hears that Dan goes.)
		S.module("Security/Watchbook").forget(dan.player)
		S.leave(dan)
		S.wait(1)
		page = B.page(owner)
		row = B.row(page.left, dan.userId)
		S.expect(
			row and not row.out and Config.words(row.notes) == "JUMPED ACROSS THE MAP",
			"Dan has just left"
		)
		done = B.act(owner, { what = "Ban", id = dan.userId, span = "Good" }, "Done")
		S.expect(done.ok and done.line == "DAN IS BANNED FOR GOOD.", "'%s'", done.line)
		call = lastCall()
		S.expect(call.id == dan.userId and call.how.duration == -1 and not call.how.sparesOthers, "for good")
		S.expect(string.find(call.how.private, "JUMPED", 1, true) ~= nil, "what stood in the book is lost")
		S.expect(
			S.join("Dan2", { others = { dan.userId } }).refused ~= nil,
			"a second account of Dan's got in"
		)
		S.wait(2)
		page = B.page(owner)
		S.expect(#page.left == 0 and #page.bans == 3, "%d left and %d banned", #page.left, #page.bans)
		S.expect(page.bans[1].id == dan.userId and page.bans[1].ends == -1, "the newest is on top")
		S.expect(page.bans[1].name == "Dan" and page.bans[3].name == "Ben", "with their names")

		-- ── a name that is typed ──
		local found = B.act(owner, { what = "Find", name = " @littleben " }, "Found")
		S.expect(found.id == brother.userId and found.name == "LittleBen" and found.here, "a name is found")
		found = B.act(owner, { what = "Find", name = "dan" }, "Found")
		S.expect(found.id == dan.userId and found.ends == -1 and not found.here, "and that they are banned")
		S.expect(B.act(owner, { what = "Find", name = "Nobody_9" }, "Found").line ~= nil, "nobody has it")
		for _, bad in { "a", "", "two words", "über", string.rep("x", 21) } do
			found = B.act(owner, { what = "Find", name = bad }, "Found")
			S.expect(found.id == nil and string.find(found.line, "3 TO 20", 1, true), "'%s' is a name", bad)
		end
		S.wait(8)
		S.expect(
			B.act(owner, { what = "Find", name = "spacecase201" }, "Found").line == "THAT IS YOU.",
			"that is you"
		)
		E.usersDown = true
		found = B.act(owner, { what = "Find", name = "Ana" }, "Found")
		S.expect(found.id == nil and string.find(found.line, "DID NOT ANSWER"), "'%s'", tostring(found.line))
		E.usersDown = false
		-- Somebody who has never been here: found by name, banned, and let back in.
		E.names[777001] = "Stranger_1"
		found = B.act(owner, { what = "Find", name = "stranger_1" }, "Found")
		S.expect(found.id == 777001 and found.name == "Stranger_1" and not found.here, "a stranger by name")
		S.expect(B.act(owner, { what = "Ban", id = 777001, span = "Good" }, "Done").ok, "and banned")
		S.expect(S.join("Stranger_1", { userId = 777001 }).refused, "never here, and out")
		-- One this server has never heard of is not acted on.
		local calls = #E.banCalls
		done = B.act(owner, { what = "Ban", id = 424242, span = "Good" }, "Done")
		S.expect(not done.ok and #E.banCalls == calls, "an id out of nowhere was banned")

		-- ── LET BACK IN, on another server ──
		S.wait(2)
		S.restart()
		service = S.service("BouncerService")
		owner = B.owner()
		page = B.page(owner)
		S.expect(#page.bans == 4 and #page.left == 0, "%d bans on the next server", #page.bans)
		S.expect(B.row(page.bans, 777001).name == "Stranger_1", "their names are asked of Roblox")
		done = B.act(owner, { what = "Back", id = dan.userId }, "Done")
		S.expect(done.ok and lastCall().what == "Unban" and lastCall().id == dan.userId, "'%s'", done.line)
		S.wait(1)
		S.expect(kept(dan.userId) == nil and #stored() == 3, "Dan is off the list")
		local danBack = S.join("Dan")
		S.wait(1)
		S.expect(not danBack.gone, "Dan plays again")

		-- ── a day is over ──
		-- (Written as an older server would have: its end is a minute away.)
		local page_ = E.peek(STORE, "bans")
		for _, each in page_.list do
			if each.i == ben.userId then
				each.e = clock.time() + 60
			end
		end
		E.bans[ben.userId].ends = clock.time() + 60
		E.poke(STORE, "bans", page_)
		S.wait(65)
		page = B.page(owner)
		S.expect(B.row(page.bans, ben.userId) == nil and #page.bans == 2, "a ban that is over is not shown")
		S.expect(not S.join("Ben").refused, "and Ben is back")

		-- ── Roblox refuses ──
		S.allow("took no ban")
		S.allow("did not lift")
		local eve = S.join("Eve")
		S.wait(2)
		E.banning = false
		done = B.act(owner, { what = "Ban", id = eve.userId, span = "Day" }, "Done")
		S.wait(1)
		S.expect(not done.ok and string.find(done.line, "TICK BANNINGENABLED", 1, true), "'%s'", done.line)
		S.expect(eve.gone and eve.kicked == Config.Told, "they are out of this server all the same")
		S.expect(not S.join("Eve").refused, "Roblox knows of no ban")
		S.wait(1)
		S.expect(service:isOut(eve.userId) and kept(eve.userId) == nil, "and nothing is on the list")
		page = B.page(owner)
		S.expect(B.row(page.left, eve.userId).out, "the page says removed")
		done = B.act(owner, { what = "Back", id = 777001 }, "Done")
		S.expect(not done.ok and kept(777001), "a ban that was not lifted is still on the list")
		E.banning = true
		for _, how in { "HTTP 429 (Too Many Requests)", "something nobody has seen" } do
			E.banDown = how
			local flo = S.join("Flo")
			S.wait(2)
			done = B.act(owner, { what = "Ban", id = flo.userId, span = "Week" }, "Done")
			S.wait(1)
			S.expect(not done.ok and #done.line < 160 and flo.gone, "%s: '%s'", how, done.line)
			S.expect(
				string.find(done.line, if string.find(how, "429") then "BUSY" else "TRY AGAIN"),
				"%s",
				done.line
			)
			E.banDown = false
			S.expect(B.act(owner, { what = "Back", id = flo.userId }, "Done").ok, "Flo may come back")
			S.wait(5)
		end
		-- Roblox takes its time: they are out before it has answered, and a second press meanwhile does nothing.
		E.banDelay = 9
		local gil = S.join("Gil")
		S.wait(2)
		calls = #E.banCalls
		owner.fire("BouncerAct", { what = "Ban", id = gil.userId, span = "Day" })
		S.wait(1)
		owner.fire("BouncerAct", { what = "Ban", id = gil.userId, span = "Good" })
		S.wait(5)
		S.expect(gil.gone, "somebody plays on while Roblox thinks")
		S.wait(12)
		S.expect(#E.banCalls == calls + 1 and lastCall().how.duration == 86400, "one ban, and the first")
		E.banDelay = 0.3
		-- And it takes the ban, but does not put them out.
		E.banKicks = false
		local hal = S.join("Hal")
		S.wait(2)
		done = B.act(owner, { what = "Ban", id = hal.userId, span = "Day" }, "Done")
		S.wait(6)
		S.expect(done.ok and hal.gone, "banned, and still here")
		E.banKicks = true

		-- ── the store is down ──
		S.allow("list of bans could not be")
		E.dataDown = function(store)
			return store == STORE
		end
		local ida = S.join("Ida")
		S.wait(25)
		done = B.act(owner, { what = "Ban", id = ida.userId, span = "Good" }, "Done")
		S.expect(done.ok, "a ban needs no list")
		page = B.page(owner)
		S.expect(page.failed and B.row(page.bans, ida.userId), "the page says that the list is not whole")
		E.dataDown = false
		S.till(function()
			return kept(ida.userId) ~= nil
		end, 60, "it is written when the store is back")
		S.expect(#stored() == 5, "%d bans are kept", #stored())

		-- ── more than are kept, and rubbish ──
		local many = {}
		for index = 1, 260 do
			many[index] = { i = 900000 + index, a = clock.time() - index, e = -1 }
		end
		many[261], many[262], many[263] = "x", { i = "y" }, { i = 0 / 1, a = 1, e = 1 }
		E.poke(STORE, "bans", { v = 1, list = many })
		S.wait(25)
		local jon = S.join("Jon")
		S.wait(2)
		B.act(owner, { what = "Ban", id = jon.userId, span = "Good" }, "Done")
		S.wait(2)
		S.expect(#stored() == Config.BansKept and stored()[1].i == jon.userId, "%d are kept", #stored())
		page = B.page(owner)
		S.expect(#page.bans == Config.BansKept, "%d are shown", #page.bans)
		-- The server closes right after a ban.
		local kim = S.join("Kim")
		S.wait(2)
		owner.fire("BouncerAct", { what = "Ban", id = kim.userId, span = "Good" })
		S.wait(0.7)
		S.restart()
		S.expect(stored()[1].i == kim.userId, "a ban in the last second is on the list")
		local owns = B.owner()
		S.expect(not owns.gone, "the owner is still an owner")

		-- ── half an hour ──
		local lea = S.join("Lea")
		S.wait(3)
		S.leave(lea)
		S.wait(29 * 60)
		S.expect(#B.page(owns).left == 1, "29 minutes later Lea is on the page")
		S.wait(2 * 60)
		S.expect(#B.page(owns).left == 0, "and after half an hour not")
		-- Nothing of any of this is in a profile or on a player.
		for _, player in S.G.services.Players:GetPlayers() do
			for name in player:GetAttributes() do
				S.expect(
					not string.find(name, "Bounce") and not string.find(name, "Watch"),
					"attribute %s",
					name
				)
			end
		end
	end,
}
