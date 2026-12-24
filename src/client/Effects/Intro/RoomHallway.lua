--!nonstrict
--[[
	RoomHallway — what is behind the front door in THE LAST QUIET NIGHT when the map is the
	Backrooms: no porch and no street, but a long yellow hallway with humming lamps, that goes
	on for longer than the house does.

	It does not go straight off from the door but straight away from whoever sits on the couch,
	askew to the house: from there one looks all the way down it, and it is wrong without one
	being able to say why.

	It stands where the porch stands, so it is only put into the picture once the house is dark
	(Room), and the porch is taken out for it. Its lights are on only then as well.
]]

local C, A, V = CFrame.new, CFrame.Angles, Vector3.new
local M = Enum.Material
local rgb = Color3.fromRGB

local PAPER = rgb(200, 180, 96)
local PAPER_LINE = rgb(180, 158, 78)
local CARPET = rgb(154, 134, 82)
local CEILING = rgb(210, 200, 160)
local LAMP = rgb(255, 244, 196)
local SMALL = { shadow = false }

local WIDE, HIGH, LONG = 6.8, 8.8, 74
local STEP = 9.4 -- from one lamp to the next

local RoomHallway = {}

--[[ Its own frame: outside the door on the floor, and the hallway goes off along -Z of it, away from `eyes`. ]]
function RoomHallway.build(kit, sill: Vector3, eyes: Vector3, phone: boolean, out)
	local from = V(sill.X, 0, sill.Z - 1.05)
	local away = V(from.X - eyes.X, 0, from.Z - eyes.Z).Unit
	local own, model = kit:group("Hallway", CFrame.lookAt(from, from + away))
	-- The house's wall crosses it askew, so its right side begins further out than its left.
	local skew = WIDE / 2 * math.abs(away.X / away.Z)
	for _, side in { -1, 1 } do
		local near = if side > 0 then skew + 0.4 else -skew + 0.6
		local long = LONG - near
		local x = side * (WIDE / 2 + 0.2)
		own:box("Hallway Wall", V(0.4, HIGH, long), C(x, HIGH / 2, -near - long / 2), PAPER, M.Plaster, SMALL)
		own:box(
			"Hallway Baseboard",
			V(0.16, 0.5, long),
			C(side * (WIDE / 2 - 0.05), 0.25, -near - long / 2),
			rgb(218, 204, 156),
			M.Wood,
			SMALL
		)
		for index = 1, if phone then 6 else 13 do
			-- Closer together at the near end, where a line can still be told from the next.
			local z = 0.4 + index * index * (if phone then 1.8 else 0.4)
			if z > near then
				own:box(
					"Hallway Paper",
					V(0.04, HIGH, 0.22 + index * 0.05),
					C(side * (WIDE / 2 - 0.01), HIGH / 2, -z),
					PAPER_LINE,
					M.Plaster,
					SMALL
				)
			end
		end
	end
	local floor = LONG - skew - 0.6
	own:box(
		"Hallway Carpet",
		V(WIDE + 0.6, 0.4, floor),
		C(0, -0.2, -LONG + floor / 2),
		CARPET,
		M.Carpet,
		SMALL
	)
	own:box(
		"Hallway Ceiling",
		V(WIDE + 0.6, 0.4, floor),
		C(0, HIGH + 0.2, -LONG + floor / 2),
		CEILING,
		M.Plaster,
		SMALL
	)
	-- The first of it is square to the house, up to the wall.
	kit:within(C(), model)
		:box("Hallway Carpet", V(9, 0.36, 6), C(from.X, -0.22, from.Z - 2.9), CARPET, M.Carpet, SMALL)
	kit:within(C(), model)
		:box(
			"Hallway Ceiling",
			V(9, 0.36, 6),
			C(from.X, HIGH + 0.24, from.Z - 2.9),
			CEILING,
			M.Plaster,
			SMALL
		)
	-- The far wall, and ways off that nobody can see down.
	own:box(
		"Hallway End",
		V(WIDE + 0.6, HIGH, 0.4),
		C(0, HIGH / 2, -LONG + 0.2),
		rgb(150, 132, 66),
		M.Plaster,
		SMALL
	)
	for _, row in { { -1, -19 }, { 1, -31 }, { -1, -47 } } do
		own:box(
			"Hallway Opening",
			V(0.12, 7, 3.6),
			C(row[1] * (WIDE / 2 - 0.02), 3.5, row[2]),
			rgb(40, 34, 18),
			M.SmoothPlastic,
			SMALL
		)
	end

	out.hallLamps = {}
	out.hallLights = {}
	for index = 0, 6 do
		local z = -7 - index * STEP
		own:box("Hallway Lamp", V(2.7, 0.12, 1.5), C(0, HIGH - 0.02, z), rgb(180, 172, 140), M.Metal, SMALL)
		local lamp = own:box("Hallway Lamp", V(2.4, 0.08, 1.2), C(0, HIGH - 0.08, z), LAMP, M.Neon, SMALL)
		table.insert(out.hallLamps, lamp)
		-- Every second one lights the hallway for the one after it too.
		if index % 2 == 0 and index < (if phone then 4 else 6) then
			local glow = Instance.new("PointLight")
			glow.Name = "Hallway Light"
			glow.Color = LAMP
			glow.Range = 26
			glow.Brightness = 0
			glow.Enabled = false
			glow.Shadows = false
			glow.Parent = lamp
			table.insert(out.hallLights, glow)
		end
	end
	-- A stain where something has come through the ceiling, and a chair nobody put there.
	own:egg("Stain", V(2.6, 0.04, 3.4), C(-1.4, HIGH - 0.02, -12), rgb(150, 126, 66), M.Plaster, SMALL)
	local chair = own:within(C(1.7, 0, -23) * A(0, 0.7, 0))
	local WOOD = rgb(92, 74, 50)
	chair:box("Chair", V(1.5, 0.16, 1.5), C(0, 1.7, 0), WOOD, M.Wood, SMALL)
	chair:box("Chair", V(1.5, 1.8, 0.14), C(0, 2.7, 0.7), WOOD, M.Wood, SMALL)
	for _, x in { -0.65, 0.65 } do
		for _, z in { -0.65, 0.65 } do
			chair:box("Chair", V(0.14, 1.7, 0.14), C(x, 0.85, z), WOOD, M.Wood, SMALL)
		end
	end
	out.hallway = model
	out.hallAt = own.at
end

return RoomHallway
