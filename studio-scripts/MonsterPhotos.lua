--!nonstrict
--[[
	MonsterPhotos — where the Bacteria Monster's model is, whether the game can use it, and what
	it looks like from all sides.

	Do NOT press Play. Paste this into the COMMAND BAR and press Enter. The Output says every
	model in the place with the word in its name, where it is and what it has. High over the map
	stand copies of the one with the most parts in front of a gray wall: from the front, from the
	side, from behind and half turned, and the camera is there already. Take a picture of the
	screen, and one more from close up. In the Output are its parts, joints and textures as well:
	copy all of those lines.

	For its exact shape: the first copy is selected. Right-click it in the Explorer, choose
	Export Selection... (in a newer Studio it can be under Save / Export) and save it into a new
	folder.

	Paste this a second time and all of it is gone. Do that before you save the place.

	It only looks and copies. The model itself is not touched or moved, and the copies carry no
	scripts. Is yours called something else, or do you want another one: write a word out of its
	name into WHO.

	── WHERE THE GAME LOOKS ──────────────────────────────────────────────────────
	In ReplicatedStorage > Assets > Infected > BacteriaMonster (or "Bacteria Monster"), for a
	Model with a Humanoid in it. With nothing there it builds one out of green blocks.
]]
local WHO = "bacteria"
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

-- ── where it is ───────────────────────────────────────────────────────────────

local PLACES = {
	"ReplicatedStorage",
	"ServerStorage",
	"Workspace",
	"Lighting",
	"StarterPack",
	"ReplicatedFirst",
	"ServerScriptService",
}
local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
local home = assets and assets:FindFirstChild("Infected")

-- What the game asks a rig for. A model counts by what is in it, and one by one: a folder of three is three.
local function look(model: Instance): { [string]: any }
	local has = { model = model, parts = 0, joints = 0, bones = 0, humanoid = false, root = false }
	local list = model:GetDescendants()
	table.insert(list, model)
	for _, item in list do
		if item:IsA("BasePart") then
			has.parts += 1
			has.root = has.root or item.Name == "HumanoidRootPart"
		elseif item:IsA("Motor6D") then
			has.joints += 1
		elseif item:IsA("Bone") then
			has.bones += 1
		elseif item:IsA("Humanoid") then
			has.humanoid = true
		end
	end
	return has
end

local wanted = plain(WHO)
local found = {}
local function search(within: Instance)
	for _, child in within:GetChildren() do
		if string.sub(child.Name, 1, 3) == "FL_" then
			continue -- made by the game itself
		end
		local named = string.find(plain(child.Name), wanted, 1, true) ~= nil
		local folder = named and child:IsA("Folder")
		if named and not folder and (child:IsA("Model") or child:IsA("Tool") or child:IsA("BasePart")) then
			table.insert(found, look(child))
		elseif folder then
			-- Whatever is in a folder of that name is one of it, whatever it is called.
			local any = false
			for _, inside in child:GetChildren() do
				if inside:IsA("Model") or inside:IsA("Tool") or inside:IsA("BasePart") then
					table.insert(found, look(inside))
					any = true
				end
			end
			if not any then
				print("[MonsterPhotos] the folder " .. child:GetFullName() .. " has no model in it.")
			end
		else
			search(child)
		end
	end
end
for _, name in PLACES do
	search(game:GetService(name))
end

local rig = nil
local most = 0
for _, has in found do
	local at = has.model
	local there = home ~= nil and at:IsDescendantOf(home)
	print(
		string.format(
			"[MonsterPhotos] FOUND %s (%s): %d parts, %d joints, %d bones, Humanoid %s, HumanoidRootPart %s. %s",
			at:GetFullName(),
			at.ClassName,
			has.parts,
			has.joints,
			has.bones,
			if has.humanoid then "yes" else "NO",
			if has.root then "yes" else "NO",
			if not there
				then "The game does not look for it there."
				elseif has.humanoid then "The game can use this one."
				else "It is in the right folder, but without a Humanoid the game cannot use it."
		)
	)
	if has.parts > most then
		rig, most = at, has.parts
	end
end
if not rig then
	warn(
		string.format(
			'[MonsterPhotos] nothing in this place has "%s" in its name. What is yours called? Write a word of that into WHO at the top.',
			WHO
		)
	)
	return
end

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

-- A single mesh or a Tool gets a model around it, so that all of this can be said of it as well.
local source = rig
if not rig:IsA("Model") then
	rig = Instance.new("Model")
	rig.Name = source.Name
	source:Clone().Parent = rig
end
local root = rig:FindFirstChild("HumanoidRootPart", true)
	or rig.PrimaryPart
	or rig:FindFirstChildWhichIsA("BasePart", true)
local back = root.CFrame:Inverse()
local _, whole = rig:GetBoundingBox()
print(
	string.format(
		"[MonsterPhotos] %s, %s studs, scale %.3f",
		source:GetFullName(),
		three(whole),
		rig:GetScale()
	)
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
