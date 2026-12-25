--!strict
--[[
	GunPaint — puts a coat of paint on a gun.

	A script may not change the pictures of a SurfaceAppearance. It may take a copy of a whole one, and
	it may set three things that say how the picture is mixed: SurfaceAppearance.Color, by which the
	picture is multiplied, AlphaMode, and the color of the MeshPart itself, which with
	AlphaMode.Overlay is seen wherever the picture is transparent.

	So every gun has a coat for every pattern, in its own unwrap (models/Paint-1.glb and the files
	after it, made by models/pack_coats.py): a picture that is nearly white where paint is, dark in the corners and
	where it is worn down to the metal, and whose alpha is the pattern. Opaque is the first color of a
	paint (GunsmithConfig.Paints), transparent the second. Two free colors, one picture.

	The coats lie in ReplicatedStorage (SmithPieces.Coats): a small square each, PT_M4A1_Blotch, which
	is there for the SurfaceAppearance on it and for nothing else. Where they were not imported, a gun is
	one plain color: poorer, but one sees which paint it is.

	Gold is the one that has no use for its coat. How smooth a coat is and how much of a metal is a picture
	as well, and gold's is a small square of one color: a real picture of the bench shows a gun of flat
	mustard with it, and right beside that the lid of the gold's own can, in Roblox's own metal, shining. So
	a golden gun is made of what the lid is made of.

	Only the server and whoever owns the clone may call this, and only on a clone of their own.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GunsmithConfig = require(script.Parent.Parent.Config.GunsmithConfig)
local SmithPieces = require(script.Parent.SmithPieces)

local GunPaint = {}

local function set(...: string): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, name in { ... } do
		out[name] = true
	end
	return table.freeze(out)
end

--[[ What keeps its own color, by the piece's name. Who paints a gun tapes these over: what runs in
     something else, what is aimed with, what gets hot, and what a hand has to hold on to. ]]
local KEEP = set(
	"Bolt",
	"Trigger",
	"Triggers",
	"Hammer",
	"HammerR",
	"HammerL",
	"Charge",
	"Rounds",
	"Belt",
	"Shell",
	"Loader",
	"Cartridges",
	"Cylinder",
	"Rod",
	"Flare",
	"Rocket",
	"Charm",
	"Grip",
	"Foregrip",
	"Bipod",
	"Muzzle",
	"Sight",
	"SightRear",
	"SightFront",
	"Ramrod",
	"Frizzen"
)

-- Gold is not sprayed on. A gun is taken apart for it, and these get theirs as well.
local GILT = set(
	"Bolt",
	"Trigger",
	"Triggers",
	"Hammer",
	"HammerR",
	"HammerL",
	"Charge",
	"Muzzle",
	"Cylinder",
	"Bipod"
)

-- How much of the sky is mirrored in it.
local GOLD_MIRRORS = 0.15

-- By gun, where the name alone says the wrong thing. True: painted all the same. False: not.
local BY_GUN: { [string]: { [string]: boolean } } = table.freeze({
	-- The sight of these two is the carrying handle, a part of the gun's upper half.
	M4A1 = table.freeze({ Sight = true }),
	M16A4 = table.freeze({ Sight = true }),
	-- Nothing is seen of a pistol's magazine but its foot.
	DualBerettasL = table.freeze({ Mag = false }),
	DualBerettasR = table.freeze({ Mag = false }),
	Glock18 = table.freeze({ Mag = false }),
	M1911A1 = table.freeze({ Mag = false }),
	M9 = table.freeze({ Mag = false }),
})

--[[ Of a weapon, the names its models go by: a pair is two guns, and each has an unwrap and a coat
     of its own. ]]
local PAIRS: { [string]: { string } } = table.freeze({
	DualBerettas = table.freeze({ "DualBerettasL", "DualBerettasR" }),
})

-- "M4A1_Barrel" -> "M4A1", "Barrel"
local function named(part: Instance): (string?, string?)
	return string.match(part.Name, "^([^_]+)_(.+)$")
end

local function isOf(weaponId: string, gun: string): boolean
	local pair = PAIRS[weaponId]
	return if pair then table.find(pair, gun) ~= nil else gun == weaponId
end

--[[ Whether paint goes on that mesh of the gun. The bench asks as well: the color runs along the gun
     from piece to piece, and it has to know which ones. ]]
function GunPaint.takes(weaponId: string, meshName: string, pattern: string?): boolean
	local gun, piece = string.match(meshName, "^([^_]+)_(.+)$")
	if not gun or not piece or not isOf(weaponId, gun) then
		return false
	end
	if pattern == "Gold" and GILT[piece] then
		return true
	end
	local own = BY_GUN[gun]
	if own and own[piece] ~= nil then
		return own[piece] or pattern == "Gold"
	end
	return not KEEP[piece]
end

local function coatOf(gun: string, pattern: string): SurfaceAppearance?
	local folder = ReplicatedStorage:FindFirstChild(SmithPieces.Coats)
	local sample = folder and folder:FindFirstChild(SmithPieces.Coat .. gun .. "_" .. pattern)
	return sample and sample:FindFirstChildOfClass("SurfaceAppearance")
end

local function bare(part: Instance)
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
end

-- One plain color, on Roblox's own metal.
local function plain(part: MeshPart, color: Color3)
	bare(part)
	part.TextureID = ""
	part.Color = color
	part.Material = Enum.Material.Metal
end

-- Whether the coats were imported for this gun. Without them it is one plain color. Gold needs none.
function GunPaint.has(weaponId: string, paintId: string): boolean
	local paint = GunsmithConfig.Paints[paintId]
	if not paint then
		return false
	elseif paint.pattern == "Gold" then
		return true
	end
	for _, gun in PAIRS[weaponId] or { weaponId } do
		if not coatOf(gun, paint.pattern) then
			return false
		end
	end
	return true
end

--[[ One mesh. Answers whether it now has a coat. False: it is one plain color for want of one, or it
     is nothing that is painted and was let be. ]]
function GunPaint.one(part: Instance, weaponId: string, paintId: string): boolean
	local paint = GunsmithConfig.Paints[paintId]
	if not paint or not part:IsA("MeshPart") or not GunPaint.takes(weaponId, part.Name, paint.pattern) then
		return false
	end
	if paint.pattern == "Gold" then
		plain(part, paint.first)
		part.Reflectance = GOLD_MIRRORS
		return true
	end
	local gun = named(part)
	local coat = gun and coatOf(gun, paint.pattern)
	if not coat then
		--[[ Its own picture is dark steel, and no color comes through that. One plain color is what somebody
		     who has paid for it can see. ]]
		plain(part, paint.first)
		return false
	end

	local fresh = coat:Clone()
	fresh.Color = paint.first
	-- The importer has its own idea of what an alpha is for. A gun with holes in it would be the wrong one.
	pcall(function()
		fresh.AlphaMode = Enum.AlphaMode.Overlay
	end)
	bare(part)
	part.Color = paint.second
	fresh.Parent = part
	return true
end

--[[ A whole gun, a fresh clone of it. Answers whether every piece that is painted got its coat.
     Without a paint, or with one nobody knows, it stays as it is. ]]
function GunPaint.apply(model: Instance, weaponId: string, paintId: string?): boolean
	local paint = paintId and GunsmithConfig.Paints[paintId]
	if not paint then
		return false
	end
	local all, any = true, false
	for _, part in model:GetDescendants() do
		if part:IsA("MeshPart") and GunPaint.takes(weaponId, part.Name, paint.pattern) then
			any = true
			all = GunPaint.one(part, weaponId, paint.id) and all
		end
	end
	return any and all
end

return table.freeze(GunPaint)
