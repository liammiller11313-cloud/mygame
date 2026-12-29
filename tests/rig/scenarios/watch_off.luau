--[[
	watch_off — WatchRules.Enabled = false: the same cheats, and nothing is noticed, written down, sent or moved; nor is
	anybody counted as looked at. Then what the owner reads of a day with it on: how many people for what and out of how
	many, in Studio at once and in a live server out of the store, a person once however often they are noticed, two
	servers added up, a page from before there was a count, one with nonsense in it, no name and no UserId anywhere in
	the store, one event a person and kind to Roblox's analytics, and nobody but the owner told.
]]

local STORE = "FL_Feedback_v1"
local OWNER = 1729528634

local sent = {}

return {
	seconds = 3000,
	before = function(S)
		S.G.core.A.methods.AnalyticsService.LogCustomEvent = function(_, player, name, value, fields)
			table.insert(sent, { who = player.Name, name = name, value = value, fields = fields })
		end
	end,
	run = function(S)
		local E, G = S.E, S.G
		local T = G.core.T
		local V, CF = T.Vector3, T.CFrame
		local L = S.use("watch_lib")

		L.Rules.Enabled = false
		local clients = S.round({ map = "Clinton", players = 3 })
		local owner = S.join("Owner", { userId = OWNER })
		S.ready(clients)
		S.wait(8)
		local ana, ben = clients[1], clients[2]
		local function runs(client)
			L.move(client, 9, function(t, from)
				local gone = 70 * t % 80
				return from + V.new(if gone < 40 then gone else 80 - gone, 0, 0)
			end)
		end
		runs(ana)
		ana.body():PivotTo(CF.new(ana.root().Position + V.new(0, 60, 0)))
		L.watch:excuse(ana.player, 1, "nothing is there to excuse")
		S.wait(1)
		S.expect(#L.notes == 0 and L.Watchbook.of(ana.player) == nil, "switched off, and it notices")
		S.expect(L.Watchbook.takePlayed() == 0, "switched off, and it counts")
		S.expect(select(2, L.watch:test("watch")):find("off", 1, true) ~= nil, "and it says that it is off")

		-- On, as it goes out, in the middle of the round.
		L.Rules.Enabled = true
		S.wait(6)
		runs(ana)
		runs(ana)
		runs(ben)
		S.expect(
			L.count("Fast", ana) >= 2 and L.count("Fast", ben) >= 1,
			"switched on, and it does not notice"
		)
		L.Watchbook.note(ben.player, "Pass", 1)
		S.expect(not L.Watchbook.note(ben.player, "Wings", 1), "a kind nobody knows")
		local function look(back)
			local before = owner.count.FeedbackPage or 0
			owner.fire("AskFeedback", back)
			S.till(function()
				return (owner.count.FeedbackPage or 0) > before
			end, 20, "the owner's page")
			return owner.last.FeedbackPage[1]
		end
		local page = look(0)
		S.expect(page.played == 3, "%s played", tostring(page.played))
		S.expect(
			page.odd.Fast == 2 and page.odd.Pass == 1,
			"Fast %s, Pass %s",
			tostring(page.odd.Fast),
			tostring(page.odd.Pass)
		)
		ana.fire("AskFeedback", 0)
		S.wait(3)
		S.expect((ana.count.FeedbackPage or 0) == 0, "somebody else was answered")
		local events = {}
		for _, event in sent do
			if event.name == "Noticed" then
				local key = event.who .. " " .. tostring(event.fields and select(2, next(event.fields)))
				events[key] = (events[key] or 0) + 1
			end
		end
		S.expect(
			events["Ana Fast"] == 1 and events["Ben Fast"] == 1 and events["Ben Pass"] == 1,
			"one event each"
		)

		-- In the store, and nobody's name with it.
		S.wait(130)
		local clock = G.core.S.os
		local day = clock.time() // 86400
		local function text(value, into)
			if type(value) == "table" then
				for key, each in value do
					table.insert(into, tostring(key))
					text(each, into)
				end
			else
				table.insert(into, tostring(value))
			end
			return into
		end
		local found = nil
		for shard = 0, 7 do
			found = found or E.peek(STORE, string.format("day_%d_%d", day, shard))
		end
		S.expect(found and found.played == 3 and found.odd.Fast == 2, "it is not in the store")
		local all = table.concat(text(found or {}, {}), " ")
		for _, client in clients do
			S.expect(not string.find(all, client.name, 1, true), "%s is named in the store", client.name)
			S.expect(
				not string.find(all, tostring(client.player.UserId), 1, true),
				"a UserId is in the store"
			)
		end
		-- Two other servers, one from before and one with nonsense in it.
		E.poke(
			STORE,
			string.format("day_%d_6", day),
			{ by = {}, first = { 0, 0, 0 }, phone = { 0, 0, 0 }, told = 0, notes = {} }
		)
		E.poke(
			STORE,
			string.format("day_%d_7", day),
			{ played = 40, odd = { Fast = 1, Air = 2, Wings = 9, Far = "x", Wall = -3 } }
		)
		S.wait(70)
		page = look(0)
		S.expect(page.played == 43, "%s played on all servers", tostring(page.played))
		S.expect(page.odd.Fast == 3 and page.odd.Air == 2, "the servers are not added up")
		S.expect(
			page.odd.Wings == nil and page.odd.Far == nil and page.odd.Wall == nil,
			"nonsense is counted"
		)
		-- Whoever goes takes their page along, and coming back they are a new one.
		S.leave(ben)
		S.wait(1)
		S.expect(
			L.Watchbook.of(ben.player) == nil and L.Watchbook.total(ben.player) == 0,
			"a page of somebody who has gone"
		)
	end,
}
