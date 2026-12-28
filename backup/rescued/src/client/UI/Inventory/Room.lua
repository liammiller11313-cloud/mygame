--!nonstrict
--[[
	Room — where INVENTORY is: under the main menu's light, with one locker standing in it.

	The light is the owner's photograph of a dirty old bulb (UITheme.Backdrop), the one that is behind the main
	menu and over the shop's counter: with the same scratches on the film (UI/FilmGrain) and the same trouble
	holding steady (UI/BulbFlicker). Here it hangs over the player's own avatar, as large as there is room for, so
	that on a phone too one sees which light it is. It is struck when the screen opens.

	The locker is drawn out of Frames, and the labels with the names of the pages are taped to its door. Its
	number, its rust and the rest of the small things are left out where nobody can see them.

	All of it is scenery: nothing in it is pressed, and nothing here edits the picture. What the light does is
	one number, the level. The photograph's tint, the sheet over it and the shade on the locker go with it, and
	whoever asked (onLevel) lights the avatar: four writes, on a frame where the level has moved enough to see.
	Under Reduce Motion it just burns, and the film is clean. The loop stands only while the screen is open.

	Everything hangs on the scrim, which reaches past the safe area on a phone with a notch, so the wall does too.
	Places are given in the safe area's own coordinates, and `place` moves them over by what the scrim sticks out.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BulbFlicker = require(script.Parent.Parent.BulbFlicker)
local FilmGrain = require(script.Parent.Parent.FilmGrain)
local SafeArea = require(script.Parent.Parent.SafeArea)
local UiMotion = require(script.Parent.Parent.UiMotion)
local Widgets = require(script.Parent.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local SHOP = UITheme.Shop
local BACKDROP = UITheme.Backdrop

local rgb = Color3.fromRGB
local BLACK = Color3.new()

-- The locker, as it is in that light: green, and olive where the bulb reaches it.
local NEAR, FAR = rgb(150, 152, 104), rgb(52, 68, 54)
local SIDE, SIDE_FOOT = rgb(166, 160, 108), rgb(70, 74, 52)
local SEAM, SLOT, LIP = rgb(16, 20, 14), rgb(18, 22, 16), rgb(158, 160, 118)
local BRASS, IRON = rgb(206, 178, 118), rgb(46, 44, 38)
local RUST = rgb(132, 66, 28)
local BOARD = rgb(34, 23, 14)

-- How wide the bulb's glass is in the picture, as a share of the picture's width.
local GLASS = 0.166
-- The sheet over the picture, at its darkest and its brightest, in the menu's ratio: next to nothing is left of it
-- when the bulb burns, because no word is written over the light here.
local DIM_DARK, DIM_BRIGHT = 0.4, 0.96
-- And the menu's tint, a quarter up for the same reason.
local TINT = Color3.new(BACKDROP.Tint.R * 1.25, BACKDROP.Tint.G * 1.25, BACKDROP.Tint.B * 1.25)
-- How much of its side the locker shows.
local DEEP = 13

local EPSILON = 0.004

local Room = {}
Room.__index = Room

export type Place = {
	-- The safe area.
	wide: number,
	tall: number,
	-- The middle of the bulb's glass, and how wide it is to be.
	bulbX: number,
	bulbY: number,
	glass: number,
	-- The locker's front: where it is across, its top edge, and its foot.
	left: number,
	right: number,
	top: number,
	foot: number,
	-- Where the wall ends and the floor begins.
	ground: number,
	compact: boolean,
}

local function box(
	parent: Instance,
	name: string,
	color: Color3,
	x: number,
	y: number,
	w: number,
	h: number,
	round: number?
): Frame
	local frame = Widgets.frame(parent, name, color, 0)
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(w, h)
	if round then
		Widgets.round(frame, round)
	end
	return frame
end

local function shade(frame: GuiObject, rotation: number, from: Color3, to: Color3)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Color = ColorSequence.new(from, to)
	gradient.Parent = frame
end

local function fade(frame: GuiObject, rotation: number, keys: { { number } })
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	local points = {}
	for _, key in keys do
		table.insert(points, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	gradient.Transparency = NumberSequence.new(points)
	gradient.Parent = frame
end

-- Lamplight across something: most under the lamp, and no edge where it begins. `least` is the most of it.
local function bell(least: number): { { number } }
	local keys = {}
	for at = 0, 14 do
		local out = (at / 14 - 0.5) * 2
		table.insert(keys, { at / 14, 1 - (1 - least) * math.exp(-out * out * 3.6) * (1 - out * out) })
	end
	return keys
end

--[[ The room, on `scrim`. `onLevel` hears every level that is drawn. ]]
function Room.new(scrim: GuiObject, onLevel: (level: number) -> ())
	local wall = Widgets.frame(scrim, "Wall", SHOP.Wall, 0)
	wall.Size = UDim2.fromScale(1, 1)
	wall.ClipsDescendants = true

	local photo = Instance.new("ImageLabel")
	photo.Name = "Bulb"
	photo.BackgroundTransparency = 1
	photo.BorderSizePixel = 0
	photo.Image = BACKDROP.Image
	photo.ImageColor3 = TINT
	photo.ScaleType = Enum.ScaleType.Crop
	photo.AnchorPoint = Vector2.new(0.5, 0.5)
	photo.Parent = wall
	-- Its foot goes out over the floor, or it would end there in a line.
	fade(photo, 90, { { 0, 0 }, { 0.7, 0.03 }, { 1, 1 } })
	local dim = Widgets.frame(wall, "Dim", BLACK, DIM_BRIGHT)
	dim.Size = UDim2.fromScale(1, 1)
	-- What the lamp does not reach, where the clipboard is; and there the picture ends too.
	local beside = Widgets.frame(wall, "Beside", BLACK, 0)
	fade(beside, 0, { { 0, 1 }, { 0.55, 0.5 }, { 1, 0 } })
	local rest = Widgets.frame(wall, "Rest", BLACK, 0)

	-- The furniture is built again for every shape of the screen, into this.
	local set = Widgets.frame(wall, "Set", SHOP.Wall, 1)
	set.Size = UDim2.fromScale(1, 1)
	-- Last, so that a scratch crosses the wall and the locker, and never a word or the avatar.
	local grain = FilmGrain.new(wall, { zIndex = 1 })

	return setmetatable({
		wall = wall,
		photo = photo,
		dim = dim,
		beside = beside,
		rest_ = rest,
		set = set,
		dark = nil :: Frame?,
		grain = grain,
		onLevel = onLevel,
		loop = Trove.new(),
		bulb = BulbFlicker.new(),
		clock = 0,
		struck = -math.huge,
		landed = false,
		drawn = -1,
		look = "",
	}, Room)
end

-- ── the furniture ───────────────────────────────────────────────────────────

-- Slots pressed into the metal: each has a lit edge under it.
local function vents(parent: Instance, x: number, y: number, w: number, count: number)
	for index = 0, count - 1 do
		box(parent, "Vent", SLOT, x, y + index * 12, w, 5, 2)
		box(parent, "Lip", LIP, x + 2, y + index * 12 + 5, w - 4, 1).BackgroundTransparency = 0.55
	end
end

--[[ One locker, shut, `w` by `h`, seen a little from the side the bulb is on. ]]
local function locker(
	set: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	toLeft: boolean,
	fine: boolean
)
	-- What it puts on the floor.
	local cast = box(set, "Cast", BLACK, x - 16, y + h - 9, w + 32, 20, 10)
	cast.BackgroundTransparency = 0.45

	local body = Widgets.frame(set, "Locker", FAR, 1)
	body.Position = UDim2.fromOffset(x, y)
	body.Size = UDim2.fromOffset(w, h)

	local side = box(body, "LockerSide", SIDE, if toLeft then -DEEP else w, 5, DEEP, h - 11)
	shade(side, 90, rgb(255, 255, 255), SIDE_FOOT)
	local front = box(body, "LockerFace", rgb(255, 255, 255), 0, 0, w, h, 3)
	shade(front, if toLeft then 0 else 180, NEAR, FAR)
	-- The metal's edge on top, where the light comes from, and the plinth it stands on.
	box(front, "Cap", SIDE, 2, 0, w - 4, 3).BackgroundTransparency = 0.25
	box(front, "Plinth", SEAM, 0, h - 11, w, 11).BackgroundTransparency = 0.25

	local rim = box(front, "Leaf", NEAR, 7, 9, w - 14, h - 28, 3)
	rim.BackgroundTransparency = 1
	Widgets.stroke(rim, SEAM, 2).Transparency = 0.15
	local gleam = box(rim, "Gleam", LIP, if toLeft then 3 else w - 19, 4, 2, h - 38)
	fade(gleam, 90, { { 0, 0.35 }, { 0.6, 0.75 }, { 1, 1 } })

	vents(front, w * 0.27, 24, w * 0.46, 3)
	if fine then
		-- The number it was given, on two rivets.
		local plate = box(front, "Number", BRASS, w * 0.5 - 27, 70, 54, 25, 3)
		shade(plate, 90, rgb(255, 255, 255), rgb(172, 160, 140))
		local figure = Widgets.label(plate, "Figure", FONT.Stencil, 18, SMITH.Ink)
		figure.Size = UDim2.fromScale(1, 1)
		figure.TextXAlignment = Enum.TextXAlignment.Center
		figure.Text = "13"
		for _, at in { 4, 47 } do
			box(plate, "Rivet", IRON, at, 11, 3, 3, 2)
		end
		vents(front, w * 0.27, h - 70, w * 0.46, 3)
		-- The hinges, on the side away from the bulb, and rust where water stood and where it is touched.
		for _, at in { 0.1, 0.5, 0.88 } do
			box(front, "Hinge", IRON, if toLeft then w - 8 else 2, h * at, 6, 26, 2)
		end
		for index = 0, 8 do
			local seed = (index * 53 + 17) % 97 / 97
			local low = index < 6
			local spot = box(
				front,
				"Rust",
				RUST,
				10 + seed * (w - 34),
				if low then h - 26 - seed * 18 - index * 3 else 56 + index * 6,
				5 + seed * 12,
				3 + (1 - seed) * 5,
				2
			)
			spot.BackgroundTransparency = 0.45
		end
	end

	-- The shade the bulb drives, over all of it.
	local dark = box(body, "Dark", BLACK, if toLeft then -DEEP else 0, 0, w + DEEP, h, 3)
	dark.ZIndex = 5
	return dark
end

local function floor(set: Instance, y: number, wide: number, tall: number, bulbX: number, reach: number)
	-- The board along the foot of the wall, and the floor: lit under the bulb, and dark at both ends.
	local ground = box(set, "Floor", SHOP.Counter, 0, y, wide, tall)
	shade(ground, 90, rgb(255, 255, 255), rgb(120, 112, 104))
	for _, strip in
		{
			{ "Skirting", BOARD, -13, 13, 0 },
			{ "SkirtingEdge", SHOP.CounterTop, -14, 1.5, 0.1 },
			{ "Fall", SHOP.Lamp, 0, tall, 0.88 },
			{ "Glint", SHOP.CounterTop, 0, 1.5, 0.35 },
		}
	do
		local each = box(ground, strip[1], strip[2], bulbX - reach, strip[3], reach * 2, strip[4])
		fade(each, 0, bell(strip[5]))
	end
end

-- Puts the furniture where the page's layout says. See the header for the coordinates.
function Room.place(self: any, spec: Place)
	local edges = SafeArea.edges()
	local dx, dy = edges.left, edges.top
	local wide, tall = dx + spec.wide + edges.right, dy + spec.tall + edges.bottom
	local look = string.format(
		"%d %d %d %d %d %d %d %d %d %d %d",
		wide,
		tall,
		dx,
		spec.bulbX,
		spec.bulbY,
		spec.glass,
		spec.left,
		spec.right,
		spec.top,
		spec.foot,
		spec.ground
	)
	if look == self.look then
		return
	end
	self.look = look

	--[[ The whole lamp where the page has room for it: the photograph as large as makes its bulb that wide, and
	     moved so that it hangs there. Never so small that it ends before the screen does at the left. (BulbAt:
	     where in the picture the glass is. PhotoAspect: ShopRoom has what that is about.) ]]
	local bulbX, bulbY = dx + spec.bulbX, dy + spec.bulbY
	local across = math.max(spec.glass / GLASS, bulbX / (0.5 + BACKDROP.BulbAt.X) + 2)
	local middle = bulbX - BACKDROP.BulbAt.X * across
	self.photo.Position = UDim2.fromOffset(middle, bulbY - BACKDROP.BulbAt.Y * across)
	self.photo.Size = UDim2.fromOffset(across, across / SHOP.PhotoAspect)
	local from, to = bulbX + across * 0.14, middle + across * 0.5 - 2
	self.beside.Position = UDim2.fromOffset(from, 0)
	self.beside.Size = UDim2.new(0, to - from, 1, 0)
	self.rest_.Position = UDim2.fromOffset(to, 0)
	self.rest_.Size = UDim2.new(1, -to, 1, 0)

	self.set:ClearAllChildren()
	local ground, top = dy + spec.ground, dy + spec.top
	floor(self.set, ground, wide, tall - ground, bulbX, math.max(spec.glass * 3.4, 420))
	self.dark = locker(
		self.set,
		dx + spec.left,
		top,
		spec.right - spec.left,
		dy + spec.foot - top,
		spec.bulbX < spec.left,
		not spec.compact
	)
	local level = self.drawn
	self.drawn = -1
	self:light(if level < 0 then 1 else level)
end

-- ── the light ───────────────────────────────────────────────────────────────

function Room.light(self: any, level: number)
	if math.abs(level - self.drawn) < EPSILON then
		return
	end
	self.drawn = level
	local lit = math.clamp(level, 0, 1)
	self.photo.ImageColor3 = TINT:Lerp(BLACK, (1 - lit) * BACKDROP.FlickerDepth)
	self.dim.BackgroundTransparency = DIM_DARK + (DIM_BRIGHT - DIM_DARK) * lit
	if self.dark then
		self.dark.BackgroundTransparency = 0.3 + 0.4 * lit
	end
	-- The avatar never goes as dark as the room, as the gun in the shop does not.
	self.onLevel(math.max(lit, SHOP.GunLeast))
end

local function step(self: any, dt: number)
	self.clock += dt
	local now = self.clock
	local lit, landed = UiMotion.strikeAt(now - self.struck, SHOP.Strike)
	if landed and not self.landed then
		-- It has caught: a steady bulb first, and then it is the bulb of the menu.
		self.landed = true
		self.bulb:rearm(now)
	end
	self:light(
		if landed then self.bulb:level(now, not UiMotion.isReduced()) else SHOP.Dark + (1 - SHOP.Dark) * lit
	)
	self.grain:step(dt)
end

-- The screen opens: a hand on the chain, and then it burns until `rest`.
function Room.wake(self: any)
	self.loop:clean()
	self.landed = false
	self.struck = self.clock
	self.grain:reseed()
	self.grain:setActive(true)
	self:light(SHOP.Dark)
	self.loop:connect(RunService.RenderStepped, function(dt: number)
		step(self, dt)
	end)
end

function Room.rest(self: any)
	self.loop:clean()
	self.grain:setActive(false)
end

function Room.destroy(self: any)
	self.loop:destroy()
	self.grain:destroy()
end

return Room
