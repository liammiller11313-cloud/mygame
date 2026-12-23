--!nonstrict
--[[
	GunFacingProbe — which way does the game hold each weapon, and do the hotbar
	picture, first person and a teammate's hands all say the same?

	Press Play, set the COMMAND BAR to Server, paste this and press Enter. It
	reads and prints; it changes nothing. Send the whole Output.

	── WHY THIS EXISTS ─────────────────────────────────────────────────────────
	The alpha61 tester found guns held upside down (AK12, M4A1) and backwards
	(HK416D, M24), and a teammate's copy of the same gun turned a different way
	again. Each place that draws a gun worked its direction out for itself. This
	script printed all three answers side by side, and the corrections in
	WeaponConfig (modelRotation) were chosen from what it said.

	They take one answer now, from Shared/Util/ModelFacing, and this asks the same
	function. So every weapon should say AGREE. One that says DIFFER has two
	copies of its model in the place that are built differently: the one in
	Assets.Weapons and the one in Assets.Viewmodels.

	AGREE means the three match. It does not mean they are RIGHT: a gun can be
	upside down in all three. Compare the directions with the model in Studio, or
	run IconSheet and look.

	── WHAT IT PRINTS ──────────────────────────────────────────────────────────
	One line per weapon, [GunFacing], with every direction given as an axis of
	the artist's model's own pivot (+Y means "along the pivot's up"), corrections
	included:
	  HOTBAR  the barrel, and the side that is up, on the hotbar tile
	  FIRST   the same in first person, and which copy that reads: "own copy" is
	          the one in Assets.Viewmodels, "server's" the one the game prepared
	  FRIEND  the same in a teammate's hands
	          then AGREE or DIFFER, the answer this script is for
	  by      what decided it, and the correction on top of that
	  long    how long a teammate's copy is from muzzle to butt, in studs. The rifles
	          are 3.5 to 7.5 and the pistols about 1.5. One far outside that was built
	          at another scale: give it a WeaponConfig.worldLength
	  hand    where the hand is: 0% is the muzzle and 100% the butt, then how far
	          below the middle of the gun. A long gun should be near 64%, but the
	          RPG-7 near 49% and its Walrus Spec near 36%: see HOLD_BACK
	  muzzle  where the flash leaves a teammate's copy, on the same scale: it
	          should be near 0%
	  parts, size, the part it is held by, and any Muzzle or Grip of its own
	  reach   how far the model stands out from the line of its barrel on each
	          side: a magazine and a pistol grip hang on the longest side, so
	          that side is usually DOWN. Blank for a gun made of one mesh
	The dual pistols get a line for each gun. The four Classic Tools are held by
	Roblox itself and only say so.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModelFacing = require(Shared.Util.ModelFacing)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local TAG = "[GunFacing]"

local function numbers(v)
	return string.format("%g, %g, %g", v.X, v.Y, v.Z)
end

local function normalise(name)
	return string.lower((string.gsub(name, "[%s%-_%.]", "")))
end

local function modelOf(entry)
	if not entry then
		return nil
	end
	if entry:IsA("Folder") then
		return entry:FindFirstChildWhichIsA("Model")
	end
	return if entry:IsA("Model") then entry else nil -- a Tool is a Model too
end

-- The game's own lookup: each name exactly, then each name loosely.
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

-- Whether the game prepared this copy. It marks the Grip of every one it does.
local function isPrepared(model)
	for _, d in if model then model:GetDescendants() else {} do
		if d:IsA("Attachment") and d.Name == "Grip" and d:GetAttribute(ModelFacing.TurnedAttribute) then
			return true
		end
	end
	return false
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

local function largest(parts)
	local best, volume = nil, -1
	for _, part in parts do
		local v = part.Size.X * part.Size.Y * part.Size.Z
		if v > volume then
			best, volume = part, v
		end
	end
	return best
end

--[[ `frame`, a place in the world as `copy` stands, moved to where it is on
     `raw`: by the biggest part of the one and the same part of the other, found
     by its place in the list, which a clone keeps. Nil when they are not copies
     of one model. ]]
local function onRaw(raw, copy, frame)
	if raw == copy then
		return frame
	end
	local mine, theirs = partsOf(raw), partsOf(copy)
	local reference = largest(mine)
	local twin = theirs[table.find(mine, reference) or 0]
	if not reference or not twin or twin.Name ~= reference.Name then
		return nil
	end
	return reference.CFrame * twin.CFrame:ToObjectSpace(frame)
end

--[[ How one place holds one gun: the frame on the raw model, and in words. `gun`
     is the model itself, or one gun of a pair. ]]
local function heldLike(raw, gun, pivot, rotation, handle)
	if not gun then
		return nil, "no model"
	end
	local reading = ModelFacing.read(gun, rotation, handle)
	if not reading then
		return nil, "no parts"
	end
	local frame = onRaw(raw, gun, reading.frame)
	if not frame then
		return nil, "another model"
	end
	local at = pivot:ToObjectSpace(frame)
	return frame, ModelFacing.axisName(at.LookVector) .. " top " .. ModelFacing.axisName(at.UpVector), reading
end

local function same(a, b)
	return a and b and a.LookVector:Dot(b.LookVector) > 0.99 and a.UpVector:Dot(b.UpVector) > 0.99
end

-- How long the server's copy is, and where the hand and the muzzle are on it, as shares of that from the front.
local function ends(gun, reading)
	if not gun or not reading then
		return ""
	end
	local frame = reading.frame
	local low, high = ModelFacing.extents(gun, frame)
	local length = math.max(high.Z - low.Z, 0.01)
	local middle = (low.Y + high.Y) * 0.5
	local text = string.format(
		" | long %.1f | hand %d%% back, %.2f %s",
		length,
		math.round(-low.Z / length * 100),
		math.abs(middle),
		if middle < 0 then "above" else "below"
	)
	for _, d in gun:GetDescendants() do
		if d:IsA("Attachment") and d.Name == "Muzzle" then
			local at = frame:PointToObjectSpace(d.WorldPosition)
			return text .. string.format(" | muzzle %d%%", math.round((at.Z - low.Z) / length * 100))
		end
	end
	return text .. " | no muzzle"
end

local function reach(model, frame, pivot)
	local parts, front, back = {}, -math.huge, math.huge
	local forward = frame.LookVector
	for _, part in partsOf(model) do
		if part.Transparency < 1 then
			local along = part.CFrame.Position:Dot(forward)
			front, back = math.max(front, along), math.min(back, along)
			table.insert(parts, { part = part, along = along })
		end
	end
	if #parts < 4 or front - back < 0.05 then
		return ""
	end
	local line, n = Vector3.zero, 0
	for _, p in parts do
		if p.along > front - (front - back) * 0.2 then
			line, n = line + (p.part.CFrame.Position - forward * p.along), n + 1
		end
	end
	line /= math.max(n, 1)
	local out = {}
	for _, side in
		{
			{ "top", frame.UpVector },
			{ "bottom", -frame.UpVector },
			{ "right", frame.RightVector },
			{ "left", -frame.RightVector },
		}
	do
		local far = 0
		for _, p in parts do
			local size = p.part.CFrame:VectorToObjectSpace(side[2])
			local half = (
				math.abs(size.X) * p.part.Size.X
				+ math.abs(size.Y) * p.part.Size.Y
				+ math.abs(size.Z) * p.part.Size.Z
			) / 2
			far = math.max(far, (p.part.CFrame.Position - line):Dot(side[2]) + half)
		end
		table.insert(
			out,
			string.format(
				"%s %.2f (%s)",
				side[1],
				far,
				ModelFacing.axisName(pivot:VectorToObjectSpace(side[2]))
			)
		)
	end
	return " | reach " .. table.concat(out, ", ")
end

local function facts(gun, pivot)
	local parts, meshes, own = partsOf(gun), 0, {}
	for _, part in parts do
		meshes += if part:IsA("MeshPart") then 1 else 0
	end
	for _, d in gun:GetDescendants() do
		if
			d:IsA("Attachment")
			and (table.find(ModelFacing.GripNames, d.Name) or table.find(ModelFacing.MuzzleNames, d.Name))
		then
			table.insert(own, d.Name)
		end
	end
	local low, high = ModelFacing.extents(gun, pivot)
	local size = high - low
	return string.format(
		" | %d parts %d mesh | size %.2f %.2f %.2f | held by %s | own %s",
		#parts,
		meshes,
		size.X,
		size.Y,
		size.Z,
		if gun.PrimaryPart
			then "PrimaryPart"
			elseif gun:FindFirstChild("Handle", true) then "Handle"
			else "its biggest part",
		if #own > 0 then table.concat(own, ",") else "none"
	)
end

local assets = ReplicatedStorage:FindFirstChild("Assets")
local kept = ServerStorage:FindFirstChild("Assets")
local prepared = ServerStorage:FindFirstChild("FL_Templates")
local agreed, differed, tools, unknown = 0, 0, 0, 0

--[[ One gun, as each place draws it. `raw` is the artist's; the other three are
     what the hotbar, first person and the server each read. `handle` picks the
     hold part of one gun of a pair, by its copy. ]]
local function line(label, raw, pivot, rotation, copies, extra)
	local tileAt, tile, why = heldLike(raw, copies.tile, pivot, rotation, copies.tileHandle)
	local firstAt, first = heldLike(raw, copies.first, pivot, rotation, copies.firstHandle)
	local friendAt, friend, served = heldLike(raw, copies.friend, pivot, rotation, copies.friendHandle)
	local verdict = "?"
	if tileAt and firstAt and friendAt then
		if same(tileAt, firstAt) and same(tileAt, friendAt) then
			verdict, agreed = "AGREE", agreed + 1
		else
			verdict, differed = "DIFFER", differed + 1
		end
	else
		unknown += 1
	end
	local rawReading = ModelFacing.read(raw, rotation, copies.rawHandle) or why
	print(
		string.format(
			"%s %s | HOTBAR %s | FIRST %s (%s) | FRIEND %s | %s | by %s%s%s%s%s%s",
			TAG,
			label,
			tile,
			first,
			copies.firstFrom,
			friend,
			verdict,
			if rawReading then rawReading.how else "nothing",
			if rawReading and rawReading.turned then ", then modelRotation " .. numbers(rotation) else "",
			ends(copies.friend, served),
			facts(raw, pivot),
			if tileAt then reach(raw, tileAt, pivot) else "",
			extra
		)
	)
end

local function show(id, definition)
	local names = { definition.modelName or id, id, definition.displayName or id }
	local weapons = assets and assets:FindFirstChild("Weapons")
	local views = assets and assets:FindFirstChild("Viewmodels")
	local tile = find(weapons, names)
	local first = find(views, names)
	--[[ The server keeps its copy to itself when a client can read the artist's,
	     and publishes it under the weapon's id when it cannot. ]]
	local friend = find(prepared and prepared:FindFirstChild("Weapons"), { id })
	if not friend and isPrepared(find(weapons, { id })) then
		friend = find(weapons, { id })
	end
	local raw, where = tile, ""
	if not tile or isPrepared(tile) then
		raw = find(kept and kept:FindFirstChild("Weapons"), names)
		where = if raw then " | in ServerStorage" else " | the game's own shape: no model supplied"
		raw = raw or friend
	end
	if not raw then
		print(string.format("%s %s | no model anywhere", TAG, id))
		unknown += 1
		return
	end
	if definition.nativeTool then
		tools += 1
		print(
			string.format(
				"%s %s | a Tool, held by Roblox by its own Grip%s",
				TAG,
				id,
				if definition.iconRotation
					then " | hotbar picture turned by iconRotation " .. numbers(definition.iconRotation)
					else ""
			)
		)
		return
	end

	local copies = {
		tile = tile,
		first = first or tile,
		friend = friend,
		firstFrom = if not first
			then "the hotbar's copy"
			elseif isPrepared(first) then "server's"
			else "own copy",
	}
	local pivot = raw:GetPivot()
	local rotation = definition.modelRotation
	local halves = if definition.dualWield then ModelFacing.halvesOf(raw) else nil
	if not halves then
		line(id, raw, pivot, rotation, copies, where)
		return
	end
	--[[ A pair, one gun at a time. The server named its halves and kept them in
	     the order they came, so the first child gun of one is the first of
	     another. ]]
	local function gunsIn(model)
		local guns = {}
		for _, child in if model then model:GetChildren() else {} do
			local handle = child:IsA("Model") and child:FindFirstChild("Handle", true)
			if handle and handle:IsA("BasePart") then
				table.insert(guns, { model = child, handle = handle })
			end
		end
		return guns
	end
	local all = {
		raw = gunsIn(raw),
		tile = gunsIn(copies.tile),
		first = gunsIn(copies.first),
		friend = gunsIn(friend),
	}
	for index, gun in all.raw do
		local each = { firstFrom = copies.firstFrom, rawHandle = gun.handle }
		for _, view in { "tile", "first", "friend" } do
			local match = all[view][index]
			each[view] = match and match.model
			each[view .. "Handle"] = match and match.handle
		end
		line(string.format("%s gun %d", id, index), gun.model, gun.handle:GetPivot(), rotation, each, where)
	end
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
			unknown += 1
			print(string.format("%s %s | error: %s", TAG, id, tostring(err)))
		end
	end
end
print(
	string.format(
		"%s done: %d weapons. %d guns AGREE, %d DIFFER, %d Tools are held by Roblox, %d could not be compared",
		TAG,
		#ids,
		agreed,
		differed,
		tools,
		unknown
	)
)
