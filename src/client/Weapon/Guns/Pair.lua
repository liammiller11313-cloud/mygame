--!strict
--[[
	Pair — two pistols, one in each hand.

	They take turns, and each has its own slide, hammer and magazine: so each is a rig of its own
	(Guns/Rig), kept in the frame of its own half of the model. Which of them fired is
	ViewmodelController's to say, because the flash goes there as well.

	Neither hand is free for a reload. Both magazines are dropped, both guns go down out of the
	picture, and come back up with full ones. Then the slides are let go, if they stood open.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local Rig = require(script.Parent.Rig)

type Rig = Rig.Rig

local Pair = {}

local share, smooth, bump = Rig.share, Rig.smooth, Rig.bump

-- When each thing happens, as shares of the reload. The left one is a little behind the right.
local DROP = { 0.1, 0.14 }
local FULL = 0.46
local HOME = 0.52
local LET_GO = { 0.76, 0.8 }
-- How long after its moment a thing may still happen: nobody is looking while a menu lies over the guns.
local LATE = 0.27

--[[ How they are held meanwhile, as in Guns/Magazine: up and tipped, so that the magazines are seen
     to go, then down out of the picture, and up again. ]]
local POSE = {
	{ 0, 0, 0, 0, 0, 0, 0 },
	{ 0.1, -0.02, 0.16, 0.05, 20, 0, -8 },
	{ 0.2, -0.02, 0.17, 0.05, 22, 0, -8 },
	{ 0.4, -0.02, -1.15, 0.2, -10, 0, 0 },
	{ 0.5, -0.02, -1.15, 0.2, -10, 0, 0 },
	{ 0.7, -0.02, 0.09, 0.04, 14, 0, 5 },
	{ 0.8, -0.01, 0.07, 0.03, 10, 0, 3 },
	{ 1, 0, 0, 0, 0, 0, 0 },
}
-- What letting the slides go does to them.
local LANDS = { 0, -0.012, -0.03, -3.5, 0, 0 }

-- One that is dropped: seconds to slide out of the well, studs a second faster every second, turns a second, and gone.
local SLIDES_OUT, FALLS, TUMBLES, GONE = 0.12, 24, 5, 0.45
-- One run of a slide, in seconds, and the share of it that goes back. And how long the finger is on the trigger.
local RUN, BACK, PULL = 0.09, 0.36, 0.09

type Half = { rig: Rig, since: number, fallen: number, drop: number }

local halves: { [string]: Half } = {}
local state = {
	ammo = -1,
	progress = -1,
	empty = false,
	pose = { 0, 0, 0, 0, 0, 0 },
}

function Pair.stop()
	table.clear(halves)
	state.ammo = -1
	state.progress = -1
	state.empty = false
	state.pose = { 0, 0, 0, 0, 0, 0 }
end

-- They were out of the picture for a while: their slides have run, and what they dropped is gone.
function Pair.settle()
	for _, half in halves do
		half.since = 9
		half.fallen = if half.fallen > 0 then GONE else 0
	end
end

-- Whether it is two guns with pieces that move. If so they are looked over.
function Pair.fit(built: Model): boolean
	Pair.stop()
	for index, name in { "FL_Right", "FL_Left" } do
		local half = built:FindFirstChild(name)
		local rig = if half and half:IsA("Model") then Rig.build(half) else nil
		if not rig then
			table.clear(halves)
			return false
		end
		halves[name] = { rig = rig, since = 9, fallen = 0, drop = DROP[index] }
	end
	return true
end

-- The one in the right hand, which is the one that carries what hangs from the pair.
function Pair.right(): Rig?
	local half = halves.FL_Right
	return half and half.rig
end

-- One of them was fired.
function Pair.fired(left: boolean)
	local half = halves[if left then "FL_Left" else "FL_Right"]
	if half then
		half.since = 0
	end
end

-- Where the casing of the one that fired last leaves it, in the world.
function Pair.port(): CFrame?
	local last: Half? = nil
	for _, half in halves do
		if not last or half.since < last.since then
			last = half
		end
	end
	local slide = last and last.rig.pieces[GunPieces.Slide]
	if not last or not slide then
		return nil
	end
	local beside = Vector3.new(slide.part.Size.X / 2 + 0.03, 0.01, 0)
	return last.rig.built:GetPivot() * CFrame.new(slide.rest.Position + beside)
end

--[[ How they are held, `held` of the way there. It is asked before the step of the same frame, and one
     that is broken off goes back with `held` from what it had come to. ]]
function Pair.lean(held: number): (CFrame, Vector3)
	local u = state.progress
	if u >= 0 then
		local pose = Rig.along(POSE, u)
		local lands = if state.empty then bump(u, LET_GO[2] - 0.01, 0.1) else 0
		for i in pose do
			pose[i] += LANDS[i] * lands
		end
		state.pose = pose
	end
	local pose = state.pose
	return CFrame.Angles(math.rad(pose[4]) * held, math.rad(pose[5]) * held, math.rad(pose[6]) * held),
		Vector3.new(pose[1], pose[2], pose[3]) * held
end

-- How far back the slide of one of them is, from nothing to all the way.
local function runs(half: Half, loading: boolean, progress: number): number
	local back = BACK * RUN
	local out = if half.since < back then math.sqrt(half.since / back) else 1
	if loading and state.empty then
		-- Nothing holds it once it is let go: it does not ease.
		local gone = share(progress, LET_GO)
		return 1 - gone * gone
	elseif state.ammo <= 0 then
		return out
	elseif half.since < RUN then
		return if half.since < back then out else 1 - smooth((half.since - back) / (RUN - back))
	end
	return 0
end

-- Where a magazine is that was let go, in the frame of its gun.
local function dropped(mag: Rig.Piece, pivot: CFrame, seconds: number): CFrame
	local way = mag.axle.XVector
	if seconds < SLIDES_OUT then
		return CFrame.new(way * (mag.reach * (seconds / SLIDES_OUT) ^ 2))
	end
	local free = seconds - SLIDES_OUT
	local down = pivot:VectorToObjectSpace(-Vector3.yAxis)
	local middle = CFrame.new(mag.rest.Position)
	return CFrame.new(way * (mag.reach * (1 + 0.6 * free / SLIDES_OUT)) + down * (0.5 * FALLS * free * free))
		* middle
		* CFrame.Angles(-TUMBLES * free, 0, TUMBLES * 0.4 * free)
		* middle:Inverse()
end

--[[ One frame. `ammo` is what is in both of them, `progress` how far their reload has got, or -1. Says
     "MagIn" as the new ones are home, and "Rack" as the slides are let go. ]]
function Pair.step(dt: number, ammo: number, progress: number): { string }?
	local before = state.progress
	local loading = progress >= 0
	local events: { string }? = nil
	if loading and before < 0 then
		state.empty = ammo <= 0
	elseif not loading then
		state.empty = false
	end
	state.ammo = ammo
	state.progress = progress
	local function past(moment: number): boolean
		return before < moment and progress >= moment and progress < moment + LATE
	end

	for _, half in halves do
		local rig, pieces = half.rig, half.rig.pieces
		local pivot = rig.built:GetPivot()
		half.since += dt
		local back = runs(half, loading, progress)
		local slide = pieces[GunPieces.Slide]
		if slide then
			slide.at = slide.reach * back
		end
		local hammer = pieces[GunPieces.Hammer]
		if hammer then
			-- It falls, and the slide throws it back on its way.
			local down = half.since < BACK * RUN and not loading
			hammer.at = hammer.reach * math.min(1, math.max(back * 1.4, if down then 0 else 1))
		end
		local trigger = pieces[GunPieces.Trigger]
		if trigger then
			trigger.at = trigger.reach * math.clamp(1 - half.since / PULL, 0, 1)
		end
		local mag = pieces[GunPieces.Magazine]
		if mag then
			local seen, carried = true, CFrame.identity
			if loading and progress < FULL then
				half.fallen = if progress >= half.drop then half.fallen + dt else 0
				seen = half.fallen < GONE
				if half.fallen > 0 then
					carried = dropped(mag, pivot, half.fallen)
				end
			else
				half.fallen = 0
			end
			rig.carried[GunPieces.Magazine] = carried
			for _, name in { GunPieces.Magazine, GunPieces.Rounds } do
				Rig.show(rig, name, seen)
			end
		end
		Rig.place(rig, pivot)
	end

	if past(HOME) then
		events = { "MagIn" }
	end
	if state.empty and past(LET_GO[1]) then
		events = { "Rack" }
	end
	return events
end

return Pair
