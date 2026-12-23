--!strict
--[[
	SupplyCrateModel — the crate that came down with a supply drop.

	A slatted wooden crate on a pallet, iron at the corners, two ratchet straps
	over the lid. The landing sprang one side of it and shifted the lid, so it
	stands open. The parachute came down over one corner: cloth hangs off the
	lid there, runs to the ground between two of the items, and the canopy lies
	beyond them in two heaps with its cords still on the ring. A strobe blinks
	on the lid, which is how it is found at night.

	── IT NEVER COVERS AN ITEM ────────────────────────────────────────────────
	SupplyDrop stands five items on a ring of 3.2 studs round it, each on a glow
	that is 2.5 studs across to the outside of its rim. The crate keeps inside
	that ring of glows, and the cloth and the cords leave it through the gap
	between two of them, which is 1.26 studs wide where it is narrowest. In the
	model +X points out through that gap. Moving an item, or anything here, means
	measuring that again.

	── AND IT IS NOT SOLID, ON PURPOSE ────────────────────────────────────────
	No part of it collides, answers a ray or a touch. A solid body was weighed
	up and given up, for two reasons:

	  * It appears where people are. Pads are open ground and a drop is walked
	    up to, so a survivor or a zombie can be standing on the one it lands on,
	    and a body inside a solid part is thrown clear of it.
	  * The horde would be caught on it. A zombie that can see a survivor walks
	    straight at them, and it looks from three studs up, over a crate this
	    low: it would press against the wood until its stuck timer sent it round.

	Rays are not a third. A part that collides answers every one of them
	whatever its CanQuery says, and an ordinary solid crate would stop bullets,
	the TAKE prompt and the rays Last Light's flare and Campaign's helicopter
	find their floor by. But a part in the "Shattered" group (init.server) is
	solid to survivors and the horde and is not there for any of those. A solid
	crate, if one is ever wanted, is one unseen block in that group, turned
	solid once nobody stands in it.

	── WHAT IT IS ─────────────────────────────────────────────────────────────
	95 parts and one small light, on a pallet 2.6 studs square and 2.7 high with
	the strobe; the canopy reaches 10.2 studs out. Where it has no ground to lie
	on (build's second argument left out) the canopy, the cloth down to it and
	the cords are not built, and 70 parts are. Everything is anchored. Only the
	crate's body casts a shadow. Nothing runs at require time, and build returns
	a fresh, unparented Model.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaycastUtil = require(ReplicatedStorage:WaitForChild("Shared").Util.RaycastUtil)

local SupplyCrateModel = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

--[[ Position, then rotation in DEGREES, applied as CFrame.Angles does. ]]
local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	local frame = CFrame.new(x, y, z)
	if rx or ry or rz then
		frame *= CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
	end
	return frame
end

local M = Enum.Material

local TIMBER = rgb(150, 113, 74)
local TIMBER_PALE = rgb(168, 130, 88)
local TIMBER_DARK = rgb(122, 90, 58)
local INSIDE = rgb(38, 30, 24)
local STRAW = rgb(190, 164, 108)
local STRAW_PALE = rgb(206, 180, 122)
local STRAW_DARK = rgb(172, 146, 92)
local IRON = rgb(50, 51, 54)
local BLACK = rgb(24, 24, 26)
local CHROME = rgb(190, 192, 197)
local WEBBING = rgb(226, 148, 44)
local BULB = rgb(255, 246, 226)
local INK = rgb(34, 28, 22)
-- The canopy's two colors, and the orange where the cloth hangs in its own shade.
local ORANGE = rgb(214, 104, 40)
local ORANGE_DIM = rgb(176, 80, 32)
local CREAM = rgb(226, 219, 204)
local CORD = rgb(206, 200, 186)

--[[ Where the canopy lies, for whoever finds it a piece of ground: how far out
     through the gap it begins and ends, and how far it spreads to each side. ]]
SupplyCrateModel.Canopy = table.freeze({ Near = 3.7, Far = 10.2, Side = 2.9 })

--[[ The crate stands turned, its sprung side (its own -Z) toward another gap,
     so no corner of it points at an item. The door hangs from the pallet's
     edge and the lid is hinged where the wreck left it, along the back. ]]
local CRATE = at(0, 0, 0, 0, 126, 0)
local DOOR = CRATE * at(0, 0.42, -1.15, -12, 0, 2)
local LID = CRATE * at(0, 2.1, 1.16, 9, 5, 0)

--[[ One row per part: name, size, where, color, material, flags.
       cyl / ball   the part's shape (a Cylinder lies along its own X axis)
       shadow       it casts one; only the body does
       strobe       carries the light and the flash ]]
local PARTS: { { any } } = {
	-- Pallet
	{ "Bearer", V(0.26, 0.26, 2.54), CRATE * at(-1.12, 0.14, 0), TIMBER_DARK, M.Wood },
	{ "Bearer", V(0.26, 0.26, 2.54), CRATE * at(0, 0.14, 0), TIMBER_DARK, M.Wood },
	{ "Bearer", V(0.26, 0.26, 2.54), CRATE * at(1.12, 0.14, 0), TIMBER_DARK, M.Wood },
	{ "Deck Board", V(2.56, 0.1, 0.42), CRATE * at(0, 0.32, -1.06), TIMBER, M.Wood },
	{ "Deck Board", V(2.56, 0.1, 0.42), CRATE * at(0, 0.32, -0.53), TIMBER_PALE, M.Wood },
	{ "Deck Board", V(2.56, 0.1, 0.42), CRATE * at(0, 0.32, 0), TIMBER, M.Wood },
	{ "Deck Board", V(2.56, 0.1, 0.42), CRATE * at(0, 0.32, 0.53), TIMBER_DARK, M.Wood },
	{ "Deck Board", V(2.56, 0.1, 0.42), CRATE * at(0, 0.32, 1.06), TIMBER, M.Wood },
	-- The dark behind the slats, and the packing: a bed of it, and two heaps where it was dug into
	{ "Inside", V(2.12, 1.66, 0.06), CRATE * at(0, 1.22, 1.07), INSIDE, M.SmoothPlastic, "shadow" },
	{ "Inside", V(0.06, 1.66, 2.12), CRATE * at(-1.07, 1.22, 0), INSIDE, M.SmoothPlastic, "shadow" },
	{ "Inside", V(0.06, 1.66, 2.12), CRATE * at(1.07, 1.22, 0), INSIDE, M.SmoothPlastic, "shadow" },
	{ "Straw", V(2.06, 0.95, 2.06), CRATE * at(0, 0.89, 0), STRAW, M.Grass, "shadow" },
	{ "Straw", V(1.76, 1.76, 1.76), CRATE * at(-0.14, 0.72, 0.12), STRAW_PALE, M.Grass, "ball" },
	{ "Straw", V(1.2, 1.2, 1.2), CRATE * at(0.42, 0.93, -0.42), STRAW_DARK, M.Grass, "ball" },
	-- Three sides still standing
	{ "Slat", V(2.26, 0.37, 0.1), CRATE * at(0, 0.62, 1.15), TIMBER, M.Wood },
	{ "Slat", V(2.26, 0.37, 0.1), CRATE * at(0, 1.03, 1.15), TIMBER_PALE, M.Wood },
	{ "Slat", V(2.26, 0.37, 0.1), CRATE * at(0, 1.44, 1.15), TIMBER, M.Wood },
	{ "Slat", V(2.26, 0.37, 0.1), CRATE * at(0, 1.85, 1.15), TIMBER_DARK, M.Wood },
	{ "Slat", V(0.1, 0.37, 2.26), CRATE * at(-1.15, 0.62, 0), TIMBER_DARK, M.Wood },
	{ "Slat", V(0.1, 0.37, 2.26), CRATE * at(-1.15, 1.03, 0), TIMBER, M.Wood },
	{ "Slat", V(0.1, 0.37, 2.26), CRATE * at(-1.15, 1.44, 0), TIMBER_PALE, M.Wood },
	{ "Slat", V(0.1, 0.37, 2.26), CRATE * at(-1.15, 1.85, 0), TIMBER, M.Wood },
	{ "Slat", V(0.1, 0.37, 2.26), CRATE * at(1.15, 0.62, 0), TIMBER, M.Wood },
	{ "Slat", V(0.1, 0.37, 2.26), CRATE * at(1.15, 1.03, 0), TIMBER_DARK, M.Wood },
	{ "Slat", V(0.1, 0.37, 2.26), CRATE * at(1.15, 1.44, 0), TIMBER, M.Wood },
	{ "Slat", V(0.1, 0.37, 2.26), CRATE * at(1.15, 1.85, 0), TIMBER_PALE, M.Wood },
	-- And the one that sprang
	{ "Door Slat", V(2.1, 0.37, 0.1), DOOR * at(0, 0.2, 0), TIMBER_PALE, M.Wood },
	{ "Door Slat", V(2.1, 0.37, 0.1), DOOR * at(0, 0.61, 0), TIMBER, M.Wood },
	{ "Door Slat", V(2.1, 0.37, 0.1), DOOR * at(0, 1.02, 0), TIMBER_DARK, M.Wood },
	{ "Door Slat", V(2.1, 0.37, 0.1), DOOR * at(0, 1.43, 0), TIMBER, M.Wood },
	{ "Door Batten", V(0.22, 1.66, 0.1), DOOR * at(-0.8, 0.81, -0.09), TIMBER_DARK, M.Wood },
	{ "Door Batten", V(0.22, 1.66, 0.1), DOOR * at(0.8, 0.81, -0.09), TIMBER_DARK, M.Wood },
	-- Corner irons. The one under the cloth goes without its bolts: nobody sees them.
	{ "Corner Iron", V(0.17, 1.76, 0.17), CRATE * at(-1.17, 1.25, -1.17), IRON, M.Metal },
	{ "Corner Iron", V(0.17, 1.76, 0.17), CRATE * at(1.17, 1.25, -1.17), IRON, M.Metal },
	{ "Corner Iron", V(0.17, 1.76, 0.17), CRATE * at(-1.17, 1.25, 1.17), IRON, M.Metal },
	{ "Corner Iron", V(0.17, 1.76, 0.17), CRATE * at(1.17, 1.25, 1.17), IRON, M.Metal },
	{ "Bolt", V(0.08, 0.1, 0.1), CRATE * at(-1.235, 0.62, -1.17), CHROME, M.Metal, "cyl" },
	{ "Bolt", V(0.08, 0.1, 0.1), CRATE * at(-1.235, 1.86, -1.17), CHROME, M.Metal, "cyl" },
	{ "Bolt", V(0.08, 0.1, 0.1), CRATE * at(1.235, 0.62, -1.17), CHROME, M.Metal, "cyl" },
	{ "Bolt", V(0.08, 0.1, 0.1), CRATE * at(1.235, 1.86, -1.17), CHROME, M.Metal, "cyl" },
	{ "Bolt", V(0.08, 0.1, 0.1), CRATE * at(1.235, 0.62, 1.17), CHROME, M.Metal, "cyl" },
	{ "Bolt", V(0.08, 0.1, 0.1), CRATE * at(1.235, 1.86, 1.17), CHROME, M.Metal, "cyl" },
	-- Lid
	{ "Lid Board", V(0.46, 0.1, 2.46), LID * at(-0.97, 0.05, -1.18), TIMBER, M.Wood, "shadow" },
	{ "Lid Board", V(0.46, 0.1, 2.46), LID * at(-0.485, 0.05, -1.18), TIMBER_PALE, M.Wood, "shadow" },
	{ "Lid Board", V(0.46, 0.1, 2.46), LID * at(0, 0.05, -1.18), TIMBER_DARK, M.Wood, "shadow" },
	{ "Lid Board", V(0.46, 0.1, 2.46), LID * at(0.485, 0.05, -1.18), TIMBER, M.Wood, "shadow" },
	{ "Lid Board", V(0.46, 0.1, 2.46), LID * at(0.97, 0.05, -1.18), TIMBER_PALE, M.Wood, "shadow" },
	{ "Lid Batten", V(2.36, 0.1, 0.24), LID * at(0, 0.15, -0.3), TIMBER_DARK, M.Wood },
	{ "Lid Batten", V(2.36, 0.1, 0.24), LID * at(0, 0.15, -2.06), TIMBER_DARK, M.Wood },
	-- Two straps: up the back, over the lid, and down the front as far as the door let them
	{ "Strap", V(0.2, 1.78, 0.04), CRATE * at(-0.62, 1.25, 1.22), WEBBING, M.Fabric },
	{ "Strap", V(0.2, 1.78, 0.04), CRATE * at(0.62, 1.25, 1.22), WEBBING, M.Fabric },
	{ "Strap", V(0.2, 0.04, 2.5), LID * at(-0.62, 0.22, -1.18), WEBBING, M.Fabric },
	{ "Strap", V(0.2, 0.04, 2.5), LID * at(0.62, 0.22, -1.18), WEBBING, M.Fabric },
	{ "Strap", V(0.2, 0.5, 0.04), CRATE * at(-0.83, 2.46, -1.18, 4, 5, 3), WEBBING, M.Fabric },
	{ "Strap", V(0.2, 0.84, 0.04), CRATE * at(0.41, 2.36, -1.455, 31.1, 0, 0), WEBBING, M.Fabric },
	{ "Strap", V(0.2, 0.48, 0.04), DOOR * at(0.42, 1.41, -0.12), WEBBING, M.Fabric },
	{ "Ratchet", V(0.3, 0.32, 0.1), CRATE * at(0.62, 1.44, 1.28), CHROME, M.Metal },
	{ "Ratchet Handle", V(0.24, 0.3, 0.06), CRATE * at(0.62, 1.7, 1.33, 14, 0, 0), IRON, M.Metal },
	{ "Ratchet", V(0.3, 0.32, 0.1), DOOR * at(0.42, 1.08, -0.17), CHROME, M.Metal },
	{ "Ratchet Handle", V(0.24, 0.26, 0.06), DOOR * at(0.43, 0.87, -0.21, -10, 0, 0), IRON, M.Metal },
	-- The ring every cord runs to
	{ "Ring", V(0.08, 0.24, 0.24), at(1.85, 2.36, 0.29, 0, 81, 0), CHROME, M.Metal, "cyl" },
	-- Strobe
	{
		"Strobe Base",
		V(0.14, 0.4, 0.4),
		LID * at(-0.2, 0.27, -0.62, 0, 0, 90),
		BLACK,
		M.SmoothPlastic,
		"cyl",
	},
	{ "Strobe", V(0.3, 0.3, 0.3), LID * at(-0.2, 0.38, -0.62), BULB, M.Neon, "ball strobe" },
}

--[[ The lettering: size and place of an unseen plate a hair off the wood, the
     face that is read, the words. A plate of its own, because the slats have
     gaps and a word has to run across them. ]]
local STENCILS: { { any } } = {
	{ V(0.03, 1.2, 1.55), CRATE * at(-1.225, 1.24, -0.28), Enum.NormalId.Left, "SUPPLY\nDROP" },
	{ V(0.03, 1.3, 1.8), CRATE * at(1.225, 1.24, 0), Enum.NormalId.Right, "SUPPLY\nDROP" },
	{ V(0.8, 1.15, 0.03), CRATE * at(-0.04, 1.24, 1.225), Enum.NormalId.Back, "THIS\nSIDE\nUP" },
	{ V(0.96, 0.36, 0.03), DOOR * at(-0.19, 0.61, -0.07), Enum.NormalId.Front, "LOT 2217" },
}
local STENCIL_PIXELS = 60
local STENCIL_DISTANCE = 80

--[[ Cloth is right triangles, one thin WedgePart each: the square corner, the
     other two, the color. Cloth creases into triangles, and a right one is the
     only triangle a single part can be.

     HOOD lies over the lid's corner and hangs down both sides of it. ]]
local HOOD: { { any } } = {
	{ V(1.77, 2.35, 0.28), V(1.21, 2.35, -0.49), V(0.92, 2.43, 0.9), ORANGE },
	{ V(1.81, 2.34, 0.25), V(1.25, 2.34, -0.52), V(1.81, 1.35, 0.25), CREAM },
	{ V(1.8, 2.34, 0.32), V(0.95, 2.42, 0.94), V(1.74, 1.4, 0.36), ORANGE_DIM },
}

--[[ The canopy on the ground, in two heaps with a valley between them: the
     nearer has nearly all its air out and the farther still holds some. Every
     fold runs to the top of its heap, and the colors change at each one, which
     is what makes it a parachute and not a sheet. The hem lies on the ground at
     every corner, and between two of them a fold lifts it 0.2 studs at most:
     enough for a wave in it, too little to see under. ]]
local CANOPY: { { any } } = {
	{ V(4.84, 0.2, 2.4), V(4.95, 1.05, 0.4), V(7.04, 0.05, 2.45), ORANGE },
	{ V(4.84, 0.2, 2.4), V(4.95, 1.05, 0.4), V(4.2, 0.05, 2.3), CREAM },
	{ V(3.98, 0.05, 0.52), V(4.95, 1.05, 0.4), V(4.2, 0.05, 2.3), ORANGE },
	{ V(3.98, 0.05, 0.52), V(4.95, 1.05, 0.4), V(3.75, 0.05, -1.3), CREAM },
	{ V(4.01, 0.19, -1.49), V(4.95, 1.05, 0.4), V(3.75, 0.05, -1.3), ORANGE },
	{ V(4.01, 0.19, -1.49), V(4.95, 1.05, 0.4), V(5.69, 0.05, -2.26), CREAM },
	{ V(6.34, 0.05, 0), V(4.95, 1.05, 0.4), V(5.69, 0.05, -2.26), ORANGE },
	{ V(6.34, 0.05, 0), V(4.95, 1.05, 0.4), V(7.04, 0.05, 2.45), CREAM },
	{ V(7.86, 0.22, 2.48), V(7.72, 1.4, -0.3), V(7.04, 0.05, 2.45), CREAM },
	{ V(7.86, 0.22, 2.48), V(7.72, 1.4, -0.3), V(9, 0.05, 2.35), ORANGE },
	{ V(9.78, 0.16, 0.5), V(7.72, 1.4, -0.3), V(9, 0.05, 2.35), CREAM },
	{ V(9.78, 0.16, 0.5), V(7.72, 1.4, -0.3), V(10.2, 0.05, -0.75), ORANGE },
	{ V(9.53, 0.24, -1.74), V(7.72, 1.4, -0.3), V(10.2, 0.05, -0.75), CREAM },
	{ V(9.53, 0.24, -1.74), V(7.72, 1.4, -0.3), V(8.45, 0.05, -2.95), ORANGE },
	{ V(7.13, 0.15, -2.67), V(7.72, 1.4, -0.3), V(8.45, 0.05, -2.95), CREAM },
	{ V(7.13, 0.15, -2.67), V(7.72, 1.4, -0.3), V(5.69, 0.05, -2.26), ORANGE },
	{ V(6.36, 0.05, 0.09), V(7.72, 1.4, -0.3), V(5.69, 0.05, -2.26), CREAM },
	{ V(6.36, 0.05, 0.09), V(7.72, 1.4, -0.3), V(7.04, 0.05, 2.45), ORANGE },
}
local CLOTH_THICKNESS = 0.06

--[[ The cloth between the two: one ridge from the lid's corner to the nearest
     crease of the canopy, and a slope each side of it that hangs to a point
     beside the crate. Those points' heights are found when it is built
     (squareUnder), because the canopy's ground need not be the crate's. ]]
local SAIL_TOP = V(1.77, 2.35, 0.28)
local SAIL_FOOT = V(3.98, 0.08, 0.52)
local SAIL_SIDES: { { any } } = {
	{ V(1.49, 0, -0.16), ORANGE },
	{ V(1.36, 0, 0.62), CREAM },
}

--[[ The cords: one thick riser from the ring down along the ridge, and from
     its end one cord to each of these corners of the hem, a little over the
     cloth. The riser's end is written on the canopy's ground too. ]]
local RISER_TOP = V(1.86, 2.38, 0.29)
local RISER_FOOT = V(3.35, 0.76, 0.46)
local RISER_WIDTH = 0.09
local HEM: { Vector3 } = {
	V(4.2, 0.09, 2.3),
	V(4.84, 0.25, 2.4),
	V(3.75, 0.09, -1.3),
	V(4.01, 0.24, -1.49),
}
local CORD_WIDTH = 0.055

local FLASH_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local function finish(
	model: Model,
	part: BasePart,
	name: string,
	size: Vector3,
	frame: CFrame,
	color: Color3,
	material: Enum.Material
)
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Parent = model
end

--[[ One right triangle of cloth between three points in the world. A WedgePart
     is square at the foot of its back: Y climbs one leg from there and -Z runs
     along the other. ]]
local function cloth(model: Model, corner: Vector3, top: Vector3, hem: Vector3, color: Color3)
	local up, along = top - corner, hem - corner
	local back = -along.Unit
	local right = up:Cross(back).Unit
	finish(
		model,
		Instance.new("WedgePart"),
		"Cloth",
		V(CLOTH_THICKNESS, up.Magnitude, along.Magnitude),
		CFrame.fromMatrix(corner + (up + along) * 0.5, right, back:Cross(right), back),
		color,
		M.Fabric
	)
end

--[[ The point straight under or over `column` where a triangle to `a` and `b`
     is square: the lower of the two there are. With the ends too near one
     height there is none, and halfway between them is as near as it gets. ]]
local function squareUnder(column: Vector3, a: Vector3, b: Vector3): Vector3
	local across = (a.X - column.X) * (b.X - column.X) + (a.Z - column.Z) * (b.Z - column.Z)
	local half = (a.Y - b.Y) * 0.5
	return V(column.X, (a.Y + b.Y) * 0.5 - math.sqrt(math.max(half * half - across, 0)), column.Z)
end

local function cord(model: Model, from: Vector3, to: Vector3, width: number)
	local leg = to - from
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	finish(
		model,
		part,
		"Cord",
		V(leg.Magnitude + width, width, width),
		RaycastUtil.flatOn((from + to) * 0.5, leg.Unit),
		CORD,
		M.Fabric
	)
end

--[[ The strobe's light, and a flash about once a second. The flash is a single
     particle that lives a fifth of a second, so it blinks without anything on
     the server keeping time, and it is drawn a little in front of the bulb,
     which would otherwise hide most of it. ]]
local function lightStrobe(bulb: BasePart)
	local light = Instance.new("PointLight")
	light.Color = BULB
	light.Range = 9
	light.Brightness = 0.9
	light.Shadows = false
	light.Parent = bulb

	local flash = Instance.new("ParticleEmitter")
	flash.Name = "Flash"
	flash.Texture = FLASH_TEXTURE
	flash.Color = ColorSequence.new(BULB)
	flash.LightEmission = 1
	flash.LightInfluence = 0
	flash.Size = NumberSequence.new(1.6)
	flash.Transparency = NumberSequence.new(0, 1)
	flash.Lifetime = NumberRange.new(0.2)
	flash.Rate = 0.9
	flash.Speed = NumberRange.new(0)
	flash.ZOffset = 0.3
	flash.LockedToPart = true
	flash.Parent = bulb
end

--[[ `frame` is the ground under the middle of the crate, +X out through the gap
     the parachute takes. `canopy` is the same for the ground the canopy lies
     on: `frame` again where it is all one level, a little lower or tipped where
     it is not. Left out, there is no canopy, no cloth down to it and no cords,
     and only the cloth on the lid is left of the parachute. ]]
function SupplyCrateModel.build(frame: CFrame, canopy: CFrame?): Model
	local model = Instance.new("Model")
	model.Name = "FL_SupplyCrate"

	for _, row in PARTS do
		local flags = (row[6] or "") :: string
		local part = Instance.new("Part")
		if string.find(flags, "cyl", 1, true) then
			part.Shape = Enum.PartType.Cylinder
		elseif string.find(flags, "ball", 1, true) then
			part.Shape = Enum.PartType.Ball
		end
		finish(model, part, row[1], row[2], frame * (row[3] :: CFrame), row[4], row[5])
		part.CastShadow = string.find(flags, "shadow", 1, true) ~= nil
		if string.find(flags, "strobe", 1, true) then
			lightStrobe(part)
		end
	end

	for _, row in STENCILS do
		local plate = Instance.new("Part")
		finish(model, plate, "Stencil", row[1], frame * (row[2] :: CFrame), INK, M.SmoothPlastic)
		plate.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face = row[3]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = STENCIL_PIXELS
		gui.LightInfluence = 1
		gui.MaxDistance = STENCIL_DISTANCE
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.TextColor3 = INK
		text.TextTransparency = 0.1
		text.Text = row[4]
		text.Parent = gui
		gui.Parent = plate
	end

	for _, row in HOOD do
		cloth(
			model,
			frame * (row[1] :: Vector3),
			frame * (row[2] :: Vector3),
			frame * (row[3] :: Vector3),
			row[4]
		)
	end
	if not canopy then
		return model
	end

	for _, row in CANOPY do
		cloth(
			model,
			canopy * (row[1] :: Vector3),
			canopy * (row[2] :: Vector3),
			canopy * (row[3] :: Vector3),
			row[4]
		)
	end
	local top, foot = frame * SAIL_TOP, canopy * SAIL_FOOT
	for _, side in SAIL_SIDES do
		cloth(model, squareUnder(frame * (side[1] :: Vector3), top, foot), top, foot, side[2])
	end
	local riser = canopy * RISER_FOOT
	cord(model, frame * RISER_TOP, riser, RISER_WIDTH)
	for _, corner in HEM do
		cord(model, riser, canopy * corner, CORD_WIDTH)
	end
	return model
end

return SupplyCrateModel
