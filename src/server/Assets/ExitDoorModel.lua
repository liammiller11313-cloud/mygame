--!strict
--[[
	ExitDoorModel — the way out of a FIND THE WAY OUT map (Campaign/WayOut),
	where the map has no door of its own that can be reached.

	`build(frame, scale)` is a steel fire door for two: a frame, two leaves with a
	push bar and a strip of wired glass each, and a kick plate. `frame` is on the
	floor in the middle of the doorway, at the wall, and looks out into the room
	(-Z is the front). At scale 1 it is Wide across and High up. Only the frame and
	the leaves are in anybody's way; the leaves are the model's folder-like child
	"Leaves", which is all that goes when it opens.

	`sign(frame)` is the EXIT sign over any door, its own or the map's, and
	`light(sign, look)` sets it: "Off" while nothing has power, "Red", "Green".

	Everything anchored, nothing runs at require time, nothing is parented.
]]

local ExitDoorModel = {}

ExitDoorModel.Wide = 5.2
ExitDoorModel.High = 7.8
ExitDoorModel.SignSize = Vector3.new(3, 1, 0.3)

local STEEL = Color3.fromRGB(58, 60, 64)
local LEAF = Color3.fromRGB(112, 118, 120)
local PLATE = Color3.fromRGB(150, 153, 156)
local GLASS = Color3.fromRGB(26, 30, 32)
local BAR = Color3.fromRGB(176, 40, 32)
local BLACK = Color3.fromRGB(20, 20, 22)

local JAMB = 0.36 -- of the frame, to either side and over the leaves
local DEEP = 0.5 -- how far the frame stands out of the wall

local LOOKS = table.freeze({
	Off = { text = Color3.fromRGB(84, 26, 22), light = nil :: Color3?, bright = 1 },
	Red = { text = Color3.fromRGB(255, 58, 44), light = Color3.fromRGB(255, 58, 44), bright = 2 },
	Green = { text = Color3.fromRGB(96, 255, 138), light = Color3.fromRGB(96, 255, 138), bright = 2 },
})

local function part(name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = frame
	made.Color = color
	made.Material = material
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Anchored = true
	made.CanCollide = false
	made.CanTouch = false
	made.CanQuery = false
	made.CastShadow = false
	return made
end

function ExitDoorModel.build(frame: CFrame, scale: number?): Model
	local k = scale or 1
	local model = Instance.new("Model")
	model.Name = "Exit Door"

	local function add(
		parent: Instance,
		name: string,
		size: Vector3,
		x: number,
		y: number,
		z: number,
		color: Color3,
		material: Enum.Material,
		solid: boolean?
	)
		local made = part(name, size * k, frame * CFrame.new(x * k, y * k, z * k), color, material)
		if solid then
			made.CanCollide = true
			made.CanQuery = true
			made.CastShadow = true
		end
		made.Parent = parent
	end

	local wide, high = ExitDoorModel.Wide, ExitDoorModel.High
	local metal, smooth = Enum.Material.Metal, Enum.Material.SmoothPlastic
	local jambX = wide / 2 - JAMB / 2
	add(model, "Jamb", Vector3.new(JAMB, high, DEEP), jambX, high / 2, -DEEP / 2, STEEL, metal, true)
	add(model, "Jamb", Vector3.new(JAMB, high, DEEP), -jambX, high / 2, -DEEP / 2, STEEL, metal, true)
	add(
		model,
		"Head",
		Vector3.new(wide - JAMB * 2, JAMB, DEEP),
		0,
		high - JAMB / 2,
		-DEEP / 2,
		STEEL,
		metal,
		true
	)
	add(model, "Sill", Vector3.new(wide - JAMB * 2, 0.08, DEEP), 0, 0.04, -DEEP / 2, STEEL, metal)

	local leaves = Instance.new("Model")
	leaves.Name = "Leaves"
	leaves.Parent = model
	local leafWide = wide / 2 - JAMB - 0.03
	local leafHigh = high - JAMB - 0.12
	for _, side in { -1, 1 } do
		local x = side * (leafWide / 2 + 0.03)
		local y = 0.08 + leafHigh / 2
		add(leaves, "Leaf", Vector3.new(leafWide, leafHigh, 0.24), x, y, -0.2, LEAF, metal, true)
		add(leaves, "Kick Plate", Vector3.new(leafWide - 0.24, 0.95, 0.04), x, 0.68, -0.34, PLATE, metal)
		-- The glass on the side where the leaves meet, as on any fire door.
		local glassX = x - side * (leafWide / 2 - 0.5)
		add(leaves, "Glass Trim", Vector3.new(0.62, 2.1, 0.05), glassX, 5.7, -0.34, STEEL, metal)
		add(leaves, "Glass", Vector3.new(0.42, 1.9, 0.07), glassX, 5.7, -0.35, GLASS, Enum.Material.Glass)
		add(leaves, "Push Bar", Vector3.new(leafWide - 0.3, 0.26, 0.2), x, 3.5, -0.56, BAR, smooth)
		for _, at in { -1, 1 } do
			local mount = x + at * (leafWide / 2 - 0.3)
			add(leaves, "Push Bar Mount", Vector3.new(0.26, 0.42, 0.24), mount, 3.5, -0.42, PLATE, metal)
		end
		for _, height in { 1.2, 4, 6.8 } do
			local hinge = side * (wide / 2 - JAMB)
			add(leaves, "Hinge", Vector3.new(0.12, 0.6, 0.12), hinge, height, -0.38, PLATE, metal)
		end
	end
	return model
end

--[[ A lit box with EXIT on its front (-Z), its middle at `frame`, and unlit until light says otherwise. ]]
function ExitDoorModel.sign(frame: CFrame): Part
	local sign = part("Exit Sign", ExitDoorModel.SignSize, frame, BLACK, Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Face"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Name = "Exit"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.94, 0.94)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.Text = "EXIT"
	label.TextScaled = true
	label.Parent = gui
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Range = 14
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = sign
	ExitDoorModel.light(sign, "Off")
	return sign
end

function ExitDoorModel.light(sign: Instance, look: string)
	local row = LOOKS[look] or LOOKS.Off
	local gui = sign:FindFirstChild("Face")
	local label = gui and gui:FindFirstChild("Exit")
	local light = sign:FindFirstChild("Glow")
	if gui and gui:IsA("SurfaceGui") then
		gui.LightInfluence = if row.light then 0 else 1
		gui.Brightness = row.bright
	end
	if label and label:IsA("TextLabel") then
		label.TextColor3 = row.text
	end
	if light and light:IsA("PointLight") then
		light.Enabled = row.light ~= nil
		light.Color = row.light or row.text
	end
end

return ExitDoorModel
