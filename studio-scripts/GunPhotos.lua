--!nonstrict
--[[
	GunPhotos — the guns of the place side by side in plain, even light, for pictures that show
	their real shapes and colors.

	Do NOT press Play. Paste this into the COMMAND BAR and press Enter: six guns stand high over
	the map in front of a gray wall, and the camera is there already. Take a picture. Press the
	up arrow in the command bar and Enter again (or paste it again) for the next six. After the
	last ones one more time takes all of it away and puts the light back as it was; the Output says
	so. Do that before you save the place.

	Copies that were left standing are cleared away when it runs again: whatever has been up for
	longer than a quarter of an hour is an old one, and so is a second one beside it. Then it begins
	from the first picture. Every run ends with a line that says how to be rid of them at once.

	Nothing glows and nothing is dark: while it is up, the bloom, the color effects and the haze of
	the place are off, and the wall is one flat gray that no light can brighten.

	It only copies. The models in the folder are not touched, and the copies carry no scripts.
	The guns that are done, and the ones that stay as they are, are left out. That is all of them by
	now, so what is left are the bat, the axe, the knife and the pipe: write a name into ONLY to see
	that one instead.
]]
local ONLY = ""
local LEAVE_OUT = {
	"AKM, AKS-74U, M4A1, HK416D, Shotgun, M9, UMP-45, UMP45, M1911A1, M1911, Sawn-Off, SawnOff, Scene, Guns-1, Guns-2, Guns-3, Guns-4, Guns-5, Guns-6, Guns-7",
	"AK-12, DAO-12, Dual Pistol, Dual Pistols, Flamethrower, Flare Gun, FlintLock, Glock-18, Glock 18, Kriss Vector .45, M1A EBR, M24 Sniper",
	"M249, M60E4, MP7A1, .357 Magnum, (71 Mag) PPSh-41, Tesla Rifle, RPG-7, M1014, Tactical Shotty, M16A4, Mk 18 CQBR, HK416A5",
	"HK417, MK11 Mod 0, Scoped Mk-18, RPG-7 Walrus Spec",
	"ClassicPaintballGun, ClassicRocketLauncher, ClassicSlingshot, ClassicSword, NostalgicPump, Machete",
}

local NAME = "GunPhotos"
local A_ROW, ROWS = 3, 2 -- guns beside each other, and rows of them
local LONG, HIGH = 6, 800 -- studs: how long each is made, and how high over the map
local ACROSS, DOWN, NEXT = 7, 5, 60 -- to the next gun, the next row, the next picture
local OLD = 15 * 60 -- seconds since the last picture: after so long nobody is taking the next one
local GRAY = Color3.fromRGB(122, 126, 131)

local Lighting = game:GetService("Lighting")
local camera = workspace.CurrentCamera
if game:GetService("RunService"):IsRunning() then
	warn("[GunPhotos] press Stop first, then paste this again.")
	return
end

local function plain(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

-- The camera before picture number `at`, so far off that all of it is in the window.
local function look(at: number, of: number)
	local up = math.tan(math.rad(camera.FieldOfView / 2))
	local wide = up * camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	local far = math.max((A_ROW * ACROSS / 2 + 0.3) / wide, (ROWS * DOWN / 2 + 0.6) / up)
	local middle =
		Vector3.new((A_ROW - 1) * ACROSS / 2 + (at - 1) * NEXT, HIGH - (ROWS - 1) * DOWN / 2 - 0.3, 0)
	camera.CameraType = Enum.CameraType.Fixed
	camera.CFrame = CFrame.lookAt(middle + Vector3.new(0, 0, far), middle)
	camera.Focus = CFrame.new(middle)
	print(
		string.format(
			"[GunPhotos] picture %d of %d. Take it, then press the up arrow in the command bar and Enter for %s.",
			at,
			of,
			if at < of then "the next one" else "putting everything back"
		)
	)
	print(
		string.format(
			'[GunPhotos] To remove the copies now: enter  workspace.%s:SetAttribute("Of", 0)  in the command bar, '
				.. "and then this script once more. That puts the light back as well.",
			NAME
		)
	)
end

-- What makes a picture glow, gray or hazy, in the place and on the camera.
local function effects(): { Instance }
	local list: { Instance } = {}
	for _, home in { Lighting, camera } :: { Instance } do
		for _, item in home:GetDescendants() do
			if item:IsA("PostEffect") or item:IsA("Atmosphere") then
				table.insert(list, item)
			end
		end
	end
	return list
end
local HAZE = { "Density", "Glare", "Haze" }

-- ── what is up already ──────────────────────────────────────────────────────

-- Takes one of them away, and puts back the light it was put up in.
local function away(old: Instance)
	local light: any = Lighting
	for property, was in old:GetAttributes() do
		if property ~= "At" and property ~= "Of" and property ~= "Seen" then
			light[property] = was
		end
	end
	for _, item in effects() :: { any } do
		if item:IsA("PostEffect") and item:GetAttribute(NAME) then
			item.Enabled = true
		elseif item:IsA("Atmosphere") then
			for _, property in HAZE do
				item[property] = item:GetAttribute(NAME .. property) or item[property]
				item:SetAttribute(NAME .. property, nil)
			end
		end
		item:SetAttribute(NAME, nil)
	end
	old:Destroy()
end

--[[ The one that is in use, if there is one: the last to be looked at, and not long ago. Every other
     was left standing, and goes. The one that was put up first goes last, because it is the one that
     knows the light of the place; a later one noted the light of the one before it. ]]
local up = {}
for _, item in workspace:GetChildren() do
	if item.Name == NAME then
		table.insert(up, item)
	end
end
local old: Instance? = nil
if #up == 1 and up[1]:GetAttribute("At") and os.time() - (up[1]:GetAttribute("Seen") or 0) < OLD then
	old = up[1]
else
	for index = #up, 1, -1 do
		away(up[index])
	end
	if #up > 0 then
		print("[GunPhotos] cleared away the copies that were left standing the last time.")
	end
end

-- Once more: the next picture, or all of it away.
if old then
	local at, of = old:GetAttribute("At") + 1, old:GetAttribute("Of")
	if at <= of then
		old:SetAttribute("At", at)
		old:SetAttribute("Seen", os.time())
		look(at, of)
		return
	end
	away(old)
	print("[GunPhotos] done: the copies are gone and the light is as it was. You can save the place.")
	return
end

-- ── which guns ──────────────────────────────────────────────────────────────

local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	or game:GetService("ServerStorage"):FindFirstChild("Assets")
local weapons = assets and assets:FindFirstChild("Weapons")
assert(weapons, "[GunPhotos] there is no Assets.Weapons in ReplicatedStorage or ServerStorage")

local out: { [string]: boolean } = {}
for name in string.gmatch(table.concat(LEAVE_OUT, ","), "[^,]+") do
	out[plain(name)] = true
end
local list = {}
for _, gun in weapons:GetChildren() do
	local called = plain(gun.Name)
	local wanted = if ONLY ~= "" then called == plain(ONLY) else not out[called]
	if wanted and (gun:IsA("BasePart") or gun:FindFirstChildWhichIsA("BasePart", true)) then
		table.insert(list, gun)
	end
end
table.sort(list, function(a, b)
	return a.Name < b.Name
end)
assert(#list > 0, "[GunPhotos] there is no gun left to show")

-- ── the light: from above and before them, and the same from every side ─────

local all = Instance.new("Folder")
all.Name = NAME
local EVEN: { [string]: any } = {
	Ambient = Color3.fromRGB(150, 150, 150),
	OutdoorAmbient = Color3.fromRGB(150, 150, 150),
	ColorShift_Top = Color3.new(),
	ColorShift_Bottom = Color3.new(),
	Brightness = 1.6,
	ExposureCompensation = 0,
	GlobalShadows = false,
	FogEnd = 100000,
	ClockTime = 12,
	GeographicLatitude = 45,
}
local lighting: any = Lighting
for property, value in EVEN do
	all:SetAttribute(property, lighting[property])
	lighting[property] = value
end
-- (Whichever way that is: the sun is to be on the camera's side.)
if Lighting:GetSunDirection().Z < 0 then
	Lighting.GeographicLatitude = -45
end
for _, item in effects() :: { any } do
	if item:IsA("PostEffect") then
		if item.Enabled then
			item:SetAttribute(NAME, true)
			item.Enabled = false
		end
	else
		for _, property in HAZE do
			item:SetAttribute(NAME .. property, item[property])
			item[property] = 0
		end
	end
end

-- ── the guns ────────────────────────────────────────────────────────────────

local function stand(size: Vector3, at: Vector3, clear: number): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = false
	part.Size = size
	part.CFrame = CFrame.new(at)
	part.Transparency = clear
	part.Color = GRAY
	part.Parent = all
	return part
end

for index, gun in list do
	-- In a Model of its own, because one of them may be a single mesh, a folder or a Tool.
	local model = Instance.new("Model")
	model.Name = gun.Name
	local copy = gun:Clone()
	copy.Parent = model
	for _, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
		end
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
	local place, group = (index - 1) % (A_ROW * ROWS), (index - 1) // (A_ROW * ROWS)
	local at = Vector3.new(place % A_ROW * ACROSS + group * NEXT, HIGH - place // A_ROW * DOWN, 0)
	local seen = CFrame.fromMatrix(box.Position, sides[1][2], sides[2][2])
	model:PivotTo(CFrame.new(at) * seen:Inverse() * model:GetPivot())
	model.Parent = all

	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(200, 22)
	board.StudsOffsetWorldSpace = Vector3.new(0, -2.35, 0)
	board.AlwaysOnTop = true
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.TextScaled = true
	text.Text = gun.Name
	text.Parent = board
	board.Parent = stand(Vector3.one * 0.1, at, 1)

	if place == 0 then
		local wall = stand(Vector3.new(NEXT, 44, 1), at + Vector3.new(ACROSS, -DOWN / 2, -7), 0)
		local face = Instance.new("SurfaceGui")
		face.Face = Enum.NormalId.Back
		face.LightInfluence = 0
		face.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		face.CanvasSize = Vector2.new(64, 64)
		local flat = Instance.new("Frame")
		flat.Size = UDim2.fromScale(1, 1)
		flat.BorderSizePixel = 0
		flat.BackgroundColor3 = GRAY
		flat.Parent = face
		face.Parent = wall
	end
end

local pictures = math.ceil(#list / (A_ROW * ROWS))
all:SetAttribute("At", 1)
all:SetAttribute("Of", pictures)
all:SetAttribute("Seen", os.time())
all.Parent = workspace
print(string.format("[GunPhotos] %d guns, %d pictures.", #list, pictures))
look(1, pictures)
