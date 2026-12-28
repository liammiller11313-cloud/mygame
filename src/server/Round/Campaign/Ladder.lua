--!strict
--[[
	Ladder — Campaign's wave schedule.

	Classic's waves 1 to 14 as GameModeConfig writes them, each with its breather,
	and each lasting a little longer than there, with the specials a little later and
	fewer (CampaignConfig.Ladder says why). Then OVERTIME: wave 14's row
	again and again, a little harder every time, until the team gets out or
	goes down. There is no fifteen-minute end to it. When the radio mast is
	powered, RoundService throws away whatever is left of the ladder and puts
	the three finale waves in its place.

	Pure. It reads GameModeConfig, CampaignConfig and Enums and nothing else, holds
	nothing but a cache of rows (each built once, the first time its
	rung is asked for, then the same frozen table every time), and nothing runs
	at require time. RoundService requires it and owns the clock;
	scripts/campaign_ladder.py ports it function for function and runs the
	port against the real config, with the Classic invariants beside it. Keep
	the port in step with this file: the script holds each function here to
	the code it was ported from (comments aside) and fails the build when one
	changes without the other.

	── AN ENTRY ────────────────────────────────────────────────────────────────
	RoundService's own schedule entry (phase, index, wave, and startsAt and
	endsAt as offsets from the round's start), plus three fields of its own:

	  rung      the true count of waves fought, FL_CampaignWave: 0 for prep,
	            1, 2, 3, ... up the ladder, and on through the finale
	  finale    1..3 on the finale's three waves, nil everywhere else
	  campaign  always true

	`index` is the STAGE that FL_WaveIndex publishes: the rung, capped at
	StageCap, on the ladder, then each finale row's own index (13, 14 and 15),
	never under the stage the team was on at POWER ON (14, 14 and 15 after a
	POWER ON in rung 14 or later). The finale's number is `finale`, never the
	stage.
	Everything that prices or schedules by wave number (the wave bonus, wave XP,
	quests, events, sleepers, joining) sees a number in Classic's range, so a
	team that stalls in overtime farms nothing.

	── OVERTIME ────────────────────────────────────────────────────────────────
	Rung 14 + k is wave 14's row with, for that k:
	  populationScale x (1 + min(OvertimePopulationStep x k, OvertimePopulationCap))
	  spawnRateScale  x (1 + min(OvertimeSpawnStep x k, OvertimeSpawnCap))
	  maxSpecialsAlive + min(floor(k / OvertimeSpecialEvery), OvertimeSpecialCap)
	  specialInterval   max(its own - OvertimeIntervalStep x k, OvertimeIntervalFloor)
	  a plain Tank when k is a multiple of OvertimeTankEvery, otherwise no boss,
	  and never a substitute or a pack
	under the name OvertimeName, announcing OvertimeAnnouncement (or
	OvertimeTankAnnouncement when the Tank comes). Its index stays 14, below
	the last wave's, so GameModeConfig.rollBosses never gives an overtime Tank
	the finale's roll.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)

local LADDER = CampaignConfig.Ladder

local Ladder = {}

-- The same strings as RoundService's PHASE, which compares entries against its own.
Ladder.PHASE = table.freeze({
	Prep = "Prep",
	Active = "Active",
	Breather = "Breather",
})

export type Entry = {
	phase: string,
	index: number,
	rung: number,
	wave: any,
	startsAt: number,
	endsAt: number,
	finale: number?,
	campaign: boolean,
}

-- rung -> its row, built the first time it is asked for.
local rows: { [number]: any } = {}

-- Classic's wave as it is fought here: longer, and with a little less of what grabs you (CampaignConfig.Ladder).
local function ladderRow(rung: number): any
	local row = table.clone(GameModeConfig.Waves[math.max(rung, 1)])
	row.duration = CampaignConfig.waveSeconds(row.duration)
	row.breather = CampaignConfig.waveSeconds(row.breather)
	row.specialInterval *= LADDER.SpecialsLater
	if row.maxSpecialsAlive > 1 then
		row.maxSpecialsAlive = math.max(row.maxSpecialsAlive - LADDER.SpecialsFewer, 1)
	end
	return table.freeze(row)
end

local function overtimeRow(rung: number): any
	local base = Ladder.rowFor(LADDER.Rows)
	local k = rung - LADDER.Rows
	local tank = k % LADDER.OvertimeTankEvery == 0

	local row = table.clone(base)
	row.name = LADDER.OvertimeName
	row.populationScale = base.populationScale
		* (1 + math.min(LADDER.OvertimePopulationStep * k, LADDER.OvertimePopulationCap))
	row.spawnRateScale = base.spawnRateScale
		* (1 + math.min(LADDER.OvertimeSpawnStep * k, LADDER.OvertimeSpawnCap))
	row.maxSpecialsAlive = base.maxSpecialsAlive
		+ math.min(math.floor(k / LADDER.OvertimeSpecialEvery), LADDER.OvertimeSpecialCap)
	row.specialInterval =
		math.max(base.specialInterval - LADDER.OvertimeIntervalStep * k, LADDER.OvertimeIntervalFloor)
	row.bosses = table.freeze(if tank then { Enums.Infected.Tank } else {})
	row.bossPool = nil
	row.bossPoolChance = nil
	row.bossPack = false
	row.witchChance = nil
	row.announcement = if tank then LADDER.OvertimeTankAnnouncement else LADDER.OvertimeAnnouncement
	return table.freeze(row)
end

--[[ The wave a rung fights: Classic's of the same number up to Rows, as long as
     it lasts here, then the overtime row for it. ]]
function Ladder.rowFor(rung: number): any
	local row = rows[rung]
	if not row then
		row = if rung <= LADDER.Rows then ladderRow(rung) else overtimeRow(rung)
		rows[rung] = row
	end
	return row
end

-- What FL_WaveIndex shows for a ladder rung.
function Ladder.stageOf(rung: number): number
	return math.min(rung, LADDER.StageCap)
end

--[[ Appends the next `count` ladder waves, each followed by its breather,
     after the last entry, carrying on its rung and its clock. Does nothing
     once the finale has replaced the ladder: nothing follows the finale. ]]
function Ladder.extend(schedule: { Entry }, count: number)
	local last = schedule[#schedule]
	if not last or last.finale ~= nil then
		return
	end
	local rung = last.rung or 0
	local at = last.endsAt
	for _ = 1, math.max(math.floor(count), 0) do
		rung += 1
		local wave = Ladder.rowFor(rung)
		local stage = Ladder.stageOf(rung)
		table.insert(schedule, {
			phase = Ladder.PHASE.Active,
			index = stage,
			rung = rung,
			wave = wave,
			startsAt = at,
			endsAt = at + wave.duration,
			finale = nil,
			campaign = true,
		})
		at += wave.duration
		-- As Classic's schedule does: a wave that declares no breather has none.
		if wave.breather > 0 then
			table.insert(schedule, {
				phase = Ladder.PHASE.Breather,
				index = stage,
				rung = rung,
				wave = wave,
				startsAt = at,
				endsAt = at + wave.breather,
				finale = nil,
				campaign = true,
			})
			at += wave.breather
		end
	end
end

--[[ A round's whole schedule at its start: prep, then Rows + BuildAhead
     ladder waves and their breathers. RoundService extends it while it runs,
     ExtendBy waves at a time, whenever fewer than ExtendWhenLeft entries are
     left. ]]
function Ladder.build(prepDuration: number): { Entry }
	local schedule: { Entry } = {
		{
			phase = Ladder.PHASE.Prep,
			index = 0,
			rung = 0,
			wave = nil,
			startsAt = 0,
			endsAt = prepDuration,
			finale = nil,
			campaign = true,
		},
	}
	Ladder.extend(schedule, LADDER.Rows + LADDER.BuildAhead)
	return schedule
end

--[[ The finale: CampaignConfig.FinaleWaves from offset `at`, back to back
     with no breathers, finale = 1..3, each publishing its own row's index as
     the stage, or the stage the team was on when that is higher (see the
     entry below). `afterRung` is the rung the finale replaces, so the count of
     waves fought carries on through it. `quick` (Debug.QuickTest) makes each
     wave Finale.QuickWaveSeconds long, on a copy of its row whose duration
     says so. `over` (FIND THE WAY OUT's CampaignConfig.Door.Waves) is laid
     over the rows by order: its fields in place of theirs, and nothing left of
     what a row says for a round without a mast or of the bosses it may roll. ]]
function Ladder.finale(at: number, quick: boolean?, afterRung: number?, over: { any }?): { Entry }
	local entries: { Entry } = {}
	local start = at
	local rung = afterRung or 0
	for order, row in CampaignConfig.FinaleWaves do
		local wave: any = row
		local other = if over then over[order] else nil
		if other then
			wave = table.clone(row)
			wave.signalName, wave.signalAnnouncement = nil, nil
			wave.bossTier, wave.bossPool, wave.bossPoolChance = nil, nil, nil
			for field, value in other do
				wave[field] = value
			end
		end
		if quick then
			wave = table.clone(wave)
			wave.duration = CampaignConfig.Finale.QuickWaveSeconds
		end
		table.insert(entries, {
			phase = Ladder.PHASE.Active,
			--[[ The row's own stage (13/14/15), never under the one the team
			     was on: POWER ON in rung 14 or later (a late team, overtime)
			     would otherwise drop FL_WaveIndex 14 -> 13 for finale wave 1,
			     and with it the waves paid. The boss roll reads the row's own
			     index (wave.index), not this one. ]]
			index = math.max(row.index, Ladder.stageOf(rung)),
			rung = rung + order,
			wave = wave,
			startsAt = start,
			endsAt = start + wave.duration,
			finale = order,
			campaign = true,
		})
		start += wave.duration
	end
	return entries
end

return table.freeze(Ladder)
