--!nonstrict
--[[
	WeaponController — the fire loop, and every millisecond of latency it hides.

	The server decides what was hit. This file decides what the trigger FEELS
	like, and it does not wait for permission to do that: the frame the mouse
	goes down, the muzzle flashes, the tracer draws, the camera kicks, the shell
	ejects and the ammo counter drops. The packet leaves afterwards. A gun that
	waits a round trip before it reacts is a gun nobody wants to hold, no matter
	how correct its damage is.

	── WHAT MAY BE PREDICTED, AND WHAT MAY NOT ─────────────────────────────────
	Predicted here: muzzle flash, tracer, recoil, shake, fire sound, the ammo
	count, the reload clock, and which gun is in hand (slotInHand). Every one of
	those is presentation the server will agree with or quietly correct.

	And where a pellet met a body or a wall on this screen: the puff, the thud and the
	jolt are Effects/HitFeel's, told of every shot in the frame of it. They say that
	something was in the way, which this screen saw, and nothing about what it did.

	Never predicted: a hit marker, a damage number, a kill, a state change. Those arrive
	as HitConfirmed / GoreEvent and belong to the controllers that own them. A
	predicted hitmarker that the server disagrees with is worse than no hitmarker
	at all, because it teaches the player to trust something that lies.

	── THE SHARED CONE ─────────────────────────────────────────────────────────
	Read Shared/Util/ShotPattern.lua's header, then BallisticsService's. One
	integer seed goes out with the shot; both machines feed it to Random.new()
	and get the same pellet directions. That is the only reason the tracers drawn
	here land where the server's pellets resolved.

	The seed is half the contract. The other half is the CONE ANGLE, which is not
	sent — the server recomputes it. So the bloom model below is a deliberate,
	line-for-line mirror of BallisticsService's:

	    base   = isAiming and spreadAim or spreadHip
	    base  += spreadMoving          while actually moving, but not in a slide
	    cone   = min(base + bloom, max(spreadMax, base))
	    cone  *= CrouchSpreadMultiplier while crouched, or in a slide
	    bloom += bloomPerShot          after the shot
	    bloom -= bloomRecovery * dt    continuously

	If those two drift apart, the same seed produces different directions and the
	whole deterministic-pattern guarantee is worth nothing. Change one, change
	both. It is also what CrosshairController reads, so the gap between the ticks
	is the literal cone the shot will use.

	── EVERY PRESS COUNTS ──────────────────────────────────────────────────────
	A trigger pulled a moment before the weapon can answer it is kept, and the
	weapon answers the moment it can. How long depends on what it waits for:

	    the gun is coming up          0.6 s
	    the magazine is going in      0.35 s, or the time of one shell
	    a blade is coming back        0.2 s
	    between two shots             0.14 s
	    and any of them for as long as the finger stays down

	One press is one shot at the most, and only from the weapon it was made for. It is
	forgotten by everything that means the player has moved on: another weapon or
	item (and back again), going down, a turret, a screen, a medkit, a throw, a
	reload, the end of the round. Launchers and the classic Tools keep nothing: a
	rocket goes when somebody pulls the trigger and at no other time. See keepPress.

	The last round tapped away starts the reload by itself, as a held trigger always did.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	One Heartbeat connection drives held-auto fire, the reload clock and ammo
	reconciliation for the whole controller. Bloom is not stepped per frame at
	all: it is a closed-form decay evaluated when someone asks. Predicted tracers
	are capped at the same three the server replicates. Every pellet, drawn or
	not, is cast once more to tell the server who it met on this screen
	(`sightings`).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GunBuild = require(Shared.Util.GunBuild)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RequisitionConfig = require(Shared.Config.RequisitionConfig)
local RigUtil = require(Shared.Util.RigUtil)
local Rivals = require(Shared.Util.Rivals)
local ShotPattern = require(Shared.Util.ShotPattern)
local ShotSound = require(Shared.Util.ShotSound)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local SoundCut = require(script.Parent.Parent.Audio.SoundCut)
local HitFeel = require(script.Parent.Parent.Effects.HitFeel)

local LA = Attributes.Loadout
local PA = Attributes.Player
local STATE = Enums.SurvivorState

--[[ Reload timings, with the FIELD DRILL requisition applied if the team bought
     one. These are the client's PREDICTION of a clock the server also runs —
     see the matching pair in InventoryService — so both sides read the multiplier
     from RequisitionConfig rather than each deciding what a drill is worth. Get
     that wrong and the magazine appears at a different moment on each machine,
     which the player experiences as a shot the server refused after the reload
     visibly finished. ]]
local function reloadTimeFor(definition: any): number
	return definition.reloadTime * RequisitionConfig.reloadScale(Workspace)
end

local function shellTimeFor(definition: any): number
	return definition.reloadPerShell * RequisitionConfig.reloadScale(Workspace)
end

--[[ Mirrors BallisticsService's own movement test exactly, including the
     velocity fallback for a survivor who is being carried or shoved. ]]
local MOVE_INTENT_EPSILON = 0.1
local MOVING_SPEED_SQUARED = 9

--[[ The server draws three tracers per trigger pull and no more, because ten
     from one shotgun read as one cone of light anyway. Index 1 is ShotPattern's
     guaranteed centre pellet, so the shot always draws where the crosshair was. ]]
local MAX_PREDICTED_TRACERS = 3

--[[ How long the server may take to answer before what was predicted here is looked
     at again. A reload it has not confirmed by then is dropped. ]]
local RECONCILE_GRACE = 0.4

--[[ The grace, stretched for a slow connection. The server's IsReloading and
     ammo arrive a round trip after the request, and a fixed 0.4 s cancelled
     every reload for anyone whose ping was above about 350 ms. ]]
local function reconcileGrace(): number
	local ok, ping = pcall(function()
		return (Players.LocalPlayer :: any):GetNetworkPing()
	end)
	local rtt = if ok and typeof(ping) == "number" then ping else 0
	return math.max(RECONCILE_GRACE, rtt * 2 + 0.1)
end

--[[ When the pump happens, from WeaponConfig so the character animation on the
     server fires at the same instant this does. See WeaponConfig.PumpPoint. ]]
local PUMP_POINT = WeaponConfig.PumpPoint

-- An empty trigger held down clicks at a readable rate rather than at the
-- weapon's rpm. Sixteen dry clicks a second is noise; three is a message.
local DRY_FIRE_INTERVAL = 0.3

--[[ HOLD TO RELOAD, for a player who has it on: how long the button has to be
     down before the reload starts, and how long the HUD says HOLD TO RELOAD
     after one that was let go too soon. Once started the reload runs by itself;
     a hold that had to last through it would pin a thumb for up to five
     seconds. An empty trigger still reloads at once, whatever this is set to. ]]
local RELOAD_HOLD = 0.3
local RELOAD_HINT = 1.2

-- The most a late frame may be made up for between two shots, in seconds: one
-- frame at ten a second. At half that, a tablet down at fifteen in a big horde
-- fired its automatics at half to nine tenths of their rate.
local LATE_FRAME = 0.1
--[[ How long a press is kept that comes too soon, by what it has to wait for: see EVERY
     PRESS COUNTS in the header. Without it the press was lost, and a finger that is a tenth
     of a second ahead of a pump gun pulls the trigger and nothing happens. Longer, and a
     gun would go off that nobody means to fire any more. A swap is the longest, because
     whoever swaps and clicks at once means the new gun and nothing else. ]]
local CLICK_KEPT = 0.14
local DRAW_KEPT = 0.6
local RELOAD_KEPT = 0.35
local SWING_KEPT = 0.2

--[[ How long after a gun could fire again the last round of a tapped shot turns into a
     reload. The shot has been seen to end by then, and the server has had it. ]]
local REFILL_AFTER = 0.1

--[[ Recoil is a learnable pattern only if the shot index climbs through a
     burst. Releasing the trigger for this long starts the pattern over, which
     is what makes tapping genuinely more accurate than holding. ]]
local BURST_RESET = 0.35

--[[ A small ring of Sound instances rather than one per shot: at the Vector's
     1100rpm a fresh Instance per round is eighteen allocations a second and
     eighteen more for the GC, for audio that is 60ms long. ]]
local SOUND_POOL_SIZE = 8

--[[ Never two shells at once: each one going in ends the one before it, over HUSH and not with
     a snap. One that comes sooner than SHELL_APART went in with the last, in a frame that took
     long enough for several, and the two are one sound. ]]
local HUSH = table.freeze({ length = 0.06, fadeOut = 0.06 })
local SHELL_APART = 0.1
--[[ And one beginning of a reload. The server may be late with its answer, or say no, and the
     trigger that is still held asks again and again: asked again this soon, it is the same one. ]]
local BEGUN_AGAIN = 1.2

-- How long a predicted tracer stays remembered, for ImpactController to
-- recognise the server's echo of a shot we already drew. One round trip plus
-- slack; anything older cannot be an echo of ours.
local ECHO_MEMORY = 0.6
local ECHO_SLOTS = 12
local ECHO_TOLERANCE = 4 -- studs of slack between our origin and the server's

--[[ States in which no trigger does anything. Mirrors BallisticsService's list:
     incapacitated is absent because a downed survivor still has the pistol. ]]
local CANNOT_FIRE: { [string]: boolean } = {
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Pinned] = true,
}

local WeaponController = {}

WeaponController.weaponChanged = Signal.new() -- (weaponId, definition?)
WeaponController.ammoChanged = Signal.new() -- (ammo, reserve)

local player = Players.LocalPlayer
-- FireWeapon packets sent this session; see the shot seed in ShotPattern.
local shotsSent = 0
local trove = Trove.new()

local state = {
	weaponId = nil :: string?,
	-- Its numbers, with what is on it worked in; and what that is, as a line, and what it is called.
	definition = nil :: any,
	text = "",
	tag = "",
	slot = Enums.Slot.Secondary,

	ammo = 0,
	reserve = 0,

	--[[ What the server last said about the gun in hand, believed or not, and how
	     many rounds have been fired here that its count does not show yet. This is
	     how a refill is known when it comes, and what is left of it by then: see
	     refreshLoadout. ]]
	serverAmmo = 0,
	serverReserve = 0,
	serverReloading = false,
	unseenShots = 0,

	bloom = 0,
	bloomAt = 0,
	bloomWeaponId = nil :: string?,

	aiming = false,
	sentAiming = false,
	firing = false,
	nextFireAt = 0,
	-- When the gun in hand is up.
	readyAt = 0,
	--[[ A press that came before the weapon was ready for it, the weapon it was for, and how
	     long it stands. 0 for none. See keepPress. ]]
	clickAt = 0,
	clickFor = nil :: any,
	clickKept = 0,
	-- When the last round, tapped away, becomes a reload, or 0.
	refillAt = 0,
	lastPredictAt = 0,
	burstIndex = 0,
	nextDryAt = 0,
	pumpAt = 0,
	nextShoveAt = 0,
	-- Until when the last bomb thrown is still on its way out of the slot. See onThrow.
	nextThrowAt = 0,
	lastShoveAt = -math.huge,
	nextSwingAt = 0,
	--[[ When the last melee swing went out, which is a different question from
	     when the next one may: the gap between them is what decides whether it
	     lunges. See WeaponConfig.LungeProfile. ]]
	lastSwingAt = -math.huge,
	reload = nil :: any,
	-- When the last one was asked for of the gun in hand. See BEGUN_AGAIN.
	begunAt = -math.huge,

	--[[ HOLD TO RELOAD, off unless the player's settings say so. When the button
	     went down, or 0 for no press waiting to become a reload, and until when
	     the HUD should say the last one was too short. ]]
	holdToReload = false,
	reloadPressedAt = 0,
	reloadHintUntil = 0,

	--[[
		The capacitor bank, for the one weapon that has one.

		`spinReadyAt` is the clock the CURRENT charge completes at, or 0 when
		nothing is charging. `spunUntil` is the clock the charge decays at, so a
		player working an engagement pays the spool once rather than on every
		trigger pull.

		Two fields rather than one because they answer different questions —
		"am I charging" and "am I still hot" — and a single timer would have to
		mean both, which is how a weapon ends up either charging forever or never
		going cold. Zero on every other weapon in the game and never read there:
		see WeaponConfig's spinUp.
	]]
	spinReadyAt = 0,
	spunUntil = 0,

	--[[ Set when an attribute update disagreed with the prediction and was not
	     believed yet. The Heartbeat only re-reads the loadout while this is up,
	     so an idle player costs zero attribute reads per frame. ]]
	pendingReconcile = false,
}

local echoes = table.create(ECHO_SLOTS)
local echoCursor = 0
local sounds: { Sound } = {}
-- The last shell's, for as long as nothing else has been played on it, and when that was.
local shellSound: Sound? = nil
local shellAt = -math.huge

--[[ The one weapon that makes a continuous noise. Held rather than pooled: a
     loop has to be the SAME Sound from the moment the trigger goes down to the
     moment it comes up, and a pool would hand out a different one each time. ]]
local loopSound: Sound? = nil
local soundCursor = 0
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[WeaponController] " .. message)
end

-- ── local audio ─────────────────────────────────────────────────────────────

--[[
	The shooter's own gun has to be heard on the frame it fired, so it is played
	here rather than waiting for AudioService's server-side copy to replicate.
	Parented to the camera, which makes it 2D: your own weapon is not a thing
	happening somewhere in the room, it is a thing happening to you.

	The id comes from AudioConfig.pickId, never from `definition.id` directly.
	A definition carrying an `ids` list means the sound is one the player hears
	often enough to recognise the waveform — and reading `.id` takes the first
	sample every time, which is exactly the buzzsaw the variation exists to stop.
]]
--[[
	The shooter's own gun, reload and melee draw. Pooled, pitch-varied, 2D.

	── PARENTED TO SoundService, NOT TO THE CAMERA ──────────────────────────────
	Both are 2D — a Sound is only positional under a BasePart or an Attachment,
	and a Camera is neither — so the audible result is identical. What is not
	identical is that MainMenuController adopts every Sound under SoundService
	into the master SoundGroup on DescendantAdded, and that group is what the
	volume slider actually drives.

	Under the camera these were never adopted, so turning the master volume down
	silenced the menu and the hitmarker and left the player's own weapon at full
	volume. The setting appeared to half work, which is worse than not having it.

	`Mix.MasterVolume` below is the config's baseline mix, not the player's
	setting; the two multiply, which is the intent.
]]
--[[
	Starts or stops the sustained bed for a weapon that has one.

	Called on the firing edge and on every path that ends a shot — a dry
	magazine, a weapon swap, a menu opening — because a loop is the one sound
	that keeps playing if nobody tells it to stop, and a flamethrower still
	roaring after you switched to a pistol is the kind of bug that survives a
	whole playtest because everyone assumes somebody else noticed.

	A weapon with no WeaponLoop row silences whatever was playing and returns,
	so switching from the flamethrower to anything at all stops it.
]]
local function setWeaponLoop(definition: any, on: boolean)
	local row = definition and AudioConfig.WeaponLoop[definition.id]
	if not row or not on or not AudioConfig.isConfigured(row) then
		if loopSound then
			loopSound:Stop()
		end
		return
	end

	if not loopSound or not loopSound.Parent then
		loopSound = Instance.new("Sound")
		loopSound.Name = "FL_WeaponLoop"
		loopSound.Parent = SoundService
		trove:add(loopSound)
	end
	local live = loopSound :: Sound
	live.SoundId = row.id
	live.Volume = row.volume
	live.Looped = true
	if not live.IsPlaying then
		live:Play()
	end
end

--[[
	One reload-bank cue for the weapon in hand.

	Every call site below used to index AudioConfig.WeaponReload directly, which
	is right for thirty-five magazine-fed guns and wrong for the one weapon that
	has no magazine — the Tesla Rifle would drop a mag it does not have, seat a
	mag it does not have, and click on a firing pin it does not have.

	The rule and its reasoning live in AudioConfig.weaponCue; this is just the
	one line that stops any of these sites having to know about it.
]]
local function cue(definition: any, name: string): any
	return AudioConfig.weaponCue(if definition then definition.id else nil, name)
end

local function playLocal(definition: any)
	if not AudioConfig.isConfigured(definition) then
		return
	end

	soundCursor = (soundCursor % SOUND_POOL_SIZE) + 1
	local sound = sounds[soundCursor]
	if not sound or not sound.Parent then
		sound = Instance.new("Sound")
		sound.Name = "FL_WeaponSound"
		sound.Parent = SoundService
		sounds[soundCursor] = sound
		trove:add(sound)
	end
	if sound == shellSound then
		shellSound = nil
	end

	sound.SoundId = AudioConfig.pickId(definition)
	-- The definition's own volume: these play under SoundService, whose master
	-- group already carries the mix trim. Multiplying here again made your own
	-- gun quieter than a teammate's.
	sound.Volume = definition.volume
	sound.PlaybackSpeed = math.random() * (definition.pitchMax - definition.pitchMin) + definition.pitchMin
	SoundCut.set(sound, definition, sound.PlaybackSpeed)
	sound:Play()
end

-- One shell going in. See HUSH.
local function playShell(definition: any)
	local now = os.clock()
	if now - shellAt < SHELL_APART or not AudioConfig.isConfigured(definition) then
		return
	end
	shellAt = now
	if shellSound then
		SoundCut.set(shellSound, HUSH, 1)
	end
	playLocal(definition)
	shellSound = sounds[soundCursor]
end

-- ── the character, as the cone model sees it ────────────────────────────────

local function humanoidOf(): Humanoid?
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function isMoving(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end
	if humanoid.MoveDirection.Magnitude > MOVE_INTENT_EPSILON then
		return true
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local velocity = root.AssemblyLinearVelocity
	return velocity.X * velocity.X + velocity.Z * velocity.Z > MOVING_SPEED_SQUARED
end

--[[ In a slide, from the frame the key went down. The server has been told before any
     shot that follows, so its cone changes on the same shot this one does. ]]
local function isSliding(): boolean
	local slides = Registry.find("SlideController")
	return slides ~= nil and slides:isSliding()
end

-- Crouched, by the server's word for it. SlideController knows when that is about to change.
local function isCrouched(): boolean
	local slides = Registry.find("SlideController")
	if slides then
		return slides:isCrouched()
	end
	return Attributes.get(player, PA.IsCrouching, false) == true
end

local function survivorState(): string
	return Attributes.get(player, PA.State, STATE.Spectating)
end

-- ── bloom, mirroring BallisticsService ──────────────────────────────────────

local function decayBloom(now: number)
	local definition = state.definition
	if not definition then
		return
	end
	if state.bloomWeaponId ~= definition.id then
		-- The cone belongs to the gun that blew it out, not to the player.
		state.bloomWeaponId = definition.id
		state.bloom = 0
	else
		local elapsed = math.max(now - state.bloomAt, 0)
		state.bloom = math.max(state.bloom - definition.bloomRecovery * elapsed, 0)
	end
	state.bloomAt = now
end

local function coneFor(): number
	local definition = state.definition
	if not definition then
		return 0
	end
	local base = if state.aiming then definition.spreadAim else definition.spreadHip
	-- A slide is the fastest anybody goes and the steadiest: nothing under the gun is taking steps.
	local sliding = isSliding()
	if not sliding and isMoving() then
		base += definition.spreadMoving
	end
	-- max() guards a definition whose spreadMax sits under its own base spread:
	-- bloom may widen the cone, never tighten it.
	local cone = math.min(base + state.bloom, math.max(definition.spreadMax, base))
	--[[ Crouch last, on the clamped total, so it tightens the movement penalty
	     and the recoil bloom as well as the base. Line for line what
	     BallisticsService.coneFor does, off the same server-owned attribute —
	     the crosshair renders this and the server fires it, so the two agreeing
	     is the whole contract. ]]
	if sliding or isCrouched() then
		cone *= GameConfig.Survivor.CrouchSpreadMultiplier
	end
	return cone
end

--[[
	The cone the next shot will use, in degrees of half-angle. This is what the
	crosshair renders, and it is the same number the server will compute — the
	gap between the ticks is not a mood, it is the shot.
]]
function WeaponController:getSpread(): number
	decayBloom(os.clock())
	return coneFor()
end

-- ── loadout, read from the attributes the server publishes ──────────────────

local function readSlotAmmo(slot: string, definition: any): (number, number)
	if slot == Enums.Slot.Primary then
		return Attributes.get(player, LA.PrimaryAmmo, 0), Attributes.get(player, LA.PrimaryReserve, 0)
	end
	if slot == Enums.Slot.Secondary then
		--[[ Infinite reserves are still read off the definition. A finite one
		     (the RPG-7 and its Walrus Spec) is the server's real count: reading
		     reserveMax showed three spare rockets forever. ]]
		local reserve = if definition and definition.reserveMax < 0
			then definition.reserveMax
			else Attributes.get(player, LA.SecondaryReserve, 0)
		return Attributes.get(player, LA.SecondaryAmmo, 0), reserve
	end
	--[[ Melee lands here and should: it has no magazine and no reserve, and
	     there is no MeleeAmmo attribute for the same reason. Zero is the honest
	     answer rather than a missing case. ]]
	return 0, 0
end

local function activeWeaponId(slot: string): string
	if slot == Enums.Slot.Primary then
		return Attributes.get(player, LA.PrimaryId, "")
	end
	if slot == Enums.Slot.Secondary then
		return Attributes.get(player, LA.SecondaryId, "")
	end
	--[[ Melee, which this did not know about when melee got a slot of its own —
	     and the consequence was the whole feature. Falling through to "" left
	     `state.definition` nil the moment the player drew a machete, so fireOnce
	     returned on its first line and the swing did nothing, ViewmodelController
	     was handed no weapon and drew no hands, and the only sign anything was
	     equipped was the third-person model the SERVER had welded on. ]]
	if slot == Enums.Slot.Melee then
		return Attributes.get(player, LA.MeleeId, "")
	end
	-- Throwables, medkits and pills are held, not wielded. No weapon in hand.
	return ""
end

--[[ What is on that gun and what it is called, or nil while the line in its slot is another gun's: the
     server writes the two one after the other, the build first, so between them the slot still has the
     old gun and already the new one's line. A melee has nothing on it and never will. ]]
local function lineIn(slot: string, weaponId: string): (string?, string)
	local build = if slot == Enums.Slot.Primary
		then LA.PrimaryBuild
		elseif slot == Enums.Slot.Secondary then LA.SecondaryBuild
		else nil
	if not build then
		return "", ""
	end
	local text = Attributes.get(player, build, "")
	if not GunBuild.names(weaponId, text) then
		return nil, ""
	end
	return text,
		Attributes.get(player, if slot == Enums.Slot.Primary then LA.PrimaryTag else LA.SecondaryTag, "")
end

--[[
	The slot whose gun is in this player's hands: the one just asked for, from the
	press on, and otherwise the one the server says.

	A swap used to come up when the server had answered, a round trip after the
	press. The shots fired meanwhile were the old gun's and the server threw them
	away; a trigger pulled in that time was let go of again by the swap arriving; and
	going round three weapons with a bumper was pressing at something that had not
	moved yet. The request goes out before any shot from the new gun, so the server
	has it in hand as well by the time one arrives.

	Between this game's own guns only. An item and a classic Tool are put in the hand
	by the server, and until it has done that the gun is still the thing on screen: the
	last one asked for, or the one from before.
]]
local function slotInHand(): string
	local active = Attributes.get(player, LA.ActiveSlot, Enums.Slot.Secondary)
	local input = Registry.find("InputController")
	local from = WeaponConfig.get(activeWeaponId(active))
	if (from and from.nativeTool) or not input or typeof(input.getUnanswered) ~= "function" then
		return active
	end
	local asked = input:getUnanswered()
	for index = #asked, 1, -1 do
		local to = WeaponConfig.get(activeWeaponId(asked[index]))
		if to and not to.nativeTool then
			return asked[index]
		end
	end
	return active
end

local function endReload(finished: boolean)
	if not state.reload then
		return
	end
	state.reload = nil
	if finished then
		state.begunAt = -math.huge
	end
	local viewmodel = Registry.find("ViewmodelController")
	if viewmodel then
		viewmodel:onReloadFinished(finished)
	end
end

local function pushModel()
	local viewmodel = Registry.find("ViewmodelController")
	if viewmodel then
		viewmodel:setWeapon(state.weaponId, state.definition, state.text, state.tag)
	end
end

local function pushWeapon()
	local definition = state.definition
	pushModel()
	local camera = Registry.find("CameraController")
	if camera then
		camera:setWeapon(definition)
	end
end

--[[
	Re-reads the whole loadout from attributes. Called on every relevant
	attribute change rather than polled, so an idle player costs nothing.

	The same gun with other numbers is another gun: a part has been put on or taken off,
	and the magazine, the reload and the sights are not the ones it had. New paint, a charm
	or a name is not. The gun in the hands is built again for the first two and gets its
	plate changed for the third, and a reload that is running runs on.
]]
local function refreshLoadout(force: boolean)
	local slot = slotInHand()
	local weaponId = activeWeaponId(slot)
	local same = slot == state.slot and weaponId == (state.weaponId or "")
	local text, tag = lineIn(slot, weaponId)
	if text == nil then
		-- Not here yet. The gun that is in hand stays as it is, and one that is new has nothing on it.
		text, tag = if same then state.text else "", if same then state.tag else ""
	end
	-- One table for one build (GunBuild), so asking whether it is still that table is enough.
	local definition: any = nil
	if weaponId ~= "" then
		definition = if same and text == state.text
			then state.definition
			else GunBuild.definition(weaponId, text)
	end

	local switched = force or not same or definition ~= state.definition
	local dressed = text ~= state.text
	local named = tag ~= state.tag
	state.slot = slot
	state.text = text
	state.tag = tag

	if switched then
		state.weaponId = if weaponId ~= "" then weaponId else nil
		state.definition = definition
		state.burstIndex = 0
		state.firing = false
		setWeaponLoop(nil, false)
		state.pumpAt = 0
		--[[ Cold. A charge is a property of the weapon in your hands, so putting
		     one away and taking it back out is a cold start — otherwise
		     quick-swapping would be the way to skip the spool, which is exactly
		     the trick `drawTime` two lines below exists to stop. ]]
		state.spinReadyAt = 0
		state.spunUntil = 0
		-- A button still down from the last gun must not reload this one.
		state.reloadPressedAt = 0
		state.reloadHintUntil = 0
		-- Nor may a press for the last one fire this one, or that one when it comes back.
		state.clickAt = 0
		state.refillAt = 0
		state.begunAt = -math.huge
		endReload(false)

		if definition then
			-- Drawing costs time; a swap that fires instantly is how a player
			-- learns to quick-swap out of every reload in the game.
			state.nextFireAt = os.clock() + definition.drawTime
			state.readyAt = state.nextFireAt

			--[[ Melee, and anything with a draw cue of its own. Still not every
			     slot switch: that would be a sound three times a fight for no
			     information. The melee key is a toggle you press mid-panic without
			     looking and the cue is how you know it took — and a weapon with
			     its own Draw in AudioConfig.WeaponVoice has said, explicitly, that
			     picking it up is worth hearing. Exactly one has, and it is the one
			     you find once a round on the floor of a room you walked five
			     generators for. ]]
			--[[ Nothing at all for a native tool, whose own scripts own every
			     sound it makes. A classic Roblox weapon is silent to draw and
			     has no equip animation, and that silence is what it sounds like;
			     this game's draw cue on one would be this game putting a noise
			     in the author's weapon. The Sword is slot Melee, so without the
			     guard it picked up the melee cue by category. ]]
			if not definition.nativeTool then
				local drawn = cue(definition, "Draw")
				if AudioConfig.isConfigured(drawn) then
					playLocal(drawn)
				elseif definition.slot == Enums.Slot.Melee then
					playLocal(AudioConfig.UI.MeleeDraw)
				end
			end
		end
		pushWeapon()
		WeaponController.weaponChanged:fire(state.weaponId, definition)
	elseif dressed then
		pushModel()
	elseif named then
		local viewmodel = Registry.find("ViewmodelController")
		if viewmodel and typeof(viewmodel.setTag) == "function" then
			viewmodel:setTag(tag)
		else
			pushModel()
		end
	end

	local ammo, reserve = readSlotAmmo(slot, definition)
	local serverReloading = Attributes.get(player, LA.IsReloading, false)
	-- Nothing fired here is still on its way: the server has dealt with every shot
	-- sent, and what it says it has left is after all of them, taken or refused.
	local settled = Attributes.get(player, PA.ShotsHeard, 0) >= shotsSent

	--[[
		Filled by something other than a reload: an ammo crate, the top-up between
		waves, AMMO SURPLUS. The one time a higher count is news and not delay, and
		it comes in the middle of a fight, with the trigger down. Taken for delay,
		the counter went on falling to 0 and a reload of over two seconds began
		with a full magazine already in the gun.

		Known by the reserve going up, which no shot or reload can do to a gun that
		is already in hand, or by a magazine going up that was not being reloaded:
		that is all there is to go by when the reserve was full, or is a pistol's.

		Not the server's number as it stands. It was written before the server had
		heard of the last shots fired here, and taking it whole would leave that
		many rounds on the counter that are not in the gun.
	]]
	local filled = not switched
		and (reserve > state.serverReserve or (ammo > state.serverAmmo and not state.serverReloading))
	if switched or settled then
		state.unseenShots = 0
	elseif ammo < state.serverAmmo then
		state.unseenShots = math.max(ammo - state.ammo, 0)
	end
	state.serverAmmo = ammo
	state.serverReserve = reserve
	state.serverReloading = serverReloading
	if filled then
		state.ammo = math.max(ammo - state.unseenShots, 0)
		state.reserve = reserve
		state.pendingReconcile = state.ammo ~= ammo
		WeaponController.ammoChanged:fire(state.ammo, reserve)
		return
	end

	--[[
		Who to believe about the magazine.

		A weapon swap: the server, always — nothing was predicted yet.
		Mid-reload: neither. Both sides are counting shells on their own clock and
		will disagree by up to one; correcting each other every shell is a counter
		that visibly stutters while you watch it.
		Otherwise: a LOWER server count is believed at once, because only a round
		that was really spent makes it lower. Not while the server is reloading:
		then it is the magazine that is in already here and not yet there. A HIGHER
		one is latency until the server has dealt with every shot sent, and after
		that it is the shots it refused.
	]]
	local believeServer
	if switched then
		believeServer = true
	elseif state.reload then
		believeServer = false
	else
		believeServer = if ammo < state.ammo then not serverReloading else settled
	end

	if believeServer then
		state.pendingReconcile = false
		if state.ammo ~= ammo or state.reserve ~= reserve then
			state.ammo = ammo
			state.reserve = reserve
			WeaponController.ammoChanged:fire(ammo, reserve)
		end
	elseif state.reserve ~= reserve and not state.reload and not serverReloading then
		-- The reserve is not predicted while firing, so it is safe to take on its
		-- own; it only moves when the server actually spends it.
		state.reserve = reserve
		WeaponController.ammoChanged:fire(state.ammo, reserve)
		state.pendingReconcile = state.ammo ~= ammo
	else
		state.pendingReconcile = state.ammo ~= ammo or state.reserve ~= reserve
	end
end

-- ── firing ──────────────────────────────────────────────────────────────────

--[[
	Where a shot starts and which way it goes.

	CameraController's AIM CFrame, not the camera's own. The two differ by the
	share of the recoil the aim does not inherit, plus all of the screen shake and
	every explosion impulse — none of which should move a bullet. Reading
	camera.CFrame here meant a Tank landing beside you threw the whole magazine,
	and it was invisible in testing because at close range the two agree to within
	a few pixels.

	Falls back to the camera if the controller is missing, which is the old
	behaviour and better than not firing at all.
]]
local function cameraRay(): (Vector3, Vector3)
	local cameraController = Registry.find("CameraController")
	if cameraController and typeof(cameraController.getAimCFrame) == "function" then
		local ok, cframe = pcall(cameraController.getAimCFrame, cameraController)
		if ok and typeof(cframe) == "CFrame" then
			return cframe.Position, cframe.LookVector
		end
	end

	local camera = Workspace.CurrentCamera
	if not camera then
		return Vector3.zero, Vector3.zAxis
	end
	return camera.CFrame.Position, camera.CFrame.LookVector
end

local function rememberEcho(origin: Vector3, at: number)
	echoCursor = (echoCursor % ECHO_SLOTS) + 1
	local slot = echoes[echoCursor]
	if slot then
		slot.origin = origin
		slot.at = at
	else
		echoes[echoCursor] = { origin = origin, at = at }
	end
end

--[[
	True when a TracerEffect the server just sent is the echo of a shot this
	client already drew locally.

	BallisticsService range-culls TracerEffect rather than excluding the shooter,
	so the player who fired receives their own tracer a round trip after they
	drew it. ImpactController should call this and drop the duplicate; without
	it, every shot draws twice, the second one late, and a shotgun looks like it
	fired twice.
]]
function WeaponController:isPredictedTracer(origin: Vector3, at: number?): boolean
	local now = at or os.clock()
	for _, slot in echoes do
		if now - slot.at <= ECHO_MEMORY and (slot.origin - origin).Magnitude <= ECHO_TOLERANCE then
			return true
		end
	end
	return false
end

--[[ One RaycastParams for the whole session, refiltered only when somebody's
     character changes. A fresh one per trigger pull is an allocation the GC
     eventually charges to a frame in the middle of a horde.

     The teammates are left out while friendly fire is off, because the server
     leaves the same bodies out of its own cast then (BallisticsService asks
     getSurvivorCharacters, which is this rule): the bullet goes through the
     friend in the doorway, and a streak that stopped in their back said it had
     not. A Versus player's infected body is nobody's survivor, so it still
     stops one. In EVERY MAN FOR THEMSELVES nobody is left out, on either side. ]]
local castParams = RaycastUtil.excluding({})
local castBodies: { Instance } = {}
local NOT_PLAYING = table.freeze({
	[Enums.SurvivorState.Dead] = true,
	[Enums.SurvivorState.Spectating] = true,
})

local function tracerParams(): RaycastParams
	local count = 0
	local changed = false
	local function leaveOut(body: Instance?)
		if body then
			count += 1
			if castBodies[count] ~= body then
				castBodies[count] = body
				changed = true
			end
		end
	end

	leaveOut(player.Character)
	if not GameConfig.Survivor.FriendlyFireEnabled and not Rivals.isOn() then
		for _, other in Players:GetPlayers() do
			local survivor = other:GetAttribute(PA.State)
			if other ~= player and survivor ~= nil and not NOT_PLAYING[survivor] then
				leaveOut(other.Character)
			end
		end
	end
	for index = #castBodies, count + 1, -1 do
		castBodies[index] = nil
		changed = true
	end
	if changed then
		castParams.FilterDescendantsInstances = castBodies
	end
	return castParams
end

--[[
	Draws what the shot will look like before the server has said what it hit.

	The directions come from ShotPattern with the seed we are about to send, so
	these are not "roughly where the pellets went" — they are the pellets. The
	raycast is only to find where each one stops; the server does its own and
	agrees, because the inputs are identical.

	All but the horde, which the server has moved on by the time the shot gets
	there. That is what sightings, below, is for.
]]
local function drawTracers(origin: Vector3, direction: Vector3, seed: number, spread: number, definition: any)
	--[[
		A weapon whose round FLIES draws no tracer, because the round is the
		tracer and it is a real object the server owns.

		Predicting one anyway is what a hitscan weapon does, and doing it here
		produced the exact thing the travelling round was added to stop: an
		instant streak to the far wall, followed a fifth of a second later by the
		ball arriving at the same place. Two shots, one trigger pull, and the
		first one lands before the gun has finished firing.

		Only the shooter ever saw it. BallisticsService returns before it sends a
		TracerEffect, so everybody else was already watching the round itself —
		which made this a bug you could only find by holding the gun.
	]]
	if definition.projectile then
		--[[ But a small flame out of a lantern is not waited for: it flies here at once by the server's own arc,
		     and the server's takes over where it lands (Effects/LampFlames). ]]
		local lamps = if definition.flame then Registry.find("LampFlames") else nil
		if lamps then
			lamps:toss(origin, ShotPattern.generate(direction, seed, 1, spread)[1] or direction)
		end
		return
	end

	local impacts = Registry.find("ImpactController")
	if not impacts or typeof(impacts.drawTracer) ~= "function" then
		warnOnce(
			"tracer",
			"ImpactController:drawTracer(origin, endPosition, weaponId) is missing; shots will not draw a tracer"
		)
		return
	end

	--[[
		The ray starts at the camera; the LINE starts at the barrel.

		Those are two different questions and they used to share one answer. You
		shoot where you look, so the raycast has to come from the camera or the
		shot would not land under the crosshair — but in first person the gun sits
		below and to the right of the eye, so a tracer drawn from the camera
		visibly leaves the player's face. Same hit point, different line, and the
		line is the only part anybody sees.

		With no viewmodel on screen (third person) it starts at the gun in the
		character's own hands, as a teammate's does, and at the camera when there
		is no such gun either.
	]]
	local viewmodel = Registry.find("ViewmodelController")
	local muzzle: Attachment? = nil
	if viewmodel and typeof(viewmodel.getMuzzle) == "function" then
		local ok, found = pcall(viewmodel.getMuzzle, viewmodel)
		muzzle = if ok and typeof(found) == "Instance" then found else nil
	end
	if not muzzle and typeof(impacts.muzzleOf) == "function" then
		muzzle = impacts:muzzleOf(player)
	end
	local visualOrigin = if muzzle then muzzle.WorldPosition else origin

	local directions = ShotPattern.generate(direction, seed, definition.pellets, spread)
	local count = math.min(#directions, MAX_PREDICTED_TRACERS)
	local range = definition.maxRange
	local params = tracerParams()
	--[[ Nil for every gun but one. Derived from the same seed the cone above is,
	     so this streak is already the colour the server is about to paint the
	     wall — no round trip, and no green pellet followed by a pink splat. ]]
	local tint = WeaponConfig.paintColor(definition, seed)

	for index = 1, count do
		local pellet = directions[index]
		local hit = Workspace:Raycast(origin, pellet * range, params)
		local endPosition = if hit then hit.Position else origin + pellet * range
		impacts:drawTracer(visualOrigin, endPosition, definition.id, tint, muzzle)
	end
end

--[[ What the server lets a round through for nothing by its collision group: a limb that has
     come off, a Versus ghost, the book, a rock or a bomb in the air (BallisticsService's
     passesFree). No round stops there, and no hole is drawn on it. ]]
local LOOSE = table.freeze({ ["Gib"] = true, ["Ghost"] = true, ["Debris"] = true })

--[[ What a shot goes on through, for sightings below: a body, or anything loose. The
     server's own test (BallisticsService's isPierceable) is about penetration and damage;
     here it only decides whether to look for somebody else behind this one. ]]
local function isBody(result: RaycastResult): boolean
	return LOOSE[result.Instance.CollisionGroup] == true
		or RigUtil.getCharacterFromPart(result.Instance) ~= nil
end

-- The same for what a crossbow shoots, which stays in a Tank or a Witch (boltStops).
local function isBodyToBolt(result: RaycastResult): boolean
	local model = RigUtil.getCharacterFromPart(result.Instance)
	return not (model and RigUtil.stopsBolt(model)) and isBody(result)
end

--[[ And what costs nothing to go through: a corpse, and the loose things. ]]
local function isCorpse(result: RaycastResult): boolean
	if LOOSE[result.Instance.CollisionGroup] then
		return true
	end
	local model = RigUtil.getCharacterFromPart(result.Instance)
	return model ~= nil and not RigUtil.isAlive(model)
end

--[[
	The living infected this shot meets on THIS screen, and where each one's root
	stands on it. Rivals too, in EVERY MAN FOR THEMSELVES.

	The server moves the horde, so what is drawn here is a tenth to a fifth of a
	second behind where it already is, and a zombie running across the screen has
	left the spot by the time the shot arrives. The server cannot know what was on
	this screen, so it is told. It believes a body really stood there a moment ago
	or it does not (Combat/PositionHistory), and it casts the pellet itself either
	way: this is a claim about where somebody was, never about a hit.

	Every pellet, not the three that get a tracer: the ones that draw no streak do
	damage too. Nil when the shot meets nobody.

	The same casts say where each pellet met each of them and where it ended, which is
	what Effects/HitFeel draws on this frame: second and third, and nil with the first for
	a round that flies. Fresh tables for every shot, because HitFeel keeps them until the
	server has answered. A body is listed once, where the first pellet met it.
]]
local function sightings(
	origin: Vector3,
	direction: Vector3,
	seed: number,
	spread: number,
	definition: any
): ({ { model: Model, position: Vector3 } }?, { any }?, { any }?)
	if definition.projectile then
		return nil
	end
	local most = if GameConfig.HitValidation.LagCompensation
		then GameConfig.HitValidation.MaxSeenBodies
		else 0
	local seen: { { model: Model, position: Vector3 } } = {}
	local bodies: { any } = {}
	local walls: { any } = {}
	local listed: { [Model]: any } = {}
	local rivals = Rivals.isOn()
	tracerParams() -- who is left out of this shot, kept in castBodies
	local through: (RaycastResult) -> boolean = isBody
	if definition.boltStops then
		through = isBodyToBolt
	end
	for _, pellet in ShotPattern.generate(direction, seed, definition.pellets, spread) do
		local hits = RaycastUtil.pierce(
			origin,
			pellet,
			definition.maxRange,
			definition.penetration,
			castBodies,
			through,
			isCorpse
		)
		for _, hit in hits do
			local model = hit.model
			if not model then
				-- Nothing goes on through one of these, so it is where the pellet ended.
				if not LOOSE[hit.instance.CollisionGroup] then
					table.insert(walls, {
						instance = hit.instance,
						point = hit.position,
						normal = hit.normal,
						material = hit.material,
					})
				end
			elseif listed[model] then
				listed[model].pellets += 1
			elseif
				(RigUtil.isInfected(model) or (rivals and RigUtil.isSurvivor(model)))
				and RigUtil.isAlive(model)
			then
				local body = {
					model = model,
					part = hit.instance,
					point = hit.position,
					normal = hit.normal,
					direction = pellet,
					pellets = 1,
				}
				listed[model] = body
				--[[ A rival the server will not have hurt, before the fight is open or as one of
				     the two has only just come back, bleeds for nobody. ]]
				local rival = if rivals then Players:GetPlayerFromCharacter(model) else nil
				if not rival or Rivals.canHurt(player, rival) then
					table.insert(bodies, body)
				end
				local root = RigUtil.getRoot(model)
				if root and #seen < most then
					table.insert(seen, { model = model, position = root.Position })
				end
			end
		end
	end
	return if #seen > 0 then seen else nil, bodies, walls
end

local function canAct(): boolean
	local humanoid = humanoidOf()
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	--[[ Sitting in a turret. The trigger belongs to the gun you are behind, not
	     the one in your hands, and without this both fire on the same click.

	     Read off the PLAYER rather than off the seat, because the server writes
	     it: whether you are manning a turret is a fact it already owns — it is
	     what routes your input — and asking the character which seat it is in
	     would be this file's own second opinion about the same thing. ]]
	if Attributes.get(player, PA.ManningTurret, false) == true then
		return false
	end
	local survivor = survivorState()
	if CANNOT_FIRE[survivor] then
		return false
	end
	--[[ Down means the pistol and only the pistol. BallisticsService drops
	     anything else outright, so predicting it would only ever be a lie. ]]
	if survivor == STATE.Incapacitated and not WeaponConfig.firesWhileDowned(state.definition) then
		return false
	end
	return true
end

--[[ The server refuses every one of these anyway — BallisticsService,
     MeleeService and InventoryService all gate on IsWalrus, and the Tool leaves
     your hand entirely. This is so it FEELS refused rather than merely being
     refused: no click, no predicted flash, no local sound, no dry-fire on a gun
     that is not the body you are driving. ]]
local function isWalrus(): boolean
	return player:GetAttribute(Attributes.Player.IsWalrus) == true
end

--[[
	Keeps a press the weapon is not ready for. The Heartbeat hands it back to fireOnce
	when it is, for as long as pressStands says it is still wanted.

	Never for something that explodes or flies, nor for the classic Tools: a rifle round
	too many is nothing, and a rocket half a second after the click is at somebody's feet.
]]
local function keepPress(definition: any, now: number)
	if definition.class == "Launcher" or definition.projectile or definition.nativeTool then
		return
	end
	state.clickAt, state.clickFor = now, definition
	if definition.fireMode == "Melee" then
		state.clickKept = SWING_KEPT
	elseif state.reload and state.ammo <= 0 then
		state.clickKept = if state.reload.perShell then shellTimeFor(definition) else RELOAD_KEPT
	else
		state.clickKept = if now < state.readyAt then DRAW_KEPT else CLICK_KEPT
	end
end

--[[ Whether the kept press is still one somebody wants. Asked in every frame there is one,
     so that a screen opened and shut again has forgotten it as well. A frame that came late
     is not held against it: `late` is how long this one took. ]]
local function pressStands(now: number, late: number): boolean
	local input = Registry.find("InputController")
	return state.definition ~= nil
		and state.definition == state.clickFor
		and (state.firing or now - state.clickAt - math.min(late, LATE_FRAME) <= state.clickKept)
		and input ~= nil
		and input:hears(input.Action.Fire)
		and Attributes.get(player, PA.Healing, "") == ""
		and not isWalrus()
		and canAct()
end

local function dryFire()
	-- A reload is already the answer to the empty click; clicking through it
	-- kicked the viewmodel every 0.3 s for the whole reload.
	if state.reload then
		return
	end
	-- And the flamethrower's roar does not play over an empty tank.
	setWeaponLoop(nil, false)
	local now = os.clock()
	if now < state.nextDryAt then
		return
	end
	state.nextDryAt = now + DRY_FIRE_INTERVAL

	playLocal(cue(state.definition, "DryFire"))
	local viewmodel = Registry.find("ViewmodelController")
	if viewmodel then
		viewmodel:onDryFire()
	end

	-- Pulling an empty trigger IS the reload command. Making the player press a
	-- second key to say what they obviously meant is a tax on panic.
	WeaponController:beginReload()
end

--[[ Vertical kick for a lunge, in the degrees CameraController:addRecoil takes.
     About a fifth of the rocket launcher's 2.4 — enough to feel like the sword
     went somewhere, nowhere near enough to throw off the aim of a player who is
     mid-fight and about to be locked in place for over a second. ]]
local LUNGE_CAMERA_KICK = 0.5

--[[
	`fromPress` is the whole difference between a slash and a lunge.

	Holding the trigger with a melee out re-swings from the Heartbeat loop at the
	weapon's fire rate — see the `fireMode == "Melee"` branch there. Without this
	flag, every one of those repeats would be measured against the previous swing,
	land inside the lunge window, and lunge: a player holding the button would
	lunge every second attack, be locked in place for over a second each time, and
	never have chosen any of it. In a horde that is a death.

	It is also not the classic. `if (Tick - LastAttack < 0.2) then Lunge()` hangs
	off Tool.Activated, which a HELD button raises exactly once — so holding a
	classic sword gives ordinary swings forever, and the lunge has always been a
	deliberate second click.

	So a lunge is only ever the swing that came from a fresh press.
]]
local function swingMelee(fromPress: boolean?)
	local definition = state.definition
	if not definition then
		return
	end
	local now = os.clock()
	if not canAct() then
		return
	end
	if now < state.nextSwingAt then
		-- Somebody who clicks in rhythm is a little ahead of the arm, and lost every second swing.
		if fromPress then
			keepPress(definition, now)
		end
		return
	end
	state.clickAt = 0

	--[[
		The classic sword's second click, predicted here rather than waited for.

		Read before nextSwingAt is touched and against lastSwingAt, which is the
		delta MeleeService independently re-checks on its own clock a moment
		later. The server will not take this on trust — it grants a lunge only
		when its OWN timing says one was available — but it does need to be told,
		because "a fresh press" is a fact only this side has.

		Predicting it matters: a lunge that only announced itself when the damage
		arrived would be a swing that felt identical and happened to hit harder,
		which is not an attack the player can aim or commit to.
	]]
	local lunging = fromPress == true and WeaponConfig.isLunge(definition, now - state.lastSwingAt)
	state.lastSwingAt = now
	--[[ And the lunge's hold, mirrored exactly. If this stayed at the fire delay
	     the client would let the player swing again at 0.43s into a lock the
	     server keeps until 1.2 — an input that travels, is refused, and produces
	     nothing, which reads as the sword dropping swings. ]]
	state.nextSwingAt = now
		+ (
			if lunging and definition.lunge
				then definition.lunge.cooldown
				else WeaponConfig.getFireDelay(definition)
		)

	local origin, direction = cameraRay()
	local viewmodel = Registry.find("ViewmodelController")
	Remotes.Event.SwingMelee:FireServer({
		origin = origin,
		direction = direction,
		clientTime = Workspace:GetServerTimeNow(),
		--[[ A CLAIM, not an instruction. MeleeService checks the window itself
		     and refuses one this timing could not have earned, so the most a
		     client can win by always claiming it is the lunge cadence an honest
		     player gets by double-tapping — which is the same cadence. What the
		     server cannot see is whether the trigger was pressed or held, and
		     that is the only thing this actually carries. ]]
		lunge = lunging,
		-- Before the swing below, which turns it round for the next one.
		side = if viewmodel then viewmodel:getSwingSide() else nil,
	})

	if viewmodel then
		viewmodel:onMeleeSwing(definition, lunging)
	end
	local camera = Registry.find("CameraController")
	if camera then
		camera:onWeaponFired(definition, 0, 0)
		--[[ A lunge is a thrust with three times the weight behind it, and the
		     camera is the only thing that can say so before the damage lands.

		     Through addRecoil rather than onWeaponFired's own recoil, which this
		     weapon can never reach: that branch is gated on recoilVertical being
		     above zero and a sword's is 0, so a kick handed to it would be
		     dropped in silence. Same spring either way, so a lunge inherits the
		     ceiling, the recovery and the player's own view-scale setting rather
		     than becoming a second kind of kick. ]]
		if lunging and typeof(camera.addRecoil) == "function" then
			camera:addRecoil(LUNGE_CAMERA_KICK, 0)
		end
	end
	--[[ The lunge has its own sample — see AudioConfig.WeaponLunge. The classic
	     plays two sounds for its two attacks, and the heavier one is most of how
	     a player knows which attack they just committed to. ]]
	playLocal(AudioConfig.meleeSwing(definition.id, lunging))
end

--[[
	One trigger pull, resolved locally and then announced.

	Order matters here and is not negotiable: every scrap of feedback happens
	BEFORE the remote call, because FireServer is where the frame's latency
	lives. Flash, tracer, kick, shake, sound, counter — then the packet.
]]
--[[
	The trigger, with something in your hands that is not a gun.

	Selecting a medkit and pulling the trigger did nothing at all: a health slot
	carries no weapon definition, so this function returned on its first line. The
	only way to heal was H, or pressing the slot key a second time, and a player
	who knows neither reasonably concludes the game will not let them heal.

	So the trigger uses it, which is what the trigger does in the game this one is
	modelled on. Pills too — the same rule, and a heal key that worked for one and
	not the other would be a worse thing to have to remember.

	── AND THE THROWABLE, WHICH THIS USED TO REFUSE ────────────────────────────
	It was Health and Pills only, on a stated fear that turned out to be about a
	fallback that does not exist: "the UseItem action falls back to Health when
	the selected slot is not something it can spend", so a click meant as a throw
	would burn a medkit. A throwable IS something UseItem can spend — it is in
	InputController's CONSUMABLE_SLOTS — so that guard was never false with a
	bomb in hand and no kit was ever at risk.

	What the exclusion cost instead was the whole verb. A player holding a pipe
	bomb and clicking got NOTHING: no throw, no sound, no notice, silence
	indistinguishable from a broken item. G threw it and H threw it, and the HUD
	names neither — the throwable tile draws "3", the key that SELECTS it,
	because the glyph comes from bindings that carry a slot and Throw carries
	none. On a gamepad or a phone there was no throw binding at all.

	── AND WHY THE THROWABLE RAISES Throw AND NOT UseItem ──────────────────────
	Both end at ProjectileService:throw and they do not aim alike. Throw sends a
	CAMERA ray. UseItem sends no direction at all, and the server then falls back
	to its own view of the character — a level LookVector. Route the trigger
	through UseItem and every bomb leaves your hand flat: up onto a balcony and
	down a stairwell both become a lob at the floor in front of you, at the one
	moment the player was aiming hardest.

	── AND IT IS GATED ON THE SLOT, NOT ON WHAT YOU CARRY ──────────────────────
	It asks what is actually in the hands (slotInHand) rather than what is in the
	pack. An item is there a round trip after it was asked for, which means pressing
	4 and clicking inside a tenth of a second does nothing and wants a second click.
	That is the right way round for the trade. A gun is there at once: a trigger
	pulled right after coming back to one from a bomb is that gun's, and the bomb
	stays in the bag.

	It delegates the WHICH to InputController, whose actions already resolve it,
	rather than firing a remote from here. Named rather than referenced because
	this table is built before any controller is reachable; the name is looked up
	on input.Action at the moment of use.
]]
local TRIGGER_ACTION: { [string]: string } = {
	[Enums.Slot.Health] = "UseItem",
	[Enums.Slot.Pills] = "UseItem",
	[Enums.Slot.Throwable] = "Throw",
}

local function useHeldConsumable(): boolean
	local wanted = TRIGGER_ACTION[slotInHand()]
	if not wanted then
		return false
	end
	local input = Registry.find("InputController")
	if not input or typeof(input.raise) ~= "function" then
		return false
	end
	local action = input.Action and input.Action[wanted]
	if not action then
		return false
	end
	input:raise(action, true)
	input:raise(action, false)
	return true
end

--[[
	Whether the capacitor is charged, and starting the charge if it is not.

	Returns false to mean "not yet" — the held-trigger loop calls fireOnce again
	next frame, so a false here is a shot deferred rather than a shot lost. True
	for every weapon in the game that has no spinUp, which is all of them but
	one, and it costs those a single nil test.

	── THE CUE PLAYS ONCE, NOT EVERY FRAME ─────────────────────────────────────
	`spinReadyAt` being non-zero is what says "already charging", and it is the
	reason this is a state machine rather than a comparison. The loop re-enters
	on every frame of the third of a second the spool takes; without that field
	the charge sound would play twenty times into it.

	── THE PRESS IS THE COMMITMENT ─────────────────────────────────────────────
	Releasing the trigger does not cancel a charge — see the Fire binding in
	start() for why, which is that tapping is the instinct with a slow gun and a
	cancel-on-release charge never fires for a player who taps.

	── AND A WARM GUN STAYS WARM ───────────────────────────────────────────────
	Every shot pushes `spunUntil` forward, so the tax is on STARTING to shoot
	rather than on shooting. A player pacing their shots inside spinHold never
	hears the charge again; one who stops, walks somewhere and starts again pays
	it once more. That is the difference between a weapon you commit to and a
	weapon that is simply slower than its rate says.
]]
local function spunUp(definition: any, now: number): boolean
	local spinUp = definition.spinUp
	if not spinUp or spinUp <= 0 then
		return true
	end

	local hold = definition.spinHold or 0
	if now < state.spunUntil then
		--[[ Still hot from the last shot. Pushed forward rather than left alone,
		     so the window is measured from the most recent shot rather than from
		     whenever the burst happened to begin. ]]
		state.spunUntil = now + hold
		return true
	end

	if state.spinReadyAt <= 0 then
		state.spinReadyAt = now + spinUp
		playLocal(cue(definition, "Charge"))
		return false
	end
	if now < state.spinReadyAt then
		return false
	end

	state.spinReadyAt = 0
	state.spunUntil = now + hold
	return true
end

--[[
	── THE CLICK, HANDED TO THE TOOL ───────────────────────────────────────────
	A Roblox Tool fires on `Tool.Activated`, which the engine raises when the
	holder clicks. This game never lets that happen: InputController binds
	MouseButton1 through ContextActionService and returns Sink, so the click is
	consumed before Roblox's own tool handling ever sees it. Equip a Brickbattle
	weapon and it sits in your hand doing nothing, which is exactly what it did.

	`Tool:Activate()` raises the same event by hand, so their LocalLauncher,
	Slingshot Client and SwordScript hear the press they were written to hear,
	and fire the shot, play the sound and spawn the round themselves. Deactivate
	on release for the same reason — a tool written against a held trigger is
	entitled to the end of it.

	This is the whole of the wiring. Nothing here decides what a shot does.

	It also buys the mobile and gamepad buttons for free: they arrive as the same
	Action.Fire verb this reads, so a thumb on the touch pad activates the Tool
	the same way a mouse does. Roblox's own tool-activation path reaches neither.
]]
local function equippedTool(): Tool?
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Tool")
end

--[[ True when it handled the press, so the caller stops. Enabled is checked
     because that is how these scripts signal their own cooldown — the classic
     launcher sets it false for three seconds — and activating through it would
     be firing faster than the weapon allows. ]]
local function activateNativeTool(): boolean
	local tool = equippedTool()
	if not tool then
		return false
	end
	if tool.Enabled then
		tool:Activate()
	end
	return true
end

--[[ Roblox sets off the Tool in the hand by itself as well: with a tap on the world, and with R2 whenever a page is up
     and our own binding of it is off. It does not ask whether there is a round in it either. So while there is none, in a
     reload, behind a page and for somebody who cannot act, only Tool:Activate() may, and that is what ManualActivationOnly
     says. (FIRE itself asks less for these Tools: pinned or in a turret's seat it still goes through, as it always has.) ]]
local function guardNativeTool(definition: any)
	local tool = equippedTool()
	if not tool then
		return
	end
	local input = Registry.find("InputController")
	local shut = (input ~= nil and not input:hears(input.Action.Fire))
		or isWalrus()
		or not canAct()
		or (definition.magSize > 0 and (state.reload ~= nil or state.ammo <= 0))
	if tool.ManualActivationOnly ~= shut then
		tool.ManualActivationOnly = shut
	end
end

-- `pressed`: a finger has just gone down, and this is not a held trigger or a charge asking again.
local function fireOnce(pressed: boolean?)
	--[[ First, above everything. This sat below the consumable branch, which
	     returns before reaching it — so clicking while a walrus still played the
	     local use animation and started the timer for a medkit or a pipe bomb
	     that InventoryService now refuses, and the prediction was rolled back a
	     moment later for no visible reason. ]]
	if isWalrus() then
		return
	end
	local definition = state.definition
	if not definition then
		--[[ No gun in hand. If something spendable is, the trigger spends it.

		     Holding the button down is harmless for all three. The auto-fire
		     loop below is gated on `definition`, which is nil for every one of
		     these slots, so a held trigger is exactly one press. Beyond that the
		     medkit's own use timer owns the rest and the server refuses a second
		     use while one is running, and a thrown bomb has already emptied its
		     slot before a second click could arrive. ]]
		--[[ The same gate a gun has. From a turret seat the trigger belongs to
		     the turret, and pinned or hanging a survivor cannot act: the click
		     used to swallow the pills or start a medkit as well. ]]
		if not canAct() then
			return
		end
		useHeldConsumable()
		return
	end
	--[[
		── A NATIVE TOOL FIRES ITSELF ───────────────────────────────────────────
		Before the melee branch, because the Classic Sword is both and its own
		SwordScript owns the swing.

		The four Brickbattle weapons are real Roblox Tools. Their own LocalScripts
		are already listening for this same click on the equipped Tool, and they
		fire, play the sound and spawn the round themselves. Everything below this
		line is this game doing the identical job in parallel — a second muzzle
		flash, a second sample over the top of theirs, a tracer for a shot that is
		really a travelling part, an ammo counter for a weapon with no magazine,
		and a FireWeapon packet the server now drops anyway.

		So the whole predicted path is skipped. Not just the remote: the local
		effects are the half you would actually SEE doubled. See
		NativeToolService, BallisticsService and MeleeService for the other ends.
	]]
	if definition.nativeTool then
		--[[
			The magazine is this game's — see NativeToolService — so an empty one
			refuses here, at the click, rather than letting the Tool fire a round
			nobody has. The server spends the round off the Tool's own Activated,
			so not activating is exactly "do not fire".

			`magSize > 0` and not merely "is a native tool", because the Classic
			SWORD is one and its magSize is 0. Without that test every swing read
			as an empty gun: ammo starts at zero for a weapon with no magazine, so
			the sword would have dry-fired forever and never swung once.
		]]
		if definition.magSize > 0 then
			if state.reload then
				return
			end
			if state.ammo <= 0 then
				dryFire()
				return
			end
		end
		activateNativeTool()
		return
	end
	if definition.fireMode == "Melee" then
		--[[ fireOnce runs on the press edge, so this swing is a deliberate one
		     and may lunge. The Heartbeat repeat below calls swingMelee with
		     nothing and therefore never can. ]]
		swingMelee(true)
		return
	end

	local now = os.clock()
	if now < state.nextFireAt then
		-- (A held automatic asks again by itself, and its shot is this press's.)
		if pressed then
			keepPress(definition, now)
		end
		return
	end
	--[[
		Split from the cooldown test above, and the two `spinReadyAt = 0` lines
		below it are why.

		A pending charge is what keeps the Heartbeat loop calling this function
		after the trigger is released, so a charge that can never reach a shot is
		a loop that never stops: sit in a turret mid-spool, or have the server
		reconcile the magazine to empty under one, and the old code would spin
		this every frame for the rest of the round — clicking on an empty gun and
		re-requesting a reload each time.

		A charge only survives while it could still become a shot. Both exits
		from this function that mean "not any more" put the capacitor back to
		cold; the cooldown exit above does not, because that one is the ordinary
		wait between two shots of a burst that IS going to happen.

		Kept in this order so the cheap clock test still short-circuits `canAct`
		on every frame between two shots, which is what it did as one condition.
	]]
	if not canAct() then
		state.spinReadyAt = 0
		return
	end
	if state.ammo <= 0 then
		state.spinReadyAt = 0
		--[[ Only once the reload runs. The pull that starts one is spent on that, and must
		     not come back as a shot with the first shell. ]]
		if pressed and state.reload then
			keepPress(definition, now)
		end
		dryFire()
		return
	end

	-- From here on this is the shot that any press still kept was for.
	state.clickAt = 0

	-- Firing keeps the shells already loaded and drops the rest of the reload,
	-- exactly as InventoryService:consumeAmmo does. The doorway decision between
	-- two more shells and shooting now is the point of a shell reload.
	endReload(false)

	--[[ After the reload is dropped, before anything is spent. Starting to charge
	     IS pulling the trigger as far as a running reload is concerned — the
	     player has committed — but nothing below this line may happen on a frame
	     that does not actually fire, or a cold start would burn bloom, a round
	     and a tracer a third of a second before the shot. ]]
	if not spunUp(definition, now) then
		return
	end

	local origin, direction = cameraRay()
	--[[ Numbered off the packets sent, which is how the server numbers the ones
	     it receives. The count only moves at the FireServer below, so anything
	     in between that stops this shot leaves both sides in step. ]]
	local seed = ShotPattern.seedFor(Attributes.get(player, PA.ShotSeed, 0), shotsSent + 1)

	decayBloom(now)
	local spread = coneFor()
	state.bloom = math.min(state.bloom + definition.bloomPerShot, math.max(definition.spreadMax, 0))

	--[[ Accumulate the next shot time rather than resetting it, so a 900rpm SMG
	     keeps its real cadence instead of quantising to the frame rate. Only a
	     late FRAME is made up for. It used to be a whole delay, so a pump fired a
	     little under two delays after its last shell could fire again a tenth of
	     a second later, and the server, rightly, would not have it. ]]
	local fireDelay = WeaponConfig.getFireDelay(definition)
	if state.nextFireAt < now - math.min(fireDelay, LATE_FRAME) then
		state.nextFireAt = now
	end
	state.nextFireAt += fireDelay

	if now - state.lastPredictAt > BURST_RESET then
		state.burstIndex = 0
	end
	state.burstIndex += 1
	state.lastPredictAt = now

	state.ammo -= 1
	state.unseenShots += 1
	if state.ammo <= 0 then
		state.refillAt = state.nextFireAt + REFILL_AFTER
	end
	WeaponController.ammoChanged:fire(state.ammo, state.reserve)

	if definition.fireMode == "Pump" then
		state.pumpAt = now + fireDelay * PUMP_POINT
	end

	local viewmodel = Registry.find("ViewmodelController")
	if viewmodel then
		viewmodel:onFired(definition, seed)
	end
	local camera = Registry.find("CameraController")
	if camera then
		camera:onWeaponFired(definition, seed, state.burstIndex)
	end
	playLocal(ShotSound.of(definition.id, definition.quiet))
	rememberEcho(origin, now)
	drawTracers(origin, direction, seed, spread, definition)

	local seen, bodies, walls = sightings(origin, direction, seed, spread, definition)
	if bodies and walls then
		--[[ The puff, the thud and the jolt where it landed. Guarded, because the packet comes
		     after it: a fault in how a hit looks must not cost the hit. ]]
		local ok, problem = pcall(HitFeel.landed, {
			definition = definition,
			seed = seed,
			origin = origin,
			bodies = bodies,
			walls = walls,
		})
		if not ok then
			warnOnce(
				"landed",
				"HitFeel.landed failed, and the shot went out without it: " .. tostring(problem)
			)
		end
	end

	-- Whatever reload comes after a shot is a new one, and is heard to begin.
	state.begunAt = -math.huge
	shotsSent += 1
	Remotes.Event.FireWeapon:FireServer({
		origin = origin,
		direction = direction,
		seed = seed,
		clientTime = Workspace:GetServerTimeNow(),
		-- Which gun this was: the server may have another in hand by the time it
		-- lands, and must not fire that one for it.
		weaponId = definition.id,
		seen = seen,
	})
end

-- ── reloading ───────────────────────────────────────────────────────────────

--[[ Whether a reload would do anything right now: a gun, room in it, something to
     put there, and hands free to do it. ]]
local function canReload(): boolean
	local definition = state.definition
	if not definition or state.reload or definition.magSize <= 0 then
		return false
	end
	if state.ammo >= definition.magSize or state.reserve == 0 then
		return false
	end
	return canAct()
end

--[[
	Asks for a reload and starts the local clock that mirrors it.

	The mirror exists so the viewmodel and the ammo counter move on the frame the
	key is pressed. InventoryService owns the real thing and publishes the result
	through the attributes; anything this predicts wrong is corrected within a
	round trip.
]]
function WeaponController:beginReload(): boolean
	if not canReload() then
		return false
	end
	local definition = state.definition
	-- Asked for after the trigger was pulled, so it is what is wanted now.
	state.clickAt = 0
	state.refillAt = 0

	-- Which gun this is for, as with a shot: see InventoryService.
	Remotes.Event.ReloadWeapon:FireServer(definition.id)

	state.reload = {
		weaponId = definition.id,
		perShell = definition.reloadPerShell > 0,
		phase = "Load",
		timer = 0,
		startedAt = os.clock(),
	}
	if os.clock() - state.begunAt >= BEGUN_AGAIN then
		playLocal(cue(definition, "MagOut"))
	end
	state.begunAt = os.clock()

	local viewmodel = Registry.find("ViewmodelController")
	if viewmodel then
		--[[ R right after a shot: the hand that would work the fore-end is off for a shell. What was fired
		     stays in the gun, and the stroke at the end of the reload throws it out. ]]
		if viewmodel:pumps() then
			state.pumpAt = 0
		end
		viewmodel:onReloadStarted(definition, state.reload.perShell)
	end
	return true
end

--[[ Mirrors InventoryService:_stepReload, including the pump-and-ready tail. ]]
local function stepReload(dt: number)
	local reload = state.reload
	local definition = state.definition
	if not reload or not definition or reload.weaponId ~= definition.id then
		endReload(false)
		return
	end

	reload.timer += dt
	local viewmodel = Registry.find("ViewmodelController")

	if reload.phase == "Load" then
		if reload.perShell then
			-- A long frame must commit every shell it earned, not just one.
			local shell = shellTimeFor(definition)
			while shell > 0 and reload.timer >= shell do
				reload.timer -= shell
				if state.ammo >= definition.magSize or state.reserve == 0 then
					reload.phase = "Tail"
					reload.timer = 0
					break
				end
				state.ammo += 1
				if state.reserve > 0 then
					state.reserve -= 1
				end
				state.lastPredictAt = os.clock()
				WeaponController.ammoChanged:fire(state.ammo, state.reserve)
				-- (One that was seen to go in made this sound then: a flare is home well before the gun is shut.)
				if not reload.heard then
					playShell(cue(definition, "ShellInsert"))
				end
				if viewmodel then
					viewmodel:onShellLoaded(shell)
				end
				-- Full, or that was the last one there is: nobody reaches for another.
				if state.ammo >= definition.magSize or state.reserve == 0 then
					reload.phase = "Tail"
					reload.timer = 0
					break
				end
			end
		elseif reload.timer >= reloadTimeFor(definition) then
			local need = definition.magSize - state.ammo
			local taken = need
			if state.reserve >= 0 then
				taken = math.min(need, state.reserve)
				state.reserve -= taken
			end
			state.ammo += taken
			state.lastPredictAt = os.clock()
			WeaponController.ammoChanged:fire(state.ammo, state.reserve)
			-- A gun that was seen and heard to snap shut, or to take its magazine, has made this sound already.
			if not reload.shut then
				playLocal(cue(definition, "MagIn"))
			end
			endReload(true)
			return
		end
	end

	if reload.phase == "Tail" then
		local whole = reloadTimeFor(definition)
		local seen = viewmodel ~= nil and viewmodel:pumps()
		reload.racked = reload.racked or (viewmodel ~= nil and viewmodel:shuts())
		if not reload.racked and reload.timer >= whole * (if seen then WeaponConfig.RackPoint else 1) then
			reload.racked = true
			local rack = cue(definition, "Pump")
			playLocal(rack)
			-- The kick goes with the sound: a weapon whose voice has no pump (the
			-- flare pistol's tail is its breech closing) does not rack one.
			if viewmodel and rack ~= nil then
				viewmodel:onPump()
			end
		end
		if reload.timer >= whole then
			endReload(true)
		end
	end
end

-- ── aim, shove ──────────────────────────────────────────────────────────────

function WeaponController:setAiming(value: boolean)
	if state.aiming == value then
		return
	end
	state.aiming = value

	--[[ SetAimState is what the server's cone reads, so it goes out immediately
	     rather than on a timer. It is a discrete edge, not a stream: toggling it
	     costs one packet per press, which is nothing. ]]
	if state.sentAiming ~= value then
		state.sentAiming = value
		Remotes.Event.SetAimState:FireServer(value)
	end

	local camera = Registry.find("CameraController")
	if camera then
		camera:setAiming(value)
	end
	local viewmodel = Registry.find("ViewmodelController")
	if viewmodel then
		viewmodel:setAiming(value)
	end
end

--[[ The last few shove times, the same ring MeleeService keeps. The server
     slows a fatigued player to FatigueCooldown; with only the plain cooldown
     here, a player shoving out of a horde saw arm thrusts the server had
     refused, which moved nobody. ]]
local shoveTimes: { number } = table.create(GameConfig.Shove.FatigueShoves, -math.huge)
local shoveCursor = 0

function WeaponController:shove()
	local now = os.clock()
	if now < state.nextShoveAt or not canAct() then
		return
	end
	local oldest = shoveTimes[(shoveCursor % GameConfig.Shove.FatigueShoves) + 1]
	if
		now - oldest < GameConfig.Shove.FatigueWindow
		and now < state.lastShoveAt + GameConfig.Shove.FatigueCooldown
	then
		return
	end
	shoveCursor = (shoveCursor % GameConfig.Shove.FatigueShoves) + 1
	shoveTimes[shoveCursor] = now
	state.lastShoveAt = now
	state.nextShoveAt = now + GameConfig.Shove.Cooldown

	local origin, direction = cameraRay()
	Remotes.Event.Shove:FireServer({ origin = origin, direction = direction })

	local viewmodel = Registry.find("ViewmodelController")
	if viewmodel then
		viewmodel:onShove()
	end
end

--[[
	A bomb leaves the hand: the arm and the whoosh, on the frame of the press, for
	InputController, which asks the server for the throw in the same breath. The bomb is
	the server's and is in the air a round trip later.

	Not for a slot with nothing in it, nor for anybody the server would refuse
	(ProjectileService:throw), and once a bomb: until the slot has been seen to empty, a
	second press is a throw that is not going to happen. Wally is set down and not thrown.
]]
function WeaponController:onThrow()
	local item = Attributes.get(player, LA.ThrowableId, "")
	local survivor = survivorState()
	local now = os.clock()
	if
		item == ""
		or item == Enums.Throwable.Wally
		or now < state.nextThrowAt
		or (survivor ~= STATE.Healthy and survivor ~= STATE.Hurt)
		or isWalrus()
		or not canAct()
	then
		return
	end
	state.nextThrowAt = now + math.max(reconcileGrace(), 1)
	-- The bat's: the thing that is swung is an arm.
	playLocal(AudioConfig.meleeSwing(Enums.Weapon.BaseballBat))
	local viewmodel = Registry.find("ViewmodelController")
	if viewmodel then
		viewmodel:onThrow(slotInHand() == Enums.Slot.Throwable)
	end
end

-- ── reads, for the HUD and the crosshair ────────────────────────────────────

function WeaponController:getWeaponId(): string?
	return state.weaponId
end

function WeaponController:getDefinition(): any
	return state.definition
end

--[[ Predicted magazine and reserve. Reserve is -1 for a weapon with an infinite
     one (every pistol), which the ammo counter should render as a symbol rather
     than as a number. ]]
function WeaponController:getAmmo(): (number, number)
	return state.ammo, state.reserve
end

function WeaponController:isAiming(): boolean
	return state.aiming
end

function WeaponController:isReloading(): boolean
	return state.reload ~= nil
end

--[[ Set from the settings panel. A press already waiting is dropped: what it
     meant has just changed under it. ]]
function WeaponController:setHoldToReload(value: boolean)
	state.holdToReload = value
	state.reloadPressedAt = 0
end

--[[ Whether the last press of the reload button was too short to reload with HOLD
     TO RELOAD on, and recent. The HUD says so: with nothing said, a tap out of
     habit looks like a button that has stopped working. ]]
function WeaponController:wantsReloadHint(): boolean
	return os.clock() < state.reloadHintUntil
end

--[[
	How far the load step now running has got, 0-1, or -1 when nothing is
	reloading.

	For a magazine reload that is the whole reload. For a shell-fed gun it is the
	one shell going in right now, so the bar ticks once per shell alongside the
	count climbing — which is both what the player is actually waiting on and
	what a single bar spanning the whole reload would misrepresent, since a
	shotgun reload can be cancelled after any shell. The tail (pump, ready)
	reports 1: the ammo is already in the gun by then. How far that has got is the
	second number, or -1 before it, for the hands (Weapon/GunMotion).
]]
function WeaponController:getReloadProgress(): (number, number)
	local reload = state.reload
	local definition = state.definition
	if not reload or not definition then
		return -1, -1
	end
	if reload.phase ~= "Load" then
		return 1, math.clamp(reload.timer / math.max(reloadTimeFor(definition), 1e-3), 0, 1)
	end
	local step = if reload.perShell then shellTimeFor(definition) else reloadTimeFor(definition)
	if step <= 0 then
		return 1, -1
	end
	return math.clamp(reload.timer / step, 0, 1), -1
end

--[[ What just moved on the gun in hand, for the ear: a gun whose pieces move by themselves
     (Weapon/GunMotion) is heard when it is seen to do it. ]]
function WeaponController:onGunMoved(event: string)
	if event == "Shells" then
		playShell(cue(state.definition, "ShellInsert"))
		if state.reload then
			state.reload.heard = true
		end
	elseif event == "Cocked" or event == "Open" then
		-- (The catch of a lid is as small a click as a hammer's.)
		playLocal(cue(state.definition, "Cock"))
	elseif event == "Rack" then
		playLocal(cue(state.definition, "Bolt"))
	elseif event == "Unscrewed" or event == "Gas" or event == "Lit" or event == "Taken" then
		-- (The bottle, the valve and the flame of a lantern, and a rocket out of its strap.)
		playLocal(cue(state.definition, event))
	elseif event == "Shut" or event == "MagIn" then
		playLocal(cue(state.definition, "MagIn"))
		if state.reload then
			state.reload.shut = true
		end
	end
end

function WeaponController:isFiring(): boolean
	return state.firing
end

function WeaponController:getActiveSlot(): string
	return state.slot
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function WeaponController:init()
	--[[ Every attribute that can change what is in the player's hands or what it
	     has in it.

	     MeleeId was missing, and it is a real gap rather than a tidiness one:
	     activeWeaponId reads it, so picking a different melee off the floor while
	     the melee slot is selected changes what should be drawn — and nothing
	     told this function to look, so the old one stayed in frame until the next
	     slot switch.

	     The three consumable ids are deliberately NOT here. Nothing on the client
	     draws them: the medkit, the pills and the throwable a player sees in
	     their own hands are the SERVER's hands mount, left visible to its owner
	     because no viewmodel is standing in for it — see hideOwnWorldWeapon. The
	     server rebuilds that mount from its own loadout signal, so watching the
	     ids here would be a refresh with nothing to refresh. ]]
	local WATCHED = {
		LA.ActiveSlot,
		LA.PrimaryId,
		LA.SecondaryId,
		LA.MeleeId,
		-- What is on them. Written before the id, so a new gun is built once, with its parts.
		LA.PrimaryBuild,
		LA.SecondaryBuild,
		LA.PrimaryTag,
		LA.SecondaryTag,
		LA.PrimaryAmmo,
		LA.SecondaryAmmo,
		LA.SecondaryReserve,
		LA.PrimaryReserve,
		-- For telling a refill from a reload: see refreshLoadout.
		LA.IsReloading,
		-- A shot was refused, and no ammo changes to say so.
		PA.ShotsHeard,
	}
	for _, name in WATCHED do
		trove:connect(player:GetAttributeChangedSignal(name), function()
			refreshLoadout(false)
		end)
	end

	--[[
		Whether the last state we saw was one that takes the gun away.

		The force-refresh below used to run on EVERY edge of this attribute, on
		the reasoning in its old comment — "going down swaps the weapon out from
		under us". That is true of going down and of nothing else, and this
		attribute also carries Hurt and Healthy, which change nothing about what
		is in your hands.

		A forced refresh is not a re-read. It sets `switched` true whether or not
		anything switched, and the switch path ends a reload, kills the weapon
		loop and clears the firing flag. So crossing the hurt line MID-RELOAD
		killed the client's half of that reload while the server carried on with
		its own: you heard the magazine come out on the frame you pressed R, then
		never heard it go back in — the client's own cues live in stepReload,
		which had stopped — and got the server's copy a round trip later, off
		your own body, positional and rolled off instead of flat and immediate.
		The viewmodel dropped the pose early, the HUD kept the word RELOADING lit
		over a bar that had vanished, a shotgun's per-shell clicks stopped while
		its ammo count kept climbing, and a flamethrower's sustained loop was cut
		dead mid-burst.

		ADRENALINE IS THE RELIABLE WAY TO SEE IT, which is why it was reported as
		a pair. Twenty-five temporary health carries a hurt survivor back over
		HurtThreshold on the frame the shot goes in, and the same twenty-five
		drains back under it a few seconds later — two crossings per shot, each
		landing on whatever reload happens to be in flight.

		So the force is spent on the transition that actually justifies it, and
		every other edge gets the ordinary re-read, which still notices a real
		weapon change because it compares the ids.
	]]
	local wasBlocked = CANNOT_FIRE[survivorState()] == true
	local wasDown = survivorState() == STATE.Incapacitated

	trove:connect(player:GetAttributeChangedSignal(PA.State), function()
		local survivor = survivorState()
		local blocked = CANNOT_FIRE[survivor] == true
		-- On the floor with the same pistol in hand, a press from before it is not one to keep.
		local down = survivor == STATE.Incapacitated
		if blocked or down ~= wasDown then
			state.clickAt = 0
			state.refillAt = 0
		end
		wasDown = down
		if blocked then
			state.firing = false
			setWeaponLoop(nil, false)
			state.spinReadyAt = 0
			state.spunUntil = 0
			endReload(false)
			WeaponController:setAiming(false)
		end
		local changed = blocked ~= wasBlocked
		wasBlocked = blocked
		-- Going down, or getting back up, swaps the weapon out from under us.
		refreshLoadout(changed)
	end)
	-- The bomb has left the slot, or another has been picked up.
	trove:connect(player:GetAttributeChangedSignal(LA.ThrowableId), function()
		state.nextThrowAt = 0
	end)
	-- Whatever a round is on its way to, a trigger pulled before it was not meant for after it.
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		state.clickAt = 0
	end)
end

function WeaponController:start()
	local input = Registry.get("InputController")
	local Action = input.Action

	trove:add(input:onBegan(Action.Fire):connect(function()
		state.firing = true
		--[[ Only for a gun that can actually fire now. The roar and the hum
		     started on every press, over dry clicks, from a turret seat and
		     inside a walrus. ]]
		if state.definition and state.ammo > 0 and not state.reload and not isWalrus() and canAct() then
			setWeaponLoop(state.definition, true)
		end
		fireOnce(true)
	end))
	trove:add(input:onEnded(Action.Fire):connect(function()
		state.firing = false
		setWeaponLoop(nil, false)
		--[[ The other half of the press. A Tool written against a held trigger
		     is entitled to the end of it, and Deactivate is how Roblox says so. ]]
		local definition = state.definition
		if definition and definition.nativeTool then
			local tool = equippedTool()
			if tool then
				tool:Deactivate()
			end
			return
		end
		--[[
			A charge in progress is NOT cancelled here, and that is the decision
			that makes the weapon playable.

			Cancelling on release was the obvious reading of "hold to charge" and
			it is wrong for this gun, because the instinct with a slow weapon is
			to TAP it. Tapping a cancel-on-release charge fires nothing, ever —
			press, charge starts, release a tenth of a second later, nothing
			happens, and the player concludes the gun is broken while listening to
			it charge over and over.

			So the press is the commitment. Let go and the shot still lands a
			third of a second later, aimed wherever you are looking when it does.
			Which is also what removes the reason to cancel in the first place:
			there is no held charge to pre-load from cover, because a charge
			always discharges.
		]]
	end))

	trove:add(input:onBegan(Action.Aim):connect(function()
		--[[ Nothing aims from a body that cannot fire. While dead or watching,
		     AIM is the spectate camera's back arrow (UI/SpectateController
		     listens to the same press): turning aiming on here would latch
		     the touch pad's AIM toggle, so every other tap went to the toggle
		     instead of the camera, and a defib brought the player back aiming.

		     Nor from a turret, where holding the right mouse button turns the
		     view and the turret with it. The gun in hand is put away there, and
		     its sights zoomed the picture in on every turn. ]]
		if CANNOT_FIRE[survivorState()] or Attributes.get(player, PA.ManningTurret, false) == true then
			return
		end
		WeaponController:setAiming(true)
	end))
	trove:add(input:onEnded(Action.Aim):connect(function()
		WeaponController:setAiming(false)
	end))
	-- Sitting down in a turret lowers the sights. On the touch pad AIM stays on
	-- until it is tapped again, so they would have stayed up the whole time.
	trove:connect(player:GetAttributeChangedSignal(PA.ManningTurret), function()
		WeaponController:setAiming(false)
	end)

	trove:add(input:onBegan(Action.Reload):connect(function()
		state.reloadHintUntil = 0
		if state.holdToReload then
			state.reloadPressedAt = os.clock()
		else
			WeaponController:beginReload()
		end
	end))
	trove:add(input:onEnded(Action.Reload):connect(function()
		if state.reloadPressedAt > 0 then
			state.reloadPressedAt = 0
			-- Only for a press a longer one would have made something of.
			if canReload() then
				state.reloadHintUntil = os.clock() + RELOAD_HINT
			end
		end
	end))
	-- Reaching for another gun ends the hold on this one and brings that one up, now
	-- and not a round trip later. If the server is not having it, this one comes back.
	if input.slotAsked then
		trove:add(input.slotAsked:connect(function()
			state.reloadPressedAt = 0
			state.clickAt = 0
			refreshLoadout(false)
		end))
		trove:add(input.slotDropped:connect(function()
			refreshLoadout(false)
		end))
	end
	--[[ And reaching for a medkit, a friend or a bomb is the end of a shot that has not gone
	     yet: it would go off in the middle, and a shot puts a medkit away again. ]]
	for _, other in { Action.UseItem, Action.Heal, Action.Interact, Action.Throw } do
		trove:add(input:onBegan(other):connect(function()
			state.clickAt = 0
			state.refillAt = 0
		end))
	end
	trove:add(input:onBegan(Action.Shove):connect(function()
		WeaponController:shove()
	end))
	--[[ Action.Melee is a SLOT key now, handled entirely in InputController: it
	     draws the melee or puts it away. Swinging is what the trigger does while
	     it is out, through fireOnce's `fireMode == "Melee"` branch. It used to be
	     bound here and called swingMelee() directly, which meant pressing V with a
	     rifle in hand sent the server a swing carrying a rifle's definition. ]]

	--[[ Sprinting cancels the sights. You cannot run and aim, and letting the
	     player try is how they end up doing neither. In a slide it asks for the run
	     that comes after it, and the sights stay up.

	     And they come back up when the run is over, if AIM is still held: a finger that
	     never left the button had to let go and press again. Over is when nobody asks
	     for it any more, which with TOGGLE SPRINT is the second press and not the end
	     of the first. A swap and a shove never lowered them. ]]
	local function aimAgain()
		if
			input:isDown(Action.Aim)
			and not input:wantsSprint()
			and not CANNOT_FIRE[survivorState()]
			and Attributes.get(player, PA.ManningTurret, false) ~= true
		then
			WeaponController:setAiming(true)
		end
	end
	trove:add(input:onBegan(Action.Sprint):connect(function()
		if input:wantsSprint() and not isSliding() then
			WeaponController:setAiming(false)
		end
		aimAgain()
	end))
	trove:add(input:onEnded(Action.Sprint):connect(aimAgain))

	refreshLoadout(true)

	--[[ One connection for the whole controller: held-auto fire, the reload
	     clock, the pump, and the slow half of ammo reconciliation. ]]
	trove:connect(RunService.Heartbeat, function(dt: number)
		local now = os.clock()
		local definition = state.definition

		if definition and definition.nativeTool then
			guardNativeTool(definition)
		end

		--[[ The pogo cap, here because THIS machine owns the character's physics.
		     The pack's slingshot and rocket launch through their own scripts,
		     which have no cap, and a server-side clamp is overwritten by the
		     owner's next physics packet. WeaponConfig says why the cap is not
		     optional: launched off the map, the Director aims the horde at
		     nothing. Only upward speed is touched. ]]
		local pogo = definition and definition.nativeTool and definition.pogo
		local cap = pogo and pogo.maxUpSpeed
		if typeof(cap) == "number" and cap > 0 then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local velocity = root.AssemblyLinearVelocity
				if velocity.Y > cap then
					root.AssemblyLinearVelocity = Vector3.new(velocity.X, cap, velocity.Z)
				end
			end
		end

		-- HOLD TO RELOAD: the button has been down long enough.
		if state.reloadPressedAt > 0 and now - state.reloadPressedAt >= RELOAD_HOLD then
			state.reloadPressedAt = 0
			WeaponController:beginReload()
		end

		if state.reload then
			--[[ The server can refuse a reload we optimistically started — a
			     throttled request, a pickup that changed the weapon, going down
			     mid-reload. IsReloading is its answer; once a round trip has
			     passed and it still says no, the local mirror is wrong and is
			     dropped rather than left to finish into a magazine that never
			     filled. No shot has been fired since, so the server's count stands,
			     lower or higher. ]]
			local serverReloading = Attributes.get(player, LA.IsReloading, false)
			if not serverReloading and now - state.reload.startedAt > reconcileGrace() then
				endReload(false)
				refreshLoadout(false)
			else
				stepReload(dt)
			end
		end

		--[[ The last round went out on a tap. A held trigger clicks on the empty gun and
		     reloads by that; a finger that is up again had to click once more to get one.
		     Not over a medkit, which a reload puts away. ]]
		if state.refillAt > 0 and now >= state.refillAt then
			state.refillAt = 0
			if state.ammo <= 0 and not state.firing and Attributes.get(player, PA.Healing, "") == "" then
				WeaponController:beginReload()
			end
		end

		if state.pumpAt > 0 and now >= state.pumpAt then
			state.pumpAt = 0
			playLocal(cue(definition, "Pump"))
			local viewmodel = Registry.find("ViewmodelController")
			if viewmodel then
				viewmodel:onPump()
			end
		end

		--[[ `spinReadyAt` keeps this running after the trigger is released, which
		     is the whole of the fire-and-forget rule above: a charge that has
		     started has to reach a shot, and the only thing that drives one is
		     this loop. Zero on every weapon without a capacitor, so nothing else
		     in the roster notices. ]]
		if definition and definition.fireMode == "Auto" and (state.firing or state.spinReadyAt > 0) then
			fireOnce()
		elseif state.clickAt > 0 then
			-- The press that was a little early: see keepPress.
			local swings = definition ~= nil and definition.fireMode == "Melee"
			if not pressStands(now, dt) then
				state.clickAt = 0
			elseif swings then
				if now >= state.nextSwingAt then
					state.clickAt = 0
					-- As the press it was, which is what a lunge is judged by.
					swingMelee(true)
				end
			elseif now >= state.nextFireAt and (state.ammo > 0 or not state.reload) then
				state.clickAt = 0
				fireOnce()
			end
		elseif state.firing and definition then
			--[[
				── ONE OF THESE TWO IS WRONG FOR A NATIVE TOOL, AND ONLY ONE ────
				Both branches reach past fireOnce, so the guard inside it does not
				cover them — but they do not need the same answer.

				The empty click is RIGHT now that these carry this game's
				magazine. It was wrong while they carried none, because state.ammo
				sat at zero forever and a working gun clicked "empty" at you once
				per frame over the top of its own firing sound. With a real count
				behind it, an empty native tool should click like anything else.
			]]
			if definition.fireMode == "Melee" then
				--[[ Not for the Sword: it is fireMode "Melee" AND a native tool,
				     so this called swingMelee every frame while the trigger was
				     held — a remote per tick, refused one at a time by a server
				     whose SwordScript had already handled the press. ]]
				if not definition.nativeTool then
					swingMelee()
				end
			elseif state.ammo <= 0 and now >= state.nextFireAt and not isWalrus() then
				-- Semi and Pump fire once per press, but an empty gun still has
				-- to keep telling you it is empty while you hold the trigger.
				dryFire()
			end
		end

		--[[ An update that was not believed when it came, read again: one that landed
		     in the middle of a reload has nothing after it to say so. Only runs while
		     there is one, so a player who is not shooting does no work here at all. ]]
		if state.pendingReconcile and not state.reload and now - state.lastPredictAt >= reconcileGrace() then
			refreshLoadout(false)
		end
	end)
end

--[[ Seeded by the bootstrap once RequestInitialState returns. Nothing in the
     payload changes a weapon, but a fresh join has to read its loadout once
     rather than wait for the first attribute to change. ]]
function WeaponController:onInitialState(_payload: any)
	refreshLoadout(true)
end

function WeaponController:destroy()
	trove:destroy()
end

Registry.register("WeaponController", WeaponController)

return WeaponController
