--!nonstrict
--[[
	GunShapes — every gun of the place in rows, to be saved as one file.

	Do NOT press Play. Paste this into the COMMAND BAR and press Enter. Copies of everything in
	Assets.Weapons stand in rows near the middle of the world, in a model called GunShapes that
	is selected already. In the Explorer, right-click it, choose Export Selection... (in a newer
	Studio it can be under Save / Export) and save it into a new folder. The Output says which
	gun stands where: copy those lines as well.

	Paste this a second time and the rows are gone. Do that before you save the place.

	It only copies. The models in the folder are not touched, and the copies carry no scripts.

	── WHY ─────────────────────────────────────────────────────────────────────
	The guns made for this game in Blender are to be these very guns, with better details, and
	whoever models them has never seen the folder: it is only in the place. The file has their
	shape to the last bolt. Their colours are in the pictures of GunPhotos, because the file
	does not always bring them along.
]]
local NAME = "GunShapes"
local A_ROW = 6 -- guns beside each other
local APART = 14 -- studs from the middle of one to the middle of the next
local FIRST = Vector3.new(-35, 12, 0)
local UNSEEN = 0.95 -- a part this clear is a grip or a box to hit, and no part of the picture

local old = workspace:FindFirstChild(NAME)
if old then
	old:Destroy()
	print("[GunShapes] the rows are gone.")
	return
end
if game:GetService("RunService"):IsRunning() then
	warn("[GunShapes] press Stop first, then paste this again.")
	return
end

local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	or game:GetService("ServerStorage"):FindFirstChild("Assets")
local weapons = assets and assets:FindFirstChild("Weapons")
assert(weapons, "[GunShapes] there is no Assets.Weapons in ReplicatedStorage or ServerStorage")

local list = weapons:GetChildren()
table.sort(list, function(a, b)
	return a.Name < b.Name
end)

-- Takes out what nobody sees, and leaves what hangs on it.
local function clean(model: Model)
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			if item.Transparency >= UNSEEN then
				for _, child in item:GetChildren() do
					if child:IsA("BasePart") or child:IsA("Model") then
						child.Parent = item.Parent
					end
				end
				item:Destroy()
			end
		end
	end
end

-- "Metal 27 42 53 x4": what it is made of, the largest first.
local function made(model: Model): (string, number)
	local kinds, parts = {}, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			parts += 1
			local color = part.Color
			local key = string.format(
				"%s %d %d %d",
				part.Material.Name,
				math.round(color.R * 255),
				math.round(color.G * 255),
				math.round(color.B * 255)
			)
			local kind = kinds[key] or { key = key, count = 0, room = 0 }
			kind.count += 1
			kind.room += part.Size.X * part.Size.Y * part.Size.Z
			kinds[key] = kind
		end
	end
	local sorted = {}
	for _, kind in kinds do
		table.insert(sorted, kind)
	end
	table.sort(sorted, function(a, b)
		return a.room > b.room
	end)
	local said = {}
	for index = 1, math.min(#sorted, 6) do
		table.insert(said, string.format("%s x%d", sorted[index].key, sorted[index].count))
	end
	return table.concat(said, ", "), parts
end

local holder = Instance.new("Model")
holder.Name = NAME
local shown = 0
for _, gun in list do
	-- In a Model of its own, because one of them may be a single mesh, a folder or a Tool.
	local model = Instance.new("Model")
	model.Name = gun.Name
	gun:Clone().Parent = model
	clean(model)
	local what, parts = made(model)
	if parts == 0 then
		model:Destroy()
		continue
	end
	-- Moved and never turned or scaled: the file is to say how large and which way round it is.
	local at = FIRST + Vector3.new(shown % A_ROW * APART, shown // A_ROW * APART, 0)
	local box, size = model:GetBoundingBox()
	model:PivotTo(model:GetPivot() + (at - box.Position))
	model.Parent = holder
	shown += 1
	print(
		string.format(
			"[GunShapes] %d. %s at (%d, %d, %d), %.2f x %.2f x %.2f, %d parts: %s",
			shown,
			gun.Name,
			at.X,
			at.Y,
			at.Z,
			size.X,
			size.Y,
			size.Z,
			parts,
			what
		)
	)
end
holder.Parent = workspace

pcall(function()
	game:GetService("Selection"):Set({ holder })
	game:GetService("ChangeHistoryService"):SetWaypoint(NAME)
end)
print(
	string.format(
		"[GunShapes] %d guns. Right-click %s in the Explorer, Export Selection..., then paste this again to clear them away.",
		shown,
		NAME
	)
)
