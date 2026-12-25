--!strict
--[[
	Shots — where the camera of THE LAST QUIET NIGHT is at film time `t` (IntroConfig.Shots).

	Pure: numbers in, a CFrame out, in the room's own frame. The controller puts the room's
	place in front of it, and the pictures made outside Roblox ask the same function.

	Inside a shot the camera goes from one end to the other on a curve that starts and stops
	softly. Between two shots there is nothing: a cut. A shot of `you` looks out of the eyes
	it is handed, and turns the head instead of moving.

	Two things go on top. In the shots where people are frightened somebody seems to be
	holding the camera: a slow sway of a degree or so. And what is loud jolts it: the crash,
	the slam and the bangs after it, each pound on the door, and the door coming in. Both are
	worked out from `t` alone, like everything here, so a screen that jumps ahead lands in the
	same picture.

	Under Reduce Motion there is none of that. A shot is one still picture, taken two thirds
	of the way along its path, which is about where each of them was going. Where your own
	eyes go from one thing to another, they cut from the one to the other half way.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)

local SHOTS = IntroConfig.Shots
local EVENTS = IntroConfig.Events

local STILL = 0.66
local FIELD_OF_VIEW = 50

-- How much each shot is held by a hand: 1 is about a degree either way.
local HELD: { [string]: number } = {
	You = 0.35,
	Listening = 0.35,
	Siren = 0.6,
	Window = 1,
	Recoil = 1.7,
	Door = 1.4,
	Bulb = 0.5,
	Dark = 1.1,
	Torch = 1.3,
}

-- { when, how many degrees, how many seconds until it is gone }
local JOLTS: { { number } } = {
	{ EVENTS.Crash, 1.6, 0.8 },
	{ EVENTS.Slam, 3.2, 0.7 },
	{ EVENTS.Burst, 3.6, 0.6 },
}
for _, bang in EVENTS.Bangs do
	table.insert(JOLTS, { bang.at, 1.7 * bang.hard, 0.3 })
end
for _, at in EVENTS.Pounds do
	table.insert(JOLTS, { at, 1.4, 0.4 })
end

local Shots = {}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Which shot `t` is in: the first before the film, the last after it.
function Shots.index(t: number): number
	for index = #SHOTS, 1, -1 do
		if t >= SHOTS[index].from then
			return index
		end
	end
	return 1
end

-- When you begin to get up, and how long it takes.
local RISES = math.huge
for _, shot in SHOTS do
	if shot.up then
		RISES = math.min(RISES, shot.from)
	end
end
local RISING = 1

--[[ How far you are from where you sat, in the room's frame: Intro/Cast takes your body along by the same. ]]
function Shots.risen(t: number, reduced: boolean): Vector3
	local up = SHOTS[Shots.index(t)].up
	if not up then
		return Vector3.zero
	end
	return if reduced then up else up * smooth((t - RISES) / RISING)
end

local function along(points: { Vector3 }, alpha: number): Vector3
	return if #points > 1 then points[1]:Lerp(points[2], alpha) else points[1]
end

-- Degrees of a turn this way and that, slow and never the same twice.
local function sway(t: number, row: number): number
	return math.noise(t * 0.55, row, 0.5) * 1.5 + math.noise(t * 1.7, row, 9.5) * 0.5
end

--[[ The camera at `t`: its CFrame in the room's frame, its field of view and which shot that
     is. `eyes` is where the player of this screen looks from, on the couch, and `shake` whether
     SCREEN SHAKE lets the loud things jolt it. Nil for the CFrame in the shots that have no
     picture (the black, the title). ]]
function Shots.at(t: number, eyes: Vector3, reduced: boolean, shake: boolean): (CFrame?, number, number)
	local index = Shots.index(t)
	local shot = SHOTS[index]
	local look = shot.look
	local eye = shot.eye
	if not look or not (eye or shot.you) then
		return nil, FIELD_OF_VIEW, index
	end
	local share = (t - shot.from) / math.max(shot.to - shot.from, 0.001)
	local alpha = if reduced then STILL else smooth(share)
	local from = if shot.you or not eye then eyes + Shots.risen(t, reduced) else along(eye, alpha)
	-- Two things looked at out of one's own eyes: the one, then the other.
	local turned = if reduced and shot.you then (if share < 0.5 then 0 else 1) else alpha
	local view = CFrame.lookAt(from, along(look, turned))
	local lens = shot.fov or { FIELD_OF_VIEW }
	local fov = if #lens > 1 then lens[1] + (lens[2] - lens[1]) * alpha else lens[1]
	if reduced then
		return view, fov, index
	end

	local held = HELD[shot.name] or 0
	local pitch, yaw, roll = 0, 0, 0
	if held > 0 then
		pitch, yaw, roll = sway(t, 1.5) * held, sway(t, 4.5) * held, sway(t, 7.5) * held * 0.5
	end
	for row, jolt in JOLTS do
		local since = t - jolt[1]
		if shake and since >= 0 and since < jolt[3] then
			local left = 1 - since / jolt[3]
			local size = jolt[2] * left * left
			-- Down first, as a floor would give, and then it rings.
			pitch -= size * math.cos(since * 34)
			roll += size * 0.6 * math.sin(since * 27 + row)
			yaw += size * 0.35 * math.sin(since * 21 + row)
		end
	end
	return view * CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll)), fov, index
end

return table.freeze(Shots)
