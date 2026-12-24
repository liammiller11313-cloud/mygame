--!strict
--[[
	LifelineController — a teammate who needs you, and the stamp that says you
	came.

	Saving each other is what a co-op horde game IS, and until this the save had
	no beat on the HUD at all. A teammate went down somewhere behind you and the
	interface said so with a pulsing panel in the bottom-left corner and an
	outline you could only see by already facing them. Whoever pulled a Hunter
	off a friend saw exactly what they would have seen shooting one in an empty
	room. This file is both halves of that: the BEACON that tells you who needs
	you and which way, and the SAVED stamp that tells both people when it is
	done.

	── THE BEACON ──────────────────────────────────────────────────────────────
	A teammate who is DOWN, HANGING from a ledge or PINNED gets a beacon. While
	they are on the screen it stands over them, walls or no walls; while they are
	not (their head outside the middle 80% of it, or behind you) it is on a ring
	around the crosshair, on the bearing they are at. It is

	  * a 28 px square with round corners, its 2 px line in their identity colour
	    (Identity) — the colour says WHO;
	  * a glyph inside it — a medic cross for down or hanging, a red ! for
	    pinned — which says WHAT;
	  * a 28 x 4 bar under it that fills as somebody revives them;
	  * and a caption outside it: their name, and DOWN · 24m, HANGING · 24m or
	    HUNTER · 24m, the special in red because a pin is the one thing up here
	    that is killing somebody right now. While somebody is getting them up it
	    is UP IN 3 · 24m instead (UI/HelpClock).

	It used to be for somebody off the screen and nobody else, because a teammate
	in view already has an outline through every wall in the map. The outline
	says where they are and nothing more: at any distance it is a few pixels of
	the same colour a healthy teammate behind that wall is drawn in, so turning
	to face your friend took away the only thing that said they needed you. What
	keeps the beacon out of your way is that it stands above the body and not on
	it, that near the crosshair it fades (Nametag.ReticleAlpha), so it never hides
	what you are shooting at, and that within Lifeline.HideInside studs it goes:
	you are there.

	A DEAD teammate gets one too, DEAD · 24m, but only while I am carrying a
	defibrillator and only for a body it would work on. Without one there is
	nothing to be done for them and nothing to point at.

	Somebody a long way from everybody (Survivors/Strays) has one as well, with a
	person in it and ALONE · 84m. On their own screen the friend nearest to them has
	one, his name and how far, and that is the only one of these they get: it is the
	way back. Both are fainter than a call for help, hold still, and are the first
	to give up their place.

	Four at most, worst first: pinned, then down, then hanging, then dead, then
	alone, then nearest. A pinned teammate breathes twice as fast as a downed one, in step
	with the pulse on their panel; a dead one holds still, being in no hurry.

	When it ends, it ends in a way that says how. A revive scales the cross up
	and away; a shove or a kill that frees a pin lets the beacon go; a death
	flattens the cross to a single bar, turns the beacon red, and holds it for
	a moment before it fades, and the one that says they can be brought back pops
	in after it. Going down plays UI.TeammateDown, and so does being pinned, at most
	once every Lifeline.DownCooldown so a Tank landing on three people is one sound.

	── WALLY ───────────────────────────────────────────────────────────────────
	The fifth beacon in the pool is Wally's. When the night-light on the floor is
	being clawed (his FL_WallyHealth dropping), a beacon with a bulb in it stands
	over him, or points at him while he is off the screen, with his health under
	it. The bulb
	flickers the way the title's LIGHT does — TitleFlicker, run faster and
	dipping deeper as he weakens — and the beacon goes Lifeline.WallyLinger
	after the last hit, or the moment somebody picks him up. If he breaks, his
	name is struck through in red, the bulb gutters out, and the beacon fades.

	── WHERE IT DRAWS ──────────────────────────────────────────────────────────
	Over a body, the square's middle is BODY_LIFT above their head, held on the
	screen between the TopStack and the subtitles, with its caption above it, or
	below it where the TopStack is in the way. Between there and the ring it
	slides, in SLIDE_TIME.

	The ring is Lifeline.Radius (206): outside the damage ring (130), the
	waypoint arrow (156) and the waypoint's caption (182). The bearing is the
	damage ring's own — the yaw-only camera frame and the guard for something
	straight overhead — so a mark on any ring in this game points the same way.
	On a short screen (Stage.isCompact) the ring flattens to an ellipse CompactRy
	of the height tall, and every beacon is clamped below the whole TopStack and
	above the subtitles. A caption normally sits on the outside of the ring; a
	beacon that was clamped, or that sits in the bottom quarter of the screen, or
	whose caption would cross either clamp line, puts it on the inside instead.
	Two beacons on nearly the same bearing are pushed a little apart, and a
	caption that would land on a higher-ranked one's is not drawn.

	On UITheme.DisplayOrder.Lifeline (7): UNDER the HUD and the wave poster, on
	purpose. A beacon is a pointer to somebody, and wherever it happens to cross
	something being read, the thing being read wins. Nothing on it is Active or
	Selectable, so it never takes a tap, a click or a D-pad press.

	── THE PIECES ──────────────────────────────────────────────────────────────
	UI/LifelineBeacon is how one beacon looks; this decides who it is for, where
	it goes and how it comes and goes.

	── THE STAMP ───────────────────────────────────────────────────────────────
	UI/LifelineStamp draws it; this decides when: on Remotes.Rescued, which is the
	server's own record of who did it, for a revive, a pull from a ledge, a defib, a
	closet and a special shoved or shot off somebody. Rescuer at 0.63 with what it was
	worth, rescued at 0.58, and the newest replaces the one on screen.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	Fades only. A beacon fades in rather than popping, does not breathe, goes
	from the ring to a body in one step rather than sliding, and leaves by
	fading; the cross of a death fades out rather than collapsing; Wally's bulb
	holds steady (dimmer as he weakens) instead of flickering; the stamp fades in
	rather than slamming. Every colour, number, bar and sound is unchanged.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	Five beacons and one stamp, built in init and never added to. Teammates are
	followed through their attributes, so nothing is polled for the state of
	somebody who is fine. The one RenderStepped returns on its first line while
	nobody is in trouble, Wally has not been hit and no stamp is up — most of
	every round — and while something is drawn, a property is written only when
	its value has changed. It never writes to a survivor panel: those belong to
	HudController and UI/BarFx.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Rivals = require(Shared.Util.Rivals)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local WallyConfig = require(Shared.Config.WallyConfig)

local HelpClock = require(script.Parent.HelpClock)
local Identity = require(script.Parent.Identity)
local LifelineBeacon = require(script.Parent.LifelineBeacon)
local LifelineStamp = require(script.Parent.LifelineStamp)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TouchLayout = require(script.Parent.TouchLayout)
local TitleFlicker = require(script.Parent.TitleFlicker)
local TopStack = require(script.Parent.TopStack)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local INDICATOR = UITheme.DamageIndicator
local LIFE = UITheme.Lifeline
local MOTION = UITheme.Motion
local NAMETAG = UITheme.Nametag
local OUTLINE = UITheme.Outline

local CUE = AudioConfig.UI
local GA = Attributes.Game
local LA = Attributes.Loadout
local PA = Attributes.Player
local WA = Attributes.Wally
local STATE = Enums.SurvivorState

local VERSUS = GameModeConfig.Modes.Versus

--[[ On a dead survivor's body from their death until it is taken away
     (SurvivorService). It is what their REVIVE prompt goes by as well. ]]
local BODY_TAG = "FL_SurvivorBody"

local SIDES = LifelineBeacon.SIDES
local BLOCK_ABOVE = LifelineBeacon.BLOCK_ABOVE
local BLOCK_BELOW = LifelineBeacon.BLOCK_BELOW

-- ── geometry ────────────────────────────────────────────────────────────────

-- Four teammates and Wally: the last beacon in the pool is always his.
local TEAM_SLOTS = LIFE.Pool - 1
local WALLY_SLOT = LIFE.Pool

--[[ "TopStack.top('Event') + 32": the event card is 31 tall, so this is the
     first pixel under the whole stack whatever it is holding. A beacon's
     square never rises above it. ]]
local CLEAR_BELOW_STACK = 32

--[[ Past this much sideways, a caption goes beside its beacon rather than
     above or below it: about 37 degrees either side of straight up or down. ]]
local SIDE_SPLIT = 0.6
-- A beacon this far down the screen keeps its caption on the inside of the ring.
local LOWER_QUARTER = 0.75

--[[ How much further in a teammate's head has to come before their beacon leaves
     the ring for them — on top of Lifeline.OnScreenInset. Without it, somebody
     lying right at the edge of the frame would send the beacon back and forth
     with every sway of the camera, and pop Wally's in and out. ]]
local SCREEN_HYSTERESIS = 0.02

--[[ And the same for Lifeline.HideInside, in studs: a beacon already up holds
     until its teammate is inside the line, but a new one waits until they are
     this much further out. Holding off the horde with somebody down just
     behind you is exactly where the line sits, and a fight moves you across
     it a step at a time; without this, every step in that outlasted the fade
     let the beacon go, and every step back out popped it in again at
     Lifeline.Pop. One stud, not more, because walking away from them should
     still bring their beacon back at once. ]]
local DISTANCE_HYSTERESIS = 1

--[[ Two beacons are never drawn closer than this on the ring — about the width
     of one, at the desktop radius. The higher-ranked one stays on its true
     bearing; the other moves aside by the difference. ]]
local MIN_SEPARATION = math.rad(9)

--[[ Over a body: how far above the head the square's middle stands, which leaves
     the bar clear of the hair, and how near the sides of the screen it goes. ]]
local BODY_LIFT = 34
local BODY_MARGIN = 24

-- Between a beacon and the card of somebody who is held or down, and between one and the pad.
local CARD_GAP = 6
local PAD_GAP = 4

-- ── timing ──────────────────────────────────────────────────────────────────

-- "Revived: the cross scales 1 -> 1.8 and fades over 0.25 s."
local REVIVE_TIME = 0.25
local REVIVE_SCALE = 1.8
-- "Freed from a pin: the beacon fades over 0.2 s."
local FREED_TIME = 0.2
-- How long a dead teammate's red beacon takes to fade once its hold is over.
local DEAD_FADE = MOTION.Normal
--[[ How often a beacon asks again how its teammate's name and colour are drawn.
     The colour is the server's and hardly ever changes, but the palette is a
     setting; once a second is soon enough and costs nothing. ]]
local TONE_REFRESH = 1
-- From the ring to the body, or back.
local SLIDE_TIME = 0.15
-- And to fade for the crosshair, or come back from it.
local DIM_TIME = 0.15

--[[ The two that are about being apart: a friend who is on his own, and the friend I am
     to go back to. And how strong they are beside somebody who needs help. ]]
local ALONE = "Alone"
local FRIEND = "Friend"
local APART: { [string]: boolean } = table.freeze({ [ALONE] = true, [FRIEND] = true })
local APART_DIM = 0.75

--[[ Which trouble outranks which, for the four slots: a pin is killing somebody
     NOW, a down bleeds out over a minute, a ledge holds for a while before it
     becomes a down, and the dead can wait. Nearest breaks the tie. ]]
local RANK: { [string]: number } = table.freeze({
	Pinned = 0,
	Incapacitated = 1,
	LedgeHanging = 2,
	Dead = 3,
	Friend = 4,
	Alone = 4,
})

-- ── state ───────────────────────────────────────────────────────────────────

type Beacon = LifelineBeacon.Beacon

--[[ One teammate, followed through their attributes from the moment they join.
     `trouble` and `kind` are what the beacon is about; `exit` is how the
     trouble ended, for a beacon that is still on screen to play out. The rest
     is this frame's measurements, taken once a frame at most; `x` and `y` are
     where their head is on the screen, in reference pixels, and mean nothing
     while `offscreen`. ]]
type Track = {
	player: Player,
	trove: Trove.Trove,
	state: string,
	pinned: string,
	-- The last kind that pinned them, for the caption: PinnedBy can clear a frame before State does.
	pinnedKind: string,
	progress: number,
	trouble: boolean,
	kind: string,
	exit: string,
	model: Model?,
	head: BasePart?,
	position: Vector3,
	located: boolean,
	offscreen: boolean,
	distance: number,
	angle: number,
	bearing: boolean,
	x: number,
	y: number,
	measured: number,
	wanted: boolean,
	slot: Beacon?,
}

local LifelineController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local gui: ScreenGui? = nil

local state = {
	visible = true,
	cinematic = false,
	-- When UI.TeammateDown may next play.
	downCueAt = 0,
	-- Whether I could bring somebody back right now. See onOwnKit.
	defib = false,
}

local tracks: { [Player]: Track } = {}
-- How many tracks are in trouble right now: the frame loop's first question.
local troubleCount = 0
-- How many beacons are not idle: the frame loop's second.
local busyBeacons = 0

local beacons: { Beacon } = {}

-- Reused every frame: the teammates who want a beacon, worst first.
local candidates: { Track } = {}
local candidateCount = 0
-- Reused every frame: the beacons on screen, in rank order, and their captions' boxes.
local drawn: { Beacon } = {}
local captionBoxes: { number } = table.create(LIFE.Pool * 8, 0)

--[[ This frame's view of the world, filled once at the top of any frame that
     draws something. Reference pixels throughout. ]]
local view = {
	frame = 0,
	viewport = Vector2.zero,
	width = 0,
	height = 0,
	compact = false,
	-- The band a beacon's block must stay inside: under the TopStack, over the subtitles.
	top = 0,
	bottom = 0,
	-- Where distances are measured from: my body, or the camera when I have none.
	eye = Vector3.zero,
	-- The camera's yaw-only frame, for bearings.
	yaw = CFrame.identity,
}

local wally = {
	model = nil :: Model?,
	connection = nil :: RBXScriptConnection?,
	health = 0,
	maxHealth = WallyConfig.MaxHealth,
	-- os.clock() at which the last hit stops counting: Lifeline.WallyLinger after it.
	armedUntil = 0,
	-- His health reached 0 and the beacon has not yet been told.
	smashed = false,
	position = Vector3.zero,
	located = false,
	offscreen = false,
	distance = 0,
	-- Where on the screen, as a Track has it.
	x = 0,
	y = 0,
	flicker = TitleFlicker.new(),
	-- TitleFlicker's clock, run faster as he weakens so the dips come sooner.
	flickerClock = 0,
}

-- ── small pieces ────────────────────────────────────────────────────────────

local function shown(): boolean
	return state.visible and not state.cinematic
end

local function readState(target: Player): string
	local value = target:GetAttribute(PA.State)
	return if typeof(value) == "string" then value else STATE.Spectating
end

local function readPinned(target: Player): string
	local value = target:GetAttribute(PA.PinnedBy)
	return if typeof(value) == "string" then value else ""
end

local function readNumber(instance: Instance, name: string, default: number): number
	local value = instance:GetAttribute(name)
	if typeof(value) == "number" and value == value then
		return value
	end
	return default
end

-- "+40 XP, +$25", either half alone, or "" for a rescue that paid nothing.
local function worthOf(payload: any): string
	local parts = {}
	local xp, dollars = tonumber(payload.xp) or 0, tonumber(payload.dollars) or 0
	if xp > 0 then
		table.insert(parts, string.format("+%d XP", xp))
	end
	if dollars > 0 then
		table.insert(parts, string.format("+%s%d", EconomyConfig.Symbol, dollars))
	end
	return table.concat(parts, ", ")
end

local function stampSaved(rescued: Player, worth: string)
	if shown() then
		local line = string.upper(rescued.DisplayName)
		local hold = if worth ~= "" then LIFE.WorthHold else LIFE.StampHold
		LifelineStamp.show(line, Identity.color(rescued), LIFE.StampY, hold, worth)
	end
end

local function creditSaved(rescuer: Player)
	if shown() then
		local line = "BY " .. string.upper(rescuer.DisplayName)
		LifelineStamp.show(line, Identity.color(rescuer), LIFE.CreditY, LIFE.CreditHold, "")
	end
end

--[[
	Whether `other` is somebody this player would go and get. Everybody but
	me, outside Versus. In Versus, only my own side, and nobody at all while I
	am playing the infected — a beacon pointing an infected player at every
	downed survivor would be a wallhack with a name on it.

	Both sides are read off Attributes.Player.VersusRole, the server's word on
	each Player, and not from VersusTeamChanged. A remote is history: one fired
	before this script was listening went to whichever controller connected
	first, so a player who joined a match in progress never heard their own
	side here, took themselves for a survivor, and as an infected ghost got a
	name and a bearing for every survivor who went down. The mode is still
	asked first, because the roles outlive a match ("sides kept" for the next
	one on the same server) and a Classic round after it must not read them.
]]
local function isTeammate(other: Player): boolean
	if other == player then
		return false
	end
	-- EVERY MAN FOR THEMSELVES: there is no team, and everything about one asks here.
	if Rivals.isOn() then
		return false
	end
	if Workspace:GetAttribute(GA.Mode) ~= VERSUS then
		return true
	end
	local mine = player:GetAttribute(PA.VersusRole)
	if mine == Enums.Team.Infected then
		return false
	end
	local theirs = other:GetAttribute(PA.VersusRole)
	return theirs == nil or theirs == mine
end

-- ── claiming and letting go ─────────────────────────────────────────────────

--[[ Puts a beacon up for `track` (nil for Wally). It pops in from
     Lifeline.Pop at full strength — the pop itself lands in the beacon's
     stepPunch, so its first frame is the whole of it — or, under Reduce
     Motion, fades in from nothing. Everything a previous owner left on it is
     put back first. ]]
local function claim(beacon: Beacon, track: Track?)
	if beacon.mode == "idle" then
		busyBeacons += 1
	end
	beacon.owner = track
	if track then
		track.slot = beacon
		-- However their last trouble ended, there was no beacon up to show it.
		track.exit = ""
		beacon:setName(Identity.name(track.player))
	end
	beacon.place = ""
	beacon.near = false
	beacon.dim = 1
	beacon.mode = "live"
	beacon.t = 0
	beacon.toneAt = 0
	beacon.tone = if track then COLOR.Border else COLOR.Accent
	beacon.crossLit = 1
	beacon:resetStatus()
	beacon:setCrossHeight(LIFE.CrossLength)
	beacon:setGlyphScale(1)
	beacon:setCrossTone(COLOR.TextPrimary)
	beacon:showStrike(false)
	beacon:setGlyph(if track then "cross" else "bulb")
	beacon:settle()
	beacon.kick = not UiMotion.isReduced()
	beacon.alpha = if beacon.kick then 1 else 0
	beacon:setShown(true)
end

local function release(beacon: Beacon)
	if beacon.mode ~= "idle" then
		busyBeacons -= 1
	end
	local track: Track? = beacon.owner
	if track and track.slot == beacon then
		track.slot = nil
	end
	beacon.owner = nil
	beacon.mode = "idle"
	beacon.alpha = 0
	beacon:settle()
	beacon:setShown(false)
end

--[[ Starts a beacon leaving in the manner `kind` describes, from wherever its
     fade had got to. A beacon nobody could see simply goes. ]]
local function startExit(beacon: Beacon, kind: string)
	if beacon.alpha <= 0 then
		release(beacon)
		return
	end
	beacon.mode = kind
	beacon.t = 0
	beacon.from = beacon.alpha
	if kind == "dead" then
		--[[ The flatline: the cross loses its upright, and what is left —
		     the bar and the square's stroke — turns the one colour this HUD
		     keeps for something actually wrong. ]]
		beacon:setGlyph("cross")
		beacon:setGlyphScale(1)
		beacon.tone = COLOR.Danger
		beacon:setCrossTone(COLOR.Danger)
		beacon:writeStatus("Dead", "", 0)
	end
end

-- ── where things are ────────────────────────────────────────────────────────

--[[ Where a teammate is: their head, so "off-screen" means what a player would
     mean by it, or their root if a rig has no head. Remembered, so a body that
     is replaced or removed mid-exit is still pointed at where it was. ]]
local function locate(track: Track)
	local character = track.player.Character
	if character ~= track.model then
		track.model = character
		track.head = nil
	end
	local head = track.head
	if character and (head == nil or head.Parent == nil) then
		local found = character:FindFirstChild("Head")
		if not (found and found:IsA("BasePart")) then
			found = character:FindFirstChild("HumanoidRootPart")
		end
		head = if found and found:IsA("BasePart") then found else nil
		track.head = head
	end
	if head and head.Parent then
		track.position = head.Position
		track.located = true
	end
end

--[[
	Off-screen, how far, which way, whether "which way" means anything, and
	where on the screen.

	Off-screen is the head behind the camera, or outside the middle of the
	frame by Lifeline.OnScreenInset — with a little more asked of it to count
	as back on screen while its beacon is up (SCREEN_HYSTERESIS).

	The bearing is OverlayController's damage ring's, kept the same on purpose:
	measured in the camera's yaw-only frame so looking up or down does not skew
	it, and refused for something almost straight above or below, where atan2
	of nothing is zero and zero is a confident arrow at the horizon.
]]
local function measure(
	position: Vector3,
	wasOff: boolean,
	camera: Camera
): (boolean, number, number, boolean, number, number)
	local point = camera:WorldToViewportPoint(position)
	local x = point.X / view.viewport.X
	local y = point.Y / view.viewport.Y
	local off = true
	if point.Z > 0 then
		local inset = if wasOff then LIFE.OnScreenInset + SCREEN_HYSTERESIS else LIFE.OnScreenInset
		off = x < inset or x > 1 - inset or y < inset or y > 1 - inset
	end
	local distance = (position - view.eye).Magnitude
	local relative = view.yaw:PointToObjectSpace(position)
	local flatX, flatZ = relative.X, relative.Z
	local bearing = flatX * flatX + flatZ * flatZ >= INDICATOR.MinDistance * INDICATOR.MinDistance
	return off, distance, math.atan2(flatX, -flatZ), bearing, x * view.width, y * view.height
end

-- Measures a teammate once a frame, however many things ask.
local function measureTrack(track: Track, camera: Camera)
	if track.measured == view.frame then
		return
	end
	track.measured = view.frame
	locate(track)
	if not track.located then
		return
	end
	local off, distance, angle, bearing, x, y = measure(track.position, track.offscreen, camera)
	track.offscreen = off
	track.distance = distance
	track.angle = angle
	track.bearing = bearing
	track.x = x
	track.y = y
end

--[[ Where distances are measured from. My own body while I have one; the
     camera while I am dead or watching somebody else, which is where I am
     actually looking from. ]]
local function eyePosition(camera: Camera): Vector3
	local mine = readState(player)
	local character = player.Character
	if character and mine ~= STATE.Dead and mine ~= STATE.Spectating then
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if rootPart and rootPart:IsA("BasePart") then
			return rootPart.Position
		end
	end
	return camera.CFrame.Position
end

-- Fills `view` for this frame.
local function beginFrame(camera: Camera, viewport: Vector2)
	local factor = ScaleLayer.getFactor()
	view.frame += 1
	view.viewport = viewport
	view.width = viewport.X / factor
	view.height = viewport.Y / factor
	view.compact = Stage.isCompact()
	view.top = TopStack.top("Event") + CLEAR_BELOW_STACK
	view.bottom = view.height - LIFE.BottomClear
	view.eye = eyePosition(camera)

	--[[ Yaw only, exactly as the damage ring does it. The full camera frame
	     tilts with the view; straight up or down, the camera's up vector is
	     the screen's "forward". ]]
	local cframe = camera.CFrame
	local look = cframe.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 1e-3 then
		local up = cframe.UpVector
		forward = Vector3.new(up.X, 0, up.Z) * (if look.Y < 0 then 1 else -1)
	end
	if forward.Magnitude >= 1e-3 then
		cframe = CFrame.lookAt(cframe.Position, cframe.Position + forward.Unit)
	end
	view.yaw = cframe
end

--[[ A point on the ring for `angle` (0 is straight ahead, at the top), and
     whether the clamp had to move it. The ring is a circle on a desktop and an
     ellipse on a short screen. Clamped so the whole block — the square, its
     stroke and the bar — stays between the bottom of the TopStack and the top
     of the subtitles; a screen too short for both splits the difference. ]]
local function ringPoint(angle: number): (number, number, boolean)
	local ry = if view.compact then LIFE.CompactRy * view.height else LIFE.Radius
	local x = view.width * 0.5 + math.sin(angle) * LIFE.Radius
	local y = view.height * 0.5 - math.cos(angle) * ry
	local low = view.top + BLOCK_ABOVE
	local high = view.bottom - BLOCK_BELOW
	local placed = if low <= high then math.clamp(y, low, high) else (low + high) * 0.5
	return x, placed, placed ~= y
end

local function fitsAt(side: string, y: number): boolean
	local spec = SIDES[side]
	return y + spec.top >= view.top and y + spec.bottom <= view.bottom
end

--[[
	Which side of its beacon a caption goes on: outside the ring, unless the
	beacon was clamped, sits in the bottom quarter of the screen, or the outside
	caption would cross the TopStack or the subtitles — then inside. On a phone
	inside is the only room there is, and it keeps the caption off the
	subtitles and off the waypoint's own caption.

	Inside a beacon above or below the crosshair is simply its other side.
	Inside a beacon BESIDE it is under it on the top half of the ring and over
	it on the bottom half — never across toward the crosshair, where the kill
	rail and the rings are, and never beside it on the other side, which has
	exactly the same lack of height as the side it just failed on. The half of
	the RING, not of the screen: on a phone under a tall TopStack the clamp can
	hold a top beacon below the middle of the screen, and its caption still
	belongs under it.

	And if even that does not fit — a phone with the boss bar, the spectate card
	and the objective all up leaves a band barely two beacons tall — whichever
	of above and below does fit wins.
]]
local function sideFor(angle: number, y: number, clamped: boolean): string
	local dx = math.sin(angle)
	local dy = -math.cos(angle)
	local outward: string
	if math.abs(dx) >= SIDE_SPLIT then
		outward = if dx > 0 then "Right" else "Left"
	else
		outward = if dy < 0 then "Above" else "Below"
	end
	if fitsAt(outward, y) and not clamped and y <= view.height * LOWER_QUARTER then
		return outward
	end
	local inside: string
	if outward == "Above" then
		inside = "Below"
	elseif outward == "Below" then
		inside = "Above"
	else
		inside = if dy < 0 then "Below" else "Above"
	end
	if not fitsAt(inside, y) then
		local other = if inside == "Below" then "Above" else "Below"
		if fitsAt(other, y) then
			return other
		end
	end
	return inside
end

--[[ Where a beacon stands over a teammate who is on the screen, and the side its
     caption goes: above, or below where above would run into the TopStack. Wally
     on the floor counts as one. ]]
local function bodyPoint(track: { x: number, y: number }): (number, number, string)
	local x = math.clamp(track.x, BODY_MARGIN, math.max(view.width - BODY_MARGIN, BODY_MARGIN))
	local low = view.top + BLOCK_ABOVE
	local high = view.bottom - BLOCK_BELOW
	local y = if low <= high then math.clamp(track.y - BODY_LIFT, low, high) else (low + high) * 0.5
	return x, y, if fitsAt("Above", y) then "Above" else "Below"
end

--[[ Where a beacon is drawn this frame, on its way to (x, y): there at once,
     unless its teammate has just come onto the screen or gone off it, and then
     across to it from wherever it was. One that has only just come up has
     nowhere to come from. ]]
local function slideTo(beacon: Beacon, place: string, x: number, y: number, dt: number): (number, number)
	if beacon.place ~= place then
		beacon.slide = if beacon.place == "" or UiMotion.isReduced() then 0 else SLIDE_TIME
		beacon.fromX = beacon.x
		beacon.fromY = beacon.y
		beacon.place = place
	end
	if beacon.slide <= 0 then
		return x, y
	end
	beacon.slide = math.max(beacon.slide - dt, 0)
	local a = UiMotion.ease.outQuad(1 - beacon.slide / SLIDE_TIME)
	return UiMotion.lerp(beacon.fromX, x, a), UiMotion.lerp(beacon.fromY, y, a)
end

-- The difference between two bearings, folded into -pi..pi.
local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

--[[ A beacon's height and its caption's side, kept off my own card while I am held or down:
     under it where there is room for both over the captions, and over it on a phone. ]]
local function offMyCard(x: number, y: number, side: string): (number, string)
	local overlay = Registry.find("OverlayController")
	if not overlay or typeof(overlay.getCardBox) ~= "function" then
		return y, side
	end
	local left, top, right, bottom = overlay:getCardBox()
	if not left then
		return y, side
	end
	local function meets(from: number, to: number, high: number, low: number): boolean
		return x + from < right + CARD_GAP
			and x + to > left - CARD_GAP
			and y + high < bottom + CARD_GAP
			and y + low > top - CARD_GAP
	end
	local spec = SIDES[side]
	if meets(-BLOCK_ABOVE, BLOCK_ABOVE, -BLOCK_ABOVE, BLOCK_BELOW) then
		local under = bottom + CARD_GAP + BLOCK_ABOVE
		if fitsAt("Below", under) then
			return under, "Below"
		end
		return top - CARD_GAP - BLOCK_BELOW, "Above"
	elseif meets(spec.left, spec.right, spec.top, spec.bottom) then
		-- Only its words are on it: they go to the other end of the square.
		return y, if y > (top + bottom) / 2 then "Below" else "Above"
	end
	return y, side
end

--[[ How far down a square at the pad's edge has to go to be off every square and caption that
     is there already: two friends to the right are on one line there, whatever their bearings.
     Where it was, if there is no room under them. ]]
local function underOthers(x: number, y: number, boxes: number): number
	local lower = y
	for _ = 1, boxes do
		local clear = true
		for index = 0, boxes - 1 do
			local base = index * 4
			if
				x - BLOCK_ABOVE < captionBoxes[base + 3]
				and x + BLOCK_ABOVE > captionBoxes[base + 1]
				and lower - BLOCK_ABOVE < captionBoxes[base + 4]
				and lower + BLOCK_BELOW > captionBoxes[base + 2]
			then
				lower = captionBoxes[base + 4] + PAD_GAP + BLOCK_ABOVE
				clear = false
			end
		end
		if clear then
			break
		end
	end
	return if lower + BLOCK_BELOW <= view.bottom then lower else y
end

--[[ And off the pad, whose buttons are drawn over it: at the pad's own edge, as one off the
     screen is at the screen's, with its caption toward the middle. On a phone the pad is two
     fifths of the picture, and a friend who was held had his mark half behind MELEE. ]]
local function offThePad(x: number, y: number, side: string, boxes: number): (number, number, string)
	local screen = TouchLayout.now()
	local edge = TouchLayout.padLeft(screen, y - BLOCK_ABOVE, y + BLOCK_BELOW) - PAD_GAP - BLOCK_ABOVE
	if x > edge then
		x = edge
		y = underOthers(x, y, boxes)
	end
	local spec = SIDES[side]
	if x + spec.right <= TouchLayout.padLeft(screen, y + spec.top, y + spec.bottom) then
		return x, y, side
	elseif side == "Right" then
		side = if y > view.height * 0.5 and fitsAt("Above", y) or not fitsAt("Below", y)
			then "Above"
			else "Below"
	end
	return x, y, side .. "Inside"
end

--[[
	Puts every beacon that can be seen where it belongs.

	In rank order — the teammates the frame chose, worst first, then any still
	fading out, then Wally — so the beacon that matters most is the one that
	keeps its true bearing and its caption. Each later one on the ring is pushed
	aside to MIN_SEPARATION from any already on it, and a caption is not drawn if
	it would land on one that is, or on a square. One over a body is never pushed: it is where
	they are.
]]
local function layout(dt: number)
	local count = 0
	for _, beacon in beacons do
		if beacon.mode ~= "idle" then
			count += 1
			drawn[count] = beacon
		end
	end
	for index = #drawn, count + 1, -1 do
		drawn[index] = nil
	end
	-- Insertion sort: five entries at most, and no closure for table.sort to be handed.
	for i = 2, count do
		local beacon = drawn[i]
		local j = i - 1
		while j >= 1 and drawn[j].order > beacon.order do
			drawn[j + 1] = drawn[j]
			j -= 1
		end
		drawn[j + 1] = beacon
	end

	local boxes = 0
	local function give(left: number, top: number, right: number, bottom: number)
		local base = boxes * 4
		captionBoxes[base + 1], captionBoxes[base + 2] = left, top
		captionBoxes[base + 3], captionBoxes[base + 4] = right, bottom
		boxes += 1
	end
	for i = 1, count do
		local beacon = drawn[i]
		local track: Track? = beacon.owner
		local x: number, y: number, side: string
		local onScreen = if track
			then not track.offscreen
			else beacon.index == WALLY_SLOT and wally.located and not wally.offscreen
		if onScreen then
			x, y, side = bodyPoint(track or wally)
			y, side = offMyCard(x, y, side)
			x, y, side = offThePad(x, y, side, boxes)
			x, y = slideTo(beacon, "body", x, y, dt)
		else
			local angle = beacon.angle
			for j = 1, i - 1 do
				local delta = wrap(angle - drawn[j].drawAngle)
				if drawn[j].place == "ring" and math.abs(delta) < MIN_SEPARATION then
					angle = drawn[j].drawAngle + (if delta >= 0 then MIN_SEPARATION else -MIN_SEPARATION)
				end
			end
			beacon.drawAngle = angle
			local clamped: boolean
			x, y, clamped = ringPoint(angle)
			y, side = offMyCard(x, y, sideFor(angle, y, clamped))
			x, y, side = offThePad(x, y, side, boxes)
			x, y = slideTo(beacon, "ring", x, y, dt)
		end
		beacon:setSide(side)
		local px = math.floor(x * 2 + 0.5) / 2
		local py = math.floor(y * 2 + 0.5) / 2
		beacon:moveTo(px, py)
		-- The nametags' own line round the crosshair. The ring is outside it, but for a phone's full strip.
		local dx, dy = px - view.width * 0.5, py - view.height * 0.5
		beacon.near = dx * dx + dy * dy <= NAMETAG.ReticleRadius * NAMETAG.ReticleRadius

		-- The caption's box on the screen, against everything already drawn.
		local spec = SIDES[side]
		local left, right = px + spec.left, px + spec.right
		local top, bottom = py + spec.top, py + spec.bottom
		local clear = true
		for k = 0, boxes - 1 do
			local base = k * 4
			if
				left < captionBoxes[base + 3]
				and right > captionBoxes[base + 1]
				and top < captionBoxes[base + 4]
				and bottom > captionBoxes[base + 2]
			then
				clear = false
				break
			end
		end
		beacon:showCaption(clear)
		if clear then
			give(left, top, right, bottom)
		end
		give(px - BLOCK_ABOVE, py - BLOCK_ABOVE, px + BLOCK_ABOVE, py + BLOCK_BELOW)
	end
end

-- ── teammates ───────────────────────────────────────────────────────────────

local function outranks(a: Track, b: Track): boolean
	local rankA, rankB = RANK[a.kind] or 3, RANK[b.kind] or 3
	if rankA ~= rankB then
		return rankA < rankB
	end
	return a.distance < b.distance
end

--[[ Whether a dead teammate's body is still lying there to be brought back. ]]
local function hasBody(track: Track): boolean
	local model = track.model
	return model ~= nil and model.Parent ~= nil and CollectionService:HasTag(model, BODY_TAG)
end

--[[ Which teammates want a beacon this frame — in trouble, on my side, further
     than HideInside (a stud further for one not already up:
     DISTANCE_HYSTERESIS), with somewhere to put it — and which four of them
     get one. Somewhere to put it is anywhere on the screen, or off it a
     bearing that means something. ]]
local function chooseTeammates(camera: Camera)
	candidateCount = 0
	for _, track in tracks do
		track.wanted = false
		if track.trouble and isTeammate(track.player) then
			measureTrack(track, camera)
			local inside = if track.slot then LIFE.HideInside else LIFE.HideInside + DISTANCE_HYSTERESIS
			if
				track.located
				and track.distance > inside
				and (track.bearing or not track.offscreen)
				and (track.kind ~= STATE.Dead or hasBody(track))
			then
				candidateCount += 1
				candidates[candidateCount] = track
			end
		end
	end
	for index = #candidates, candidateCount + 1, -1 do
		candidates[index] = nil
	end
	for i = 2, candidateCount do
		local track = candidates[i]
		local j = i - 1
		while j >= 1 and outranks(track, candidates[j]) do
			candidates[j + 1] = candidates[j]
			j -= 1
		end
		candidates[j + 1] = track
	end

	for index = 1, math.min(candidateCount, TEAM_SLOTS) do
		local track = candidates[index]
		track.wanted = true
		local beacon = track.slot
		if beacon == nil then
			for slot = 1, TEAM_SLOTS do
				if beacons[slot].mode == "idle" then
					beacon = beacons[slot]
					claim(beacons[slot], track)
					break
				end
			end
		end
		if beacon then
			beacon.order = index
		end
	end
end

-- Out of the way of the crosshair (layout says when), and back again.
local function stepDim(beacon: Beacon, dt: number)
	local most = dt / DIM_TIME
	local track: Track? = beacon.owner
	local rest = if track and APART[track.kind] then APART_DIM else 1
	beacon.dim += math.clamp((if beacon.near then NAMETAG.ReticleAlpha else rest) - beacon.dim, -most, most)
end

-- One teammate's beacon, one frame.
local function stepTeammate(beacon: Beacon, dt: number, now: number, camera: Camera)
	local track: Track? = beacon.owner
	if not track then
		return
	end
	beacon.t += dt
	local reduced = UiMotion.isReduced()

	if beacon.mode == "live" or beacon.mode == "hide" then
		if track.exit ~= "" then
			startExit(beacon, track.exit)
			track.exit = ""
			if beacon.owner == nil then
				return
			end
		elseif track.wanted then
			beacon.mode = "live"
		else
			beacon.mode = "hide"
		end
	end
	if not track.wanted then
		-- Out of the chosen four: behind them in the drawing order.
		beacon.order = TEAM_SLOTS + beacon.index
	end

	measureTrack(track, camera)
	beacon.angle = track.angle

	local mode = beacon.mode
	local rest = 1
	if mode == "live" then
		beacon.alpha = math.min(beacon.alpha + dt / (if reduced then FEEL.ReducedFade else MOTION.FastIn), 1)
		local pinned = track.kind == "Pinned"
		if not reduced and track.kind ~= STATE.Dead and not APART[track.kind] then
			--[[ The panel's pulse, at the panel's pace — HudController breathes
			     a downed teammate's status at IncapPulseSpeed x pi — and twice
			     that for a pin, which is the more urgent of the two. ]]
			local pace = if pinned then 2 else 1
			rest = 1 + LIFE.Breathe * math.sin(now * OUTLINE.IncapPulseSpeed * math.pi * pace)
		end
		beacon:setGlyph(if pinned then "bang" elseif APART[track.kind] then "person" else "cross")
		if now >= beacon.toneAt then
			beacon.toneAt = now + TONE_REFRESH
			beacon.tone = Identity.color(track.player)
			beacon:setName(Identity.name(track.player))
		end
		beacon:writeStatus(track.kind, track.pinnedKind, track.distance, HelpClock.seconds(track.player))
		beacon:setFill(track.progress, false)
	elseif mode == "hide" then
		beacon.alpha = math.max(beacon.alpha - dt / MOTION.FastOut, 0)
		if beacon.alpha <= 0 then
			release(beacon)
			return
		end
	elseif mode == "revived" then
		local a = UiMotion.alpha(beacon.t, REVIVE_TIME)
		if a >= 1 then
			release(beacon)
			return
		end
		beacon.alpha = beacon.from * (1 - a)
		beacon:setGlyphScale(if reduced then 1 else UiMotion.lerp(1, REVIVE_SCALE, UiMotion.ease.outQuad(a)))
	elseif mode == "freed" or mode == "gone" then
		local a = UiMotion.alpha(beacon.t, if mode == "freed" then FREED_TIME else MOTION.FastOut)
		if a >= 1 then
			release(beacon)
			return
		end
		beacon.alpha = beacon.from * (1 - a)
	elseif mode == "dead" then
		local collapse = UiMotion.alpha(beacon.t, LIFE.DeadCollapse)
		if reduced then
			-- No collapse: the upright simply fades out of the cross.
			beacon:setCrossHeight(LIFE.CrossLength)
			beacon.crossLit = 1 - collapse
		else
			beacon:setCrossHeight(LIFE.CrossLength * (1 - UiMotion.ease.outQuad(collapse)))
			beacon.crossLit = 1
		end
		local a = UiMotion.alpha(beacon.t - LIFE.DeadCollapse - LIFE.DeadHold, DEAD_FADE)
		if a >= 1 then
			release(beacon)
			return
		end
		beacon.alpha = beacon.from * (1 - a)
		beacon:setFill(0, false)
	end

	stepDim(beacon, dt)
	beacon:stepPunch(rest, dt)
	beacon:paint(1)
end

-- ── Wally ───────────────────────────────────────────────────────────────────

-- Wally's beacon, one frame.
local function stepWally(dt: number, now: number, camera: Camera)
	local beacon = beacons[WALLY_SLOT]
	local model = wally.model
	local present = model ~= nil and model.Parent ~= nil
	if model and present then
		wally.position = model:GetPivot().Position
		wally.located = true
	end
	beacon.t += dt
	beacon.order = TEAM_SLOTS * 2 + 1

	if wally.smashed then
		wally.smashed = false
		wally.armedUntil = 0
		if beacon.mode ~= "idle" and beacon.alpha > 0 then
			beacon.mode = "struck"
			beacon.t = 0
			beacon.from = beacon.alpha
			beacon:showStrike(true)
		elseif beacon.mode ~= "idle" then
			release(beacon)
		end
	end

	local mode = beacon.mode
	local armed = present and now < wally.armedUntil
	if mode == "idle" and not armed then
		-- Not hit lately and nothing drawn: no reason to look for him at all.
		return
	end
	if wally.located then
		local off, distance, angle, bearing, x, y = measure(wally.position, wally.offscreen, camera)
		wally.offscreen = off
		wally.distance = distance
		wally.x, wally.y = x, y
		beacon.angle = angle
		if mode ~= "struck" and mode ~= "gone" then
			-- The teammates' line, with the same hysteresis: see DISTANCE_HYSTERESIS.
			local inside = if mode == "idle" then LIFE.HideInside + DISTANCE_HYSTERESIS else LIFE.HideInside
			local wanted = armed and (bearing or not off) and distance > inside
			if mode == "idle" then
				if wanted then
					claim(beacon, nil)
				end
			elseif not present then
				-- Picked up, or gone some other way: nothing left to point at.
				startExit(beacon, "gone")
			else
				beacon.mode = if wanted then "live" else "hide"
			end
		end
	end

	mode = beacon.mode
	if mode == "idle" then
		return
	end

	local reduced = UiMotion.isReduced()
	local damage = 1 - math.clamp(wally.health / math.max(wally.maxHealth, 1), 0, 1)
	local lit: number
	if reduced then
		-- Steady, and dimmer the more he has taken: the health without the flicker.
		lit = 1 - 0.5 * damage
	else
		wally.flickerClock += dt * (1 + 2 * damage)
		local dip = wally.flicker:alphaAt(wally.flickerClock)
		lit = 1 - dip * (0.3 + 0.7 * damage)
	end

	if mode == "live" then
		beacon.alpha = math.min(beacon.alpha + dt / (if reduced then FEEL.ReducedFade else MOTION.FastIn), 1)
	elseif mode == "hide" then
		beacon.alpha = math.max(beacon.alpha - dt / MOTION.FastOut, 0)
		if beacon.alpha <= 0 then
			release(beacon)
			return
		end
	elseif mode == "gone" then
		local a = UiMotion.alpha(beacon.t, MOTION.FastOut)
		if a >= 1 then
			release(beacon)
			return
		end
		beacon.alpha = beacon.from * (1 - a)
	elseif mode == "struck" then
		local a = UiMotion.alpha(beacon.t, LIFE.WallyStrikeFade)
		if a >= 1 then
			release(beacon)
			return
		end
		beacon.alpha = beacon.from * (1 - a)
		-- A light that dies: the signature strike, run backwards (a plain fade under Reduce Motion).
		lit = UiMotion.strikeAt(beacon.t, FEEL.StrikeFast, true)
	end

	beacon:setFill(1 - damage, true)
	beacon:writeStatus("Wally", "", wally.distance)
	stepDim(beacon, dt)
	beacon:stepPunch(1, dt)
	beacon:paint(lit)
end

local function onWallyHealth()
	local model = wally.model
	if not model then
		return
	end
	local health = readNumber(model, WA.Health, wally.health)
	local maxHealth = readNumber(model, WA.MaxHealth, wally.maxHealth)
	if maxHealth > 0 then
		wally.maxHealth = maxHealth
	end
	local before = wally.health
	wally.health = health
	if health < before then
		wally.armedUntil = os.clock() + LIFE.WallyLinger
		if health <= 0 then
			wally.smashed = true
		end
	end
end

local function dropWally(instance: Instance)
	if instance ~= wally.model then
		return
	end
	local connection = wally.connection
	if connection then
		connection:Disconnect()
	end
	wally.connection = nil
	wally.model = nil
	--[[ Broken, he is gone in the same breath as his last health, and the word of
	     that can come after him: so it is read off him once more as he goes. ]]
	if wally.health > 0 and readNumber(instance, WA.Health, 1) <= 0 then
		wally.health = 0
		wally.smashed = true
	end
end

--[[ A Wally model on the floor: a new one every time he is put down, so the
     last one's health and hits are forgotten. Being put down is not being
     hurt, so nothing is drawn until the health actually drops. ]]
local function adoptWally(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	if wally.model then
		dropWally(wally.model)
	end
	wally.model = instance
	wally.health = readNumber(instance, WA.Health, 0)
	wally.maxHealth = math.max(readNumber(instance, WA.MaxHealth, WallyConfig.MaxHealth), 1)
	wally.armedUntil = 0
	wally.smashed = false
	wally.located = false
	wally.connection = instance:GetAttributeChangedSignal(WA.Health):Connect(onWallyHealth)
end

-- ── the frame ───────────────────────────────────────────────────────────────

--[[ Whether anything on the ring has work this frame: somebody in trouble, a
     beacon still on screen or on its way off it, or Wally hit inside the last
     WallyLinger. False for most of every round. ]]
local function ringBusy(): boolean
	return troubleCount > 0
		or busyBeacons > 0
		or wally.smashed
		or (wally.model ~= nil and os.clock() < wally.armedUntil)
end

local function update(dt: number)
	local now = os.clock()
	if not shown() then
		return
	end
	LifelineStamp.step(dt)
	if not ringBusy() then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local viewport = camera.ViewportSize
	if viewport.X <= 0 or viewport.Y <= 0 then
		return
	end
	beginFrame(camera, viewport)
	chooseTeammates(camera)
	for index = 1, TEAM_SLOTS do
		stepTeammate(beacons[index], dt, now, camera)
	end
	stepWally(dt, now, camera)
	layout(dt)
end

-- ── what happens to teammates ───────────────────────────────────────────────

local function recount()
	local count = 0
	for _, track in tracks do
		if track.trouble then
			count += 1
		end
	end
	troubleCount = count
end

--[[ Whether a teammate on their feet has a beacon because one of us is a long way from the
     team, and which of the two it is. Somebody who is alone sees the way back and no more. ]]
local function apart(other: Player): string?
	local mine = readNumber(player, PA.AloneFrom, 0)
	if mine ~= 0 then
		return if mine == other.UserId then FRIEND else nil
	end
	return if readNumber(other, PA.AloneFrom, 0) ~= 0 then ALONE else nil
end

--[[
	Reads a teammate's attributes and works out what changed.

	`live` is false for the first read, when a player is first followed: what
	they were already doing when I started watching is state, not news, so it
	plays no sound.

	State and PinnedBy arrive as two separate changes, so for a moment somebody can
	be on their feet and still held by the attribute, or the other way round.
]]
local function refresh(track: Track, live: boolean)
	local other = track.player
	local stateName = readState(other)
	local pinned = readPinned(other)
	local oldState, oldPinned = track.state, track.pinned
	track.state = stateName
	track.pinned = pinned
	track.progress = math.clamp(readNumber(other, PA.ReviveProgress, 0), 0, 1)

	local down = stateName == STATE.Incapacitated or stateName == STATE.LedgeHanging
	local pinnedNow = stateName == STATE.Pinned or pinned ~= ""
	local dead = stateName == STATE.Dead
	local gone = dead or stateName == STATE.Spectating
	-- Somebody I could bring back: not one who is out of lives, whose body stays all the same.
	local body = dead and state.defib and other:GetAttribute(PA.Eliminated) ~= true
	local away = if gone or down or pinnedNow then nil else apart(other)
	local trouble = body or away ~= nil or ((down or pinnedNow) and not gone)
	-- What it was about until now, or "".
	local was = if track.trouble then track.kind else ""

	if trouble then
		track.kind = if body then STATE.Dead elseif down then stateName else away or "Pinned"
		if pinned ~= "" then
			track.pinnedKind = pinned
		end
	end
	if dead and was ~= "" and was ~= STATE.Dead then
		-- The flatline, whatever I am carrying: it is what happened.
		track.exit = "dead"
	elseif trouble then
		if not dead then
			track.exit = ""
		end
	elseif was ~= "" then
		if dead then
			-- Out of lives, or nothing left to bring them back with. A flatline still waiting is played first.
			track.exit = if track.exit == "dead" then "dead" else "gone"
		elseif stateName == STATE.Spectating then
			track.exit = "gone"
		elseif was == "Pinned" or APART[was] then
			track.exit = "freed"
		else
			track.exit = "revived"
		end
	end
	track.trouble = trouble
	recount()

	if not live or not isTeammate(other) then
		return
	end

	local wasDown = oldState == STATE.Incapacitated or oldState == STATE.LedgeHanging
	local wasPinned = oldState == STATE.Pinned or oldPinned ~= ""
	if ((down and not wasDown) or (pinnedNow and not wasPinned and not gone)) and shown() then
		local now = os.clock()
		if now >= state.downCueAt then
			state.downCueAt = now + LIFE.DownCooldown
			UiSound.play(CUE.TeammateDown)
		end
	end
end

local function watch(other: Player)
	if other == player or tracks[other] then
		return
	end
	local track: Track = {
		player = other,
		trove = Trove.new(),
		state = STATE.Spectating,
		pinned = "",
		pinnedKind = "",
		progress = 0,
		trouble = false,
		kind = "",
		exit = "",
		model = nil,
		head = nil,
		position = Vector3.zero,
		located = false,
		offscreen = false,
		distance = 0,
		angle = 0,
		bearing = false,
		x = 0,
		y = 0,
		measured = 0,
		wanted = false,
		slot = nil,
	}
	tracks[other] = track
	local function changed()
		refresh(track, true)
	end
	track.trove:connect(other:GetAttributeChangedSignal(PA.State), changed)
	track.trove:connect(other:GetAttributeChangedSignal(PA.PinnedBy), changed)
	track.trove:connect(other:GetAttributeChangedSignal(PA.Eliminated), changed)
	track.trove:connect(other:GetAttributeChangedSignal(PA.AloneFrom), changed)
	track.trove:connect(other:GetAttributeChangedSignal(PA.ReviveProgress), function()
		track.progress = math.clamp(readNumber(other, PA.ReviveProgress, 0), 0, 1)
	end)
	refresh(track, false)
end

local function unwatch(other: Player)
	local track = tracks[other]
	if not track then
		return
	end
	tracks[other] = nil
	track.trove:destroy()
	if track.trouble then
		track.trouble = false
		track.exit = "gone"
	end
	recount()
end

--[[ My own kit or state changed, and with it whether a dead teammate is somebody I
     can do something about: only while I am carrying a defibrillator, and alive
     to use it. ]]
local function onOwnKit()
	local mine = readState(player)
	local defib = mine ~= STATE.Dead
		and mine ~= STATE.Spectating
		and player:GetAttribute(LA.HealthItemId) == Enums.HealthItem.Defibrillator
	if defib ~= state.defib then
		state.defib = defib
		for _, track in tracks do
			refresh(track, true)
		end
	end
end

--[[ My own Versus side changed: half time, or a rebalance moving me across.
     A beacon for somebody now on the other side goes this frame rather than
     over its fade, because a moment of a name and a bearing is the wallhack
     all the same; the frame loop puts back whoever is still mine. ]]
local function onOwnRole()
	for index = 1, TEAM_SLOTS do
		local beacon = beacons[index]
		local track: Track? = beacon.owner
		if track and not isTeammate(track.player) then
			release(beacon)
		end
	end
end

-- ── remotes ─────────────────────────────────────────────────────────────────

--[[ Somebody got somebody up or out, from the server's own record of who did it.
     Only the two people in it are ever sent one. ]]
local function onRescued(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local rescued, rescuer = payload.player, payload.rescuer
	if typeof(rescued) ~= "Instance" or not rescued:IsA("Player") then
		return
	end
	if typeof(rescuer) ~= "Instance" or not rescuer:IsA("Player") then
		return
	end
	if rescuer == player then
		stampSaved(rescued :: Player, worthOf(payload))
	elseif rescued == player then
		creditSaved(rescuer :: Player)
	end
end

-- ── construction ────────────────────────────────────────────────────────────

local function applyEnabled()
	local screen = gui
	if screen then
		screen.Enabled = shown()
	end
end

-- Everything off the screen at once: beacons, Wally's, the stamp.
local function clearAll()
	for _, beacon in beacons do
		if beacon.mode ~= "idle" then
			release(beacon)
		end
	end
	wally.armedUntil = 0
	wally.smashed = false
	LifelineStamp.clear()
end

local function build()
	local screen = Instance.new("ScreenGui")
	screen.Name = "FL_Lifeline"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	--[[ Under the HUD (10) and the wave poster (11): see
	     UITheme.DisplayOrder.Lifeline. Nothing in it is Active or Selectable;
	     it is read, never touched. ]]
	screen.DisplayOrder = UITheme.DisplayOrder.Lifeline
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = player:WaitForChild("PlayerGui")
	trove:add(screen)
	gui = screen
	applyEnabled()

	local root = ScaleLayer.new(screen, "Scaled")
	for index = 1, LIFE.Pool do
		beacons[index] = LifelineBeacon.new(root, index, index == WALLY_SLOT)
	end
	-- Built after the beacons, so it draws over any caption it happens to cross.
	LifelineStamp.build(root)
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ False while the main menu or its results poster is up (MainMenuController's
     pushSuppression). The beacons and any stamp go with the HUD; the teammates
     are still followed, so whoever is still down gets their beacon back the
     moment the menu closes. ]]
function LifelineController:setVisible(value: boolean)
	state.visible = value ~= false
	applyEnabled()
	if not state.visible then
		clearAll()
	end
end

--[[ True while OverlayController shows a full-frame card. Everything goes at
     once, the same as with the menu. ]]
function LifelineController:setCinematic(value: boolean)
	state.cinematic = value == true
	applyEnabled()
	if state.cinematic then
		clearAll()
	end
end

--[[ Where every beacon is this frame, for whoever has to stay off them: boxes in
     reference px, four numbers each (left, top, right, bottom), written into
     `into` from its start. A beacon's square with its bar is one, and its
     caption another while that is drawn. Returns how many. A teammate's ping
     asks before it is given a place (UI/CalloutController), so that whoever
     needs help keeps theirs. ]]
function LifelineController:getBoxes(into: { number }): number
	local count = 0
	local function add(left: number, top: number, right: number, bottom: number)
		local base = count * 4
		into[base + 1], into[base + 2], into[base + 3], into[base + 4] = left, top, right, bottom
		count += 1
	end
	for _, beacon in beacons do
		if beacon.mode ~= "idle" and beacon.alpha > 0 then
			local x, y = beacon.x, beacon.y
			add(x - BLOCK_ABOVE, y - BLOCK_ABOVE, x + BLOCK_ABOVE, y + BLOCK_BELOW)
			local spec = SIDES[beacon.side]
			if spec and beacon.caption.Visible then
				add(x + spec.left, y + spec.top, x + spec.right, y + spec.bottom)
			end
		end
	end
	return count
end

--[[ Whether `other` is somebody this player would go and get: the same-side
     rule above, made public so NametagController tags exactly the players
     this ring would point at. One copy of the rule, because a nametag over an
     infected player's head — or any nametag at all while playing the
     infected — is the same wallhack the rule exists to prevent here, and two
     copies are how one of them stops agreeing. ]]
function LifelineController:isTeammate(other: Player): boolean
	if typeof(other) ~= "Instance" or not other:IsA("Player") then
		return false
	end
	return isTeammate(other)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function LifelineController:init()
	build()
end

function LifelineController:start()
	onOwnKit()
	trove:connect(player:GetAttributeChangedSignal(LA.HealthItemId), onOwnKit)
	trove:connect(player:GetAttributeChangedSignal(PA.State), onOwnKit)

	--[[ Everybody already here is read as they are now — seeded, not news —
	     and everybody who arrives later from the moment they do. ]]
	for _, other in Players:GetPlayers() do
		watch(other)
	end
	trove:connect(Players.PlayerAdded, watch)
	trove:connect(Players.PlayerRemoving, unwatch)

	trove:connect(player:GetAttributeChangedSignal(PA.VersusRole), onOwnRole)
	-- Whom I am to go back to, or that I am back.
	trove:connect(player:GetAttributeChangedSignal(PA.AloneFrom), function()
		for _, track in tracks do
			refresh(track, true)
		end
	end)

	trove:connect(Remotes.Event.Rescued.OnClientEvent, onRescued)
	-- A round ending takes every beacon and stamp with it.
	trove:connect(Remotes.Event.RoundEnded.OnClientEvent, clearAll)

	for _, tagged in CollectionService:GetTagged(Attributes.WallyTag) do
		adoptWally(tagged)
	end
	trove:connect(CollectionService:GetInstanceAddedSignal(Attributes.WallyTag), adoptWally)
	trove:connect(CollectionService:GetInstanceRemovedSignal(Attributes.WallyTag), dropWally)

	trove:connect(RunService.RenderStepped, update)
end

function LifelineController:destroy()
	clearAll()
	for _, track in tracks do
		track.trove:destroy()
	end
	table.clear(tracks)
	if wally.model then
		dropWally(wally.model)
	end
	trove:destroy()
end

Registry.register("LifelineController", LifelineController)

return LifelineController
