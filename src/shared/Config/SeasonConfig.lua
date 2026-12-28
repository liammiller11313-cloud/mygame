--!strict
--[[
	SeasonConfig — THE LONG NIGHT: a dark street with thirty lamps that light up as one plays, and what lies under each.

	It is the battle pass, and it costs nothing. On screen it is THE LONG NIGHT, its page is THE STREET and what lights
	the lamps is WATTS; never "battle pass", because CAREER has THE PASS (ProgressionConfig.PassTrack, the old one, which
	stays exactly as it is) and the shop's PASSES are bought with Robux.

	── TWO ROWS ────────────────────────────────────────────────────────────────
	`gift` is there for whoever has lit the lamp: one press, and it is theirs. `more` lies beside it and is paid for in
	Scrip once the lamp is lit: first one gets there, then one pays, as with everything one wears in this game.
	What was lit and not taken when the season ends is given by itself.

	── A SEASON NEEDS A DAY ────────────────────────────────────────────────────
	`StartsAt` 0 is no season: nothing is shown, nothing is promised and nothing is counted. The next one gets a new `Id`
	and new rows; an id is never used again.

	The arithmetic is all here, as plain functions both sides ask, so that the page and the pay cannot disagree.
]]

local SeasonConfig = {}

SeasonConfig.Enabled = true

SeasonConfig.Id = "LongNight1"
-- os.time() of the first second, UTC: Monday, December 28, 2026. It ends on Monday, February 22, 2027, 00:00 UTC. 0: no season.
SeasonConfig.StartsAt = 1798416000
-- At least so many. It ends on the first Monday, 00:00 UTC, after them, when the weekly orders turn over as well.
SeasonConfig.Weeks = 8

SeasonConfig.Watts = table.freeze({
	Wave = 2, -- for every wave reached, in Classic and in Campaign
	Win = 25, -- times the difficulty's `win`
	Rivals = 20, -- a VERSUS or an EVERY MAN to its end
	RivalsWin = 15,
	RivalsLeast = 180, -- seconds it has to have lasted
	FirstRound = 50, -- the first finished round of a day
	Order = 20,
	Week = 40,
	Stamp = 30,
	Dare = 15,
})

--[[ Whoever stands in a corner for fifteen waves has done nothing for them: so many kills, or one of the other things
     a round counts (a revive, a tower's light, healing), and the round pays its watts. ]]
SeasonConfig.LeastKills = 8

export type Gift = {
	kind: string, -- "Scrip", "Paint", "Charm" or "Look"
	id: string?,
	amount: number?,
	price: number?, -- in Scrip, in the second row
}

export type Lamp = {
	cost: number,
	gift: Gift,
	also: Gift?,
	more: Gift?,
}

local function scrip(amount: number): Gift
	return table.freeze({ kind = "Scrip", amount = amount })
end

local function thing(kind: string, id: string, price: number?): Gift
	return table.freeze({ kind = kind, id = id, price = price })
end

local ROWS: { { gift: Gift, also: Gift?, more: Gift? } } = {
	{ gift = scrip(30) },
	{ gift = thing("Look", "NameNightOwl"), more = thing("Charm", "Candle", 40) },
	{ gift = thing("Charm", "Matchbox") },
	{ gift = scrip(40), more = thing("Look", "ColorHoney", 40) },
	{ gift = thing("Look", "LightCandle") },
	{ gift = thing("Look", "ColorMoonlight"), more = thing("Look", "LightTv", 60) },
	{ gift = scrip(40) },
	{ gift = thing("Paint", "RainPaint") },
	{ gift = scrip(40) },
	{ gift = thing("Look", "CardRainyWindow"), more = thing("Charm", "LittleFlashlight", 80) },
	{ gift = scrip(50) },
	{ gift = thing("Charm", "Cassette"), more = thing("Paint", "EditionPaint", 140) },
	{ gift = thing("Look", "ColorGreenLight") },
	{ gift = scrip(50) },
	{ gift = thing("Paint", "StaticPaint") },
	{ gift = thing("Look", "LightMoon"), more = thing("Look", "ColorStorm", 60) },
	{ gift = scrip(50) },
	{ gift = thing("Charm", "OldKey"), more = thing("Charm", "LittleTv", 100) },
	{ gift = scrip(50) },
	{ gift = thing("Look", "CardLastBus") },
	{ gift = scrip(60) },
	{ gift = thing("Look", "ColorSignPink"), more = thing("Look", "NameLastAwake", 80) },
	{ gift = thing("Paint", "CrackedPaint") },
	{ gift = scrip(60), more = thing("Look", "LightDarkroom", 120) },
	{ gift = thing("Charm", "StreetLamp") },
	{ gift = thing("Look", "NameKeepsLights"), more = thing("Charm", "SleepyWally", 160) },
	{ gift = scrip(70) },
	{ gift = thing("Look", "LightSunrise"), more = thing("Look", "CardDiner", 180) },
	{ gift = scrip(80) },
	{
		gift = thing("Paint", "LampsPaint"),
		also = thing("Look", "CardLongNight"),
		more = thing("Paint", "WaxPaint", 260),
	},
}

--[[ The first lamp is lit for everybody, the next two are one round each, however it went. From there on every lamp
     takes a little more than the one before: 3,840 watts in all, six weeks of three evenings with three rounds. ]]
local function costOf(index: number): number
	return if index == 1 then 0 elseif index == 2 then 20 elseif index == 3 then 40 else 75 + 5 * (index - 4)
end

local lamps: { Lamp } = {}
for index, row in ROWS do
	lamps[index] = table.freeze({ cost = costOf(index), gift = row.gift, also = row.also, more = row.more })
end
SeasonConfig.Lamps = table.freeze(lamps)

-- What somebody gets in place of a thing they have already.
SeasonConfig.Instead = 40

local DAY = 86400
-- os.time() 0 was a Thursday: this is the first Monday after it.
local MONDAY = 4 * DAY

function SeasonConfig.endsAt(): number
	if SeasonConfig.StartsAt <= 0 then
		return 0
	end
	local least = SeasonConfig.StartsAt + SeasonConfig.Weeks * 7 * DAY
	return MONDAY + math.ceil((least - MONDAY) / (7 * DAY)) * 7 * DAY
end

function SeasonConfig.isOn(now: number): boolean
	return SeasonConfig.Enabled
		and SeasonConfig.StartsAt > 0
		and now >= SeasonConfig.StartsAt
		and now < SeasonConfig.endsAt()
end

function SeasonConfig.isOver(now: number): boolean
	return SeasonConfig.StartsAt > 0 and now >= SeasonConfig.endsAt()
end

-- Whether a lamp's bit is there, in `taken` or in `bought`, and the number with it.
function SeasonConfig.has(bits: number, lamp: number): boolean
	return bit32.btest(bits, bit32.lshift(1, lamp - 1))
end

function SeasonConfig.with(bits: number, lamp: number): number
	return bit32.bor(bits, bit32.lshift(1, lamp - 1))
end

-- How many lamps so many watts have lit.
function SeasonConfig.litBy(watts: number): number
	local left, lit = watts, 0
	for index, lamp in SeasonConfig.Lamps do
		if left < lamp.cost then
			break
		end
		left -= lamp.cost
		lit = index
	end
	return lit
end

-- The next lamp, how much of it there is, and how much it takes. With all of them lit: the last one, full.
function SeasonConfig.into(watts: number): (number, number, number)
	local left = watts
	for index, lamp in SeasonConfig.Lamps do
		if left < lamp.cost then
			return index, left, lamp.cost
		end
		left -= lamp.cost
	end
	local last = #SeasonConfig.Lamps
	return last, SeasonConfig.Lamps[last].cost, SeasonConfig.Lamps[last].cost
end

export type Facts = {
	mode: string,
	waves: number,
	won: boolean,
	winScale: number, -- the difficulty's `win`
	did: boolean, -- see LeastKills
	seconds: number,
	first: boolean, -- the first finished round of the day
	orders: number,
	weekly: number,
	stamps: number,
	dare: boolean,
}

export type Line = { id: string, watts: number }

--[[ What a round lights, and out of what: the lines of the card that says so, in their order. ]]
function SeasonConfig.wattsFor(facts: Facts): (number, { Line })
	local W = SeasonConfig.Watts
	local lines: { Line } = {}
	local total = 0
	local function add(id: string, watts: number)
		local whole = math.floor(watts + 0.5)
		if whole > 0 then
			total += whole
			table.insert(lines, { id = id, watts = whole })
		end
	end
	if facts.did then
		if facts.mode == "Classic" or facts.mode == "Campaign" then
			add("Waves", math.clamp(facts.waves, 0, 60) * W.Wave)
			if facts.won then
				add("Win", W.Win * facts.winScale)
			end
		elseif facts.seconds >= W.RivalsLeast then
			add("Rivals", W.Rivals)
			if facts.won then
				add("Win", W.RivalsWin)
			end
		end
		if facts.first then
			add("First", W.FirstRound)
		end
	end
	add("Orders", facts.orders * W.Order)
	add("Week", facts.weekly * W.Week)
	add("Stamps", facts.stamps * W.Stamp)
	if facts.dare then
		add("Dare", W.Dare)
	end
	return total, lines
end

return SeasonConfig
