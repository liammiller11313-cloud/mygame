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

	The paints of THE LONG NIGHT have patterns of their own, which came in a file of their own (models/Paint-3.glb).
	Until that is imported they wear the older pattern their row in GunsmithConfig names as `like`, in their own
	two colors: `worn` says which it is, and everybody who asks for a coat asks there.

	Gold is the one that is not mixed. What makes gold of a yellow is what is mirrored in it, and an evening
	in this game has next to nothing to mirror: all metal and polished it was flat mustard in the owner's
	pictures, and on Roblox's own metal it was again. So what a golden gun mirrors is painted on. Its coat,
	PT_M4A1_Gilt (models/Gold-1.glb, made by models/pack_gold.py), is a picture of that gun in gold with a
	whole studio in it, and is worn in its own colors. Where that file was not imported, gold is one plain
	color on Roblox's own metal. (The gold in the Paint files is the first try, and no gun wears it.)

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
	"Frizzen",
	"Lever",
	"Arrow",
	"String",
	"StringShot",
	"Quiver",
	"Strap"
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
	"Bipod",
	"Lever"
)

-- How much of the sky is mirrored in it where it has no coat.
local GOLD_MIRRORS = 0.15

-- What the coat of gold is called behind the gun's id. Whoever lays the coats out asks for it, and whoever
-- has them fetched.
GunPaint.Gilt = "Gilt"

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
	DesertEagle = table.freeze({ Mag = false }),
	-- This one is clear, and one sees the rounds in it.
	P90 = table.freeze({ Mag = false }),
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

--[[ Which pattern that paint has on that weapon here: its own, or the one it is like while its own has not been
     imported. A pair wears the same on both, so a pattern only one of the two came with does not count. The
     paint's own when there is neither: then there is no coat to be had by any name. ]]
function GunPaint.worn(weaponId: string, paint: GunsmithConfig.Paint): string
	local like = paint.like
	if not like then
		return paint.pattern
	end
	for _, pattern in { paint.pattern, like } do
		local all = true
		for _, gun in PAIRS[weaponId] or { weaponId } do
			all = all and coatOf(gun, pattern) ~= nil
		end
		if all then
			return pattern
		end
	end
	return paint.pattern
end

local function bare(part: Instance)
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
end

--[[ That coat, in the place of whatever the mesh had on: the picture times `color`, and `under` where it is
     clear. ]]
local function wear(part: MeshPart, coat: SurfaceAppearance, color: Color3, under: Color3)
	local fresh = coat:Clone()
	fresh.Color = color
	-- The importer has its own idea of what an alpha is for. A gun with holes in it would be the wrong one.
	pcall(function()
		fresh.AlphaMode = Enum.AlphaMode.Overlay
	end)
	bare(part)
	part.Color = under
	fresh.Parent = part
end

-- One plain color, on Roblox's own metal.
local function plain(part: MeshPart, color: Color3)
	bare(part)
	part.TextureID = ""
	part.Color = color
	part.Material = Enum.Material.Metal
end

-- Whether the coats were imported for this gun. Without them it is one plain color. Gold is gold without one.
function GunPaint.has(weaponId: string, paintId: string): boolean
	local paint = GunsmithConfig.Paints[paintId]
	if not paint then
		return false
	elseif paint.pattern == "Gold" then
		return true
	end
	local pattern = GunPaint.worn(weaponId, paint)
	for _, gun in PAIRS[weaponId] or { weaponId } do
		if not coatOf(gun, pattern) then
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
	-- (Of a pair each gun is asked for by its own name, and has a coat of its own.)
	local gun = named(part)
	if paint.pattern == "Gold" then
		local gilt = gun and coatOf(gun, GunPaint.Gilt)
		if gilt then
			-- White: the gold is in the picture, and so is all that it mirrors.
			wear(part, gilt, Color3.new(1, 1, 1), paint.first)
			part.Reflectance = 0
		else
			plain(part, paint.first)
			part.Reflectance = GOLD_MIRRORS
		end
		return true
	end
	local coat = gun and coatOf(gun, GunPaint.worn(weaponId, paint))
	if not coat then
		--[[ Its own picture is dark steel, and no color comes through that. One plain color is what somebody
		     who has paid for it can see. ]]
		plain(part, paint.first)
		return false
	end
	wear(part, coat, paint.first, paint.second)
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
