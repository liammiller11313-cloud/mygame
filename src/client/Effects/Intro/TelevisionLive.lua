--!nonstrict
--[[
	TelevisionLive: Dana in the street, and what comes up the road behind her.

		21.3   she stands before the barrier; far up the road, in the fog, there are people
		26.4   "No! No, please!": she turns round
		27.5   one of them is at the camera (IntroConfig.Lunge); it goes over
		28.6   the same street lying on its side: feet, her microphone rolling, the police car's light

	She is out of the picture before anybody reaches her, and nothing is seen to happen to her.
	She can be somebody the owner of the place has made (NewsGuestDana); otherwise she is
	NewsPeople's.

	── THE NIGHT ───────────────────────────────────────────────────────────────
	A ViewportFrame has no fog. Five big see-through sheets stand one behind the other up the
	road, and whoever walks toward the camera comes through them one by one. Behind the last of
	them stands the sky, in strips, so that it lies on its side with everything else when the
	camera does. The police car's
	light is the color of those sheets and of the one light there is, going between red and
	blue a little more than once a second, and it swells rather than flashes.

	── WHO COMES ───────────────────────────────────────────────────────────────
	`options.zombie` gives the owner's own zombies, already standing as they should. They are
	stiff, so they are tipped and swayed as they come, which at that distance and in that light
	is how they ought to walk anyway. Any that is missing, or is too heavy for a second picture
	on a phone, is one of NewsPeople's walkers.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)

local NewsGuestDana = require(script.Parent.NewsGuestDana)
local NewsPeople = require(script.Parent.NewsPeople)
local TelevisionNews = require(script.Parent.TelevisionNews)
local TelevisionParts = require(script.Parent.TelevisionParts)

local box, layer, solid = TelevisionParts.box, TelevisionParts.layer, TelevisionParts.solid
local ease, dice = TelevisionParts.ease, TelevisionParts.dice

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local rgb = Color3.fromRGB
local NEON = Enum.Material.Neon

local LUNGE = IntroConfig.Lunge
local FROM = 21.3
local TURNS = 26.35
local GOES_OVER = LUNGE + 0.42
local PAST = LUNGE + 0.55 -- he has gone by, and the camera is still falling
local TALLEST = 6 -- studs
local HEAVIEST = 70 -- parts in one of the owner's, on a phone

--[[ Where each of them starts and how fast it comes, in studs. The first is the one that reaches the camera. The camera looks
     along +Z, so what is at -X is on the right of the picture. ]]
local COMING = {
	{ x = -2.6, z = 27, speed = 2.9, face = 0.1, look = 1 },
	{ x = -6.4, z = 34, speed = 2.5, face = -0.12, look = 2 },
	{ x = -9.8, z = 29, speed = 2.1, face = -0.2, look = 3 },
	{ x = -4.4, z = 46, speed = 3.2, face = 0, look = 4 },
	{ x = 4.6, z = 40, speed = 2.6, face = 0.12, look = 5 },
	{ x = -12.5, z = 50, speed = 3, face = -0.25, look = 1 },
}

local FOG = rgb(38, 44, 62)
local SKY = 12 -- strips
-- What a sheet of it is made of, from the ground up: from, to, and how clear.
local MIST = {
	{ -12, 6.2, 0.66 },
	{ 6.2, 7.5, 0.74 },
	{ 7.5, 9, 0.82 },
	{ 9, 11, 0.9 },
	{ 11, 14, 0.95 },
	{ 14, 40, 0.985 },
}

-- And of the haze behind somebody in black: how many sheets, and how clear each one is.
local HAZE, HAZE_CLEAR = 7, 0.94

local TelevisionLive = {}

local function buildStreet(world: Instance, phone: boolean, breathe: () -> ())
	local lit = {}
	solid(world, "Block", V(60, 0.4, 120), C(0, -0.2, 45), rgb(44, 46, 54))
	-- A strip of wet road that has the light in it.
	solid(world, "Block", V(5, 0.02, 90), C(-5, 0.02, 40), rgb(58, 62, 78))
	for i = 0, if phone then 4 else 8 do
		solid(world, "Block", V(0.3, 0.03, 2.6), C(-4, 0.04, 5 + i * 6.5), rgb(168, 160, 120))
	end
	for side = -1, 1, 2 do
		local walk = if side == 1 then 9 else -17
		solid(world, "Block", V(6, 0.5, 120), C(walk + 3 * side, 0.1, 45), rgb(70, 72, 80))
		solid(world, "Block", V(14, 0.3, 120), C(walk + 13 * side, 0.2, 45), rgb(34, 44, 36))
	end
	breathe()
	-- Houses, darker the farther they are. A few windows still have somebody behind them.
	local houses = {
		{ 20, 24, 11, 9 },
		{ 21, 42, 12, 11 },
		{ 19, 62, 11, 9 },
		{ -27, 22, 11, 10 },
		{ -26, 40, 12, 9 },
		{ -25, 60, 12, 11 },
	}
	for i, row in houses do
		local x, z, wide, tall = row[1], row[2], row[3], row[4]
		local tone = rgb(66, 64, 72):Lerp(rgb(88, 72, 62), dice(i))
		solid(world, "Block", V(wide, tall, 11), C(x, tall / 2, z), tone)
		for side = -1, 1, 2 do
			solid(
				world,
				"Wedge",
				V(11.8, wide * 0.42, wide / 2 + 0.6),
				C(x + side * wide / 4, tall + wide * 0.21, z) * A(0, rad(90) * -side, 0),
				rgb(40, 38, 46)
			)
		end
		local inner = if x > 0 then -1 else 1
		for n = 0, 1 do
			local on = dice(i * 7 + n) > 0.5
			local color = if on then rgb(226, 176, 92) else rgb(24, 26, 36)
			solid(
				world,
				"Block",
				V(0.1, 1.9, 1.7),
				C(x + inner * (wide / 2 + 0.05), tall * 0.62, z - 2.6 + n * 5),
				color,
				NEON
			)
			solid(world, "Block", V(1.7, 1.9, 0.1), C(x - 2.4 + n * 4.6, tall * 0.62, z - 5.55), color, NEON)
		end
		solid(world, "Block", V(1.8, 4, 0.12), C(x, 2.2, z - 5.56), rgb(46, 36, 34))
	end
	breathe()
	-- Two street lamps, the far one dead.
	for i, z in { 17, 39 } do
		local post = rgb(48, 50, 56)
		TelevisionParts.rod(world, V(7.4, 0, z), V(7.4, 11, z), 0.3, post)
		TelevisionParts.rod(world, V(7.4, 10.9, z), V(4.6, 11.3, z), 0.22, post)
		solid(
			world,
			"Egg",
			V(1.5, 0.5, 0.8),
			C(4.3, 11.2, z),
			if i == 1 then rgb(255, 214, 150) else rgb(60, 60, 66),
			if i == 1 then NEON else nil
		)
	end
	if not phone then
		-- What is left when everybody goes at once: a bin over on its side, a door left open, a bag.
		solid(world, "Cylinder", V(2.2, 1.5, 1.5), C(6.6, 0.75, 12) * A(0, 0.5, 0), rgb(72, 86, 82))
		solid(world, "Block", V(1.1, 0.7, 0.6), C(3.2, 0.35, 9.5) * A(0, 0.6, 0), rgb(110, 58, 46))
		TelevisionParts.rod(world, V(14, 0, 30), V(14, 16, 30), 0.4, rgb(48, 42, 38))
		TelevisionParts.rod(world, V(14, 14.5, 28), V(14, 14.5, 32), 0.25, rgb(48, 42, 38))
		TelevisionParts.rod(world, V(14, 14.4, 30), V(-24, 15.4, 58), 0.07, rgb(20, 20, 26))
	end

	-- ── the police car ── across the road, on the right, with its door open.
	local car = C(-7.6, 0, 9.6) * A(0, rad(62), 0)
	local paint, dark = rgb(214, 218, 226), rgb(26, 28, 38)
	solid(world, "Block", V(3.6, 1.2, 8.6), car * C(0, 1.25, 0), dark)
	solid(world, "Block", V(3.64, 1.1, 3.3), car * C(0, 1.32, -0.2), paint)
	solid(world, "Block", V(3.1, 1.1, 3.6), car * C(0, 2.3, 0.4), rgb(20, 24, 34))
	solid(world, "Block", V(3.12, 0.16, 3.3), car * C(0, 2.9, 0.4), paint)
	solid(world, "Wedge", V(3.1, 1.1, 1.3), car * C(0, 2.3, -2.05), rgb(34, 42, 58))
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			solid(world, "Cylinder", V(0.5, 1.5, 1.5), car * C(1.6 * x, 0.75, 2.7 * z), rgb(20, 20, 22))
		end
		solid(world, "Block", V(0.7, 0.3, 0.1), car * C(1.25 * x, 1.4, -4.32), rgb(255, 246, 214), NEON)
	end
	solid(world, "Block", V(0.16, 1.5, 2.2), car * C(-2.4, 1.6, -1.4) * A(0, rad(-52), 0), paint)
	solid(world, "Block", V(2.6, 0.16, 0.5), car * C(0, 3.06, 0.2), dark)
	lit.red = solid(world, "Block", V(1.15, 0.34, 0.5), car * C(-0.68, 3.28, 0.2), rgb(255, 40, 40), NEON)
	lit.blue = solid(world, "Block", V(1.15, 0.34, 0.5), car * C(0.68, 3.28, 0.2), rgb(60, 110, 255), NEON)
	lit.at = (car * C(0, 3.3, 0.2)).Position
	breathe()

	-- ── the barrier ── right behind her, white and orange.
	for i = 0, 1 do
		local at = C(1.9 - 7.7 * i, 0, 2.5 + 0.7 * i) * A(0, rad(4 - 12 * i), 0)
		for n = -1, 1, 2 do
			TelevisionParts.rod(
				world,
				(at * C(2.3 * n, 0, -0.8)).Position,
				(at * C(2.3 * n, 4.1, 0)).Position,
				0.2,
				rgb(150, 150, 146)
			)
			TelevisionParts.rod(
				world,
				(at * C(2.3 * n, 0, 0.8)).Position,
				(at * C(2.3 * n, 4.1, 0)).Position,
				0.2,
				rgb(150, 150, 146)
			)
		end
		solid(world, "Block", V(5.6, 0.8, 0.16), at * C(0, 3.75, -0.05), rgb(232, 230, 222))
		for n = -3, 3 do
			solid(
				world,
				"Block",
				V(0.4, 0.86, 0.03),
				at * C(n * 0.8, 3.75, -0.15) * A(0, 0, rad(-28)),
				rgb(232, 104, 32)
			)
		end
		solid(
			world,
			"Cylinder",
			V(0.16, 0.42, 0.42),
			at * C(2.3, 4.36, 0) * A(0, rad(90), 0),
			rgb(255, 176, 60),
			NEON
		)
	end
	return lit
end

function TelevisionLive.build(parent: Instance, options: any, lines: { any }, breathe: () -> ())
	local phone, reduced = options.phone, options.reduced
	local root = layer(parent, "Live")
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = FOG

	local stage = TelevisionParts.stage(
		root,
		"Street",
		rgb(92, 94, 112),
		rgb(120, 110, 110),
		V(0.35, -0.5, 0.8),
		FOG,
		true
	)
	local world = stage.world
	-- Darker the higher, and no light falls on it. As high as the camera sees it is a strip for every few studs.
	for i = 0, SKY do
		local from, tall = -3 + 3 * i, if i == SKY then 130 else 3
		solid(
			world,
			"Block",
			V(300, tall, 0.4),
			C(0, from + tall / 2, 108),
			rgb(46, 52, 76):Lerp(rgb(8, 10, 22), i / SKY),
			NEON
		)
	end
	local lit = buildStreet(world, phone, breathe)
	--[[ Thick along the ground and thin toward the sky, or there would be no night over the roofs. Nothing here fades from
	     one edge to the other, so each sheet is a few strips, and what one is thinner by than the next cannot be seen. ]]
	local sheets = {}
	for i, z in { 12.5, 18, 24, 32, 44 } do
		if phone and i == 2 then
			continue
		end
		for _, strip in MIST do
			local from, to, clear = strip[1], strip[2], strip[3]
			table.insert(
				sheets,
				solid(world, "Block", V(110, to - from, 0.1), C(0, (from + to) / 2, z), FOG, NEON, clear)
			)
		end
	end
	breathe()
	-- The owner's own Dana, if there is one (NewsGuestDana).
	local came, dana = pcall(NewsGuestDana.reporter, stage.frame, "the street")
	if not came then
		warn("[Intro] the Dana in Assets cannot report from the street: " .. tostring(dana))
	end
	local hers = came and dana ~= nil
	local behind = {}
	if not hers then
		dana = NewsPeople.reporter(world, phone)
	else
		-- (The figure out of plain shapes has a yellow coat. Somebody in black would be lost before a black road, so a little of the
		-- fog lies right behind her while she speaks: one thin sheet over another, each wider and higher than the last, or it would
		-- have an edge.)
		for i = 1, HAZE do
			local wide, top = 3.4 + 1.5 * i, 2 + 0.45 * i
			table.insert(
				behind,
				solid(
					world,
					"Block",
					V(wide, top + 2, 0.1),
					C(0.1, (top - 2) / 2, 1.95),
					FOG,
					NEON,
					HAZE_CLEAR
				)
			)
		end
	end
	breathe()

	-- ── who comes ──
	local crowd = {}
	for i = 1, if phone then 4 else #COMING do
		local row = COMING[i]
		local own: Model? = nil
		if options.zombie then
			local ok, made = pcall(options.zombie)
			if ok and typeof(made) == "Instance" and made:IsA("Model") then
				local parts = 0
				for _, item in made:GetDescendants() do
					if item:IsA("BasePart") then
						parts += 1
					end
				end
				if parts > 0 and (not phone or parts <= HEAVIEST) then
					own = made
				else
					made:Destroy()
				end
			end
		end
		if own then
			local middle, size = own:GetBoundingBox()
			if size.Y > TALLEST then
				-- (Beside her, and at a camera that is as high as her eyes.)
				pcall(own.ScaleTo, own, own:GetScale() * TALLEST / size.Y)
				middle, size = own:GetBoundingBox()
			end
			-- What it stands on is the bottom of it, wherever its pivot is.
			local turned = own:GetPivot().Rotation
			own.Parent = world
			local under = middle.Position - V(0, size.Y / 2, 0)
			local pivot = CFrame.new(under) * turned
			local offset = pivot:ToObjectSpace(own:GetPivot())
			crowd[i] = {
				row = row,
				put = function(at: CFrame, phase: number, grab: number)
					local lurch = math.sin(phase * math.pi * 2)
					local lean = A(
						rad(-5 - 13 * grab) + rad(3) * math.cos(phase * math.pi * 4),
						0.1 * lurch,
						rad(6) * lurch
					)
					own:PivotTo(at * lean * offset)
				end,
				tall = size.Y,
			}
		else
			local walker = NewsPeople.walker(world, phone, row.look)
			crowd[i] = {
				row = row,
				put = function(at: CFrame, phase: number, grab: number)
					walker.pose(at, { phase = phase, grab = grab })
				end,
				tall = 5.4,
			}
		end
		breathe()
	end

	-- Her microphone when it is on the ground.
	local mic = {}
	mic[1] = { solid(world, "Cylinder", V(0.72, 0.13, 0.13), C(0, -50, 0), rgb(40, 40, 46)), C(0.05, 0, 0) }
	mic[2] = { solid(world, "Egg", V(0.36, 0.3, 0.3), C(0, -50, 0), rgb(52, 52, 58)), C(-0.42, 0, 0) }
	mic[3] = { solid(world, "Block", V(0.2, 0.28, 0.28), C(0, -50, 0), rgb(196, 40, 44)), C(-0.2, 0, 0) }

	-- ── over the picture ── the car's light in the wet air, and the rain.
	local redGlow = TelevisionParts.glow(root, "Red", 0, 0, 290, rgb(255, 50, 50), 0.72, phone)
	local blueGlow = TelevisionParts.glow(root, "Blue", 0, 0, 290, rgb(70, 120, 255), 0.72, phone)
	local lampGlow = TelevisionParts.glow(root, "Lamp", 0, 0, 170, rgb(255, 206, 140), 0.62, phone)
	local rain = {}
	for i = 1, if phone then 16 else 34 do
		local near = dice(i + 500)
		local drop = box(
			root,
			"Drop",
			0,
			0,
			1 + math.floor(near * 1.9),
			34 + 50 * near,
			rgb(196, 208, 230),
			0.82 - 0.2 * near
		)
		drop.Rotation = 7
		rain[i] = { drop = drop, x = dice(i) * 1340, y = dice(i + 90), speed = 1.5 + near }
	end
	-- What covers the lens when he is at it.
	local cover = box(root, "Cover", 0, 0, 1300, 736, rgb(6, 6, 9), 1)

	local hazed = 1
	local live = { root = root, brightness = 0.5, color = rgb(140, 160, 220) }
	--[[ `fallen` is whether the camera lies in the road already, `saying` how far her voice has got. ]]
	function live.step(t: number, fallen: boolean, saying: any)
		-- ── the car's light ── 1.2 turns a second.
		local turn = t * math.pi * 2 * 1.2
		local red, blue = math.max(math.sin(turn), 0) ^ 1.5, math.max(-math.sin(turn), 0) ^ 1.5
		if reduced then
			red, blue = 0.45, 0.45
		end
		lit.red.Color = rgb(90, 14, 18):Lerp(rgb(255, 60, 56), red)
		lit.blue.Color = rgb(14, 26, 92):Lerp(rgb(96, 146, 255), blue)
		local tint =
			rgb(156, 146, 146):Lerp(rgb(230, 76, 76), 0.75 * red):Lerp(rgb(70, 110, 240), 0.75 * blue)
		stage.frame.LightColor = tint
		local fog = rgb(36, 42, 60):Lerp(rgb(92, 40, 52), 0.6 * red):Lerp(rgb(36, 56, 116), 0.6 * blue)
		for _, sheet in sheets do
			sheet.Color = fog
		end
		for _, sheet in behind do
			sheet.Color = fog
		end
		stage.frame.BackgroundColor3 = fog
		live.color = rgb(120, 130, 170):Lerp(rgb(255, 90, 90), 0.6 * red):Lerp(rgb(90, 130, 255), 0.6 * blue)
		live.brightness = if fallen then 0.34 else 0.5

		-- ── Dana ──
		local turned = ease(t, TURNS, TURNS + 0.42)
		local steps = ease(t, LUNGE - 0.12, LUNGE + 0.25)
		local gone = fallen or t > LUNGE + 0.4
		-- (It goes as she turns round: whoever comes for her would come through it like a ghost.)
		local haze = 1 - turned
		for _, sheet in if haze ~= hazed then behind else {} do
			sheet.Transparency = 1 - (1 - HAZE_CLEAR) * haze
		end
		hazed = haze
		-- Two looks over her shoulder before it, as somebody does who hears something.
		local over = TelevisionParts.pulse(t, 24.0, 24.75, 0.2)
		dana.pose(if gone then C(0, 0, -60) else C(0.1 + 6 * steps, 0, 0.1) * A(0, rad(112) * turned, 0), {
			t = t,
			mouth = TelevisionNews.mouth(lines, "DANA", t, saying) * (1 + 0.3 * turned),
			twist = 0.34 * over + 0.5 * turned,
			turn = 0.75 * over + 0.3 * turned,
			look = Vector2.new(0.7 * over, 0),
			worry = 0.5 + 0.5 * math.max(over, ease(t, 23.5, 25)),
			stay = ease(t, TURNS + 0.15, TURNS + 0.5),
			mic = 1 - 0.7 * turned,
			lean = 0.1 + 0.1 * math.sin(t * 0.8),
		})

		-- ── they come ──
		local since = t - FROM
		local hurry = math.max(t - TURNS, 0)
		local him = nil
		for i, one in crowd do
			local row = one.row
			local gone_ = row.speed * since + hurry * hurry * 1.4
			local z = math.max(row.z - gone_, 5.4 + i * 1.4)
			local x = row.x * (0.75 + 0.25 * z / row.z) + 0.35 * math.sin(since * 0.7 + i * 2)
			local face, phase = row.face, (row.z - z) / 2.5 + i * 0.37
			local grab, rise = 0, 0
			if fallen then
				-- One goes by, whole and alone, or it is only a heap of arms. Two more are up the road behind it.
				local walk = t - 28.6
				if i <= 3 then
					x = ({ 2.2, -3.4, 2.6 })[i] + ({ -3.2, 0.3, -0.2 })[i] * walk
					z = ({ 0.4, 12, 17 })[i] - ({ 0, 2.6, 2.2 })[i] * walk
					face = ({ rad(90), 0.1, -0.1 })[i]
					phase = walk * 1.35 + i * 0.4
				else
					z = -40
				end
			elseif i == 1 and t > PAST then
				z = -20
			elseif i == 1 then
				local rush = ease(t, LUNGE - 0.35, LUNGE + 0.2)
				grab = ease(t, LUNGE - 0.6, LUNGE)
				z += (-5.45 - z) * rush
				x += (-1.35 - x) * rush
				rise = 0.55 * rush
				him = V(x, one.tall * 0.86 + rise, z)
			end
			one.put(C(x, rise, z) * A(0, face, 0), phase, grab)
		end

		-- ── the microphone ── from where she stood, over the road to the camera.
		local roll = if fallen then 1 - (1 - math.min((t - 28.6) / 0.9, 1)) ^ 2 else 0
		local micAt = if fallen
			then C(-0.1 - 0.9 * roll, 0.15, -3.5 - 0.5 * roll) * A(0, rad(-62) - 0.5 * roll, 0) * A(
				roll * 9,
				0,
				0
			)
			else C(0, -50, 0)
		for _, piece in mic do
			piece[1].CFrame = micAt * piece[2]
		end

		-- ── the camera ── on a shoulder, then not.
		local still = if reduced then 0 else 1
		local hand = V(math.sin(t * 1.3) * 0.05 + math.sin(t * 2.9) * 0.02, math.sin(t * 1.7 + 1) * 0.04, 0)
			* still
		local eye, aim, tilt, fov =
			V(-1.15, 5.6, -7.6) + hand, V(-1.15, 4.6, 0) + hand * 1.7, math.sin(t * 0.9) * 0.008 * still, 38.5
		if hers then
			-- (A head as large as theirs are has its chin lower, and the headline is not to be over her microphone.)
			aim -= V(0, 0.12, 0)
		end
		if fallen then
			local settle = if reduced then 0 else math.exp(-(t - 28.6) * 5) * math.cos((t - 28.6) * 22)
			eye, aim, tilt, fov =
				V(-0.7, 0.62 + 0.1 * settle, -6.6), V(-1.6, 1.75, 0), rad(82 + 5 * settle), 52
		elseif t > TURNS then
			-- It looks past her at what she sees, and backs off too late.
			local see = ease(t, TURNS + 0.1, TURNS + 0.7)
			aim += V(-0.8 * see, -0.05 * see, 0)
			local back = ease(t, LUNGE - 0.3, LUNGE + 0.3)
			eye += V(0, -0.35 * back, -0.5 * back)
			aim += V(0, 0.1 * back, 0)
			if him then
				aim = aim:Lerp(him, 0.8 * ease(t, LUNGE - 0.1, LUNGE + 0.15))
			end
			local over_ = ease(t, GOES_OVER, 28.62)
			if reduced then
				over_ = 0
			end
			eye += V(0.4 * over_, -4.7 * over_ * over_, 0)
			aim += V(-0.4 * over_, 3 * over_, 0)
			tilt += rad(74) * over_
		end
		stage.camera.FieldOfView = fov
		stage.camera.CFrame = CFrame.lookAt(eye, aim) * A(0, 0, tilt)
		local full = TelevisionParts.pulse(t, LUNGE + 0.16, PAST + 0.14, 0.14)
		cover.BackgroundTransparency = if fallen then 1 else 1 - 0.86 * full

		-- ── what hangs in the air ──
		local x, y, far = TelevisionParts.project(stage, lit.at)
		redGlow.move(x, y)
		blueGlow.move(x, y)
		-- (Not over the face of whoever stands between it and the camera.)
		local open = if far > 0
			then 0.85 * (if fallen then 1 else 1 - ease(t, LUNGE - 0.05, LUNGE + 0.08))
			else 0
		redGlow.set(open * red)
		blueGlow.set(open * blue)
		x, y, far = TelevisionParts.project(stage, V(4.3, 11.1, 17))
		lampGlow.move(x, y)
		lampGlow.set(if far > 0 then 0.7 else 0)
		local across = if fallen then 82 else 0
		for _, row in rain do
			local fall = (row.y + t * row.speed) % 1.15
			local side = (row.x - 60 * fall) % 1340 - 30
			if across ~= 0 then
				-- (The world has turned, and the rain with it.)
				row.drop.Position = UDim2.fromOffset(1300 - 1400 * fall, side * 0.56)
				row.drop.Rotation = 97
			else
				row.drop.Position = UDim2.fromOffset(side, -90 + 830 * fall)
				row.drop.Rotation = 7
			end
		end
	end
	return live
end

return TelevisionLive
