--!strict
--[[
	AudioConfig — every sound the game plays, and the mixing rules around them.

	Getting the audio right is worth more to "satisfying" than any visual in this
	repo. Two rules do most of the work:

	  1. VARIATION. Anything you hear more than once a second gets an `ids` list
	     instead of a single `id`, and the play path picks one at random and then
	     pitch-shifts it. A single unvaried gunshot at 1000rpm turns the PPSh into
	     a buzzsaw, and a single unvaried groan turns a horde of 46 into an
	     obvious copy-paste.

	  2. FLESH AND BONE MUST DIFFER. `Impact.Flesh` and `Impact.Bone` are the
	     sounds that tell a player whether they hit a body or a head. If those two
	     are interchangeable then the headshot multiplier has no audible
	     existence and aiming stops feeling like it matters.

	Any entry still left empty is handled gracefully: AudioService warns once at
	startup and then stays silent, so a partially-filled bank never errors and
	never spams the output window during a playtest.
]]

local Enums = require(script.Parent.Parent.Enums)
local GoreConfig = require(script.Parent.GoreConfig)

local AudioConfig = {}

local EMPTY = ""

export type SoundDefinition = {
	id: string,
	ids: { string }?, -- when present, one is chosen at random per play
	volume: number,
	pitchMin: number,
	pitchMax: number,
	rollOffMin: number,
	rollOffMax: number,
	looped: boolean,
	priority: number, -- higher survives when the voice budget is exhausted
	--[[ "Ambience" for one the settings screen turns with AMBIENCE. Any other
	     goes with SOUND EFFECTS. AudioConfig.Groups says which is which. ]]
	bus: string?,
	--[[ A sample longer than its moment: play `length` seconds of it, the last
	     `fadeOut` of them fading to nothing, then stop. See `trimmed` below.
	     Honoured by AudioService's play paths (the server), by WorldSoundController,
	     which plays what the server relays, and by the gun in your hands and the
	     interface (Audio/SoundCut). ]]
	length: number?,
	fadeOut: number?,
	--[[ How far into the recording the cue begins, in seconds of it: what comes before is a quiet
	     beginning. `length` counts from here. See `startsAt` below. Honoured wherever `length`
	     is (Util/SoundStart), but not by the menu's far-off sounds and the film before a
	     Campaign, which play their rows themselves. ]]
	from: number?,
	--[[ What this cue sounded like before it had a recording of its own, for when
	     Roblox refuses the new one, and the id that was refused, once it has been.
	     See `instead` below. ]]
	standIn: any?,
	refused: string?,
	--[[ What this sound says when it is written down, and whose sound it is
	     (Enums.Infected). See `captions`, under AudioConfig.Infected. ]]
	caption: string?,
	kind: string?,
	-- Seconds those words may wait for a free line, where it is not SubtitleController's own CUE_STALE.
	captionWaits: number?,
}

local function sound(
	id: string,
	volume: number,
	pitchMin: number,
	pitchMax: number,
	rollOffMax: number,
	priority: number?
): SoundDefinition
	return {
		id = id,
		ids = nil,
		volume = volume,
		pitchMin = pitchMin,
		pitchMax = pitchMax,
		rollOffMin = 12,
		rollOffMax = rollOffMax,
		looped = false,
		priority = priority or 1,
	}
end

--[[ A sound with several interchangeable samples. The play path picks one at
     random, so repeated triggers never land on the same waveform twice running. ]]
local function varied(
	ids: { string },
	volume: number,
	pitchMin: number,
	pitchMax: number,
	rollOffMax: number,
	priority: number?
): SoundDefinition
	local definition = sound(ids[1] or EMPTY, volume, pitchMin, pitchMax, rollOffMax, priority)
	definition.ids = ids
	return definition
end

--[[ Cuts a long sample down to the part that is the cue. An air-raid siren
     is half a minute of recording and a wave start is a few seconds of it;
     left whole, it would run into the fight and then be chopped mid-wail
     when its Debris lifetime ran out. ]]
--[[ At most 11 s: AudioService takes back a voice whose length the server
     cannot know after 12 s, and Debris collects any one-shot at 16, both with
     no fade. A longer cut would end on that instead of on its own fade. ]]
local TRIM_MAX = 11

local function trimmed(definition: SoundDefinition, length: number, fadeOut: number): SoundDefinition
	definition.length = math.min(length, TRIM_MAX)
	definition.fadeOut = math.min(fadeOut, definition.length or length)
	return definition
end

--[[ A recording that has a quiet beginning, played from where it is loud. `from` is measured, by
     studio-scripts/CheckStarts.lua, and is a little before that: a start in the middle of the
     hit clicks. Of the recording, never of the cue: what it had before (`instead`) begins at its
     own beginning. ]]
local function startsAt(definition: SoundDefinition, from: number): SoundDefinition
	definition.from = math.max(from, 0)
	return definition
end

--[[
	A cue with a recording of its own, and what it had before: most cues here began with
	somebody else's sample at another pitch.

	Audio is licensed per place, and an id that plays for whoever uploaded it can be refused
	to this game. Then the cue goes back to what it was instead of going silent
	(Util/SoundStandIn), which matters most for the ones that are warnings.
]]
local function instead(definition: SoundDefinition, was: SoundDefinition): SoundDefinition
	definition.standIn = was
	return definition
end

-- ── Source ids ───────────────────────────────────────────────────────────────
-- Named so the mapping below reads as intent rather than as digits.
local ID = table.freeze({
	PistolShot = "rbxassetid://132539859090895",
	RevolverShot = "rbxassetid://18267120562",
	ShotgunBlast = "rbxassetid://7244956099",
	--[[ The walrus. A real upload rather than a re-pitched stand-in, and the only
	     weapon sound in this game that is its own recording — which is the right
	     way round for a gun that exists for one person. ]]
	WalrusFire = "rbxassetid://18775810594",
	--[[ The walrus's own two, both real uploads. The third sound it makes is
	     WalrusFire above, borrowed deliberately — see AudioConfig.Walrus. ]]
	WalrusFlame = "rbxassetid://140718666763137",
	WalrusBonk = "rbxassetid://137041944943141",
	ShotgunPump = "rbxassetid://113837896417526",
	--[[ The shotgun's own reload. It is the only shell-by-shell weapon in the
	     game, so ShellInsert below is already exclusively its — if a second one
	     is ever added, that entry needs splitting rather than sharing. ]]
	ShotgunShell = "rbxassetid://799917192",
	SmgFire = "rbxassetid://97897507846837",
	--[[ The UMP-45's own two. It keeps SmgFire as its third, under the other
	     SMGs' pitch bands, so the starting gun is three recordings rather than
	     one sample shared four ways. ]]
	UmpShot2 = "rbxassetid://138440041610306",
	UmpShot3 = "rbxassetid://85108739054935",
	--[[ An explosion is two recordings played together: the BLAST is the hard,
	     close crack, the BOOM the low body and debris tail that carries across
	     the map. See AudioConfig.Explosion. ]]
	ExplosionBlast = "rbxassetid://138533090376585",
	ExplosionBoom = "rbxassetid://139810215781954",
	--[[ Two halves of one weapon, because the flamethrower is the only thing in
	     the game that makes a CONTINUOUS noise. The burst is per shot the way
	     every other gun's is; the loop is a sustained bed under it that starts
	     when the trigger goes down and stops when it comes up. Either alone is
	     wrong: ten bursts a second with no bed is a nailgun, and a loop with no
	     bursts has no attack. ]]
	FlamethrowerBurst = "rbxassetid://129504465599355",
	FlamethrowerLoop = "rbxassetid://108835547890095",
	--[[
		The Tesla Rifle, in six pieces — the only weapon in the game with a voice
		of its own rather than a shot and a share of the common reload bank.

		It earns that because none of the shared cues are true of it. It has no
		magazine to drop and no bolt to release, so MagOut and MagIn would be a
		gun noise from a gun that is not there; it has no round to fail to
		chamber, so the dry click is wrong; and it is the one weapon a player
		picks up ONCE a round, off the floor of a room they walked five
		generators for, which is a moment worth a sound.

		See AudioConfig.WeaponVoice for how they are wired, and note the rule
		there: a weapon with a voice uses ONLY that voice. Nothing here falls
		back to the common bank, because falling back is how a weapon with no
		magazine ends up dropping one.
	]]
	TeslaArc = "rbxassetid://7554632797",
	TeslaCharge = "rbxassetid://87894569924328",
	TeslaRecharge = "rbxassetid://118206070547709",
	TeslaHum = "rbxassetid://109938838638994",
	TeslaEmpty = "rbxassetid://17871250897",
	TeslaDraw = "rbxassetid://130114397986399",

	--[[ Zombieville's generators, and the room they open. Seven cues, and the
	     first three of them are the ones that matter: before these the objective
	     sounded like a MENU — every breaker thrown was the same tick as scrolling
	     a shop row, and a generator coming online made no noise in the world at
	     all, so three teammates across the map learned about it from a counter
	     and a subtitle. ]]
	GeneratorStart = "rbxassetid://136132917853307",
	GeneratorRun = "rbxassetid://86780554044335",
	GateOpen = "rbxassetid://6326763024",
	PanelPress = "rbxassetid://9119717523",
	PanelFault = "rbxassetid://85047859986879",
	PanelSolved = "rbxassetid://4612374393",
	PanelOpen = "rbxassetid://86103958267078",
	AkShot = "rbxassetid://1065188024",
	M4Shot = "rbxassetid://18521643711",
	SniperShot = "rbxassetid://135333708100426",
	GunReload = "rbxassetid://139798971373512",
	DryFire = "rbxassetid://117629133235583",

	Headshot = "rbxassetid://133002449941130",
	BodyShot1 = "rbxassetid://78096013247098",
	BodyShot2 = "rbxassetid://91154136355795",
	BodyShot3 = "rbxassetid://132778245632023",

	--[[ The horde's voice: four groans, three snarls, four deaths. A horde is
	     the one place a single sample is heard dozens of times a minute, so
	     every Common cue is a set. The first groan was the old single idle;
	     the Boomer still borrows it, pitched well down. ]]
	ZombieGroan = "rbxassetid://127809799844346",
	ZombieGroan2 = "rbxassetid://109819443674858",
	ZombieGroan3 = "rbxassetid://113713954334350",
	ZombieGroan4 = "rbxassetid://106129958887908",
	ZombieSnarl1 = "rbxassetid://121066883602737",
	ZombieSnarl2 = "rbxassetid://130156156621885",
	ZombieSnarl3 = "rbxassetid://129294628821291",
	ZombieDeath1 = "rbxassetid://84892469442735",
	ZombieDeath2 = "rbxassetid://118138153239742",
	ZombieDeath3 = "rbxassetid://99859807184160",
	ZombieDeath4 = "rbxassetid://79157036204206",
	SpitterDeath = "rbxassetid://132903139071556",
	ZombieHorde = "rbxassetid://99818660648586",
	CreatureGrowl = "rbxassetid://71812773864351",
	InsaneLaugh = "rbxassetid://83409194562601",
	MonsterBellow = "rbxassetid://105926319962443",
	WomanCrying = "rbxassetid://117233008699099",
	MonsterRoar = "rbxassetid://133651202885353",
	HeavyFootsteps = "rbxassetid://132297820818937",

	MenuHover = "rbxassetid://96949444184991",
	MenuConfirm = "rbxassetid://85240253037283",
	MenuBack = "rbxassetid://125141459553571",
	Pickup = "rbxassetid://111954737423498",
	PromptAppear = "rbxassetid://123921967581732",
	ObjectiveChange = "rbxassetid://644569388",
	WaveClearedSting = "rbxassetid://182750827",
	HitmarkerTick = "rbxassetid://99102731755541",
	HeadshotTick = "rbxassetid://130201387574815",
	--[[ The kill. This was the last cue still borrowing another sample — it was
	     HitmarkerTick pitched down to 0.74-0.80 to fake a heavier version of the
	     hit it had to be told apart from. ]]
	KillThump = "rbxassetid://9119319842",

	MaleGruntPain = "rbxassetid://75074552502663",
	MaleScream = "rbxassetid://136401198004658",
	Gasp = "rbxassetid://119122719336480",
	Bandage = "rbxassetid://131079594340516",
	PillBottle = "rbxassetid://9113555127",
	HeavyBreathing = "rbxassetid://101395573137763",

	ImpactConcrete = "rbxassetid://85805517776968",
	ImpactMetal = "rbxassetid://98609496290942",
	ImpactWood = "rbxassetid://131036980739699",
	ImpactGlass = "rbxassetid://124695435769496",
	ImpactWater = "rbxassetid://126105529228330",
	ImpactDirt = "rbxassetid://9114109952",
	--[[ A body landing. Three, because nearly every kill ends in one; it was
	     the dirt impact above pitched down, which read as a sack of gravel. ]]
	BodyFall1 = "rbxassetid://112444846023457",
	BodyFall2 = "rbxassetid://9113480915",
	BodyFall3 = "rbxassetid://80915031705558",

	--[[ Melee. One swing per weapon rather than one shared whoosh pitched five
	     ways, which is what these replaced — an axe and a knife cutting air are
	     not the same sound, and no amount of pitch-shifting made them one.
	     SwordSwing is kept as the fallback for a melee added without its own. ]]
	SwordSwing = "rbxassetid://138283030240531",
	AxeSwing = "rbxassetid://101868407541328",
	PipeSwing = "rbxassetid://135932118153895",
	BatSwing = "rbxassetid://9113305619",
	KnifeSlash = "rbxassetid://101542904500316",
	MacheteSwing = "rbxassetid://115206275821196",

	--[[ What a melee sounds like when it LANDS, split by what did the landing.
	     Every melee hit used to be the generic body-shot sample, so a pipe and a
	     machete connecting were the same event to the ear. ]]
	BluntFlesh = "rbxassetid://94957229024343",
	BladeFlesh = "rbxassetid://135341970445862",

	--[[ A Tank or a Witch going down: long enough to be a moment rather than a
	     tick, and played for the whole team, not just whoever landed the shot. ]]
	BossKillSting = "rbxassetid://72245120500468",
	MeleeDraw = "rbxassetid://117878219790008",
	MenuPage = "rbxassetid://9120984892",

	--[[ Random events. The siren is the one the whole system announces itself
	     with and is a real upload; the other two are stand-ins named honestly —
	     see AudioConfig.Event, which is where to put real ids when there are
	     any. ]]
	EventSiren = "rbxassetid://121756878891042",
	--[[ The wave starting. A long recording, so UI.WaveSiren plays the head of
	     it and fades; it goes out WITH the horde's roar (UI.WaveIncoming), not
	     instead of it. ]]
	AirRaidSiren = "rbxassetid://9113073742",
	--[[ A boss arriving on its card: one low braam, the cue the gate sample
	     pitched to the floor had been standing in for. ]]
	BossBraam = "rbxassetid://18990043450",
	--[[ Wally's tune. About thirty seconds, looped where he sits or rides. ]]
	MusicBox = "rbxassetid://9043210085",

	--[[ Footsteps. Two ids, because a walk and a run are different sounds rather
	     than the same sound played faster — see AudioConfig.Footstep. ]]
	FootstepWalk = "rbxassetid://4416041299",
	FootstepSprint = "rbxassetid://79250663775359",

	HorrorAmbience = "rbxassetid://118673335791387",
	ActionDrums = "rbxassetid://1837842521",
	--[[ The build-up's own track. It used to be ActionDrums turned down, so the
	     last seconds of a breather were the horde music arriving early. ]]
	BuildupPulse = "rbxassetid://1837834717",
	BossBattle = "rbxassetid://132347366936691",
	CreepyStrings = "rbxassetid://9041756897",
	FailureSting = "rbxassetid://131207736624108",
	VictoryShort = "rbxassetid://74216560469867",

	--[[ The owner's own list of 23 December, each found for the cue it is on. Nobody has
	     measured them here: how long one is, is what studio-scripts/CheckSounds.lua says.
	     Until then every one is cut to the length its moment has. The guns' are one shot
	     each, by the owner's word. ]]
	MagOut = "rbxassetid://92062852955327",
	MagIn = "rbxassetid://138919936613216",
	BoltPull = "rbxassetid://98953193435712",
	Pistol45 = "rbxassetid://128219302451473",
	Shotgun12Gauge = "rbxassetid://9112913564",
	-- The owner's, of 27 December, for a shotgun that was heard to fire without a sound.
	ShotgunShot = "rbxassetid://132711300701696",
	-- And the owner's music for the gunsmith's bench, of the same day.
	GunsmithTheme = "rbxassetid://133631639970771",
	SmgShot = "rbxassetid://100331367800149",
	MachineGunShot = "rbxassetid://138651783706047",
	BeastRoar = "rbxassetid://84192939008257",
	BeastWounded = "rbxassetid://167867121",
	GroundSlam = "rbxassetid://74149238738530",
	CreatureShriek = "rbxassetid://9113988430",
	SnakeHiss = "rbxassetid://9066046165",
	MonsterCough = "rbxassetid://115245295789314",
	MonsterGurgle = "rbxassetid://118590923874203",
	Retch = "rbxassetid://108429937576581",
	DrillSpinUp = "rbxassetid://9119012432",
	SteamRelease = "rbxassetid://108173766941619",
	HelicopterLoop = "rbxassetid://70948685835736",
	RainLoop = "rbxassetid://5911952995",
	CashRegister = "rbxassetid://120891770644830",
	LatchOpen = "rbxassetid://9114142587",
	FirstAid = "rbxassetid://18100164019",
	-- And three for the owner's own Bacteria Monster, of 24 December, each named by them for its moment.
	BacteriaScreech = "rbxassetid://121745250280619",
	BacteriaScare = "rbxassetid://130990524400761",
	BacteriaKill = "rbxassetid://136793022036978",

	--[[ The owner's own list of 25 December. Nobody has measured these either. The bang on the
	     window is ONE bang, by his word. ]]
	RpgLaunch = "rbxassetid://96244200731726",
	FlareGunShot = "rbxassetid://3634981288",
	SuppressedShot = "rbxassetid://6305564693",
	SniperRifleShot = "rbxassetid://130570662564570",
	CarCrash = "rbxassetid://138307089384990",
	WindowBang = "rbxassetid://95728822423132",
	DoorPound = "rbxassetid://132982750965021",
	PoliceSiren = "rbxassetid://127714289075929",
	RockCrack = "rbxassetid://9113219397",
	MechanicalRoar = "rbxassetid://75762148697009",
	SprayPaint = "rbxassetid://7283596177",
	Wrench = "rbxassetid://716565345",
	-- The interface's own (25 December 2026): the owner's recordings, one for each of these.
	LevelUp = "rbxassetid://112485797063762",
	RubberStamp = "rbxassetid://74326346920265",
	PaperSlam = "rbxassetid://78770032294804",
	CounterTick = "rbxassetid://7153542293",
	ClockTick = "rbxassetid://134410911353980",
	ClockTock = "rbxassetid://98448773080489",
	FluorescentLight = "rbxassetid://116266785932124",
	LampSwitch = "rbxassetid://9116216027",
	RadioBeep = "rbxassetid://6066104082",
	SoftChime = "rbxassetid://9116394545",
	WalkieClick = "rbxassetid://82199216987821",
	Ping = "rbxassetid://136773762677501",
	DrawerOpen = "rbxassetid://124915254352115",
	TypewriterKey = "rbxassetid://9120300134",
	-- And eight of 26 December, for moments that still had another cue's sample. Not measured either.
	CarHorn = "rbxassetid://127513531122725",
	ThunderClap = "rbxassetid://133005872302726",
	BodySlide = "rbxassetid://114100466629000",
	BreakerSwitch = "rbxassetid://7102459711",
	MetalClang = "rbxassetid://110244034576688",
	ElectricSpark = "rbxassetid://122898241692939",
	MonsterGrunt = "rbxassetid://74345827316248",
	SyringeInjection = "rbxassetid://134336387334491",
	--[[ The two weapons out of a game pass (28 December 2026). None of these has a recording of its own yet: each
	     is one from further up, played higher, lower or shorter (AudioConfig.Special and both of their
	     WeaponVoice rows). A recording of its own goes here, and then its pitch in that row back to 1. ]]
	LampToss = "rbxassetid://129504465599355", -- FlamethrowerBurst
	LampStick = "rbxassetid://129504465599355", -- FlamethrowerBurst
	LampBottle = "rbxassetid://716565345", -- Wrench
	LampGas = "rbxassetid://108173766941619", -- SteamRelease
	LampLit = "rbxassetid://129504465599355", -- FlamethrowerBurst
	LampOut = "rbxassetid://108173766941619", -- SteamRelease
	RocketLaunch = "rbxassetid://96244200731726", -- RpgLaunch
	RocketWhistle = "rbxassetid://9119012432", -- DrillSpinUp
	FireworkBurst = "rbxassetid://138533090376585", -- ExplosionBlast
	FireworkCrackle = "rbxassetid://122898241692939", -- ElectricSpark
})

AudioConfig.Id = ID

--[[
	The lines of THE LAST QUIET NIGHT as a person says them, by their ids in IntroConfig. All
	of them are empty now, and an empty one is said by Roblox's own speech; one with an id is
	played from it and asks for no speech, through the same small TV speaker. One by one is
	fine, but a recording of somebody beside the machine's voice for the same person will be
	heard. docs/AUDIO_NEEDED.md has the words and how to say each.

	The four with WayOut behind them are what those lines are on the Backrooms.
]]
AudioConfig.IntroVoice = {
	advert = "",
	news = "", -- said without the map's name, and its caption goes with it
	inside = "",
	sick = "",
	back = "",
	dana = "", -- her name once. It is played twice, the second time lower,
	danaAgain = "", -- unless there is a recording for that one as well
	outside = "",
	insideWayOut = "",
	sickWayOut = "",
	backWayOut = "",
	outsideWayOut = "",
}

--[[ How much of a new gun's recording one shot is. A pump's own pump comes after its shot
     (WeaponReload.Pump), so whatever the recording has after the blast is let go before it.
     A gun that keeps firing plays one for every bullet. Both of those recordings are one shot,
     by the owner's word, so each keeps its tail: in a burst the next shots are over it, and
     the last one rings out when the trigger is let go. A recording of several shots would
     have to be cut to its first here, at about a third of a second. ]]
local PUMP_SHOT, PUMP_SHOT_FADE = 1.0, 0.4
local AUTO_SHOT, AUTO_SHOT_FADE = 0.9, 0.45
--[[ And how much of the shell's recording is one shell. Nobody has measured it. It may hold one
     or a whole reload, so it is let go before a second one could come: the guns that are loaded
     shell by shell take about 0.4 s for each. ]]
local SHELL_IN, SHELL_IN_FADE = 0.45, 0.1

--[[
	Per-weapon fire sounds. Several guns deliberately share a sample — one AK
	sample covers both Kalashnikovs, one M4 sample covers the whole AR-15 family —
	but each still carries its own volume, pitch window and rolloff, so an AKM
	still reads as heavier than an AK-12 and a CQBR still sounds blastier than an
	M4 even before you upload distinct samples for them.
]]
AudioConfig.WeaponFire = {
	--[[ A held roar rather than a shot. Rolls off shorter than a rifle because
	     the weapon does — nobody two streets away should hear a flamethrower —
	     and the voice budget is low so twelve pellets a shot cannot each try to
	     be a sound. ]]
	--[[ The per-shot half. Quiet and low-priority on purpose: it fires ten times
	     a second, so it is a texture over the loop rather than the sound of the
	     weapon, and a budget of 2 means the ones that would have stacked are
	     dropped instead of turning into a wall. ]]
	[Enums.Weapon.Flamethrower] = sound(ID.FlamethrowerBurst, 0.38, 0.96, 1.04, 120, 2),
	-- One small flame at a time: a puff, higher than the flamethrower's and gone at once.
	[Enums.Weapon.Lamplighter] = trimmed(sound(ID.LampToss, 0.34, 1.3, 1.42, 110, 3), 0.42, 0.25),
	-- Half of the RPG's, and lighter: what leaves is a stick with a paper head.
	[Enums.Weapon.FourthOfJuly] = trimmed(sound(ID.RocketLaunch, 0.62, 1.22, 1.3, 380, 4), 1.5, 0.7),
	--[[ Loud, high and carrying. The opposite mix to the flamethrower above it
	     for the same reason the weapons are opposites: this fires under three
	     times a second, so each one IS the sound of the weapon rather than a
	     texture, and it reaches as far as the bolt does. Priority 5, so a crack
	     is never the voice that gets dropped.

	     The pitch window sits either side of 1.0 now. It was 1.24-1.40 while the
	     id was the glass-impact stand-in, which needed pitching up hard to read
	     as electrical at all — with a real arc that would be shifting a sample
	     away from the register it was recorded in for no reason. A narrow window
	     rather than none, because two cracks a second at exactly one pitch is a
	     machine rather than a weapon. ]]
	[Enums.Weapon.TeslaRifle] = sound(ID.TeslaArc, 0.85, 0.95, 1.06, 520, 5),
	--[[ The shotgun sample, pitched a long way down and thrown a long way out.

	     Black powder is the loudest thing in this game and the sample nearest to
	     it is the 12-gauge; dropped into the 0.72-0.80 window it stops reading as
	     buckshot and starts reading as a charge going off in a tube. 620 studs
	     is further than anything else fires, deliberately — one player firing
	     this in a maze of identical corridors should be a thing the other three
	     hear and can walk towards. ]]
	[Enums.Weapon.FlintLock] = instead(
		sound(ID.ShotgunBlast, 1.0, 0.72, 0.8, 620, 5),
		trimmed(sound(ID.Shotgun12Gauge, 1.0, 0.72, 0.78, 620, 5), PUMP_SHOT, PUMP_SHOT_FADE)
	),
	--[[ The same sample the modern shotguns fire, dropped a little and thrown
	     further. Not as far down as the flintlock's — this is a 12-gauge and not
	     a charge in a tube — but heavier than the DAO-12's, because a pump that
	     sounded identical to the automatic beside it would waste the one thing
	     this weapon has that the others do not, which is that you already know
	     what it sounds like. ]]
	[Enums.Weapon.NostalgicPump] = instead(
		trimmed(sound(ID.Shotgun12Gauge, 1.0, 0.86, 0.92, 560, 5), PUMP_SHOT, PUMP_SHOT_FADE),
		instead(
			trimmed(sound(ID.ShotgunShot, 1.0, 0.86, 0.94, 560, 5), PUMP_SHOT, PUMP_SHOT_FADE),
			sound(ID.ShotgunBlast, 1.0, 0.86, 0.94, 560, 5)
		)
	),
	[Enums.Weapon.M1911A1] = instead(
		trimmed(sound(ID.Pistol45, 0.72, 0.97, 1.04, 320, 4), 1.5, 0.6),
		sound(ID.PistolShot, 0.72, 0.97, 1.05, 320, 4)
	),
	[Enums.Weapon.Magnum357] = sound(ID.RevolverShot, 1.0, 0.94, 1.02, 560, 5),
	-- The revolver's, a little shorter of breath.
	[Enums.Weapon.DesertEagle] = sound(ID.RevolverShot, 0.9, 1.06, 1.14, 480, 4),
	--[[ These four shipped with no row and this table is indexed directly — no
	     fallback, no warning — so all four fired in silence. The Berettas and the
	     Glock are the pistol sample pitched up for 9mm; the Sawn-Off is a shotgun
	     with both barrels, which is the loudest thing a sidearm does. ]]
	[Enums.Weapon.M9] = sound(ID.PistolShot, 0.68, 1.06, 1.14, 300, 4),
	[Enums.Weapon.DualBerettas] = sound(ID.PistolShot, 0.66, 1.08, 1.18, 300, 4),
	[Enums.Weapon.Glock18] = sound(ID.PistolShot, 0.62, 1.12, 1.22, 290, 4),
	[Enums.Weapon.SawnOff] = instead(
		trimmed(sound(ID.ShotgunShot, 1.0, 1.02, 1.1, 480, 5), AUTO_SHOT, AUTO_SHOT_FADE),
		instead(
			trimmed(sound(ID.Shotgun12Gauge, 1.0, 1.05, 1.1, 480, 5), AUTO_SHOT, AUTO_SHOT_FADE),
			sound(ID.ShotgunBlast, 1.0, 1.02, 1.1, 480, 5)
		)
	),
	--[[ A flare gun is a hollow THUMP, not a crack — a low-pressure shell
	     lobbing a lit stick. Refused, it is the shotgun's blast again, dropped a
	     long way and quietened: the body of it without its snap. It
	     also carries further than its volume suggests (420) on purpose, because
	     the flare that follows is visible across the whole street and a team
	     should hear where it came from before they see it land. ]]
	[Enums.Weapon.FlareGun] = instead(
		trimmed(sound(ID.FlareGunShot, 0.7, 0.98, 1.03, 420, 4), 2, 0.8),
		sound(ID.ShotgunBlast, 0.62, 0.72, 0.78, 420, 4)
	),
	[Enums.Weapon.Shotgun] = instead(
		trimmed(sound(ID.Shotgun12Gauge, 1.0, 1.0, 1.05, 500, 5), PUMP_SHOT, PUMP_SHOT_FADE),
		instead(
			trimmed(sound(ID.ShotgunShot, 1.0, 0.96, 1.04, 500, 5), PUMP_SHOT, PUMP_SHOT_FADE),
			sound(ID.ShotgunBlast, 1.0, 0.96, 1.04, 500, 5)
		)
	),
	--[[ Two shotgun samples, one for the pumps and one for the rest, pitched apart, and each is
	     the other's stand-in. Behind both is the blast every shotgun had before them, so that
	     none is ever fired in silence. The DAO-12 sits highest because twelve rapid shells
	     reading as twelve of the same boom is a wall of noise; the Tactical is the heavier of
	     the two modern pumps. ]]
	[Enums.Weapon.TacticalShotty] = instead(
		trimmed(sound(ID.Shotgun12Gauge, 1.0, 0.93, 0.98, 510, 5), PUMP_SHOT, PUMP_SHOT_FADE),
		instead(
			trimmed(sound(ID.ShotgunShot, 1.0, 0.93, 1.0, 510, 5), PUMP_SHOT, PUMP_SHOT_FADE),
			sound(ID.ShotgunBlast, 1.0, 0.93, 1.0, 510, 5)
		)
	),
	[Enums.Weapon.M1014] = instead(
		trimmed(sound(ID.ShotgunShot, 0.92, 1.0, 1.08, 470, 5), AUTO_SHOT, AUTO_SHOT_FADE),
		instead(
			trimmed(sound(ID.Shotgun12Gauge, 0.92, 1.03, 1.08, 470, 5), AUTO_SHOT, AUTO_SHOT_FADE),
			sound(ID.ShotgunBlast, 0.92, 1.0, 1.08, 470, 5)
		)
	),
	[Enums.Weapon.DAO12] = instead(
		trimmed(sound(ID.ShotgunShot, 0.86, 1.06, 1.14, 450, 4), AUTO_SHOT, AUTO_SHOT_FADE),
		instead(
			trimmed(sound(ID.Shotgun12Gauge, 0.86, 1.09, 1.14, 450, 4), AUTO_SHOT, AUTO_SHOT_FADE),
			sound(ID.ShotgunBlast, 0.86, 1.06, 1.14, 450, 4)
		)
	),

	-- Submachine guns: pitched up and quieter the smaller the round.
	[Enums.Weapon.PPSh41] = instead(
		trimmed(sound(ID.SmgShot, 0.58, 0.9, 0.95, 340, 4), AUTO_SHOT, AUTO_SHOT_FADE),
		sound(ID.SmgFire, 0.58, 1.04, 1.14, 340, 4)
	),
	[Enums.Weapon.KrissVector] = instead(
		trimmed(sound(ID.SmgShot, 0.6, 0.98, 1.03, 330, 4), AUTO_SHOT, AUTO_SHOT_FADE),
		sound(ID.SmgFire, 0.6, 1.0, 1.1, 330, 4)
	),
	[Enums.Weapon.MP7A1] = instead(
		trimmed(sound(ID.SmgShot, 0.55, 1.08, 1.14, 310, 4), AUTO_SHOT, AUTO_SHOT_FADE),
		sound(ID.SmgFire, 0.55, 1.08, 1.18, 310, 4)
	),
	--[[ The starting gun, so the most-heard gun in the game: three recordings.
	     The band sits clear under the Vector's old one (1.0-1.1), which has SmgFire
	     again if its own recording is refused. ]]
	[Enums.Weapon.UMP45] = varied({ ID.SmgFire, ID.UmpShot2, ID.UmpShot3 }, 0.68, 0.92, 0.99, 380, 4),
	[Enums.Weapon.AKS74U] = sound(ID.AkShot, 0.78, 1.04, 1.12, 420, 4),
	-- Two more of the same recordings: a bark under the Vector's, and a snap above it.
	[Enums.Weapon.MAC10] = instead(
		trimmed(sound(ID.SmgShot, 0.62, 0.93, 0.98, 330, 4), AUTO_SHOT, AUTO_SHOT_FADE),
		sound(ID.SmgFire, 0.62, 1.06, 1.16, 330, 4)
	),
	[Enums.Weapon.P90] = instead(
		trimmed(sound(ID.SmgShot, 0.56, 1.12, 1.18, 310, 4), AUTO_SHOT, AUTO_SHOT_FADE),
		sound(ID.SmgFire, 0.56, 1.12, 1.22, 310, 4)
	),

	-- Rifles: the AR family off one sample, the Kalashnikovs off another.
	[Enums.Weapon.M4A1] = sound(ID.M4Shot, 0.8, 0.98, 1.04, 420, 4),
	[Enums.Weapon.HK416A5] = sound(ID.M4Shot, 0.78, 1.02, 1.08, 410, 4),
	[Enums.Weapon.Mk18CQBR] = sound(ID.M4Shot, 0.86, 1.05, 1.12, 460, 4),
	[Enums.Weapon.AK12] = sound(ID.AkShot, 0.82, 0.99, 1.05, 440, 4),
	[Enums.Weapon.AKM] = sound(ID.AkShot, 0.9, 0.9, 0.97, 480, 5),
	-- The rest of the AR-15 family on the M4 sample, and the 7.62 rifle pitched
	-- down onto the AK one because that is what a heavier round sounds like.
	[Enums.Weapon.M16A4] = sound(ID.M4Shot, 0.84, 0.96, 1.02, 440, 4),
	[Enums.Weapon.HK416D] = sound(ID.M4Shot, 0.8, 1.0, 1.06, 420, 4),
	[Enums.Weapon.HK417] = sound(ID.AkShot, 0.94, 0.86, 0.93, 520, 5),

	--[[ Machine guns. Loudest and furthest-carrying things in the roster short of
	     the launcher — an LMG opening up is meant to be audible from wherever the
	     rest of the team is standing, because it tells them where the line is. ]]
	[Enums.Weapon.M249] = instead(
		trimmed(sound(ID.MachineGunShot, 0.92, 1.0, 1.05, 560, 5), AUTO_SHOT, AUTO_SHOT_FADE),
		sound(ID.M4Shot, 0.92, 0.92, 0.98, 560, 5)
	),
	[Enums.Weapon.M60E4] = instead(
		trimmed(sound(ID.MachineGunShot, 1.0, 0.88, 0.93, 620, 5), AUTO_SHOT, AUTO_SHOT_FADE),
		sound(ID.AkShot, 1.0, 0.82, 0.89, 620, 5)
	),

	-- Marksman: slower, louder, and they carry.
	[Enums.Weapon.ScopedMk18] = sound(ID.SniperShot, 0.9, 1.02, 1.06, 620, 5),
	[Enums.Weapon.M1AEBR] = sound(ID.SniperShot, 1.0, 0.94, 1.0, 700, 5),
	[Enums.Weapon.MK11] = sound(ID.SniperShot, 0.95, 0.98, 1.04, 680, 5),
	[Enums.Weapon.LeverAction] = sound(ID.SniperShot, 0.92, 1.06, 1.12, 600, 5),
	--[[ No shot at all: a string that is let go, which is the swing of a blade, short and high. A friend
	     beside it hears it, and somebody in the next room does not. ]]
	[Enums.Weapon.Crossbow] = sound(ID.MacheteSwing, 0.62, 1.42, 1.52, 70, 3),
	--[[ The bolt gun carries furthest of anything that is not an explosion. One
	     shot a second from across a map should be a landmark rather than a
	     texture. The next shot is 1.2 s after it, so two of them never ring at once
	     for longer than a tail. ]]
	[Enums.Weapon.M24] = instead(
		trimmed(sound(ID.SniperRifleShot, 1.0, 0.97, 1.02, 780, 5), 2.2, 1),
		sound(ID.SniperShot, 1.0, 0.88, 0.94, 780, 5)
	),

	--[[ The launch, not the blast — ProjectileService plays AudioConfig.Explosion
	     at the far end when the rocket lands. Cut, so that a recording that has its
	     own blast in it does not blow up a second time. ]]
	[Enums.Weapon.RPG7] = instead(
		trimmed(sound(ID.RpgLaunch, 1.0, 0.97, 1.03, 900, 6), 1.8, 0.7),
		sound(ID.ShotgunBlast, 1.0, 0.7, 0.76, 900, 6)
	),
	--[[ Its own sample, unpitched. Everything else in this table is an existing
	     id moved up or down to stand in for a sound nobody has recorded yet; this
	     one IS the sound, so it is played at 1.0 and left alone. Carries as far as
	     the RPG-7's, because the two are the same silhouette at distance and a
	     teammate should know which launcher just went off behind them. ]]
	[Enums.Weapon.RPG7WalrusSpec] = sound(ID.WalrusFire, 1.0, 1.0, 1.0, 900, 6),

	--[[
		Melee swings — one sample each.

		These briefly all shared ID.SwordSwing across five non-overlapping pitch
		bands, which was the best available answer to "five weapons, one whoosh":
		heavier lower, knife higher, and at least tellable apart by ear. They are
		real samples now, so the pitch is back to a natural few percent of
		variation and the DISTINCTION lives in the recording, where it belongs.

		Volume and roll-off still carry the weight, because those are properties of
		the swing rather than of the file: the axe is the loudest and carries the
		furthest, the knife is the quietest and barely leaves your own hands.

		The impact is separate and now split by what did the landing — see
		AudioConfig.MeleeImpact below.
	]]
	[Enums.Weapon.Machete] = sound(ID.MacheteSwing, 0.55, 0.95, 1.06, 70, 3),

	--[[ Brickbattler's Pack. Every one is an existing sample re-pitched rather
	     than a dedicated upload, and named honestly for it — when real classic
	     audio exists, only the ids below change.

	     The slingshot is pitched high and quiet because it fires a pebble; the
	     paintball gun is quieter still and carries barely at all, which is the
	     other half of its trade — a weapon that sprays a thousand rounds a
	     minute must not also be the loudest thing on the street. ]]
	[Enums.Weapon.ClassicSword] = sound(ID.MacheteSwing, 0.6, 1.18, 1.3, 70, 3),
	[Enums.Weapon.ClassicPaintballGun] = sound(ID.SmgFire, 0.4, 1.35, 1.5, 130, 3),
	[Enums.Weapon.ClassicSlingshot] = sound(ID.PistolShot, 0.45, 1.55, 1.7, 150, 3),
	[Enums.Weapon.ClassicRocketLauncher] = sound(ID.ShotgunBlast, 0.95, 0.82, 0.9, 700, 6),
	[Enums.Weapon.FireAxe] = sound(ID.AxeSwing, 0.72, 0.94, 1.04, 80, 3),
	[Enums.Weapon.LeadPipe] = sound(ID.PipeSwing, 0.66, 0.94, 1.06, 75, 3),
	[Enums.Weapon.BaseballBat] = sound(ID.BatSwing, 0.6, 0.95, 1.07, 75, 3),
	[Enums.Weapon.Knife] = sound(ID.KnifeSlash, 0.42, 0.96, 1.1, 55, 2),
} :: { [string]: SoundDefinition }

--[[
	A shot through a suppressor, by the kind of gun: one recording, at a height and a loudness of
	its own for each, so that a pistol, a submachine gun and a rifle are told apart. The smaller
	the round, the higher and the softer. No two of the bands meet.

	How far one is heard and how much it matters is the gun's own (Util/ShotSound), and so is not
	in here. Short, because the fastest of them fire eighteen in a second: a third of a second of it,
	and a little more for a pistol and a marksman's rifle. A longer one would be cut off by the shots
	after it, because the gun in your hands has eight voices (Weapon/WeaponController).

	There is nothing behind them but silence, and that is never played: a kind whose recording is
	refused is told by it, and ShotSound muffles the gun's own shot in its place.
]]
local QUIET_SHOT, QUIET_FADE = 0.32, 0.24
local function suppressed(
	volume: number,
	pitchMin: number,
	pitchMax: number,
	longer: number?
): SoundDefinition
	local row = sound(ID.SuppressedShot, volume, pitchMin, pitchMax, 200, 4)
	local more = longer or 0
	return instead(
		trimmed(row, QUIET_SHOT + more, QUIET_FADE + more),
		sound(EMPTY, volume, pitchMin, pitchMax, 200, 4)
	)
end

AudioConfig.Suppressed = {
	SMG = suppressed(0.3, 1.26, 1.33),
	Pistol = suppressed(0.36, 1.12, 1.18, 0.1),
	Rifle = suppressed(0.4, 0.98, 1.04),
	LMG = suppressed(0.4, 0.88, 0.93),
	Marksman = suppressed(0.46, 0.76, 0.82, 0.3),
} :: { [string]: SoundDefinition }

--[[
	Sounds that hold while a trigger is held, by weapon.

	One entry, and it needs its own table rather than a flag on WeaponFire
	because the two are played by completely different rules: WeaponFire is
	fired once per shot and forgotten, and this is started on an edge and
	stopped on the opposite one. A weapon with no row here simply has no bed,
	which is every gun in the game.

	First-person only. Teammates hear the per-shot bursts through the ordinary
	world audio; a looping emitter per shooter is a stream nobody asked for.
]]
AudioConfig.WeaponLoop = {
	[Enums.Weapon.Flamethrower] = {
		id = ID.FlamethrowerLoop,
		ids = nil,
		volume = 0.55,
		pitchMin = 1.0,
		pitchMax = 1.0,
		rollOffMin = 12,
		rollOffMax = 120,
		looped = true,
		priority = 3,
	},
	--[[
		Two entries now, and they are doing opposite jobs.

		The flamethrower's loop IS the weapon: it fires ten times a second, so
		the bursts are a texture over the bed and the bed is what you hear.

		The Tesla Rifle's is the opposite — a capacitor bank idling under three
		cracks a second that are each loud enough to be the sound of the weapon
		on their own. So it is quiet, and it is here for one reason: the loop
		starts on the trigger going DOWN, which is the same instant the charge
		begins, and the spool is the half-second where the weapon is doing
		something the player cannot otherwise hear. Without it a cold start is a
		charge cue and then silence until the shot.

		Rolls off half as far as the flamethrower's. A teammate should hear the
		cracks from across a street and the hum only if they are next to you.
	]]
	[Enums.Weapon.TeslaRifle] = {
		id = ID.TeslaHum,
		ids = nil,
		volume = 0.3,
		pitchMin = 1.0,
		pitchMax = 1.0,
		rollOffMin = 8,
		rollOffMax = 60,
		looped = true,
		priority = 2,
	},
}

--[[
	A weapon's OWN cues, where the shared bank would be a lie.

	Every gun in the game shares one reload bank — a magazine out, a magazine in,
	a bolt, a dry click — and that is right, because they are all magazine-fed
	guns and thirty separate reload sets would be thirty chances for one of them
	to be missing.

	It stops being right for a weapon that has no magazine. The Tesla Rifle drops
	nothing, chambers nothing and clicks on nothing; played the shared bank it
	sounds like a rifle pretending, which is worse than silence because the
	player can hear the pretending.

	── A VOICE REPLACES THE BANK, IT DOES NOT PATCH IT ─────────────────────────
	A weapon with a row here uses ONLY that row. Keys it does not name are
	SILENT, not inherited — which is the whole point: the failure this table
	exists to prevent is a weapon with no magazine dropping one because nobody
	remembered to override the key that does it. Opt in to each sound you want,
	and the ones you say nothing about say nothing.

	`Charge` and `Draw` have no shared counterpart at all. Nothing else in the
	game charges, and only the melee has a draw cue — see WeaponController, which
	deliberately does not make every slot switch a noise.
]]
AudioConfig.WeaponVoice = {
	--[[
		The flintlock, which names one key and is therefore silent for the rest.

		It cannot reload — eight balls, no reserve, and an ammo crate tops up to
		`reserveMax` which is zero — so MagOut and MagIn would never fire today
		anyway. The row is here because of what this table is FOR: the failure it
		exists to prevent is a weapon with no magazine dropping one because
		nobody remembered to override the key that does it, and a muzzleloader is
		the most literal example of that weapon the game will ever have. Saying
		so now means a future round that hands one out with spare shot inherits
		the silence rather than a magazine clacking out of a wooden stock.

		DryFire stays, and is the one cue this weapon genuinely wants: a click on
		an empty pan is exactly the sound a flintlock makes when it is out.
	]]
	[Enums.Weapon.FlintLock] = {
		DryFire = sound(ID.DryFire, 0.6, 0.9, 0.96, 40, 3),
	},
	--[[ The flare pistol: one live shell into a break-action breech. Only the
	     shell and the dry click, so the shared bank's magazine drop and pump
	     rack (which it used to borrow) stay silent. ]]
	[Enums.Weapon.FlareGun] = {
		ShellInsert = trimmed(sound(ID.ShotgunShell, 0.55, 0.9, 0.98, 60, 2), SHELL_IN, SHELL_IN_FADE),
		DryFire = sound(ID.DryFire, 0.6, 0.98, 1.02, 40, 3),
	},
	--[[ The crossbow. Nothing on it is a magazine, so nothing drops one: the string is caught (a click with
	     some weight), and the bolt is pushed home against it. ]]
	[Enums.Weapon.Crossbow] = {
		Cock = sound(ID.DryFire, 0.55, 0.72, 0.78, 40, 3),
		MagIn = trimmed(sound(ID.ShotgunShell, 0.4, 1.12, 1.2, 45, 2), SHELL_IN, SHELL_IN_FADE),
		DryFire = sound(ID.DryFire, 0.5, 0.86, 0.92, 40, 3),
	},
	--[[ The Lamplighter. Its bottle is unscrewed and another one screwed in, the valve hisses, and the lantern
	     lights with a pop: nothing on it clacks like a magazine. ]]
	[Enums.Weapon.Lamplighter] = {
		Unscrewed = trimmed(sound(ID.LampBottle, 0.32, 0.86, 0.92, 45, 2), 0.5, 0.2),
		MagIn = trimmed(sound(ID.LampBottle, 0.4, 0.98, 1.04, 45, 2), 0.6, 0.2),
		Gas = trimmed(sound(ID.LampGas, 0.24, 1.35, 1.42, 45, 2), 0.5, 0.25),
		Lit = trimmed(sound(ID.LampLit, 0.42, 1.05, 1.12, 60, 3), 0.5, 0.3),
		DryFire = trimmed(sound(ID.LampGas, 0.14, 1.7, 1.8, 35, 2), 0.22, 0.12),
	},
	-- The Fourth of July: a rocket out of its strap, and down the tube.
	[Enums.Weapon.FourthOfJuly] = {
		Taken = sound(ID.MeleeDraw, 0.3, 0.88, 0.94, 40, 2),
		MagIn = trimmed(sound(ID.ShotgunShell, 0.55, 0.74, 0.8, 60, 2), SHELL_IN, SHELL_IN_FADE),
		DryFire = sound(ID.DryFire, 0.6, 0.82, 0.88, 40, 3),
	},
	[Enums.Weapon.TeslaRifle] = {
		--[[ The capacitor spooling, on the first shot of a burst. See
		     WeaponConfig's spinUp: this plays at the instant the trigger goes
		     down and the shot lands a third of a second later, so the sound is
		     not decoration on the delay — it is the only warning the player gets
		     that the delay is happening. ]]
		Charge = sound(ID.TeslaCharge, 0.6, 0.98, 1.03, 90, 4),
		--[[ Picking it up off the floor of the loot room. The one weapon in the
		     game that gets a draw cue for a reason other than being a toggle:
		     you find exactly one a round, and it should power on in your
		     hands. ]]
		Draw = sound(ID.TeslaDraw, 0.65, 1.0, 1.0, 70, 4),
		--[[ The whole 3.6-second reload in one sample, played at the start.
		     MagIn is deliberately absent — see the header. There is nothing to
		     seat at the end of it, and a clack there would be the shared bank
		     leaking back in through the one key somebody forgot. ]]
		MagOut = sound(ID.TeslaRecharge, 0.7, 1.0, 1.0, 80, 4),
		--[[ Out of charge. A fizzle rather than a click, because there is no
		     firing pin to fall on nothing. ]]
		DryFire = sound(ID.TeslaEmpty, 0.6, 0.98, 1.04, 45, 3),
	},
}

--[[
	The generator objective, world and panel in one table.

	Four of these are UI and three are world sounds, which normally would put
	them in two different places — and they are here together because they are
	one FEATURE, and the thing that goes wrong with this kind of audio is a cue
	somebody could not find to change. A designer retuning how the generators
	sound should not have to know which half of the file each of them lives in.

	── THE THREE WORLD ONES ARE THE POINT ──────────────────────────────────────
	`Start`, `Run` and `Gate` are played through AudioService at the machine, so
	everybody hears them from where they actually are. That is the whole reason
	this table exists: five generators spread across open streets is a job four
	people split up to do, and before these the only evidence a teammate had that
	the objective moved was a number changing on a card.

	`Run` is LOOPED and is the one with a lifetime. AudioService leaves a looped
	voice alone until its Sound is destroyed — see its sweep — so PuzzleService
	holds each one in a trove and takes it down with the round. A generator still
	humming into the next round would be a machine nobody powered.
]]
AudioConfig.Generator = {
	--[[ It turns over. Carries 260 studs, which is far — deliberately: this is
	     the cue that tells somebody three streets away that the team advanced,
	     and a start-up nobody hears is the problem it was added to fix. ]]
	Start = sound(ID.GeneratorStart, 0.85, 0.96, 1.04, 260, 5),
	--[[ And settles into a hum. Quiet and short-range, because five of these
	     running at once is the end state of every successful round and it must
	     read as the map coming alive rather than as a drone over the horde. ]]
	Run = {
		id = ID.GeneratorRun,
		ids = nil,
		volume = 0.3,
		pitchMin = 0.97,
		pitchMax = 1.03,
		rollOffMin = 10,
		rollOffMax = 85,
		looped = true,
		priority = 2,
		bus = "Ambience",
	},
	--[[ The loot-room gate. The payoff for a five-minute objective, and it used
	     to be the menu-confirm tick. Reaches further than the start-up because
	     it happens once a round and everybody should hear it land. ]]
	Gate = sound(ID.GateOpen, 0.9, 0.97, 1.03, 320, 6),

	--[[
		And the panel, which is UI and is played on the client through UiSound.

		These four replace MenuHover, MenuBack and MenuConfirm. The swap matters
		more than it sounds: a player throws about twenty switches per generator
		run, and hearing the shop's hover tick every time is what made the panels
		read as a menu drawn over a machine rather than as the machine's own
		front. Rolloff and priority are ignored on this path — UiSound is 2D —
		and are filled in anyway so a cue moved to the world later is not a
		silent surprise.
	]]
	Press = sound(ID.PanelPress, 0.45, 0.95, 1.07, 30, 2),
	Fault = sound(ID.PanelFault, 0.55, 0.98, 1.04, 30, 3),
	Solved = sound(ID.PanelSolved, 0.6, 0.99, 1.02, 30, 4),
	Open = sound(ID.PanelOpen, 0.5, 0.99, 1.02, 30, 3),
	--[[ CONNECT THE FUSE (UI/FuseBoard): the current getting into one more tile,
	     from the bottom of the band at the fuse to its top at the lamp. Above the
	     press (0.95-1.07), and above what stands behind UI.TubeStrike
	     (1.22-1.30), which share the sample. ]]
	Current = sound(ID.PanelPress, 0.3, 1.38, 1.9, 30, 2),
}

--[[
	The three boards only Campaign's light towers have (UI/EchoBoard, UI/DialBoard,
	UI/CrankBoard), beside the four above that they share: all of it 2D and on one
	screen. No recording of their own. Each is a sample this file has, on a band of its
	own beside what else is on that sample.
]]
AudioConfig.TowerBoard = {
	--[[ REPEAT THE SIGNAL: a tone for each lamp, left to right and low to high, far enough
	     apart to go by them with closed eyes. The menu's chime is the same sample at 1. ]]
	Lamp = {
		trimmed(sound(ID.SoftChime, 0.5, 0.75, 0.75, 30, 3), 0.7, 0.3),
		trimmed(sound(ID.SoftChime, 0.5, 0.89, 0.89, 30, 3), 0.7, 0.3),
		trimmed(sound(ID.SoftChime, 0.5, 1.12, 1.12, 30, 3), 0.7, 0.3),
		trimmed(sound(ID.SoftChime, 0.5, 1.5, 1.5, 30, 3), 0.7, 0.3),
	},
	--[[ TUNE THE SIGNAL. Rain at twice its speed is a good static (the first film's TV does the
	     same), the false station plays the tune Wally carries about, and the right one is a
	     radio's beep that comes through the higher and oftener the nearer the knob is. ]]
	Hiss = {
		id = ID.RainLoop,
		ids = nil,
		volume = 0.16,
		pitchMin = 2.1,
		pitchMax = 2.1,
		rollOffMin = 8,
		rollOffMax = 30,
		looped = true,
		priority = 1,
	},
	Music = {
		id = ID.MusicBox,
		ids = nil,
		volume = 0.22,
		pitchMin = 0.92,
		pitchMax = 0.92,
		rollOffMin = 8,
		rollOffMax = 30,
		looped = true,
		priority = 1,
	},
	Station = trimmed(sound(ID.RadioBeep, 0.3, 1.1, 1.3, 30, 2), 0.3, 0.1),
	-- The knob's clicks, and the needle's steps on the slow way.
	Click = trimmed(sound(ID.CounterTick, 0.22, 0.8, 0.88, 20, 1), 0.14, 0.05),
	-- One of several is done.
	Right = trimmed(sound(ID.PanelSolved, 0.5, 1.26, 1.3, 30, 3), 1.2, 0.4),
	--[[ START THE GENERATOR: a pull that takes, higher with each, a miss, and the engine that
	     stays on. A tower's own start-up is 1.12-1.18 and a generator's 0.96-1.04. ]]
	Turn = trimmed(sound(ID.GeneratorStart, 0.5, 1.24, 1.5, 30, 3), 1.1, 0.4),
	Cough = trimmed(sound(ID.GeneratorStart, 0.5, 0.6, 0.66, 30, 3), 0.5, 0.2),
	Start = trimmed(sound(ID.GeneratorStart, 0.6, 1.06, 1.08, 30, 4), 2.6, 1),
}

--[[
	A loot room that has its light back (server Level/LootRoomDressing), and all of it from where it is.

	Quiet on purpose. The gate rolling up is the loud half of that moment and is heard three streets away.
	These are for whoever goes in: the breaker going home, a tick for each tube, the tubes' hum, and the coil
	in the corner. The two hums are looped, and the room holds them until the round ends. They are the Tesla
	rifle's, which is what stands under the coil.
]]
AudioConfig.LootRoom = {
	-- (A smaller one than a light tower's, which has this recording as it is: Campaign.TowerLit.)
	Breaker = instead(
		trimmed(sound(ID.BreakerSwitch, 0.7, 1.08, 1.12, 70, 3), 1.2, 0.4),
		sound(ID.PanelPress, 0.8, 0.66, 0.7, 70, 3)
	),
	TubeStrike = instead(
		trimmed(sound(ID.FluorescentLight, 0.55, 0.92, 0.96, 60, 2), 0.5, 0.15),
		sound(ID.PanelPress, 0.4, 1.1, 1.16, 60, 2)
	),
	TubeHum = {
		id = ID.TeslaHum,
		ids = nil,
		volume = 0.07,
		pitchMin = 0.62,
		pitchMax = 0.66,
		rollOffMin = 6,
		rollOffMax = 34,
		looped = true,
		priority = 1,
		bus = "Ambience",
	},
	CoilHum = {
		id = ID.TeslaHum,
		ids = nil,
		volume = 0.14,
		pitchMin = 0.9,
		pitchMax = 0.94,
		rollOffMin = 5,
		rollOffMax = 28,
		looped = true,
		priority = 1,
		bus = "Ambience",
	},
	-- Now and then, not with every flash of it, and higher than the spark in a light tower's fuse.
	CoilSpark = instead(
		trimmed(sound(ID.ElectricSpark, 0.2, 1.08, 1.2, 36, 1), 0.7, 0.25),
		sound(ID.TeslaArc, 0.14, 1.16, 1.26, 36, 1)
	),
}

--[[ What is heard of the two weapons out of a game pass away from the gun itself, by the names Effects/LampFlames
     and Effects/Fireworks ask for them. This screen plays them, where they are seen. The blast of a firework is
     the server's, as every blast (AudioConfig.Explosion): `FireworkBurst` is the crack on top of it. ]]
AudioConfig.Special = {
	-- A flame takes hold of what it hit, and one that water puts out.
	LampStick = trimmed(sound(ID.LampStick, 0.26, 0.82, 0.94, 70, 1), 0.4, 0.25),
	LampOut = trimmed(sound(ID.LampOut, 0.24, 1.5, 1.65, 50, 1), 0.45, 0.3),
	RocketWhistle = trimmed(sound(ID.RocketWhistle, 0.34, 1.75, 1.9, 260, 3), 1.4, 0.3),
	FireworkBurst = trimmed(sound(ID.FireworkBurst, 0.5, 1.42, 1.55, 460, 4), 1.4, 0.8),
	FireworkCrackle = trimmed(sound(ID.FireworkCrackle, 0.36, 1.25, 1.5, 240, 2), 0.55, 0.25),
} :: { [string]: SoundDefinition }

AudioConfig.WeaponReload = {
	--[[ A recording each. They were one sample at three pitches. The bands are narrow, because
	     what tells them apart is what they are. ]]
	MagOut = instead(
		trimmed(sound(ID.MagOut, 0.5, 0.97, 1.03, 60, 2), 1.2, 0.3),
		trimmed(sound(ID.GunReload, 0.5, 0.98, 1.06, 60, 2), 1.2, 0.3)
	),
	MagIn = instead(
		trimmed(sound(ID.MagIn, 0.5, 0.97, 1.03, 60, 2), 1.2, 0.3),
		trimmed(sound(ID.GunReload, 0.5, 0.92, 1.0, 60, 2), 1.2, 0.3)
	),
	Bolt = instead(
		trimmed(sound(ID.BoltPull, 0.5, 0.97, 1.03, 60, 2), 1.2, 0.3),
		trimmed(sound(ID.GunReload, 0.45, 1.08, 1.16, 60, 2), 1.2, 0.3)
	),
	ShellInsert = trimmed(sound(ID.ShotgunShell, 0.55, 0.96, 1.06, 60, 2), SHELL_IN, SHELL_IN_FADE),
	Pump = sound(ID.ShotgunPump, 0.7, 0.97, 1.03, 90, 3),
	DryFire = sound(ID.DryFire, 0.6, 0.98, 1.02, 40, 3),
	-- A hammer that is drawn back until it is caught: the same click, smaller.
	Cock = sound(ID.DryFire, 0.35, 1.2, 1.28, 40, 3),
} :: { [string]: SoundDefinition }

--[[
	Impacts. Flesh rotates through three samples because it plays on literally
	every connecting shot; Bone is the headshot and is intentionally a single,
	consistent, instantly recognisable sound — you want players to learn it.
]]
AudioConfig.Impact = {
	Flesh = varied({ ID.BodyShot1, ID.BodyShot2, ID.BodyShot3 }, 0.78, 0.92, 1.1, 130, 4),
	Bone = sound(ID.Headshot, 0.9, 0.96, 1.05, 150, 6),

	Concrete = sound(ID.ImpactConcrete, 0.5, 0.9, 1.14, 110, 1),
	Metal = sound(ID.ImpactMetal, 0.6, 0.88, 1.16, 130, 1),
	Wood = sound(ID.ImpactWood, 0.5, 0.9, 1.14, 110, 1),
	Glass = sound(ID.ImpactGlass, 0.65, 0.92, 1.1, 140, 2),
	Water = sound(ID.ImpactWater, 0.45, 0.92, 1.08, 100, 1),
	Dirt = sound(ID.ImpactDirt, 0.45, 0.9, 1.14, 100, 1),
} :: { [string]: SoundDefinition }

--[[
	Wood coming apart under the horde.

	Both rows are the existing impact sample, and deliberately so: a break is the
	same material making the same kind of noise, louder and lower. Swapping in a
	dedicated splintering sample later is two ids here and nothing else, which is
	the point of the row existing at all rather than the service reaching for
	Impact.Wood itself.

	The hit is quiet and low priority — six bodies on one door is six of these a
	second, and at full volume that is a wall of clicking rather than an event.
	The break is loud and high priority because it happens once and it is the
	thing the team has to hear over the horde that caused it.
]]
--[[
	Random events.

	Siren is the announcement every event but the bonus shares — one sound for
	"something is coming", so the banner and the noise arrive together and a
	player who has heard it once knows to read the top of the screen. The bonus
	is something to win, and comes up with UI.ObjectiveChange instead.

	Radio is a STAND-IN, and named as such rather than quietly borrowed: the
	objective blip passes for a transmission opening, and is one id here away from
	being the real thing. Thunder was one too, a low boom out of the sting of a
	lost round, and has its own clap now. Rain was silent until it had a recording, and is
	silent again without it: a wrong loop running for two minutes is worse than none.
]]
AudioConfig.Event = {
	Siren = sound(ID.EventSiren, 0.65, 0.98, 1.02, 200, 8),
	Thunder = instead(
		trimmed(sound(ID.ThunderClap, 0.8, 0.88, 1.02, 400, 6), 7, 2.5),
		sound(ID.FailureSting, 0.8, 0.55, 0.75, 400, 6)
	),
	Radio = sound(ID.ObjectiveChange, 0.5, 0.9, 1.0, 90, 4),
	RainLoop = instead(sound(ID.RainLoop, 0.45, 0.98, 1.02, 120, 2), sound(EMPTY, 0.5, 0.98, 1.02, 120, 2)),
	--[[ A CAR'S HORN, once: AlarmService plays it every 0.9 s for as long as the alarm goes, and its lamps are
	     lit for the first half of that (HONK_LONG). So a honk is over as they go out, however long the
	     recording is, or an alarm is one long note. Before it there was the event siren, an octave up. ]]
	CarHorn = instead(
		trimmed(sound(ID.CarHorn, 0.8, 0.99, 1.01, 230, 6), 0.55, 0.1),
		trimmed(sound(ID.EventSiren, 0.8, 1.56, 1.6, 230, 6), 0.45, 0.06)
	),
	-- A lamp going out down the street: the panel's switch, low and heavy enough to carry.
	LampOut = sound(ID.PanelPress, 1, 0.52, 0.58, 220, 5),
} :: { [string]: SoundDefinition }
AudioConfig.Event.RainLoop.looped = true
-- Weather is a place, not a warning. See AudioConfig.Groups.
AudioConfig.Event.Thunder.bus = "Ambience"
AudioConfig.Event.RainLoop.bus = "Ambience"

--[[
	Footsteps, replacing Roblox's default running sound.

	Two loops rather than one pitched two ways. The default behaviour — one
	sample whose PlaybackSpeed scales with velocity — is why every Roblox
	character sounds like it is walking on the same floor at the same weight, and
	the difference between a survivor moving carefully and one committing to a
	run is most of what the crouch and sprint controls are FOR. Hearing it is how
	a player knows a teammate just broke cover.

	Quiet and short-ranged on purpose. This plays on every survivor in earshot at
	once, continuously, and it is competing with gunfire and a horde — a footstep
	that is loud enough to notice on its own is one that is far too loud when
	four people are running.
]]
AudioConfig.Footstep = {
	Walk = sound(ID.FootstepWalk, 0.35, 0.94, 1.06, 42, 1),
	Sprint = sound(ID.FootstepSprint, 0.45, 0.96, 1.04, 60, 1),
	--[[ A slide: from its beginning each time, for as long as the slide goes, and looped for a long
	     ramp. Louder than a step because it is heard once, where a step is a loop of them. It was the
	     dirt impact, pitched well down. ]]
	Slide = instead(
		sound(ID.BodySlide, 0.55, 0.96, 1.04, 70, 1),
		sound(ID.ImpactDirt, 0.62, 0.55, 0.62, 70, 1)
	),
} :: { [string]: SoundDefinition }
AudioConfig.Footstep.Walk.looped = true
AudioConfig.Footstep.Sprint.looped = true
AudioConfig.Footstep.Slide.looped = true

AudioConfig.Barricade = {
	Hit = sound(ID.ImpactWood, 0.42, 0.86, 1.12, 90, 1),
	Break = sound(ID.ImpactWood, 0.95, 0.55, 0.68, 170, 6),
	-- One plank of a set, torn off: the same, lighter and higher.
	Plank = sound(ID.ImpactWood, 0.9, 0.72, 0.9, 150, 5),
} :: { [string]: SoundDefinition }

--[[ Boards (Level/BoardService), out of what there is: a hammer is wood struck short and high with a nail in it,
     a saw stroke is wood drawn slow. A recording of a hammer is on the list in docs/AUDIO_NEEDED.md. ]]
AudioConfig.Boards = {
	Hammer = sound(ID.ImpactWood, 0.62, 1.2, 1.32, 90, 2),
	Nail = sound(ID.ImpactMetal, 0.2, 1.5, 1.75, 60, 1),
	Saw = sound(ID.ImpactWood, 0.4, 0.62, 0.72, 60, 1),
	Down = sound(ID.ImpactWood, 0.6, 0.8, 0.92, 90, 2),
} :: { [string]: SoundDefinition }
for _, row in AudioConfig.Boards do
	row.category = "Barricade" -- and out of its share of the voices (AudioService)
end

--[[
	Something in the world coming apart, by the kind of pieces it breaks into
	(DestructionConfig.Kinds): a window, a crate, a wall's worth of stone, a
	sheet of metal, and Soft for everything unlisted. Played once per break by
	DestructionService, where the break happened.

	Every row is an existing impact sample, LOUDER and LOWER than the hit it
	borrows from, for the reason Barricade.Break gives: a break is the same
	material making the same noise, bigger. Glass is the brightest of the five
	on purpose — a window going is the break a team should be able to pick out
	of a firefight without looking. Soft is the quietest, a dull knock of wood,
	because it is the least interesting thing to hear break.

	Priority 6, Barricade.Break's: one event, worth its voice when the budget is
	full. A blast plays at most DestructionConfig.Sound.MaxPerBlast of these,
	one per kind, so a row of windows is one crash rather than twelve. Swapping
	in real shatter and splinter samples is five ids here and nothing else.
]]
AudioConfig.Destruction = {
	Glass = sound(ID.ImpactGlass, 0.95, 0.8, 0.94, 190, 6),
	Wood = sound(ID.ImpactWood, 0.95, 0.58, 0.7, 170, 6),
	Stone = sound(ID.ImpactConcrete, 1.0, 0.52, 0.64, 180, 6),
	Metal = sound(ID.ImpactMetal, 0.9, 0.6, 0.72, 180, 6),
	Soft = sound(ID.ImpactWood, 0.7, 0.48, 0.58, 130, 5),
} :: { [string]: SoundDefinition }

--[[
	What a melee sounds like landing on a body, by what did the landing.

	Every melee hit used to play Impact.Flesh — the same generic body-shot sample
	a bullet uses — so a lead pipe and a machete connecting were indistinguishable
	events. They should not be: a blade is the sound that goes with a body coming
	apart, and a blunt weapon is the sound that goes with one being thrown.

	Keyed by weapon rather than by a field on WeaponConfig, because this is purely
	an audio decision and WeaponConfig is about what a weapon DOES. `meleeImpact`
	below resolves it, and anything unlisted falls back to the bullet sound rather
	than to silence.
]]
AudioConfig.MeleeImpact = {
	Blunt = sound(ID.BluntFlesh, 0.82, 0.92, 1.08, 140, 5),
	Blade = sound(ID.BladeFlesh, 0.78, 0.94, 1.06, 140, 5),
	-- A blade's where bodies stay whole (GoreConfig.staysWhole): a blow, short and light, no cut.
	Edge = sound(ID.BluntFlesh, 0.7, 1.16, 1.28, 140, 5),
} :: { [string]: SoundDefinition }

--[[
	A melee attack that is not the ordinary swing.

	One entry, for the classic sword's lunge. The original has SwordSlash and
	SwordLunge as two separate samples and plays them on the two different
	attacks, because the lunge is a commitment — over a second of standing still
	— and a player has to be able to hear that they made it rather than work it
	out from the damage afterwards.

	Same sample as the swing, pitched DOWN rather than up and carrying half again
	as far, which is this file's own convention for the pack: every sound in it
	is an existing id re-pitched, and when real classic audio exists only the id
	changes. The swing is quiet and high because a light blade moves fast; the
	lunge is the same blade thrown forward with a body behind it.
]]
AudioConfig.WeaponLunge = {
	[Enums.Weapon.ClassicSword] = sound(ID.MacheteSwing, 0.85, 0.8, 0.88, 105, 4),
} :: { [string]: SoundDefinition }

--[[ What one melee attack sounds like. `lunging` picks the heavier sample where
     a weapon has one, and every weapon that does not simply swings — which is
     every melee in the game but the sword. ]]
function AudioConfig.meleeSwing(weaponId: string?, lunging: boolean?): SoundDefinition?
	if typeof(weaponId) ~= "string" then
		return nil
	end
	if lunging then
		local heavy = AudioConfig.WeaponLunge[weaponId]
		if heavy then
			return heavy
		end
	end
	return AudioConfig.WeaponFire[weaponId]
end

--[[ What a gun with a suppressor on it is, for AudioConfig.Suppressed: its class (WeaponConfig), but for
     the ones that are not in here, which are rifles. One that never takes a suppressor needs no line. ]]
local SUPPRESSED_KIND: { [string]: string } = {
	[Enums.Weapon.M1911A1] = "Pistol",
	[Enums.Weapon.M9] = "Pistol",
	[Enums.Weapon.Glock18] = "Pistol",
	[Enums.Weapon.UMP45] = "SMG",
	[Enums.Weapon.AKS74U] = "SMG",
	[Enums.Weapon.KrissVector] = "SMG",
	[Enums.Weapon.MP7A1] = "SMG",
	[Enums.Weapon.MAC10] = "SMG",
	[Enums.Weapon.P90] = "SMG",
	[Enums.Weapon.M249] = "LMG",
	[Enums.Weapon.M60E4] = "LMG",
	[Enums.Weapon.MK11] = "Marksman",
	[Enums.Weapon.ScopedMk18] = "Marksman",
	[Enums.Weapon.M1AEBR] = "Marksman",
	[Enums.Weapon.M24] = "Marksman",
}

function AudioConfig.suppressedShot(weaponId: string): SoundDefinition
	return AudioConfig.Suppressed[SUPPRESSED_KIND[weaponId] or "Rifle"]
end

--[[ What is quiet without a suppressor: its own row is what it sounds like, and nothing is put in the
     place of that (Util/ShotSound). ]]
AudioConfig.QuietByItself = table.freeze({
	[Enums.Weapon.Crossbow] = true,
	[Enums.Weapon.Lamplighter] = true,
}) :: { [string]: boolean }

local MELEE_IMPACT_KIND: { [string]: string } = {
	[Enums.Weapon.BaseballBat] = "Blunt",
	[Enums.Weapon.LeadPipe] = "Blunt",
	[Enums.Weapon.Machete] = "Blade",
	[Enums.Weapon.FireAxe] = "Blade",
	[Enums.Weapon.Knife] = "Blade",
}

--[[ The impact for a weapon, or the generic flesh hit for anything that is not
     a melee at all — which is what the shove, and any melee added without a row
     above, should sound like rather than nothing. ]]
function AudioConfig.meleeImpact(weaponId: string?): SoundDefinition
	local kind = if typeof(weaponId) == "string" then MELEE_IMPACT_KIND[weaponId] else nil
	if kind == "Blade" and GoreConfig.staysWhole() then
		kind = "Edge"
	end
	return if kind then AudioConfig.MeleeImpact[kind] else AudioConfig.Impact.Flesh
end

--[[ Gore. Falls back to the body-shot samples pitched down hard, which reads as
     a heavier, wetter version of the same event — better than silence, and
     genuinely convincing until dedicated samples are uploaded. ]]
--[[
	BECOME WALRUS, which is the only ability in the game with a voice of its own.

	── THE HURT SOUND IS THE RPG'S, AND THAT IS THE POINT ──────────────────────
	Taking a hit plays WalrusFire — the same sample the RPG-7 Walrus Spec fires
	with. Not a shortcut: the two arrive together on one code and are the same
	joke, so a walrus that grunts in the launcher's voice ties the present to
	itself. Pitched down and quieter than the gun, so it reads as the same animal
	rather than as a rocket going off behind you.

	── AND IT IS THROTTLED WHERE IT IS PLAYED ──────────────────────────────────
	A walrus stood in a horde takes a hit about twice a second, and a sample per
	hit would be a wall of noise on the one ability whose whole feeling is being
	unbothered. BecomeWalrus rate-limits it; see HURT_INTERVAL there.
]]
AudioConfig.Walrus = {
	Hurt = sound(ID.WalrusFire, 0.7, 0.62, 0.7, 120, 3),
	--[[ Looping is deliberately NOT set. The breath ticks on the server and each
	     tick plays this, so a looped emitter would be a second thing to start and
	     stop and to leak if the walrus ended mid-breath. ]]
	Flame = sound(ID.WalrusFlame, 0.75, 0.95, 1.06, 110, 3),
	--[[ Loudest of the three and carrying furthest, because a bonk is the thing
	     a teammate across the street most wants to have heard. ]]
	Bonk = sound(ID.WalrusBonk, 0.95, 0.9, 1.08, 180, 5),
} :: { [string]: SoundDefinition }

--[[
	Wally the Night-Light. See WallyService.

	MusicBox is the tune he plays: a LOOP on whatever he is sitting on or whoever
	is carrying him, and how a team finds him by ear. WallyService plays Chime
	instead — a soft one-shot every few seconds from the same place — only while
	MusicBox has no id, so clearing the id brings the chime back.
]]
AudioConfig.Wally = {
	MusicBox = {
		id = ID.MusicBox,
		ids = nil,
		volume = 0.4,
		pitchMin = 1,
		pitchMax = 1,
		rollOffMin = 8,
		rollOffMax = 70,
		looped = true,
		priority = 3,
	},
	--[[ The generator panel's "solved" chime, low and soft. NOT PromptAppear:
	     that sample is the pipe bomb's fuse beep, and a glowing thing on the
	     floor beeping it every few seconds told players to back away from him. ]]
	Chime = sound(ID.PanelSolved, 0.32, 1.12, 1.2, 70, 3),
	--[[ A claw landing on him: a small glassy knock, so a team busy elsewhere
	     hears that he is being hit before he is gone. Rate-limited by WallyService. ]]
	Hurt = sound(ID.ImpactGlass, 0.5, 1.25, 1.4, 110, 4),
	--[[ He breaks. Loud and far, because the whole team should know the moment
	     it happens rather than find out at the results screen. ]]
	Smashed = sound(ID.ImpactGlass, 0.95, 0.78, 0.86, 200, 6),
} :: { [string]: SoundDefinition }

--[[
	Campaign. A row without `instead` is a STAND-IN wearing another cue's sample until
	the real one arrives; see docs/AUDIO_NEEDED.md, "Campaign". The three loops have a
	lifetime: whoever starts one holds it in a trove and destroys it with the
	round, the same rule AudioConfig.Generator.Run follows.
]]
AudioConfig.Campaign = {
	-- A light tower's generator cranking over. Pitched up off the puzzle
	-- generator's so the two never read as one machine on Zombieville.
	TowerStart = sound(ID.GeneratorStart, 0.85, 1.12, 1.18, 260, 5),
	TowerRun = {
		id = ID.GeneratorRun,
		ids = nil,
		volume = 0.25,
		pitchMin = 1.1,
		pitchMax = 1.14,
		rollOffMin = 10,
		rollOffMax = 80,
		looped = true,
		priority = 2,
		bus = "Ambience",
	},
	TowerLit = instead(
		trimmed(sound(ID.BreakerSwitch, 0.95, 0.96, 1, 300, 6), 2, 0.7),
		sound(ID.GateOpen, 0.8, 1.08, 1.12, 300, 6)
	),
	TowerThreat = instead(
		trimmed(sound(ID.MetalClang, 0.75, 0.95, 1.02, 140, 4), 1.4, 0.5),
		sound(ID.ImpactMetal, 0.6, 0.8, 0.9, 140, 4)
	),
	TowerBlown = sound(ID.ImpactGlass, 0.95, 0.7, 0.78, 260, 6),
	-- A light tower's puzzle, at its junction box or its fuse: a fuse or a
	-- switch going home, a wrong answer, and the tower ready to light.
	PuzzleClunk = sound(ID.ImpactMetal, 0.75, 0.62, 0.7, 90, 3),
	PuzzleFault = sound(ID.PanelFault, 0.7, 0.92, 0.98, 60, 3),
	PuzzleReady = sound(ID.PanelSolved, 0.85, 0.86, 0.9, 140, 4),
	-- The fuse's wires joining up at the box: the crack of a spark, and from then on
	-- a small hum for as long as the box stands, the Tesla rifle's own (which is at 1.0).
	FuseSpark = instead(
		trimmed(sound(ID.ElectricSpark, 0.5, 0.96, 1.04, 70, 3), 0.9, 0.3),
		sound(ID.TeslaArc, 0.35, 1.3, 1.42, 70, 3)
	),
	FuseHum = {
		id = ID.TeslaHum,
		ids = nil,
		volume = 0.16,
		pitchMin = 0.8,
		pitchMax = 0.84,
		rollOffMin = 6,
		rollOffMax = 32,
		looped = true,
		priority = 1,
		bus = "Ambience",
	},
	-- The radio mast's breaker going in: heavy, low and far-carrying.
	MastPowerOn = sound(ID.GeneratorStart, 1.0, 0.78, 0.84, 420, 8),
	MastHum = {
		id = ID.GeneratorRun,
		ids = nil,
		volume = 0.35,
		pitchMin = 0.68,
		pitchMax = 0.72,
		rollOffMin = 12,
		rollOffMax = 160,
		looped = true,
		priority = 3,
		bus = "Ambience",
	},
	--[[ The helicopter, played by the CLIENT on its own copy during the
	     cutscene, at this row's own pitch and volume, from 30 to 700 studs
	     whatever the row says (CutsceneController's rotor). It plays through
	     this client's own effects (FL_Master), so it follows MASTER and SOUND
	     EFFECTS and takes the bus's trim (Mix.MasterVolume, 0.55). A real rotor
	     now; its stand-in was a generator at half speed. ]]
	RotorLoop = instead({
		id = ID.HelicopterLoop,
		ids = nil,
		volume = 0.55,
		pitchMin = 0.99,
		pitchMax = 1.01,
		rollOffMin = 30,
		rollOffMax = 700,
		looped = true,
		priority = 9,
	}, sound(ID.GeneratorRun, 0.49, 0.46, 0.5, 700, 9)),
} :: { [string]: SoundDefinition }

--[[
	An explosion: pipe bombs, both RPG-7s (ProjectileService) and every shell
	of the airstrike (Airstrike). Two layers fired together at the blast, not a
	choice between them. The BLAST is the close, hard crack and rolls off
	sooner; the BOOM is the low body and the debris that tells somebody across
	the map that it happened. Each is its own recording, so the bands sit
	either side of 1.0 rather than dragging a shotgun an octave down, which is
	what every explosion was before these.

	The boom is one step under the blast (8 against 9). The bank's voice
	budget only lets a sound evict a STRICTLY quieter one, so at equal rank an
	airstrike's ten ringing layers left every rocket fired after them silent;
	one step down, a fresh blast always gets through by taking the oldest
	boom's tail.
]]
AudioConfig.Explosion = {
	Blast = sound(ID.ExplosionBlast, 0.9, 0.95, 1.05, 500, 9),
	Boom = sound(ID.ExplosionBoom, 1.0, 0.95, 1.05, 900, 8),
} :: { [string]: SoundDefinition }

AudioConfig.Gore = {
	Dismember = varied({ ID.BodyShot2, ID.BodyShot3 }, 0.95, 0.66, 0.76, 170, 6),
	Gib = varied({ ID.BodyShot1, ID.BodyShot3 }, 1.0, 0.55, 0.65, 210, 7),
	Decapitate = sound(ID.Headshot, 0.95, 0.7, 0.8, 180, 6),
	-- A melee weapon's own kill: the blade going through, and the bat not.
	Slice = sound(ID.BladeFlesh, 0.95, 0.72, 0.82, 150, 6),
	Crush = sound(ID.BluntFlesh, 1.0, 0.62, 0.72, 160, 6),
	BodyFall = varied({ ID.BodyFall1, ID.BodyFall2, ID.BodyFall3 }, 0.55, 0.94, 1.06, 95, 2),
	Squelch = varied({ ID.BodyShot1, ID.BodyShot2 }, 0.4, 0.8, 1.0, 60, 1),
} :: { [string]: SoundDefinition }

--[[
	Infected vocalisations. In Left 4 Dead these are not flavour — they are the
	early-warning system, and a player who knows the Hunter growl survives where
	one who does not, does not. Priorities here are set high on purpose: when the
	voice budget is exhausted mid-horde, a Tank roar must never be the sound that
	gets dropped in favour of a common's groan.
]]
AudioConfig.Infected = {
	--[[ Sets, not samples, and the bands narrowed to match. The wide windows
	     (0.82-1.18 on the groan) were one recording stretched to fake a crowd;
	     with four groans that much shift only smears them. The death was the
	     snarl pitched down. ]]
	CommonIdle = varied(
		{ ID.ZombieGroan, ID.ZombieGroan2, ID.ZombieGroan3, ID.ZombieGroan4 },
		0.35,
		0.9,
		1.1,
		90,
		1
	),
	CommonAlert = sound(ID.ZombieHorde, 0.65, 0.92, 1.08, 220, 4),
	--[[ The one that says a wall is coming, and from which side (Director/WaveShape). Low and long, so that it is
	     never taken for the cry above, and it carries over the whole of a street map. ]]
	HordeHowl = trimmed(sound(ID.ZombieHorde, 0.8, 0.74, 0.80, 520, 9), 6, 1.5),
	--[[ A nest asleep, looped on one of them: heard round the corner before they are seen, and gone the moment they
	     wake (Director/SleeperService). And the shriek they wake with, higher than any Hunter's. ]]
	SleeperBreath = sound(ID.HeavyBreathing, 0.6, 0.58, 0.64, 70, 4),
	SleeperWake = instead(
		trimmed(sound(ID.CreatureShriek, 0.85, 1.34, 1.42, 240, 7), 1.2, 0.4),
		sound(ID.ZombieHorde, 0.8, 1.2, 1.28, 240, 7)
	),
	-- The one that does not turn, when it does (Events/Caller): lower and longer than a Hunter's, and it carries.
	CallerShriek = instead(
		trimmed(sound(ID.CreatureShriek, 1, 0.78, 0.82, 420, 9), 2.2, 0.7),
		sound(ID.ZombieHorde, 1, 1.1, 1.16, 420, 9)
	),
	--[[ Something that wants out (Events/Knocking): the wood and the metal of a hit, far lower. Six of each, so no
	     two are the same height. ]]
	KnockWood = sound(ID.ImpactWood, 1, 0.5, 0.56, 200, 7),
	KnockMetal = sound(ID.ImpactMetal, 1, 0.44, 0.5, 200, 7),
	CommonAttack = varied({ ID.ZombieSnarl1, ID.ZombieSnarl2, ID.ZombieSnarl3 }, 0.55, 0.92, 1.08, 90, 3),
	CommonDeath = varied(
		{ ID.ZombieDeath1, ID.ZombieDeath2, ID.ZombieDeath3, ID.ZombieDeath4 },
		0.5,
		0.94,
		1.06,
		110,
		2
	),

	HunterIdle = sound(ID.CreatureGrowl, 0.75, 0.97, 1.03, 320, 6),
	HunterPounce = instead(
		trimmed(sound(ID.CreatureShriek, 0.9, 0.97, 1.04, 340, 7), 1.8, 0.6),
		sound(ID.CreatureGrowl, 0.9, 1.18, 1.26, 340, 7)
	),

	JockeyIdle = sound(ID.InsaneLaugh, 0.7, 0.97, 1.05, 300, 6),
	JockeyRide = sound(ID.InsaneLaugh, 0.85, 1.06, 1.14, 260, 7),

	ChargerIdle = sound(ID.MonsterBellow, 0.6, 1.08, 1.16, 280, 5),
	-- From the first step back to the end of a long charge, and no longer.
	ChargerCharge = instead(
		trimmed(sound(ID.BeastRoar, 1.0, 0.97, 1.02, 400, 8), 3, 1),
		sound(ID.MonsterBellow, 1.0, 0.94, 1.0, 400, 8)
	),

	--[[
		The pins, while they are killing somebody.

		A pinned survivor cannot free themselves — that is the entire design, and
		it makes the rescue somebody else's job. Four specials hold a survivor
		down, and JockeyRide above was the only one of the four that could be
		heard doing it: the Hunter clawed, the Charger pummelled and the Tongue
		constricted in silence, so a teammate two rooms away had a HUD marker and
		nothing to turn toward. These are the missing three.

		Deliberately louder and further-carrying than each creature's own idle,
		and priority 8: this is a call for help, and it is the last sound that
		should be dropped when the voice budget runs out mid-horde. Pitched off
		the same samples the creature already uses, so a Hunter on your friend
		still reads as a Hunter.
	]]
	HunterClaw = sound(ID.CreatureGrowl, 0.95, 1.3, 1.42, 380, 8),
	ChargerPummel = sound(ID.MonsterBellow, 0.95, 1.2, 1.3, 380, 8),
	TongueDrag = sound(ID.CreatureGrowl, 0.9, 0.66, 0.74, 400, 8),

	--[[ What a Charger does to somebody. The slam used to play the bellow that says a charge is coming,
	     and the blows after it nothing at all. ]]
	ChargerSlam = instead(
		trimmed(sound(ID.GroundSlam, 1.0, 1.02, 1.1, 320, 8), 1.8, 0.7),
		sound(ID.ImpactConcrete, 1.0, 0.7, 0.78, 320, 8)
	),
	ChargerHit = sound(ID.ImpactConcrete, 0.75, 0.94, 1.06, 220, 6),
	--[[ One of the feet of that recording, not all of it: it walks and charges at its own pace,
	     and the sound comes with the foot (Config/InfectedPoses/Charger.lua). Lighter than a
	     Tank's, and not to be heard as one. ]]
	ChargerStep = trimmed(sound(ID.HeavyFootsteps, 0.5, 1.18, 1.3, 190, 4), 0.34, 0.12),

	--[[ The three "you are standing in the wrong place" specials. Every one of
	     them is a warning first and a threat second, so the idle carries further
	     than the creature can act: a Tongue you cannot hear is a Tongue nobody
	     can answer, and hearing it IS the counter. ]]
	TongueIdle = instead(
		trimmed(sound(ID.MonsterCough, 0.7, 0.95, 1.03, 420, 6), 1.6, 0.5),
		sound(ID.CreatureGrowl, 0.7, 0.82, 0.9, 420, 6)
	),
	TongueGrab = sound(ID.CreatureGrowl, 0.95, 0.74, 0.82, 460, 8),
	--[[ It ruptures. The Boomer's burst is this same bellow pitched UP into a wet
	     pop; dropped to two thirds it is a lungful of gas leaving something that
	     had been holding it, which is the other half of what makes a player
	     hesitate before shooting one at arm's length. Carries as far as the
	     Boomer's for the same reason — everybody near it needs to know the cloud
	     is there before they walk into it. ]]
	TongueBurst = sound(ID.MonsterBellow, 0.95, 0.62, 0.72, 420, 9),

	BoomerIdle = instead(
		trimmed(sound(ID.MonsterGurgle, 0.75, 0.94, 1.02, 300, 6), 2.2, 0.8),
		sound(ID.ZombieGroan, 0.75, 0.7, 0.78, 300, 6)
	),
	--[[ A recording of its own, as it starts to vomit and again as that lands: the
	     gurgle is heard every few seconds while it walks, so the attack needs a
	     sound that means only itself. ]]
	BoomerHeave = instead(
		trimmed(sound(ID.Retch, 0.9, 0.95, 1.02, 300, 7), 1.8, 0.5),
		sound(ID.ZombieGroan, 0.85, 0.56, 0.64, 300, 7)
	),
	BoomerBurst = sound(ID.MonsterBellow, 1.0, 1.3, 1.42, 420, 9),

	--[[ One hiss for both, low while it walks about and high and short when it spits.
	     Their stand-ins are the Hunter's growl, above everything the Hunter does with
	     it, whose claws end at 1.42: a Spitter in the next room used to be heard as a
	     Hunter on somebody. ]]
	SpitterIdle = instead(
		trimmed(sound(ID.SnakeHiss, 0.7, 0.92, 0.99, 320, 6), 1.5, 0.6),
		sound(ID.CreatureGrowl, 0.7, 1.52, 1.62, 320, 6)
	),
	SpitterSpit = instead(
		trimmed(sound(ID.SnakeHiss, 0.9, 1.14, 1.22, 380, 7), 1, 0.4),
		sound(ID.CreatureGrowl, 0.9, 1.68, 1.8, 380, 7)
	),
	--[[ Its own death, from Spitter.onDeath: a special's death is the module's
	     to voice, and CommonDeath is never played for one. Carries like its
	     idle, because "the Spitter is down" is news for the whole team. ]]
	SpitterDeath = sound(ID.SpitterDeath, 0.8, 0.97, 1.03, 300, 6),

	WitchCry = sound(ID.WomanCrying, 0.8, 0.99, 1.01, 460, 7),
	WitchSummon = sound(ID.ZombieHorde, 0.95, 0.86, 0.94, 520, 8),
	WitchStartle = sound(ID.WomanCrying, 1.0, 1.25, 1.35, 500, 9),

	TankRoar = sound(ID.MonsterRoar, 1.0, 0.98, 1.02, 700, 9),
	TankFootstep = sound(ID.HeavyFootsteps, 0.7, 0.95, 1.05, 280, 5),
	--[[ The arms going up before the swing. Short-range beside the roar: it is
	     for whoever is about to be hit. No caption, because the swing lands in
	     0.4 s, which is less than it takes to read one. The recording is quiet for
	     its first 0.52 s (measured in Roblox): from its beginning it came after the blow. ]]
	TankSwing = instead(
		startsAt(trimmed(sound(ID.MonsterGrunt, 0.95, 0.9, 0.97, 240, 8), 1, 0.35), 0.5),
		sound(ID.MonsterBellow, 0.9, 0.8, 0.88, 240, 8)
	),
	--[[ A swing that hit nobody, and the window that opens behind it. A DIFFERENT
	     sample from the roar on purpose: the roar means "it is here" and carries
	     700 studs to say so, and this one means "hit it now" and is only worth
	     hearing by the people close enough to. Pitched above the Tank's own cues
	     rather than under them — everything below a Tank's register in this file
	     is a bigger thing, and this is the one moment the Tank is a smaller one. ]]
	TankStagger = instead(
		trimmed(sound(ID.BeastWounded, 0.95, 0.97, 1.03, 420, 8), 1.8, 0.6),
		sound(ID.MonsterBellow, 0.95, 1.14, 1.22, 420, 8)
	),

	--[[ A boss that staggers from what it has taken (HitFeelConfig.Stumble), each in its own
	     register: the hurt beast for the Tank, the beast's roar for the machine, whose steam
	     already means something else, and for the Bacteria Monster his own screech, higher and
	     broken off. ]]
	TankStumble = instead(
		trimmed(sound(ID.BeastWounded, 1.0, 0.86, 0.92, 460, 9), 1.6, 0.6),
		sound(ID.MonsterBellow, 1.0, 1.02, 1.1, 460, 9)
	),
	MetallicStumble = instead(
		trimmed(sound(ID.BeastRoar, 1.0, 0.7, 0.76, 560, 9), 1.6, 0.6),
		sound(ID.MonsterRoar, 1.0, 0.74, 0.8, 560, 9)
	),
	BacteriaStumble = instead(
		trimmed(sound(ID.BacteriaScreech, 1.0, 1.16, 1.24, 560, 9), 1.8, 0.6),
		sound(ID.MonsterBellow, 1.0, 0.64, 0.72, 560, 9)
	),

	--[[ The Metallic. Its roar has a recording of its own, and so have the four it cannot
	     be fought without: the drills before a charge, the rock before a pound, the pound
	     and the steam. The rest are existing samples re-pitched, and named honestly for
	     that reason — when real servo audio exists, only the ids below change.

	     The pitches are not decoration. This thing is bigger than a Tank, so it
	     sits a full step under the Tank's cues and rolls off further; a player
	     who knows the Tank has to be able to hear at once that this is not one.
	     The three cues that gate the fight — Wind before a charge, PoundWind
	     before the ground pound, Vent when the back plates open — carry the
	     highest priority in the table, because a dropped Wind is an unavoidable
	     charge and a dropped Vent is a window nobody knew was open. The two
	     winds are different recordings, metal and rock: one says step out of
	     its lane and the other says get away from its feet. ]]
	MetallicRoar = instead(
		trimmed(sound(ID.MechanicalRoar, 1.0, 0.95, 1.0, 900, 10), 4, 1.4),
		sound(ID.MonsterRoar, 1.0, 0.66, 0.72, 900, 10)
	),
	MetallicStep = sound(ID.HeavyFootsteps, 0.85, 0.68, 0.76, 400, 6),
	MetallicWind = instead(
		trimmed(sound(ID.DrillSpinUp, 0.95, 0.97, 1.0, 560, 10), 1.6, 0.5),
		sound(ID.ImpactMetal, 0.95, 0.5, 0.56, 560, 10)
	),
	-- All of the warning there is, 0.7 s before the pound: from the first of the recording, and fading as that lands.
	MetallicPoundWind = instead(
		trimmed(sound(ID.RockCrack, 1.0, 0.98, 1.04, 320, 10), 1, 0.35),
		sound(ID.ImpactConcrete, 1.0, 0.7, 0.8, 320, 10)
	),
	MetallicCharge = sound(ID.MonsterBellow, 1.0, 0.68, 0.74, 640, 9),
	MetallicSlam = instead(
		trimmed(sound(ID.GroundSlam, 1.0, 0.76, 0.84, 580, 9), 2.4, 0.9),
		sound(ID.ImpactConcrete, 1.0, 0.54, 0.62, 580, 9)
	),
	-- As long as the plates stand open, or a little less.
	MetallicVent = instead(
		trimmed(sound(ID.SteamRelease, 0.95, 0.97, 1.02, 500, 10), 2.4, 1),
		sound(ID.FlamethrowerBurst, 0.95, 0.6, 0.68, 500, 10)
	),

	--[[ The Bacteria Monster. What it does with its feet and with the floor is made of
	     samples the game had already, WET and low, where the Metallic is dry and
	     metallic. Its voice is the owner's: a screech, which is the cue that carries
	     furthest. Then a sound for one player alone, who has him in front of them and
	     did not a moment ago (Effects/BossScare), and one for when his claws put
	     somebody on the floor or finish them. The rest is close and quiet.

	     `Bloom` is the cue that matters: a colony taking root under the team's
	     feet. It has to be audible over gunfire from the middle of a firefight,
	     because a player who cannot hear the ground going bad has to look down
	     to learn it, and looking down in this fight is how you die. ]]
	BacteriaRoar = instead(
		trimmed(sound(ID.BacteriaScreech, 1.0, 0.94, 1.03, 820, 10), 5, 1.4),
		sound(ID.MonsterBellow, 1.0, 0.52, 0.6, 820, 10)
	),
	BacteriaScare = instead(
		trimmed(sound(ID.BacteriaScare, 0.9, 1, 1, 300, 10), 4, 1.2),
		sound(ID.CreatureShriek, 0.8, 0.6, 0.62, 300, 10)
	),
	BacteriaKill = instead(
		trimmed(sound(ID.BacteriaKill, 1.0, 0.97, 1.03, 520, 10), 5, 1.2),
		sound(ID.MonsterRoar, 1.0, 0.66, 0.7, 520, 10)
	),
	BacteriaStep = sound(ID.ImpactWater, 0.7, 0.6, 0.7, 260, 5),
	BacteriaBloom = sound(ID.ImpactWater, 0.9, 0.85, 1.0, 340, 8),
	BacteriaDeath = sound(ID.MonsterRoar, 1.0, 0.5, 0.58, 700, 10),
} :: { [string]: SoundDefinition }

--[[
	What the special infected are heard to do, in words, for INFECTED CAPTIONS
	(UI/SubtitleController), and whose colour each line is drawn in.

	They go onto the sound's own row, so a sound and its words cannot drift apart:
	only a row that has them sends any (Specials/Support's playSound), and a name
	here that is no longer a row stops this file at start-up, rather than leaving
	words for a sound nobody can hear.

	They name what is HEARD, not what is happening, because one row serves more
	than one moment: JockeyRide plays on the leap as well as on the ride. No
	footsteps and no deaths: a caption is a warning, and there is one line.
]]
local function captions(kind: string, words: { [string]: string })
	for key, text in words do
		local row = AudioConfig.Infected[key]
		row.kind = kind
		row.caption = text
	end
end
-- Nobody's in particular, so it has no kind and no color of its own.
AudioConfig.Infected.HordeHowl.caption = "[THE HORDE, FAR OFF]"
-- It says from which side they come, so its words may wait for a free line as long as it is heard. In a first round it
-- goes up two seconds into the wave, and the radio and THEY'RE COMING have the line then.
AudioConfig.Infected.HordeHowl.captionWaits = 6
AudioConfig.Infected.SleeperBreath.caption = "[SLOW BREATHING]"
AudioConfig.Infected.SleeperBreath.looped = true
AudioConfig.Infected.SleeperWake.caption = "[THEY WAKE UP]"
AudioConfig.Infected.CallerShriek.caption = "[IT SCREAMS FOR THE OTHERS]"
AudioConfig.Infected.KnockWood.caption = "[SOMETHING IS POUNDING]"
AudioConfig.Infected.KnockMetal.caption = "[SOMETHING IS POUNDING]"
captions(Enums.Infected.Hunter, {
	HunterIdle = "[HUNTER GROWLS]",
	HunterPounce = "[HUNTER SHRIEKS]",
	HunterClaw = "[HUNTER CLAWING SOMEBODY]",
})
captions(Enums.Infected.Jockey, {
	JockeyIdle = "[JOCKEY LAUGHS]",
	JockeyRide = "[JOCKEY CACKLES]",
})
captions(Enums.Infected.Charger, {
	ChargerIdle = "[CHARGER GRUNTS]",
	ChargerCharge = "[CHARGER BELLOWS]",
	ChargerPummel = "[CHARGER POUNDING SOMEBODY]",
	ChargerSlam = "[CHARGER SLAMS SOMEBODY]",
})
captions(Enums.Infected.Tongue, {
	TongueIdle = "[TONGUE COUGHS]",
	TongueGrab = "[TONGUE LASHES OUT]",
	TongueDrag = "[TONGUE DRAGGING SOMEBODY]",
})
captions(Enums.Infected.Boomer, {
	BoomerIdle = "[BOOMER GURGLES]",
	BoomerHeave = "[BOOMER HEAVES]",
})
captions(Enums.Infected.Spitter, {
	SpitterIdle = "[SPITTER HISSES]",
	SpitterSpit = "[SPITTER SPITS]",
})
captions(Enums.Infected.Witch, {
	WitchCry = "[A WOMAN CRYING]", -- nobody says who, until she screams
	WitchStartle = "[WITCH SCREAMS]",
})
captions(Enums.Infected.Tank, {
	TankRoar = "[TANK ROARS]",
})
captions(Enums.Infected.Metallic, {
	MetallicRoar = "[METALLIC ROARS]",
	MetallicWind = "[METALLIC REVS UP]",
	MetallicPoundWind = "[METALLIC CRACKS THE FLOOR]",
})
captions(Enums.Infected.BacteriaMonster, {
	BacteriaRoar = "[BACTERIA MONSTER SCREECHES]",
})

--[[ How far from a sound its caption still goes up, as a part of how far the
     sound itself carries: half, which is where it is clearly heard. At the far
     end of its reach a growl is a rumour under the gunfire, and naming one the
     player cannot hear would tell them more than the game does. The server sends
     a caption this far and the client asks again from its own camera. ]]
AudioConfig.CaptionReach = 0.5

AudioConfig.Survivor = {
	Hurt = sound(ID.MaleGruntPain, 0.62, 0.94, 1.08, 80, 4),
	-- Incap is the scream pitched down: going down should sound heavier and more
	-- final than dying does at a distance, because it is the sound teammates have
	-- to react to.
	Incap = sound(ID.MaleScream, 0.85, 0.82, 0.9, 170, 6),
	Death = sound(ID.MaleScream, 0.8, 0.96, 1.04, 180, 6),
	Revived = sound(ID.Gasp, 0.65, 0.96, 1.06, 90, 4),
	HealSelf = sound(ID.Bandage, 0.55, 0.96, 1.04, 60, 3),
	--[[ The player's own hands at it, for them alone (Weapon/HealHands): the case, the first
	     aid for as long as it goes on, and a pull of the bandage for each of its turns. The
	     last is a stand-in, the bandage's own sound, short and quicker; docs/AUDIO_NEEDED.md
	     has what it should be. Quiet, because somebody who is healing is listening for
	     footsteps. ]]
	KitOpen = instead(
		trimmed(sound(ID.LatchOpen, 0.35, 0.97, 1.03, 20, 1), 1, 0.3),
		sound(ID.PanelPress, 0.22, 0.8, 0.88, 20, 1)
	),
	KitUse = instead(sound(ID.FirstAid, 0.4, 1, 1, 20, 2), sound(EMPTY, 0.4, 1, 1, 20, 2)),
	BandageTurn = sound(ID.Bandage, 0.16, 1.35, 1.55, 20, 1),
	PillsUse = sound(ID.PillBottle, 0.5, 0.98, 1.06, 50, 3),
	--[[ Not the pill bottle. Both items used to share that rattle, and a teammate
	     who hears one of the two has learned something quite different about what
	     is about to happen — pills are somebody buying time, a shot is somebody
	     about to run at something.

	     The needle itself, and before there was a recording of one the survivor's
	     gasp, pitched under Revived's. Carries further than the pills do, on purpose:
	     this is the cue worth hearing across a room. ]]
	AdrenalineUse = instead(
		trimmed(sound(ID.SyringeInjection, 0.75, 0.97, 1.03, 85, 4), 1.5, 0.4),
		sound(ID.Gasp, 0.72, 0.84, 0.92, 85, 4)
	),
	Breathing = sound(ID.HeavyBreathing, 0.5, 0.98, 1.02, 45, 2),
	Footstep = sound(EMPTY, 0.3, 0.9, 1.1, 50, 1),
} :: { [string]: SoundDefinition }

-- Looped by whoever plays it: this is the labored breathing that fades in below
-- GameConfig.Survivor.HurtThreshold and is how you hear that you are in trouble.
AudioConfig.Survivor.Breathing.looped = true

--[[ UI sounds are 2D: rollOffMax is irrelevant because AudioService plays these
     directly under SoundService rather than positioned in the world. ]]
AudioConfig.UI = {
	Pickup = sound(ID.Pickup, 0.5, 0.98, 1.04, 30, 3),
	PromptAppear = sound(ID.PromptAppear, 0.28, 1.0, 1.0, 30, 1),
	ObjectiveChange = sound(ID.ObjectiveChange, 0.55, 1.0, 1.0, 30, 4),
	-- Something bought in the shop: a till.
	Purchase = trimmed(sound(ID.CashRegister, 0.5, 0.98, 1.02, 30, 4), 2.2, 0.5),
	WaveIncoming = sound(ID.ZombieHorde, 0.55, 0.88, 0.94, 30, 6),
	--[[ An air-raid siren under the roar, from the same moment (RoundService
	     plays both). Seven seconds of a half-minute recording, the last two
	     fading: the wind-up is the cue, and the fight is louder than the rest.
	     To use a different stretch, change the 7 and the 2 here. ]]
	WaveSiren = trimmed(sound(ID.AirRaidSiren, 0.45, 1.0, 1.0, 30, 6), 7, 2),
	WaveCleared = sound(ID.WaveClearedSting, 0.7, 1.0, 1.0, 30, 6),
	Hitmarker = sound(ID.HitmarkerTick, 0.3, 0.97, 1.05, 20, 2),
	HeadshotMarker = sound(ID.HeadshotTick, 0.38, 0.99, 1.03, 20, 3),

	--[[
		The kill.

		Until now a kill sounded exactly like a hit, which meant the game's most
		important single piece of feedback — did that thing die — had to be read
		off the crosshair instead of heard. In a horde, where the crosshair is
		covered in bodies, that is the same as not being told.

		Both are their own samples now. They began as the hit ticks pitched down —
		the honest stopgap when this project had no kill-specific upload — with
		non-overlapping pitch bands doing the work of telling them apart. That is
		no longer load-bearing and the pitch is back to a natural few percent,
		because the difference is in the recording where it belongs.

		The underlying rule still holds: two cues that SHARE a sample must not
		share a pitch band. It applies here again — the motion pass's stand-ins at
		the bottom of this table borrow these samples and others — and nothing in
		the repo checks it (the verify_feel this note used to credit is not here),
		so every band in that block was checked by hand against every other cue
		on its sample. Do the same for the next one.
	]]
	KillMarker = sound(ID.KillThump, 0.5, 0.96, 1.04, 26, 4),

	--[[ Drawing the melee. Short, and quiet enough that toggling it twice in a
	     panic is not louder than the thing that caused the panic. ]]
	MeleeDraw = sound(ID.MeleeDraw, 0.4, 0.97, 1.05, 20, 2),
	--[[ The main menu turning a page. Near-silent by design — it confirms the
	     press happened, it is not an event. ]]
	MenuPage = sound(ID.MenuPage, 0.3, 0.98, 1.04, 20, 2),
	--[[ A Tank or a Witch. A real stinger rather than a tick, long enough to be a
	     moment, and played for the WHOLE TEAM rather than only for whoever landed
	     the last shot — see the boss branch in HudController's Notice handler.
	     Four people fight a Tank; four people should hear it stop. ]]
	BossKillMarker = sound(ID.BossKillSting, 0.7, 0.98, 1.02, 90, 6),

	-- Menu. Hover is deliberately near-silent: if you notice it, it is too loud.
	MenuHover = sound(ID.MenuHover, 0.18, 0.98, 1.04, 20, 1),
	MenuConfirm = sound(ID.MenuConfirm, 0.5, 1.0, 1.0, 20, 4),
	MenuBack = sound(ID.MenuBack, 0.42, 1.0, 1.0, 20, 3),
	--[[ A press that did nothing, in the round: an empty crate, no weapon for the book, a wall in between. The way
	     back's own recording, lower and quieter. The two bands must not touch. ]]
	Refused = sound(ID.MenuBack, 0.3, 0.8, 0.84, 20, 2),

	--[[ A teammate's ping, and a line off their message wheel: the key of a walkie-talkie. Short, because
	     both are heard over a fight and several times a minute. Behind them the radio's own sample, above
	     everything else it says: the event radio is 0.90-1.00, the objective cue 1.0, the menu's radio
	     1.10-1.14. ]]
	Ping = instead(
		trimmed(sound(ID.Ping, 0.42, 0.98, 1.03, 30, 3), 0.8, 0.3),
		sound(ID.ObjectiveChange, 0.4, 1.22, 1.28, 30, 3)
	),
	Callout = instead(
		trimmed(sound(ID.WalkieClick, 0.45, 0.98, 1.03, 30, 3), 0.45, 0.12),
		sound(ID.ObjectiveChange, 0.4, 1.38, 1.44, 30, 3)
	),
	-- The same radio for what a friend says by himself, half as loud: nobody pressed for it.
	CalloutAuto = instead(
		trimmed(sound(ID.WalkieClick, 0.22, 0.98, 1.03, 30, 3), 0.45, 0.12),
		sound(ID.ObjectiveChange, 0.2, 1.38, 1.44, 30, 3)
	),

	--[[
		── THE MOTION PASS ─────────────────────────────────────────────────────

		Thirteen cues for the interface's moments. Eleven have recordings of
		their own; BossBarCrack and InLight still borrow a sample this bank
		already has. So does what stands behind each of the others, for a place
		that Roblox refuses the recording: on a pitch band clear of every other
		cue that uses the same sample — the rule in the note on KillMarker above.
		It matters more for these than for most: UiSound keeps ONE Sound per
		asset, so two UI cues on one sample share an instance, and two bands that
		overlapped would be the same sound to the ear.

		All of them are cut short. A strike ticks three times in 0.18 s and a
		rolling number twelve times a second, and nobody can say beforehand how
		much of a recording comes after its first tick. Each row is in
		docs/AUDIO_NEEDED.md under "UI motion pass".
	]]
	-- The signature: a tick on each on-edge of a tube strike. (Generator.Press is 0.95-1.07.)
	TubeStrike = instead(
		trimmed(sound(ID.FluorescentLight, 0.38, 0.97, 1.05, 20, 2), 0.28, 0.1),
		sound(ID.PanelPress, 0.35, 1.22, 1.30, 20, 2)
	),
	-- PLAY's release, as the menu turns its page (MenuPage), and the lamp over the shop and over the bench.
	PullChain = instead(
		trimmed(sound(ID.LampSwitch, 0.55, 0.97, 1.02, 20, 3), 0.8, 0.25),
		sound(ID.PanelPress, 0.5, 0.80, 0.86, 20, 3)
	),
	--[[ CLEARED, NO ONE DOWN, the results badges, LEVEL and OWNED: a rubber stamp on paper. The wood behind it
	     is in the gap between the breaking-wood cues (0.70 and below) and the wood impacts (0.86 and up), and
	     what is only set down on wood is still that (Thud). ]]
	Stamp = instead(
		trimmed(sound(ID.RubberStamp, 0.6, 0.97, 1.03, 20, 3), 0.9, 0.3),
		sound(ID.ImpactWood, 0.5, 0.74, 0.80, 20, 3)
	),
	Thud = sound(ID.ImpactWood, 0.5, 0.74, 0.80, 20, 3),
	--[[ The results outcome, FADING on the title, the lobby reaching zero. Menus
	     only, which is what keeps what is behind it from ever meeting the in-round
	     KillMarker (0.96-1.04, laddered up to about 1.31 by THE RUN) in the one
	     instance UiSound keeps for that sample. ]]
	Slam = instead(
		trimmed(sound(ID.PaperSlam, 0.65, 0.98, 1.02, 20, 4), 1.2, 0.4),
		sound(ID.KillThump, 0.55, 0.62, 0.66, 20, 4)
	),
	--[[ Rolling numbers: the payout, the XP, the cleared tally. UI/UiMotion's
	     CountUp walks the pitch up this band as the number climbs. ]]
	CountTick = instead(
		trimmed(sound(ID.CounterTick, 0.26, 0.95, 1.18, 20, 1), 0.14, 0.05),
		sound(ID.MenuPage, 0.22, 1.18, 1.42, 20, 1)
	),
	-- The lobby clock from ten down to four, and heavier for three, two, one: its tick, and its tock.
	ClockTick = instead(
		trimmed(sound(ID.ClockTick, 0.4, 0.99, 1.01, 20, 2), 0.5, 0.15),
		sound(ID.HitmarkerTick, 0.3, 0.70, 0.74, 20, 2)
	),
	ClockTickFinal = instead(
		trimmed(sound(ID.ClockTock, 0.58, 0.98, 1.0, 20, 3), 0.6, 0.2),
		sound(ID.HeadshotTick, 0.45, 0.80, 0.84, 20, 3)
	),
	-- The LEVEL stamp. (Behind it the wave's own sting, above WaveCleared's 1.0.)
	LevelUp = instead(
		trimmed(sound(ID.LevelUp, 0.6, 1.0, 1.0, 30, 4), 4, 1.2),
		sound(ID.WaveClearedSting, 0.6, 1.12, 1.16, 30, 4)
	),
	--[[ The boss bar's quarter notches. Between the breaking-metal cue (0.60-0.72)
	     and the metal impacts (0.88 and up); the 0.66-0.72 band first proposed
	     for it sat inside the first of those. ]]
	BossBarCrack = sound(ID.ImpactMetal, 0.5, 0.76, 0.82, 20, 3),
	--[[ A boss arriving on its card: a low braam of its own, at its own pitch
	     now that it is no longer the gate sample dragged down to sound like
	     one. Never BossKillMarker: arriving and dying must not sound alike. ]]
	BossArrive = sound(ID.BossBraam, 0.6, 0.98, 1.02, 30, 6),
	--[[ The radio, for a teammate going down. Behind it the radio's own sample, below the
	     chatter (0.9-1.0) and the objective cue (1.0) that share it. ]]
	TeammateDown = instead(
		trimmed(sound(ID.RadioBeep, 0.5, 0.99, 1.01, 30, 4), 0.9, 0.25),
		sound(ID.ObjectiveChange, 0.45, 0.78, 0.82, 30, 4)
	),
	--[[ The SAVED stamp: a soft chime. Behind it, and for stepping into the extraction light, the
	     generator's solved chime (0.99-1.02): one under it, one well above it and above Wally's
	     chime (1.12-1.20) too. ]]
	Saved = instead(
		trimmed(sound(ID.SoftChime, 0.5, 0.99, 1.01, 30, 4), 2.6, 1),
		sound(ID.PanelSolved, 0.5, 0.86, 0.90, 30, 4)
	),
	InLight = sound(ID.PanelSolved, 0.45, 1.28, 1.32, 30, 3),
	--[[ It gets light after a Classic round that was won (AtmosphereService): the soft chime again, low and
	     quiet, under the sting the round ends with. ]]
	Dawn = instead(
		trimmed(sound(ID.SoftChime, 0.32, 0.74, 0.76, 30, 2), 3.4, 1.4),
		sound(ID.PanelSolved, 0.3, 0.66, 0.68, 30, 2)
	),

	-- Somebody has the golden gun of the round: the same chime, a third higher.
	Found = instead(
		trimmed(sound(ID.SoftChime, 0.5, 1.24, 1.26, 30, 4), 2.2, 0.8),
		sound(ID.PanelSolved, 0.45, 1.4, 1.44, 30, 4)
	),

	--[[ A drawer of the gunsmith's bench, out and in again: one recording, quicker and shorter for the way
	     back. Behind it wood on wood, low for the one that comes out. ]]
	DrawerOut = instead(
		trimmed(sound(ID.DrawerOpen, 0.5, 0.97, 1.02, 20, 2), 1.1, 0.3),
		sound(ID.ImpactWood, 0.5, 0.64, 0.69, 20, 3)
	),
	DrawerIn = instead(
		trimmed(sound(ID.DrawerOpen, 0.42, 1.14, 1.2, 20, 2), 0.7, 0.2),
		sound(ID.ImpactWood, 0.5, 0.73, 0.78, 20, 3)
	),
	-- A letter typed on the label maker, and one it punches into the tape: the same key, harder and lower.
	TypeKey = instead(
		trimmed(sound(ID.TypewriterKey, 0.3, 1.02, 1.12, 20, 1), 0.25, 0.08),
		sound(ID.MenuPage, 0.22, 0.95, 1.13, 20, 1)
	),
	PunchKey = instead(
		trimmed(sound(ID.TypewriterKey, 0.5, 0.86, 0.94, 20, 2), 0.3, 0.08),
		sound(ID.PanelPress, 0.35, 0.95, 1.01, 20, 2)
	),
	--[[ The gunsmith's bench (UI/Gunsmith/Scene). A can going along a gun, for as long as that
	     takes; behind it the steam of a machine, from close by and for as long as the can is open. ]]
	SprayPaint = instead(
		trimmed(sound(ID.SprayPaint, 0.4, 0.98, 1.04, 20, 2), 1.15, 0.35),
		trimmed(sound(ID.SteamRelease, 0.24, 1.45, 1.53, 20, 2), 1, 0.35)
	),
	--[[ A part that is screwed on, while the key turns, and the same a step lower for one that comes
	     off. Behind them the click of each turn (TubeStrike) and what a gun is taken in hand with
	     (MeleeDraw), which are what those were. ]]
	Wrench = instead(
		trimmed(sound(ID.Wrench, 0.45, 0.98, 1.04, 20, 2), 0.75, 0.2),
		sound(ID.PanelPress, 0.35, 1.22, 1.30, 20, 2)
	),
	WrenchOff = instead(
		trimmed(sound(ID.Wrench, 0.4, 0.85, 0.9, 20, 2), 0.6, 0.2),
		sound(ID.MeleeDraw, 0.4, 0.97, 1.05, 20, 2)
	),
} :: { [string]: SoundDefinition }

--[[
	What the film before a Campaign round has of its own (client/Effects/Intro/Sounds, which says
	when, and what goes under them). They are here with everything else so that they are fetched and
	asked about with everything else: one that is refused is what it was before, and the film then
	puts back the rest of what that was made of. `volume` is how loud each of them is at its loudest.
	How far they carry is the film's own to say, and so nothing here.
]]
AudioConfig.Film = {
	-- The patrol car into the pole.
	Crash = instead(
		trimmed(sound(ID.CarCrash, 0.85, 1, 1, 200, 9), 2.8, 1.4),
		trimmed(sound(ID.GroundSlam, 0.6, 0.92, 0.92, 200, 9), 2.02, 1.1)
	),
	-- ONE bang on the glass. The film plays it again for each of the others, softer.
	Window = instead(
		trimmed(sound(ID.WindowBang, 1, 1, 1, 200, 9), 1.05, 0.5),
		sound(ID.ImpactGlass, 0.85, 0.74, 0.74, 200, 9)
	),
	--[[ A fist on the front door, three times, 0.7 s apart. Only the beginning of the recording is
	     heard each time: if it is a whole row of hits, the second of them must not come before the
	     picture has it. For one that is a single hit with a tail, 0.3 can be 0.6. ]]
	Door = instead(
		trimmed(sound(ID.DoorPound, 0.95, 1, 1, 200, 9), 0.3, 0.12),
		sound(ID.ImpactWood, 0.9, 0.59, 0.59, 200, 9)
	),
	-- The patrol car on its way, looped: how near it is, is the film's.
	Siren = instead(sound(ID.PoliceSiren, 0.45, 1, 1, 200, 9), sound(ID.EventSiren, 0.42, 1, 1, 200, 9)),
} :: { [string]: SoundDefinition }
AudioConfig.Film.Siren.looped = true

--[[
	THE MENU'S OUTSIDE: what the safe room hears through its walls, about once a
	minute while the menu sits idle. UI/MenuOutside plays them and UI/MenuCinema
	captions them, from one row per event so a caption and its sound can never
	drift apart: on a desktop the caption types into the subtitle line as the
	sound starts; a phone has no subtitle line and hears the sound alone.
	Generator is the cold open's first sound and plays once a session.

	Every row is a stand-in on a sample this bank already has, on a pitch band
	clear of every other cue on that sample (the rule in the note on
	UI.KillMarker), checked by hand against each one; the comment over a row
	names its neighbours. They are not UI cues: UiSound keeps one Sound per asset,
	shared with the in-round cues on the same sample, and can neither stop nor
	fade one, and the long samples here need both. UI/MenuOutside keeps one Sound
	per row of its own, honours `length` and `fadeOut`, and plays a row with
	`again` a second time that many seconds later. docs/AUDIO_NEEDED.md lists each
	row with the recording it actually wants.
]]
export type OutsideRow = {
	caption: string,
	cue: SoundDefinition,
	again: number?,
	heavy: boolean?,
	boot: boolean?,
}

AudioConfig.MenuOutside = {
	-- CommonIdle plays the same four groans at 0.90-1.10, BoomerIdle the first at 0.70-0.78.
	Groan = {
		caption = "[GROANING, SOMEWHERE OUTSIDE]",
		cue = varied(
			{ ID.ZombieGroan, ID.ZombieGroan2, ID.ZombieGroan3, ID.ZombieGroan4 },
			0.12,
			0.80,
			0.86,
			20,
			1
		),
	},
	-- UI.Thud is 0.74-0.80 and the barricade's hit 0.86-1.12.
	Door = {
		caption = "[SOMETHING TRIES THE DOOR]",
		cue = sound(ID.ImpactWood, 0.16, 0.81, 0.85, 20, 1),
		again = 0.42,
	},
	-- UI.WaveIncoming is 0.88-0.94, WitchSummon 0.86-0.94, CommonAlert 0.92-1.08.
	Horde = {
		caption = "[THE HORDE, FAR OFF]",
		cue = trimmed(sound(ID.ZombieHorde, 0.08, 0.74, 0.80, 20, 1), 6, 1.5),
	},
	-- TankFootstep is 0.95-1.05, MetallicStep 0.68-0.76. The heavy one: dust and two dips.
	Overhead = {
		caption = "[HEAVY FOOTSTEPS, OVERHEAD]",
		cue = trimmed(sound(ID.HeavyFootsteps, 0.10, 0.84, 0.88, 20, 1), 4, 0.8),
		heavy = true,
	},
	-- Campaign's TowerBlown is 0.70-0.78, Wally's Smashed 0.78-0.86.
	Glass = {
		caption = "[GLASS BREAKS, A STREET AWAY]",
		cue = sound(ID.ImpactGlass, 0.10, 0.62, 0.68, 20, 1),
	},
	-- WitchCry is 0.99-1.01, WitchStartle 1.25-1.35.
	Crying = {
		caption = "[CRYING. DON'T GO LOOKING.]",
		cue = trimmed(sound(ID.WomanCrying, 0.07, 0.94, 0.97, 20, 1), 6, 1.5),
	},
	--[[ On the same sample: UI.ObjectiveChange is 1.0, Event.Radio 0.90-1.00, and
	     what stands behind UI.TeammateDown 0.78-0.82, behind UI.Ping 1.22-1.28 and
	     behind UI.Callout 1.38-1.44. ]]
	RadioIndoors = {
		caption = "[RADIO] ...THIS IS NOT A TEST. STAY INDOORS...",
		cue = sound(ID.ObjectiveChange, 0.14, 1.10, 1.14, 20, 1),
	},
	RadioInfected = {
		caption = "[RADIO] ...DO NOT APPROACH THE INFECTED...",
		cue = sound(ID.ObjectiveChange, 0.14, 1.10, 1.14, 20, 1),
	},
	-- Generator.Start is 0.96-1.04, Campaign's TowerStart 1.12-1.18 and MastPowerOn 0.78-0.84.
	Generator = {
		caption = "[A GENERATOR COUGHS, THEN CATCHES]",
		cue = trimmed(sound(ID.GeneratorStart, 0.22, 0.88, 0.92, 20, 1), 3.5, 0.8),
		boot = true,
	},
} :: { [string]: OutsideRow }

export type MusicDefinition = {
	id: string,
	volume: number,
	fadeIn: number,
	fadeOut: number,
	looped: boolean,
	-- None of the supplied tracks are seamless loops, so MusicController overlaps
	-- this many seconds of the tail with the head on every repeat. Without it you
	-- hear a hard silence-then-restart every time a track comes round.
	loopCrossfade: number,
	-- What it is when Roblox will not give this game the id. See Util/SoundStandIn.
	standIn: any?,
}

AudioConfig.Music = {
	Ambient = {
		id = ID.HorrorAmbience,
		volume = 0.28,
		fadeIn = 3.0,
		fadeOut = 4.0,
		looped = true,
		loopCrossfade = 2.5,
	},
	Buildup = {
		id = ID.BuildupPulse,
		volume = 0.3,
		fadeIn = 1.5,
		fadeOut = 2.0,
		looped = true,
		loopCrossfade = 1.5,
	},
	Horde = {
		id = ID.ActionDrums,
		volume = 0.46,
		fadeIn = 0.5,
		fadeOut = 3.0,
		looped = true,
		loopCrossfade = 1.5,
	},
	TankTheme = {
		id = ID.BossBattle,
		volume = 0.6,
		fadeIn = 0.35,
		fadeOut = 3.0,
		looped = true,
		loopCrossfade = 2.0,
	},
	WitchTheme = {
		id = ID.CreepyStrings,
		volume = 0.45,
		fadeIn = 1.2,
		fadeOut = 2.0,
		looped = true,
		loopCrossfade = 2.0,
	},
	WaveCleared = {
		id = ID.WaveClearedSting,
		volume = 0.5,
		fadeIn = 0.2,
		fadeOut = 1.5,
		looped = false,
		loopCrossfade = 0,
	},
	Defeat = {
		id = ID.FailureSting,
		volume = 0.55,
		fadeIn = 0.3,
		fadeOut = 2.0,
		looped = false,
		loopCrossfade = 0,
	},
	Victory = {
		id = ID.VictoryShort,
		volume = 0.55,
		fadeIn = 0.3,
		fadeOut = 2.0,
		looped = false,
		loopCrossfade = 0,
	},
	--[[ At the gunsmith's bench, in the place of the bed. Nobody has measured how loud the
	     recording is. Refused, the bench has the bed it had before. ]]
	Gunsmith = {
		id = ID.GunsmithTheme,
		volume = 0.34,
		fadeIn = 1.2,
		fadeOut = 1.6,
		looped = true,
		loopCrossfade = 2.0,
		standIn = { id = ID.HorrorAmbience, volume = 0.28, fadeOut = 4.0 },
	},
} :: { [string]: MusicDefinition }

--[[ Mixing. MaxConcurrent exists because a 46-strong horde dying to a shotgun
     will otherwise try to start two hundred sounds inside one frame. ]]
AudioConfig.Mix = table.freeze({
	MaxConcurrent = 44,
	MaxConcurrentPerCategory = 14,
	MinRetriggerInterval = 0.035,
	DuckMusicOnTank = 0.4,
	--[[
		The game's OUTPUT TRIM, and not the player's volume setting.

		Two different numbers that were the same number. The slider is the
		player's fraction; this is the ceiling that fraction is a fraction OF, and
		MainMenuController and Audio/Buses multiply them, each for its own groups.
		Dropping it here quietens the game for everybody at once -- including
		players who already have a slider position saved, which changing the
		slider's default cannot do.

		0.55 rather than 1.0 because the game was mixed loud: every cue was
		authored to sit right against the others, and nothing was ever asked
		whether the whole bus was too hot against everything else on the machine.
		It was. A player who wants it back has a slider.
	]]
	MasterVolume = 0.55,
	--[[
		Where MASTER VOLUME starts, which is therefore where the game is as loud
		as it was mixed. SettingsConfig's row takes its default from here.

		The two halves of the mix meet it differently. This client's own sounds
		have always been turned by the slider, so they were balanced with the
		0.8 on them. What the server plays never was: no slider reached it at all,
		and it was balanced without. So the server's groups are turned by MASTER
		over this number (Audio/Buses), and at the default neither half has moved
		against the other.
	]]
	MasterDefault = 0.8,
})

--[[
	The SoundGroups everything plays through, by the name each has in
	SoundService. Audio/Buses says what turns each one, and is the only thing
	that turns them but for FL_Master, which the menu holds.

	Effects and World are SOUND EFFECTS, on this client's own sounds and on what
	the server plays. Ambience and WorldAmbience are AMBIENCE, the same way.
	Music is the round's cues and a map's own track.

	AMBIENCE is what is there to make a place: a generator's hum, a light
	tower's, the mast's, thunder, rain, a sound a builder left on a part, what
	is heard outside the main menu (AudioConfig.MenuOutside), and the quiet bed
	that plays between waves (AudioConfig.Music.Ambient, which a player would
	never call music). A growl, somebody's breathing and Wally's tune sound like
	it and are not. Each of them says something is near, and turning the
	background down must not take a warning with it.
]]
AudioConfig.Groups = table.freeze({
	Effects = "FL_Master",
	Music = "FL_MusicBus",
	Ambience = "FL_AmbienceBus",
	Bench = "FL_BenchBus",
	World = "FL_World",
	WorldAmbience = "FL_WorldAmbience",
})

--[[ What is heard as a reload begins of a shotgun that has no magazine to drop. A tube is just
     there: the first sound is a shell. The Sawn-Off's catch is thrown, as small a click as a hammer's. ]]
local BEGINS: { [string]: string } = {
	[Enums.Weapon.Shotgun] = "",
	[Enums.Weapon.TacticalShotty] = "",
	[Enums.Weapon.M1014] = "",
	[Enums.Weapon.SawnOff] = "Cock",
	[Enums.Weapon.LeverAction] = "",
}
--[[ And what is heard as the lever of a rifle is worked: its bolt runs back and home, as the M24's does. ]]
local WORKED: { [string]: string } = {
	[Enums.Weapon.LeverAction] = "Bolt",
}

--[[ True when a definition has a usable id. Every play path checks this so a
     partially-filled bank stays silent instead of erroring. ]]
--[[
	One cue for a weapon, by name.

	The single place the replace-don't-patch rule at WeaponVoice is enforced, so no caller
	has to remember it. A weapon with a voice gets that voice and nothing else; a
	weapon without one gets the shared bank; a name neither has is nil, and every
	play path in the game already treats nil as silence.
]]
function AudioConfig.weaponCue(weaponId: string?, name: string): any
	local voice = if typeof(weaponId) == "string" then AudioConfig.WeaponVoice[weaponId] else nil
	if voice then
		return voice[name]
	end
	local instead_ = nil
	if weaponId and name == "MagOut" then
		instead_ = BEGINS[weaponId]
	elseif weaponId and name == "Pump" then
		instead_ = WORKED[weaponId]
	end
	return (AudioConfig.WeaponReload :: any)[instead_ or name]
end

function AudioConfig.isConfigured(definition: { id: string, ids: { string }? }?): boolean
	if definition == nil then
		return false
	end
	if definition.ids then
		for _, id in definition.ids do
			if id ~= "" then
				return true
			end
		end
	end
	return definition.id ~= nil and definition.id ~= ""
end

--[[ One id from a definition, chosen at random when it carries variants. Returns
     an empty string for an unconfigured entry; callers check isConfigured first. ]]
function AudioConfig.pickId(definition: { id: string, ids: { string }? }): string
	local variants = definition.ids
	if variants and #variants > 0 then
		local usable = {}
		for _, id in variants do
			if id ~= "" then
				table.insert(usable, id)
			end
		end
		if #usable > 0 then
			return usable[math.random(1, #usable)]
		end
	end
	return definition.id or ""
end

return AudioConfig
