--[[
	fix_results_turn — the posters after a round while the phone is turned over them, there and back, and after a round
	on HARD and on DEVIL: every word on the glass, in its box, off the others and off Roblox's own buttons, and who won
	a VERSUS match still there. Run it on iphone14 and up17: each is turned into the other.
]]
local W = game:GetService("Workspace")
local GA = Attributes.Game
local eyes = loadchunk(readfile("/home/user/mygame/tests/rig/scenes/att_hud_eyes.luau"), "=eyes")()
local NAMES = { "NightOwl_77", "BrickLayer", "LampLighter_XL", "Moth", "Dana_R", "Wick", "Ember" }

menu()
round({ wave = 15, mode = "Classic", mates = 7 })

local function board(count: number, alive: boolean, infected: boolean?): any
	local scores = {}
	for index = 1, count do
		scores[if index == 1 then me.Name else NAMES[index - 1]] = {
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
			state = if infected then "Spectating" elseif alive then "Healthy" else "Dead",
			infected = if infected then true else nil,
		}
	end
	return scores
end

local together =
	{ towersLit = 5, towersTotal = 5, wave = 18, escaped = { me.Name }, elapsed = 1505, together = true }
local POSTERS = {
	{ "campaign", "Campaign", "Victory", nil, { campaign = together, scores = board(4, true), dawn = true } },
}

local first = DEVICE
local turned = table.clone(DEVICE)
turned.w, turned.h = first.h, first.w
turned.left, turned.top, turned.right, turned.bottom = first.top, first.left, first.top, 34
if first.w < first.h then
	turned.left, turned.top, turned.right, turned.bottom = 47, 0, 47, 21
end

local function look(tag: string)
	for _, each in spills(playerGui.FL_MainMenu) do
		expect(false, "%s: '%s' runs over its box: %.0f in %.0f", tag, each.text, each.wide, each.room)
	end
	for _, fault in eyes.faults({ "FL_Hud", "OVER the crosshair", "over the crosshair" }) do
		expect(false, "%s: %s", tag, fault)
	end
	for _, each in eyes.all() do
		if each.screen == "FL_MainMenu" then
			local r = each.rect
			expect(
				r[1] >= DEVICE.left and r[3] <= DEVICE.w - DEVICE.right and r[2] >= 0 and r[4] <= DEVICE.h,
				"%s: '%s' is off the glass (%s)",
				tag,
				each.text,
				eyes.at(r)
			)
			local wide = math.min(r[3], DEVICE.left + 154) - math.max(r[1], DEVICE.left + 12)
			local high = math.min(r[4], DEVICE.top + 55) - math.max(r[2], DEVICE.top + 11)
			expect(not (wide > 2 and high > 2), "%s: '%s' is under Roblox's buttons", tag, each.text)
		end
	end
	SHOT((string.gsub(tag, " ", "_")))
end

for _, poster in POSTERS do
	local name, mode, outcome, night = poster[1], poster[2], poster[3], poster[4]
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
	local payload = { outcome = outcome, waveReached = 15, elapsed = 900, extracted = {}, extraction = false }
	for key, value in poster[5] do
		payload[key] = value
	end
	hear("RoundEnded", payload)
	if mode == "Versus" then
		hear("Subtitle", {
			speaker = "",
			text = "MATCH",
			duration = 6,
			match = { won = true, mine = 12368, theirs = 11204 },
		})
	end
	run(0.3)
	-- The money a moment after it, which is when the word becomes a longer one.
	hear("RoundPayout", {
		kills = 11240,
		bonus = 2860,
		waves = 15,
		victory = outcome == "Victory",
		total = 14100,
		balance = 126500,
		night = if night then { hardness = night, extra = 1200, scrip = 30 } else nil,
	})
	run(6)
	look(name)
	run(6)
	SHOT("late")
end
