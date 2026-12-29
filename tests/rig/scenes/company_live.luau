--[[
	company_live — in company, with the real server behind the screen: somebody's words stand over their head and in the
	captions, and go with them when they are removed in that second; a filter of Roblox's that takes eight seconds is
	called off after three, the reason is on the screen and the wheel is ready again; and whoever the server itself puts
	out of the round (Round/LeaveMatch.putOut) is in the menu, whatever was open, and can play again. boot=0.
	`open=wheel`, `open=pause`, `open=list` or nothing: what is on the screen as they are put out.
]]

local X = CFG.extra
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
	E,
	CFG,
	{ studio = true }
)
live.start()
live.join()
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
local server = live.server
local w, h = ui.viewport()
local KEY = Enum.KeyCode
local Menu = Registry.find("MainMenuController")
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
	return Menu:page() == "Root"
end, 40, "the menu")
local ben, cat
live.behind(function()
	ben, cat = server.join("Ben"), server.join("Cat")
	server.wait(1)
	for _, c in { live.ana, ben, cat } do
		c.fire("RequestMode", "Classic")
	end
	server.till(function()
		for _, c in { live.ana, ben, cat } do
			c.fire("CastMapVote", "Clinton")
			c.fire("CastDifficultyVote", "Easy")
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
		for _, c in { live.ana, ben, cat } do
			c.fire("SetReady", true)
		end
		server.wait(1)
		return server.attr("FL_WavePhase") == "Active"
	end, 120, "a wave")
	local checks = server.use("checks")
	checks.switch("God:on")
	checks.switch("Calm:on")
	local at = live.ana.root().Position
	ben.place(at + vector.create(4, -2.5, -14))
	cat.place(at + vector.create(-4, -2.5, -14))
	return true
end)
run(3)

-- ── their words, and they are gone ──
local function words(text: string): number
	local n = 0
	for _, item in gui("FL_Callouts"):GetDescendants() do
		if item:IsA("TextLabel") and item.Visible and string.find(string.upper(item.Text), text, 1, true) then
			n += 1
		end
	end
	return n
end
live.behind(function()
	ben.fire("SendCallout", 7)
	cat.fire("SendCallout", 6)
	return true
end)
run(0.8)
SHOT("two_talk")
expect(words("I NEED HEALING") >= 1, "what Ben says is over his head")
live.behind(function()
	ben.player:Kick("test")
	return true
end)
run(0.6)
SHOT("one_is_gone")
expect(ben.gone and words("I NEED HEALING") == 0, "his words are still there")

-- ── a filter that takes eight seconds ──
local plain = live.G.X.filter
live.G.X.filter = function(text)
	server.wait(8)
	return plain(text)
end
local before = live.behind(function()
	live.ana.fire("SendCallout", 2)
	return cat.count.Callout or 0
end)
local notice
for _ = 1, 45 do
	run(0.1)
	for _, item in me.PlayerGui:GetDescendants() do
		if item:IsA("TextLabel") and string.find(item.Text, "NOT SENT", 1, true) then
			notice = notice or item
		end
	end
	if notice then
		break
	end
end
SHOT("not_sent")
expect(notice ~= nil, "nobody says that the line was not sent")
run(7)
expect((cat.count.Callout or 0) == before, "and eight seconds later it is said")
live.G.X.filter = plain

-- ── put out by the server ──
local open = X.open
if open == "wheel" then
	input.keyDown(KEY.Q)
	run(0.5)
elseif open == "pause" then
	Registry.find("PauseController"):open()
	run(0.7)
elseif open == "list" then
	Registry.find("PlayerListController"):open()
	run(0.7)
end
SHOT("before")
live.behind(function()
	live.G.module("Round/LeaveMatch").putOut(live.ana.player)
	return true
end)
if open == "wheel" then
	run(0.3)
	input.keyUp(KEY.Q)
end
till(function()
	return Menu:isOpen()
end, 5, "the menu after the server has put her out")
run(2)
SHOT("menu")
expect(me.Character == nil, "she has a body in the menu")
expect(cat.body() ~= nil and server.attr("FL_RoundState") == "InProgress", "the round goes on for Cat")
local Pause = Registry.find("PauseController")
expect(not Pause:isOpen(), "PAUSED is still up")
expect(
	not gui("FL_Wheel").Enabled or gui("FL_Wheel"):FindFirstChild("Hub", true).BackgroundTransparency >= 1,
	"the wheel is still up"
)
expect(ui.viewport() ~= nil, "?")
for _, each in live.errors() do
	fail("the server: %s", each)
end
