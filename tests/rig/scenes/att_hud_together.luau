--[[
	att_hud_together — what a round of Classic can put on the screen in one second, from many parts at once: a job with a
	boss while the radio talks and a friend falls, a badge as the part of the round changes, the dark with boards asked
	for, the last wave with all of it, a death under a tip. No word lies on another, on a button or on the crosshair.
]]

local eyes = loadchunk(readfile(CFG.here .. "/att_hud_eyes.luau"), "=eyes")()
local only = CFG.extra.only
menu(CFG.extra.new and { rounds = 0 } or nil)
guns()
round({ wave = 3, throwable = "Molotov", health = "Medkit", pills = "PainPills" })

local W = game:GetService("Workspace")
local tags = game:GetService("CollectionService")
local GA = Attributes.Game
local root = me.Character.HumanoidRootPart
local eye = root.Position + V(0, 1.5, 0)
W:SetAttribute(GA.Mode, "Classic")
W:SetAttribute(GA.Stage, 1)
local mates = {}
for _, each in game:GetService("Players"):GetPlayers() do
	if each ~= me then
		table.insert(mates, each)
	end
end
eyes.look(eye, eye + V(0, 0, -80))
eyes.hold(1)

local function part(name: string, fn: () -> ())
	if only and not string.find("," .. only .. ",", "," .. name .. ",", 1, true) then
		return
	end
	print("== " .. name)
	fn()
end
local function kills(count: number)
	for _ = 1, count do
		hear("HitConfirmed", {
			region = "Torso",
			damage = 40,
			killed = true,
			isHeadshot = false,
			position = V(0, 3, -30),
			damageType = "Bullet",
			isBoss = false,
			kind = "Common",
		})
		eyes.hold(0.1)
	end
end
local function shot(tag: string)
	if CFG.extra.list then
		eyes.list(tag)
	end
	-- What a hit does floats up from where it was, over the crosshair: that is where one looks.
	eyes.shot(tag, { "FL_Hitmarkers '%d+'" })
end

part("plain", function()
	eyes.hold(2)
	shot("plain")
end)

-- A job runs, a boss comes, the radio talks, a friend falls, and a run is on.
part("jobboss", function()
	eyes.job("Signal", "SIGNAL", "SECONDS", 20, 7, 40, root.Position + V(20, 0, -60))
	eyes.hold(1)
	local tank = eyes.boss("Tank", 1, V(10, 3, -70))
	hear("Subtitle", {
		speaker = "RADIO",
		text = "We can barely hear you. Stand at the antenna until the signal is through.",
		duration = 5,
	})
	kills(12)
	shot("jobboss1")
	mates[1]:SetAttribute(PA.State, "Incapacitated")
	mates[1]:SetAttribute(PA.Health, 0)
	mates[1]:SetAttribute(PA.IncapLeft, 0.7)
	W:SetAttribute(GA.JobCount, 10)
	hear("Notice", { text = "NightOwl_77 FOUND THE GOLD M4A1", tone = "Good" })
	eyes.hold(0.7)
	shot("jobboss2")
	W:SetAttribute(GA.JobEndsAt, eyes.now() + 7)
	eyes.hold(1)
	shot("jobboss3")
	-- In the circle, with the friend beside: USE says REVIVE.
	mates[1].Character:PivotTo(CFrame.new(root.Position + V(0, -1, -4)))
	eyes.hold(0.8)
	shot("jobboss4")
	hear("InteractPromptChanged", {
		visible = true,
		verb = "REVIVE",
		subject = "NIGHTOWL_77",
		duration = 5,
		elapsed = 0,
		player = mates[1],
	})
	eyes.hold(0.5)
	shot("jobboss5")
	hear("InteractPromptChanged", { visible = false })
	eyes.rise()
	mates[1]:SetAttribute(PA.State, "Healthy")
	mates[1]:SetAttribute(PA.Health, 40)
	mates[1].Character:PivotTo(CFrame.new(4, 3, -12))
	eyes.jobOver()
	tank:Destroy()
	eyes.hold(6)
	shot("jobboss_after")
end)

-- A badge is earned while the next part of the round begins, with a notice.
part("badge", function()
	hear("BadgeEarned", { ids = { "Lifeline" }, before = false })
	eyes.wave(4)
	W:SetAttribute(GA.Stage, 2)
	for i = 1, 14 do
		eyes.hold(0.5)
		if i % 2 == 0 then
			shot("badge" .. i)
		end
	end
end)

-- The power is out while boards are asked for, a tip is due and Wally's lesson too.
part("dark", function()
	W:SetAttribute(GA.WavePhase, "Active")
	me:SetAttribute(PA.Boards, 2)
	local station = P.part("Generator Station", V(5.2, 3.4, 3.2), CFrame.new(eye + V(0, -2, -5)), W)
	tags:AddTag(station, Attributes.JobStationTag)
	station:SetAttribute(Attributes.Work.Verb, "PULL")
	station:SetAttribute(Attributes.Work.Subject, "THE GENERATOR CORD")
	station:SetAttribute(Attributes.Work.Note, "TWO PEOPLE ARE FASTER")
	eyes.job("Power", "POWER", "PULLS", 8, 0, 90, root.Position + V(0, 0, -5))
	hear("Subtitle", {
		speaker = "RADIO",
		text = "You lost your lights. Get to the generator and pull the cord.",
		duration = 5,
	})
	hear("Notice", { text = "NO BOARDS HERE: KEEP ONE OPEN", tone = "Warn", no = true })
	eyes.hold(1)
	shot("dark1")
	me:SetAttribute(PA.ReviveProgress, 0.4)
	hear(
		"InteractPromptChanged",
		{ visible = true, verb = "PULL", subject = "THE GENERATOR CORD", duration = 8, elapsed = 3 }
	)
	W:SetAttribute(GA.JobCount, 3)
	eyes.hold(1)
	shot("dark2")
	hear(
		"InteractPromptChanged",
		{ visible = false, why = "Hit", verb = "PULL", subject = "THE GENERATOR CORD" }
	)
	me:SetAttribute(PA.ReviveProgress, 0)
	eyes.hold(0.4)
	shot("dark3")
	eyes.jobOver()
	station:Destroy()
	me:SetAttribute(PA.Boards, 0)
	eyes.hold(2)
	shot("dark_after")
end)

-- The last wave: its card, a Tank, Last Light, a job's words, a badge, a friend down and somebody who calls.
part("last", function()
	eyes.wave(15, 34)
	W:SetAttribute(GA.Stage, 6)
	eyes.hold(1.2)
	shot("last1")
	local tank = eyes.boss("Tank", 0.6, V(10, 3, -70))
	hear("BadgeEarned", { ids = { "BigGame" }, before = false })
	eyes.hold(3)
	mates[2]:SetAttribute(PA.State, "Incapacitated")
	mates[2]:SetAttribute(PA.Health, 0)
	hear(
		"Subtitle",
		{ speaker = "RADIO", text = "The flare is up. Get to the light before the bell.", duration = 5 }
	)
	eyes.hold(1)
	shot("last2")
	W:SetAttribute(GA.WaveEndsAt, eyes.now() + 9)
	kills(6)
	eyes.hold(0.5)
	shot("last3")
	W:SetAttribute(GA.WaveEndsAt, eyes.now() + 3)
	eyes.hold(1)
	shot("last4")
	tank:Destroy()
	mates[2]:SetAttribute(PA.State, "Healthy")
	mates[2]:SetAttribute(PA.Health, 40)
	eyes.wave(5)
	eyes.hold(6)
	shot("last_after")
end)

-- The break: the count, what is said, the bench, an orders card, a kill run that ends.
part("break", function()
	kills(26)
	W:SetAttribute(GA.WavePhase, "Breather")
	W:SetAttribute(GA.WaveEndsAt, eyes.now() + 9)
	hear(
		"WaveChanged",
		{ index = 6, name = "", announcement = "", isBreather = true, endsAt = eyes.now() + 9 }
	)
	hear("Subtitle", {
		speaker = "",
		text = "Final stretch is over. +30 XP. This is the last one. Hold on.",
		duration = 3.2,
	})
	hear("Notice", { text = "RESTOCKED", tone = "Good" })
	eyes.hold(0.8)
	shot("break1")
	hear("BadgeEarned", { ids = { "LootRoom" }, before = false })
	eyes.hold(3)
	shot("break2")
	eyes.hold(3)
	shot("break3")
	eyes.wave(7)
	eyes.hold(4)
end)

-- A death under it all.
part("death", function()
	eyes.job("Nest", "NEST", "INFECTED", 6, 2, 60, root.Position + V(-30, 0, -60))
	local tank = eyes.boss("Tank", 0.4, V(10, 3, -70))
	eyes.hold(1)
	hear(
		"Subtitle",
		{ speaker = "RADIO", text = "There is a nest close to you. Clear it before it wakes.", duration = 5 }
	)
	hear("BadgeEarned", { ids = { "Lifeline" }, before = false })
	eyes.fall("Charger")
	me:SetAttribute(PA.BackAt, 0)
	for i = 1, 8 do
		eyes.hold(1)
		if i == 1 or i == 3 or i == 5 or i == 8 then
			shot("death" .. i)
		end
	end
	eyes.rise()
	eyes.jobOver()
	tank:Destroy()
	eyes.hold(4)
	shot("death_after")
end)

-- Down, held, hanging, with a job on and a boss there.
part("down", function()
	eyes.job("Nest", "NEST", "INFECTED", 6, 2, 9, root.Position + V(-30, 0, -60))
	local tank = eyes.boss("Tank", 0.4, V(10, 3, -70))
	hear(
		"Subtitle",
		{ speaker = "", text = "NightOwl_77: Somebody get that thing off me, I can't move!", duration = 5 }
	)
	for _, state in { "Incapacitated", "Pinned", "LedgeHanging" } do
		me:SetAttribute(PA.State, state)
		me:SetAttribute(PA.PinnedBy, if state == "Pinned" then "Hunter" else "")
		me:SetAttribute(PA.IncapLeft, 0.8)
		me:SetAttribute(PA.Health, if state == "Pinned" then 40 else 0)
		eyes.hold(1)
		shot("down_" .. state)
		me:SetAttribute(PA.HelpedBy, mates[2].UserId)
		me:SetAttribute(PA.HelpEndsAt, eyes.now() + 4)
		me:SetAttribute(PA.ReviveProgress, 0.3)
		eyes.hold(0.6)
		shot("down_helped_" .. state)
		me:SetAttribute(PA.HelpedBy, 0)
		me:SetAttribute(PA.HelpEndsAt, 0)
		me:SetAttribute(PA.ReviveProgress, 0)
		W:SetAttribute(GA.JobEndsAt, eyes.now() + 9)
	end
	me:SetAttribute(PA.PinnedBy, "")
	eyes.rise()
	eyes.jobOver()
	tank:Destroy()
	eyes.hold(3)
	shot("down_after")
end)

-- What comes while a card of the wave is up: on a phone both stand in the strip.
part("notice", function()
	eyes.wave(8)
	eyes.hold(0.7)
	hear("Notice", { text = "YOU BROUGHT DOWN THE TANK", tone = "Good" })
	eyes.hold(0.6)
	shot("notice_wave")
	eyes.hold(1.2)
	shot("notice_wave2")
	eyes.hold(4)
	W:SetAttribute(GA.WavePhase, "Breather")
	W:SetAttribute(GA.WaveEndsAt, eyes.now() + 12)
	hear(
		"WaveChanged",
		{ index = 8, name = "", announcement = "", isBreather = true, endsAt = eyes.now() + 12 }
	)
	eyes.hold(0.9)
	hear("Notice", { text = "SIGNAL DONE · +$60 · +75 XP", tone = "Good" })
	eyes.hold(0.5)
	shot("notice_cleared")
	eyes.hold(1.8)
	shot("notice_cleared2")
	eyes.hold(4)
end)

-- A badge and a tip on a phone, where a job's count and a boss's bar reach over them.
part("left", function()
	eyes.wave(6)
	eyes.hold(4)
	eyes.job("Nest", "NEST", "INFECTED", 6, 2, 60, root.Position + V(-30, 0, -60))
	hear("BadgeEarned", { ids = { "LootRoom" }, before = false })
	eyes.hold(1.8)
	shot("left_badge")
	W:SetAttribute(GA.JobEndsAt, eyes.now() + 10)
	eyes.hold(1.5)
	shot("left_badge2")
	local tank = eyes.boss("Tank", 0.4, V(10, 3, -70))
	eyes.hold(1)
	shot("left_badge3")
	eyes.jobOver()
	tank:Destroy()
	eyes.hold(8)
end)

-- Boards on the back and papers in the pocket, with the radio over both.
part("papers", function()
	me:SetAttribute(PA.Boards, 2)
	hear("NotesKept", {
		notes = {
			{
				key = "a",
				headline = "THE NIGHT SHIFT",
				text = "Seven.",
				font = "",
				by = mates[1].UserId,
				name = mates[1].Name,
			},
		},
	})
	hear("Subtitle", {
		speaker = "RADIO",
		text = "You lost your lights. Get to the generator and pull the cord.",
		duration = 6,
	})
	eyes.hold(1.5)
	print("papers kept: " .. tostring(Registry.find("NotesController"):count()))
	shot("papers1")
	eyes.hold(6)
	shot("papers2")
	hear("NotesKept", { notes = {} })
	me:SetAttribute(PA.Boards, 0)
end)
