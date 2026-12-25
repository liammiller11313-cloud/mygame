--!nonstrict
--[[
	TelevisionAdvert: WALLY THE NIGHT-LIGHT, three seconds of it.

	A child's bedroom, the game's own walrus on the shelf by the bed, and the loudest lettering
	on television. It goes with what the voice says:

		8.5    "Wally the Night-Light!"   the lamp is on, the name bounces in, he bounces
		9.95   "When it gets dark,"       the lamp goes out, and something looks out from under the bed
		10.6   "he stays on."             his belly lights up, and whatever that was thinks better of it
		11     the price, on a star

	It is a joke here, and forty seconds later it is not: he stands by the TV in the room too,
	and is the only thing in the house that is still on (IntroConfig.Room.Wally).

	He is built after WALLY in Assets/PickupModels, piece for piece. That one is the server's,
	and this screen cannot ask for it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)

local TelevisionParts = require(script.Parent.TelevisionParts)

local box, words, layer, solid =
	TelevisionParts.box, TelevisionParts.words, TelevisionParts.layer, TelevisionParts.solid
local ease, pulse = TelevisionParts.ease, TelevisionParts.pulse

local V, C = Vector3.new, CFrame.new
local rad = math.rad
local rgb = Color3.fromRGB
local NEON = Enum.Material.Neon
local FABRIC = Enum.Material.Fabric

local CHEER = Enum.Font.LuckiestGuy
local WHITE = rgb(255, 255, 255)

local FROM = 8.5
local LAMP_OUT = 9.95
local GLOWS = 10.55
local PRICE = 11

local HIDE, HIDE_PALE, HIDE_DARK = rgb(122, 104, 96), rgb(168, 146, 134), rgb(92, 78, 72)
local IVORY, EYE, BRASS = rgb(238, 228, 204), rgb(24, 20, 20), rgb(196, 156, 74)

local function at(x: number, y: number, z: number, a: number?, b: number?, c: number?): CFrame
	return C(x, y, z) * CFrame.Angles(rad(a or 0), rad(b or 0), rad(c or 0))
end

local WALLY = {
	{ "Egg", V(1.3, 1.02, 1.5), at(0, 0.56, 0.18), HIDE },
	{ "Egg", V(1.0, 0.74, 0.9), at(0, 0.93, -0.02), HIDE },
	{ "Egg", V(0.86, 0.76, 0.8), at(0, 1.16, -0.18), HIDE },
	{ "Egg", V(0.72, 0.72, 0.72), at(0, 0.38, -0.32), rgb(255, 214, 140), NEON },
	{ "Egg", V(0.36, 0.3, 0.32), at(0.15, 1.04, -0.54), HIDE_PALE },
	{ "Egg", V(0.36, 0.3, 0.32), at(-0.15, 1.04, -0.54), HIDE_PALE },
	{ "Egg", V(0.17, 0.12, 0.12), at(0, 1.17, -0.65), EYE },
	{ "Egg", V(0.12, 0.46, 0.12), at(0.14, 0.83, -0.62, -6, 0, 4), IVORY },
	{ "Egg", V(0.12, 0.46, 0.12), at(-0.14, 0.83, -0.62, -6, 0, -4), IVORY },
	{ "Cylinder", V(0.3, 0.03, 0.03), at(0.38, 1.08, -0.6, 0, 20, 8), IVORY },
	{ "Cylinder", V(0.3, 0.03, 0.03), at(0.38, 1, -0.6, 0, 20, -8), IVORY },
	{ "Cylinder", V(0.3, 0.03, 0.03), at(-0.38, 1.08, -0.6, 0, -20, -8), IVORY },
	{ "Cylinder", V(0.3, 0.03, 0.03), at(-0.38, 1, -0.6, 0, -20, 8), IVORY },
	{ "Egg", V(0.13, 0.13, 0.13), at(0.22, 1.3, -0.48), EYE },
	{ "Egg", V(0.13, 0.13, 0.13), at(-0.22, 1.3, -0.48), EYE },
	-- (A spark in each eye, which he has not got in the game: there he is seen from farther away.)
	{ "Egg", V(0.04, 0.04, 0.03), at(0.2, 1.33, -0.54), WHITE, NEON },
	{ "Egg", V(0.04, 0.04, 0.03), at(-0.24, 1.33, -0.54), WHITE, NEON },
	{ "Egg", V(0.62, 0.16, 0.36), at(0.66, 0.16, -0.2, 0, 24, -14), HIDE_DARK },
	{ "Egg", V(0.62, 0.16, 0.36), at(-0.66, 0.16, -0.2, 0, -24, 14), HIDE_DARK },
	{ "Egg", V(0.34, 0.12, 0.5), at(0.21, 0.12, 0.78, 0, 26, 0), HIDE_DARK },
	{ "Egg", V(0.34, 0.12, 0.5), at(-0.21, 0.12, 0.78, 0, -26, 0), HIDE_DARK },
	{ "Cylinder", V(0.06, 0.28, 0.28), at(0.135, 0.98, 0.8), BRASS },
	{ "Cylinder", V(0.06, 0.28, 0.28), at(-0.135, 0.98, 0.8), BRASS },
}
local BELLY = 4
local WALL = rgb(96, 116, 168)
local GLOW = rgb(255, 196, 96)
local BELLY_OFF, BELLY_ON = rgb(214, 172, 108), rgb(255, 232, 168)

local TelevisionAdvert = {}

-- A star with twice as many points as squares laid on each other, and a pale one inside it.
local function star(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	size: number,
	color: Color3,
	count: number
)
	local root = box(parent, name, x, y, size, size, color, 1)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	for i = 0, count - 1 do
		local square = box(root, "Point", 0, 0, 0, 0, color)
		square.AnchorPoint = Vector2.new(0.5, 0.5)
		square.Position = UDim2.fromScale(0.5, 0.5)
		square.Size = UDim2.fromScale(0.72, 0.72)
		square.Rotation = i * 90 / count
	end
	return root
end

-- Past its end and back again, as a thing does that lands.
local function bounce(t: number, from: number): number
	local u = math.clamp((t - from) / 0.42, 0, 1)
	return 1 - math.cos(u * math.pi * 2.5) * (1 - u) ^ 2
end

function TelevisionAdvert.build(parent: Instance, options: any, breathe: () -> ())
	local root = layer(parent, "Advert")
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = rgb(20, 22, 48)

	local stage = TelevisionParts.stage(
		root,
		"Bedroom",
		rgb(150, 140, 128),
		rgb(140, 124, 96),
		V(-0.5, -0.8, 0.7),
		WALL,
		true
	)
	stage.camera.FieldOfView = 34
	local world = stage.world

	-- ── the room ── the camera stands at -Z and looks along +Z, so what is at -X is on the right.
	local stripe = rgb(108, 130, 184)
	solid(world, "Block", V(24, 14, 0.4), C(0, 5, 5), WALL)
	for i = -5, 5 do
		solid(world, "Block", V(0.8, 14, 0.1), C(i * 1.9, 5, 4.76), stripe)
	end
	solid(world, "Block", V(24, 0.4, 14), C(0, -2.2, 0), rgb(120, 86, 62))
	solid(world, "Egg", V(7, 0.12, 4.6), C(2.4, -1.98, -0.5), rgb(196, 92, 92), FABRIC)
	-- The window, a moon in it, and stars.
	solid(world, "Block", V(2.9, 3.4, 0.1), C(-3.9, 4.6, 4.7), rgb(238, 236, 226))
	solid(world, "Block", V(2.5, 3, 0.1), C(-3.9, 4.6, 4.64), rgb(22, 30, 66), NEON)
	solid(world, "Egg", V(0.8, 0.8, 0.06), C(-3.5, 5.2, 4.56), rgb(250, 244, 206), NEON)
	solid(world, "Egg", V(0.7, 0.7, 0.07), C(-3.24, 5.32, 4.53), rgb(22, 30, 66), NEON)
	for i = 1, 6 do
		local x, y = TelevisionParts.dice(i) * 2.2 - 1.1, TelevisionParts.dice(i + 40) * 2.4 - 1.4
		solid(world, "Egg", V(0.07, 0.07, 0.05), C(-3.9 + x, 4.6 + y, 4.55), WHITE, NEON)
	end
	solid(world, "Block", V(0.12, 3, 0.12), C(-3.9, 4.6, 4.58), rgb(238, 236, 226))
	solid(world, "Block", V(2.5, 0.12, 0.12), C(-3.9, 4.6, 4.58), rgb(238, 236, 226))
	breathe()

	-- The bed, on the left, with a gap under it, and somebody in it up to the nose.
	local wood = rgb(158, 108, 66)
	solid(world, "Block", V(4.6, 0.7, 3), C(3.7, 0.15, 2.9), wood)
	solid(world, "Block", V(0.4, 3.6, 3.1), C(6, 0, 2.9), wood)
	solid(world, "Block", V(0.36, 1.5, 0.36), C(1.6, -1.3, 1.6), wood)
	solid(world, "Block", V(4.4, 0.6, 2.8), C(3.7, 0.7, 2.9), rgb(236, 232, 224), FABRIC)
	solid(world, "Egg", V(3.5, 1.7, 3), C(2.9, 0.9, 2.8), rgb(222, 86, 78), FABRIC)
	for i = 0, 3 do
		solid(
			world,
			"Egg",
			V(0.34, 0.3, 0.34),
			C(1.9 + 0.62 * i, 1.38 + 0.16 * math.sin(i), 1.66 - 0.05 * i),
			rgb(252, 214, 96),
			FABRIC
		)
	end
	solid(world, "Egg", V(1.3, 1.1, 1.9), C(5.1, 1.3, 2.8), rgb(246, 244, 238), FABRIC)
	local child = solid(world, "Egg", V(1, 1, 0.95), C(4.7, 1.62, 1.95), rgb(236, 188, 152))
	child.Name = "Child"
	solid(world, "Egg", V(1.1, 0.66, 1.05), C(4.72, 1.93, 2.05), rgb(126, 74, 38))
	solid(world, "Egg", V(0.3, 0.4, 0.3), C(4.46, 2.3, 1.95) * CFrame.Angles(0, 0, rad(24)), rgb(126, 74, 38))
	local eyes = {}
	for side = -1, 1, 2 do
		eyes[#eyes + 1] = solid(world, "Egg", V(0.13, 0.17, 0.08), C(4.6 + 0.2 * side, 1.66, 1.47), EYE)
	end
	solid(world, "Egg", V(1.7, 0.6, 0.8), C(4.4, 1.16, 1.75), rgb(252, 214, 96), FABRIC)
	-- Whoever lives under it.
	solid(world, "Block", V(4.2, 1.7, 0.1), C(3.8, -1.05, 2.4), rgb(16, 14, 24))
	local under = {}
	for side = -1, 1, 2 do
		under[#under + 1] =
			solid(world, "Egg", V(0.34, 0.26, 0.1), C(3.3 + 0.3 * side, -1.05, 1.7), rgb(255, 214, 84), NEON)
		under[#under + 1] =
			solid(world, "Egg", V(0.1, 0.2, 0.1), C(3.27 + 0.3 * side, -1.05, 1.65), rgb(16, 14, 24), NEON)
	end
	breathe()

	-- The table he stands on, near the camera, with a book and a lamp that goes out.
	solid(
		world,
		"Cylinder",
		V(0.24, 3.7, 3.7),
		C(-1.3, 0.1, -1.1) * CFrame.Angles(0, 0, rad(90)),
		rgb(178, 124, 76)
	)
	solid(world, "Cylinder", V(3, 0.5, 0.5), C(-1.3, -1.4, -1.1) * CFrame.Angles(0, 0, rad(90)), wood)
	local lampAt = C(-2.56, 0.2, -0.5)
	solid(
		world,
		"Cylinder",
		V(0.12, 0.8, 0.8),
		lampAt * C(0, 0.06, 0) * CFrame.Angles(0, 0, rad(90)),
		rgb(84, 160, 150)
	)
	solid(
		world,
		"Cylinder",
		V(1, 0.14, 0.14),
		lampAt * C(0, 0.6, 0) * CFrame.Angles(0, 0, rad(90)),
		rgb(84, 160, 150)
	)
	local shade = solid(world, "Egg", V(1.2, 0.96, 1.2), lampAt * C(0, 1.42, 0), rgb(255, 226, 150), NEON)
	local model = Instance.new("Model")
	model.Name = "Wally"
	model.Parent = world
	local pieces = table.create(#WALLY)
	for i, row in WALLY do
		pieces[i] = solid(model, row[1], row[2], row[3], row[4], row[5])
	end
	breathe()

	--[[ The light round a lamp: see-through plates standing behind it, each inside the one before. They are in the scene and
	     not over the picture, so that he stands in front of his own light. ]]
	local function aura(color: Color3, size: number, peak: number)
		local sizes, clear = TelevisionParts.soft(peak, if options.phone then 0.026 else 0.018)
		local plates = table.create(#sizes)
		for i, share in sizes do
			plates[i] = solid(world, "Egg", V(size * share, size * share, 0.01), C(0, 0, 0), color, NEON, 1)
		end
		local lit = false
		return function(spot: Vector3, strength: number)
			local on = strength > 0.01
			if not on and not lit then
				return
			end
			lit = on
			for i, plate in plates do
				plate.CFrame = CFrame.lookAt(spot - V(0, 0, 0.012 * i), stage.camera.CFrame.Position)
				plate.Transparency = if on then clear(i, strength) else 1
			end
		end
	end
	local halo = aura(GLOW, 10.4, 0.66)
	local lampGlow = aura(rgb(255, 214, 140), 5.6, 0.5)

	-- ── the lettering ──
	local letters = layer(root, "Letters")
	local name1 = words(letters, "Name", 190, 44, 560, 110, "WALLY", 128, rgb(255, 222, 74), CHEER)
	local name2 = words(letters, "Kind", 194, 146, 640, 70, "THE NIGHT-LIGHT!", 70, WHITE, CHEER)
	TelevisionParts.edge(name1, rgb(196, 44, 40), 7)
	TelevisionParts.edge(name2, rgb(30, 60, 150), 6)
	local strip = box(letters, "Strip", 0, 566, 1300, 76, rgb(214, 40, 44))
	TelevisionParts.fade(strip, 90, nil, { { 0, WHITE }, { 1, rgb(190, 180, 190) } })
	box(strip, "Line", 0, 0, 1300, 5, rgb(255, 222, 74))
	box(strip, "Line", 0, 71, 1300, 5, rgb(255, 222, 74))
	local line = words(
		strip,
		"Line",
		0,
		5,
		1280,
		68,
		IntroConfig.Words.AdvertLine .. "!",
		52,
		WHITE,
		CHEER,
		Enum.TextXAlignment.Center
	)
	TelevisionParts.edge(line, rgb(110, 14, 20), 4)
	local burst = star(letters, "Price", 452, 452, 268, rgb(230, 40, 44), 5)
	local inner = star(burst, "Inner", 134, 134, 226, rgb(255, 222, 74), 5)
	inner.ZIndex = 2
	local only =
		words(burst, "Only", 0, 58, 268, 46, "ONLY", 42, rgb(180, 24, 30), CHEER, Enum.TextXAlignment.Center)
	local cost =
		words(burst, "Cost", 0, 96, 268, 88, "$9.99", 82, rgb(180, 24, 30), CHEER, Enum.TextXAlignment.Center)
	only.ZIndex, cost.ZIndex = 3, 3
	TelevisionParts.edge(cost, WHITE, 4)

	local reduced = options.reduced
	local advert = { root = root, brightness = 0.9, color = rgb(255, 224, 170) }
	function advert.step(t: number)
		local dark = ease(t, LAMP_OUT, LAMP_OUT + 0.12)
		local glow = ease(t, GLOWS, GLOWS + 0.25)
		-- ── the light ──
		stage.frame.Ambient = rgb(150, 140, 128):Lerp(rgb(44, 48, 92), dark):Lerp(rgb(126, 98, 74), glow)
		stage.frame.LightColor = rgb(140, 124, 96):Lerp(rgb(30, 36, 80), dark):Lerp(rgb(150, 104, 52), glow)
		-- (About what his light makes of the wall, for whatever of it is seen through.)
		stage.frame.BackgroundColor3 = WALL:Lerp(rgb(20, 24, 62), 0.75 * dark):Lerp(GLOW, 0.5 * glow)
		shade.Color = rgb(255, 226, 150):Lerp(rgb(70, 66, 84), dark)
		shade.Material = if dark > 0.5 then Enum.Material.SmoothPlastic else NEON
		pieces[BELLY].Color = BELLY_OFF:Lerp(BELLY_ON, glow)
		pieces[BELLY].Size = WALLY[BELLY][2] * (1 + 0.06 * glow)

		-- ── he ── hops at his name, and again as he comes on.
		local since = t - FROM
		local hop = if reduced then 0 else math.abs(math.sin(since * 6.5)) * 0.24 * (1 - ease(t, 9.6, 9.95))
		local jump = if reduced then 0 else pulse(t, GLOWS, GLOWS + 0.4, 0.2) * 0.34
		local sway = if reduced then 0 else math.sin(since * 6.5) * 0.09
		local squash = 1 - 0.1 * math.max(0.12 - hop - jump, 0) / 0.12 * (if since < 1.1 then 1 else 0)
		local stand = C(-1.12, 0.22 + hop + jump, -1.45) * CFrame.Angles(0, 0.2 + sway * 1.4, sway)
		for i, row in WALLY do
			local rest = row[3]
			local place = V(rest.X * 1.34, rest.Y * 1.34 * squash, rest.Z * 1.34)
			pieces[i].CFrame = stand * C(place) * rest.Rotation
			if i ~= BELLY then
				pieces[i].Size = row[2] * 1.34
			end
		end
		pieces[BELLY].Size *= 1.34

		-- ── what is under the bed ── comes to look, and shuts its eyes at once.
		local out = ease(t, LAMP_OUT + 0.15, LAMP_OUT + 0.3) * (1 - ease(t, GLOWS + 0.12, GLOWS + 0.24))
		for i, eye in under do
			local side = if i <= 2 then -1 else 1
			local whole = i % 2 == 1
			eye.Size = if whole then V(0.5, 0.44 * out + 0.001, 0.1) else V(0.13, 0.32 * out + 0.001, 0.1)
			eye.Transparency = if out > 0.03 then 0 else 1
			eye.CFrame = C(4.2 + 0.36 * side, -0.72, if whole then 1.7 else 1.64)
				* CFrame.Angles(0, 0, 0.2 * side)
		end
		-- The child looks too, until there is nothing to look at.
		local wide = dark * (1 - glow)
		for i, eye in eyes do
			eye.Size = V(0.13 + 0.07 * wide, 0.17 + 0.1 * wide - 0.12 * glow, 0.08)
			eye.CFrame = C(4.6 + (if i == 1 then -0.2 else 0.2), 1.66, 1.47)
		end

		-- ── the camera ── in on him, slowly.
		local near = if reduced then 0.4 else ease(t, FROM, 11.9)
		stage.camera.CFrame = CFrame.lookAt(
			V(0.6 - 0.5 * near, 2.35 - 0.1 * near, -10.6 + 1.3 * near),
			V(0.75 - 0.4 * near, 1.02 + 0.1 * near, 0)
		)
		halo(stand * V(0, 0.7, 1.7), glow * (0.92 + 0.08 * math.sin(t * 9)))
		lampGlow(lampAt * V(0, 1.4, 0.9), 0.9 * (1 - dark))

		-- ── the words ──
		local first, second =
			if reduced then 1 else bounce(t, FROM + 0.05), if reduced then 1 else bounce(t, FROM + 0.4)
		name1.Visible = t >= FROM + 0.05
		name1.TextSize = 132 * first
		name1.Rotation = -4 * first
		name2.Visible = t >= FROM + 0.4
		name2.Position = UDim2.fromOffset(194 - 700 * (1 - second), 148)
		name2.Rotation = -4
		local slide = if reduced then 1 else ease(t, LAMP_OUT, LAMP_OUT + 0.25)
		strip.Position = UDim2.fromOffset(1280 * (1 - slide), 566)
		strip.Visible = t >= LAMP_OUT
		-- The second half of it when he does.
		line.MaxVisibleGraphemes = if t >= GLOWS then -1 else 19
		local price = if reduced then 1 else bounce(t, PRICE)
		burst.Visible = t >= PRICE
		burst.Size = UDim2.fromOffset(268, 268)
		burst.Rotation = -26 * (1 - price) + 8 + (if reduced then 0 else 3 * math.sin(t * 7))
		advert.brightness = 0.92 - 0.55 * dark + 0.4 * glow
		advert.color = rgb(255, 226, 176):Lerp(rgb(96, 110, 190), dark):Lerp(rgb(255, 196, 104), glow)
	end
	return advert
end

return TelevisionAdvert
