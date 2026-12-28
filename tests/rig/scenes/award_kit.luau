--[[
	award_kit — what the scenes about the card after a round and about the season's things have in common.

		local K = loadchunk(readfile(CFG.here .. "/award_kit.luau"), "=award_kit")()

	K.season(watts) puts a season on both sides of the wire, K.season(nil) takes it away again. K.finish{...} ends a
	round as the server does: the money, the results, the sync, and then what it was worth.
]]

local K = {}
local GA = require(moduleAt("shared/Net/Attributes")).Game
local Season = require(moduleAt("shared/Config/SeasonConfig"))
K.GA, K.Season = GA, Season

K.now = nil :: any
K.lifetime = { rounds = 12, kills = 2568, victories = 3, headshots = 480, revives = 24, bestWave = 12 }

local function progress(level: number, into: number, cost: number)
	hear("ProgressionSynced", {
		xp = 48210,
		level = level,
		into = into,
		cost = cost,
		scrip = 385,
		passTier = 7,
		degraded = false,
		quests = {},
		weekly = {},
		login = { day = 3, streak = 3, pending = false, dollars = 300, scrip = 15 },
		day = 20000,
		week = 2850,
		lifetime = table.clone(K.lifetime),
		season = K.now,
		sheets = {},
	})
end

function K.season(watts: number?, taken: number?, bought: number?)
	Season.StartsAt = if watts then os.time() - 86400 else 0
	K.now = if watts
		then {
			id = Season.Id,
			watts = watts,
			taken = taken or 0,
			bought = bought or 0,
			endsAt = Season.endsAt(),
		}
		else nil
	progress(24, 900, 1750)
end

local Progress = require(moduleAt("shared/Config/ProgressionConfig"))

--[[ options: outcome, mode, level, levels, xp, orders, weekly, bonuses, watts (what this round lit), before (what
     there was), stamps, dare, campaign, mates, night. ]]
function K.finish(o)
	local levels = o.levels or 0
	local level = o.level or 24
	local xp = o.xp or 1450
	workspace:SetAttribute(GA.Mode, o.mode or "Classic")
	workspace:SetAttribute(GA.WavePhase, "Over")
	workspace:SetAttribute(GA.RoundEndsAt, 0)
	workspace:SetAttribute(GA.RoundState, o.outcome or "Victory")
	local scores = {
		[me.Name] = {
			state = "Healthy",
			alive = true,
			incaps = 0,
			kills = 143,
			headshots = 31,
			revives = 2,
			damage = 9000,
		},
	}
	for index, name in o.mates or {} do
		scores[name] = {
			state = "Healthy",
			alive = true,
			incaps = 1,
			kills = 90 - index * 13,
			headshots = 12,
			revives = 1,
			damage = 5200,
		}
	end
	local victory = (o.outcome or "Victory") == "Victory"
	hear(
		"RoundPayout",
		{ kills = 1240, bonus = 2860, waves = 15, victory = victory, total = 4100, balance = 16500 }
	)
	hear("RoundEnded", {
		outcome = o.outcome or "Victory",
		waveReached = o.wave or 15,
		elapsed = 912,
		scores = scores,
		campaign = o.campaign,
	})
	run(o.late or 0.4)
	-- The profile after it, so that the card can count back to where it stood before.
	local cost = Progress.xpForLevel(level)
	progress(level, math.min(if levels > 0 then 300 else xp + 200, cost - 1), cost)
	hear("ProgressionAwarded", {
		kind = "Round",
		xp = xp,
		scrip = o.scrip or 45,
		levels = levels,
		level = level,
		quests = o.orders or {},
		weekly = o.weekly or {},
		bonuses = o.bonuses or {},
		night = o.night,
		season = if o.watts
			then {
				watts = o.watts,
				before = o.before or 0,
				after = (o.before or 0) + o.watts,
				lines = {},
				stamps = o.stamps or {},
				dare = o.dare == true,
			}
			else nil,
	})
end

function K.card(): any
	return playerGui.FL_Award:FindFirstChild("Card", true)
end

-- Back to a lobby and into the next round, as far as a screen can tell.
function K.again(Menu: any)
	workspace:SetAttribute(GA.RoundState, "Lobby")
	step(2)
	Menu:open()
	run(3)
	workspace:SetAttribute(GA.RoundState, "InProgress")
	me:SetAttribute(PA.State, "Healthy")
	Menu:close()
	run(0.5)
end

return K
