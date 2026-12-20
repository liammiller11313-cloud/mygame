--[[
	BuildLightTower — paste into the Roblox Studio COMMAND BAR and press Enter.

	Builds the game's default Campaign light tower (the work-light tower in
	src/server/Assets/LightTowerModel.lua) into the Workspace, standing on the
	ground about 30 studs in front of your camera with its control panel
	turned toward you. It is selected when it appears, so F frames it.

	── MAKING IT YOURS ─────────────────────────────────────────────────────────
	Edit the copy however you like: recolour it, swap parts for meshes, add
	sandbags. Then drag it into ReplicatedStorage > Assets > Objectives and
	name it Light Tower, exactly. A model there always wins over the built-in one.

	Keep these names, because they are the only ones the game looks for:
	    Base                 the invisible plate it stands on (keep it at the
	                         bottom; it is how the game seats the model)
	    Lamp, Lamp 2, ...    the lenses that light up, and the lights inside them
	    Strobe               the amber dome that flashes
	    Panel                the generator's control panel
	Everything else is decoration.

	A copy you supply goes without the built-in tower's light shafts, its LIGHT
	TOWER n label, its stencilled number and its exhaust smoke: the game adds
	those to its own tower only, and drives just the lenses, the strobe and the
	lights of yours.

	── SEEING IT LIT ───────────────────────────────────────────────────────────
	Set LIT = true below and run it again. The lenses glow and the lights come
	on, the way they will when a team lights the tower. That is only a preview
	of the look: during a round the game lights and darkens the tower itself.

	It never touches Assets, your maps, or a Light Tower you already have. Run it
	again for another copy, and delete the copies you do not want.
]]

local LIT = false

local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Selection = game:GetService("Selection")

local server = ServerScriptService:FindFirstChild("Server")
local assets = server and server:FindFirstChild("Assets")
local source = assets and assets:FindFirstChild("LightTowerModel")
if not (source and source:IsA("ModuleScript")) then
	warn(
		"[BuildLightTower] ServerScriptService.Server.Assets.LightTowerModel is missing. Is Rojo connected and synced?"
	)
	return
end

--[[ The command bar caches require() for the whole Studio session, so requiring
     the module itself would keep handing back the first version even after
     Rojo synced a newer one. A fresh clone is a fresh module; it is parented
     for the moment it takes to require and then destroyed. ]]
local copy = source:Clone()
copy.Parent = ServerStorage
local ok, LightTowerModel = pcall(require, copy)
copy:Destroy()
if not ok then
	warn("[BuildLightTower] LightTowerModel failed to load: " .. tostring(LightTowerModel))
	return
end

local model = LightTowerModel.build()

-- Where: the ground under a point 30 studs ahead of the camera, level.
local camera = workspace.CurrentCamera
local look = camera.CFrame.LookVector
local flat = Vector3.new(look.X, 0, look.Z)
if flat.Magnitude < 0.01 then
	flat = Vector3.new(0, 0, -1)
end
flat = flat.Unit
local probe = camera.CFrame.Position + flat * 30
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { model }
local hit = workspace:Raycast(probe + Vector3.new(0, 200, 0), Vector3.new(0, -1000, 0), params)
local ground = if hit then hit.Position else Vector3.new(probe.X, 0, probe.Z)

--[[ Facing: the panel is on the model's +Z side. Turning +Z toward the camera
     and then a further 30 degrees shows the panel and the front grille
     together, which is the side worth looking at first. ]]
local yaw = math.atan2(-flat.X, -flat.Z) + math.rad(30)
model:PivotTo(CFrame.new(ground) * CFrame.Angles(0, yaw, 0))

if LIT then
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Light") then
			descendant.Enabled = true
		elseif descendant:IsA("BasePart") and string.sub(descendant.Name, 1, 4) == "Lamp" then
			descendant.Material = Enum.Material.Neon
			descendant.Color = LightTowerModel.LightColor
			descendant.Transparency = 0
		end
	end
	local strobe = model:FindFirstChild("Strobe")
	if strobe and strobe:IsA("BasePart") then
		strobe.Material = Enum.Material.Neon
		strobe.Transparency = 0
	end
end

model.Parent = workspace
Selection:Set({ model })

local parts = 0
for _, descendant in model:GetDescendants() do
	if descendant:IsA("BasePart") then
		parts += 1
	end
end
print(
	string.format(
		"[BuildLightTower] Built %s light tower (%d parts) at %.0f, %.0f, %.0f. Press F to frame it. To make it the "
			.. "game's tower, edit it, then move it into ReplicatedStorage > Assets > Objectives and name it Light Tower.",
		if LIT then "a LIT" else "an unlit",
		parts,
		ground.X,
		ground.Y,
		ground.Z
	)
)
