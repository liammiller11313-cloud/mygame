--[[
	honest_count — what the real client sends in a fight by somebody who does everything as fast as hands can, counted on
	the real server's side: every remote, and the most of all together in any ten seconds, against GateRules.Flood; and
	nothing of it is in the book (Security/Watchbook). The quickest guns with the trigger down; a slow one and a quick one
	by turns, by the keys and by the mouse wheel; the trigger, SHOVE, AIM, CROUCH, SPRINT and the reload all at once.
	Prints a table. boot=0.   guns=KrissVector,Glock18   first and second gun of the quick turn

		python3 -I tests/rig/screens.py . honest_count pc1080 boot=0
]]

if DEVICE.touch then
	return -- it is about keys and the mouse wheel
end
local X = CFG.extra
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
	E,
	CFG,
	{ map = X.map, studio = true }
)
loadchunk(readfile(CFG.rig .. "/wire/eyes.luau"), "=tests/rig/wire/eyes.luau")()()
live.start()
live.join()
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
local server = live.server
local w, h = ui.viewport()
local function till(f, seconds: number, what: string)
	for _ = 1, seconds * 10 do
		if f() then
			return true
		end
		run(0.1)
	end
	return expect(false, "after %d s still not: %s", seconds, what)
end
run(4)
if Registry.find("SplashController"):isRunning() then
	input.down(w / 2, h / 2)
	run(0.07)
	input.up()
end
till(function()
	return Registry.find("MainMenuController"):page() == "Root"
end, 40, "the menu")
live.behind(function()
	local ben = server.join("Ben")
	server.wait(1)
	for _, c in { live.ana, ben } do
		c.fire("RequestMode", "Classic")
	end
	server.till(function()
		for _, c in { live.ana, ben } do
			c.fire("CastMapVote", "Zombieville")
		end
		server.wait(0.5)
		return live.ana.root() ~= nil
	end, 90, "a round begins")
	return true
end)
till(function()
	return me.Character ~= nil and workspace:GetAttribute("FL_RoundState") == "InProgress"
end, 60, "a round")
live.behind(function()
	server.till(function()
		for _, c in server.K.clients or { live.ana } do
			c.fire("SetReady", true)
		end
		server.wait(1)
		return server.attr("FL_WavePhase") == "Active"
	end, 120, "a wave")
	local checks = server.use("checks")
	checks.switch("God:on")
	checks.switch("Calm:on")
	return true
end)
run(3)

-- ── the count ───────────────────────────────────────────────────────────────

local Watchbook = server.module("Security/Watchbook")
local Flood = server.module("Security/GateRules").Flood
local heard: { [string]: number } = {}
local times = {}
for name, remote in server.lib("Net/Remotes").Event do
	remote.OnServerEvent:Connect(function(player)
		if player == live.ana.player then
			heard[name] = (heard[name] or 0) + 1
			table.insert(times, live.server.now())
		end
	end)
end
local function report(what: string, seconds: number)
	run(0.5)
	local words, all = {}, 0
	for name, n in heard do
		all += n
		table.insert(words, string.format("%s %d", name, n))
	end
	table.sort(words)
	local most, from = 0, 1
	for i = 1, #times do
		while times[i] - times[from] > Flood.Every do
			from += 1
		end
		most = math.max(most, i - from + 1)
	end
	print(
		string.format(
			"%s: %d messages in %d s, never more than %d in ten (of %d): %s",
			what,
			all,
			seconds,
			most,
			Flood.Most,
			table.concat(words, ", ")
		)
	)
	expect(all > 0, "%s: nothing was sent", what)
	expect(most < Flood.Most / 3, "%s: %d messages in ten seconds", what, most)
	for kind, entry in Watchbook.of(live.ana.player) or {} do
		expect(false, "%s: they are in the book: %s x%d, %.1f", what, kind, entry.count, entry.worst)
	end
	table.clear(heard)
	table.clear(times)
	server.module("Security/Habits").forget(live.ana.player)
	Watchbook.forget(live.ana.player)
end
local slot = { Primary = Enum.KeyCode.One, Secondary = Enum.KeyCode.Two }
local inventory = server.service("InventoryService")
local function give(id: string)
	live.behind(function()
		inventory:giveWeapon(live.ana.player, id)
		return true
	end)
	run(0.3)
end
local function fill()
	live.behind(function()
		inventory:restock(live.ana.player, "Primary")
		inventory:restock(live.ana.player, "Secondary")
		return true
	end)
end

-- The trigger down, and nothing else, with the quickest guns there are.
for _, id in { "KrissVector", "MP7A1" } do
	give(id)
	key(slot.Primary)
	run(1.5)
	table.clear(heard)
	table.clear(times)
	input.down(w / 2, h / 2)
	for _ = 1, 20 do
		run(1)
		fill()
	end
	input.up()
	report(id .. ", the trigger held", 20)
end

-- One shot each, by the keys, as quick as they come out.
for _, pair in
	{ { "FlintLock", "Magnum357" }, { "NostalgicPump", "DualBerettas" }, { "M24", "DualBerettas" } }
do
	give(pair[1])
	give(pair[2])
	run(1)
	table.clear(heard)
	table.clear(times)
	local shots = 0
	for turn = 1, 60 do
		key(if turn % 2 == 1 then slot.Primary else slot.Secondary)
		-- (Clicking all the while: a click a little early is kept, and is the shot.)
		for _ = 1, 9 do
			local before = heard.FireWeapon or 0
			input.down(w / 2, h / 2)
			run(0.05)
			input.up()
			run(0.1)
			if (heard.FireWeapon or 0) > before then
				shots += 1
				break
			end
		end
		if turn % 6 == 0 then
			fill()
		end
	end
	expect(shots > 20, "%d shots by turns", shots)
	report(pair[1] .. " and " .. pair[2] .. " by turns", 60)
end

-- The wheel, spun, with the trigger down.
table.clear(heard)
table.clear(times)
input.down(w / 2, h / 2)
for turn = 1, 200 do
	input.wheel(w / 2, h / 2, if turn % 7 < 4 then 1 else -1)
	run(0.05)
end
input.up()
report("the wheel spun", 10)

-- And everything at once.
give("KrissVector")
key(slot.Primary)
run(1)
table.clear(heard)
table.clear(times)
input.down(w / 2, h / 2)
for turn = 1, 200 do
	local K = Enum.KeyCode
	local each = { K.V, K.R, K.C, K.LeftShift, K.E, K.LeftControl, K.F, K.Q }
	local one = each[turn % #each + 1]
	input.keyDown(one)
	run(0.05)
	input.keyUp(one)
	run(0.05)
	if turn % 20 == 0 then
		fill()
	end
end
input.up()
report("everything at once", 20)
