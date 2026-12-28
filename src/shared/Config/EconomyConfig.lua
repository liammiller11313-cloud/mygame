--!strict
--[[
	EconomyConfig — Dollars: where they come from, and what they buy.

	Earning and pricing live in ONE file on purpose. They are not two systems,
	they are two ends of one number: change a payout without changing prices and
	the whole progression moves. Anything that would have to be re-tuned together
	is written down together, and the pacing claim below is checked by a script
	rather than asserted.

	── THE TARGET ───────────────────────────────────────────────────────────────
	ONE WEAPON IS WORTH ABOUT TWO WON ROUNDS. That is the number every other
	number here is derived from:

	  a round pays  ~$790 in kills + $1,150 for a win + $28 a wave survived
	                ≈ $2,360 for a won round, ~$1,070 for a deep loss
	  the roster    32 purchasable weapons, $168,900
	  therefore     ≈ 71 winning rounds at 2.21 each, and a loss still moves you
	                forward

	  (The wave bonus was 60 when the round was seven waves; it is 28 across
	  fifteen. This summary kept the old figure for a while and its own arithmetic
	  stopped adding up to its own total, which is what these lines are FOR.
	  scripts/economy.py prints all of it — read that before this.)

	This used to read "the whole roster in 30-40 rounds", and that was the same
	rule while the roster was twenty weapons: 39 rounds across 20 of them IS 1.95
	each. When the eleven supplied models were added the roster grew by half and
	the absolute stopped being able to mean what it meant — holding 40 would have
	forced either halving every price, so no purchase is a decision, or raising
	income, which drags the kill share below the 45% this file protects further
	down. The 39 was the consequence; two-rounds-a-weapon was always the rule.

	scripts/economy.py checks the per-weapon pace and keeps an absolute ceiling of
	90 rounds underneath it, because a rule with no upper bound is not a rule.

	  ── HEADROOM: 1.99 against a 2.4 ceiling. A NEW WEAPON PAYS FOR ITSELF. ──

	  Adding one at roughly $5,000 keeps the pace where it is; adding one at
	  $20,000 does not, and the model will say so.

	  With the five guns of Util/NewGuns, which are only there once their file is, it
	  is 37 weapons, $194,900 and 2.22 won rounds each. economy.py counts them in.

	  The RPG-7 is in none of these numbers. It is marked `prestige`, which takes
	  it out of the roster sum on purpose — see the field itself. economy.py
	  prints it on its own line, at ten further won rounds, so it is measured
	  rather than exempt. Anything else priced above the ladder belongs there too.

	  There is headroom now and there was not always: a weapon costs 1.94 won
	  rounds against a 1.6-2.4 target, so the next one added pays for itself. The
	  paragraph that used to sit here said the opposite — that the next priced
	  thing would fail the check — and it was a note from the era when the target
	  was an absolute 30-40 round count for the whole roster rather than a cost
	  per weapon. It contradicted the headroom line four paragraphs above it.

	  If it ever DOES tighten, the fix is the income side, and it cannot be the
	  win bonus alone: raising VictoryBonus drags the kill share down, and the
	  section below calls that the number to protect.

	`scripts/economy.py` recomputes all of it from this table and fails when it
	drifts. The paragraph above is only true because something checks it — the
	first draft of these numbers said 39 and the model said 18, which is the
	whole reason that script exists.

	── WHY A LOSS STILL PAYS ────────────────────────────────────────────────────
	A wipe on wave 6 is forty minutes of good play that happened to end badly, and
	a game that pays nothing for it teaches players to quit the moment a round
	looks lost. The per-wave bonus is what makes a deep loss worth more than a
	shallow one, which is the actual thing being rewarded.

	── WHY FINISHING PAYS MORE THAN KILLING ─────────────────────────────────────
	Roughly 60% of a won round is the completion bonus and 40% is the four hundred
	things you shot. That split is deliberate and it is the number to protect if
	these are ever retuned. (It reads 55/45 in older copies of this comment; the
	number moved when VictoryBonus went to 1100 and the prose did not follow.
	scripts/economy.py prints the live figure — trust that over this paragraph.)

	Money that comes mostly from kills means the incentive is to leave your team
	and go farming, which is the exact behaviour that loses rounds in a co-op
	game. Money that comes ONLY from finishing means a player who is carrying the
	team is paid the same as one hiding in a closet. Just past half and half is
	where "help your team survive" and "actually fight" are both worth doing.

	Two to eight Dollars a kill is what keeps the shooting half honest without
	letting it dominate: three hundred Commons at $2 is real money, and no amount
	of farming beats finishing.

	── NOTHING HERE IS AUTHORITATIVE ON ITS OWN ─────────────────────────────────
	The server reads this table; the client reads it too, to draw prices. A client
	that lies about a price is refused by the server, which prices the purchase
	from its own copy — see EconomyService. The client's copy is for DRAWING.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local NewGuns = require(Shared.Util.NewGuns)

local EconomyConfig = {}

-- ── the currency ────────────────────────────────────────────────────────────

EconomyConfig.Symbol = "$"

--[[ What a brand-new player starts with.

     Enough to buy the cheapest thing in the shop on the first visit, and not a
     Dollar more. A shop where everything is locked on your first look teaches
     you that the shop is not for you; one purchase teaches you what it is. ]]
EconomyConfig.StartingDollars = 2000

--[[ What a new player gets for having been shown around the menu (UI/TourController), once in a
     profile's life. With the $2,000 they start on it buys a sidearm and something to swing, where
     that alone buys one of the two, and it is still no primary. ]]
EconomyConfig.TourPay = 500

--[[ On top of what the round itself pays, for the first one somebody ever plays to its end, won or
     lost. Once in a profile's life, and nothing for anybody who has rounds already. The $2,000 they
     start on, the tour and a lost round come to about $3,000 together, and the cheapest primary is
     $3,400: this is the difference, so that a first evening ends with a gun of one's own. 0 is off. ]]
EconomyConfig.FirstMatchPay = 750

--[[ What somebody in their first rounds spawns with beside their guns, once a round: a row for each
     round, by how many they have finished. Classic and Campaign only, because in VERSUS and EVERY MAN
     FOR THEMSELVES it would be against somebody. Three rounds, by when the pads and the crates are
     known. Survivors/NewcomerKit gives it. ]]
EconomyConfig.Newcomers = {
	Enabled = true,
	Kits = {
		{ "Medkit", "PainPills" },
		{ "PainPills" },
		{ "PainPills" },
	},
}

--[[ The ceiling. Not a balance number — a storage one. DataStore values are
     JSON and a number that has been corrupted or tampered into something
     enormous should be clamped on the way in rather than written back out. ]]
EconomyConfig.MaxDollars = 9_999_999

-- ── earning ─────────────────────────────────────────────────────────────────

--[[
	What a kill is worth, by what died.

	The whole range is 2-8. A Common is the floor because there are three hundred
	of them in a round and they are the thing you shoot without thinking; a Tank
	is the ceiling because killing one is the hardest thing the game asks. The
	specials sit between, and the Witch is paid as a boss because startling one
	is a decision and killing one is a fight.
]]
EconomyConfig.KillReward = table.freeze({
	[Enums.Infected.Common] = 2,
	[Enums.Infected.Hunter] = 5,
	[Enums.Infected.Jockey] = 5,
	[Enums.Infected.Charger] = 5,
	--[[ The three that threaten a PLACE rather than a body pay the same as the
	     three that pin one. A Boomer deals almost no damage and decides more
	     fights than anything short of a Tank; paying for damage dealt would rank
	     it below a Common, which is the opposite of what it is worth. ]]
	[Enums.Infected.Tongue] = 5,
	[Enums.Infected.Boomer] = 5,
	[Enums.Infected.Spitter] = 5,
	[Enums.Infected.Witch] = 8,
	[Enums.Infected.Tank] = 8,
	--[[ The same 8 as a Tank, and not more, because 8 IS the ceiling — see
	     MaxKillReward. That the hardest thing in the game pays what the second
	     hardest does is a real flattening at the top, and it is the right trade:
	     the round bonuses below are where the money actually is, and widening the
	     band here to rank two bosses against each other would move the whole
	     economy to pay for a distinction nobody counts.

	     It matters that it is HERE at all. Without a row a kind falls to
	     DefaultKillReward, so the six-thousand-health boss would have paid the
	     Common rate of 2 — a quarter of what the Tank it replaces pays, for a
	     fight several times longer. ]]
	[Enums.Infected.Metallic] = 8,
	--[[ The same 8 again, and for the reason the row above gives rather than
	     because it is as hard: 8 is the ceiling, the round bonuses are where the
	     money is, and ranking bosses against each other here would move the whole
	     economy to pay for a distinction nobody counts.

	     It is here because the paragraph above turned out to be a prophecy — the
	     Backrooms finale was added without a row and would have paid the Common
	     rate of 2 for the longest fight on the map. There is an audit check for
	     that now. ]]
	[Enums.Infected.BacteriaMonster] = 8,
})

--[[ Anything that dies without a row above. A kind added to InfectedConfig and
     forgotten here pays the Common rate rather than nothing, so a new special is
     never silently worthless. ]]
EconomyConfig.DefaultKillReward = 2

--[[ Added for a head hit, on top of the row above. One Dollar: it has to be
     worth aiming for and it must not turn the payout into a marksmanship score,
     because the top of the range is reserved for what you KILLED rather than
     how. A Common headshot pays 3. ]]
EconomyConfig.HeadshotBonus = 1

--[[ Added for a kill made in a slide, or in the moment after one: the same Dollar a
     head is worth, and on top of it, so a Common shot in the head from a slide pays 4.
     Somebody who slides as often as there is wind for it, all round long, and kills as
     much as anybody meanwhile, takes home about a fifteenth more. What counts as one is
     SurvivorService:isSlideKill's to say. ]]
EconomyConfig.SlideKillBonus = 1

--[[ What a kill is worth to somebody who plays Classic or Campaign alone, times this. They are sent less
     than half of what they were before alpha 79x, and it would be half the money for the same evening.
     DirectorService:isAlone says who is. ]]
EconomyConfig.AloneWorth = 2

--[[
	The top of the band, enforced rather than described.

	Every kill pays between 2 and 8 and that is a rule, not an observation — so
	the headshot bonus is clamped into it instead of being allowed to push a boss
	to 9. It costs a Tank headshot nothing real: a Tank has no head-kill rule and
	thousands of health, so nobody is aiming there for the money.

	The first version of this table said "the whole range is 2-8" in a comment and
	then paid 9 for a Tank headshot. scripts/economy.py caught it. This is the fix
	that keeps the comment true on its own.
]]
EconomyConfig.MaxKillReward = 8
EconomyConfig.MinKillReward = 2

--[[
	The round bonuses, which are most of the money.

	Survived is per wave REACHED, so a team wiped on wave 11 is paid for eleven. It
	applies to a victory too — holding out to the end is the same achievement
	measured the same way, and stacking it under the win bonus is what makes a
	full round clearly the best use of an hour.
]]
--[[ Raised from 800 when the melee roster went in. Five new things to want
     added $8,800 to the catalogue and pushed the unlock curve from 37 rounds to
     40 — the ceiling of the target band. The fix is on the income side rather
     than the price side on purpose: melee is content a player should be able to
     reach early, and paying more for a FINISHED round is the lever that costs
     nothing anywhere else. scripts/economy.py is what decides whether this
     number is right; it fails the build outside 30-40 rounds.
     And from 1100 when Classic went from 17 minutes to 15 (alpha 79y): there are fewer kills in it,
     and a won round is to be worth what it was. ]]
EconomyConfig.VictoryBonus = 1150
EconomyConfig.DefeatBonus = 200
--[[ 28, down from 60, when the round went from seven waves to fifteen.

     This number is paid per wave REACHED, so doubling the wave count doubles
     what it pays for the same seventeen minutes of fighting — 7 x 60 was $420 a
     round and 15 x 60 would have been $900, which is a third of a won round
     appearing out of nothing. 15 x 28 is $420: the same money for the same
     round, split into more pieces. scripts/economy.py is what caught it and is
     what decides whether the number is still right. ]]
EconomyConfig.WaveBonus = 28

--[[
	A friend got up, brought back, or let go by a special you shoved or killed: paid at once,
	the first RescuesPaid times in a round, and not for the same friend again inside RescueAgain
	seconds. A thank you, not an income: two friends who take turns falling over earn less a
	minute than they would shooting (scripts/economy.py). Never in Versus or EVERY MAN FOR
	THEMSELVES.
]]
EconomyConfig.RescueReward = 25
EconomyConfig.RescuesPaid = 6
EconomyConfig.RescueAgain = 45

--[[ Campaign: for everybody, when a team of two or more is out with nobody dead (NOBODY LEFT
     BEHIND). CampaignService says when. About six per cent of a won round. ]]
EconomyConfig.TeamBonus = 150

--[[ Campaign: each survivor's share when light tower 1's fuse is connected
     cleanly (CampaignConfig.TowerPuzzles, FuseSlack), once a round. A thank you,
     not an income: about two waves' worth, two per cent of a won round.
     scripts/economy.py holds it there. ]]
EconomyConfig.CleanFuseBonus = 50

--[[ A hard ceiling on what one round can pay, whatever happens inside it.

     Not distrust of the arithmetic above — distrust of a bug in something that
     feeds it. A Director fault that spawned ten thousand Commons would, without
     this, hand every player the entire roster in one round and there would be no
     way to take it back. ]]
EconomyConfig.MaxPerRound = 8_000

-- ── what is for sale ────────────────────────────────────────────────────────

--[[
	The shop's tabs, in the order they are drawn. Strings rather than an enum
	because they are also the tab labels.

	Split out of a single GUNS tab, which held eighteen weapons across two slots.
	A player opening the shop is not browsing — they have a slot in mind and a
	balance, and "everything that shoots" made them scroll a rifle list to find a
	pistol. The tabs now match Enums.Slot, so what you are looking at and what you
	are buying it for are the same question.

	SPECIALS stays as its own tab rather than folding into the slot it would
	occupy: what is in it is a plan, not a slot, and burying two coming-soon rows
	among real primaries would read as two primaries that are broken.
]]
--[[ The shop's tabs, in order.

     PASSES is the odd one and is named here anyway, because this list is what
     the shop draws rather than what EconomyConfig sells. Its rows come from
     PassConfig and cost Robux; `inCategory("PASSES")` is correctly empty, and
     ShopController branches on the name. Two currencies, two catalogues, one
     row of tabs. ]]
EconomyConfig.Categories = table.freeze({ "PRIMARY", "SECONDARY", "MELEE", "PASSES" })

--[[ That odd one, by name. Two screens now have to agree on which tab the Robux
     catalogue lives under — the shop draws it, and the loadout picker sends a
     player to it when they press a weapon only a pass unlocks — and a string
     literal in each is the version of that agreement which breaks silently. ]]
EconomyConfig.PassCategory = "PASSES"

--[[
	Every purchasable thing, and every thing that will be.

	  id          a WeaponConfig id for anything real; any unique string for a
	              placeholder, which nothing will ever try to equip
	  category    which tab it appears under
	  price       Dollars. Ignored for a placeholder
	  soon        true for something with no model and no stats yet: it is drawn,
	              greyed, and cannot be bought. See the header of ShopController
	              for why they are shown at all rather than hidden

	── THE PRICE TIERS ──────────────────────────────────────────────────────────
	Price tracks how much a weapon CHANGES a round rather than how good its
	numbers are. The Magnum is a sidearm and expensive because a sidearm that
	one-shots a Common is a different game; the AKM is cheap for its damage
	because its recoil makes that damage conditional.

	  ~2000-3500   first purchases. Sidegrades to what you already have.
	  ~4500-6000   the working middle of the roster.
	  ~6500-8000   clear upgrades with a real cost to learn.
	  ~9000-10500  the two marksman rifles, which reward a different game.
]]
export type ShopEntry = {
	id: string,
	category: string,
	price: number,
	soon: boolean?,
	--[[ Placeholder-only. A real entry takes its name and its stats from
	     WeaponConfig, because two copies of a weapon's name is one copy too
	     many. ]]
	displayName: string?,
	--[[ Placeholder-only WAS true of this one too, and is not any more. The
	     RPG-7 is the one real weapon whose reason to exist is not among the six
	     stat bars the shop draws — see ShopController.isLauncher — so it says so
	     in words instead. Any other real entry should still leave this nil and
	     let its numbers speak. ]]
	blurb: string?,
	--[[
		Outside the roster the pacing target is written about.

		scripts/economy.py asks "how many won rounds to unlock the roster" and
		holds the answer to 30-40. That question is about the set a player works
		through — the ladder where each rung is a real choice against the one below
		it. A single item priced far above the whole ladder is not part of it; it
		is what somebody buys after, and folding its price into that sum would say
		the roster takes fifty rounds when the roster still takes thirty-nine.

		Marked rather than inferred from price, because "expensive" is a spectrum
		and this is a category. The model still reports it — separately, with its
		own round count — so nothing is hidden, it is just not averaged into an
		answer it would make meaningless.
	]]
	prestige: boolean?,
}

EconomyConfig.Catalogue = table.freeze({
	-- ── secondaries ─────────────────────────────────────────────────────────
	-- Sidearms. The pistol is free; the Magnum is one of the most expensive
	-- things here, because a sidearm you can fall back on that kills in one hit
	-- removes the pressure the primary is supposed to create.
	{ id = Enums.Weapon.M1911A1, category = "SECONDARY", price = 0 },
	--[[ Priced under the Magnum on purpose, and the ladder is the point: the
	     Berettas are the first thing a new player can afford, the Glock is a
	     sidegrade rather than an upgrade, and the Sawn-Off is the only secondary
	     that changes how you fight rather than how long you last. ]]
	--[[ Cheapest thing in the game, and deliberately so: it is what a player
	     buys in their first session, and the lesson it teaches is that a
	     sidegrade can be worth money. ]]
	{ id = Enums.Weapon.M9, category = "SECONDARY", price = 900 },
	{ id = Enums.Weapon.DualBerettas, category = "SECONDARY", price = 1500 },
	--[[ Rifle burst out of a sidearm slot, which is the thing the ladder above
	     says the Magnum is expensive for. Still under the Sawn-Off, still a
	     sidegrade rather than an upgrade — just no longer the cheapest way in
	     the game to hold down a trigger and delete a doorway. ]]
	{ id = Enums.Weapon.Glock18, category = "SECONDARY", price = 3600 },
	--[[ Between the Glock and the Sawn-Off, which is where a sidegrade belongs
	     and not where its damage would put it. Twelve on impact is nothing; what
	     is being bought is the burn, and the burn is the molotov's, which means
	     this is the cheapest permanent way into an effect the game otherwise
	     rations one throwable at a time. The light it makes is worth nothing to
	     the economy and quite a lot at three in the morning on Blackout. ]]
	{ id = Enums.Weapon.FlareGun, category = "SECONDARY", price = 3500 },
	-- Nudged with the shotguns it belongs to. The highest single-pull damage of
	-- anything that is not a launcher, and two shells to deliver it with.
	{ id = Enums.Weapon.SawnOff, category = "SECONDARY", price = 4600 },
	-- Under the Magnum by as much as it does less.
	{ id = Enums.Weapon.DesertEagle, category = "SECONDARY", price = 5000 },
	{ id = Enums.Weapon.Magnum357, category = "SECONDARY", price = 6000 },
	--[[
		The RPG-7, and the most expensive thing in the game by a factor of two.

		Priced as a goal rather than as a rung. Every other secondary is something
		a player buys on the way to somewhere; this is the somewhere — roughly ten
		won rounds on its own, on top of a roster that already takes thirty-nine.

		`prestige` keeps it out of the roster pacing sum for the reason on the
		field itself. It is not an exemption from the economy: scripts/economy.py
		prints what it costs in rounds, next to the roster, where anybody tuning
		either can see both.
	]]
	{
		id = Enums.Weapon.RPG7,
		category = "SECONDARY",
		price = 24000,
		prestige = true,
		blurb = "Four rockets. Kills a horde, and you. Hurts a Tank.",
	},

	--[[
		── SHOTGUNS, AND THE CONDITION NOBODY WAS PAYING ────────────────────────
		These were the four cheapest real weapons per point of damage in the game,
		on the argument written above them: "cheap because it is the most
		conditional weapon in the game." The falloff is genuinely brutal — the
		M1014 does 347 a second at 25 studs and 60 at 150 — so the argument was
		about a real number. It was still the wrong argument, because it priced a
		condition the round almost never makes you meet.

		This is a horde-defence game. Every wave sends bodies TOWARD you; you do
		not choose to fight at 25 studs, the game chooses it for you, and a
		shotgun spends most of a round at the range it is best at while a rifle
		spends most of a round at a fraction of the range it paid for. Measured
		at 25 studs the M1014 was the highest damage per second of ANY weapon in
		the roster — 43% above the 10,500 marksman rifle — for four thousand two
		hundred dollars.

		The condition is real in four places and they are worth naming, because
		they are what the price now buys out of rather than nothing: kiting a
		Tank, a Spitter or a Smoker working from range, standing out of a
		Metallic's charge lane, and any map with a street on it. That is a real
		cost. It was not a 3,000-dollar cost.

		So the shotguns move up into the middle of the roster, where a weapon that
		wins every fight under 40 studs belongs. They are still sidegrades of each
		other — pump, pump, semi, drum — and the ladder between them is unchanged;
		the whole family just stops being the correct first purchase for a player
		who has read the numbers.
	]]
	{ id = Enums.Weapon.Shotgun, category = "PRIMARY", price = 4200 },
	-- The entry shotgun, and still the affordable one. Its own damage is the
	-- lowest of the four, which is what keeps it under the rest of them.
	{ id = Enums.Weapon.TacticalShotty, category = "PRIMARY", price = 3400 },
	--[[ LMG money for a shotgun, deliberately. Nothing else in the game does
	     what this does inside 40 studs, and past 100 it does less than a
	     sidearm — that is the trade the price is finally charging for. ]]
	{ id = Enums.Weapon.M1014, category = "PRIMARY", price = 6800 },
	{ id = Enums.Weapon.DAO12, category = "PRIMARY", price = 6600 },

	-- SMGs. The UMP is the free primary, so everything near it is priced as a
	-- sidegrade rather than as an upgrade.
	{ id = Enums.Weapon.UMP45, category = "PRIMARY", price = 0 },
	--[[ The second gun somebody new can pay for, after the M9: a round and a half. This row, the P90's, the Desert
	     Eagle's, the Lever-Action's and the Crossbow's are only on the shelves once their file has been
	     imported (stock, below). ]]
	{ id = Enums.Weapon.MAC10, category = "PRIMARY", price = 2400 },
	{ id = Enums.Weapon.PPSh41, category = "PRIMARY", price = 3500 },
	{ id = Enums.Weapon.MP7A1, category = "PRIMARY", price = 4500 },
	{ id = Enums.Weapon.AKS74U, category = "PRIMARY", price = 4800 },
	{ id = Enums.Weapon.KrissVector, category = "PRIMARY", price = 6500 },
	-- The dearest of them: the easiest to hit with, and fifty rounds of it.
	{ id = Enums.Weapon.P90, category = "PRIMARY", price = 7200 },

	-- Rifles. The middle and top of the roster.
	{ id = Enums.Weapon.M4A1, category = "PRIMARY", price = 5500 },
	{ id = Enums.Weapon.AKM, category = "PRIMARY", price = 5800 },
	{ id = Enums.Weapon.HK416A5, category = "PRIMARY", price = 7000 },
	{ id = Enums.Weapon.Mk18CQBR, category = "PRIMARY", price = 7500 },
	-- A rifle one clicks. It fires as fast as a finger, so it hits harder a round and costs what the other first rifles do.
	{ id = Enums.Weapon.M16A4, category = "PRIMARY", price = 5200 },
	{ id = Enums.Weapon.HK416D, category = "PRIMARY", price = 5000 },
	{ id = Enums.Weapon.AK12, category = "PRIMARY", price = 8000 },
	-- The battle rifle sits above the assault rifles and below the marksman
	-- guns, which is exactly where it plays.
	{ id = Enums.Weapon.HK417, category = "PRIMARY", price = 6200 },

	--[[ Machine guns. Priced with the rifles rather than above them: a hundred
	     rounds is a different way to play, and the reload, the movement penalty
	     and the hip spread are what it actually costs. ]]
	{ id = Enums.Weapon.M249, category = "PRIMARY", price = 7000 },
	{ id = Enums.Weapon.M60E4, category = "PRIMARY", price = 8200 },

	-- Marksman. Priced above the rifles because they reward a different game
	-- rather than a better one.
	-- (These two are the cheap end of it: one is worked by hand, and the other has one bolt.)
	{ id = Enums.Weapon.Crossbow, category = "PRIMARY", price = 5400 },
	{ id = Enums.Weapon.LeverAction, category = "PRIMARY", price = 6000 },
	{ id = Enums.Weapon.ScopedMk18, category = "PRIMARY", price = 9000 },
	{ id = Enums.Weapon.MK11, category = "PRIMARY", price = 7200 },
	{ id = Enums.Weapon.M24, category = "PRIMARY", price = 7600 },
	{ id = Enums.Weapon.M1AEBR, category = "PRIMARY", price = 10500 },

	-- ── melee ───────────────────────────────────────────────────────────────
	--[[ All five are real now: model, WeaponConfig row, and a slot of their own.
	     The knife is free for the same reason the UMP-45 and the M1911 are — a
	     melee slot that starts empty teaches a new player that the melee key does
	     nothing, and they would be right until they could afford one.

	     Priced by what they do rather than by damage. The knife is fast and
	     reaches nothing; the bat clears crowds and kills nothing quickly; the
	     pipe and the machete are the middle; the axe is the one you buy last. ]]
	{ id = Enums.Weapon.Knife, category = "MELEE", price = 0 },
	{ id = Enums.Weapon.BaseballBat, category = "MELEE", price = 1400 },
	{ id = Enums.Weapon.LeadPipe, category = "MELEE", price = 1800 },
	{ id = Enums.Weapon.Machete, category = "MELEE", price = 2400 },
	{ id = Enums.Weapon.FireAxe, category = "MELEE", price = 3200 },

	--[[ ── the specials tab is gone ─────────────────────────────────────────
	     It held two entries, both `soon`: a Flamethrower and a Molotov Pack with
	     no model, no WeaponConfig row and no behaviour, drawn greyed so the tab
	     read as a plan rather than as an empty box. The tab is PASSES now and
	     those two placeholders went with it.

	     Nothing was lost that existed. If either is ever built it belongs in
	     PRIMARY or SECONDARY beside the weapons it competes with, which is where
	     a real flamethrower would always have gone — the specials tab was a
	     holding pen, not a class. ]]
} :: { ShopEntry })

-- ── lookups ─────────────────────────────────────────────────────────────────

local byId: { [string]: ShopEntry } = {}
for _, entry in EconomyConfig.Catalogue do
	byId[entry.id] = entry
end

local onSale: { ShopEntry } = {}
local onSaleAt = -1

--[[ What the shop has on its shelves, in catalogue order: every row but those of a gun whose file has
     not been imported (Util/NewGuns). Whatever lists, counts or adds up the catalogue goes through
     here; the table itself is for the scripts that check it. ]]
function EconomyConfig.stock(): { ShopEntry }
	if onSaleAt ~= NewGuns.version() then
		onSaleAt = NewGuns.version()
		onSale = {}
		for _, entry in EconomyConfig.Catalogue do
			if NewGuns.isIn(entry.id) then
				table.insert(onSale, entry)
			end
		end
	end
	return onSale
end

--[[ The catalogue row for an id, or nil. Nil means "not a thing this game
     sells", which is the answer a purchase request for a made-up id gets. ]]
function EconomyConfig.get(id: string): ShopEntry?
	if typeof(id) ~= "string" or not NewGuns.isIn(id) then
		return nil
	end
	return byId[id]
end

--[[ Every entry in one category, in catalogue order. Order is the order they
     are written above, which is grouped by class and then by price — that is
     the reading order a shop wants and it is not worth sorting at runtime. ]]
function EconomyConfig.inCategory(category: string): { ShopEntry }
	local out = {}
	for _, entry in EconomyConfig.stock() do
		if entry.category == category then
			table.insert(out, entry)
		end
	end
	return out
end

--[[ What something costs, or nil if it is not for sale at all. A placeholder
     returns nil rather than 0: zero is the price of the free starting weapons
     and must not also mean "cannot be bought". ]]
function EconomyConfig.priceOf(id: string): number?
	local entry = EconomyConfig.get(id)
	if not entry or entry.soon then
		return nil
	end
	return entry.price
end

--[[ Everything a player owns before they have bought anything.

     The free loadout, and it is a real loadout rather than a token: a UMP-45 and
     an M1911 is what every survivor has started with since the game was written,
     so nothing about the first round changes when the shop arrives. ]]
function EconomyConfig.defaultOwned(): { [string]: boolean }
	local owned = {}
	for _, entry in EconomyConfig.stock() do
		if not entry.soon and entry.price <= 0 then
			owned[entry.id] = true
		end
	end
	return owned
end

--[[ What one kill pays, before it is added to a round total. Kept here rather
     than in the service so the earning rules and the numbers they use cannot end
     up in two files with two opinions. ]]
function EconomyConfig.rewardForKill(kind: string, isHeadshot: boolean, inSlide: boolean?): number
	local base = EconomyConfig.KillReward[kind] or EconomyConfig.DefaultKillReward
	local total = base + (if isHeadshot then EconomyConfig.HeadshotBonus else 0)
	if inSlide then
		total += EconomyConfig.SlideKillBonus
	end
	return math.clamp(total, EconomyConfig.MinKillReward, EconomyConfig.MaxKillReward)
end

--[[ Dollars as they are written on screen: "$1,250". Roblox has no locale
     formatting and a five-figure balance without separators is unreadable. ]]
function EconomyConfig.format(amount: number): string
	local whole = math.max(math.floor(amount), 0)
	local text = tostring(whole)
	local grouped = text
	while true do
		local replaced, count = string.gsub(grouped, "^(%-?%d+)(%d%d%d)", "%1,%2")
		grouped = replaced
		if count == 0 then
			break
		end
	end
	return EconomyConfig.Symbol .. grouped
end

return table.freeze(EconomyConfig)
