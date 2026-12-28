--!strict
--[[
	Magazine — a gun that is fed from one: the pistols, the submachine guns, the rifles.

	The slide or the bolt runs back with every shot, throws the hammer back on its way, and stays
	there when nothing is left. For a reload the gun comes up and is turned over toward the left
	hand, so that the well is what there is to see. The old magazine goes, the hand brings a new
	one from below and drives it home, and in an empty gun the slide is let go, or the handle
	drawn first where there is one. In a magazine one can look into, the rounds come up as they
	are used.

	THE RIFLES WITH THEIR HANDLE AT THE VERY BACK, under the eye, are let go as such a rifle is:
	their bolt stands open, and the hand that has brought the magazine slaps the catch beside the
	well. Drawing the handle put the whole arm across the gun, between it and the player.

	WHERE THE OLD ONE GOES depends on what is left in it. Out of an empty gun it is dropped, and
	falls and tumbles: nobody wants it back. With rounds left in it, and a hand that is on the gun
	already, that hand takes it out and away. A gun that is held in one hand always drops it, and
	has the other hand out of the picture but for the reload.

	ONE THAT LIES ALONG THE TOP OF THE GUN, under its sight (a P90), comes out toward the eye: its hind
	end is lifted, and from there it slides back the way it then lies. The hand has it by its left side,
	takes it away over the left of the gun and brings the new one the same way, and never drops it: it
	would fall onto the gun. The top is turned to the eye meanwhile, and not the well.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local Rig = require(script.Parent.Rig)

type Rig = Rig.Rig

local Magazine = {}

local share, smooth, bump = Rig.share, Rig.smooth, Rig.bump

-- When each thing happens, as shares of the reload. Two numbers are from and to.
local DROP = 0.13
local LEAVES_IT = { 0.03, 0.17 }
local GRAB = { 0.03, 0.12 }
local PULL_OUT = { 0.13, 0.19 }
local TAKE = { 0.18, 0.32 }
local BRING = { 0.36, 0.55 }
local SEAT = { 0.57, 0.62 }
local LEAVE = { 0.65, 0.8 }
-- Only when it was empty: to the handle, back with it, both let go, and to where it holds the gun.
local REACH_FOR = { 0.65, 0.77 }
local DRAW = { 0.78, 0.85 }
local LET_GO = { 0.86, 0.9 }
local RETURN = { 0.89, 0.99 }
-- Where no hand has to draw anything the slide is let go as soon as the magazine is in.
local LET_GO_AT_ONCE = { 0.74, 0.77 }
-- And where that hand slaps a catch for it: up to it, the slap, and back to where it holds the gun.
local TO_CATCH = { 0.635, 0.725 }
local SLAP = 0.738
local FROM_CATCH = { 0.79, 0.94 }
-- How long after its moment a thing may still happen: nobody is looking while a menu lies over the gun.
local LATE = 0.27

--[[ How the gun is held meanwhile, key by key: the moment, then how far from the hip (right, up,
     toward the eye, in first person's own studs), then how it is turned, in degrees: its muzzle
     up, its muzzle to the left, and its top to the left, so that less than nothing opens the
     well to the left hand.

     A pistol goes far over, up to the middle of the picture and a little away from the eye. Its
     magazine is in the grip, the grip is in the other hand, and that hand is at the lower edge of
     the screen, behind the ammo counter: any lower and nobody sees the magazine change. ]]
local ONE_HAND = {
	{ 0, 0, 0, 0, 0, 0, 0 },
	{ 0.13, -0.26, 0.4, -0.12, 22, 9, -52 },
	{ 0.56, -0.29, 0.42, -0.14, 22, 10, -55 },
	{ 0.7, -0.25, 0.32, -0.06, 17, 9, -46 },
	{ 0.8, -0.12, 0.13, 0.01, 9, 5, -20 },
	{ 1, 0, 0, 0, 0, 0, 0 },
}
local TWO_HANDS = {
	{ 0, 0, 0, 0, 0, 0, 0 },
	{ 0.13, -0.22, 0.24, 0.14, 15, 13, -30 },
	{ 0.56, -0.25, 0.22, 0.13, 13, 14, -33 },
	{ 0.68, -0.22, 0.21, 0.12, 12, 12, -27 },
	{ 0.95, 0, 0, 0, 0, 0, 0 },
}
-- The same, and it stays over until the bolt is home: the catch is on the side one sees.
local TWO_HANDS_CATCH = {
	{ 0, 0, 0, 0, 0, 0, 0 },
	{ 0.13, -0.22, 0.24, 0.14, 15, 13, -30 },
	{ 0.56, -0.25, 0.22, 0.13, 13, 14, -33 },
	{ 0.68, -0.23, 0.21, 0.12, 12, 13, -30 },
	{ 0.78, -0.18, 0.17, 0.1, 10, 10, -23 },
	{ 0.98, 0, 0, 0, 0, 0, 0 },
}
-- The same, and then upright enough for the handle.
local TWO_HANDS_EMPTY = {
	{ 0, 0, 0, 0, 0, 0, 0 },
	{ 0.13, -0.22, 0.24, 0.14, 15, 13, -30 },
	{ 0.56, -0.25, 0.22, 0.13, 13, 14, -33 },
	{ 0.76, -0.06, 0.03, 0.02, 6, 3, -6 },
	{ 0.87, -0.05, 0.02, 0.04, 5, 3, -5 },
	{ 1, 0, 0, 0, 0, 0, 0 },
}
-- And one that is loaded from above: the top turned to the eye, and a little farther from it.
local FROM_ABOVE = {
	{ 0, 0, 0, 0, 0, 0, 0 },
	{ 0.1, -0.22, 0.06, -0.28, 3, 16, 20 },
	{ 0.58, -0.24, 0.05, -0.32, 3, 17, 22 },
	{ 0.7, -0.16, 0.05, -0.12, 4, 11, 12 },
	{ 0.95, 0, 0, 0, 0, 0, 0 },
}
local FROM_ABOVE_EMPTY = {
	{ 0, 0, 0, 0, 0, 0, 0 },
	{ 0.1, -0.22, 0.06, -0.28, 3, 16, 20 },
	{ 0.58, -0.24, 0.05, -0.32, 3, 17, 22 },
	{ 0.76, -0.12, 0.07, -0.06, 6, 0, -14 },
	{ 0.87, -0.11, 0.06, -0.04, 5, 0, -13 },
	{ 1, 0, 0, 0, 0, 0, 0 },
}
-- What the gun does when the magazine is driven home, when the handle is pulled, and when the slide lands.
local HOME = { 0, 0.05, 0.01, 4, 0, 3 }
local PRESSED_DOWN = { 0, -0.035, 0, -2.5, 0, 0 }
local PULLED = { 0, 0, 0.05, 2, 0, 0 }
local LANDS = { 0, -0.012, -0.03, -3.5, 0, 0 }
local SLAPPED = { 0.014, 0, 0, 0, -1.2, 2.5 }

--[[ Where the left hand goes when it leaves the picture, from where it holds the gun, seen from
     the hip: far enough down for a rifle's magazine to be out of it as well. ]]
local AWAY = Vector3.new(-0.45, -1.35, 0.45)
-- A new one is lined up this share of its way under the well, and comes there at this slant.
local LINED_UP = 0.8
local SLANT_PITCH, SLANT_ROLL = math.rad(-24), math.rad(20)
--[[ One on top of the gun: when its hind end goes up, when it slides out, when it is taken away, when the
     next one is under the sight, and when that is laid down. Where the hand has it: how far out of its left
     side, below its upper edge, and behind its middle, as a share of its length. And what the way there bends around. ]]
local LIFT, SLIDE, CARRY = { 0.11, 0.15 }, { 0.14, 0.21 }, { 0.2, 0.34 }
local PUSH, LAY = { 0.55, 0.605 }, { 0.6, 0.62 }
local LINED_UP_ABOVE = 0.95
local ITS_SIDE, ITS_EDGE, BEHIND_IT = 0.06, 0.06, 0.2
local AROUND = Vector3.new(-0.5, 0.35, 0.1)
-- The palm is under it, and beside the handle, on whichever side that is.
local PALM = Vector3.new(0, -0.1, 0.02)
local BESIDE = 0.1
local BEHIND = Vector3.new(0, 0, 0.03)

--[[ A handle farther back than this, from the hand on the grip, is left alone: a hand that draws it
     is half a stud from the eye and as big as the gun. The bolt of such a gun is held by a catch,
     and goes home as soon as the magazine is in. ]]
local TOO_NEAR = 0.25
--[[ One that is farther forward than that and still behind this is over the grip, as on every rifle of
     the M4's family. There the hand goes for the catch: from the top of the magazine to where the hand
     is that has its palm on it, on the left side and a little nearer to the eye. ]]
local AT_THE_BACK = -0.3
local CATCH = Vector3.new(-0.18, -0.09, 0.15)
-- How far the palm goes in with the slap.
local PRESSED = 0.045

-- One that is dropped: seconds to slide out of the well, studs a second faster every second, turns a second, and gone.
local SLIDES_OUT = 0.12
local FALLS = 24
local TUMBLES = 5
local GONE = 0.45

-- When a drum comes round by one after a shot, in seconds, from and to.
local ROUND = { 0.03, 0.15 }

-- One run of a slide, in seconds, and the share of it that goes back. A fast gun has less.
local RUN, FASTEST = 0.09, 0.045
local BACK = 0.36
local PULL = 0.09

local state = {
	ammo = -1,
	progress = -1,
	magazine = 1,
	-- Seconds since the last shot, and how long its slide takes. And how many there were.
	since = 9,
	run = RUN,
	shots = 0,
	-- There was nothing in it as the reload began.
	empty = false,
	-- Whether the left hand is only there for a reload.
	one = false,
	-- Whether there is a handle to draw, and whether it is one with the bolt.
	drawn = false,
	knob = false,
	-- Seconds since the old magazine was let go.
	fallen = 0,
	-- Where the left hand goes, from where it holds the gun: under the magazine, and at the handle.
	palm = Vector3.zero,
	handle = Vector3.zero,
	-- It lies on top of the gun, and this lower edge of it, its front one, stays where it is as the hind end goes up.
	edge = nil :: Vector3?,
	-- And at the catch of a bolt that stands open, for a gun that has its handle at the back.
	catch = nil :: Vector3?,
	away = false,
	-- How the gun is held now, as the keys above say it, and as it was last asked for.
	pose = { 0, 0, 0, 0, 0, 0 },
	turn = CFrame.identity,
	place = Vector3.zero,
}

function Magazine.fits(rig: Rig): boolean
	return rig.pieces[GunPieces.Magazine] ~= nil or rig.pieces[GunPieces.Slide] ~= nil
end

-- The lower end of the magazine as it sits in the gun, in the frame of the pivot.
local function foot(size: Vector3, rest: CFrame, axle: CFrame): Vector3
	local way = axle.XVector
	local local_ = rest:VectorToObjectSpace(way)
	local half = (math.abs(local_.X) * size.X + math.abs(local_.Y) * size.Y + math.abs(local_.Z) * size.Z) / 2
	return rest.Position + way * half
end

--[[ Where the left hand of a gun that is held in one goes for its magazine, in the frame of the
     pivot: the arm is built there, before the pieces are looked over. Nil when it needs none. ]]
function Magazine.palmOf(built: Model): Vector3?
	local pivot = built:GetPivot()
	for _, part in built:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute(GunPieces.Attribute) == GunPieces.Magazine then
			local axle = part:FindFirstChild(GunPieces.Axle)
			if axle and axle:IsA("Attachment") then
				local low = Rig.footOf(part, pivot)
					or foot(
						part.Size,
						pivot:ToObjectSpace(part.CFrame),
						pivot:ToObjectSpace(axle.WorldCFrame)
					)
				return low + PALM
			end
		end
	end
	return nil
end

--[[ The arm of a one-handed gun is taken out of the picture, and not only moved: how far down the
     picture goes is the screen's business. ]]
local function showArm(rig: Rig, seen: boolean)
	if state.away == not seen then
		return
	end
	state.away = not seen
	for _, limb in rig.arm do
		limb.part.Transparency = if seen then 0 else 1
		for _, child in limb.part:GetChildren() do
			if child:IsA("Decal") then
				child.Transparency = if seen then 0 else 1
			end
		end
	end
end

--[[ `one`: the gun is held in one hand, and the arm was built where palmOf said. ]]
function Magazine.start(rig: Rig, magazine: number, one: boolean)
	Magazine.stop()
	state.magazine = math.max(magazine, 1)
	state.one = one
	local mag = rig.pieces[GunPieces.Magazine]
	if mag then
		local under = (mag.foot or foot(mag.part.Size, mag.rest, mag.axle)) + PALM
		if one then
			rig.hold = under
		end
		local size, rest = mag.part.Size, mag.rest
		if not one and mag.axle.XVector.Y > 0 then
			under = rest * Vector3.new(-size.X / 2 - ITS_SIDE, size.Y / 2 - ITS_EDGE, size.Z * BEHIND_IT)
			state.edge = rest * Vector3.new(0, -size.Y / 2, -size.Z / 2)
		end
		state.palm = under - rig.hold
	end
	local bolt = rig.pieces[GunPieces.Bolt]
	state.knob = bolt ~= nil and bolt.knob ~= nil
	local handle = if state.knob then bolt else rig.pieces[GunPieces.Charge]
	if handle and not state.knob and handle.rest.Position.Z > AT_THE_BACK then
		if mag and bolt and not one and handle.rest.Position.Z <= TOO_NEAR then
			state.catch = mag.axle.Position + CATCH - rig.hold
		end
		handle = nil
	end
	if handle then
		local at = handle.knob or handle.rest.Position
		local side = if at.X > BESIDE / 2 then BESIDE else -BESIDE
		state.handle = at + Vector3.new(side, 0, 0) + BEHIND - rig.hold
	end
	state.drawn = handle ~= nil and not one
	if one and #rig.arm > 0 then
		showArm(rig, false)
	end
end

function Magazine.stop()
	state.ammo = -1
	state.progress = -1
	state.since = 9
	state.run = RUN
	state.shots = 0
	state.empty = false
	state.drawn = false
	state.knob = false
	state.fallen = 0
	state.away = false
	state.palm = Vector3.zero
	state.handle = Vector3.zero
	state.edge = nil
	state.catch = nil
	state.pose = { 0, 0, 0, 0, 0, 0 }
	state.turn = CFrame.identity
	state.place = Vector3.zero
end

-- It was out of the picture for a while: its slide has run, and what it dropped is gone.
function Magazine.settle()
	state.since = 9
	state.fallen = if state.fallen > 0 then GONE else 0
end

-- When the slide of this gun is let go.
local function letGo(): { number }
	return if state.drawn then LET_GO else LET_GO_AT_ONCE
end

--[[ How the gun is held, `held` of the way there. It is asked before the step of the same frame,
     so it stands where the reload was a frame ago. When one is broken off, what it had come to
     goes back with `held`. ]]
function Magazine.lean(held: number): (CFrame, Vector3)
	local u = state.progress
	if u >= 0 then
		local track = if state.one
			then ONE_HAND
			elseif state.edge then (if state.empty and state.drawn then FROM_ABOVE_EMPTY else FROM_ABOVE)
			elseif state.empty and state.drawn then TWO_HANDS_EMPTY
			elseif state.empty and state.catch then TWO_HANDS_CATCH
			else TWO_HANDS
		local pose = Rig.along(track, u)
		local home = bump(u, SEAT[2] - 0.01, 0.09)
		local pulled = if state.empty and state.drawn then bump(u, DRAW[1], 0.11) else 0
		local lands = if state.empty then bump(u, letGo()[2] - 0.01, 0.1) else 0
		local slapped = if state.empty and state.catch then bump(u, SLAP - 0.01, 0.07) else 0
		for i in pose do
			pose[i] += (if state.edge then PRESSED_DOWN else HOME)[i] * home + PULLED[i] * pulled + LANDS[i] * lands + SLAPPED[i] * slapped
		end
		state.pose = pose
	end
	local pose = state.pose
	state.turn = CFrame.Angles(math.rad(pose[4]) * held, math.rad(pose[5]) * held, math.rad(pose[6]) * held)
	state.place = Vector3.new(pose[1], pose[2], pose[3]) * held
	return state.turn, state.place
end

-- How far back the slide is, from nothing to all the way.
local function runs(ammo: number, loading: boolean, progress: number): number
	local back = BACK * state.run
	local out = if state.since < back then math.sqrt(state.since / back) else 1
	if loading and state.empty then
		if state.knob then
			-- Nothing held it, so it is shut, and a hand draws it once the new magazine is in.
			return smooth(share(progress, DRAW)) * (1 - share(progress, LET_GO))
		end
		-- It stands open until the new magazine is in, and then nothing holds it: it does not ease.
		local gone = share(progress, letGo())
		return 1 - gone * gone
	elseif ammo <= 0 and not state.knob then
		return out
	elseif state.since < state.run then
		return if state.since < back then out else 1 - smooth((state.since - back) / (state.run - back))
	end
	return 0
end

--[[ Where a magazine is that was let go, in the frame of the pivot: out of the well the way it
     slides, and from there it falls the way everything falls, turning over as it does. ]]
local function dropped(mag: Rig.Piece, pivot: CFrame, seconds: number): CFrame
	local way = mag.axle.XVector
	if seconds < SLIDES_OUT then
		return CFrame.new(way * (mag.reach * (seconds / SLIDES_OUT) ^ 2))
	end
	local free = seconds - SLIDES_OUT
	local down = pivot:VectorToObjectSpace(-Vector3.yAxis)
	local gone = way * (mag.reach * (1 + 0.6 * free / SLIDES_OUT)) + down * (0.5 * FALLS * free * free)
	local middle = CFrame.new(mag.rest.Position)
	return CFrame.new(gone)
		* middle
		* CFrame.Angles(-TUMBLES * free, 0, TUMBLES * 0.4 * free)
		* middle:Inverse()
end

-- From one place to another around a third.
local function around(from: Vector3, by: Vector3, to: Vector3, a: number): Vector3
	return from:Lerp(by, a):Lerp(by:Lerp(to, a), a)
end

--[[ One that lies on the gun, during a reload: what takes it from where it lies, and where the hand is. The way
     it slides is how it lies once its hind end is up. ]]
local function above(mag: Rig.Piece, edge: Vector3, away: Vector3, progress: number): (CFrame, Vector3)
	local way = mag.axle.XVector
	local up, out, gone
	if progress < BRING[1] then
		up, out = smooth(share(progress, LIFT)), smooth(share(progress, SLIDE))
		gone = smooth(share(progress, CARRY))
	else
		up, out = 1 - share(progress, LAY), LINED_UP_ABOVE * (1 - smooth(share(progress, PUSH)))
		gone = 1 - smooth(share(progress, BRING))
	end
	local lifted = CFrame.new(edge) * CFrame.Angles(-math.asin(way.Y) * up, 0, 0) * CFrame.new(-edge)
	local lies = CFrame.new(way * (mag.reach * out)) * lifted
	local held = state.palm + (lies * mag.rest.Position - mag.rest.Position)
	local hand = around(held, held + AROUND, away, gone)
	return CFrame.new(hand - held) * lies, hand
end

--[[ One frame. `ammo` is what is in the gun, `progress` how far its reload has got, or -1.
     Says what happened in it that somebody should hear: "MagIn" as the new one is home, "Rack"
     as the slide is let go. ]]
function Magazine.step(rig: Rig, pivot: CFrame, dt: number, ammo: number, progress: number): { string }?
	local pieces = rig.pieces
	local before = state.progress
	local loading = progress >= 0
	local events: { string }? = nil
	state.progress = progress
	local function past(moment: number): boolean
		return before < moment and progress >= moment and progress < moment + LATE
	end
	local function say(event: string)
		local list = events or {}
		table.insert(list, event)
		events = list
	end

	-- ── a shot ──────────────────────────────────────────────────────────────
	state.since += dt
	if state.ammo >= 0 and ammo < state.ammo and not loading then
		-- Its slide is home before the next one: so long as the last two were apart, at the most.
		state.run = math.clamp(state.since * 0.9, FASTEST, RUN)
		state.since = 0
		state.shots += 1
	end
	state.ammo = ammo
	if loading and before < 0 then
		state.empty = ammo <= 0
	elseif not loading then
		state.empty = false
	end

	local back = runs(ammo, loading, progress)
	for _, name in { GunPieces.Slide, GunPieces.Bolt } do
		local piece = pieces[name]
		if piece then
			piece.at = piece.reach * back
		end
	end
	local hammer = pieces[GunPieces.Hammer]
	if hammer then
		-- It falls, and the slide throws it back on its way. The first frame of a shot shows it down.
		local caught = if state.since <= 0 and not loading
			then 0
			else math.min(1, math.max(back * 1.4, if state.since < BACK * state.run then 0 else 1))
		hammer.at = hammer.reach * caught
	end
	local trigger = pieces[GunPieces.Trigger]
	if trigger then
		trigger.at = trigger.reach * math.clamp(1 - state.since / PULL, 0, 1)
	end
	local handle = if state.knob then pieces[GunPieces.Bolt] else pieces[GunPieces.Charge]
	if handle and not state.knob then
		handle.at = handle.reach
			* (
				if loading
						and state.empty
						and state.drawn
					then smooth(share(progress, DRAW)) * (1 - share(progress, LET_GO))
					else 0
			)
	end

	-- ── the magazine, and the hand that brings it ───────────────────────────
	local mag = pieces[GunPieces.Magazine]
	-- Out of the picture, whichever way the gun is turned just now.
	local away = state.turn:Inverse() * (rig.hold + AWAY - state.place) - rig.hold
	local hand = if state.one then away else Vector3.zero
	if mag then
		if loading and progress >= BRING[1] then
			state.shots = 0
		end
		-- (Nothing on a magazine: only a drum that is seen to turn has a second motion.)
		mag.spun = if state.shots > 0
			then mag.turned * (state.shots - 1 + smooth(share(state.since, ROUND)))
			else 0
		local way = mag.axle.XVector
		local lined = way * (mag.reach * LINED_UP)
		local carried = CFrame.identity
		local seen = true
		local takes = not state.one and not state.empty
		local edge = state.edge
		if loading and progress < BRING[1] then
			if edge then
				local lies, held = above(mag, edge, away, progress)
				hand = (held :: Vector3) * (if progress < GRAB[2] then smooth(share(progress, GRAB)) else 1)
				carried = lies
				seen = progress < CARRY[2]
			elseif takes then
				-- The hand has it: out of the well with it, and away.
				hand = state.palm * smooth(share(progress, GRAB))
				hand += way * (mag.reach * smooth(share(progress, PULL_OUT)))
				hand = hand:Lerp(away, smooth(share(progress, TAKE)))
				if progress >= PULL_OUT[1] then
					carried = CFrame.new(hand - state.palm)
				end
				seen = progress < TAKE[2]
			else
				hand = hand:Lerp(away, smooth(share(progress, LEAVES_IT)))
				state.fallen = if progress >= DROP then state.fallen + dt else 0
				seen = state.fallen < GONE
				if state.fallen > 0 then
					carried = dropped(mag, pivot, state.fallen)
				end
			end
		elseif loading then
			local comes = smooth(share(progress, BRING))
			local pushed = share(progress, SEAT)
			hand = away:Lerp(state.palm + lined, comes):Lerp(state.palm, pushed * pushed)
			if edge then
				local lies, held = above(mag, edge, away, progress)
				hand = held
				if progress < SEAT[2] then
					carried = lies
				end
			elseif progress < SEAT[2] then
				-- Its foot is in the palm, and it straightens as it comes under the well.
				local heel = CFrame.new(rig.hold + state.palm - PALM)
				carried = CFrame.new(hand - state.palm)
					* heel
					* CFrame.Angles(SLANT_PITCH * (1 - comes), 0, SLANT_ROLL * (1 - comes))
					* heel:Inverse()
			end
			if state.drawn and state.empty and handle then
				local at = state.handle + handle.axle.XVector * handle.at
				hand = hand:Lerp(at, smooth(share(progress, REACH_FOR)))
				hand = hand:Lerp(Vector3.zero, smooth(share(progress, RETURN)))
			elseif state.catch and state.empty then
				local at = state.catch + Vector3.xAxis * (PRESSED * bump(progress, SLAP - 0.02, 0.05))
				hand = hand:Lerp(at, smooth(share(progress, TO_CATCH)))
				hand = hand:Lerp(Vector3.zero, smooth(share(progress, FROM_CATCH)))
			else
				hand = hand:Lerp(if state.one then away else Vector3.zero, smooth(share(progress, LEAVE)))
			end
		end
		if not loading or progress >= BRING[1] then
			state.fallen = 0
		end
		Rig.show(rig, GunPieces.Magazine, seen)
		Rig.show(rig, GunPieces.Rounds, seen)
		rig.carried[GunPieces.Magazine] = carried
		if past(SEAT[2]) then
			say("MagIn")
		end
		local rounds = pieces[GunPieces.Rounds]
		if rounds then
			-- (One that says it goes along with the magazine does so by itself.)
			rig.carried[GunPieces.Rounds] = if rounds.on then CFrame.identity else carried
			local fresh = loading and progress >= BRING[1]
			local left = if fresh then 1 else math.clamp(ammo / state.magazine, 0, 1)
			rounds.at = rounds.reach * (1 - left)
		end
	end
	if loading and state.empty and past(letGo()[1]) then
		say("Rack")
	end
	Rig.place(rig, pivot)

	-- ── the left arm ────────────────────────────────────────────────────────
	if not loading then
		local home = if state.one then away else Vector3.zero
		hand = rig.hand:Lerp(home, math.min(dt * 14, 1))
		if (hand - home).Magnitude < 1e-3 then
			hand = home
		end
	end
	if state.one and #rig.arm > 0 then
		showArm(rig, loading and progress > BRING[1] - 0.02 and progress < LEAVE[2])
	end
	Rig.reach(rig, pivot, hand, state.turn, state.place)
	return events
end

return Magazine
