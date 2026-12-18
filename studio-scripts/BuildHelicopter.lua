--[[
	BuildHelicopter — paste into the Roblox Studio COMMAND BAR and press Enter.

	Builds the game's default escape helicopter (src/shared/Models/
	HelicopterModel.lua) into the Workspace, standing on the ground about 45
	studs in front of your camera with its open door turned toward you. It is
	selected when it appears, so F frames it.

	── MAKING IT YOURS ─────────────────────────────────────────────────────────
	Edit the copy however you like, then drag it into ReplicatedStorage >
	Assets > Objectives and name it Helicopter, exactly. A model there always
	wins over the built-in one.

	Keep these names, because the cutscene looks for them:
	    Base                  the invisible plate under the skids (keep it at
	                          the bottom)
	    Main Rotor            a Model; it spins about its own pivot's up axis,
	                          with Rotor Blur, its blur disc, inside
	    Tail Rotor            a Model; it spins about its own pivot's up axis,
	                          which points across the tail, with Tail Rotor
	                          Blur inside
	    Searchlight           the lens under the nose, with the SpotLight
	                          directly inside it; Searchlight Housing turns
	                          with it
	    Door                  the invisible plate outside the open door
	    Cabin                 the invisible box the team rides in
	    Cabin Light           the lamp over the cabin, its light directly inside
	    Seat 1 to Seat 6      the invisible seat plates, 1 and 2 in the door
	    Anti-Collision Light  the red lamps that blink (more than one is fine)
	The nose must point down the model's -Z (its front), as this one does.

	The copy carries the attribute FL_BuiltInFit. While it does, the escape
	fits it as it fits the built-in: the door sitters fold in their outer
	arms, which would reach through the hull beside the door, and come alive
	in the last shot. That is a promise the door and the seats are where the
	built-in has them, so remove the attribute if you move either. Phones
	fly every part of a copy (they build the built-in without its close-up
	detail).

	Set LIT = true below and run it again to see the searchlight on and both
	rotors' blur discs showing. The cutscene does the flying; this is only the
	look.
]]

local LIT = false

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Selection = game:GetService("Selection")

local shared = ReplicatedStorage:FindFirstChild("Shared")
local models = shared and shared:FindFirstChild("Models")
local source = models and models:FindFirstChild("HelicopterModel")
if not (source and source:IsA("ModuleScript")) then
	warn(
		"[BuildHelicopter] ReplicatedStorage.Shared.Models.HelicopterModel is missing. Is Rojo connected and synced?"
	)
	return
end

--[[ The command bar caches require() for the whole Studio session, so a fresh
     clone is required instead, then destroyed. ]]
local copy = source:Clone()
copy.Parent = ServerStorage
local ok, HelicopterModel = pcall(require, copy)
copy:Destroy()
if not ok then
	warn("[BuildHelicopter] HelicopterModel failed to load: " .. tostring(HelicopterModel))
	return
end

local model = HelicopterModel.build()
-- The built-in's door and seats, kept by this copy until somebody moves them (see the top).
model:SetAttribute("FL_BuiltInFit", true)

local camera = workspace.CurrentCamera
local look = camera.CFrame.LookVector
local flat = Vector3.new(look.X, 0, look.Z)
if flat.Magnitude < 0.01 then
	flat = Vector3.new(0, 0, -1)
end
flat = flat.Unit
local probe = camera.CFrame.Position + flat * 45
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { model }
local hit = workspace:Raycast(probe + Vector3.new(0, 200, 0), Vector3.new(0, -1000, 0), params)
local ground = if hit then hit.Position else Vector3.new(probe.X, 0, probe.Z)

--[[ The open door is on the model's -X side. Turning -X toward the camera,
     then 35 degrees on, shows the door and the nose together. ]]
local yaw = math.atan2(-flat.Z, flat.X) + math.rad(35)
model:PivotTo(CFrame.new(ground) * CFrame.Angles(0, yaw, 0))

if LIT then
	local lens = model:FindFirstChild("Searchlight", true)
	if lens then
		for _, light in lens:GetChildren() do
			if light:IsA("Light") then
				light.Enabled = true
			end
		end
		if lens:IsA("BasePart") then
			lens.Material = Enum.Material.Neon
		end
	end
	for _, name in { "Rotor Blur", "Tail Rotor Blur" } do
		local blur = model:FindFirstChild(name, true)
		if blur and blur:IsA("BasePart") then
			blur.Transparency = 0.8
		end
	end
end

model.Parent = workspace
Selection:Set({ model })
print(
	string.format(
		"[BuildHelicopter] Built the helicopter at %.0f, %.0f, %.0f. Press F to frame it. To make it the game's, "
			.. "edit it, then move it into ReplicatedStorage > Assets > Objectives and name it Helicopter.",
		ground.X,
		ground.Y,
		ground.Z
	)
)
