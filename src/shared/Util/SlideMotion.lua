--!strict
--[[
	SlideMotion — how a slide moves: arithmetic, and nothing else.

	Client/Input/SlideController asks it once a frame which way the body should be
	going and how fast, and puts that on the body. Every number is GameConfig.Slide's.
	Nothing in here touches an instance, so the minute in that table's comment can be
	run on this very file.
]]

local GameConfig = require(script.Parent.Parent.Config.GameConfig)

local SLIDE = GameConfig.Slide

local SlideMotion = {}

export type Motion = {
	heading: Vector3, -- level, one long: the way the body is going, not the way it looks
	speed: number, -- studs a second along it
	run: number, -- the speed they were running at, which is what "over" is measured by
	age: number, -- seconds, from the press; from the jump once it has become one
}

-- A stick this close to its middle is not leaning anywhere.
local LEAN = 0.15
-- And pulled this far round from the way they are going, it means stop.
local BACK = -0.5

--[[ The heading, turned toward the way the stick leans by what a slide allows, and
     whether it is being pulled back on instead. ]]
local function steered(heading: Vector3, wish: Vector3, dt: number): (Vector3, boolean)
	local lean = math.min(math.sqrt(wish.X * wish.X + wish.Z * wish.Z), 1)
	if lean < LEAN then
		return heading, false
	end
	local along = (heading.X * wish.X + heading.Z * wish.Z) / lean
	if along < BACK then
		return heading, true
	end
	local across = (heading.X * wish.Z - heading.Z * wish.X) / lean
	local most = math.rad(SLIDE.SteerRate) * lean * dt
	local turn = math.clamp(math.atan2(across, along), -most, most)
	local cos, sin = math.cos(turn), math.sin(turn)
	return Vector3.new(heading.X * cos - heading.Z * sin, 0, heading.X * sin + heading.Z * cos), false
end

--[[ A slide out of a run at `velocity`. Somebody already faster than a slide starts,
     thrown clear of a blast and landing on their feet, is not slowed down by one. ]]
function SlideMotion.begin(velocity: Vector3): Motion
	local run = math.sqrt(velocity.X * velocity.X + velocity.Z * velocity.Z)
	local burst = math.min(run * SLIDE.Boost, SLIDE.StartSpeedMax)
	return {
		heading = Vector3.new(velocity.X / run, 0, velocity.Z / run),
		speed = math.min(math.max(run, burst), SLIDE.SpeedMax),
		run = run,
		age = 0,
	}
end

--[[ One frame on the floor. `grade` is the rise of the ground under them over its
     run, along the way they are going: negative is downhill. `wish` is the
     Humanoid's MoveDirection, which is the stick or the keys. ]]
function SlideMotion.step(motion: Motion, dt: number, grade: number, wish: Vector3)
	-- What the floor takes at the middle of the frame, so 30 frames a second slide as far as 60.
	local drag = SLIDE.Friction + SLIDE.FrictionRise * (motion.age + dt / 2)
	motion.age += dt
	local heading, back = steered(motion.heading, wish, dt)
	motion.heading = heading
	if back then
		drag += SLIDE.BrakeDrag
	end
	motion.speed = math.clamp(motion.speed - (drag + SLIDE.SlopePull * grade) * dt, 0, SLIDE.SpeedMax)
end

--[[ Whether a slide on the floor is done, by itself. ]]
function SlideMotion.over(motion: Motion, held: boolean): boolean
	return motion.age >= SLIDE.MaxTime
		or motion.speed <= motion.run * (if held then SLIDE.EndsAt else SLIDE.RisesAt)
end

--[[ Off the floor, by a jump or over an edge: the rest is flight. ]]
function SlideMotion.leave(motion: Motion, jumped: boolean)
	motion.age = 0
	if jumped then
		motion.speed *= SLIDE.JumpKeep
	end
end

--[[ One frame of that. ]]
function SlideMotion.glide(motion: Motion, dt: number, wish: Vector3)
	motion.age += dt
	local heading, back = steered(motion.heading, wish, dt)
	motion.heading = heading
	local drag = SLIDE.AirDrag + (if back then SLIDE.BrakeDrag else 0)
	motion.speed = math.max(motion.speed - drag * dt, 0)
end

return table.freeze(SlideMotion)
