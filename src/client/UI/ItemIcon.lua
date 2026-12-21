--!nonstrict
--[[
	ItemIcon — the picture on a hotbar tile, drawn from the item's own model.

	Nobody can upload an image from where this game is built, and the house
	style has none anyway (docs/LOOK.md), so a tile's picture is the item
	itself: a ViewportFrame holding a clone of the model the rest of the game
	already shows for it. The gun the shop spins, the medkit standing in the
	map, the bottle on a Director pad. Change the model and the icon changes
	with it; there is no second picture to keep in step.

	── ONE TONE, TINTED ────────────────────────────────────────────────────────
	Every model is repainted in one light grey before it is shown: each part
	keeps its own brightness, squeezed up into UITheme.ItemIcon.LumaFloor..1,
	and textures, decals and surface maps go. That is not taste. Most gun
	models are black metal and draw as a hole on a black tile; a green ammo can
	or a red cross would be the only colours on the bar and would not mean
	anything. One tone makes six different artists' models read as one set,
	and leaves ImageColor3 free to say the one thing the tile's words used to:
	in your hands, in your kit, out of reach, enchanted.

	── WHERE A MODEL COMES FROM ────────────────────────────────────────────────
	A weapon: ReplicatedStorage.Assets.Weapons, by modelName, id and
	displayName, the order the shop and the viewmodel use. PlaceholderFactory
	publishes a prepared copy there whenever this client could not otherwise
	read one (a grey-box, a model kept in ServerStorage, a Tool), so between
	the user's own models and those, every weapon that has a model anywhere
	has one here.

	Anything else: a supplied Assets.Pickups or Assets.Throwables entry, then a
	live pickup of the same id lying in the world (every pickup carries
	Attributes.PickupTag and its id; Wally carries his own tag), then the
	medkit on this player's own back. When none of those exists yet, a
	stand-in built from the same parts PlaceholderFactory's grey-boxes use,
	marked provisional and replaced the moment a real one turns up. The back
	mount is provisional too, and so is anything found while a new map is
	being drawn or lying outside the loaded map: all of those can be the last
	map's art (see recordFor).

	Nothing found at all is not an error: set() answers false and the tile
	shows the item's name, which is what it did before this file existed.

	── A COPY IS NOT A PICKUP ──────────────────────────────────────────────────
	A clone keeps its source's CollectionService tags and attributes, and a
	clone of a live pickup parented anywhere in the DataModel (PlayerGui
	included) is a second pickup to everything that asks CollectionService:
	the outline pass spends a highlight on it, the Wally beacon can adopt it,
	and this file's own search can find its own copy. So prepare() strips
	every tag and the pickup and Wally attributes from a template before
	anything is cloned from it, and a live pickup only counts in Workspace.

	── AN EMPTY SLOT ───────────────────────────────────────────────────────────
	The tile shows what the slot is FOR, as a picture: the touch pad's own
	sign for it (UI/PadGlyph: a cartridge, a knife, a lob, a cross, a
	capsule), small and dim. The bar carries no words, only pictures and
	numbers, and that sign is what tells a new player the slot exists at all.

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	A tile builds its picture when its ITEM changes and at no other time: not
	on a shot, not on a reload, not on a selection. A slot change is one Clone
	of a template prepared once (weapons kept for the session, everything else
	for the map) plus eight corners of arithmetic for the camera. No
	RenderStepped, no tween. A ViewportFrame is a render pass, so an empty
	tile has none: its frame is hidden and its model destroyed. Parts past the
	cap are hidden and then removed from the template, so a Clone costs what
	the picture draws and no more.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Device = require(Shared.Util.Device)
local Enums = require(Shared.Enums)
local MapConfig = require(Shared.Config.MapConfig)
local ModelFacing = require(Shared.Util.ModelFacing)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local ImageCheck = require(script.Parent.ImageCheck)
local PadGlyph = require(script.Parent.PadGlyph)

local ICON = UITheme.ItemIcon
local COLOR = UITheme.Color
local GA = Attributes.Game
local SLOT = Enums.Slot

local player = Players.LocalPlayer

local ASSETS = "Assets"
--[[ The three folders a client-readable item model can be in. Anything else
     under Assets (rigs, viewmodels, ammo) is not a hotbar item. ]]
local ITEM_FOLDERS: { [string]: boolean } = { Weapons = true, Pickups = true, Throwables = true }

--[[ CarryVisualService's name for the kit on a survivor's back. Only a medkit
     ever goes there, which is what makes it safe to read: the hand mount is
     not used, because for a moment after a pickup it can still be holding the
     previous item. ]]
local CARRIED_BACK = "FL_CarriedBack"

--[[ The glowing disc PlaceholderFactory puts under a floor pickup. A clone of a
     live pickup brings it along, and a medkit icon with a dinner plate under
     it is not a medkit icon. ]]
local FLOOR_MARKER = "Marker"

local STRIPPED = {
	"LuaSourceContainer",
	"Sound",
	"Light",
	"ParticleEmitter",
	"Trail",
	"Beam",
	"Fire",
	"Smoke",
	"Sparkles",
	"Explosion",
	"Highlight",
	"GuiBase3d",
	"LayerCollector",
	"ProximityPrompt",
	"ClickDetector",
	"Decal",
	"SurfaceAppearance",
	"Humanoid",
	"AnimationController",
	"BodyMover",
}

local SIGNS = { -1, 1 }

--[[ A part at least this see-through draws nothing worth framing or keeping. ]]
local HIDDEN = 0.98

--[[ The names a hold point goes by, in the order PlaceholderFactory's
     ensureGrip takes them: the pipeline's own Grip, then the three names
     other kits give the same attachment. A model the server prepared carries
     a Grip; one read raw out of ReplicatedStorage may carry only an alias. ]]
local GRIP_NAMES = { "Grip", "GripAttachment", "RightGripAttachment", "HandGrip" }

--[[ An empty slot's sign: the touch pad's picture for what the slot holds,
     the same one FIRE shows with that slot up, so the two read as one
     language. Candidates in order; the pills capsule falls back to the cross,
     which is what FIRE showed for pills before the capsule existed. ]]
local EMPTY_SIGNS: { [string]: { string } } = {
	[SLOT.Primary] = { "Shoot" },
	[SLOT.Secondary] = { "Shoot" },
	[SLOT.Melee] = { "Melee" },
	[SLOT.Throwable] = { "Throw" },
	[SLOT.Health] = { "Heal" },
	[SLOT.Pills] = { "Pills", "Heal" },
}

--[[ What HudController hands start(): called when a picture appears or goes
     away on its own, so the tile can show or hide its words. ]]
type Changed = () -> ()

--[[
	Stand-ins, for the consumables the map has not shown this client yet.

	The same parts, sizes and colours as PlaceholderFactory's grey-boxes
	(PICKUP_BUILDERS), so a stand-in is the object a pickup would be on a map
	with no art for it. The medkit is the exception: the server builds none on
	purpose (a map with no kit has no kit), so this one is icon-only. Colours
	matter even though the repaint greys them: the luma survives, so the cross
	and the cap still read as darker than the case and the bottle.

	{ size, offset, colour, sphere? }
]]
local STAND_INS: { [string]: { { any } } } = {
	[Enums.HealthItem.Medkit] = {
		{ Vector3.new(2.0, 1.3, 0.8), Vector3.new(0, 0.65, 0), COLOR.TextPrimary },
		{ Vector3.new(0.9, 0.16, 0.18), Vector3.new(0, 1.46, 0), COLOR.Border },
		{ Vector3.new(0.14, 0.24, 0.18), Vector3.new(-0.38, 1.34, 0), COLOR.Border },
		{ Vector3.new(0.14, 0.24, 0.18), Vector3.new(0.38, 1.34, 0), COLOR.Border },
		{ Vector3.new(0.56, 0.18, 0.06), Vector3.new(0, 0.65, -0.43), COLOR.Danger },
		{ Vector3.new(0.18, 0.56, 0.06), Vector3.new(0, 0.65, -0.43), COLOR.Danger },
	},
	[Enums.HealthItem.Defibrillator] = {
		{ Vector3.new(2.0, 1.0, 1.4), Vector3.new(0, 0.5, 0), COLOR.Warning },
		{ Vector3.new(0.6, 0.5, 0.5), Vector3.new(-0.6, 1.2, 0), COLOR.Panel },
		{ Vector3.new(0.6, 0.5, 0.5), Vector3.new(0.6, 1.2, 0), COLOR.Panel },
		{ Vector3.new(0.7, 0.4, 0.06), Vector3.new(0, 0.6, -0.72), COLOR.AccentBright },
	},
	[Enums.PillItem.PainPills] = {
		{ Vector3.new(0.7, 1.0, 0.7), Vector3.new(0, 0.5, 0), COLOR.TextPrimary },
		{ Vector3.new(0.72, 0.24, 0.72), Vector3.new(0, 1.1, 0), COLOR.Danger },
		{ Vector3.new(0.72, 0.44, 0.02), Vector3.new(0, 0.5, -0.36), COLOR.Accent },
	},
	[Enums.PillItem.Adrenaline] = {
		{ Vector3.new(0.34, 1.3, 0.34), Vector3.new(0, 0.75, 0), COLOR.TextPrimary },
		{ Vector3.new(0.5, 0.16, 0.5), Vector3.new(0, 1.46, 0), COLOR.Accent },
		{ Vector3.new(0.1, 0.5, 0.1), Vector3.new(0, 0.15, 0), COLOR.BorderBright },
	},
	[Enums.Throwable.PipeBomb] = {
		{ Vector3.new(0.5, 1.6, 0.5), Vector3.new(0, 0.8, 0), COLOR.BorderBright },
		{ Vector3.new(0.58, 0.3, 0.58), Vector3.new(0, 0.4, 0), COLOR.AccentDim },
		{ Vector3.new(0.58, 0.3, 0.58), Vector3.new(0, 1.2, 0), COLOR.AccentDim },
		{ Vector3.new(0.18, 0.18, 0.18), Vector3.new(0, 1.68, 0), COLOR.Danger },
	},
	[Enums.Throwable.Molotov] = {
		{ Vector3.new(0.6, 1.2, 0.6), Vector3.new(0, 0.6, 0), COLOR.Warning },
		{ Vector3.new(0.28, 0.4, 0.28), Vector3.new(0, 1.35, 0), COLOR.Warning },
		{ Vector3.new(0.22, 0.5, 0.22), Vector3.new(0, 1.75, 0), COLOR.TextSecondary },
	},
	[Enums.Throwable.HazardousWaste] = {
		{ Vector3.new(1.2, 1.3, 1.2), Vector3.new(0, 0.65, 0), COLOR.Hazard },
		{ Vector3.new(1.28, 0.22, 1.28), Vector3.new(0, 0.85, 0), COLOR.Border },
		{ Vector3.new(0.5, 0.22, 0.5), Vector3.new(0, 1.36, 0), COLOR.Border },
	},
	[Enums.Throwable.Wally] = {
		{ Vector3.new(1.3, 1.0, 1.1), Vector3.new(0, 0.55, 0), Color3.fromRGB(132, 98, 78), true },
		{ Vector3.new(0.85, 0.75, 0.8), Vector3.new(0, 1.22, -0.25), Color3.fromRGB(132, 98, 78), true },
		{ Vector3.new(0.7, 0.55, 0.12), Vector3.new(0, 0.55, -0.56), Color3.fromRGB(255, 214, 140) },
		{ Vector3.new(0.1, 0.42, 0.1), Vector3.new(-0.14, 0.9, -0.6), Color3.fromRGB(242, 236, 220) },
		{ Vector3.new(0.1, 0.42, 0.1), Vector3.new(0.14, 0.9, -0.6), Color3.fromRGB(242, 236, 220) },
		{ Vector3.new(0.1, 0.1, 0.06), Vector3.new(-0.18, 1.36, -0.63), Color3.fromRGB(22, 20, 20) },
		{ Vector3.new(0.1, 0.1, 0.06), Vector3.new(0.18, 1.36, -0.63), Color3.fromRGB(22, 20, 20) },
		{ Vector3.new(0.5, 0.12, 0.32), Vector3.new(-0.68, 0.12, -0.15), Color3.fromRGB(132, 98, 78) },
		{ Vector3.new(0.5, 0.12, 0.32), Vector3.new(0.68, 0.12, -0.15), Color3.fromRGB(132, 98, 78) },
	},
}

local ItemIcon = {}

local Icon = {}
Icon.__index = Icon

--[[ A prepared model and everything the camera needs to frame it, worked out
     once. `corners` are the eight corners of the model's box in the camera's
     own axes about its centre: right, up, toward the camera. `source` is the
     instance a consumable's record was cloned from, so looking again and
     finding the same one costs nothing. ]]
type Record = {
	model: Model,
	centre: Vector3,
	toCamera: Vector3,
	up: Vector3,
	corners: { Vector3 },
	provisional: boolean,
	source: Instance?,
}

local weaponTemplates: { [string]: Record } = {}
local weaponOrder: { string } = {}
local itemTemplates: { [string]: Record } = {}

--[[ True only while onMapChanged is redrawing the consumables. See recordFor
     for why anything found then is provisional. ]]
local redrawingMap = false

--[[ Every icon that exists, so a model arriving late can find the tiles that
     were waiting for it. Weak, so an icon nobody holds is not kept alive. ]]
local live: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- ── finding a model ─────────────────────────────────────────────────────────

--[[ "AK-12", "AK 12" and "ak_12" are one name. The same folding
     ViewmodelController uses, so the hand and the tile agree on what matches. ]]
local function normalise(name: string): string
	return string.lower((string.gsub(name, "[%s%-_%.]", "")))
end

--[[ What an Assets entry offers: a Model or a Tool, or the first of those in a
     folder of variants. A Tool counts because the classic Brickbattle weapons
     are supplied as Tools. ]]
local function usable(entry: Instance?): Instance?
	if not entry then
		return nil
	end
	if entry:IsA("Model") or entry:IsA("Tool") then
		return entry
	end
	if entry:IsA("Folder") then
		return entry:FindFirstChildWhichIsA("Model") or entry:FindFirstChildWhichIsA("Tool")
	end
	return nil
end

local function assetFolder(name: string): Instance?
	local assets = ReplicatedStorage:FindFirstChild(ASSETS)
	return if assets then assets:FindFirstChild(name) else nil
end

local function findIn(folder: Instance?, names: { string }): Instance?
	if not folder then
		return nil
	end
	for _, name in names do
		local found = usable(folder:FindFirstChild(name))
		if found then
			return found
		end
	end
	local wanted = {}
	for _, name in names do
		wanted[normalise(name)] = true
	end
	for _, child in folder:GetChildren() do
		if wanted[normalise(child.Name)] then
			local found = usable(child)
			if found then
				return found
			end
		end
	end
	return nil
end

--[[ The map that is loaded now, or nil between maps. MapService parents each
     map under Workspace[MapConfig.LiveFolder], named by the same id it then
     writes to the map attribute, and MapItemService stands the map's own
     items up inside it. ]]
local function currentMap(): Instance?
	local folder = Workspace:FindFirstChild(MapConfig.LiveFolder)
	local id = Workspace:GetAttribute(GA.CurrentMap)
	if folder and typeof(id) == "string" and id ~= "" then
		return folder:FindFirstChild(id)
	end
	return nil
end

--[[
	A live pickup of this id, lying in the world, and whether it is part of the
	map loaded now. Every pickup the server stands up goes through
	Attributes.markPickup, which tags it and stamps the id: the map's own
	items, the Director's, a dropped one. Wally carries his own tag instead
	(he is taken through WallyService, not the inventory).

	Workspace only. A tag says what a thing is, not where it is, and a tagged
	copy anywhere else (a picture in somebody's PlayerGui, a template parked
	in storage) is not a pickup anybody can see.

	One inside the loaded map wins: that is this map's art for certain. A drop
	or a Director pad's item lies outside it, and can still be the last map's
	for the moment between the map changing and the server sweeping them. With
	none inside, `prefer` (what the cached picture was made from) wins while it
	is still lying there, so a tile is not rebuilt for every pickup that spawns
	somewhere else; then the first found.
]]
local function livePickup(itemId: string, prefer: Instance?): (Instance?, boolean)
	local isWally = itemId == Enums.Throwable.Wally
	local map = currentMap()
	local first: Instance? = nil
	local preferred = false
	for _, found in CollectionService:GetTagged(if isWally then Attributes.WallyTag else Attributes.PickupTag) do
		if
			found:IsA("Model")
			and (isWally or found:GetAttribute(Attributes.Pickup.ItemId) == itemId)
			and found:IsDescendantOf(Workspace)
		then
			if map and found:IsDescendantOf(map) then
				return found, true
			end
			first = first or found
			preferred = preferred or found == prefer
		end
	end
	return (if preferred then prefer else first), false
end

local function backMount(itemId: string): Instance?
	if itemId ~= Enums.HealthItem.Medkit then
		return nil
	end
	local character = player.Character
	return if character then character:FindFirstChild(CARRIED_BACK) else nil
end

local function standIn(itemId: string): Model?
	local spec = STAND_INS[itemId]
	if not spec then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = itemId
	for index, entry in spec do
		local part = Instance.new("Part")
		part.Name = "Part" .. index
		part.Size = entry[1]
		part.CFrame = CFrame.new(entry[2])
		part.Color = entry[3]
		part.Anchored = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if entry[4] then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		part.Parent = model
	end
	return model
end

-- ── preparing it ────────────────────────────────────────────────────────────

local function attachmentNamed(root: Instance, name: string): Attachment?
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Attachment") and descendant.Name == name then
			return descendant
		end
	end
	return nil
end

--[[
	A clone as a Model. A Tool's children are lifted into a fresh one, which is
	what PlaceholderFactory's cloneAsModel does for the same Tools, and so is
	the rest of it: a Tool's own Grip property becomes a Grip attachment on its
	Handle. That property is the hold the engine welds a Tool by, so it is the
	one answer about which way the Tool points that is not a guess.

	An identity Grip is left to the measurement, as cloneAsModel leaves it,
	because the pipeline builds its own hold for those and the tile has to
	agree with it. Except for a native Tool (`native`, the four Classic
	Brickbattle weapons): the pipeline never holds those, the engine welds them
	by the Grip property whatever it is, so the tile takes it as it is too.
]]
local function asModel(copy: Instance, native: boolean): Model?
	if copy:IsA("Model") then
		return copy
	end
	if copy:IsA("Tool") then
		local grip = (copy :: Tool).Grip
		local model = Instance.new("Model")
		model.Name = copy.Name
		for _, child in copy:GetChildren() do
			child.Parent = model
		end
		copy:Destroy()
		local handle = model:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			model.PrimaryPart = handle
			-- cloneAsModel's own tolerance: a pose nudged to 1e-3 of identity is none.
			local posed = native
				or grip.Position.Magnitude > 1e-3
				or math.abs(grip.RightVector:Dot(Vector3.xAxis) - 1) > 1e-3
				or math.abs(grip.UpVector:Dot(Vector3.yAxis) - 1) > 1e-3
			if posed and not attachmentNamed(model, "Grip") then
				local attachment = Instance.new("Attachment")
				attachment.Name = "Grip"
				attachment.CFrame = grip
				attachment.Parent = handle
			end
		end
		return model
	end
	copy:Destroy()
	return nil
end

local function strip(model: Model)
	for _, descendant in model:GetDescendants() do
		if descendant.Parent == nil then
			continue
		end
		if descendant:IsA("BasePart") and descendant.Name == FLOOR_MARKER then
			descendant:Destroy()
			continue
		end
		for _, className in STRIPPED do
			if descendant:IsA(className) then
				descendant:Destroy()
				break
			end
		end
	end
end

--[[ Takes the copy out of everything that looks things up by tag or by
     attribute. See the header: a template carrying FL_Pickup and an item id
     would be cloned into PlayerGui as a second pickup. Every tag goes, whatever
     it is (the map family's own tag as well as the pickup's); the attributes
     that go are the ones that say "pickup" and "Wally", by the names
     Attributes owns. Anything else stays, FL_ModelRotationApplied on a Grip
     included, because weaponFrame reads it after this. ]]
local function unmark(model: Model)
	local all = model:GetDescendants()
	table.insert(all, model)
	for _, instance in all do
		for _, tag in CollectionService:GetTags(instance) do
			CollectionService:RemoveTag(instance, tag)
		end
		for _, name in Attributes.Pickup do
			instance:SetAttribute(name, nil)
		end
		for _, name in Attributes.Wally do
			instance:SetAttribute(name, nil)
		end
	end
end

local function luma(color: Color3): number
	return color.R * 0.299 + color.G * 0.587 + color.B * 0.114
end

--[[ The one tone. See the header. Writes that a model refuses (a texture on a
     MeshPart a script may not touch, a union that will not take its part
     colour) are skipped rather than allowed to throw: that part keeps its own
     look and the icon is still drawn. ]]
local function repaint(model: Model)
	local floor = ICON.LumaFloor
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local grey = floor + (1 - floor) * luma(descendant.Color)
			descendant.Color = Color3.new(grey, grey, grey)
			descendant.Material = Enum.Material.SmoothPlastic
			descendant.Reflectance = 0
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.CastShadow = false
			if descendant:IsA("MeshPart") then
				pcall(function()
					descendant.TextureID = ""
				end)
			elseif descendant:IsA("UnionOperation") then
				pcall(function()
					descendant.UsePartColor = true
				end)
			end
		elseif descendant:IsA("SpecialMesh") then
			pcall(function()
				descendant.TextureId = ""
				descendant.VertexColor = Vector3.one
			end)
		end
	end
end

local function visibleParts(model: Model): { BasePart }
	local parts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Transparency < HIDDEN then
			table.insert(parts, descendant)
		end
	end
	return parts
end

--[[ How much of the picture a part can cover: its largest face. Not its
     volume, which ranks a barrel or a rail (0.1 x 0.1 x 2, a face of 0.2)
     below a chunky screw head (0.3 on a side, a face of 0.09) and would hide
     the barrel first, and the framing, which only counts what is drawn, would
     then close in on a gun with no muzzle. ]]
local function faceArea(part: BasePart): number
	local size = part.Size
	return math.max(size.X * size.Y, size.Y * size.Z, size.X * size.Z)
end

--[[ Past the cap the parts with the smallest faces are HIDDEN first, and only
     removed by dropHidden afterwards: a small part can be the parent of large
     ones, and destroying it here would take them with it. ]]
local function capParts(model: Model)
	local limit = if Device.isHandheld() then ICON.MaxPartsHandheld else ICON.MaxParts
	local parts = visibleParts(model)
	if #parts <= limit then
		return
	end
	table.sort(parts, function(a: BasePart, b: BasePart)
		return faceArea(a) > faceArea(b)
	end)
	for index = limit + 1, #parts do
		parts[index].Transparency = 1
	end
end

--[[
	Removes what the cap hid, and every other part drawn see-through, from the
	template, so each Clone of it costs what the picture draws and no more.
	Hiding alone left a 1,500-part rifle a 1,500-part Clone every time it came
	into a tile, on the phone the cap exists for.

	Only a part with no part under it goes, so nothing visible is ever taken
	with a hidden parent. Removing one can leave its hidden parent bare, so it
	repeats until a pass finds nothing. Nothing reads the parts once prepare()
	has framed the model: a grip on a part removed here has already been read,
	and the camera works from the record, not from the parts.
]]
local function dropHidden(model: Model)
	repeat
		local dropped = false
		for _, descendant in model:GetDescendants() do
			if
				descendant:IsA("BasePart")
				and descendant.Transparency >= HIDDEN
				and descendant.Parent ~= nil
				and descendant:FindFirstChildWhichIsA("BasePart", true) == nil
			then
				descendant:Destroy()
				dropped = true
			end
		end
	until not dropped
end

local function largestPart(model: Model): BasePart?
	local best: BasePart? = nil
	local bestVolume = -1
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local size = descendant.Size
			local volume = size.X * size.Y * size.Z
			if volume > bestVolume then
				best, bestVolume = descendant, volume
			end
		end
	end
	return best
end

--[[ The best-ranked hold point under `root`, in one walk: the first of
     GRIP_NAMES present, on a part. Ranked by name rather than by tree order,
     so a Grip deep in the model still beats an alias near the top of it. ]]
local function gripIn(root: Instance): Attachment?
	local best: Attachment? = nil
	local bestRank = math.huge
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Attachment") then
			local rank = table.find(GRIP_NAMES, descendant.Name)
			local parent = descendant.Parent
			if rank and rank < bestRank and parent and parent:IsA("BasePart") then
				best, bestRank = descendant, rank
			end
		end
	end
	return best
end

--[[
	A frame whose -Z is the barrel and whose +Y is up.

	The rule the weapon pipeline poses a gun by: a hold point first (the
	pipeline's Grip, carrying the barrel and the roll, or one of the aliases
	in GRIP_NAMES, or a Tool's posed Grip, which asModel turned into one),
	otherwise the model measured by Shared/Util/ModelFacing, and
	WeaponConfig.modelRotation on top either way unless the pipeline already
	applied it.

	Where the tile reads the server's prepared copy (a model kept in
	ServerStorage, a grey-box), it holds the pipeline's own Grip, the one
	both hands use. Where it reads a model raw out of ReplicatedStorage, it
	applies the rule the pipeline applied to that same model when it prepared
	both hands' copies. The four Classic Brickbattle Tools have neither copy:
	the engine welds them by the Tool's Grip, and asModel hands that over.
	A model with no hold point at all is measured on both sides by the same
	ModelFacing rule, from a slightly different reference part, so that one
	is the same guess rather than the same answer, and a Muzzle attachment
	makes it exact everywhere. docs/WEAPON_MODELS.md has the cases; the fix
	for a wrong one is a Muzzle attachment, or modelRotation.
]]
local function weaponFrame(model: Model, definition: any): CFrame
	local wanted = if definition then definition.modelRotation else nil
	local spin = if typeof(wanted) == "Vector3"
		then CFrame.Angles(math.rad(-wanted.X), math.rad(-wanted.Y), math.rad(-wanted.Z))
		else CFrame.identity

	local rightHalf = model:FindFirstChild("FL_Right")
	local grip = (rightHalf and gripIn(rightHalf)) or gripIn(model)
	if grip then
		local gripSpin = if grip:GetAttribute("FL_ModelRotationApplied") == true
			then CFrame.identity
			else spin
		return grip.WorldCFrame * gripSpin
	end

	local pivot = model:GetPivot()
	local handle = model:FindFirstChild("Handle")
	local host = model.PrimaryPart
		or (if handle and handle:IsA("BasePart") then handle else nil)
		or largestPart(model)
	local low, high = ModelFacing.extents(model, pivot)
	local centre = (low + high) * 0.5
	local forward = ModelFacing.forwardOf(model, host, pivot)
	if ModelFacing.isForward(forward) and spin == CFrame.identity then
		return pivot
	end
	local aim = if ModelFacing.isForward(forward) then -Vector3.zAxis else forward :: Vector3
	local up = if math.abs(aim.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
	return pivot * CFrame.new(centre) * CFrame.lookAt(Vector3.zero, aim, up) * spin
end

--[[ The box of what is drawn, in `frame`. Only visible parts: an invisible
     root or a hidden handle a long way off would shrink the picture. ]]
local function extentsIn(parts: { BasePart }, frame: CFrame): (Vector3, Vector3)
	local inverse = frame:Inverse()
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	for _, part in parts do
		local at = inverse * part.CFrame
		local half = part.Size * 0.5
		for _, sx in SIGNS do
			for _, sy in SIGNS do
				for _, sz in SIGNS do
					local corner = at * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz)
					low = low:Min(corner)
					high = high:Max(corner)
				end
			end
		end
	end
	return low, high
end

--[[ The way from the model toward the camera, in the model's frame. A gun is
     seen from its right (+X) so the muzzle (-Z) points right, swung toward the
     muzzle and raised. Anything else is seen square to the broadest side of
     its box, and from above when it is lying flat. ]]
local function towardCamera(isWeapon: boolean, size: Vector3): Vector3
	local yaw, pitch
	if isWeapon then
		yaw, pitch = math.rad(ICON.WeaponYaw), math.rad(ICON.WeaponPitch)
	else
		local flat = size.Y < 0.5 * math.min(size.X, size.Z)
		yaw = math.rad(ICON.ItemYaw)
		pitch = math.rad(if flat then ICON.ItemTopPitch else ICON.ItemPitch)
		if size.X >= size.Z then
			-- The broad face is the front (-Z): stand in front, swung toward +X.
			return Vector3.new(
				math.cos(pitch) * math.sin(yaw),
				math.sin(pitch),
				-math.cos(pitch) * math.cos(yaw)
			)
		end
	end
	-- From the right side (+X), swung toward the front (-Z).
	return Vector3.new(math.cos(pitch) * math.cos(yaw), math.sin(pitch), -math.cos(pitch) * math.sin(yaw))
end

local function prepare(source: Instance, isWeapon: boolean, definition: any, provisional: boolean): Record?
	local ok, copy = pcall(function()
		return source:Clone()
	end)
	if not ok or not copy then
		return nil
	end
	local model = asModel(copy, isWeapon and definition ~= nil and definition.nativeTool == true)
	if not model then
		return nil
	end
	strip(model)
	-- Measured before anything is hidden: the grip may sit on a small part.
	local frame = if isWeapon then weaponFrame(model, definition) else model:GetPivot()
	repaint(model)
	capParts(model)
	dropHidden(model)
	--[[ Tags and pickup attributes off after the cap has pruned the copy, so a
	     1,500-part rifle on a phone pays for the parts it keeps, not all of
	     them. Still before prepare returns, so no clone ever carries one. ]]
	unmark(model)

	local parts = visibleParts(model)
	if #parts == 0 then
		model:Destroy()
		return nil
	end
	local low, high = extentsIn(parts, frame)
	local size = high - low
	local middle = (low + high) * 0.5

	local centre = frame * middle
	local toCamera = frame:VectorToWorldSpace(towardCamera(isWeapon, size)).Unit
	local look = -toCamera
	local right = look:Cross(frame.UpVector).Unit
	local up = right:Cross(look).Unit

	local corners = table.create(8)
	for _, sx in SIGNS do
		for _, sy in SIGNS do
			for _, sz in SIGNS do
				local corner = frame
					* (middle + Vector3.new(size.X * 0.5 * sx, size.Y * 0.5 * sy, size.Z * 0.5 * sz))
				local offset = corner - centre
				table.insert(corners, Vector3.new(offset:Dot(right), offset:Dot(up), offset:Dot(toCamera)))
			end
		end
	end

	return {
		model = model,
		centre = centre,
		toCamera = toCamera,
		up = up,
		corners = corners,
		provisional = provisional,
	}
end

--[[ How far back the camera stands to fit every corner, with Fill to spare,
     in a frame `aspect` wide for each unit tall. Exact for a perspective
     camera: each corner is fitted at its own depth. ]]
local function distanceFor(record: Record, aspect: number): number
	local tanV = math.tan(math.rad(ICON.FieldOfView) * 0.5)
	local pad = 1 / math.max(ICON.Fill, 0.1)
	local best = 0
	for _, corner in record.corners do
		local needUp = math.abs(corner.Y) * pad / tanV
		local needRight = math.abs(corner.X) * pad / (tanV * aspect)
		best = math.max(best, corner.Z + math.max(needUp, needRight))
	end
	return math.max(best, 0.5)
end

--[[ Oldest out first, past CacheSize, or CacheSizeHandheld on a phone, where
     memory is the tighter limit. A tile showing an evicted weapon keeps its
     own clone; only the next look at that weapon prepares it again. ]]
local function rememberWeapon(itemId: string, record: Record)
	weaponTemplates[itemId] = record
	table.insert(weaponOrder, itemId)
	local limit = if Device.isHandheld() then ICON.CacheSizeHandheld else ICON.CacheSize
	while #weaponOrder > limit do
		local oldest = table.remove(weaponOrder, 1)
		local gone = oldest and weaponTemplates[oldest]
		if oldest then
			weaponTemplates[oldest] = nil
		end
		if gone then
			gone.model:Destroy()
		end
	end
end

--[[
	The prepared model for an item, or nil when there is none anywhere yet.
	Weapons are kept for the session; everything else for the map, because a
	map's medkit is that map's art. A provisional record is kept too, and
	every call looks again for something better before settling for it.

	Four things are provisional. A stand-in, obviously. The medkit on your
	back: CarryVisualService builds it from the template of the map that was
	loaded when you picked the kit up and never rebuilds it, so carried across
	a map vote it is the last map's medkit. Anything a live search finds while
	onMapChanged is redrawing: the server sets the map attribute before it
	dresses the new map's pickups, and survivors still carry last round's kit
	until they respawn, so at that moment the search can only find old art or
	nothing. And a live pickup lying outside the loaded map (a drop, a
	Director pad's), which can be the last map's until the server sweeps it.
	Cached as final, any of those would be the picture for that item for the
	whole map; provisional, the map's own pickup replaces it when it turns up.
	A supplied Assets model is the same on every map and is final whenever it
	is found.
]]
local function recordFor(itemId: string, slot: string): Record?
	local definition = WeaponConfig.get(itemId)
	if definition then
		local cached = weaponTemplates[itemId]
		if cached then
			return cached
		end
		local source =
			findIn(assetFolder("Weapons"), { definition.modelName, itemId, definition.displayName })
		local record = if source then prepare(source, true, definition, false) else nil
		if record then
			rememberWeapon(itemId, record)
		end
		return record
	end

	local cached = itemTemplates[itemId]
	if cached and not cached.provisional then
		return cached
	end
	local source = findIn(assetFolder("Pickups"), { slot .. "_" .. itemId, itemId })
		or findIn(assetFolder("Throwables"), { itemId })
	local supplied = source ~= nil
	local inMap = false
	if not source then
		source, inMap = livePickup(itemId, if cached then cached.source else nil)
	end
	local fromBack = false
	if not source then
		source = backMount(itemId)
		fromBack = source ~= nil
	end
	if source then
		local provisional = not supplied and (fromBack or redrawingMap or not inMap)
		--[[ The same instance as last time is the same picture: nothing to
		     rebuild, and found inside the map after the redraw it can stop being
		     provisional. Every pickup that spawns anywhere asks again, and
		     without this a medkit drawn from your back would be rebuilt for
		     each of them. ]]
		if cached and cached.source == source then
			cached.provisional = provisional
			return cached
		end
		local record = prepare(source, false, nil, provisional)
		if record then
			record.source = source
			if cached then
				cached.model:Destroy()
			end
			itemTemplates[itemId] = record
			return record
		end
	end
	if cached then
		return cached
	end
	local built = standIn(itemId)
	if not built then
		return nil
	end
	local record = prepare(built, false, nil, true)
	built:Destroy()
	if record then
		itemTemplates[itemId] = record
	end
	return record
end

-- ── the icon ────────────────────────────────────────────────────────────────

--[[ An empty picture inside `parent`, hidden until set() has something to
     show. The caller positions and sizes `holder`. ]]
function ItemIcon.new(parent: GuiObject, name: string?)
	local holder = Instance.new("Frame")
	holder.Name = name or "Icon"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Visible = false
	holder.Parent = parent

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Render"
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.Size = UDim2.fromScale(1, 1)
	--[[ The whole lighting model of a viewport. LightDirection is set per
	     framing, from the camera, so the light is always the same corner. ]]
	viewport.Ambient = ICON.Ambient
	viewport.LightColor = ICON.Light
	viewport.ImageColor3 = ICON.Carried
	viewport.Parent = holder

	-- A CHILD of the frame and its CurrentCamera, both, or nothing draws.
	local camera = Instance.new("Camera")
	camera.FieldOfView = ICON.FieldOfView
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local self = setmetatable({
		holder = holder,
		viewport = viewport,
		camera = camera,
		image = nil :: ImageLabel?,
		-- An empty slot's sign (a PadGlyph), its box, and the slot it was built for.
		sign = nil :: any,
		signBox = nil :: Frame?,
		signSlot = "",
		model = nil :: Model?,
		record = nil :: Record?,
		itemId = "",
		slot = "",
		state = "empty",
		-- What set() last answered: is the tile drawn, or does it need words?
		drawn = false,
		color = nil :: Color3?,
		transparency = nil :: number?,
		resize = nil :: RBXScriptConnection?,
	}, Icon)

	--[[ Fires on a layout change, never per frame: the hotbar narrowing its
	     tiles on a small screen, the scale factor moving. Only the camera
	     moves; nothing is rebuilt. ]]
	self.resize = viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_frame()
	end)
	live[self] = true
	return self
end

function Icon:_frame()
	local record = self.record
	if not record or not self.model then
		return
	end
	local size = self.viewport.AbsoluteSize
	local aspect = if size.Y > 0 then size.X / size.Y else 2
	local eye = record.centre + record.toCamera * distanceFor(record, aspect)
	local cframe = CFrame.lookAt(eye, record.centre, record.up)
	self.camera.CFrame = cframe
	self.viewport.LightDirection = cframe:VectorToWorldSpace(ICON.LightLocal).Unit
end

function Icon:_clear()
	if self.model then
		self.model:Destroy()
		self.model = nil
	end
	self.record = nil
	self.viewport.Visible = false
	if self.image then
		self.image.Visible = false
	end
	if self.signBox then
		self.signBox.Visible = false
	end
	self.holder.Visible = false
end

--[[
	An empty slot's sign: the touch pad's picture for what the slot holds,
	small and dim in the middle of the picture's box, in UITheme.ItemIcon's
	EmptySign colour. Built the first time the slot is empty and kept hidden
	for the next. Its size is fixed rather than a share of the box, because a
	ring's stroke is set in pixels when the glyph is built and would not follow
	the box if the tile were laid out again.

	False when PadGlyph has no drawing for the slot, so the tile falls back to
	saying what the slot is for in words.
]]
function Icon:_showSign(slot: string): boolean
	if self.signSlot ~= slot then
		if self.signBox then
			self.signBox:Destroy()
		end
		self.sign, self.signBox, self.signSlot = nil, nil, slot
		local name = nil
		for _, candidate in EMPTY_SIGNS[slot] or {} do
			if PadGlyph.has(candidate) then
				name = candidate
				break
			end
		end
		if name then
			local box = Instance.new("Frame")
			box.Name = "Sign"
			box.AnchorPoint = Vector2.new(0.5, 0.5)
			box.Position = UDim2.fromScale(0.5, 0.5)
			box.Size = UDim2.fromOffset(ICON.EmptySignSize, ICON.EmptySignSize)
			box.BackgroundTransparency = 1
			box.BorderSizePixel = 0
			box.Visible = false
			box.Parent = self.holder
			local glyph = PadGlyph.build(box, name, ICON.EmptySignSize)
			if glyph then
				glyph:setColor(ICON.EmptySign)
				glyph:setVisible(true)
				self.sign, self.signBox = glyph, box
			else
				box:Destroy()
			end
		end
	end
	if not self.signBox then
		return false
	end
	self.signBox.Visible = true
	self.holder.Visible = true
	return true
end

function Icon:_showImage(imageId: string, itemId: string)
	local image = self.image
	if not image then
		image = Instance.new("ImageLabel")
		image.Name = "Picture"
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Size = UDim2.fromScale(1, 1)
		image.ScaleType = Enum.ScaleType.Fit
		image.Parent = self.holder
		self.image = image
	end
	ImageCheck.verify(imageId, string.format("the %s hotbar icon", itemId))
	image.Image = imageId
	image.ImageColor3 = self.color or ICON.Carried
	image.ImageTransparency = self.transparency or 0
	image.Visible = true
	self.holder.Visible = true
end

--[[
	Shows `itemId`, the item in `slot`, or for "" the slot's own sign.

	Returns whether the tile is drawn: the item's picture, or an empty slot's
	sign. False means the caller should say it in words, which is the tile's
	old label: the item's name when no model for it can be found, or what the
	slot is for when there is no sign to draw.

	Free to call on every repaint: the same id in the same slot returns at
	once. `force` looks again for a better model, which only the late-arrival
	hooks below ask for.
]]
function Icon:set(itemId: string, slot: string, force: boolean?): boolean
	if itemId == self.itemId and slot == self.slot and not force then
		return self.drawn
	end
	self.itemId, self.slot = itemId, slot
	self.drawn = self:_draw(itemId, slot)
	return self.drawn
end

function Icon:_draw(itemId: string, slot: string): boolean
	if itemId == "" then
		self:_clear()
		self.state = "empty"
		return self:_showSign(slot)
	end

	local imageId = ICON.Images[itemId]
	if typeof(imageId) == "string" and imageId ~= "" then
		self:_clear()
		self:_showImage(imageId, itemId)
		self.state = "image"
		return true
	end

	local record = recordFor(itemId, slot)
	if not record then
		self:_clear()
		self.state = "missing"
		return false
	end
	if record ~= self.record or not self.model then
		self:_clear()
		local ok, clone = pcall(function()
			return record.model:Clone()
		end)
		if not ok or not clone then
			self.state = "missing"
			return false
		end
		clone.Parent = self.viewport
		self.model = clone
		self.record = record
		self:_frame()
	end
	self.viewport.Visible = true
	self.holder.Visible = true
	self.state = if record.provisional then "provisional" else "model"
	return true
end

--[[ The tint, from the tile's state. Written only when it changes: the pickup
     flash repaints every frame for its half second, everything else on
     change. ]]
function Icon:paint(selected: boolean, reachable: boolean, enchant: Color3?, flash: number)
	local color: Color3
	local transparency = 0
	if not reachable then
		color, transparency = ICON.OutOfReach, ICON.OutOfReachTransparency
	elseif enchant then
		color = if selected then enchant else enchant:Lerp(ICON.Carried, ICON.EnchantCarriedMix)
	else
		color = if selected then ICON.Selected else ICON.Carried
	end
	if flash > 0 then
		color = color:Lerp(ICON.Flash, math.clamp(flash, 0, 1))
	end
	if color == self.color and transparency == self.transparency then
		return
	end
	self.color, self.transparency = color, transparency
	self.viewport.ImageColor3 = color
	self.viewport.ImageTransparency = transparency
	if self.image then
		self.image.ImageColor3 = color
		self.image.ImageTransparency = transparency
	end
end

function Icon:destroy()
	live[self] = nil
	if self.resize then
		self.resize:Disconnect()
		self.resize = nil
	end
	self.holder:Destroy()
end

-- ── models that arrive late ─────────────────────────────────────────────────

local hooks = Trove.new()
local started = false
local retryQueued = false
local retryWeapons = false
local retryItems = false
local characterConnection: RBXScriptConnection? = nil
local pictureChanged: Changed? = nil

--[[ Looks again for an icon's model, and answers whether that changed if the
     tile is drawn at all. HudController hides a tile's words only when it
     repaints, and a forced look is not a repaint: a late model would sit
     under the item's name, and a lost one would leave a blank tile. ]]
local function setAgain(icon: any): boolean
	local before = icon.drawn
	return icon:set(icon.itemId, icon.slot, true) ~= before
end

local function tellHud(changed: boolean)
	if changed and pictureChanged then
		pictureChanged()
	end
end

--[[ Looks again for every icon still showing words or a stand-in. Queued to
     the end of the frame and coalesced, because the assets folder can deliver
     forty models in one burst and one pass is enough for all of them. ]]
local function retry(weapons: boolean, items: boolean)
	retryWeapons = retryWeapons or weapons
	retryItems = retryItems or items
	if retryQueued then
		return
	end
	retryQueued = true
	task.defer(function()
		retryQueued = false
		local wantWeapons, wantItems = retryWeapons, retryItems
		retryWeapons, retryItems = false, false
		local changed = false
		for icon in live do
			if icon.itemId == "" or (icon.state ~= "missing" and icon.state ~= "provisional") then
				continue
			end
			local isWeapon = WeaponConfig.get(icon.itemId) ~= nil
			if (isWeapon and wantWeapons) or (not isWeapon and wantItems) then
				changed = setAgain(icon) or changed
			end
		end
		tellHud(changed)
	end)
end

--[[ A new map is new art: every consumable is drawn again from what this map
     has. Weapons are not map art and stay. What this pass finds is
     provisional (see recordFor): the new map's pickups are not dressed yet,
     and their arrival retries it. ]]
local function onMapChanged()
	for _, record in itemTemplates do
		record.model:Destroy()
	end
	table.clear(itemTemplates)
	redrawingMap = true
	local changed = false
	for icon in live do
		if icon.itemId ~= "" and not WeaponConfig.get(icon.itemId) then
			changed = setAgain(icon) or changed
		end
	end
	redrawingMap = false
	tellHud(changed)
end

local watchedFolders: { [Instance]: boolean } = {}

local function watchFolder(folder: Instance)
	if watchedFolders[folder] then
		return
	end
	watchedFolders[folder] = true
	hooks:connect(folder.ChildAdded, function()
		retry(true, true)
	end)
end

local function watchAssets(assets: Instance)
	for _, child in assets:GetChildren() do
		if ITEM_FOLDERS[child.Name] then
			watchFolder(child)
		end
	end
	hooks:connect(assets.ChildAdded, function(child: Instance)
		if ITEM_FOLDERS[child.Name] then
			watchFolder(child)
			retry(true, true)
		end
	end)
end

local function watchCharacter(character: Model?)
	if characterConnection then
		characterConnection:Disconnect()
		characterConnection = nil
	end
	if not character then
		return
	end
	characterConnection = character.ChildAdded:Connect(function(child: Instance)
		if child.Name == CARRIED_BACK then
			retry(false, true)
		end
	end)
end

--[[ Once, from HudController:start. Everything here is a signal that fires
     when something actually arrives; nothing polls. `onChanged` is called
     after a late arrival or a map change makes a picture appear or go away,
     at most once per pass, so the caller can show or hide its words. ]]
function ItemIcon.start(onChanged: Changed?)
	pictureChanged = onChanged
	if started then
		return
	end
	started = true

	local assets = ReplicatedStorage:FindFirstChild(ASSETS)
	if assets then
		watchAssets(assets)
	end
	hooks:connect(ReplicatedStorage.ChildAdded, function(child: Instance)
		if child.Name == ASSETS then
			watchAssets(child)
			retry(true, true)
		end
	end)

	hooks:connect(CollectionService:GetInstanceAddedSignal(Attributes.PickupTag), function()
		retry(false, true)
	end)
	hooks:connect(CollectionService:GetInstanceAddedSignal(Attributes.WallyTag), function()
		retry(false, true)
	end)

	watchCharacter(player.Character)
	hooks:connect(player.CharacterAdded, watchCharacter)
	hooks:add(function()
		watchCharacter(nil)
	end)

	hooks:connect(Workspace:GetAttributeChangedSignal(GA.CurrentMap), onMapChanged)

	--[[ One pass now, for anything that arrived between a tile's first look
	     and these hooks being connected: HudController builds its tiles in
	     init() and only starts them a phase later, and a model published in
	     that gap would otherwise wait for the next arrival to be noticed. ]]
	retry(true, true)
end

function ItemIcon.stop()
	hooks:clean()
	table.clear(watchedFolders)
	pictureChanged = nil
	started = false
end

return ItemIcon
