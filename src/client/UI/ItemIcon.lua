--!nonstrict
--[[
	ItemIcon — the picture on a hotbar tile, drawn from the item's own model.

	Nobody can upload an image from where this game is built, and the house
	style has none anyway (docs/LOOK.md), so a tile's picture is the item
	itself: a ViewportFrame holding a clone of the model the rest of the game
	already shows for it. The gun the shop spins, the medkit standing in the
	map, the bottle on a Director pad. Change the model and the icon changes
	with it; there is no second picture to keep in step, but for the few pickups
	that come with the game (STAND_INS).

	── ITS OWN COLOURS, ON A LIGHTER PLATE ─────────────────────────────────────
	The model keeps the colours, materials, textures and surface maps its
	artist gave it, because the picture's one job is to be that item: the wooden
	stock, the first-aid case, the orange bottle.

	Most guns here are black, though, and black on this bar's black tile is a
	hole. Three things put that right without lying about the gun's colour:

	  * a plate behind the picture, a soft patch of light the gun stands out
	    against as a clear dark shape;
	  * light from the camera's upper left, strong enough that the side facing
	    the viewer comes out at the part's true colour;
	  * a small lift for a part that is nearly black and has no texture, so its
	    faces are not all one black.

	The tile's state multiplies the picture (ImageColor3): full in your hands, a
	little dimmer in your kit, faded out of reach. Multiplying does nothing to a
	black gun, so whatever has to be seen on one is said by the plate as well:
	an enchantment's colour and the orange of a pickup are on the plate first
	and on the gun second. The numbers and the contrast they were chosen for are
	UITheme.ItemIcon's.

	── WHAT A VIEWPORT DRAWS ───────────────────────────────────────────────────
	Part colours, materials, decals, mesh textures and a SurfaceAppearance's
	colour and bumps all draw. Lights, particles, beams, highlights and anything
	made of GUI do not, so those are taken out rather than cloned for nothing.
	Neon and Glass draw at the lowest quality, which on a picture this size is
	simply their colour. There is no sky in there to reflect, so metal maps do
	nothing and a part's Reflectance would only mix in a grey: it is set to 0.
	See-through parts and the edge pixels of everything else blend against the
	frame's own BackgroundColor3 even though that background is not drawn, so
	paint() keeps it the plate's colour and the edges stay clean.

	── WHICH WAY ROUND ─────────────────────────────────────────────────────────
	Muzzle to the right, seen from the gun's right side. Which way that is, for a
	given model, is Shared/Util/ModelFacing's answer: the same one first person
	and every teammate's copy are held by, so a gun that is wrong here is wrong
	in the hands as well, and WeaponConfig.modelRotation puts all of them right
	at once. studio-scripts/IconSheet.lua draws every picture on one screen and,
	for one weapon, every quarter turn with the number to write down.

	The Classic Tools are the exception, and the reason WeaponConfig.iconRotation
	exists. Roblox holds those itself, by the Tool's own Grip property, so nothing
	about the hand says how their picture should lie. iconRotation is that turn,
	on top, and only pictures read it: this one, and the one the shop and the
	loadout turn slowly (UI/WeaponPreview).

	A pair (the dual pistols) is laid out here rather than drawn as the artist
	left it: both guns side by side the same way, the second a little behind and
	ahead of the first, so the picture says "two".

	── WHERE A MODEL COMES FROM ────────────────────────────────────────────────
	A weapon: ReplicatedStorage.Assets.Weapons, by modelName, id and
	displayName, the order the shop and the viewmodel use. PlaceholderFactory
	publishes a prepared copy there whenever this client could not otherwise
	read one (a grey-box, a model kept in ServerStorage, a Tool), so between
	the user's own models and those, every weapon that has a model anywhere
	has one here.

	Anything else: a supplied Assets.Pickups or Assets.Throwables entry, then a
	live pickup of the same id lying in the world (every pickup carries
	Attributes.PickupTag and its id; Wally carries his own tag), then the kit on
	this player's own back. When none of those exists yet, or the only ones there
	are the server's built-in ones, a stand-in: the built-in one drawn again for
	a tile (STAND_INS), marked provisional and replaced the moment a real one
	turns up. The back mount is provisional too, and so is anything found while a
	new map is being drawn or lying outside the loaded map: all of those can be
	the last map's art (see recordFor).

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
	RenderStepped, no tween. A ViewportFrame is a render pass, so there is one
	per tile and an empty tile has none: its frame is hidden and its model
	destroyed. The plate is one Frame whose gradient is set once and never
	again. Parts past the cap are hidden and then removed from the template, so
	a Clone costs what the picture draws and no more. The textures are the ones
	the gun in the world already loaded.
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
local GunParts = require(Shared.Util.GunParts)
local ModelFacing = require(Shared.Util.ModelFacing)
local Trove = require(Shared.Util.Trove)
local SmithPieces = require(Shared.Util.SmithPieces)
local UITheme = require(Shared.Config.UITheme)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local ImageCheck = require(script.Parent.ImageCheck)
local PadGlyph = require(script.Parent.PadGlyph)
local Widgets = require(script.Parent.Widgets)

local ICON = UITheme.ItemIcon
local COLOR = UITheme.Color
local GA = Attributes.Game
local SLOT = Enums.Slot

local player = Players.LocalPlayer

local ASSETS = "Assets"
--[[ The three folders a client-readable item model can be in. Anything else
     under Assets (rigs, viewmodels, ammo) is not a hotbar item. ]]
local ITEM_FOLDERS: { [string]: boolean } = { Weapons = true, Pickups = true, Throwables = true }

--[[ CarryVisualService's name for the kit on a survivor's back: a medkit or a
     defibrillator, and it says which (see backMount). The hand mount is not
     used. ]]
local CARRIED_BACK = "FL_CarriedBack"

--[[ The mark on a pickup nobody made a model for (Assets/PickupModels, on the
     server). A tile does not copy one of those: STAND_INS is the same thing drawn
     for this size, in fewer parts, and is all there the moment it is asked for. ]]
local BUILT_IN = Attributes.Pickup.BuiltIn

--[[ The glowing disc PlaceholderFactory puts under a floor pickup. A clone of a
     live pickup brings it along, and a medkit icon with a dinner plate under
     it is not a medkit icon. ]]
local FLOOR_MARKER = "Marker"

--[[ What never goes into a picture. Scripts and sounds because a picture runs
     and plays nothing; everything a viewport does not draw; and joints and
     constraints, because every part here is anchored and nothing simulates.
     Decals, textures and surface maps are NOT here: they are the item's own
     look.

     Two lists, because of what may be INSIDE one. The first is the server's
     (STRIPPED_CLASSES in PlaceholderFactory), and those go with everything in
     them, as they do from the copies it prepares. The second go only when there
     is no part in them: an odd place to put one, but both hands still hold that
     part and measure the gun by it, and a picture that lost it could point
     another way. ]]
local STRIPPED_WHOLE = {
	"LuaSourceContainer",
	"BodyMover",
	"ProximityPrompt",
	"ClickDetector",
	"Sound",
	"Camera",
}
local STRIPPED_EMPTY = {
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
	"Humanoid",
	"AnimationController",
	"JointInstance",
	"WeldConstraint",
	"NoCollisionConstraint",
	"Constraint",
}

local SIGNS = { -1, 1 }
local WHITE = Color3.new(1, 1, 1)

--[[ A part at least this see-through draws nothing worth framing or keeping. ]]
local HIDDEN = 0.98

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

-- Position, then a turn in degrees, for the stand-ins below.
local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

--[[ A cylinder lies along its own X. `up` stands one on end and `fore` points one
     at the front; its size reads height (or length) first, then its width twice. ]]
local function up(x: number, y: number, z: number): CFrame
	return at(x, y, z, 0, 0, 90)
end
local function fore(x: number, y: number, z: number): CFrame
	return at(x, y, z, 0, 90, 0)
end

local V = Vector3.new
local rgb = Color3.fromRGB
local INK, STEEL, IRON, PAPER = rgb(24, 24, 26), rgb(150, 153, 158), rgb(66, 68, 72), rgb(232, 232, 228)
local SHELL, HIDE, IVORY = rgb(226, 104, 34), rgb(132, 98, 78), rgb(242, 236, 220)
local RED, YELLOW, OLIVE = rgb(198, 38, 30), rgb(226, 180, 40), rgb(124, 116, 62)
local TRACE, GLASS = rgb(190, 255, 205), rgb(98, 56, 26)
-- The first-aid sign is a white cross on green. On red it is a coat of arms, and red on white an emblem the law keeps.
local FIRST_AID = rgb(0, 128, 76)

--[[
	Stand-ins: what an item looks like when nobody has made a model of it, or the
	map has not shown this client the one it has.

	The same things as the built-in pickups (Assets/PickupModels, on the server),
	in the same places and the same colours, so a tile is the object that was
	lying on the floor. Drawn again rather than copied because a tile is forty
	pixels high: only the parts that carry the outline and the colours, a little
	bolder, and nothing on a side this picture never sees. Change one, change the
	other.

	The front is -Z, and each is wider across than it is deep: the picture looks at
	the broadest side of the box (towardCamera), and a bottle deeper than it is wide
	would show its side and not its label.

	The medkit is the exception: the server builds none on purpose (a map with no
	kit has no kit), so this one is for this picture alone.

	{ size, where, colour, shape? }   shape: "cyl", "ball", or "round", which is an
	                                  ellipsoid filling the size; none is a block
]]
local STAND_INS: { [string]: { { any } } } = {
	[Enums.HealthItem.Medkit] = {
		{ V(2.0, 1.3, 0.8), at(0, 0.65, 0), OLIVE },
		{ V(2.05, 0.12, 0.85), at(0, 0.72, 0), rgb(84, 78, 42) },
		{ V(0.24, 1.35, 0.85), at(0.72, 0.65, 0), rgb(84, 78, 42) },
		{ V(0.24, 1.35, 0.85), at(-0.72, 0.65, 0), rgb(84, 78, 42) },
		{ V(0.9, 0.16, 0.18), at(0, 1.5, 0), IRON },
		{ V(0.14, 0.24, 0.18), at(-0.38, 1.38, 0), IRON },
		{ V(0.14, 0.24, 0.18), at(0.38, 1.38, 0), IRON },
		{ V(1.06, 0.98, 0.06), at(0, 0.65, -0.44), FIRST_AID },
		{ V(0.7, 0.22, 0.06), at(0, 0.65, -0.48), PAPER },
		{ V(0.22, 0.7, 0.06), at(0, 0.65, -0.485), PAPER },
	},
	[Enums.HealthItem.Defibrillator] = {
		{ V(1.84, 0.9, 0.94), at(0, 0.5, 0), SHELL },
		{ V(1.88, 0.94, 0.1), at(0, 0.5, 0.1), INK },
		{ V(0.25, 0.4, 0.4), up(0.8, 0.125, -0.35), INK, "cyl" },
		{ V(0.25, 0.4, 0.4), up(-0.8, 0.125, -0.35), INK, "cyl" },
		{ V(0.25, 0.4, 0.4), up(-0.8, 0.125, 0.35), INK, "cyl" },
		{ V(0.25, 0.4, 0.4), up(0.8, 0.875, -0.35), INK, "cyl" },
		{ V(0.25, 0.4, 0.4), up(-0.8, 0.875, -0.35), INK, "cyl" },
		{ V(0.25, 0.4, 0.4), up(-0.8, 0.875, 0.35), INK, "cyl" },
		{ V(0.25, 0.4, 0.4), up(0.8, 0.875, 0.35), INK, "cyl" },
		-- Two paddles, and the handle behind them.
		{ V(0.16, 0.58, 0.58), up(0.33, 1.03, -0.08), STEEL, "cyl" },
		{ V(0.16, 0.58, 0.58), up(-0.33, 1.03, -0.08), STEEL, "cyl" },
		{ V(0.6, 0.24, 0.2), fore(0.33, 1.26, -0.08), INK },
		{ V(0.6, 0.24, 0.2), fore(-0.33, 1.26, -0.08), INK },
		{ V(1.14, 0.2, 0.2), at(0, 1.42, 0.37), INK, "cyl" },
		{ V(0.14, 0.5, 0.14), at(0.5, 1.18, 0.37), INK },
		{ V(0.14, 0.5, 0.14), at(-0.5, 1.18, 0.37), INK },
		-- The front: a heart trace on a green screen, a red button, a white plate.
		{ V(1.0, 0.54, 0.06), at(0, 0.66, -0.49), INK },
		{ V(0.62, 0.42, 0.04), at(0.14, 0.67, -0.52), rgb(16, 116, 70) },
		{ V(0.17, 0.06, 0.04), at(0.345, 0.61, -0.54), TRACE },
		{ V(0.06, 0.24, 0.04), at(0.225, 0.71, -0.545, 0, 0, 24), TRACE },
		{ V(0.06, 0.32, 0.04), at(0.12, 0.67, -0.55, 0, 0, -21), TRACE },
		{ V(0.2, 0.06, 0.04), at(-0.03, 0.59, -0.54), TRACE },
		{ V(0.08, 0.27, 0.27), fore(-0.33, 0.68, -0.55), RED, "cyl" },
		{ V(0.88, 0.3, 0.06), at(0, 0.21, -0.49), PAPER },
		{ V(0.24, 0.15, 0.08), at(0.23, 0.21, -0.52, 0, 0, -48), RED, "round" },
		{ V(0.24, 0.15, 0.08), at(0.29, 0.21, -0.525, 0, 0, 48), RED, "round" },
	},
	[Enums.PillItem.PainPills] = {
		{ V(0.95, 0.7, 0.7), up(0, 0.475, 0), rgb(226, 122, 26), "cyl" },
		{ V(0.44, 0.73, 0.73), up(0, 0.37, 0), PAPER, "cyl" },
		{ V(0.12, 0.75, 0.75), up(0, 0.55, 0), RED, "cyl" },
		{ V(0.27, 0.8, 0.8), up(0, 1.08, 0), PAPER, "cyl" },
		{ V(0.34, 0.36, 0.1), at(0, 0.34, -0.327), PAPER },
		{ V(0.19, 0.36, 0.06), at(0.207, 0.34, -0.281, 0, -52, 0), PAPER },
		{ V(0.19, 0.36, 0.06), at(-0.207, 0.34, -0.281, 0, 52, 0), PAPER },
		{ V(0.28, 0.07, 0.04), at(0, 0.41, -0.375), INK },
		{ V(0.28, 0.07, 0.04), at(0, 0.29, -0.375), INK },
	},
	[Enums.PillItem.Adrenaline] = {
		{ V(0.34, 0.48, 0.48), up(0, 0.17, 0), rgb(224, 106, 30), "cyl" },
		{ V(0.09, 0.52, 0.52), up(0, 0.37, 0), INK, "cyl" },
		{ V(0.92, 0.4, 0.4), up(0, 0.83, 0), PAPER, "cyl" },
		{ V(0.54, 0.42, 0.42), up(0, 0.68, 0), YELLOW, "cyl" },
		{ V(0.24, 0.26, 0.08), at(0, 1.12, -0.17), INK },
		{ V(0.13, 0.16, 0.08), at(0, 1.12, -0.19), rgb(255, 166, 56) },
		{ V(0.09, 0.47, 0.47), up(0, 1.31, 0), INK, "cyl" },
		{ V(0.3, 0.37, 0.37), up(0, 1.49, 0), rgb(48, 84, 156), "cyl" },
		{ V(0.09, 0.74, 0.14), at(0.28, 1.02, 0), STEEL },
	},
	[Enums.Throwable.PipeBomb] = {
		{ V(0.28, 0.6, 0.6), up(0, 0.15, 0), IRON, "cyl" },
		{ V(1.2, 0.44, 0.44), up(0, 0.82, 0), STEEL, "cyl" },
		{ V(0.28, 0.6, 0.6), up(0, 1.45, 0), IRON, "cyl" },
		{ V(0.12, 0.48, 0.48), up(0, 0.52, 0), INK, "cyl" },
		{ V(0.12, 0.48, 0.48), up(0, 1.08, 0), INK, "cyl" },
		{ V(0.24, 0.24, 0.24), at(0, 1.68, 0), COLOR.Danger, "ball" },
		{ V(0.42, 0.34, 0.16), at(0, 0.8, -0.25), INK },
		{ V(0.32, 0.2, 0.05), at(0, 0.81, -0.32), rgb(214, 44, 30) },
		{ V(0.2, 0.3, 0.3), at(-0.29, 0.72, 0.02), INK },
		{ V(0.23, 0.17, 0.33), at(-0.29, 0.95, 0.02), rgb(196, 118, 48) },
		{ V(0.07, 0.64, 0.07), at(-0.355, 1.31, -0.04, 0, 0, 5), RED },
		{ V(0.3, 0.07, 0.07), at(-0.24, 1.63, -0.03), RED },
		{ V(0.07, 0.74, 0.07), at(0.145, 1.27, -0.335, 4, 0, -3), YELLOW },
		{ V(0.07, 0.07, 0.28), at(0.11, 1.63, -0.23, 0, -24, 0), YELLOW },
	},
	[Enums.Throwable.Molotov] = {
		{ V(0.1, 0.62, 0.62), up(0, 0.05, 0), GLASS, "cyl" },
		{ V(0.7, 0.6, 0.6), up(0, 0.45, 0), rgb(206, 118, 32), "cyl" },
		{ V(0.6, 0.6, 0.6), at(0, 0.86, 0), GLASS, "ball" },
		{ V(0.5, 0.26, 0.26), up(0, 1.3, 0), GLASS, "cyl" },
		{ V(0.11, 0.34, 0.34), up(0, 1.54, 0), GLASS, "cyl" },
		{ V(0.22, 0.64, 0.64), up(0, 0.4, 0), IVORY, "cyl" },
		{ V(0.3, 0.3, 0.3), at(0, 1.66, 0), IVORY, "ball" },
		{ V(0.09, 0.48, 0.24), at(0.19, 1.48, 0, 0, 0, 5), IVORY },
		{ V(0.12, 0.36, 0.17), at(0.25, 1.12, -0.03, 0, 0, 14), rgb(170, 128, 82) },
		{ V(0.09, 0.4, 0.2), at(-0.17, 1.55, 0.02, 0, 0, -20), IVORY },
	},
	[Enums.Throwable.HazardousWaste] = {
		{ V(1.3, 1.16, 1.16), up(0, 0.67, 0), rgb(214, 164, 42), "cyl" },
		{ V(0.1, 1.27, 1.27), up(0, 0.05, 0), IRON, "cyl" },
		{ V(0.09, 1.25, 1.25), up(0, 0.37, 0), rgb(176, 128, 30), "cyl" },
		{ V(0.09, 1.25, 1.25), up(0, 0.94, 0), rgb(176, 128, 30), "cyl" },
		{ V(0.14, 1.2, 1.2), up(0, 1.23, 0), COLOR.Hazard, "cyl" },
		{ V(0.11, 1.3, 1.3), up(0, 1.33, 0), INK, "cyl" },
		{ V(0.08, 1.08, 1.08), up(0, 1.37, 0), rgb(214, 164, 42), "cyl" },
		{ V(0.62, 0.2, 0.2), up(0.45, 0.94, -0.395), COLOR.Hazard, "cyl" },
		{ V(0.24, 0.24, 0.24), at(0.45, 0.63, -0.4), COLOR.Hazard, "ball" },
		{ V(0.6, 0.13, 0.13), up(0.456, 0.33, -0.42), COLOR.Hazard, "cyl" },
		{ V(0.32, 0.16, 0.16), up(-0.31, 1.08, -0.44), COLOR.Hazard, "cyl" },
		{ V(0.19, 0.19, 0.19), at(-0.31, 0.92, -0.44), COLOR.Hazard, "ball" },
		{ V(0.13, 0.58, 0.58), up(0.52, 0.065, -0.5), COLOR.Hazard, "cyl" },
		{ V(0.48, 0.48, 0.05), at(-0.04, 0.6, -0.59, 0, 0, 45), INK },
		{ V(0.37, 0.37, 0.05), at(-0.04, 0.6, -0.61, 0, 0, 45), PAPER },
		{ V(0.09, 0.2, 0.05), at(-0.04, 0.66, -0.63), INK },
		{ V(0.09, 0.08, 0.05), at(-0.04, 0.49, -0.63), INK },
	},
	[Enums.Throwable.Wally] = {
		{ V(1.3, 1.02, 1.5), at(0, 0.56, 0.18), HIDE, "round" },
		{ V(1.0, 0.74, 0.9), at(0, 0.93, -0.02), HIDE, "round" },
		{ V(0.86, 0.76, 0.8), at(0, 1.16, -0.18), HIDE, "round" },
		{ V(0.72, 0.72, 0.72), at(0, 0.38, -0.32), rgb(255, 214, 140), "ball" },
		{ V(0.38, 0.3, 0.32), at(0.15, 1.04, -0.54), rgb(176, 140, 114), "round" },
		{ V(0.38, 0.3, 0.32), at(-0.15, 1.04, -0.54), rgb(176, 140, 114), "round" },
		{ V(0.2, 0.14, 0.12), at(0, 1.17, -0.65), INK, "round" },
		{ V(0.15, 0.48, 0.13), at(0.14, 0.82, -0.62, -6, 0, 4), IVORY, "round" },
		{ V(0.15, 0.48, 0.13), at(-0.14, 0.82, -0.62, -6, 0, -4), IVORY, "round" },
		{ V(0.16, 0.16, 0.16), at(0.22, 1.3, -0.48), INK, "ball" },
		{ V(0.16, 0.16, 0.16), at(-0.22, 1.3, -0.48), INK, "ball" },
		{ V(0.62, 0.18, 0.36), at(0.66, 0.16, -0.2, 0, 24, -14), rgb(104, 76, 60), "round" },
		{ V(0.62, 0.18, 0.36), at(-0.66, 0.16, -0.2, 0, -24, 14), rgb(104, 76, 60), "round" },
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
	-- The share of the picture this one may fill: ICON.Fill, or iconFill.
	fill: number,
	provisional: boolean,
	source: Instance?,
	-- What is on a gun from the workbench, as GunParts.key says it, or nil.
	look: string?,
}

--[[ By weapon id, as each was made. And one more of a gun somebody has worked on, under its id and
     BUILT: the shop's wall and the hotbar can show the same gun both ways at once. ]]
local BUILT = "\n"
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
     are supplied as Tools, which the engine counts as Models anyway. ]]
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

--[[ The model a weapon's picture is drawn from. ]]
local function weaponSource(itemId: string, definition: any): Instance?
	return findIn(assetFolder("Weapons"), { definition.modelName, itemId, definition.displayName })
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

	A built-in one is passed over: see BUILT_IN.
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
			and not found:GetAttribute(BUILT_IN)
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

--[[ The kit on this player's own back, if it is the one asked for. Checked,
     because both Health items go there: for a moment after a swap the back still
     shows the one that was given up. ]]
local function backMount(itemId: string): Instance?
	local character = player.Character
	local kit = if character then character:FindFirstChild(CARRIED_BACK) else nil
	if kit and kit:GetAttribute(Attributes.Pickup.ItemId) == itemId and not kit:GetAttribute(BUILT_IN) then
		return kit
	end
	return nil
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
		part.CFrame = entry[2]
		part.Color = entry[3]
		part.Shape = if entry[4] == "cyl"
			then Enum.PartType.Cylinder
			elseif entry[4] == "ball" then Enum.PartType.Ball
			else Enum.PartType.Block
		part.Anchored = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if entry[4] == "round" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		part.Parent = model
	end
	return model
end

-- ── preparing it ────────────────────────────────────────────────────────────

--[[
	The copy as a Model, or nil for something that is not one.

	A Tool needs nothing done to it: in Roblox's class tree a Tool IS a Model
	(Tool, BackpackItem, Model), so a copy of one is drawn as it stands. That
	also means its Grip property, the hold the engine welds the four Classic
	Brickbattle weapons by, plays no part in their pictures. They are posed like
	any other model, from their own pivot, and turned by their iconRotation.
	Reading the Grip here instead would move all four away from the picture they
	have now.
]]
local function asModel(copy: Instance): Model?
	if copy:IsA("Model") then
		return copy
	end
	copy:Destroy()
	return nil
end

local function isAny(instance: Instance, classes: { string }): boolean
	for _, className in classes do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

--[[ The floor marker is a pickup's. A weapon's own part may be called anything,
     and taking one out here would measure a different gun from the one the hands
     measure. ]]
local function strip(model: Model, isWeapon: boolean)
	for _, descendant in model:GetDescendants() do
		if descendant.Parent == nil then
			continue
		end
		if descendant:IsA("BasePart") then
			if not isWeapon and descendant.Name == FLOOR_MARKER then
				descendant:Destroy()
			end
		elseif
			isAny(descendant, STRIPPED_WHOLE)
			or (isAny(descendant, STRIPPED_EMPTY) and not descendant:FindFirstChildWhichIsA("BasePart", true))
		then
			descendant:Destroy()
		end
	end
end

--[[ Takes the copy out of everything that looks things up by tag or by
     attribute. See the header: a template carrying FL_Pickup and an item id
     would be cloned into PlayerGui as a second pickup. Every tag goes, whatever
     it is (the map family's own tag as well as the pickup's); the attributes
     that go are the ones that say "pickup" and "Wally", by the names
     Attributes owns. Anything else stays. ]]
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

--[[ Whether a part's look comes from a picture rather than from its Color: a
     mesh texture, a surface map, or a textured mesh inside it. ]]
local function isTextured(part: BasePart): boolean
	if part:IsA("MeshPart") and part.TextureID ~= "" then
		return true
	end
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceAppearance") or (child:IsA("FileMesh") and child.TextureId ~= "") then
			return true
		end
	end
	return false
end

--[[ A near-black colour, raised a little. The same amount goes on every
     channel, which leaves the hue exactly where it was, and it shrinks to
     nothing at BlackKnee, so a black receiver still sits under a dark grey
     magazine and every other colour is untouched. ]]
local function lifted(color: Color3): Color3
	local bright = luma(color)
	if bright >= ICON.BlackKnee then
		return color
	end
	local lift = ICON.BlackFloor * (1 - bright / ICON.BlackKnee)
	return Color3.new(math.min(color.R + lift, 1), math.min(color.G + lift, 1), math.min(color.B + lift, 1))
end

--[[ Makes a copy fit to be looked at, in its own colours. See the header for
     what each line is about.

     LocalTransparencyModifier is the one that is easy to miss: Roblox's own
     camera hides a first-person player's body with it, and the medkit on that
     body's back is one of the places a picture comes from. It hides decals
     the same way, and the kit's sign can be one. ]]
local function dress(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("Decal") then
			part.LocalTransparencyModifier = 0
		elseif part:IsA("BasePart") then
			if not isTextured(part) then
				part.Color = lifted(part.Color)
			end
			part.Reflectance = 0
			part.LocalTransparencyModifier = 0
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
		end
	end
end

--[[ Whether a part puts anything in the picture: itself, or a decal stuck on
     it. Roblox draws a Decal on a part that is wholly see-through, and that is
     a common way to put a sticker on a model, so such a part is not nothing: a
     medkit built that way would otherwise lose its cross. (A Texture is a
     Decal in Roblox's class tree.) ]]
local function shows(part: BasePart): boolean
	if part.Transparency < HIDDEN then
		return true
	end
	for _, child in part:GetChildren() do
		if child:IsA("Decal") and child.Transparency < HIDDEN then
			return true
		end
	end
	return false
end

local function visibleParts(model: Model): { BasePart }
	local parts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and shows(descendant) then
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
     ones, and destroying it here would take them with it. Its decals do go
     here, or a hidden part would still count as something to see (shows). ]]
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
		for _, child in parts[index]:GetChildren() do
			if child:IsA("Decal") then
				child:Destroy()
			end
		end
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
				and not shows(descendant)
				and descendant.Parent ~= nil
				and descendant:FindFirstChildWhichIsA("BasePart", true) == nil
			then
				descendant:Destroy()
				dropped = true
			end
		end
	until not dropped
end

--[[
	A frame whose -Z is the barrel and whose +Y is up, for a weapon or for one gun
	of a pair (`heldBy` is that gun's Handle).

	Nothing is decided here. ModelFacing reads the model, and first person and the
	server take the same reading, so the tile cannot disagree with the hands about
	a gun. This is where each used to have a rule of its own.
]]
local function weaponFrame(model: Model, definition: any, heldBy: BasePart?): CFrame
	local rotation = if definition then definition.modelRotation else nil
	local reading = ModelFacing.read(model, rotation, heldBy, ModelFacing.isMelee(definition))
	return if reading then reading.frame else model:GetPivot()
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

--[[
	Lays a pair out for its picture and answers the frame to look at it in: the
	second gun parallel to the first and a little behind, ahead of and above it
	(UITheme's PairBehind, PairForward and PairUp, each a share of the first gun's
	own size).

	The artist's spacing is thrown away, as the first-person view throws it
	away. A pair is modelled side by side across the barrels, and seen from the
	side that is one gun exactly behind the other, or two half a tile apart.

	Each gun is turned by its own reading, which makes them parallel whatever the
	artist did. That is what the hands do with a pair as well.
]]
local function layPair(pair: { ModelFacing.Half }, definition: any, extra: CFrame): CFrame
	local first, second = pair[1].model, pair[2].model
	local own = weaponFrame(first, definition, pair[1].handle)
	local frame = own * extra
	local firstParts, secondParts = visibleParts(first), visibleParts(second)
	if #firstParts == 0 or #secondParts == 0 then
		return frame -- only one gun to see, so there is nothing to lay out
	end
	local other = weaponFrame(second, definition, pair[2].handle)
	second:PivotTo(own * other:Inverse() * second:GetPivot())
	local firstLow, firstHigh = extentsIn(firstParts, frame)
	local secondLow, secondHigh = extentsIn(secondParts, frame)
	local size = firstHigh - firstLow
	-- The frame's own axes: +X is at the viewer, +Y up, -Z where the muzzle points.
	local step = Vector3.new(-size.X * ICON.PairBehind, size.Y * ICON.PairUp, -size.Z * ICON.PairForward)
	local move = (firstLow + firstHigh) * 0.5 + step - (secondLow + secondHigh) * 0.5
	second:PivotTo(second:GetPivot() + frame:VectorToWorldSpace(move))
	return frame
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
			--[[ The broad face is the front (-Z): stand in front of it, swung
			     toward -X, the viewer's right, as for a gun. That turns the
			     face to the left, where the light comes from. Swung the other
			     way it turned out of the light, and a medkit's sign drew
			     at three quarters of its own colour. ]]
			return Vector3.new(
				-math.cos(pitch) * math.sin(yaw),
				math.sin(pitch),
				-math.cos(pitch) * math.cos(yaw)
			)
		end
	end
	-- From the right side (+X), swung toward the front (-Z).
	return Vector3.new(math.cos(pitch) * math.cos(yaw), math.sin(pitch), -math.cos(pitch) * math.sin(yaw))
end

--[[ The picture's own turn for a weapon, on top of the way it is held: a Classic
     Tool's WeaponConfig.iconRotation in the game, or whatever
     studio-scripts/IconSheet.lua is trying. In degrees, by the same convention as
     modelRotation because it goes through the same function, or a CFrame when the
     sheet has worked one out. ]]
type Turn = Vector3 | CFrame

-- What is put on a gun before its picture is made: the line of its build, and its name.
type Smithed = { id: string, text: string?, tag: string? }

--[[ Whether a part of a gun counts for how near the camera stands. A charm and a name plate do not: the
     gun is what has to be known at a glance, and it would be drawn smaller for what hangs from it. ]]
local function counts(part: BasePart): boolean
	local place = part:GetAttribute(SmithPieces.Mark)
	return place ~= "Charm" and place ~= "Plate"
end

local function prepare(
	source: Instance,
	isWeapon: boolean,
	definition: any,
	provisional: boolean,
	turn: Turn?,
	smithed: Smithed?
): Record?
	local ok, copy = pcall(function()
		return source:Clone()
	end)
	if not ok or not copy then
		return nil
	end
	local model = asModel(copy)
	if not model then
		return nil
	end
	if smithed then
		local fitted, why = pcall(GunParts.fit, model, smithed.id, smithed.text, smithed.tag)
		if not fitted then
			warn(
				string.format(
					"[ItemIcon] the %s is drawn without all of its parts: %s",
					smithed.id,
					tostring(why)
				)
			)
		end
	end
	strip(model, isWeapon)
	-- Measured before anything is hidden: the grip may sit on a small part.
	local frame = model:GetPivot()
	if isWeapon then
		local extra: CFrame = if typeof(turn) == "CFrame" then turn else ModelFacing.turn(turn)
		local pair = if definition and definition.dualWield then ModelFacing.halvesOf(model) else nil
		frame = if pair then layPair(pair, definition, extra) else weaponFrame(model, definition) * extra
	end
	dress(model)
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
	if smithed then
		local own = {}
		for _, part in parts do
			if counts(part) then
				table.insert(own, part)
			end
		end
		parts = if #own > 0 then own else parts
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
		fill = if definition and typeof(definition.iconFill) == "number"
			then definition.iconFill
			else ICON.Fill,
		provisional = provisional,
	}
end

--[[ How far back the camera stands to fit every corner, with the record's fill
     to spare, in a frame `aspect` wide for each unit tall. Exact for a perspective
     camera: each corner is fitted at its own depth. ]]
local function distanceFor(record: Record, aspect: number): number
	local tanV = math.tan(math.rad(ICON.FieldOfView) * 0.5)
	local pad = 1 / math.max(record.fill, 0.1)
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
	local before = weaponTemplates[itemId]
	if before then
		-- The same gun with something else on it: one of those a gun is kept.
		before.model:Destroy()
		table.remove(weaponOrder, table.find(weaponOrder, itemId) or #weaponOrder + 1)
	end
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
local function recordFor(itemId: string, slot: string, text: string?, tag: string?): Record?
	local definition = WeaponConfig.get(itemId)
	if definition then
		local look = GunParts.key(itemId, text, tag)
		local under = if look ~= "" then itemId .. BUILT else itemId
		local cached = weaponTemplates[under]
		if cached and (look == "" or cached.look == look) then
			return cached
		end
		local source = weaponSource(itemId, definition)
		--[[ iconRotation was read off a Classic weapon's Tool. Without that Tool in
		     the place the picture is the server's own grey shape, already the right
		     way round, and the same turn laid it on its side or pointed it back. ]]
		local record = if source
			then prepare(
				source,
				true,
				definition,
				false,
				if source:IsA("Tool") then definition.iconRotation else nil,
				if look ~= "" then { id = itemId, text = text, tag = tag } else nil
			)
			else nil
		if record then
			record.look = if look ~= "" then look else nil
			rememberWeapon(under, record)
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

--[[ A copy of the model a tile draws for this item, for the hands that open it
     (Weapon/HealHands) and the kit on the floor beside a teammate (Effects/HealProps):
     where its middle is, and the way its picture is seen from, both in the world as it
     stands. Nil when there is nothing at all to draw. The caller's to destroy. ]]
function ItemIcon.modelOf(itemId: string, slot: string): (Model?, Vector3?, Vector3?)
	local record = recordFor(itemId, slot)
	if not record then
		return nil, nil, nil
	end
	return record.model:Clone(), record.centre, record.toCamera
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

	--[[ The plate: the soft patch of light a black gun stands out against. It
	     reaches past the holder to the tile's own top and sides, because a
	     lighter box inside the tile would be a frame round the picture rather
	     than light behind it. So it is round as the tile is, which does not clip
	     it. Its gradient is only transparency and is set once; paint() moves the
	     plate's own colour and transparency, which is the cheap half of the two. ]]
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.BackgroundColor3 = ICON.Plate
	plate.BackgroundTransparency = ICON.PlateCarried
	plate.BorderSizePixel = 0
	plate.Position = UDim2.fromOffset(-ICON.Inset, -ICON.Top)
	plate.Size = UDim2.new(1, ICON.Inset * 2, 1, ICON.Top + ICON.PlateTail)
	plate.Visible = false
	plate.Parent = holder
	Widgets.round(plate, UITheme.Shape.Tile)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = ICON.PlateFade
	fade.Parent = plate

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Render"
	viewport.BackgroundColor3 = ICON.Plate
	viewport.BackgroundTransparency = 1
	viewport.BorderSizePixel = 0
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.ZIndex = 2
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
		plate = plate,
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
		-- What is on a gun from the workbench: its line, its name, and the look of both.
		text = nil :: string?,
		tag = nil :: string?,
		look = "",
		state = "empty",
		-- What set() last answered: is the tile drawn, or does it need words?
		drawn = false,
		-- What paint() last wrote, so an unchanged tile writes nothing.
		color = nil :: Color3?,
		transparency = nil :: number?,
		plateColor = nil :: Color3?,
		plateTransparency = nil :: number?,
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
	self.plate.Visible = false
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
		image.ZIndex = 2
		image.ScaleType = Enum.ScaleType.Fit
		image.Parent = self.holder
		self.image = image
	end
	ImageCheck.verify(imageId, string.format("the %s hotbar icon", itemId))
	image.Image = imageId
	image.ImageColor3 = self.color or ICON.Carried
	image.ImageTransparency = self.transparency or 0
	image.Visible = true
	self.plate.Visible = true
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

	`text` is the line of a gun's build (Util/GunBuild) and `tag` its name: the tile
	shows it as its owner made it. Without them it is the gun as the shop sells it.
]]
function Icon:set(itemId: string, slot: string, force: boolean?, text: string?, tag: string?): boolean
	local same = itemId == self.itemId and slot == self.slot
	if same and text == self.text and tag == self.tag and not force then
		return self.drawn
	end
	local look = if text or tag then GunParts.key(itemId, text, tag) else ""
	self.text, self.tag = text, tag
	if same and look == self.look and not force then
		return self.drawn
	end
	self.itemId, self.slot, self.look = itemId, slot, look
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

	local record = recordFor(itemId, slot, self.text, self.tag)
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
		self:_stand(clone, record)
	end
	self.state = if record.provisional then "provisional" else "model"
	return true
end

--[[ Puts a prepared model on show and points the camera at it. ]]
function Icon:_stand(model: Model, record: Record)
	model.Parent = self.viewport
	self.model = model
	self.record = record
	self:_frame()
	self.viewport.Visible = true
	self.plate.Visible = true
	self.holder.Visible = true
end

--[[
	Draws a weapon turned by `turn` instead of by its own iconRotation, on top of
	the way it is held, and from `source` instead of the model its tile uses when
	one is given. False when there is no model.

	Only studio-scripts/IconSheet.lua calls it, to try every quarter turn of a
	gun that is the wrong way round. Nothing is cached, so trying a turn can
	never change what a tile shows.
]]
function Icon:preview(itemId: string, turn: any, source: Instance?): boolean
	self:_clear()
	self.itemId, self.slot, self.state, self.drawn = itemId, "", "preview", false
	self.text, self.tag, self.look = nil, nil, ""
	local definition = WeaponConfig.get(itemId)
	local from = source or (if definition then weaponSource(itemId, definition) else nil)
	local record = if from then prepare(from, true, definition, false, turn) else nil
	if record then
		self:_stand(record.model, record)
		self.drawn = true
	end
	return self.drawn
end

--[[
	The tile's state, on the picture and on the plate behind it.

	The picture's tint multiplies its real colours, so white leaves them alone
	and black never moves. That is why an enchantment and the pickup flash
	colour the plate as well: a black rifle under a blue tint is a black rifle,
	and on a blue plate it is an enchanted one.

	Written only when it changes: the pickup flash repaints every frame for its
	half second, everything else on change.
]]
function Icon:paint(selected: boolean, reachable: boolean, enchant: Color3?, flash: number)
	local color: Color3 = if selected then ICON.Selected else ICON.Carried
	local transparency = 0
	local plateColor: Color3 = ICON.Plate
	local plateTransparency = if selected then ICON.PlateSelected else ICON.PlateCarried
	if not reachable then
		color, transparency = ICON.OutOfReach, ICON.OutOfReachTransparency
		plateTransparency = ICON.PlateOutOfReach
	elseif enchant then
		local lean = WHITE:Lerp(enchant, ICON.EnchantTint)
		color = Color3.new(color.R * lean.R, color.G * lean.G, color.B * lean.B)
		plateColor = plateColor:Lerp(enchant, ICON.EnchantPlate)
	end
	if flash > 0 then
		local lit = math.clamp(flash, 0, 1)
		color = color:Lerp(ICON.Flash, lit * ICON.FlashTint)
		plateColor = plateColor:Lerp(ICON.Flash, lit)
		plateTransparency *= 1 - lit
	end
	if color ~= self.color or transparency ~= self.transparency then
		self.color, self.transparency = color, transparency
		self.viewport.ImageColor3 = color
		self.viewport.ImageTransparency = transparency
		if self.image then
			self.image.ImageColor3 = color
			self.image.ImageTransparency = transparency
		end
	end
	if plateColor ~= self.plateColor or plateTransparency ~= self.plateTransparency then
		self.plateColor, self.plateTransparency = plateColor, plateTransparency
		self.plate.BackgroundColor3 = plateColor
		self.plate.BackgroundTransparency = plateTransparency
		-- What the picture's soft edges blend into. See the header.
		self.viewport.BackgroundColor3 = plateColor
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
	return icon:set(icon.itemId, icon.slot, true, icon.text, icon.tag) ~= before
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
