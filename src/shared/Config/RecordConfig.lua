--!strict
--[[
	RecordConfig — the service record: marks, earned titles and grades.

	Everything here is DERIVED. The eight lifetime counters LeaderboardConfig
	declares have been saved on every profile since launch; this file only says
	which values of them are worth naming. Nothing new is stored for any of it:

	  a MARK     is a rung on one counter's ladder (100 INFECTED, FIRST BOSS).
	             Seventy-one of them, read off `lifetime` whenever anyone asks.
	  a TITLE    is a mark that can be worn in the callsign slot (◆ GIANTSBANE).
	             Twelve of them. Earned means the counter has reached the rung,
	             so a title cannot be granted, sold, lost or stored — the server
	             checks the counter every time one is put on (ProfileService
	             setWorn, and migrate on load).
	  a GRADE    is a band of levels (WICK, CANDLE … DAYBREAK), drawn as the
	             service-tag chip. Read off the Level attribute every client
	             already has for every player.

	A LEAF on purpose: it requires nothing, so ProgressionConfig (whose getReward
	falls through to titles) and ProfileService can both require it without a
	cycle.

	── TITLES ARE IDENTITY ONLY ────────────────────────────────────────────────
	No XP, Scrip, Dollars or combat effect, and nothing here is for sale. A title
	is the one thing a level-120 player can show that a level-40 player cannot
	have bought, which is the whole reason it exists.

	── THRESHOLDS ARE FIRST GUESSES ────────────────────────────────────────────
	Paced against scripts/economy.py's round with one boss per boss wave (a won
	round ≈ 425 kills, 11.6 specials, 1.4 bosses, 25% headshots, one revive). A
	regular player (two wins per wipe) earns FIRST LIGHT on round 1, BIG GAME
	around round 9, GIANTSBANE around round 86 and UNDIMMED around round 750.
	Solo players cannot revive, so LIFELINE and GUARDIAN ANGEL never come to
	them; that is a known gap, not an accident.
]]

local RecordConfig = {}

--[[ Drawn before every earned title wherever a callsign shows. The same font
     fallback that draws ◈ draws this; if it ever renders as a box, "+ " is the
     agreed stand-in. ]]
RecordConfig.EarnedMark = "◆ "

-- ── grades ──────────────────────────────────────────────────────────────────

export type Grade = {
	id: string,
	label: string,
	--[[ The first level in the band. Bands run to the next one's `from` - 1. ]]
	from: number,
}

--[[ Renamed from earlier drafts where a word already meant something here:
     MATCH (LEAVE MATCH), FLARE (Last Light's GET TO THE FLARE) and BEACON (the
     Crossroads beacons). Ids key UITheme.ServiceTag.Grades. ]]
RecordConfig.Grades = table.freeze({
	table.freeze({ id = "wick", label = "WICK", from = 1 }),
	table.freeze({ id = "candle", label = "CANDLE", from = 10 }),
	table.freeze({ id = "torch", label = "TORCH", from = 25 }),
	table.freeze({ id = "lantern", label = "LANTERN", from = 50 }),
	table.freeze({ id = "bonfire", label = "BONFIRE", from = 100 }),
	table.freeze({ id = "lighthouse", label = "LIGHTHOUSE", from = 150 }),
	table.freeze({ id = "daybreak", label = "DAYBREAK", from = 200 }),
} :: { Grade })

--[[ The band a level sits in, with its index (1 = WICK). Anything that is not a
     usable number reads as WICK, which is what a player with no Level attribute
     yet (still loading) should look like. ]]
function RecordConfig.gradeFor(level: any): (number, Grade)
	local grades = RecordConfig.Grades
	local index = 1
	if typeof(level) == "number" and level == level then
		for i, grade in grades do
			if level >= grade.from then
				index = i
			end
		end
	end
	return index, grades[index]
end

-- ── marks ───────────────────────────────────────────────────────────────────

export type Ladder = {
	--[[ A LeaderboardConfig.blankLifetime key. audit.py checks every one. ]]
	stat: string,
	--[[ The row's caption in the record view. ]]
	caption: string,
	--[[ "<n> <UNIT>" is a rung's label unless `first` or `labels` says otherwise. ]]
	unit: string,
	--[[ Ascending. Each one is a mark. ]]
	rungs: { number },
	--[[ The label for rung 1, when rung 1 is the very first of something. ]]
	first: string?,
	--[[ Whole labels by rung, for a ladder whose rungs are not counts. ]]
	labels: { [number]: string }?,
}

--[[ In record-view order. Seventy-one rungs in all. ]]
RecordConfig.Ladders = table.freeze({
	table.freeze({
		stat = "rounds",
		caption = "ROUNDS PLAYED",
		unit = "ROUNDS",
		rungs = table.freeze({ 1, 10, 25, 50, 100, 250, 500, 1000, 2500 }),
		first = "FIRST ROUND",
	}),
	table.freeze({
		stat = "victories",
		caption = "VICTORIES",
		unit = "VICTORIES",
		rungs = table.freeze({ 1, 5, 10, 25, 50, 100, 250, 500, 1000 }),
		first = "FIRST VICTORY",
	}),
	table.freeze({
		stat = "kills",
		caption = "INFECTED PUT DOWN",
		unit = "INFECTED",
		rungs = table.freeze({ 100, 1000, 2500, 5000, 10000, 25000, 50000, 100000, 250000, 500000, 1000000 }),
	}),
	table.freeze({
		stat = "specialKills",
		caption = "SPECIALS KILLED",
		unit = "SPECIALS",
		rungs = table.freeze({ 1, 10, 50, 100, 250, 500, 1000, 2500, 5000, 10000 }),
		first = "FIRST SPECIAL",
	}),
	table.freeze({
		stat = "bossKills",
		caption = "BOSSES KILLED",
		unit = "BOSSES",
		rungs = table.freeze({ 1, 5, 10, 25, 50, 100, 250, 500, 1000 }),
		first = "FIRST BOSS",
	}),
	table.freeze({
		stat = "headshots",
		caption = "HEADSHOTS",
		unit = "HEADSHOTS",
		rungs = table.freeze({ 100, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000, 250000 }),
	}),
	table.freeze({
		stat = "revives",
		caption = "TEAMMATES REVIVED",
		unit = "REVIVES",
		rungs = table.freeze({ 1, 10, 25, 50, 100, 250, 500, 1000, 2500 }),
		first = "FIRST REVIVE",
	}),
	--[[ Classic only, because that is how bestWave is recorded today
	     (LeaderboardService). Its rungs are waves, not counts. ]]
	table.freeze({
		stat = "bestWave",
		caption = "FURTHEST WAVE",
		unit = "WAVE",
		rungs = table.freeze({ 5, 8, 11, 15 }),
		labels = table.freeze({ [5] = "WAVE 5", [8] = "WAVE 8", [11] = "WAVE 11", [15] = "ALL FIFTEEN" }),
	}),
} :: { Ladder })

--[[ Which mark to name when only one fits: the rarer kind of feat first. Within
     one stat the highest rung wins. ]]
RecordConfig.Significance = table.freeze({
	"victories",
	"bossKills",
	"revives",
	"specialKills",
	"headshots",
	"kills",
	"rounds",
	"bestWave",
})

--[[ The counters a round moves one kill at a time, so a mark on them can be
     seen coming mid-round (ProgressionController's pending marks, the record
     view's live +N). Rounds, victories and the furthest wave are only known at
     the end, and the wave poster and the LAST LIGHT lockup own those moments. ]]
RecordConfig.LiveStats = table.freeze({ "kills", "specialKills", "bossKills", "headshots", "revives" })

local LADDER_BY_STAT: { [string]: Ladder } = {}
local TOTAL = 0
for _, ladder in RecordConfig.Ladders do
	LADDER_BY_STAT[ladder.stat] = ladder
	TOTAL += #ladder.rungs
end

local SIGNIFICANCE_RANK: { [string]: number } = {}
for rank, stat in RecordConfig.Significance do
	SIGNIFICANCE_RANK[stat] = rank
end

--[[ A counter value made safe to compare: a non-number, NaN or negative reads 0. ]]
local function clean(value: any): number
	if typeof(value) ~= "number" or value ~= value or value < 0 then
		return 0
	end
	return math.floor(value)
end

local function commas(n: number): string
	local text = tostring(math.floor(n))
	local out = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return out
end

--[[ Seventy-one. Counted from the ladders so the header can never disagree. ]]
function RecordConfig.total(): number
	return TOTAL
end

function RecordConfig.ladder(stat: string): Ladder?
	return LADDER_BY_STAT[stat]
end

--[[ How many rungs of `stat` a value has reached. ]]
function RecordConfig.reached(stat: string, value: any): number
	local ladder = LADDER_BY_STAT[stat]
	if not ladder then
		return 0
	end
	local v = clean(value)
	local count = 0
	for _, rung in ladder.rungs do
		if v >= rung then
			count += 1
		end
	end
	return count
end

--[[ The rung last reached (0 for none) and the next one (nil once the ladder is
     complete). What the record view's bar runs between. ]]
function RecordConfig.nextRung(stat: string, value: any): (number, number?)
	local ladder = LADDER_BY_STAT[stat]
	if not ladder then
		return 0, nil
	end
	local v = clean(value)
	local prev = 0
	for _, rung in ladder.rungs do
		if v >= rung then
			prev = rung
		else
			return prev, rung
		end
	end
	return prev, nil
end

--[[ A rung's name: "FIRST BOSS", "1,000 INFECTED", "ALL FIFTEEN". ]]
function RecordConfig.label(stat: string, at: number): string
	local ladder = LADDER_BY_STAT[stat]
	if not ladder then
		return commas(at)
	end
	local labels = ladder.labels
	if labels and labels[at] then
		return labels[at]
	end
	if ladder.first and at == ladder.rungs[1] then
		return ladder.first
	end
	return commas(at) .. " " .. ladder.unit
end

export type Crossing = { stat: string, at: number }

--[[
	Every rung passed between two lifetime rows, most significant first (by
	Significance, then the highest rung). `old` and `new` may be nil or partial;
	a missing counter reads 0. Used sync-to-sync for feats and, with the live
	round added, for pending marks.
]]
function RecordConfig.crossed(old: { [string]: any }?, new: { [string]: any }?): { Crossing }
	local out: { Crossing } = {}
	if not new then
		return out
	end
	for _, ladder in RecordConfig.Ladders do
		local before = clean(old and old[ladder.stat])
		local after = clean(new[ladder.stat])
		if after > before then
			for _, rung in ladder.rungs do
				if rung > before and rung <= after then
					table.insert(out, { stat = ladder.stat, at = rung })
				end
			end
		end
	end
	table.sort(out, function(a: Crossing, b: Crossing): boolean
		local ra, rb = SIGNIFICANCE_RANK[a.stat] or math.huge, SIGNIFICANCE_RANK[b.stat] or math.huge
		if ra ~= rb then
			return ra < rb
		end
		return a.at > b.at
	end)
	return out
end

--[[ Marks reached on a lifetime row, out of total(). ]]
function RecordConfig.marksOf(lifetime: { [string]: any }?): number
	if not lifetime then
		return 0
	end
	local count = 0
	for _, ladder in RecordConfig.Ladders do
		count += RecordConfig.reached(ladder.stat, lifetime[ladder.stat])
	end
	return count
end

-- ── titles ──────────────────────────────────────────────────────────────────

export type Title = {
	--[[ At most 11 characters, never a pass id. Stored in the callsign slot. ]]
	id: string,
	--[[ At most 14 characters, without the mark. Never a pass label or a
	     debrief badge word; audit.py checks both. ]]
	label: string,
	stat: string,
	--[[ A rung of that stat's ladder. ]]
	at: number,
	--[[ A Roblox badge to award alongside, or 0 for none. Unused today. ]]
	badgeId: number,
}

RecordConfig.Titles = table.freeze({
	table.freeze({ id = "firstlight", label = "FIRST LIGHT", stat = "victories", at = 1, badgeId = 0 }),
	table.freeze({ id = "biggame", label = "BIG GAME", stat = "bossKills", at = 10, badgeId = 0 }),
	table.freeze({ id = "lifeline", label = "LIFELINE", stat = "revives", at = 25, badgeId = 0 }),
	table.freeze({ id = "dawnpatrol", label = "DAWN PATROL", stat = "victories", at = 25, badgeId = 0 }),
	table.freeze({ id = "pestcontrol", label = "PEST CONTROL", stat = "specialKills", at = 500, badgeId = 0 }),
	table.freeze({ id = "giantsbane", label = "GIANTSBANE", stat = "bossKills", at = 100, badgeId = 0 }),
	table.freeze({ id = "deadeye", label = "DEAD EYE", stat = "headshots", at = 10000, badgeId = 0 }),
	table.freeze({ id = "lightkeeper", label = "LIGHTKEEPER", stat = "victories", at = 100, badgeId = 0 }),
	table.freeze({ id = "guardian", label = "GUARDIAN ANGEL", stat = "revives", at = 250, badgeId = 0 }),
	table.freeze({ id = "gravedigger", label = "GRAVEDIGGER", stat = "kills", at = 100000, badgeId = 0 }),
	table.freeze({ id = "lifer", label = "LIFER", stat = "rounds", at = 500, badgeId = 0 }),
	table.freeze({ id = "undimmed", label = "UNDIMMED", stat = "victories", at = 500, badgeId = 0 }),
} :: { Title })

local TITLE_BY_ID: { [string]: Title } = {}
for _, title in RecordConfig.Titles do
	TITLE_BY_ID[title.id] = title
end

--[[ The title row for an id, or nil. Ids arrive from remotes and stored
     profiles, so anything that is not a known id is a plain nil. ]]
function RecordConfig.getTitle(id: any): Title?
	if typeof(id) ~= "string" or id == "" then
		return nil
	end
	return TITLE_BY_ID[id]
end

--[[ The title that a rung earns, if any. ]]
function RecordConfig.titleAt(stat: string, at: number): Title?
	for _, title in RecordConfig.Titles do
		if title.stat == stat and title.at == at then
			return title
		end
	end
	return nil
end

--[[ Whether a lifetime row has earned a title. The server's test, so it reads
     nothing but the counter: no list of granted titles exists to drift. ]]
function RecordConfig.titleEarned(id: any, lifetime: { [string]: any }?): boolean
	local title = RecordConfig.getTitle(id)
	if not title or not lifetime then
		return false
	end
	return clean(lifetime[title.stat]) >= title.at
end

--[[ Every title a lifetime row has earned, in table order. ]]
function RecordConfig.titlesOf(lifetime: { [string]: any }?): { Title }
	local out: { Title } = {}
	if not lifetime then
		return out
	end
	for _, title in RecordConfig.Titles do
		if clean(lifetime[title.stat]) >= title.at then
			table.insert(out, title)
		end
	end
	return out
end

return table.freeze(RecordConfig)
