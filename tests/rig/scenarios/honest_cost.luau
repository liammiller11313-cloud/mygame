--[[
	honest_cost — what the watch and the counting of messages cost a server with eight players who fight and sixty Commons
	(Security/MoveWatch, Habits, GateService): rays and boxes a second and the processor's time, with WatchRules.Enabled on
	and off by turns in the same round, so that nothing else is different. `again=` pairs of `each=` seconds. And that with
	Act off nobody is moved, taken or put out by it, whatever they do: a cheat's whole repertoire, and not one call.
]]

return {
	seconds = 3000,
	config = { studio = true },
	run = function(S)
		local L = S.use("watch_lib")
		local checks, bots = S.use("checks"), S.use("bots")
		local T, W = S.G.core.T, S.G.W
		local V, CF = T.Vector3, T.CFrame
		local infected = S.service("InfectedService")
		local clients = S.round({ map = S.opt("map", "Clinton"), players = 8 })
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("God:on"))
		S.expect(checks.switch("Calm:on"))
		S.wait(4)
		local home = clients[1].root().Position
		local count = { ray = 0, box = 0 }
		local ray, box = W.ray, W.overlapBox
		W.ray = function(...)
			count.ray += 1
			return ray(...)
		end
		W.overlapBox = function(...)
			count.box += 1
			return box(...)
		end
		local open = L.open(home, 60) or home
		local over = false
		for i, client in clients do
			client.fight()
			-- (And on their feet all the time: a body that stands costs the watch nothing.)
			S.G.core.S.task.spawn(function()
				local turn = i
				while not over and not client.gone do
					turn += 1
					client.walkTo(
						open + V.new(math.cos(turn * 2.4) * 26, -3, math.sin(turn * 2.4) * 26),
						5,
						3
					)
					S.wait(0.1)
				end
			end)
		end
		local seconds = S.opt("each", 20)
		S.expect(checks.switch("Calm:off"))
		-- (Nobody comes but whom this scenario sends for.)
		local spawn, mine = infected.spawn, false
		infected.spawn = function(...)
			return if mine then spawn(...) else nil
		end
		local least = 60
		local sum = { [true] = { 0, 0, 0 }, [false] = { 0, 0, 0 } }
		for turn = 1, S.opt("again", 4) * 2 do
			local on = turn % 2 == 1
			L.Rules.Enabled = on
			local function fill()
				mine = true
				for i = 1, 60 - infected:getCount() do
					infected:spawn("Common", home + V.new(math.cos(i) * 60, 0, math.sin(i) * 60))
				end
				mine = false
			end
			fill()
			S.wait(1)
			count.ray, count.box = 0, 0
			local cpu = os.clock()
			for _ = 1, seconds do
				fill()
				S.wait(1)
				least = math.min(least, infected:getCount())
			end
			local row = sum[on]
			row[1] += count.ray / seconds
			row[2] += count.box / seconds
			row[3] += (os.clock() - cpu) / seconds * 1000
		end
		local n = S.opt("again", 4)
		for _, on in { true, false } do
			local row = sum[on]
			S.log(
				"the watch %s: %.0f rays, %.1f boxes a second, %.1f ms of the processor for a second, never fewer than %d infected",
				if on then "on" else "off",
				row[1] / n,
				row[2] / n,
				row[3] / n,
				least
			)
		end
		W.ray, W.overlapBox = ray, box
		S.expect(#L.notes == 0, "somebody who fights is noticed")

		-- ── it only counts ──────────────────────────────────────────────────

		over = true
		S.wait(6)
		infected:despawnAll()
		infected.spawn = spawn
		S.expect(checks.switch("Calm:on"))
		L.Rules.Enabled = true
		S.expect(L.Rules.Act == false, "Act is on in what goes out")
		local eve = clients[1]
		eve.rest()
		S.wait(4)
		local body, root = eve.body(), eve.root()
		local moved = 0
		local meta = S.module("Round/LeaveMatch")
		local out = meta.putOut
		meta.putOut = function(...)
			moved += 100
			return out(...)
		end
		local owner = 0
		local health = eve.humanoid().Health
		local start = L.open(home, 60) or home
		local last = start
		local began = S.now()
		while S.now() - began < 40 do
			S.wait(0)
			local t = S.now() - began
			-- (Where they were put in the last frame is where they are, but for the engine's own walk and fall.)
			if (eve.root().Position - last).Magnitude > 6 and t > 0.2 then
				moved += 1
			end
			local ok, who = pcall(root.GetNetworkOwner, root)
			if not ok or who ~= eve.player then
				owner += 1
			end
			last = start
				+ V.new(math.sin(t * 2.3) * 28, 12 + math.sin(t) * 9, math.cos(t * 1.7) * 28)
				+ (if t % 5 > 4 then V.new(0, 0, 90) else V.new(0, 0, 0))
			eve.body():PivotTo(CF.new(last))
			eve.root().AssemblyLinearVelocity = V.new(0, 0, 0)
		end
		meta.putOut = out
		S.log("a cheat for 40 s: %d notes, moved %d times, taken %d times", #L.notes, moved, owner)
		S.expect(#L.notes > 5, "a cheat is not noticed")
		S.expect(moved == 0 and owner == 0, "somebody is moved with Act off")
		S.expect(eve.body() == body and eve.humanoid().Health == health, "somebody is hurt with Act off")
	end,
}
