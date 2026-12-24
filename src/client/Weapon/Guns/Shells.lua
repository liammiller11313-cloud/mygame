--!strict
--[[
	Shells — a gun that is loaded shell by shell: the pump guns, and the ones that load themselves.

	After a shot the left hand draws the fore-end back, the bolt goes with it, the hull flies out
	of the side, and both go home again. For a reload the gun comes up and is turned over toward
	that hand, so that the port under it is what there is to see. The hand brings one shell after
	the other from below and pushes each up the tube, goes back to the fore-end once there are
	no more to bring, and works it.

	Without a fore-end that moves the bolt runs by itself with every shot, stays back when nothing
	is left, and is let go once the last new shell is in.

	WHEN is WeaponController's to say, as with every gun: how far the shell that is on its way has
	got, the moment the fore-end is worked, which is when it is heard, and how far the end of the
	reload is, after the last shell.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local Rig = require(script.Parent.Rig)

type Rig = Rig.Rig

local Shells = {}

local share, smooth, bump = Rig.share, Rig.smooth, Rig.bump

--[[ One shell, as shares of the time it takes. Two numbers are from and to. The hand falls away
     from the port, has the next one, comes up under the port with it, lifts it in and pushes it
     up the tube. It is all in as the count goes up. ]]
local FALL = { 0, 0.3 }
local HAS_ONE = 0.33
local COME = { 0.34, 0.72 }
local LIFT = { 0.7, 0.84 }
local PUSH = { 0.8, 1 }
-- And of the end of it, after the last one: the gun upright again, the hand on the fore-end.
local UPRIGHT = { 0, 0.36 }
local BACK_ON = { 0.02, 0.36 }

-- One stroke of the fore-end, in seconds: drawn back, held there, and home.
local DRAWN, HELD, HOME = 0.11, 0.03, 0.12

--[[ How the gun is held meanwhile: how far from the hip (right, up, toward the eye, in first
     person's own studs), then its muzzle up, its muzzle to the left, and its top to the left, in
     degrees, so that less than nothing opens the port to the left hand. And what a shell that
     goes home does to it. ]]
local OPEN = { -0.2, 0.22, 0.12, 12, 13, -48 }
local THUMBED = { 0.005, 0.03, 0.01, 1.6, 0, 3 }

--[[ Where the middle of a shell is, from the port: low, where the hand has got it, out of the
     picture or nearly, and right under it. In first person's own studs. ]]
local LOW = Vector3.new(-0.22, -0.72, 0.26)
local UNDER = Vector3.new(0, -0.07, 0.05)
-- The palm is under it, and goes this much of the way up the tube with it.
local PALM = Vector3.new(0, -0.09, 0.03)
local FOLLOWS = 0.1
-- How it lies in the hand as it comes: its nose up, and to the right.
local NOSE_UP, NOSE_IN = math.rad(30), math.rad(-12)

-- How long the finger is on the trigger.
local PULL = 0.09

-- A bolt that runs by itself: once back and forth, in seconds, and the share of it that goes back.
-- And when it is let go after the last shell, as shares of the end of the reload.
local RUN, BACK = 0.12, 0.36
local LET_GO = { 0.5, 0.58 }

local state = {
	ammo = -1,
	progress = -1,
	tail = -1,
	-- Seconds since the last shot, and into the stroke, or less than nothing for none.
	since = 9,
	stroke = -1,
	-- There is a hull in it, for the next stroke to throw out.
	fired = false,
	-- Its bolt stands back since the last shot, for want of another shell.
	open = false,
	-- It was out of the picture, and this is its first frame since.
	woke = false,
	-- The hand has not brought a shell yet in this reload.
	first = true,
	-- Where the hand is, from where it holds the gun, but for how far the fore-end is back.
	away = Vector3.zero,
	pose = { 0, 0, 0, 0, 0, 0 },
	turn = CFrame.identity,
	place = Vector3.zero,
}

function Shells.fits(rig: Rig): boolean
	return rig.pieces[GunPieces.Pump] ~= nil or rig.pieces[GunPieces.Shell] ~= nil
end

local function show(rig: Rig, seen: boolean)
	local shell = rig.pieces[GunPieces.Shell]
	local through = if seen then 0 else 1
	if shell and shell.part.Transparency ~= through then
		shell.part.Transparency = through
	end
end

function Shells.stop()
	state.ammo = -1
	state.progress = -1
	state.tail = -1
	state.since = 9
	state.stroke = -1
	state.fired = false
	state.open = false
	state.woke = false
	state.first = true
	state.away = Vector3.zero
	state.pose = { 0, 0, 0, 0, 0, 0 }
	state.turn = CFrame.identity
	state.place = Vector3.zero
end

function Shells.start(rig: Rig)
	Shells.stop()
	show(rig, false)
end

-- It was out of the picture for a while. A stroke it had not made yet is over, and nobody saw it.
function Shells.settle()
	state.since = 9
	state.stroke = -1
	state.fired = false
	state.woke = true
end

-- Whether its bolt runs by itself: then nobody has to work anything, and it says when it shuts.
function Shells.runs(rig: Rig): boolean
	return rig.pieces[GunPieces.Pump] == nil and rig.pieces[GunPieces.Bolt] ~= nil
end

-- The fore-end is worked, now.
function Shells.pump()
	state.stroke = 0
end

--[[ How the gun is held, `held` of the way there. It is asked before the step of the same frame,
     so it stands where the reload was a frame ago. When one is broken off, what it had come to
     goes back with `held`. ]]
function Shells.lean(held: number): (CFrame, Vector3)
	if state.progress >= 0 then
		local open = 1 - smooth(share(state.tail, UPRIGHT))
		local home = if state.tail < 0 then bump(state.progress, PUSH[1], 1 - PUSH[1]) else 0
		for i in state.pose do
			state.pose[i] = OPEN[i] * open + THUMBED[i] * home
		end
	end
	local pose = state.pose
	state.turn = CFrame.Angles(math.rad(pose[4]) * held, math.rad(pose[5]) * held, math.rad(pose[6]) * held)
	state.place = Vector3.new(pose[1], pose[2], pose[3]) * held
	return state.turn, state.place
end

-- How far back a bolt is that runs by itself, from nothing to all the way.
local function ran(): number
	if state.open then
		-- It does not ease as it goes home: a spring drives it.
		local gone = share(state.tail, LET_GO)
		return (if state.since < BACK * RUN then math.sqrt(state.since / (BACK * RUN)) else 1)
			* (1 - gone * gone)
	elseif state.since < BACK * RUN then
		return math.sqrt(state.since / (BACK * RUN))
	end
	return 1 - smooth(share(state.since, { BACK * RUN, RUN }))
end

-- How far back the fore-end is, from nothing to all the way.
local function drawn(seconds: number): number
	if seconds < DRAWN then
		return smooth(seconds / DRAWN)
	end
	local gone = math.clamp((seconds - DRAWN - HELD) / HOME, 0, 1)
	return 1 - gone * gone
end

--[[ One shell on its way, `u` of it: where its middle is, what takes the piece there from where
     it lies in the gun, and where the hand is. In the frame of the pivot. ]]
local function bring(rig: Rig, shell: Rig.Piece, u: number): (CFrame, Vector3)
	local mouth, way = shell.rest.Position, shell.axle.XVector
	local port = rig.port or mouth
	local come, lift = smooth(share(u, COME)), smooth(share(u, LIFT))
	local push = smooth(share(u, PUSH))
	local under = (port + LOW):Lerp(port + UNDER, come)
	local middle = under:Lerp(mouth, lift) + way * (shell.reach * push)
	local lies = CFrame.Angles(NOSE_UP * (1 - lift), NOSE_IN * (1 - come), 0)
	return CFrame.new(middle) * lies * CFrame.new(-mouth),
		under + PALM + way * (math.min(shell.reach, FOLLOWS) * push) - rig.hold
end

--[[ One frame. `ammo` is what is in the gun, `progress` how far the shell that is on its way has
     got, or -1 with no reload, and `tail` how far the end of one is, or -1 before that. Says
     "Hull" as the bolt lets go of what was fired, and "Rack" as one that stood open shuts. ]]
function Shells.step(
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
		-- A shot out of the end of a reload has a stroke of its own to come. The one it broke off is over.
		state.stroke = -1
	end
	state.ammo = ammo
	local trigger = pieces[GunPieces.Trigger]
	if trigger then
		trigger.at = trigger.reach * math.clamp(1 - state.since / PULL, 0, 1)
	end
	local back = 0
	if state.stroke >= 0 then
		state.stroke += dt
		back = drawn(state.stroke)
		if state.fired and state.stroke >= DRAWN then
			state.fired = false
			events = { "Hull" }
		end
		if state.stroke >= DRAWN + HELD + HOME then
			state.stroke = -1
		end
	end
	local pump, bolt = pieces[GunPieces.Pump], pieces[GunPieces.Bolt]
	if pump then
		pump.at = pump.reach * back
	end
	state.tail = tail
	if bolt and not pump then
		if ammo <= 0 then
			state.open = true
		elseif state.open and (not loading or tail >= LET_GO[2]) then
			-- (With one shell in it a reload that is broken off lets it go as well.)
			state.open = false
			if (loading or before >= 0) and not state.woke then
				events = { "Rack" }
			end
		end
		back = ran()
	end
	if bolt then
		bolt.at = bolt.reach * back
	end
	state.woke = false

	-- ── the shells, and the hand that brings them ───────────────────────────
	if loading and before < 0 then
		state.first = true
	elseif loading and progress < before then
		state.first = false
	end
	state.progress = progress
	local shell = pieces[GunPieces.Shell]
	local seen = false
	if loading and shell then
		local lies, hand = bring(rig, shell, progress)
		if tail >= 0 then
			hand = hand:Lerp(Vector3.zero, smooth(share(tail, BACK_ON)))
		elseif progress < COME[1] then
			-- From the fore-end, or from the port, down to where the next one is.
			local _, from = bring(rig, shell, 1)
			hand = (if state.first then Vector3.zero else from):Lerp(hand, smooth(share(progress, FALL)))
		end
		state.away = hand
		seen = tail < 0 and progress >= HAS_ONE and progress < 1
		rig.carried[GunPieces.Shell] = if seen then lies else CFrame.identity
	else
		state.away = state.away:Lerp(Vector3.zero, math.min(dt * 14, 1))
		if state.away.Magnitude < 1e-3 then
			state.away = Vector3.zero
		end
		rig.carried[GunPieces.Shell] = CFrame.identity
	end
	show(rig, seen)
	Rig.place(rig, pivot)

	-- On the fore-end the hand goes where that goes. While it has a shell to bring it is not on it.
	local on = if loading and tail < 0 then 0 else 1
	local hand = state.away + (if pump then pump.axle.XVector * (pump.at * on) else Vector3.zero)
	Rig.reach(rig, pivot, hand, state.turn, state.place)
	return events
end

return Shells
