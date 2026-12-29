--[[
	pause_guest — somebody alone has paused, and somebody else's game comes up: the pause is over, as it has to be, and
	whoever paused is told so, by ear and under RESUME, in the list and out of SETTINGS. RESUME gives everything back, and
	the next pause is not one. On the real client with the real server (wire/live.luau), boot=0.
]]

local X = CFG.extra
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
	E,
	CFG,
	{ studio = true, ping = tonumber(X.ping), seed = tonumber(X.seed) }
)
loadchunk(readfile(CFG.rig .. "/wire/eyes.luau"), "=tests/rig/wire/eyes.luau")()()
live.start()
live.join()
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
PA = require(moduleAt("shared/Net/Attributes")).Player
local LA = require(moduleAt("shared/Net/Attributes")).Loadout
local server = live.server
local w, h = ui.viewport()
local KEY = Enum.KeyCode
local HOLD = tonumber(X.hold) or 9
local LAG = (tonumber(X.ping) or 0.05) * 2 + 0.5
local find = Registry.find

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
if find("SplashController"):isRunning() then
	input.down(w / 2, h / 2)
	run(0.07)
	input.up()
end
till(function()
	return find("MainMenuController"):page() == "Root"
end, 40, "the menu")
local mode = X.mode or "Classic"
live.behind(function()
	server.wait(1)
	live.ana.fire("RequestMode", mode)
	server.till(function()
		live.ana.fire("CastMapVote", X.map or "Zombieville")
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
		live.ana.fire("SetReady", true)
		server.wait(1)
		return server.attr("FL_WavePhase") == "Active"
	end, 120, "a wave")
	local checks = server.use("checks")
	checks.switch("God:on")
	checks.switch("Calm:on")
	return true
end)
run(3)

local pause, Input = find("PauseController"), find("InputController")
local function paused(): boolean
	return workspace:GetAttribute("FL_Paused") == true
end
local line = playerGui.FL_Pause:FindFirstChild("Resume", true):FindFirstChild("Line", true)
local TOLD = "Somebody is here now"
local function told(): boolean
	return string.find(line.Text, TOLD, 1, true) ~= nil
end
local cue = require(moduleAt("shared/Config/AudioConfig")).UI.ObjectiveChange
local heard = 0
local UiSound = require(moduleAt("client/UI/UiSound"))
local play = UiSound.play
UiSound.play = function(what, ...)
	heard += if what == cue then 1 else 0
	return play(what, ...)
end

pause:open()
run(1)
expect(paused() and not told(), "alone it is a pause, and RESUME says '%s'", line.Text)
local settings = X.settings ~= nil
if settings then
	tap(playerGui.FL_Pause:FindFirstChild("Settings", true))
	run(1)
	expect(paused(), "and under SETTINGS")
end
local ben
live.behind(function()
	ben = server.join("Ben", { load = 6 })
	return true
end)
run(3)
expect(paused(), "it held while Ben's game was loading")
till(function()
	return not paused()
end, 20, "Ben is here, and the round goes on")
run(0.5)
expect(heard == 1, "it is heard once (%d)", heard)
if settings then
	expect(find("SettingsController"):isOpen(), "SETTINGS is still up")
	find("SettingsController"):close()
	run(0.7)
end
expect(pause:isOpen() and told(), "the list says so: '%s'", line.Text)
expect(shown(line), "where it can be seen")
SHOT(if settings then "after_settings" else "list")
for _, each in spills(gui("FL_Pause")) do
	expect(false, "'%s' runs over its box: %.0f in %.0f", each.object.Text, each.wide, each.room)
end
tap(playerGui.FL_Pause:FindFirstChild("Resume", true))
run(0.5)
expect(Input:isEnabled() and not pause:isOpen(), "RESUME gives the controls back")
pause:open()
run(1)
expect(not paused() and not told(), "with Ben there it is no pause, and nothing new (%s)", line.Text)
pause:close()
live.behind(function()
	server.G.leave(ben)
	return true
end)
run(2)
heard = 0
pause:open()
run(1)
expect(paused() and not told(), "alone again it is one")
pause:close()
run(1)
expect(not paused() and heard == 0, "and RESUME makes no sound of it")
for _, each in live.errors() do
	expect(false, "the server: %s", each)
end
