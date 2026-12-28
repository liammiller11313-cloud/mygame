--[[
	att_hud_gone — what stays when its reason is gone: a job, a boss, a tip, a badge, a caption, boards and a hold are up,
	and then the round is won or lost, one leaves for the menu while the others play on, or another mode begins. No word
	of the round stays on the screen, nothing is dark, and no loop plays on.
]]

local eyes = loadchunk(readfile(CFG.here .. "/att_hud_eyes.luau"), "=eyes")()
local only = CFG.extra.only
menu(only == "held" and { rounds = 0 } or nil)
guns()
round({ wave = 6, throwable = "Molotov", health = "Medkit", pills = "PainPills" })

local W = game:GetService("Workspace")
local GA = Attributes.Game
local mainMenu = Registry.find("MainMenuController")
local root = me.Character.HumanoidRootPart
local eye = root.Position + V(0, 1.5, 0)
local mates = {}
for _, each in game:GetService("Players"):GetPlayers() do
	if each ~= me then
		table.insert(mates, each)
	end
end
eyes.look(eye, eye + V(0, 0, -80))
eyes.hold(3)

-- What belongs to a round of Classic and to nothing else.
local ITS = {
	"NEST",
	"SIGNAL",
	"INFECTED",
	"SECONDS",
	"TANK",
	"RADIO",
	"ANTENNA",
	"BADGE EARNED",
	"NAIL",
	"BOARDS",
	"PULL",
	"REVIVE",
	"HOLD ON",
	"NO BOARDS",
	"GOLD M4A1",
	"WAVE",
	"CLEARED",
	"ESCALATION",
	"LAST LIGHT",
	"BRACE",
	"TIP",
	"x2",
	"HAS YOU",
	"SPECTATING",
	"YOU ARE BACK",
}
local function its(tag: string, allowed: any?)
	-- What lies under the menu or the poster is not seen; a badge belongs to the player and not to the round.
	local cover = if mainMenu:isOpen() then playerGui.FL_MainMenu.DisplayOrder else -math.huge
	for _, each in eyes.all({ FL_BadgeCard = true }) do
		if each.order < cover then
			continue
		end
		for _, word in ITS do
			local at = string.find(string.upper(each.text), string.upper(word), 1, true)
			if at and not (allowed and (allowed[word] or allowed[each.screen])) then
				expect(false, "%s: %s still says '%s' (%s)", tag, each.screen, each.text, eyes.at(each.rect))
				break
			end
		end
	end
end
local function loops(tag: string): { string }
	local out = {}
	for _, one in game:GetDescendants() do
		if one:IsA("Sound") and one.Looped and one.Playing and one.Volume > 0.001 then
			table.insert(out, one:GetFullName() .. string.format(" %.2f", one.Volume))
		end
	end
	table.sort(out)
	for _, each in out do
		print("  loop " .. tag .. ": " .. each)
	end
	return out
end
local function dark(tag: string)
	for _, one in game:GetService("Lighting"):GetChildren() do
		if one:IsA("ColorCorrectionEffect") and one.Enabled and one.Brightness < -0.12 then
			print(string.format("  dark %s: %s %.2f", tag, one.Name, one.Brightness))
		end
	end
end

local tank
local function mess(state: string?)
	eyes.wave(4)
	W:SetAttribute(GA.Stage, 2)
	eyes.job("Nest", "NEST", "INFECTED", 6, 2, 60, root.Position + V(-30, 0, -60))
	tank = eyes.boss("Tank", 0.6, V(10, 3, -70))
	eyes.hold(5)
	me:SetAttribute(PA.Boards, 2)
	hear("Subtitle", {
		speaker = "RADIO",
		text = "We can barely hear you. Stand at the antenna until the signal is through.",
		duration = 6,
	})
	hear(
		"Subtitle",
		{ speaker = "RADIO", text = "There is a nest close to you. Clear it before it wakes.", duration = 6 }
	)
	hear("Notice", { text = "NightOwl_77 FOUND THE GOLD M4A1", tone = "Good" })
	hear("BadgeEarned", { ids = { "Lifeline", "LootRoom" }, before = false })
	hear("InteractPromptChanged", {
		visible = true,
		verb = "REVIVE",
		subject = "NIGHTOWL_77",
		duration = 5,
		elapsed = 0,
		player = mates[1],
	})
	if state == "Dead" then
		eyes.fall("Charger", 2)
	elseif state then
		me:SetAttribute(PA.State, state)
	end
	eyes.hold(1.2)
end
local function clean()
	if tank then
		tank:Destroy()
		tank = nil
	end
	eyes.jobOver()
	me:SetAttribute(PA.Boards, 0)
	hear("InteractPromptChanged", { visible = false })
end
local function part(name: string, fn: () -> ())
	if only and not string.find("," .. only .. ",", "," .. name .. ",", 1, true) then
		return
	end
	print("== " .. name)
	fn()
end
loops("in the round")

local function again(mode: string?)
	W:SetAttribute(GA.Stage, 1)
	W:SetAttribute(GA.WavePhase, "Active")
	W:SetAttribute(GA.Mode, mode or "Classic")
	W:SetAttribute(GA.RoundEndsAt, eyes.now() + 600)
	W:SetAttribute(GA.RoundState, "InProgress")
	eyes.rise()
	hear("RoundInProgress", {})
	hear("RoundStateChanged", { state = "InProgress", payload = {} })
	if mainMenu:isOpen() then
		mainMenu:close()
	end
	eyes.hold(4)
end

-- ── won and lost, on one's feet and on the floor ────────────────────────────
for _, outcome in { "Victory", "TeamWipe" } do
	for _, state in { "Healthy", "Incapacitated", "Dead" } do
		part(outcome .. state, function()
			mess(if state == "Healthy" then nil else state)
			SHOT(outcome .. state .. "_mess")
			W:SetAttribute(GA.WavePhase, "Over")
			W:SetAttribute(GA.RoundEndsAt, 0)
			clean()
			W:SetAttribute(GA.RoundState, outcome)
			hear("RoundStateChanged", { state = outcome, payload = {} })
			hear("RoundPayout", {
				kills = 1240,
				bonus = 2860,
				waves = 15,
				victory = outcome == "Victory",
				total = 4100,
				balance = 16500,
			})
			hear("RoundEnded", {
				outcome = outcome,
				waveReached = 6,
				elapsed = 420,
				scores = {
					[me.Name] = {
						state = state,
						alive = true,
						incaps = 0,
						kills = 212,
						headshots = 31,
						revives = 2,
						saves = 3,
					},
				},
			})
			eyes.hold(9)
			SHOT(outcome .. state)
			-- The poster itself counts waves and may name what was earned.
			its(outcome .. " " .. state, { FL_MainMenu = true, FL_AwardCard = true })
			loops(outcome .. " " .. state)
			dark(outcome)
			hear("ReturnToMenu", { reason = outcome })
			W:SetAttribute(GA.RoundState, "Lobby")
			eyes.hold(4)
			again()
		end)
	end
end

-- ── one leaves, the others play on ──────────────────────────────────────────
part("leave", function()
	mess()
	hear("InteractPromptChanged", { visible = false })
	me:SetAttribute(PA.State, "Spectating")
	me:SetAttribute(PA.Boards, 0)
	hear("ReturnToMenu", { reason = "Left" })
	eyes.hold(3)
	SHOT("leave1")
	its("left", { WAVE = true })
	-- The round goes on without them, and everybody is told of it.
	hear("Subtitle", {
		speaker = "RADIO",
		text = "We can barely hear you. Stand at the antenna until the signal is through.",
		duration = 6,
	})
	hear("Notice", { text = "NightOwl_77 FOUND THE GOLD M4A1", tone = "Good" })
	eyes.wave(5)
	eyes.hold(1.2)
	SHOT("leave2")
	its("left, a wave later", { FL_MainMenu = true })
	hear(
		"WaveChanged",
		{ index = 5, name = "", announcement = "", isBreather = true, endsAt = eyes.now() + 12 }
	)
	W:SetAttribute(GA.WavePhase, "Breather")
	eyes.hold(1.2)
	SHOT("leave3")
	its("left, a break later", { FL_MainMenu = true })
	loops("left")
	clean()
	again()
end)

-- ── another map, another mode ───────────────────────────────────────────────
part("mode", function()
	for _, mode in { "Campaign", "Versus", "EveryMan" } do
		mess()
		clean()
		W:SetAttribute(GA.WavePhase, "Over")
		W:SetAttribute(GA.RoundState, "Lobby")
		hear("ReturnToMenu", { reason = "Victory" })
		W:SetAttribute(GA.MapPhase, "Unload")
		eyes.hold(3)
		its("the menu after it", { FL_MainMenu = true })
		W:SetAttribute(GA.MapPhase, "Ready")
		W:SetAttribute(GA.Stage, nil)
		again(mode)
		if mode == "Versus" then
			me:SetAttribute(PA.VersusRole, "Survivor")
		end
		eyes.hold(6)
		SHOT("mode_" .. mode)
		its(mode, { WAVE = true })
		loops(mode)
	end
end)

-- ── HOLD ON is over with the hold ───────────────────────────────────────────
part("held", function()
	W:SetAttribute(GA.Mode, "Classic")
	eyes.hold(8)
	me:SetAttribute(PA.PinnedBy, "Hunter")
	me:SetAttribute(PA.State, "Pinned")
	eyes.hold(3)
	expect(eyes.find("HOLD ON") ~= nil, "held, and no word of what to do")
	SHOT("held")
	me:SetAttribute(PA.PinnedBy, "")
	me:SetAttribute(PA.State, "Healthy")
	eyes.hold(1)
	SHOT("freed")
	expect(eyes.find("HOLD ON") == nil, "free for a second, and it still says HOLD ON")
end)
