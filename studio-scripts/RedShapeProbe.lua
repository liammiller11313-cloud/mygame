--[[
	RedShapeProbe — finds the large red see-through shape the alpha60 tester saw
	in the Last Light frame (a straight-edged red sheet over the ground and the
	zombies, and a pale panel behind the gun). Not part of the game, and Rojo
	does not sync this folder: paste ONE step at a time into the Studio command
	bar, with the command bar set to CLIENT (Test tab: Current: Client).

	SETUP: a Classic round. In the SERVER command bar:
		workspace:SetAttribute("FL_DebugTest", "LastLight")
	Stand outside the band, about 20 studs from the flare, facing it, with
	zombies about (as in the alpha60 picture).

	If the shape shows:
	  (0) Without walking, turn slowly left and right. Does it keep to its patch
	      of ground, or keep its place on the screen?
	  Then STEP A, and send its whole Output.
	  Then steps 1 to 6, one at a time, looking after each. Stop at the first
	  one that makes the shape go, and say its number.
	  Step 7 only if none of them did.
]]

-- ── STEP A: list everything see-through near the camera ─────────────────────
local e = workspace.CurrentCamera.CFrame.Position
local me = game.Players.LocalPlayer.Character
local cam = workspace.CurrentCamera
local function at(d)
	local p = d.Parent
	if d:IsA("BasePart") then
		return d.Position
	end
	if d:IsA("Beam") then
		return d.Attachment0 and d.Attachment0.WorldPosition
	end
	if p and p:IsA("Attachment") then
		return p.WorldPosition
	end
	if p and p:IsA("BasePart") then
		return p.Position
	end
	if d:IsA("PVAdornment") and d.Adornee and d.Adornee:IsA("BasePart") then
		return d.Adornee.Position
	end
	return nil
end
for _, d in workspace:GetDescendants() do
	local p = at(d)
	local near = p and (p - e).Magnitude < 80 + (if d:IsA("BasePart") then d.Size.Magnitude / 2 else 0)
	if d:IsA("BasePart") then
		local seeThrough = (d.Transparency > 0 and d.Transparency < 1)
			or d.Material == Enum.Material.Neon
			or d.Material == Enum.Material.Glass
			or d.Material == Enum.Material.ForceField
		if (near and seeThrough) or (me and d:IsDescendantOf(me)) or d:IsDescendantOf(cam) then
			print(
				d.ClassName,
				d:GetFullName(),
				"T",
				d.Transparency,
				"LTM",
				d.LocalTransparencyModifier,
				d.Material.Name,
				d.Size,
				d.Color
			)
		end
	elseif d:IsA("Highlight") then
		if d.Enabled then
			print(
				"Highlight",
				d:GetFullName(),
				d.Adornee and d.Adornee:GetFullName(),
				d.FillColor,
				d.FillTransparency,
				d.DepthMode.Name
			)
		end
	elseif
		near
		and (
			d:IsA("ParticleEmitter")
			or d:IsA("Beam")
			or d:IsA("Trail")
			or d:IsA("GuiBase3d")
			or d:IsA("Decal")
			or d:IsA("SurfaceGui")
		)
	then
		print(d.ClassName, d:GetFullName())
	end
end

-- ── STEP 1: Last Light's own pieces ─────────────────────────────────────────
local f = workspace:FindFirstChild("FL_Extraction")
for _, d in (if f then f:GetDescendants() else {}) do
	if d:IsA("Beam") or d:IsA("Light") or d:IsA("ParticleEmitter") then
		d.Enabled = false
	end
	if d:IsA("ParticleEmitter") then
		d:Clear()
	end
	if d:IsA("GuiBase3d") then
		d.Visible = false
	end
	if d:IsA("BasePart") then
		d.LocalTransparencyModifier = 1
	end
end

-- ── STEP 2: outlines (every Highlight) ──────────────────────────────────────
for _, r in { workspace, game.Players.LocalPlayer.PlayerGui } do
	for _, d in r:GetDescendants() do
		if d:IsA("Highlight") then
			d.Parent = nil
		end
	end
end

-- ── STEP 3: see-through, Neon and glass parts near you ──────────────────────
local e = workspace.CurrentCamera.CFrame.Position
for _, d in workspace:GetDescendants() do
	if
		d:IsA("BasePart")
		and (d.Position - e).Magnitude < 80 + d.Size.Magnitude / 2
		and (
			(d.Transparency > 0 and d.Transparency < 1)
			or d.Material == Enum.Material.Neon
			or d.Material == Enum.Material.Glass
			or d.Material == Enum.Material.ForceField
		)
	then
		d.LocalTransparencyModifier = 1
	end
end

-- ── STEP 4: every particle, beam and trail ──────────────────────────────────
for _, d in workspace:GetDescendants() do
	if d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then
		d.Enabled = false
		if d:IsA("ParticleEmitter") then
			d:Clear()
		end
	end
end

-- ── STEP 5: adornments, decals, textures and surface labels ─────────────────
for _, r in { workspace, game.Players.LocalPlayer.PlayerGui } do
	for _, d in r:GetDescendants() do
		if d:IsA("GuiBase3d") then
			d.Visible = false
		elseif d:IsA("SurfaceGui") or d:IsA("BillboardGui") then
			d.Enabled = false
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = 1
		end
	end
end

-- ── STEP 6: your own gun, arms and body ─────────────────────────────────────
-- Some come straight back; say whether the shape flickers with them.
for _, d in workspace.CurrentCamera:GetDescendants() do
	if d:IsA("BasePart") or d:IsA("Decal") then
		d.LocalTransparencyModifier = 1
	end
end
local c = game.Players.LocalPlayer.Character
for _, d in (if c then c:GetDescendants() else {}) do
	if d:IsA("BasePart") or d:IsA("Decal") then
		d.LocalTransparencyModifier = 1
	end
end

-- ── STEP 7: only if none of the above made it go ────────────────────────────
-- Stop, start again, press Z to aim the turret ability at the ground, and say
-- whether a red see-through shape like it appears with the turret's ghost.
-- Also look in ReplicatedStorage > Assets > Abilities > Turret and say whether
-- it has a large part in it (a ghost turns every part of the turret, invisible
-- ones included, into see-through red).
