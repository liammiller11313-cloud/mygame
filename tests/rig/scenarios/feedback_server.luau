--[[
	feedback_server — what players say of a round: what is taken, what is not, what is kept of it, and who may read it.

	Forty people press a face; a line goes through the filter; one that comes back as #### is not kept, nor one the
	filter had no answer for; ten thousand letters, NaN, faces that are none and tables where a text should be change
	nothing; one a minute, together with a gun's name, and three a day; a face a round. A stranger who asks for the
	owner's page hears nothing. With the store down nothing is lost and it is written when it is back. Nothing that is
	written says who it was. With the config off there is no service at all, and in Studio (`studio=true`) no write.
]]

local STORE = "FL_Feedback_v1"
local OWNER = 1729528634

return {
	seconds = 2000,
	run = function(S)
		local E = S.E
		local Config = S.lib("Config/FeedbackConfig")
		local profiles = S.service("ProfileService")
		-- The server's own clock; a scenario's is the real one.
		local clock = S.G.core.S.os
		local function now(): number
			return clock.time()
		end
		local studio = S.opt("studio", false) == true

		local function pages(): { any }
			local found = {}
			for shard = 0, 7 do
				for day = now() // 86400 - 1, now() // 86400 do
					local page = E.peek(STORE, string.format("day_%d_%d", day, shard))
					if page then
						table.insert(found, page)
					end
				end
			end
			return found
		end
		local function ready(c)
			S.till(function()
				return profiles:isReady(c.player)
			end, 60, c.player.Name .. " has a profile")
		end
		local function played(c, mode, map, wave, won, difficulty)
			profiles:addHistory(c.player, {
				mode = mode,
				map = map,
				difficulty = difficulty,
				wave = wave,
				won = won,
				kills = 9,
				revives = 0,
				when = now(),
			})
		end
		local function answers(c): number
			return c.count.FeedbackAnswer or 0
		end
		-- Sends one, and gives the answer to it, or nil after a while without.
		local function say(c, payload, seconds)
			local before = answers(c)
			c.fire("SendFeedback", payload)
			local waited = 0
			while answers(c) == before and waited < (seconds or 6) do
				S.wait(0.1)
				waited += 0.1
			end
			return if answers(c) > before then c.last.FeedbackAnswer[1] else nil
		end

		local owner = S.join("Owner", { userId = OWNER })
		ready(owner)
		local function look(back)
			local before = owner.count.FeedbackPage or 0
			owner.fire("AskFeedback", back)
			S.till(function()
				return (owner.count.FeedbackPage or 0) > before
			end, 20, "the owner's page for " .. tostring(back))
			return owner.last.FeedbackPage[1]
		end

		if studio then
			local a = S.join("Ana")
			ready(a)
			S.expect(say(a, { text = "from studio", from = "Menu" }).ok, "a line is taken in Studio too")
			S.wait(200)
			S.expect(next(E.data[STORE] or {}) == nil, "something was written from Studio")
			local page = look(0)
			S.expect(page.studio and page.notes[1].text == "from studio", "the owner sees it in Studio")
			return
		end

		-- ── forty faces ──
		local crowd = {}
		for index = 1, 40 do
			crowd[index] = S.join("P" .. index)
		end
		for index, c in crowd do
			ready(c)
			played(
				c,
				"Classic",
				if index % 2 == 0 then "Clinton" else "Zombieville",
				index % 15,
				false,
				"Medium"
			)
		end
		for index, c in crowd do
			c.fire("SendFeedback", { face = 1 + index % 3, from = "Round", phone = index % 4 == 0 })
		end
		S.wait(2)
		local ok = 0
		for _, c in crowd do
			ok += if c.last.FeedbackAnswer and c.last.FeedbackAnswer[1].ok then 1 else 0
		end
		S.expect(ok == 40, "%d of 40 faces were taken", ok)
		S.expect(
			say(crowd[1], { face = 1, from = "Round" }).ok == false,
			"a second face for the same round was taken"
		)
		S.till(function()
			return #pages() > 0
		end, 130, "the first write")
		local writes = 0
		for _, call in E.dataCalls do
			writes += if call.store == STORE then 1 else 0
		end
		S.expect(writes == 1, "%d writes for forty faces", writes)
		local page = pages()[1]
		local total = 0
		for _, counts in page.by do
			total += counts[1] + counts[2] + counts[3]
		end
		S.expect(total == 40, "%d faces are in the store", total)
		S.expect(page.phone[1] + page.phone[2] + page.phone[3] == 10, "phones are not counted right")

		-- ── what is no face and no text ──
		local bad = crowd[2]
		local calls = answers(bad)
		played(bad, "Classic", "Clinton", 3, false, "Medium")
		for _, payload in
			{
				{ face = 0 / 0, from = "Round" },
				{ face = math.huge, from = "Round" },
				{ face = 1.5, from = "Round" },
				{ face = 4, from = "Round" },
				{ face = "1", from = "Round" },
				{ text = { "a" }, from = "Menu" },
				{},
			}
		do
			bad.fire("SendFeedback", payload)
		end
		bad.fire("SendFeedback", "nothing")
		bad.fire("SendFeedback")
		S.wait(3)
		S.expect(answers(bad) == calls, "nonsense was answered %d times", answers(bad) - calls)
		S.wait(12)
		S.expect(
			say(bad, { text = string.rep("a", 10000), from = "Menu" }).ok == false,
			"10,000 letters were taken"
		)
		S.expect(
			say(bad, { text = string.rep("ä", 161), from = "Menu" }).ok == false,
			"161 letters were taken"
		)
		S.expect(
			say(bad, { text = "\255\254 broken", from = "Menu" }).ok == false,
			"what is no UTF-8 was taken"
		)
		S.expect(say(bad, { text = "  \n\t ", from = "Menu" }).ok == false, "nothing at all was taken")
		S.wait(12)
		local long = string.rep("ä", 160)
		S.expect(say(bad, { text = long, from = "Menu" }).ok, "160 letters were not taken")

		-- ── a flood ──
		local flood = crowd[3]
		local had = answers(flood)
		for _ = 1, 300 do
			flood.fire("SendFeedback", { text = "", from = "Menu" })
		end
		S.wait(3)
		S.expect(answers(flood) - had <= 8, "a flood of 300 was answered %d times", answers(flood) - had)

		-- ── a line, and how often ──
		local ana = S.join("Ana")
		ready(ana)
		played(ana, "Campaign", "Crossroads", 6, true, "Hard")
		say(ana, { face = 3, from = "Round" })
		local first = say(ana, { text = " The\nturret  is\226\128\174 great ", from = "Round", phone = true })
		S.expect(first and first.ok and first.what == "Text", "the line is taken")
		local again = say(ana, { text = "and another one", from = "Menu" })
		S.expect(again and not again.ok and string.find(again.reason, "MINUTE"), "two lines in one minute")
		-- A gun's name has the same clock.
		local guns = S.module("Economy/PlayerText")
		S.expect(guns.wait(ana.player) > 0, "the clock of a gun's name does not know of the line")
		S.wait(61)
		S.expect(say(ana, { text = "the second", from = "Menu" }).ok, "the second line")
		S.wait(61)
		S.expect(say(ana, { text = "the third", from = "Menu" }).ok, "the third line")
		S.wait(61)
		local fourth = say(ana, { text = "the fourth", from = "Menu" })
		S.expect(
			not fourth.ok and string.find(fourth.reason, "TOMORROW"),
			"a fourth line on one day was taken"
		)
		S.leave(ana)
		S.wait(2)
		ana = S.join("Ana")
		ready(ana)
		S.expect(
			not say(ana, { text = "back again", from = "Menu" }).ok,
			"leaving and coming back is a way round"
		)

		-- ── the filter ──
		local ben = S.join("Ben")
		ready(ben)
		E.filter = function(text)
			return string.rep("#", #text)
		end
		local rude = say(ben, { text = "something rude", from = "Menu", face = 2 })
		S.expect(
			not rude.ok and string.find(rude.reason, "FRIENDLY"),
			"#### was kept: %s",
			tostring(rude.reason)
		)
		S.wait(61)
		E.filter = function(text)
			return (string.gsub(text, "Kevin", "#####"))
		end
		S.expect(say(ben, { text = "Kevin kept shooting the witch", from = "Menu" }).ok, "most of it is fine")
		S.wait(61)
		E.filter = function(text)
			return string.rep("⏱", #text)
		end
		S.expect(not say(ben, { text = "too soon for roblox", from = "Menu" }, 12).ok, "clocks were kept")
		E.filter = function(text)
			return text
		end
		E.filterDown = true
		local later = say(ben, { text = "nobody could read this", from = "Menu" }, 12)
		S.expect(
			later and not later.ok and string.find(later.reason, "AGAIN"),
			"without a filter it was kept"
		)
		E.filterDown = false
		S.expect(say(ben, { text = "now it works", from = "Menu" }).ok, "their turn was not given back")

		-- ── who may read it ──
		S.wait(70)
		local stranger = crowd[5]
		for _, back in { 0, 1, 0 / 0, "0" } do
			stranger.fire("AskFeedback", back)
		end
		S.wait(8)
		S.expect((stranger.count.FeedbackPage or 0) == 0, "a stranger was answered")
		local seen = owner.count.FeedbackPage or 0
		for _, back in { 0 / 0, -1, 61, math.huge, "0", {} } do
			owner.fire("AskFeedback", back)
		end
		S.wait(8)
		S.expect((owner.count.FeedbackPage or 0) == seen, "a day that is none was answered")
		page = look(0)
		S.expect(page.missing == 0 and page.back == 0, "the page for today")
		-- Forty and Ana's and Ben's, who sent a face with a line that was refused.
		S.expect(
			page.faces[1] + page.faces[2] + page.faces[3] == 42,
			"%d faces on the page",
			page.faces[1] + page.faces[2] + page.faces[3]
		)
		S.expect(#page.notes == 6 and page.told == 6, "%d lines on the page", #page.notes)
		S.expect(page.notes[1].text == "now it works", "the newest is not on top: %s", page.notes[1].text)
		local found
		for _, note in page.notes do
			found = if note.text == "The turret is great" then note else found
			S.expect(
				not string.find(note.text, "rude") and not string.find(note.text, "Kevin"),
				"kept: %s",
				note.text
			)
		end
		S.expect(found ~= nil, "the cleaned line is not there")
		if found then
			S.expect(
				found.face == 3 and found.mode == "Campaign" and found.map == "Crossroads" and found.wave == 6,
				"where it was is not right"
			)
			S.expect(found.won and found.phone and found.difficulty == "Hard", "how it was is not right")
		end
		local written = S.G.services.HttpService:JSONEncode(pages())
		for _, who in { "Ana", "Ben", tostring(ana.userId), tostring(OWNER), tostring(now() // 1000) } do
			S.expect(not string.find(written, who, 1, true), "%s is in the store", who)
		end
		S.expect(look(3).told == 0, "three days ago nobody said anything")

		-- ── somebody else's server, and rubbish in the store ──
		local day = now() // 86400
		E.poke(STORE, "day_" .. (day - 2) .. "_3", {
			by = { ["Classic|Clinton"] = { 5, 1 / 3, -4 }, Broken = "x" },
			told = 900,
			notes = { { t = "from another server", m = "Versus", p = "", w = 2 }, "no note", { t = 5 } },
		})
		page = look(2)
		S.expect(page.faces[1] == 5 and page.told == 900 and #page.notes == 1, "another server's page")

		-- ── the store goes down ──
		S.allow("502: API Services rejected request")
		E.dataDown = function(store)
			return store == STORE
		end
		local cat = S.join("Cat")
		ready(cat)
		S.expect(say(cat, { text = "said while it was down", from = "Menu" }).ok, "a line without a store")
		S.wait(130)
		page = look(1)
		S.expect(
			page.missing == 8,
			"the page does not say that it could not be read (%s)",
			tostring(page.missing)
		)
		E.dataDown = false
		-- And it is written as the server closes, at the latest.
		local dan = S.join("Dan")
		ready(dan)
		S.wait(62)
		say(dan, { text = "the last word", from = "Menu" })
		S.restart()
		written = S.G.services.HttpService:JSONEncode(pages())
		S.expect(string.find(written, "said while it was down", 1, true), "what waited for the store is lost")
		S.expect(
			string.find(written, "the last word", 1, true),
			"what waited for the end of the server is lost"
		)
	end,
}
