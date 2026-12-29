--[[
	cheater_book — the owner's pages against somebody who wants them wrong: what stands against a person is still there when
	they go out and come in again, one person is one person in the count of the day however often they come, and two
	hundred people who come, send everything there is and go leave nothing behind worth speaking of (`joins=200`).
]]

return {
	seconds = 6000,
	run = function(S)
		-- (`old=1`: on a tree from before there was a book, for the two hundred alone.)
		local new = S.opt("old", 0) ~= 1
		local B = if new then S.use("bouncer_lib") else nil
		local Watchbook = if new then S.module("Security/Watchbook") else nil
		local function join(name)
			local client = S.join(name)
			S.till(function()
				return client.loaded
			end, 30, name .. " has loaded")
			return client
		end
		local function kinds(row)
			local out = {}
			for _, note in row and row.notes or {} do
				out[note.kind] = note.count
			end
			return out
		end
		if new then
			local owner = B.owner()
			local eve = join("Eve")
			local id = eve.player.UserId
			B.note(eve, "Air", 1)
			S.wait(3)
			B.note(eve, "Air", 1)
			B.note(eve, "Fast", 3)
			S.leave(eve)
			S.wait(3)
			eve = join("Eve")
			local here = B.act(owner, { what = "Look" }, "Here")
			local found = kinds(B.row(here and here.list, id))
			S.expect(found.Air == 2 and found.Fast == 1, "out and in again, and nothing stands against them")
			S.wait(3)
			B.note(eve, "Air", 1)
			S.leave(eve)
			S.wait(3)
			local page = B.page(owner)
			local row = B.row(page and page.left, id)
			found = kinds(row)
			S.expect(
				found.Air == 3 and found.Fast == 1,
				"and out again: Air %s, Fast %s",
				tostring(found.Air),
				tostring(found.Fast)
			)
			local twice = 0
			for _, one in page and page.left or {} do
				twice += if one.id == id then 1 else 0
			end
			S.expect(twice == 1, "they stand there %d times", twice)

			-- Back before the old line is known to be dead: for a moment there are two of them.
			local old = join("Trudy")
			B.note(old, "Shots", 2)
			local back = S.join("Trudy")
			S.wait(1)
			S.leave(old)
			S.till(function()
				return back.loaded
			end, 30, "Trudy is back")
			here = B.act(owner, { what = "Look" }, "Here")
			found = kinds(B.row(here and here.list, back.player.UserId))
			S.expect(found.Shots == 1, "back over a line that was dead, and nothing stands against them")
			S.expect(
				back.player.UserId == old.player.UserId and back.player ~= old.player,
				"there were two of them"
			)

			-- Twenty times in and out, and noticed each time.
			local takeDay, takePlayed = Watchbook.takeDay, Watchbook.takePlayed
			takeDay()
			takePlayed()
			-- (The owner's page takes them whenever it likes.)
			Watchbook.takeDay = function()
				return {}
			end
			Watchbook.takePlayed = function()
				return 0
			end
			local mallory
			for _ = 1, 20 do
				mallory = join("Mallory")
				Watchbook.played(mallory.player)
				B.note(mallory, "Wall", 1)
				S.leave(mallory)
				S.wait(2)
			end
			local day, played = takeDay(), takePlayed()
			Watchbook.takeDay, Watchbook.takePlayed = takeDay, takePlayed
			S.expect(day.Wall == 1, "one person is %s in the count of the day", tostring(day.Wall))
			S.expect(played == 1, "and %d who played", played)
		end

		-- ── two hundred who come and go ─────────────────────────────────────
		local many = S.opt("joins", 200)
		local Remotes = S.lib("Net/Remotes")
		local names = {}
		for name in Remotes.Event do
			table.insert(names, name)
		end
		table.sort(names)
		local junk =
			{ false, true, -1, 0 / 0, 1e30, "", string.rep("x", 200), "Classic", { what = "Page", id = 1 } }
		local bystander = join("Ben")
		S.wait(5)
		local function used()
			collectgarbage()
			collectgarbage()
			return gcinfo()
		end
		local first, half
		for turn = 1, many do
			local one = join("Guest" .. turn)
			for index, name in names do
				one.fire(name, junk[(index + turn) % #junk + 1], junk[(index * 3 + turn) % #junk + 1])
			end
			S.wait(0.5)
			if new then
				B.note(one, "Flood", 2)
			end
			S.leave(one)
			S.wait(1)
			if turn == 20 then
				first = used()
			end
			if turn == math.floor(many / 2) + 10 then
				half = used()
			end
		end
		S.wait(5)
		local last = used()
		S.log(
			"%d KB after 20, %d after %d, %d after %d: %.1f KB for each who came",
			first,
			half,
			math.floor(many / 2) + 10,
			last,
			many,
			(last - half) / math.max(many / 2 - 10, 1)
		)
		S.expect(bystander.player.Parent ~= nil and bystander.loaded, "somebody who only stood there is gone")
	end,
}
