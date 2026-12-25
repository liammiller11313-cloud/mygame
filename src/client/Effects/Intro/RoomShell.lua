--!nonstrict
--[[
	RoomShell — what the living room of THE LAST QUIET NIGHT is made of: floor, walls and
	ceiling, the paper and the boards on them, the window with its glass and curtains, the
	front door, and the opening to the kitchen.

	── THE FOUR WALLS ──────────────────────────────────────────────────────────
	    z = -11   the TV, and the front door at the right end of it
	    x = -13   the window, and the street behind it
	    x =  13   the kitchen's opening
	    z =  11   behind the couch
	Each has a baseboard, painted boards up to a chair rail, striped paper over that, and a
	molding under the ceiling. The stripes are real strips a hair thick, not a picture on the
	wall, so the bulb and the siren light them as they light everything else.

	── WHAT MOVES ──────────────────────────────────────────────────────────────
	Nothing here moves by itself. The door, the sash that opens, the curtain's folds and the
	drops on the glass are handed back for Room to move.
]]

local C, A, V = CFrame.new, CFrame.Angles, Vector3.new
local M = Enum.Material
local rgb = Color3.fromRGB

local TRIM = rgb(222, 208, 182)
local TRIM_DARK = rgb(196, 180, 152)
local BOARDS = rgb(206, 192, 164)
local PAPER = rgb(118, 128, 104)
local STRIPE = rgb(136, 143, 114)
local STRIPE_THIN = rgb(172, 158, 112)
local CEILING = rgb(206, 196, 178)
local FLOOR = rgb(122, 78, 46)
local BRASS = rgb(190, 146, 62)
local DOOR = rgb(120, 52, 40)
local DOOR_DARK = rgb(98, 40, 32)
local GLASS = rgb(150, 172, 190)
local CURTAIN = rgb(150, 62, 48)
local CURTAIN_DEEP = rgb(124, 48, 38)

--[[ What is seen through is plastic and never Enum.Material.Glass: behind that Roblox draws nothing that can be
     seen through itself, and out there are the rain, the fire and the light under the street lamp. ]]
local CLEAR = M.SmoothPlastic

local RAIL = 3.1 -- the chair rail's middle
local HIGH = 10

local RoomShell = {}

-- ── one wall ────────────────────────────────────────────────────────────────

--[[ A stretch of finished wall, `wide` across and from `low` to `high`, whose face is the XY plane of `at` and looks
     along +Z of it. `at` is on the floor in the middle of the stretch. `less` is how much shorter the chair rail is
     at its left and its right end, where it meets a casing: it stands out further than a mesh of one does. ]]
local function stretch(
	kit,
	at: CFrame,
	wide: number,
	low: number,
	high: number,
	phone: boolean,
	striped: boolean?,
	less: Vector2?
)
	local wall = kit:within(at)
	wall:box("Wall", V(wide, high - low, 1), C(0, (low + high) / 2, -0.5), PAPER, M.Plaster)
	if low < RAIL then
		local top = math.min(RAIL, high)
		wall:box("Boards", V(wide, top - low, 0.06), C(0, (low + top) / 2, 0.03), BOARDS, M.WoodPlanks)
		if low <= 0 then
			wall:box("Baseboard", V(wide, 0.62, 0.16), C(0, 0.31, 0.08), TRIM, M.Wood)
		end
	end
	if high > RAIL then
		if low < RAIL then
			local off = less or Vector2.zero
			wall:box(
				"Chair Rail",
				V(wide - off.X - off.Y, 0.24, 0.24),
				C((off.X - off.Y) / 2, RAIL + 0.02, 0.12),
				TRIM,
				M.Wood
			)
		end
		local from = math.max(low, RAIL + 0.1)
		local count = math.max(math.floor(wide / (if phone then 4 else 2.7) + 0.5), 1)
		local step = wide / count
		for index = 1, count do
			local x = -wide / 2 + (index - 0.5) * step
			wall:box(
				"Stripe",
				V(step * 0.46, high - from, 0.03),
				C(x, (high + from) / 2, 0.015),
				STRIPE,
				M.Plaster,
				{ shadow = false }
			)
			-- And a thin gold one, where there is wall enough for it to be seen.
			if striped and not phone and high - from > 4 then
				wall:box(
					"Stripe",
					V(0.07, high - from, 0.045),
					C(x, (high + from) / 2, 0.022),
					STRIPE_THIN,
					M.Plaster,
					{ shadow = false }
				)
			end
		end
	end
end

-- The molding goes round the whole room in four lengths, whatever is under it.
local function molding(kit, half: Vector3)
	for _, row in
		{
			{ 0, half.Z, math.pi },
			{ 0, -half.Z, 0 },
			{ -half.X, 0, math.pi / 2 },
			{ half.X, 0, -math.pi / 2 },
		}
	do
		local wall = kit:within(C(row[1], 0, row[2]) * A(0, row[3], 0))
		wall:box("Molding", V(26, 0.3, 0.26), C(0, HIGH - 0.27, 0.13), TRIM, M.Wood, { shadow = false })
		wall:box("Molding", V(26, 0.14, 0.46), C(0, HIGH - 0.07, 0.23), TRIM, M.Wood, { shadow = false })
	end
end

-- Boards round an opening `wide` and `tall`, from the floor or, with a sill, all the way round.
local function casing(kit, at: CFrame, wide: number, low: number, high: number, sill: boolean)
	local frame = kit:within(at)
	local tall = high - low
	for _, side in { -1, 1 } do
		frame:box(
			"Casing",
			V(0.42, tall, 0.2),
			C(side * (wide / 2 + 0.21), (low + high) / 2, 0.1),
			TRIM,
			M.Wood
		)
	end
	frame:box("Casing", V(wide + 1.1, 0.46, 0.24), C(0, high + 0.23, 0.12), TRIM, M.Wood)
	frame:box("Casing", V(wide + 1.4, 0.12, 0.36), C(0, high + 0.5, 0.18), TRIM, M.Wood)
	if sill then
		frame:box("Sill", V(wide + 1.2, 0.16, 1), C(0, low - 0.08, 0.2), TRIM, M.Wood)
		frame:box("Casing", V(wide + 0.8, 0.36, 0.16), C(0, low - 0.34, 0.08), TRIM_DARK, M.Wood)
	end
end

-- ── the window ──────────────────────────────────────────────────────────────

--[[ Two lights: a wide pane that stays shut, and the narrower sash by the couch that is found open at the end. In
     the window's own frame: +X along the wall toward the TV, +Z into the room, the middle of the hole at 0. ]]
local function window(kit, at: CFrame, size: Vector2, phone: boolean, out)
	local frame = kit:within(at)
	local w, h = size.X, size.Y
	local MULLION = -w / 2 + 2.8 -- between the sash and the pane
	local left, right = MULLION + 0.13, w / 2 - 0.2
	local paneWide, paneAt = right - left, (left + right) / 2
	kit:thing("WindowFrame", at, function(own)
		-- The frame, in the thickness of the wall.
		own:box("Window Frame", V(w, 0.22, 1), C(0, h / 2 - 0.11, -0.5), TRIM, M.Wood)
		own:box("Window Frame", V(w, 0.2, 1), C(0, -h / 2 + 0.1, -0.5), TRIM, M.Wood)
		for _, x in { -w / 2 + 0.1, w / 2 - 0.1 } do
			own:box("Window Frame", V(0.2, h, 1), C(x, 0, -0.5), TRIM, M.Wood)
		end
		own:box("Mullion", V(0.26, h, 0.36), C(MULLION, 0, -0.55), TRIM, M.Wood)
		own:box("Transom", V(paneWide, 0.12, 0.2), C(paneAt, 1.35, -0.55), TRIM, M.Wood)
		casing(own, C(0, -h / 2, 0), w, 0, h, true)
	end)
	local pane = frame:box(
		"Pane",
		V(paneWide, h - 0.4, 0.05),
		C(paneAt, 0, -0.55),
		GLASS,
		CLEAR,
		{ clear = 0.86, shine = 0.04, shadow = false }
	)

	-- The sash, hung on the outer side of it, so that its open edge is by the mullion.
	local sashWide = MULLION - 0.13 - (-w / 2 + 0.2)
	local hinge = C(-w / 2 + 0.2, 0, -0.55)
	local sashModel = kit:thing("WindowSash", at * hinge, function(sash)
		for _, y in { h / 2 - 0.33, -h / 2 + 0.31 } do
			sash:box("Sash", V(sashWide, 0.22, 0.16), C(sashWide / 2, y, 0), TRIM, M.Wood)
		end
		for _, x in { 0.1, sashWide - 0.1 } do
			sash:box("Sash", V(0.2, h - 0.42, 0.16), C(x, 0, 0), TRIM, M.Wood)
		end
		sash:box("Sash Bar", V(sashWide, 0.1, 0.12), C(sashWide / 2, 1.35, 0), TRIM, M.Wood)
		sash:box(
			"Latch",
			V(0.1, 0.42, 0.14),
			C(sashWide - 0.1, -0.4, 0.13),
			BRASS,
			M.Metal,
			{ shadow = false }
		)
	end)
	frame:within(hinge, sashModel):box(
		"Sash Pane",
		V(sashWide - 0.3, h - 0.7, 0.05),
		C(sashWide / 2, 0, 0),
		GLASS,
		CLEAR,
		{ clear = 0.86, shine = 0.04, shadow = false }
	)
	out.sash = { model = sashModel, at = kit.at * at * hinge }
	out.pane = { pane }

	-- Rain on the glass: beads that sit, and beads that run.
	out.drops = {}
	local random = Random.new(9)
	for _ = 1, if phone then 4 else 10 do
		local across = random:NextNumber(0.03, 0.06)
		frame:egg(
			"Bead",
			V(across, across * 1.5, 0.04),
			C(
				random:NextNumber(-w / 2 + 0.4, w / 2 - 0.3),
				random:NextNumber(-h / 2 + 0.4, h / 2 - 0.4),
				-0.58
			),
			rgb(196, 212, 226),
			CLEAR,
			{ clear = 0.6, shadow = false }
		)
	end
	for index = 1, if phone then 4 else 8 do
		local x = left + 0.15 + (paneWide - 0.3) * ((index * 0.618) % 1)
		local drop = frame:egg(
			"Drop",
			V(0.035, 0.24, 0.03),
			C(x, 0, -0.59),
			rgb(206, 220, 232),
			CLEAR,
			{ clear = 0.55, shadow = false }
		)
		table.insert(out.drops, {
			part = drop,
			at = kit.at * at * C(x, 0, -0.59),
			from = h / 2 - 0.3,
			to = -h / 2 + 0.3,
			seconds = random:NextNumber(2.2, 5),
			ahead = random:NextNumber(0, 5),
		})
	end

	-- The rod and the curtains: folds of cloth, one round one beside the other.
	local ROD = h / 2 + 0.72
	-- (The left one of the meshes brings the rod.)
	local rod = not kit:has("CurtainL")
	if rod then
		frame:rod("Curtain Rod", w + 3.4, 0.14, C(0, ROD, 0.62), BRASS, M.Metal)
	end
	for _, side in if rod then { -1, 1 } else {} do
		frame:ball(
			"Curtain Rod",
			0.3,
			C(side * (w / 2 + 1.75), ROD, 0.62),
			BRASS,
			M.Metal,
			{ shadow = false }
		)
	end
	out.folds = {}
	local FOLDS = if phone then 4 else 6
	local LONG = ROD + 3.9
	out.curtains = {}
	for _, side in { -1, 1 } do
		local name = if side < 0 then "CurtainL" else "CurtainR"
		local still = kit:stand(name)
		if still and kit:has(name .. "Blown") then
			-- The same once more as the wind has it, for when the window is open: it swings round the rod.
			local blown = Instance.new("Model")
			blown.Name = name .. "Blown"
			blown.Parent = kit.parent
			kit:stand(name .. "Blown", blown)
			table.insert(
				out.curtains,
				{ model = blown, still = still, at = kit.at * at * C(0, ROD, 0.62) * A(0, -math.pi / 2, 0) }
			)
		end
		for index = 1, if still then 0 else FOLDS do
			local step = 2.1 / FOLDS
			local x = side * (w / 2 - 0.45 + (index - 0.5) * step)
			local deep = 0.62 + (if index % 2 == 0 then 0.1 else -0.08)
			local fold = frame:post(
				"Curtain",
				LONG,
				step * 1.36,
				C(x, ROD - LONG / 2, deep),
				if index % 2 == 0 then CURTAIN_DEEP else CURTAIN,
				M.Fabric
			)
			-- The one by the open sash is what the wind gets into.
			if side < 0 then
				table.insert(out.folds, {
					part = fold,
					top = kit.at * at * C(x, ROD, deep),
					long = LONG,
					near = 1 - (index - 1) / FOLDS,
				})
			end
		end
	end

	-- What stands on the sill.
	kit:thing("Plant", at * C(2.5, -h / 2, 0.24), function(pot)
		pot:post("Plant Pot", 0.46, 0.56, C(0, 0.23, 0), rgb(168, 88, 54), M.Concrete)
		pot:post("Plant Pot", 0.12, 0.66, C(0, 0.46, 0), rgb(178, 96, 60), M.Concrete)
		for index = 1, if phone then 4 else 7 do
			local turn = index * 2.4
			local lean = 0.35 + (index % 3) * 0.28
			pot:egg(
				"Leaf",
				V(0.2, 0.95 - lean * 0.25, 0.07),
				C(0, 0.5, 0) * A(0, turn, 0) * A(lean, 0, 0) * C(0, 0.42, 0),
				if index % 2 == 0 then rgb(72, 104, 52) else rgb(92, 126, 62),
				M.SmoothPlastic,
				{ shadow = false }
			)
		end
	end)
end

--[[ Where the hand landed: lines running out from one point of the pane, clear until they are wanted. ]]
local function crack(kit, at: CFrame, phone: boolean): { BasePart }
	local lines = {}
	local random = Random.new(4)
	local star = kit:within(at)
	local turns = {}
	local rays = if phone then 6 else 8
	for index = 1, rays do
		local turn = index / rays * math.pi * 2 + random:NextNumber(-0.18, 0.18)
		turns[index] = A(0, 0, turn)
		local long = random:NextNumber(0.6, 1.5)
		local first = star:box(
			"Crack",
			V(long, 0.016, 0.012),
			C(0, 0, 0) * A(0, 0, turn) * C(long / 2, 0, 0),
			rgb(214, 226, 236),
			CLEAR,
			{ clear = 1, shadow = false }
		)
		table.insert(lines, first)
		-- It goes on at another angle. (Hairs: as thick as a finger they are a spider's web.)
		local on = random:NextNumber(0.4, 0.9)
		table.insert(
			lines,
			star:box(
				"Crack",
				V(on, 0.011, 0.012),
				A(0, 0, turn) * C(long, 0, 0) * A(0, 0, random:NextNumber(-0.7, 0.7)) * C(on / 2, 0, 0),
				rgb(196, 210, 222),
				CLEAR,
				{ clear = 1, shadow = false }
			)
		)
	end
	-- And what holds them together: a short line from one ray to the next, here and there.
	for index = 1, if phone then 0 else rays do
		if index % 4 ~= 0 then
			local from = turns[index] * V(random:NextNumber(0.34, 0.6), 0, 0)
			local to = turns[index % rays + 1] * V(random:NextNumber(0.34, 0.6), 0, 0)
			local way = to - from
			table.insert(
				lines,
				star:box(
					"Crack",
					V(way.Magnitude, 0.01, 0.012),
					C((from + to) / 2) * A(0, 0, math.atan2(way.Y, way.X)),
					rgb(204, 218, 230),
					CLEAR,
					{ clear = 1, shadow = false }
				)
			)
		end
	end
	return lines
end

-- ── the front door ──────────────────────────────────────────────────────────

local DOOR_WIDE, DOOR_TALL = 3.6, 7.9

--[[ Hinged on its right side as one stands in the room, so that it swings in and clear of the hooks. Its own frame:
     the hinge at 0 on the floor, the leaf along -X, +Z into the room. ]]
local function door(kit, at: CFrame, phone: boolean, out)
	local hinge = at * C(DOOR_WIDE / 2, 0, -0.32)
	local model = kit:thing("FrontDoor", hinge, function(leaf)
		local mid = -DOOR_WIDE / 2
		leaf:box("Door", V(DOOR_WIDE - 0.08, DOOR_TALL - 0.06, 0.24), C(mid, DOOR_TALL / 2, 0), DOOR, M.Wood)
		-- Six panels: a groove round each, and the panel standing in it.
		for _, x in { -0.8, 0.8 } do
			for _, row in { { 1.45, 1.9 }, { 4.05, 2.3 }, { 6.6, 1.5 } } do
				if not phone then
					leaf:box(
						"Door Panel",
						V(1.24, row[2], 0.03),
						C(mid + x, row[1], 0.125),
						DOOR_DARK,
						M.Wood,
						{ shadow = false }
					)
				end
				leaf:box(
					"Door Panel",
					V(0.98, row[2] - 0.28, 0.07),
					C(mid + x, row[1], 0.14),
					DOOR,
					M.Wood,
					{ shadow = false }
				)
			end
		end
		local edge = -DOOR_WIDE + 0.36
		leaf:rod(
			"Knob Plate",
			0.06,
			0.44,
			C(edge, 3.35, 0.15) * A(0, math.pi / 2, 0),
			BRASS,
			M.Metal,
			{ shadow = false }
		)
		leaf:rod(
			"Knob",
			0.26,
			0.14,
			C(edge, 3.35, 0.26) * A(0, math.pi / 2, 0),
			BRASS,
			M.Metal,
			{ shadow = false }
		)
		leaf:ball("Knob", 0.36, C(edge, 3.35, 0.44), BRASS, M.Metal)
		leaf:rod(
			"Deadbolt",
			0.1,
			0.36,
			C(edge, 4.15, 0.16) * A(0, math.pi / 2, 0),
			BRASS,
			M.Metal,
			{ shadow = false }
		)
		leaf:box("Deadbolt", V(0.3, 0.09, 0.12), C(edge, 4.15, 0.25), BRASS, M.Metal, { shadow = false })
		leaf:rod(
			"Peephole",
			0.06,
			0.15,
			C(mid, 5.35, 0.14) * A(0, math.pi / 2, 0),
			BRASS,
			M.Metal,
			{ shadow = false }
		)
		leaf:box(
			"Chain Track",
			V(0.74, 0.18, 0.08),
			C(edge + 0.3, 4.95, 0.16),
			BRASS,
			M.Metal,
			{ shadow = false }
		)
	end)
	out.door = { model = model, at = kit.at * hinge }

	-- The chain hangs between the leaf and the frame, link by link. Room moves it with the pounding.
	out.chain = {}
	local from, to = C(-DOOR_WIDE / 2 + 0.62, 4.95, -0.08), C(-DOOR_WIDE / 2 - 0.3, 5, 0.24)
	local links = if phone then 4 else 6
	local function hangs(along: number): Vector3
		return from.Position:Lerp(to.Position, along) - V(0, math.sin(along * math.pi) * 0.3, 0)
	end
	for index = 1, links do
		-- Each lies along the line it hangs in, and is turned a quarter against the one before.
		local one, next_ = hangs((index - 1) / links), hangs(index / links)
		local place = at
			* CFrame.lookAt((one + next_) / 2, next_)
			* A(0, math.pi / 2, 0)
			* A(index % 2 * math.pi / 2, 0, 0)
		local mesh = kit:stand("ChainLink")
		local link = if mesh
			then mesh[1].part
			else kit:box(
				"Chain",
				V((next_ - one).Magnitude + 0.03, 0.1, 0.035),
				place,
				BRASS,
				M.Metal,
				{ shadow = false }
			)
		link.CFrame = kit.at * place
		table.insert(out.chain, { part = link, at = kit.at * place, along = (index - 0.5) / links })
	end

	-- The mat, the threshold and the hole's own sides.
	kit:thing("DoorMat", at * C(0, 0, 1.35), function(own)
		local mat = own:box("Door Mat", V(3.4, 0.1, 1.9), C(0, 0.05, 0), rgb(124, 96, 62), M.Fabric)
		if not phone then
			own:drawing(mat, Enum.NormalId.Top, 40, function(gui, brush)
				brush(5, 8, 90, 84, rgb(146, 116, 78))
				own.words(gui, "WIPE YOUR PAWS", 8, 30, 84, 40, rgb(58, 42, 28), Enum.Font.SpecialElite)
			end)
		end
	end)
	if kit:has("DoorCasing") then
		return
	end
	kit:box(
		"Chain Plate",
		V(0.2, 0.4, 0.08),
		at * C(-DOOR_WIDE / 2 - 0.3, 5, 0.22),
		BRASS,
		M.Metal,
		{ shadow = false }
	)
	kit:box("Threshold", V(DOOR_WIDE, 0.1, 1.1), at * C(0, 0.05, -0.5), rgb(120, 104, 84), M.Metal)
	for _, side in { -1, 1 } do
		kit:box(
			"Jamb",
			V(0.12, DOOR_TALL, 1),
			at * C(side * (DOOR_WIDE / 2 + 0.03), DOOR_TALL / 2, -0.52),
			TRIM,
			M.Wood
		)
	end
	kit:box("Jamb", V(DOOR_WIDE + 0.2, 0.12, 1), at * C(0, DOOR_TALL + 0.06, -0.5), TRIM, M.Wood)
end

-- ── all of it ───────────────────────────────────────────────────────────────

--[[ `out` is given what moves: door, chain, sash, drops, folds or curtains, cracks. ]]
function RoomShell.build(kit, options, where, out)
	local phone = options.phone
	local half = where.Inside / 2
	kit:box("Floor", V(27.6, 1, 23.6), C(0, -0.5, 0), FLOOR, M.WoodPlanks)
	kit:box("Ceiling", V(28, 1, 24), C(0, HIGH + 0.5, 0), CEILING, M.Plaster)

	molding(kit, half)
	-- How wide a casing is that is there as a mesh.
	local function cased(name: string): number
		return if kit:has(name) then 0.42 else 0
	end
	local byDoor, byWindow, byKitchen = cased("DoorCasing"), cased("WindowFrame"), cased("KitchenCasing")

	-- z = 11, behind the couch.
	stretch(kit, C(0, 0, half.Z) * A(0, math.pi, 0), where.Inside.X, 0, HIGH, phone, true)

	-- z = -11: up to the door, over it, and the corner behind it.
	local doorAt = where.Door
	local left, right = doorAt.X - DOOR_WIDE / 2, doorAt.X + DOOR_WIDE / 2
	stretch(
		kit,
		C((-half.X + left) / 2, 0, -half.Z),
		left + half.X,
		0,
		HIGH,
		phone,
		true,
		Vector2.new(0, byDoor)
	)
	stretch(kit, C(doorAt.X, 0, -half.Z), DOOR_WIDE, DOOR_TALL, HIGH, phone)
	stretch(
		kit,
		C((half.X + right) / 2, 0, -half.Z),
		half.X - right,
		0,
		HIGH,
		phone,
		false,
		Vector2.new(byDoor, 0)
	)
	kit:thing("DoorCasing", C(doorAt.X, 0, -half.Z), function(own)
		casing(own, C(), DOOR_WIDE, 0, DOOR_TALL, false)
	end)
	door(kit, CFrame.new(doorAt), phone, out)

	-- x = -13: under, over and beside the window.
	local hole, size = where.Window, where.WindowSize
	local low, high = hole.Y - size.Y / 2, hole.Y + size.Y / 2
	local near, far = hole.Z + size.X / 2, hole.Z - size.X / 2
	local wall = A(0, math.pi / 2, 0)
	stretch(
		kit,
		C(-half.X, 0, (half.Z + near) / 2) * wall,
		half.Z - near,
		0,
		HIGH,
		phone,
		true,
		Vector2.new(0, byWindow)
	)
	stretch(
		kit,
		C(-half.X, 0, (far - half.Z) / 2) * wall,
		far + half.Z,
		0,
		HIGH,
		phone,
		false,
		Vector2.new(byWindow, 0)
	)
	stretch(kit, C(-half.X, 0, hole.Z) * wall, size.X, 0, low, phone)
	stretch(kit, C(-half.X, 0, hole.Z) * wall, size.X, high, HIGH, phone)
	window(kit, CFrame.new(hole) * wall, size, phone, out)
	-- The mark is as high as the face that comes with it.
	out.cracks = crack(kit, CFrame.new(hole) * wall * C(0.85, 0.35, -0.5), phone)

	-- x = 13: the kitchen's opening.
	local from, to, tall = 3, 9.2, 7.9
	local other = A(0, -math.pi / 2, 0)
	stretch(
		kit,
		C(half.X, 0, (from - half.Z) / 2) * other,
		from + half.Z,
		0,
		HIGH,
		phone,
		false,
		Vector2.new(0, byKitchen)
	)
	stretch(
		kit,
		C(half.X, 0, (to + half.Z) / 2) * other,
		half.Z - to,
		0,
		HIGH,
		phone,
		false,
		Vector2.new(byKitchen, 0)
	)
	stretch(kit, C(half.X, 0, (from + to) / 2) * other, to - from, tall, HIGH, phone)
	kit:thing("KitchenCasing", C(half.X, 0, (from + to) / 2) * other, function(own)
		casing(own, C(), to - from, 0, tall, false)
		for _, side in { -1, 1 } do
			own:box("Jamb", V(0.1, tall, 1), C(side * (to - from) / 2, tall / 2, -0.5), TRIM, M.Wood)
		end
	end)

	-- A light switch by the door.
	kit:box(
		"Switch",
		V(0.3, 0.46, 0.05),
		C(6.02, 4.1, -half.Z + 0.06),
		rgb(232, 226, 210),
		M.SmoothPlastic,
		{ shadow = false }
	)
end

return RoomShell
