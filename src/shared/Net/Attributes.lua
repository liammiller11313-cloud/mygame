--!strict
--[[
	Attributes — the contract for continuously-replicated state.

	Roblox replicates Instance attributes to every client automatically, with
	delta compression and no per-frame remote traffic. That makes them strictly
	better than remotes for values that change often and that everyone can see:
	health, temp health, ammo counts, the Director's current pacing state.

	The rule this codebase follows:
	  * Numbers that CHANGE OFTEN and are PUBLIC  -> attribute (declared here)
	  * Things that HAPPEN ONCE                   -> RemoteEvent (Remotes.lua)

	Only the server ever writes these. Clients read them and may listen with
	:GetAttributeChangedSignal(). A client writing one of these is a no-op that
	will be overwritten and should be treated as a bug.
]]

local CollectionService = game:GetService("CollectionService")

local Attributes = {}

-- Written on the Player instance. Survives character respawns, so the HUD can
-- keep rendering a teammate's slot while they are dead and awaiting a defib.
Attributes.Player = table.freeze({
	State = "FL_State", -- string, Enums.SurvivorState
	--[[ Which survivor this is: their colour on every screen
	     (UITheme.SurvivorColors, in this order) and, with PLAYER COLORS on
	     COLORBLIND, the number in front of their name. There are four, and
	     Classic and Campaign take eight people, so the fifth to the eighth in
	     a round are 5 to 8 and the four colours go round again. 0 for
	     somebody only watching while others have all four. Handed out by the
	     server (Survivors/SurvivorColours): each screen used to number the
	     team for itself, in the order it met them, so two people playing
	     together could each see the other in a different colour. ]]
	Colour = "FL_Colour", -- integer, 0 to 8
	--[[
		A multiplier on this survivor's walk speed, from something outside
		SurvivorService. Absent or 1 means nothing is dragging on them.

		Written by whatever is doing the slowing — today the Bacteria Monster's
		colonies — and read once, last, inside _computeWalkSpeed. It exists
		because that function runs every frame and writes the result: an outside
		write straight to Humanoid.WalkSpeed survives until the survivor sprints
		or swaps weapon, then vanishes, while whatever applied it is still
		holding a stale "real" speed to put back.

		The consequence of doing it this way is the useful one: a slow cannot
		outlive whatever applied it. Clear the attribute and the next frame is
		full speed, with nothing to remember to restore.
	]]
	SpeedDrag = "FL_SpeedDrag", -- number, < 1 while something is slowing them
	--[[ The mode this player has picked and not been answered about in any other way, "" for none
	     (MatchmakingService). Their own screen reads it to say whether a round against other
	     players that is being counted down to is one they are in (GameModeConfig.AgainstPlayers). ]]
	Picked = "FL_Picked", -- string
	--[[ Set on a player who chose to leave the match, and cleared when they pick
	     a mode again. It is what makes RETURN TO MAIN MENU mean it: without it
	     the next round spawns everybody in the server, which pulls somebody who
	     is sitting reading the menu back into a match they walked out of. See
	     RoundService's LeaveMatch handler. ]]
	LeftMatch = "FL_LeftMatch", -- boolean
	--[[ This player's spread-pattern base, issued by BallisticsService at join.
	     Shot n's seed is ShotPattern.seedFor(base, n) on both machines, so the
	     client can predict its pellets and can no longer choose them. ]]
	ShotSeed = "FL_ShotSeed", -- integer
	--[[ How many of this player's shots the server has dealt with, taken or refused.
	     A refused one changes nothing in the ammo below, and the shooter's screen has
	     already counted it as spent: this is how it knows that nothing is still on
	     its way and that the server's number is the right one. ]]
	ShotsHeard = "FL_ShotsHeard", -- integer
	Health = "FL_Health", -- number, 0-100 permanent health
	TempHealth = "FL_TempHealth", -- number, decaying pills/adrenaline buffer
	IncapCount = "FL_IncapCount", -- number, incaps this map; drives black & white
	IsBlackAndWhite = "FL_BlackAndWhite", -- boolean, one more down = death
	ReviveProgress = "FL_ReviveProgress", -- number 0-1, drives the teammate ring
	--[[ The same help as a clock: when it finishes, and whose hands are on
	     them. On the person being helped only. An absolute GetServerTimeNow
	     stamp for the reason BiledUntil is one: every screen counts the
	     seconds down for itself, off two writes a revive. Both 0 while nobody
	     is helping, and put back to 0 by everything that ends a hold. ]]
	HelpEndsAt = "FL_HelpEndsAt", -- number, server time, 0 for nobody
	--[[ And until when a claw has it standing still: up to here the clock shows what was left
	     when the claw landed. HelpEndsAt is moved on by the same time. See UI/HelpClock. ]]
	HelpHeldUntil = "FL_HelpHeldUntil", -- number, server time, 0 for never
	HelpedBy = "FL_HelpedBy", -- number, the helper's UserId, 0 for nobody (and WallyConfig.Alone.HelperId for Wally)
	--[[ The last wave of this round, or of the one that is just over, that began with
	     nobody else in it, 0 with company from the start: Round/AloneBook. ]]
	AloneWave = "FL_AloneWave", -- number
	--[[ A medkit being used, for as long as it is: "Self", or "Friend" while it goes on
	     somebody else, "" for nobody, and how many seconds the whole of it takes. For
	     the arms of whoever is healing on everybody else's screen (SurvivorPoseSelect,
	     HealProps), which count the seconds for themselves. Two writes a heal. ]]
	Healing = "FL_Healing", -- string, "Self" | "Friend" | ""
	HealSeconds = "FL_HealSeconds", -- number, 0 with nothing going on
	--[[ How much of a survivor on the floor, or hanging from a ledge, is left:
	     1 the moment it happens, 0 when their time is up. A hit takes some of
	     it too. In steps of 0.02, which on the floor is a write every three
	     seconds, and 1 for everybody else. ]]
	IncapLeft = "FL_IncapLeft", -- number 0-1
	PinnedBy = "FL_PinnedBy", -- string, Enums.Infected or "" when free
	--[[ How many taps on SHOVE would tear this survivor out of the hold they are in: counted
	     down as they land, back up when they come too slowly, and 0 whenever it cannot be done,
	     which is always while somebody else is on their feet. ]]
	TearFree = "FL_TearFree", -- integer, 0 for not now
	--[[ While this survivor is a long way from everybody else: the UserId of the nearest friend
	     on their feet, and 0 the rest of the time. On from Survivors/Strays; their own screen
	     points at that friend, and everybody else's at them. ]]
	AloneFrom = "FL_AloneFrom", -- number, 0 for not alone
	--[[ boolean, whether this survivor has readied up in the pre-round window.
	     On the Player rather than the character because the window opens before
	     anyone has finished spawning, and cleared by RoundService at the start of
	     every prep so last round's answer is never mistaken for this one's. ]]
	Ready = "FL_Ready",
	--[[ number, an absolute GetServerTimeNow stamp the bile clears at, or 0.
	     Absolute rather than a countdown for the same reason the wave clock is:
	     the client renders a smooth fade from a value that only changes when the
	     bile does, instead of one ticked over the wire sixty times a second. ]]
	BiledUntil = "FL_BiledUntil",
	FlowDistance = "FL_Flow", -- number, studs along the level spline
	--[[
		Lobby readiness, which is NOT the pre-round ready gate above it.

		These two were the same string — both "FL_Ready" — so MatchmakingService
		admitting somebody wrote the gate RoundService counts, and dropping them
		cleared it. Prep clears the gate for everybody at the top of the round, which
		is why it never showed up as an obvious bug: what it actually cost was a
		player admitted DURING prep arriving pre-readied, having pressed nothing.

		Nothing reads this one today. It is kept, with its own name, because a
		write-only attribute is cheap and a collision is not.
	]]
	IsReady = "FL_LobbyReady", -- boolean
	IsCrouching = "FL_IsCrouching", -- boolean; the server owns it, the client asks
	--[[ A slide (GameConfig.Slide): down on one leg out of a run. The player's own
	     game starts it on the frame the key goes down and moves the body; this is the
	     server agreeing to it, and what every other screen draws the pose, the dust
	     and the scrape from. The server clears it by itself when the longest slide
	     there is would be over. ]]
	IsSliding = "FL_IsSliding", -- boolean
	--[[ Whether there is wind for one. Stamina itself is not published, and this is
	     the one thing about it a player's own game has to know before the key goes
	     down. ]]
	SlideWind = "FL_SlideWind", -- boolean
	--[[ boolean, nobody is at this player's controls: a minute with no input
	     while they stood in a running round, or 25 seconds while it waits for
	     their READY (Client/Input/IdleController, which says it;
	     SurvivorService writes it down). It is a word on a panel and a name
	     tag, and the ready gate not waiting for somebody who is not there.
	     Nothing about health, damage, pay or who has lost ever reads it. ]]
	Idle = "FL_Idle", -- boolean
	--[[ This player is to see the film a Campaign round opens with, now
	     (Round/Campaign/Intro): "Round", or "Test" for the switch that shows it at
	     any time. Nil as soon as their screen has said it is done, or the server
	     has stopped waiting, which ends one that is still running. ]]
	Intro = "FL_Intro", -- string?
	--[[ How many infected this player has killed this round. The `kills` of their
	     row in StatsService and never a count of its own: written wherever that
	     moves and nowhere else, so the number beside a health bar and the one on
	     the results are one number. 0 when a round begins, and what it was for
	     somebody back from a dropped connection. ]]
	RoundKills = "FL_RoundKills", -- integer
	--[[
		The walrus, published so every client can see one rather than only the
		player inside it.

		Three attributes and not one, because three different things read them:
		anybody near the walrus needs to know it IS one (the model is welded on
		by the server, but the nameplate and the footsteps change too), the
		walrus's own client needs the health to draw a bar, and it needs the
		deadline to draw a clock. See BecomeWalrus.
	]]
	IsWalrus = "FL_IsWalrus", -- boolean
	WalrusHealth = "FL_WalrusHealth", -- number, what is left of the pool
	WalrusUntil = "FL_WalrusUntil", -- Workspace:GetServerTimeNow() deadline
	--[[ boolean, whether this survivor is actually running rather than merely
	     asking to. Published because the FOOTSTEPS need it and the client cannot
	     work it out: WalkSpeed is the sprint speed multiplied by whatever the
	     weapon in hand scales it by, so a heavy rifle at a sprint and a light one
	     at a walk land on the same number. The server already knows the answer —
	     see _computeWalkSpeed — so it says so rather than making four clients
	     guess, and a teammate's gait is audible for the same one write. ]]
	IsSprinting = "FL_IsSprinting", -- boolean
	--[[ The player's own comfort setting, as a name from SettingsConfig.Difficulty.
	     Only ever softens what the infected do to THIS player — see the header
	     of SettingsConfig. Public rather than private because the HUD wants to
	     be able to say so, and because a setting the team can see is a setting
	     nobody can quietly abuse. ]]
	Difficulty = "FL_Difficulty", -- string, a key of SettingsConfig.Difficulty
	--[[ Dollars. An attribute rather than a remote because it moves on every
	     kill — three hundred times a round — and because the client can read
	     the earning off the DELTA, which is a "+$4" popup for no network cost
	     at all. Public, like everything on a Player: a teammate seeing your
	     balance costs nothing and the end-of-round screen wants it. ]]
	Dollars = "FL_Dollars", -- number, server-owned, see EconomyService
	--[[ The four progression facts, for the same reason Dollars is here: they
	     belong to one player, they are read by every OTHER player's screen, and
	     Roblox replicates a Player attribute to everybody for free. The player
	     list draws Level off this, and the scoreboard draws a name in Accent
	     with Callsign under it without asking the server anything.

	     ProgressionSynced carries the rest — quest progress, the pass track,
	     what is claimed — to the one client it belongs to. Nobody else's screen
	     needs to know how far through today's quests you are. ]]
	Level = "FL_Level", -- number, server-owned, see ProgressionService
	Scrip = "FL_Scrip", -- number, the pass currency

	--[[
		Abilities: what is in each slot, and when each slot is next usable.

		One pair per slot, indexed by AbilityConfig.MaxSlots — see
		Shared/Config/AbilityConfig.attributesFor. On the PLAYER rather than in a
		remote for the same reason the loadout is: the HUD reads its own, and a
		teammate's slots are readable by everybody for free, which is what lets a
		future squad panel say who is carrying a medic without a single packet.

		`ReadyAt` is an ABSOLUTE workspace:GetServerTimeNow() stamp, not seconds
		remaining. The client renders a perfectly smooth countdown from a value
		that only changes when the ability is actually used, so a cooldown costs
		one attribute write rather than one a second — and it cannot drift.
	]]
	Ability1Id = "FL_Ability1Id", -- string, an Enums.Ability id or ""
	Ability1ReadyAt = "FL_Ability1ReadyAt", -- number, server time
	Ability2Id = "FL_Ability2Id",
	Ability2ReadyAt = "FL_Ability2ReadyAt",
	Ability3Id = "FL_Ability3Id",
	Ability3ReadyAt = "FL_Ability3ReadyAt",
	Ability4Id = "FL_Ability4Id",
	Ability4ReadyAt = "FL_Ability4ReadyAt",
	Callsign = "FL_Callsign", -- string, a ProgressionConfig reward id or ""
	Accent = "FL_Accent", -- string, a ProgressionConfig reward id or ""
	--[[ What their name stands on and is written in for everybody (LookConfig), and the badges pinned to it, with
	     commas between them (BadgeConfig.split). "" is the plain card, the card's own color, and no badge. Written
	     by the server from the saved profile. ]]
	WornCard = "FL_WornCard", -- string, a LookConfig id or ""
	WornColor = "FL_WornColor", -- string, a LookConfig id or ""
	WornBadges = "FL_WornBadges", -- string, BadgeConfig ids
	WornLight = "FL_WornLight", -- string, a LookConfig id or "": the color of their flashlight, for everybody
	Boards = "FL_Boards", -- integer, the boards on their back in Classic (Level/BoardService), 0 to ClassicConfig.Boards.Most
	--[[ Three more facts about a player that other players' screens draw: the gun
	     they have the most kills with, how many campaigns they have escaped and
	     how many marks their service record has. Written by ProfileService from
	     the saved profile, on load and as a round is added to it. All three
	     start at nothing, "" and 0, and a screen leaves out what is nothing. ]]
	FavouriteWeapon = "FL_FavouriteWeapon", -- string, a WeaponConfig id or ""
	CampaignWins = "FL_CampaignWins", -- number
	Marks = "FL_Marks", -- number, out of RecordConfig.total()
	--[[ Sitting in a turret and driving it by hand. Server-written, so the gate
	     it feeds is the same fact on every machine: the viewmodel goes away and
	     the trigger stops firing the gun in your hands, because it is firing the
	     one you are sitting behind instead. ]]
	ManningTurret = "FL_ManningTurret", -- boolean
	--[[ How many times this survivor has died THIS ROUND, and whether that has
	     run out. Both published because the HUD wants to warn on the last life
	     and the spectate card wants to say why there is no way back. ]]
	Deaths = "FL_Deaths", -- number, reset at every round start
	Eliminated = "FL_Eliminated", -- boolean, out until the next round
	--[[
		boolean, whether this survivor is standing in the Last Light extraction
		circle right now. Written by ExtractionService five times a second from
		the moment the flare goes up, only when it changes, and put back to
		false when the round ends, the map changes or the server returns to the
		lobby. Absent reads as false.

		The SERVER'S answer rather than one each client works out for itself,
		because the circle is a question the server already asks at the bell —
		resolve() decides who was extracted with exactly this test — and a
		client measuring its own distance to the pad against its own copy of
		the radius would light IN THE LIGHT for somebody the server is about to
		call HELD THE LINE. One test, asked in one place, read by everybody:
		your own box, and the row of teammates under the countdown.
	]]
	InLight = "FL_InLight", -- boolean, inside the extraction light
	--[[ EVERY MAN FOR THEMSELVES, all written by EveryManService and nobody else. Lives are
	     what DeathsPerRound leaves of Deaths, and out is Eliminated: no second count. ]]
	Safe = "FL_Safe", -- boolean, only just back: nobody can hurt them, and they nobody
	BackAt = "FL_BackAt", -- number, absolute server time they come back at, 0 for not waiting
	Place = "FL_Place", -- number, where they finished, 0 while they are still in
	Beaten = "FL_Beaten", -- number, players they have beaten this round
	--[[
		string, Enums.Team: the role this player is playing in the Versus
		match right now, Survivor or Infected. Written by VersusService beside
		every VersusTeamChanged it sends (assignment, ghosting, half time)
		while a match is being managed, and cleared when the player leaves the
		roster or the match is stopped.

		READ IT ONLY WHILE Attributes.Game.Mode IS VERSUS. A match is stopped
		only by VersusService:destroy, so in practice the role outlives one: a
		finished match keeps its sides for the next match on the same server,
		and a player who joins later is still given a side. A Classic round
		played on that server in between finds half of it still marked
		Infected.

		An attribute as well as the remote because a remote is history and an
		attribute is state. A RemoteEvent fired before a client's listeners are
		connected is queued and handed to the FIRST listener only, so a player
		who joins a Versus match in progress hears their own side, at best, in
		one controller. Every other screen that must stay off the infected side
		(the boss card, the wave report, the teammate beacons) read the event
		history and saw nothing, and took a ghost for a survivor. A Player
		attribute replicates with the Player, for everybody, late or not.
	]]
	VersusRole = "FL_VersusRole",
	--[[ number, this player's place in the Campaign escape: 1..n is the order
	     the team boards the helicopter in, the order of every client's boarders
	     list, and 0 is not boarding. Written for every surviving team member
	     before the cutscene's start time is, so a client that sees the cutscene
	     begin already knows who gets on; put back to 0 when the round ends. ]]
	CampaignSeat = "FL_CampaignSeat",
	--[[ number?, the light tower whose fuse this player is carrying back to
	     its junction box (Campaign's tower puzzles), nil when they carry none.
	     Written only by Campaign/TowerPuzzles, cleared when the fuse is fitted
	     or dropped and when the round ends. The fuse is in no inventory slot:
	     nothing else about the player changes while they carry it. ]]
	CarryingFuse = "FL_CarryingFuse",
	--[[ string?, what it is that they are carrying to that box: "Fuse", "Can" (of
	     fuel) or "Key". Written and cleared with FL_CarryingFuse. ]]
	CarryingWhat = "FL_CarryingWhat",
	--[[ number?, the light tower whose fuse this player is connecting: they
	     have its board open at the junction box. For the card, which says so to
	     everybody else (NAME IS CONNECTING IT). Written only by
	     Campaign/TowerPuzzles, cleared when they close the board, go down, walk
	     off or somebody connects it, and when the round ends. ]]
	ConnectingFuse = "FL_ConnectingFuse",
})

-- Written on the Player instance, read by the ammo counter.
Attributes.Loadout = table.freeze({
	PrimaryId = "FL_PrimaryId", -- string, Enums.Weapon or ""
	PrimaryAmmo = "FL_PrimaryAmmo", -- number, rounds in the magazine
	PrimaryReserve = "FL_PrimaryReserve", -- number, rounds in reserve
	SecondaryId = "FL_SecondaryId",
	SecondaryAmmo = "FL_SecondaryAmmo",
	--[[ Rounds in reserve for the secondary. Most secondaries are infinite (-1),
	     but the RPG-7 carries 3 and its Walrus Spec 6, and without the real
	     number the client showed a full reserve forever and started phantom
	     reloads with none left. ]]
	SecondaryReserve = "FL_SecondaryReserve",
	--[[ No ammo field, and there will not be one: a melee never runs out, which
	     is the whole reason it is worth carrying alongside two guns. ]]
	MeleeId = "FL_MeleeId",
	ThrowableId = "FL_ThrowableId",
	HealthItemId = "FL_HealthItemId",
	PillItemId = "FL_PillItemId",
	ActiveSlot = "FL_ActiveSlot", -- string, Enums.Slot
	IsReloading = "FL_IsReloading", -- boolean

	--[[
		What is on each weapon, as an Enums.Enchant id or "".

		Attributes rather than a remote, for the same three reasons the ids above
		them are: the HUD already repaints off attribute changes so the tile
		recolours for free, a player who joins mid-round reads the current state
		instead of waiting for the next broadcast, and there is exactly one
		authority — the server wrote it.

		Three, not six. Only a weapon can carry one: a throwable is spent the
		moment it is used and a medkit is not a thing you hit anybody with, so an
		enchantment on either would be a slot the player could waste a boss drop
		into. EnchantService refuses those slots outright; these three attributes
		are the whole of what it can write.
	]]
	--[[ What is on each gun from the workbench: one line that names its gun, "M4A1|" for one with nothing
	     on it, "" for an empty slot (Shared/Util/GunBuild). Written BEFORE the id, so that whoever hears
	     of a new gun finds its line there. The client works its numbers out of it and every screen its
	     looks. A melee has none. And the name its owner gave it, filtered, or "". ]]
	PrimaryBuild = "FL_PrimaryBuild",
	SecondaryBuild = "FL_SecondaryBuild",
	PrimaryTag = "FL_PrimaryTag",
	SecondaryTag = "FL_SecondaryTag",
	PrimaryEnchant = "FL_PrimaryEnchant",
	SecondaryEnchant = "FL_SecondaryEnchant",
	MeleeEnchant = "FL_MeleeEnchant",
})

-- Written on an infected Model. The client reads these to colour outlines, pick
-- the right hit sound, and decide whether a body deserves the gore budget.
Attributes.Infected = table.freeze({
	Kind = "FL_Kind", -- string, Enums.Infected
	--[[ A damage multiplier on this body, 1 when it is not set. Written by a
	     special that has opened a window on itself — see Specials/Metallic's
	     overheat — and read by InfectedService:damage. Published rather than kept
	     private so the HUD can say the window is open, which is the whole point
	     of having one. ]]
	Vulnerable = "FL_Vulnerable", -- number, 1 = normal
	Health = "FL_Health", -- number
	MaxHealth = "FL_MaxHealth", -- number
	IsBoss = "FL_IsBoss", -- boolean, Tank / Witch
	--[[ string, an InfectedConfig.EliteTiers id, or absent. Same creature with a
	     modifier on it — the finale's Apex Tank is the only one. Read by the
	     client to name the boss bar and to pick its outline. ]]
	Elite = "FL_Elite",
	IsDead = "FL_IsDead", -- boolean, set before the model lingers as a corpse
	Target = "FL_Target", -- string, UserId of the survivor being chased, or ""
	Seed = "FL_Seed", -- number, per-body gait variation; see InfectedPoseController
	SpawnFlow = "FL_SpawnFlow", -- number, flow distance it spawned at
	Burning = "FL_Burning", -- boolean, on fire (molotov / gas can)
	--[[ string, InfectedConfig.CommonTiers id, or absent for a regular. Written
	     only on Commons whose model name lands in a tier band, so anything that
	     needs to tell a riot body from a shambler — a kill feed, a future
	     outline colour, a Studio inspection wondering why this one took three
	     shots — has one field to read rather than a name to parse. ]]
	Tier = "FL_Tier",
	--[[ number, seconds. Written by InfectedService when a death clip starts,
	     read by GoreService as how long to hold the ragdoll so the collapse is
	     animated rather than replaced. Absent means ragdoll now. ]]
	DeathHold = "FL_DeathHold",
	--[[ boolean, on a dead one that is about to be taken away while somebody looks at
	     it. The clients sink and fade it, and the server destroys it a moment later
	     (GoreConfig.Leaving). ]]
	Going = "FL_Going",
	--[[
		boolean. Whether this body has any animation track that can actually drive
		it — written by InfectedAnimator, read by the client's procedural poser.

		The poser used to decide for itself by asking whether any track was
		PLAYING, which is true of a track that moves absolutely nothing. Every way
		a rig can be broken produces exactly that, so the fallback stood down for
		precisely the bodies that needed it and they slid around the map animated
		by neither. The client cannot tell the difference from where it stands —
		but the server already knows, because it is the thing that loaded the
		tracks and the thing that threw the dead ones away.

		So it says so, and there is one writer and one answer. Absent means "no
		opinion yet", which the poser treats as animated, because seizing a rig on
		no evidence would fight a clip that is perfectly fine.
	]]
	Animated = "FL_Animated",
	--[[
		string. The gait role the SERVER believes is playing on this body right
		now — "walk", "idle", "run", "fall" — or "" when it has started nothing.

		Written only when it changes, which is a handful of times per body per
		second at most, and it exists to settle one question no single machine can
		answer alone: when the client's fallback takes over a body, is that because
		the server never started a clip, or because the server started one and this
		client cannot see it? Those have opposite fixes, and from either end alone
		they look identical.
	]]
	Gait = "FL_Gait",
	--[[ number, 1 to 1000 and round again: how many claws a body with no attack clip of
	     its own has thrown. Every change is one, and each screen draws it (client
	     Effects/InfectedMotion). A count and not a flag, so two in a row are two. ]]
	Claw = "FL_Claw",
	-- integer, counted up like Claw, for a Common that tears at wood (InfectedMotion.tear).
	Tear = "FL_Tear",
	--[[ Vector3: the way a shove threw it, flat, as long as the seconds it stumbles for.
	     Written by InfectedService:stagger; each screen draws the body reel. ]]
	Shoved = "FL_Shoved",
	--[[ string, "name|when|arg": what a special is doing and since when, by the horde's
	     clock (InfectedPose.clock). Written only by InfectedBrain:act, at every change and
	     again at every beat of something that repeats; "" when it is over. The body is
	     posed from it, on the server and on every screen (shared Util/InfectedPose). A
	     second "name|when|arg" behind it is something short on top. ]]
	Act = "FL_Act",
	--[[ Vector3, said every now and then while a posed special walks, so that every screen has
	     the same foot in front: y is how far through its stride it was, 0 to 1, and x and z
	     where. See InfectedPose.agree. ]]
	Stride = "FL_Stride",
	--[[ string: the file of Config/InfectedPoses this body moves by, when it is not the one named
	     as its kind. Written by whoever built it other than the rest of its kind (Assets/BoneRig). ]]
	Poses = "FL_Poses",
})

-- On Workspace.Infected, by InfectedService:setPaused. See InfectedPose.clock.
Attributes.Horde = table.freeze({
	HeldAt = "FL_HordeHeldAt", -- number, server time a solo pause began, nil while there is none
	HeldFor = "FL_HordeHeldFor", -- number, seconds of pause so far
})

-- Written on a dropped pickup Model so the interact prompt can label it.
Attributes.Pickup = table.freeze({
	Slot = "FL_Slot", -- string, Enums.Slot
	ItemId = "FL_ItemId", -- string
	Ammo = "FL_Ammo", -- number, magazine contents for a dropped gun
	Reserve = "FL_Reserve", -- number
	-- What was on a gun somebody dropped, and the name on it: whoever picks it up has both.
	Build = "FL_Build", -- string, as Attributes.Loadout.PrimaryBuild
	Tag = "FL_Tag", -- string
	-- On the one golden gun of a Classic round for as long as nobody has had it (Round/FindService).
	Gold = "FL_Gold", -- boolean
	--[[ On the ones nobody supplied a model for, which the game builds itself: the
	     items in Assets/PickupModels and a gun of its own. Two things on a client
	     go by it. The outline lies lightly over them (Effects/OutlineController),
	     and a hotbar tile draws its own small version of the items (UI/ItemIcon). ]]
	BuiltIn = "FL_BuiltInPickup", -- boolean
})

--[[
	Written on the puzzle props themselves, by PuzzleService, once a round.

	The clue TEXT rides an attribute as well as the SurfaceGui it is printed on:
	the close-up reader needs the string, and digging a TextLabel out of a
	designer's own instance tree by name is coupling that breaks the first time
	somebody renames a part. One source — the template — and two renderings.
]]
Attributes.Puzzle = table.freeze({
	ClueText = "FL_ClueText", -- string, the document as printed
	CluePrompt = "FL_CluePrompt", -- string, what the interact prompt calls it
	Digits = "FL_PuzzleDigits", -- number, how long the keypad's code is
	ClueOrder = "FL_ClueOrder", -- number, where this prop sits in the chain
	--[[ The Enum.Font name the clue is printed in, or nil for the typewriter.
	     The close-up reader reads it so a wall scrawl opens as a scrawl rather
	     than as somebody's wall retyped in Courier — one setting, in the config,
	     rendered twice. ]]
	ClueFont = "FL_ClueFont", -- string?
	--[[
		Which generator this is, 1 through 5, and whether it is running.

		The ORDER is on the prop rather than held only on the server, because the
		prompt has to say "GENERATOR 3" before the player presses anything —
		asking the server what they are looking at would put a round trip in
		front of a label. It is not a secret: the number is written on the side
		of the machine in the map, and the whole objective is to find them in
		that order.

		`GeneratorLive` is what makes a powered generator stop offering a puzzle
		it has already been given. Server-written, like everything else here; a
		client that set it locally would get a prompt that does nothing and a
		refusal from a server that never saw it.
	]]
	GeneratorOrder = "FL_GeneratorOrder", -- number, 1..5
	GeneratorLive = "FL_GeneratorLive", -- boolean, true once it is powered

	--[[
		Which fuse box this is, and whether it has been thrown.

		The NUMBER is the box's identity and not a secret — it is printed on the
		front of the box by the service, because four unlabelled grey boxes in a
		maze of identical corridors is a puzzle nobody can play. What IS secret
		is the order they want, and that is on the server and appears in no
		attribute and no payload.

		`FuseLive` is what stops a thrown box offering to be thrown again, and it
		is also the hook a designer's own light or animation can bind to.
	]]
	FuseOrder = "FL_FuseOrder", -- number, 1..4
	FuseLive = "FL_FuseLive", -- boolean, true once it is thrown

	--[[
		Which beacon this is, and whether it burns. One that is lit stays lit until
		the round is over. On the PROP rather than in a payload because a beacon's
		state is a fact about the world — somebody who joins mid-round, respawns, or
		looks across the field at a fire two hundred studs away reads it for free.
	]]
	BeaconOrder = "FL_BeaconOrder", -- number, 1..4
	BeaconLit = "FL_BeaconLit", -- boolean, true from the moment it is lit

	--[[ What a doorway that MOVES the player says on its prompt. Written by the
	     service when the door is armed and cleared when it is not, so a door
	     that is still boarded offers nothing at all rather than offering a trip
	     the server will refuse. ]]
	DoorwayPrompt = "FL_DoorwayPrompt", -- string
})

--[[
	Written on the wood the horde can break, by BarricadeService.

	Both numbers rather than a fraction: the fraction is what a crack overlay
	wants and the raw pair is what anything deciding whether a swing finishes the
	job wants, and deriving the second from the first means every reader carrying
	its own rounding.
]]
Attributes.Barricade = table.freeze({
	Health = "FL_BarricadeHealth", -- number, what is left of it
	MaxHealth = "FL_BarricadeMaxHealth", -- number, what it was armed with
})

--[[
	Written by DestructionService on world parts that can break. See
	DestructionConfig.

	`Health` on a designer destructible is also how a designer sets its health
	in Studio: a number already there when the round arms is kept as the
	maximum. `Broken` sits on every hidden part until the next round puts it
	back, so a client (or a late joiner) can tell a broken window from a part
	that was always invisible.
]]
Attributes.DestructibleTag = "FL_Destructible"
Attributes.Destruction = table.freeze({
	Health = "FL_DestructibleHealth", -- number, on the unit (a BasePart or Model)
	MaxHealth = "FL_DestructibleMaxHealth", -- number, what the unit was armed with
	Broken = "FL_Broken", -- boolean, on each hidden BasePart
})

--[[
	What flies out of the two special weapons and stays, written by FlameService and ProjectileService.

	A flame is one small part nobody sees, in the air or stuck to something, with FlameTag on it. The
	client puts the fire on it (docs/WEAPON_BALANCE.md has the rules, Effects the looks). `On` is not
	there while it flies. `Wet` is set in the moment water puts it out, just before the part goes.

	The firework's rocket is one such part too, with FireworkTag.
]]
Attributes.FlameTag = "FL_LampFlame"
Attributes.Flame = table.freeze({
	On = "FL_FlameOn", -- string, "wall" or "body" once it has stuck
	Ends = "FL_FlameEnds", -- number, Workspace:GetServerTimeNow() when it goes out
	Kind = "FL_FlameKind", -- string, "lamp" or "flare" (the flare gun's)
	Normal = "FL_FlameNormal", -- Vector3, out of what it sticks to, set before `On`
	By = "FL_FlameBy", -- number, the UserId of who sent it
	Wet = "FL_FlameWet", -- boolean
})
Attributes.FireworkTag = "FL_FireworkRound"
Attributes.Firework = table.freeze({
	Look = "FL_FireworkLook", -- number, which of its bursts this one will be
	By = "FL_FireworkBy", -- number, the UserId of who fired it
})

--[[
	Written on a deployed turret model by the Turret ability.

	The health bar over it is a client's job and the numbers behind it are the
	server's, and attributes are the seam: they replicate on their own, they cost
	nothing per frame, and a player who walks up to a turret that was deployed
	before they spawned reads its state without anybody re-sending anything.

	`Manned` is what makes the bar say AUTO or MANUAL, and it is also what stops
	two players fighting over one gun.
]]
Attributes.Turret = table.freeze({
	Health = "FL_TurretHealth", -- number, what is left of it
	MaxHealth = "FL_TurretMaxHealth", -- number, what it was deployed with
	Manned = "FL_TurretManned", -- boolean, somebody is in the seat
	Owner = "FL_TurretOwner", -- number, the UserId of whoever placed it
})

-- Written on Workspace. Global, read by the music system and the debug overlay.
Attributes.Game = table.freeze({
	RoundState = "FL_RoundState", -- string, Enums.RoundState
	PacingState = "FL_PacingState", -- string, Enums.PacingState
	TeamIntensity = "FL_TeamIntensity", -- number 0-1, the Director's stress read
	AliveSurvivors = "FL_AliveSurvivors", -- number
	InfectedAlive = "FL_InfectedAlive", -- number
	TankActive = "FL_TankActive", -- boolean, drives the tank music
	ObjectiveText = "FL_Objective", -- string

	--[[ True while a solo player has the round genuinely stopped. On Workspace
	     rather than on the player, because everything that has to stand still
	     reads it from one place and because the day this game grows a second way
	     to pause, it should set the same flag. ]]
	Paused = "FL_Paused", -- boolean

	--[[ Which of the guns that need their file (Util/NewGuns) this server has. Nil until it has
	     looked. Read through NewGuns and nowhere else. ]]
	NewGuns = "FL_NewGuns", -- string, weapon ids between commas, "" for none

	--[[ The random event that is running, or "" when none is. Three attributes
	     rather than a remote for the state itself, because a client that joins
	     mid-event has to be able to see it — a remote only ever tells you what
	     happened while you were listening. The BANNER is a remote (see
	     Remotes.RandomEvent), because that is a moment rather than a state. ]]
	--[[ The special infected that are moved by their clips and not by their own poses, because
	     the server's body did not follow the pose here (Infected/InfectedPoser). Nil when all
	     of them are posed, which is what it should always be. ]]
	PosesOff = "FL_PosesOff", -- string, infected kinds between commas, or nil
	EventId = "FL_EventId", -- string, an EventConfig id or ""
	EventName = "FL_EventName", -- string, what to call it on screen
	EventEndsAt = "FL_EventEndsAt", -- number, absolute GetServerTimeNow stamp
	--[[ What the BONUS event is asking for and how far the team has got, for the
	     counter on its banner. Written by its module (Events/BonusObjective) and
	     only when a number changes; "", 0 and 0 at every other time. State like
	     the three above it, so a player who drops in halfway through reads the
	     same count as everybody else. The clock beside it is EventEndsAt. ]]
	EventGoal = "FL_EventGoal", -- string, the word after the count: "INFECTED"
	EventCount = "FL_EventCount", -- number, what the team has done, never past EventTarget
	EventTarget = "FL_EventTarget", -- number, what it has to do
	--[[ Studio only, and one of the attributes here a PERSON writes (DebugTest
	     below is another): a tester sets it from the command bar in the Server
	     view of a Play session, and RandomEventDirector (which only listens
	     when RunService:IsStudio()) starts that event once through its normal
	     start path, says why in the Output if it will not, and clears it. See
	     docs/RANDOM_EVENTS.md. ]]
	DebugEvent = "FL_DebugEvent", -- string, an EventConfig id, or nil
	--[[ The same kind of switch, for the things a round takes minutes to reach.
	     Set the same way; TestSwitches (which only listens when
	     RunService:IsStudio()) shows one now — an enchantment book in front of
	     the first survivor, a Tank through the Director's own boss release, or
	     a Last Light on its own clock that records nothing — says why in the
	     Output if it will not, and clears it. See docs/RANDOM_EVENTS.md. ]]
	DebugTest = "FL_DebugTest", -- string, Book | Book:<enchantment> | Special[:<kind>] | Tank | LastLight | Restock | God[:on|off] | Calm[:on|off] | Wall[:fake] | Crying | Nest | EndRound[:win|wipe] | Poses[:<value>] | Models[:<group>|off] | Tour[:paid] | Intro | Voice:<moment> | Dark | Puzzle[:<kind>[:<level>]|:off], or nil
	-- And what FL_DebugTest "Beta:<days>" leaves for the strip in the menu (UI/LastCall): that many days, 0 for no day.
	DebugBeta = "FL_DebugBeta", -- number, or nil for what is really so

	--[[ The pre-round ready gate. `ReadyHold` is true while wave 1 is waiting on
	     the team; the two counts are published rather than left for each client
	     to derive, because "who counts as a survivor right now" is a question
	     SurvivorService already owns and four clients reimplementing it is four
	     chances to disagree with the server about whether the round can start. ]]
	--[[ The optional vault side objective. Present says a puzzle is armed in this
	     map at all — most maps never set it, and only Clinton has one authored
	     today — and Solved is what the keypad UI reads to stop offering a code
	     for a door that is already open. ]]
	VaultPresent = "FL_VaultPresent", -- boolean
	--[[ How many of the vault's clues the TEAM holds, and how many there are.
	     Team-wide on Workspace rather than per player, because four survivors
	     are working one objective — a counter that started again for whoever
	     walked in second would be four separate puzzles in one building. ]]
	CluesFound = "FL_CluesFound", -- number
	CluesTotal = "FL_CluesTotal", -- number, 0 when no puzzle is armed
	VaultSolved = "FL_VaultSolved", -- boolean
	--[[
		What the counter above is COUNTING, in words.

		The three numbers are generic — a side objective with N steps, M of them
		done — and Zombieville's five generators are exactly that shape. What is
		not generic is the wording: a card reading "CLUES 3/5" on a map with no
		clues in it is a counter that lies about what the player is doing.

		So the numbers stay where they are and the words come down beside them.
		The alternative was a second pair of attributes and a client that has to
		work out which pair is live, which is two ways to say one thing and a new
		way for them to disagree.

		Empty on a map with no side objective, which is most of the roster.
	]]
	TrackerLabel = "FL_TrackerLabel", -- string, e.g. "CLUES" or "GENERATORS"
	TrackerHint = "FL_TrackerHint", -- string, the line under it
	--[[ What comes next on the way to the loot room, for the guide that leads there in a
	     Classic round (UI/ClueGuide). The step is one of PuzzleConfig.Step, "" for none; the
	     number says which of its kind, and the word goes with it. The thing itself wears
	     PuzzleConfig.GoalTag. Nothing in here is news to the team: see PuzzleConfig.Step. ]]
	ClueStep = "FL_ClueStep", -- string
	ClueStepOrder = "FL_ClueStepOrder", -- number
	ClueStepWord = "FL_ClueStepWord", -- string
	--[[
		Where the game is currently pointing, and what it is pointing at.

		Written when a side objective produces a PLACE rather than a fact — the
		loot room, once every generator is powered. An arrow rather than a line
		of text because "get to the loot room" is only useful to somebody who
		already knows where the loot room is, and on a first round nobody does.

		A Vector3 on Workspace rather than a remote, for the same reason every
		other team-wide fact here is an attribute: a survivor who joins, dies and
		respawns, or alt-tabs back in gets the current answer for free, and a
		remote fired once would have missed all three of them.

		Cleared to nil when there is nothing to point at.
	]]
	WaypointPosition = "FL_WaypointPosition", -- Vector3?, nil when nothing is marked
	WaypointLabel = "FL_WaypointLabel", -- string, what the arrow is pointing at

	ReadyHold = "FL_ReadyHold", -- boolean
	ReadyCount = "FL_ReadyCount", -- number, survivors who have readied
	ReadyNeeded = "FL_ReadyNeeded", -- number, survivors the gate is waiting on
	-- Since when the film before the round is on, for whoever has Player.Intro. 0 with nobody watching.
	IntroAt = "FL_IntroAt", -- number, server time

	-- Round structure. The two *EndsAt fields are absolute
	-- workspace:GetServerTimeNow() stamps rather than remaining seconds, so the
	-- client renders a perfectly smooth countdown from a value that only changes
	-- when the phase does — no per-frame remote traffic, and no drift.
	Mode = "FL_Mode", -- string, GameModeConfig.Modes
	WaveIndex = "FL_WaveIndex", -- number, 0 during prep
	WavePhase = "FL_WavePhase", -- string, "Prep" | "Active" | "Breather" | "Over"
	WaveEndsAt = "FL_WaveEndsAt", -- number, server time the current phase ends
	HushUntil = "FL_HushUntil", -- number, server time until which nobody new is sent and the music holds its breath
	RoundEndsAt = "FL_RoundEndsAt", -- number, server time the whole round ends
	Difficulty = "FL_Difficulty", -- string, a HardnessConfig id: Easy, Medium, Hard, Devil
	--[[ The one stamp of a mission sheet Wally asks for tonight (SheetConfig), as "Zombieville:Clean", or "". ]]
	Dare = "FL_Dare", -- string
	-- Classic: which of its six parts the round is in (ClassicConfig.Stages), 0 outside of it.
	Stage = "FL_Stage", -- integer
	--[[ Classic: what the radio asks for (Events/JobService). JobId is "" while it asks for nothing; the counter under
	     the clock (EventController) shows the rest: "SIGNAL 4 / 20 SECONDS". ]]
	JobId = "FL_JobId", -- string
	JobName = "FL_JobName", -- string
	JobNoun = "FL_JobNoun", -- string
	JobCount = "FL_JobCount", -- integer
	JobTarget = "FL_JobTarget", -- integer
	JobEndsAt = "FL_JobEndsAt", -- number, server time
	CurrentMap = "FL_CurrentMap", -- string, MapConfig map id
	MapPhase = "FL_MapPhase", -- string, "Ready" | "Unload" | "Load"
	--[[
		How many BaseParts the live map has, published so a client can tell
		whether it has actually RECEIVED one.

		The distinction this exists for is the whole reason a joining player used
		to end up under the world. A Model replicates to a client as an instance
		first and fills in afterwards, so `CurrentMap` being set and the model
		being findable are both true long before there is a floor in it — and a
		client that answered "I have the map" on either of those was answering a
		question nobody asked.

		A count is the smallest fact that means the right thing, and it works for
		a mid-round joiner as well as for a round start, which is why it is an
		attribute rather than a field in the load event.
	]]
	MapParts = "FL_MapParts", -- number, BaseParts in the live map, 0 in the lobby

	--[[
		Requisitions: what the team has bought into this round.

		One boolean each rather than a packed list, and on WORKSPACE rather than
		on a Player, because a requisition is bought by ONE person and belongs to
		EVERYBODY — see Round/RequisitionService. Workspace attributes replicate
		to every client for free, which is what lets a client predict a reload at
		the drilled speed and lets the outline system light up specials without
		either of them asking the server anything.

		Boolean-per-id rather than a comma-joined string because the incendiary
		test runs on every bullet that lands. A GetAttribute is a hash lookup; a
		string split is garbage, sixty times a second, during a horde.
	]]
	ReqIncendiary = "FL_ReqIncendiary", -- boolean
	ReqSpotter = "FL_ReqSpotter", -- boolean
	ReqDrill = "FL_ReqDrill", -- boolean
	ReqSurplus = "FL_ReqSurplus", -- boolean
	--[[ AIRDROP fires once and leaves no state behind, so nothing READS this one.
	     It exists so the purchase is visible: without it the panel cannot tell a
	     bought airdrop from an unbought one and offers it forever, and the player
	     finds out by spending a click on a refusal. One switch per requisition,
	     with no exceptions, is also one fewer branch everywhere else. ]]
	ReqAirdrop = "FL_ReqAirdrop", -- boolean

	--[[ The one condition this round is fought under, or "". See
	     Shared/Config/ModifierConfig: it is read by the Director, the atmosphere,
	     the spawner, the crates and the HUD, which is exactly why it lives on
	     Workspace rather than being handed to each of them. ]]
	Modifier = "FL_Modifier", -- string, a ModifierConfig id or ""

	--[[
		Campaign: the light towers, the radio mast and the escape.

		All STATE, never a moment — the moments are Remotes.CampaignBeat — so a
		player who joins mid-round, respawns or alt-tabs back in reads where the
		team has got to for free. Each tower's own state is on its model (see
		Attributes.LightTower). Written only when a value changes, by
		CampaignService, apart from CampaignWave, which is RoundService's.
		In Classic and Versus they stay unset or empty ("", 0, false, nil), so
		read them with a default: that default means there is no Campaign.

		In Campaign FL_WaveIndex is the STAGE, which never passes 15, so
		everything that prices or schedules by wave number stays in Classic's
		range. CampaignWave is the true count, and only the HUD reads it.

		No attribute says which way the helicopter comes in or leaves. The
		server picks where it lands and who boards; every client fits the
		flight to LZ, LZFacing, Hover and Board itself, with the cutscene
		preview's own previewFrame.
	]]
	CampaignState = "FL_CampaignState", -- string, "" | Prep | Towers | Unlocked | Finale | Cutscene | Ended
	CampaignWave = "FL_CampaignWave", -- number, the true count of waves fought
	CampaignTowersLit = "FL_CampaignTowersLit", -- number, towers lit right now
	CampaignTowersEver = "FL_CampaignTowersEver", -- number, towers ever lit: the finale gate
	CampaignTowersTotal = "FL_CampaignTowersTotal", -- number, 0 when there is no Campaign
	CampaignTarget = "FL_CampaignTarget", -- number, the tower to light next, 0 for none
	CampaignMast = "FL_CampaignMast", -- Vector3?, the power prompt, nil until the finale unlocks
	CampaignMastLabel = "FL_CampaignMastLabel", -- string, "RADIO MAST" or "SIGNAL"
	CampaignPowered = "FL_CampaignPowered", -- boolean, the finale is running
	CampaignCutsceneAt = "FL_CampaignCutsceneAt", -- number, server time the cutscene began, 0 for none
	CampaignDoorOpen = "FL_CampaignDoorOpen", -- bool, the Backrooms' exit door is open: get to it
	CampaignExit = "FL_CampaignExit", -- CFrame, where the last shot starts: in front of the door, looking at it
	CampaignExitAt = "FL_CampaignExitAt", -- number, server time that shot began, 0 for none
	--[[ Where the helicopter sets down, written when the finale unlocks. LZ is
	     the ground point under its pivot (the cutscene frame's `lz`) and Hover
	     the height above it the pivot stops at, 0 for skids down. Board is the
	     centre of the team boarding (the frame's `board`, which the searchlight
	     and the shot behind the team aim at), and LZFacing the flat unit nose
	     direction once landed, flat(Board - LZ):Cross(Vector3.yAxis).Unit,
	     which turns the open LEFT door toward the team. Board and LZFacing are
	     written again from where the team stands, before CampaignCutsceneAt. ]]
	CampaignLZ = "FL_CampaignLZ", -- Vector3?, the landing ground point
	CampaignLZFacing = "FL_CampaignLZFacing", -- Vector3?, flat unit nose direction when landed
	CampaignHover = "FL_CampaignHover", -- number, pivot height over the LZ when landed
	CampaignBoard = "FL_CampaignBoard", -- Vector3?, the centre of the team boarding
	--[[ EVERY MAN FOR THEMSELVES, all written by EveryManService and read through Util/Rivals.
	     The light stands at LightFrom until LightMoveAt, is at LightTo from LightMoveEnds on, and
	     goes in a straight line between: every machine works the width out by itself. ]]
	RivalsOpen = "FL_RivalsOpen", -- boolean, the fight is on: players can hurt each other
	RivalsLeft = "FL_RivalsLeft", -- number, how many are still in
	RivalsWinner = "FL_RivalsWinner", -- number, a UserId, 0 for nobody yet
	RivalsFightAt = "FL_RivalsFightAt", -- number, absolute server time the calm ends
	LightAt = "FL_LightAt", -- number, absolute server time the light starts, 0 for not known
	LightCentre = "FL_LightCentre", -- Vector3?, its middle, on the floor
	LightFrom = "FL_LightFrom", -- number, studs from the middle
	LightTo = "FL_LightTo", -- number
	LightMoveAt = "FL_LightMoveAt", -- number, absolute server time
	LightMoveEnds = "FL_LightMoveEnds", -- number, absolute server time
	LightHurt = "FL_LightHurt", -- number, health a second outside it
	LightLast = "FL_LightLast", -- boolean, a death is final from here
})

--[[ Written on an ammo crate model. The client reads Spent to grey out a crate
     it cannot use yet, and RespawnAt to show how long until it is back. ]]
Attributes.Crate = table.freeze({
	Spent = "FL_CrateSpent", -- boolean
	RespawnAt = "FL_CrateRespawnAt", -- number, absolute server time
	Index = "FL_CrateIndex", -- number, 1-6 as named in the map
})

--[[
	Reads an attribute with a fallback. Attributes are nil until first written,
	and every consumer wanting `(x or 0)` inline gets noisy fast.
]]
--[[
	Every pickup in the world carries this tag as well as its attributes.

	The attributes are the CONTRACT — what slot, which item, how much ammo — and
	the tag is how anything finds them at all. Those are different jobs and it
	took a bug to see it: the client's outline pass looked for the Slot attribute
	across Workspace:GetChildren(), which finds a pickup the Director dropped on
	a pad and does not find one standing in the map, because a map's items are
	three levels down inside the map model. So the items a level designer placed
	by hand were the only ones with no outline on them — and they are the ones
	that most need it, since a pill bottle on a dark floor is four studs of
	geometry with no glow of its own.

	Walking the whole of Workspace on a timer instead would be thousands of
	instances several times a second to find a dozen things. A tag is a lookup,
	and it comes with the two signals that make the periodic scan unnecessary.
]]
Attributes.PickupTag = "FL_Pickup"

--[[
	An enchantment book lying on the floor where a boss died.

	Its own tag rather than a Pickup slot, because it is not one. Everything
	behind Attributes.Pickup goes into an inventory slot and can be dropped
	again; a book is spent the instant it is taken and never occupies anything.
	Giving it a slot would have meant teaching InventoryService about a kind of
	item that cannot be held, which is a larger change than one tag and reads as
	a weapon that does not work.

	The id it grants rides the same instance as an attribute, so the prompt can
	name what is on the floor before anybody picks it up — "TAKE EMBER BOOK" is a
	decision and "TAKE BOOK" is a lottery ticket.
]]
--[[ Wally the Night-Light on the floor. Tagged rather than marked as a pickup
     (no FL_Slot): taking him goes through WallyService, not the generic
     inventory path. Health is on the model so a client could draw it. ]]
Attributes.WallyTag = "FL_Wally"
Attributes.Wally = table.freeze({
	Health = "FL_WallyHealth", -- number, what is left of him
	MaxHealth = "FL_WallyMaxHealth", -- number, WallyConfig.MaxHealth
})

--[[ The gunsmith's workbench where it stands in a round (Round/GunBench), on its model. Every screen
     words its prompt by it (UI/PromptController): open is in the quiet between two waves. ]]
Attributes.GunBenchTag = "FL_GunBench"
Attributes.GunBench = table.freeze({
	Open = "FL_BenchOpen", -- boolean
})

--[[ Something one holds USE at, that is none of the kinds SurvivorService knows by itself (Round/WorkHolds): the
     prompt reads what it says from the thing. With Waits it is only words. ]]
Attributes.Work = table.freeze({
	Verb = "FL_WorkVerb", -- string
	Subject = "FL_WorkSubject", -- string
	Note = "FL_WorkNote", -- string
	Waits = "FL_WorkWaits", -- boolean
})
Attributes.BoardStackTag = "FL_BoardStack" -- the planks at the workbench
Attributes.BoardsTag = "FL_Boards" -- a set of planks across an opening
--[[ A place no boards may go near (Level/BoardService puts these down, nobody sees them). Both sides read them, so
     that the prompt and the server never disagree. ]]
Attributes.NoBoardsTag = "FL_NoBoards"
Attributes.Boards = table.freeze({
	Done = "FL_BoardsDone", -- boolean, on a set: all of it was nailed up once
	Reach = "FL_NoBoardsReach", -- number, on such a place: how far it counts
	Why = "FL_NoBoardsWhy", -- string, on such a place: Openings.Why
})
Attributes.JobStationTag = "FL_JobStation" -- THE POWER's generator
Attributes.JobGoalTag = "FL_JobGoal" -- where the radio's job is, for the sign over it

Attributes.EnchantBookTag = "FL_EnchantBook"
Attributes.EnchantBook = table.freeze({
	Id = "FL_EnchantId", -- string, Enums.Enchant
})

--[[ An infected player's body in Versus before they come into the world
     (Round/VersusService). Nobody can see it, but it has to collide to walk the
     level, and a part that collides stops a ray whatever its CanQuery says. So
     whoever asks what a player is looking at has to leave these out, or the answer
     is an empty spot in the air that gives them away. ]]
Attributes.VersusGhostTag = "FL_VersusGhost"

--[[ A Spitter's acid on its way to the floor: an Attachment in the creature's
     mouth, there from the moment the acid leaves it (Specials/Spew). Every
     client flies its own glob from it (Effects/HazardController), and one whose
     marker goes away without Landed was cut short and is dropped. ]]
Attributes.SpitTag = "FL_Spit"
Attributes.Spit = table.freeze({
	Target = "FL_SpitTarget", -- number, UserId of the survivor it is steered at
	Flight = "FL_SpitFlight", -- number, seconds from now until it lands
	Landed = "FL_SpitLanded", -- Vector3, where the pool lies; not there until it does
})

--[[ A Studio test mannequin from the Poses switch (Round/PoseLineup): a
     stand-in survivor that SurvivorPoseController poses exactly as it would a
     real teammate, reading these attributes off the model in place of a
     player's State, PinnedBy and the rest. Only PoseLineup sets them, and only
     in Studio, so a published game never has a model with this tag. ]]
Attributes.PoseMannequinTag = "FL_PoseMannequin"
Attributes.PoseMannequin = table.freeze({
	State = "FL_PoseState", -- string, an Enums.SurvivorState, as a player's FL_State
	PinnedBy = "FL_PosePinnedBy", -- string, an infected kind, as a player's FL_PinnedBy
	Progress = "FL_PoseProgress", -- number 0-1, a revive or pull-up in progress
	Clock = "FL_PoseClock", -- number, seconds already spent in State, for the late-grip and weakening stages
	Reloading = "FL_PoseReloading", -- boolean, as Attributes.Loadout.IsReloading
	Health = "FL_PoseHealth", -- number, drops play the pose's hit jolt
	Shot = "FL_PoseShot", -- number, each change counts as one shot
	ShotPitch = "FL_PoseShotPitch", -- number, degrees, the shot's pitch
	Variant = "FL_PoseVariant", -- string, "Fend" shows the Hunter pin without the floor pin, "Slide" a slide
})

--[[ A map fixture the game's own blackout search must leave lit
     (EventConfig.Fallback). Put on by a PERSON, in Studio, never by the
     game: on the Light itself, its part, or any model above it, and
     everything below stays on through a Blackout or a Power Failure. An
     authored Events/Lights folder ignores it: that list is the designer's
     own choice already. ]]
Attributes.KeepLitTag = "FL_KeepLit"

--[[
	Campaign's tags. Only Campaign ever sets them, so in Classic and Versus
	every one of them finds nothing.

	  LightTowerTag      every placed light tower model.
	  CampaignPropTag    what Campaign put in the world or borrowed from the map:
	                     the towers, the Finale Beacon (in Campaign only) and
	                     the fallback props. DestructionConfig.ProtectedTags
	                     lists it because the lenses and most warning lights are
	                     Glass, and a stray burst would shatter the very lamp
	                     the objective is lighting; PaintService, because their
	                     colour is what says lit, out or powered.
	  CampaignPowerTag   the POWER ON target, and only while it can be pressed.
	  CampaignRedLightTag  each Red Beacon Light up the radio mast, or the one
	                     put up when there is none. CutsceneController finds the
	                     mast it climbs by this exact literal (its RED_LIGHT_TAG),
	                     so the two must never differ.
	  CampaignBeaconTag  the one Finale Beacon Campaign/Finale.arm chose, from
	                     prep until the round is over. Every screen's cutscene
	                     takes it ahead of its own search (CutsceneController's
	                     findFinaleBeacon), so all of them climb the mast the
	                     server lit, however many things in the map answer to
	                     the name.
	  TowerLampTag       each lamp lens, which the client flickers and culls.
	  TowerStrobeTag     the strobe dome.

	The light towers' puzzles, each only while its puzzle is live. The
	server's Campaign/TowerPuzzles tags and untags them (the props never tag
	themselves), and PromptController sends a press on any of them to
	TowerPuzzleController, never to PuzzleService: none of them is one of
	PuzzleConfig's FL_Puzzle* tags.

	  TowerFuseTag       what is to be carried to the box, lying where it was put
	                     or dropped: the fuse, a can of fuel or the key, by
	                     FL_TowerThing. The Model, whose PrimaryPart is the hit box.
	  TowerKeyTag        the one of the horde who has the key: his own Model, while
	                     he is alive and has it. Nobody presses it: it is what the
	                     guide's sign and outline are about.
	  TowerNoteTag       the note, a half of a torn one or the switch tag: the Model, which carries
	                     Attributes.Puzzle ClueText (the page), CluePrompt and
	                     ClueFont for the reader.
	  TowerPanelTag      the junction box's front plate, with FL_TowerPuzzle,
	                     FL_TowerPuzzleStep, FL_TowerIndex and, for a code,
	                     FL_PuzzleDigits.
]]
Attributes.LightTowerTag = "FL_LightTower"
Attributes.CampaignPropTag = "FL_CampaignProp"
Attributes.CampaignPowerTag = "FL_CampaignPower"
Attributes.CampaignRedLightTag = "FL_CampaignRedLight"
Attributes.CampaignBeaconTag = "FL_CampaignBeacon"
Attributes.TowerLampTag = "FL_TowerLamp"
Attributes.TowerStrobeTag = "FL_TowerStrobe"
Attributes.TowerFuseTag = "FL_TowerFuse"
Attributes.TowerKeyTag = "FL_TowerKey"
Attributes.TowerNoteTag = "FL_TowerNote"
Attributes.TowerPanelTag = "FL_TowerPanel"

--[[ Written on each light tower model by CampaignService, only on change, so
     the card's pips, the ring readout and the strobes read a tower from the
     tower itself. ]]
Attributes.LightTower = table.freeze({
	Index = "FL_TowerIndex", -- number, 1..N
	State = "FL_TowerState", -- string, Locked | Sealed | Dark | Kindling | Lit | Blown
	Progress = "FL_TowerProgress", -- number, 0-1, in 0.02 steps and always at 0 and 1
	Workers = "FL_TowerWorkers", -- number, survivors in the ring counting toward it
	Contested = "FL_TowerContested", -- boolean, enough of the horde in the ring to stop it
	EverLit = "FL_TowerEverLit", -- boolean, lit at least once this round
	Threat = "FL_TowerThreat", -- number, 0-1, how close a knock or an overrun is
	Radius = "FL_TowerRadius", -- number, the ring's radius in studs
	Relight = "FL_TowerRelight", -- boolean, this cycle is a relight
	--[[ Its puzzle (CampaignConfig.TowerPuzzles), by Campaign/TowerPuzzles:
	     written when it unlocks Sealed, and left at Done once solved, which
	     a relight never undoes. Puzzle, Step and Index are on the junction
	     box's plate as well. Step goes Find, Carry (and back to Find if the
	     fuse is dropped), Connect (it is in its box, its wires are not joined),
	     Done for a fuse; Find, Enter, Done for a code; Find, Throw, Done for
	     the switches; Find, Carry, Done for the fuel (Find while a can lies
	     anywhere); Hunt (one of the horde has it), Find, Carry, Done for the key;
	     Open, Done for a panel. Shown is set by the first player to read the note
	     or the tag, for every teammate's card; of a torn note, what is known of
	     it so far ("4 _ 7 _ _"). Board is which one a Panel is. Have and Want
	     count the cans that are in and the halves that are read. ]]
	Puzzle = "FL_TowerPuzzle", -- string?, Fuse | Code | Switches | Fuel | Key | Panel
	PuzzleStep = "FL_TowerPuzzleStep", -- string?, Find | Hunt | Carry | Connect | Enter | Throw | Open | Done
	PuzzleShown = "FL_TowerPuzzleShown", -- string?, the code ("4 1 7") or the switch order, as said
	PuzzleBoard = "FL_TowerPuzzleBoard", -- string?, a GeneratorConfig.Kind
	PuzzleHave = "FL_TowerPuzzleHave", -- number?
	PuzzleWant = "FL_TowerPuzzleWant", -- number?
	Thing = "FL_TowerThing", -- string?, on what lies there to be carried: Fuse | Can | Key
	Read = "FL_TowerNoteRead", -- boolean?, on a paper somebody has read
})

--[[
	Stands an instance up as a pickup: the slot, the item, and the tag that lets
	anything find it.

	One function rather than four call sites setting two attributes each, because
	the tag was added after three of those four existed and adding it by hand in
	each place is how the fourth gets forgotten.
]]
function Attributes.markPickup(instance: Instance, slot: string, itemId: string)
	instance:SetAttribute(Attributes.Pickup.Slot, slot)
	instance:SetAttribute(Attributes.Pickup.ItemId, itemId)
	CollectionService:AddTag(instance, Attributes.PickupTag)
end

function Attributes.get<T>(instance: Instance, name: string, default: T): T
	local value = instance:GetAttribute(name)
	if value == nil then
		return default
	end
	return value :: any
end

--[[
	Writes an attribute. Server-side only in practice — see the header: a client
	writing one of these is a no-op that will be overwritten.

	The counterpart to `get`, and it existed as a call site before it existed as
	a function: three places wrote `Attributes.set(...)` against a module that
	only had `get`, and every one of them threw the first time it ran. Crouching
	and personal difficulty were both broken by it. `scripts/audit.py` check 9i
	is the thing that now catches that shape.

	It writes unconditionally rather than comparing first. Roblox already skips
	the replication when a value has not changed, and a guard here would only
	move that check somewhere it costs a table lookup.
]]
function Attributes.set(instance: Instance, name: string, value: any)
	instance:SetAttribute(name, value)
end

return Attributes
