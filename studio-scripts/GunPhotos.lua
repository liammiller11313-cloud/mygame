--!nonstrict
--[[
	GunPhotos — every gun of the place side by side, big enough for a picture.

	Press Play, set the COMMAND BAR to Server (Test tab, "Current: Server"), paste this and
	press Enter. High over the map stands a gray wall with a copy of every model in
	Assets.Weapons in front of it, seen from the side, all of them 6 studs long, each with its
	name under it. They stand in groups of eight, one picture a group. The Output says how
	many groups there are and where to put the camera.

	It only copies. The models in the folder are not touched, the copies carry no scripts, and
	pressing Stop takes all of it away. IconSheet shows the same guns as small as the hotbar
	draws them.

	── WHY ─────────────────────────────────────────────────────────────────────
	The guns made for this game in Blender are the guns of that folder, one for one, and
	whoever models them has never seen the folder: it is only in the place.
]]
local A_ROW = 4 -- guns beside each other
local ROWS = 2
local LONG = 6 -- studs, whatever the gun has
local APART = Vector3.new(7, 6, 34) -- to the next gun, to the next row, to the next group
local HIGH = 800

local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	or game:GetService("ServerStorage"):FindFirstChild("Assets")
local weapons = assets and assets:FindFirstChild("Weapons")
assert(weapons, "[GunPhotos] there is no Assets.Weapons in ReplicatedStorage or ServerStorage")

local list = weapons:GetChildren()
table.sort(list, function(a, b)
	return a.Name < b.Name
end)

local function stand(size: Vector3, at: Vector3, clear: number): Part
	local part = Instance.new("Part")
	part.Name = "GunPhotos"
	part.Anchored = true
	part.CanCollide = false
	part.Size = size
	part.CFrame = CFrame.new(at)
	part.Transparency = clear
	part.Color = Color3.fromRGB(125, 130, 136)
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = workspace
	return part
end

local shown = 0
for _, gun in list do
	-- In a Model of its own, because one of them may be a single mesh, a folder or a Tool.
	local model = Instance.new("Model")
	model.Name = "GunPhotos"
	local copy = gun:Clone()
	copy.Parent = model
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
		end
	end
	if not model:FindFirstChildWhichIsA("BasePart", true) then
		continue
	end
	-- However it was put away: the box around it goes by the part that gives the smallest one,
	-- which is a part that lies along the gun. (Without a PrimaryPart it goes by the world.)
	local lies: BasePart? = nil
	local least = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			model.PrimaryPart = part
			local _, around = model:GetBoundingBox()
			local room = around.X * around.Y * around.Z
			if room < least - 1e-3 then
				lies, least = part, room
			end
		end
	end
	model.PrimaryPart = lies
	local _, size = model:GetBoundingBox()
	model:ScaleTo(LONG / math.max(size.X, size.Y, size.Z))
	-- Its longest side across the picture, the next one up, the thinnest toward the camera.
	local box, now = model:GetBoundingBox()
	local sides = { { now.X, box.XVector }, { now.Y, box.YVector }, { now.Z, box.ZVector } }
	table.sort(sides, function(a, b)
		return a[1] > b[1]
	end)
	local group = shown // (A_ROW * ROWS)
	local at =
		Vector3.new(shown % A_ROW * APART.X + group * APART.Z, HIGH - shown // A_ROW % ROWS * APART.Y, 0)
	local seen = CFrame.fromMatrix(box.Position, sides[1][2], sides[2][2])
	model:PivotTo(CFrame.new(at) * seen:Inverse() * model:GetPivot())
	model.Parent = workspace

	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(180, 22)
	board.StudsOffsetWorldSpace = Vector3.new(0, -2.5, 0)
	board.AlwaysOnTop = true
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.TextScaled = true
	text.Text = gun.Name
	text.Parent = board
	board.Parent = stand(Vector3.one * 0.1, at, 1)

	if shown % (A_ROW * ROWS) == 0 then
		local lamp = Instance.new("PointLight")
		lamp.Range = 60
		lamp.Brightness = 2
		lamp.Parent = stand(Vector3.one * 0.1, at + Vector3.new(10, 4, 16), 1)
		stand(Vector3.new(APART.Z, 26, 1), at + Vector3.new(10.5, -3, -4), 0)
	end
	shown += 1
end

print(
	string.format(
		"[GunPhotos] %d guns in %d groups. Put the camera at (10, %d, 22) and look along -Z; every "
			.. "next group is %d studs further along +X.",
		shown,
		math.ceil(shown / (A_ROW * ROWS)),
		HIGH - 3,
		APART.Z
	)
)
