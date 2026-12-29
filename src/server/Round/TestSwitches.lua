--!nonstrict
--[[
	TestSwitches — Studio-only shortcuts to the things a round takes minutes to
	show, and two switches that keep a solo test alive long enough to see them.

	── WHY ──────────────────────────────────────────────────────────────────────
	Three things in this game can only be seen late in a fifteen-minute
	Classic round. An enchantment book needs a boss killed, and the first boss
	is wave 5. The Tank's rock needs a Tank, and a solo Tank has to be survived
	long enough to throw one. Last Light needs the last forty seconds of the
	final wave. A tester driving Studio had to live through each of those before
	they could look at it. FL_DebugTest shows each one in seconds instead, and
	always through the code a round uses, so what they look at is what a round
	would show.

	A tester who drives Studio through scripts cannot aim or shove, either: an
	idle survivor is down about fifty seconds into wave 1, and a special that
	pins one holds them for good, so a Campaign round or a restock check could
	not be walked through alone at all. God keeps every survivor up whatever
	the game does to them. Calm takes the horde away and keeps it away, bosses
	excepted, so a Tank or a book can still be asked for on top.

	And the item restock cannot be called by hand at all: Studio's command bar
	gets its own copy of every module, not the running game's, so a tester
	who asked it to restock reached a LevelService with no map and no team.
	Restock runs the round's own restock and says what each section did.

	── HOW ──────────────────────────────────────────────────────────────────────
	FL_DebugEvent's pattern (RandomEventDirector:debugEvent), exactly: a
	Workspace attribute set from the command bar in the Server view of a Play
	session, listened to only when RunService:IsStudio(), cleared first in case
	Edit mode left a value, and cleared again the moment it is read, so setting
	the same value twice does it twice. Every refusal is printed with its
	reason. Outside Studio nothing listens, and isGod() and isCalm() only ever
	answer false, so the published game behaves exactly as it would without
	this file.

	  Book          the next of EnchantConfig.All (EMBER, FROSTBITE, LEECH,
	                SAVAGE, then round again), 8 studs in front of the first
	                live survivor, through EnchantService:dropBook
	  Book:<id>     that one, by id or display name, in any case
	  Tank          a Tank through DirectorService:releaseBoss, the call a boss
	                wave makes, so it is placed out of sight, hunts the team and
	                throws rocks as a wave's would; refused while one is alive
	  Special       the next special infected, bosses too, 24 studs in front of
	                the first live survivor, to look at how it moves; round
	                again after the last. Special:<name> that one. Calm may be
	                on: it lets this one through
	  Dark          wave 13's lights now (Events/DarkWave)
	  LastLight     Last Light now, on its own clock, recording nothing
	                (ExtractionService:debugRun, which owns the whole of it)
	  Restock       the real restock now, through LevelService:restockItems
	                (the call a breather makes, without its wave's item
	                roll), then one line per item section: its pads, what it
	                placed, and why it placed no more
	  LootRoom      Zombieville's loot room open now: every generator that is still
	                dead is powered, through the puzzle's own code
	                (PuzzleService:debugPowerAll), so the gate goes, the lamps come
	                on, the weapon and the money can be taken and the horde comes.
	                Calm first, for pictures in peace
	  God           switches God mode on or off; God:on and God:off set it
	                outright. No survivor takes damage, goes down or dies from
	                anything the game does, and nobody already down bleeds out
	  Calm          Calm mode the same way (Calm:on, Calm:off). Turning it on
	                removes every infected that is up except the bosses, and
	                while it is on nothing but a boss spawns
	  Wall          the wave's next wall now: the howl, 3.5 seconds, and they come
	                (DirectorService:callSurge). Wall:fake the howl that nothing
	                follows, with the wall 14 to 20 seconds later. In Classic and
	                Campaign, while a wave is on
	  Crying        the Witch, put down now the way the break before her wave does:
	                far off, out of everybody's sight, and only her crying says so
	                (Special:Witch puts one in front of you instead)
	  Nest          a sleeper nest now, where the Director would lay one, with its
	                breathing. From wave 4 on
	  EndRound      ends the running round now as a Victory (EndRound:win too),
	                or EndRound:wipe as a team wipe, through
	                RoundService:endRound, so the results poster and everything
	                after it are a real ending's. A Campaign win skips the finale
	                and the escape film; with two or more in it and nobody dead it
	                is NOBODY LEFT BEHIND
	  Voice:<moment>  one line a survivor says by himself, now, by the last
	                player to have joined; the moments are the keys of
	                CalloutConfig.Auto (Pinned, Thanks, Special and so on)
	  Words:<answer>  what Roblox's filter says of a line off the message wheel, which in a
	                Studio always lets everything pass: Words:silent it does not answer,
	                Words:blocked it takes words out. The line is not said, and whoever
	                chose it reads why. Words:off asks Roblox again
	  Poses         stand-in survivors in every pose (Round/PoseLineup), and
	                down/hang/pin/up switches for a real survivor; Poses:off
	                clears everything it made
	  Models        the things this game builds in code, in rows, each with its
	                name over it, to be looked at and nothing else
	                (Round/ModelLineup); Models:<group> one group closer up,
	                Models:off all of it gone
	  Tour          WALLY SHOWS YOU AROUND (UI/TourController) from its first
	                card, to everybody in the server, whoever they are; for
	                somebody in a round, once they are back in the menu.
	                Tour:paid shows the card that comes after a first round.
	                Neither writes a mark, and neither pays anything
	  Intro         the film a Campaign round opens with, now, on every screen in
	                the server, in any mode and in the lobby too
	                (Round/Campaign/Intro). Nothing waits for it. Intro:BigSkip
	                with the large SKIP a first round can have (IntroConfig.FirstRound)
	  Stairs        where everybody stands on the first steps that are counted for
	                Roblox (Economy/StairsService), and why somebody is not on them.
	                Stairs:new counts everybody here as new from now on, in the
	                Output, to see the steps come
	  Voices        the voices the TV in that film could have, one after another,
	                with their numbers on the screen (the client's
	                Effects/Intro/VoiceTryout); Voices:Newsreader, Voices:Dana
	                or Voices:Advert one row of them. Again to stop it

	  Puzzle:<kind>[:<level>]  in a Campaign round, what a light tower asks for
	                before it lights: Fuse, Code, Switches, Fuel, Key, or one of the
	                boards (CampaignConfig.TowerPuzzles.PanelKinds), as hard as it
	                would be or at a level from 1 to 5. A tower that is sealed asks
	                for it at once, and so does every one that unlocks after it.
	                Puzzle:off as each round deals them

	  Smith         the workbench with everything open: every gun of everybody in
	                the server is at its last level, and they have 60,000 Dollars
	                and 5,000 Scrip to buy it empty with (Smith:on, Smith:off).
	                Nothing of it is saved, nor anything else that is earned while
	                it is on: Smith:off puts back what they had. The owner, who has
	                every part there without buying it, has to buy those then as
	                well, so that buying can be looked at. Paint and charms the
	                owner always buys

	  Season:<watts>  so many watts on THE STREET for everybody in the server, to look at the lamps and
	                take what lies there (Season:900). With no season in the game one begins today,
	                here and until it is taken back. Nothing of it is saved, nor anything else that is
	                earned while it is on: Season:off puts back what they had (while Smith is on as
	                well, Smith:off does)

	  Badge:<id>    the card of that badge (Config/BadgeConfig), on every screen here, as if it had just been
	                earned; Badge:before the one card for everything done before there were badges, with
	                all of them on it. Nobody gets one by it

	  Beta:<days>   the strip at the top of the main menu as it is so many days before Beta goes out
	                (Config/BetaConfig), Beta:0 as it is without a day, Beta:off as it really is

	  Bouncer       three made-up people have just left this server, one of them with everything the
	                server can notice about somebody, to look at REMOVED AND BANNED (WHO IS HERE, for
	                an owner of the game). Every button works; Studio itself bans nobody

	  Guns:<percent>  every gun does so much of its damage to the zombies from now
	                on, to find out while playing how strong they ought to be.
	                Guns:70 is weaker by a third, Guns:100 what the game has.
	                Blades, bombs and fire are not touched
	  Hard:<difficulty>  the next Classic or Campaign round is Easy, Medium, Hard or
	                Devil, whatever is voted, and only that one; the vote is
	                held all the same. Hard:off takes it back
	  TankHealth:<percent>  the same for the health of every Tank that comes from
	                now on. One that is up keeps his

	  Watch         what the server has noticed about how everybody here moves (Security/MoveWatch), a line
	                each. Watch:act puts back whoever it notices from now on, as it will once that is
	                switched on; Watch:on only counts again, Watch:off looks at nobody

	God, Calm, Guns, TankHealth, Words, Watch and Puzzle stay set, and Smith and Season until they are switched off or
	the session ends (Economy/GunsmithService, which gives it to whoever joins as
	well). They are plain values in this file, off when every Play session
	starts, never saved and never replicated. The services they change ask
	isGod(), isCalm(), gunShare() and tankShare() by name at the moment it
	matters, a read cheap enough for the damage path, and check
	RunService:IsStudio() themselves, so nothing left in memory could reach a
	live game:

	  SurvivorService  damage(), the downed and hanging clocks, a ledge's
	                   catch, and the Humanoid.Died handler, which turns a
	                   death the engine causes (the void, a Brickbattle tool)
	                   into a respawn at a spawn point
	  InfectedService  spawn(), the one door every infected comes through
	  DamageService    applyDamage(), for a bullet or a pellet
	  DirectorService  its spawn queue, before any placement search

	Neither ends with the round, so every wave 1 says which are still on.
	That line starts "[TestSwitches] FL_DebugTest" like every other line
	here, so an Output filtered on FL_DebugTest shows it too.

	See docs/RANDOM_EVENTS.md, "Studio test switches".
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BadgeConfig = require(Shared.Config.BadgeConfig)
local CalloutConfig = require(Shared.Config.CalloutConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)

local GA = Attributes.Game

-- Which service answers a switch that is about Classic's extras (Config/ClassicConfig).
local CLASSIC = table.freeze({
	job = "JobService",
	boards = "BoardService",
	stage = "StageService",
	gold = "FindService",
	morning = "AtmosphereService",
	stairs = "StairsService", -- (Not Classic's, and it answers the same way.)
}) :: { [string]: string }

local TestSwitches = {}

local serviceTrove = Trove.new()

--[[ How far in front of the survivor a book lands: a couple of steps, so it is
     seen whole and in the open rather than from on top of it. ]]
local BOOK_AHEAD = 8

--[[ And how far off a special stands: near enough to see its hands, and far enough
     to see it come. ]]
local SPECIAL_AHEAD = 24

--[[ How far short of a wall a book stops when one is nearer than BOOK_AHEAD. A
     book dropped through a wall is a book in the next room. ]]
local WALL_GAP = 2

--[[ How far down the floor under that spot is looked for. Enough for a step,
     a kerb or a slope; past it the spot is over a drop and goes as it is. ]]
local FLOOR_SEARCH = 20

--[[ DirectorService's own name for a boss request in its spawn queue (its
     SOURCE_BOSS). Only ever read through its _queuedCount, and a rename only
     turns the queue check off. ]]
local BOSS_SOURCE = "boss"

--[[ Which of EnchantConfig.All the next plain "Book" drops. It moves on only
     when a book actually lands, so a refused press does not skip one. ]]
local nextBook = 1

-- And which of the special infected the next plain "Special" puts down.
local nextSpecial = 1

--[[ God and Calm. Plain booleans, read by the services they change through
     isGod() and isCalm() below. They start false with every server, so with
     every Play session, and only debugTest writes them, which refuses outside
     Studio and is only ever called from a listener that exists only in
     Studio. Nothing saves them and nothing replicates them. ]]
local godOn = false
local calmOn = false

-- What Guns and TankHealth are set to, as a share of what the game has. The same rules.
local shares = { Guns = 1, TankHealth = 1 }

-- What Words is set to, "silent" or "blocked", or nil. The same rules.
local wordsAre: string? = nil

local function report(value: string, text: string)
	print(string.format("[TestSwitches] FL_DebugTest %q: %s", value, text))
end

local function refuse(value: string, why: string): string
	print(string.format("[TestSwitches] FL_DebugTest %q refused: %s", value, why))
	return "refused"
end

local function rounded(position: Vector3): string
	return string.format(
		"(%d, %d, %d)",
		math.round(position.X),
		math.round(position.Y),
		math.round(position.Z)
	)
end

--[[ "a", "a and b", "a, b and c". ]]
local function listed(items: { string }): string
	if #items <= 1 then
		return items[1] or ""
	end
	return table.concat(items, ", ", 1, #items - 1) .. " and " .. items[#items]
end

--[[ A round in progress with somebody up: the test FL_DebugEvent makes, and
     for the same reason. Prep is refused as well, because wave 1 starting
     clears every book and resets the Director's budget. ]]
local function roundIsLive(): boolean
	if Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress then
		return false
	end
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return false
	end
	return #survivors:getAliveSurvivors() > 0
end

local NO_ROUND = "no round is in progress with a survivor up; start one and wait for wave 1"

-- ── Book ────────────────────────────────────────────────────────────────────

local function enchantNames(): string
	local names = {}
	for _, id in EnchantConfig.All do
		local enchant = EnchantConfig.get(id)
		table.insert(names, if enchant then enchant.displayName else id)
	end
	return table.concat(names, ", ")
end

--[[ The enchantment "Book:<name>" asks for, by id or display name, any case. ]]
local function enchantNamed(name: string): string?
	local wanted = string.lower(name)
	for _, id in EnchantConfig.All do
		local enchant = EnchantConfig.get(id)
		if string.lower(id) == wanted or (enchant and string.lower(enchant.displayName) == wanted) then
			return id
		end
	end
	return nil
end

--[[ The first live survivor with a body, in join order so the same player is
     picked every press, and that body's root. ]]
local function firstSurvivor(): (Player?, BasePart?)
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return nil, nil
	end
	local alive = survivors:getAliveSurvivors()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and RigUtil.getRoot(character)
		if root and table.find(alive, player) then
			return player, root
		end
	end
	return nil, nil
end

--[[ Where a book lands: `away` studs along the way the survivor faces,
     level, or short of a wall that is nearer, and on the floor under that
     spot. A point ON the floor rather than at chest height, because dropBook
     looks for the floor itself from some way above the point it is given, and
     from the floor that search starts under a low ceiling (a Backrooms one is
     about twelve studs up) instead of on top of it. Survivors and the horde
     are looked through, never at. ]]
local function bookSpot(root: BasePart, away: number): (Vector3, number)
	local look = root.CFrame.LookVector
	local level = Vector3.new(look.X, 0, look.Z)
	level = if level.Magnitude > 0.1 then level.Unit else Vector3.new(0, 0, -1)

	local ignore: { Instance } = {}
	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getSurvivorCharacters) == "function" then
		for _, character in survivors:getSurvivorCharacters() do
			table.insert(ignore, character)
		end
	end
	if root.Parent then
		table.insert(ignore, root.Parent)
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	--[[ Collidable things only: a trigger volume or a puzzle zone is not a
	     wall, and stopping short of one would put the book at the survivor's
	     feet. ]]
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	params.RespectCanCollide = true

	local origin = root.Position
	local ahead = away
	local wall = Workspace:Raycast(origin, level * away, params)
	if wall then
		ahead = math.max((wall.Position - origin).Magnitude - WALL_GAP, 1)
	end
	local spot = origin + level * ahead
	local floor = Workspace:Raycast(spot, Vector3.new(0, -FLOOR_SEARCH, 0), params)
	return if floor then floor.Position else spot, ahead
end

local function dropBook(value: string, named: string?): string
	local enchantId
	if named then
		enchantId = enchantNamed(named)
		if not enchantId then
			return refuse(
				value,
				string.format("no enchantment is called %q; they are %s", named, enchantNames())
			)
		end
	else
		enchantId = EnchantConfig.All[nextBook]
	end
	local enchants = Registry.find("EnchantService")
	if not enchants or typeof(enchants.dropBook) ~= "function" then
		return refuse(value, "EnchantService is not registered, so nothing can drop a book")
	end
	if not roundIsLive() then
		return refuse(value, NO_ROUND)
	end
	local player, root = firstSurvivor()
	if not player or not root then
		return refuse(value, "no live survivor has a body right now; set it again in a moment")
	end

	local spot, ahead = bookSpot(root, BOOK_AHEAD)
	local model = enchants:dropBook(spot, enchantId, nil)
	if not model then
		return refuse(value, string.format("EnchantService:dropBook(%q) placed nothing", enchantId))
	end
	if not named then
		nextBook = nextBook % #EnchantConfig.All + 1
	end

	local enchant = EnchantConfig.get(enchantId)
	local name = if enchant then enchant.displayName else enchantId
	local article = if string.find(name, "^[AEIOUaeiou]") then "an" else "a"
	local upcoming = EnchantConfig.get(EnchantConfig.All[nextBook])
	local studs = math.floor(ahead + 0.5)
	report(
		value,
		string.format(
			"dropped %s %s book %d stud%s in front of %s, at %s%s; it vanishes after %d s, as a boss's does. "
				.. "The next Book is %s",
			article,
			name,
			studs,
			if studs == 1 then "" else "s",
			player.Name,
			rounded(model:GetPivot().Position),
			if ahead < BOOK_AHEAD then " (a wall was nearer)" else "",
			EnchantConfig.Drop.Lifetime,
			if upcoming then upcoming.displayName else tostring(EnchantConfig.All[nextBook])
		)
	)
	return "done"
end

-- ── Voice ───────────────────────────────────────────────────────────────────

-- A line of CalloutConfig.Auto, past all of its waits (VoiceService:debugSay).
local function sayLine(value: string, moment: string?): string
	local voices = Registry.find("VoiceService")
	local said = if voices then voices:debugSay(moment or "") else nil
	if not said then
		local keys = {}
		for _, voice in CalloutConfig.Auto do
			table.insert(keys, voice.key)
		end
		return refuse(value, "the moments are " .. listed(keys))
	end
	report(value, string.format("%q", said))
	return "done"
end

-- What the filter says of a line off the wheel (SurvivorService's lineRefused).
local function setWords(value: string, argument: string?): string
	local wanted = string.lower(argument or "")
	if wanted ~= "silent" and wanted ~= "blocked" and wanted ~= "off" then
		return refuse(value, "it is Words:silent, Words:blocked or Words:off")
	end
	wordsAre = if wanted == "off" then nil else wanted
	report(
		value,
		if wordsAre
			then "no line off the wheel is said until Words:off"
			else "Roblox is asked about each line again"
	)
	return "done"
end

-- ── Special ─────────────────────────────────────────────────────────────────

local function specialKinds(): { string }
	local kinds = {}
	for id, definition in InfectedConfig.all() do
		if definition.isSpecial then
			table.insert(kinds, id)
		end
	end
	table.sort(kinds)
	return kinds
end

--[[ One special infected where it can be watched. Through InfectedService:spawn, so it is the
     one a round has, brain and all; the only things it skips are the Director's budget and its
     rule that nothing may appear in sight. ]]
local function putSpecial(value: string, named: string?): string
	local kinds = specialKinds()
	local kind: string? = kinds[(nextSpecial - 1) % #kinds + 1]
	if named then
		local wanted = string.lower((string.gsub(named, "%s", "")))
		kind = nil
		for _, id in kinds do
			if string.lower(id) == wanted then
				kind = id
			end
		end
	end
	if not kind then
		return refuse(
			value,
			string.format("no special is called %q; they are %s", tostring(named), listed(kinds))
		)
	end
	local infected = Registry.find("InfectedService")
	if not infected or typeof(infected.spawn) ~= "function" then
		return refuse(value, "InfectedService is not registered, so nothing can be put down")
	end
	if not roundIsLive() then
		return refuse(value, NO_ROUND)
	end
	local player, root = firstSurvivor()
	if not player or not root then
		return refuse(value, "no live survivor has a body right now; set it again in a moment")
	end

	local spot, ahead = bookSpot(root, SPECIAL_AHEAD)
	local toward = Vector3.new(root.Position.X, spot.Y, root.Position.Z)
	local facing = if (toward - spot).Magnitude > 0.5 then CFrame.lookAt(spot, toward) else CFrame.new(spot)
	-- Calm is what somebody has on who wants to look at one in peace, so it is off for this one.
	local calm = calmOn
	calmOn = false
	local ok, model = pcall(infected.spawn, infected, kind, spot, facing)
	calmOn = calm
	if not ok or typeof(model) ~= "Instance" then
		return refuse(
			value,
			string.format(
				"InfectedService put no %s down (%s); as many may be up as may be at once",
				kind,
				tostring(model)
			)
		)
	end
	if not named then
		nextSpecial = nextSpecial % #kinds + 1
	end
	report(
		value,
		string.format(
			"put a %s %d studs in front of %s, at %s%s. The next Special is %s; God:on keeps you up while you look",
			kind,
			math.floor(ahead + 0.5),
			player.Name,
			rounded(spot),
			if ahead < SPECIAL_AHEAD then " (a wall was nearer)" else "",
			kinds[(nextSpecial - 1) % #kinds + 1]
		)
	)
	return "done"
end

-- ── Tank ────────────────────────────────────────────────────────────────────

--[[ How many bosses are waiting in the Director's spawn queue, or nil when
     that cannot be asked. Any boss: the queue does not tell a Tank from a
     Witch, so a wave's Witch counts as well as a Tank. A queued boss arrives
     when it finds a spot out of everyone's sight or, while its kind is at its
     ceiling, when one of its kind dies. A read and nothing more. It is what
     keeps a second press from queueing a second Tank behind one that is still
     waiting: releaseBoss never retries, and its header says why a retry loop
     on top of it is how a round gets four Tanks. ]]
local function queuedBosses(director: any): number?
	if typeof(director._queuedCount) ~= "function" then
		return nil
	end
	local ok, count = pcall(director._queuedCount, director, BOSS_SOURCE)
	return if ok and typeof(count) == "number" then count else nil
end

--[[ How many spawn requests the Director has dropped from a full queue, or
     nil when that cannot be read. Its _enqueue refuses a request while
     MAX_QUEUED_SPAWNS (DirectorService.MaxQueuedSpawns) are already waiting
     and counts it here, and releaseBoss does not look at the refusal, so a
     Tank asked for into a full queue is neither placed nor queued. Read
     before and after the call; nothing on that path yields, so the
     Director's own report, which empties the count on its tick, cannot run
     in between. ]]
local function droppedSpawns(director: any): number?
	local dropped = director._dropped
	return if typeof(dropped) == "number" then dropped else nil
end

--[[ How far a placed Tank stands from the nearest survivor, for the line. ]]
local function nearestSurvivor(position: Vector3): number?
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getSurvivorCharacters) ~= "function" then
		return nil
	end
	local best: number? = nil
	for _, character in survivors:getSurvivorCharacters() do
		local root = RigUtil.getRoot(character)
		if root then
			local distance = (root.Position - position).Magnitude
			if not best or distance < best then
				best = distance
			end
		end
	end
	return best
end

--[[
	A Tank through DirectorService:releaseBoss, the call RoundService makes at
	the top of a boss wave, refusing up front whatever would leave the press
	unanswered, so it either places a Tank now or says exactly why not.

	Nobody with a body is refused because releaseBoss would only queue the
	Tank until somebody had one. A Tank already standing, and a boss already
	waiting in the queue, are this switch's own rules, not releaseBoss's:
	releaseBoss places a second Tank beside a living one while the Tank
	ceiling has room, as a wave's pack does (only the Director's flow
	schedule waits for the last Tank to die, and wave rounds switch that
	off), and queues a second boss behind a waiting one. One at a time keeps a
	test readable: one body to watch, one source of rocks.

	The one queue left is releaseBoss's own: nowhere out of everyone's sight
	this instant, which fixes itself the moment somebody turns, and the line
	says to wait for it rather than set Tank again.
]]
local function releaseTank(value: string): string
	local director = Registry.find("DirectorService")
	if not director or typeof(director.releaseBoss) ~= "function" then
		return refuse(value, "DirectorService is not registered, so no boss can be released")
	end
	local infected = Registry.find("InfectedService")
	if not infected or typeof(infected.getCount) ~= "function" then
		return refuse(value, "InfectedService is not registered, so nothing can spawn")
	end
	if not roundIsLive() then
		return refuse(value, NO_ROUND)
	end
	if typeof(director.isActive) == "function" and not director:isActive() then
		return refuse(
			value,
			"the Director is switched off (prep, a scoreboard or the lobby), so nothing it queues would arrive"
		)
	end
	local alive = infected:getCount(Enums.Infected.Tank)
	if alive > 0 then
		return refuse(
			value,
			if alive == 1
				then "a Tank is already alive; kill it first"
				else string.format("%d Tanks are already alive; kill them first", alive)
		)
	end
	local before = queuedBosses(director)
	if before and before > 0 then
		return refuse(
			value,
			"a boss of any kind (a Tank or a Witch alike) is already waiting in the Director's spawn queue; it "
				.. "arrives when it finds a spot out of everyone's sight or, if its kind is at its ceiling, when "
				.. "one of its kind dies, and a second press would queue a second Tank behind it"
		)
	end
	local survivors = Registry.find("SurvivorService")
	if
		not survivors
		or typeof(survivors.getSurvivorCharacters) ~= "function"
		or #survivors:getSurvivorCharacters() == 0
	then
		return refuse(
			value,
			"nobody has a body this instant (a respawn?), and releaseBoss needs one to keep the Tank out of "
				.. "sight; set it again in a moment"
		)
	end

	local droppedBefore = droppedSpawns(director)
	local model = director:releaseBoss(Enums.Infected.Tank)
	if model then
		local root = RigUtil.getRoot(model)
		local at = if root then root.Position else model:GetPivot().Position
		local distance = nearestSurvivor(at)
		report(
			value,
			string.format(
				"released a Tank at %s%s; it hunts the team and throws rocks as a wave's Tank does",
				rounded(at),
				if distance
					then string.format(", %d studs from the nearest survivor", math.floor(distance))
					else ""
			)
		)
		return "done"
	end

	--[[ Nil is "not yet" or "never", and the Director's own counts tell them
	     apart. A placement that found nowhere out of sight is queued and
	     arrives. A request that met a full queue was dropped there. A rig that
	     could not be built is dropped with DirectorService's own warning. ]]
	local droppedAfter = droppedSpawns(director)
	if droppedBefore and droppedAfter and droppedAfter > droppedBefore then
		--[[ The cap read from the Director rather than copied here, so the line
		     cannot go on quoting an old number after the cap is changed. ]]
		local cap = director.MaxQueuedSpawns
		local waiting = if typeof(cap) == "number"
			then string.format("%d requests already waiting", cap)
			else "as many requests already waiting as it holds"
		return refuse(
			value,
			"releaseBoss found nowhere to stand the Tank, and the Director's spawn queue was full ("
				.. waiting
				.. ": a panic event, or a horde with nowhere out of sight to stand either), so the "
				.. "request was dropped rather than queued and nothing will arrive. Set Tank again once "
				.. "the horde is getting through"
		)
	end
	local after = queuedBosses(director)
	if after == nil then
		report(
			value,
			"releaseBoss placed no Tank this instant, and the Director's queue cannot be read to say why: "
				.. "either nowhere was out of everyone's sight (it is then queued and walks in when somebody "
				.. "turns; do not set Tank again), the queue was full and dropped it, or the rig could not be "
				.. "built (DirectorService warns above)"
		)
		return "queued"
	end
	if after > (before or 0) then
		local why = director._starvedReason
		report(
			value,
			string.format(
				"releaseBoss found nowhere out of everyone's sight right now%s, so the Director queued the Tank: "
					.. "it walks in when it finds a spot out of everyone's sight, so turn round or step behind "
					.. "cover, and it waits for one until it is placed or the round ends. Do not set Tank again, "
					.. "or a second one follows it",
				if typeof(why) == "string" and why ~= "" then " (" .. why .. ")" else ""
			)
		)
		return "queued"
	end
	--[[ With the dropped count unreadable, a full queue looks exactly like
	     this too, and only the warning above (or its absence) tells them
	     apart. ]]
	return refuse(
		value,
		string.format(
			"releaseBoss placed nothing and queued nothing: InfectedService could not build the Tank's rig "
				.. "(see DirectorService's warning above)%s",
			if droppedBefore == nil
				then "; with no warning there, the spawn queue was full and dropped it"
				else ""
		)
	)
end

-- ── Last Light ──────────────────────────────────────────────────────────────

--[[ ExtractionService runs the whole of it and says why it will not: what
     counts as a round it can run in, the pad, the clock and putting it all
     back are its own business, and a second copy of any of that here would
     be a second answer to disagree with the first. ]]
local function runLastLight(value: string): string
	local extraction = Registry.find("ExtractionService")
	if not extraction or typeof(extraction.debugRun) ~= "function" then
		return refuse(value, "ExtractionService is not registered, so there is no Last Light to run")
	end
	local ok, started, text = pcall(extraction.debugRun, extraction)
	if not ok then
		return refuse(value, "ExtractionService:debugRun threw: " .. tostring(started))
	end
	if started ~= true then
		return refuse(value, tostring(text))
	end
	report(
		value,
		"Last Light is running: "
			.. tostring(text)
			.. ". The countdown on screen still shows the real round time, and this run records nothing"
	)
	return "done"
end

-- ── Wave 13's lamps ─────────────────────────────────────────────────────────

-- THE LIGHTS ARE GOING, now, whatever the wave: the lamps one by one, or the sky on a map without any.
local function runDark(value: string): string
	local dark = Registry.find("DarkWave")
	if not dark or not dark:now() then
		return refuse(
			value,
			"no round in progress with a survivor up, a blackout has the lamps, or it is going on already"
		)
	end
	report(value, "the lights are going, as in wave 13; everything is put back in under a minute")
	return "done"
end

-- ── End the round ───────────────────────────────────────────────────────────

--[[
	Ends the running round through RoundService:endRound, the call every round
	ends by, so the results poster and everything after it (the vote and the
	lobby countdown, or the main menu) are exactly what a real ending gets.

	It is for checking what happens after a round without playing one out:
	fifteen minutes for a Classic win, and a Campaign round has to light
	every tower and survive the finale. A command bar cannot call endRound
	itself, because it gets its own copy of the game's modules, not the ones
	running the round. A Campaign win this way skips the finale and the escape
	film; the poster still says ESCAPED for everybody in the round, as the
	end without a film does.

	Its rewards are real as well, and the line it prints says so. endRound
	pays them (money, XP, the leaderboard stats; a win pays the most), and
	with Studio API access on they are saved: ProgressionService flushes the
	profile there and then (ProfileService's autosave runs in Studio too),
	and LeaderboardService writes its stores, Studio or not. So a tester's
	own profile keeps whatever these rounds pay.
]]
local function endTheRound(value: string, argument: string?): string
	local round = Registry.find("RoundService")
	if not round or typeof(round.endRound) ~= "function" or typeof(round.isRunning) ~= "function" then
		return refuse(value, "RoundService is not registered, so there is no round to end")
	end
	local word = string.lower(argument or "")
	local outcome = if word == "" or word == "win"
		then Enums.RoundState.Victory
		elseif word == "wipe" then Enums.RoundState.TeamWipe
		else nil
	if outcome == nil then
		return refuse(
			value,
			string.format(
				"%q is neither win nor wipe; EndRound takes win, wipe, or nothing for a win",
				argument
			)
		)
	end
	if not round:isRunning() then
		return refuse(value, "no round is running (the prep counts); start one first")
	end
	local mode = if typeof(round.getMode) == "function" then tostring(round:getMode()) else "running"
	round:endRound(outcome)
	report(
		value,
		string.format(
			"ended the %s round as %s, through RoundService:endRound; the results poster and the "
				.. "post-round flow follow as after a real ending. Its rewards are real too: the round's "
				.. "money, XP and leaderboard stats are paid, and saved to your profile and the leaderboards "
				.. "when Studio API access is on",
			mode,
			if outcome == Enums.RoundState.Victory then "a Victory" else "a team wipe"
		)
	)
	return "done"
end

-- ── God and Calm ────────────────────────────────────────────────────────────

--[[
	Whether God is on: no survivor takes damage, goes down or dies from
	anything the game does, and nobody already down bleeds out. SurvivorService
	asks at each of the places that happens.

	The read of one boolean, because the first of those places is the damage
	path. The caller checks RunService:IsStudio() itself as well, after this
	and so only while it is true: the switch can only be thrown in Studio, and
	the guard does not take that on trust.
]]
function TestSwitches.isGod(): boolean
	return godOn
end

--[[ Whether Calm is on: nothing but a boss spawns. InfectedService:spawn and
     the Director's spawn queue ask, with the same Studio check of their own. ]]
function TestSwitches.isCalm(): boolean
	return calmOn
end

-- What Roblox's filter is to say of a line off the wheel: "silent", "blocked", or nil for what it really says.
function TestSwitches.wordsAnswer(): string?
	return wordsAre
end

-- What a gun's damage and a Tank's health are to be multiplied by. One, unless somebody is trying them out.
function TestSwitches.gunShare(): number
	return shares.Guns
end

function TestSwitches.tankShare(): number
	return shares.TankHealth
end

local function setShare(value: string, which: string, argument: string?): string
	local percent = tonumber((string.gsub(argument or "", "%%$", "")))
	if not percent or percent ~= percent or percent < 10 or percent > 1000 then
		return refuse(
			value,
			string.format(
				"it takes percent of what the game has, from 10 to 1000: %s:70, or %s:100 for none of it. It is at %d",
				which,
				which,
				math.round(shares[which] * 100)
			)
		)
	end
	shares[which] = percent / 100
	report(
		value,
		if which == "Guns"
			then string.format(
				"every gun does %d%% of its damage to the zombies from now on",
				math.round(percent)
			)
			else string.format("every Tank from now on has %d%% of his health", math.round(percent))
	)
	return "done"
end

--[[ What a God or Calm value asks for: "on" or "off" in any case, or nothing
     to turn it over. Nil and the reason for anything else. ]]
local function wantedState(current: boolean, argument: string?): (boolean?, string?)
	if argument == nil then
		return not current, nil
	end
	local word = string.lower(argument)
	if word == "on" then
		return true, nil
	elseif word == "off" then
		return false, nil
	end
	return nil, string.format("%q is neither on nor off", argument)
end

local function setGod(value: string, argument: string?): string
	local wanted, why = wantedState(godOn, argument)
	if wanted == nil then
		return refuse(value, tostring(why) .. "; God takes on, off, or nothing to turn it over")
	end
	local already = if wanted == godOn then " (it already was)" else ""
	godOn = wanted
	if wanted then
		report(
			value,
			"God is ON"
				.. already
				.. ": no survivor takes damage, goes down or dies from anything the game does, nobody already "
				.. "down bleeds out, and a marked ledge stands a survivor back on its lip instead of hanging "
				.. "them. It stays on through every round until God:off"
		)
	else
		report(value, "God is OFF" .. already .. ": survivors take damage, go down and bleed out again")
	end
	return "done"
end

local function setSmith(value: string, argument: string?): string
	local gunsmith = Registry.find("GunsmithService")
	if not gunsmith then
		return refuse(value, "there is no GunsmithService")
	end
	local wanted, why = wantedState(gunsmith:isTest(), argument)
	if wanted == nil then
		return refuse(value, tostring(why) .. "; Smith takes on, off, or nothing to turn it over")
	end
	local count = gunsmith:setTest(wanted)
	local whom = string.format("%d player%s", count, if count == 1 then "" else "s")
	if wanted then
		report(
			value,
			"the workbench is open for "
				.. whom
				.. ": every gun at its last level, $60,000 and 5,000 Scrip. Nothing of it is saved"
		)
	else
		report(value, whom .. " have back what they really had")
	end
	return "done"
end

local function setSeason(value: string, argument: string?): string
	local street = Registry.find("SeasonService")
	if not street then
		return refuse(value, "there is no SeasonService")
	end
	local ok, text = street:debug(argument)
	if not ok then
		return refuse(value, text)
	end
	report(value, text)
	return "done"
end

local function setBouncer(value: string): string
	local bouncer = Registry.find("BouncerService")
	if not bouncer then
		return refuse(value, "there is no BouncerService")
	end
	local ok, text = bouncer:debug()
	if not ok then
		return refuse(value, text)
	end
	report(value, text)
	return "done"
end

--[[ How the Calm line names a kind: its id split into words where the case
     changes ("BacteriaMonster" is "Bacteria Monster"), and the plurals a
     plain "s" gets wrong. ]]
local IRREGULAR_PLURALS = table.freeze({ Witch = "Witches" })
local function singularOf(kind: string): string
	return (string.gsub(kind, "(%l)(%u)", "%1 %2"))
end
local function pluralOf(kind: string): string
	return IRREGULAR_PLURALS[kind] or (singularOf(kind) .. "s")
end

--[[
	Every infected that is up, off the board, except the bosses, and what went.

	Through InfectedService:despawnAll, one kind at a time: the quiet removal
	the round's own reset uses, so nothing here is a kill. No kill credit, no
	XP, no gore and no death signal for anything to answer, and the counts the
	Director paces against go down with every body. A special holding
	somebody lets go of them on the way out (its onDespawn), a sleeper's nest
	finds itself empty and is forgotten, and Versus sends a played body's
	player back to being a ghost. The bosses stay: a Tank or a Witch on the
	board is something a tester asked for, or a wave sent on purpose.
]]
local function clearHorde(): string
	local infected = Registry.find("InfectedService")
	if
		not infected
		or typeof(infected.getCount) ~= "function"
		or typeof(infected.despawnAll) ~= "function"
	then
		return "InfectedService is not registered, so nothing was removed"
	end
	local kinds = {}
	for kind in InfectedConfig.all() do
		table.insert(kinds, kind)
	end
	table.sort(kinds)

	local removed, bosses = {}, {}
	for _, kind in kinds do
		local definition = InfectedConfig.get(kind)
		local count = infected:getCount(kind)
		if count <= 0 or not definition then
			continue
		end
		local named = string.format("%d %s", count, if count == 1 then singularOf(kind) else pluralOf(kind))
		if definition.isBoss then
			table.insert(bosses, named)
		else
			infected:despawnAll(kind)
			table.insert(removed, named)
		end
	end
	return string.format(
		"%s%s",
		if #removed > 0 then "removed " .. listed(removed) else "nothing was up to remove",
		if #bosses > 0 then " (the bosses stay: " .. listed(bosses) .. ")" else ""
	)
end

local function setCalm(value: string, argument: string?): string
	local wanted, why = wantedState(calmOn, argument)
	if wanted == nil then
		return refuse(value, tostring(why) .. "; Calm takes on, off, or nothing to turn it over")
	end
	local already = if wanted == calmOn then " (it already was)" else ""
	calmOn = wanted
	if not wanted then
		report(value, "Calm is OFF" .. already .. ": the Director spawns again from its next beat")
		return "done"
	end
	--[[ Set first, then swept: nothing between the two can spawn, and from
	     here every spawn but a boss's is refused. ]]
	report(
		value,
		"Calm is ON"
			.. already
			.. ": "
			.. clearHorde()
			.. ". Nothing but a boss spawns until Calm:off: no horde, no specials, no panic waves, no "
			.. "sleepers. Tank and Special still work"
	)
	return "done"
end

-- ── Restock ─────────────────────────────────────────────────────────────────

--[[ "1 pad", "3 pads", "2 stretches". ]]
local function countOf(count: number, noun: string, plural: string?): string
	return string.format("%d %s", count, if count == 1 then noun else (plural or noun .. "s"))
end

--[[ Which section a restock report row is: its container, and for one
     stretch of a container cut along the route, which stretch and the
     stretch of route (flow) it covers. ]]
local function sectionName(row: { [string]: any }): string
	local stretch = row.stretch
	if typeof(stretch) == "table" then
		return string.format(
			"%q stretch %d of %d (route %d-%d)",
			tostring(row.name),
			stretch.index,
			stretch.count,
			math.round(stretch.from),
			math.round(stretch.to)
		)
	end
	return string.format("%q (an area, around route %d)", tostring(row.name), math.round(row.flow or 0))
end

--[[ What a row's section did, and why it did no more: a section that was
     not offered, from what restockItems saw; one that was, from what
     ItemPlacer rolled and built. There is no cooldown and no per-kind cap
     in a restock to report: the roll, the free pads, the distance and the
     builds are everything that limits one. ]]
local function sectionVerdict(row: { [string]: any }, window: number): string
	if row.allClaimed then
		return "not restocked: every pad in it is claimed for the round (Wally's, a light tower's or a "
			.. "puzzle prop's), so it is left out"
	end
	if not row.offered then
		if typeof(row.stretch) == "table" then
			return string.format(
				"not restocked: too far from the team. No survivor is in it or the stretch next to it (the "
					.. "nearest is %s away, %d studs along the route)",
				countOf(row.apart or 0, "stretch", "stretches"),
				math.round(row.gap or 0)
			)
		end
		return string.format(
			"not restocked: too far from the team, %d studs ahead of the furthest survivor (an area restocks "
				.. "up to %d ahead, and anywhere behind)",
			math.round(row.ahead or 0),
			window
		)
	end

	local lead = if row.fallback
		then "restocked as the nearest section that could take stock, because none near the team could; "
		else "restocked: "
	local rolled, placed, failed = row.rolled or 0, row.placed or 0, row.failed or 0
	if rolled == 0 then
		return lead .. "placed nothing, because no pad in it was free (each holds stock or is claimed)"
	end
	local why
	if failed > 0 then
		why = string.format(
			"%d of its roll failed to build (ItemPlacer and PlaceholderFactory say which item and why, once a "
				.. "server, so look higher in the Output)",
			failed
		)
	elseif placed >= rolled then
		why = string.format(
			"that was its whole roll: %d, from %d to %d (a hurt team rolls nearer %d)",
			rolled,
			row.rolledFrom or rolled,
			row.rolledTo or rolled,
			row.rolledTo or rolled
		)
	else
		why = string.format("it rolled %d and ran out of free pads first", rolled)
	end
	return string.format("%splaced %d. No more because %s", lead, placed, why)
end

--[[
	The real restock, now, and what it did section by section.

	LevelService:restockItems with a report table: the call a breather makes
	when its wave's item roll comes up (and the Airdrop and a solved puzzle
	make without one), so this places items exactly where and how many a
	breather would, and the lines say what each section's pads held, what it
	placed and why no more. The wave's item roll and the NO AMMO DROPS
	modifier are not asked, as the Airdrop does not ask them: the point is
	to see the restock itself.

	Prep counts as a round here, unlike for Book and Tank: the prep restock
	is one of the things worth checking, and nothing at wave 1 takes items
	away.
]]
local function runRestock(value: string): string
	local level = Registry.find("LevelService")
	if not level or typeof(level.restockItems) ~= "function" then
		return refuse(value, "LevelService is not registered, so nothing can restock")
	end
	if not Registry.find("ItemPlacer") then
		return refuse(value, "ItemPlacer is not registered, so no pad can be stocked")
	end
	local state = Workspace:GetAttribute(GA.RoundState)
	if state ~= Enums.RoundState.Starting and state ~= Enums.RoundState.InProgress then
		return refuse(
			value,
			"no round is running; start one (prep counts) so the map and the team are where a restock would "
				.. "find them"
		)
	end

	local result: { [string]: any } = {}
	local ok, offered = pcall(level.restockItems, level, result)
	if not ok then
		return refuse(value, "LevelService:restockItems threw: " .. tostring(offered))
	end
	local rows = if typeof(result.sections) == "table" then result.sections else {}
	if #rows == 0 then
		return refuse(
			value,
			"this map has no FL_ItemSpawn pads, so there is nothing to restock (its own item folders refill "
				.. "by themselves; see docs/MAPS_AND_CRATES.md)"
		)
	end

	local window = tonumber(result.window) or 0
	local placed, holding, claimed = 0, 0, 0
	local fellBack = false
	for index, row in rows do
		placed += row.placed or 0
		holding += (row.held or 0) + (row.placed or 0)
		claimed += row.claimed or 0
		fellBack = fellBack or row.fallback == true
		report(
			value,
			string.format(
				"section %d of %d, %s: %s (%d claimed for the round, %d holding stock, %d free); %s",
				index,
				#rows,
				sectionName(row),
				countOf(row.padCount or 0, "pad"),
				row.claimed or 0,
				row.held or 0,
				row.free or 0,
				sectionVerdict(row, window)
			)
		)
	end

	local flows = {}
	for _, flow in (if typeof(result.flows) == "table" then result.flows else {}) do
		table.insert(flows, tostring(math.round(flow)))
	end
	-- The fallback's one section is by definition not near the team, so the
	-- summary must not call it that.
	report(
		value,
		string.format(
			"offered %d of %d sections, %s (survivors at route %s), and placed %s. The pads now hold %s, and "
				.. "%s claimed for the round. A breather does this only when its wave's item roll comes up; this "
				.. "switch skips that roll, as the Airdrop does",
			tonumber(offered) or 0,
			#rows,
			if fellBack
				then "counting the nearest that could take stock, because none of the map's own near the team could"
				else "the ones near the team",
			if #flows > 0 then listed(flows) else "0",
			countOf(placed, "item"),
			countOf(holding, "item"),
			if claimed == 1 then "1 pad is" else string.format("%d pads are", claimed)
		)
	)
	return "done"
end

-- The wave's next wall, or the false alarm before it, without waiting for either.
local function callWall(value: string, argument: string?): string
	local director = Registry.find("DirectorService")
	if not director or not director:getWaveStep() then
		return refuse(
			value,
			"no wave with a wall is on: it takes Classic or Campaign, and a wave that has begun"
		)
	end
	local fake = string.lower(argument or "") == "fake"
	if argument and argument ~= "" and not fake then
		return refuse(value, "Wall takes fake, or nothing")
	end
	local before = director:getWaveStep()
	director:callSurge(fake)
	report(
		value,
		if before == "Warn" or before == "Surge"
			then "a wall is on its way already"
			elseif fake then "the howl goes up now, and nothing follows it for 14 to 20 seconds"
			else "the howl goes up now, and the wall 3.5 seconds after it"
	)
	return "done"
end

-- The loot room of the generators, as if the last of them had just been powered.
local function openLootRoom(value: string): string
	if not roundIsLive() then
		return refuse(value, NO_ROUND)
	end
	local puzzles = Registry.find("PuzzleService")
	local player = firstSurvivor()
	if not puzzles or not player then
		return refuse(value, "no live survivor has a body right now; set it again in a moment")
	end
	local done, text = puzzles:debugPowerAll(player)
	if not done then
		return refuse(value, text)
	end
	report(value, text .. ". The [LootRoom] line from the round's start says what stands in it")
	return "done"
end

-- Two of the frights that are no random event (those are FL_DebugEvent's), each through the call a round makes.
local function runFright(value: string, key: string): string
	if not roundIsLive() then
		return refuse(value, NO_ROUND)
	end
	if key == "nest" then
		local sleepers = Registry.find("SleeperService")
		if not sleepers or not sleepers:forceNest() then
			return refuse(
				value,
				"no nest: it takes a wave from 4 on, an ammo crate or an item pad 70 to 220 studs away that nobody "
					.. "can see, and fewer than two nests already"
			)
		end
		report(
			value,
			"a nest is being laid; the [Sleepers] line says how far off, and you hear it from 70 studs"
		)
		return "done"
	end
	local director = Registry.find("DirectorService")
	local model = director and director:releaseBoss(Enums.Infected.Witch)
	local far = if model then nearestSurvivor(model:GetPivot().Position) else nil
	report(
		value,
		if far
			then string.format(
				"she sits and cries %d studs away, at %s",
				math.floor(far),
				rounded(model:GetPivot().Position)
			)
			else "nowhere to hide her just now; she comes as soon as there is, or in 25 seconds wherever nobody looks"
	)
	return "done"
end

-- ── Puzzle ──────────────────────────────────────────────────────────────────

-- What the light towers of a Campaign ask for (CampaignService:testPuzzle, Campaign/TowerPuzzleDeal).
local function setPuzzle(value: string, argument: string?): string
	local Deal = require(script.Parent.Campaign.TowerPuzzleDeal)
	local campaign = Registry.find("CampaignService")
	if not campaign then
		return refuse(value, "CampaignService is not registered")
	end
	local named, wanted = string.match(argument or "", "^([^:]*):?(.*)$")
	named = string.match(named or "", "^%s*(.-)%s*$")
	if string.lower(named) == "off" then
		report(value, campaign:testPuzzle(nil, nil))
		return "done"
	end
	local name = Deal.named(named)
	if not name then
		local known = table.clone(CampaignConfig.TowerPuzzles.Ladder.Walks)
		table.move(Deal.boards(), 1, #Deal.boards(), #known + 1, known)
		return refuse(value, "it is Puzzle:<kind>, Puzzle:<kind>:<level> or Puzzle:off, of " .. listed(known))
	end
	local level = nil
	if wanted ~= "" then
		level = tonumber(wanted)
		if not level or level % 1 ~= 0 or level < 1 or level > Deal.Levels then
			return refuse(value, string.format("the level is 1 to %d", Deal.Levels))
		end
	end
	report(value, campaign:testPuzzle(name, level))
	return "done"
end

-- ── Hard ────────────────────────────────────────────────────────────────────

-- How hard the next round is to be, without a vote on it (DifficultyVoteService:want).
local function setHard(value: string, argument: string?): string
	local vote = Registry.find("DifficultyVoteService")
	if not vote or not HardnessConfig.Enabled then
		return refuse(value, "there is no vote on the difficulty here (HardnessConfig.Enabled)")
	end
	local asked = string.lower(argument or "")
	if asked == "off" then
		vote:want(nil)
		report(value, "the next round is what it is voted to be")
		return "done"
	end
	for _, id in HardnessConfig.Order do
		if string.lower(id) == asked then
			vote:want(id)
			report(value, "the next Classic or Campaign round is " .. id .. ", whatever is voted")
			return "done"
		end
	end
	return refuse(
		value,
		"it is Hard:<difficulty> or Hard:off, of " .. listed(table.clone(HardnessConfig.Order))
	)
end

-- ── the switch ──────────────────────────────────────────────────────────────

--[[
	Does what one FL_DebugTest value asks, or says why not, and returns what
	happened: "done", "queued" (a Tank waiting for a spot out of sight) or
	"refused". Studio only, here as well as at the listener, so nothing can
	reach it in a live game. See the header for the values.
]]
function TestSwitches:debugTest(value: string): string
	if not RunService:IsStudio() then
		return refuse(value, "test switches only run in Studio")
	end
	local head, tail = string.match(value, "^([^:]*):(.*)$")
	local key = string.lower((string.gsub(head or value, "[%s_%-]", "")))
	local argument = if tail then string.match(tail, "^%s*(.-)%s*$") else nil
	if key == "book" then
		return dropBook(value, if argument and argument ~= "" then argument else nil)
	end
	if key == "special" then
		return putSpecial(value, if argument and argument ~= "" then argument else nil)
	end
	if not tail and key == "tank" then
		return releaseTank(value)
	end
	if not tail and key == "lastlight" then
		return runLastLight(value)
	end
	if not tail and key == "dark" then
		return runDark(value)
	end
	if not tail and key == "restock" then
		return runRestock(value)
	end
	if key == "god" then
		return setGod(value, argument)
	end
	if key == "calm" then
		return setCalm(value, argument)
	end
	if key == "smith" then
		return setSmith(value, argument)
	end
	if key == "season" then
		return setSeason(value, argument)
	end
	if key == "bouncer" then
		return setBouncer(value)
	end
	if key == "guns" then
		return setShare(value, "Guns", argument)
	end
	if key == "tankhealth" then
		return setShare(value, "TankHealth", argument)
	end
	if key == "hard" then
		return setHard(value, argument)
	end
	if key == "wall" then
		return callWall(value, argument)
	end
	if not tail and (key == "crying" or key == "nest") then
		return runFright(value, key)
	end
	if not tail and key == "lootroom" then
		return openLootRoom(value)
	end
	if key == "puzzle" then
		return setPuzzle(value, argument)
	end
	if key == "endround" then
		return endTheRound(value, argument)
	end
	if key == "voice" then
		return sayLine(value, argument)
	end
	if key == "words" then
		return setWords(value, argument)
	end
	--[[ The survivor poses' Studio lineup (Round/PoseLineup) owns every Poses
	     value and says what it did or why not; this only routes and prints. ]]
	if key == "poses" then
		local status, text = require(script.Parent.PoseLineup).run(value, argument)
		if status == "refused" then
			return refuse(value, text)
		end
		report(value, text)
		return status
	end
	-- And the models to look at (Round/ModelLineup), the same way.
	if key == "models" then
		local status, text = require(script.Parent.ModelLineup).run(value, argument)
		if status == "refused" then
			return refuse(value, text)
		end
		report(value, text)
		return status
	end
	if key == "badge" then
		local before = argument == "before"
		if not before and not BadgeConfig.get(argument) then
			return refuse(
				value,
				"it is Badge:before, or Badge:<" .. table.concat(BadgeConfig.Order, ", ") .. ">"
			)
		end
		Remotes.Event.BadgeEarned:FireAllClients({
			ids = if before then table.clone(BadgeConfig.Order) else { argument },
			before = before,
		})
		report(value, "shown to everybody; nobody has earned one by it")
		return "done"
	end
	if key == "beta" then
		local days = tonumber(argument)
		if argument ~= "off" and not (days and days >= 0 and days <= 99 and days % 1 == 0) then
			return refuse(value, "it is Beta:<days>, Beta:0 for no day, or Beta:off")
		end
		Workspace:SetAttribute(GA.DebugBeta, if argument == "off" then nil else days)
		report(
			value,
			"the strip at the top of the menu, for everybody here; nobody's badge or profile is touched"
		)
		return "done"
	end
	if key == "tour" then
		local which = string.lower(argument or "")
		if which ~= "" and which ~= "paid" then
			return refuse(value, "it is Tour, or Tour:paid")
		end
		Remotes.Event.ShowTour:FireAllClients(if which == "paid" then "Paid" else "Start")
		report(value, "shown to everybody in the menu; no mark is written and nothing is paid")
		return "done"
	end
	-- The film before a Campaign round, which the clients play and Round/Campaign/Intro asks them for.
	if key == "intro" then
		local status, text = require(script.Parent.Campaign.Intro).show(argument)
		if status == "refused" then
			return refuse(value, text)
		end
		report(value, text)
		return status
	end
	-- The voices of that film's TV, to choose from.
	if key == "voices" then
		local status, text = require(script.Parent.Campaign.Intro).voices(argument)
		if status == "refused" then
			return refuse(value, text)
		end
		report(value, text)
		return status
	end
	-- What Security/MoveWatch has noticed about everybody here, and its two switches.
	if key == "watch" then
		local status, text = Registry.get("MoveWatch"):test(key, argument)
		if status == "refused" then
			return refuse(value, text)
		end
		report(value, text)
		return status
	end
	-- What Classic has besides its waves: each service says itself what it did (`test`), or why not.
	local classic = CLASSIC[key]
	if classic then
		local service = Registry.find(classic)
		if not service or typeof(service.test) ~= "function" then
			return refuse(value, classic .. " has nothing to show for that")
		end
		local status, text = service:test(key, argument)
		if status == "refused" then
			return refuse(value, text)
		end
		report(value, text)
		return status
	end
	return refuse(
		value,
		string.format(
			"not a test switch; the values are Book, Book:<%s>, Special, Special:<%s>, Tank, LastLight, Dark, Restock, LootRoom, God (God:on, "
				.. "God:off), Calm (Calm:on, Calm:off), Smith (Smith:on, Smith:off), Season:<watts> (Season:off), Guns:<percent>, TankHealth:<percent>, Hard:<Easy, Medium, Hard, Devil> (Hard:off), Badge:<id>, Beta:<days> (Beta:0, Beta:off), Bouncer, Wall (Wall:fake), Crying, Nest, EndRound (EndRound:win, EndRound:wipe), Poses "
				.. "(Poses:off, Poses:cycle, Poses:<column>, Poses:down:<name>, Poses:hang:<name>, "
				.. "Poses:pin:<Kind>:<name>, Poses:up:<name>), Models (Models:<group>, Models:off), Tour (Tour:paid), Intro (Intro:BigSkip), Stairs (Stairs:new), "
				.. "Job:<Signal, Power, Nest>, Boards:<n>, Stage:<n>, Gold, Morning, Voices (Voices:Dana), Watch (Watch:act, Watch:on, Watch:off), Puzzle (Puzzle:<kind>, Puzzle:<kind>:<level>, Puzzle:off), Words (Words:silent, Words:blocked, Words:off) and Voice:<moment>",
			enchantNames(),
			listed(specialKinds())
		)
	)
end

function TestSwitches:start()
	--[[ Never connected in a live game. A value left on Workspace from Edit
	     mode is cleared first: it would already be set, and setting the same
	     value again would then change nothing. ]]
	if not RunService:IsStudio() then
		return
	end
	Workspace:SetAttribute(GA.DebugTest, nil)
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.DebugTest), function()
		local wanted = Workspace:GetAttribute(GA.DebugTest)
		if wanted == nil or wanted == "" then
			return
		end
		Workspace:SetAttribute(GA.DebugTest, nil)
		--[[ A switch calls into other services, and one of them throwing is
		     the most useful thing the tester could learn: said under the same
		     prefix as everything else, with where it threw. ]]
		local value = tostring(wanted)
		local ok, err = xpcall(self.debugTest, debug.traceback, self, value)
		if not ok then
			warn(string.format("[TestSwitches] FL_DebugTest %q threw: %s", value, tostring(err)))
		end
	end)

	--[[ These outlive the round they were set in, so the top of every
	     round says which are still on. A tester who forgot one would
	     otherwise read a quiet wave, or a survivor who will not go down, as a
	     bug in the game. Under the same prefix as every other line here, or
	     an Output filtered on FL_DebugTest would hide the one line meant for
	     somebody who has forgotten. ]]
	local round = Registry.find("RoundService")
	if round and round.waveChanged then
		serviceTrove:add(round.waveChanged:connect(function(index: number)
			if index ~= 1 then
				return
			end
			local on = {}
			if godOn then
				table.insert(on, "God")
			end
			if calmOn then
				table.insert(on, "Calm")
			end
			if wordsAre then
				table.insert(on, "Words:" .. wordsAre)
			end
			for which, share in shares do
				if share ~= 1 then
					table.insert(on, string.format("%s:%d", which, math.round(share * 100)))
				end
			end
			if #on > 0 then
				print(
					string.format(
						"[TestSwitches] FL_DebugTest reminder: %s %s ON",
						listed(on),
						if #on == 1 then "is" else "are"
					)
				)
			end
		end))
	end
end

function TestSwitches:destroy()
	-- The lineups go with the switches: the poses' stand-ins, partners and props, and the models.
	require(script.Parent.PoseLineup).clear()
	require(script.Parent.ModelLineup).clear()
	serviceTrove:destroy()
end

Registry.register("TestSwitches", TestSwitches)

return TestSwitches
