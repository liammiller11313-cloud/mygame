--[[
	fix_narrow — every poster there is after a round, with the lobby's clock running over it: each word on the glass, in
	its box and off the others, none of them under Roblox's own buttons or under the clock, and both ways on in reach.
	A phone held upright and half a window have to pass as well as the screens the game is made for.
	    only=held        one poster, by its name below
	    window=640x800   a window of that size instead of the screen
]]
local W = game:GetService("Workspace")
local GA = Attributes.Game
local eyes = loadchunk(readfile(CFG.here .. "/att_hud_eyes.luau"), "=eyes")()
local NAMES = { "NightOwl_77", "BrickLayer", "LampLighter_XL", "Moth", "Dana_R", "Wick", "Ember" }

local across, down = string.match(CFG.extra.window or "", "^(%d+)x(%d+)$")
if across then
	local other = table.clone(DEVICE)
	other.w, other.h = tonumber(across), tonumber(down)
	setDevice(other, true)
	run(0.5)
end
menu()
round({ wave = 15, mode = "Classic", mates = 7 })

local function board(count: number, alive: boolean, extra: any?): any
	local scores = {}
	for index = 1, count do
		local name = if index == 1 then me.Name else NAMES[index - 1]
		local row = {
			kills = 340 - index * 31,
			headshots = 96 - index * 7,
			revives = index % 3,
			saves = index % 4,
			healed = 120 + index,
			covers = index % 5,
			downs = 1,
			incaps = 1,
			deaths = if alive then 0 else 1,
			damageTaken = 1200 + index * 40,
			alive = alive,
			state = if alive then "Healthy" else "Dead",
		}
		for key, value in extra or {} do
			row[key] = value
		end
		scores[name] = row
	end
	return scores
end

local places = {}
for index = 1, 8 do
	table.insert(places, {
		userId = if index == 2 then me.UserId else 2000 + index,
		name = if index == 2 then me.Name else NAMES[if index == 1 then 1 else index - 1],
		display = if index == 2 then me.DisplayName else NAMES[if index == 1 then 1 else index - 1],
		place = index,
		beaten = 12 - index,
		kills = 90 - index * 6,
		left = index == 8,
	})
end
local rivals = { winner = 2001, winnerName = "LampLighter_XL_the_Third", elapsed = 640, places = places }
local champion = table.clone(rivals)
champion.winner = me.UserId
local together =
	{ towersLit = 5, towersTotal = 5, wave = 18, escaped = { me.Name }, elapsed = 1505, together = true }
local campaign = { towersLit = 5, towersTotal = 5, wave = 18, escaped = { me.Name }, elapsed = 1505 }

local POSTERS = {
	{ "held", "Classic", "Victory", { extraction = true, dawn = true, scores = board(8, true) } },
	{
		"extracted",
		"Classic",
		"Victory",
		{ extraction = true, extracted = { me.Name }, dawn = true, scores = board(8, true) },
	},
	{ "survived", "Classic", "Victory", { scores = board(4, true) } },
	{ "wiped", "Classic", "TeamWipe", { waveReached = 12, scores = board(8, false) } },
	{ "them", "Versus", "TeamWipe", { waveReached = 7, scores = board(8, false, { infected = true }) } },
	{ "held_out", "Versus", "Victory", { scores = board(8, false, { infected = true }) } },
	{ "second", "EveryMan", "Victory", { everyman = rivals, scores = board(8, false) } },
	{ "won", "EveryMan", "Victory", { everyman = champion, scores = board(8, false) } },
	{ "alone", "Campaign", "Victory", { campaign = campaign, scores = board(1, true) } },
	{ "team", "Campaign", "Victory", { campaign = campaign, scores = board(4, true) } },
	{ "together", "Campaign", "Victory", { campaign = together, scores = board(3, true) } },
	{ "together8", "Campaign", "Victory", { campaign = together, scores = board(8, true) } },
	{ "team8", "Campaign", "TeamWipe", { campaign = campaign, scores = board(8, false) } },
}

for _, poster in POSTERS do
	local name, mode, outcome, more = poster[1], poster[2], poster[3], poster[4]
	if CFG.extra.only and CFG.extra.only ~= name then
		continue
	end
	W:SetAttribute(GA.RoundState, "Lobby")
	hear("RoundStateChanged", { state = "Lobby", payload = {} })
	run(1)
	W:SetAttribute(GA.Mode, mode)
	me:SetAttribute(PA.VersusRole, if mode == "Versus" then "Infected" else "")
	me:SetAttribute(PA.State, "Healthy")
	W:SetAttribute(GA.RoundState, "InProgress")
	hear("RoundStateChanged", { state = "InProgress", payload = {} })
	run(1)
	W:SetAttribute(GA.WavePhase, "Over")
	W:SetAttribute(GA.RoundState, outcome)
	local payload = {
		outcome = outcome,
		waveReached = 15,
		elapsed = 900,
		extracted = {},
		extraction = false,
		halfTime = false,
		scores = {},
	}
	for key, value in more do
		payload[key] = value
	end
	hear(
		"RoundPayout",
		{ kills = 11240, bonus = 2860, waves = 15, victory = true, total = 14100, balance = 126500 }
	)
	hear("RoundEnded", payload)
	run(0.4)
	hear("ProgressionSynced", {
		xp = 48210,
		level = 24,
		into = 1650,
		cost = 1750,
		scrip = 385,
		passTier = 7,
		degraded = false,
		quests = {},
		weekly = {},
		login = { day = 3, streak = 3, pending = false, dollars = 300, scrip = 15 },
		day = 20000,
		week = 2850,
		lifetime = {},
		sheets = {},
	})
	-- A lost round's poster is short, and gone before the card would be.
	local paid = outcome == "Victory"
	hear(
		"ProgressionAwarded",
		if not paid
			then {}
			else {
				kind = "Round",
				xp = 1450,
				scrip = 45,
				levels = 0,
				level = 24,
				quests = {},
				weekly = {},
				bonuses = { { id = "victory", label = "VICTORY", xp = 300 } },
			}
	)
	run(5.1)
	SHOT(name .. "_quiet")
	-- The card with the round's XP comes and goes over the foot of the poster, all of it on the glass.
	local sight, longest = not paid, 0
	while
		(not sight or playerGui.FL_Award.Enabled and playerGui.FL_Award:FindFirstChild("Card", true).Visible)
		and longest < 9
	do
		run(0.5)
		longest += 0.5
		local card = playerGui:FindFirstChild("FL_Award") and playerGui.FL_Award:FindFirstChild("Card", true)
		if card and card.Visible and not sight then
			run(1)
			sight = true
			SHOT(name .. "_award")
			local cx, cy, cw, ch = absolute(card)
			expect(
				cx >= 0 and cx + cw <= DEVICE.w and cy >= 0 and cy + ch <= DEVICE.h - DEVICE.top,
				"%s: the card with the XP is on the glass (%.0f,%.0f %.0fx%.0f)",
				name,
				cx,
				cy,
				cw,
				ch
			)
			if DEVICE.w < 600 and DEVICE.h > DEVICE.w then
				expect(cy > 60, "%s: that card is under Roblox's buttons", name)
			end
		end
	end
	expect(sight, "%s: the card with the XP came", name)
	for _, clock in { false, true } do
		local tag = name .. (if clock then " with the clock" else "")
		if clock then
			hear("LobbyStateChanged", {
				awaitingChoice = false,
				canStart = true,
				countdown = 50,
				endsAt = W:GetServerTimeNow() + 50,
				inProgress = false,
				joinable = true,
				maxPlayers = 8,
				mode = "Classic",
				pickedBy = "Moth",
				players = 4,
				starring = {},
				waveIndex = 15,
			})
			run(1)
			SHOT(name)
		end
		local gui = playerGui.FL_MainMenu
		for _, each in spills(gui) do
			expect(false, "%s: '%s' runs over its box: %.0f in %.0f", tag, each.text, each.wide, each.room)
		end
		for _, fault in eyes.faults({ "FL_Hud", "OVER the crosshair", "over the crosshair" }) do
			expect(false, "%s: %s", tag, fault)
		end
		local seen = 0
		for _, each in eyes.all() do
			if
				each.screen ~= "FL_MainMenu"
				and each.screen ~= "FL_LobbyClock"
				and each.screen ~= "FL_Award"
			then
				continue
			end
			seen += 1
			local r = each.rect
			expect(
				r[1] >= DEVICE.left and r[3] <= DEVICE.w - DEVICE.right and r[2] >= 0 and r[4] <= DEVICE.h,
				"%s: '%s' is off the glass (%s)",
				tag,
				each.text,
				eyes.at(r)
			)
			-- Roblox's two buttons at the top left, as large as the engine draws them.
			local wide = math.min(r[3], DEVICE.left + 154) - math.max(r[1], DEVICE.left + 12)
			local high = math.min(r[4], DEVICE.top + 55) - math.max(r[2], DEVICE.top + 11)
			expect(
				not (wide > 2 and high > 2),
				"%s: '%s' is under Roblox's buttons (%s)",
				tag,
				each.text,
				eyes.at(r)
			)
		end
		expect(seen > 8, "%s: there is a poster (%d words)", tag, seen)
		local ways = 0
		for _, each in buttons(gui) do
			if each.object.Name == "PlayAgain" or each.object.Name == "Continue" then
				ways += 1
				local r = each.rect
				expect(
					r[1] >= 0 and r[3] <= DEVICE.w and r[4] <= DEVICE.h and r[4] - r[2] >= 40,
					"%s: %s in reach (%s)",
					tag,
					each.object.Name,
					eyes.at(r)
				)
			end
		end
		expect(ways == 2, "%s: both ways on (%d)", tag, ways)
	end
end
