--!strict
--[[
	WorkLightModel — a FIND THE WAY OUT work light: what stands where a light
	tower would, on a map with a ceiling.

	A site light on three legs, two big lamps on a cross bar, and an amber
	board on its front that the junction box hangs on (TowerPuzzleSpots.mountBox).
	It keeps LightTowerModel's contract, so Campaign/Towers handles both alike:

	  Base           the invisible plate under it: the PrimaryPart, its pivot on the floor
	  Lamp to Lamp 4 the lenses. Lamp (out over the box) and Lamp 3 (the other way) have a
	                 SpotLight on their Front, and Lamp the PointLight that fills the
	                 room. All built DISABLED.
	  Panel          the plate low on the +Z side
	Nothing else may start with "Lamp". 7.4 studs high, so it stands under a
	ceiling of 9 (CampaignConfig.Maze.HeadRoom), on 4 x 3 of floor.

	Nothing runs at require time. build() returns a fresh, unparented Model.
]]

local LightTowerModel = require(script.Parent.LightTowerModel)

local WorkLightModel = {}

-- LightTowerModel's own paint, so the two are plainly the same firm's.
local PAINT = Color3.fromRGB(226, 148, 44)
local FRAME = Color3.fromRGB(50, 51, 54)
local STEEL = Color3.fromRGB(118, 120, 124)
local DARK = Color3.fromRGB(34, 34, 36)
local LENS = Color3.fromRGB(206, 211, 216)

local METAL, PLASTIC = Enum.Material.Metal, Enum.Material.SmoothPlastic

-- How many degrees down each lens looks, and where the middle of a head is.
local TILT = 10
local LAMP_X, LAMP_Y = 1.1, 6.74

local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

-- A post from `from` to `to`, standing along its own Y.
local function strut(from: Vector3, to: Vector3): (CFrame, number)
	local along = to - from
	return CFrame.lookAt(from + along / 2, to) * CFrame.Angles(math.rad(90), 0, 0), along.Magnitude
end

function WorkLightModel.build(): Model
	local model = Instance.new("Model")
	model.Name = "Work Light"

	local function part(
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material,
		solid: boolean?
	): Part
		local made = Instance.new("Part")
		made.Name = name
		made.Size = size
		made.CFrame = frame
		made.Color = color
		made.Material = material
		made.Anchored = true
		made.CanCollide = solid == true
		made.CanTouch = false
		made.CastShadow = solid == true
		made.TopSurface = Enum.SurfaceType.Smooth
		made.BottomSurface = Enum.SurfaceType.Smooth
		made.Parent = model
		return made
	end

	local base = part("Base", Vector3.new(4, 0.2, 3), at(0, 0.1, 0), DARK, PLASTIC)
	base.Transparency = 1
	base.CanQuery = false

	-- The legs, from a collar on the post to three feet: two in front of the board's edges, one behind.
	local collar = Vector3.new(0, 2.6, 0)
	for _, foot in { Vector3.new(1.75, 0.1, 1.1), Vector3.new(-1.75, 0.1, 1.1), Vector3.new(0, 0.1, -1.3) } do
		local frame, long = strut(foot, collar)
		part("Leg", Vector3.new(0.2, long, 0.2), frame, STEEL, METAL)
		part("Foot", Vector3.new(0.44, 0.16, 0.44), at(foot.X, 0.08, foot.Z), DARK, PLASTIC)
	end
	part("Collar", Vector3.new(0.6, 0.4, 0.6), at(0, 2.6, 0), FRAME, METAL)
	part("Post", Vector3.new(0.34, 5.6, 0.34), at(0, 3.4, 0), STEEL, METAL, true)
	part("Cross Bar", Vector3.new(3.4, 0.24, 0.24), at(0, 6.05, 0), FRAME, METAL)

	-- The board, its front at z = 1, on two arms from the post; a dark border shows it up on a yellow wall.
	part("Board", Vector3.new(3.2, 3.4, 0.3), at(0, 3.6, 0.85), PAINT, PLASTIC, true)
	part("Board Edge", Vector3.new(3.44, 3.64, 0.18), at(0, 3.6, 0.82), DARK, PLASTIC)
	part("Board Arm", Vector3.new(0.24, 0.24, 0.6), at(0, 4.6, 0.42), FRAME, METAL)
	part("Panel", Vector3.new(1.2, 0.6, 0.2), at(0, 1.2, 0.9), DARK, PLASTIC)
	part("Panel Hanger", Vector3.new(0.2, 0.6, 0.12), at(0, 1.7, 0.8), FRAME, METAL)

	--[[ The heads: two, each with a lens front and back, so that from either side it is two big lamps on a stand. Only one lens
	     of each carries a floodlight, one out over the box and one the other way: that lights the room all round. ]]
	local lens = 0
	for index, side in { 1, -1 } do
		local x = LAMP_X * side
		part("Floodlight", Vector3.new(1.76, 1.16, 0.4), at(x, LAMP_Y, 0), PAINT, METAL)
		part("Yoke", Vector3.new(0.14, 0.5, 0.2), at(x, 6.2, 0), FRAME, METAL)
		for _, way in { side, -side } do
			-- A part's Front is its -Z, and this one looks TILT degrees down.
			local face = at(x, LAMP_Y, 0, 0, if way > 0 then 180 else 0) * at(0, 0, -0.24)
			part("Floodlight Bezel", Vector3.new(1.76, 1.16, 0.14), face, DARK, PLASTIC)
			part("Visor", Vector3.new(1.76, 0.06, 0.34), face * at(0, 0.6, -0.12), DARK, PLASTIC)
			lens += 1
			local glass = part(
				if lens == 1 then "Lamp" else "Lamp " .. lens,
				Vector3.new(1.54, 0.92, 0.08),
				face * at(0, 0, -0.1, -TILT),
				LENS,
				PLASTIC
			)
			if way ~= side then
				continue
			end
			local flood = Instance.new("SpotLight")
			flood.Face = Enum.NormalId.Front
			flood.Color = LightTowerModel.LightColor
			flood.Range = LightTowerModel.LightRange
			flood.Angle = LightTowerModel.LightAngle
			flood.Brightness = LightTowerModel.LightBrightness
			flood.Shadows = false
			flood.Enabled = false
			flood.Parent = glass
			if index == 1 then
				local fill = Instance.new("PointLight")
				fill.Color = LightTowerModel.LightColor
				fill.Range = LightTowerModel.FillRange
				fill.Brightness = LightTowerModel.FillBrightness
				fill.Shadows = false
				fill.Enabled = false
				fill.Parent = glass
			end
		end
	end

	model.PrimaryPart = base
	base.PivotOffset = CFrame.new(0, -0.1, 0)
	return model
end

return WorkLightModel
