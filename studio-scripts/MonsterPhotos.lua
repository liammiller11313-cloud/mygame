--!nonstrict
--[[
	MonsterPhotos — one of the infected from all sides, for a picture, and how it is put together.

	Do NOT press Play. Paste this into the COMMAND BAR and press Enter. High over the map stand
	copies of the Bacteria Monster in front of a gray wall: from the front, from the side, from
	behind and half turned, and the camera is there already. Take a picture of the screen, and
	one more from close up. In the Output are its parts, joints and textures: copy those lines.

	For its exact shape: the first copy is selected. Right-click it in the Explorer, choose
	Export Selection... (in a newer Studio it can be under Save / Export) and save it into a new
	folder.

	Paste this a second time and all of it is gone. Do that before you save the place.

	It only copies. The rig in the folder is not touched, and the copies carry no scripts.
	Another one of them: write its folder's name into WHO.
]]
local WHO = "Bacteria Monster"
local NAME = "MonsterPhotos"
local HIGH = 800
local TURNS = { 180, 90, 0, 215 } -- as the camera sees them: front, side, back, half turned

local old = workspace:FindFirstChild(NAME)
if old then
	old:Destroy()
	print("[MonsterPhotos] the copies are gone.")
	return
end
if game:GetService("RunService"):IsRunning() then
	warn("[MonsterPhotos] press Stop first, then paste this again.")
	return
end

local function plain(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	or game:GetService("ServerStorage"):FindFirstChild("Assets")
local infected = assets and assets:FindFirstChild("Infected")
assert(infected, "[MonsterPhotos] there is no Assets.Infected in ReplicatedStorage or ServerStorage")
-- There can be two folders of the name, one of them empty: the one with a rig in it.
local rig = nil
for _, child in infected:GetChildren() do
	if plain(child.Name) == plain(WHO) then
		rig = rig or (if child:IsA("Model") then child else child:FindFirstChildWhichIsA("Model", true))
	end
end
assert(rig, "[MonsterPhotos] there is no model for a " .. WHO .. " in Assets.Infected")

-- ── how it is put together ────────────────────────────────────────────────────

local function three(v: Vector3): string
	return string.format("%.3f %.3f %.3f", v.X, v.Y, v.Z)
end

local function place(frame: CFrame): string
	local x, y, z = frame:ToEulerAnglesXYZ()
	return string.format(
		"%s turned %.0f %.0f %.0f",
		three(frame.Position),
		math.deg(x),
		math.deg(y),
		math.deg(z)
	)
end

local root = rig:FindFirstChild("HumanoidRootPart", true)
	or rig.PrimaryPart
	or rig:FindFirstChildWhichIsA("BasePart", true)
assert(root, "[MonsterPhotos] " .. rig:GetFullName() .. " has no parts")
local back = root.CFrame:Inverse()
local _, whole = rig:GetBoundingBox()
print(
	string.format("[MonsterPhotos] %s, %s studs, scale %.3f", rig:GetFullName(), three(whole), rig:GetScale())
)
for _, item in rig:GetDescendants() do
	local said = nil
	if item:IsA("BasePart") then
		local color = item.Color
		said = string.format(
			"PART %s (%s) in %s, size %s, at %s, %s, color %d %d %d, clear %.2f",
			item.Name,
			item.ClassName,
			item.Parent.Name,
			three(item.Size),
			place(back * item.CFrame),
			item.Material.Name,
			math.round(color.R * 255),
			math.round(color.G * 255),
			math.round(color.B * 255),
			item.Transparency
		)
		if item:IsA("MeshPart") then
			said ..= string.format(", mesh %s, texture %s", item.MeshId, item.TextureID)
		end
	elseif item:IsA("JointInstance") then
		said = string.format(
			"JOINT %s (%s): %s to %s, C0 %s, C1 %s",
			item.Name,
			item.ClassName,
			if item.Part0 then item.Part0.Name else "-",
			if item.Part1 then item.Part1.Name else "-",
			place(item.C0),
			place(item.C1)
		)
	elseif item:IsA("SpecialMesh") then
		said = string.format(
			"MESH in %s: %s, texture %s, scale %s",
			item.Parent.Name,
			item.MeshId,
			item.TextureId,
			three(item.Scale)
		)
	elseif item:IsA("SurfaceAppearance") then
		said = string.format(
			"SURFACE in %s: color %s, normal %s, roughness %s, metalness %s",
			item.Parent.Name,
			item.ColorMap,
			item.NormalMap,
			item.RoughnessMap,
			item.MetalnessMap
		)
	elseif item:IsA("Shirt") or item:IsA("Pants") or item:IsA("Decal") or item:IsA("Texture") then
		local picture = if item:IsA("Shirt")
			then item.ShirtTemplate
			elseif item:IsA("Pants") then item.PantsTemplate
			else item.Texture
		said = string.format("%s in %s: %s", string.upper(item.ClassName), item.Parent.Name, picture)
	elseif item:IsA("Bone") or item:IsA("WrapTarget") or item:IsA("ParticleEmitter") or item:IsA("Light") then
		said = string.format("%s %s in %s", string.upper(item.ClassName), item.Name, item.Parent.Name)
	end
	if said then
		print("[MonsterPhotos] " .. said)
	end
end

-- ── the copies ────────────────────────────────────────────────────────────────

local holder = Instance.new("Model")
holder.Name = NAME
local wide = math.max(whole.X, whole.Z) + 3
local first = nil
for index, turn in TURNS do
	local copy = rig:Clone()
	copy.Name = "Monster" .. index
	for _, item in copy:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
		elseif item:IsA("Humanoid") then
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			item.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
	end
	copy.Parent = holder
	-- Turned about its own root, so that its front is where the number says.
	local host = copy:FindFirstChild(root.Name, true) or copy:FindFirstChildWhichIsA("BasePart", true)
	local at = Vector3.new((index - (#TURNS + 1) / 2) * wide, HIGH, 0)
	copy:PivotTo(
		CFrame.new(at) * CFrame.Angles(0, math.rad(turn), 0) * host.CFrame:Inverse() * copy:GetPivot()
	)
	first = first or copy
end

local wall = Instance.new("Part")
wall.Name = "Wall"
wall.Anchored = true
wall.Size = Vector3.new(wide * (#TURNS + 1), whole.Y * 3, 1)
wall.CFrame = CFrame.new(0, HIGH, -wide)
wall.Color = Color3.fromRGB(125, 130, 136)
wall.Material = Enum.Material.SmoothPlastic
wall.Parent = holder
local lamp = Instance.new("Part")
lamp.Name = "Lamp"
lamp.Anchored = true
lamp.CanCollide = false
lamp.Transparency = 1
lamp.Size = Vector3.one
lamp.CFrame = CFrame.new(-wide, HIGH + whole.Y, wide * 1.6)
local light = Instance.new("PointLight")
light.Range = 60
light.Brightness = 2
light.Parent = lamp
lamp.Parent = holder
holder.Parent = workspace

-- Far enough back for all four, whatever the shape of the window.
local camera = workspace.CurrentCamera
local view = camera.ViewportSize
local tall = math.tan(math.rad(camera.FieldOfView) / 2)
local across = tall * (if view.Y > 0 then view.X / view.Y else 16 / 9)
local far = math.max(wide * #TURNS / 2 / across, whole.Y * 0.62 / tall) + wide / 2
camera.CFrame = CFrame.lookAt(Vector3.new(0, HIGH + 1, far), Vector3.new(0, HIGH, 0))
camera.Focus = CFrame.new(0, HIGH, 0)

pcall(function()
	game:GetService("Selection"):Set({ first })
	game:GetService("ChangeHistoryService"):SetWaypoint(NAME)
end)
print(
	"[MonsterPhotos] Take the picture, copy these lines, export Monster1 if you like, then paste this again to clear it away."
)
