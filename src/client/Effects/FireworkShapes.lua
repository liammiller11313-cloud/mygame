--!strict
--[[
	FireworkShapes — the five bursts of the Fourth of July, as numbers. Effects/Fireworks draws them.

	  1 FLOWER   red: a round flower of stars, with a small golden heart
	  2 WILLOW   white and gold: it opens slowly, and hangs down in long branches
	  3 STAR     blue: one hoop that stands toward whoever looks, and a white star of five points in it
	  4 CRACKLE  gold: a loose ball of short strokes, and the end of every one of them cracks
	  5 RINGS    three hoops through each other, red, white and blue

	A hoop is drawn by its stars going round in it as it opens: each leaves its trail along the hoop, and those
	meet. Straight out of the middle they would be spokes.

	A star flies the way a real one does: fast out of the burst, held by the air at once, and then falling.
	That has a formula, so no star has a past and any moment of a burst can be asked for: a slow frame
	changes nothing, and a test or a picture asks for the same numbers the game draws.

	On a wall or the ground half of a ball would be inside of it. There every way that goes in is turned round
	to go out, the middle is lifted off by a little, and what falls stops at the surface. What is flat is not
	bent like that: a hoop or a star on the ground stands up out of it, toward whoever looks.
]]

local FireworkShapes = {}

export type Star = {
	-- The way it goes from the middle, and how far that takes it in the end, in studs.
	way: Vector3,
	far: number,
	-- Of one that goes round: where a quarter further on is, how fast it goes there, in radians a second, and
	-- what all of the hoop does besides.
	side: Vector3?,
	round: number,
	rises: Vector3,
	-- How soon the air has it, and how fast it falls after that, in studs a second.
	drag: number,
	falls: number,
	-- When it leaves the middle and how long it burns, in seconds.
	from: number,
	life: number,
	-- 1 to #colors of its look.
	color: number,
	-- How wide its trail is, in studs, and how long that hangs in the air, in seconds.
	wide: number,
	trail: number,
	-- Whether it cracks at its end.
	cracks: boolean,
}

export type Look = {
	name: string,
	-- What each color of star is, from its white-hot start to its end.
	colors: { { Color3 } },
	-- The light on everything round it, how far that goes and how long it takes to be gone.
	light: Color3,
	fades: number,
	-- How many stars on a fast device and on a slow one.
	most: number,
	least: number,
	-- How long the whole of it is, in seconds.
	long: number,
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local RED = { rgb(255, 96, 70), rgb(255, 30, 34), rgb(150, 6, 18) }
local GOLD = { rgb(255, 214, 120), rgb(255, 156, 40), rgb(150, 62, 10) }
local PALE = { rgb(255, 250, 236), rgb(255, 222, 160), rgb(196, 122, 48) }
local WHITE = { rgb(255, 255, 255), rgb(226, 234, 255), rgb(140, 150, 190) }
local BLUE = { rgb(130, 176, 255), rgb(42, 96, 255), rgb(14, 26, 150) }

FireworkShapes.Looks = table.freeze({
	{
		name = "Flower",
		colors = { RED, GOLD },
		light = rgb(255, 76, 62),
		fades = 0.9,
		most = 48,
		least = 27,
		long = 1.8,
	},
	{
		name = "Willow",
		colors = { PALE },
		light = rgb(255, 226, 170),
		fades = 1.2,
		most = 36,
		least = 22,
		long = 3.2,
	},
	{
		name = "Star",
		colors = { BLUE, WHITE },
		light = rgb(86, 128, 255),
		fades = 0.9,
		most = 50,
		least = 32,
		long = 1.9,
	},
	{
		name = "Crackle",
		colors = { GOLD },
		light = rgb(255, 186, 88),
		fades = 0.9,
		most = 42,
		least = 24,
		long = 2.1,
	},
	{
		name = "Rings",
		colors = { RED, WHITE, BLUE },
		light = rgb(255, 206, 214),
		fades = 0.9,
		most = 48,
		least = 30,
		long = 1.9,
	},
}) :: { Look }

FireworkShapes.Count = #FireworkShapes.Looks

-- How large one is on something, and in the air, where there is room for it.
FireworkShapes.OnSurface = 1.08
FireworkShapes.InAir = 2
-- How far its middle is lifted off a surface, in studs.
FireworkShapes.Lift = 1.6

local GOLDEN = math.pi * (3 - math.sqrt(5))
local DOWN = Vector3.new(0, -1, 0)
-- How long the trail along a hoop is, in seconds.
local HOOP = 0.4

-- Number `i` of `count` ways that are spread evenly over a ball.
local function ball(i: number, count: number, turn: number): Vector3
	local y = 1 - 2 * (i - 0.5) / count
	local across = math.sqrt(math.max(1 - y * y, 0))
	local angle = i * GOLDEN + turn
	return Vector3.new(math.cos(angle) * across, y, math.sin(angle) * across)
end

-- A frame whose Z is `way`: a hoop drawn in its X and Y faces there.
local function facing(way: Vector3): CFrame
	local side = if math.abs(way.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local right = side:Cross(way).Unit
	return CFrame.fromMatrix(Vector3.zero, right, way:Cross(right).Unit, way)
end

--[[ Point `i` of `count` along the line of a star of five points, whose points are one from its middle. With a
     count that ten goes into, its ten corners are among them. ]]
local function pointed(i: number, count: number): Vector3
	local along = (i - 1) / count * 10
	local corner = math.floor(along + 1e-6)
	local function at(k: number): Vector3
		local angle = k * math.pi / 5
		return Vector3.new(math.sin(angle), math.cos(angle), 0) * (if k % 2 == 0 then 1 else 0.42)
	end
	return at(corner):Lerp(at(corner + 1), along - corner)
end

--[[ The stars of a burst. `count` is how many there may be, `out` the way out of what it hit, or nil in the air,
     `look` the way to whoever sees it, for what is flat, and `random` answers a number from 0 to 1. ]]
function FireworkShapes.stars(
	number: number,
	count: number,
	out: Vector3?,
	look: Vector3,
	random: () -> number
): { Star }
	local size = if out then FireworkShapes.OnSurface else FireworkShapes.InAir
	local list: { Star } = table.create(count)
	local turn = random() * 2 * math.pi
	local function add(
		way: Vector3,
		far: number,
		drag: number,
		falls: number,
		life: number,
		color: number,
		wide: number,
		trail: number,
		from: number?,
		cracks: boolean?,
		side: Vector3?,
		round: number?,
		rises: Vector3?
	)
		if out and not side then
			local into = way:Dot(out)
			-- Turned round, and never right along the surface.
			way = if into < 0 then way - out * (2 * into) else way
			way = (way + out * 0.08).Unit * way.Magnitude
		end
		table.insert(list, {
			way = way,
			far = far * size,
			side = side,
			round = round or 0,
			rises = (rises or Vector3.zero) * size,
			drag = drag,
			falls = falls,
			from = from or 0,
			life = life,
			color = color,
			wide = wide,
			trail = trail,
			cracks = cracks == true,
		})
	end

	--[[ Which way something flat looks, and how far it goes out of what it hit while it opens, so that it stands
	     there and is not cut off: `half` is half its height. A wall seen from the front needs none of that. ]]
	local function standing(least: number, half: number): (Vector3, Vector3)
		if not out then
			return look, Vector3.zero
		end
		local toward = (look + out * least * math.max(look:Dot(out), 0)).Unit
		return toward, out * half * math.sqrt(math.max(1 - toward:Dot(out) ^ 2, 0))
	end

	if number == 1 then
		-- Even all round, so that it is a flower from everywhere, and a heart that stays small.
		local heart = math.floor(count * 0.2)
		local petals = count - heart
		for i = 1, petals do
			add(ball(i, petals, turn), 12.5 + random() * 0.8, 3.4, 3.4, 1.15 + random() * 0.18, 1, 0.44, 0.55)
		end
		for i = 1, heart do
			add(ball(i, heart, turn + 1), 4.2, 4, 2.4, 0.7 + random() * 0.15, 2, 0.34, 0.2)
		end
	elseif number == 2 then
		-- Few and long. All of them go up and out more than down, and then they only fall.
		for i = 1, count do
			local way = ball(i, count, turn)
			way = Vector3.new(way.X, way.Y * 0.62 + 0.3, way.Z).Unit
			add(way, 9.5 + random() * 2.2, 2, 6.4 + random() * 0.8, 1.9 + random() * 0.5, 1, 0.3, 1.05)
		end
	elseif number == 3 then
		-- Flat, and turned to whoever looks. The hoop first, and the star opens in it.
		local toward, up = standing(0.5, 12)
		local frame = facing(toward)
		local points = math.floor(count * 0.62 / 10 + 0.5) * 10
		local hoop = count - points
		local turns = 2 * math.pi / hoop / HOOP * 1.15
		for i = 1, hoop do
			local angle = i / hoop * 2 * math.pi
			local way = frame:VectorToWorldSpace(Vector3.new(math.cos(angle), math.sin(angle), 0))
			local side = frame:VectorToWorldSpace(Vector3.new(-math.sin(angle), math.cos(angle), 0))
			add(way, 12.5, 3.6, 1.6, 1.4 + random() * 0.08, 1, 0.42, HOOP, nil, nil, side, turns, up)
		end
		for i = 1, points do
			local way = frame:VectorToWorldSpace(pointed(i, points))
			add(way, 8.8, 4.2, 1.6, 1.3 + random() * 0.06, 2, 0.4, 0.1, 0.05, nil, Vector3.zero, 0, up)
		end
	elseif number == 4 then
		-- Nothing even about it: some go far and some do not, and they crack where they end.
		for i = 1, count do
			local way = ball(i, count, turn)
			way = (way + Vector3.new(random() - 0.5, random() - 0.5, random() - 0.5) * 0.7).Unit
			add(
				way,
				6 + random() * 7.5,
				2.8,
				4.6,
				0.75 + random() * 0.55,
				1,
				0.34,
				0.24,
				random() * 0.06,
				true
			)
		end
	else
		-- Each hoop leans another way, is a little later than the one before, and the second turns the other way.
		local each = math.floor(count / 3)
		local toward, up = standing(0.3, 10)
		local to = facing(toward)
		for hoop = 1, 3 do
			local lean = to
				* CFrame.Angles(0, 0, (hoop - 1) * math.pi / 3 + 0.35)
				* CFrame.Angles(math.rad(66), 0, 0)
			local turns = 2 * math.pi / each / HOOP * (if hoop == 2 then -1.15 else 1.15)
			local from = (hoop - 1) * 0.08
			for i = 1, each do
				local angle = i / each * 2 * math.pi
				local way = lean:VectorToWorldSpace(Vector3.new(math.cos(angle), math.sin(angle), 0))
				local side = lean:VectorToWorldSpace(Vector3.new(-math.sin(angle), math.cos(angle), 0))
				add(way, 12.5, 3.4, 1.8, 1.35 + random() * 0.08, hoop, 0.42, HOOP, from, nil, side, turns, up)
			end
		end
	end
	return list
end

--[[ Where a star is `t` seconds after the burst, from its middle. ]]
function FireworkShapes.at(star: Star, t: number): Vector3
	local gone = math.max(t - star.from, 0)
	local held = 1 - math.exp(-star.drag * gone)
	local way = star.way
	if star.side and star.round ~= 0 then
		local angle = star.round * gone
		way = way * math.cos(angle) + star.side * math.sin(angle)
	end
	return way * (star.far * held) + star.rises * held + DOWN * (star.falls * (gone - held / star.drag))
end

--[[ The same with a surface under it: `lift` over that, whose way out is `out`. Nothing goes through. ]]
function FireworkShapes.over(star: Star, t: number, out: Vector3?, lift: number): Vector3
	local at = FireworkShapes.at(star, t)
	if out then
		local above = at:Dot(out) + lift
		if above < 0.15 then
			at += out * (0.15 - above)
		end
	end
	return at
end

--[[ How bright one is, from 0 to 1: at once there, and it dies in the last third of its life. ]]
function FireworkShapes.glow(star: Star, t: number): number
	local share = (t - star.from) / star.life
	if share < 0 or share >= 1 then
		return 0
	end
	return if share < 0.62 then 1 else 1 - ((share - 0.62) / 0.38) ^ 2
end

return table.freeze(FireworkShapes)
