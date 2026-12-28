--!strict
--[[
	ProgressionConfig — levels, Scrip, and the quests that pay them.

	Dollars are the ROUND economy: they come from what you did in the last
	fifteen minutes and they buy the guns you carry into the next fifteen.
	EconomyConfig owns that and it is a closed loop — a player who has bought the
	roster has finished it.

	This is the other axis. Experience never resets, never gets spent, and cannot
	be bought; it is the record of everything you have ever done here. Levelling
	pays SCRIP, and Scrip is the only thing the battle pass takes.

	Keeping them apart is the whole design. If levelling paid Dollars it would
	just be a slower shop; if the pass took Dollars it would compete with the guns
	and a player would be punished for buying a rifle. Two currencies, two jobs,
	one of them finite and one of them not.

	── WHY SCRIP ───────────────────────────────────────────────────────────────
	Scrip is what a garrison prints when the banks are gone: paper that is only
	worth anything because the people still standing agree it is. It reads as
	something issued rather than found, which is exactly the difference from the
	Dollars you loot off a corpse.

	── THE NUMBERS ARE DERIVED, NOT PICKED ─────────────────────────────────────
	scripts/economy.py already models a round: 412 Commons, 12 specials, 2.8
	bosses, about a quarter of them headshots, fifteen waves. Every figure below was
	chosen against that round so the curve says something true:

	    a won round        3,346 XP
	    levels 1 to 5      0.6 won rounds — inside the first session
	    level 10           2.3 won rounds
	    level 20           9.1 won rounds, and 0.93 of a round for that level alone
	    level 50           56 won rounds, 2.3 a level

	Fast at the start because the first session has to feel like it is going
	somewhere, and slow later because a number that never slows is a number nobody
	believes.

	Those figures are printed by scripts/economy.py, off this file and the same
	round model the Dollars economy is checked against — so a change here that
	quietly makes level 20 a fortnight away shows up in the same run that catches
	a weapon price nobody can afford. They are not a comment somebody has to
	remember to update.

	── AND THE PASS ────────────────────────────────────────────────────────────
	The whole track is 3,080 Scrip. Levelling alone pays that by level 71; three
	dailies a day pay it in 19. Neither route is meant to be the one — somebody
	who plays a lot gets there on levels, somebody who plays a little gets there
	on dailies, and most people arrive on a mix a good while before either number
	alone would say.
]]

--[[ For getReward's fall-through to earned titles. A leaf that requires
     nothing, so LeaderboardConfig, which requires this file, gains no cycle. ]]
local RecordConfig = require(script.Parent.RecordConfig)
-- And to the names of THE LONG NIGHT. As that one, a leaf that requires nothing.
local LookConfig = require(script.Parent.LookConfig)
local ClassicConfig = require(script.Parent.ClassicConfig)

local ProgressionConfig = {}

--[[ What it is called everywhere a player can read it. One place, because a
     currency named in six files gets renamed in five. ]]
ProgressionConfig.CurrencyName = "SCRIP"
ProgressionConfig.CurrencySymbol = "◈"

--[[ A ceiling, for the same reason EconomyConfig has one: DataStore values are
     JSON, and a number that has been corrupted into something enormous should be
     clamped on the way in rather than written back out. Not a balance number. ]]
ProgressionConfig.MaxLevel = 200
ProgressionConfig.MaxScrip = 9_999_999
ProgressionConfig.MaxXp = 999_999_999

-- ── experience ──────────────────────────────────────────────────────────────

--[[
	What each thing you did in a round is worth.

	Read off StatsService's own snapshot at round end rather than counted here —
	those numbers are already computed for the scoreboard, and a second tally
	would be a second thing to get wrong. That also means XP can only ever reward
	something the game already thought was worth counting.

	Deliberately NOT paid per damage dealt. Damage rewards emptying a magazine
	into a Tank somebody else was about to kill; kills, revives and waves reward
	finishing things, which is the same principle EconomyConfig protects when it
	pays more for surviving a round than for shooting during one.
]]
ProgressionConfig.Xp = table.freeze({
	Common = 4,
	Special = 25,
	Boss = 120,
	--[[ On top of the kill, not instead of it. Small on purpose: it should be
	     worth aiming for and it must not turn levelling into a marksmanship
	     score, which is the same rule EconomyConfig.HeadshotBonus follows. ]]
	Headshot = 2,
	--[[ The first of the numbers here that are not about killing. Worth ten Commons, because
	     picking a teammate up under pressure is worth more than ten Commons and
	     the progression should say so out loud. ]]
	Revive = 40,
	--[[ A friend let go because you shoved or killed the special that had hold of them, once
	     for each special. Less than a revive, which takes five seconds on your knees. ]]
	Free = 30,
	--[[ An infected killed that was on a friend and within twelve studs of them (StatsService's
	     "covers"), for the first CoversPaid of them in a round. ]]
	Cover = 5,
	CoversPaid = 30,
	--[[ Health that really went into somebody else, a medkit's or a FIELD MEDIC's: one for
	     every HealthPerXp, up to HealthPaid of it in a round. ]]
	HealthPerXp = 2,
	HealthPaid = 300,
	--[[ 28, down from 60, when the round went from seven waves to fifteen. Paid
	     per wave reached, so the wave count multiplies it directly: 7 x 60 was
	     420 XP a round and 15 x 60 would have been 900, which is a fifth of a
	     won round's XP arriving because the schedule was cut into more pieces.
	     15 x 28 is 420 — the same round, worth the same. The same correction
	     applies to EconomyConfig.WaveBonus for the same reason. ]]
	WaveReached = 28,
	Victory = 400,
	--[[ On top of Victory, for standing in the searchlight when the clock ran
	     out (GameModeConfig.Extraction). XP rather than Dollars so the money
	     pacing scripts/economy.py checks does not move. ]]
	Extraction = 150,
	--[[ On top of Victory, for everyone, when Wally the Night-Light is still in
	     one piece at the end (WallyService). Same size and same currency as the
	     extraction bonus, for the same reason. ]]
	Wally = 150,
	--[[ Campaign, for each light tower you were standing in when it first
	     lit (StatsService's "lights" counter: a relight pays nothing). Field
	     work, paid win or lose, so it is in fieldXp with the kills. ]]
	LightTower = 25,
	--[[ On top of Victory, for everybody who boarded Campaign's helicopter
	     (CampaignService:hasEscaped). Same size and currency as Extraction
	     and Wally, for the same reason. ]]
	Escape = 150,
	--[[ For each short bonus goal the team met during the round (StatsService's
	     "bonus" counter, one for everybody in the round). Field work, paid win
	     or lose. About a fiftieth of a won round: worth the detour, not worth
	     farming. ]]
	Bonus = 75,
	--[[ For each of the six parts of a Classic round somebody got to the end of alive (StatsService's
	     "stages"; Round/StageService): five times in a won round, which is a twentieth of it. The
	     number is ClassicConfig's, because the caption in the break says it. ]]
	Stage = ClassicConfig.Stages.Xp,
	--[[ For everybody alive, when the one that does not turn was killed before anything heard it
	     (StatsService's "hushes"; Events/Caller). At most twice a round. ]]
	Hush = 10,
	--[[ On top of Victory, in Classic and Campaign, for winning beside a friend:
	     somebody Roblox says is one, or anybody at all in a private server.
	     Once a round however many of them there are, and only the end of a round
	     can know it, so it is never in fieldXp. ]]
	Friend = 100,
	--[[ On top of Victory, for everybody, when a Campaign team of two or more got out with nobody
	     dead at the end (CampaignService:leftNobodyBehind). Same size as Escape. ]]
	Together = 150,
})

--[[
	The extras in a round's XP that have a name of their own on the award card,
	beside the orders. The server sends { id, xp } for each one it paid, and the
	words are here so that every card says them the same way. `short` is for a
	line with no room for the whole of it.
]]
export type NamedBonus = { label: string, short: string }

ProgressionConfig.Bonuses = table.freeze({
	firstwin = table.freeze({ label = "FIRST WIN", short = "FIRST WIN" }),
	firstmatch = table.freeze({ label = "FIRST MATCH", short = "1ST MATCH" }),
	friend = table.freeze({ label = "WITH A FRIEND", short = "FRIEND" }),
	wally = table.freeze({ label = "WALLY MADE IT", short = "WALLY" }),
	together = table.freeze({ label = "NOBODY LEFT BEHIND", short = "ALL OUT" }),
}) :: { [string]: NamedBonus }

--[[
	One counter out of a StatsService row, made safe to multiply: a whole number,
	never below zero, and 0 for anything that is not a number, NaN included.

	Checked on every read because the row is built by another service from
	counters this file does not own, and on the client it has crossed a remote.
	A field that was renamed should award nothing rather than throw on the frame
	a round ends, when half the game is already tearing down. It lived in
	ProgressionService until the client needed to read the same row the same
	way.
]]
function ProgressionConfig.statOf(row: any, key: string): number
	if typeof(row) ~= "table" then
		return 0
	end
	local value = row[key]
	if typeof(value) ~= "number" or value ~= value then
		return 0
	end
	return math.max(math.floor(value), 0)
end

--[[
	What one player's round has earned so far, before the bonuses only the end
	can decide: every kill, headshot, rescue, light tower and bonus goal in a
	StatsService row, what was done for the others (covers and health given, up to
	their ceilings), plus the waves reached. Victory and what is paid on top of it
	(Extraction, Wally, Escape, Friend, Together) are not in here because nothing
	in the middle of a round can know them.

	ONE function for both halves of the ledger. ProgressionService pays this
	plus those at round end; ProgressionController draws it as pending XP
	while the round runs, and WaveFx stamps each wave's share of it. Two copies
	of this sum would be two numbers a player can catch disagreeing, and the one
	on screen is the one they would believe.

	Commons are the REMAINDER (total kills minus the specials and bosses),
	because StatsService's `kills` counts every death including those two, and
	paying the flat rate on the total would pay a Tank at the Common rate on top
	of the Boss rate it already earned.

	`waveReached` may be the raw WaveIndex attribute: anything that is not a
	usable number counts as no waves, the same way statOf treats a counter.
]]
function ProgressionConfig.fieldXp(row: any, waveReached: number?): number
	local rates = ProgressionConfig.Xp
	local kills = ProgressionConfig.statOf(row, "kills")
	local specials = ProgressionConfig.statOf(row, "specialKills")
	local bosses = ProgressionConfig.statOf(row, "bossKills")
	local waves = 0
	if typeof(waveReached) == "number" and waveReached == waveReached then
		waves = math.max(math.floor(waveReached), 0)
	end
	return math.max(kills - specials - bosses, 0) * rates.Common
		+ specials * rates.Special
		+ bosses * rates.Boss
		+ ProgressionConfig.statOf(row, "headshots") * rates.Headshot
		+ ProgressionConfig.statOf(row, "revives") * rates.Revive
		+ ProgressionConfig.statOf(row, "frees") * rates.Free
		+ math.min(ProgressionConfig.statOf(row, "covers"), rates.CoversPaid) * rates.Cover
		+ math.min(ProgressionConfig.statOf(row, "healed"), rates.HealthPaid) // rates.HealthPerXp
		+ ProgressionConfig.statOf(row, "lights") * rates.LightTower
		+ ProgressionConfig.statOf(row, "bonus") * rates.Bonus
		+ ProgressionConfig.statOf(row, "stages") * rates.Stage
		+ ProgressionConfig.statOf(row, "hushes") * rates.Hush
		+ waves * rates.WaveReached
end

--[[
	What the waves of somebody who plays alone are worth to an order that asks for teammates:
	one for every `alonePer` of them, and 0 for every other order. `wave` is how far they
	came with nobody else in the round (Attributes.Player.AloneWave).

	On top of what they did for others, never in place of it, so a friend who joins late
	takes nothing away. ProgressionService pays with this and ProgressionController draws with
	it. The target stays what it is: whoever has begun an order is never asked for more.
]]
function ProgressionConfig.deltaAlone(quest: any, wave: any): number
	local per = quest.alonePer
	if per == nil or typeof(wave) ~= "number" or wave ~= wave then
		return 0
	end
	return math.max(wave, 0) // per
end

--[[ The same in words. `left` is how many are still wanted when the round begins: with it,
     the line for the card in a round, which has room for eighteen letters. ]]
function ProgressionConfig.aloneText(quest: any, left: number?): string?
	local per = quest.alonePer
	if per == nil then
		return nil
	elseif left then
		return string.format("REVIVE %d OR WAVE %d", left, left * per)
	end
	return string.format("ALONE: EVERY %d WAVES COUNT AS ONE", per)
end

--[[
	What the NEXT level costs, at the level you are now.

	Linear step, which makes the running total quadratic — the standard shape,
	and the one players read as "steady" rather than as a wall. Base 250 puts the
	first level-up inside the first few minutes of the first round, which is the
	single most important moment this system has: a player who levels before they
	have finished their first match knows the system exists.

	Clamped at MaxLevel, where it returns 0 — a finished curve should report that
	nothing more is owed rather than an ever-growing number nobody can reach.
]]
ProgressionConfig.XpBase = 250
ProgressionConfig.XpStep = 150

function ProgressionConfig.xpForLevel(level: number): number
	local clean = math.max(math.floor(level), 1)
	if clean >= ProgressionConfig.MaxLevel then
		return 0
	end
	return ProgressionConfig.XpBase + ProgressionConfig.XpStep * (clean - 1)
end

--[[
	Total XP, resolved into a level and the progress through it.

	One function, used by the server to award and by the client to draw, so the
	bar on screen and the level in the profile can never disagree about what a
	number means. Returns level, xp into the current level, and what the current
	level costs — the three things a progress bar needs and nothing else.

	Loops rather than solving the quadratic: MaxLevel is 200, this runs at a
	level-up and when a menu opens, and a closed form would be a clever line
	nobody can check against the table above.
]]
function ProgressionConfig.resolve(totalXp: number): (number, number, number)
	local remaining = math.max(math.floor(totalXp), 0)
	local level = 1
	while level < ProgressionConfig.MaxLevel do
		local cost = ProgressionConfig.xpForLevel(level)
		if remaining < cost then
			return level, remaining, cost
		end
		remaining -= cost
		level += 1
	end
	return ProgressionConfig.MaxLevel, 0, 0
end

-- ── Scrip ───────────────────────────────────────────────────────────────────

--[[
	What a level pays.

	Levelling, one's own and a gun's (GunsmithConfig.scripFor), is the only source of
	Scrip that is not a quest, which is what makes the level number worth caring about
	beyond bragging: it is the rate at which
	the pass unlocks. Every fifth level pays the milestone on top, so the curve
	has a shape a player can feel rather than a flat drip.
]]
ProgressionConfig.ScripPerLevel = 25
ProgressionConfig.ScripMilestone = 100
ProgressionConfig.MilestoneEvery = 5

function ProgressionConfig.scripForLevel(level: number): number
	local clean = math.max(math.floor(level), 1)
	local paid = ProgressionConfig.ScripPerLevel
	if clean % ProgressionConfig.MilestoneEvery == 0 then
		paid += ProgressionConfig.ScripMilestone
	end
	return paid
end

-- ── quests ──────────────────────────────────────────────────────────────────

export type Quest = {
	id: string,
	text: string,
	--[[ The same order in as few words as it can be said in, for the card a
	     player reads during a round, which has room for about eighteen letters.
	     CAREER says the whole sentence. ]]
	card: string?,
	cardWayOut: string?, -- and in the Backrooms' Campaign, whose light towers are lights
	--[[ Which field of StatsService's snapshot this counts. `wave`, `victory`,
	     `cleanEscape` and `played` are the four that do not come from there; see
	     ProgressionService. ]]
	stat: string,
	target: number,
	xp: number,
	scrip: number,
	--[[ For an order that needs somebody else: with nobody else in the round, every so many
	     waves count as one. See deltaAlone. ]]
	alonePer: number?,
}

--[[
	The pool three daily quests are drawn from.

	Every one of them counts something StatsService already tracks, or is worked
	out at the round's end from what it tracks, which is not a coincidence — it
	is the constraint the pool was written against. A quest with bookkeeping of
	its own is a quest that can silently stop counting, and the first thing a
	player does with a progress bar that has stopped is assume the whole system
	is fake.

	Deliberately spread across the verbs. A pool of nothing but kill counts pays
	the player who was already going to do that; "revive four teammates" and
	"survive to wave eleven" are the ones that change how somebody plays a round,
	and they are the reason this is a quest system rather than a second XP table.

	NEVER RAISE A TARGET, AND KEEP THE COUNT OFF 6, 9 AND 12. An order pays on the
	round that carries its counter past the target, so a finished 4 of 4 raised
	to 5 would pay a second time: a new number is a new id. And the day walks this
	list three at a time, so a length that three divides makes only a third as
	many different days as there are orders. The order of the rows is the order
	the days come in.
]]
local QUEST_POOL: { Quest } = table.freeze({
	table.freeze({
		id = "commons150",
		--[[ Says "Infected", not "Common Infected". StatsService's `kills` is the
		     total — a special dying bumps `kills` AND `specialKills` — so a quest
		     promising commons would tick on a Hunter and read as broken. ]]
		text = "Put down 150 Infected",
		card = "KILL 150 INFECTED",
		stat = "kills",
		target = 150,
		xp = 300,
		scrip = 40,
	}),
	table.freeze({
		id = "heads60",
		text = "Kill 60 with a headshot",
		card = "60 HEADSHOT KILLS",
		stat = "headshots",
		target = 60,
		xp = 300,
		scrip = 40,
	}),
	table.freeze({
		id = "specials8",
		text = "Kill 8 Special Infected",
		card = "KILL 8 SPECIALS",
		stat = "specialKills",
		target = 8,
		xp = 350,
		scrip = 50,
	}),
	table.freeze({
		id = "bosses2",
		text = "Bring down 2 bosses",
		card = "KILL 2 BOSSES",
		stat = "bossKills",
		target = 2,
		xp = 450,
		scrip = 60,
	}),
	table.freeze({
		id = "revive4",
		text = "Get 4 teammates back on their feet",
		card = "REVIVE 4 TEAMMATES",
		stat = "revives",
		target = 4,
		alonePer = 2,
		xp = 300,
		scrip = 50,
	}),
	table.freeze({
		--[[ Eleven of fifteen, which is where "reach wave 5" landed when the
		     round was seven waves long: about seventy per cent of the way, far
		     enough that a team has to actually hold out and not so far that only
		     a win counts. Rescaled with the schedule rather than left at 5,
		     which fifteen waves would have turned into a participation prize. ]]
		id = "wave11",
		text = "Reach wave 11",
		card = "REACH WAVE 11",
		stat = "wave",
		target = 11,
		xp = 400,
		scrip = 60,
	}),
	table.freeze({
		id = "win1",
		text = "Survive a whole round",
		card = "SURVIVE A ROUND",
		stat = "victory",
		target = 1,
		xp = 500,
		scrip = 75,
	}),
	table.freeze({
		--[[ Damage, which Xp above refuses to pay for on purpose. This is one
		     order on some days rather than a rate, so it asks for a shotgun once
		     and never rewards leaning on one. About fifty Commons. ]]
		id = "shotgun2500",
		text = "Deal 2,500 damage with a shotgun",
		card = "SHOTGUN DAMAGE",
		stat = "shotgunDamage",
		target = 2500,
		xp = 300,
		scrip = 40,
	}),
	table.freeze({
		--[[ Out on the helicopter, in a body since wave 1, never down and never
		     dead. Known only at the end, as a win is. ]]
		id = "clean1",
		text = "Escape a campaign without going down",
		card = "ESCAPE, NEVER DOWN",
		stat = "cleanEscape",
		target = 1,
		xp = 600,
		scrip = 80,
	}),
	table.freeze({
		id = "towers3",
		text = "Help light 3 light towers",
		card = "LIGHT 3 TOWERS",
		cardWayOut = "TURN ON 3 LIGHTS",
		stat = "lights",
		target = 3,
		xp = 300,
		scrip = 40,
	}),
})

ProgressionConfig.QuestPool = QUEST_POOL

--[[
	The first win of the day, up every day beside the three that turn over.

	An order like the others, so it is saved, paid once and wiped at midnight by
	code that already does all three. Outside the pool, so the rotation is what
	it always was: questsForDay puts it last, where the three rows of the
	in-round card do not reach it, and getQuest knows it, which matters more than
	it looks. The loader drops any order it has never heard of, and a player who
	rejoined would be paid for the same first win again.

	Any win counts: out on the helicopter, fifteen waves held, or a Versus half.
	XP and no Scrip, so how fast the pass is paid for does not move.
]]
ProgressionConfig.FirstWin = table.freeze({
	id = "firstwin",
	text = "First win of the day",
	stat = "victory",
	target = 1,
	xp = 500,
	scrip = 0,
}) :: Quest

--[[
	The first match of the day, won or lost: for whoever plays one round an evening and
	does not win it, which is most people in their first week. Up every day beside the
	first win, and an order for the same reasons. Played to its end, or to the end of one's
	own lives in EVERY MAN FOR THEMSELVES; walking out of it pays nothing.

	About a third of what a lost round of five waves gives, and a fifth of a level's Scrip:
	enough to be seen on the card, and no reason to log in, die and leave.

	With the switch off it is not up and nobody is paid for it. getQuest knows it all the
	same, so that switching it back on in the middle of a day pays nobody twice.
]]
ProgressionConfig.FirstMatchEnabled = true
ProgressionConfig.FirstMatch = table.freeze({
	id = "firstmatch",
	text = "First match of the day",
	stat = "played",
	target = 1,
	xp = 150,
	scrip = 5,
}) :: Quest

--[[
	── THIS WEEK'S ORDERS ──────────────────────────────────────────────────────

	The daily orders one step slower: three a week, the same three for everybody,
	from Monday to Monday in UTC. Each is about a week of playing on and off, so
	three of them are about one won round of XP and a fifth on top of the Scrip
	the dailies pay.

	What a week is really for is what comes with finishing all three: a week that
	counts (LeaderboardConfig's `weeklies`), and the titles those weeks earn,
	which nothing else in the game does. See RecordConfig.

	Eight rows, and never 6, 9 or 12, for the reason the daily list gives.
]]
local WEEK_POOL: { Quest } = table.freeze({
	table.freeze({
		id = "weekheads300",
		text = "Kill 300 with a headshot",
		stat = "headshots",
		target = 300,
		xp = 1000,
		scrip = 80,
	}),
	table.freeze({
		id = "weekbosses6",
		text = "Bring down 6 bosses",
		stat = "bossKills",
		target = 6,
		xp = 1000,
		scrip = 80,
	}),
	table.freeze({
		id = "weekspecials30",
		text = "Kill 30 Special Infected",
		stat = "specialKills",
		target = 30,
		xp = 1000,
		scrip = 80,
	}),
	table.freeze({
		id = "weekwins3",
		text = "Survive 3 whole rounds",
		stat = "victory",
		target = 3,
		xp = 1000,
		scrip = 80,
	}),
	table.freeze({
		id = "weekkills1000",
		text = "Put down 1,000 Infected",
		stat = "kills",
		target = 1000,
		xp = 1000,
		scrip = 80,
	}),
	table.freeze({
		id = "weekclean1",
		text = "Escape a campaign without going down",
		stat = "cleanEscape",
		target = 1,
		xp = 1000,
		scrip = 80,
	}),
	table.freeze({
		id = "weekrevive10",
		text = "Get 10 teammates back on their feet",
		stat = "revives",
		target = 10,
		alonePer = 2,
		xp = 1000,
		scrip = 80,
	}),
	table.freeze({
		id = "weektowers9",
		text = "Help light 9 light towers",
		stat = "lights",
		target = 9,
		xp = 1000,
		scrip = 80,
	}),
})

ProgressionConfig.WeekPool = WEEK_POOL

--[[
	── THE LOGIN STREAK ────────────────────────────────────────────────────────

	Seven rewards for seven consecutive days, and then it starts the seven again
	with the streak number still climbing. It is the only thing in the game paid
	for TURNING UP rather than for playing well, which is exactly what it is for:
	the quests above ask a player to do something, and this asks them to be here.

	── WHAT IT IS WORTH, AND WHY IT IS NOT WORTH MORE ──────────────────────────
	A perfect week is $5,900 and 155 scrip, and with the daily drop on top of
	each claim (below) about $6,900 and 166. Against scripts/economy.py's won
	round — a bit over $2,500 — that is under THREE won rounds for a week of
	showing up, and that ceiling is the whole design. A streak generous enough to
	compete with playing is a streak that pays people to open the game and close
	it, and the weapon roster costs sixty-five won rounds precisely because
	earning it is meant to be the thing you do in the rounds.

	The scrip is deliberately the smaller half. Three dailies a day pays for the
	whole pass in nineteen days; the streak alone would take about nineteen
	weeks. So the streak pushes toward the shop and the dailies push toward the
	pass, and neither replaces the other.

	── THE CURVE CLIMBS AND DOES NOT RESET GENTLY ──────────────────────────────
	Day seven is worth more than days one and two together, because the reason
	anybody keeps a streak is the end of it. And a missed day drops you to day
	one with no grace period. A forgiven day sounds kinder and is not: it has to
	be explained somewhere or it reads as the streak silently lying, and a rule a
	player cannot state back to you is not a rule they can play around.

	── ON WHICH DAY IT IS ──────────────────────────────────────────────────────
	The same integer the quests use — os.time() // QuestPeriod — so the streak
	rolls over at the same instant the quests do and a player never has two
	different "days" on one screen. That instant is UTC midnight and it is not
	local midnight for most of the world, which is a real cost and the right one:
	a per-player day boundary is a value that has to be stored, trusted from a
	client, and reasoned about across servers, and every one of those is worse
	than a rollover at an odd hour.
]]
export type LoginReward = {
	day: number, -- 1-7, which rung of the cycle this is
	dollars: number,
	scrip: number,
}

local LOGIN_STREAK: { LoginReward } = table.freeze({
	table.freeze({ day = 1, dollars = 250, scrip = 10 }),
	table.freeze({ day = 2, dollars = 350, scrip = 12 }),
	table.freeze({ day = 3, dollars = 500, scrip = 15 }),
	table.freeze({ day = 4, dollars = 700, scrip = 18 }),
	table.freeze({ day = 5, dollars = 900, scrip = 22 }),
	table.freeze({ day = 6, dollars = 1200, scrip = 28 }),
	--[[ Worth more than the first two days together. The last rung is the reason
	     the other six get walked. ]]
	table.freeze({ day = 7, dollars = 2000, scrip = 50 }),
}) :: { LoginReward }

ProgressionConfig.LoginStreak = LOGIN_STREAK

--[[ The reward for the Nth consecutive day, cycling through the seven.

     Takes the STREAK rather than a rung index, because the streak is the number
     that keeps climbing and the rung is derived from it: day 8 is rung 1 again,
     day 14 is rung 7 again. A streak of 0 or below is nobody's streak and reads
     as the first rung, so a caller that has not counted yet still gets a reward
     to draw rather than nil. ]]
function ProgressionConfig.loginReward(streak: number): LoginReward
	local count = #LOGIN_STREAK
	local n = math.floor(tonumber(streak) or 1)
	if n < 1 then
		n = 1
	end
	return LOGIN_STREAK[((n - 1) % count) + 1]
end

--[[
	── THE DAILY DROP ──────────────────────────────────────────────────────────

	What comes with a claim besides the rung: one of these, by chance, rolled by
	the server once it has accepted the claim. The rungs are fixed, so without
	it day three is the same $500 every time anybody reaches it, and nothing
	about turning up is ever a surprise.

	`chance` is out of the sum of all of them, which is 100. Small on purpose: it
	averages about $144 and 1.6 scrip a day, and the best of them is well short of
	a won round. Dollars or Scrip and never XP, for the claim's own reason: a
	level says how much of this game you have played.

	Not a supply drop. That is a random event in the middle of a round, and two
	things with one name is one too many.
]]
export type DailyDrop = { chance: number, dollars: number, scrip: number }

local DAILY_DROP: { DailyDrop } = table.freeze({
	table.freeze({ chance = 35, dollars = 100, scrip = 0 }),
	table.freeze({ chance = 25, dollars = 200, scrip = 0 }),
	table.freeze({ chance = 18, dollars = 0, scrip = 5 }),
	table.freeze({ chance = 12, dollars = 300, scrip = 0 }),
	table.freeze({ chance = 7, dollars = 0, scrip = 10 }),
	table.freeze({ chance = 3, dollars = 750, scrip = 0 }),
}) :: { DailyDrop }

ProgressionConfig.DailyDrop = DAILY_DROP

--[[ The drop a roll from 0 up to 1 lands on. Pure, so the odds can be checked
     without a server; anything that is not a number lands on the first. ]]
function ProgressionConfig.rollDrop(roll: number): DailyDrop
	local total = 0
	for _, drop in DAILY_DROP do
		total += drop.chance
	end
	local left = (if typeof(roll) == "number" and roll == roll then math.clamp(roll, 0, 1) else 0) * total
	for _, drop in DAILY_DROP do
		if left < drop.chance then
			return drop
		end
		left -= drop.chance
	end
	return DAILY_DROP[#DAILY_DROP]
end

--[[
	What a profile's stored streak becomes today, and whether there is anything
	to claim.

	One function so the server, and anything that ever wants to preview this,
	cannot disagree about the rules. `claimedDay` is the last day number this
	profile actually claimed on; 0 means never.

	  today == claimedDay      already claimed. Nothing pending.
	  today == claimedDay + 1  yesterday's streak continues.
	  today  > claimedDay + 1  the chain broke; back to day one.
	  today  < claimedDay      a clock that went backwards, or a profile written
	                           by a server whose clock was wrong. Nothing pending
	                           rather than a free claim: the honest answer is
	                           unknowable and the safe one is to wait for the day
	                           to catch up, which costs a player one reward once
	                           and cannot be farmed.
]]
function ProgressionConfig.loginStateFor(today: number, claimedDay: number, streak: number): (boolean, number)
	local day = math.floor(tonumber(today) or 0)
	local last = math.floor(tonumber(claimedDay) or 0)
	local held = math.max(math.floor(tonumber(streak) or 0), 0)

	if last <= 0 then
		return true, 1
	end
	if day <= last then
		return false, math.max(held, 1)
	end
	if day == last + 1 then
		return true, math.max(held, 0) + 1
	end
	return true, 1
end

--[[ The largest streak this game will count to. Not a gameplay limit — the
     rewards cycle every seven and nothing changes at any number above that —
     but the same guard MaxXp is: a stored counter with no ceiling is a stored
     counter somebody's corrupted save takes to infinity, and every clamp
     downstream of it stops meaning anything. Ten years of perfect attendance. ]]
ProgressionConfig.MaxLoginStreak = 3650

ProgressionConfig.DailyQuests = 3

--[[ Seconds in the day a quest set lives for. A real day rather than a session:
     the point of a daily is that it is still there tomorrow and gone the day
     after, which is what makes finishing one feel like catching something. ]]
ProgressionConfig.QuestPeriod = 86_400

ProgressionConfig.WeeklyQuests = 3

--[[ Seconds in the week an order lives for, and how far into os.time's own count
     the first Monday was: that count starts on a Thursday, 1 January 1970, so
     without the second number a week would turn over on Thursdays. ]]
ProgressionConfig.WeekPeriod = 604_800
ProgressionConfig.WeekStart = 345_600

-- Which week a moment is in, by os.time's clock: the same integer everywhere, one more every Monday at 00:00 UTC.
function ProgressionConfig.weekOf(seconds: number): number
	return math.floor((seconds - ProgressionConfig.WeekStart) / ProgressionConfig.WeekPeriod)
end

-- How long that week still has to run.
function ProgressionConfig.weekLeft(seconds: number): number
	return ProgressionConfig.WeekPeriod
		- (seconds - ProgressionConfig.WeekStart) % ProgressionConfig.WeekPeriod
end

--[[
	Which three quests today is, from the day number alone, and which three this
	week is, from the week's.

	Derived rather than rolled, so every server in the world agrees without any
	coordination, and a player who rejoins gets the same three they left. The day
	number is os.time() // QuestPeriod, which is the same integer everywhere.

	A stride coprime with the pool size walks the whole list before repeating, so
	consecutive days do not hand out overlapping sets — with a plain `day + i` the
	three quests would shift by one each day and two of them would always be
	yesterday's.
]]
--[[ The smallest step above 1 that is coprime with the pool size.

     A stride sharing a factor with the count walks a sub-cycle and never
     reaches the rest of the pool: with 6 quests and a stride of 2 the odd
     indices are unreachable, and three of the six could never be handed out.
     Searched rather than hard-coded because the pool is a list somebody will
     add to, and the day it grows to 6 or 9 entries is not the day to discover
     that a constant chosen against 7 was load-bearing. ]]
local function strideFor(count: number): number
	for candidate = 2, math.max(count - 1, 2) do
		local a, b = candidate, count
		while b ~= 0 do
			a, b = b, a % b
		end
		if a == 1 then
			return candidate
		end
	end
	return 1
end

--[[ `many` out of `pool` for one turn of it: a day or a week by number. ]]
local function pick(pool: { Quest }, turn: number, many: number): { Quest }
	local count = #pool
	local wanted = math.min(many, count)
	local picked: { Quest } = {}
	local stride = strideFor(count)

	--[[
		ONE cursor across all days, advancing `stride` per pick.

		The obvious version — base at `day * wanted`, offsets at `i * stride` —
		is the version that was here, and it is wrong in a way that only shows up
		on the second day: the base moves 3 and the picks are 3 apart, so two of
		tomorrow's three are two of today's. Against a 7-entry pool it repeats
		{0,3,6} → {2,3,6} → {2,5,6}, which is a rotation that mostly does not
		rotate.

		Multiplying the whole cursor by the stride is what fixes it. Consecutive
		days then share nothing, because the day advances the cursor by
		`wanted * stride` and no pick offset within a day is congruent to that.
	]]
	for i = 0, wanted - 1 do
		local index = (((math.floor(turn) * wanted + i) * stride) % count) + 1
		table.insert(picked, pool[index])
	end
	return picked
end

--[[ The day's three, and then the first match and the first win, which are up every
     day. After the three, always: the in-round card draws the first DailyQuests of
     this list. ]]
function ProgressionConfig.questsForDay(day: number): { Quest }
	local picked = pick(ProgressionConfig.QuestPool, day, ProgressionConfig.DailyQuests)
	if ProgressionConfig.FirstMatchEnabled then
		table.insert(picked, ProgressionConfig.FirstMatch)
	end
	table.insert(picked, ProgressionConfig.FirstWin)
	return picked
end

function ProgressionConfig.questsForWeek(week: number): { Quest }
	return pick(ProgressionConfig.WeekPool, week, ProgressionConfig.WeeklyQuests)
end

local function findQuest(pool: { Quest }, id: string): Quest?
	for _, quest in pool do
		if quest.id == id then
			return quest
		end
	end
	return nil
end

--[[ One daily quest by id, or nil. Used when a saved progress table names a quest
     that may no longer be in the pool. ]]
function ProgressionConfig.getQuest(id: string): Quest?
	if id == ProgressionConfig.FirstWin.id then
		return ProgressionConfig.FirstWin
	elseif id == ProgressionConfig.FirstMatch.id then
		return ProgressionConfig.FirstMatch
	end
	return findQuest(ProgressionConfig.QuestPool, id)
end

-- The same question about this week's.
function ProgressionConfig.getWeekly(id: string): Quest?
	return findQuest(ProgressionConfig.WeekPool, id)
end

-- ── the pass ────────────────────────────────────────────────────────────────

--[[
	What Scrip is FOR.

	A currency with nothing to buy is a number, and a number is not a reward. The
	pass is the PERMANENT sink — the thing Scrip accumulates toward across
	sessions — and it was the only one when this was written.

	Requisitions are the second, and they are a different shape rather than a
	contradiction: bought mid-round, spent immediately, gone when the round ends.
	Some of them DO change how a gun behaves for that round — the field drill
	reloads everyone a quarter faster, incendiary rounds set the horde alight —
	so the claim below that Scrip never touches combat is true of the pass and
	false of the catalogue. Scrip still cannot become Dollars and still buys
	nothing in the shop.

	── WHY NOTHING HERE AFFECTS COMBAT ─────────────────────────────────────────
	Every reward is a name or a colour. That is not modesty about the art budget;
	it is the one rule that keeps this system from becoming a second balance
	problem. A pass that paid damage would mean the player who has been here
	longest shoots harder, and every number EconomyConfig protects would have to
	be re-derived against "how far into the pass are they". A pass that paid
	Dollars would print money into a loop that scripts/economy.py says has no
	headroom left.

	So it pays identity. Your callsign sits under your name on the menu and beside
	you on the scoreboard; your accent is the colour that name is drawn in. Both
	are things other people see, which is the only kind of cosmetic that is
	actually worth anything.

	── SEQUENTIAL, NOT A SHOP ──────────────────────────────────────────────────
	Tier 7 cannot be bought before tier 6. A track that could be cherry-picked is
	a shop with extra steps, and the cheapest interesting item would be the only
	one anybody bought. Going in order is what makes the number on the track mean
	something when somebody else reads it.
]]

--[[ What a tier costs, at that tier. Linear, so the total to finish the track is
     quadratic and the last few tiers are the ones you have to want. Base 40 is
     under two levels' Scrip, so the first tier lands in the first session. ]]
ProgressionConfig.PassCostBase = 40
ProgressionConfig.PassCostStep = 12

function ProgressionConfig.passCost(tier: number): number
	local clean = math.floor(tier)
	if clean < 1 or clean > #ProgressionConfig.PassTrack then
		return 0
	end
	return ProgressionConfig.PassCostBase + ProgressionConfig.PassCostStep * (clean - 1)
end

export type PassTier = {
	--[[ "Callsign" or "Accent". Two kinds rather than one list of things,
	     because they are worn in different places and a screen drawing the track
	     has to know which preview to show. ]]
	kind: string,
	id: string,
	label: string,
	--[[ Accent tiers only. The colour the player's name is drawn in. ]]
	color: Color3?,
	--[[ True only on an earned title that getReward resolved (RecordConfig): a
	     callsign with no tier, worn because a lifetime counter reached its rung
	     rather than because Scrip was spent. Nil on every row of the track. ]]
	earned: boolean?,
}

--[[
	The track, in order. Index IS the tier.

	Alternating on purpose. Two callsigns in a row means the second one replaces
	the first before it has been worn, and the reward for the second is that
	nothing visible changed.
]]
local PASS_TRACK: { PassTier } = table.freeze({
	table.freeze({ kind = "Callsign", id = "survivor", label = "SURVIVOR" }),
	table.freeze({ kind = "Accent", id = "ash", label = "ASH", color = Color3.fromRGB(196, 196, 188) }),
	table.freeze({ kind = "Callsign", id = "scavenger", label = "SCAVENGER" }),
	table.freeze({ kind = "Accent", id = "rust", label = "RUST", color = Color3.fromRGB(168, 84, 42) }),
	table.freeze({ kind = "Callsign", id = "steady", label = "STEADY HAND" }),
	table.freeze({ kind = "Accent", id = "bile", label = "BILE", color = Color3.fromRGB(124, 168, 54) }),
	table.freeze({ kind = "Callsign", id = "medic", label = "FIELD MEDIC" }),
	table.freeze({ kind = "Accent", id = "ember", label = "EMBER", color = Color3.fromRGB(230, 122, 48) }),
	table.freeze({ kind = "Callsign", id = "headhunter", label = "HEADHUNTER" }),
	table.freeze({ kind = "Accent", id = "iron", label = "COLD IRON", color = Color3.fromRGB(126, 150, 168) }),
	table.freeze({ kind = "Callsign", id = "tankkiller", label = "TANK KILLER" }),
	table.freeze({
		kind = "Accent",
		id = "arterial",
		label = "ARTERIAL",
		color = Color3.fromRGB(186, 44, 44),
	}),
	table.freeze({ kind = "Callsign", id = "holdfast", label = "HOLD FAST" }),
	table.freeze({ kind = "Accent", id = "sodium", label = "SODIUM", color = Color3.fromRGB(240, 186, 92) }),
	table.freeze({ kind = "Callsign", id = "quarantine", label = "QUARANTINE" }),
	table.freeze({
		kind = "Accent",
		id = "blackout",
		label = "BLACKOUT",
		color = Color3.fromRGB(96, 92, 104),
	}),
	table.freeze({ kind = "Callsign", id = "nightshift", label = "NIGHT SHIFT" }),
	table.freeze({ kind = "Accent", id = "hazard", label = "HAZARD", color = Color3.fromRGB(232, 208, 74) }),
	table.freeze({ kind = "Callsign", id = "holdout", label = "THE HOLDOUT" }),
	table.freeze({
		kind = "Accent",
		id = "fading",
		label = "FADING LIGHT",
		color = Color3.fromRGB(246, 238, 214),
	}),
})

ProgressionConfig.PassTrack = PASS_TRACK

--[[ Everything a player who has claimed up to `tier` may wear. Returned as two
     lists rather than one, because the menu offers them as two choices — a
     callsign and an accent are worn at the same time, not instead of each
     other. ]]
function ProgressionConfig.unlockedRewards(tier: number): ({ PassTier }, { PassTier })
	local callsigns: { PassTier } = {}
	local accents: { PassTier } = {}
	local claimed = math.clamp(math.floor(tier), 0, #PASS_TRACK)
	for index = 1, claimed do
		local reward = PASS_TRACK[index]
		if reward.kind == "Accent" then
			table.insert(accents, reward)
		else
			table.insert(callsigns, reward)
		end
	end
	return callsigns, accents
end

--[[
	The earned titles (RecordConfig), as rewards getReward can return.

	A title is worn in the callsign slot, so everything that turns a worn
	callsign id into a name (describe, LeaderboardConfig.tagFor, the CAREER
	banner, the debrief rows) has to resolve one, and through getReward each of
	them does without being edited. Built once and frozen like the track's own
	rows, so every caller gets the same table and none can write to it. The
	label carries the mark, because the diamond is how a title reads as earned
	rather than claimed on every one of those screens at once.
]]
local EARNED_TITLES: { [string]: PassTier } = {}
for _, title in RecordConfig.Titles do
	EARNED_TITLES[title.id] = table.freeze({
		kind = "Callsign",
		id = title.id,
		label = RecordConfig.EarnedMark .. title.label,
		earned = true,
	})
end

-- The names of THE LONG NIGHT, as getReward can return them. They have no tier: rewardTier knows nothing of them.
local SEASON_NAMES: { [string]: PassTier } = {}
for _, look in LookConfig.byKind("Callsign") do
	SEASON_NAMES[look.id] = table.freeze({ kind = "Callsign", id = look.id, label = look.name })
end

--[[ A reward by kind and id, or nil: what every screen asks to turn a worn id
     into a name and a colour. Nil for an id nothing carries any more, which a
     caller draws as nothing.

     A name from THE LONG NIGHT (LookConfig, kind "Callsign") is worn in the same
     place and resolves last, so every screen that shows a callsign shows it.

     A callsign the track does not carry may be an earned title, and resolves
     to its row above. Accents never fall through, because no accent is earned.
     rewardTier below does NOT fall through: a title has no tier, so the pass
     stays sequential and a tier-based check can never be satisfied by one. ]]
function ProgressionConfig.getReward(kind: string, id: string): PassTier?
	for _, reward in PASS_TRACK do
		if reward.kind == kind and reward.id == id then
			return reward
		end
	end
	if kind == "Callsign" then
		return EARNED_TITLES[id] or SEASON_NAMES[id]
	end
	return nil
end

--[[ Which tier a reward sits at, so a claim check can ask "is this behind the
     tier they have paid for" without the caller walking the track itself. ]]
function ProgressionConfig.rewardTier(kind: string, id: string): number
	for index, reward in PASS_TRACK do
		if reward.kind == kind and reward.id == id then
			return index
		end
	end
	return 0
end

return table.freeze(ProgressionConfig)
