--!nonstrict
--[[
	Street — THE STREET: thirty lamps in the rain, from left to right, and what hangs from them.

	Season/Lamp draws one of them. This has the night behind them, the road they stand at and the rain, puts the lamps
	where they belong, and moves whatever moves. It knows nothing of gifts or of the server: which lamps are lit and
	what is still there is told to it (`refresh`), and a press on a paper is told back.

	── ONLY WHAT IS IN SIGHT ───────────────────────────────────────────────────
	Thirty lamps are two thousand frames. One is made when it comes near for the first time, with two on each side of
	what can be seen, is switched off again when it is far, and taken down when it is farther. A press is always for
	something that is there.

	── WHERE THINGS ARE ────────────────────────────────────────────────────────
	All of it is given in the coordinates of the glass, whose corner is a little off the safe area's on a phone with a
	notch: the street reaches the edge, and `lead` keeps the first lamp out of the notch. The list itself scrolls in real
	points, whatever scale it is drawn at, so CanvasPosition is divided wherever it is read here.

	── WHAT MOVES ──────────────────────────────────────────────────────────────
	The rain, the papers that wait to be taken, a lamp that is being lit, and the newest one, which has not quite made up
	its mind yet (UI/BulbFlicker). One RenderStepped for all of it, which stands only while the page is open. Under
	Reduce Motion the rain hangs in the air, the lamps are simply lit and nothing swings.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BulbFlicker = require(script.Parent.Parent.BulbFlicker)
local Lamp = require(script.Parent.Lamp)
local ScaleLayer = require(script.Parent.Parent.ScaleLayer)
local UiMotion = require(script.Parent.Parent.UiMotion)
local UiSound = require(script.Parent.Parent.UiSound)
local Widgets = require(script.Parent.Parent.Widgets)

local FEEL = UITheme.Feel

local rgb = Color3.fromRGB
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()
-- Night over a town that has its lights out: blue above, and what is left of them in the clouds at its foot.
local SKY, SKY_LOW = rgb(8, 10, 17), rgb(50, 41, 40)
local FAR, FAR_PANE = rgb(18, 19, 27), rgb(112, 88, 58)
local ROAD, ROAD_NEAR = rgb(25, 27, 33), rgb(11, 12, 15)
local PAVEMENT, KERB = rgb(41, 41, 45), rgb(66, 65, 66)
local RAIN = rgb(176, 194, 222)

local COUNT = #SeasonConfig.Lamps
-- Two more on each side than can be seen.
local BESIDE = 2
-- And this many more on each side stay as they are, switched off. What is farther away is taken down.
local KEPT = 3
-- The lamps that go on one after the other when the page is opened; what was lit before those is lit already.
local STRIKES = 8
local STRIKE_GAP = 0.35
local LEAN = 0.17
local DRIFT = 0.16
local GLIDE = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Street = {}
Street.__index = Street

local function box(
	parent: Instance,
	name: string,
	color: Color3,
	x: number,
	y: number,
	w: number,
	h: number
): Frame
	local frame = Widgets.frame(parent, name, color, 0)
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(w, h)
	return frame
end

local function shade(frame: GuiObject, from: Color3, to: Color3)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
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

local function chance(index: number, question: number): number
	local value = math.sin(index * 57.31 + question * 19.19) * 43758.5453
	return value - math.floor(value)
end

--[[ `night` is what the sky and the road are drawn on, `front` what the list goes into: both with their corner at the
     glass's own. `onPress(lamp, more)` hears a press on a paper. ]]
function Street.new(night: GuiObject, front: GuiObject, onPress: (lamp: number, more: boolean) -> ())
	local sky = Widgets.frame(night, "Night", WHITE, 0)
	sky.Size = UDim2.fromScale(1, 1)
	sky.ClipsDescendants = true

	local list = Widgets.scroller(front, "Street")
	list.ScrollingDirection = Enum.ScrollingDirection.X
	list.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	list.ScrollBarThickness = 0
	list.Selectable = false
	list.Active = true
	list.ClipsDescendants = true
	local layers = {}
	for index, name in { "road", "houses", "lamps", "rain", "papers" } do
		local layer = Widgets.frame(list, name, BLACK, 1)
		layer.ZIndex = index
		layers[name] = layer
	end

	local self = setmetatable({
		sky = sky,
		list = list,
		layers = layers,
		far = nil :: Frame?,
		onPress = onPress,
		lamps = {} :: { [number]: any },
		spec = nil :: any,
		-- { lit, taken, bought, scrip }
		data = { lit = 0, taken = 0, bought = 0, scrip = 0 },
		-- How far a lamp has come with going on: { at }. One that is not in here is what `data` says.
		strikes = {} :: { [number]: any },
		drops = {} :: { any },
		picked = nil :: { lamp: number, more: boolean }?,
		loop = Trove.new(),
		awake = false,
		clock = 0,
		bulb = BulbFlicker.new(),
		glide = nil :: Tween?,
		random = Random.new(),
	}, Street) :: any
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		self:look()
	end)
	-- A finger on the street takes it out of the hands of whatever was moving it.
	list.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseWheel
		then
			self:halt()
		end
	end)
	return self
end

-- ── the night, the road and the rain ────────────────────────────────────────

local function drawNight(self: any)
	local spec = self.spec
	local wide, tall = spec.glass, spec.tall
	self.sky:ClearAllChildren()
	self.sky.BackgroundColor3 = WHITE
	shade(self.sky, SKY, SKY_LOW)

	-- A moon somewhere behind the clouds.
	local moonX, moonY = wide * 0.78, spec.head * 0.62
	for ring = 1, 9 do
		local size = spec.head * 2.3 * (1 - ring * 0.095)
		local each =
			box(self.sky, "Moon", rgb(148, 164, 200), moonX - size * 0.5, moonY - size * 0.5, size, size)
		each.BackgroundTransparency = 0.972
		Widgets.round(each)
	end
	for index = 1, 5 do
		local across = wide * (0.3 + chance(index, 1) * 0.35)
		local cloud = box(
			self.sky,
			"Cloud",
			rgb(6, 7, 12),
			wide * chance(index, 2) - across * 0.4,
			spec.head * (0.1 + chance(index, 3) * 1.1),
			across,
			spec.head * (0.18 + chance(index, 4) * 0.2)
		)
		cloud.BackgroundTransparency = 0.35
		fade(cloud, 0, { { 0, 1 }, { 0.35, 0.3 }, { 0.7, 0.45 }, { 1, 1 } })
	end

	-- The town behind, which moves a little when the street does.
	local travel = spec.cell * COUNT * DRIFT
	local far = box(self.sky, "Far", FAR, 0, 0, wide + travel, tall)
	far.BackgroundTransparency = 1
	self.far = far
	local x, index = -20, 1
	local foot = spec.ground
	while x < wide + travel do
		local across = spec.cell * (0.45 + chance(index, 5) * 0.7)
		local high = (foot - spec.head) * (0.62 + chance(index, 6) * 0.52)
		local tower =
			box(far, "Block", FAR:Lerp(rgb(38, 32, 36), chance(index, 7) * 0.5), x, foot - high, across, high)
		if chance(index, 8) > 0.6 then
			box(far, "Spike", FAR, x + across * 0.4, foot - high - 26, 2, 26)
			-- The one light that is always there: so that nothing flies into it.
			local lamp = box(far, "Red", rgb(180, 44, 34), x + across * 0.4 - 1.5, foot - high - 29, 5, 5)
			Widgets.round(lamp)
		end
		for pane = 1, 3 do
			if chance(index, 8 + pane) > 0.55 then
				local light = box(
					tower,
					"Pane",
					FAR_PANE,
					across * (0.14 + chance(index, 11 + pane) * 0.66),
					high * (0.06 + chance(index, 14 + pane) * 0.3),
					4,
					6
				)
				light.BackgroundTransparency = 0.35
			end
		end
		x += across + spec.cell * chance(index, 9) * 0.12
		index += 1
	end
	local haze = box(
		self.sky,
		"Haze",
		SKY_LOW:Lerp(rgb(120, 86, 58), 0.3),
		0,
		foot - spec.head * 1.9,
		wide,
		spec.head * 1.9
	)
	fade(haze, 90, { { 0, 1 }, { 1, 0.45 } })

	-- The pavement, and the road down to the foot of the glass.
	local pavement = box(self.sky, "Pavement", PAVEMENT, 0, foot, wide, spec.kerb - foot)
	shade(pavement, rgb(196, 196, 206), WHITE)
	local road = box(self.sky, "Road", WHITE, 0, spec.kerb, wide, tall - spec.kerb)
	shade(road, ROAD, ROAD_NEAR)
	local kerb = box(self.sky, "Kerb", KERB, 0, spec.kerb - 2, wide, 5)
	shade(kerb, WHITE, rgb(110, 110, 116))
end

local function drawRoad(self: any)
	local spec = self.spec
	local layer = self.layers.road
	layer:ClearAllChildren()
	local deep = spec.tall - spec.kerb
	local across = spec.lead + COUNT * spec.cell + spec.tail
	local x, index = -spec.cell, 1
	while x < across do
		-- The line down the middle, as far as anybody has kept it up.
		local long = spec.cell * (0.42 + chance(index, 31) * 0.14)
		local dash =
			box(layer, "Dash", rgb(150, 142, 118), x, spec.kerb + deep * 0.4, long, math.max(deep * 0.022, 3))
		dash.BackgroundTransparency = 0.72 + chance(index, 32) * 0.16
		-- Water that stands in the holes of it.
		if chance(index, 33) > 0.35 then
			local size = spec.cell * (0.4 + chance(index, 34) * 0.7)
			local high = math.max(deep * (0.035 + chance(index, 35) * 0.035), 5)
			local puddle = box(
				layer,
				"Puddle",
				rgb(70, 82, 106),
				x + long,
				spec.kerb + deep * (0.14 + chance(index, 36) * 0.62),
				size,
				high
			)
			puddle.BackgroundTransparency = 0.5
			Widgets.round(puddle)
			fade(puddle, 90, { { 0, 0.75 }, { 0.5, 0.35 }, { 1, 0.8 } })
		end
		x += spec.cell
		index += 1
	end
end

local function drop(self: any, each: any, anywhere: boolean)
	local spec = self.spec
	each.x = self.random:NextNumber(-20, spec.wide + spec.tall * LEAN)
	each.y = if anywhere then self.random:NextNumber(0, spec.kerb) else self.random:NextNumber(-90, -20)
	each.foot = self.random:NextNumber(spec.ground, spec.ground + (spec.tall - spec.ground) * 0.62)
end

local function drawRain(self: any)
	local spec = self.spec
	self.layers.rain:ClearAllChildren()
	self.drops = {}
	for index = 1, if spec.compact then 26 else 46 do
		local near = chance(index, 41)
		local long = 15 + near * 32
		local streak = Widgets.frame(self.layers.rain, "Rain", RAIN, 0.8 - near * 0.24)
		streak.Size = UDim2.fromOffset(if near > 0.6 then 1.5 else 1, long)
		streak.Rotation = math.deg(math.atan(LEAN))
		local each = { frame = streak, speed = 620 + near * 520, x = 0, y = 0, foot = 0, near = near }
		drop(self, each, true)
		streak.Position = UDim2.fromOffset(each.x, each.y)
		self.drops[index] = each
	end
	-- Where some of them land.
	self.rings = {}
	for index = 1, if spec.compact then 6 else 12 do
		local ring = Widgets.frame(self.layers.rain, "Splash", RAIN, 1)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		Widgets.round(ring)
		self.rings[index] = { frame = ring, left = 0 }
	end
end

-- ── the layout ──────────────────────────────────────────────────────────────

--[[ `spec` is Lamp's, and: `glass` (how wide the whole picture is), `wide` (how wide the list is, from the left edge of
     the glass), `tail` (after the last lamp). ]]
function Street.layout(self: any, spec: any)
	local look = {}
	for _, key in
		{
			"glass",
			"wide",
			"tail",
			"cell",
			"tall",
			"head",
			"ground",
			"kerb",
			"tagWide",
			"tagTall",
			"moreTall",
			"lead",
			"gap",
		}
	do
		table.insert(look, string.format("%.1f", spec[key]))
	end
	table.insert(look, string.format("%.3f", ScaleLayer.getFactor()))
	local now = table.concat(look, " ")
	if now == self.shape then
		return
	end
	self.shape = now
	local middle = self:middle()
	self.spec = spec
	for index, lamp in self.lamps do
		lamp:destroy()
		self.lamps[index] = nil
	end
	local across = spec.lead + COUNT * spec.cell + spec.tail
	self.list.Position = UDim2.fromOffset(0, 0)
	self.list.Size = UDim2.fromOffset(spec.wide, spec.tall)
	self.list.CanvasSize = UDim2.fromOffset(across, 0)
	for _, layer in self.layers do
		layer.Size = UDim2.fromOffset(across, spec.tall)
	end
	drawNight(self)
	drawRoad(self)
	drawRain(self)
	if middle then
		self:goTo(middle, true)
	end
	self:look()
end

-- Where the list is, in the points everything else is in.
local function scrolled(self: any): number
	return self.list.CanvasPosition.X / math.max(ScaleLayer.getFactor(), 0.01)
end

-- The lamp in the middle of what is seen.
function Street.middle(self: any): number?
	local spec = self.spec
	if not spec then
		return nil
	end
	local at = (scrolled(self) + spec.wide * 0.5 - spec.lead) / spec.cell
	return math.clamp(math.floor(at) + 1, 1, COUNT)
end

-- ── what is in sight ────────────────────────────────────────────────────────

local function stateOf(self: any, index: number, more: boolean): string
	local data = self.data
	if index > data.lit or self.strikes[index] then
		return if not more and SeasonConfig.has(data.taken, index) then "yours" else "dark"
	elseif more then
		if SeasonConfig.has(data.bought, index) then
			return "yours"
		end
		local gift = SeasonConfig.Lamps[index].more
		return if gift and data.scrip >= (gift.price or 0) then "price" else "far"
	end
	return if SeasonConfig.has(data.taken, index) then "yours" else "waiting"
end

local function dress(self: any, index: number)
	local lamp = self.lamps[index]
	if not lamp then
		return
	end
	lamp:say(lamp.gift, stateOf(self, index, false))
	lamp:say(lamp.more, stateOf(self, index, true))
	if not self.strikes[index] then
		lamp:light(if index <= self.data.lit then 1 else 0)
	end
	local picked = self.picked
	local mine = picked ~= nil and picked.lamp == index
	lamp:pick(lamp.gift, mine and not (picked :: any).more)
	lamp:pick(lamp.more, mine and (picked :: any).more)
end

--[[ Which way a controller goes from each paper: along the street, and from one to the other under it. At its ends it
     stays: with nothing said, a stick held to the right would leap to whatever else is on the screen. ]]
local function link(self: any, index: number)
	local lamp = self.lamps[index]
	if not lamp then
		return
	end
	local before, after = self.lamps[index - 1], self.lamps[index + 1]
	for _, tag in { lamp.gift, lamp.more } do
		local button = tag.button
		button.NextSelectionLeft = if before
			then (before:tag(tag.more) or before.gift).button
			else self.outLeft or button
		button.NextSelectionRight = if after
			then (after:tag(tag.more) or after.gift).button
			else self.outRight or button
	end
	lamp.gift.button.NextSelectionUp = self.outUp
	lamp.gift.button.NextSelectionDown = if lamp.more then lamp.more.button else self.outDown
	if lamp.more then
		lamp.more.button.NextSelectionUp = lamp.gift.button
		lamp.more.button.NextSelectionDown = self.outDown
	end
end

-- Makes and shows what is near, and puts away what is far.
function Street.look(self: any)
	local spec = self.spec
	if not spec then
		return
	end
	local at = scrolled(self)
	if self.far then
		self.far.Position = UDim2.fromOffset(-math.clamp(at, 0, spec.cell * COUNT) * DRIFT, 0)
	end
	self.layers.rain.Position = UDim2.fromOffset(at, 0)
	local first = math.max(math.floor((at - spec.lead) / spec.cell) + 1 - BESIDE, 1)
	local last = math.min(math.floor((at + spec.wide - spec.lead) / spec.cell) + 1 + BESIDE, COUNT)
	if first == self.first and last == self.last and next(self.lamps) ~= nil then
		return
	end
	self.first, self.last = first, last
	for index = first, last do
		if not self.lamps[index] then
			self.lamps[index] = Lamp.new(self.layers, index, SeasonConfig.Lamps[index], spec, self.onPress)
			dress(self, index)
		end
	end
	for index, lamp in self.lamps do
		if index < first - KEPT or index > last + KEPT then
			lamp:destroy()
			self.lamps[index] = nil
		else
			lamp:show(index >= first and index <= last)
		end
	end
	for index in self.lamps do
		link(self, index)
	end
end

--[[ What of it is lit, taken and paid for. ]]
function Street.refresh(self: any, data: { lit: number, taken: number, bought: number, scrip: number })
	self.data = data
	for index in self.lamps do
		dress(self, index)
	end
end

-- Where a controller goes when it leaves the street: any of them may be nil.
function Street.outs(self: any, up: GuiObject?, down: GuiObject?, left: GuiObject?, right: GuiObject?)
	self.outUp, self.outDown, self.outLeft, self.outRight = up, down, left, right
	for index in self.lamps do
		link(self, index)
	end
end

function Street.pick(self: any, lamp: number, more: boolean)
	local before = self.picked
	self.picked = { lamp = lamp, more = more }
	if before then
		dress(self, before.lamp)
	end
	dress(self, lamp)
end

-- The paper itself, for a controller to stand on. It is made if it is not there yet.
function Street.button(self: any, lamp: number, more: boolean): GuiButton?
	local each = self.lamps[lamp]
	local tag = each and (each:tag(more) or each.gift)
	return if tag then tag.button else nil
end

-- Whose paper something is, when it is one: for a controller that has come to it.
function Street.whose(self: any, object: Instance?): (number?, boolean)
	for index, lamp in self.lamps do
		if lamp.gift.button == object then
			return index, false
		elseif lamp.more and lamp.more.button == object then
			return index, true
		end
	end
	return nil, false
end

-- ── along the street ────────────────────────────────────────────────────────

function Street.halt(self: any)
	if self.glide then
		self.glide:Cancel()
		self.glide = nil
	end
end

-- Brings a lamp into the middle, or with `only` no further than is needed to see it.
function Street.goTo(self: any, lamp: number, atOnce: boolean?, only: boolean?)
	local spec = self.spec
	if not spec then
		return
	end
	self:halt()
	local factor = ScaleLayer.getFactor()
	local left = spec.lead + (lamp - 1) * spec.cell
	local at = scrolled(self)
	local target = left + spec.cell * 0.5 - spec.wide * 0.5
	if only then
		local air = spec.cell * 0.55
		if left - air < at then
			target = left - air
		elseif left + spec.cell + air > at + spec.wide then
			target = left + spec.cell + air - spec.wide
		else
			return
		end
	end
	local most = spec.lead + COUNT * spec.cell + spec.tail - spec.wide
	local place = Vector2.new(math.floor(math.clamp(target, 0, math.max(most, 0)) * factor + 0.5), 0)
	if atOnce or UiMotion.isReduced() or not self.awake then
		self.list.CanvasPosition = place
		self:look()
		return
	end
	local glide = TweenService:Create(self.list, GLIDE, { CanvasPosition = place })
	self.glide = glide
	glide:Play()
end

function Street.step(self: any, lamps: number)
	self:goTo(math.clamp((self:middle() or 1) + lamps, 1, COUNT))
end

-- ── going on ────────────────────────────────────────────────────────────────

--[[ The lamps from `first` to `last` go on one after the other. They are out until it is their turn. ]]
function Street.strike(self: any, first: number, last: number)
	if UiMotion.isReduced() or last < first then
		return
	end
	first = math.max(first, last - STRIKES + 1)
	for index = first, last do
		self.strikes[index] = { at = self.clock + 0.5 + (index - first) * STRIKE_GAP, heard = 0 }
		local lamp = self.lamps[index]
		if lamp then
			lamp:light(0)
		end
		dress(self, index)
	end
end

local function stepStrikes(self: any)
	for index, strike in self.strikes do
		local t = self.clock - strike.at
		if t >= 0 then
			if strike.heard == 0 then
				UiSound.play(AudioConfig.UI.PullChain)
			end
			strike.heard = 1
			local level, done = UiMotion.strikeAt(t, FEEL.StrikeSafe)
			local lamp = self.lamps[index]
			if lamp then
				lamp:light(level)
			end
			if done then
				self.strikes[index] = nil
				if lamp then
					lamp.kick = self.clock
				end
				dress(self, index)
			end
		end
	end
end

local function stepRain(self: any, dt: number)
	local spec = self.spec
	for _, each in self.drops do
		each.y += each.speed * dt
		each.x -= each.speed * dt * LEAN
		if each.y > each.foot then
			local ring = self.rings[self.random:NextInteger(1, #self.rings)]
			if ring.left <= 0 then
				ring.left = 0.22
				ring.frame.Position = UDim2.fromOffset(each.x - 4, each.foot + 14)
			end
			drop(self, each, false)
		end
		each.frame.Position = UDim2.fromOffset(each.x, each.y)
	end
	for _, ring in self.rings do
		if ring.left > 0 then
			ring.left -= dt
			local share = 1 - math.max(ring.left, 0) / 0.22
			ring.frame.Size = UDim2.fromOffset(4 + share * 13, 1.5 + share * 2.5)
			ring.frame.BackgroundTransparency = if ring.left > 0 then 0.55 + share * 0.45 else 1
		end
	end
	return spec
end

local function stepStreet(self: any, dt: number)
	self.clock += dt
	stepRain(self, dt)
	stepStrikes(self)
	local newest = self.data.lit
	for index = self.first or 1, self.last or 0 do
		local lamp = self.lamps[index]
		if lamp then
			if lamp.gift.state == "waiting" then
				-- The one that has just come on swings from it, and comes to its rest.
				local since = if lamp.kick then self.clock - lamp.kick else math.huge
				local push = if since < 4 then 7 * math.exp(-since * 1.1) else 0
				lamp:swing(math.sin(self.clock * 1.7 + index * 1.3) * (1.5 + push))
			elseif lamp.angle ~= 0 then
				lamp:swing(if math.abs(lamp.angle) < 0.05 then 0 else lamp.angle * math.exp(-dt * 5))
			end
			if index == newest and not self.strikes[index] then
				lamp:light(self.bulb:level(self.clock, true))
			end
		end
	end
end

function Street.wake(self: any)
	if self.awake then
		return
	end
	self.awake = true
	self.bulb:rearm(self.clock)
	self:look()
	if UiMotion.isReduced() then
		return
	end
	self.loop:connect(RunService.RenderStepped, function(dt: number)
		stepStreet(self, math.min(dt, 0.1))
	end)
end

function Street.rest(self: any)
	self.awake = false
	self:halt()
	self.loop:clean()
	-- What had not had its turn yet is lit when one comes back.
	table.clear(self.strikes)
	for index, lamp in self.lamps do
		lamp:swing(0)
		dress(self, index)
	end
end

-- The list and all in it. The night stays: the other page is under the same one.
function Street.show(self: any, shown: boolean)
	self.list.Visible = shown
end

function Street.destroy(self: any)
	self:rest()
	for _, lamp in self.lamps do
		lamp:destroy()
	end
	table.clear(self.lamps)
	self.sky:Destroy()
	self.list:Destroy()
end

return Street
