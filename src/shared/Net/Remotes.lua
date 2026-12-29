--!strict
--[[
	Remotes — the single, declarative network contract for Fading Light.

	Every RemoteEvent and RemoteFunction in the game is declared in the MANIFEST
	below and nowhere else. The server builds the instances on first require; the
	client waits for them. Nothing anywhere should ever call Instance.new for a
	remote or WaitForChild a remote path by hand.

		local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
		Remotes.Event.FireWeapon:FireServer(payload)
		Remotes.Event.HitConfirmed.OnClientEvent:Connect(fn)

	Naming convention: remotes are named for the FACT they carry, from the point of
	view of the sender. "FireWeapon" is a client asking; "WeaponFired" is the server
	telling everyone it happened. Keep that tense discipline — it makes direction
	obvious at every call site.

	Continuously-changing numbers (health, ammo, temp health) do NOT go through
	remotes. They are Instance Attributes, declared in Shared/Net/Attributes.lua,
	because Roblox replicates those automatically and cheaply. Remotes are for
	discrete events only.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "FadingLightNet"
local IS_SERVER = RunService:IsServer()

local Attributes = require(script.Parent.Attributes)
-- Enums.SurvivorState values for a player whose camera is not on their body.
local WATCHING = table.freeze({ Dead = true, Spectating = true })
local WAIT_TIMEOUT = 20

-- Every RemoteEvent in the game, grouped by direction for human readability.
-- (The grouping is documentation only; all of them land in one flat namespace.)
local EVENTS: { string } = {
	-- ── Client → Server: player intent ──────────────────────────────────────
	--[[ {origin: Vector3, direction: Vector3, seed: number, clientTime: number,
	     weaponId: string, seen: {{model: Model, position: Vector3}}?} —
	     `weaponId` is the gun that fired. The server fires only the gun in hand,
	     so a packet that names another (or none) is dropped. `seen` is the
	     living infected the shot met on the shooter's own screen and where each
	     one's root stood there. A claim, not a hit: see BallisticsService. ]]
	"FireWeapon",
	"ReloadWeapon", -- (weaponId: string)               the gun it is for, as above
	"SwitchSlot", -- (slot: string)
	"SwingMelee", -- {origin: Vector3, direction: Vector3, clientTime: number, lunge: boolean?, side: number?}
	"Shove", -- {origin: Vector3, direction: Vector3}   the L4D panic button
	"ThrowItem", -- {origin: Vector3, direction: Vector3, power: number}
	"UseItem", -- (slot: string, stop: true?)           medkit / pills / adrenaline; stop puts a medkit away
	"BeginInteract", -- (targetRef: Instance)           revive, pickup, door, rescue
	"CancelInteract", -- ()
	"SetAimState", -- (isAiming: boolean)
	--[[ Crouch has to be told rather than inferred. Sprinting is read off actual
	     velocity — a survivor outrunning their walk speed is sprinting — but
	     nothing about a crouched body is visible in its motion, so the client
	     asks and the server decides. ]]
	"SetCrouchState", -- (isCrouching: boolean)
	--[[ Sprint is asked for the same way crouch is, and for a related reason:
	     the server INFERS sprinting from velocity for the stamina clock, but
	     inference cannot tell "running because I want to" from "running because
	     the game never stopped" — which is exactly what it could not tell before
	     this existed. See SurvivorService._computeWalkSpeed. ]]
	"SetSprintState", -- (isSprinting: boolean)
	--[[ A slide, already begun: it has to start on the frame the key goes down, and
	     a player's own game moves their body. True asks for it, and a server that will
	     not have it says so by never setting FL_IsSliding; false says it is over. See
	     Survivors/SlideRules. ]]
	"SetSlideState", -- (isSliding: boolean)
	--[[ The Commons that slide is about to go through. A claim, like `seen` above:
	     the server looks at each of them, and at how many it has been told of. ]]
	"SlideTackle", -- (bodies: {Model})
	--[[ Nobody has touched the controls for a minute, or for 25 seconds while the
	     round waits for their READY; or somebody just did (Client/Input
	     /IdleController). Only the client can know, and all it buys is the word
	     AFK and a round that does not wait for them, so the server takes its
	     word for it. ]]
	"SetIdle", -- (isIdle: boolean)
	--[[ This screen is done with the film a Campaign round opens with: it is over, it
	     was skipped, it is switched off here, or it could not be played. Sent once.
	     It takes its sender off the list the READY gate waits for, and from anybody
	     who is not on it, it does nothing (Round/Campaign/Intro). ]]
	"IntroDone", -- C->S ()
	--[[ The loading screen has gone and the menu is there. Sent once a visit, and it does nothing but be counted, for
	     somebody who has never finished a round (Economy/StairsService). ]]
	"MenuSeen", -- C->S ()
	--[[ The player's own comfort setting. Sent from the options panel, validated
	     against SettingsConfig on arrival, and applied only to damage that
	     reaches the sender. ]]
	"SetDifficulty", -- (difficulty: string)
	--[[ {position: Vector3, target: BasePart?}: where the player was looking and
	     the part there. No word of what it is: the server looks, and says so in
	     Callout. ]]
	"PingLocation",
	"SendCallout", -- (index: number) a line off the message wheel, CalloutConfig.Phrases

	-- ── Server → Client: combat feedback ────────────────────────────────────
	"WeaponFired", -- {shooter, weaponId, origin, direction, seed} — for OTHER players
	-- damageType and isBoss are not decoration: HitmarkerController branches on
	-- both to pick the hit-stop length, so a sender that omits them silently
	-- downgrades a Tank hit to an ordinary one. boss is the boss's Model, on boss
	-- hits only: HitmarkerController keys its damage stack on it, so two Tanks are
	-- two numbers rather than one sum that belongs to neither.
	-- inSlide is there on a kill made in a slide (SurvivorService:isSlideKill) and on nothing else.
	-- finisher is the word a melee finisher earned (Combat/MeleeKills), on that kill alone. `rival` is
	-- another player's display name, in EVERY MAN FOR THEMSELVES, on every hit on one.
	-- `shot`, here and in the two below, is the seed of the FireWeapon packet a gun's hit came from,
	-- and `shooter` the UserId of who sent it: their own screen drew that hit as it fired
	-- (Effects/HitFeel) and leaves out what it has drawn. Absent on anything that is not a gun's.
	"HitConfirmed", -- {region, damage, killed, isHeadshot, position, damageType, isBoss, shot?, kind?, boss?, inSlide?, finisher?, rival?}
	"DamageTaken", -- {amount, sourcePosition, damageType} — vignette + direction arrow
	"GoreEvent", -- {model, level, part, direction, force, shooter?, shot?} and more: see GoreService
	"ImpactEffect", -- {position, normal, material, damageType, paint?, shooter?, shot?}
	"TracerEffect", -- {origin, endPosition, weaponId}
	--[[ The firework out of the FOURTH OF JULY has gone off, where, and which of its looks it has. The
	     blast is dealt with; this is only what is seen, in the place of any other blast's flash.
	     {position: Vector3, normal: Vector3? (of what it hit), look: number, inAir: boolean} ]]
	"FireworkBurst",
	--[[ A sound somebody ELSE's hands made, for this client to play where it
	     happened: a gunshot, a swing, a reload cue. The player who made it
	     played their own copy at once, and an instance in Workspace cannot be
	     kept from one client, so the rest are told instead. See
	     AudioService:_playExcluding and Audio/WorldSoundController. ]]
	"WorldSound", -- {id, position, volume, pitch, near, far, length?, fadeOut?, from?, dull?}
	--[[ Something in the world just broke: DestructionService (glass, designer
	     destructibles) and BarricadeService (wood). A MOMENT, not state: the part
	     is already hidden by replicated properties, and this only tells clients
	     in range to throw pieces. Reliable, because it is rare and the pieces are
	     the whole of what makes it read as a break; one blast is one event.
	     {breaks: {{part: BasePart, position: Vector3, direction: Vector3,
	       kind: string (DestructionConfig.Kinds), power: number, seed: number}},
	      moved: {{cframe: CFrame, size: Vector3}}?} — `moved` is the box each
	     prop a blast threw filled before it flew, so its marks come down too. ]]
	"WorldBroken",

	-- ── Server → Client: state & presentation ───────────────────────────────
	"SurvivorStateChanged", -- {player, state, previousState}
	--[[ Somebody got somebody up or out: a revive, a pull from a ledge, a defib or a
	     closet that a PLAYER finished, or a special shoved or shot off them. A remote rather than something a client could work
	     out, because the one fact worth saying is WHO, and only the server
	     knows whose hands were on the body — a teammate standing up again looks
	     the same from outside whoever did it. Sent to the two people in it and
	     nobody else: the rescuer is stamped SAVED over the name of the one they
	     got up, and the rescued one is told who did it (LifelineController). A
	     rescue nobody performed — a scripted one, a debug command — sends
	     nothing, because a credit with no name on it is not a credit. ]]
	--[[ `how` is SurvivorService.saved's, `kind` the special for a "Free". `xp` and `dollars` are
	     what it was worth to the rescuer, already given, 0 where it paid nothing. ]]
	"Rescued", -- {player: Player, rescuer: Player, how: string, kind: string?, xp: number, dollars: number}
	"InventoryChanged", -- {slot, itemId, ammo, reserve}
	--[[ `player` is whoever the hold is on, whose HelpEndsAt the bar follows; `elapsed` how much of
	     it was done already, by a hold let go of a moment ago. ]]
	-- `why` on one that ends: "Far" or "Hit", when that broke it off and not the player.
	"InteractPromptChanged", -- {visible, verb, subject, duration, player: Player?, elapsed: number?, why: string?}
	"ScreenEffect", -- {effect: string, duration: number, intensity: number}
	"CameraImpulse", -- {position: Vector3, rotation: Vector3, decay: number}
	"DirectorEvent", -- {kind: string, payload: any} — horde/tank/music cues
	-- `rank` 2 is somebody in trouble: it goes in front of whatever is waiting (UI/SubtitleController).
	-- `match` = {won: boolean?, mine, theirs} on the one that says how a VERSUS match ended (UI/SidePoster).
	"Subtitle", -- {speaker: string, text: string, duration: number, rank: number?, match: {}?}
	--[[ A special infected was just heard: which row of AudioConfig.Infected, and
	     where. Not a Subtitle, because nobody is speaking: the words are the
	     row's own, which side they came from depends on where each player is
	     looking, and anything somebody says goes before them. So the client
	     writes the line (UI/SubtitleController's cue). Sent by Specials/Support's
	     playSound, only for a sound that played and only to whoever is near
	     enough to hear it well, so it tells nobody more than their ears would. ]]
	"InfectedCue", -- {key: string, position: Vector3}
	--[[ Somebody on your own side pinged something, or said a line off the
	     wheel. A ping is {player, kind, label, glyph, position, target?}, the
	     words from CalloutConfig.describe on the server; a line is {player,
	     phrase}, a place in CalloutConfig.Phrases. What a survivor says by
	     himself is {player, auto, line, about: Player?, name: string?}, a place in
	     CalloutConfig.Auto, which of its lines, and whom or which special it is
	     about. UI/CalloutController draws all three. And {player, phrase, refused =
	     true}, to the one who wanted to say that line and nobody else: it was not
	     said, and they may have another at once. ]]
	"Callout",
	"RoundStateChanged", -- {state, payload}
	"ObjectiveChanged", -- {text: string, progress: number?}
	"KillFeed", -- {killer: string, victim: string, weaponId: string, headshot: boolean}
	"StatsUpdated", -- {player, stats} — end-of-round tally
	--[[ A short line centred in the player's face. For things the game has to
	     say about what somebody just DID, rather than about what is happening.

	     Fired both ways, and the manifest used to promise only the first: the
	     friendly-fire notice goes to one player, and a survivor going down is
	     broadcast to the whole team, which is the reason `sting` exists — the
	     team's copy sounds, so a downed callout is heard as well as read.

	     `no` is on the ones that answer a press of the player's own with a refusal, and
	     makes the short sound of one (UI/Refusal). ]]
	"Notice", -- {text: string, tone: string?, sting: boolean?, no: boolean?}  tone: "Warn" (default) | "Good"

	-- ── Round structure & matchmaking ───────────────────────────────────────
	"WaveChanged", -- {index, name, announcement, isBreather, endsAt, stage?}: `stage` on the wave a part of a Classic round begins with
	-- `everyman` only after that mode: {winner, winnerName, elapsed, places: {{userId, name, display, place, beaten, kills, left}}}
	"RoundEnded", -- {outcome, waveReached, elapsed, scores, extracted, extraction, wally, halfTime, everyman?, jobs?, dawn?}: `jobs` = {done, asked}, Classic's (JobService); `dawn` when it gets light (AtmosphereService)
	--[[ `jobId` only from a row of FIND SERVERS, and only good for a row
	     ServerListUpdated last sent this player: it asks for that server and no
	     other. Every other pick is a mode alone, and the matchmaker's to place. ]]
	"RequestMode", -- C->S (mode: string, jobId: string?) — main menu mode selection
	--[[ QUICK MATCH: look for other players until there are some, and say what is going on
	     meanwhile. `only` names a mode, nil takes any. ]]
	"QuickMatch", -- C->S (on: boolean, only: string?)
	"QuickMatchState", -- S->C {state: "Looking"|"Moving"|"Found"|"Alone"|"Off", since: number, players: number, text: string}

	-- ── Lobbies and the server browser ──────────────────────────────────────
	--[[ Three ways to end up in a round with other people, and they are genuinely
	     different questions. RequestMode above is "put me somewhere"; these are
	     "put me with THESE people" (a code) and "let me choose" (the browser). ]]
	--[[ CREATE no longer leaves the server. It opens a PARTY here, on the server
	     the host is already standing in, so the people they want to play with can
	     be gathered before anybody is moved — see the party note in LobbyService.
	     The reserved server is made when the host presses start, not before. ]]
	"CreateLobby", -- C->S (mode: string)
	"JoinLobby", -- C->S (code: string)

	-- ── The party, before it goes anywhere ──────────────────────────────────
	--[[ Four verbs and one state. Everything here is same-server: an invite is
	     offered to somebody standing in the same lobby, which is why it carries a
	     UserId rather than a code — there is nothing to look up. ]]
	--[[ From somebody with no party yet it opens one first, in `mode`; from
	     somebody that very person has asked already, it is a yes. ]]
	"PartyInvite", -- C->S (userId: number, mode: string?)
	"PartyRespond", -- C->S (accept: boolean)
	"PartyLeave", -- C->S ()
	"PartyLaunch", -- C->S () — host only; reserves the server and takes everyone
	"PartyRemove", -- C->S (userId: number) — host only; one member out
	"PartyReady", -- C->S (ready: boolean) — a word to the others, it starts nothing
	--[[ The host has picked a mode on this server and this member goes along
	     (MatchmakingService.pickForParty). `host` is a display name. ]]
	"PartyPicked", -- {host: string, mode: string}
	--[[ One shape for every recipient, because there is one panel drawing it.
	     `invitedBy` is set only for somebody with an offer waiting, and is the
	     whole of what makes the prompt appear. `code` goes to members only — a
	     party's code is a password — except in a private server, where it is the
	     code everybody there came in by and is sent to them all, party or not. ]]
	-- `ready` and `invited` (asked, not answered yet) are usernames, as `members` is.
	"PartyState", -- {inParty, host, members: {string}, ready, invited, mode, code: string, invitedBy: string?}
	--[[ The answer to a create, a join, an invite or a launch, and later to a
	     launch or a join whose teleport failed after all. `code` is set only on
	     a launch: for the host as the party goes, and for somebody it went
	     without ("leftbehind"), who needs it to follow. That one also gets
	     `host`, the display name of whose party it was. ]]
	"LobbyResult", -- {action, ok: boolean, reason: string, code: string?, host: string?}
	"RequestServerList", -- C->S (mode: string)
	"ServerListUpdated", -- {mode, servers: {{jobId, mode, state, players, waveIndex}}}
	-- `pickedBy` is the username of whose pick the countdown is for, "" for nobody's.
	"LobbyStateChanged", -- {mode, countdown, players, canStart, pickedBy, and what buildPayload adds}
	"VersusTeamChanged", -- {player, team}
	"RequestInfectedSpawn", -- C->S (kind: string) — versus class pick
	"InfectedSpawnOptions", -- {kinds: {string}, respawnAt: number}

	-- ── Economy, the shop and loadouts ──────────────────────────────────────
	--[[ Balance rides Attributes.Player.Dollars, not a remote — see the header
	     of Shared/Net/Attributes. These carry the things balance cannot: what
	     you own, what you tried to buy, and what happened. ]]
	"PurchaseItem", -- C->S (itemId: string)
	--[[ Pins one Dollar item as what this player is saving for, or "" to unpin.
	     A preference, not a purchase: ProfileService:setGoal checks it is priced,
	     for sale and not owned, marks the profile dirty and does NOT flush.
	     Throttled 0.35 s in EconomyService. ]]
	"SetPurchaseGoal", -- C->S (id: string)
	--[[ WALLY SHOWS YOU AROUND (UI/TourController). The first says the way round the menu was
	     walked to its end; the server pays for that once in a profile's life and answers with
	     what it paid, 0 for nothing. The third is FL_DebugTest = "Tour" in Studio. ]]
	"TourDone", -- C->S ()
	"TourPaid", -- {paid: number}
	"ShowTour", -- S->C (which: string) "Start" | "Paid"
	"PurchaseResult", -- {itemId, ok: boolean, reason: string, price: number?}
	--[[ The OTHER currency. Robux passes never touch the profile — Roblox owns
	     that record and PassService asks it once a session — so these two carry
	     what the profile cannot. `known` is the field that matters: it separates
	     "asked, and no" from "have not managed to ask yet", and the shop draws
	     CHECKING… on the difference rather than offering to sell somebody a pass
	     they already own. See PassService. ]]
	"RequestPassPurchase", -- C->S (passId: string)
	"PassesSynced", -- {[passId]: {owns: boolean, known: boolean}}
	--[[ Redeemable codes. The client sends a string and draws an answer; every
	     decision — is it live, was it used, what does it pay — is CodeService's,
	     because the window and the one-per-account rule are the only things a
	     code has going for it and neither survives on a client. ]]
	"RedeemCode", -- C->S (code: string)
	"CodeResult", -- {ok: boolean, reason: string, granted: string}
	--[[ The whole profile, once, when it has finished loading, and again after
	     anything changes it. One event rather than four because the shop and the
	     loadout screen both need all of it and a partial profile is a screen
	     that draws half a truth. ]]
	"ProfileSynced", -- {dollars, owned: {[id]: true}, loadouts: {...}, active: number, abilities, abilitySlots, goal: string, degraded, looks: {owned, worn}, badges: {[id]: true}, history: {...}}
	--[[ The client asking for that push. A profile can finish loading before the
	     client has finished booting, in which case the sync fired into a listener
	     that did not exist yet — so the client asks once when it is ready rather
	     than hoping it was listening. ]]
	"RequestProfile", -- C->S ()
	"SetLoadout", -- C->S {index: number, slots: {[slot]: weaponId}}
	"SetActiveLoadout", -- C->S (index: number)
	--[[ Renaming one. Owner-only text: the server sanitises the length and strips
	     control and BIDI characters, and it is never drawn to anybody but the
	     player who wrote it — see LoadoutConfig.sanitiseName, which says what
	     would have to happen first for that to change. ]]
	"SetLoadoutName", -- C->S {index: number, name: string}
	--[[ THE GUNSMITH (Economy/GunsmithService). What is asked for is an id or a whole build, never a price
	     and never a number of a gun: the server has its own copy of both. What somebody owns, the level
	     of each gun and what is on it come back in ProfileSynced, under `smith`. ]]
	"SmithBuy", -- C->S (id: string) a part, a paint or a charm of GunsmithConfig
	--[[ What this gun is to have on it from now on, all of it at once, sent a moment after the last
	     change on the bench. Read like a loadout: what does not fit or is not owned is left out, and
	     nothing is refused. It always goes into the profile; into the hands only outside a running
	     round, or while somebody sits at the bench inside one. ]]
	"SmithFit", -- C->S {weaponId: string, build: {parts: {[slot]: id}?, paint: id?, charm: id?}}
	--[[ The name somebody gives a gun. Other players read it, so Roblox filters it, on the server, and
	     again every time it is loaded: the raw text goes to nobody, not even back to who wrote it. ]]
	"SmithName", -- C->S {weaponId: string, text: string}
	"SmithAnswer", -- {id: string, ok: boolean, reason: string?, price: number?, weaponId: string?, text: string?} id is "Name" for a name
	-- A gun has reached a level, in a round or at its end: what that opened for it, and the Scrip it paid.
	"SmithLevel", -- {weaponId: string, level: number, xp: number, opened: {id}, scrip: number}
	-- The bench inside a round: somebody has sat down at it, or has to get up.
	"SmithBench", -- S->C {open: boolean, reason: string?}
	--[[ What a round paid, itemised, for the end-of-round screen. Sent once at
	     the end rather than accumulated on the client, because the client cannot
	     see the bonus arithmetic and should not be inventing it. ]]
	--[[ `night`, in both of these: what the round's difficulty was worth to this player on top of what the same round
	     pays on MEDIUM, and is in the sums beside it already: { hardness = a HardnessConfig id, extra = Dollars
	     (XP in ProgressionAwarded), scrip = Scrip }. `extra` is under 0 for a win on EASY, and 0 with a loss, on
	     MEDIUM and for whoever was dead or came too late. Absent in VERSUS and EVERY MAN FOR THEMSELVES. ]]
	--[[ `first` is what was for the first match of their life (EconomyConfig.FirstMatchPay), in the bonus already;
	     absent in every one after it. ]]
	"RoundPayout", -- {kills, bonus, waves, total, balance, night?, first?}

	-- ── Progression, quests and the pass ────────────────────────────────────
	--[[ Level, Scrip and the two worn rewards ride Attributes.Player, because
	     every OTHER player's screen wants them — see Shared/Net/Attributes. These
	     three carry what only the owner needs: today's quest counters, how far
	     the pass has been claimed, and what a round just paid. ]]
	"ProgressionSynced", -- {xp, level, into, cost, scrip, passTier, degraded, quests, weekly, login, day: number, week: number, lifetime: {[stat]: number}, favourite: {id: string, kills: number}?}
	--[[ The client asking for that push, for the same reason RequestProfile
	     exists: progression can finish loading before the client is listening.
	     Asked again when CAREER opens and when a day turns over, because what is
	     owed today changes at midnight UTC with nobody having done anything. ]]
	"RequestProgression", -- C->S ()
	--[[ One event per thing worth a toast: a level crossed, a quest finished, a
	     round's XP totalled. Sent rather than derived from the sync, because
	     "your level changed" and "here is your level" are different messages and
	     a client cannot tell a level-up from a fresh join by comparing numbers. ]]
	"ProgressionAwarded", -- {kind: "Round"|"Pass"|"Login", ...}; a Round carries xp, scrip, levels, level, quests: {id}, weekly: {id}, bonuses: {{id, xp}}, night?, a Login carries drop: {dollars, scrip}
	--[[ Buys the NEXT pass tier. Carries no tier number on purpose — the track is
	     sequential and a tier that crosses the wire is a tier somebody sets to
	     20. See ProfileService.claimNextPassTier. ]]
	"ClaimPassTier", -- C->S ()
	--[[ Claims today's login-streak reward. Carries nothing at all, for a
	     stronger version of ClaimPassTier's reason: a day number that crossed
	     the wire is a day number somebody sets to tomorrow, forever. The server
	     reads its own clock and ProfileService:claimLogin decides in one
	     unyielding call whether there was anything owed. ]]
	"ClaimDailyLogin", -- C->S ()
	"SetWornReward", -- C->S (kind: "Callsign"|"Accent", id: string)

	-- ── Name cards, name colors and badges (Config/LookConfig, Config/BadgeConfig) ──────
	--[[ Buys a card or a color for Scrip. The answer is PurchaseResult with its id, and what is owned from then on
	     comes in ProfileSynced, under `looks`. ]]
	"BuyLook", -- C->S (id: string)
	--[[ Puts one on, or takes it off with "". `kind` is one of LookConfig.Kinds, or "Badges" with up to
	     BadgeConfig.Worn ids and commas between them. Everybody sees it by the attributes. ]]
	"WearLook", -- C->S (kind: string, id: string)
	--[[ THE LONG NIGHT (Config/SeasonConfig). A client says which lamp it presses and no more: whether it is lit, what
	     lies there and what it costs is the server's to know. Where the street stands comes in ProgressionSynced, as
	     `season` = {id, watts, taken, bought, endsAt} (taken and bought: a bit for every lamp) and `sheets` =
	     {[map]: {[stamp]: true}}; what a round lit, in ProgressionAwarded, as `season` = {watts, before, after,
	     lines: {{id, watts}}, stamps: {id}, dare: boolean}. ]]
	"TakeGift", -- C->S (lamp: number)
	"BuyGift", -- C->S (lamp: number)
	"GiftTaken", -- S->C {lamp: number, more: boolean, ok: boolean, reason: string?, gift: {kind, id?, amount?}?}
	--[[ How a round was, and TELL SPACECASE201 (Config/FeedbackConfig). `from` is "Round" or "Menu". The page is
	     answered to an owner of the game and to nobody else. ]]
	"SendFeedback", -- C->S {face: number?, text: string?, from: string, phone: boolean?}
	"FeedbackAnswer", -- S->C {ok: boolean, reason: string?, what: "Face" | "Text"}
	"AskFeedback", -- C->S (daysBack: number)
	"FeedbackPage", -- S->C {back: number, day: string, faces: {number}, by: {{mode, map, faces: {number}}}, notes: {{face?, text, mode, map, difficulty?, wave, won, first, phone, version}}, first: {number}, phone: {number}, told: number, missing: number, studio: boolean, failed: true?}
	"BadgeEarned", -- S->C {ids: {string}, before: boolean} — before: done before there were badges, all in one

	-- ── Global leaderboards ─────────────────────────────────────────────────
	--[[ Asks for one board's top page. The id is the only argument and an
	     unknown one is answered with silence rather than an error — a client
	     built against a board that has since been renamed should draw nothing,
	     not throw. ]]
	"RequestLeaderboard", -- C->S (boardId: string)
	--[[ One board's page, plus this player's own number on it. Sent to EVERY
	     client in the server when a fetch lands rather than only to whoever
	     asked, because a fetch is a shared resource and everyone waiting on it
	     wants the answer. See LeaderboardService. ]]
	"LeaderboardPage", -- {board, rows: {{rank, userId, name, value}}, ok, reason, me}

	-- ── Settings, from one visit to the next ────────────────────────────────
	--[[ The settings screen's choices, which are the client's own; the server only
	     keeps them (Economy/SettingsStore). Asked for once, as the profile is and
	     for the same reason, and answered when the store has answered — which may
	     be late, or never. A SaveSettings is every choice that is not the default,
	     not one change of them: a key that is missing was never chosen. ]]
	"RequestSettings", -- C->S ()
	"SettingsLoaded", -- {[settingKey]: value}
	"SaveSettings", -- C->S {[settingKey]: value}

	-- ── REMOVE and BAN ──────────────────────────────────────────────────────
	--[[ An owner of the game acts, and is answered (Security/BouncerService, Config/BouncerConfig). Whoever else sends
	     one hears nothing, and no other client is ever sent one. `id` is a UserId. A `notes` is what the Watchbook says:
	     {{kind: string, count: number, worst: number}}. `ends` is seconds of universal time, or -1 for good. ]]
	"BouncerAct", -- C->S {what: "Look" | "Away" | "Page" | "Find" | "Remove" | "Ban" | "Back", id: number?, span: string?, name: string?}
	"BouncerNews", -- S->C {kind: "Here", list: {{id, notes}}} | {kind: "Page", left: {{id, name, display, ago, out, notes}}, bans: {{id, name?, display?, at, ends}}?, failed, studio: boolean} | {kind: "Done", what, id, ok: boolean, line: string} | {kind: "Found", line: string?, id?, name?, display?, here?, ends?}

	-- ── Abilities ───────────────────────────────────────────────────────────
	--[[ Permanent unlocks, equipped before a match and activated during one.
	     What is EQUIPPED and how long each slot has left ride Attributes.Player,
	     because the HUD reads them every frame and a teammate's are worth
	     knowing — see Shared/Net/Attributes. These carry what an attribute
	     cannot: the ask, the answer, and what everybody's screen should draw. ]]
	"PurchaseAbility", -- C->S (id: string)
	--[[ What is OWNED rides ProfileSynced, which every screen that cares already
	     listens to — see ProfileService:sync. A second "here is your profile, the
	     ability half" event would be a second thing that can arrive out of order
	     with the first. ]]
	"SetAbilitySlot", -- C->S {slot: number, id: string}  ("" clears the slot)
	--[[ The request carries a slot and, for the two abilities that need one, a
	     target point. The server re-validates the point against range and line
	     of sight: a position that crossed the wire is a position somebody chose. ]]
	"RequestAbility", -- C->S {slot: number, target: Vector3?}
	"AbilityResult", -- {slot, id, ok: boolean, reason: string}
	--[[
		Driving a turret you are sitting in. Sent at a fixed low rate while seated
		and never otherwise.

		A stream, which the rule at the top of this file says attributes are for —
		and it cannot be one. An attribute a CLIENT writes does not replicate to
		the server, so an aim the player is choosing has no other way across. It
		is the same shape as FireWeapon: intent, with where it was aimed,
		re-validated on arrival.

		A POINT rather than a direction, and that is the difference between the
		turret shooting where you are looking and nearly where you are looking.
		The camera sits behind and above the player, who sits behind the gun; a
		direction taken from one and applied at the other misses by the offset
		between them, which is nothing at seventy studs and most of a body at
		five — where a manned turret does most of its work. A point has no such
		error: the client resolves what it is looking AT and the server aims the
		barrel at that.

		`firing` is a HELD flag rather than a shot: the server owns the turret's
		rate of fire entirely, so a client sending this sixty times a second gets
		exactly the same number of bullets as one sending it fifteen.
	]]
	"TurretInput", -- C->S {point: Vector3, firing: boolean}
	--[[
		The walrus breathing, and the same shape as TurretInput above for the same
		reason.

		`firing` is a HELD flag rather than a shot: the server owns the flame's
		tick rate and its cone, so this says "the trigger is down and I am facing
		there" at a fixed low rate and nothing more. A client that stops sending
		stops breathing, which is also what happens if it disconnects mid-breath.

		There is no ability id in it. A player is a walrus or they are not, and
		the server knows which — a payload that named the ability would be a
		payload a client could use to breathe fire without having become one.
	]]
	"WalrusInput", -- C->S {aim: Vector3, firing: boolean}
	--[[ Broadcast so every client can draw the effect. Nothing here is
	     authoritative: the damage, the healing and the spawning have already
	     happened on the server by the time this goes out. ]]
	"AbilityEvent", -- {kind: string, id: string, player: Player?, position: Vector3?, ...}

	--[[
		A weapon just gained an enchantment, or lost one.

		To the owner only, and purely so the client can say so — the state itself
		rides the loadout attributes, which every client already reads and which a
		late joiner gets for free. This is the TOAST, not the truth: dropping it
		costs a line of text and nothing else.

		`enchantId` is "" when the enchantment went away, which happens when the
		weapon it was on did — an enchantment belongs to the gun, not to the
		player, and swapping the gun out spends it.
	]]
	"EnchantApplied", -- S->C {slot: string, weaponId: string, enchantId: string}

	-- ── Maps, crates and the map vote ───────────────────────────────────────
	"MapVoteStarted", -- {options: {{id, displayName, blurb, image?}}, endsAt: number}
	"CastMapVote", -- C->S (mapId: string)
	"MapVoteUpdated", -- {tally: {[string]: number}, voters: number}
	"MapVoteResult", -- {winner: string, tally: {[string]: number}}
	--[[ How hard the round is to be (Config/HardnessConfig), asked once the map is known. The whole state every
	     time: `winner` is nil while it is open, `votes` says who wants what, by UserId, `voters` how many are asked,
	     and `alone` that there is nobody else to wait for. Closed with no winner: the round that comes has none
	     of this (the lobby was flipped to another mode). ]]
	"DifficultyVoteState", -- S->C {open: boolean, endsAt: number, votes: {{userId: number, id: string}}, voters: number, alone: boolean, winner: string?}
	"CastDifficultyVote", -- C->S (id: string)
	"MapLoading", -- {mapId: string, phase: string}  "Unload" | "Load" | "Ready"
	--[[
		"I can see this map."

		MapLoading's own "Ready" is the SERVER'S ready — it fires the instant the
		clone is parented, and a map is a large model that then has to reach four
		clients over the wire. This is the other half, and the half that matters:
		a client says the map exists in ITS Workspace, and only then is it safe to
		put that player's body on it.

		Carries the id so a slow acknowledgement for the map before last cannot be
		mistaken for one about the map now. See SurvivorService's hold.
	]]
	"MapReady", -- C->S (mapId: string, report: table?) — report only when Handshake.Trace
	-- `shared` is who else got some of it, by UserId as a string, and how many rounds.
	"AmmoCrateUsed", -- {player, crate: Instance, index, respawnAt: number, given: number, shared: {[string]: number}}

	-- ── Requisitions ────────────────────────────────────────────────────────
	--[[ One player pays Scrip, the whole team gets it for the round. The state
	     itself rides Attributes.Game.Req* on Workspace, which replicates to
	     everybody — see the header of Shared/Net/Attributes. These two carry
	     what an attribute cannot: the ask, and who paid for it. ]]
	"RequestRequisition", -- C->S (id: string)
	--[[ Broadcast, not a reply. A refusal goes only to the asker, but a PURCHASE
	     goes to the whole server: somebody just spent their own currency on the
	     rest of the team and the team should see who. ]]
	"RequisitionResult", -- {id, ok: boolean, reason: string, buyer: string?, cost: number?}

	-- ── The pre-round ready gate ────────────────────────────────────────────
	--[[ Wave 1 waits on the team. This is the only thing the client sends about
	     it; who is ready and whether the round is still holding ride
	     Attributes.Player.Ready and Attributes.Game.Ready*, because four clients
	     all need to see the same answer and an attribute replicates to all of
	     them for the price of one write. ]]
	"SetReady", -- C->S (ready: boolean)

	-- ── Leaving a match in progress ─────────────────────────────────────────
	--[[ Drops the sender out of the running round and back into the lobby, where
	     they can pick a mode or wait for the next one. It does NOT leave the
	     server: that is what the Roblox menu is for, and the mode entries on the
	     main menu are how a player moves servers here. ]]
	"LeaveMatch", -- C->S ()
	--[[ The server sending everybody home. Fired once, after the result screen
	     has had its time, when a run ended in a way there is no continuing from —
	     a team wipe. The client half is the same one the pause menu's RETURN TO
	     MAIN MENU uses, so there is one way back to the menu rather than two. ]]
	"ReturnToMenu", -- S->C {reason: string}

	-- ── Pausing, and only when there is nobody to pause on ──────────────────
	--[[ Asks the server to stop the round. It is granted only when the sender is
	     ALONE in the server, or with nobody but people whose game is still
	     loading, because a pause is a thing you do to a world and three other
	     people are also in this one — see PauseService.

	     No reply remote. The answer is Attributes.Game.Paused, which every client
	     has to see anyway: the requester learns whether it was granted by
	     watching the same attribute as everybody else, and a refusal is simply
	     the attribute not changing. One authority, one signal, nothing to keep in
	     step. ]]
	"SetPause", -- C->S (paused: boolean)

	-- ── Random events ───────────────────────────────────────────────────────
	--[[ The banner and its sound, once, at the moment an event starts: a siren,
	     or for the bonus the sound a new objective makes. A remote rather than an
	     attribute because it is a MOMENT: an attribute would fire its listener
	     again for anybody who joined mid-event and hand them a siren for something
	     that started two minutes ago. The event STATE rides Attributes.Game.Event*,
	     which a joiner reads, and which the bonus's counter is drawn from. ]]
	"RandomEvent", -- S->C {id: string, name: string, endsAt: number, siren: boolean?} (false: it has a warning of its own)

	-- ── The vault puzzle ────────────────────────────────────────────────────
	--[[ The optional side objective. The code the player typed goes up, one
	     answer comes back to them alone, and the door opening is announced to
	     everybody — somebody found the badge and somebody else found the sign,
	     and the lock letting go is the moment that was for.

	     The generated values, the order and the answer are on the SERVER only
	     and appear in none of these payloads. What the client knows about this
	     puzzle is what is printed on four props. ]]
	"CollectClue", -- C->S (clue: Instance)
	"ClueResult", -- S->asker {ok, order, found, total, text?, headline?, reason?}
	"ClueFound", -- S->all {player, order, found, total, prompt}
	--[[ Every paper the team has read this round, oldest first, whole each time: on
	     every change, and to whoever joins. An empty list is none. There is no
	     message the other way: a client cannot ask for a paper, so it has exactly
	     what somebody stood in front of (NotesService). ]]
	"NotesKept", -- S->C {notes: {{key, headline, text, font, ink?, by, name, place?}}}
	"ClaimStockpile", -- C->S (stockpile: Instance)
	"StockpileClaimed", -- S->all {player: Player, dollars: number}
	"SubmitVaultCode", -- C->S {code: string}
	"VaultCodeResult", -- S->asker {ok: boolean, reason: string, retryAt: number}
	--[[ Named for the vault and now carrying both rooms — Clinton's door and
	     Zombieville's loot-room gate fire the same event with a different `line`,
	     because "the room somebody just opened is at this position and here is
	     what to say about it" is one fact whichever room it was. Kept under the
	     old name rather than renamed: a manifest row is a wire protocol, and
	     renaming one to read better is a rename with no behaviour in it. ]]
	"VaultOpened", -- S->all {player: Player, position: Vector3?, line: string?}

	-- ── The generator puzzle ────────────────────────────────────────────────
	--[[
		Zombieville's side objective: five machines, powered in numerical order,
		each guarded by one of five mini-puzzles dealt fresh every round.

		Three of these four are one player's conversation with one machine.
		`GeneratorPowered` is the fourth and it goes to everybody, because five
		generators across a map is a job four people split up to do and the
		counter moving is the only way the other three learn it.

		── WHAT IS IN THE PAYLOAD, AND WHAT IS NOT ─────────────────────────────
		`GeneratorPanel` carries the DRAWABLE half of a challenge and nothing
		else: the wire colours, the breaker ratings, the target voltage. It has
		to — the player solves it by looking at it, so anything they can see is
		by definition on their machine.

		What never goes down is the SOLUTION: the order, the sum, the pairing.
		Those stay in the generator module on the server, the submission comes
		back up, and the server is the only thing that decides. A crafted client
		can work the answer out of what it was drawn — that is what a puzzle IS —
		and it still cannot make the server accept a wrong one, cannot power a
		generator out of turn, and cannot open the gate without walking to five
		machines. The exploit available here is skipping a mini-game in your own
		team's round, and that is a price worth paying for a puzzle a player can
		actually see.
	]]
	"OpenGenerator", -- C->S (generator: Instance)
	"GeneratorPanel", -- S->asker {ok, generator?, order, powered, total, kind?, challenge?, reason?}
	"SubmitGenerator", -- C->S {generator: Instance, answer: {number}}
	"GeneratorResult", -- S->asker {ok, order, powered, total, reason?, challenge?}
	"GeneratorPowered", -- S->all {player, order, powered, total}

	-- ── The Backrooms fuse hunt ─────────────────────────────────────────────
	--[[
		Four breaker boxes thrown in an order this round invented, and four
		objects in the maze that between them say what that order is.

		Thinner than the generators' four, and the difference is the whole shape
		of the puzzle. A generator hands back a mini-game to draw, so a panel of
		wire colours has to come down the wire. A fuse box is thrown or it is
		not — there is nothing to draw, so nothing is sent but the answer to
		"did that do anything", and the thinking happened in front of four
		documents somewhere else in the maze.

		── WHAT IS NEVER IN A PAYLOAD ──────────────────────────────────────────
		The sequence. Not the whole of it, not the next box in it, and not in a
		refusal — see PuzzleConfig.wrongFuse, which is careful about this in a
		way the generators' refusal never had to be, because THAT order is
		painted on the side of five machines and this one is the secret the
		puzzle is made of. A client that pressed every box in the map learns the
		order the same way an honest team does: by walking to all of them.

		`UseDoorway` is the other half of the reward and is not a puzzle remote
		at all. The Backrooms loot room is somewhere else in the model rather
		than behind its door, so the two doors that get a player in and back out
		move them — the only teleport inside a map in this game. The server
		checks the door is armed and that the player is standing at it; where
		they land is a part in the map and never a position from a client.
	]]
	"PullFuse", -- C->S (fuse: Instance)
	"FuseResult", -- S->asker {ok, order, thrown, total, reason?, retryAt}
	"FusePowered", -- S->all {player, order, thrown, total}
	"UseDoorway", -- C->S (door: Instance)

	-- ── The Crossroads beacons ──────────────────────────────────────────────
	--[[
		Four fires, and a room that opens when the last of them is lit.

		Thinner even than the fuses' three, because there is nothing to know.
		No code, no order, no clue: a beacon is lit or it is not. What goes up is
		which beacon was pressed; what comes back is whether it took.

		`BeaconLit` goes to everybody: the team is spread over four corners, and
		the count moving is how three of them know what the fourth has done. That
		it BURNS is on the prop itself as an attribute, so a fire is legible from
		across the field and to anybody who joined thirty seconds ago.
	]]
	"LightBeacon", -- C->S (beacon: Instance)
	"BeaconResult", -- S->asker {ok, order, lit, total, reason?}
	"BeaconLit", -- S->all {player, order, lit, total}

	-- ── Joining a server whose round has already started ────────────────────
	--[[
		A player who presses PLAY while a wave is running does not interrupt it.
		They watch instead, which is what SPECTATING already means to every other
		system, so the server tells them why rather than changing what they are.
		`dropIn` says they join the team in this round, at its next breather (or
		as the next wave of Campaign's finale starts). Without it they only watch.

		`FindAnotherServer` is the one way out that is not waiting. It is a
		Roblox matchmaking teleport, and Roblox does not promise a DIFFERENT
		instance — which is why the button says "find another server" rather than
		"join another round", and why the server answers with a failure the
		client can show rather than leaving somebody staring at a dead button.
	]]
	"RoundInProgress", -- S->asker {wave: number, mode: string, dropIn: true?, private: true?}
	"FindAnotherServer", -- C->S ()
	"TeleportFailed", -- S->asker {reason: string}

	-- ── Campaign ─────────────────────────────────────────────────────────────
	--[[ The moments of a Campaign round, for the card's stamps. The STATE is all
	     attributes (Attributes.Game.Campaign*, and each tower model's own), so a
	     player who joins late reads it for free; this only says what just
	     happened. ]]
	"CampaignBeat", -- S->all {kind, index?, position?, name?, seconds?}
	--[[ This screen has gone black for the escape: sent once, the moment
	     FL_CampaignState turns to the cutscene on a screen in the round, so
	     the server clears the horde and brings the dead back under every
	     screen's black (Campaign/Cutscene waits for it, BlackWait at most). ]]
	"CampaignBlack", -- C->S ()
	--[[ The light towers' puzzles (Campaign/TowerPuzzles): one act for each
	     press on a tagged prop, which is one of take (the fuse, a can or the
	     key), read (the note or the tag), fit (the fuse or the key), code,
	     open (the fuse's wires once it is in, the switches or a panel), and
	     connect, switches and panel (their answers). Pouring a can in is no act
	     of these: it is held, like any other hold (BeginInteract). leave is no
	     press: a player closing the fuse's board hands back how its tiles
	     stand. A malformed act, an unknown
	     target, an act its prop does not take (before the solve) or a second
	     act inside the packet floor gets no answer at all, and nor does a
	     leave, or a press that crossed a change on the wire: the carrier's
	     own second take, a take on an old fuse while nobody carries it
	     (dropped or sent home since), or a take, read or fit after the solve.
	     A take while somebody else carries it is told so, and a code,
	     open, connect, switches or panel press after the solve is told
	     ALREADY DONE. The answer goes to the asker alone, and fit's and
	     open's carry the board to draw; a refused take, fit or open (out of
	     reach) is also said as a Notice.
	     connect's and leave's answer is the quarter turns each tile stands
	     at, row by row, and last how many turns it took.
	     The code, the switch order and a panel's solution are never in
	     either payload: what a client learns is what the note and the tag
	     print. retryAt is absolute server time. ]]
	"TowerPuzzleAct", -- C->S {target: Instance, act: string, code: string?, answer: {number}?}
	"TowerPuzzleResult", -- S->asker {ok, act, index, reason?, retryAt?, kind?, challenge?, title?}
}

-- Every RemoteFunction. Keep this list SHORT: remote functions block and can be
-- exploited to yield the server. Use them only for initial state handshakes.
local FUNCTIONS: { string } = {
	"RequestInitialState", -- () -> {roundState, survivors, objective, config}
}

--[[ Cosmetic, per-bullet, and many of them: built as UnreliableRemoteEvents.
     A dropped tracer costs nothing, but on the reliable ordered channel a
     firefight's worth of them queued ahead of everything else the server sent,
     round state included. Same API either side, so callers do not change. ]]
local UNRELIABLE = table.freeze({
	WeaponFired = true,
	ImpactEffect = true,
	TracerEffect = true,
	WorldSound = true,
})

local Remotes = {}
Remotes.Event = {} :: { [string]: RemoteEvent }
Remotes.Function = {} :: { [string]: RemoteFunction }

local function buildOnServer(): Folder
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	assert(folder, "unreachable")

	for _, name in EVENTS do
		local existing = folder:FindFirstChild(name)
		if not existing then
			local remote = Instance.new(if UNRELIABLE[name] then "UnreliableRemoteEvent" else "RemoteEvent")
			remote.Name = name
			remote.Parent = folder
			existing = remote
		end
		Remotes.Event[name] = existing :: RemoteEvent
	end

	for _, name in FUNCTIONS do
		local existing = folder:FindFirstChild(name)
		if not existing then
			local remote = Instance.new("RemoteFunction")
			remote.Name = name
			remote.Parent = folder
			existing = remote
		end
		Remotes.Function[name] = existing :: RemoteFunction
	end

	return folder :: Folder
end

local function buildOnClient()
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, WAIT_TIMEOUT)
	if not folder then
		error(
			string.format(
				"[Remotes] ReplicatedStorage.%s never replicated after %ds. "
					.. "The server bootstrap (ServerScriptService.Server) did not run.",
				FOLDER_NAME,
				WAIT_TIMEOUT
			)
		)
	end

	for _, name in EVENTS do
		local remote = folder:WaitForChild(name, WAIT_TIMEOUT)
		if not remote then
			error(
				string.format("[Remotes] missing RemoteEvent %q — client/server manifests disagree", name)
			)
		end
		Remotes.Event[name] = remote :: RemoteEvent
	end

	for _, name in FUNCTIONS do
		local remote = folder:WaitForChild(name, WAIT_TIMEOUT)
		if not remote then
			error(string.format("[Remotes] missing RemoteFunction %q — manifests disagree", name))
		end
		Remotes.Function[name] = remote :: RemoteFunction
	end
end

if IS_SERVER then
	buildOnServer()
else
	buildOnClient()
end

--[[
	Fires an event at every client except one. Used constantly by the combat code:
	the shooter already played their own muzzle flash locally, so re-sending it to
	them would double up the effect and feel mushy.
]]
function Remotes.fireAllExcept(eventName: string, exclude: Player, ...: any)
	assert(IS_SERVER, "Remotes.fireAllExcept is server-only")
	local remote = Remotes.Event[eventName]
	assert(remote, string.format("unknown remote event %q", eventName))
	for _, player in game:GetService("Players"):GetPlayers() do
		if player ~= exclude then
			remote:FireClient(player, ...)
		end
	end
end

--[[
	Fires an event at every client whose character is within `radius` of a point.
	Gore, impacts and tracers use this so a firefight across the map does not cost
	every client bandwidth and particle budget for effects they cannot see.
]]
--[[ Someone only watching has a camera somewhere else entirely: a mid-round
     join with no character, or a dead survivor following a teammate. Measuring
     from their body sent them no tracers, impacts or gore for the rest of the
     round, so they get everything and their client's own view cull decides. ]]
local function isWatching(player: Player): boolean
	return WATCHING[player:GetAttribute(Attributes.Player.State)] == true
		and player:GetAttribute(Attributes.Player.LeftMatch) ~= true
end

--[[ The same rule for whoever else has to ask who can see or hear something:
     AudioService, which had the same mistake. ]]
Remotes.isWatching = isWatching

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function Remotes.fireInRange(eventName: string, position: Vector3, radius: number, ...: any)
	assert(IS_SERVER, "Remotes.fireInRange is server-only")
	local remote = Remotes.Event[eventName]
	assert(remote, string.format("unknown remote event %q", eventName))
	local radiusSquared = radius * radius
	for _, player in game:GetService("Players"):GetPlayers() do
		local root = rootOf(player)
		local offset = root and root.Position - position
		if isWatching(player) or (offset and offset:Dot(offset) <= radiusSquared) then
			remote:FireClient(player, ...)
		end
	end
end

--[[ As fireInRange, but measured to the nearest point of a segment. A tracer
     from a long rifle reaches ~1400 studs, and ranging it from its midpoint
     left the shooter's own teammates, standing at one end, out of range. ]]
function Remotes.fireNearSegment(eventName: string, a: Vector3, b: Vector3, radius: number, ...: any)
	assert(IS_SERVER, "Remotes.fireNearSegment is server-only")
	local remote = Remotes.Event[eventName]
	assert(remote, string.format("unknown remote event %q", eventName))
	local radiusSquared = radius * radius
	local ab = b - a
	local lengthSquared = ab:Dot(ab)
	for _, player in game:GetService("Players"):GetPlayers() do
		local send = isWatching(player)
		if not send then
			local root = rootOf(player)
			if root then
				local t = if lengthSquared > 0
					then math.clamp((root.Position - a):Dot(ab) / lengthSquared, 0, 1)
					else 0
				local offset = root.Position - (a + ab * t)
				send = offset:Dot(offset) <= radiusSquared
			end
		end
		if send then
			remote:FireClient(player, ...)
		end
	end
end

return Remotes
