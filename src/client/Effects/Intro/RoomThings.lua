--!nonstrict
--[[
	RoomThings — what makes the house in THE LAST QUIET NIGHT somebody's: the bulb over the
	table, the pictures, the clock, the calendar, the shelf with the cup on it, the lamp by the
	armchair, the coats and what stands under them, and the kitchen through its opening.

	── THE BULB ────────────────────────────────────────────────────────────────
	It is the one on the main menu (UI/MenuBackdrop): bare, on a cord, a dark socket with rings
	round it, a clear globe and a curl of wire that glows. The film's last picture of the house
	is that one, so it hangs with nothing near it.
]]

local C, A, V = CFrame.new, CFrame.Angles, Vector3.new
local M = Enum.Material
local rgb = Color3.fromRGB

local WOOD = rgb(112, 70, 40)
local WOOD_DARK = rgb(78, 47, 28)
local WOOD_PALE = rgb(156, 108, 66)
local BRASS = rgb(190, 146, 62)
local INK = rgb(30, 30, 34)
local CREAM = rgb(230, 216, 186)
local RED = rgb(150, 44, 36)
local MUSTARD = rgb(206, 150, 54)
local SMALL = { shadow = false }
-- A disc that lies against a wall.
local FLAT = A(0, math.pi / 2, 0)

local RoomThings = {}

-- ── the bulb ────────────────────────────────────────────────────────────────

local function bulb(kit, where: Vector3, phone: boolean, out)
	local up = 10 - where.Y
	kit:thing("Pendant", C(where), function(own)
		own:post("Ceiling Rose", 0.14, 0.9, C(0, up - 0.07, 0), rgb(222, 208, 182), M.Wood, SMALL)
		own:post("Cord", up - 0.8, 0.07, C(0, (up + 0.8) / 2, 0), rgb(18, 14, 12), M.SmoothPlastic, SMALL)
		own:post("Socket", 0.46, 0.34, C(0, 0.62, 0), rgb(26, 20, 16), M.Metal, SMALL)
		for index = 0, 3 do
			own:post(
				"Socket Ring",
				0.045,
				0.39,
				C(0, 0.46 + index * 0.105, 0),
				rgb(58, 44, 32),
				M.Metal,
				SMALL
			)
		end
	end)
	local own = kit:within(C(where))
	-- Plastic, because behind Enum.Material.Glass the glow in it would not be drawn (RoomShell).
	out.globe =
		own:ball("Globe", 0.86, C(), rgb(255, 196, 120), M.SmoothPlastic, { clear = 0.55, shadow = false })
	-- Two glows, one in the other: bright in the middle, and a warm fill that ends where the glass does.
	out.glows = {}
	for index, across in { 0.36, 0.78 } do
		local glow =
			own:ball("Glow", across, C(), rgb(255, 214, 150), M.Neon, { clear = 0.5, shadow = false })
		table.insert(out.glows, { part = glow, clear = if index == 1 then 0.35 else 0.66 })
	end
	-- The wire: one line folded to and fro, seen when nothing else of it is lit any more.
	out.wire = {}
	local bends = if phone then 4 else 6
	local last = V(-0.11, 0.09, 0)
	for index = 1, bends do
		local side = if index % 2 == 0 then -1 else 1
		local bend = V(side * (0.11 - index * 0.004), 0.09 - index * 0.16 / bends, side * 0.03)
		table.insert(out.wire, own:run("Wire", last, bend, 0.022, rgb(255, 240, 210), M.Neon, SMALL))
		last = bend
	end
	for _, side in { -1, 1 } do
		own:run(
			"Wire Post",
			V(side * 0.05, 0.42, 0),
			V(side * 0.1, if side < 0 then 0.09 else -0.07, 0),
			0.016,
			rgb(70, 58, 50),
			M.Metal,
			SMALL
		)
	end
end

-- ── on the walls ────────────────────────────────────────────────────────────

local function framed(kit, name: string, at: CFrame, wide: number, high: number, wood: Color3, draw)
	kit:thing(name, at, function(own)
		own:box("Picture Frame", V(wide + 0.26, high + 0.26, 0.09), C(0, 0, 0.05), wood, M.Wood)
		local sheet = own:box(
			"Picture",
			V(wide, high, 0.03),
			C(0, 0, 0.1) * A(0, math.pi, 0),
			CREAM,
			M.SmoothPlastic,
			SMALL
		)
		own:drawing(sheet, Enum.NormalId.Front, 60, function(gui, brush)
			-- The mount round it is the sheet's own cream: the picture is on a smaller canvas in the middle.
			local mount = Instance.new("Frame")
			mount.BackgroundTransparency = 1
			mount.ClipsDescendants = true
			mount.Position, mount.Size = UDim2.fromScale(0.1, 0.1), UDim2.fromScale(0.8, 0.8)
			mount.Parent = gui
			draw(function(...)
				brush(...).Parent = mount
			end)
		end)
	end)
end

local function hills(brush)
	brush(0, 0, 100, 100, rgb(226, 176, 112))
	brush(56, 18, 17, 26, rgb(246, 226, 170), 0, 0.5)
	brush(-30, 44, 90, 90, rgb(116, 116, 92), 0, 0.5)
	brush(30, 56, 110, 90, rgb(84, 94, 72), 0, 0.5)
	brush(-10, 78, 130, 40, rgb(58, 68, 54), -3)
end
local function boat(brush)
	brush(0, 0, 100, 100, rgb(158, 180, 184))
	brush(0, 62, 100, 40, rgb(64, 96, 112))
	brush(28, 60, 44, 10, rgb(122, 60, 42), 0, 0.4)
	brush(48, 18, 3, 44, rgb(70, 48, 34))
	brush(52, 24, 20, 30, CREAM, 8)
	brush(10, 74, 30, 2, rgb(168, 190, 196))
	brush(56, 84, 34, 2, rgb(168, 190, 196))
end
-- People at the lake, a summer ago: round heads and colored shirts.
local function family(brush)
	brush(0, 0, 100, 100, rgb(140, 176, 186))
	brush(0, 58, 100, 44, rgb(98, 124, 76))
	for index, tone in { rgb(150, 104, 74), rgb(212, 168, 134), rgb(112, 76, 54), rgb(232, 192, 160) } do
		local tall = if index == 3 then 10 else 0
		brush(index * 21 - 13, 28 + tall, 16, 13, tone, 0, 0.5)
		brush(
			index * 21 - 16,
			41 + tall,
			21,
			66,
			({ RED, MUSTARD, rgb(62, 92, 96), rgb(74, 92, 124) })[index],
			0,
			0.2
		)
	end
end
local function dog(brush)
	brush(0, 0, 100, 100, rgb(196, 186, 160))
	brush(22, 38, 56, 70, rgb(134, 92, 58), 0, 0.4)
	brush(28, 16, 44, 46, rgb(150, 104, 66), 0, 0.5)
	brush(18, 18, 14, 36, rgb(92, 60, 40), 14, 0.5)
	brush(68, 18, 14, 36, rgb(92, 60, 40), -14, 0.5)
	brush(37, 34, 7, 7, INK, 0, 0.5)
	brush(56, 34, 7, 7, INK, 0, 0.5)
	brush(44, 46, 12, 9, INK, 0, 0.5)
end
-- The county, with a pin in it where they live.
local function map(brush)
	brush(0, 0, 100, 100, rgb(206, 196, 158))
	brush(-20, 60, 90, 70, rgb(140, 170, 176), 24)
	brush(20, 8, 40, 34, rgb(150, 164, 110), 12, 0.4)
	brush(-4, 46, 110, 2.5, rgb(150, 74, 56), -14)
	brush(54, -10, 2.5, 120, rgb(150, 74, 56), 8)
	brush(20, 24, 90, 1.5, rgb(120, 110, 90), 20)
	brush(51, 36, 9, 9, RED, 0, 0.5)
end

local function clock(kit, at: CFrame, out)
	kit:thing("Clock", at, function(own)
		own:rod("Clock", 0.16, 1.76, C(0, 0, 0.08) * FLAT, WOOD_DARK, M.Wood)
		own:rod("Clock", 0.06, 1.5, C(0, 0, 0.17) * FLAT, rgb(238, 230, 208), M.SmoothPlastic, SMALL)
		for quarter = 0, 3 do
			own:box(
				"Clock Mark",
				V(0.07, 0.17, 0.02),
				A(0, 0, -quarter / 4 * math.pi * 2) * C(0, 0.6, 0.2),
				INK,
				M.SmoothPlastic,
				SMALL
			)
		end
	end)
	local own = kit:within(at)
	out.hands = {
		at = own.at * C(0, 0, 0.22),
		hour = own:box("Clock Hand", V(0.075, 0.42, 0.02), C(0, 0, 0.22), INK, M.SmoothPlastic, SMALL),
		minute = own:box("Clock Hand", V(0.05, 0.6, 0.02), C(0, 0, 0.235), INK, M.SmoothPlastic, SMALL),
		second = own:box("Clock Hand", V(0.022, 0.62, 0.02), C(0, 0, 0.25), RED, M.SmoothPlastic, SMALL),
	}
end

local function calendar(kit, at: CFrame, phone: boolean)
	kit:thing("Calendar", at, function(own)
		local sheet = own:box(
			"Calendar",
			V(1.15, 1.6, 0.05),
			C(0, 0, 0.03) * A(0, math.pi, 0),
			rgb(240, 234, 218),
			M.SmoothPlastic,
			SMALL
		)
		own:ball("Pin", 0.08, C(0, 0.8, 0.07), RED, M.SmoothPlastic, SMALL)
		own:drawing(sheet, Enum.NormalId.Front, 90, function(gui, brush)
			brush(0, 0, 100, 40, rgb(74, 104, 122))
			brush(-10, 24, 70, 40, rgb(226, 232, 236), 0, 0.5)
			brush(40, 26, 80, 40, rgb(206, 216, 224), 0, 0.5)
			brush(26, 14, 9, 22, rgb(52, 78, 60), 0, 0.3)
			brush(64, 10, 11, 28, rgb(52, 78, 60), 0, 0.3)
			brush(0, 40, 100, 60, rgb(240, 234, 218))
			own.words(gui, "DECEMBER", 8, 41, 84, 13, RED)
			if phone then
				return
			end
			-- The days gone by are crossed out. The one that is on has a color.
			for day = 1, 28 do
				local x, y = 7 + (day - 1) % 7 * 12.5, 57 + math.floor((day - 1) / 7) * 10.4
				brush(x, y, 10, 8, if day == 19 then rgb(232, 170, 70) else rgb(222, 214, 194))
				if day < 19 then
					brush(x + 1, y + 3.4, 8, 1, rgb(168, 60, 48), 38)
				end
			end
		end)
	end)
end

--[[ A bookcase against the TV's wall: books that lean, a box of odds and ends, a globe, and on top the cup. ]]
local function shelf(kit, at: CFrame, phone: boolean)
	kit:thing("Shelf", at, function(own)
		local WIDE, TALL, DEEP = 3.1, 5.8, 1.3
		for _, x in { -1, 1 } do
			own:box("Bookcase", V(0.14, TALL, DEEP), C(x * WIDE / 2, TALL / 2, DEEP / 2), WOOD, M.Wood)
		end
		own:box("Bookcase", V(WIDE, TALL, 0.08), C(0, TALL / 2, 0.06), WOOD_DARK, M.Wood, SMALL)
		for index = 0, 4 do
			own:box(
				"Bookcase",
				V(WIDE + (if index == 4 then 0.34 else 0), 0.13, DEEP + (if index == 4 then 0.12 else -0.02)),
				C(0, 0.2 + index * 1.38, DEEP / 2),
				WOOD,
				M.Wood
			)
		end
		local colors = {
			rgb(120, 44, 38),
			rgb(44, 72, 96),
			rgb(196, 176, 134),
			rgb(58, 88, 62),
			rgb(170, 112, 48),
			rgb(70, 52, 84),
			rgb(206, 196, 172),
			rgb(36, 44, 58),
		}
		local random = Random.new(21)
		for level = 1, 3 do
			local x = -WIDE / 2 + 0.16
			local y = 0.27 + (level - 1) * 1.38
			local stop = ({ 0.62, 1.2, 0.35 })[level]
			while x < stop do
				local thick = random:NextNumber(0.24, 0.44) * (if phone then 1.7 else 1)
				local tall = random:NextNumber(0.78, 1.1)
				own:box(
					"Book",
					V(thick - 0.02, tall, random:NextNumber(0.72, 0.9)),
					C(x + thick / 2, y + tall / 2, 0.68),
					colors[random:NextInteger(1, #colors)],
					M.Fabric,
					SMALL
				)
				x += thick
			end
			if not phone and level ~= 2 then
				-- The last one has fallen against the row.
				own:box(
					"Book",
					V(0.2, 0.95, 0.8),
					C(x + 0.2, y + 0.46, 0.68) * A(0, 0, 0.24),
					colors[(level * 3) % #colors + 1],
					M.Fabric,
					SMALL
				)
			end
		end
		own:box("Shoe Box", V(1.6, 0.7, 0.86), C(-0.5, 4.76, 0.66), rgb(96, 112, 122), M.Cardboard, SMALL)
		if not phone then
			own:box(
				"Shoe Box",
				V(1.68, 0.16, 0.92),
				C(-0.5, 5.06, 0.66),
				rgb(122, 138, 146),
				M.Cardboard,
				SMALL
			)
			own:post("Globe Foot", 0.3, 0.4, C(0.92, 4.5, 0.66), WOOD_DARK, M.Wood, SMALL)
			own:ball("World", 0.72, C(0.92, 4.96, 0.66), rgb(74, 120, 142), M.SmoothPlastic, SMALL)
			own:egg(
				"World",
				V(0.4, 0.34, 0.2),
				C(1, 5.04, 0.95) * A(0, 0.2, 0.3),
				rgb(150, 154, 92),
				M.SmoothPlastic,
				SMALL
			)
		end
		-- The cup: first place in something, a long time ago.
		local cup = own:within(C(0.72, TALL - 0.01, 0.62))
		local GOLD = rgb(214, 168, 74)
		cup:box("Cup Foot", V(0.56, 0.24, 0.56), C(0, 0.12, 0), INK, M.SmoothPlastic, SMALL)
		cup:post("Cup", 0.26, 0.14, C(0, 0.36, 0), BRASS, M.Metal, SMALL)
		cup:egg("Cup", V(0.56, 0.62, 0.56), C(0, 0.72, 0), GOLD, M.Metal, { shine = 0.1 })
		cup:post("Cup", 0.24, 0.6, C(0, 0.9, 0), GOLD, M.Metal, { shine = 0.1, shadow = false })
		for _, side in { -1, 1 } do
			cup:rod("Cup Ear", 0.06, 0.42, C(side * 0.3, 0.8, 0) * FLAT, BRASS, M.Metal, SMALL)
		end
		own:ball("Basketball", 0.94, C(-0.85, TALL + 0.52, 0.66), rgb(196, 98, 44), M.Rubber, SMALL)
	end)
end

-- ── the lamp by the armchair ────────────────────────────────────────────────

local function lamp(kit, at: CFrame, phone: boolean, out)
	kit:thing("TableLamp", at, function(own)
		own:post("Side Table", 0.12, 2, C(0, 2.12, 0), WOOD, M.Wood)
		own:post("Side Table", 1.95, 0.24, C(0, 1.08, 0), WOOD_DARK, M.Wood)
		own:post("Side Table", 0.12, 1.1, C(0, 0.1, 0), WOOD_DARK, M.Wood)
		own:egg(
			"Lamp",
			V(0.72, 0.82, 0.72),
			C(-0.1, 2.62, -0.1),
			rgb(62, 92, 96),
			M.SmoothPlastic,
			{ shine = 0.05 }
		)
		own:post("Lamp", 0.4, 0.12, C(-0.1, 3.16, -0.1), BRASS, M.Metal, SMALL)
		if not phone then
			-- A book with a pair of glasses on it, and tea gone cold.
			own:box(
				"Book",
				V(0.6, 0.14, 0.8),
				C(0.5, 2.25, 0.34) * A(0, 0.5, 0),
				rgb(44, 72, 96),
				M.Fabric,
				SMALL
			)
			own:box(
				"Glasses",
				V(0.44, 0.04, 0.16),
				C(0.5, 2.35, 0.34) * A(0, 0.2, 0),
				INK,
				M.SmoothPlastic,
				SMALL
			)
			own:post("Mug", 0.4, 0.34, C(0.5, 2.38, -0.42), RED, M.SmoothPlastic, SMALL)
		end
	end)
	-- A shade in three rings, each narrower than the one under it.
	local own = kit:within(at)
	local shade = kit:glow("LampShade", rgb(236, 190, 122))
	out.shade = shade or {}
	for index = 0, if shade then -1 else 2 do
		table.insert(
			out.shade,
			own:post(
				"Lamp Shade",
				0.36,
				1.36 - index * 0.2,
				C(-0.1, 3.42 + index * 0.35, -0.1),
				rgb(236, 190, 122),
				M.Neon,
				{ shadow = false, clear = 0.12 }
			)
		)
	end
	-- What the lamp's light hangs on, and all that is seen of it is the rim of a shade that has none of its own.
	out.lampAt = own:post(
		"Lamp Rim",
		0.04,
		0.7,
		C(-0.1, 4.31, -0.1),
		rgb(120, 86, 50),
		M.Fabric,
		{ shadow = false, clear = if shade then 1 else 0 }
	)
end

-- ── by the door ─────────────────────────────────────────────────────────────

local function coat(own, color: Color3, dark: Color3, long: number)
	own:egg("Coat", V(1.15, 0.7, 0.55), C(0, -0.35, 0.1), color, M.Fabric)
	own:box("Coat", V(0.98, long, 0.4), C(0, -0.4 - long / 2, 0.08), color, M.Fabric)
	own:rod("Coat Hem", 0.98, 0.42, C(0, -0.4 - long, 0.08), color, M.Fabric, SMALL)
	for _, side in { -1, 1 } do
		own:run(
			"Sleeve",
			V(side * 0.46, -0.42, 0.16),
			V(side * 0.6, -long * 0.86, 0.22),
			0.36,
			dark,
			M.Fabric
		)
	end
	own:box("Coat Front", V(0.05, long + 0.1, 0.02), C(0, -0.45 - long / 2, 0.29), dark, M.Fabric, SMALL)
end

local function hall(kit, phone: boolean)
	-- The hooks are on the kitchen's wall, just round the corner from the door.
	local at = C(13, 0, -7) * A(0, -math.pi / 2, 0)
	kit:thing("CoatRack", at, function(own)
		own:box("Hook Board", V(3.9, 0.5, 0.12), C(0, 6, 0.06), WOOD_PALE, M.Wood)
		for index = -1, 1 do
			own:rod("Hook", 0.4, 0.12, C(index * 1.3, 5.95, 0.26) * FLAT, BRASS, M.Metal, SMALL)
		end
	end)
	kit:thing("CoatA", at * C(-1.3, 5.9, 0.28), function(own)
		coat(own, rgb(196, 148, 44), rgb(168, 124, 36), 2.6) -- a yellow raincoat
	end)
	kit:thing("CoatB", at * C(0.05, 5.9, 0.28), function(own)
		coat(own, rgb(52, 62, 78), rgb(42, 50, 64), 2.1)
	end)
	kit:thing("CoatC", at * C(1.3, 5.9, 0.3), function(own)
		-- A scarf, where a third coat will not go.
		own:run("Scarf", V(-0.08, 0.02, 0), V(-0.18, -2, 0), 0.3, RED, M.Fabric, SMALL)
		own:run("Scarf", V(0.08, 0.02, 0), V(0.22, -1.6, 0), 0.3, RED, M.Fabric, SMALL)
		own:ball("Scarf", 0.36, C(0, 0.06, 0), RED, M.Fabric, SMALL)
	end)
	kit:thing("Boots", at, function(own)
		own:box("Boot Tray", V(3, 0.08, 1.3), C(-0.7, 0.05, 0.85), INK, M.Rubber, SMALL)
		for index, x in if phone then { -1.35 } else { -1.45, -0.92, 0.1 } do
			local color = if index == 3 then rgb(84, 56, 38) else rgb(196, 152, 44)
			local boot = own:within(C(x, 0.06, 0.82) * A(0, math.pi + (index - 2) * 0.12, 0))
			boot:post("Boot", 1, 0.42, C(0, 0.62, 0.14), color, M.Rubber, SMALL)
			boot:egg("Boot", V(0.44, 0.4, 0.92), C(0, 0.24, -0.1), color, M.Rubber, SMALL)
			boot:box("Boot Sole", V(0.42, 0.08, 0.86), C(0, 0.05, -0.08), INK, M.Rubber, SMALL)
		end
	end)
	-- In the corner behind the door: an umbrella and a baseball bat.
	kit:thing("UmbrellaStand", C(12.1, 0, -10.1), function(stand)
		stand:post("Stand", 1.7, 0.86, C(0, 0.87, 0), rgb(74, 82, 84), M.Metal)
		stand:post("Stand", 0.1, 0.94, C(0, 1.72, 0), BRASS, M.Metal, SMALL)
		stand:post("Stand Hole", 0.02, 0.8, C(0, 1.775, 0), rgb(12, 12, 14), M.SmoothPlastic, SMALL)
		local bat = stand:within(C(0.12, 1.75, 0.1) * A(0.1, 0, -0.12))
		bat:post("Bat", 1.1, 0.2, C(0, 0.35, 0), WOOD_PALE, M.Wood)
		bat:post("Bat", 0.9, 0.13, C(0, 1.3, 0), WOOD_PALE, M.Wood)
		bat:post("Bat Grip", 0.62, 0.15, C(0, 1.6, 0), INK, M.Fabric, SMALL)
		bat:ball("Bat", 0.22, C(0, 1.96, 0), WOOD_PALE, M.Wood, SMALL)
		local umbrella = stand:within(C(-0.2, 1.7, -0.06) * A(-0.06, 0, 0.13))
		umbrella:post("Umbrella", 1.1, 0.26, C(0, 0.4, 0), rgb(44, 58, 96), M.Fabric)
		umbrella:post("Umbrella", 0.5, 0.07, C(0, 1.15, 0), INK, M.Metal, SMALL)
		umbrella:run("Umbrella", V(-0.05, 1.42, 0), V(0.3, 1.42, 0), 0.12, WOOD_DARK, M.Wood, SMALL)
	end)
end

-- ── the kitchen ─────────────────────────────────────────────────────────────

local function kitchen(kit, phone: boolean, out)
	-- x 14 to 21.6, z 0.6 to 11: its own walls, a tiled floor and one small light.
	local WALL = rgb(196, 178, 134)
	kit:box("Kitchen Floor", V(8.6, 1, 11.4), C(17.9, -0.49, 5.8), rgb(206, 200, 184), M.CeramicTiles)
	kit:box("Kitchen Ceiling", V(9, 1, 12), C(18, 10.5, 5.8), rgb(206, 196, 178), M.Plaster)
	kit:box("Kitchen Wall", V(9, 10, 1), C(18, 5, 11.5), WALL, M.Plaster)
	kit:box("Kitchen Wall", V(1, 10, 11.6), C(22, 5, 5.8), WALL, M.Plaster)
	kit:box("Kitchen Wall", V(9, 10, 1), C(18, 5, 0.1), WALL, M.Plaster)

	-- The fridge, what the family thinks worth keeping stuck all over it.
	local WHITE = rgb(224, 220, 206)
	kit:thing("Fridge", C(15.75, 0, 9.85) * A(0, math.pi, 0), function(fridge)
		fridge:box("Fridge", V(2.7, 6.3, 2.1), C(0, 3.25, 0), WHITE, M.SmoothPlastic)
		fridge:box("Fridge Door", V(2.66, 1.9, 0.16), C(0, 5.42, 1.12), WHITE, M.SmoothPlastic, SMALL)
		fridge:box("Fridge Door", V(2.66, 4.1, 0.16), C(0, 2.34, 1.12), WHITE, M.SmoothPlastic, SMALL)
		for _, row in { { 4.98, 0.7 }, { 3.6, 1.1 } } do
			fridge:box(
				"Fridge Handle",
				V(0.1, row[2], 0.14),
				C(-1.1, row[1], 1.28),
				rgb(150, 152, 156),
				M.Metal,
				SMALL
			)
		end
		local house = fridge:box(
			"Drawing",
			V(0.86, 0.68, 0.02),
			C(0.3, 3.5, 1.21) * A(0, 0, 0.06) * A(0, math.pi, 0),
			rgb(246, 242, 230),
			M.SmoothPlastic,
			SMALL
		)
		fridge:drawing(house, Enum.NormalId.Front, 80, function(_, brush)
			brush(34, 24, 32, 32, rgb(96, 70, 58), 45)
			brush(28, 46, 44, 44, rgb(206, 96, 70))
			brush(44, 64, 12, 26, rgb(70, 92, 140))
			brush(76, 8, 16, 20, rgb(240, 190, 60), 0, 0.5)
			brush(0, 90, 100, 10, rgb(96, 156, 80))
		end)
		if phone then
			return
		end
		local people = fridge:box(
			"Drawing",
			V(0.62, 0.82, 0.02),
			C(-0.45, 2.5, 1.21) * A(0, 0, -0.08) * A(0, math.pi, 0),
			rgb(250, 236, 196),
			M.SmoothPlastic,
			SMALL
		)
		fridge:drawing(people, Enum.NormalId.Front, 80, function(_, brush)
			for index, color in { rgb(70, 130, 190), rgb(210, 90, 120), rgb(90, 160, 90) } do
				brush(index * 28 - 18, 30 + index * 6, 14, 12, rgb(230, 180, 140), 0, 0.5)
				brush(index * 28 - 14, 40 + index * 6, 7, 34, color)
				brush(index * 28 - 24, 48 + index * 6, 26, 4, color, 12)
			end
			brush(8, 88, 84, 4, rgb(96, 156, 80))
		end)
		fridge:box(
			"Shopping List",
			V(0.42, 0.7, 0.02),
			C(0.62, 2.4, 1.21) * A(0, 0, 0.03),
			rgb(240, 232, 150),
			M.SmoothPlastic,
			SMALL
		)
		for _, row in
			{ { 0.3, 3.82, RED }, { -0.45, 2.88, rgb(44, 92, 140) }, { 0.62, 2.72, rgb(70, 130, 74) } }
		do
			fridge:rod("Magnet", 0.05, 0.13, C(row[1], row[2], 1.24) * FLAT, row[3], M.SmoothPlastic, SMALL)
		end
	end)

	local along = C(19.35, 0, 9.95) * A(0, math.pi, 0)
	local PAINT, PANEL = rgb(92, 112, 104), rgb(108, 128, 118)
	kit:thing("Counter", along, function(counter)
		counter:box("Counter", V(4.4, 2.9, 1.9), C(0, 1.5, 0), PAINT, M.Wood)
		counter:box("Counter Top", V(4.5, 0.18, 2.1), C(0, 3.04, 0.05), WOOD_PALE, M.Wood)
		if phone then
			return
		end
		for index = -1, 1 do
			counter:box("Counter Door", V(1.24, 2.3, 0.05), C(index * 1.42, 1.5, 0.97), PANEL, M.Wood, SMALL)
		end
		counter:box("Tiles", V(4.4, 1.7, 0.06), C(0, 4, -0.98), rgb(216, 208, 186), M.CeramicTiles, SMALL)
		-- On it: a kettle and a bowl of oranges.
		counter:egg("Kettle", V(0.72, 0.66, 0.72), C(1.2, 3.44, -0.1), rgb(176, 60, 46), M.Metal, SMALL)
		counter:run("Kettle", V(1.5, 3.4, -0.1), V(1.8, 3.72, -0.1), 0.13, rgb(176, 60, 46), M.Metal, SMALL)
		counter:egg(
			"Fruit Bowl",
			V(0.95, 0.4, 0.95),
			C(-1.4, 3.3, 0),
			rgb(74, 92, 124),
			M.SmoothPlastic,
			SMALL
		)
		counter:ball("Orange", 0.36, C(-1.55, 3.52, 0.08), rgb(226, 132, 40), M.SmoothPlastic, SMALL)
		counter:ball("Orange", 0.34, C(-1.22, 3.54, 0), rgb(226, 132, 40), M.SmoothPlastic, SMALL)
	end)
	kit:thing("WallCabinets", along, function(own)
		own:box("Cupboard", V(4.4, 2.3, 1.1), C(0, 6.6, -0.5), PAINT, M.Wood)
		own:box("Cupboard Gap", V(0.05, 2.1, 0.03), C(-0.7, 6.6, 0.06), WOOD_DARK, M.Wood, SMALL)
		own:box("Cupboard Gap", V(0.05, 2.1, 0.03), C(0.7, 6.6, 0.06), WOOD_DARK, M.Wood, SMALL)
	end)
	kit:stand("KitchenLamp")
	local glow = kit:glow("KitchenGlow", rgb(255, 206, 134))
	out.kitchen = if glow
		then glow[1]
		else kit:box(
			"Kitchen Light",
			V(2.4, 0.1, 0.3),
			along * C(0.6, 5.4, -0.3),
			rgb(255, 206, 134),
			M.Neon,
			SMALL
		)
end

-- ── all of it ───────────────────────────────────────────────────────────────

function RoomThings.build(kit, options, where, out)
	local phone = options.phone
	bulb(kit, where.Bulb, phone, out)

	-- Behind the couch: a wall of frames, none of them quite level.
	local back = C(0, 0, 11) * A(0, math.pi, 0)
	framed(kit, "FrameA", back * C(0.2, 6.5, 0) * A(0, 0, 0.012), 3, 2, WOOD_DARK, hills)
	framed(kit, "FrameC", back * C(-2.85, 6.85, 0) * A(0, 0, -0.02), 1.5, 1.9, BRASS, family)
	framed(kit, "FrameD", back * C(3.1, 6.7, 0) * A(0, 0, 0.03), 1.4, 1.4, INK, dog)
	framed(kit, "FrameB", back * C(6.4, 6.3, 0) * A(0, 0, -0.01), 2.1, 1.5, WOOD, boat)
	if not phone or kit:has("FrameE") then
		framed(kit, "FrameE", back * C(-6, 6.5, 0) * A(0, 0, 0.02), 1.9, 1.4, WOOD, map)
	end

	clock(kit, C(-13, 7, 5.2) * A(0, math.pi / 2, 0), out)
	calendar(kit, C(5.1, 6.5, -11), phone)
	shelf(kit, C(-8.6, 0, -11), phone)
	lamp(kit, C(-11.5, 0, 8.2), phone, out)
	hall(kit, phone)
	kitchen(kit, phone, out)
end

return RoomThings
