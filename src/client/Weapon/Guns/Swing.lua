--!strict
--[[
	Swing — something heavy that hangs from a gun by a ring and swings there by its own weight: the
	Lamplighter's lantern, and the string of firecrackers on the Fourth of July.

	Guns/Charm is for a tag on a chain, which is light, goes wherever the air takes it and may touch
	the gun. This is for what must not. A lantern hangs an inch in front of a brass pole, so it swings
	freely away from it, a little to both sides, and next to nothing back into it, however fast somebody
	turns and wherever they look: straight up, straight down hangs through the pole.

	It is one weight on a rod that cannot stretch, and only what the ring does moves it: a step, a jump, a
	turn, a shot, a stop. Running straight on moves the ring at one speed, and that is nothing. What it
	feels of that is less than it would really (FEELS), or it stood at the end of its way all through a
	run. It knows no gun and no rig, only a frame whose barrel is -Z and whose top is +Y: Guns/Lantern
	and Guns/Porch use it in the player's own hands, Effects/SpecialCarriers in everybody else's.
]]

local Swing = {}

export type How = {
	-- Swings in a second, and what the air takes from it in one.
	beat: number,
	air: number,
	-- How far it may go, in degrees: away along the barrel, back toward the grip, to either side.
	ahead: number,
	back: number,
	side: number,
	-- The share of what the ring does that reaches it.
	feels: number,
}

export type Swing = {
	how: How,
	-- The ring, and where the weight hangs under it at rest, in the frame it hangs in.
	ring: Vector3,
	long: number,
	-- From the ring to the weight, one long, in the world, and how fast that goes.
	way: Vector3,
	speed: Vector3,
	-- Where the ring was, and how fast it went.
	from: Vector3,
	went: Vector3,
	fresh: boolean,
	-- Where it is now: what takes everything on it from its place to there, in that frame.
	by: CFrame,
}

-- How finely it is worked out. Beyond JUMP studs in one frame the ring was put somewhere else.
local STEP = 1 / 90
local MOST_STEPS = 5
local JUMP = 5
-- Nothing pulls at the ring harder than this, in studs a second every second.
local HARDEST = 130
-- What is left of its swing when it comes to the end of its way: it knocks, and swings back a little.
local KNOCK = 0.25
-- How much of its freedom it has while the gun is aimed, and how much more the air takes from it then.
local AIMED, STILLER = 0.16, 9
-- And under Reduce Motion.
local REDUCED = 0.3

local DOWN = Vector3.new(0, -1, 0)

function Swing.new(ring: Vector3, long: number, how: How): Swing
	return {
		how = how,
		ring = ring,
		long = math.max(long, 0.02),
		way = DOWN,
		speed = Vector3.zero,
		from = Vector3.zero,
		went = Vector3.zero,
		fresh = true,
		by = CFrame.identity,
	}
end

-- It hangs still, wherever the gun is by the next frame.
function Swing.rest(swing: Swing)
	swing.fresh = true
	swing.speed = Vector3.zero
	swing.by = CFrame.identity
end

--[[ A push at what hangs, in the frame it hangs in: so many of its own lengths a second. ]]
function Swing.push(swing: Swing, frame: CFrame, push: Vector3)
	swing.speed += frame:VectorToWorldSpace(push)
end

--[[ `way` in the gun's own frame, brought back to how far it may go: `room` is the share of that it has. ]]
local function within(how: How, way: Vector3, room: number): Vector3
	local under = math.max(-way.Y, 0.02)
	local ahead = math.atan2(-way.Z, under)
	local side = math.atan2(way.X, under)
	local far = math.rad(how.side) * room
	ahead = math.clamp(ahead, -math.rad(how.back), math.rad(how.ahead) * room)
	side = math.clamp(side, -far, far)
	return Vector3.new(math.tan(side), -1, -math.tan(ahead)).Unit
end

--[[ One frame. `frame` is the gun's, in the world, `aimed` how far it is brought to the eye. Answers what
     takes everything that hangs there from its place to where it is, in that frame. ]]
function Swing.step(swing: Swing, frame: CFrame, dt: number, aimed: number, reduced: boolean): CFrame
	local how = swing.how
	local ring = frame:PointToWorldSpace(swing.ring)
	local room = (1 - aimed * (1 - AIMED)) * (if reduced then REDUCED else 1)
	if swing.fresh or (ring - swing.from).Magnitude > JUMP then
		swing.fresh = false
		swing.from = ring
		swing.went = Vector3.zero
		swing.speed = Vector3.zero
		swing.way = frame:VectorToWorldSpace(within(how, frame:VectorToObjectSpace(DOWN), room))
	end
	if dt > 1e-4 then
		local went = (ring - swing.from) / dt
		local pulled = (went - swing.went) / dt
		if pulled.Magnitude > HARDEST then
			pulled = pulled.Unit * HARDEST
		end
		swing.from, swing.went = ring, went

		local steps = math.clamp(math.ceil(dt / STEP), 1, MOST_STEPS)
		local each = math.min(dt / steps, STEP * 2)
		local pace = (how.beat * 2 * math.pi) ^ 2
		-- All of it in its own lengths: what pulls it down, and against whatever the ring does.
		local pull = DOWN * pace - pulled * (how.feels * room / swing.long)
		local keep = math.exp(-(how.air + STILLER * aimed) * each)
		for _ = 1, steps do
			local speed = (swing.speed + pull * each) * keep
			local free = (swing.way + speed * each).Unit
			local held = frame:VectorToWorldSpace(within(how, frame:VectorToObjectSpace(free), room))
			local now = (held - swing.way) / each
			if (held - free).Magnitude > 1e-3 then
				now *= KNOCK
			end
			swing.speed = now
			swing.way = held
		end
	end

	-- It hangs along that line, and faces the way the gun does.
	local up = -frame:VectorToObjectSpace(swing.way)
	local right = Vector3.xAxis - up * up.X
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.zAxis:Cross(up).Unit
	swing.by = CFrame.fromMatrix(swing.ring, right, up, right:Cross(up)) * CFrame.new(-swing.ring)
	return swing.by
end

-- How far it is from hanging straight under its ring, in degrees.
function Swing.off(swing: Swing): number
	local _, angle = swing.by:ToAxisAngle()
	return math.deg(math.abs(angle))
end

--[[ A lantern on a goose neck, right before the end of the pole. ]]
Swing.LANTERN = table.freeze({ beat = 1.15, air = 1.3, ahead = 34, back = 5, side = 26, feels = 0.3 }) :: How
-- A string of firecrackers: light, quick, and nothing behind it but air.
Swing.CRACKERS =
	table.freeze({ beat = 1.9, air = 1.9, ahead = 60, back = 52, side = 46, feels = 0.45 }) :: How

return Swing
