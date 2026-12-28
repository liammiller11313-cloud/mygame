--!strict
--[[
	RecordConfig — the service record: marks, earned titles, personal bests and
	grades.

	Everything here is DERIVED. A profile keeps the lifetime counters
	LeaderboardConfig declares and one table of kills by weapon; this file only
	says which values of them are worth naming, and nothing it names is stored:

	  a MARK     is a rung on one counter's ladder (100 INFECTED, FIRST BOSS),
	             read off the record whenever anyone asks.
	  a TITLE    is a mark that can be worn in the callsign slot (◆ GIANTSBANE).
	             Earned means the counter has reached the rung, so a title
	             cannot be granted, sold or stored — the server checks the
	             counter every time one is put on (ProfileService setWorn, and
	             migrate on load).
	  a BEST     is one round's number, kept only while no round has beaten it
	             (FASTEST ESCAPE). It has no rungs and earns nothing: beating
	             your own is the whole of it.
	  a GRADE    is a band of levels (WICK, CANDLE … DAYBREAK), drawn as the
	             service-tag chip. Read off the Level attribute every client
	             already has for every player.

	── THE RECORD ──────────────────────────────────────────────────────────────
	Every function that takes a `record` means the lifetime row with the mastery
	counts added to it: recordOf, below, on the server, and what the client is
	sent. The mastery counts are kills by class of weapon, added up from the one
	saved table of kills by weapon, so the class a gun is in and the gun a player
	reaches for most can never disagree about how many there were.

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
	around round 9, GIANTSBANE around round 86 and UNDIMMED around round 750. A
	weapon class's title takes two or three won rounds with it in hand, and the
	heavy weapons' takes longer, because they run out of things to fire. Solo
	players cannot revive, so LIFELINE and GUARDIAN ANGEL never come to them;
	that is a known gap, not an accident.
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

-- ── what is counted by campaign and by weapon ───────────────────────────────

--[[ Which counter an escape from each campaign adds to, by MapConfig id. Written
     out rather than read off MapConfig because this file requires nothing.
     LeaderboardService says so at boot if a map Campaign is played on is not
     here: escapes from it would never count, and nobody would know why. ]]
RecordConfig.Campaigns = table.freeze({
	Zombieville = "escZombieville",
	Clinton = "escClinton",
	Crossroads = "escCrossroads",
	Backrooms = "escBackrooms",
}) :: { [string]: string }

--[[ Which mastery count a kill adds to, by the WeaponConfig class of the gun
     that made it. The launchers and the floor specials share one, being three
     guns each: the dearest gun in the shop is among them, and a class of their
     own apiece would be two rows that hardly anybody ever moved. ]]
RecordConfig.Mastery = table.freeze({
	Pistol = "pistolKills",
	SMG = "smgKills",
	Rifle = "rifleKills",
	LMG = "lmgKills",
	Marksman = "sniperKills",
	Shotgun = "shotgunKills",
	Melee = "meleeKills",
	Launcher = "heavyKills",
	Special = "heavyKills",
}) :: { [string]: string }

-- ── marks ───────────────────────────────────────────────────────────────────

export type Ladder = {
	--[[ A LeaderboardConfig.blankLifetime key, or one of Mastery's counts.
	     audit.py checks every one. ]]
	stat: string,
	--[[ The heading the record view puts over the first ladder that says it. ]]
	group: string?,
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

--[[ In record-view order. A campaign has one rung, because getting out once is
     the whole of it; the number beside it goes on counting. ]]
RecordConfig.Ladders = table.freeze({
	table.freeze({
		stat = "escZombieville",
		group = "CAMPAIGNS ESCAPED",
		caption = "ZOMBIEVILLE CAMPAIGN",
		unit = "ESCAPES",
		rungs = table.freeze({ 1 }),
		first = "ESCAPED ZOMBIEVILLE",
	}),
	table.freeze({
		stat = "escClinton",
		caption = "CLINTON CAMPAIGN",
		unit = "ESCAPES",
		rungs = table.freeze({ 1 }),
		first = "ESCAPED CLINTON",
	}),
	table.freeze({
		stat = "escCrossroads",
		caption = "CROSSROADS CAMPAIGN",
		unit = "ESCAPES",
		rungs = table.freeze({ 1 }),
		first = "ESCAPED CROSSROADS",
	}),
	table.freeze({
		stat = "escBackrooms",
		caption = "BACKROOMS CAMPAIGN",
		unit = "ESCAPES",
		rungs = table.freeze({ 1 }),
		first = "ESCAPED THE BACKROOMS",
	}),
	table.freeze({
		stat = "rounds",
		group = "LIFETIME",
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
	-- Waves lived to the end of, in Classic and Campaign. The one a team dies in is not one of them.
	table.freeze({
		stat = "wavesSurvived",
		caption = "WAVES SURVIVED",
		unit = "WAVES",
		rungs = table.freeze({ 10, 50, 100, 250, 500, 1000, 2500 }),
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
	-- Weeks in which all three of the week's orders were finished.
	table.freeze({
		stat = "weeklies",
		caption = "WEEKLY ORDERS",
		unit = "WEEKS",
		rungs = table.freeze({ 1, 4, 12, 26, 52 }),
		first = "FIRST WEEK",
	}),
	--[[ EVERY MAN FOR THEMSELVES by itself: it is no round survived together, so it is in
	     none of the counts above and on no board. ]]
	table.freeze({
		stat = "rivalRounds",
		caption = "EVERY MAN MATCHES",
		unit = "EVERY MAN MATCHES",
		rungs = table.freeze({ 1, 5, 10, 25, 50 }),
		first = "FIRST EVERY MAN MATCH",
	}),
	table.freeze({
		stat = "rivalWins",
		caption = "EVERY MAN WINS",
		unit = "EVERY MAN WINS",
		rungs = table.freeze({ 1, 5, 10, 25, 50 }),
		first = "FIRST EVERY MAN WIN",
	}),
	--[[ The eight kinds of weapon, each with the same six rungs. Written out
	     rather than built in a loop, because audit.py reads this file as text. ]]
	table.freeze({
		stat = "pistolKills",
		group = "WEAPON MASTERY",
		caption = "PISTOLS",
		unit = "PISTOL KILLS",
		rungs = table.freeze({ 100, 500, 1000, 2500, 5000, 10000 }),
	}),
	table.freeze({
		stat = "smgKills",
		caption = "SMGS",
		unit = "SMG KILLS",
		rungs = table.freeze({ 100, 500, 1000, 2500, 5000, 10000 }),
	}),
	table.freeze({
		stat = "rifleKills",
		caption = "RIFLES",
		unit = "RIFLE KILLS",
		rungs = table.freeze({ 100, 500, 1000, 2500, 5000, 10000 }),
	}),
	table.freeze({
		stat = "shotgunKills",
		caption = "SHOTGUNS",
		unit = "SHOTGUN KILLS",
		rungs = table.freeze({ 100, 500, 1000, 2500, 5000, 10000 }),
	}),
	table.freeze({
		stat = "sniperKills",
		caption = "SNIPER RIFLES",
		unit = "SNIPER KILLS",
		rungs = table.freeze({ 100, 500, 1000, 2500, 5000, 10000 }),
	}),
	table.freeze({
		stat = "lmgKills",
		caption = "LMGS",
		unit = "LMG KILLS",
		rungs = table.freeze({ 100, 500, 1000, 2500, 5000, 10000 }),
	}),
	table.freeze({
		stat = "meleeKills",
		caption = "MELEE",
		unit = "MELEE KILLS",
		rungs = table.freeze({ 100, 500, 1000, 2500, 5000, 10000 }),
	}),
	table.freeze({
		stat = "heavyKills",
		caption = "HEAVY WEAPONS",
		unit = "HEAVY KILLS",
		rungs = table.freeze({ 100, 500, 1000, 2500, 5000, 10000 }),
	}),
} :: { Ladder })

--[[ Which mark to name when only one fits: the rarer kind of feat first. Within
     one stat the highest rung wins. ]]
RecordConfig.Significance = table.freeze({
	"escZombieville",
	"escClinton",
	"escCrossroads",
	"escBackrooms",
	"weeklies",
	"victories",
	"rivalWins",
	"bossKills",
	"revives",
	"specialKills",
	"headshots",
	"heavyKills",
	"shotgunKills",
	"sniperKills",
	"lmgKills",
	"rifleKills",
	"smgKills",
	"pistolKills",
	"meleeKills",
	"kills",
	"wavesSurvived",
	"rivalRounds",
	"rounds",
	"bestWave",
})

--[[ The counters a round moves one kill at a time, so a mark on them can be
     seen coming mid-round (ProgressionController's pending marks, the record
     view's live +N). Rounds, victories, an escape and the furthest wave are only
     known at the end, and the wave poster and the LAST LIGHT lockup own those
     moments. The mastery counts move with every kill too, but the row a client
     is sent during a round does not say with which gun. ]]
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

-- How many marks there are, counted from the ladders so no comment has to be.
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
	Every rung passed between two records, most significant first (by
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

--[[ Marks reached on a record, out of total(). ]]
function RecordConfig.marksOf(record: { [string]: any }?): number
	if not record then
		return 0
	end
	local count = 0
	for _, ladder in RecordConfig.Ladders do
		count += RecordConfig.reached(ladder.stat, record[ladder.stat])
	end
	return count
end

--[[
	The record: a saved lifetime row with the mastery counts added, as a new
	table, so neither saved table is ever written to by somebody drawing it.

	`classOf` answers a weapon id with its class, or nil for one the game does
	not have. It is handed in because this file requires nothing.
]]
function RecordConfig.recordOf(
	lifetime: { [string]: number },
	weaponKills: { [string]: number }?,
	classOf: (string) -> string?
): { [string]: number }
	local record = table.clone(lifetime)
	for _, stat in RecordConfig.Mastery do
		record[stat] = 0
	end
	for weaponId, kills in weaponKills or {} do
		local class = classOf(weaponId)
		local stat = if class then RecordConfig.Mastery[class] else nil
		if stat then
			record[stat] += clean(kills)
		end
	end
	return record
end

-- ── personal bests ──────────────────────────────────────────────────────────

export type Best = {
	--[[ A LeaderboardConfig.blankLifetime key. 0 there means no round has set
	     one yet, whichever way round it is kept. ]]
	stat: string,
	caption: string,
	--[[ The number and what it is of, for a line with no room for the caption. ]]
	short: string,
	--[[ Kept when it is LOWER: a time. Everything else is kept when it is higher. ]]
	least: boolean?,
	--[[ The furthest wave has a ladder of its own in the record view, so it is
	     named here for the message that says it was beaten and drawn there. ]]
	onLadder: boolean?,
}

--[[ In the order the end card names them when a round beats more than one. ]]
RecordConfig.Bests = table.freeze({
	table.freeze({ stat = "fastestEscape", caption = "FASTEST ESCAPE", short = "%s ESCAPE", least = true }),
	table.freeze({ stat = "bestWave", caption = "FURTHEST WAVE", short = "WAVE %s", onLadder = true }),
	table.freeze({ stat = "bestCampaignWave", caption = "FURTHEST CAMPAIGN WAVE", short = "WAVE %s" }),
	table.freeze({ stat = "bestRound", caption = "BEST ROUND", short = "%s" }),
	table.freeze({ stat = "longestRound", caption = "LONGEST SURVIVED", short = "%s SURVIVED" }),
	table.freeze({ stat = "bestRevives", caption = "MOST REVIVES IN A ROUND", short = "%s REVIVES" }),
	table.freeze({ stat = "bestRun", caption = "LONGEST RUN", short = "%s IN A ROW" }),
	table.freeze({ stat = "bestKills", caption = "MOST KILLS IN A ROUND", short = "%s KILLS" }),
} :: { Best })

--[[ How a best reads: 21:40, 3,146 XP, 7. "" while there is none, which a screen
     draws as a dash and never as 0:00. ]]
function RecordConfig.bestText(stat: string, value: any): string
	local v = clean(value)
	if v <= 0 then
		return ""
	end
	if stat == "fastestEscape" or stat == "longestRound" then
		if v >= 3600 then
			return string.format("%d:%02d:%02d", v // 3600, v % 3600 // 60, v % 60)
		end
		return string.format("%d:%02d", v // 60, v % 60)
	elseif stat == "bestRound" then
		return commas(v) .. " XP"
	end
	return commas(v)
end

export type Beaten = {
	stat: string,
	value: number,
	-- "FASTEST ESCAPE 21:40", and "21:40 ESCAPE" for a line with less room.
	label: string,
	short: string,
}

--[[ Every best that `new` beats an OLDER one with. The first one anybody sets is
     not in here: a new player's first round would otherwise shout four records
     at them for turning up. ]]
function RecordConfig.beaten(old: { [string]: any }?, new: { [string]: any }?): { Beaten }
	local out: { Beaten } = {}
	if not old or not new then
		return out
	end
	for _, best in RecordConfig.Bests do
		local before, after = clean(old[best.stat]), clean(new[best.stat])
		local better = if best.least then after < before else after > before
		if before > 0 and after > 0 and better then
			local text = RecordConfig.bestText(best.stat, after)
			table.insert(out, {
				stat = best.stat,
				value = after,
				label = best.caption .. " " .. text,
				short = string.format(best.short, text),
			})
		end
	end
	return out
end

function RecordConfig.getBest(stat: string): Best?
	for _, best in RecordConfig.Bests do
		if best.stat == stat then
			return best
		end
	end
	return nil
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
	--[[ The Roblox badge that goes with it, or 0 for none. Make one on the
	     Creator Dashboard (the experience, then Badges), paste its id here and
	     publish: LeaderboardService awards it as the title is earned, and to
	     everybody who earned it before the badge existed the next time they
	     join. Nothing in the game needs one. ]]
	badgeId: number,
}

RecordConfig.Titles = table.freeze({
	-- One per campaign: the title, and the badge an owner may add to it.
	table.freeze({ id = "zombieville", label = "ZOMBIEVILLE", stat = "escZombieville", at = 1, badgeId = 0 }),
	table.freeze({ id = "clinton", label = "CLINTON", stat = "escClinton", at = 1, badgeId = 0 }),
	table.freeze({ id = "crossroads", label = "CROSSROADS", stat = "escCrossroads", at = 1, badgeId = 0 }),
	table.freeze({ id = "backrooms", label = "BACKROOMS", stat = "escBackrooms", at = 1, badgeId = 0 }),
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
	--[[ Finishing a week's three orders, and nothing else, earns these: there is
	     no other way to wear one. ]]
	table.freeze({ id = "sevennights", label = "SEVEN NIGHTS", stat = "weeklies", at = 1, badgeId = 0 }),
	table.freeze({ id = "fullmoon", label = "FULL MOON", stat = "weeklies", at = 4, badgeId = 0 }),
	table.freeze({ id = "longwinter", label = "LONG WINTER", stat = "weeklies", at = 12, badgeId = 0 }),
	-- One per kind of weapon, for using it.
	table.freeze({ id = "quickdraw", label = "QUICK DRAW", stat = "pistolKills", at = 500, badgeId = 0 }),
	table.freeze({ id = "roomsweeper", label = "ROOM SWEEPER", stat = "smgKills", at = 1000, badgeId = 0 }),
	table.freeze({ id = "rifleman", label = "RIFLEMAN", stat = "rifleKills", at = 1000, badgeId = 0 }),
	table.freeze({ id = "buckshot", label = "BUCKSHOT", stat = "shotgunKills", at = 1000, badgeId = 0 }),
	table.freeze({ id = "longshot", label = "LONG SHOT", stat = "sniperKills", at = 1000, badgeId = 0 }),
	table.freeze({ id = "beltfed", label = "BELT FED", stat = "lmgKills", at = 1000, badgeId = 0 }),
	table.freeze({ id = "closework", label = "CLOSE WORK", stat = "meleeKills", at = 500, badgeId = 0 }),
	table.freeze({ id = "heavyhitter", label = "HEAVY HITTER", stat = "heavyKills", at = 500, badgeId = 0 }),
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

--[[ Whether a record has earned a title. The server's test, so it reads nothing
     but the counter: no list of granted titles exists to drift. ]]
function RecordConfig.titleEarned(id: any, record: { [string]: any }?): boolean
	local title = RecordConfig.getTitle(id)
	if not title or not record then
		return false
	end
	return clean(record[title.stat]) >= title.at
end

--[[ Every title a record has earned, in table order. ]]
function RecordConfig.titlesOf(record: { [string]: any }?): { Title }
	local out: { Title } = {}
	if not record then
		return out
	end
	for _, title in RecordConfig.Titles do
		if clean(record[title.stat]) >= title.at then
			table.insert(out, title)
		end
	end
	return out
end

return table.freeze(RecordConfig)
