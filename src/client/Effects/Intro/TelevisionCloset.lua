--!nonstrict
--[[
	TelevisionCloset: the reporter's picture when the round is FIND THE WAY OUT: a room in
	somebody's home, a closet door standing open, and a hallway behind it that no house has.

		21.3   Dana beside the door; the hallway behind it, yellow, humming with light, too long
		26.4   "Wait. The lights": far down the hallway they go out, one after another,
		       nearer each time, and she leans in to see
		27.5   the picture jumps, every light is on again, and she is not there
		28.2   nobody holds the camera: it leans, and falls
		28.6   it lies on its side in front of the open door, and the lights begin to go again

	Nothing comes out and nothing is seen in there. What frightens is that nothing is.

	The hallway is the Backrooms' own: yellow paper, a wet-looking carpet, square lamps in the
	ceiling. There is no lamp in a ViewportFrame, so every length of it is its own set of parts
	and is colored dark when its lamp is out.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)

local NewsGuestDana = require(script.Parent.NewsGuestDana)
local NewsPeople = require(script.Parent.NewsPeople)
local TelevisionNews = require(script.Parent.TelevisionNews)
local TelevisionParts = require(script.Parent.TelevisionParts)

local layer, solid = TelevisionParts.layer, TelevisionParts.solid
local ease = TelevisionParts.ease

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local rgb = Color3.fromRGB
local NEON = Enum.Material.Neon
local FABRIC = Enum.Material.Fabric

local JUMPS = IntroConfig.Lunge
local LOOKS = 26.35
local LEFT_ALONE = 28.15

-- The opening, in the wall at z = WALL. The camera looks along +Z, so -X is on the right of the picture.
local WALL = 3
local DOOR_X, DOOR_WIDE, DOOR_TALL = -3.1, 3.3, 7.1
local LENGTHS = 11 -- of the hallway
local LONG = 6.4 -- each of them
local HALL_LEFT, HALL_RIGHT, HALL_TALL = 0.6, -6.4, 7.8

local DARK = rgb(16, 14, 8)
local BEHIND = rgb(30, 26, 16)

local TelevisionCloset = {}

function TelevisionCloset.build(parent: Instance, options: any, lines: { any }, breathe: () -> ())
	local phone, reduced = options.phone, options.reduced
	local root = layer(parent, "Closet")
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = BEHIND
	local stage = TelevisionParts.stage(
		root,
		"Home",
		rgb(118, 108, 102),
		rgb(150, 136, 114),
		V(0.5, -0.6, 0.8),
		BEHIND,
		true
	)
	local world = stage.world

	-- ── somebody's home ──
	local paper, line, white = rgb(92, 104, 104), rgb(104, 118, 116), rgb(206, 202, 190)
	local east, west = DOOR_X - DOOR_WIDE / 2, DOOR_X + DOOR_WIDE / 2
	solid(world, "Block", V(16, 12, 0.4), C(west + 8, 6, WALL), paper)
	solid(world, "Block", V(12, 12, 0.4), C(east - 6, 6, WALL), paper)
	solid(world, "Block", V(DOOR_WIDE, 5, 0.4), C(DOOR_X, DOOR_TALL + 2.5, WALL), paper)
	for i = 0, if phone then 6 else 12 do
		local x = west + 0.75 + i * (if phone then 1.6 else 0.8)
		solid(world, "Block", V(0.1, 12, 0.02), C(x, 6, WALL - 0.21), line)
		if i < 5 then
			solid(world, "Block", V(0.1, 12, 0.02), C(east - 0.75 - i * 0.8, 6, WALL - 0.21), line)
		end
	end
	solid(world, "Block", V(15.4, 0.6, 0.12), C(west + 8, 0.3, WALL - 0.25), white)
	solid(world, "Block", V(11.4, 0.6, 0.12), C(east - 6, 0.3, WALL - 0.25), white)
	solid(world, "Block", V(40, 0.4, 24), C(0, -0.2, WALL - 12), rgb(104, 76, 56))
	-- The frame of the door, and the door itself, swung open into the room.
	for side = -1, 1, 2 do
		solid(
			world,
			"Block",
			V(0.42, DOOR_TALL + 0.4, 0.56),
			C(DOOR_X + side * (DOOR_WIDE / 2 + 0.2), DOOR_TALL / 2 + 0.2, WALL - 0.02),
			white
		)
	end
	solid(world, "Block", V(DOOR_WIDE + 1.3, 0.46, 0.6), C(DOOR_X, DOOR_TALL + 0.22, WALL - 0.04), white)
	local leaf = C(east - 0.05, 0, WALL - 0.3) * A(0, rad(104), 0)
	solid(
		world,
		"Block",
		V(DOOR_WIDE, DOOR_TALL - 0.1, 0.22),
		leaf * C(DOOR_WIDE / 2, DOOR_TALL / 2, 0),
		rgb(190, 184, 170)
	)
	for i = 0, 1 do
		solid(
			world,
			"Block",
			V(DOOR_WIDE - 0.9, 2.7, 0.26),
			leaf * C(DOOR_WIDE / 2, 1.9 + 3.2 * i, 0),
			rgb(172, 166, 152)
		)
	end
	solid(world, "Egg", V(0.32, 0.32, 0.8), leaf * C(DOOR_WIDE - 0.35, 3.4, 0), rgb(196, 160, 84))
	breathe()
	-- What was in the closet, thrown out on the floor: they were looking for the back of it.
	for i, row in
		{
			{ -0.6, 1.6, 0.4, rgb(120, 56, 52) },
			{ 0.5, 2.1, 1.4, rgb(66, 82, 112) },
			{ -0.1, 1.1, 2.3, rgb(150, 136, 100) },
		}
	do
		solid(
			world,
			"Egg",
			V(1.9, 0.5, 1.2),
			C(row[1], 0.2 + 0.1 * i, row[2]) * A(0, row[3], 0.1),
			row[4],
			FABRIC
		)
	end
	solid(world, "Block", V(1.4, 0.7, 0.9), C(-5.6, 0.35, 0.8) * A(0, 0.4, 0), rgb(164, 124, 82))
	-- Pictures of a family on the wall, a switch, and a standing lamp, which is all the light there is on this side.
	for _, row in { { 2.6, 6.6, 1.5, 1.9 }, { 4.7, 6.1, 1.2, 1.2 }, { -6.9, 6.3, 1.3, 1.7 } } do
		solid(world, "Block", V(row[3], row[4], 0.12), C(row[1], row[2], WALL - 0.27), rgb(74, 52, 38))
		solid(
			world,
			"Block",
			V(row[3] - 0.3, row[4] - 0.3, 0.06),
			C(row[1], row[2], WALL - 0.35),
			rgb(196, 188, 168)
		)
		for i = -1, 1, 2 do
			solid(
				world,
				"Egg",
				V(0.34, 0.42, 0.05),
				C(row[1] + 0.24 * i, row[2] + 0.12, WALL - 0.38),
				rgb(120, 96, 80)
			)
			solid(
				world,
				"Egg",
				V(0.5, 0.5, 0.04),
				C(row[1] + 0.24 * i, row[2] - 0.34, WALL - 0.37),
				rgb(84, 88, 104)
			)
		end
	end
	solid(world, "Block", V(0.3, 0.46, 0.06), C(west + 0.8, 4.1, WALL - 0.24), rgb(226, 222, 210))
	TelevisionParts.rod(world, V(6.2, 0, 1.4), V(6.2, 6.1, 1.4), 0.14, rgb(60, 52, 46))
	solid(world, "Cylinder", V(1.3, 1.7, 1.7), C(6.2, 6.6, 1.4) * A(0, 0, rad(90)), rgb(255, 222, 160), NEON)
	breathe()

	-- ── what is behind the door ──
	local hall = {}
	local middle, wide = (HALL_LEFT + HALL_RIGHT) / 2, HALL_LEFT - HALL_RIGHT
	for i = 1, LENGTHS do
		local z = WALL + 0.2 + (i - 0.5) * LONG
		local pieces = {}
		local function piece(
			size: Vector3,
			x: number,
			y: number,
			dz: number,
			color: Color3,
			material: Enum.Material?
		)
			table.insert(
				pieces,
				{ part = solid(world, "Block", size, C(x, y, z + dz), color, material), color = color }
			)
		end
		-- It is a little darker with every length, which is what makes it look long.
		local far = 1 - 0.045 * (i - 1)
		local wall = rgb(255 * far, 226 * far, 104 * far)
		piece(V(0.3, HALL_TALL, LONG), HALL_LEFT + 0.15, HALL_TALL / 2, 0, wall)
		piece(V(0.3, HALL_TALL, LONG), HALL_RIGHT - 0.15, HALL_TALL / 2, 0, wall)
		piece(V(0.32, 0.5, LONG), HALL_LEFT + 0.1, 0.25, 0, rgb(170 * far, 146 * far, 74 * far))
		piece(V(0.32, 0.5, LONG), HALL_RIGHT - 0.1, 0.25, 0, rgb(170 * far, 146 * far, 74 * far))
		piece(V(wide, 0.3, LONG), middle, -0.14, 0, rgb(176 * far, 146 * far, 70 * far), FABRIC)
		piece(V(wide, 0.3, LONG), middle, HALL_TALL + 0.15, 0, rgb(250 * far, 234 * far, 160 * far))
		local lamp =
			solid(world, "Block", V(2.6, 0.08, 1.5), C(middle, HALL_TALL - 0.02, z), rgb(255, 250, 214), NEON)
		-- A seam in the paper, and here and there a way off to the side that is only a dark gap.
		piece(
			V(0.04, HALL_TALL, 0.06),
			HALL_LEFT - 0.02,
			HALL_TALL / 2,
			LONG / 2,
			rgb(176 * far, 152 * far, 74 * far)
		)
		piece(
			V(0.04, HALL_TALL, 0.06),
			HALL_RIGHT + 0.02,
			HALL_TALL / 2,
			LONG / 2,
			rgb(176 * far, 152 * far, 74 * far)
		)
		if i == 3 or i == 6 or i == 9 then
			local side = if i == 6 then HALL_LEFT - 0.03 else HALL_RIGHT + 0.03
			piece(V(0.08, 6.4, 3), side, 3.2, 0, rgb(92, 76, 36))
		end
		hall[i] = { pieces = pieces, lamp = lamp, on = 1 }
		if i % 4 == 0 then
			breathe()
		end
	end
	solid(
		world,
		"Block",
		V(wide, HALL_TALL, 0.3),
		C(middle, HALL_TALL / 2, WALL + 0.4 + LENGTHS * LONG),
		rgb(34, 29, 14)
	)

	-- The owner's own Dana, if there is one (NewsGuestDana).
	local came, dana = pcall(NewsGuestDana.reporter, stage.frame, "the house")
	if not came then
		warn("[Intro] the Dana in Assets cannot report from the house: " .. tostring(dana))
	end
	local hers = came and dana ~= nil
	if not hers then
		dana = NewsPeople.reporter(world, phone, rgb(66, 82, 108))
	end
	breathe()
	local mic = {
		{ solid(world, "Cylinder", V(0.72, 0.13, 0.13), C(0, -50, 0), rgb(40, 40, 46)), C(0.05, 0, 0) },
		{ solid(world, "Egg", V(0.36, 0.3, 0.3), C(0, -50, 0), rgb(52, 52, 58)), C(-0.42, 0, 0) },
		{ solid(world, "Block", V(0.2, 0.28, 0.28), C(0, -50, 0), rgb(196, 40, 44)), C(-0.2, 0, 0) },
	}
	-- The yellow of it, out over the floor and the edge of the door.
	local spill = TelevisionParts.glow(root, "Spill", 0, 0, 360, rgb(255, 226, 120), 0.6, phone)

	local closet = { root = root, brightness = 0.6, color = rgb(255, 226, 150) }
	function closet.step(t: number, fallen: boolean, saying: any)
		local alone = t >= JUMPS

		-- ── the lights in there ──
		local gone = 0 -- how many lengths are dark, from the far end
		if t >= LEFT_ALONE then
			gone = (t - 28.55) / 0.13
		elseif not alone and t > LOOKS then
			gone = (t - LOOKS) / 0.12
		end
		local light = 0
		for i, length in hall do
			local on = math.clamp(LENGTHS - i + 1 - gone, 0, 1)
			if reduced then
				on = on * on * (3 - 2 * on)
			end
			-- One of them has always had a loose wire: slow enough to be a fault and not a flash.
			if i == 4 and not reduced then
				on *= 0.72 + 0.28 * math.sin(t * 9) ^ 2
			end
			light += on / LENGTHS
			on = math.floor(on * 20 + 0.5) / 20
			if on ~= length.on then
				length.on = on
				for _, piece in length.pieces do
					piece.part.Color = DARK:Lerp(piece.color, on)
				end
				length.lamp.Color = DARK:Lerp(rgb(255, 250, 214), on)
			end
		end
		closet.brightness = 0.25 + 0.4 * light
		closet.color = rgb(190, 180, 170):Lerp(rgb(255, 226, 150), light)

		-- ── Dana ──
		local leans = ease(t, LOOKS + 0.1, LOOKS + 0.95)
		-- "They opened this door": a look at it over her shoulder.
		local over = TelevisionParts.pulse(t, 22, 23.1, 0.25)
		dana.pose(
			if alone
				then C(0, 0, -60)
				else C(0.5 - 1.5 * leans, 0, 0.3 + 0.75 * leans) * A(0, rad(148) * leans, 0),
			{
				t = t,
				mouth = TelevisionNews.mouth(lines, "DANA", t, saying),
				twist = 0.4 * over,
				turn = 0.6 * over + 0.12 * leans,
				look = Vector2.new(0.6 * over, 0),
				-- (The owner's has her fear in all of her, and maybe a face for it. Both are to be seen while she still looks at
				-- us: she comes back with them from what she has seen in there.)
				worry = if hers then 0.45 + 0.4 * ease(t, 22, 22.6) + 0.15 * leans else 0.4 + 0.6 * leans,
				lean = 0.05 + 0.75 * leans,
				mic = 1 - 0.8 * leans,
			}
		)
		-- It lies where she stood. Nobody dropped it: it was not there, and then it was.
		local micAt = if alone then C(-2.3, 0.16, 0.9) * A(0, 0.7, 0) else C(0, -50, 0)
		for _, piece in mic do
			piece[1].CFrame = micAt * piece[2]
		end

		-- ── the camera ──
		local still = if reduced or alone then 0 else 1
		local hand = V(math.sin(t * 1.1) * 0.04, math.sin(t * 1.6 + 1) * 0.035, 0) * still
		local eye, aim, tilt, fov = V(-1.05, 5.3, -7.7) + hand, V(-1.05, 4.42, 0) + hand * 1.6, 0, 36
		if fallen then
			local settle = if reduced then 0 else math.exp(-(t - 28.6) * 5) * math.cos((t - 28.6) * 22)
			eye, aim, tilt, fov = V(-1.7, 0.65 + 0.1 * settle, -4.6), V(-3, 2.5, 3), rad(84 + 5 * settle), 54
		else
			local see = 0.7 * leans
			aim += V(-0.75 * see, 0, 0)
			eye += V(-0.2 * see, 0, 0.9 * see)
			local over_ = if reduced then 0 else ease(t, LEFT_ALONE, 28.62)
			eye += V(0, -4.4 * over_ * over_, 0)
			aim += V(-0.4 * over_, 2 * over_, 0)
			tilt = rad(76) * over_
		end
		stage.camera.FieldOfView = fov
		stage.camera.CFrame = CFrame.lookAt(eye, aim) * A(0, 0, tilt)
		local x, y, far = TelevisionParts.project(stage, V(DOOR_X, 2.8, WALL))
		spill.move(x, y)
		spill.set(if far > 0 then 0.4 * light else 0)
	end
	return closet
end

return TelevisionCloset
