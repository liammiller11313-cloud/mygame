--[[
	watch_acts — WatchRules.Act = true, which is not how it goes out: whoever is noticed is put back to where they last
	stood honestly, on the ground, with no speed, and has their body back half a second later; beside whoever stands there
	by now; and after the fifth time in a round they are out of it the way LEAVE MATCH does it, body, pay and side and
	all, while the round goes on for the others. The next round begins them at none again. Somebody alone who is put out
	ends the round. Nobody honest is moved, on bad lines either (`only=lines`: a round of bots, each on another bad line).
]]

return {
	seconds = 4000,
	config = { studio = true },
	run = function(S)
		local L = S.use("watch_lib")
		local checks, bots = S.use("checks"), S.use("bots")
		local T = S.G.core.T
		local V, CF = T.Vector3, T.CFrame
		local PA = S.lib("Net/Attributes").Player
		L.Rules.Act = true

		if S.opt("only", "") == "lines" then
			local clients = S.round({ map = S.opt("map", "Clinton"), players = 4 })
			S.ready(clients)
			local lines = {
				{ hang = { 1, 5 }, after = { 1, 6 } },
				{ every = 0.25, hang = { 1, 5 }, after = { 1, 5 } },
				{ hang = { 0.5, 3 }, after = { 2, 6 }, on = true },
				{ hang = { 2, 5 }, after = { 1, 4 }, glide = 1 },
			}
			for i, client in clients do
				L.line(client, lines[i])
			end
			local over = false
			clients[1].on("RoundEnded", function()
				over = true
			end)
			local team = bots.team(clients, { skill = 0.5 })
			while not over and S.now() < 900 do
				S.wait(1)
				checks.help(clients)
			end
			bots.stop(team)
			L.nobody("a round of bad lines")
			return
		end

		local clients = S.round({ map = S.opt("map", "Clinton"), players = 3 })
		S.ready(clients)
		local ana, ben = clients[1], clients[2]
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(8)
		local open = L.open(ana.root().Position, 60)
		local world = S.world()

		local function honest()
			ana.body():PivotTo(CF.new(open))
			ana.stand()
			L.watch:excuse(ana.player, 0.1, "a test")
			S.wait(2.5)
		end
		--[[ They were put back to `where`, stand there on the floor, and their body is their own again. ]]
		local function putBack(what, where, kind)
			S.expect(L.count(kind) >= 1, "%s was not noticed", what)
			local at = ana.root().Position
			local off = V.new(at.X - where.X, 0, at.Z - where.Z).Magnitude
			S.expect(off < 7, "%s: put %.1f studs from where they stood", what, off)
			S.expect(world:Raycast(at, V.new(0, -4, 0)) ~= nil, "%s: not on the ground", what)
			S.wait(0.7)
			S.expect(ana.root():GetNetworkOwner() == ana.player, "%s: their body is not theirs again", what)
			S.expect(ana.root().AssemblyLinearVelocity.Magnitude < 1, "%s: still moving", what)
			S.expect(ana.state() == "Healthy", "%s: %s", what, ana.state())
			S.log("%s: noticed, and put back %.1f studs from where they stood", what, off)
			table.clear(L.notes)
		end
		-- Until they are noticed, and then the cheat stands still, as somebody does who is suddenly elsewhere.
		local function cheat(where)
			local before = #L.notes
			local from, began = ana.root().Position, S.now()
			while #L.notes == before and S.now() - began < 8 do
				ana.body():PivotTo(CF.new(where(S.now() - began, from)))
				ana.root().AssemblyLinearVelocity = V.new(0, 0, 0)
				ana.stand()
				S.wait(0)
			end
			S.wait(0.1)
			ana.stand()
		end

		honest()
		cheat(function(t, from)
			return from + V.new(60 * t % 50, 0, 0)
		end)
		putBack("too fast", open, "Fast")

		honest()
		cheat(function(t, from)
			return from + V.new(math.cos(t * 2) * 20 - 20, math.min(t * 12, 24), math.sin(t * 2) * 20)
		end)
		putBack("in the air", open, "Air")

		-- Somebody else has stopped where they stood: beside them, and not in them.
		honest()
		ana.walkTo(open + V.new(20, -3, 0), 5)
		S.wait(0.5)
		local stood = ana.root().Position
		cheat(function()
			ben.body():PivotTo(CF.new(stood))
			ben.stand()
			L.watch:excuse(ben.player, 1, "a test")
			return open + V.new(140, 0, 70)
		end)
		local apart = (ana.root().Position - ben.root().Position).Magnitude
		S.expect(apart > 1.5, "put into somebody, %.1f studs off", apart)
		putBack("across the map", stood, "Far")

		-- In a Charger's arms nothing is their doing, and nobody takes them out of there.
		honest()
		L.watch:excuse(ana.player, 1, "a test")
		S.expect(L.count() == 0)

		-- The fifth time.
		local times = 3
		while not ana.player:GetAttribute(PA.LeftMatch) and times < 9 do
			times += 1
			honest()
			if not ana.root() then
				break
			end
			cheat(function(t, from)
				return if ana.root()
					then from + V.new(math.sin(t * 14) * 5, 0, 5 - math.cos(t * 14) * 5)
					else from
			end)
			if times == 4 then
				S.expect(ana.root() ~= nil, "out after four")
			end
		end
		S.expect(times == 5, "out after %d times", times)
		S.wait(1)
		S.expect(ana.player:GetAttribute(PA.LeftMatch) == true, "their screen goes to the menu")
		S.expect(ana.state() == "Spectating" and ana.root() == nil, "and their body is gone")
		S.expect(S.service("RoundService"):isRunning(), "the round goes on")
		S.expect(ben.state() == "Healthy" and ben.root() ~= nil, "for the others")
		-- Asking again gives no new body in this round, as after LEAVE MATCH.
		ana.fire("RequestMode", "Classic")
		S.wait(5)
		S.expect(ana.root() == nil, "nobody comes back into the round they were put out of")

		-- The round after it: in it again, and nothing held against them.
		checks.switch("EndRound:win")
		S.wait(5)
		S.till(function()
			return S.attr("FL_RoundState") == "Lobby"
		end, 60, "the lobby")
		S.round({ clients = clients })
		S.ready(clients)
		S.wait(8)
		table.clear(L.notes)
		-- (On whatever map it is, the Backrooms too: round in a small circle.)
		open = L.open(ana.root().Position, 14) or ana.root().Position
		honest()
		cheat(function(t, from)
			return from + V.new(math.sin(t * 14) * 5, 0, 5 - math.cos(t * 14) * 5)
		end)
		S.expect(ana.root() ~= nil, "once in a new round is once")
		if ana.root() then
			putBack("in the next round", open, "Fast")
		end

		-- Alone, and put out: that is the end of the round.
		S.leave(clients[2])
		S.leave(clients[3])
		S.wait(2)
		for _ = 1, 6 do
			if ana.root() then
				honest()
				cheat(function(t, from)
					return if ana.root()
						then from + V.new(math.sin(t * 14) * 5, 0, 5 - math.cos(t * 14) * 5)
						else from
				end)
			end
		end
		S.expect(ana.root() == nil, "alone and still in it")
		S.till(function()
			return not S.service("RoundService"):isRunning()
		end, 30, "the round is over with nobody in it")
	end,
}
