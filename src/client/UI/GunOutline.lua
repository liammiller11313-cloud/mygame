--!strict
--[[
	GunOutline — the painted shape of a gun that is not there.

	A workshop paints the outline of every tool on the board it hangs on, so that
	an empty hook says what belongs on it. The shop's rack does the same: a gun
	whose model this place does not have, or has not loaded yet, is its own painted
	shadow on the board. It looks meant, because it is, and it still says "a
	shotgun goes here".

	The shape is the KIND of gun, not the gun: a stock, a body, a barrel, a
	magazine, as seven or so flat pieces in one color. In one color because
	pieces that overlap then read as one shape, and square to the screen because
	a list in Roblox does not cut off anything that is turned.

	Drawn in a box 100 by 44, muzzle to the right like every picture here.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local UITheme = require(Shared.Config.UITheme)

local Widgets = require(script.Parent.Widgets)

local WIDTH, HEIGHT = 100, 44

-- { left, top, width, height, how round }
type Piece = { number }

local RIFLE: { Piece } = {
	{ 0, 9, 17, 9, 2 },
	{ 0, 9, 6, 18, 2 },
	{ 15, 12, 12, 5, 0 },
	{ 24, 8, 30, 12, 2 },
	{ 52, 9, 24, 9, 2 },
	{ 74, 12, 26, 3, 1 },
	{ 30, 18, 7, 15, 2 },
	{ 43, 18, 9, 19, 2 },
	{ 28, 3, 5, 6, 1 },
	{ 69, 4, 3, 6, 1 },
}

local SHAPES: { [string]: { Piece } } = {
	Rifle = RIFLE,
	SMG = {
		{ 10, 10, 22, 4, 1 },
		{ 10, 10, 5, 16, 2 },
		{ 28, 7, 38, 14, 2 },
		{ 64, 11, 16, 5, 1 },
		{ 36, 18, 8, 16, 2 },
		{ 51, 18, 8, 24, 2 },
		{ 34, 3, 6, 5, 1 },
	},
	Shotgun = {
		{ 0, 15, 27, 9, 3 },
		{ 0, 15, 8, 14, 3 },
		{ 23, 10, 25, 12, 2 },
		{ 46, 10, 54, 4, 1 },
		{ 46, 16, 40, 4, 1 },
		{ 57, 14, 19, 8, 3 },
		{ 25, 20, 8, 9, 3 },
	},
	LMG = {
		{ 0, 8, 22, 12, 2 },
		{ 0, 8, 7, 20, 2 },
		{ 20, 7, 38, 14, 2 },
		{ 56, 9, 20, 9, 2 },
		{ 74, 11, 26, 4, 1 },
		{ 28, 19, 7, 15, 2 },
		{ 40, 19, 19, 15, 3 },
		{ 84, 13, 3, 20, 1 },
	},
	Marksman = {
		{ 0, 13, 20, 9, 2 },
		{ 0, 13, 7, 16, 2 },
		{ 18, 13, 34, 11, 2 },
		{ 50, 13, 24, 8, 2 },
		{ 72, 15, 28, 3, 1 },
		{ 27, 22, 7, 14, 2 },
		{ 40, 22, 8, 13, 2 },
		{ 24, 3, 30, 6, 3 },
		{ 30, 8, 3, 6, 0 },
		{ 44, 8, 3, 6, 0 },
	},
	Pistol = {
		{ 27, 6, 48, 11, 2 },
		{ 29, 15, 34, 6, 1 },
		{ 29, 15, 14, 26, 3 },
		{ 42, 19, 13, 11, 5 },
	},
	Launcher = {
		{ 0, 10, 10, 16, 2 },
		{ 6, 13, 72, 9, 2 },
		{ 76, 8, 24, 19, 9 },
		{ 42, 20, 7, 18, 2 },
		{ 57, 20, 7, 14, 2 },
		{ 46, 5, 5, 9, 1 },
	},
	Blade = {
		{ 4, 18, 28, 8, 3 },
		{ 31, 13, 4, 18, 1 },
		{ 34, 15, 62, 11, 5 },
	},
	Club = {
		{ 2, 19, 34, 6, 3 },
		{ 30, 17, 40, 10, 4 },
		{ 58, 15, 40, 14, 6 },
	},
}

--[[ The melee class is one class for five very different things. A blade has a
     point and the rest have a heavy end; that much is told apart. ]]
local BLADES: { [string]: boolean } = {
	[Enums.Weapon.Knife] = true,
	[Enums.Weapon.Machete] = true,
	[Enums.Weapon.ClassicSword] = true,
}

local GunOutline = {}

-- Which shape a weapon has. A class nobody drew is a rifle: most things here are.
local function shapeOf(id: string, class: string?): { Piece }
	if class == "Melee" then
		return if BLADES[id] then SHAPES.Blade else SHAPES.Club
	end
	return SHAPES[class or ""] or RIFLE
end

--[[ The outline of weapon `id` of `class`, as big as fits in `width` by `height`
     and in the middle of it. Whoever asked places what comes back. ]]
function GunOutline.build(parent: Instance, id: string, class: string?, width: number, height: number): Frame
	local unit = math.min(width / WIDTH, height / HEIGHT)
	local box = Widgets.frame(parent, "Outline", UITheme.Shop.Shadow, 1)
	box.Size = UDim2.fromOffset(width, height)
	local left, top = (width - WIDTH * unit) * 0.5, (height - HEIGHT * unit) * 0.5
	for index, piece in shapeOf(id, class) do
		local part = Widgets.frame(box, "Piece" .. index, UITheme.Shop.Shadow, 0)
		part.Position = UDim2.fromOffset(left + piece[1] * unit, top + piece[2] * unit)
		part.Size = UDim2.fromOffset(piece[3] * unit, piece[4] * unit)
		if piece[5] > 0 then
			Widgets.round(part, piece[5] * unit)
		end
	end
	return box
end

return GunOutline
