--!nonstrict
--[[
	HealPose — where the hands, the kit and the bandage are, for any moment of using an
	item. Numbers in and numbers out: no instances, no clock and no state, so that
	HealHands can ask for any moment in any order, and a test can ask for all of them.

		local pose = HealPose.kit(0.5, 0.125, "Self")   -- half way; half the arm's thickness

	Everything is in the camera's own axes: right, up and back toward the eye, in studs.
	A stud and a third in front of the eye is where all of it happens, and never higher
	than a fifth of the way up from the middle of the screen to its foot: somebody who is
	healing has to see what is coming.

	── THE FIVE SECONDS ────────────────────────────────────────────────────────
	By share of the time the use takes, because adrenaline shortens it and the hands have
	to be finished when the server is:

	  0.00  both hands bring the kit up by its sides
	  0.15  the left goes over it, dips, and lets the lid down
	  0.25  the right takes a roll out; the left forearm comes across, thumb up
	  0.38  four turns of bandage, from the wrist toward the elbow
	  0.80  pulled tight, and the end pressed down with the flat of the hand, twice
	  0.93  a look at it, and all of it goes down

	── THE ARM THAT GOES ROUND THE OTHER ───────────────────────────────────────
	A hand that circles a forearm would drag its own forearm through it once a turn. This
	one does not, because the right forearm lies along the left one all the way round:
	its elbow is out past the left hand and goes round with it, as when a handle is
	turned. Nothing it crosses is there to be crossed.
]]

local HealPose = {}

local V3 = Vector3.new

export type Hand = {
	-- The middle of the hand, the way its fingers point, the way its palm looks, and the
	-- way from its wrist to its elbow.
	at: Vector3,
	fingers: Vector3,
	palm: Vector3,
	arm: Vector3,
}

export type Pose = {
	left: Hand,
	right: Hand,
	-- The kit's middle and lid, or nil once it has gone.
	kit: CFrame,
	open: number,
	-- Whether the roll is out of the kit, where it is, and what is left on it, 1 to 0.
	roll: CFrame?,
	rollLeft: number,
	-- How far round the bandage has been wound, in turns, and the loose end from the arm
	-- to the roll (two points), if there is one.
	wound: number,
	strip: { Vector3 }?,
	-- 0 to 1: how far the end has been pressed down.
	pressed: number,
}

HealPose.Turns = 4
-- How much of the left forearm the wrap covers, from the wrist end and in studs.
HealPose.WrapFrom = 0.06
HealPose.WrapStep = 0.078
HealPose.WrapWide = 0.112
HealPose.Thick = 0.011
-- How long an arm is drawn: hand, forearm.
HealPose.HandLong = 0.17
HealPose.ForeLong = 0.62

local WIND_FROM, WIND_TO = 0.385, 0.795
-- The new roll's thickness and the last of it.
local ROLL_FULL, ROLL_LAST = 0.195, 0.08
local ROLL_WIDE = 0.115
HealPose.RollWide = ROLL_WIDE

-- ── curves ──────────────────────────────────────────────────────────────────

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

-- Starts and stops without a jerk.
local function ease(x: number): number
	x = clamp01(x)
	return x * x * x * (x * (x * 6 - 15) + 10)
end

local function span(u: number, from: number, to: number): number
	return clamp01((u - from) / (to - from))
end
HealPose.span, HealPose.ease = span, ease

-- Up and down again once between two moments.
local function bump(u: number, from: number, to: number): number
	return math.sin(math.pi * span(u, from, to)) ^ 2
end

local function unit(v: Vector3): Vector3
	return if v.Magnitude > 1e-4 then v.Unit else Vector3.yAxis
end

local function between(a: Hand, b: Hand, t: number): Hand
	return {
		at = a.at:Lerp(b.at, t),
		fingers = unit(a.fingers:Lerp(b.fingers, t)),
		palm = unit(a.palm:Lerp(b.palm, t)),
		arm = unit(a.arm:Lerp(b.arm, t)),
	}
end

type Key = { t: number, hand: Hand }

--[[ A hand that goes from one key to the next, resting at none of them for longer than the
     keys say. ]]
local function along(keys: { Key }, u: number): Hand
	if u <= keys[1].t then
		return keys[1].hand
	end
	for index = 2, #keys do
		local a, b = keys[index - 1], keys[index]
		if u <= b.t then
			return between(a.hand, b.hand, ease((u - a.t) / (b.t - a.t)))
		end
	end
	return keys[#keys].hand
end

local function hand(at: Vector3, fingers: Vector3, palm: Vector3, arm: Vector3): Hand
	return { at = at, fingers = unit(fingers), palm = unit(palm), arm = unit(arm) }
end

-- ── the left forearm, held across ───────────────────────────────────────────

--[[ Its hand, and the way it lies: across the foot of the picture, the hand a little higher
     and further off than the elbow, the thumb up and the palm to the eye. ]]
local ACROSS = unit(V3(0.94, 0.2, -0.27))
local LEFT_HAND = V3(0.22, -0.64, -1.46)
local NEAR = unit(V3(0, 0, 1) - ACROSS * ACROSS.Z)
local TOP = ACROSS:Cross(-NEAR).Unit

HealPose.Across, HealPose.Near, HealPose.Top = ACROSS, NEAR, TOP

local BESIDE_LEFT = hand(V3(-0.36, -0.62, -1.27), V3(0.18, 0.2, -1), V3(1, 0, 0.12), V3(-0.3, -0.75, 0.75))
local BESIDE_RIGHT = hand(V3(0.36, -0.62, -1.27), V3(-0.18, 0.2, -1), V3(-1, 0, 0.12), V3(0.3, -0.75, 0.75))
local function shifted(from: Hand, by: Vector3): Hand
	return { at = from.at + by, fingers = from.fingers, palm = from.palm, arm = from.arm }
end
local UNDER = V3(0, -0.95, 0.12)

local HELD_ACROSS = hand(LEFT_HAND, ACROSS, NEAR, -ACROSS)

local KIT_UP = CFrame.new(0, -0.62, -1.33) * CFrame.Angles(math.rad(-14), 0, 0)
local KIT_LOW = CFrame.new(-0.03, -1.4, -1.36) * CFrame.Angles(math.rad(-34), math.rad(4), 0)

local LEFT_KEYS: { Key } = {
	{ t = 0, hand = shifted(BESIDE_LEFT, UNDER) },
	{ t = 0.1, hand = BESIDE_LEFT },
	{ t = 0.145, hand = BESIDE_LEFT },
	-- Over the top edge of the lid: fingers down behind it, a small dip first.
	{
		t = 0.185,
		hand = hand(V3(-0.13, -0.36, -1.24), V3(0.35, -0.5, -0.8), V3(0.1, -0.8, 0.5), V3(-0.55, -0.45, 0.7)),
	},
	{
		t = 0.25,
		hand = hand(
			V3(-0.17, -0.72, -0.98),
			V3(0.3, -0.85, -0.45),
			V3(0.1, -0.5, 0.85),
			V3(-0.6, -0.4, 0.68)
		),
	},
	-- Low and near, out of the way of the other one coming up with the roll.
	{
		t = 0.3,
		hand = hand(V3(-0.2, -0.88, -1.12), V3(0.6, -0.1, -0.7), V3(0.2, 0.2, 0.9), V3(-0.8, -0.4, 0.4)),
	},
	{ t = 0.365, hand = HELD_ACROSS },
}

local GRASP =
	hand(V3(0.17, -0.56, -1.22), V3(-0.12, -0.55, -0.85), V3(-0.5, -0.65, 0.35), V3(0.55, -0.1, 0.85))
local LIFTED = hand(V3(0.3, -0.34, -1.26), V3(-0.8, -0.1, -0.5), V3(-0.3, -0.9, 0.2), V3(0.85, -0.2, 0.45))
local RIGHT_KEYS: { Key } = {
	{ t = 0, hand = shifted(BESIDE_RIGHT, UNDER) },
	{ t = 0.1, hand = BESIDE_RIGHT },
	{ t = 0.215, hand = BESIDE_RIGHT },
	{ t = 0.27, hand = GRASP },
	{ t = 0.285, hand = GRASP },
	{ t = 0.325, hand = LIFTED },
}

local ASIDE = hand(V3(0.68, -0.31, -1.12), V3(-0.75, 0.2, -0.6), V3(-0.6, -0.7, 0.2), V3(0.7, -0.45, 0.55))
local OFF = hand(V3(0.5, -0.98, -1.2), V3(-0.55, 0.45, -0.7), V3(-0.7, -0.5, 0.2), V3(0.45, -0.75, 0.55))

--[[ How thick the roll is with so much of it left. It goes slowly at first and fast at the
     end, as a roll does. ]]
function HealPose.rollThick(left: number): number
	return ROLL_LAST + (ROLL_FULL - ROLL_LAST) * math.sqrt(clamp01(left))
end

-- ── round the arm ───────────────────────────────────────────────────────────

--[[ How far from the forearm's middle line something with this much room to its own flat
     side has to be at `angle`, so that it clears a square arm at its corners. ]]
local function clear(angle: number, half: number): number
	return half * (1 + 0.42 * math.sin(2 * angle) ^ 2)
end

function HealPose.radial(angle: number): Vector3
	return TOP * math.cos(angle) - NEAR * math.sin(angle)
end

--[[ A point on the left forearm's middle line, `from` studs along it from the wrist. ]]
function HealPose.onArm(left: Hand, from: number): Vector3
	return left.at - ACROSS * (HealPose.HandLong * 0.5 + from)
end

--[[ How many turns are on the arm. Slow to begin and to end, and in every turn quick
     underneath, where the hand is only bringing the roll back, and slower over the top,
     where it pulls. ]]
local function turnsAt(u: number): number
	local t = span(u, WIND_FROM, WIND_TO)
	local even = t + (ease(t) - t) * 0.35
	local turns = even * HealPose.Turns
	return turns - 0.045 * math.sin(2 * math.pi * turns) * math.min(1, turns, HealPose.Turns - turns)
end
HealPose.turnsAt = turnsAt

--[[ The right hand and its roll at so many turns, `half` being half the arm's thickness. ]]
local function winding(
	left: Hand,
	turns: number,
	half: number,
	rollThick: number,
	off: number
): (Hand, Vector3, number)
	-- From over the top, away from the eye, under, and up on the near side.
	local angle = turns * 2 * math.pi
	local out = HealPose.radial(angle)
	local from = HealPose.WrapFrom + HealPose.WrapWide * 0.5 + HealPose.WrapStep * turns
	local rollOut = clear(angle, half + 0.012) + rollThick * 0.5 + 0.02 + off
	local middle = HealPose.onArm(left, from)
	local roll = middle + out * rollOut
	-- The hand is over the outer side of the roll, its fingers round it from the far end.
	local handOut = math.max(rollOut + 0.035, clear(angle, half + 0.012) + half + 0.014)
	local at = middle + out * handOut + ACROSS * (HealPose.HandLong * 0.5 - 0.02)
	-- Over the top and on the near side there is nothing in the elbow's way, so it hangs a
	-- little there, as an elbow does.
	local hang = math.max(0, math.cos(angle + 0.3)) ^ 2
	return hand(at + out * 0.026 * hang, -ACROSS, -out, ACROSS + (NEAR * 0.22 - TOP * 0.07) * hang),
		roll,
		angle
end

-- ── a medkit ────────────────────────────────────────────────────────────────

--[[ The first third, which is the same whoever it is for: up, open, a roll out. ]]
local function opening(u: number, left: Hand, right: Hand): Pose
	-- The kit comes up a touch too far and settles, gives under the lid, and goes low.
	local up = ease(span(u, 0, 0.1))
	local settle = 0.03 * math.sin(math.pi * span(u, 0.075, 0.15)) * (1 - span(u, 0.075, 0.15))
	local tug = bump(u, 0.18, 0.25) * 0.035
	local kit = KIT_UP:Lerp(KIT_LOW, ease(span(u, 0.3, 0.375)))
	kit = CFrame.new(UNDER * (1 - up) + V3(0, settle - tug, 0)) * kit
	if u < 0.145 then
		left, right = shifted(left, V3(0, settle, 0)), shifted(right, V3(0, settle, 0))
	end
	-- Falls open past where it hangs, and swings back once.
	local fall = span(u, 0.195, 0.24)
	return {
		left = left,
		right = right,
		kit = kit,
		open = 118 * fall * fall + 9 * math.sin(2 * math.pi * span(u, 0.24, 0.3)) * (1 - span(u, 0.24, 0.3)),
		roll = nil,
		rollLeft = 1,
		wound = 0,
		strip = nil,
		pressed = 0,
	}
end

-- Where a roll is in a hand that is only carrying it: under the fingers, half out of them.
local function carried(right: Hand): Vector3
	return right.at + right.fingers * 0.1 + right.palm * 0.06
end

local function rollAcross(at: Vector3): CFrame
	return CFrame.fromMatrix(at, ACROSS, TOP, ACROSS:Cross(TOP))
end

function HealPose.kit(u: number, half: number, kind: string): Pose
	if kind == "Friend" then
		return HealPose.friend(clamp01(u))
	end
	u = clamp01(u)
	local left = along(LEFT_KEYS, u)
	local right = along(RIGHT_KEYS, u)

	local pose = opening(u, left, right)
	if u < 0.285 then
		return pose
	end

	local turns = turnsAt(u)
	local rollThick = HealPose.rollThick(1 - turns / HealPose.Turns)
	pose.rollLeft = 1 - turns / HealPose.Turns
	pose.wound = turns

	-- The arm gives a little toward wherever it is being pulled, and turns under it.
	local working = ease(span(u, 0.37, 0.42)) * (1 - ease(span(u, 0.78, 0.83)))
	if working > 0 then
		local pull = HealPose.radial(turns * 2 * math.pi + 0.5)
		left = shifted(left, pull * 0.02 * working)
		pose.left = left
	end

	local tight = bump(u, 0.79, 0.845)
	local wound, rollAt, angle = winding(left, turns, half, rollThick, 0.055 * tight)
	local over = ease(span(u, 0.33, 0.385))
	right = if over < 1 then between(right, wound, over) else wound
	local roll = if over < 1 then carried(right):Lerp(rollAt, over) else rollAt

	-- The end is torn off and pressed down: over the top, flat, twice, and rubbed along.
	local down = ease(span(u, 0.82, 0.85))
	if down > 0 then
		local press = 0.03 * (1 - bump(u, 0.845, 0.875) - 0.7 * bump(u, 0.875, 0.905))
		local from = HealPose.WrapFrom + HealPose.WrapStep * HealPose.Turns * 0.55
		local rub = -0.03 * math.sin(math.pi * 2 * span(u, 0.85, 0.91))
		local flat = hand(
			HealPose.onArm(left, from)
				+ TOP * (half * 2 + 0.025 + press)
				+ NEAR * 0.02
				+ ACROSS * (0.04 + rub),
			unit(-ACROSS * 0.75 - NEAR * 0.65),
			-TOP,
			unit(ACROSS * 0.75 + NEAR * 0.55 + V3(0, 0.05, 0))
		)
		right = between(right, flat, down)
		pose.pressed = ease(span(u, 0.85, 0.88))
		-- And off it again, to the side it came from; the arm turns to show what was done.
		local done = ease(span(u, 0.91, 0.965))
		if done > 0 then
			right = between(right, ASIDE, ease(span(u, 0.91, 0.95)))
			right = between(right, OFF, ease(span(u, 0.94, 0.985)))
			pose.left = shifted(left, (TOP * 0.05 + V3(-0.03, 0, 0.04)) * ease(span(u, 0.945, 0.985)))
		end
	end
	pose.right = right
	if u < 0.84 then
		pose.roll = rollAcross(roll)
		if turns > 0.02 then
			-- From the corner of the arm the roll last went round, or the flat it is over.
			local back = angle - 0.75
			local start = HealPose.onArm(
				left,
				HealPose.WrapFrom + HealPose.WrapWide * 0.5 + HealPose.WrapStep * turns
			) + HealPose.radial(back) * (clear(back, half) + 0.012)
			local tangent = HealPose.radial(angle - math.pi / 2)
			pose.strip = { start, roll + tangent * rollThick * 0.4 }
		end
	end
	return pose
end

-- ── a friend's ──────────────────────────────────────────────────────────────

--[[ Both hands out in front, the left holding the end on whoever it is, the right going
     round with the roll. Wherever the friend stands, that is between the hands and the
     middle of the screen, so nothing here is drawn on them: the bandage is the length
     that is pulled off the roll, and the hands are what is seen to work. ]]
local ON_THEM =
	hand(V3(-0.25, -0.5, -1.74), V3(0.42, 0.24, -0.88), V3(0.72, -0.35, -0.6), V3(-0.34, -0.48, 0.81))
local FRIEND_LEFT: { Key } = table.clone(LEFT_KEYS)
FRIEND_LEFT[#FRIEND_LEFT] = { t = 0.375, hand = ON_THEM }
local AROUND = V3(0.24, -0.52, -1.86)

local function roundThem(turns: number): Hand
	local angle = turns * 2 * math.pi
	return hand(
		AROUND + V3(0.14 * math.sin(angle), 0.11 * math.cos(angle), -0.09 * math.cos(angle)),
		V3(-0.5, 0.18 + 0.15 * math.cos(angle), -0.85),
		V3(-0.75, -0.55 * math.cos(angle) - 0.1, -0.3),
		V3(0.42 + 0.1 * math.sin(angle), -0.45, 0.79)
	)
end

function HealPose.friend(u: number): Pose
	local pose = opening(u, along(FRIEND_LEFT, u), along(RIGHT_KEYS, u))
	if u < 0.285 then
		return pose
	end
	local turns = turnsAt(u)
	pose.rollLeft = 1 - turns / HealPose.Turns
	local over = ease(span(u, 0.33, 0.39))
	local right = between(pose.right, roundThem(turns), over)
	pose.left = shifted(pose.left, V3(0, 0.012 * math.sin(turns * 2 * math.pi), 0) * over)
	-- The end pressed down with the flat of the hand, twice, and both of them let go.
	local down = ease(span(u, 0.81, 0.85))
	if down > 0 then
		local push = -0.05 * (bump(u, 0.85, 0.88) + 0.7 * bump(u, 0.88, 0.91))
		local flat = hand(
			V3(0.09, -0.47, -1.84 + push),
			V3(-0.35, 0.75, -0.5),
			V3(-0.15, 0.1, -1),
			V3(0.4, -0.55, 0.72)
		)
		right = between(right, flat, down)
	end
	local done = ease(span(u, 0.92, 1))
	pose.right = shifted(right, V3(0.06, -0.12, 0.3) * done)
	pose.left = shifted(pose.left, V3(-0.05, -0.12, 0.28) * done)
	if u < 0.835 then
		local roll = carried(pose.right)
		pose.roll = rollAcross(roll)
		if over > 0.9 then
			pose.strip = { pose.left.at + pose.left.fingers * 0.1 + pose.left.palm * 0.1, roll }
		end
	end
	return pose
end

-- ── pills and adrenaline ────────────────────────────────────────────────────

--[[ Three quarters of a second, by the left hand. The first of it is the gun going, whose own
     left hand would be a second one beside this. Then the bottle comes up, is shaken twice and goes to the mouth, which is under the picture and nearly
     behind it; the injector comes up, is seen, and goes down into the thigh. ]]
HealPose.QuickSeconds = 0.75

local FROM_BELT = hand(V3(-0.5, -1.35, -0.95), V3(0.1, 0.5, -0.86), V3(0.95, 0.1, 0.1), V3(-0.3, -0.75, 0.6))
local SHOWN = hand(V3(-0.27, -0.58, -1.12), V3(0.2, 0.72, -0.66), V3(0.97, -0.1, 0.1), V3(-0.38, -0.72, 0.58))
local TO_MOUTH = hand(V3(-0.1, -0.62, -0.42), V3(0.35, 0.85, 0.3), V3(0.75, 0.1, 0.6), V3(-0.55, -0.8, -0.1))
local TO_THIGH = hand(V3(-0.24, -1.35, -0.82), V3(0.2, -0.55, -0.8), V3(0.9, 0.1, -0.3), V3(-0.3, 0.55, 0.75))
local PILL_KEYS: { Key } = {
	{ t = 0.16, hand = FROM_BELT },
	{ t = 0.4, hand = SHOWN },
	{ t = 0.62, hand = SHOWN },
	{ t = 1, hand = TO_MOUTH },
}
local SHOT_KEYS: { Key } = {
	{ t = 0.16, hand = FROM_BELT },
	{ t = 0.42, hand = SHOWN },
	{ t = 0.58, hand = shifted(SHOWN, V3(0, 0.05, 0)) },
	{ t = 0.86, hand = TO_THIGH },
	{ t = 1, hand = TO_THIGH },
}

--[[ The left hand, and the middle of what is in it with its top along the frame's Y. ]]
function HealPose.quick(u: number, injector: boolean, half: number): (Hand, CFrame)
	u = clamp01(u)
	local left = along(if injector then SHOT_KEYS else PILL_KEYS, u)
	local turn = 0
	if not injector then
		-- The shake: two of them, in the wrist more than in the arm.
		local shake = math.sin(2 * math.pi * 2 * span(u, 0.4, 0.62)) * (if u > 0.4 and u < 0.62 then 1 else 0)
		left = shifted(left, V3(0, 0.035 * shake, 0))
		turn = 0.3 * shake + 1.7 * ease(span(u, 0.66, 0.95))
	else
		-- Turned over in the hand on its way down, the needle first.
		turn = math.pi * ease(span(u, 0.5, 0.72))
	end
	local up = left.fingers - left.palm * left.fingers:Dot(left.palm)
	local held = CFrame.fromMatrix(
		left.at + left.palm * (half + 0.03) + left.fingers * 0.05,
		left.palm,
		up.Unit,
		left.palm:Cross(up.Unit)
	)
	return left, held * CFrame.Angles(-turn, 0, 0)
end

return HealPose
