--!nonstrict
--[[
	TelevisionStudio: the newsreader at his desk, twice.

	The first time everything is in order: lit from both sides, a wall behind him with the
	county on it and a few red spots. The second time, nine seconds later on the film's clock,
	half the lamps are out, the spots have run together, his tie is pulled down, somebody runs
	past behind him, and he says her name with a hand at his ear.

	The owner of the place can have somebody of their own at the desk (NewsGuest).

	The wall is flat and lies under a ViewportFrame with a clear back; he, the desk and whoever
	runs are solid. One light from one side is all a ViewportFrame has, so "half the lamps" is
	that light turned round and down, and the wall's own lamps going out one after another.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)
local UITheme = require(Shared.Config.UITheme)

local NewsGuest = require(script.Parent.NewsGuest)
local NewsPeople = require(script.Parent.NewsPeople)
local TelevisionNews = require(script.Parent.TelevisionNews)
local TelevisionParts = require(script.Parent.TelevisionParts)

local box, words, layer, solid =
	TelevisionParts.box, TelevisionParts.words, TelevisionParts.layer, TelevisionParts.solid
local ease, pulse = TelevisionParts.ease, TelevisionParts.pulse

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local rgb = Color3.fromRGB

local WORDS = IntroConfig.Words
-- About what his wall is behind him, the first time and the second.
local LIT_WALL, DARK_WALL = rgb(32, 48, 88), rgb(12, 19, 38)
local SECOND = 25 -- anything after this is his second time on
local RUNS = { 31.15, 32.15 } -- somebody, behind him

-- The county on the wall: rounded pieces that lie over each other. x, y, w, h on the map.
local LAND = {
	{ 58, 60, 150, 120 },
	{ 120, 34, 170, 120 },
	{ 240, 52, 116, 150 },
	{ 40, 130, 170, 130 },
	{ 130, 120, 200, 150 },
	{ 210, 190, 128, 104 },
	{ 90, 220, 120, 70 },
}
-- Roads: middle x, y, length, turn in degrees.
local ROADS = {
	{ 196, 150, 300, 8 },
	{ 170, 170, 230, 68 },
	{ 262, 160, 220, -58 },
	{ 120, 214, 150, -24 },
}
local TOWNS = { { 188, 148 }, { 112, 96 }, { 292, 108 }, { 262, 232 }, { 100, 206 }, { 158, 262 } }
--[[ Red spots: x, y, how large the first time and the second, and when the first of it shows. The first is where the news is from. ]]
local SPOTS = {
	{ 188, 148, 20, 62, 0 },
	{ 292, 108, 11, 46, 1.6 },
	{ 112, 96, 8, 40, 4.4 },
	{ 262, 232, 5, 44, 6.4 },
	{ 100, 206, 0, 38, 20 },
	{ 158, 262, 0, 30, 20 },
	{ 236, 62, 0, 26, 20 },
	{ 330, 172, 0, 28, 20 },
	{ 62, 158, 0, 22, 20 },
}

local TelevisionStudio = {}

local function buildMap(parent: Instance, options: any)
	local frame = box(parent, "Map", 186, 102, 404, 294, rgb(52, 62, 86))
	TelevisionParts.fade(frame, 90, nil, { { 0, rgb(255, 255, 255) }, { 1, rgb(150, 150, 160) } })
	local glass = box(frame, "Glass", 6, 6, 392, 282, rgb(16, 32, 48))
	glass.ClipsDescendants = true
	local screen = box(glass, "Screen", 0, -24, 392, 326, rgb(16, 32, 48), 1)
	for i = 1, 6 do
		box(screen, "Across", 0, i * 47, 392, 1, rgb(60, 92, 112), 0.6)
		box(screen, "Down", i * 56, 0, 1, 326, rgb(60, 92, 112), 0.6)
	end
	-- Every piece twice: a little larger in the color of the border, and then the land over all of those.
	for pass = 1, 2 do
		local grow = if pass == 1 then 4 else 0
		for _, row in LAND do
			local piece = box(
				screen,
				if pass == 1 then "Border" else "Land",
				row[1] - grow,
				row[2] - grow,
				row[3] + grow * 2,
				row[4] + grow * 2,
				if pass == 1 then rgb(150, 178, 168) else rgb(52, 84, 74)
			)
			TelevisionParts.round(piece, 0, 26 + grow)
		end
	end
	for _, row in ROADS do
		local road = box(screen, "Road", row[1], row[2], row[3] * 0.8, 3, rgb(170, 172, 146), 0.35)
		road.AnchorPoint = Vector2.new(0.5, 0.5)
		road.Rotation = row[4]
	end
	local spots = {}
	for i, row in SPOTS do
		local spot = box(screen, "Spot", row[1], row[2], 0, 0, rgb(226, 34, 30), 0.62)
		spot.AnchorPoint = Vector2.new(0.5, 0.5)
		TelevisionParts.round(spot, 0.5)
		local core = box(spot, "Core", 0, 0, 0, 0, rgb(240, 48, 36), 0.25)
		core.AnchorPoint = Vector2.new(0.5, 0.5)
		core.Position = UDim2.fromScale(0.5, 0.5)
		core.Size = UDim2.fromScale(0.6, 0.6)
		TelevisionParts.round(core, 0.5)
		spots[i] = spot
	end
	for _, row in TOWNS do
		local dot = box(screen, "Town", row[1] - 4, row[2] - 4, 8, 8, rgb(240, 240, 226))
		TelevisionParts.round(dot, 0.5)
	end
	if not options.wayOut then
		local name = words(
			screen,
			"Name",
			88,
			162,
			200,
			30,
			string.upper(options.place.said),
			25,
			rgb(255, 255, 255),
			UITheme.Face.Headline,
			Enum.TextXAlignment.Center
		)
		TelevisionParts.edge(name, rgb(20, 20, 24), 2)
	end
	return function(t: number)
		local since = t - 12.9
		local second = t > SECOND
		for i, spot in spots do
			local row = SPOTS[i]
			local size = 0
			if second then
				size = row[4] * (0.9 + 0.1 * ease(t, 30, 35)) * 1.5
			elseif since > row[5] then
				size = row[3] * (0.35 + 0.65 * ease(since, row[5], row[5] + 4)) * 1.8
			end
			size *= 1 + 0.06 * math.sin(t * 2.6 + i)
			spot.Size = UDim2.fromOffset(size, size)
			spot.Visible = size > 1
		end
	end
end

function TelevisionStudio.build(parent: Instance, options: any, lines: { any }, breathe: () -> ())
	local root = layer(parent, "Studio")
	root.BackgroundTransparency = 0
	root.BackgroundColor3 = rgb(16, 24, 46)
	local phone = options.phone

	-- ── the wall ──
	local wall = box(root, "Wall", 0, 0, 1300, 736, rgb(40, 60, 108))
	TelevisionParts.fade(
		wall,
		90,
		nil,
		{ { 0, rgb(150, 160, 190) }, { 0.55, rgb(255, 255, 255) }, { 1, rgb(110, 116, 140) } }
	)
	for i = 0, 7 do
		box(wall, "Seam", 40 + i * 172, 0, 3, 736, rgb(16, 24, 48), 0.35)
	end
	box(wall, "Rail", 0, 446, 1300, 6, rgb(150, 176, 220), 0.45)
	local lamps = {}
	for i, x in { 116, 636, 870, 1144 } do
		local soft = box(wall, "Soft", x - 46, 40, 106, 400, rgb(140, 190, 255), 0)
		TelevisionParts.fade(soft, 0, { { 0, 1 }, { 0.5, 0.6 }, { 1, 1 } })
		local tube = box(wall, "Lamp", x, 40, 14, 400, rgb(206, 228, 255))
		TelevisionParts.round(tube, 0.5)
		lamps[i] = { soft = soft, tube = tube }
	end
	-- On his other side the show's name, on the wall between two lamps.
	local sign =
		words(wall, "Sign", 948, 186, 230, 150, WORDS.Show, 72, rgb(150, 178, 226), UITheme.Face.Headline)
	sign.TextWrapped = true
	sign.LineHeight = 0.86
	sign.TextTransparency = 0.25
	local map = buildMap(root, options)
	-- Where lamps are out, the wall goes with them.
	local gloom = box(root, "Gloom", 0, 0, 1300, 736, rgb(4, 6, 16), 0)
	TelevisionParts.fade(gloom, 0, { { 0, 0.66 }, { 0.35, 0.6 }, { 0.6, 0.34 }, { 1, 0.2 } })
	breathe()

	-- ── the desk and the man ──
	local stage = TelevisionParts.stage(
		root,
		"Desk",
		rgb(128, 130, 142),
		rgb(150, 146, 138),
		V(-0.45, -0.7, 0.8),
		LIT_WALL,
		false
	)
	stage.camera.FieldOfView = 30
	local world = stage.world
	local top, side = rgb(74, 82, 104), rgb(36, 44, 68)
	solid(world, "Block", V(9, 0.12, 2.5), C(0, 0.66, -1.75), top)
	solid(world, "Block", V(9, 0.07, 0.06), C(0, 0.655, -3.02), rgb(180, 206, 240), Enum.Material.Neon)
	solid(world, "Block", V(8.6, 1.6, 2.2), C(0, -0.2, -1.8), side)
	-- His papers: a heap that was squared up once, and the sheet he reads from.
	local paper = rgb(238, 236, 228)
	for i = 0, if phone then 1 else 3 do
		solid(
			world,
			"Block",
			V(0.86, 0.018, 1.1),
			C(0.02 * i, 0.73 + 0.02 * i, -1.86) * A(0, rad(4 * i - 7), 0),
			paper
		)
	end
	local sheet = C(0.0, 0.812, -1.88) * A(0, rad(3), 0)
	solid(world, "Block", V(0.84, 0.014, 1.08), sheet, rgb(248, 247, 240))
	for i = 0, if phone then 3 else 6 do
		local long = if i == 6 then 0.36 else 0.62
		solid(
			world,
			"Block",
			V(long, 0.006, 0.03),
			sheet * C((0.62 - long) / 2, 0.011, 0.36 - 0.12 * i),
			rgb(90, 92, 102)
		)
	end
	local pen = TelevisionParts.rod(world, V(-0.62, 0.76, -2.2), V(-0.86, 0.76, -1.75), 0.05, rgb(30, 34, 52))
	pen.Name = "Pen"
	-- A cup with the show's stripe on it, at the end of the desk the camera sees best.
	local cupAt = C(1.62, 0.72, -1.95)
	local upright = A(0, 0, rad(90))
	solid(world, "Cylinder", V(0.5, 0.42, 0.42), cupAt * C(0, 0.25, 0) * upright, rgb(232, 232, 228))
	solid(world, "Cylinder", V(0.12, 0.43, 0.43), cupAt * C(0, 0.27, 0) * upright, rgb(176, 34, 38))
	solid(world, "Cylinder", V(0.02, 0.36, 0.36), cupAt * C(0, 0.5, 0) * upright, rgb(52, 34, 26))
	for i = -1, 1, 2 do
		solid(world, "Block", V(0.16, 0.06, 0.07), cupAt * C(0.27, 0.27 + 0.1 * i, 0), rgb(232, 232, 228))
	end
	solid(world, "Block", V(0.06, 0.26, 0.07), cupAt * C(0.34, 0.27, 0), rgb(232, 232, 228))
	breathe()
	local came, reader = pcall(NewsGuest.reader, stage.frame)
	if not came then
		warn("[Intro] the News Reporter in Assets cannot read the news: " .. tostring(reader))
	end
	if not came or not reader then
		reader = NewsPeople.reader(world, phone)
	end
	breathe()
	local runner = NewsPeople.walker(world, phone, nil)
	breathe()

	-- A lamp that has not made up its mind, over the whole picture the second time.
	local dim = box(root, "Dim", 0, 0, 1300, 736, rgb(2, 4, 12), 1)

	local lit, away = nil, false
	local studio = { root = root, brightness = 0.8, color = rgb(168, 196, 255) }
	function studio.step(t: number, _fallen: boolean, saying: any)
		local second = t > SECOND
		if lit ~= second then
			lit = second
			gloom.Visible = second
			for i, lamp in lamps do
				local on = not second or i == 1
				lamp.soft.Visible = on
				lamp.tube.BackgroundColor3 = if on then rgb(206, 228, 255) else rgb(44, 54, 78)
			end
			sign.TextTransparency = if second then 0.8 else 0.25
			stage.frame.Ambient = if second then rgb(80, 86, 112) else rgb(128, 130, 142)
			stage.frame.BackgroundColor3 = if second then DARK_WALL else LIT_WALL
			stage.frame.LightColor = if second then rgb(168, 160, 160) else rgb(150, 146, 138)
			stage.frame.LightDirection = if second then V(-1, -0.35, 0.42) else V(-0.45, -0.7, 0.8)
			studio.color = if second then rgb(120, 146, 220) else rgb(168, 196, 255)
		end
		map(t)

		-- ── how he is ──
		local mouth = TelevisionNews.mouth(lines, "NEWSREADER", t, saying)
		local state = { t = t, mouth = mouth, look = Vector2.zero, worry = 0, nod = 0, turn = 0 }
		-- Down at the paper between two thoughts, and when he has nothing to say.
		local down = 0
		if not second then
			down =
				math.max(pulse(t, 14.5, 15.3, 0.2), pulse(t, 18.75, 19.4, 0.2), pulse(t, 15.75, 16.15, 0.15))
			-- "We've got Dana out there. Dana?": over to the screen she is about to be on.
			local over = ease(t, 20.3, 20.7)
			state.turn = 0.42 * over
			state.look = Vector2.new(-0.75 * over, -0.9 * down)
			state.worry = 0.25 + 0.3 * ease(t, 16.05, 16.55)
		else
			-- He is looking for her on that screen, then listens, then there is only you.
			local you = ease(t, 32.45, 32.85)
			-- (It is on the couch that one looks then. His hand is still up as he is seen again, and comes down as he talks.)
			local ear = pulse(t, 30.95, 33.95, 0.42)
			state.ear = ear
			state.turn = 0.4 * (1 - you) - 0.1 * ear
			state.look = Vector2.new(-0.7 * (1 - you), 0.15 * ear)
			state.worry = 1
			state.lean = ease(t, 32.6, 33.6)
			-- Something makes him look round, once, in the middle of it.
			local back = pulse(t, 34.35, 34.8, 0.14)
			state.turn += -0.5 * back
			state.look += Vector2.new(0.9 * back, 0)
		end
		state.nod = 0.3 * down + (if second then 0.04 else 0)
		state.shut = 0.35 * down
		state.loose = if second then 1 else 0
		reader.pose(C(0, 0, 0.1), state)

		-- ── who runs ──
		local run = (t - RUNS[1]) / (RUNS[2] - RUNS[1])
		local running = run > 0 and run < 1
		if running then
			away = false
			local x = -5.2 + 11 * run
			runner.pose(C(x, -2.6, 3.2) * A(0, rad(-90), 0), { phase = x / 3.4, run = 1 })
		elseif not away then
			-- (Behind the camera, where nothing is drawn, and left there.)
			away = true
			runner.pose(C(0, 0, -40), { phase = 0, run = 1 })
		end

		-- ── the camera and the lamps ──
		local near = if second then 0.5 + 0.5 * ease(t, 30.1, 35.6) else 0.55 * ease(t, 13, 21.3)
		stage.camera.CFrame = CFrame.lookAt(
			V(1.05 - 0.12 * near, 2.75, -9 + 1.1 * near),
			V(1.05 - 0.12 * near, 2.24 + 0.08 * near, 0)
		)
		local flutter = 0
		if second then
			-- Never faster than twice a second, and never to black.
			flutter = 0.08 + 0.2 * math.max(math.sin(t * 7.1) * math.sin(t * 2.3 + 1), 0)
			if options.reduced then
				flutter = 0.1
			end
		end
		dim.BackgroundTransparency = 1 - flutter
		studio.brightness = if second then 0.5 - 0.5 * flutter else 0.8
	end
	return studio
end

return TelevisionStudio
