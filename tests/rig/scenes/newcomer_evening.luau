--[[
	newcomer_evening — somebody's first minutes with the real client and the real server behind it (wire/live.luau), as a
	stranger spends them: every word that comes onto the screen with its second, and a picture every `every` seconds.
	boot=0.

		python3 -I tests/rig/screens.py . newcomer_evening iphone14 boot=0 every=5 draw=1 out=/tmp/p

		skip=0.05           SKIP is pressed so many seconds after the film's button is there (skips=2: twice, gap= apart)
		tv=1                they press TURN ON THE TV as soon as it is asked for
		map=1               they press the first map (2, 3 or 4: another one)
		ready=6             they press READY so many seconds after the page is up
		moves=1             they walk and look round by themselves as soon as the gate is open
		shop=1              they open the shop at the gate and stay in it
		mode=Classic        they ask for this one and not for PLAY NOW's
		friend=12           a friend is on the server and joins the round so many seconds after PLAY NOW (friendrounds=9)
		running=Campaign    somebody plays that already, for after=90 seconds (running=vote: they are at the vote)
		invite=5            a friend asks them into a party, so many seconds after SKIP is there
		until=wave|fight    where it ends: a zombie within 40 studs (wave), or most= seconds after PLAY NOW
]]

local X = CFG.extra
local num = function(name: string, default: any): any
	return tonumber(X[name]) or default
end
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
	E,
	CFG,
	{ map = X.level, seed = num("seed", 1) }
)
loadchunk(readfile(CFG.rig .. "/wire/eyes.luau"), "=tests/rig/wire/eyes.luau")()()
live.start()
local profile = nil
if X.rounds then
	local life = live.server.lib("Config/LeaderboardConfig").blankLifetime()
	life.rounds = tonumber(X.rounds)
	profile = { version = 1, dollars = 500, lifetime = life, tourPaid = true }
end
if X.running then
	-- Somebody plays here already, and is in the first wave or the vote as they come.
	local other, G = nil, live.G
	G.core.S.task.spawn(function()
		other = live.server.join("Bea", { userId = 1002 })
		live.server.till(function()
			return other.loaded and live.server.service("ProfileService"):isReady(other.player)
		end, 30, "Bea is here")
		live.server.service("ProfileService"):getLifetime(other.player).rounds = 9
		other.fire("RequestMode", if X.running == "vote" then "Campaign" else X.running)
		live.server.till(function()
			return other.root() ~= nil
		end, 90, "Bea is in the round")
		other.fire("SetReady", true)
		live.server.use("checks").help({ other })
		other.fight()
	end)
	for _ = 1, (if X.running == "vote" then 8 else num("after", 90)) * G.core.S.hz do
		G.step()
	end
end
live.join(profile)
local zero = live.wire.now()
local function now(): number
	return live.wire.now() - zero
end
if not game:GetService("ReplicatedStorage"):FindFirstChild("Assets") then
	guns()
end
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
PA = require(moduleAt("shared/Net/Attributes")).Player
local Menu, Splash = Registry.find("MainMenuController"), Registry.find("SplashController")
local Vote, Film = Registry.find("MapVoteController"), Registry.find("IntroController")
local Brief, Ask = Registry.find("BriefController"), Registry.find("RequisitionController")
local server = live.server
local quiet = { SetAimState = true, UpdateAim = true, Move = true }
live.onSend = function(name, ...)
	if not quiet[name] then
		print(string.format("%7.1f   > sends %s %s", now(), name, tostring((...))))
	end
end

local function screens(): { any }
	local out = {}
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			table.insert(out, gui)
		end
	end
	table.sort(out, function(a, b)
		return a.DisplayOrder > b.DisplayOrder
	end)
	return out
end
local function button(text: string, of: string?): any
	for _, gui in screens() do
		if not of or gui.Name == of then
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

-- What came onto the glass since the last look: numbers that count are one word.
local shown: { [string]: boolean } = {}
local said: { [string]: number } = {} -- the first second of each word
local function tell()
	local there: { [string]: boolean } = {}
	for _, gui in screens() do
		local new = {}
		for _, word in words(gui) do
			local text = string.gsub(string.gsub(word.text, "%s+", " "), "%d+", "#")
			local id = gui.Name .. ":" .. text
			said[word.text] = said[word.text] or now()
			if text ~= "" and text ~= " " and not there[id] then
				there[id] = true
				if not shown[id] then
					table.insert(new, (string.gsub(word.text, "%s+", " ")))
				end
			end
		end
		if #new > 0 then
			print(string.format("%7.1f   %s: %s", now(), gui.Name, table.concat(new, " | ")))
		end
	end
	shown = there
end
local function pressable(): string
	local list = {}
	for _, gui in screens() do
		for _, each in buttons(gui) do
			table.insert(list, gui.Name .. "." .. each.object.Name)
		end
	end
	return table.concat(list, " ")
end
local lastShot, shots, every = -100, 0, num("every", 0)
local function shot(name: string)
	shots += 1
	SHOT(string.format("%03d_%05.1f_%s", shots, now(), name))
end

local at: { [string]: number } = {}
local function mark(name: string): boolean
	if at[name] then
		return false
	end
	at[name] = now()
	print(string.format("%7.1f == %s", now(), name))
	return true
end
local function since(name: string): number
	return if at[name] then now() - at[name] else -1
end
local friend = nil
local infected = server.service("InfectedService")
local film = nil
local skipped = 0
local function look()
	if not Splash:isRunning() then
		mark("the loading screen is over")
	end
	if Menu:page() == "Root" and at["the loading screen is over"] then
		mark("the menu")
	end
	if at["the menu"] and since("the menu") > num("think", 3) and not at["PRESSES PLAY"] then
		if X.mode then
			-- Wally's first card has only PLAY NOW and the way round. What a mode's own card sends comes of it, however long that takes.
			mark("PRESSES PLAY")
			live.behind(function()
				live.ana.fire("RequestMode", X.mode)
				return true
			end)
		else
			local go = button("PLAY NOW")
			if go then
				mark("PRESSES PLAY")
				tap(go)
			elseif X.rounds then
				mark("PRESSES PLAY")
				tap(button("PLAY"))
				run(1)
				tap(Menu:spot("Modes")[1])
			end
		end
	end
	if X.friend and since("PRESSES PLAY") >= num("friend", 0) and not friend then
		mark("A FRIEND COMES")
		live.behind(function()
			friend = server.join("Bea", { userId = 1002 })
			server.service("ProfileService"):getLifetime(friend.player).rounds = num("friendrounds", 9)
			friend.fire("RequestMode", workspace:GetAttribute("FL_Mode") or "Campaign")
			return true
		end)
	end
	if
		X.invite
		and at["SKIP is there"]
		and since("SKIP is there") >= num("invite", 5)
		and mark("A FRIEND ASKS THEM")
	then
		live.behind(function()
			local asks = server.join("Cat", { userId = 1003 })
			server.till(function()
				return asks.loaded and server.service("ProfileService"):isReady(asks.player)
			end, 20, "the friend is here")
			asks.fire("CreateLobby", "Campaign")
			server.wait(1)
			asks.fire("PartyInvite", 1001, "Campaign")
			return true
		end)
	end
	if friend and not at["the friend has a body"] and friend.root() then
		mark("the friend has a body")
	end
	if Vote:isOpen() then
		mark("the map vote opens")
		if X.map and since("the map vote opens") > 3 and mark("PRESSES A MAP") then
			tap(buttons(playerGui.FL_MapVote)[num("map", 1)].object)
		end
	end
	local state = workspace:GetAttribute("FL_RoundState")
	if state == "Starting" then
		mark("the round is set up")
	end
	if Film:isRunning() then
		mark("the film: black")
		film = playerGui:FindFirstChild("FL_Intro")
		local skip = film and film:FindFirstChild("Skip", true)
		if skip and skip.Visible then
			mark("SKIP is there")
		end
		if
			X.skip
			and at["SKIP is there"]
			and since("SKIP is there") >= num("skip", 0) + skipped * num("gap", 0.15)
		then
			if skipped < num("skips", 1) then
				skipped += 1
				print(string.format("%7.1f == PRESSES SKIP %d", now(), skipped))
				if DEVICE.pad then
					key(Enum.KeyCode.ButtonB, num("held", 1.2))
				elseif X.held then
					key(Enum.KeyCode.Space, num("held", 1.2))
				else
					tap(skip)
				end
			end
		end
	elseif at["the film: black"] then
		mark("the film is over")
	end
	if state == "Starting" and (Brief:isOpen() or Ask:isOpen()) then
		mark("the page at the gate opens")
		if X.ready and since("the page at the gate opens") > num("ready", 6) and not at["PRESSES READY"] then
			local go = button("READY")
			if go then
				mark("PRESSES READY")
				tap(go)
			end
		end
	end
	if X.shop and since("the page at the gate opens") > num("shop", 2) and not at["PRESSES SHOP"] then
		local shop = button("SHOP", "FL_Brief")
		if shop then
			mark("PRESSES SHOP")
			tap(shop)
		end
	end
	if at["the round is set up"] and workspace:GetAttribute("FL_ReadyHold") ~= true then
		mark("the gate opens")
	end
	if
		X.moves
		and at["the gate opens"]
		and since("the gate opens") > 0.5
		and mark("WALKS AND LOOKS ROUND")
	then
		live.G.core.S.task.spawn(function()
			local from = live.ana.root().Position
			for _, way in { { 12, 0 }, { 12, 12 }, { 0, 12 }, { 0, 0 } } do
				live.ana.walkTo(from + live.G.core.T.Vector3.new(way[1], 0, way[2]), 3, 2)
			end
		end)
	end
	if state == "InProgress" then
		mark("wave 1")
	end
	if at["wave 1"] then
		for _, body in infected:getAlive() do
			mark("the first zombie is on the map")
			local root = body.PrimaryPart or body:FindFirstChildWhichIsA("BasePart")
			local mine = live.ana.root()
			if root and mine then
				local d = (root.Position - mine.Position).Magnitude
				if not at["the first zombie is on the map, how far"] then
					at["the first zombie is on the map, how far"] = d
					local f = mine.CFrame:PointToObjectSpace(root.Position)
					print(
						string.format(
							"          it is %.0f studs away, %s (%.0f, %.0f, %.0f)",
							d,
							if f.Z < 0 then "in front" else "behind",
							f.X,
							f.Y,
							f.Z
						)
					)
				end
				if d < 40 then
					mark("the first zombie is within 40 studs")
				end
				if d < 7 then
					mark("the first zombie is within 7 studs")
				end
			end
		end
	end
	local health = me:GetAttribute(PA.Health)
	local st = me:GetAttribute(PA.State)
	if at["wave 1"] and st ~= at.state then
		at.state = st
		print(string.format("%7.1f == state %s, health %s", now(), tostring(st), tostring(health)))
	end
end

local stopAt = num("most", 200)
for _ = 1, 600 * 10 do
	run(0.1)
	look()
	tell()
	if every > 0 and now() - lastShot >= every then
		lastShot = now()
		shot("look")
		if X.can then
			print(string.format("%7.1f   can press: %s", now(), pressable()))
		end
	end
	if at["the first zombie is within 40 studs"] and X["until"] ~= "fight" then
		break
	end
	if since("PRESSES PLAY") > stopAt then
		break
	end
end
-- Whoever has never played learns to walk before anything comes, and reads from which side it does.
if not X.rounds and not X.friend and not X.running and at["the first zombie is within 40 studs"] then
	local walk, howl = said["WALK"], nil
	for text, when in said do
		if string.find(text, "THE HORDE, FAR OFF", 1, true) then
			howl = when
		end
	end
	expect(
		X.moves or (walk ~= nil and walk < at["wave 1"]),
		"WALK comes before wave 1 (%s, %.1f)",
		tostring(walk),
		at["wave 1"]
	)
	local badge = said["BADGE EARNED"]
	expect(badge ~= nil or not X.moves, "whoever knows how has the badge's card in the prep")
	expect(badge == nil or badge < at["wave 1"], "no badge's card is up as the first of them come")
	expect(
		howl ~= nil and howl < at["the first zombie is within 40 studs"],
		"the howl's words come before they do (%s, %.1f)",
		tostring(howl),
		at["the first zombie is within 40 studs"]
	)
end
expect(said["-0"] == nil, "a clock says -0")
local steps = {}
for _, each in server.E.charts do
	if each.call == "Onboarding" and each.name == "Ana" then
		table.insert(steps, string.format("%d", each[1]))
	end
end
print("the steps: " .. table.concat(steps, " "))
if at["the first zombie is within 40 studs"] then
	print(
		string.format(
			"from PLAY to a zombie within 40 studs: %.1f s on %s, %s",
			at["the first zombie is within 40 studs"] - at["PRESSES PLAY"],
			tostring(workspace:GetAttribute("FL_CurrentMap")),
			tostring(workspace:GetAttribute("FL_Difficulty"))
		)
	)
end
for _, line in live.errors() do
	expect(false, "the server: %s", line)
end
