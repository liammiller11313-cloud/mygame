--[[
	stairs_timeline — somebody new, alone, who presses PLAY NOW and nothing else, on the real client with the real server
	behind it (wire/live.luau): where the time goes from the first frame to the first zombie, second by second. boot=0.

		python3 -I tests/rig/screens.py . stairs_timeline iphone14,pc1080 boot=0

		first=BigSkip       IntroConfig.FirstRound for this run (Film, BigSkip, Later)
		off=1               GameModeConfig.FirstRound switched off: the clock everybody has
		map=1               they press the first map on the vote as soon as it is there
		skip=1              they press SKIP three seconds into the film
		ready=1             they press READY as soon as they can
		rounds=3            how many rounds they have finished before (0)
		most=260            the longest a first zombie may take, from PLAY NOW on; more is a fail

	A press for each row is what a person does; everything else is the game's own time. What a real machine needs to load a
	map and an avatar is not in it: here both are there at once.
]]

local X = CFG.extra
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(E, CFG, {})
--[[ Another word in two frozen configs, for the server and the screen alike. ]]
local function patch(path: string, source: string): string?
	if X.first and string.find(path, "IntroConfig.lua", 1, true) then
		return (
			string.gsub(source, 'IntroConfig%.FirstRound = "%a+"', `IntroConfig.FirstRound = "{X.first}"`)
		)
	elseif X.off and string.find(path, "GameModeConfig.lua", 1, true) then
		return (string.gsub(source, "(FirstRound = table%.freeze%({%s+Enabled = )true", "%1false"))
	end
	return nil
end
E.env.patch = patch
live.G.core.E.patch = patch
live.start()
local profile = nil
if X.rounds then
	local life = live.server.lib("Config/LeaderboardConfig").blankLifetime()
	life.rounds = tonumber(X.rounds)
	profile = { version = 1, dollars = 500, lifetime = life, tourPaid = true }
end
live.join(profile)

local zero = live.wire.now()
local rows = {}
local at: { [string]: number } = {}
local function mark(name: string)
	if not at[name] then
		at[name] = live.wire.now() - zero
		table.insert(rows, name)
	end
end
if not game:GetService("ReplicatedStorage"):FindFirstChild("Assets") then
	guns()
end
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
PA = require(moduleAt("shared/Net/Attributes")).Player
local Menu, Splash = Registry.find("MainMenuController"), Registry.find("SplashController")
local Vote, Film = Registry.find("MapVoteController"), Registry.find("IntroController")
local Brief = Registry.find("BriefController")
local Ask = Registry.find("RequisitionController")
local server = live.server

-- The one in front: Wally's first card has a PLAY NOW of its own over the menu's.
local function button(text: string): any
	local screens = playerGui:GetChildren()
	table.sort(screens, function(a, b)
		return a:IsA("ScreenGui") and b:IsA("ScreenGui") and a.DisplayOrder > b.DisplayOrder
	end)
	for _, gui in screens do
		if gui:IsA("ScreenGui") and gui.Enabled then
			for _, each in buttons(gui) do
				for _, word in words(gui) do
					if word.text == text and word.object:IsDescendantOf(each.object) then
						return each.object
					end
				end
			end
		end
	end
	return nil
end

local pressed, drawn = false, {}
local function shot(name)
	if not drawn[name] then
		drawn[name] = true
		SHOT(string.format("%02d_%s", #rows, name))
	end
end
local filmGui
local infected = server.service("InfectedService")
local function look()
	local now = live.wire.now() - zero
	if not Splash:isRunning() then
		mark("the loading screen is over")
	end
	if Menu:page() == "Root" and at["the loading screen is over"] then
		mark("the menu")
	end
	if at["the menu"] and not pressed and now - at["the menu"] > 3 then
		local now_ = button("PLAY NOW") or (X.rounds and button("PLAY"))
		if now_ then
			pressed = true
			mark("PRESSES PLAY NOW")
			tap(now_)
			if X.rounds then
				run(1)
				tap(Menu:spot("Modes")[1])
			end
		end
	end
	if Vote:isOpen() then
		mark("the map vote opens")
	end
	if X.map and Vote:isOpen() and not at["PRESSES A MAP"] and now - at["the map vote opens"] > 3 then
		mark("PRESSES A MAP")
		tap(buttons(playerGui.FL_MapVote)[1].object)
	end
	if server.service("MapVoteService"):hasDecided() then
		mark("the map is decided")
	end
	local state = workspace:GetAttribute("FL_RoundState")
	if server.service("RoundService"):isRunning() then
		mark("the lobby's countdown is over")
	end
	if state == "Starting" then
		mark("the round is set up")
	end
	if Film:isRunning() then
		mark("the film: black")
		filmGui = filmGui or playerGui:FindFirstChild("FL_Intro")
		if filmGui and filmGui.Black.BackgroundTransparency > 0.05 then
			mark("the film: first picture")
			if X.skip and now - at["the film: first picture"] > 3 then
				local skip = button("SKIP")
				if skip and not at["PRESSES SKIP"] then
					mark("PRESSES SKIP")
					tap(skip)
				end
			end
		end
	elseif at["the film: black"] then
		mark("the film is over")
	end
	if state == "Starting" and (Brief:isOpen() or Ask:isOpen()) then
		mark("the page at the gate opens")
		if X.ready and not at["PRESSES READY"] and now - at["the page at the gate opens"] > 6 then
			local go = button("READY")
			if go then
				mark("PRESSES READY")
				tap(go)
			end
		end
	end
	if at["the round is set up"] and workspace:GetAttribute("FL_ReadyHold") ~= true then
		mark("the gate opens")
	end
	if state == "InProgress" then
		mark("wave 1")
	end
	if at["wave 1"] then
		for _, body in infected:getAlive() do
			mark("the first zombie is on the map")
			local root = body.PrimaryPart or body:FindFirstChildWhichIsA("BasePart")
			if root and (root.Position - live.ana.root().Position).Magnitude < 40 then
				mark("the first zombie is within 40 studs")
			end
		end
	end
end

for _ = 1, 420 * 5 do
	run(0.2)
	look()
	for _, row in { "the page at the gate opens", "the film: first picture", "wave 1", "PRESSES PLAY NOW" } do
		if at[row] and live.wire.now() - zero - at[row] > 2 then
			shot((string.gsub(row, "[^%w]", "_")))
		end
	end
	if at["the first zombie is within 40 studs"] then
		break
	end
end
local before = 0
print("   from the first frame    since the line before")
for _, name in rows do
	print(string.format("%10.1f s %20.1f s   %s", at[name], at[name] - before, name))
	before = at[name]
end
local wait = (at["the first zombie is within 40 studs"] or 999) - (at["PRESSES PLAY NOW"] or 0)
print(
	string.format(
		"from PLAY NOW to a zombie within 40 studs: %.1f s, on %s",
		wait,
		tostring(workspace:GetAttribute("FL_CurrentMap"))
	)
)
expect(wait <= (tonumber(X.most) or 260), "it took %.1f s", wait)
-- And the steps of it, as Roblox gets them (Economy/StairsService): the real screen says that the menu is there.
local steps = {}
for _, each in server.E.charts do
	if each.call == "Onboarding" then
		table.insert(steps, each[1])
	end
end
if server.lib("Net/Remotes").Event.MenuSeen then
	local said = table.concat(steps, " ")
	expect(said == (if X.rounds then "" else "1 2 3 4 5"), "the steps are %q", said)
end
for _, line in live.errors() do
	expect(false, "the server: %s", line)
end
