--[[
	words_live — the message wheel with the real server behind it: the wheel is held open and let go as soon as it is
	ready, over and over, and every line that goes out is said; the two never disagree about the ten seconds, whatever the
	line is like. ping=0.4 for a slow one. For a computer (pc1080). boot=0.
]]
if DEVICE.touch then
	return -- it is held with a key and led with the mouse
end

local X = CFG.extra
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
	E,
	CFG,
	{ studio = true, ping = tonumber(X.ping) }
)
live.start()
live.join()
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
local server = live.server
local w, h = ui.viewport()
local KEY = Enum.KeyCode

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
local said = {}
live.behind(function()
	local ben = server.join("Ben")
	ben.on("Callout", function(payload)
		if payload.auto == nil then
			table.insert(said, { at = server.now(), phrase = payload.phrase, kind = payload.kind })
		end
	end)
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

local screen = gui("FL_Wheel")
local hub = screen:FindFirstChild("Hub", true).Words
local mouse = game:GetService("UserInputService")
-- Holds PING, points at a line and lets go as soon as one may be said.
local function say(index: number)
	mouse.MouseBehavior = Enum.MouseBehavior.LockCenter
	input.keyDown(KEY.Q)
	run(0.4)
	local around = (index - 1) / 8 * 2 * math.pi
	local at = input.mouse
	input.move(at.X + math.sin(around) * 170, at.Y - math.cos(around) * 110)
	step()
	input.moved = Vector2.zero
	for _ = 1, 1000 do
		if hub.Text == "LET GO\nTO SAY IT" then
			break
		end
		run(0.02)
	end
	expect(hub.Text == "LET GO\nTO SAY IT", "the wheel is never ready: %s", hub.Text)
	input.keyUp(KEY.Q)
	step()
end
local LINES = { 1, 5, 1, 3, 7, 1 }
for _, index in LINES do
	say(index)
end
run(2)
expect(#said == #LINES, "%d of %d lines were said", #said, #LINES)
for index, one in said do
	expect(one.phrase == LINES[index], "line %d was %s", index, tostring(one.phrase))
	if index > 1 then
		local apart = one.at - said[index - 1].at
		print(string.format("%.2f s after the one before", apart))
		expect(apart >= 10, "%.2f s between two lines", apart)
		expect(apart < 11.5, "%.2f s: more than the wheel had to wait", apart)
	end
end

-- And Roblox's filter does not answer: the wheel is ready again as soon as that is known.
run(11)
local before = #said
live.behind(function()
	server.use("checks").switch("Words:silent")
	return true
end)
say(2)
run(1.8)
expect(#said == before, "a line nobody has looked at was said")
expect(
	string.find(gui("FL_Hud"):FindFirstChild("Notice", true).Text, "NOT SENT", 1, true) ~= nil,
	"no word of why"
)
live.behind(function()
	server.use("checks").switch("Words:off")
	return true
end)
local from = os.clock()
say(2)
run(1.5)
expect(os.clock() - from < 3, "the next one had to be waited for")
expect(#said == before + 1 and said[#said].phrase == 2, "the next one was not said")
for _, each in live.errors() do
	expect(false, "the server: %s", each)
end
