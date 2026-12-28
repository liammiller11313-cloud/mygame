--[[
	paints_bench — the drawer with the six cans of THE LONG NIGHT: each has a painted tin beside it that shows its own pattern
	in its own two colors, and under the tags lie the coats the gun on the mat will wear: the paint's own when Paint-3 was
	imported, else the older one it is like. cards=1 says where every piece of the tins lies, for whoever wants to draw them.
]]

local Storage = game:GetService("ReplicatedStorage")
local Smith = require(moduleAt("shared/Config/GunsmithConfig"))
local GunPaint = require(moduleAt("shared/Util/GunPaint"))
local Ahead = require(moduleAt("client/UI/Gunsmith/Ahead"))
local Drawer = require(moduleAt("client/UI/Gunsmith/Drawer"))

local six = {}
for _, id in Smith.PaintOrder do
	if Smith.Paints[id].like then
		table.insert(six, id)
	end
end
expect(#six == 6, "six paints with a pattern of their own (%d)", #six)

local OLD = { "Solid", "Blotch", "Tiger", "Wally", "Gold", "Gilt" }
local NEW = {}
for _, id in six do
	table.insert(NEW, Smith.Paints[id].pattern)
end

local function coats(...)
	local folder = Storage:FindFirstChild("FL_Coats")
	if folder then
		folder:Destroy()
	end
	folder = newInstance("Folder")
	folder.Name = "FL_Coats"
	for _, patterns in { ... } do
		for _, gun in { "M4A1", "DualBerettasL", "DualBerettasR" } do
			for _, pattern in patterns do
				local part = newInstance("MeshPart")
				part.Name = `PT_{gun}_{pattern}`
				part.Size = Vector3.new(0.9, 0.9, 0.05)
				newInstance("SurfaceAppearance").Parent = part
				part.Parent = folder
			end
		end
	end
	folder.Parent = Storage
end

local function names(list)
	local out = {}
	for _, part in list do
		out[part.Name] = (out[part.Name] or 0) + 1
		expect(math.max(part.Size.X, part.Size.Y, part.Size.Z) < 0.06, "%s is small", part.Name)
	end
	return out
end

-- What is fetched, by what is there.
expect(#Ahead.coats("M4A1") == 0, "without any file there is nothing to fetch")
coats(OLD)
local had = names(Ahead.coats("M4A1"))
expect(
	had.PT_M4A1_Tiger == 1 and had.PT_M4A1_Blotch == 1,
	"without Paint-3 the older coats are fetched, once each"
)
for _, pattern in NEW do
	expect(not had["PT_M4A1_" .. pattern], "and %s is not asked for", pattern)
end
coats(OLD, NEW)
had = names(Ahead.coats("M4A1"))
for _, pattern in NEW do
	expect(had["PT_M4A1_" .. pattern] == 1, "with it %s is fetched, once", pattern)
end
expect(had.PT_M4A1_Gilt == 1 and not had.PT_M4A1_Gold, "the gold is the one with the reflections")
local pair = Ahead.coats("DualBerettas", six, 12)
had = names(pair)
expect(#pair == 12, "of a pair no more than there is room for (%d)", #pair)
for _, pattern in NEW do
	expect(
		had["PT_DualBerettasL_" .. pattern] == 1 and had["PT_DualBerettasR_" .. pattern] == 1,
		"%s first, on both",
		pattern
	)
end

-- The drawer itself.
local world = newInstance("Folder")
world.Parent = workspace
for _, gun in { "M4A1", "DualBerettas" } do
	local drawer = Drawer.new(world, CFrame.identity)
	local list = {}
	for _, id in six do
		table.insert(list, { id = id, kind = "Paint", weaponId = gun })
	end
	drawer:set(list, true)
	expect(#drawer.items == 6, "six cans in the drawer")
	expect(#drawer.under <= 12, "two coats to a tag at most (%d)", #drawer.under)
	for _, item in drawer.items do
		local paint = Smith.Paints[item.id]
		local tin = item.stays[1].piece
		local first, second, count = 0, 0, 0
		for _, part in tin:GetDescendants() do
			if part:IsA("BasePart") then
				count += 1
				first += if part.Color == paint.first then 1 else 0
				second += if part.Color == paint.second then 1 else 0
			end
		end
		expect(first > 0 and second > 0, "%s: the tin has both colors (%d, %d)", item.id, first, second)
		expect(count < 110, "%s: a tin is not a town (%d pieces)", item.id, count)
	end
	drawer:set(nil, true)
	expect(#drawer.items == 0, "and it is empty when it is shut")
end

-- The tins as they are made, in their own frame.
if CFG.extra.cards then
	local drawer = Drawer.new(world, CFrame.identity)
	for _, id in six do
		drawer:set({ { id = id, kind = "Paint" } }, true)
		local item = drawer.items[1]
		local tin = item.stays[1].piece
		for _, part in tin:GetDescendants() do
			if part:IsA("BasePart") then
				local at = tin:GetPivot():ToObjectSpace(part.CFrame)
				local k = 1 / item.size
				local round = part.Shape == Enum.PartType.Cylinder
				local size = if round then Vector3.new(part.Size.Y, part.Size.X, part.Size.Z) else part.Size
				print(
					string.format(
						"TIN %s %s %.4f %.4f %.4f %.4f %.4f %.3f %d %d %d",
						id,
						if round then "o" else "b",
						at.X * k,
						at.Y * k,
						at.Z * k,
						size.X * k,
						size.Z * k,
						if round then 0 else math.atan2(-at.RightVector.Z, at.RightVector.X),
						part.Color.R * 255 + 0.5,
						part.Color.G * 255 + 0.5,
						part.Color.B * 255 + 0.5
					)
				)
			end
		end
	end
end
-- (What it is laid on with is asked of one place only.)
expect(GunPaint.worn("M4A1", Smith.Paints.RainPaint) == "Rain", "with Paint-3 the gun wears the paint's own")
