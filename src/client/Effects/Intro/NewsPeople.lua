--!nonstrict
--[[
	NewsPeople: who is on the news in the intro: the newsreader, Dana the reporter, and the
	ones who come out of the dark behind her.

	Each is built once, out of plain shapes on NewsFigure's bones, and then moved by `pose`
	with a handful of numbers, all of which come from the film's time:

		local reader = NewsPeople.reader(world, phone)
		reader.pose(CFrame, { t = t, mouth = 0.4, look = Vector2, nod = 0.1, ear = 0, down = 0, lean = 0 })

	The newsreader is seen from the chest up and as large as the screen, so his face is made of
	the most pieces: lids that close, eyes that turn, brows, a jaw, and lips round a dark mouth.
	A walker is seen small and in the dark, and is made of the fewest.

	── THE MOUTH ───────────────────────────────────────────────────────────────
	`mouth(text, u)` reads the line itself: vowels open it, M, B and P shut it, a comma or a
	full stop rests it. Nothing knows how far the real voice has got, or whether there is one,
	and at this size nobody can tell.

	Teens play this: a walker is gray and torn and wrong in how it moves, and nothing on it is
	a wound.
]]

local NewsFigure = require(script.Parent.NewsFigure)
local TelevisionParts = require(script.Parent.TelevisionParts)

local dice, ease = TelevisionParts.dice, TelevisionParts.ease
local surface = NewsFigure.surface

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local rgb = Color3.fromRGB
local FABRIC = Enum.Material.Fabric

local BLACK = rgb(20, 18, 20)
local WHITE = rgb(236, 234, 228)

local NewsPeople = {}

-- ── the mouth ───────────────────────────────────────────────────────────────

local OPEN = {
	a = 1,
	e = 0.7,
	i = 0.55,
	o = 0.9,
	u = 0.6,
	y = 0.5,
	h = 0.45,
	r = 0.35,
	l = 0.4,
	n = 0.25,
	d = 0.3,
	t = 0.25,
	k = 0.35,
	g = 0.35,
	s = 0.18,
	c = 0.25,
	w = 0.4,
	m = 0,
	b = 0,
	p = 0,
	f = 0.1,
	v = 0.1,
}

--[[ How far open a mouth is, 0 to 1, when `u` of the line has been said (0 to 1). ]]
function NewsPeople.mouth(text: string, u: number): number
	if u <= 0 or u >= 1 then
		return 0
	end
	local at = u * #text
	local sum, weight = 0, 0
	-- A letter lasts about a fourteenth of a second: too short for a mouth, so three of them share it.
	for i = math.floor(at) - 1, math.floor(at) + 2 do
		local near = math.max(1.6 - math.abs(i + 0.5 - at), 0)
		local letter = string.lower(string.sub(text, i + 1, i + 1))
		sum += (OPEN[letter] or 0) * near
		weight += near
	end
	return if weight > 0 then math.clamp(sum / weight * 1.25, 0, 1) else 0
end

--[[ A blink, 0 open to 1 shut. They come every two to five seconds, at times that only `who` decides. ]]
function NewsPeople.blink(t: number, who: number): number
	local cell = math.floor(t / 3.1)
	local at = (cell + 0.15 + 0.7 * dice(cell + who)) * 3.1
	local since = math.abs(t - at)
	return math.clamp(1.6 - since / 0.07, 0, 1)
end

-- ── what the two of them share ──────────────────────────────────────────────

type Look = {
	skin: Color3,
	shade: Color3, -- the same skin where it is turned away: lids, the side of the nose, inside an ear
	lip: Color3,
	iris: Color3,
	brow: Color3,
	soft: boolean, -- a finer face: longer lashes, a smaller nose and jaw
}

local SKULL, SKULL_AT = V(1.14, 1.36, 1.24), V(0, 0.76, 0)

--[[ A head on the bone "Neck", with everything in it that moves on a bone of its own: Head, Jaw, Lids, Eyes, Brows. ]]
local function head(figure, look: Look, neck: CFrame)
	local skin, shade = look.skin, look.shade
	local soft = look.soft
	figure:bone("Neck", "Chest", neck)
	figure:post(
		"Neck",
		V(if soft then 0.42 else 0.54, 0.62, if soft then 0.44 else 0.56),
		C(0, 0.05, 0.06),
		shade
	)
	figure:bone("Head", "Neck", C(0, 0.12, 0))
	figure:add("Head", "Egg", SKULL, C(SKULL_AT), skin)
	-- The face is a second egg under the skull and a third for the jaw, so near in size that no seam is left between them.
	figure:add(
		"Head",
		"Egg",
		if soft then V(1, 1.06, 1.12) else V(1.06, 1.06, 1.14),
		C(0, 0.58, -0.055),
		skin
	)
	for side = -1, 1, 2 do
		figure:add(
			"Head",
			"Egg",
			V(0.12, 0.3, 0.22),
			C(0.57 * side, 0.7, 0.04) * A(0, rad(14) * side, 0),
			skin
		)
		figure:add(
			"Head",
			"Egg",
			V(0.06, 0.18, 0.12),
			C(0.605 * side, 0.71, 0.01) * A(0, rad(14) * side, 0),
			shade
		)
	end
	figure:bone("Jaw", "Head", C(0, 0.55, 0.1))
	figure:add(
		"Jaw",
		"Egg",
		if soft then V(0.78, 0.92, 0.94) else V(0.96, 0.98, 0.98),
		C(0, -0.17, -0.15),
		skin
	)
	figure:add("Jaw", "Egg", if soft then V(0.34, 0.3, 0.26) else V(0.5, 0.34, 0.3), C(0, -0.45, -0.44), skin)

	-- The nose: its bridge, its tip and the two sides of it.
	local nose = if soft then 0.8 else 1
	figure:add("Head", "Egg", V(0.17 * nose, 0.46, 0.2), C(0, 0.7, -0.6) * A(rad(-13), 0, 0), skin)
	figure:add("Head", "Egg", V(0.19 * nose, 0.15, 0.19), C(0, 0.56, -0.69), skin)
	for side = -1, 1, 2 do
		figure:add("Head", "Egg", V(0.12 * nose, 0.1, 0.14), C(0.07 * side * nose, 0.54, -0.645), skin)
		figure:add("Head", "Egg", V(0.05 * nose, 0.03, 0.05), C(0.05 * side * nose, 0.5, -0.695), shade)
	end

	--[[ Eyes. The white is a flat egg let into the skull, and the lid is a piece of the forehead that comes down over it.
	     The iris sits a little toward the nose: two eyes set on a round head would look past you on both sides.
	     All of it is flat: whatever stands off the skull stands out past the nose as soon as the head turns. ]]
	figure:bone("Eyes", "Head", CFrame.identity)
	figure:bone("Lids", "Head", CFrame.identity)
	figure:bone("BrowRight", "Head", C(surface(SKULL_AT, SKULL, 0.25, 0.285, 0.012).Position))
	figure:bone("BrowLeft", "Head", C(surface(SKULL_AT, SKULL, -0.25, 0.285, 0.012).Position))
	for side = -1, 1, 2 do
		local eye = surface(SKULL_AT, SKULL, 0.25 * side, 0.05)
		local turn = eye.Rotation
		figure:add("Head", "Egg", V(0.32, 0.235, 0.09), eye * C(0, -0.005, 0.032), shade)
		figure:add("Head", "Egg", V(0.285, 0.2, 0.07), eye * C(0, 0, 0.004), WHITE)
		figure:add("Eyes", "Egg", V(0.15, 0.16, 0.03), eye * C(-0.02 * side, 0, -0.022), look.iris)
		figure:add("Eyes", "Egg", V(0.08, 0.085, 0.016), eye * C(-0.02 * side, 0, -0.034), BLACK)
		figure:add(
			"Eyes",
			"Egg",
			V(0.03, 0.03, 0.01),
			eye * C(-0.02 * side - 0.03, 0.035, -0.04),
			WHITE,
			Enum.Material.Neon
		)
		-- The edge of the lid is the lashes, which is what makes a face at this size.
		figure:add("Lids", "Egg", V(0.35, 0.18, 0.12), eye * C(0, 0.14, 0.018), skin)
		local lash = if soft then 0.04 else 0.026
		figure:add(
			"Lids",
			"Egg",
			V(0.31, lash, 0.07),
			eye * C(0.012 * side, 0.068, -0.016),
			if soft then BLACK else look.brow
		)
		if soft then
			figure:add(
				"Lids",
				"Egg",
				V(0.1, 0.03, 0.05),
				eye * C(0.15 * side, 0.075, -0.012) * A(0, 0, rad(24) * side),
				BLACK
			)
		end
		local brow = if side == 1 then "BrowRight" else "BrowLeft"
		local thick = if soft then 0.05 else 0.075
		figure:add(
			brow,
			"Egg",
			V(0.21, thick, 0.08),
			turn * C(-0.06 * side, 0, 0) * A(0, 0, rad(5) * side),
			look.brow
		)
		figure:add(
			brow,
			"Egg",
			V(0.2, thick * 0.75, 0.07),
			turn * C(0.07 * side, -0.008, 0.012) * A(0, 0, rad(-14) * side),
			look.brow
		)
	end

	-- The mouth: a dark egg that is made taller, a row of teeth over it, and a lip on each side.
	local front = -0.6
	local hole = figure:add("Head", "Egg", V(0.32, 0.03, 0.12), C(0, 0.325, front + 0.012), rgb(58, 22, 24))
	figure:add("Head", "Block", V(0.2, 0.05, 0.03), C(0, 0.345, front - 0.012), WHITE)
	figure:add(
		"Head",
		"Egg",
		V(0.36, if soft then 0.075 else 0.05, 0.1),
		C(0, 0.365, front - 0.012),
		look.lip
	)
	figure:bone("Lip", "Head", C(0, if soft then 0.312 else 0.324, front - 0.008))
	figure:add("Lip", "Egg", V(0.28, if soft then 0.085 else 0.06, 0.1), C(0, 0, 0), look.lip)
	figure.hole = hole
end

--[[ The face at this moment. `open` is the mouth, `blink` the lids, `look` where the eyes go (each -1 to 1), `worry` lifts the
     brows' inner ends, 0 to 1. ]]
local function face(figure, open: number, blink: number, look: Vector2, worry: number)
	figure:set("Jaw", C(0, -0.05 * open, 0) * A(rad(-5) * open, 0, 0))
	figure:set("Lip", C(0, -0.145 * open, 0.02 * open))
	-- (The hole is only as wide as the word: an O is narrower than an E, and one number has to do for both.)
	figure.hole.Size = V(0.32 - 0.05 * open, 0.03 + 0.17 * open, 0.12)
	-- (Wide open on somebody who is afraid: half shut they are only tired.)
	figure:set(
		"Lids",
		C(0, 0.045 * worry * (1 - blink) - 0.13 * blink - 0.03 * math.max(-look.Y, 0), -0.02 * blink)
	)
	-- Round the skull and not straight across, or one of them goes into the head and the other comes out of it.
	figure:set("Eyes", C(SKULL_AT) * A(0.05 * look.Y, -0.075 * look.X, 0) * C(-SKULL_AT))
	figure:set("BrowRight", C(0, 0.03 * worry - 0.015 * blink, 0) * A(0, 0, rad(-13) * worry))
	figure:set("BrowLeft", C(0, 0.03 * worry - 0.015 * blink, 0) * A(0, 0, rad(13) * worry))
end

--[[ A hand on the bone `side .. "End"`: its palm hangs down -Y and looks along -Z. `curl` closes the fingers, 0 flat to 1 a fist. ]]
local function hand(figure, side: string, sign: number, skin: Color3, curl: number, phone: boolean)
	local bone = side .. "End"
	figure:add(bone, "Egg", V(0.34, 0.42, 0.2), C(0, -0.14, 0), skin)
	local bend = rad(12 + 78 * curl)
	local count = if phone then 2 else 4
	local width = if phone then 0.15 else 0.092
	for i = 1, count do
		local x = (i - (count + 1) / 2) * (width * 0.92)
		local long = 0.27 - 0.03 * math.abs(i - 2)
		local knuckle = C(x, -0.27, -0.01) * A(bend * 0.75, 0, 0)
		figure:add(bone, "Egg", V(width, long, 0.11), knuckle * C(0, -long * 0.36, 0), skin)
		local second = knuckle * C(0, -long * 0.72, 0) * A(bend, 0, 0)
		figure:add(bone, "Egg", V(width * 0.94, long * 0.85, 0.1), second * C(0, -long * 0.3, 0), skin)
	end
	-- (On the side the thumb is on, seen with the palm to the front.)
	local thumb = C(-0.15 * sign, -0.1, -0.03) * A(rad(35 + 25 * curl), 0, rad(-34 + 20 * curl) * sign)
	figure:add(bone, "Egg", V(0.11, 0.3, 0.12), thumb * C(0, -0.1, 0), skin)
end

local function arm(
	figure,
	side: string,
	sign: number,
	shoulder: Vector3,
	sleeve: Color3,
	cuff: Color3,
	wide: number
)
	figure:limb(side, "Chest", shoulder, 1.05, 0.95, V(0.5 * sign, -0.6, 0.7))
	figure:add(side .. "Upper", "Egg", V(0.56, 0.62, 0.62) * wide, C(-0.03 * sign, -0.1, 0), sleeve, FABRIC)
	figure:add(side .. "Upper", "Egg", V(0.5, 1.3, 0.52) * wide, C(0, -0.5, 0), sleeve, FABRIC)
	figure:add(side .. "Lower", "Egg", V(0.46, 0.5, 0.48) * wide, C(0, 0, 0), sleeve, FABRIC)
	figure:post(side .. "Lower", V(0.4, 0.84, 0.4) * V(wide, 1, wide), C(0, -0.42, 0), sleeve).Material =
		FABRIC
	figure:post(side .. "Lower", V(0.33, 0.12, 0.33) * V(wide, 1, wide), C(0, -0.88, 0), cuff)
end

-- ── the newsreader ──────────────────────────────────────────────────────────

local CHEST, CHEST_AT = V(1.86, 1.95, 1.08), V(0, 0.42, 0)

--[[ He sits: the figure's frame is on his seat, facing as he does. `state`:
       t      the film's time, for his breath and his blinks
       mouth  0 to 1
       look   where his eyes go
       turn   his head to his left and his right, in radians; `nod` down
       ear    his hand at his ear, 0 to 1
       lean   toward the camera, 0 to 1
       worry  0 to 1
       loose  the tie, 0 done up to 1 pulled down ]]
function NewsPeople.reader(world: Instance, phone: boolean)
	local figure = NewsFigure.new(world, "Newsreader")
	local suit, dark = rgb(38, 46, 70), rgb(28, 34, 54)
	local shirt, tie, knotted = rgb(226, 230, 238), rgb(148, 30, 36), rgb(122, 22, 30)
	local hair, gray = rgb(70, 60, 54), rgb(104, 97, 92)
	local look: Look = {
		skin = rgb(226, 176, 146),
		shade = rgb(200, 146, 118),
		lip = rgb(196, 134, 112),
		iris = rgb(74, 104, 132),
		brow = rgb(66, 54, 48),
		soft = false,
	}
	figure:bone("Hips", nil, C(0, 0, 0))
	figure:add("Hips", "Egg", V(1.6, 1.5, 1), C(0, 0.35, 0), suit, FABRIC)
	figure:bone("Chest", "Hips", C(0, 0.95, 0))
	figure:add("Chest", "Egg", CHEST, C(CHEST_AT), suit, FABRIC)
	-- The slope from the neck to the shoulders, which a suit makes straight.
	figure:add("Chest", "Egg", V(2.36, 0.6, 0.82), C(0, 0.89, 0.04), suit, FABRIC)
	-- The shirt is an egg that comes a little farther out than the jacket, between the lapels.
	local shirtSize, shirtAt = V(0.86, 1.9, 1.02), V(0, 0.45, -0.055)
	figure:add("Chest", "Egg", shirtSize, C(shirtAt), shirt)
	for side = -1, 1, 2 do
		local function lapel(x: number, y: number, size: Vector3, turn: number, color: Color3, lift: number)
			local spot = surface(CHEST_AT, CHEST, x * side, y - CHEST_AT.Y, lift)
			figure:add("Chest", "Block", size, spot * A(0, 0, rad(turn) * side), color, FABRIC)
		end
		lapel(0.31, 0.42, V(0.27, 0.95, 0.05), 17, dark, 0.05)
		lapel(0.44, 0.78, V(0.36, 0.2, 0.05), -28, dark, 0.055)
		lapel(0.12, -0.08, V(0.24, 0.5, 0.05), 20, dark, 0.05)
		-- His collar: two points that lie on the shirt.
		figure:add(
			"Chest",
			"Block",
			V(0.2, 0.26, 0.05),
			C(0.15 * side, 1.1, -0.43) * A(rad(-30), rad(-16) * side, rad(28) * side),
			WHITE
		)
		figure:add(
			"Chest",
			"Egg",
			V(0.3, 0.26, 0.6),
			C(0.17 * side, 1.18, -0.08) * A(rad(-8), 0, rad(-14) * side),
			WHITE
		)
	end
	local pocket = surface(CHEST_AT, CHEST, -0.52, 0.12, 0.03)
	figure:add("Chest", "Block", V(0.26, 0.05, 0.04), pocket * A(0, 0, rad(4)), dark)
	figure:add("Chest", "Block", V(0.16, 0.09, 0.03), pocket * C(0, 0.055, 0) * A(0, 0, rad(8)), WHITE)
	-- A small microphone clipped to him.
	figure:add("Chest", "Egg", V(0.07, 0.12, 0.08), surface(CHEST_AT, CHEST, 0.27, 0.0, 0.1), BLACK)

	-- The tie, on two bones: the knot comes down when he has pulled at it.
	figure:bone("Knot", "Chest", C(0, 1.03, -0.5))
	figure:add("Knot", "Block", V(0.17, 0.17, 0.12), A(rad(-18), 0, 0), knotted)
	figure:bone("Tie", "Chest", C(0, 0.96, -0.52))
	figure:add("Tie", "Block", V(0.16, 0.42, 0.05), C(0, -0.2, -0.045) * A(rad(-9), 0, 0), tie)
	figure:add("Tie", "Block", V(0.21, 0.5, 0.05), C(0, -0.6, -0.085) * A(rad(-1), 0, 0), tie)
	for i = 0, if phone then 1 else 3 do
		figure:add(
			"Tie",
			"Block",
			V(0.2 - 0.012 * (3 - i), 0.05, 0.055),
			C(0, -0.14 - 0.19 * i, -0.044 - 0.014 * i) * A(rad(-6), 0, rad(28)),
			rgb(206, 176, 120)
		)
	end

	head(figure, look, C(0, 1.18, -0.02))
	-- Hair: a cap set back from the forehead, a parting, and gray at the sides.
	figure:add("Head", "Egg", V(1.22, 1.12, 1.24), C(0, 1.0, 0.13) * A(rad(-14), 0, 0), hair)
	figure:add("Head", "Egg", V(0.86, 0.3, 0.5), C(0.08, 1.33, -0.31) * A(rad(20), rad(8), rad(-7)), hair)
	figure:add("Head", "Egg", V(0.5, 0.26, 0.46), C(-0.35, 1.28, -0.3) * A(rad(24), rad(-14), rad(24)), hair)
	figure:add(
		"Head",
		"Egg",
		V(0.52, 0.16, 0.34),
		C(0.12, 1.4, -0.34) * A(rad(26), 0, rad(-6)),
		rgb(84, 72, 64)
	)
	for side = -1, 1, 2 do
		figure:add("Head", "Egg", V(0.14, 0.5, 0.42), C(0.55 * side, 0.92, 0.02), gray)
		figure:add("Head", "Block", V(0.05, 0.2, 0.13), C(0.545 * side, 0.68, -0.13), gray)
	end
	-- The piece in his ear, and its wire, which goes down behind the jaw and into his collar.
	figure:add("Head", "Egg", V(0.08, 0.1, 0.1), C(0.63, 0.7, -0.04), rgb(210, 206, 198))
	figure:add(
		"Head",
		"Egg",
		V(0.03, 0.5, 0.04),
		C(0.52, 0.45, 0.17) * A(rad(-14), 0, rad(-20)),
		rgb(190, 186, 178)
	)
	-- Two lines on the forehead, for a man who has read the news for twenty years.
	for i = 0, 1 do
		figure:add(
			"Head",
			"Egg",
			V(0.5 - 0.1 * i, 0.016, 0.05),
			surface(SKULL_AT, SKULL, 0, 0.36 + 0.07 * i, -0.012),
			look.shade
		)
	end

	for side = -1, 1, 2 do
		local name = if side == 1 then "Right" else "Left"
		arm(figure, name, side, V(0.93 * side, 0.82, 0.02), suit, shirt, 1)
		hand(figure, name, side, look.skin, if side == 1 then 0.3 else 0.22, phone)
	end

	local reader = { figure = figure }
	-- Flat on the desk, on both sides of his papers.
	local restRight = C(0.62, 0.78, -1.32) * A(0, rad(28), 0) * A(rad(84), 0, 0)
	local restLeft = C(-0.62, 0.78, -1.3) * A(0, rad(-28), 0) * A(rad(84), 0, 0)
	function reader.pose(at: CFrame, state)
		local t = state.t
		local breath = math.sin(t * 1.55)
		local sway = math.sin(t * 0.43) * 0.012 + math.sin(t * 0.71 + 1) * 0.008
		local ear, lean = state.ear or 0, state.lean or 0
		figure:set("Hips", A(rad(-5) - rad(11) * lean, sway, sway * 0.7))
		figure:set("Chest", C(0, 0.012 * breath, -0.008 * breath) * A(rad(-1) * breath, 0, rad(-2.5) * ear))
		figure:set("Neck", A(rad(3) * lean, 0, 0))
		-- A speaker's head is never still, least of all on a word that opens the mouth.
		local open = state.mouth or 0
		local beat = math.sin(t * 2.9) * 0.018 + math.sin(t * 5.3) * 0.008
		figure:set(
			"Head",
			A(
				-(state.nod or 0) + beat - 0.03 * open,
				state.turn or 0,
				(state.tilt or 0) + sway * 0.8 - rad(6) * ear
			)
		)
		face(
			figure,
			open,
			math.max(NewsPeople.blink(t, 3), state.shut or 0),
			state.look or Vector2.zero,
			state.worry or 0
		)
		local loose = state.loose or 0
		figure:set("Knot", C(0.05 * loose, -0.2 * loose, -0.035 * loose) * A(0, 0, rad(12) * loose))
		figure:set("Tie", C(0.05 * loose, -0.2 * loose, -0.035 * loose) * A(0, 0, rad(7) * loose))
		-- The hand he reads with moves a little with what he says.
		local talk = math.sin(t * 1.9) * 0.02 * (if open > 0 then 1 else 0.3)
		local rest = restRight * C(0, talk, 0)
		-- At his right ear, two fingers on the piece in it.
		local up = C(0.86, 2.3, -0.24) * A(0, rad(70), rad(-12)) * A(rad(180), 0, 0)
		figure:reach("Right", rest:Lerp(up, ease(ear, 0, 1)), if ear > 0.5 then V(1, -0.7, -0.1) else nil)
		figure:reach("Left", restLeft * C(0, -talk * 0.6, 0))
		figure:draw(at)
	end
	return reader
end

-- ── Dana ────────────────────────────────────────────────────────────────────

--[[ She stands, and is seen from the waist up: the figure's frame is under her feet. `coat` is the color of what she wears,
     a raincoat in the street and a jacket indoors. `state` is the newsreader's without `ear`, `loose` and `shut`, and has
       twist  her body to her left and right, in radians, with the feet left where they are
       stay   her free hand held out against somebody, 0 to 1
       mic    the microphone at her mouth, 1, or let down, 0 ]]
function NewsPeople.reporter(world: Instance, phone: boolean, coat: Color3?)
	local figure = NewsFigure.new(world, "Dana")
	local coatColor = coat or rgb(206, 156, 42)
	local fold = coatColor:Lerp(BLACK, 0.28)
	local hair, sheen = rgb(44, 30, 28), rgb(66, 46, 42)
	local look: Look = {
		skin = rgb(172, 118, 86),
		shade = rgb(142, 92, 66),
		lip = rgb(160, 74, 70),
		iris = rgb(70, 46, 32),
		brow = rgb(38, 26, 24),
		soft = true,
	}
	figure:bone("Hips", nil, C(0, 2.7, 0))
	figure:add("Hips", "Egg", V(1.5, 1.7, 1.05), C(0, -0.1, 0), coatColor, FABRIC)
	figure:add("Hips", "Egg", V(1.62, 2.6, 1.16), C(0, -1.1, 0), coatColor, FABRIC)
	figure:add("Hips", "Egg", V(1.36, 0.2, 0.98), C(0, 0.3, 0), fold)
	figure:bone("Chest", "Hips", C(0, 0.55, 0))
	local chest, chestAt = V(1.5, 1.7, 0.98), V(0, 0.42, 0)
	figure:add("Chest", "Egg", chest, C(chestAt), coatColor, FABRIC)
	figure:add("Chest", "Egg", V(1.8, 0.5, 0.72), C(0, 0.86, 0.02), coatColor, FABRIC)
	-- The coat's edge down the middle, its buttons, and a scarf in the neck of it.
	figure:add("Chest", "Block", V(0.07, 1.25, 0.05), surface(chestAt, chest, 0.02, -0.12, 0.0), fold)
	for i = 0, if phone then 1 else 2 do
		figure:add(
			"Chest",
			"Egg",
			V(0.085, 0.085, 0.05),
			surface(chestAt, chest, -0.09, 0.22 - 0.32 * i, 0.012),
			rgb(74, 62, 48)
		)
	end
	for side = -1, 1, 2 do
		figure:add(
			"Chest",
			"Egg",
			V(0.46, 0.36, 0.5),
			C(0.24 * side, 1.0, -0.2) * A(rad(-20), rad(-22) * side, rad(-30) * side),
			fold,
			FABRIC
		)
	end
	figure:add("Chest", "Egg", V(0.62, 0.3, 0.6), C(0, 1.06, -0.04), rgb(74, 86, 104), FABRIC)
	-- The hood, down behind her.
	figure:add("Chest", "Egg", V(1.12, 0.5, 0.6), C(0, 0.98, 0.4) * A(rad(-24), 0, 0), fold, FABRIC)

	head(figure, look, C(0, 1.1, 0))
	-- Hair to the jaw: a cap, a side parting, and what falls past each cheek, on a bone of its own so that it can swing.
	figure:add("Head", "Egg", V(1.28, 1.2, 1.3), C(0, 0.96, 0.12) * A(rad(-12), 0, 0), hair)
	figure:add("Head", "Egg", V(0.78, 0.3, 0.62), C(0.24, 1.33, -0.26) * A(rad(30), rad(6), rad(-20)), hair)
	figure:add("Head", "Egg", V(0.56, 0.24, 0.52), C(-0.31, 1.3, -0.28) * A(rad(30), rad(-10), rad(30)), hair)
	figure:add("Head", "Egg", V(0.5, 0.07, 0.4), C(0.2, 1.47, -0.18) * A(rad(24), 0, rad(-14)), sheen)
	figure:bone("Hair", "Head", C(0, 1, 0.1))
	for side = -1, 1, 2 do
		figure:add(
			"Hair",
			"Egg",
			V(0.26, 1.02, 0.66),
			C(0.55 * side, -0.32, 0.02) * A(rad(4), 0, rad(-4) * side),
			hair
		)
		figure:add(
			"Hair",
			"Egg",
			V(0.17, 0.74, 0.24),
			C(0.53 * side, -0.24, -0.33) * A(rad(10), 0, rad(-8) * side),
			hair
		)
	end
	figure:add("Hair", "Egg", V(1.1, 1, 0.5), C(0, -0.36, 0.34), hair)

	for side = -1, 1, 2 do
		local name = if side == 1 then "Right" else "Left"
		arm(figure, name, side, V(0.72 * side, 0.78, 0), coatColor, fold, 0.86)
		hand(figure, name, side, look.skin, if side == 1 then 1 else 0.12, phone)
	end
	-- The microphone, through her fist: a stem, a ball of foam, and the program's block on it.
	figure:held("Mic", "RightEnd", C(0, -0.3, -0.13) * A(rad(-90), 0, 0))
	figure:post("Mic", V(0.1, 0.72, 0.1), C(0, 0.1, 0), rgb(34, 34, 38))
	figure:add("Mic", "Egg", V(0.27, 0.32, 0.27), C(0, 0.58, 0), rgb(30, 30, 34))
	figure:add("Mic", "Block", V(0.25, 0.2, 0.25), C(0, 0.35, 0), rgb(176, 34, 38))
	figure:add("Mic", "Block", V(0.255, 0.05, 0.255), C(0, 0.35, 0), WHITE)

	local reporter = { figure = figure, height = 5.4 }
	function reporter.pose(at: CFrame, state)
		local t = state.t
		local breath = math.sin(t * (1.9 + 1.2 * (state.worry or 0)))
		local open, lean, twist = state.mouth or 0, state.lean or 0, state.twist or 0
		local shift = math.sin(t * 0.6) * 0.02
		figure:set("Hips", C(shift, 0, 0) * A(rad(-14) * lean, twist * 0.45, shift * 0.6))
		figure:set("Chest", C(0, 0.012 * breath, 0) * A(rad(-1) * breath - rad(8) * lean, twist * 0.55, 0))
		local turn = state.turn or 0
		figure:set("Neck", A(0, turn * 0.35, 0))
		local beat = math.sin(t * 3.1) * 0.02 + math.sin(t * 4.7 + 1) * 0.012
		figure:set("Head", A(-(state.nod or 0) + beat - 0.03 * open, turn * 0.65, (state.tilt or 0) + shift))
		figure:set("Hair", A(0.03 * math.sin(t * 2.3), 0, 0.02 * math.sin(t * 1.7)))
		face(figure, open, NewsPeople.blink(t, 11), state.look or Vector2.zero, state.worry or 0)
		-- In the chest's own frame, so that both arms come along when she turns.
		local chestNow = C(0, 3.25, 0) * A(0, twist, 0) * A(rad(-22) * lean, 0, 0)
		local high = chestNow
			* C(0.27, 0.86 + 0.01 * breath, -0.98)
			* A(0, rad(18), 0)
			* A(rad(112), 0, 0)
			* A(0, rad(-8), 0)
		local low = chestNow * C(0.62, -0.5, -0.86) * A(0, rad(8), 0) * A(rad(70), 0, 0)
		figure:reach("Right", low:Lerp(high, state.mic or 1), V(0.7, -0.9, 0.3))
		local rest = chestNow * C(-0.86, -1.12, -0.1) * A(rad(8), 0, 0)
		local stop = chestNow * C(-0.52, 0.72, -1.55) * A(rad(172), 0, 0) * A(0, rad(180), 0)
		figure:reach("Left", rest:Lerp(stop, ease(state.stay or 0, 0, 1)))
		figure:draw(at)
	end
	return reporter
end

-- ── those who walk, and one who runs ────────────────────────────────────────

local WALKERS = {
	{ shirt = rgb(104, 60, 56), trousers = rgb(46, 48, 58), hair = rgb(46, 38, 32), tall = 1, drag = 1 },
	{ shirt = rgb(74, 88, 78), trousers = rgb(60, 52, 42), hair = rgb(92, 74, 48), tall = 1.07, drag = 0.3 },
	{
		shirt = rgb(136, 130, 114),
		trousers = rgb(40, 46, 60),
		hair = rgb(30, 28, 30),
		tall = 0.93,
		drag = 0.7,
	},
	{ shirt = rgb(62, 70, 96), trousers = rgb(52, 50, 50), hair = rgb(70, 66, 64), tall = 1.03, drag = 0.5 },
	{ shirt = rgb(120, 96, 52), trousers = rgb(38, 40, 44), hair = rgb(58, 40, 30), tall = 0.97, drag = 0.9 },
}

--[[ One of them, on their feet, from head to shoes in about thirty pieces. `which` says how it is dressed; nil is somebody of
     the studio's, alive and in a hurry. `pose` wants
       phase   how many strides it has done
       drag    how much one leg is pulled after it (its own, if nil)
       grab    both hands out for you, 0 to 1
       run     walking, 0, or running, 1 ]]
function NewsPeople.walker(world: Instance, phone: boolean, which: number?)
	local alive = which == nil
	local row = if which then WALKERS[(which - 1) % #WALKERS + 1] else nil
	local figure = NewsFigure.new(world, if alive then "Runner" else "Walker")
	local skin = if alive then rgb(196, 150, 124) else rgb(128, 136, 118)
	local shade = skin:Lerp(BLACK, 0.3)
	local shirt = if row then row.shirt else rgb(88, 92, 104)
	local trousers = if row then row.trousers else rgb(44, 44, 52)
	local hair = if row then row.hair else rgb(52, 40, 34)
	figure:bone("Hips", nil, C(0, 2.55, 0))
	figure:add("Hips", "Egg", V(1.24, 0.86, 0.84), C(0, 0.05, 0), trousers, FABRIC)
	figure:bone("Chest", "Hips", C(0, 0.35, 0))
	figure:add("Chest", "Egg", V(1.36, 1.7, 0.86), C(0, 0.52, 0), shirt, FABRIC)
	figure:add("Chest", "Egg", V(1.72, 0.5, 0.68), C(0, 1.06, 0.02), shirt, FABRIC)
	if not alive then
		-- A shirt that has come out, torn, on one side.
		figure:add(
			"Chest",
			"Wedge",
			V(0.1, 0.62, 0.5),
			C(-0.42, -0.34, -0.3) * A(rad(180), rad(60), 0),
			shirt:Lerp(BLACK, 0.25),
			FABRIC
		)
		figure:add(
			"Chest",
			"Wedge",
			V(0.1, 0.5, 0.4),
			C(0.3, -0.3, -0.36) * A(rad(180), rad(110), 0),
			shirt:Lerp(BLACK, 0.15),
			FABRIC
		)
	end
	figure:bone("Neck", "Chest", C(0, 1.24, -0.02))
	figure:post("Neck", V(0.4, 0.5, 0.42), C(0, 0.02, 0), shade)
	figure:bone("Head", "Neck", C(0, 0.12, 0))
	figure:add("Head", "Egg", V(1.02, 1.2, 1.1), C(0, 0.66, 0), skin)
	figure:bone("Jaw", "Head", C(0, 0.45, 0.05))
	figure:add("Jaw", "Egg", V(0.76, 0.76, 0.84), C(0, -0.15, -0.12), skin)
	figure:add("Head", "Egg", V(0.16, 0.34, 0.22), C(0, 0.6, -0.53) * A(rad(-12), 0, 0), skin)
	figure:add("Head", "Egg", V(0.34, 0.2, 0.12), C(0, 0.3, -0.47), rgb(30, 20, 22))
	for side = -1, 1, 2 do
		local eye = surface(V(0, 0.66, 0), V(1.02, 1.2, 1.1), 0.22 * side, 0.08)
		figure:add(
			"Head",
			"Egg",
			V(0.32, 0.26, 0.1),
			eye * C(0, 0, 0.02),
			if alive then WHITE else rgb(38, 34, 36)
		)
		if alive then
			figure:add("Head", "Egg", V(0.1, 0.12, 0.05), eye * C(0, 0, -0.03), BLACK)
		else
			-- What light there is comes back out of them.
			figure:add(
				"Head",
				"Egg",
				V(0.1, 0.09, 0.06),
				eye * C(0, -0.01, -0.03),
				rgb(222, 226, 196),
				Enum.Material.Neon
			)
		end
		if not phone then
			figure:add("Head", "Egg", V(0.1, 0.26, 0.18), C(0.51 * side, 0.6, 0.02), shade)
		end
	end
	figure:add("Head", "Egg", V(1.1, 0.94, 1.14), C(0, 0.88, 0.12) * A(rad(-14), 0, 0), hair)
	if not alive and not phone then
		-- Wet, and in the face.
		figure:add(
			"Head",
			"Egg",
			V(0.15, 0.5, 0.1),
			C(-0.24, 1.0, -0.43) * A(rad(26), rad(-20), rad(8)),
			hair
		)
		figure:add("Head", "Egg", V(0.3, 0.4, 0.12), C(0.06, 1.1, -0.42) * A(rad(36), rad(4), rad(-10)), hair)
	end
	for side = -1, 1, 2 do
		local name = if side == 1 then "Right" else "Left"
		figure:limb(name, "Chest", V(0.8 * side, 1.0, 0), 0.95, 0.9, V(0.4 * side, -0.7, 0.6))
		figure:add(name .. "Upper", "Egg", V(0.44, 1.2, 0.46), C(0, -0.42, 0), shirt, FABRIC)
		figure:add(
			name .. "Lower",
			"Egg",
			V(0.32, 1.12, 0.34),
			C(0, -0.42, 0),
			if alive or side == 1 then shirt else skin
		)
		if phone then
			figure:add(name .. "End", "Egg", V(0.3, 0.46, 0.18), C(0, -0.18, 0), skin)
		else
			figure:add(name .. "End", "Egg", V(0.3, 0.34, 0.18), C(0, -0.12, 0), skin)
			for i = -1, 1 do
				figure:add(
					name .. "End",
					"Egg",
					V(0.085, 0.36, 0.1),
					C(0.1 * i, -0.36, -0.05) * A(rad(26 + 8 * i), 0, rad(7) * i),
					skin
				)
			end
		end
		local leg = name .. "Leg"
		figure:limb(leg, "Hips", V(0.34 * side, -0.1, 0), 1.2, 1.12, V(0, 0, -1))
		figure:add(leg .. "Upper", "Egg", V(0.56, 1.52, 0.6), C(0, -0.55, 0), trousers, FABRIC)
		figure:add(leg .. "Lower", "Egg", V(0.42, 1.36, 0.46), C(0, -0.5, 0.02), trousers, FABRIC)
		figure:add(leg .. "End", "Egg", V(0.4, 0.3, 0.86), C(0, -0.02, -0.18), rgb(34, 30, 30))
	end

	local walker = { figure = figure, tall = if row then row.tall else 1 }
	function walker.pose(at: CFrame, state)
		local phase = state.phase * math.pi * 2
		local run = state.run or 0
		local drag = state.drag or (if row then row.drag else 0)
		local grab = state.grab or 0
		local seed = which or 0
		local stride = 0.62 + 0.75 * run
		local lurch = math.sin(phase + 0.4)
		figure:set(
			"Hips",
			C(0.07 * lurch * (1 - run), -0.1 - 0.07 * math.cos(phase * 2) - 0.1 * run, 0)
				* A(rad(-7) - rad(12) * run - rad(8) * grab, 0.12 * math.sin(phase), rad(5) * drag * lurch)
		)
		figure:set("Chest", A(rad(-9) * drag, -0.2 * math.sin(phase), rad(-7) * drag * lurch + rad(5) * drag))
		-- The head hangs to one side and comes after the body, as if it had been forgotten.
		local hang_ = if alive then 0 else 1
		figure:set("Neck", A(rad(6), 0.1 * hang_ * math.sin(phase * 0.5 + seed), 0))
		figure:set(
			"Head",
			A(
				rad(-12) * hang_ * (1 - grab) + rad(20) * grab + rad(4) * math.sin(phase * 2 - 0.8),
				0.12 * hang_ * math.sin(phase * 0.5 + seed * 2),
				rad(if seed % 2 == 0 then 15 else -17) * hang_ + rad(4) * lurch * hang_
			)
		)
		figure:set("Jaw", C(0, -0.09 * hang_ - 0.05 * grab, 0) * A(rad(-8) * hang_, 0, 0))
		for side = -1, 1, 2 do
			local name = if side == 1 then "Right" else "Left"
			local swing = math.sin(phase) * side
			local loose = C(0.95 * side, 2.1 + 0.05 * swing, -0.2 + 0.28 * swing * (1 - drag * 0.5))
				* A(rad(14), 0, 0)
			-- One arm is always a little up already.
			local half = C(0.7 * side, 2.9 + 0.1 * swing, -1.1) * A(rad(58), 0, 0)
			local ran = C(0.72 * side, 2.9 + 0.55 * math.max(swing, 0), -0.75 * swing - 0.15)
				* A(rad(100), 0, 0)
			local out = C(0.42 * side, 4.0 + 0.1 * swing, -1.8) * A(rad(80), 0, 0)
			local hangs = if alive then loose elseif (seed + side) % 3 == 0 then half else loose
			figure:reach(name, hangs:Lerp(ran, run):Lerp(out, grab))
			-- Legs: the foot is on the ground going back and off it coming forward. The one that drags never quite leaves it.
			local turn = phase + (if side == 1 then 0 else math.pi)
			local z, up = -math.cos(turn) * stride, math.max(math.sin(turn), 0) * (0.34 + 0.7 * run)
			if side == 1 then
				z = z * (1 - 0.45 * drag) + 0.3 * drag
				up *= 1 - 0.85 * drag
			end
			figure:reach(
				name .. "Leg",
				C(0.34 * side, 0.2 + up, z)
					* A(rad(-34) * up, rad(-24) * drag * (if side == 1 then 1 else 0), 0)
			)
		end
		figure:draw(at)
	end
	return walker
end

return NewsPeople
