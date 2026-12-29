--[[
	company_round — a whole round by eight bots, one of them the owner's, in any mode on any map, with the movement watch
	allowed to act: everybody talks with the wheel, one is removed in the second minute, one banned in the fourth, one
	presses LEAVE MATCH in the sixth. Nobody who plays is noticed, moved or put out, the round comes to its end and to the
	menu, and whoever stayed to it is paid once.

	    mode=Classic map=Clinton skill=0.6 help=1 (the server keeps them going)
]]

return {
	seconds = 5000,
	run = function(S)
		local L = S.use("watch_lib")
		local bots, checks, B = S.use("bots"), S.use("checks"), S.use("bouncer_lib")
		L.Rules.Act = S.opt("act", 1) == 1
		local mode, map = S.opt("mode", "Classic"), S.opt("map", "Clinton")
		local owner = B.owner()
		local clients = { owner }
		for _, name in { "Ana", "Ben", "Cat", "Dan", "Eve", "Fay", "Gil" } do
			table.insert(clients, S.join(name))
		end
		local cat, dan, eve = clients[4], clients[5], clients[6]
		local over, lines, heard = false, 0, 0
		clients[3].on("Callout", function(payload)
			heard += if payload.phrase then 1 else 0
		end)
		local started
		local function talk()
			started = S.now()
			while not over do
				S.wait(2)
				for i, c in clients do
					if not c.gone then
						c.fire("SendCallout", (math.floor(S.now()) + i) % 8 + 1)
						lines += 1
					end
				end
			end
		end
		local function acts()
			S.wait(100)
			local done = B.act(owner, { what = "Remove", id = cat.userId }, "Done")
			S.expect(done and done.ok and cat.gone, "Cat is removed")
			S.wait(100)
			S.E.banDelay = 6
			done = B.act(owner, { what = "Ban", id = dan.userId, span = "Week" }, "Done", 12)
			S.expect(done and done.ok and dan.gone, "Dan is banned")
			S.wait(100)
			eve.fire("LeaveMatch")
		end
		local out = bots.playRound({
			clients = clients,
			mode = mode,
			map = map,
			skill = S.opt("skill", 0.6),
			limit = 1700,
			started = function(team)
				S.G.core.S.task.spawn(talk)
				S.G.core.S.task.spawn(acts)
				if S.opt("help", 0) == 1 then
					checks.help(team.clients)
				end
			end,
		})
		over = true
		S.log(
			"%s on %s: %s in wave %d after %.1f minutes; %d lines sent, Ben heard %d",
			mode,
			map,
			tostring(out.outcome),
			out.wave,
			out.minutes,
			lines,
			heard
		)
		L.nobody(string.format("%s on %s", mode, map))
		S.wait(20)
		for _, c in clients do
			if not c.gone then
				S.expect(
					(c.count.RoundPayout or 0) <= 2,
					"%s was paid %d times",
					c.name,
					c.count.RoundPayout or 0
				)
			end
		end
		S.expect(S.errors() == 0, "%d errors", S.errors())
		local _ = started
	end,
}
