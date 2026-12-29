--!nonstrict
--[[
	ProfileService — the only thing in Fading Light that remembers you.

	Dollars, what you own, and your three loadouts. Everything else in this game
	is round-scoped and dies with the server; this is the one file where a bug
	costs a player something they cannot get back, so it is written defensively
	and the defensiveness is the interesting part.

	── THE ONE RULE ─────────────────────────────────────────────────────────────
	A profile that failed to LOAD is never SAVED.

	Every other rule here follows from that one. If the DataStore is down, or API
	access is off, or the read timed out, this service hands the player a working
	default profile and marks it `degraded` — they can play, buy and equip for the
	session — and then never writes a byte. The alternative is a transient outage
	silently replacing somebody's forty rounds of progress with a starting
	balance, which is the single worst thing this file could do.

	── SESSION LOCKING ──────────────────────────────────────────────────────────
	Roblox will happily run the same player in two servers at once — a teleport
	that is mid-flight, a rejoin before the old server noticed they left. Without
	a lock, both write, and the last writer wins with a stale copy: money spent in
	one server reappears in the other.

	So the profile carries `lock = { jobId, at }`. Loading takes the lock inside
	an UpdateAsync (which is atomic per key), refuses while somebody else's lock
	is FRESH, and steals it once it has gone stale. The lock is refreshed on every
	autosave, so "stale" means "that server stopped saving", which means it is
	gone. A server that cannot refresh its lock stops trusting it and stops
	writing.

	── WHY UpdateAsync FOR EVERYTHING ───────────────────────────────────────────
	Never Get-then-Set. Between a read and a write another server can take the
	lock, and a Set has no way to notice. UpdateAsync is the only operation on
	this key, on every path, including release.

	── WHAT IS ACTUALLY STORED ──────────────────────────────────────────────────
	    version   the shape number, so an old profile can be migrated rather than
	              discarded — see `migrate`
	    dollars   clamped into EconomyConfig's range on the way in AND out
	    owned     { [itemId] = true }; unknown ids are dropped on load, so a
	              weapon removed from the game does not haunt a save forever
	    loadouts  three, each sanitised against `owned` by LoadoutConfig
	    active    which of the three you spawn with
	    xp        lifetime experience; the level is DERIVED from it, never stored
	    scrip     what comes from getting on, spent on the pass and on paint and charms
	    quests    { [questId] = progress } for one day's set, and the day it is for
	    questDay
	    weekly    the same for one week's set, and the week it is for
	    questWeek
	    lifetime  the totals and bests LeaderboardConfig.blankLifetime names
	    weaponKills     { [weaponId] = kills }, since they started being counted
	    passTier  how far along the pass track has been claimed
	    callsign  which two rewards are being worn, by id
	    accent
	    lock      the session lock above; never handed to the rest of the game

	    loadoutNames    what the player called each of the three
	    abilities       the permanent unlock set
	    abilitySlots    which two are equipped
	    loginStreak     the login streak, and the day it was last claimed
	    loginClaimedDay
	    redeemed        codes used, and what they handed over
	    passGrants
	    codeWeapons
	    goal            the one item being saved for
	    tourPaid        true once the way round the menu has been paid for
	    smith           the workbench: { owned = { [id] = true }, guns = { [weaponId] =
	                    { xp, parts, paint, charm, name } }, terms }; a gun's level is derived
	                    from its xp, as the player's is, and `terms` says under which rule
	                    of what costs something it was written (SMITH_TERMS)
	    looks           name cards and colors: { owned = { [id] = true }, worn = { Card = id,
	                    Color = id, Badges = "A,B" } }. `owned` is what was bought. What is
	                    earned is never in it (LookConfig.isEarned), nor what the owner of
	                    the game has for being that
	    badges          { [id] = true }, what BadgeService says has been earned
	    history         the last rounds, newest first, HISTORY_ROWS at most: { mode, map,
	                    difficulty, wave, won, kills, revives, when }
	    season          THE LONG NIGHT (SeasonConfig): { id, watts, taken, bought, day }. `taken`
	                    and `bought` hold a bit for every lamp, `day` is the last one whose first
	                    round was paid for. Left out until there is something in it
	    seasons         the same by id, of every season that is not the one of this build
	    sheets          the stamps on the mission sheets: { [mapId] = { [stampId] = true } }
	    told            { day, count }, how many texts they have sent the owner that day
	    beta            what a server of Beta found when it first read this profile: "New", "Empty",
	                    "Had" or "Gave" (see THE DAY BETA GOES OUT). Never there before that day

	Nothing else — and half of these were once missing from this list while
	`serialise` wrote them and `migrate` read them back, which is exactly the
	kind of quiet drift a list ending in "nothing else" invites. Round stats and
	settings are deliberately absent: this key is read and written on every join
	and leave, and every field added to it is weight on the one operation a
	player waits for.

	── ADDING A FIELD ───────────────────────────────────────────────────────────
	`migrate` starts from a blank profile and copies over only what is there and
	of the right type, so a profile saved before a field existed loads with that
	field's blank value and everything else as it was. That is the whole recipe:
	a blank value that means "nothing yet", a type check on the way in, a line in
	`serialise`. Both run inside the UpdateAsync, so an error in either writes
	nothing, and the player gets a blank profile for the evening instead: a check
	left out is not a small thing.

	A server still on an older build writes only the fields it knows, so the new
	ones are gone the next time it saves that player. Nothing older is touched.
	For `smith` that would be paid for: every level again, as often as somebody
	goes back and forth between two builds, and all they bought gone. So it has a
	second copy under a key of its own (spareKeyFor), which such a server has
	never heard of, and a profile that comes back without it is given that one.
	And from alpha 75 on what this build does not know at the bench is carried
	along unread, so the same does not begin anew with the next part or gun.

	`looks`, `badges` and `history` have their second copy inside that one: at the
	bench, under the name of a gun there is not (KEEPSAKES). Beside `smith` in the
	spare it would not have lasted a minute, because a server of alpha 75 to 79
	writes the spare anew with the bench alone in it. But a gun it does not know it
	carries along unread, in the profile and in the spare, so a whole evening there
	costs a player nothing of theirs. One from before the bench drops all of it, and
	the spare has it. Neither needs a request more than there was. And the copy is
	written for ever once there has been one, empty or not: with it gone, a card
	that was taken off could come back out of an old spare.

	So A NEW FIELD THAT COSTS SOMETHING GOES INTO keepsakesOf AND migrateKeepsakes
	as well as into `serialise`. What this build does not know in there is carried
	along too (`later`), so it is safe with a server of this one from the first day.
	`season`, `seasons`, `sheets` and `told` do that in streetOf and migrateStreet.

	── A GUN THAT IS NOT THERE TODAY ────────────────────────────────────────────
	Five guns are only in the game while their file is in the place (Util/NewGuns).
	With it gone nobody sees that somebody owns one, and nothing of theirs is lost by
	that: what they bought, what they killed with it, the loadout it is in and the
	pin on it wait in `arms`, and are written into the record under their own names
	as if nothing had happened. Until then the slot holds what a new player has.

	A server of a build before them drops an id it has never heard of from `owned`,
	`weaponKills`, `goal` and the loadouts, and writes that. So all of it lies in the
	second copy as well (armsOf), under `arms`, which such a server carries along
	unread. A loadout comes back only if the slot still holds what that server had to
	put there instead: whoever has chosen something else there has chosen it.

	THE TWO WEAPONS OUT OF A GAME PASS HAVE A COPY OF THEIR OWN, `arms7`, written the
	same way. A server of the build that brought the five knows `arms`, reads it, and
	writes it again with nothing in it but the five. What it does not know at all it
	carries along. A build that brings more guns gives them the next name.

	── A SEASON THIS BUILD DOES NOT KNOW ────────────────────────────────────────
	While servers are being replaced, one that still runs the last season is given a
	profile that is in the next one already. Counting on in it, or starting its own
	over the top of it, would cost somebody their street. So a season with another id
	is put aside whole, under that id (`seasons`), and is taken up again by the build
	that knows it. Nothing in there is ever thrown away.

	But builds before the lock's life was cut to LOCK_TTL refreshed a quiet
	player's lock less often than that, so somebody who goes straight from one of
	their servers into one of this build's can lose the last minute they played
	there. Both are why every server is restarted after a publish.

	── THE DAY BETA GOES OUT ────────────────────────────────────────────────────
	Whoever played before Beta has ALPHA SURVIVOR and the card ALPHA, and nobody else
	ever will. From alpha 80a on the badge was written down on the first join. But
	whoever was last here before that has a profile and no badge, and after a month of
	Beta that is just what a new player's looks like. The two can be told apart at one
	moment only: the first time a server of Beta (BetaConfig.Out) reads the profile. So
	it decides then, and writes the answer down as `beta`:

	    "New"    there was no profile. A new player, who gets nothing else, ever
	    "Empty"  there was one, and nothing in it: somebody who came in once and left
	             again without having done a thing. Nothing either, and a word of its own,
	             so that a later build can still think better of it
	    "Had"    the badge was there already
	    "Gave"   somebody has done something with it and had no badge: they have it now

	THE MARK AND THE BADGE ARE ONE WRITE, the one that takes the lock (acquire). Given a
	moment later in memory the badge could be lost with the server, and the mark would
	say for ever that all is well. For the same reason nothing is decided for a profile
	that could not be read: it has neither, and is asked at its next load.

	Where there is a mark nothing is ever decided again, whatever it says. It lies in the
	second copy as well, because a server of an older build drops a field it does not
	know, and a new player who has been to one would come back as an old one. With the
	switch off no mark is ever written; one that is there is carried along. Nor is one
	written in Studio, which has the real store: whoever tries the switch out there
	decides about nobody.

	── WHY THE LEVEL IS NOT A FIELD ─────────────────────────────────────────────
	It would be a second copy of something `xp` already says, and the only thing
	two copies of a number can do that one cannot is disagree. Every reader calls
	ProgressionConfig.resolve, so the bar on a client and the level on the server
	are the same arithmetic on the same input. A stored level is also the field an
	exploit or a bad migration would want to write.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local CodeConfig = require(Shared.Config.CodeConfig)
local PassConfig = require(Shared.Config.PassConfig)
local AbilityConfig = require(Shared.Config.AbilityConfig)
local BetaConfig = require(Shared.Config.BetaConfig)
local LeaderboardConfig = require(Shared.Config.LeaderboardConfig)
local LoadoutConfig = require(Shared.Config.LoadoutConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local GameConfig = require(Shared.Config.GameConfig)
local GunBuild = require(Shared.Util.GunBuild)
local GunName = require(Shared.Util.GunName)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local NewGuns = require(Shared.Util.NewGuns)
local BadgeConfig = require(Shared.Config.BadgeConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local LookConfig = require(Shared.Config.LookConfig)
local MapConfig = require(Shared.Config.MapConfig)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local SheetConfig = require(Shared.Config.SheetConfig)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local PA = Attributes.Player

--[[ Bumped only when the stored SHAPE changes in a way `migrate` has to know
     about. Renaming a weapon does not need it; moving `owned` from a list to a
     set would. ]]
local PROFILE_VERSION = 1

-- Written with `smith` since every paint and charm is bought (migrateSmith). What was saved before has none.
local SMITH_TERMS = 2

--[[ What came with a gun's level for nothing up to alpha 76. A server of that build takes these out of what
     somebody owns, bought or not. So each is saved a second time under a name such a server does not know,
     which it carries along unread (`TWICE` before the id), and a load here takes either. ]]
local ONCE_FREE = table.freeze({ "Bone", "DogTags", "Wally", "Tiger", "GoldWally", "Gold" })
local TWICE = "Bought"

--[[ The store name carries the version too. If a migration is ever too complex
     to do in `migrate`, a new store is the escape hatch that leaves every old
     profile intact and readable. ]]
local STORE_NAME = "FL_Profiles_v1"
local KEY_PREFIX = "player_"
--[[ The second copy of a profile's `smith`, { at, smith }, in the same store. Read only when a profile has
     none. See ADDING A FIELD. ]]
local SPARE_PREFIX = "smith_"
--[[ Where the second copy of `looks`, `badges` and `history` lies among the guns of the bench. No gun may ever
     be called this, and the name never changes. See ADDING A FIELD. ]]
local KEEPSAKES = "Keepsakes"

-- So many rounds are remembered.
local HISTORY_ROWS = 8

--[[
	How long a lock is trusted after its last refresh.

	Longer than AUTOSAVE_INTERVAL by a wide margin, because the cost of the two
	being close is a server stealing a lock from a healthy server that was merely
	slow. Three missed autosaves is not slowness, it is a server that is gone.

	And short enough to wait out, because a server that crashes never gives its
	locks back. This was five minutes against a loader that gave up after thirty
	seconds, so everybody on a server that went down came back to a blank profile
	that saved nothing for the rest of the evening. Two writes a minute for each
	player is far inside what Roblox allows.
]]
local AUTOSAVE_INTERVAL = 30
local LOCK_TTL = 90

--[[ How many times a load or a save is retried before giving up, and how long
     the wait grows between attempts. DataStore failures are overwhelmingly
     transient — a throttle, a brief outage — and a profile that gave up after
     one attempt would degrade a lot of sessions that did not need to be. (The
     last write of a session goes on for longer: see saveProfile.) ]]
local MAX_ATTEMPTS = 5
local RETRY_BASE = 1.5

--[[ A load that takes longer than this hands the player a degraded profile
     rather than leaving them staring at a shop that will not open. They can
     still play; nothing will be written. As long as a held lock is waited for
     (LOCK_WAIT). It was 30 seconds, and a store that did not answer for one
     minute cost everybody who joined in it whatever they earned in that whole
     visit: a blank profile is never tried again. Nobody waits for it to play:
     a body does not need a profile, and the guns are handed out again when it
     comes. ]]
local LOAD_TIMEOUT = 100

--[[ Unless the store is answering and the answer is "locked". Then the real
     profile is there and will be free, and it is waited for, a little past the
     longest a dead server's lock can last. ]]
local LOCK_WAIT = LOCK_TTL + 10

--[[ How often one client may ask for its profile. A booting client asks once;
     anything faster than this is not a booting client. ]]
local REQUEST_COOLDOWN = 1.0

local ProfileService = {}

--[[ (player: Player, profile: Profile) — fired once per player, after their
     profile is in memory and their attributes are published. Anything that
     needs to know what a player owns waits on this rather than polling. ]]
ProfileService.loaded = Signal.new()

--[[ (player: Player, profile: Profile) — after anything changed. The one place
     the client is re-synced from. ]]
ProfileService.changed = Signal.new()

--[[
	(player: Player, grantedId: string) — this profile's unlock set just got
	bigger, by something it wrote down itself rather than something Roblox sold.

	Named for the EFFECT rather than the cause, because there are two causes and
	one effect. A code can hand over a pass (the pack, as PassConfig ids) or a
	single weapon (the birthday RPG, as a WeaponConfig id), and `grantedId` is
	whichever it was. Nothing should branch on it: the only thing a listener can
	usefully do is re-read the unlock set, which is now correct either way.

	The twin of PassService.unlocked, and it exists for the same reason: a player
	whose entitlement grows while they are standing in the lobby is still holding
	whatever they spawned with until something re-arms them.

	Two signals rather than one because the two ROADS are genuinely different
	facts from different places — Roblox answering a web call, and this profile
	reading something it stored — and neither service should have to know the
	other exists. LoadoutService listens to both and does the same thing with
	each.

	Fired only on a transition. grantPass and grantWeapon both refuse something
	already held, so redeeming the same code twice announces nothing.
]]
ProfileService.unlocked = Signal.new()

--[[ (player: Player) — they are leaving the server, and this is the last moment something can still go into
     their profile: it is let go of and written as soon as every handler has returned. A handler of
     PlayerRemoving is too late, or not, by the order Roblox calls them in. None may wait for anything. ]]
ProfileService.leaving = Signal.new()

--[[ One gun of the workbench: how far it has come, what is on it and what it is called. `name` is what
     its owner typed, cleaned and NOT filtered: nobody else may be shown it (see gunTags). ]]
export type Gun = {
	xp: number,
	parts: { [string]: string }?,
	paint: string?,
	charm: string?,
	name: string?,
}

export type Smith = {
	owned: { [string]: boolean },
	guns: { [string]: Gun },
	terms: number,
}

-- What is worn: a card and a color by id, and the pinned badges with commas between them. Nil is none.
export type Worn = {
	Card: string?,
	Color: string?,
	Badges: string?,
}

-- One round as it is remembered. `difficulty` is nil in the modes that have none, and `when` is os.time().
export type HistoryRow = {
	mode: string,
	map: string,
	difficulty: string?,
	wave: number,
	won: boolean,
	kills: number,
	revives: number,
	when: number,
}

-- Where somebody is on THE STREET. `taken` and `bought` hold a bit for every lamp (SeasonConfig.has).
export type Season = {
	id: string,
	watts: number,
	taken: number,
	bought: number,
	day: number,
}

-- What belongs to guns that are not in the game just now. See A GUN THAT IS NOT THERE TODAY.
export type Arms = {
	owned: { [string]: boolean },
	kills: { [string]: number },
	-- By loadout and by slot: the gun that is wanted there, whatever is in its place.
	wishes: { [number]: { [string]: string } },
	goal: string,
}

export type Profile = {
	version: number,
	dollars: number,
	owned: { [string]: boolean },
	loadouts: { LoadoutConfig.Loadout },
	loadoutNames: { string },
	active: number,
	--[[ Permanent abilities: what is unlocked, and what is equipped. A SEPARATE
	     set from `owned` on purpose — that one is validated against
	     EconomyConfig on load and drops anything it does not recognise, so an
	     ability id stored there would be deleted on the next join. Two
	     catalogues, two sets, one save. ]]
	abilities: { [string]: boolean },
	abilitySlots: { string },
	xp: number,
	scrip: number,
	--[[ Today's quest progress, keyed by quest id, and the day number it belongs
	     to. Kept together because one without the other is a set of counters
	     with no way to know whether they are stale. See ProgressionService,
	     which rolls the day on load. ]]
	quests: { [string]: number },
	questDay: number,
	-- And this week's, with the week number they belong to: the same two, one step slower.
	weekly: { [string]: number },
	questWeek: number,
	--[[ The login streak, and the day number it was last claimed on. Two fields
	     and no third: whether there is something to claim RIGHT NOW is derived
	     from these plus today — see ProgressionConfig.loginStateFor. A stored
	     "pending" flag would be a third thing to keep in step with a clock, and
	     the one that goes stale is always the one that was written down. ]]
	loginStreak: number,
	loginClaimedDay: number,
	--[[ Everything this account has done since it started playing, which is what
	     the global boards rank. Separate from StatsService's per-round counters
	     and from the per-SESSION leaderstats beside them: three tallies of the
	     same events, at three different lifetimes, and the boards need the only
	     one of the three that survives a rejoin.

	     The shape is LeaderboardConfig.blankLifetime rather than a literal here,
	     so a board can never name a field this table does not have. ]]
	lifetime: { [string]: number },
	--[[ Kills by weapon id. ONE table, for two questions: which gun they reach for
	     most, and how far along each class of weapon they are. The class counts
	     are added up from it whenever they are asked for (recordOf), so there is
	     no second tally of the same kills to disagree with this one. ]]
	weaponKills: { [string]: number },
	passTier: number,
	--[[ Codes this account has already redeemed, and what redeeming them handed
	     over. Both persist — see unlockedSet for why passGrants is the one thing
	     about a pass this game may write down. ]]
	redeemed: { [string]: boolean },
	passGrants: { [string]: boolean },
	--[[
		Weapons a CODE handed over, by weapon id.

		A fourth set rather than a fourth use of `owned`, and the reason is one
		line of deserialise: `owned` is filtered against EconomyConfig at load,
		because an id that left the catalogue is a weapon that was removed. A code
		weapon has no catalogue row and never will — so writing one into `owned`
		would look correct, save correctly, and be silently dropped on the very
		next join. The gift would last exactly one session.

		Filtered against WeaponConfig instead, which is the right question for a
		thing that is not for sale: does this weapon still exist.
	]]
	codeWeapons: { [string]: boolean },
	callsign: string,
	accent: string,
	--[[ The one Dollar item this player is saving for, or "". A preference, not
	     an unlock: never written for an owner, cleared when the item is bought,
	     dropped on load once it is owned or no longer for sale. ]]
	goal: string,
	-- Whether EconomyConfig.TourPay has been given. It is given once (payTour).
	tourPaid: boolean,
	--[[ Everything of the workbench (Config/GunsmithConfig). A set and a table of its own for the reason
	     `abilities` has one: `owned` keeps nothing the shop does not sell, and a loadout nothing but
	     its five keys, so a part put into either would be paid for and gone on the next join. By gun
	     and not by loadout: it is one gun that lies on the bench, whichever kits it is in. ]]
	smith: Smith,
	--[[ Guns of the bench that this build has never heard of, as they were stored: a later one sells them,
	     and somebody has been there. Written back as they are, and nothing else is done with them. ]]
	smithLater: { [string]: any },
	arms: Arms,
	-- What was bought of LookConfig, and what is worn, bought or earned.
	looks: { owned: { [string]: boolean }, worn: Worn },
	badges: { [string]: boolean },
	history: { HistoryRow },
	-- Always the season of this build: seasonNow is what asks for it.
	season: Season,
	sheets: { [string]: { [string]: boolean } },
	told: { day: number, count: number },
	-- What a server of Beta found here first. Nil until one has read it. See THE DAY BETA GOES OUT.
	beta: string?,
	--[[ Not persisted. True when this very load has given them ALPHA SURVIVOR, which BadgeService still has to
	     tell them. ]]
	survivedAlpha: boolean?,
	--[[ What a later build has put beside those three and this one has never heard of: looks and badges by id,
	     what is worn of them by kind, and whole fields by name. Seasons of other builds by id, later ones and
	     earlier ones, and stamps by map. Written back as it is. ]]
	later: {
		owned: { [string]: boolean },
		worn: { [string]: any },
		badges: { [string]: boolean },
		fields: { [string]: any },
		seasons: { [string]: any },
		sheets: { [string]: { [string]: boolean } },
	},
	-- Whether any of it has ever been in this profile: then the second copy is written for good (KEEPSAKES).
	keeps: boolean,
	--[[ Not persisted. The names of its guns as Roblox lets others read them, asked for anew every time
	     a profile is loaded (GunsmithService). A gun that has a name and is not in here has not been
	     answered for yet, or has been answered with no. ]]
	gunTags: { [string]: string },
	--[[ Not persisted. In Studio, while the bench is being tried out with money and levels nobody earned
	     (TestSwitches, "Smith"), or THE STREET with watts nobody earned ("Season"): the whole profile as it
	     really was, in the shape it is stored in, which is what is saved and what comes back; and the names of
	     its guns, which are not in there. `bench` is that it is the first of the two, or both. ]]
	lent: { record: any, gunTags: { [string]: string }, bench: boolean }?,
	--[[ Not persisted. True when this profile could not be read and must never
	     be written — see THE ONE RULE. ]]
	degraded: boolean,
	--[[ Not persisted. Set by anything that changes the profile; cleared by a
	     successful save, so a quiet session costs no DataStore writes at all. ]]
	dirty: boolean,
	--[[ Not persisted. How many changes this session has made, so a save can tell
	     whether anything moved while it was on its way. See saveProfile. ]]
	changes: number,
	-- Not persisted. Which of those the second copy of `smith` is as new as. Nil before the first.
	spared: number?,
	--[[ Not persisted. The token acquire stamped into the stored lock. Every
	     write checks the lock still carries it, which is what makes "this
	     session may write" a fact rather than a guess. See saveProfile. ]]
	session: string?,
	--[[ Not persisted. Set the moment a release begins. A release is final: no
	     later write from this session may land after it. ]]
	released: boolean?,
}

local serviceTrove = Trove.new()
local profiles: { [Player]: Profile } = {}

--[[ Players whose load is still in flight. A second load for the same player —
     a rejoin inside one server's lifetime — must not race the first. ]]
local loading: { [Player]: boolean } = {}

--[[ When each player's next save is due, as os.clock(). Held outside the
     profile because it is scheduling rather than state, and a profile is a
     thing that gets serialised. ]]
local dueAt: { [Player]: number } = {}

local store: DataStore? = nil
local storeAvailable = false

--[[ This server's identity for the lock. JobId is empty in Studio, where there
     is only ever one server, so a constant is both correct and obvious in a
     stored profile somebody is inspecting by hand. ]]
local STUDIO_ID = "studio"
local JOB_ID = if game.JobId ~= "" then game.JobId else STUDIO_ID

--[[
	Loads and releases still on their way to or from the store, which the
	shutdown waits for (see start).

	Neither shows in `profiles`. A player who leaves is taken out of it before
	their last write has landed, and one who leaves while loading was never in it
	while the write that took their lock is already flying. The last player out
	is what closes a server, so with only `profiles` to look at, the shutdown of
	an ordinary server found nobody, returned at once, and could end the server
	under that write. The lock then stayed for LOCK_TTL, and the next server that
	player joined, straight after a party's START as often as not, gave up on it
	and handed them a blank profile that never saves.
]]
local inFlight = 0

--[[
	One account has one session on a server, and it is its newest Player's.

	Somebody whose connection dropped is often back on this same server while the
	last write of their old session is still on its way, or while that session is
	still loading, or before Roblox has taken their old Player out at all. A lock
	of this server's own is always free to take (lockIsFree), so nothing else would
	make the new session wait. It would begin from a copy up to AUTOSAVE_INTERVAL
	old while the newer one was refused; or have its own lock taken by the load of
	a Player who has gone, and save nothing for the rest of the evening.

	`latest` is that newest Player, and `unfinished` counts the loads and the last
	writes of the account that have yet to end, both by UserId. See endOthers.
]]
local latest: { [number]: Player } = {}
local unfinished: { [number]: number } = {}

local function begun(id: number)
	unfinished[id] = (unfinished[id] or 0) + 1
end

local function ended(id: number)
	local left = (unfinished[id] or 1) - 1
	unfinished[id] = if left > 0 then left else nil
end

local function keyFor(player: Player): string
	return KEY_PREFIX .. tostring(player.UserId)
end

local function spareKeyFor(player: Player): string
	return SPARE_PREFIX .. tostring(player.UserId)
end

local warned: { [string]: boolean } = {}
local function warnOnce(tag: string, message: string)
	if warned[tag] then
		return
	end
	warned[tag] = true
	warn("[ProfileService] " .. message)
end

-- ── the shape ───────────────────────────────────────────────────────────────

local function deepCopy(value: any): any
	if typeof(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value do
		copy[key] = deepCopy(inner)
	end
	return copy
end

local function blankSeason(id: string): Season
	return { id = id, watts = 0, taken = 0, bought = 0, day = 0 }
end

local function blankProfile(): Profile
	return {
		version = PROFILE_VERSION,
		dollars = EconomyConfig.StartingDollars,
		owned = EconomyConfig.defaultOwned(),
		loadouts = LoadoutConfig.sanitiseAll(nil, nil),
		loadoutNames = LoadoutConfig.sanitiseNames(nil),
		active = 1,
		abilities = AbilityConfig.defaultOwned(),
		abilitySlots = AbilityConfig.sanitiseSlots(nil, nil),
		xp = 0,
		scrip = 0,
		quests = {},
		questDay = 0,
		weekly = {},
		questWeek = 0,
		--[[ Zero, which loginStateFor reads as "never claimed" and answers with
		     day one pending. A new account's first session pays immediately,
		     which is the correct first impression of a streak. ]]
		loginStreak = 0,
		loginClaimedDay = 0,
		lifetime = LeaderboardConfig.blankLifetime(),
		weaponKills = {},
		passTier = 0,
		--[[ Codes already redeemed, so one cannot be claimed twice, and the
		     entitlements a code handed over. Both persist; see unlockedSet for
		     why passGrants is the one thing about a pass that this game is
		     allowed to write down. ]]
		redeemed = {},
		passGrants = {},
		codeWeapons = {},
		callsign = "",
		accent = "",
		goal = "",
		tourPaid = false,
		smith = { owned = {}, guns = {}, terms = SMITH_TERMS },
		smithLater = {},
		arms = { owned = {}, kills = {}, wishes = {}, goal = "" },
		looks = { owned = {}, worn = {} },
		badges = {},
		history = {},
		season = blankSeason(SeasonConfig.Id),
		sheets = {},
		told = { day = 0, count = 0 },
		later = { owned = {}, worn = {}, badges = {}, fields = {}, seasons = {}, sheets = {} },
		keeps = false,
		gunTags = {},
		degraded = false,
		dirty = false,
		changes = 0,
	}
end

--[[ Far enough out that no real clock reaches it, near enough that a corrupted
     value is obviously corrupt: day 4,000,000 is the year 12,920. The week
     number shares it, and is a seventh of the day's. ]]
local MAX_QUEST_DAY = 4_000_000

--[[ A number out of a DataStore, made safe. Not paranoia about players — they
     cannot write here — but about what an older version of this game wrote, and
     about the one value JSON can hold that arithmetic cannot survive: NaN, which
     compares false against itself and poisons every clamp downstream. ]]
local function storedNumber(value: any, ceiling: number): number
	if typeof(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, ceiling)
end

--[[
	Whatever came out of the DataStore, turned into something this game can use.

	Everything is checked rather than trusted, and not because a player can write
	here — they cannot. A stored profile is old code's output: it was written by
	a version of this game that may have had different weapons, a different
	starting balance, and a different idea of how many loadouts there are.

	The free weapons are re-granted on every load rather than only at creation.
	If a weapon's price is ever dropped to zero, everybody gets it immediately,
	and a profile saved before that weapon existed is not permanently missing it.
]]
--[[
	Re-derives the cached equipped-ability pair from the active loadout.

	`abilitySlots` is no longer the storage — the active loadout is — but it is
	still what goes down the profile sync and into the save, because the ability
	panel and every client that reads the payload already speak that shape. So it
	is a MIRROR, and every path that can change which abilities are equipped has
	to refresh it: equipping one, editing a loadout, and switching between them.

	Kept rather than computed at the two payload sites so there is one place that
	can be wrong instead of several, and so the saved profile carries a pair that
	an older client — or a rollback — can still read.
]]
local function syncAbilityMirror(profile: Profile)
	profile.abilitySlots =
		LoadoutConfig.abilitiesOf(profile.loadouts[LoadoutConfig.clampIndex(profile.active)])
end

local function classOf(weaponId: string): string?
	-- (Known, and not only in: what somebody has done with a gun does not go with it.)
	local definition = WeaponConfig.known(weaponId)
	return if definition then definition.class else nil
end

-- The kills by gun, those with one that is not there today as well.
local function killsOf(profile: Profile): { [string]: number }
	if not next(profile.arms.kills) then
		return profile.weaponKills
	end
	local all = table.clone(profile.weaponKills)
	for weaponId, kills in profile.arms.kills do
		all[weaponId] = kills
	end
	return all
end

--[[ The service record: the lifetime row and the kills by class of weapon, in
     one new table. What every title, mark and best is read from, here and on
     the client. ]]
local function recordOf(profile: Profile): { [string]: number }
	return RecordConfig.recordOf(profile.lifetime, killsOf(profile), classOf)
end

--[[ The gun with the most kills, and how many. "" and 0 before there are any. A
     tie goes to the id that sorts first, so it cannot flicker between two. ]]
local function favouriteOf(profile: Profile): (string, number)
	local favourite, most = "", 0
	for weaponId, kills in profile.weaponKills do
		if kills > most or (kills == most and weaponId < favourite) then
			favourite, most = weaponId, kills
		end
	end
	return favourite, most
end

--[[ Whether `id` may be pinned on this profile: a priced, for-sale Dollar item it
     does not own yet. Shared by migrate and setGoal, so a pin the server accepts
     is a pin the next load keeps. ]]
local function goalAllowed(profile: Profile, id: string): boolean
	local entry = EconomyConfig.get(id)
	if entry then
		return entry.price > 0
			and not entry.soon
			and entry.category ~= EconomyConfig.PassCategory
			and not profile.owned[id]
	end
	local ability = AbilityConfig.get(id)
	return ability ~= nil and not ability.codeOnly and ability.price > 0 and not profile.abilities[id]
end

-- Whether it can be the id of anything, known or not: longer than this none has ever been.
local LONGEST_ID = 24
local function isId(id: any): boolean
	return typeof(id) == "string" and #id <= LONGEST_ID
end

--[[
	The workbench's part of a profile, out of the store.

	Shape, and what there is on the bench: what is on a gun has to go there, and a thing without a price
	is nobody's. What has a name this build does not know is kept, for a later one sells it, and no
	question about the bench finds it: every one of them asks GunsmithConfig first. Not whether it is owned or the gun has the level for it, on purpose, and not
	whether the gun is anybody's: that is asked when a gun is handed out (buildOf), so a price list that
	changes takes nothing off a gun for good, and a pass that has not been answered for yet costs nobody
	the work they put into its gun.

	A gun nobody has used since guns have levels begins with what it was used for before: so much for
	every kill `weaponKills` has for it. The Scrip of the levels it starts with is paid in the same
	breath, and once, because the next time this runs the gun has an xp of its own. Both are in one
	write (acquire), so there is no saving in between that could have the one and not the other.

	Up to alpha 76 six paints and charms came with a gun's level for nothing, and the owner of the game had
	every one there is. Now each of them is bought. Whoever had one on a gun when that changed has it, on
	that gun and on the shelf: a price that is new takes nothing off a gun. `terms` says that this has been
	asked, so it is asked once. A server of alpha 76 leaves it out when it saves, so after a visit there it is
	asked again: what was put on a gun there stays on it as well.

	Takes a profile whose `weaponKills` and `scrip` have been read.
]]
local function migrateSmith(stored: any, profile: Profile)
	local mended = stored ~= nil and typeof(stored) ~= "table"
	local owned = if typeof(stored) == "table" then stored.owned else nil
	if typeof(owned) == "table" then
		for id, value in owned do
			local definition = GunsmithConfig.item(id)
			if value == true and isId(id) and (not definition or definition.price > 0) then
				profile.smith.owned[id] = true
			end
		end
		for _, id in ONCE_FREE do
			if owned[TWICE .. id] == true then
				profile.smith.owned[id] = true
				profile.smith.owned[TWICE .. id] = nil
			end
		end
	end

	local ceiling = GunsmithConfig.xpFor(GunsmithConfig.MaxLevel)
	local terms = if typeof(stored) == "table" then stored.terms else nil
	local handedOver = typeof(terms) ~= "number" or terms < SMITH_TERMS
	local guns = if typeof(stored) == "table" and typeof(stored.guns) == "table" then stored.guns else {}
	for weaponId, raw in guns do
		if
			isId(weaponId)
			and weaponId ~= KEEPSAKES
			and typeof(raw) == "table"
			and not GunsmithConfig.takes(weaponId)
		then
			profile.smithLater[weaponId] = raw
		end
	end
	for weaponId in GunsmithConfig.guns() do
		local raw = guns[weaponId]
		local entry: any = if typeof(raw) == "table" then raw else {}
		local before = (profile.weaponKills[weaponId] or 0) * GunsmithConfig.Xp.Before
		if raw == nil and before <= 0 then
			continue
		end
		local xp = if typeof(entry.xp) == "number"
			then storedNumber(entry.xp, ceiling)
			else math.min(before, ceiling)
		local build = GunBuild.sanitise(weaponId, entry)
		local name = GunName.clean(entry.name)
		profile.smith.guns[weaponId] = {
			xp = xp,
			parts = build.parts,
			paint = build.paint,
			charm = build.charm,
			name = if name ~= "" then name else nil,
		}
		-- Not for something that was there and could not be read: it may have been paid for already.
		if raw == nil and not mended then
			local scrip = GunsmithConfig.scripUpTo((GunsmithConfig.levelFor(xp)))
			profile.scrip = math.min(profile.scrip + scrip, ProgressionConfig.MaxScrip)
		end
		if raw ~= nil and handedOver then
			if build.paint then
				profile.smith.owned[build.paint] = true
			end
			if build.charm then
				profile.smith.owned[build.charm] = true
			end
		end
	end
end

-- ── name cards, colors, badges and the last rounds ──────────────────────────

--[[ As isId, for these. More room than any has today: an id of a later build that is dropped for its length
     would be something a player has paid for. ]]
local LONGEST_LOOK = 48
local function isLookId(id: any): boolean
	return typeof(id) == "string" and id ~= "" and #id <= LONGEST_LOOK
end

-- No line of pinned badges is longer (BadgeConfig.split reads no more either).
local LONGEST_WORN = 200

--[[ Whether this profile has that card or color: bought, or earned by its lifetime record, which is asked every
     time. The owner of the game has every one, and nothing is written down for it. ]]
local function hasLook(profile: Profile, look: LookConfig.Look, isOwner: boolean?): boolean
	-- Whoever Beta has seen as new has no card of Alpha's, on a server of the last Alpha that still runs either.
	if isOwner ~= true and profile.beta ~= nil and look.earn and look.earn.stat == "Alpha" then
		return profile.badges.AlphaSurvivor == true
	end
	return isOwner == true
		or profile.looks.owned[look.id] == true
		or LookConfig.isEarned(look, profile.lifetime, profile.badges)
end

-- Whether `id` is a name of LookConfig that is theirs, to be worn in the callsign's place.
local function hasName(profile: Profile, id: string, isOwner: boolean?): boolean
	local look = LookConfig.get(id)
	return look ~= nil and look.kind == "Callsign" and hasLook(profile, look, isOwner)
end

-- The pinned badges of `ids` that have been earned, as one line, and "" for none.
local function earnedOf(profile: Profile, ids: any): string
	local kept = {}
	for _, id in BadgeConfig.split(ids) do
		if profile.badges[id] then
			table.insert(kept, id)
		end
	end
	return table.concat(kept, ",")
end

--[[ One row of the history, checked, as a new table, or nil for one that cannot be shown: a mode or a map this
     build does not have. Out of the store and out of the game by the same way, so nothing that DataStores
     cannot hold, NaN above all, ever gets as far as a write: that would be a profile which cannot be saved. ]]
local function historyRow(raw: any): HistoryRow?
	if
		typeof(raw) ~= "table"
		or typeof(raw.mode) ~= "string"
		or not GameModeConfig.Modes[raw.mode]
		or typeof(raw.map) ~= "string"
		or not MapConfig.get(raw.map)
	then
		return nil
	end
	local hardness = if HardnessConfig.Modes[raw.mode] then HardnessConfig.get(raw.difficulty) else nil
	return {
		mode = raw.mode,
		map = raw.map,
		difficulty = if hardness then hardness.id else nil,
		wave = storedNumber(raw.wave, 999),
		won = raw.won == true,
		kills = storedNumber(raw.kills, LeaderboardConfig.MaxValue),
		revives = storedNumber(raw.revives, LeaderboardConfig.MaxValue),
		-- Nothing has been played tomorrow, whatever was stored.
		when = storedNumber(raw.when, os.time()),
	}
end

-- ── THE LONG NIGHT and the mission sheets ───────────────────────────────────

-- More than every lamp there will ever be takes. What is in a profile past it is no number anybody has earned.
local MAX_WATTS = 99_999
-- All the bits a number of SeasonConfig.has can hold.
local MAX_BITS = 0xFFFFFFFF
local MAX_TOLD = 9_999

local function seasonRow(id: string, raw: any): Season
	return {
		id = id,
		watts = storedNumber(raw.watts, MAX_WATTS),
		taken = storedNumber(raw.taken, MAX_BITS),
		bought = storedNumber(raw.bought, MAX_BITS),
		day = storedNumber(raw.day, MAX_QUEST_DAY),
	}
end

--[[ The season this build plays, which is the one everything below reads and writes. The id is asked every time and
     not only at a load, because a test may turn it. ]]
local function seasonNow(profile: Profile): Season
	local season = profile.season
	local id = SeasonConfig.Id
	if season.id ~= id then
		local aside = profile.later.seasons
		if season.watts > 0 or season.taken ~= 0 or season.bought ~= 0 or season.day ~= 0 then
			aside[season.id] = season
		end
		season = if typeof(aside[id]) == "table" then seasonRow(id, aside[id]) else blankSeason(id)
		aside[id] = nil
		profile.season = season
	end
	return season
end

--[[
	`season`, `seasons`, `sheets` and `told` out of the store: each from its own field, or from the second copy where
	that is missing or cannot be read, as migrateKeepsakes does it, which calls this.
]]
local function migrateStreet(stored: any, copy: any, profile: Profile)
	local later = profile.later
	local function field(name: string, usable: (any) -> boolean): any
		for _, from in { stored, copy } do
			local value = from[name]
			if typeof(value) == "table" and usable(value) then
				return value
			end
		end
		return {}
	end
	local function anything(value: any): boolean
		return next(value) ~= nil
	end

	for id, raw in field("seasons", anything) do
		if isLookId(id) and typeof(raw) == "table" then
			later.seasons[id] = raw
		end
	end
	local season = field("season", function(value)
		return isLookId(value.id)
	end)
	if season.id == SeasonConfig.Id then
		profile.season = seasonRow(season.id, season)
		later.seasons[season.id] = nil
	else
		if season.id then
			later.seasons[season.id] = season
		end
		local own = later.seasons[SeasonConfig.Id]
		if own then
			profile.season = seasonRow(SeasonConfig.Id, own)
			later.seasons[SeasonConfig.Id] = nil
		end
	end

	for map, stamps in field("sheets", anything) do
		if not isLookId(map) or typeof(stamps) ~= "table" then
			continue
		end
		for id, value in stamps do
			if value == true and isLookId(id) then
				local into = if SheetConfig.isMap(map) and SheetConfig.get(id)
					then profile.sheets
					else later.sheets
				into[map] = into[map] or {}
				into[map][id] = true
			end
		end
	end

	local told = field("told", anything)
	profile.told = { day = storedNumber(told.day, MAX_QUEST_DAY), count = storedNumber(told.count, MAX_TOLD) }
end

--[[ The four of them as they are stored, each nil while there is nothing in it, and new tables on every call, for
     keepsakesOf's reason. With no season and no stamp a profile is written as it was before there were any. ]]
local function streetOf(profile: Profile): (any, any, any, any)
	local season = seasonNow(profile)
	local seasons = {}
	for id, raw in profile.later.seasons do
		seasons[id] = deepCopy(raw)
	end
	local sheets: { [string]: { [string]: boolean } } = {}
	for _, from in { profile.later.sheets, profile.sheets } do
		for map, stamps in from do
			sheets[map] = sheets[map] or {}
			for id in stamps do
				sheets[map][id] = true
			end
		end
	end
	return if season.watts > 0
			or season.taken ~= 0
			or season.bought ~= 0
			or season.day ~= 0
		then table.clone(season)
		else nil,
		if next(seasons) then seasons else nil,
		if next(sheets) then sheets else nil,
		if profile.told.count > 0 then table.clone(profile.told) else nil
end

-- ── the day Beta goes out ───────────────────────────────────────────────────

local ALPHA_BADGE = "AlphaSurvivor"
-- The words `beta` can be. What a later build writes there may be another: anything that is there is a mark.
local MARK = table.freeze({ New = "New", Empty = "Empty", Had = "Had", Gave = "Gave" })

-- Whether this is a server that decides about whoever comes in.
local function decides(arriving: boolean?): boolean
	return arriving == true and BetaConfig.Out and not RunService:IsStudio()
end

--[[ Whether whoever this profile belongs to has ever done anything here, by the record as it was stored, of any
     build there has been, and by its bench and second copy, wherever those came from. The first builds counted
     neither rounds nor kills: what is left of an evening on one of them is money that is not what everybody starts
     with, or what was bought with it. What a server writes for somebody who only stands there is no sign: the free
     guns, today's orders with nothing done, whose day it is. ]]
local function hasPlayed(stored: any, smith: any, copy: any): boolean
	local function some(value: any): boolean
		return typeof(value) == "number" and value > 0
	end
	local function has(value: any): boolean
		return typeof(value) == "table" and next(value) ~= nil
	end
	if typeof(stored.dollars) == "number" and stored.dollars ~= EconomyConfig.StartingDollars then
		return true
	end
	for _, name in { "xp", "scrip", "passTier", "loginStreak", "loginClaimedDay" } do
		if some(stored[name]) then
			return true
		end
	end
	for _, counted in { stored.lifetime, copy.counts, stored.weaponKills, stored.quests, stored.weekly } do
		for _, value in if typeof(counted) == "table" then counted else {} do
			if some(value) then
				return true
			end
		end
	end
	for _, name in { "redeemed", "passGrants", "codeWeapons" } do
		if has(stored[name]) then
			return true
		end
	end
	for _, name in { "looks", "badges", "history", "season", "seasons", "sheets", "arms", "arms7" } do
		if has(stored[name]) or has(copy[name]) then
			return true
		end
	end
	if typeof(smith) == "table" and has(smith.owned) then
		return true
	end
	for id in if typeof(smith) == "table" and typeof(smith.guns) == "table" then smith.guns else {} do
		-- The second copy lies among the guns, and is there for the badge alone as well.
		if id ~= KEEPSAKES then
			return true
		end
	end
	local free, freeAbilities = EconomyConfig.defaultOwned(), AbilityConfig.defaultOwned()
	for name, given in { owned = free, abilities = freeAbilities } do
		for id, value in if typeof(stored[name]) == "table" then stored[name] else {} do
			if value == true and not given[id] then
				return true
			end
		end
	end
	return stored.tourPaid == true
end

--[[ `beta` out of the store, from the record or from its second copy, whichever has one. And where there is none
     and this is a server of Beta reading the profile for a player who has just come in (`arriving`), the one
     decision there is. `badges` have been read by now, and what is worn has not. ]]
local function readMark(stored: any, smith: any, copy: any, profile: Profile, arriving: boolean?)
	for _, from in { stored, copy } do
		if from.beta ~= nil and profile.beta == nil then
			profile.beta = from.beta
		end
	end
	if profile.beta ~= nil or not decides(arriving) then
		return
	end
	-- In the copy only, where that is all an older server has left of it.
	if typeof(copy.badges) == "table" and copy.badges[ALPHA_BADGE] == true then
		profile.badges[ALPHA_BADGE] = true
	end
	if profile.badges[ALPHA_BADGE] then
		profile.beta = MARK.Had
	elseif hasPlayed(stored, smith, copy) then
		profile.badges[ALPHA_BADGE] = true
		profile.beta = MARK.Gave
		profile.survivedAlpha = true
	else
		profile.beta = MARK.Empty
	end
end

-- What of the second copy has a name of its own here. Everything else in it is a later build's.
local KEPT = table.freeze({
	looks = true,
	badges = true,
	history = true,
	season = true,
	seasons = true,
	sheets = true,
	told = true,
	counts = true,
	arms = true,
	arms7 = true,
	beta = true,
})

--[[
	`looks`, `badges` and `history` out of the store, and what migrateStreet reads.

	Each from its own field, and from the second copy (KEEPSAKES) where that is missing or cannot be read: then
	the last to save this player was a server that does not know it. `fromSpare` is that the bench, and the copy
	with it, came out of the spare, which can be older than the profile. A profile that has any of the three
	itself is then believed alone, or what has been taken off since would be back on.

	An id this build does not know goes to `later`. What is worn is kept only if it is had, asked anew at every
	load, so a card whose price has changed or whose record is not there any more is not worn for ever.

	Takes a profile whose `lifetime` has been read.
]]
local function migrateKeepsakes(
	stored: any,
	smith: any,
	fromSpare: boolean,
	profile: Profile,
	isOwner: boolean?,
	arriving: boolean?
)
	local copy: any = if typeof(smith) == "table" and typeof(smith.guns) == "table"
		then smith.guns[KEEPSAKES]
		else nil
	-- For readMark, which believes it out of an old spare as well: a mark is only ever set, and once.
	local anyCopy: any = if typeof(copy) == "table" then copy else {}
	local itself = false
	for name in KEPT do
		itself = itself or stored[name] ~= nil
	end
	if typeof(copy) ~= "table" or (fromSpare and itself) then
		copy = {}
	else
		profile.keeps = true
	end
	profile.keeps = profile.keeps or itself
	local function field(name: string): any
		local own = stored[name]
		local value = if typeof(own) == "table" then own else copy[name]
		return if typeof(value) == "table" then value else {}
	end
	local later = profile.later
	for name, value in copy do
		if isLookId(name) and not KEPT[name] then
			later.fields[name] = value
		end
	end
	migrateStreet(stored, copy, profile)

	--[[ The record's own field is a list an older build shortens to the counters it knows. What is missing in it
	     comes out of the copy, and a counter of a later build stays there. ]]
	local lifetime = if typeof(stored.lifetime) == "table" then stored.lifetime else {}
	local counts: { [string]: any } = {}
	for key, value in if typeof(copy.counts) == "table" then copy.counts else {} do
		if isLookId(key) and profile.lifetime[key] == nil then
			counts[key] = value
		elseif isLookId(key) and lifetime[key] == nil then
			profile.lifetime[key] = storedNumber(value, LeaderboardConfig.MaxValue)
		end
	end
	later.fields.counts = counts

	local badges = field("badges")
	for id, value in badges do
		if value == true and isLookId(id) then
			local into = if BadgeConfig.get(id) then profile.badges else later.badges
			into[id] = true
		end
	end
	readMark(stored, smith, anyCopy, profile, arriving)
	profile.keeps = profile.keeps or profile.beta ~= nil

	local looks = field("looks")
	for id, value in if typeof(looks.owned) == "table" then looks.owned else {} do
		if value == true and isLookId(id) then
			local look = LookConfig.get(id)
			if not look then
				later.owned[id] = true
			elseif not look.earn then
				profile.looks.owned[id] = true
			end
		end
	end
	local worn = if typeof(looks.worn) == "table" then looks.worn else {}
	for kind, value in worn do
		if kind == "Badges" then
			local ids = earnedOf(profile, value)
			profile.looks.worn.Badges = if ids ~= "" then ids else nil
			-- One of them is of a later build, which knows whether it is earned: the line as it was, until it is changed.
			if typeof(value) == "string" and #value <= LONGEST_WORN then
				for id in string.gmatch(value, "%w+") do
					if not BadgeConfig.get(id) then
						later.worn.Badges = value
					end
				end
			end
		elseif table.find(LookConfig.Kinds, kind) then
			local look = LookConfig.get(value)
			if look and look.kind == kind and hasLook(profile, look, isOwner) then
				(profile.looks.worn :: any)[kind] = value
			elseif not look and isLookId(value) then
				later.worn[kind] = value
			end
		elseif isLookId(kind) then
			later.worn[kind] = value
		end
	end

	-- In the order they lie there, which is the newest first. What is no list has nothing at 1.
	local rows = field("history")
	for index = 1, math.min(#rows, HISTORY_ROWS * 4) do
		local row = historyRow(rows[index])
		if row and #profile.history < HISTORY_ROWS then
			table.insert(profile.history, row)
		end
	end
end

--[[ `looks`, `badges` and `history` as they are stored, each nil while there is nothing in it. New tables on every
     call: they are written twice, and nobody has said that a DataStore takes one table in two places. ]]
local function keepsakesOf(profile: Profile): (any, any, any)
	local later = profile.later
	local owned: { [string]: boolean } = table.clone(later.owned)
	for id in profile.looks.owned do
		owned[id] = true
	end
	local worn: { [string]: any } = table.clone(profile.looks.worn) :: any
	for kind, value in later.worn do
		worn[kind] = value
	end
	local badges: { [string]: boolean } = table.clone(later.badges)
	for id in profile.badges do
		badges[id] = true
	end
	local history = {}
	for index, row in profile.history do
		history[index] = table.clone(row)
	end
	return if next(owned) or next(worn) then { owned = owned, worn = worn } else nil,
		if next(badges) then badges else nil,
		if #history > 0 then history else nil
end

-- ── guns that are not there today ───────────────────────────────────────────

-- Which copy speaks of which of them. (See the header: a copy a build knows, it writes anew with its own guns alone.)
local ARMS = table.freeze({ "arms", "arms7" })
local IN_SEVEN = table.freeze({
	Lamplighter = true,
	FourthOfJuly = true,
})
local function copyFor(weaponId: any): string
	return if (IN_SEVEN :: any)[weaponId] then "arms7" else "arms"
end

--[[ The second copies of what belongs to them, out of the bench or its spare, as one. Whatever else is believed of
     a spare, this may be read: owning and killing only ever grow, and a loadout is asked for itself. ]]
local function armsIn(smith: any): any
	local copy = if typeof(smith) == "table" and typeof(smith.guns) == "table"
		then smith.guns[KEEPSAKES]
		else nil
	local out: any = { owned = {}, kills = {}, loadouts = {}, grants = {}, goal = "", callsign = "" }
	for _, name in ARMS do
		local arms = if typeof(copy) == "table" then copy[name] else nil
		if typeof(arms) ~= "table" then
			continue
		end
		local function part(field: string): any
			return if typeof(arms[field]) == "table" then arms[field] else {}
		end
		-- It speaks of these guns and of no other: for all others the record itself is right.
		for _, id in NewGuns.Ids do
			if copyFor(id) == name then
				out.owned[id] = part("owned")[id]
				out.kills[id] = part("kills")[id]
			end
		end
		for index, loadout in part("loadouts") do
			for _, slot in if typeof(loadout) == "table" then LoadoutConfig.Slots else {} do
				local row = loadout[slot]
				if typeof(row) == "table" and NewGuns.isNew(row.gun) and copyFor(row.gun) == name then
					out.loadouts[index] = out.loadouts[index] or {}
					out.loadouts[index][slot] = row
				end
			end
		end
		for id, value in part("grants") do
			out.grants[id] = value
		end
		for _, field in { "goal", "callsign" } do
			if out[field] == "" and typeof(arms[field]) == "string" then
				out[field] = arms[field]
			end
		end
	end
	return out
end

--[[ The stored loadouts with those guns back in them that a server which does not know them has taken out, and
     beside them the ones that are wanted and not there. ]]
local function wished(stored: any, arms: any): ({ any }, { [number]: { [string]: string } })
	local out: { any } = {}
	local wishes: { [number]: { [string]: string } } = {}
	for index = 1, LoadoutConfig.MaxLoadouts do
		local raw = if typeof(stored) == "table" then stored[index] else nil
		local loadout: { [any]: any } = if typeof(raw) == "table" then table.clone(raw) else {}
		local copy = arms.loadouts[tostring(index)]
		for _, slot in LoadoutConfig.Slots do
			local row = if typeof(copy) == "table" then copy[slot] else nil
			if
				typeof(row) == "table"
				and NewGuns.isNew(row.gun)
				and (loadout[slot] == nil or loadout[slot] == row.instead)
			then
				loadout[slot] = row.gun
			end
			local wanted = loadout[slot]
			if NewGuns.isNew(wanted) and not NewGuns.isIn(wanted) then
				wishes[index] = wishes[index] or {}
				wishes[index][slot] = wanted
			end
		end
		out[index] = loadout
	end
	return out, wishes
end

--[[ What of a profile is written twice for them, in the copy of this name: nil while there is none of it. Whether
     they are there today makes no difference. A new table on every call, for keepsakesOf's reason. ]]
local function armsOf(profile: Profile, name: string): any
	local arms = profile.arms
	local owned: { [string]: boolean }, kills: { [string]: number } = {}, {}
	for _, id in NewGuns.Ids do
		if copyFor(id) == name then
			owned[id] = if profile.owned[id] or arms.owned[id] then true else nil
			kills[id] = profile.weaponKills[id] or arms.kills[id]
		end
	end
	local loadouts: { [string]: any } = {}
	for index, loadout in profile.loadouts do
		for _, slot in LoadoutConfig.Slots do
			local wish = if arms.wishes[index] then arms.wishes[index][slot] else nil
			local gun = wish or loadout[slot]
			if NewGuns.isNew(gun) and copyFor(gun) == name then
				local row = loadouts[tostring(index)] or {}
				row[slot] = { gun = gun, instead = LoadoutConfig.Default[slot] }
				loadouts[tostring(index)] = row
			end
		end
	end
	local goal = if NewGuns.isNew(profile.goal) then profile.goal else arms.goal
	if copyFor(goal) ~= name then
		goal = ""
	end
	-- A pass that was given and not bought, which that server has never heard of either.
	local grants: { [string]: boolean } = {}
	for id in profile.passGrants do
		local pass = PassConfig.known(id)
		if pass and pass.weapon and copyFor(pass.weapon) == name then
			grants[id] = true
		end
	end
	--[[ A title that is only earned with the kills of one of these: a server that forgets the kills takes
	     that off as well. ]]
	local callsign = profile.callsign
	if callsign ~= "" and next(kills) and RecordConfig.getTitle(callsign) then
		local without = table.clone(profile.weaponKills)
		for id in kills do
			without[id] = nil
		end
		if RecordConfig.titleEarned(callsign, RecordConfig.recordOf(profile.lifetime, without, classOf)) then
			callsign = ""
		end
	else
		callsign = ""
	end
	if not next(owned) and not next(kills) and not next(loadouts) and not next(grants) and goal == "" then
		return nil
	end
	return {
		owned = owned,
		kills = kills,
		loadouts = loadouts,
		grants = if next(grants) then grants else nil,
		goal = if goal ~= "" then goal else nil,
		callsign = if callsign ~= "" then callsign else nil,
	}
end

--[[ `isOwner` is passed in rather than looked up because the profile does not
     know whose it is. It decides three things only: an owner wears any earned
     title by derivation, and any card and color; and an owner never keeps a
     purchase goal.

     `spare` is the second copy of `smith`, for a profile that has lost it. `arriving` is that this is the
     profile of somebody who comes in now, out of the store: see THE DAY BETA GOES OUT. ]]
local function migrate(stored: any, isOwner: boolean?, spare: any?, arriving: boolean?): Profile
	local profile = blankProfile()
	if typeof(stored) ~= "table" then
		if stored == nil and decides(arriving) then
			profile.beta = MARK.New
			profile.keeps = true
		end
		return profile
	end

	if typeof(stored.dollars) == "number" and stored.dollars == stored.dollars then
		profile.dollars = math.clamp(math.floor(stored.dollars), 0, EconomyConfig.MaxDollars)
	end

	local smith = if stored.smith == nil then spare else stored.smith
	local arms = armsIn(smith)

	for _, owned in { stored.owned, arms.owned } do
		if typeof(owned) ~= "table" then
			continue
		end
		for id, value in owned do
			--[[ Dropped rather than kept: an id no longer in the catalogue is a
			     weapon that was removed, and carrying it forever means every
			     future load pays to parse it. But for one that is only not there
			     today: that one waits. ]]
			if value == true and typeof(id) == "string" and EconomyConfig.get(id) then
				profile.owned[id] = true
			elseif value == true and NewGuns.isNew(id) then
				profile.arms.owned[id] = true
			end
		end
	end
	-- Free things are free, retroactively. See the note above.
	for id in EconomyConfig.defaultOwned() do
		profile.owned[id] = true
	end

	if typeof(stored.abilities) == "table" then
		for id, value in stored.abilities do
			-- Dropped rather than kept, for the same reason an unknown weapon is.
			if value == true and AbilityConfig.get(id) then
				profile.abilities[id] = true
			end
		end
	end
	--[[ Shape only, and `nil` for the same reason the loadout sanitise below
	     passes nil: the set this function can see is the stored one, and the
	     stored one is not the whole answer for an owner. Overwritten outright by
	     syncAbilityMirror at the end of this function anyway — it exists between
	     here and there only to seed the migration below. ]]
	profile.abilitySlots = AbilityConfig.sanitiseSlots(stored.abilitySlots, nil)

	--[[
		── STRUCTURE HERE, OWNERSHIP AT THE POINT OF USE ───────────────────────
		`nil` for the owned set, and deliberately, because the set this function
		can see is the WRONG one.

		`profile.owned` is only what was bought with Dollars. A weapon that came
		with a game pass is never in it — see unlockedSet, which merges the two —
		and passing it here made every load quietly rewrite the player's saved
		loadout: a Brickbattler's Pack weapon failed the ownership test, fell back
		to the default for its slot, and was saved back over on the next write.
		Equip it, play, rejoin, and it is a UMP-45 again, with nothing anywhere
		saying why. Four weapons somebody paid a hundred Robux for, forgotten
		once per session.

		The set cannot be fixed here either. This is a pure function of what came
		out of the DataStore and has no Player to ask, and the pass answer is a
		web call that has very likely not landed yet — so even reaching for it
		would be trading a certain bug for a race.

		So this sanitises SHAPE and nothing else: a loadout that names a weapon
		which no longer exists still collapses to the default, because that is
		structural and knowable from here. Ownership is checked where the full
		set IS known — activeLoadout on the way to a spawn, setLoadout on the way
		in from a client, sync on the way out to one — all three of which already
		go through unlockedSet. A weapon this player genuinely no longer owns
		therefore stays visible in the picker and still will not spawn, which is
		the right way round: the loadout is a preference, and a preference should
		survive losing the thing it points at.
	]]
	local loadouts, wishes = wished(stored.loadouts, arms)
	profile.loadouts = LoadoutConfig.sanitiseAll(loadouts, nil, nil)
	profile.arms.wishes = wishes
	--[[ Names are sanitised the same way and separately from the slots, because
	     a profile saved before naming existed has loadouts and no names — see
	     sanitiseNames, which answers a default for every one it does not find. ]]
	profile.loadoutNames = LoadoutConfig.sanitiseNames(stored.loadoutNames)
	profile.active = LoadoutConfig.clampIndex(stored.active)

	--[[
		Abilities used to be one pair for the account and are now per loadout, and
		this is the one line of migration that needed.

		A profile saved before the change has loadouts with no ability keys at
		all, which sanitise above turned into three loadouts of empty slots — so a
		player who had bought and equipped two abilities would log in to find both
		unequipped and nothing saying why. Seeding every loadout from the old
		global pair means they log in with what they had, three times over, and
		can then make them differ.

		Only when a loadout has NOTHING equipped, so this cannot overwrite a
		choice somebody has already made on a newer save. It stops mattering once
		every profile has been through it, and costs one comparison until then.
	]]
	for index, loadout in profile.loadouts do
		local empty = true
		for _, id in LoadoutConfig.abilitiesOf(loadout) do
			if id ~= LoadoutConfig.NoAbility then
				empty = false
				break
			end
		end
		if empty then
			local seeded = loadout
			for slot, id in profile.abilitySlots do
				if id ~= "" then
					seeded = LoadoutConfig.withAbility(seeded, slot, id)
				end
			end
			-- nil for the same reason the sanitise above passes nil, both halves.
			profile.loadouts[index] = LoadoutConfig.sanitise(seeded, nil, nil)
		end
	end
	syncAbilityMirror(profile)

	profile.xp = storedNumber(stored.xp, ProgressionConfig.MaxXp)
	profile.scrip = storedNumber(stored.scrip, ProgressionConfig.MaxScrip)
	profile.passTier = storedNumber(stored.passTier, #ProgressionConfig.PassTrack)

	--[[ Both filtered against what still exists rather than trusted wholesale,
	     the same way abilities are above: a code retired from CodeConfig or a
	     pass renamed should not leave a key in every profile that read it, and
	     an unknown key here is either an old version of this game or a value
	     JSON gave back in a shape nobody wrote. ]]
	if typeof(stored.redeemed) == "table" then
		for code, value in stored.redeemed do
			local entry = if value == true and typeof(code) == "string" then CodeConfig.get(code) else nil
			if entry then
				profile.redeemed[CodeConfig.normalise(code)] = true
				--[[ And the code as written ("DAVIS-13TH"). normalise stopped
				     keeping dashes, and a server still on the previous build
				     only recognises the dashed key: given only the new one, it
				     drops it on load, saves, and the code pays out twice. ]]
				profile.redeemed[entry.code] = true
			end
		end
	end
	for _, given in { stored.passGrants, arms.grants } do
		for passId, value in if typeof(given) == "table" then given else {} do
			if value == true and typeof(passId) == "string" and PassConfig.known(passId) then
				profile.passGrants[passId] = true
			end
		end
	end
	--[[ Against WeaponConfig rather than EconomyConfig, which is the whole reason
	     this set exists separately from `owned`. See the field. ]]
	if typeof(stored.codeWeapons) == "table" then
		for weaponId, value in stored.codeWeapons do
			if value == true and typeof(weaponId) == "string" and WeaponConfig.get(weaponId) then
				profile.codeWeapons[weaponId] = true
			end
		end
	end

	--[[ Quest ids are dropped if the pool no longer carries them, for the same
	     reason an unknown weapon id is dropped from `owned`: the alternative is
	     a table that grows by three keys a day forever and is parsed on every
	     join for the rest of the game's life. ]]
	if typeof(stored.quests) == "table" then
		for id, value in stored.quests do
			if typeof(id) == "string" and ProgressionConfig.getQuest(id) then
				profile.quests[id] = storedNumber(value, ProgressionConfig.MaxXp)
			end
		end
	end
	--[[ Ceiling is its own number rather than a borrowed one: this is a day
	     count (os.time() // 86400, about 20,700 today), and clamping it against
	     an experience ceiling would only read as though the two were related. ]]
	profile.questDay = storedNumber(stored.questDay, MAX_QUEST_DAY)
	if typeof(stored.weekly) == "table" then
		for id, value in stored.weekly do
			if typeof(id) == "string" and ProgressionConfig.getWeekly(id) then
				profile.weekly[id] = storedNumber(value, ProgressionConfig.MaxXp)
			end
		end
	end
	profile.questWeek = storedNumber(stored.questWeek, MAX_QUEST_DAY)
	profile.loginStreak = storedNumber(stored.loginStreak, ProgressionConfig.MaxLoginStreak)
	profile.loginClaimedDay = storedNumber(stored.loginClaimedDay, MAX_QUEST_DAY)

	--[[ Read field by field off the blank rather than copied wholesale, which is
	     what makes adding a counter safe: a profile saved before the field
	     existed reads 0 for it instead of nil, and a field somebody removed from
	     the blank stops being loaded rather than lingering in every save. ]]
	if typeof(stored.lifetime) == "table" then
		for key in profile.lifetime do
			profile.lifetime[key] = storedNumber(stored.lifetime[key], LeaderboardConfig.MaxValue)
		end
	end
	--[[ An id the game no longer has is dropped, as it is from `owned`, and so is
	     a count of nothing: a row that says 0 is a row nobody needs. ]]
	for _, counted in { stored.weaponKills, arms.kills } do
		if typeof(counted) ~= "table" then
			continue
		end
		for weaponId, value in counted do
			local into = if typeof(weaponId) ~= "string"
				then nil
				elseif WeaponConfig.get(weaponId) then profile.weaponKills
				elseif NewGuns.isNew(weaponId) then profile.arms.kills
				else nil
			local kills = if into then storedNumber(value, LeaderboardConfig.MaxValue) else 0
			if into and kills > 0 then
				into[weaponId] = math.max(into[weaponId] or 0, kills)
			end
		end
	end

	-- After the kills by weapon and the Scrip, which it reads and adds to.
	migrateSmith(smith, profile)
	-- After the lifetime record, which says what is earned.
	migrateKeepsakes(stored, smith, stored.smith == nil, profile, isOwner, arriving)

	--[[ A worn reward is kept only if the track still has it AND the tier it
	     sits at has actually been claimed. The second half matters: without it,
	     a profile whose passTier was clamped down by a shortened track would go
	     on wearing something it no longer owns. ]]
	for _, field in { "callsign", "accent" } do
		local kind = if field == "accent" then "Accent" else "Callsign"
		local id = stored[field]
		if field == "callsign" and (id == nil or id == "") then
			id = arms.callsign
		end
		if typeof(id) == "string" and id ~= "" then
			local tier = ProgressionConfig.rewardTier(kind, id)
			local keep = tier > 0 and tier <= profile.passTier
			--[[ An earned title (RecordConfig) is a callsign with no tier, kept on the
			     test setWorn applies: earned from the two tables read above, or held
			     by derivation for an owner. ]]
			if not keep and tier == 0 and kind == "Callsign" and RecordConfig.getTitle(id) then
				keep = isOwner == true or RecordConfig.titleEarned(id, recordOf(profile))
			end
			-- And a name out of LookConfig: the looks have been read above.
			if not keep and tier == 0 and kind == "Callsign" then
				keep = hasName(profile, id, isOwner)
			end
			if keep then
				profile[field] = id
			end
		end
	end

	--[[ Last, because it reads `owned` and `abilities` above: a pin on something
	     bought since (on another server, or by a code) is dropped here rather
	     than drawn as a goal the player has already reached. ]]
	local goal = if stored.goal == nil and arms.goal ~= "" then arms.goal else stored.goal
	if NewGuns.isNew(goal) and not NewGuns.isIn(goal) then
		profile.arms.goal = if isOwner or profile.arms.owned[goal] then "" else goal
	elseif
		not isOwner
		and typeof(goal) == "string"
		and goal ~= ""
		and #goal <= 32
		and goalAllowed(profile, goal)
	then
		profile.goal = goal
	end

	-- Only a real true: anything else a store could hold here means it was not paid.
	profile.tourPaid = stored.tourPaid == true

	return profile
end

--[[ The part of a profile that is written. Deliberately built by hand rather
     than by copying the table: `degraded`, `dirty` and `changes` are session
     state and writing any of them into a save would be a bug that outlived the
     session. ]]
local function serialise(profile: Profile, lock: any): any
	-- What was really theirs, while the bench is only being tried out.
	if profile.lent then
		local record = table.clone(profile.lent.record)
		record.lock = lock
		return record
	end
	local smith = profile.smith
	local owned = table.clone(smith.owned)
	for _, id in ONCE_FREE do
		if owned[id] then
			owned[TWICE .. id] = true
		end
	end
	local guns: { [string]: any } = table.clone(profile.smithLater)
	for weaponId, gun in smith.guns do
		guns[weaponId] = gun
	end
	local looks, badges, history = keepsakesOf(profile)
	local season, seasons, sheets, told = streetOf(profile)
	local arms, arms7 = armsOf(profile, "arms"), armsOf(profile, "arms7")
	profile.keeps = profile.keeps or arms ~= nil or arms7 ~= nil
	if profile.keeps then
		local copy: { [string]: any } = table.clone(profile.later.fields)
		copy.looks, copy.badges, copy.history = keepsakesOf(profile)
		copy.season, copy.seasons, copy.sheets, copy.told = streetOf(profile)
		copy.counts = table.clone(copy.counts or {})
		for key, value in profile.lifetime do
			copy.counts[key] = value
		end
		copy.arms, copy.arms7 = arms, arms7
		copy.beta = profile.beta
		guns[KEEPSAKES] = copy
	end
	-- And in the record itself under their own names, for the next server that knows them.
	local bought, kills, loadouts = profile.owned, killsOf(profile), profile.loadouts
	if next(profile.arms.owned) then
		bought = table.clone(bought)
		for id in profile.arms.owned do
			bought[id] = true
		end
	end
	if next(profile.arms.wishes) then
		loadouts = table.clone(loadouts)
		for index, slots in profile.arms.wishes do
			loadouts[index] = table.clone(loadouts[index])
			for slot, id in slots do
				loadouts[index][slot] = id
			end
		end
	end
	local goal = if profile.goal ~= "" then profile.goal else profile.arms.goal
	return {
		version = PROFILE_VERSION,
		dollars = math.clamp(math.floor(profile.dollars), 0, EconomyConfig.MaxDollars),
		owned = bought,
		loadouts = loadouts,
		loadoutNames = profile.loadoutNames,
		active = profile.active,
		abilities = profile.abilities,
		abilitySlots = profile.abilitySlots,
		xp = math.clamp(math.floor(profile.xp), 0, ProgressionConfig.MaxXp),
		scrip = math.clamp(math.floor(profile.scrip), 0, ProgressionConfig.MaxScrip),
		quests = profile.quests,
		questDay = profile.questDay,
		weekly = profile.weekly,
		questWeek = profile.questWeek,
		loginStreak = profile.loginStreak,
		loginClaimedDay = profile.loginClaimedDay,
		lifetime = profile.lifetime,
		-- Omitted until the first kill with one, as `goal` is while there is none.
		weaponKills = if next(kills) then kills else nil,
		passTier = profile.passTier,
		redeemed = profile.redeemed,
		passGrants = profile.passGrants,
		codeWeapons = profile.codeWeapons,
		callsign = profile.callsign,
		accent = profile.accent,
		-- Omitted when empty: most profiles never pin, and nine bytes on every save buys nothing.
		goal = if goal ~= "" then goal else nil,
		-- And left out until it is so, for the same reason.
		tourPaid = if profile.tourPaid then true else nil,
		-- And the bench until a gun has been used or something bought.
		smith = if next(owned) or next(guns)
			then { owned = owned, guns = guns, terms = smith.terms }
			else nil,
		-- And all of these until there is something in them.
		looks = looks,
		badges = badges,
		history = history,
		season = season,
		seasons = seasons,
		sheets = sheets,
		told = told,
		beta = profile.beta,
		lock = lock,
	}
end

-- ── the store ───────────────────────────────────────────────────────────────

--[[
	Whether a stored lock still belongs to somebody.

	Ours is always free to take. Somebody else's is respected until it goes
	stale, because a fresh lock means that server is still autosaving, which
	means it is still playing.

	Except a Studio session's. Stop kills it without a word (see BindToClose), so
	its lock is always left behind, and whoever tested a build and then went
	straight into the published game was handed a blank profile for the evening. If that Studio session is in fact still running it is the one that
	gives way: its next write finds the lock gone and it stops saving.
]]
local function lockIsFree(lock: any): boolean
	if typeof(lock) ~= "table" then
		return true
	end
	if lock.jobId == JOB_ID or lock.jobId == STUDIO_ID then
		return true
	end
	if typeof(lock.at) ~= "number" then
		return true
	end
	return os.time() - lock.at > LOCK_TTL
end

--[[ One UpdateAsync, retried with a growing wait. Returns the transform's
     result, or nil after MAX_ATTEMPTS — which every caller treats as "do not
     proceed" rather than as "there was nothing there".

     `patience` keeps it going past those, for at least that many seconds, and
     `once` is for a write that the next one makes up for. ]]
local function update(
	key: string,
	transform: (any) -> any?,
	patience: number?,
	once: boolean?
): (boolean, any)
	if not store then
		return false, nil
	end
	local startedAt = os.clock()
	local attempt = 0
	while true do
		attempt += 1
		local ok, result = pcall(function()
			return (store :: DataStore):UpdateAsync(key, transform)
		end)
		if ok then
			return true, result
		end
		warnOnce(
			"update:" .. tostring(result),
			string.format("UpdateAsync failed (attempt %d/%d): %s", attempt, MAX_ATTEMPTS, tostring(result))
		)
		if once or attempt >= MAX_ATTEMPTS and os.clock() - startedAt >= (patience or 0) then
			return false, nil
		end
		task.wait(RETRY_BASE ^ math.min(attempt, MAX_ATTEMPTS - 1))
	end
end

-- ── loading ─────────────────────────────────────────────────────────────────

--[[ The balance, as an attribute, which is how every client learns it. There is
     deliberately no "profile is ready" attribute alongside it: `isReady` on this
     service is the server's gate and `ProfileSynced` is the client's, and a
     third answer to the same question is a third thing that can disagree. ]]
--[[
	What this player may equip: what they bought, plus what their passes unlock.

	Derived on every read and never stored. `profile.owned` is the Dollars
	economy's set and it is what `serialise` writes to the DataStore — merging
	into it would put Robux entitlements in a save file, and then a save that
	fails or a key reset by hand takes away something somebody paid money for.
	That is the one rule the whole pass system is built around; see PassService.

	A fresh table each call rather than a cached one. It is a handful of string
	keys on paths that already touch a DataStore or a remote, and a cache here
	would need invalidating from PassService — which is a second thing to keep in
	step for a saving nobody can measure.

	Returns `profile.owned` itself when there is nothing to add, which is every
	player who owns no passes. Callers only ever read it.
]]
local function unlockedSet(player: Player, profile: Profile): { [string]: boolean }
	--[[ Built lazily and returned by reference when empty. Most players own no
	     passes at all, and cloning the owned set on every sanitise for them
	     would be a copy nothing ever reads. ]]
	local merged: { [string]: boolean }? = nil
	local function add(weaponId: string)
		local into = merged
		if not into then
			into = table.clone(profile.owned)
			merged = into
		end
		into[weaponId] = true
	end

	--[[
		Whose game it is, answered first and answering everything.

		An owner is handed the whole roster rather than having the three roads
		below merged for them — buying, a pass and a code are ways to EARN a
		weapon, and the person building the game is not earning anything. Floor
		weapons included: a developer who cannot put the FlintLock in a loadout
		cannot test the FlintLock without playing a Backrooms round first.

		See GameConfig.Owners. Read from player.UserId on the server, which is not
		a thing a client gets to choose.
	]]
	if GameConfig.isOwner(player) then
		for weaponId in WeaponConfig.all() do
			add(weaponId)
		end
		return merged or profile.owned
	end

	--[[ Bought from Roblox. Asked of Roblox every session and never written down
	     — that record is theirs and a DataStore of ours must not be able to lose
	     it. See PassService. ]]
	local passes: any = Registry.find("PassService")
	if passes and typeof(passes.unlockedWeapons) == "function" then
		local ok, granted = pcall(passes.unlockedWeapons, passes, player)
		if ok and typeof(granted) == "table" then
			for weaponId in granted do
				add(weaponId)
			end
		end
	end

	--[[
		Handed over by a code, and THIS one is stored — the rule inverts, on
		purpose.

		Roblox owns the record of a purchase, so writing it down would be keeping
		a second copy that can go stale or go missing. Nobody owns the record of
		a redemption except this profile: there is no authority to ask, so if it
		is not written here it did not happen. A code grant that lived only in
		memory would evaporate on rejoin, which for a two-hour launch window
		means it evaporates for everybody, permanently.

		Stored as PASS ids rather than weapon ids so a redeemer owns whatever the
		pack contains, the same as somebody who paid — if the pack grows a fifth
		weapon, both of them get it and neither list has to be found and edited.
	]]
	for passId, granted in profile.passGrants do
		if granted == true then
			local pass = PassConfig.get(passId)
			if pass then
				for _, weaponId in pass.grantsWeapons do
					add(weaponId)
				end
			end
		end
	end

	--[[
		And a weapon a code handed over directly, which is the fourth road.

		Stored as WEAPON ids rather than as pass ids, unlike the block above, and
		the difference is what the two things are. A pack is a bundle whose
		contents may grow, so a redeemer is recorded as owning the BUNDLE and gets
		whatever it later contains. A code weapon is one weapon given to one
		person; there is no bundle for it to be a member of, and inventing one
		would mean a storefront row for something that is not for sale.
	]]
	for weaponId, granted in profile.codeWeapons do
		if granted == true then
			add(weaponId)
		end
	end

	return merged or profile.owned
end

--[[
	The ability set, which is the stored one for everybody but an owner.

	unlockedSet's opposite number, and it has to be used in the same places:
	every read of a player's abilities goes through here, not through
	profile.abilities. The stored table is what they were GRANTED; this is what
	they hold. For everybody but an owner the two are the same table, which is
	why reading the stored one directly worked for a year and then did not.

	Built rather than returned by reference for an owner, because the stored table
	is the thing that gets written to a DataStore — handing out a copy with six
	extra keys in it and having somebody save it would turn a development grant
	into a permanent unlock on a real profile.
]]
local function abilitySet(player: Player, profile: Profile): { [string]: boolean }
	if not GameConfig.isOwner(player) then
		return profile.abilities
	end
	local all: { [string]: boolean } = {}
	for _, definition in AbilityConfig.Definitions do
		all[definition.id] = true
	end
	return all
end

--[[
	The unlock set for EDITING loadout `index`, which is the set above plus
	whatever that loadout already names.

	── AN OWNERSHIP CHECK SHOULD GATE A CHANGE, NOT A RE-READ ──────────────────
	unlockedSet fails closed on purpose: a pass it has not heard back about yet
	reads as "no". That is right for a spawn — better to hand somebody the
	default than a weapon they might not own — and quietly destructive for an
	edit, because every write path re-sanitises the WHOLE loadout and saves the
	result. So a player whose pass had not resolved yet could open the ability
	panel, equip a perk, and have their paintball gun replaced by a UMP-45 as a
	side effect. They changed an ability. The ability code never touches a weapon
	slot. Sanitise did it on the way past.

	Grandfathering what is already stored closes every one of those doors at once
	and opens none: the only way a weapon gets INTO a stored loadout is a
	sanitise that accepted it against a real unlock set, so the invariant carries
	forward on its own. A client inventing a weapon it does not own is refused
	exactly as before — the id is not in the unlock set and not in the stored
	loadout either.

	What it deliberately does NOT do is let an ungranted weapon reach anybody's
	hands. activeLoadout still gates the spawn on unlockedSet alone. This is only
	ever about not deleting a choice somebody made.
]]
local function editableSet(player: Player, profile: Profile, index: number): { [string]: boolean }
	local set = unlockedSet(player, profile)
	local stored = profile.loadouts[index]
	if not stored then
		return set
	end
	local widened: { [string]: boolean }? = nil
	for _, slot in LoadoutConfig.Slots do
		local id = stored[slot]
		if typeof(id) == "string" and id ~= "" and not set[id] then
			if not widened then
				widened = table.clone(set)
			end
			(widened :: any)[id] = true
		end
	end
	return widened or set
end

local function publish(player: Player, profile: Profile)
	if not player.Parent then
		return
	end
	player:SetAttribute(PA.Dollars, profile.dollars)
end

--[[
	The four progression attributes. Deliberately NOT part of `publish`.

	`publish` runs from `markChanged`, which runs on every kill — three hundred
	times a round, four players. Deriving the level in there means walking the
	level curve, up to two hundred steps of it, three hundred times a round to
	re-publish a number that only moves when a round ends. None of that would be
	visible in a profile and all of it is waste.

	So this is called by the things that actually move these numbers, and by the
	load that first sets them. See the progression section below.
]]
local function publishProgression(player: Player, profile: Profile)
	if not player.Parent then
		return
	end
	--[[ Derived rather than stored, so there is exactly one place that turns XP
	     into a level and every screen in the game reads its output. See the
	     header. ]]
	local level = ProgressionConfig.resolve(profile.xp)
	player:SetAttribute(PA.Level, level)
	player:SetAttribute(PA.Scrip, profile.scrip)
	player:SetAttribute(PA.Callsign, profile.callsign)
	player:SetAttribute(PA.Accent, profile.accent)
end

--[[
	The three facts about a career that other players' screens draw. Apart from
	the four above because those move with every level and every Scrip spent, and
	these only when a round is added to the profile, which is also the only time
	the whole record is worth walking.
]]
local function publishRecord(player: Player, profile: Profile)
	if not player.Parent then
		return
	end
	player:SetAttribute(PA.FavouriteWeapon, (favouriteOf(profile)))
	player:SetAttribute(PA.CampaignWins, profile.lifetime.campaignWins or 0)
	player:SetAttribute(PA.Marks, RecordConfig.marksOf(recordOf(profile)))
end

-- Whether the bench is only being tried out (`lent`): the owner of the game has no more there then than others do.
local function isBenchLent(profile: Profile): boolean
	return profile.lent ~= nil and profile.lent.bench
end

--[[ What this player may put on a gun, apart from the gun's level: bought, or without a price. The owner
     of the game has every part, as every weapon, except while they are trying out what buying is like
     (`lent`). Paint and charms they buy like everybody else: they asked for that, and with all of them in
     the drawer they could not see what a player sees. ]]
local function hasOnBench(player: Player, profile: Profile, id: string): boolean
	if profile.smith.owned[id] == true then
		return true
	end
	local definition, kind = GunsmithConfig.item(id)
	if not definition then
		return false
	end
	return definition.price == 0
		or (kind == "Part" and GameConfig.isOwner(player) and not isBenchLent(profile))
end

--[[ What is on a gun as it may be handed out: a new table each time, and nothing in it that is not
     owned or that the gun has not come far enough for. ]]
local function buildOf(player: Player, profile: Profile, weaponId: string): GunBuild.Build
	local gun = profile.smith.guns[weaponId]
	if not gun then
		return {}
	end
	local level = GunsmithConfig.levelFor(gun.xp)
	return GunBuild.sanitise(weaponId, gun, function(id)
		local definition = GunsmithConfig.item(id)
		return definition ~= nil and level >= definition.level and hasOnBench(player, profile, id)
	end)
end

--[[ The bench as its owner's screens get it. The names are the filtered ones: the text somebody typed
     goes to nobody, themselves included. ]]
local function smithPayload(player: Player, profile: Profile): any
	local owned = profile.smith.owned
	if GameConfig.isOwner(player) and not isBenchLent(profile) then
		-- Every part (hasOnBench).
		owned = table.clone(owned)
		for id in GunsmithConfig.Parts do
			owned[id] = true
		end
	end
	local guns = {}
	for weaponId, gun in profile.smith.guns do
		local build = buildOf(player, profile, weaponId)
		guns[weaponId] = {
			xp = gun.xp,
			parts = build.parts,
			paint = build.paint,
			charm = build.charm,
			name = profile.gunTags[weaponId],
		}
	end
	return { owned = owned, guns = guns }
end

--[[ Whether the cards and colors this player has are all there are, for being the owner of the game. Not while
     they are trying out what buying, or THE STREET, is like for somebody else (`lent`). ]]
local function hasAllLooks(player: Player, profile: Profile): boolean
	return GameConfig.isOwner(player) and not profile.lent
end

--[[ What is worn, as far as it is had now, as a new table. The stored one has been checked at the load, so this
     differs only for the owner of the game while they try out buying. Nothing of what is switched off. ]]
local function wornOf(player: Player, profile: Profile): Worn
	local worn: Worn = {}
	if LookConfig.Enabled then
		local all = hasAllLooks(player, profile)
		for _, kind in LookConfig.Kinds do
			local id = (profile.looks.worn :: any)[kind]
			local look = LookConfig.get(id)
			if look and hasLook(profile, look, all) then
				(worn :: any)[kind] = id
			end
		end
	end
	if BadgeConfig.Enabled then
		worn.Badges = profile.looks.worn.Badges
	end
	return worn
end

-- What is had of LookConfig, by whichever road, and what is worn. A new table.
local function looksPayload(player: Player, profile: Profile): { owned: { [string]: boolean }, worn: Worn }
	local owned: { [string]: boolean } = {}
	if LookConfig.Enabled then
		local all = hasAllLooks(player, profile)
		for _, look in LookConfig.List do
			if hasLook(profile, look, all) then
				owned[look.id] = true
			end
		end
	end
	return { owned = owned, worn = wornOf(player, profile) }
end

--[[ The whole profile, to the one client it belongs to. Sent on load and after
     every change; there is no partial update, because every screen that reads
     this needs all of it and a half-synced shop draws a half-truth. ]]
function ProfileService:sync(player: Player)
	local profile = profiles[player]
	if not profile or not player.Parent then
		return
	end
	Remotes.Event.ProfileSynced:FireClient(player, {
		dollars = profile.dollars,
		--[[ Merged, not stored. This is the only `owned` any screen ever sees, so
		     a pass-unlocked weapon un-greys in the loadout picker without any of
		     them knowing there are two currencies. serialise below still writes
		     profile.owned and must keep doing so. ]]
		owned = unlockedSet(player, profile),
		loadouts = profile.loadouts,
		loadoutNames = profile.loadoutNames,
		active = profile.active,
		--[[ Carried on the existing sync rather than through a remote of their
		     own. Every screen that reads this payload already needs all of it,
		     and a second "here is your profile, the ability half" event is a
		     second thing that can arrive out of order with the first. ]]
		--[[ Expanded for an owner, the same way `owned` above is. A developer
		     whose panel shows five abilities greyed out is a developer who cannot
		     equip the one they are testing. See abilitySet. ]]
		abilities = abilitySet(player, profile),
		abilitySlots = profile.abilitySlots,
		goal = profile.goal,
		tourPaid = profile.tourPaid,
		smith = smithPayload(player, profile),
		looks = looksPayload(player, profile),
		badges = if BadgeConfig.Enabled then profile.badges else {},
		history = profile.history,
		degraded = profile.degraded,
	})
end

--[[ One of those for everything that happens in this step, once it is over: several badges can come at once,
     and with the end of a round a row for everybody. ]]
local syncing: { [Player]: boolean } = {}
local function syncSoon(player: Player)
	if syncing[player] then
		return
	end
	syncing[player] = true
	task.defer(function()
		syncing[player] = nil
		ProfileService:sync(player)
	end)
end

--[[
	Records a change, and tells the client about it in the cheapest way that
	works.

	`structural` is the whole distinction, and getting it wrong is expensive. A
	balance move is one number and rides the attribute, which Roblox replicates
	for nothing; a change to what you OWN or what your loadouts are has no
	attribute and needs the full profile.

	This was `sync` on every path at first, which meant every kill fired the
	entire profile — the unlock set and all three loadouts — at that client.
	Three hundred kills a round, four players, to say a number that was already
	on its way as an attribute. It is exactly the thing Shared/Net/Remotes' own
	header says not to do.
]]
local function markChanged(player: Player, profile: Profile, structural: boolean)
	profile.dirty = true
	profile.changes += 1
	publish(player, profile)
	if structural then
		ProfileService:sync(player)
	end
	ProfileService.changed:fire(player, profile)
end

--[[
	Takes the lock and reads the profile, in one atomic operation.

	Returning nil from an UpdateAsync transform ABORTS the write, which is how a
	locked profile is refused without touching it. The retry loop above then
	tries again — so a player joining a moment after leaving another server waits
	for that server's release rather than being handed a stale copy.

	The second answer is whether a lock is what refused it, as opposed to the
	store not answering: only the first is worth waiting out.
]]
local function acquire(player: Player): (Profile?, boolean)
	local key = keyFor(player)
	local refused = false
	--[[ Carried out of the transform rather than re-derived from what
	     UpdateAsync returned. Migrating the serialised result would work —
	     `migrate` is idempotent on its own output — but it would run the whole
	     validation pass twice on every join for no reason, and it would hide the
	     fact that these are the same object. ]]
	local acquired: Profile? = nil
	--[[ One per acquire, so two sessions on the SAME server (a player who
	     leaves and rejoins before the first release lands) still tell their
	     locks apart. JobId alone cannot. ]]
	local session = HttpService:GenerateGUID(false)

	--[[ A profile without `smith` has either never had one or has lost it to an older server, and only the
	     second copy knows which. The transform cannot wait for that, so it lets go, the copy is read, and it
	     runs once more. A copy that cannot be read is a load that did not work: the levels would be paid
	     again, and what was bought would be gone for good with the next write. ]]
	local asked, wanting = false, false
	local spare: any = nil
	-- Whether an earlier try has given them ALPHA SURVIVOR and only its answer got lost: they are still to be told.
	local gave = false
	local function take(old: any): any
		wanting = false
		if not lockIsFree(old and old.lock) then
			refused = true
			acquired = nil
			return nil
		end
		refused = false
		if not asked and typeof(old) == "table" and old.smith == nil then
			wanting = true
			acquired = nil
			return nil
		end
		acquired = migrate(old, GameConfig.isOwner(player), spare, true);
		(acquired :: Profile).session = session
		gave = gave or (acquired :: Profile).survivedAlpha == true;
		(acquired :: Profile).survivedAlpha = gave
		return serialise(acquired :: Profile, { jobId = JOB_ID, session = session, at = os.time() })
	end

	local ok = update(key, take)
	if ok and wanting then
		-- An update that writes nothing, and not a read, which may answer with what it knew a moment ago.
		asked = update(spareKeyFor(player), function(old)
			spare = if typeof(old) == "table" then old.smith else nil
			return nil
		end)
		if not asked then
			return nil, false
		end
		ok = update(key, take)
	end

	if not ok or refused then
		return nil, ok and refused
	end
	return acquired, false
end

--[[ Declared ahead of loadProfile, which has to give a lock back when the
     player left mid-load, and defined below with the rest of saving. ]]
local saveProfile: (player: Player, profile: Profile, release: boolean, heartbeat: boolean?) -> boolean

--[[ The last write of a session: the profile, with its lock given back. Final,
     so nothing later from this session may land after it; once, because a
     closing server lets go of everybody and then sees each of them leave; and
     counted, so the server does not close under it (inFlight). ]]
local function letGo(player: Player, profile: Profile)
	if profile.released then
		return
	end
	profile.released = true
	inFlight += 1
	begun(player.UserId)
	local ok, err = pcall(saveProfile, player, profile, true)
	ended(player.UserId)
	inFlight -= 1
	if not ok then
		warnOnce("release", "a profile could not be released: " .. tostring(err))
	end
end

--[[ Ends whatever session this player's account still has here (see `latest`),
     and waits for its end: a last write that is still flying, or a load that will
     hand back what it finds. As long as a lock would be waited for, and for the
     same reason: the newest copy of the profile is on its way. In all but the
     moments after a rejoin there is nothing to end and nothing to wait for. ]]
local function endOthers(player: Player)
	local id = player.UserId
	for other, held in table.clone(profiles) do
		if other ~= player and other.UserId == id then
			profiles[other] = nil
			dueAt[other] = nil
			task.spawn(letGo, other, held)
		end
	end
	local startedAt = os.clock()
	while latest[id] == player and unfinished[id] and os.clock() - startedAt < LOCK_WAIT do
		task.wait(0.1)
	end
end

--[[ One load, from the first attempt to the profile being in play, or being
     handed back because its player has gone, or has come back as another. ]]
local function loadNow(player: Player)
	local profile: Profile? = nil
	local startedAt = os.clock()
	local locked = false

	local function wanted(): boolean
		return player.Parent ~= nil and latest[player.UserId] == player
	end

	if storeAvailable then
		while wanted() and os.clock() - startedAt < (if locked then LOCK_WAIT else LOAD_TIMEOUT) do
			profile, locked = acquire(player)
			if profile then
				break
			end
			--[[ Refused because somebody else holds a fresh lock. Wait and
			     try again rather than stealing: the other server is almost
			     always this player's previous session, releasing right now,
			     or one that crashed, whose lock runs out by itself. ]]
			task.wait(2)
		end
	end

	loading[player] = nil
	if not wanted() then
		--[[ They left while acquire was in flight. That write took the lock,
		     and releaseProfile found nothing to release because the profile
		     was not in `profiles` yet, so without this the lock stayed fresh
		     for LOCK_TTL. The player's next server, very often the one
		     matchmaking had just teleported them to, waited out
		     LOAD_TIMEOUT and gave them a blank profile that never saves. ]]
		if profile then
			letGo(player, profile)
		end
		return
	end

	if not profile then
		--[[ THE ONE RULE. A profile we could not read is a profile we must
		     never write, so this one is marked and the save path skips it
		     for the rest of the session. The player can still play, buy and
		     equip; none of it survives the server. ]]
		profile = blankProfile()
		profile.degraded = true
		warnOnce(
			"degraded",
			string.format(
				"could not load a profile for %s — running in memory for this session, "
					.. "and NOTHING will be saved. Check that Studio API access is enabled, "
					.. "or that DataStores are not currently failing.",
				player.Name
			)
		)
	end

	profiles[player] = profile
	--[[ Staggered from the moment they joined rather than from server start,
	     which is what spreads four players' writes apart. ]]
	dueAt[player] = os.clock() + AUTOSAVE_INTERVAL
	publish(player, profile)
	publishProgression(player, profile)
	publishRecord(player, profile)
	ProfileService:sync(player)
	ProfileService.loaded:fire(player, profile)
end

local function loadProfile(player: Player)
	if profiles[player] or loading[player] then
		return
	end
	local id = player.UserId
	loading[player] = true
	latest[id] = player
	inFlight += 1
	task.spawn(function()
		pcall(endOthers, player)
		-- Counted from here: a session cannot wait for its own load.
		begun(id)
		local ok, err = pcall(loadNow, player)
		ended(id)
		inFlight -= 1
		if not ok then
			loading[player] = nil
			warnOnce("load", "a profile could not be loaded: " .. tostring(err))
		end
	end)
end

-- ── saving ──────────────────────────────────────────────────────────────────

--[[
	Writes the second copy of `smith`, after a save that carried the first.

	After and never before: what is in it has then been paid for in the profile. An older copy never goes
	over a newer one, which is another server's by now. One that could not be written is made up for by the
	next save, and is missed only by somebody who goes to a server of an older build before that. So it is
	tried more than once only when there is no next one (`last`).
]]
local function writeSpare(player: Player, profile: Profile, last: boolean)
	if profile.spared == profile.changes then
		return
	end
	local changes = profile.changes
	local at = os.time()
	local smith = serialise(profile, nil).smith
	if not smith then
		return
	end
	local ok = update(spareKeyFor(player), function(old)
		if typeof(old) == "table" and typeof(old.at) == "number" and old.at > at then
			return nil
		end
		return { at = at, smith = smith }
	end, nil, not last)
	if ok then
		profile.spared = changes
	end
end

--[[
	Writes a profile back, refreshing or dropping the lock.

	Refuses in three cases, all of them "we do not have the right to write this":
	the profile is degraded, the store is unavailable, or the stored lock now
	belongs to another server — which means ours went stale and somebody else
	took it, and whatever they have is newer than whatever we have.

	A session's last write (`release`) is tried for LOCK_TTL seconds and not only
	MAX_ATTEMPTS times. No later one makes up for it, and until the lock runs out
	it is the very thing the player's next server is waiting for: a store that did
	not answer for a quarter of a minute at a round's end used to cost whoever
	left on the scoreboard the whole round. It can still land on nothing newer,
	because it writes only while the lock is its own.
]]
function saveProfile(player: Player, profile: Profile, release: boolean, heartbeat: boolean?): boolean
	if profile.degraded or not storeAvailable then
		return false
	end
	--[[ A clean profile is normally not worth a write, and there is one case
	     where it is: the write IS the lock refresh.

	     The autosave loop has always scheduled a clean profile's write for
	     exactly that, and this guard swallowed it — so the branch was dead,
	     lock.at was never re-stamped, and the heartbeat this file's header
	     promises did not exist. A player who browsed the shop for five minutes
	     without buying anything had a stale lock, and the next server they
	     joined took it as abandoned instead of waiting the couple of seconds for
	     this one to release it cleanly. That is a profile rolled back to
	     whatever the thief loaded. ]]
	if not profile.dirty and not release and not heartbeat then
		return true
	end

	local lostLock = false
	local superseded = false
	--[[ The change this write is as new as. A save is a round trip, and a kill or
	     a purchase can land while it is on its way: that change is not in what
	     was written, and calling the profile clean then would leave it waiting
	     for the next thing to change, or lose it if the server died first. ]]
	local written = -1
	local ok = update(keyFor(player), function(old)
		--[[ Asked inside the transform, because update() retries it: a flush
		     that started before the player left can still be retrying after
		     their release has landed, and it must not write then. Before this,
		     the late retry found no lock, took that as permission, and stamped a
		     fresh one that nobody would ever release. ]]
		if profile.released and not release then
			superseded = true
			return nil
		end
		--[[ The stored lock must be THIS session's, not merely "not somebody
		     else's fresh one". The old test let three things through: a write
		     after our own release (no lock), a write after another server stole
		     an expired lock and then released it (no lock, newer data under it),
		     and a write from an earlier session of the same player on this same
		     server (same JobId). All three put an older copy over a newer one. ]]
		local lock = old and old.lock
		if typeof(lock) ~= "table" or lock.session ~= profile.session then
			lostLock = true
			return nil
		end
		written = profile.changes
		return serialise(
			profile,
			if release then nil else { jobId = JOB_ID, session = profile.session, at = os.time() }
		)
	end, if release then LOCK_TTL else nil)

	if superseded then
		return false
	end
	if lostLock then
		warnOnce(
			"lostlock",
			string.format(
				"the session lock for %s no longer belongs to this server (another server took it, or it "
					.. "was released); this server stopped saving them",
				player.Name
			)
		)
		profile.degraded = true
		return false
	end
	if ok and profile.changes == written then
		profile.dirty = false
	end
	if ok and release then
		writeSpare(player, profile, true)
	elseif ok then
		-- Not waited for: the autosave goes from one player to the next, and the locks of the others get old.
		task.spawn(writeSpare, player, profile, false)
	end
	return ok
end

local function releaseProfile(player: Player)
	local profile = profiles[player]
	-- Not for one that has had its last write: a closing server lets go of everybody before they are taken out.
	if profile and not profile.released then
		ProfileService.leaving:fire(player)
	end
	profiles[player] = nil
	loading[player] = nil
	dueAt[player] = nil
	-- Not if they are back already: then it is the new Player's.
	if latest[player.UserId] == player then
		latest[player.UserId] = nil
	end
	if profile then
		letGo(player, profile)
	end
end

-- ── public API ──────────────────────────────────────────────────────────────

function ProfileService:get(player: Player): Profile?
	return profiles[player]
end

--[[ Whether this player's profile is in memory. Everything that spends, grants
     or equips checks this first: a purchase against a profile that has not
     loaded is a purchase against somebody's real balance a second later. ]]
function ProfileService:isReady(player: Player): boolean
	return profiles[player] ~= nil
end

--[[ Did they BUY it. Deliberately the stored set rather than unlockedSet: this
     answers a question about the Dollars economy — EconomyService asks it to
     refuse a second purchase — and a pass weapon has no shop row to buy twice.
     What a player may EQUIP is a different question with a different answer;
     that one goes through unlockedSet, and every screen sees it because `sync`
     publishes it. ]]
function ProfileService:owns(player: Player, itemId: string): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.owned[itemId] == true
end

function ProfileService:getDollars(player: Player): number
	local profile = profiles[player]
	return if profile then profile.dollars else 0
end

--[[ Adds (or, with a negative amount, removes) Dollars. Returns the new
     balance. Clamped at both ends: a balance can never go negative and never
     past the storage ceiling, whatever the caller believes. ]]
function ProfileService:addDollars(player: Player, amount: number): number
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" or amount ~= amount or amount == 0 then
		return if profile then profile.dollars else 0
	end
	profile.dollars = math.clamp(math.floor(profile.dollars + amount), 0, EconomyConfig.MaxDollars)
	--[[ Not structural: the balance is an attribute and is already on its way.
	     See markChanged — this is the call that fires on every kill. ]]
	markChanged(player, profile, false)
	return profile.dollars
end

--[[ Spends, atomically from the caller's point of view: either the money left
     the balance and this returned true, or nothing happened. Nothing else in
     the codebase may write `dollars` down. ]]
function ProfileService:trySpend(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile or typeof(amount) ~= "number" or amount ~= amount or amount < 0 then
		return false
	end
	if profile.dollars < amount then
		return false
	end
	profile.dollars -= math.floor(amount)
	markChanged(player, profile, false)
	return true
end

-- ── progression ─────────────────────────────────────────────────────────────

--[[
	The second axis. See ProgressionConfig for why it is separate from Dollars.

	None of these fire a full ProfileSynced. XP moves once a round and quest
	progress moves on every kill, and pushing the unlock set and three loadouts
	at a client to say a quest counter went from 41 to 42 is exactly the mistake
	`markChanged` was written to stop. Level, Scrip and the two worn rewards ride
	attributes; ProgressionService owns the one remote that carries the rest.
]]

function ProfileService:getXp(player: Player): number
	local profile = profiles[player]
	return if profile then profile.xp else 0
end

--[[ The level, derived. Deliberately not cached anywhere: `resolve` walks at
     most MaxLevel steps of integer arithmetic, and a cached level is a level
     that can be stale. ]]
function ProfileService:getLevel(player: Player): number
	local profile = profiles[player]
	if not profile then
		return 1
	end
	local level = ProgressionConfig.resolve(profile.xp)
	return level
end

--[[ Adds experience. Returns the new total AND how many levels it crossed,
     because the caller has to pay Scrip per level crossed and counting them
     again on its side would be the same loop with a second chance to be wrong.

	Never negative: XP is a record of what happened, and there is no event in
	this game that un-happens. A negative amount is a bug at the call site and is
	refused rather than quietly clamped into a no-op that looks like it worked.
]]
function ProfileService:addXp(player: Player, amount: number): (number, number)
	local profile = profiles[player]
	if not profile then
		return 0, 0
	end
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return profile.xp, 0
	end

	local before = ProgressionConfig.resolve(profile.xp)
	profile.xp = math.clamp(math.floor(profile.xp + amount), 0, ProgressionConfig.MaxXp)
	local after = ProgressionConfig.resolve(profile.xp)

	publishProgression(player, profile)
	markChanged(player, profile, false)
	return profile.xp, math.max(after - before, 0)
end

function ProfileService:getScrip(player: Player): number
	local profile = profiles[player]
	return if profile then profile.scrip else 0
end

function ProfileService:addScrip(player: Player, amount: number): number
	local profile = profiles[player]
	if not profile then
		return 0
	end
	if typeof(amount) ~= "number" or amount ~= amount or amount == 0 then
		return profile.scrip
	end
	profile.scrip = math.clamp(math.floor(profile.scrip + amount), 0, ProgressionConfig.MaxScrip)
	publishProgression(player, profile)
	markChanged(player, profile, false)
	return profile.scrip
end

--[[
	Takes Scrip, and says whether it could.

	Separate from addScrip with a negative amount, and the difference is the
	whole point: this one REFUSES rather than clamping. A price the player cannot
	afford has to come back as a false the caller can turn into "you cannot
	afford that", not as a silent clamp to zero that spends everything they had
	and gives them the thing anyway.
]]
function ProfileService:spendScrip(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return false
	end
	local price = math.floor(amount)
	if profile.scrip < price then
		return false
	end
	profile.scrip -= price
	publishProgression(player, profile)
	--[[ Not structural. `structural` pushes a full ProfileSynced, which carries
	     dollars, owned items and loadouts and does NOT carry Scrip — Scrip rides
	     Attributes.Player and ProgressionSynced, both of which publishProgression
	     has already sent. Asking for one here would be a whole profile over the
	     wire to tell the client something it was not going to read. Same call
	     addScrip makes, for the same reason. ]]
	markChanged(player, profile, false)
	return true
end

--[[ Today's counters, and the day they are for. Handed out by reference on
     purpose — every caller is on the server and reads it to draw or to compare;
     a clone per HUD update would be a table per kill. ]]
function ProfileService:getQuests(player: Player): ({ [string]: number }, number)
	local profile = profiles[player]
	if not profile then
		return {}, 0
	end
	return profile.quests, profile.questDay
end

--[[ Wipes the counters and stamps the new day. Called by ProgressionService when
     it notices the profile's day is not today — which is on load, and again if a
     server outlives a day boundary. ]]
function ProfileService:rollQuests(player: Player, day: number)
	local profile = profiles[player]
	if not profile or typeof(day) ~= "number" or day ~= day then
		return
	end
	local clean = math.max(math.floor(day), 0)
	if profile.questDay == clean then
		return
	end
	profile.quests = {}
	profile.questDay = clean
	markChanged(player, profile, false)
end

-- This week's counters and the week they are for, on getQuests's terms.
function ProfileService:getWeekly(player: Player): ({ [string]: number }, number)
	local profile = profiles[player]
	if not profile then
		return {}, 0
	end
	return profile.weekly, profile.questWeek
end

-- Wipes them and stamps the new week, as rollQuests does for a day.
function ProfileService:rollWeek(player: Player, week: number)
	local profile = profiles[player]
	if not profile or typeof(week) ~= "number" or week ~= week then
		return
	end
	local clean = math.max(math.floor(week), 0)
	if profile.questWeek == clean then
		return
	end
	profile.weekly = {}
	profile.questWeek = clean
	markChanged(player, profile, false)
end

--[[ This account's lifetime totals, as the stored table. Read-only to callers
     by convention — recordLifetime below is the only thing that writes it, so
     that "best" and "total" are decided in one place. ]]
function ProfileService:getLifetime(player: Player): { [string]: number }
	local profile = profiles[player]
	if not profile then
		return LeaderboardConfig.blankLifetime()
	end
	return profile.lifetime
end

--[[
	Folds one round's numbers into the lifetime totals, and says which fields
	actually moved.

	The return is the point. A caller publishing to a global board needs to know
	what changed — a Best that was not beaten must not be written, because
	writing it costs a request to say nothing, and there are three boards and
	four players and a round every fifteen minutes.

	Each field is folded by its own rule: LeaderboardConfig.isBest decides
	whether a number replaces the stored one when it is larger, or adds to it,
	and isLeast whether it is the smaller one that is kept. Getting that
	per-FIELD rather than per-caller is what stops a bad round lowering
	somebody's record and a good one resetting their total.
]]
function ProfileService:recordLifetime(player: Player, row: { [string]: number }?): { [string]: number }
	local profile = profiles[player]
	if not profile or typeof(row) ~= "table" then
		return {}
	end

	local moved: { [string]: number } = {}
	for key, current in profile.lifetime do
		local value = row[key]
		if typeof(value) ~= "number" or value ~= value or value <= 0 then
			continue
		end
		value = math.floor(value)

		local updated: number
		if LeaderboardConfig.isLeast(key) then
			-- 0 is no time set yet, and not a time nobody can beat.
			if current > 0 and value >= current then
				continue
			end
			updated = value
		elseif LeaderboardConfig.isBest(key) then
			if value <= current then
				continue
			end
			updated = value
		else
			updated = current + value
		end

		updated = math.clamp(updated, 0, LeaderboardConfig.MaxValue)
		if updated == current then
			continue
		end
		profile.lifetime[key] = updated
		moved[key] = updated
	end

	if next(moved) then
		publishRecord(player, profile)
		--[[ Not structural: nothing on screen reads these live, and the caller
		     flushes anyway — a round end already writes the profile for the XP
		     it just paid. ]]
		markChanged(player, profile, false)
	end
	return moved
end

--[[ One round's kills by weapon, added to the profile's. An id the game does not
     have and a count that is not a positive number add nothing, so whatever a
     caller hands over cannot leave a row the loader would then have to throw
     away. ]]
function ProfileService:recordWeapons(player: Player, kills: { [string]: number }?)
	local profile = profiles[player]
	if not profile or typeof(kills) ~= "table" then
		return
	end
	local moved = false
	for weaponId, count in kills do
		if
			typeof(weaponId) == "string"
			and WeaponConfig.get(weaponId)
			and typeof(count) == "number"
			and count == count
			and count >= 1
		then
			local total = (profile.weaponKills[weaponId] or 0) + math.floor(count)
			profile.weaponKills[weaponId] = math.min(total, LeaderboardConfig.MaxValue)
			moved = true
		end
	end
	if moved then
		publishRecord(player, profile)
		markChanged(player, profile, false)
	end
end

--[[ The service record as a new table: this account's totals and bests, with its
     kills by class of weapon added. For the owner's own screen, and for anything
     that asks whether a title is earned. ]]
function ProfileService:getRecord(player: Player): { [string]: number }
	return recordOf(profiles[player] or blankProfile())
end

-- The gun with the most kills, and how many. "" and 0 before there are any.
function ProfileService:getFavourite(player: Player): (string, number)
	local profile = profiles[player]
	if not profile then
		return "", 0
	end
	return favouriteOf(profile)
end

--[[ The stored streak and the day it was last claimed on. Both, always: one
     without the other cannot answer any question worth asking. ]]
function ProfileService:getLoginStreak(player: Player): (number, number)
	local profile = profiles[player]
	if not profile then
		return 0, 0
	end
	return profile.loginStreak, profile.loginClaimedDay
end

--[[
	Claims today's login reward, or returns nil because there was nothing to
	claim.

	The DECISION lives here rather than in the caller, and that is the whole
	point of the method. ProgressionService could read the two fields, ask
	ProgressionConfig whether a claim is due, and then write them back — and two
	claim requests arriving in the same frame would both read "yes" before either
	wrote. Reading, deciding and writing in one call with no yield between them
	is what makes a second request on the same day return nil instead of a second
	reward.

	Returns the NEW streak, which is what the reward is looked up from. The
	caller pays; this file does not know what a Dollar is.
]]
function ProfileService:claimLogin(player: Player, day: number): number?
	local profile = profiles[player]
	if not profile or typeof(day) ~= "number" or day ~= day then
		return nil
	end
	local clean = math.max(math.floor(day), 0)

	local pending, streak =
		ProgressionConfig.loginStateFor(clean, profile.loginClaimedDay, profile.loginStreak)
	if not pending then
		return nil
	end

	profile.loginStreak = math.clamp(streak, 1, ProgressionConfig.MaxLoginStreak)
	profile.loginClaimedDay = clean
	--[[ Structural, so the client's own copy of the profile is pushed rather
	     than waiting for whatever redraws next — a streak that visibly does not
	     move after a claim reads as a claim that failed. The DataStore write is
	     the caller's: ProgressionService flushes after paying, the same as it
	     does for a round award, because the flush belongs beside the payment and
	     not beside the counter. ]]
	markChanged(player, profile, true)
	return profile.loginStreak
end

--[[
	Adds to one order's counter, in the day's table or the week's. Returns the new
	progress and whether THIS call is the one that finished it.

	The second return is the whole reason this is a function rather than a table
	write. A quest pays once, and "did it just cross the target" is the only
	question with an answer that cannot be re-derived later: once the counter is
	saved above the target, a server that restarts cannot tell whether the reward
	was ever paid. Crossing is detected here, at the one moment it is knowable.
]]
local function advance(
	player: Player,
	profile: Profile,
	counters: { [string]: number },
	quest: ProgressionConfig.Quest,
	amount: number
): (number, boolean)
	local before = counters[quest.id] or 0
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return before, false
	end
	if before >= quest.target then
		--[[ Already finished and already paid. Not clamped-and-written: a write
		     here would mark the profile dirty on every kill for the rest of a
		     round in which nothing about it changed. ]]
		return before, false
	end

	local after = math.min(before + math.floor(amount), quest.target)
	counters[quest.id] = after
	markChanged(player, profile, false)
	return after, after >= quest.target
end

function ProfileService:addQuestProgress(player: Player, id: string, amount: number): (number, boolean)
	local profile = profiles[player]
	local quest = if profile and typeof(id) == "string" then ProgressionConfig.getQuest(id) else nil
	if not profile or not quest then
		return 0, false
	end
	return advance(player, profile, profile.quests, quest, amount)
end

function ProfileService:addWeeklyProgress(player: Player, id: string, amount: number): (number, boolean)
	local profile = profiles[player]
	local quest = if profile and typeof(id) == "string" then ProgressionConfig.getWeekly(id) else nil
	if not profile or not quest then
		return 0, false
	end
	return advance(player, profile, profile.weekly, quest, amount)
end

function ProfileService:getPassTier(player: Player): number
	local profile = profiles[player]
	return if profile then profile.passTier else 0
end

--[[
	Buys the NEXT tier, or refuses.

	Takes no tier argument, which is the point: the caller cannot ask for tier 12
	while sitting on tier 3. The track is sequential (see ProgressionConfig) and
	the only way to express that safely is to make "next" the only thing that can
	be bought — a tier number crossing a remote is a tier number somebody will
	try to set to 20.
]]
function ProfileService:claimNextPassTier(player: Player): (boolean, string)
	local profile = profiles[player]
	if not profile then
		return false, "notready"
	end
	local wanted = profile.passTier + 1
	if wanted > #ProgressionConfig.PassTrack then
		return false, "complete"
	end
	local cost = ProgressionConfig.passCost(wanted)
	if profile.scrip < cost then
		return false, "cost"
	end
	profile.scrip -= cost
	profile.passTier = wanted

	--[[ Worn immediately. A reward that has to be bought and THEN equipped from
	     a second screen is a reward half the players never wear, and the menu
	     still offers every earlier one — see `setWorn`. ]]
	local reward = ProgressionConfig.PassTrack[wanted]
	if reward.kind == "Accent" then
		profile.accent = reward.id
	elseif not RecordConfig.getTitle(profile.callsign) then
		--[[ ...except over an earned title. Titles are never put on for a player;
		     one that is worn was chosen from the service record, and a tier bought
		     for the next pass reward is not a reason to take it off. The new
		     callsign waits in CAREER, one tap away. ]]
		profile.callsign = reward.id
	end

	publishProgression(player, profile)
	markChanged(player, profile, false)
	return true, "ok"
end

--[[ Wears a reward that has already been claimed, or takes one off with an empty
     id. Checked against `passTier` rather than against a list of what was
     granted, because the track IS the list and a second one would be a second
     thing to keep in step. ]]
function ProfileService:setWorn(player: Player, kind: string, id: string): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	if kind ~= "Callsign" and kind ~= "Accent" then
		return false
	end
	local field = if kind == "Accent" then "accent" else "callsign"
	if typeof(id) ~= "string" then
		return false
	end
	if id ~= "" then
		--[[ Both halves matter. `tier == 0` is an id the track has never carried
		     — a stale client, or a crafted one — and `tier > passTier` is a real
		     reward that has not been paid for yet. Testing only the second lets
		     an unknown id through, because an unknown id scores 0 and 0 is not
		     greater than anything. ]]
		local tier = ProgressionConfig.rewardTier(kind, id)
		local allowed = tier > 0 and tier <= profile.passTier
		--[[ The one way past the track: an earned title (RecordConfig), worn on the
		     counts this profile already keeps, or by an owner, who holds every
		     title by derivation and has nothing written for it. ]]
		if not allowed and tier == 0 and kind == "Callsign" and RecordConfig.getTitle(id) then
			allowed = GameConfig.isOwner(player) or RecordConfig.titleEarned(id, recordOf(profile))
		end
		-- And a name out of LookConfig that is theirs.
		if not allowed and tier == 0 and kind == "Callsign" and LookConfig.Enabled then
			allowed = hasName(profile, id, hasAllLooks(player, profile))
		end
		if not allowed then
			return false
		end
	end
	if profile[field] == id then
		return false
	end
	profile[field] = id
	publishProgression(player, profile)
	markChanged(player, profile, false)
	return true
end

function ProfileService:getGoal(player: Player): string
	local profile = profiles[player]
	return if profile then profile.goal else ""
end

--[[ Pins one Dollar item as what this player is saving for, or unpins with "".
     Not flushed, for setWorn's reason: a preference rides the autosave. Never
     written for an owner, who holds everything by derivation and has nothing
     to save for. ]]
function ProfileService:setGoal(player: Player, id: string): boolean
	local profile = profiles[player]
	if not profile or typeof(id) ~= "string" or #id > 32 or GameConfig.isOwner(player) then
		return false
	end
	if id ~= "" and not goalAllowed(profile, id) then
		return false
	end
	if profile.goal == id and profile.arms.goal == "" then
		return false
	end
	profile.goal, profile.arms.goal = id, ""
	markChanged(player, profile, false)
	return true
end

--[[ EconomyConfig.TourPay, once in a profile's life. Returns what was given: 0 the second time,
     with no profile yet, and for a degraded one, which would forget both the money and that it was
     paid. The mark and the money are one step with nothing between them that can wait, so a
     client that asks a hundred times is given it once. ]]
function ProfileService:payTour(player: Player): number
	local profile = profiles[player]
	if not profile or profile.degraded or profile.tourPaid then
		return 0
	end
	profile.tourPaid = true
	local before = profile.dollars
	profile.dollars = math.clamp(math.floor(before + EconomyConfig.TourPay), 0, EconomyConfig.MaxDollars)
	-- Structural, for the mark: no attribute carries that.
	markChanged(player, profile, true)
	return profile.dollars - before
end

--[[ Marks something owned. Idempotent: granting what a player already has is a
     no-op rather than a second write, so a re-grant on every load costs
     nothing. ]]
function ProfileService:grant(player: Player, itemId: string): boolean
	local profile = profiles[player]
	if not profile or typeof(itemId) ~= "string" or profile.owned[itemId] then
		return false
	end
	profile.owned[itemId] = true
	-- Reached. The shop says SAVED FOR IT from its own memory of the pin.
	if profile.goal == itemId then
		profile.goal = ""
	end
	markChanged(player, profile, true)
	return true
end

-- ── the workbench ───────────────────────────────────────────────────────────

--[[ Whether this player holds that weapon, by whichever road: bought, a pass, a code, or because the game
     is theirs. `owns` is the bought ones alone, which is the shop's question. This one is for whatever
     asks about somebody's guns, and works on a gun of the Brickbattler's Pack like on any other. ]]
function ProfileService:holds(player: Player, weaponId: string): boolean
	local profile = profiles[player]
	return profile ~= nil and unlockedSet(player, profile)[weaponId] == true
end

-- Whether a part, a paint or a charm is theirs, whatever the level of their guns.
function ProfileService:hasOnBench(player: Player, id: string): boolean
	local profile = profiles[player]
	return profile ~= nil and hasOnBench(player, profile, id)
end

function ProfileService:getGunLevel(player: Player, weaponId: string): number
	local profile = profiles[player]
	local gun = if profile then profile.smith.guns[weaponId] else nil
	return (GunsmithConfig.levelFor(if gun then gun.xp else 0))
end

--[[ What is on this player's gun, as the line everything outside a profile uses, and the name on it that
     others may read. "" and "" for a gun nobody has touched, and before the profile is here. ]]
function ProfileService:getGun(player: Player, weaponId: string): (string, string)
	local profile = profiles[player]
	if not profile or not profile.smith.guns[weaponId] then
		return "", ""
	end
	return GunBuild.encode(weaponId, buildOf(player, profile, weaponId)), profile.gunTags[weaponId] or ""
end

local function gunIn(profile: Profile, weaponId: string): Gun
	local gun = profile.smith.guns[weaponId]
	if not gun then
		gun = { xp = 0 }
		profile.smith.guns[weaponId] = gun
	end
	return gun
end

--[[ Marks a part, a paint or a charm as bought. False for one that has no price: nobody owns those, the
     level of a gun is all there is to them. Whoever calls it has taken the money and gives it back when
     the answer is no. ]]
function ProfileService:grantOnBench(player: Player, id: string): boolean
	local profile = profiles[player]
	local definition = GunsmithConfig.item(id)
	if not profile or not definition or definition.price <= 0 or hasOnBench(player, profile, id) then
		return false
	end
	profile.smith.owned[id] = true
	markChanged(player, profile, true)
	return true
end

--[[
	What is on a gun from now on, all of it. False when that is what was on it already, and nothing is
	written then.

	Kept to what may be on it, by the rule it is handed out by. No sync: somebody at the bench changes
	one thing after the other, and GunsmithService sends one for all of them.
]]
function ProfileService:setBuild(player: Player, weaponId: string, raw: any): boolean
	local profile = profiles[player]
	if not profile or not GunsmithConfig.takes(weaponId) then
		return false
	end
	local level = ProfileService:getGunLevel(player, weaponId)
	local build = GunBuild.sanitise(weaponId, raw, function(id)
		local definition = GunsmithConfig.item(id)
		return definition ~= nil and level >= definition.level and hasOnBench(player, profile, id)
	end)
	local gun = profile.smith.guns[weaponId]
	if GunBuild.encode(weaponId, gun) == GunBuild.encode(weaponId, build) then
		return false
	end
	gun = gunIn(profile, weaponId)
	gun.parts, gun.paint, gun.charm = build.parts, build.paint, build.charm
	markChanged(player, profile, false)
	return true
end

--[[ Adds to what a gun has done, and says what it has now, the level it was at and the one it is at. At
     the last level there is nothing left to add, and no write for it. ]]
function ProfileService:addGunXp(player: Player, weaponId: string, amount: number): (number, number, number)
	local profile = profiles[player]
	if not profile or not GunsmithConfig.takes(weaponId) then
		return 0, 1, 1
	end
	local gun = profile.smith.guns[weaponId]
	local xp = if gun then gun.xp else 0
	local before = GunsmithConfig.levelFor(xp)
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or before >= GunsmithConfig.MaxLevel then
		return xp, before, before
	end
	gun = gunIn(profile, weaponId)
	gun.xp = math.min(xp + math.floor(amount), GunsmithConfig.xpFor(GunsmithConfig.MaxLevel))
	markChanged(player, profile, false)
	return gun.xp, before, (GunsmithConfig.levelFor(gun.xp))
end

--[[ What a gun is called: as typed, which is what is saved, and as others may read it. "" takes the name
     off. ]]
function ProfileService:setGunName(player: Player, weaponId: string, raw: string, shown: string): boolean
	local profile = profiles[player]
	if not profile or not GunsmithConfig.takes(weaponId) then
		return false
	end
	local name = GunName.clean(raw)
	local gun = gunIn(profile, weaponId)
	gun.name = if name ~= "" then name else nil
	profile.gunTags[weaponId] = if name ~= "" and shown ~= "" then shown else nil
	markChanged(player, profile, true)
	return true
end

-- Every name that has been typed on this account, by gun: for whoever has them filtered after a load.
function ProfileService:getGunNames(player: Player): { [string]: string }
	local names = {}
	local profile = profiles[player]
	for weaponId, gun in if profile then profile.smith.guns else {} do
		if gun.name then
			names[weaponId] = gun.name
		end
	end
	return names
end

--[[ One of those as Roblox lets others read it. For the session, so nothing to save and no sync: they
     come one after the other, and whoever asks for them sends one when they are all here. ]]
function ProfileService:setGunTag(player: Player, weaponId: string, shown: string)
	local profile = profiles[player]
	if profile then
		profile.gunTags[weaponId] = shown
	end
end

-- Puts the whole profile aside, for lendBench and lendSeason. Every save writes that one from here on.
local function putAside(profile: Profile): any
	local lent = profile.lent
	if not lent then
		lent = { record = deepCopy(serialise(profile, nil)), gunTags = profile.gunTags, bench = false }
		profile.lent = lent
		profile.gunTags = table.clone(profile.gunTags)
	end
	return lent
end

-- And back: everything as it was, whatever has been done with it meanwhile.
local function bringBack(player: Player, profile: Profile)
	local lent = profile.lent :: any
	profile.lent = nil
	-- As a load would read it, and into the same table: half the server holds on to that one.
	local back = migrate(lent.record, GameConfig.isOwner(player)) :: any
	for key in lent.record do
		(profile :: any)[key] = back[key]
	end
	-- These are left out of a record while there is nothing in them.
	profile.goal, profile.weaponKills = back.goal, back.weaponKills
	profile.tourPaid = back.tourPaid
	profile.smith, profile.smithLater, profile.arms = back.smith, back.smithLater, back.arms
	profile.looks, profile.badges, profile.history = back.looks, back.badges, back.history
	profile.season, profile.sheets, profile.told = back.season, back.sheets, back.told
	profile.later, profile.keeps = back.later, back.keeps
	profile.gunTags = lent.gunTags
end

local function lendingChanged(player: Player, profile: Profile)
	publishProgression(player, profile)
	publishRecord(player, profile)
	markChanged(player, profile, true)
end

--[[
	The bench with money and levels nobody earned, for a test in Studio, and back again.

	The whole profile is put aside and is what every save writes meanwhile, so nothing that is bought, here,
	in the shop or on the pass, nothing that is fitted, named or claimed, and nothing that is earned either, is
	there afterwards. False when it was that way already.
]]
function ProfileService:lendBench(player: Player, on: boolean, dollars: number, scrip: number): boolean
	local profile = profiles[player]
	if not profile or not RunService:IsStudio() or isBenchLent(profile) == on then
		return false
	end
	if on then
		putAside(profile).bench = true
		local guns: { [string]: Gun } = {}
		for weaponId in GunsmithConfig.guns() do
			local gun = profile.smith.guns[weaponId]
			local copy: Gun = if gun then table.clone(gun) else { xp = 0 }
			copy.xp = GunsmithConfig.xpFor(GunsmithConfig.MaxLevel)
			guns[weaponId] = copy
		end
		profile.smith = { owned = table.clone(profile.smith.owned), guns = guns, terms = SMITH_TERMS }
		profile.dollars, profile.scrip = dollars, scrip
	else
		bringBack(player, profile)
	end
	lendingChanged(player, profile)
	return true
end

--[[ The same for THE STREET, on the same terms: on, the profile is put aside and addWatts lights lamps nobody has
     earned; off, all is as it was. False when it was that way already, and for "off" while the bench is lent as
     well: that one gives back both. ]]
function ProfileService:lendSeason(player: Player, on: boolean): boolean
	local profile = profiles[player]
	if not profile or not RunService:IsStudio() or (profile.lent ~= nil) == on or isBenchLent(profile) then
		return false
	end
	if on then
		putAside(profile)
	else
		bringBack(player, profile)
	end
	lendingChanged(player, profile)
	return true
end

function ProfileService:isLent(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.lent ~= nil
end

-- ── name cards, colors and badges ───────────────────────────────────────────

--[[ What this player has of LookConfig, and what they wear: { owned = { [id] = true }, worn = { Card, Color,
     Badges } }, new tables. `owned` is everything they may put on, bought or earned. ]]
function ProfileService:getLooks(player: Player): { owned: { [string]: boolean }, worn: Worn }
	local profile = profiles[player]
	if not profile then
		return { owned = {}, worn = {} }
	end
	return looksPayload(player, profile)
end

-- The second half of that alone, for whoever asks at every change (LookService).
function ProfileService:getWorn(player: Player): Worn
	local profile = profiles[player]
	return if profile then wornOf(player, profile) else {}
end

function ProfileService:ownsLook(player: Player, id: string): boolean
	local profile = profiles[player]
	local look = LookConfig.get(id)
	return LookConfig.Enabled
		and profile ~= nil
		and look ~= nil
		and hasLook(profile, look, hasAllLooks(player, profile))
end

--[[
	Buys a card or a color: the level first, then the Scrip, and the one is taken and the other given in one step
	with nothing in it that can wait. So two presses that land together are two whole purchases, and the second
	finds it owned.

	The second answer says what was in the way, in one word, and LookService says it to the player: "notready",
	"unknown" (also while LookConfig is off), "owned", "earned" (it is not for sale), "season" (it lies under a lamp
	of THE STREET), "level", "scrip". Not written out: whoever calls this does that.
]]
function ProfileService:buyLook(player: Player, id: string): (boolean, string?)
	local profile = profiles[player]
	if not profile then
		return false, "notready"
	end
	local look = LookConfig.get(id)
	if not look or not LookConfig.Enabled then
		return false, "unknown"
	elseif hasLook(profile, look, hasAllLooks(player, profile)) then
		return false, "owned"
	elseif look.earn or look.price <= 0 then
		return false, "earned"
	elseif look.season then
		return false, "season"
	elseif ProgressionConfig.resolve(profile.xp) < look.level then
		return false, "level"
	elseif profile.scrip < look.price then
		return false, "scrip"
	end
	profile.scrip -= look.price
	profile.looks.owned[look.id] = true
	profile.keeps = true
	publishProgression(player, profile)
	markChanged(player, profile, true)
	return true, nil
end

--[[ Puts a card or a color on, or takes it off with "". True when that is what is worn from now on, also when it
     was already; false, and nothing changed, for one that is not had or is of another kind. "Badges" is
     wearBadges. No sync, as for a build at the bench: LookService sends one for all of them. ]]
function ProfileService:wearLook(player: Player, kind: string, id: string): boolean
	if kind == "Badges" then
		return ProfileService:wearBadges(player, id)
	end
	local profile = profiles[player]
	if
		not profile
		or not LookConfig.Enabled
		or typeof(id) ~= "string"
		or not table.find(LookConfig.Kinds, kind)
	then
		return false
	end
	if id ~= "" then
		local look = LookConfig.get(id)
		if not look or look.kind ~= kind or not hasLook(profile, look, hasAllLooks(player, profile)) then
			return false
		end
	end
	local worn = profile.looks.worn :: any
	local wanted = if id ~= "" then id else nil
	if worn[kind] == wanted and profile.later.worn[kind] == nil then
		return true
	end
	worn[kind] = wanted
	profile.later.worn[kind] = nil
	profile.keeps = true
	markChanged(player, profile, false)
	return true
end

function ProfileService:getBadges(player: Player): { [string]: boolean }
	local profile = profiles[player]
	return if profile and BadgeConfig.Enabled then table.clone(profile.badges) else {}
end

--[[ Whether somebody who comes in now is there "before Beta", and gets ALPHA SURVIVOR for it. Not once it is out, and
     not on a server of the days before that is still running when somebody comes over from a new one: a server of
     Beta has decided about them, for good. ]]
function ProfileService:isBeforeBeta(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and not BetaConfig.Out and profile.beta == nil
end

-- Whether this load has given them ALPHA SURVIVOR, for having been here before there were badges. See the header.
function ProfileService:hasSurvivedAlpha(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile.survivedAlpha == true
end

--[[ Writes a badge down. True only the first time, which is what BadgeService takes for its word to say so and to
     ask Roblox for theirs. With a profile that could not be read it is theirs for the evening, and the answer is
     yes as well: isDegraded says which it was. Written with the next save, or at once by a flush. ]]
function ProfileService:earnBadge(player: Player, id: string): boolean
	local profile = profiles[player]
	if not profile or not BadgeConfig.Enabled or not BadgeConfig.get(id) or profile.badges[id] then
		return false
	end
	profile.badges[id] = true
	profile.keeps = true
	markChanged(player, profile, false)
	syncSoon(player)
	return true
end

--[[ Pins badges to the card: ids with commas between them, up to BadgeConfig.Worn, and "" for none. Kept to those
     that have been earned, as a build is kept to what is owned; false when that leaves nothing of something. ]]
function ProfileService:wearBadges(player: Player, ids: string): boolean
	local profile = profiles[player]
	if not profile or not BadgeConfig.Enabled or typeof(ids) ~= "string" or #ids > LONGEST_WORN then
		return false
	end
	local wanted = earnedOf(profile, ids)
	if wanted == "" and ids ~= "" then
		return false
	end
	local worn = profile.looks.worn
	local line = if wanted ~= "" then wanted else nil
	if worn.Badges == line and profile.later.worn.Badges == nil then
		return true
	end
	worn.Badges = line
	profile.later.worn.Badges = nil
	profile.keeps = true
	markChanged(player, profile, false)
	return true
end

-- ── THE LONG NIGHT ──────────────────────────────────────────────────────────

--[[ Where this player is on THE STREET, and the stamps on their sheets: new tables, never nil. With no season, and
     before the profile is here, the first is a street with nothing lit but what costs nothing. ]]
function ProfileService:getSeason(player: Player): Season
	local profile = profiles[player]
	return if profile then table.clone(seasonNow(profile)) else blankSeason(SeasonConfig.Id)
end

function ProfileService:getSheets(player: Player): { [string]: { [string]: boolean } }
	local sheets = {}
	local profile = profiles[player]
	for map, stamps in if profile then profile.sheets else {} do
		sheets[map] = table.clone(stamps)
	end
	return sheets
end

--[[ Lights so much of the street, and says what there was before and what there is now, which is the same when nothing
     was added: outside of a season, and for a number that is none. `day` is the day a first round is paid for with
     them, written in the same step, so that it cannot be paid for twice. ]]
function ProfileService:addWatts(player: Player, watts: number, day: number?): (number, number)
	local profile = profiles[player]
	if not profile then
		return 0, 0
	end
	local season = seasonNow(profile)
	local before = season.watts
	if
		not SeasonConfig.isOn(os.time())
		or typeof(watts) ~= "number"
		or watts ~= watts
		or watts < 1
		or watts == math.huge
	then
		return before, before
	end
	season.watts = math.min(before + math.floor(watts), MAX_WATTS)
	if day then
		season.day = storedNumber(day, MAX_QUEST_DAY)
	end
	profile.keeps = true
	markChanged(player, profile, false)
	return before, season.watts
end

--[[ Whether a gift is theirs already. What is stored and not what may be put on: the owner of the game may put on
     everything, and would never see a thing come out of a lamp. ]]
local function hasGift(profile: Profile, gift: SeasonConfig.Gift): boolean
	local id = gift.id or ""
	if gift.kind == "Look" then
		return profile.looks.owned[id] == true
	end
	return gift.kind ~= "Scrip" and profile.smith.owned[id] == true
end

--[[ Puts one gift into the profile, and says what it has become: the thing itself, or SeasonConfig.Instead in Scrip
     (`instead` is then what lies there) for one that is theirs already, and for one this build no longer has. Nobody
     is told and nothing is marked: whoever calls it does that once, after the last of them. ]]
local function give(profile: Profile, gift: SeasonConfig.Gift): any
	local function scrip(amount: number, instead: string?): any
		profile.scrip = math.clamp(math.floor(profile.scrip + amount), 0, ProgressionConfig.MaxScrip)
		return { kind = "Scrip", amount = amount, instead = instead }
	end
	if gift.kind == "Scrip" then
		return scrip(gift.amount or 0)
	end
	local id = gift.id or ""
	local there
	if gift.kind == "Look" then
		there = LookConfig.get(id) ~= nil
	else
		local definition, kind = GunsmithConfig.item(id)
		-- (Without a price a load would take it away again: migrateSmith.)
		there = definition ~= nil and kind == gift.kind and definition.price > 0
	end
	if not there or hasGift(profile, gift) then
		return scrip(SeasonConfig.Instead, id)
	end
	if gift.kind == "Look" then
		profile.looks.owned[id] = true
	else
		profile.smith.owned[id] = true
	end
	return { kind = gift.kind, id = id }
end

-- Both things under a lamp of the first row, as one: `also` is what came with it.
local function giveLamp(profile: Profile, lamp: SeasonConfig.Lamp): any
	local gift = give(profile, lamp.gift)
	if lamp.also then
		gift.also = give(profile, lamp.also)
	end
	return gift
end

local function giftGiven(player: Player, profile: Profile)
	profile.keeps = true
	publishProgression(player, profile)
	markChanged(player, profile, true)
end

--[[ The lamp somebody has pressed, or why it is not to be had, in one word: "notready", "early" (the season is still
     to come), "over" (there is none now), "unknown" (no such lamp), "dark" (not lit yet). ]]
local function lampFor(profile: Profile?, lamp: any): (SeasonConfig.Lamp?, string?)
	if not profile then
		return nil, "notready"
	elseif not SeasonConfig.isOn(os.time()) then
		return nil, if os.time() < SeasonConfig.StartsAt then "early" else "over"
	elseif typeof(lamp) ~= "number" or not SeasonConfig.Lamps[lamp] then
		return nil, "unknown"
	elseif lamp > SeasonConfig.litBy(seasonNow(profile).watts) then
		return nil, "dark"
	end
	return SeasonConfig.Lamps[lamp], nil
end

--[[
	Takes what lies under a lamp that is lit. The bit and the gift are one step with nothing in it that can wait, so a
	client that asks two hundred times is given it once. For the evening with a profile that could not be read, as
	everything that is earned.

	Answers whether it worked, why not in one word (lampFor, and "taken"), and what was given: { kind, id or amount },
	with `also` for a second thing and `instead` where Scrip stands in for one. Not written out: whoever calls this
	does that.
]]
function ProfileService:takeGift(player: Player, lamp: number): (boolean, string?, any?)
	local profile = profiles[player]
	local row, why = lampFor(profile, lamp)
	if not profile or not row then
		return false, why, nil
	end
	local season = seasonNow(profile)
	if SeasonConfig.has(season.taken, lamp) then
		return false, "taken", nil
	end
	season.taken = SeasonConfig.with(season.taken, lamp)
	local gift = giveLamp(profile, row)
	giftGiven(player, profile)
	return true, nil, gift
end

--[[ Buys what lies beside a lit lamp: price, bit and thing in one step, as takeGift. The other words for no are
     "taken" (bought already), "degraded" (nothing is sold to a profile that will not be saved, the bench's rule),
     "owned" and "scrip". What is theirs from elsewhere is never paid for: the lamp is marked and costs nothing. ]]
function ProfileService:buyGift(player: Player, lamp: number): (boolean, string?, any?)
	local profile = profiles[player]
	local row, why = lampFor(profile, lamp)
	local more = if row then row.more else nil
	if not profile or not row or not more then
		return false, why or "unknown", nil
	end
	local season = seasonNow(profile)
	local price = more.price or 0
	if SeasonConfig.has(season.bought, lamp) then
		return false, "taken", nil
	elseif profile.degraded and not profile.lent then
		return false, "degraded", nil
	elseif hasGift(profile, more) then
		season.bought = SeasonConfig.with(season.bought, lamp)
		profile.keeps = true
		markChanged(player, profile, false)
		return false, "owned", nil
	elseif profile.scrip < price then
		return false, "scrip", nil
	end
	profile.scrip -= price
	season.bought = SeasonConfig.with(season.bought, lamp)
	local gift = give(profile, more)
	giftGiven(player, profile)
	return true, nil, gift
end

--[[ What is lit on one street and was not taken, given. True when there was anything. Not for a street nobody has
     been on: its first lamp costs nothing, and everybody who comes long after a season would have a gift of it. ]]
local function handOut(profile: Profile, season: Season, lamps: { SeasonConfig.Lamp }): boolean
	if season.watts <= 0 and season.taken == 0 then
		return false
	end
	local left, given = season.watts, false
	for index, lamp in lamps do
		if left < lamp.cost then
			break
		end
		left -= lamp.cost
		if not SeasonConfig.has(season.taken, index) then
			season.taken = SeasonConfig.with(season.taken, index)
			giveLamp(profile, lamp)
			given = true
		end
	end
	return given
end

--[[
	The end of a season: every gift of the first row that is lit and was not taken is given by itself. True when
	something was. Asked at every load and whenever the day is looked at (ProgressionService.rollOver), and it does
	nothing at all while the season goes on, or with none.

	A season before this one is settled by its own rows, which whoever starts the next leaves in SeasonConfig.Past,
	{ [id] = its Lamps }. One that is not in there is put aside and kept (see the header). What is given is
	marked as taken and the row stays, so an older server that knows that season cannot give it a second time.
]]
function ProfileService:settleSeason(player: Player): boolean
	local profile = profiles[player]
	if not profile or not SeasonConfig.Enabled then
		return false
	end
	local season = seasonNow(profile)
	local given = SeasonConfig.isOver(os.time()) and handOut(profile, season, SeasonConfig.Lamps)
	local aside = profile.later.seasons
	for id, lamps in (SeasonConfig :: any).Past or {} do
		if typeof(aside[id]) == "table" then
			local old = seasonRow(id, aside[id])
			if handOut(profile, old, lamps) then
				aside[id] = old
				given = true
			end
		end
	end
	if given then
		giftGiven(player, profile)
	end
	return given
end

--[[ Puts a stamp on a map's sheet. True only when it is new and has been written down, which is what SheetService
     takes for its word to pay for it. For the evening with a profile that could not be read, as a badge is. ]]
function ProfileService:stamp(player: Player, map: string, stampId: string): boolean
	local profile = profiles[player]
	if
		not profile
		or not SheetConfig.Enabled
		or not SheetConfig.isMap(map)
		or not SheetConfig.get(stampId)
	then
		return false
	end
	local sheet = profile.sheets[map] or {}
	if sheet[stampId] then
		return false
	end
	sheet[stampId] = true
	profile.sheets[map] = sheet
	profile.keeps = true
	markChanged(player, profile, false)
	return true
end

-- ── texts to the owner ──────────────────────────────────────────────────────

local function dayNow(): number
	return math.floor(os.time() / ProgressionConfig.QuestPeriod)
end

--[[ How many texts this player has sent the owner today, and one more. In the profile, so that another server does not
     begin at none again (Economy/FeedbackService). A day ahead of this server's is one whose clock is a little fast,
     as with the orders of the day, and its texts count. ]]
function ProfileService:toldToday(player: Player): number
	local profile = profiles[player]
	local day = dayNow()
	if not profile or (profile.told.day ~= day and profile.told.day ~= day + 1) then
		return 0
	end
	return profile.told.count
end

function ProfileService:addTold(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local count = ProfileService:toldToday(player)
	profile.told = {
		day = if count > 0 then profile.told.day else dayNow(),
		count = math.min(count + 1, MAX_TOLD),
	}
	profile.keeps = true
	markChanged(player, profile, false)
end

-- ── the last rounds ─────────────────────────────────────────────────────────

--[[
	Puts a round at the top of the history, and drops the oldest past HISTORY_ROWS. False when there is no profile
	to put it into, or it is no round this build can show.

	`instead` is the `when` of a row this one takes the place of: somebody lost their connection, which was
	written down as they went, and came back and played it to the end (RoundBook). It is one round. Looked for
	wherever it is by now, because they can have played another one elsewhere in between.
]]
function ProfileService:addHistory(player: Player, row: HistoryRow, instead: number?): boolean
	local profile = profiles[player]
	local clean = historyRow(row)
	if not profile or not clean then
		return false
	end
	local history = profile.history
	if instead then
		for index, old in history do
			if old.when == instead and old.mode == clean.mode and old.map == clean.map and not old.won then
				table.remove(history, index)
				break
			end
		end
	end
	table.insert(history, 1, clean)
	while #history > HISTORY_ROWS do
		table.remove(history)
	end
	profile.keeps = true
	markChanged(player, profile, false)
	syncSoon(player)
	return true
end

-- Newest first. The rows are the profile's own: they are read and never written.
function ProfileService:getHistory(player: Player): { HistoryRow }
	local profile = profiles[player]
	return if profile then table.clone(profile.history) else {}
end

-- ── codes ───────────────────────────────────────────────────────────────────

--[[ Whether this account has already used a code. Normalised on the way in, so
     a stored key written before normalise existed still matches. ]]
function ProfileService:hasRedeemed(player: Player, code: string): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	return profile.redeemed[CodeConfig.normalise(code)] == true
end

--[[
	Records a redemption. False when the profile is missing or the code was
	already used — and that answer is load-bearing rather than informational:
	CodeService takes it as permission to hand over the reward, so a second
	caller racing the first is refused here rather than paying twice.

	Marked structural so it reaches the DataStore. A redemption that lived only
	in memory would evaporate on rejoin, and for a two-hour window that means it
	evaporates for everybody who used it.
]]
function ProfileService:markRedeemed(player: Player, code: string): boolean
	local profile = profiles[player]
	local key = CodeConfig.normalise(code)
	if not profile or key == "" or profile.redeemed[key] then
		return false
	end
	profile.redeemed[key] = true
	-- Both spellings; see the load above for why the dashed one is kept.
	local entry = CodeConfig.get(code)
	if entry then
		profile.redeemed[entry.code] = true
	end
	markChanged(player, profile, true)
	return true
end

--[[ Hands over a pass without Roblox having sold it. The one path by which pass
     entitlement is written to a profile, and it exists because a code grant has
     no other home — see unlockedSet. ]]
function ProfileService:grantPass(player: Player, passId: string): boolean
	local profile = profiles[player]
	if not profile or not PassConfig.known(passId) or profile.passGrants[passId] then
		return false
	end
	profile.passGrants[passId] = true
	markChanged(player, profile, true)
	--[[ After markChanged, so the client has the new unlock set before anything
	     acts on it, and the weapon it is about to be handed is one its own screens
	     already agree it owns. ]]
	ProfileService.unlocked:fire(player, passId)
	return true
end

--[[
	Hands over ONE weapon, permanently, because a code said so.

	The twin of grantPass and it answers on the same signal, because what
	LoadoutService does about either is identical: the set of weapons this player
	may hold just got bigger, so re-arm them. It does not care which road it
	arrived on.

	False when the profile is missing, the id is not a weapon, or it was already
	granted — the last one matters for the same reason it does on an ability: a
	caller that has already spent something needs to know it did not have to.
]]
function ProfileService:grantWeapon(player: Player, weaponId: string): boolean
	local profile = profiles[player]
	if not profile or not WeaponConfig.get(weaponId) or profile.codeWeapons[weaponId] then
		return false
	end
	profile.codeWeapons[weaponId] = true
	markChanged(player, profile, true)
	ProfileService.unlocked:fire(player, weaponId)
	return true
end

-- ── abilities ───────────────────────────────────────────────────────────────

function ProfileService:ownsAbility(player: Player, id: string): boolean
	-- See GameConfig.Owners, and unlockedSet above, which answers the same way.
	if GameConfig.isOwner(player) and AbilityConfig.get(id) ~= nil then
		return true
	end
	local profile = profiles[player]
	return profile ~= nil and profile.abilities[id] == true
end

--[[ The unlocked set. Callers on the server read it to filter or to sanitise;
     nothing mutates it except grantAbility, and an owner is handed a fresh table
     that grantAbility is not holding. See abilitySet. ]]
function ProfileService:getAbilities(player: Player): { [string]: boolean }
	local profile = profiles[player]
	return if profile then abilitySet(player, profile) else {}
end

--[[ Unlocks one permanently. False when the profile is missing, the id is not
     an ability, or it was already owned — the last one matters, because a
     caller that has already taken the money needs to know it did not have to. ]]
function ProfileService:grantAbility(player: Player, id: string): boolean
	local profile = profiles[player]
	if not profile or not AbilityConfig.get(id) or profile.abilities[id] then
		return false
	end
	profile.abilities[id] = true
	if profile.goal == id then
		profile.goal = ""
	end
	markChanged(player, profile, true)
	return true
end

--[[ What the player takes into a round, which is now a property of the loadout
     they are taking rather than of the account. Everything that asks this — the
     HUD, the input dispatch, AbilityService's own validation — keeps asking the
     same question and gets an answer that changes when they switch kits. ]]
function ProfileService:getAbilitySlots(player: Player): { string }
	return LoadoutConfig.abilitiesOf(self:activeLoadout(player))
end

--[[
	Equips an ability in a slot, or clears it with "".

	Re-sanitised against what the player OWNS rather than trusting the caller,
	because the caller is a remote handler and the id came off the wire. The
	whole list goes through sanitiseSlots rather than just the one entry, so
	equipping an ability that is already in the other slot moves it instead of
	duplicating it.
]]
function ProfileService:setAbilitySlot(player: Player, slot: number, id: string): boolean
	local profile = profiles[player]
	if not profile or not AbilityConfig.isSlot(slot) then
		return false
	end
	if id ~= "" and not abilitySet(player, profile)[id] then
		return false
	end

	--[[ Written into the ACTIVE loadout, which is where equipped abilities live.
	     The ability panel and the loadout screen therefore edit the same thing
	     through two different doors, and neither has to know the other exists.

	     withAbility owns the move-rather-than-duplicate rule; sanitise re-checks
	     ownership against the profile rather than trusting the caller, because
	     the id came off a wire. ]]
	local index = LoadoutConfig.clampIndex(profile.active)
	local next_ = LoadoutConfig.withAbility(profile.loadouts[index], slot, id)
	--[[ editableSet, not unlockedSet: this edits an ABILITY, and it must not be
	     able to change a weapon as a side effect. See editableSet. ]]
	local cleaned =
		LoadoutConfig.sanitise(next_, editableSet(player, profile, index), abilitySet(player, profile))
	if LoadoutConfig.equal(profile.loadouts[index], cleaned) then
		return false
	end

	profile.loadouts[index] = cleaned
	syncAbilityMirror(profile)
	markChanged(player, profile, true)
	return true
end

function ProfileService:getLoadouts(player: Player): { LoadoutConfig.Loadout }
	local profile = profiles[player]
	return if profile then profile.loadouts else LoadoutConfig.sanitiseAll(nil, nil)
end

--[[ The loadout this player spawns with. Sanitised again on the way out, not
     out of paranoia: a weapon can leave the catalogue between a save and a
     spawn, and this is the last point at which that can be caught before
     somebody spawns holding nothing. ]]
function ProfileService:activeLoadout(player: Player): LoadoutConfig.Loadout
	local profile = profiles[player]
	if not profile then
		return LoadoutConfig.sanitise(nil, nil)
	end
	return LoadoutConfig.sanitise(
		profile.loadouts[profile.active],
		unlockedSet(player, profile),
		abilitySet(player, profile)
	)
end

function ProfileService:setLoadout(player: Player, index: number, loadout: any): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local slot = LoadoutConfig.clampIndex(index)
	--[[ Also editableSet. A client sending back the loadout it was drawing —
	     which is what the picker does on every edit, one slot changed and the
	     other two carried over — must not lose the other two because a pass has
	     not resolved yet. A weapon it does NOT already hold is still refused. ]]
	local cleaned =
		LoadoutConfig.sanitise(loadout, editableSet(player, profile, slot), abilitySet(player, profile))
	if LoadoutConfig.equal(profile.loadouts[slot], cleaned) then
		return false
	end
	-- Whoever puts another gun where one is waited for does not wait any more.
	local wishes = profile.arms.wishes[slot]
	if wishes then
		for key in table.clone(wishes) do
			if cleaned[key] ~= profile.loadouts[slot][key] then
				wishes[key] = nil
			end
		end
		profile.arms.wishes[slot] = if next(wishes) then wishes else nil
	end
	profile.loadouts[slot] = cleaned
	--[[ An edit to the ACTIVE loadout can have changed its abilities, and the
	     mirror is what the ability panel is reading. Refreshed unconditionally
	     rather than only when slot == active: the cost is two table reads and
	     the alternative is a branch that is wrong the first time somebody makes
	     the active index change in the same breath. ]]
	syncAbilityMirror(profile)
	markChanged(player, profile, true)
	return true
end

--[[
	Renames one loadout.

	Sanitised on arrival rather than trusted: the client's TextBox has a length
	limit and a filter of its own, and both are a courtesy to the player rather
	than a property of the wire. See LoadoutConfig.sanitiseName, which is also
	where the rule that these names are OWNER-ONLY is written down.

	Returns false for a no-op so the caller does not mark a profile dirty and
	spend a datastore write on somebody clicking into a field and back out.
]]
function ProfileService:setLoadoutName(player: Player, index: number, name: any): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local slot = LoadoutConfig.clampIndex(index)
	local cleaned = LoadoutConfig.sanitiseName(name, slot)
	if profile.loadoutNames[slot] == cleaned then
		return false
	end
	profile.loadoutNames[slot] = cleaned
	markChanged(player, profile, true)
	return true
end

function ProfileService:setActiveLoadout(player: Player, index: number): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local wanted = LoadoutConfig.clampIndex(index)
	if profile.active == wanted then
		return false
	end
	profile.active = wanted
	--[[ Switching kits switches abilities with them — that is the whole point of
	     them living on the loadout — so the mirror the ability panel and the HUD
	     read has to follow the switch. ]]
	syncAbilityMirror(profile)
	markChanged(player, profile, true)
	return true
end

--[[ Whether this session's profile is running in memory only. The shop reads it
     to say so rather than letting a player buy things that will not be there
     tomorrow without warning them. ]]
function ProfileService:isDegraded(player: Player): boolean
	local profile = profiles[player]
	return profile == nil or profile.degraded
end

--[[ Forces a save now. For anything that has just done something a player would
     be upset to lose — a purchase — rather than waiting up to half a minute for
     the autosave to come round. ]]
function ProfileService:flush(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	return saveProfile(player, profile, false)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function ProfileService:init()
	--[[ GetDataStore itself can throw — in Studio with API access off, and in
	     any context where the service is unavailable. Everything past here is
	     written to work without it. ]]
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok and result then
		store = result
		storeAvailable = true
	else
		warnOnce(
			"nostore",
			"DataStores are unavailable, so nothing will be saved this session. "
				.. "In Studio, tick Game Settings > Security > Enable Studio Access to API Services."
		)
	end

	for _, player in Players:GetPlayers() do
		loadProfile(player)
	end
	serviceTrove:connect(Players.PlayerAdded, loadProfile)
	serviceTrove:connect(Players.PlayerRemoving, releaseProfile)

	--[[ A profile can finish loading before its client has finished booting, in
	     which case the sync above fired into a listener that did not exist yet.
	     The client asks once when it is ready; a request for a profile that has
	     not loaded is answered by the load itself, a moment later. ]]
	--[[ Throttled, because it is a client-triggered full-profile send and there
	     is nothing stopping a crafted client asking for one every frame. Once a
	     second is far more than the one call a booting client actually makes. ]]
	local lastRequestAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	serviceTrove:connect(Remotes.Event.RequestProfile.OnServerEvent, function(player: Player)
		local now = os.clock()
		if lastRequestAt[player] and now - lastRequestAt[player] < REQUEST_COOLDOWN then
			return
		end
		lastRequestAt[player] = now
		ProfileService:sync(player)
	end)
end

function ProfileService:start()
	--[[
		The autosave, and the lock heartbeat: they are the same write.

		One loop at 1Hz rather than a thread per player, and each player carries
		their own due time from whenever they joined — so four players on a full
		server are saved at four different moments rather than handing the
		DataStore four writes in the same frame every AUTOSAVE_INTERVAL.

		A CLEAN profile is written as often as a changed one, because the write
		is also the lock refresh: a player who buys nothing for ten minutes must
		not have their lock go stale underneath them and get stolen by the next
		server they join.
	]]
	serviceTrove:add(task.spawn(function()
		--[[ Reused rather than reallocated: this runs once a second forever, and
		     a fresh table per tick is a table per second for the life of the
		     server to hold at most four players. ]]
		local due: { Player } = {}

		while true do
			task.wait(1)
			local now = os.clock()

			--[[
				Collected FIRST, then saved.

				saveProfile yields — UpdateAsync is a network call — and yielding
				inside `for player, profile in profiles` is a real hazard rather
				than a stylistic one: a player joining during that yield adds a
				key to the table being traversed, which is undefined in Lua and
				shows up as "invalid key to 'next'" at some later, unrelated
				moment.
			]]
			table.clear(due)
			for player, profile in profiles do
				if not profile.degraded and now >= (dueAt[player] or 0) then
					table.insert(due, player)
				end
			end

			for _, player in due do
				--[[ Re-read: this player may have left, or been saved and
				     released, while an earlier save in this same batch yielded. ]]
				local profile = profiles[player]
				if profile and not profile.degraded then
					dueAt[player] = os.clock() + AUTOSAVE_INTERVAL
					--[[ A clean profile is written as often as a changed one,
					     and asks for it: that write is what keeps the lock
					     fresh, and saveProfile would discard it otherwise. ]]
					saveProfile(player, profile, false, not profile.dirty)
				end
			end
		end
	end))

	--[[
		The shutdown save.

		BindToClose gets a few seconds before the server is killed, and it is the
		only chance to release locks — without it every player who was online at
		a shutdown waits out LOCK_TTL before they can play again. Saves run in
		parallel because the budget is wall-clock, not work.

		Everybody still here is released, and everything already on its way is
		waited for (inFlight): the last player to leave is usually why the server
		is closing, and their own release is then the only write there is.
	]]
	game:BindToClose(function()
		if RunService:IsStudio() then
			return
		end
		-- Collected first: a release yields, and a player can leave while it does.
		for player, profile in table.clone(profiles) do
			-- Final, so the autosave loop, still running through these seconds,
			-- cannot land a lock-refreshing write after it.
			task.spawn(letGo, player, profile)
		end
		-- Roblox ends the server at thirty, whatever is still on its way.
		local deadline = os.clock() + 27
		while inFlight > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

function ProfileService:destroy()
	for player in profiles do
		releaseProfile(player)
	end
	serviceTrove:destroy()
end

Registry.register("ProfileService", ProfileService)

return ProfileService
