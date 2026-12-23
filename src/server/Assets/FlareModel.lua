--!strict
--[[
	FlareModel — Last Light's flares, as ExtractionService sets them down.

	build()  three big road flares lashed into a tripod with black tape, burning
	         at the top, over a patch of burnt ground: what the last forty
	         seconds of a Classic round run to.
	stake()  a light stick pushed into the ground, for the ring of them round it.

	A bundle standing up rather than one flare lying down: one in the grass was
	a stick a stud long that nobody saw until they were on top of it. Three
	crossed sticks stand by themselves, which is how somebody with no stand
	would do it, and look the same from every side.

	Every part is anchored, collides with nothing, answers no raycast and takes
	no touch: all of it stands in the middle of the last fight of the round. No
	shadows, no lights and no effects; ExtractionService adds the one light, the
	fire and the smoke. Nothing runs at require time.
]]

local FlareModel = {}

local MATERIAL = Enum.Material

local RED = Color3.fromRGB(190, 32, 28)
local BLACK = Color3.fromRGB(34, 32, 32)
local PAPER = Color3.fromRGB(226, 218, 198)
local CHAR = Color3.fromRGB(44, 30, 26)
-- The burning ends; and what glows red: the slag that has dripped off them, and the light sticks.
local BURNING = Color3.fromRGB(255, 176, 150)
local GLOWING = Color3.fromRGB(255, 48, 36)

--[[ One flare, as lengths of cylinder along it, in studs from the lashing
     toward the burning end. Each sleeves over the next a little, so no two end
     in one plane. ]]
local RODS = table.freeze({
	table.freeze({
		name = "Cap",
		from = -1.55,
		to = -1.2,
		width = 0.4,
		color = BLACK,
		material = MATERIAL.SmoothPlastic,
	}),
	table.freeze({
		name = "Stick",
		from = -1.3,
		to = 1.12,
		width = 0.33,
		color = RED,
		material = MATERIAL.SmoothPlastic,
	}),
	table.freeze({
		name = "Label",
		from = -0.95,
		to = -0.4,
		width = 0.37,
		color = PAPER,
		material = MATERIAL.SmoothPlastic,
	}),
	table.freeze({
		name = "Char",
		from = 1.02,
		to = 1.26,
		width = 0.37,
		color = CHAR,
		material = MATERIAL.Slate,
	}),
	table.freeze({
		name = "Tip",
		from = 1.2,
		to = 1.42,
		width = 0.27,
		color = BURNING,
		material = MATERIAL.Neon,
	}),
})
-- How far each leans from upright, in degrees, and how far it passes from the tripod's middle.
local LEAN = 24
local OFF_CENTER = 0.19
-- How high they are lashed: this leaves their feet standing in the floor by a hair.
local LASHING = 1.48

-- How high the burning ends are over the floor.
FlareModel.TipHeight = LASHING + RODS[#RODS].to * math.cos(math.rad(LEAN))

local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local piece = Instance.new("Part")
	piece.Name = name
	piece.Size = size
	piece.CFrame = cframe
	piece.Color = color
	piece.Material = material
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	return piece
end

-- A Roblox cylinder's length is its X, so `along` is the way that X points.
local function rod(
	name: string,
	length: number,
	width: number,
	middle: Vector3,
	along: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local side = if math.abs(along.Y) > 0.99 then Vector3.xAxis else along:Cross(Vector3.yAxis).Unit
	local piece =
		part(name, Vector3.new(length, width, width), CFrame.fromMatrix(middle, along, side), color, material)
	piece.Shape = Enum.PartType.Cylinder
	return piece
end

-- Moves what was built round the origin to `at`.
local function stand(model: Model, at: CFrame)
	for _, piece in model:GetChildren() do
		if piece:IsA("BasePart") then
			piece.CFrame = at * piece.CFrame
		end
	end
end

--[[ The burnt ground under it: this many faint black rounds, the widest and the
     narrowest this wide, each off the middle by up to BLOT_STRAY its own way.
     One inside the other round one middle they were a target. ]]
local BLOTS = 22
local BLOT_WIDE = 3.1
local BLOT_NARROW = 0.7
local BLOT_STRAY = 0.45
local BLOT_CLEAR = 0.93
local BURNT_PIXELS = 40

--[[ Drawn on an invisible plate rather than built, because a dark part on the
     ground is a plate with a rim. It lies on its back with its Front face up,
     as LightMarks' do. ]]
local function scorch(): Part
	local plate = part(
		"Scorch",
		Vector3.new(3.8, 3.8, 0.05),
		CFrame.new(0, 0.06, 0) * CFrame.Angles(math.rad(90), 0, 0),
		BLACK,
		MATERIAL.SmoothPlastic
	)
	plate.Transparency = 1

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Burnt"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = BURNT_PIXELS
	gui.LightInfluence = 0
	gui.Active = false
	for index = 1, BLOTS do
		local across = BLOT_WIDE + (BLOT_NARROW - BLOT_WIDE) * (index - 1) / (BLOTS - 1)
		-- A turn that never comes back to where it was, so they never line up.
		local way = index * 2.4
		local stray = BLOT_STRAY * ((index * 0.618) % 1)
		local round = Instance.new("Frame")
		round.Name = "Blot"
		round.AnchorPoint = Vector2.new(0.5, 0.5)
		round.Position = UDim2.new(
			0.5,
			math.round(math.cos(way) * stray * BURNT_PIXELS),
			0.5,
			math.round(math.sin(way) * stray * BURNT_PIXELS)
		)
		round.Size = UDim2.fromOffset(across * BURNT_PIXELS, across * BURNT_PIXELS)
		round.BackgroundColor3 = Color3.new()
		round.BackgroundTransparency = BLOT_CLEAR
		round.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = round
		round.Parent = gui
	end
	gui.Parent = plate
	return plate
end

--[[ The tripod, its middle on `at` and standing along its up, unparented; and an
     attachment on each burning end, its up the way that end points, for the
     fire that comes out of it. ]]
function FlareModel.build(at: CFrame): (Model, { Attachment })
	local model = Instance.new("Model")
	model.Name = "Road Flare"
	local ends = {}

	local lean = math.rad(LEAN)
	for index = 0, 2 do
		local bearing = index * math.pi * 2 / 3
		local out = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
		local side = Vector3.new(-out.Z, 0, out.X)
		-- Its foot stands out this way, so its burning end leans the other.
		local along = Vector3.yAxis * math.cos(lean) - out * math.sin(lean)
		local lashed = Vector3.yAxis * LASHING + side * OFF_CENTER
		for _, row in RODS do
			local length = row.to - row.from
			local middle = lashed + along * (row.from + row.to) * 0.5
			local piece = rod(row.name, length, row.width, middle, along, row.color, row.material)
			piece.Parent = model
			if row.name == "Tip" then
				local burning = Instance.new("Attachment")
				burning.Name = "Burning"
				burning.CFrame = CFrame.new(length / 2, 0, 0) * CFrame.Angles(0, 0, math.rad(-90))
				burning.Parent = piece
				table.insert(ends, burning)
			end
		end
	end

	--[[ Two turns of tape round the crossing, each tilted its own way. They are
	     whole discs, which from above only black passes off as a band. ]]
	for _, tilt in { -11, 9 } do
		local turned = CFrame.Angles(0, 0, math.rad(90 + tilt))
		local tape = part(
			"Tape",
			Vector3.new(0.09, 0.8, 0.8),
			CFrame.new(0, LASHING + tilt * 0.006, 0) * turned,
			BLACK,
			MATERIAL.SmoothPlastic
		)
		tape.Shape = Enum.PartType.Cylinder
		tape.Parent = model
	end

	scorch().Parent = model
	for _, at in { Vector3.new(0.5, 0.1, 0.42), Vector3.new(-0.62, 0.1, 0.1), Vector3.new(0.12, 0.1, -0.7) } do
		local slag = part("Slag", Vector3.one * 0.16, CFrame.new(at), GLOWING, MATERIAL.Neon)
		slag.Shape = Enum.PartType.Ball
		slag.Parent = model
	end
	stand(model, at)
	return model, ends
end

--[[ One light stick: a dark stake with the glowing stick on it, pushed into
     the ground at `at`. Unparented. ]]
function FlareModel.stake(at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Light Stick"
	rod("Stake", 0.75, 0.1, Vector3.new(0, 0.3, 0), Vector3.yAxis, BLACK, MATERIAL.SmoothPlastic).Parent =
		model
	rod("Stick", 0.55, 0.16, Vector3.new(0, 0.9, 0), Vector3.yAxis, GLOWING, MATERIAL.Neon).Parent = model
	stand(model, at)
	return model
end

return FlareModel
