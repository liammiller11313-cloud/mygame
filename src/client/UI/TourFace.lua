--!nonstrict
--[[
	TourFace: Wally the Night-Light, looking out of the edge of a card.

		local wally = TourFace.new(parent, 92)
		wally:lookAt(from, at)   -- his own middle and a point, in the same px; no point is ahead
		wally:step(dt)           -- once a frame, while he is seen
		wally:hop()              -- pleased
		wally:droop()            -- not pleased
		wally:mood("Sad")        -- a face to press on (UI/FeedbackController): "Good", "Ok" or "Sad"

	He is the walrus on the floor of every map (Round/WallyService, Assets/PickupModels), so he has that
	one's head: brown, two pale cheeks, two tusks, whiskers, and the lit belly under it. Drawn from
	Frames like every picture in this interface, in a box of 100 units.

	He is alive in three small ways: he blinks, his belly glows and dims like a breath, and his face
	turns to what he is talking about. The turn is a trick of depth. The nose stands out furthest and moves
	most, the cheeks less, the eyes less again and the head hardly at all, and that is all a turned head is.

	Under Reduce Motion his face is simply turned already, the glow stands still and he does not hop.
	Blinking is left: it is a tenth of a second and moves nothing.
]]

local UiMotion = require(script.Parent.UiMotion)

local HIDE = Color3.fromRGB(138, 104, 84)
local HIDE_DARK = Color3.fromRGB(100, 73, 58)
local CHEEK = Color3.fromRGB(186, 150, 123)
local IVORY = Color3.fromRGB(242, 236, 220)
local INK = Color3.fromRGB(22, 20, 20)
local LIT = Color3.fromRGB(255, 214, 140)

-- How far each layer goes for a whole turn of the head, in units.
local HEAD, EYES, CHEEKS, NOSE = 1.5, 4, 5.5, 7.5
-- How quickly he turns, a second.
local TURN = 7
-- A breath of his light, in seconds, and what a blink takes.
local BREATH = 3.4
local BLINK = 0.12
local HOP = 0.45
local DROOP = 0.9

local TourFace = {}
TourFace.__index = TourFace

--[[ One round piece. `layer` is how far it goes with a turn; `x` and `y` are its middle. Kept as a row,
     because all of them are placed again on every frame he moves. ]]
local function piece(self: any, x: number, y: number, w: number, h: number, color: Color3, layer: number): any
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Position = UDim2.fromScale(x / 100, y / 100)
	frame.Size = UDim2.fromScale(w / 100, h / 100)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = self.frame
	local row = { frame = frame, x = x, y = y, w = w, h = h, layer = layer }
	table.insert(self.pieces, row)
	return row
end

function TourFace.new(parent: Instance, size: number): any
	local frame = Instance.new("Frame")
	frame.Name = "Wally"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromOffset(size, size)
	frame.Parent = parent
	local self: any = setmetatable({
		frame = frame,
		pieces = {},
		halo = {},
		turn = Vector2.zero,
		want = Vector2.zero,
		clock = 0,
		blinkAt = 1.6,
		hopAt = -math.huge,
	}, TourFace)

	-- The light he gives, behind everything: ring in ring, or it would have an edge.
	for index = 1, 8 do
		local across = 138 - index * 8
		local ring = piece(self, 50, 58, across, across, LIT, 0)
		ring.rest = 0.985 - index * 0.003
		ring.frame.BackgroundTransparency = ring.rest
		table.insert(self.halo, ring)
	end

	piece(self, 50, 80, 72, 42, HIDE_DARK, 0)
	self.bellies = {
		piece(self, 50, 91, 46, 22, LIT, 0),
		piece(self, 50, 92, 30, 13, Color3.fromRGB(255, 240, 205), 0),
	}
	piece(self, 50, 40, 68, 60, HIDE, HEAD)
	-- The tusks are under the cheeks they grow from.
	for _, side in { -1, 1 } do
		piece(self, 50 + side * 11, 68, 10, 30, IVORY, CHEEKS).frame.Rotation = -side * 4
	end
	for _, side in { -1, 1 } do
		piece(self, 50 + side * 12.5, 53, 30, 24, CHEEK, CHEEKS)
		for up = -1, 1, 2 do
			local whisker = piece(self, 50 + side * 32, 54 + up * 4, 19, 2.4, IVORY, CHEEKS)
			whisker.frame.Rotation = side * up * 9
		end
	end
	self.nose = piece(self, 50, 42, 15, 10, INK, NOSE)
	self.eyes, self.glints = {}, {}
	for _, side in { -1, 1 } do
		table.insert(self.eyes, piece(self, 50 + side * 18, 32, 11, 12, INK, EYES))
		table.insert(self.glints, piece(self, 50 + side * 18 + 1.8, 29.5, 4, 4, IVORY, EYES))
	end
	return self
end

function TourFace.resize(self: any, size: number)
	self.frame.Size = UDim2.fromOffset(size, size)
end

-- Turned toward a point beside him, as far as a head goes. Nil is straight ahead.
function TourFace.lookAt(self: any, from: Vector2, at: Vector2?)
	local way = if at then at - from else Vector2.zero
	local far = way.Magnitude
	self.want = if far > 1 then way / far * math.min(far / 120, 1) else Vector2.zero
end

function TourFace.hop(self: any)
	self.hopAt = self.clock
end

function TourFace.droop(self: any)
	self.droopAt = self.clock
end

--[[ One of the three faces he makes when he asks how it was. What changes is what one still sees of him at the size
     of a thumb: the mouth, the eyes, and the light in his belly, which is on, low or out. Once for each head, before
     its first step. ]]
function TourFace.mood(self: any, which: string)
	self.is = which
	local function part(
		x: number,
		y: number,
		w: number,
		h: number,
		color: Color3,
		layer: number,
		turn: number?
	): any
		local row = piece(self, x, y, w, h, color, layer)
		row.frame.Rotation = turn or 0
		row.frame.ZIndex = 2
		return row
	end
	for _, row in self.bellies do
		if which == "Sad" then
			row.frame.BackgroundColor3 = Color3.fromRGB(74, 56, 47)
		elseif which == "Ok" then
			row.frame.BackgroundColor3 = row.frame.BackgroundColor3:Lerp(HIDE_DARK, 0.5)
		end
	end
	for index, ring in self.halo do
		ring.rest = if which == "Good" then 0.93 - index * 0.004 else 1
		ring.frame.BackgroundTransparency = ring.rest
	end
	if which == "Good" then
		-- Two arches for eyes, and a mouth wide open under his nose.
		for index, eye in self.eyes do
			eye.frame.Visible, self.glints[index].frame.Visible = false, false
			for side = -1, 1, 2 do
				part(eye.x + side * 3.6, 32, 10.5, 4.4, INK, EYES, side * 42)
			end
		end
		self.glints = {}
		local mouth = part(50, 62, 25, 19, INK, CHEEKS)
		mouth.frame:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0.46, 0)
		part(50, 67, 14, 8, Color3.fromRGB(196, 92, 78), CHEEKS)
		-- The upper lip, which makes a smile out of a hole.
		part(50, 53.5, 29, 8, CHEEK, CHEEKS)
	elseif which == "Ok" then
		part(50, 63, 24, 4.6, INK, CHEEKS)
		-- Lids half way down.
		for _, eye in self.eyes do
			part(eye.x, 27, 16, 7, HIDE, EYES)
			part(eye.x, 29.6, 14, 2.6, HIDE_DARK, EYES)
		end
	else
		-- An arch, out of three bars, and brows that go up in the middle.
		part(50, 60.5, 14, 4.6, INK, CHEEKS)
		for side = -1, 1, 2 do
			part(50 + side * 9.4, 64, 12, 4.6, INK, CHEEKS, side * 46)
			part(50 + side * 19, 20.5, 17, 4.4, HIDE_DARK, EYES, side * 24)
		end
		local tear = part(74, 44, 6, 9, Color3.fromRGB(150, 196, 222), CHEEKS)
		tear.frame.ZIndex = 3
	end
	-- The nose is in front of whatever is new.
	self.nose.frame.ZIndex = 3
end

function TourFace.step(self: any, dt: number)
	self.clock += dt
	local reduced = UiMotion.isReduced()
	local turn = if reduced then self.want else self.turn:Lerp(self.want, math.min(dt * TURN, 1))
	local hop = (self.clock - self.hopAt) / HOP
	local lift = if hop < 1 and not reduced then math.sin(hop * math.pi) * 9 else 0
	local sink = (self.clock - (self.droopAt or -math.huge)) / DROOP
	if sink < 1 and not reduced then
		-- Down quickly, a while down there, and up again.
		lift -= math.min(math.sin(math.min(sink, 1) * math.pi) * 1.6, 1) * 7
	end
	local moved = lift ~= 0 or self.lifted or (turn - self.turn).Magnitude > 1e-3 or not self.placed
	self.turn = turn
	if moved then
		self.lifted, self.placed = lift ~= 0, true
		for _, row in self.pieces do
			if row.rest == nil then
				row.frame.Position = UDim2.fromScale(
					(row.x + turn.X * row.layer) / 100,
					(row.y + turn.Y * row.layer * 0.8 - lift) / 100
				)
			end
		end
	end

	local breath = if reduced then 0 else math.sin(self.clock * math.pi * 2 / BREATH) * 0.008
	for _, ring in self.halo do
		ring.frame.BackgroundTransparency = ring.rest - breath
	end

	-- Eyes that laugh are shut already.
	local shut = self.clock >= self.blinkAt and self.is ~= "Good"
	if shut and self.clock >= self.blinkAt + BLINK then
		shut = false
		-- Never on a beat: a blink that comes like a clock is a lamp.
		self.blinkAt = self.clock + 2.2 + (self.clock * 7.3) % 2.6
	end
	if shut ~= self.shut then
		self.shut = shut
		for _, eye in self.eyes do
			eye.frame.Size = UDim2.fromScale(eye.w / 100, (if shut then 2.2 else eye.h) / 100)
		end
		for _, glint in self.glints do
			glint.frame.Visible = not shut
		end
	end
end

return TourFace
