--[[
	cost_crowd — what a second costs a server while eight players fight sixty Commons (never fewer: whoever falls is
	replaced): the processor's time, rays, boxes and remotes. `walk=1` keeps them on their feet all the time. The least of
	`again=` stretches of `each=` seconds is what the tree costs; the others are the machine. Runs on an older tree as
	well: the same seed, one after the other, more than once. No test, a measuring. `parts=1` looks at the stack instead and
	says what share of the time is spent in Security/ and in whatever it calls, by function. `cheats=8` of them run three
	times too fast in circles through whatever stands there, which is the dearest thing for the watch to look at.
	`lines=1` gives all eight a bad line of another kind (alpha 80d and later).
]]

return {
	seconds = 3000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local G, W = S.G, S.G.W
		local V = G.core.T.Vector3
		local infected = S.service("InfectedService")
		local function cpu(): number
			local fields =
				string.split(string.match(readfile("/proc/self/stat") :: string, "%) (.*)$") :: string, " ")
			return (tonumber(fields[12]) + tonumber(fields[13])) / 100
		end
		local clients =
			S.round({ map = S.opt("map", "Clinton"), mode = S.opt("mode", "Classic"), players = 8 })
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("God:on"))
		S.wait(4)
		local home = clients[1].root().Position
		local count = { ray = 0, box = 0, down = 0 }
		local ray, box = W.ray, W.overlapBox
		W.ray = function(...)
			count.ray += 1
			return ray(...)
		end
		W.overlapBox = function(...)
			count.box += 1
			return box(...)
		end
		G.onSend = function()
			count.down += 1
		end
		for i, client in clients do
			client.fight()
			if i <= S.opt("cheats", 0) then
				G.core.S.task.spawn(function()
					local turn = i
					while not client.gone do
						local root = client.root()
						if root then
							turn += 48 / 30 * 0.05
							client.body():PivotTo(
								G.core.T.CFrame.new(
									home + V.new(math.cos(turn) * 30, 0, math.sin(turn) * (22 + i))
								)
							)
						end
						S.wait(0)
					end
				end)
			elseif S.opt("walk", 1) == 1 then
				G.core.S.task.spawn(function()
					local turn = i
					while not client.gone do
						turn += 1
						client.walkTo(
							home + V.new(math.cos(turn * 2.4) * 26, 0, math.sin(turn * 2.4) * 26),
							5,
							3
						)
						S.wait(0.1)
					end
				end)
			end
		end
		if S.opt("lines", 0) == 1 then
			local L = S.use("watch_lib")
			for i, client in clients do
				L.line(client, {
					every = ({ 0, 0.25, 0.5, 1 })[i % 4 + 1],
					hang = { 0.3, 1 + i / 3 },
					after = { 0.3, 2 },
					glide = ({ 0, 0.4 })[i % 2 + 1],
					on = i > 4,
				})
			end
		end
		-- (Nobody comes but whom this scenario sends for.)
		local spawn, mine = infected.spawn, false
		infected.spawn = function(...)
			return if mine then spawn(...) else nil
		end
		local function fill()
			mine = true
			for i = 1, 60 - infected:getCount() do
				infected:spawn("Common", home + V.new(math.cos(i) * 60, 0, math.sin(i) * 60))
			end
			mine = false
		end
		fill()
		S.wait(5)
		local each, rows = S.opt("each", 30), {}
		if S.opt("parts", 0) == 1 then
			profile(true)
		end
		for _ = 1, S.opt("again", 4) do
			count.ray, count.box, count.down = 0, 0, 0
			local from = cpu()
			for _ = 1, each do
				fill()
				S.wait(1)
			end
			table.insert(rows, (cpu() - from) / each * 1000)
			S.log(
				"%.1f ms of the processor for a second; %.0f rays, %.1f boxes, %.1f remotes",
				rows[#rows],
				count.ray / each,
				count.box / each,
				count.down / each
			)
		end
		if S.opt("parts", 0) == 1 then
			local book, looks = profile()
			local list = {}
			for name, n in book do
				if string.find(name, "Security/", 1, true) then
					table.insert(list, { name, n[2] / looks * 100, n[1] / looks * 100 })
				end
			end
			table.sort(list, function(a, b)
				return a[2] > b[2]
			end)
			for i = 1, math.min(#list, 24) do
				S.log("%5.2f%% with all it calls, %5.2f%% itself: %s", list[i][2], list[i][3], list[i][1])
			end
		end
		table.sort(rows)
		S.log("LEAST %.1f  MIDDLE %.1f", rows[1], rows[math.ceil(#rows / 2)])
	end,
}
