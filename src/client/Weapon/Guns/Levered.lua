--!strict
--[[
	Levered — a rifle whose lever is worked after every shot, and that is loaded round by round.

	The fingers of the right hand are in the loop of the lever already. A beat after the shot they swing it
	down and forward: the bolt runs back over the hammer, cocks it and throws out what was fired. They
	draw it up again, and the bolt is home with a new round. The left hand never leaves the
	forearm, and neither does the right one for all of that.

	For a reload the gun is turned over to the left, so that the gate in its right side looks up. The
	right hand brings one round after the other, pushes it in with the thumb, and once there are no
	more to bring it goes back into the loop and works it once.

	WHEN is WeaponController's to say, as with a pump gun (Guns/Shells): how far the round that is on its
	way has got, the moment the lever is worked, which is when it is heard, and how far the end of
	the reload is. So a shot breaks it off in the same way, too.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local Rig = require(script.Parent.Rig)

type Rig = Rig.Rig

local Levered = {}

local share, smooth, bump = Rig.share, Rig.smooth, Rig.bump

--[[ One round, as shares of the time it takes: the hand falls away from the gate, has the next one, comes
     up beside it, lays it against it and pushes it through. It is in as the count goes up. ]]
local FALL = { 0, 0.3 }
local HAS_ONE = 0.33
local COME = { 0.34, 0.7 }
local LIFT = { 0.68, 0.84 }
local PUSH = { 0.8, 1 }
-- And of the end of it: the gun upright again, the hand back in the loop. It is worked at RackPoint.
local UPRIGHT = { 0, 0.4 }
local BACK_ON = { 0.02, 0.34 }

-- One stroke of the lever, in seconds: down, held there, and home.
local DOWN, HELD, HOME = 0.12, 0.03, 0.13
-- The share of its way down on which the bolt has not begun to move yet: the lever unlocks it first.
local UNLOCKS = 0.15
-- The hammer is pushed back by the bolt and goes so much faster: slower, and the two would be in each other.
local AHEAD = 2.2

--[[ How the gun is held meanwhile: how far from the hip (right, up, toward the eye, in first person's own
     studs), then its muzzle up, its muzzle to the left, and its top to the left, in degrees. And
     what a round that goes in does to it, and a stroke of the lever. ]]
local OPEN = { -0.2, 0.17, 0.1, 9, -16, 34 }
local THUMBED = { -0.012, 0.004, 0.01, 0.8, 1.2, 3 }
local WORKED = { -0.02, 0.03, 0.02, 4, 0, 3 }

--[[ Where the middle of a round is, from the gate: low, where the hand has got it, out of the picture or
     nearly, and right beside it. In first person's own studs. ]]
local LOW = Vector3.new(0.3, -0.72, 0.34)
local BESIDE = Vector3.new(0.09, -0.01, 0.06)
-- The palm is behind it and outside of it, and goes this much of the way with it.
local PALM = Vector3.new(0.06, -0.06, 0.05)
local FOLLOWS = 0.1
-- How it lies in the hand as it comes: its nose up, and to the left.
local NOSE_UP, NOSE_IN = math.rad(26), math.rad(16)

-- How long the finger is on the trigger.
local PULL = 0.09

local state = {
	ammo = -1,
	progress = -1,
	tail = -1,
	-- Seconds since the last shot, and into the stroke, or less than nothing for none.
	since = 9,
	stroke = -1,
	-- There is a case in it, for the next stroke to throw out. And the hammer has fallen on that.
	fired = false,
	-- The hand has not brought a round yet in this reload.
	first = true,
	-- Where the right hand is, from the grip, but for how far the lever takes it.
	away = Vector3.zero,
	pose = { 0, 0, 0, 0, 0, 0 },
	turn = CFrame.identity,
	place = Vector3.zero,
}

function Levered.fits(rig: Rig): boolean
	return rig.pieces[GunPieces.Lever] ~= nil
end

local function show(rig: Rig, seen: boolean)
	local shell = rig.pieces[GunPieces.Shell]
	local through = if seen then 0 else 1
	if shell and shell.part.Transparency ~= through then
		shell.part.Transparency = through
	end
end

function Levered.stop()
	state.ammo = -1
	state.progress = -1
	state.tail = -1
	state.since = 9
	state.stroke = -1
	state.fired = false
	state.first = true
	state.away = Vector3.zero
	state.pose = { 0, 0, 0, 0, 0, 0 }
	state.turn = CFrame.identity
	state.place = Vector3.zero
end

function Levered.start(rig: Rig)
	Levered.stop()
	show(rig, false)
end

-- It was out of the picture for a while. A stroke it had not made yet is over, and nobody saw it.
function Levered.settle()
	state.since = 9
	state.stroke = -1
	state.fired = false
end

-- The lever is worked, now.
function Levered.pump()
	state.stroke = 0
end

-- How far down the lever is, from nothing to all the way.
local function down(seconds: number): number
	if seconds < 0 then
		return 0
	elseif seconds < DOWN then
		return smooth(seconds / DOWN)
	end
	local gone = math.clamp((seconds - DOWN - HELD) / HOME, 0, 1)
	return 1 - gone * gone
end

--[[ How the gun is held, `held` of the way there. It is asked before the step of the same frame, so it
     stands where the reload was a frame ago. When one is broken off, what it had come to goes back
     with `held`. ]]
function Levered.lean(held: number): (CFrame, Vector3)
	if state.progress >= 0 then
		local open = 1 - smooth(share(state.tail, UPRIGHT))
		local home = if state.tail < 0 then bump(state.progress, PUSH[1], 1 - PUSH[1]) else 0
		local worked = down(state.stroke)
		for i in state.pose do
			state.pose[i] = OPEN[i] * open + THUMBED[i] * home + WORKED[i] * worked
		end
	end
	local pose = state.pose
	state.turn = CFrame.Angles(math.rad(pose[4]) * held, math.rad(pose[5]) * held, math.rad(pose[6]) * held)
	state.place = Vector3.new(pose[1], pose[2], pose[3]) * held
	return state.turn, state.place
end

--[[ One round on its way, `u` of it: what takes the piece there from where it lies in the gun, and where
     the hand is. In the frame of the pivot. A gun without such a piece has the hand all the same. ]]
local function bring(rig: Rig, shell: Rig.Piece?, u: number): (CFrame, Vector3)
	local mouth = if shell then shell.rest.Position else rig.port or Vector3.new(0.1, 0.4, -0.8)
	local way = if shell then shell.axle.XVector else -Vector3.zAxis
	local far = if shell then shell.reach else 0.3
	local port = rig.port or mouth
	local come, lift = smooth(share(u, COME)), smooth(share(u, LIFT))
	local push = smooth(share(u, PUSH))
	local beside = (port + LOW):Lerp(port + BESIDE, come)
	local middle = beside:Lerp(mouth, lift) + way * (far * push)
	local lies = CFrame.Angles(NOSE_UP * (1 - lift), NOSE_IN * (1 - 0.5 * come) * (1 - lift), 0)
	return CFrame.new(middle) * lies * CFrame.new(-mouth),
		beside + PALM + way * (math.min(far, FOLLOWS) * push) - rig.rightHold
end

--[[ One frame. `ammo` is what is in the gun, `progress` how far the round that is on its way has got, or
     -1 with no reload, and `tail` how far the end of one is, or -1 before that. Says "Hull" as the
     bolt lets go of what was fired. ]]
function Levered.step(
	rig: Rig,
	pivot: CFrame,
	dt: number,
	ammo: number,
	progress: number,
	tail: number
): { string }?
	local pieces = rig.pieces
	local before = state.progress
	local loading = progress >= 0
	local events: { string }? = nil

	-- ── a shot, and the stroke after it ─────────────────────────────────────
	state.since += dt
	if state.ammo >= 0 and ammo < state.ammo and not loading then
		state.since = 0
		state.fired = true
		state.stroke = -1
	end
	state.ammo = ammo
	local trigger = pieces[GunPieces.Trigger]
	if trigger then
		trigger.at = trigger.reach * math.clamp(1 - state.since / PULL, 0, 1)
	end
	local swung = 0
	if state.stroke >= 0 then
		state.stroke += dt
		swung = down(state.stroke)
		if state.fired and state.stroke >= DOWN then
			state.fired = false
			events = { "Hull" }
		end
		if state.stroke >= DOWN + HELD + HOME then
			state.stroke = -1
		end
	end
	local lever = pieces[GunPieces.Lever]
	lever.at = lever.reach * swung
	local back = math.clamp((swung - UNLOCKS) / (1 - UNLOCKS), 0, 1)
	local bolt = pieces[GunPieces.Bolt]
	if bolt then
		bolt.at = bolt.reach * back
	end
	local hammer = pieces[GunPieces.Hammer]
	if hammer then
		-- It has fallen with the shot, the bolt runs over it, and there it is caught.
		hammer.at = hammer.reach * (if state.fired then math.min(back * AHEAD, 1) else 1)
	end
	state.tail = tail

	-- ── the rounds, and the hand that brings them ───────────────────────────
	if loading and before < 0 then
		state.first = true
	elseif loading and progress < before then
		state.first = false
	end
	state.progress = progress
	local shell = pieces[GunPieces.Shell]
	local seen = false
	if loading then
		local lies, hand = bring(rig, shell, progress)
		if tail >= 0 then
			hand = hand:Lerp(Vector3.zero, smooth(share(tail, BACK_ON)))
		elseif progress < COME[1] then
			-- From the grip, or from the gate, down to where the next one is.
			local _, from = bring(rig, shell, 1)
			hand = (if state.first then Vector3.zero else from):Lerp(hand, smooth(share(progress, FALL)))
		end
		state.away = hand
		seen = tail < 0 and progress >= HAS_ONE and progress < 1
		if shell then
			rig.carried[GunPieces.Shell] = if seen then lies else CFrame.identity
		end
	else
		state.away = state.away:Lerp(Vector3.zero, math.min(dt * 14, 1))
		if state.away.Magnitude < 1e-3 then
			state.away = Vector3.zero
		end
		if shell then
			rig.carried[GunPieces.Shell] = CFrame.identity
		end
	end
	show(rig, seen)
	Rig.place(rig, pivot)

	-- In the loop the hand goes where that goes. While it brings a round it is not in it.
	local along = Vector3.zero
	if swung > 0 and (not loading or tail >= 0) then
		local held = lever.knob or lever.rest.Position
		along = Rig.moved(lever) * held - held
	end
	Rig.reach(rig, pivot, Vector3.zero, state.turn, state.place)
	Rig.reachRight(rig, pivot, state.away + along, state.turn, state.place)
	return events
end

return Levered
