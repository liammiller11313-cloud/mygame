--!nonstrict
--[[
	GunFacingProbe — which way does the game think each weapon points, and do
	first person, a teammate's hands and the hotbar picture all agree?

	Press Play, set the COMMAND BAR to Server, paste this and press Enter. It
	reads and prints; it changes nothing. Send the whole Output.

	── WHY THIS EXISTS ─────────────────────────────────────────────────────────
	The alpha61 tester found guns held upside down (AK12, M4A1) and backwards
	(HK416D, M24), and a teammate's copy of the same gun turned a different way
	again. A gun's direction is worked out from its model, and it is worked out
	twice: by the client, from the copy in Assets.Viewmodels (first person) or
	Assets.Weapons (the hotbar picture), and by the server, on the copy it
	prepares for everyone else's screen. This prints all the answers side by
	side, so one correction can be chosen that is right in all of them.

	── WHAT IT PRINTS ──────────────────────────────────────────────────────────
	One line per weapon, [GunFacing], with every direction given as an axis of
	the model's own pivot (+Y means "along the pivot's up"):
	  TILE    the barrel and the up side the hotbar picture uses
	  FIRST   the same for first person's copy ("same" when it is one model)
	  SERVER  the same for the server's prepared copy, from its Grip
	  THREE   AGREE or DIFFER, the answer this script is for
	  parts, size, the hold part, and any Muzzle or Grip of the model's own
	  reach   how far the model stands out from the line of its barrel on each
	          side: a magazine and a pistol grip hang on the longest side, so
	          that side is really DOWN. Blank for a gun made of one mesh.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModelFacing = require(Shared.Util.ModelFacing)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local GRIPS = { "Grip", "GripAttachment", "RightGripAttachment", "HandGrip" }
local AXES = {
	{ "+X", Vector3.xAxis },
	{ "-X", -Vector3.xAxis },
	{ "+Y", Vector3.yAxis },
	{ "-Y", -Vector3.yAxis },
	{ "+Z", Vector3.zAxis },
	{ "-Z", -Vector3.zAxis },
}

local function axis(v)
	if not v then
		return "?"
	end
	local unit = v.Unit
	for _, entry in AXES do
		if unit:Dot(entry[2]) > 0.94 then
			return entry[1]
		end
	end
	return string.format("(%.2f %.2f %.2f)", unit.X, unit.Y, unit.Z)
end

local function normalise(name)
	return string.lower((string.gsub(name, "[%s%-_%.]", "")))
end

local function modelOf(entry)
	if not entry then
		return nil
	end
	if entry:IsA("Folder") then
		return entry:FindFirstChildOfClass("Model") or entry:FindFirstChildOfClass("Tool")
	end
	return if entry:IsA("Model") or entry:IsA("Tool") then entry else nil
end

local function find(folder, names)
	if not folder then
		return nil
	end
	for _, name in names do
		local found = modelOf(folder:FindFirstChild(name))
		if found then
			return found
		end
	end
	for _, child in folder:GetChildren() do
		for _, name in names do
			if normalise(child.Name) == normalise(name) then
				return modelOf(child)
			end
		end
	end
	return nil
end

local function partsOf(model)
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	return parts
end

local function largest(model)
	local best, volume = nil, -1
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local v = part.Size.X * part.Size.Y * part.Size.Z
			if v > volume then
				best, volume = part, v
			end
		end
	end
	return best
end

local function grip(model)
	local best, rank = nil, math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("Attachment") and d.Parent and d.Parent:IsA("BasePart") then
			local r = table.find(GRIPS, d.Name)
			if r and r < rank then
				best, rank = d, r
			end
		end
	end
	return best
end

-- The client's own rule (ItemIcon.weaponFrame, ViewmodelController.pinPivot), without any modelRotation.
local function clientAxes(model)
	local pivot = model:GetPivot()
	local held = grip(model)
	if held then
		local frame = pivot:ToObjectSpace(held.WorldCFrame)
		return frame.LookVector, frame.UpVector, "its own " .. held.Name
	end
	local handle = model:FindFirstChild("Handle")
	local host = model.PrimaryPart or (handle and handle:IsA("BasePart") and handle) or largest(model)
	local forward = ModelFacing.forwardOf(model, host, pivot)
	local guessed = ModelFacing.LastWasGuess
	if ModelFacing.isForward(forward) then
		return -Vector3.zAxis, Vector3.yAxis, if forward then "a Muzzle" else "assumed"
	end
	local up = if math.abs(forward.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
	return forward, up, if guessed then "longest side" else "a Muzzle"
end

local function reach(model, forward)
	local pivot = model:GetPivot()
	local parts, front, back = {}, -math.huge, math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local at = pivot:PointToObjectSpace(part.CFrame.Position)
			local along = at:Dot(forward)
			front, back = math.max(front, along), math.min(back, along)
			table.insert(parts, { part = part, at = at, along = along })
		end
	end
	if #parts < 4 or front - back < 0.05 then
		return ""
	end
	local line, n = Vector3.zero, 0
	for _, p in parts do
		if p.along > front - (front - back) * 0.2 then
			line, n = line + (p.at - forward * p.along), n + 1
		end
	end
	line /= math.max(n, 1)
	local out = {}
	for _, entry in AXES do
		if math.abs(entry[2]:Dot(forward)) < 0.3 then
			local far = 0
			for _, p in parts do
				local size = p.part.CFrame:VectorToObjectSpace(pivot:VectorToWorldSpace(entry[2]))
				local half = (
					math.abs(size.X) * p.part.Size.X
					+ math.abs(size.Y) * p.part.Size.Y
					+ math.abs(size.Z) * p.part.Size.Z
				) / 2
				far = math.max(far, (p.at - line):Dot(entry[2]) + half)
			end
			table.insert(out, string.format("%s %.2f", entry[1], far))
		end
	end
	return " | reach " .. table.concat(out, " ")
end

local assets = ReplicatedStorage:FindFirstChild("Assets")
local kept = ServerStorage:FindFirstChild("Assets")
local prepared = ServerStorage:FindFirstChild("FL_Templates")

local function show(id, definition)
	local names = { definition.modelName or id, id, definition.displayName or id }
	local world = find(assets and assets:FindFirstChild("Weapons"), names)
	local first = find(assets and assets:FindFirstChild("Viewmodels"), names)
	local where = if world then "ReplicatedStorage" else nil
	if not world then
		world = find(kept and kept:FindFirstChild("Weapons"), names)
		where = if world then "ServerStorage" else "no model"
	end
	local server = find(prepared and prepared:FindFirstChild("Weapons"), { id })
	if not world then
		print(string.format("[GunFacing] %s | %s", id, where))
		return
	end
	if world:IsA("Tool") then
		print(string.format("[GunFacing] %s | a Tool, held by Roblox's own Grip | %s", id, where))
		return
	end

	local forward, up, why = clientAxes(world)
	local tile = axis(forward) .. " up " .. axis(up)
	local firstText = "same"
	if first and first ~= world then
		if first:IsA("Model") then
			local f, u, w = clientAxes(first)
			firstText = axis(f) .. " up " .. axis(u) .. " (" .. w .. ")"
		else
			firstText = "a " .. first.ClassName
		end
	end
	local serverText, agree = "not found", "?"
	if server and server:IsA("Model") then
		local held = grip(server)
		if held then
			local frame = server:GetPivot():ToObjectSpace(held.WorldCFrame)
			--[[ The prepared copy's pivot is its handle, so its Grip is read
			     against one part both copies have: the biggest, found by its
			     place in the list, which a clone keeps even if it was scaled. ]]
			local reference, twin = largest(world), nil
			local mine, theirs = partsOf(world), partsOf(server)
			local index = table.find(mine, reference)
			if index and theirs[index] and theirs[index].Name == reference.Name then
				twin = theirs[index]
				local inTwin = twin.CFrame:ToObjectSpace(held.WorldCFrame)
				frame = world:GetPivot():ToObjectSpace(reference.CFrame * inTwin)
			end
			serverText = axis(frame.LookVector)
				.. " up "
				.. axis(frame.UpVector)
				.. (if twin then "" else " (unmatched)")
			agree = if frame.LookVector:Dot(forward) > 0.9 and frame.UpVector:Dot(up) > 0.9
				then "AGREE"
				else "DIFFER"
		end
	end

	local count, meshes = 0, 0
	for _, d in world:GetDescendants() do
		if d:IsA("BasePart") then
			count += 1
			meshes += if d:IsA("MeshPart") then 1 else 0
		end
	end
	local low, high = ModelFacing.extents(world, world:GetPivot())
	local size = high - low
	local own = {}
	for _, d in world:GetDescendants() do
		if
			d:IsA("Attachment") and (table.find(GRIPS, d.Name) or table.find(ModelFacing.MuzzleNames, d.Name))
		then
			table.insert(own, d.Name)
		end
	end
	local handle = world:FindFirstChild("Handle", true)
	print(
		string.format(
			"[GunFacing] %s | TILE %s (%s) | FIRST %s | SERVER %s | %s | %d parts %d mesh | size %.2f %.2f %.2f | hold %s%s | own %s%s%s",
			id,
			tile,
			why,
			firstText,
			serverText,
			agree,
			count,
			meshes,
			size.X,
			size.Y,
			size.Z,
			if world.PrimaryPart then "PrimaryPart" elseif handle then "Handle" else "none",
			if where == "ReplicatedStorage" then "" else " | in " .. where,
			if #own > 0 then table.concat(own, ",") else "none",
			if definition.modelRotation then " | modelRotation " .. tostring(definition.modelRotation) else "",
			reach(world, forward)
		)
	)
end

local ids = {}
for id in WeaponConfig.all() do
	table.insert(ids, id)
end
table.sort(ids)
for _, id in ids do
	local definition = WeaponConfig.get(id)
	if definition then
		local ok, err = pcall(show, id, definition)
		if not ok then
			print(string.format("[GunFacing] %s | error: %s", id, tostring(err)))
		end
	end
end
print(string.format("[GunFacing] done: %d weapons", #ids))
