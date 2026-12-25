--!nonstrict
--[[
	ShopRoom — where the shop is: the main menu's bulb, and a counter under it.

	The game is called Fading Light, and the shop is a survivor's gun counter with one lamp
	left. It is THE lamp: the owner's photograph of a dirty old bulb that is behind the main
	menu (UITheme.Backdrop), at the size it has there, in the same tint, with the same
	scratches on the film (UI/FilmGrain) and the same trouble holding steady (UI/BulbFlicker).
	Only it hangs over the gun here and not in the middle, because it says what to look at:
	the gun under it, and what has just happened. It is struck when the shop opens, and it
	jumps when something is sold.

	── NOTHING HERE EDITS THE PICTURE ──────────────────────────────────────────
	As in the menu, everything is laid over it: a sheet that the level drives, the dark
	behind the rack (which is also where the photograph's left edge is hidden), the dark on
	the right, and the dark over the counter. Without the picture there is still a room: the
	dark, the counter and its lit edge.

	── WHAT THE LIGHT COSTS ─────────────────────────────────────────────────────
	One number, the level. The photograph's tint and the sheet over it go with it, and whoever
	asked (onLevel) lights the gun: three writes, on a frame where the level has moved enough
	to see. The scratches are a dozen marks, twelve times a second. The loop stands only while
	the shop is open.

	The gun never goes as dark as the room: when the bulb sags one still sees what one is
	buying (SHOP.GunLeast).

	Under Reduce Motion the lamp is simply on, and the film is clean. A sale still brightens
	the room and lets it settle, once and slowly, because that is light and not movement.

	── TO THE EDGE OF THE GLASS ─────────────────────────────────────────────────
	Everything here hangs on the shop's scrim, which reaches past the safe area on
	a phone with a notch, so the wall does too. Places are given in the safe area's
	own coordinates, as the rest of the shop is laid out in, and `place` moves them
	over by what the scrim sticks out.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BulbFlicker = require(script.Parent.BulbFlicker)
local FilmGrain = require(script.Parent.FilmGrain)
local SafeArea = require(script.Parent.SafeArea)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local SHOP = UITheme.Shop
local BACKDROP = UITheme.Backdrop

local BLACK = Color3.new()
-- A level this near the last one drawn is the last one drawn.
local EPSILON = 0.004

local ShopRoom = {}
ShopRoom.__index = ShopRoom

export type Place = {
	-- The safe area.
	wide: number,
	tall: number,
	-- Where the counter begins and ends across, and its top edge.
	left: number,
	right: number,
	counter: number,
	-- What the bulb hangs over: the middle of the gun.
	bulbX: number,
	-- The right edge of the rack's board, and its top.
	rack: number,
	rackTop: number,
	compact: boolean,
}

local function fade(frame: GuiObject, rotation: number, keys: { { number } }): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	local points = {}
	for _, key in keys do
		table.insert(points, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	gradient.Transparency = NumberSequence.new(points)
	gradient.Parent = frame
	return gradient
end

--[[ The room, on `scrim`, dark. `veil` lies over everything else in the shop and
     is the dark it opens in: gone for good the moment the bulb has caught.
     `onLevel` hears every level that is drawn. ]]
function ShopRoom.new(scrim: GuiObject, veil: GuiObject, onLevel: (level: number) -> ())
	local wall = Widgets.frame(scrim, "Wall", SHOP.Wall, 0)
	wall.Size = UDim2.fromScale(1, 1)
	wall.ClipsDescendants = true

	local photo = Instance.new("ImageLabel")
	photo.Name = "Bulb"
	photo.BackgroundTransparency = 1
	photo.BorderSizePixel = 0
	photo.Image = BACKDROP.Image
	photo.ImageColor3 = BACKDROP.Tint
	photo.ScaleType = Enum.ScaleType.Crop
	photo.AnchorPoint = Vector2.new(0.5, 0.5)
	photo.Parent = wall
	-- Its foot goes out under the glass, or it would end over the counter in a line.
	fade(photo, 90, { { 0, 0 }, { 0.74, 0.03 }, { 1, 1 } })

	-- The sheet the light drives: what it does not take away, the room goes dark with the bulb.
	local dim = Widgets.frame(wall, "Dim", BLACK, SHOP.DimDark)
	dim.Size = UDim2.fromScale(1, 1)

	-- What the lamp does not reach: behind the rack, the far wall, and down to the counter.
	local far = Widgets.frame(wall, "Far", BLACK, 0)
	local farFade = fade(far, 0, { { 0, 0 }, { 1, 1 } })
	local beside = Widgets.frame(wall, "Beside", BLACK, 0)
	fade(beside, 0, { { 0, 1 }, { 0.5, 0.75 }, { 1, 0.2 } })
	local low = Widgets.frame(wall, "Low", BLACK, 0)
	fade(low, 90, { { 0, 1 }, { 0.45, 0.8 }, { 1, 0.3 } })

	--[[ The board the rack hangs on, darker than the wall, so that the paper on
	     it is the light thing. ]]
	local board = Widgets.frame(wall, "Board", BLACK, 0.5)
	fade(board, 0, { { 0, 0 }, { 0.9, 0.35 }, { 1, 1 } })

	local face = Widgets.frame(wall, "Counter", SHOP.Counter, 0)
	local grain = Widgets.frame(face, "Fall", SHOP.Lamp, 0)
	grain.Size = UDim2.new(1, 0, 0, 120)
	fade(grain, 90, { { 0, 0.88 }, { 1, 1 } })
	-- The top of it, seen edge on: lit under the lamp and gone at both ends.
	local top = Widgets.frame(face, "Top", SHOP.CounterTop, 0)
	top.Size = UDim2.new(1, 0, 0, 9)
	fade(top, 0, { { 0, 0.86 }, { 0.22, 0.4 }, { 0.5, 0 }, { 0.78, 0.4 }, { 1, 0.86 } })
	local lip = Widgets.frame(face, "Lip", SHOP.Glass, 0)
	lip.Size = UDim2.new(1, 0, 0, 2)
	fade(lip, 0, { { 0, 1 }, { 0.25, 0.75 }, { 0.5, 0.1 }, { 0.75, 0.75 }, { 1, 1 } })
	--[[ What a gun lying there puts on it: a dark patch under the middle, in the
	     lip's own line. ]]
	local cast = Widgets.frame(face, "Cast", BLACK, 0)
	cast.AnchorPoint = Vector2.new(0.5, 0)
	cast.Position = UDim2.new(0.5, 0, 0, 2)
	cast.Size = UDim2.new(0.62, 0, 0, 10)
	fade(cast, 0, { { 0, 1 }, { 0.3, 0.45 }, { 0.7, 0.45 }, { 1, 1 } })

	--[[ The lamp's light on the wall, down to the counter and over it: hardly there while it just
	     burns, and what jumps when something is sold. A bell across and not a slope, because a
	     slope has an edge where it begins and lamplight does not. ]]
	local bell = {}
	for at = 0, 14 do
		local out = (at / 14 - 0.5) * 2
		table.insert(bell, { at / 14, 1 - math.exp(-out * out * 3.6) * (1 - out * out) })
	end
	local light = Widgets.frame(wall, "Light", SHOP.Lamp, 1)
	light.AnchorPoint = Vector2.new(0.5, 0)
	fade(light, 0, bell)

	-- Last, so that a scratch crosses the wall and the counter, and never a word or the gun.
	local grain = FilmGrain.new(wall, { zIndex = 1 })
	-- Down until the shop opens: `draw` puts it up and takes it away.
	veil.Visible = false

	return setmetatable({
		wall = wall,
		veil = veil,
		veiled = 1,
		photo = photo,
		dim = dim,
		far = far,
		farFade = farFade,
		beside = beside,
		low = low,
		board = board,
		face = face,
		cast = cast,
		light = light,
		grain = grain,
		onLevel = onLevel,
		loop = Trove.new(),
		bulb = BulbFlicker.new(),
		clock = 0,
		struck = -math.huge,
		landed = false,
		flareAt = -math.huge,
		drawn = -1,
		haze = 1,
		lit = 1,
		on = false,
	}, ShopRoom)
end

-- Puts the furniture where the shop's layout says. See the header for the coordinates.
function ShopRoom.place(self: any, spec: Place)
	local edges = SafeArea.edges()
	local dx, dy = edges.left, edges.top
	local wide = dx + spec.wide + edges.right

	--[[ The whole lamp, socket and glass, over the gun: the photograph smaller than it is behind
	     the menu, and moved so that its bulb hangs there. Never so small that it ends before the
	     screen does. (BulbAt: where in the picture the glass is.) ]]
	local bulbX, bulbY = dx + spec.bulbX, dy + spec.counter * SHOP.BulbDown
	local across = math.max(
		wide * BACKDROP.Overscan * SHOP.PhotoShare,
		spec.counter * SHOP.PhotoLeast,
		(wide - bulbX) / (0.5 - BACKDROP.BulbAt.X)
	)
	local middle = bulbX - BACKDROP.BulbAt.X * across
	self.photo.Position = UDim2.fromOffset(middle, bulbY - BACKDROP.BulbAt.Y * across)
	-- Taller than it is ever seen, and never so tall that Crop would go by the height.
	self.photo.Size = UDim2.fromOffset(across, across / SHOP.PhotoAspect)

	--[[ The dark behind the rack: all of it to where the photograph begins, or its edge would
	     stand there as a line, and gone a little into the stage. ]]
	local reach = dx + spec.left + (bulbX - dx - spec.left) * 0.45
	local edge = math.clamp((middle - across * 0.5) / reach, 0, 0.7)
	self.far.Size = UDim2.new(0, reach, 1, 0)
	self.farFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(math.min(edge + 0.04, 0.75), 0),
		NumberSequenceKeypoint.new(0.86, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	local besideX = bulbX + across * 0.1
	self.beside.Position = UDim2.fromOffset(besideX, 0)
	self.beside.Size = UDim2.new(1, -besideX, 1, 0)
	self.low.Position = UDim2.fromOffset(0, bulbY)
	self.low.Size = UDim2.new(1, 0, 0, dy + spec.counter - bulbY)
	self.board.Position = UDim2.fromOffset(0, dy + spec.rackTop)
	self.board.Size = UDim2.new(0, dx + spec.rack, 1, -(dy + spec.rackTop))
	self.face.Position = UDim2.fromOffset(dx + spec.left, dy + spec.counter)
	self.face.Size = UDim2.new(1, -(dx + spec.left), 1, -(dy + spec.counter))
	self.cast.Position = UDim2.new(0, spec.bulbX - spec.left, 0, 2)
	self.cast.Size = UDim2.new(0, (spec.right - spec.left) * 0.66, 0, 10)
	self.light.Position = UDim2.fromOffset(bulbX, 0)
	self.light.Size = UDim2.new(0, SHOP.GlowReach * (if spec.compact then 0.8 else 1) * 2, 1, 0)
end

local function draw(self: any, level: number, flash: number, veil: number)
	if veil ~= self.veiled then
		self.veiled = veil
		self.veil.BackgroundTransparency = veil
		--[[ And gone once it is clear, not only unseen. It lies over every button in here. A mouse
		     goes through a sheet like that, but on an iPad nothing in the shop could be pressed or
		     scrolled, and no other page had one. ]]
		self.veil.Visible = veil < 1
	end
	if math.abs(level - self.drawn) >= EPSILON then
		self.drawn = level
		local lit = math.clamp(level, 0, 1)
		self.photo.ImageColor3 = BACKDROP.Tint:Lerp(BLACK, (1 - lit) * BACKDROP.FlickerDepth)
		self.dim.BackgroundTransparency = SHOP.DimDark + (SHOP.DimBright - SHOP.DimDark) * lit
		self.haze = 1 - (1 - SHOP.Haze) * lit
		self.onLevel(if self.landed then math.max(lit, SHOP.GunLeast) else lit)
	end
	local light = math.min(flash, self.haze)
	if light ~= self.lit then
		self.lit = light
		self.light.BackgroundTransparency = light
	end
end

local function step(self: any, dt: number)
	self.clock += dt
	local now = self.clock
	local still = UiMotion.isReduced()
	local lit, landed = UiMotion.strikeAt(now - self.struck, SHOP.Strike)
	if landed and not self.landed then
		-- It has caught: a steady bulb first, and then it is the bulb of the menu.
		self.landed = true
		self.bulb:rearm(now)
	end
	local level = SHOP.Dark + (1 - SHOP.Dark) * lit
	if landed then
		level = self.bulb:level(now, not still)
	end
	local flash = 1
	local since = now - self.flareAt
	if since < SHOP.FlareSeconds then
		-- Up at once, or eased up under Reduce Motion, and down slowly.
		local a = UiMotion.alpha(since, SHOP.FlareSeconds)
		local much = if still then math.sin(a * math.pi) * 0.5 else 1 - UiMotion.ease.outQuad(a)
		flash = 1 - (1 - SHOP.Flare) * much
		level = 1
	end
	draw(self, level, flash, if landed then 1 else 0.3 + 0.7 * lit)
	self.grain:step(dt)
end

--[[ The shop opens: a hand on the chain. The bulb catches on the second pull of
     current and then burns until `rest`. ]]
function ShopRoom.wake(self: any)
	if self.on then
		return
	end
	self.on = true
	self.landed = false
	self.struck = self.clock
	self.flareAt = -math.huge
	self.grain:reseed()
	self.grain:setActive(true)
	draw(self, SHOP.Dark, 1, 0.3)
	self.loop:connect(RunService.RenderStepped, function(dt: number)
		step(self, dt)
	end)
end

-- The shop closes: nothing runs, and the next opening starts in the dark.
function ShopRoom.rest(self: any)
	self.on = false
	self.landed = false
	self.loop:clean()
	self.grain:setActive(false)
	self.flareAt = -math.huge
	draw(self, SHOP.Dark, 1, 1)
end

-- Something was sold.
function ShopRoom.flare(self: any)
	if self.on then
		self.flareAt = self.clock
	end
end

function ShopRoom.destroy(self: any)
	self.loop:destroy()
	self.grain:destroy()
end

return ShopRoom
