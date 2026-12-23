--!strict
--[[
	ShopFloor — the moving parts of the two screens a player spends things on:
	the shop's stat bars, OWNED chip and balance roll, and Career's bars and
	streak pips.

	The controllers decide WHAT is drawn, as they always did — which gun is
	selected, what each bar stands for, whether a thing is owned, what the
	balance is, which day of the streak is banked. This decides how each of
	those arrives. It is its own module for the reason every motion-pass feature
	is: both controllers already carry around a hundred top-level locals, and a
	screen that keeps growing its own effects inline is a screen that stops
	compiling one feature later.

	── THE BARS ─────────────────────────────────────────────────────────────────
	A bar eases to its number instead of jumping: ShopFx.StatTime, the top row
	first and each row below it StatStagger later, so a new selection reads as
	one ripple down the column. On open they start from empty and wait out the
	shutter first. A bar that lands at least StatBetter above where it stood for
	the gun selected just before — on the SAME stat — flashes AccentBright back
	down to Accent. That flash is the column's whole point made visible: the
	question being asked is "is this better than what I was looking at".

	── OWNED ────────────────────────────────────────────────────────────────────
	One word in a chip, in the corner of the picture. A purchase stamps it — down
	from ShopFx.OwnedFrom to its own size, with UI.Stamp — and after that it sits
	there quietly whenever something owned is selected. The controller says how
	much room the corner has beside the gun; the chip never draws where it would
	not fit.

	── THE BALANCE ──────────────────────────────────────────────────────────────
	The header's number rolls to a new balance on UiMotion.CountUp, from a frame
	loop that exists only while it is rolling.

	── CAREER ───────────────────────────────────────────────────────────────────
	On open the XP bar fills from empty and the day's quest bars follow it down,
	and the streak's lit pips come on left to right, each with a small pop. A
	claim that banks today's pip punches it harder, flashes it, and plays
	UI.Pickup — the streak is the one thing on that screen a player came back
	TODAY for, so it is the one thing that celebrates.

	A pass tier bought from the same screen lands in the same words: its row is
	banked (RowBank) with the pip's cue, the pip's ClaimFlash and the pip's
	ClaimPunch, so a tier and a day read as one kind of event. The pop is a Pop,
	which the banner's callsign uses too.

	── HOW IT MOVES ─────────────────────────────────────────────────────────────
	Fills, flashes and the stamp are TweenService: one-shot beats on screens with
	no frame loop, and a tween writes from the engine with nothing allocated per
	frame on this side. Everything that can be made once is — the flash tweens,
	the stamp, every TweenInfo — and only a bar's fill is new per selection or
	per open, because its destination is. That is a click, not a frame.

	The two things a tween cannot do — a rolling number, and a row of pops that
	start one after another — are UiMotion's CountUp and Punch, stepped from a
	RenderStepped that each owner connects only while something is moving and
	drops the frame it stops. Most of the time neither screen has a frame loop.

	Under Reduce Motion the bars land, the chip is simply there, the pips are
	simply lit and the number is simply the number. The flashes still play: each
	is a colour easing back, not a movement, and which bars beat the last gun, or
	which pip was just banked, is information — that setting never takes
	information away. So do the Stamp and the Pickup, because a sound is not
	motion.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local MOTION = UITheme.Motion
local SHAPE = UITheme.Shape
local SHOP_FX = UITheme.ShopFx
local TEXT = UITheme.TextSize

local ShopFloor = {}

-- ── the stat bars ───────────────────────────────────────────────────────────

-- How tall a stat's bar is: ShopController makes them.
ShopFloor.StatHeight = 6
-- Where an empty bar sits: a sliver, never nothing, so the track reads as a bar.
local EMPTY = Widgets.fillSize(SHOP_FX.StatFloor, ShopFloor.StatHeight)

local FLASH_INFO = TweenInfo.new(SHOP_FX.StatFlash, MOTION.Easing, MOTION.EasingDirection)

--[[ One TweenInfo per row and case, made the first time that row asks and kept:
     the delay is the only thing that differs, and it never changes. ]]
local fillInfos: { [number]: TweenInfo } = {}
local openInfos: { [number]: TweenInfo } = {}

local function fillInfo(index: number, opening: boolean): TweenInfo
	local cache = if opening then openInfos else fillInfos
	local info = cache[index]
	if not info then
		--[[ On open the ripple waits for the shutter to clear: a fill that
		     happened behind the door is a fill nobody saw. ]]
		local delay = UiMotion.stagger(index, SHOP_FX.StatStagger, if opening then SHOP_FX.ShutterTime else 0)
		info = TweenInfo.new(SHOP_FX.StatTime, MOTION.Easing, MOTION.EasingDirection, 0, false, delay)
		cache[index] = info
	end
	return info
end

export type Bar = {
	fill: Frame,
	--[[ Made once and replayed: its destination is always Accent, and only the
	     AccentBright it is set to before each play changes. ]]
	flash: Tween,
	-- The fill under way, if any.
	tween: Tween?,
	-- What this bar last stood for, and where that put it. Nil for nothing.
	key: string?,
	target: number?,
}

--[[ A bar over `fill`, an existing Frame whose X scale is the bar. The flash
     tween goes in `trove` with the panel it belongs to. ]]
function ShopFloor.bar(fill: Frame, trove: any): Bar
	return {
		fill = fill,
		flash = trove:add(TweenService:Create(fill, FLASH_INFO, { BackgroundColor3 = COLOR.Accent })),
		tween = nil,
		key = nil,
		target = nil,
	}
end

-- Stops a fill under way where it is. For a panel being torn down.
function ShopFloor.halt(bar: Bar)
	local tween = bar.tween
	if tween then
		tween:Cancel()
		bar.tween = nil
	end
end

--[[ Forgets what the bar stood for, so the next draw fills it from empty and
     compares it with nothing. For a row the selection no longer draws, and for
     everything when a pass — which has no bars — is shown. ]]
function ShopFloor.forget(bar: Bar)
	bar.key = nil
	bar.target = nil
end

--[[
	Draws `bar` as standing for stat `key` at `value` (0-1, clamped to the
	floor here), as the `index`th row in the ripple. `opening` is the open's
	draw: from empty, after the shutter, and never "better".

	The same number on the same stat — the same gun redrawn by a relayout — is
	left exactly as it is, mid-fill or not. A bar that stood for a DIFFERENT stat
	(MAGAZINE becoming REACH) or for nothing has no gun behind it to beat: it
	fills from empty and does not flash.
]]
function ShopFloor.draw(bar: Bar, index: number, key: string, value: number, opening: boolean)
	local fraction = math.clamp(value, SHOP_FX.StatFloor, 1)
	local before = bar.target
	if not opening and bar.key == key and before == fraction then
		return
	end
	local comparable = not opening and bar.key == key and before ~= nil
	local better = comparable and before ~= nil and fraction - before >= SHOP_FX.StatBetter

	ShopFloor.halt(bar)
	if not comparable then
		bar.fill.Size = EMPTY
	end
	local goal = Widgets.fillSize(fraction, ShopFloor.StatHeight)
	if UiMotion.isReduced() then
		bar.fill.Size = goal
	else
		local tween = TweenService:Create(bar.fill, fillInfo(index, opening), { Size = goal })
		bar.tween = tween
		tween:Play()
	end

	bar.flash:Cancel()
	bar.fill.BackgroundColor3 = if better then COLOR.AccentBright else COLOR.Accent
	if better then
		bar.flash:Play()
	end
	bar.key = key
	bar.target = fraction
end

-- ── OWNED ───────────────────────────────────────────────────────────────────

local OWNED_TEXT = "OWNED"
--[[ Background at 0.15: dense enough to read over a lit gun, never solid enough
     to be a sticker slapped on top of one. ]]
local OWNED_FILL = 0.15
local OWNED_BORDER = 2
-- Room either side of the word, inside the border.
local OWNED_INSET = 10
--[[ In, not out: a stamp accelerates INTO the paper, and lands hard on the last
     frame. ]]
local STAMP_INFO = TweenInfo.new(SHOP_FX.OwnedTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local Owned = {}
Owned.__index = Owned

export type Owned = typeof(setmetatable(
	{} :: {
		chip: TextLabel,
		scale: UIScale,
		stamp: Tween,
		-- At rest, border not included. Measured once.
		width: number,
	},
	Owned
))

--[[ The chip's width at rest: the word as Oswald sets it at Large, plus the
     inset either side. Measured rather than left to AutomaticSize, because how
     far the chip reaches is exactly what has to be known before it is drawn. ]]
local function measure(): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(OWNED_TEXT, TEXT.Large, FONT.Heading, Vector2.new(1000, 1000))
	end)
	-- Guessed wide rather than narrow if the measurement is refused.
	local text = if ok and typeof(bounds) == "Vector2" then bounds.X else #OWNED_TEXT * TEXT.Large * 0.7
	return math.ceil(text) + OWNED_INSET * 2
end

--[[
	The chip, hidden, in the top-left corner of `parent` (the frame the picture
	sits at the top of, at its 0, 0).

	Anchored on its own centre, so a stamp lands on the spot the chip then rests
	on — the way a stamp does — and at full OwnedFrom it reaches half a width
	further right than at rest rather than a whole one. Make it AFTER the
	picture, so it draws over it, and give it no ZIndex: the shop's door has to
	cover it like everything else.
]]
function Owned.new(parent: Frame, trove: any): Owned
	local width = measure()
	local chip = Widgets.label(parent, "Owned", FONT.Heading, TEXT.Large, COLOR.AccentBright)
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Position =
		UDim2.fromOffset(SHOP_FX.OwnedPad + width * 0.5, SHOP_FX.OwnedPad + SHOP_FX.OwnedHeight * 0.5)
	chip.Size = UDim2.fromOffset(width, SHOP_FX.OwnedHeight)
	chip.BackgroundColor3 = COLOR.Background
	chip.BackgroundTransparency = OWNED_FILL
	chip.TextXAlignment = Enum.TextXAlignment.Center
	chip.Text = OWNED_TEXT
	chip.Visible = false
	Widgets.edge(chip, SHAPE.Piece, COLOR.Accent, OWNED_BORDER)

	local stampScale = Instance.new("UIScale")
	stampScale.Parent = chip

	return setmetatable({
		chip = chip,
		scale = stampScale,
		stamp = trove:add(TweenService:Create(stampScale, STAMP_INFO, { Scale = 1 })),
		width = width,
	}, Owned) :: any
end

--[[ How far right of the corner padding the chip reaches at `scale`, its
     border included. What the owner compares with the room it has. ]]
function Owned.reach(self: Owned, scale: number): number
	return self.width * (1 + scale) * 0.5 + OWNED_BORDER * scale
end

-- Ends any stamp and puts the chip at its own size.
function Owned.settle(self: Owned)
	self.stamp:Cancel()
	if self.scale.Scale ~= 1 then
		self.scale.Scale = 1
	end
end

--[[ Up or down, at rest. `room` is how far it may reach beside whatever is on
     show; short of its own reach it stays down. Returns whether it is up. ]]
function Owned.show(self: Owned, owned: boolean, room: number): boolean
	local shown = owned and room >= self:reach(1)
	if self.chip.Visible ~= shown then
		self.chip.Visible = shown
	end
	if not shown then
		Owned.settle(self)
	end
	return shown
end

--[[ The purchase: up, with UI.Stamp, and slammed from OwnedFrom to its own size
     over OwnedTime — where `room` allows even the full-size stamp, and not under
     Reduce Motion. Otherwise it is simply there, still with its Stamp. Nothing
     at all if it does not fit at rest. ]]
function Owned.stampIn(self: Owned, room: number)
	if not Owned.show(self, true, room) then
		return
	end
	UiSound.play(AudioConfig.UI.Stamp)
	Owned.settle(self)
	if UiMotion.isReduced() or room < self:reach(SHOP_FX.OwnedFrom) then
		return
	end
	self.scale.Scale = SHOP_FX.OwnedFrom
	self.stamp:Play()
end

ShopFloor.Owned = Owned

-- ── the balance ─────────────────────────────────────────────────────────────

local Roll = {}
Roll.__index = Roll

export type Roll = typeof(setmetatable(
	{} :: {
		label: TextLabel,
		format: (value: number) -> string,
		count: UiMotion.CountUp,
		loop: Trove.Trove,
		moving: boolean,
		--[[ The number on the label, or the one a roll is heading for. Nil until
		     anything has been written. ]]
		value: number?,
	},
	Roll
))

--[[ A balance on `label`, written through `format`. Silent: a purchase already
     plays its sting and its stamp, and a run of ticks under them would be a
     third sound for one event. Writes nothing until it is told a number. ]]
function Roll.new(label: TextLabel, format: (value: number) -> string): Roll
	return setmetatable({
		label = label,
		format = format,
		count = UiMotion.CountUp.new(label, format),
		loop = Trove.new(),
		moving = false,
		value = nil,
	}, Roll) :: any
end

function Roll.shown(self: Roll): number?
	return self.value
end

local function stopLoop(self: Roll)
	self.moving = false
	self.loop:clean()
end

--[[ The number now — or, while a roll is under way, the roll's new destination:
     until it lands, the roll is the label's only writer. ]]
function Roll.write(self: Roll, value: number)
	self.value = value
	if self.count:isRunning() then
		self.count:retarget(value)
		return
	end
	self.label.Text = self.format(value)
end

--[[ From what the label shows to `value`, over ShopFx.BalanceRoll, on CountUp's
     curve. The same as write when there is nothing to roll from, nothing to
     roll, or a roll already going (which bends toward the new number instead),
     and under Reduce Motion, where CountUp lands at once. ]]
function Roll.roll(self: Roll, value: number)
	local from = self.value
	if from == nil or from == value or self.count:isRunning() then
		Roll.write(self, value)
		return
	end
	self.value = value
	self.count:run(from, value, SHOP_FX.BalanceRoll)
	if not self.count:isRunning() or self.moving then
		return
	end
	--[[ This panel's one frame loop, and only for as long as the number moves:
	     most of the time the shop has none at all. ]]
	self.moving = true
	self.loop:connect(RunService.RenderStepped, function(dt: number)
		if not self.count:step(dt) then
			stopLoop(self)
		end
	end)
end

--[[ Lands a roll under way on its last number, now. For a panel closing: what
     the next open shows is what is true, not the middle of this one. ]]
function Roll.finish(self: Roll)
	if self.count:isRunning() then
		self.count:finish()
	end
	stopLoop(self)
end

function Roll.destroy(self: Roll)
	self.loop:destroy()
	self.moving = false
end

ShopFloor.Roll = Roll

-- ── Career: the bars ────────────────────────────────────────────────────────

--[[ One per place in Career's cascade, made the first time it is asked for: the
     XP bar is place 0 and the quest bars follow it, CareerStagger apart. ]]
local cascadeInfos: { [number]: TweenInfo } = {}

local function cascadeInfo(place: number): TweenInfo
	local info = cascadeInfos[place]
	if not info then
		info = TweenInfo.new(
			SHOP_FX.CareerFill,
			MOTION.Easing,
			MOTION.EasingDirection,
			0,
			false,
			place * SHOP_FX.CareerStagger
		)
		cascadeInfos[place] = info
	end
	return info
end

--[[
	Fills `fill` from empty back to where it is NOW — the value its owner has just
	drawn — as the `place`th bar of the cascade.

	Returns the tween, which the owner must cancel before it next writes that
	fill itself; a redraw arriving mid-fill would otherwise be overwritten by the
	tail of a fill toward the old number. Nil under Reduce Motion, where the bar
	is simply left where it was drawn.
]]
function ShopFloor.fillIn(fill: Frame, place: number): Tween?
	if UiMotion.isReduced() then
		return nil
	end
	local goal = fill.Size
	fill.Size = UDim2.new(0, goal.X.Offset, goal.Y.Scale, goal.Y.Offset)
	local tween = TweenService:Create(fill, cascadeInfo(place), { Size = goal })
	tween:Play()
	return tween
end

-- ── Career: the streak pips ─────────────────────────────────────────────────

--[[ What a pip shows: a day already banked, the one on offer right now, or one
     still to come. CareerController decides which; this draws it. ]]
export type Look = "Banked" | "Offer" | "Ahead"

local CLAIM_INFO = TweenInfo.new(SHOP_FX.ClaimFlash, MOTION.Easing, MOTION.EasingDirection)

local Pips = {}
Pips.__index = Pips

export type Pips = typeof(setmetatable(
	{} :: {
		-- The frames the row's layout places, one per day.
		slots: { Frame },
		-- The lit part of each, centred in its slot. The only thing coloured.
		lamps: { Frame },
		punches: { UiMotion.Punch },
		flashes: { Tween },
		looks: { Look },
		--[[ Whether the open's left-to-right lighting has got to each pip yet.
		     One not reached is drawn as a day still to come, whatever it is. ]]
		reached: { boolean },
		-- Whether each slot is lifted over its neighbours for a pop.
		raised: { boolean },
		clock: number,
		lighting: boolean,
		loop: Trove.Trove,
		moving: boolean,
	},
	Pips
))

--[[
	`count` pips in `row`, which already lays its children out left to right.

	Each is a SLOT the layout places and a LAMP inside it that lights and pops.
	The lamp is centred in its slot and carries the UIScale, so a pop grows from
	the pip's own middle; a UIScale on the laid-out slot itself would grow it
	from its corner into the next pip. Every lamp starts as a day to come.
]]
function Pips.new(row: Frame, count: number, gap: number, trove: any): Pips
	local self = setmetatable({
		slots = {},
		lamps = {},
		punches = {},
		flashes = {},
		looks = {},
		reached = {},
		raised = {},
		clock = 0,
		lighting = false,
		loop = Trove.new(),
		moving = false,
	}, Pips) :: any

	for index = 1, count do
		local slot = Widgets.frame(row, "Pip" .. index, COLOR.PanelRaised, 1)
		slot.LayoutOrder = index
		--[[ Width by SCALE minus the gap it owes, so the pips fill the row
		     exactly at any panel width. An offset width would leave a ragged edge
		     on a phone, where the panel is 0.75 of what this was drawn against. ]]
		slot.Size = UDim2.new(1 / count, -gap * (count - 1) / count, 1, 0)

		local lamp = Widgets.frame(slot, "Lamp", COLOR.TextDim, 0.6)
		lamp.AnchorPoint = Vector2.new(0.5, 0.5)
		lamp.Position = UDim2.fromScale(0.5, 0.5)
		lamp.Size = UDim2.fromScale(1, 1)
		Widgets.round(lamp)
		local lampScale = Instance.new("UIScale")
		lampScale.Parent = lamp

		self.slots[index] = slot
		self.lamps[index] = lamp
		self.punches[index] = UiMotion.Punch.new(lampScale)
		self.flashes[index] =
			trove:add(TweenService:Create(lamp, CLAIM_INFO, { BackgroundColor3 = COLOR.Accent }))
		self.looks[index] = "Ahead"
		self.reached[index] = true
		self.raised[index] = false
	end
	trove:add(function()
		self.loop:destroy()
	end)
	return self
end

--[[ The lamp as its look says — or as a day to come, if the open's lighting has
     not reached it. A lamp mid-flash keeps the flash's colour: the flash is the
     only writer of a banked pip's colour until it lands on Accent, which is
     where this would have put it anyway. ]]
local function paint(self: Pips, index: number)
	local look = if self.reached[index] then self.looks[index] else "Ahead"
	local lamp = self.lamps[index]
	local flash = self.flashes[index]
	if flash.PlaybackState == Enum.PlaybackState.Playing then
		if look == "Banked" then
			lamp.BackgroundTransparency = 0
			return
		end
		flash:Cancel()
	end
	if look == "Banked" then
		lamp.BackgroundColor3 = COLOR.Accent
		lamp.BackgroundTransparency = 0
	elseif look == "Offer" then
		lamp.BackgroundColor3 = COLOR.Accent
		lamp.BackgroundTransparency = 0.45
	else
		lamp.BackgroundColor3 = COLOR.TextDim
		lamp.BackgroundTransparency = 0.6
	end
end

local function stopPips(self: Pips)
	self.moving = false
	self.loop:clean()
end

--[[ One frame: every pop advances, then the lighting reaches whichever pips
     are now due and pops them. In that order, so a pop starts on its full size
     on the frame it lights rather than one frame into its decay. ]]
local function stepPips(self: Pips, dt: number)
	local moving = false
	for index, punch in self.punches do
		local popping = punch:step(dt)
		moving = moving or popping
		if self.raised[index] ~= popping then
			self.raised[index] = popping
			self.slots[index].ZIndex = if popping then 2 else 1
		end
	end

	if self.lighting then
		self.clock += dt
		local waiting = false
		for index = 1, #self.lamps do
			if not self.reached[index] then
				if self.clock >= UiMotion.stagger(index, SHOP_FX.PipStagger) then
					self.reached[index] = true
					paint(self, index)
					-- Only a pip that lights pops; a day to come stays as it was.
					if self.looks[index] ~= "Ahead" then
						self.punches[index]:kick(SHOP_FX.PipFrom, SHOP_FX.PipTime)
						moving = true
					end
				else
					waiting = true
				end
			end
		end
		self.lighting = waiting
		moving = moving or waiting
	end

	if not moving then
		stopPips(self)
	end
end

--[[ The pips' one frame loop, connected only while something on them moves —
     a third of a second on open, a fifth on a claim, and nothing otherwise. ]]
local function wakePips(self: Pips)
	if self.moving then
		return
	end
	self.moving = true
	self.loop:connect(RunService.RenderStepped, function(dt: number)
		stepPips(self, dt)
	end)
end

function Pips.count(self: Pips): number
	return #self.lamps
end

-- What pip `index` was last told to show.
function Pips.look(self: Pips, index: number): Look
	return self.looks[index] or "Ahead"
end

-- Pip `index` now shows `look`, if the open's lighting has reached it.
function Pips.set(self: Pips, index: number, look: Look)
	if not self.lamps[index] then
		return
	end
	self.looks[index] = look
	paint(self, index)
end

--[[ The open: every pip goes dark, then the lit ones come on left to right,
     PipStagger apart, each popping from PipFrom over PipTime. Under Reduce
     Motion they are simply lit. ]]
function Pips.light(self: Pips)
	local reduced = UiMotion.isReduced()
	self.clock = 0
	self.lighting = not reduced
	for index = 1, #self.lamps do
		self.reached[index] = reduced
		paint(self, index)
	end
	if self.lighting then
		wakePips(self)
	end
end

--[[ Today's pip, just banked by a claim: UI.Pickup, a flash from AccentBright
     down to its banked Accent over ClaimFlash, and a ClaimPunch pop. Under
     Reduce Motion the pop is skipped and the flash and the cue still play. ]]
function Pips.bank(self: Pips, index: number)
	local lamp = self.lamps[index]
	if not lamp then
		return
	end
	UiSound.play(AudioConfig.UI.Pickup)
	self.looks[index] = "Banked"
	self.reached[index] = true
	local flash = self.flashes[index]
	flash:Cancel()
	lamp.BackgroundColor3 = COLOR.AccentBright
	lamp.BackgroundTransparency = 0
	flash:Play()
	if not UiMotion.isReduced() then
		self.punches[index]:kick(SHOP_FX.ClaimPunch)
		wakePips(self)
	end
end

--[[ Everything lands now: lit, unpopped, unflashed. For the screen closing, so
     the next open starts from what is true. ]]
function Pips.settle(self: Pips)
	self.lighting = false
	for index = 1, #self.lamps do
		self.reached[index] = true
		self.punches[index]:settle()
		if self.raised[index] then
			self.raised[index] = false
			self.slots[index].ZIndex = 1
		end
		self.flashes[index]:Cancel()
		paint(self, index)
	end
	stopPips(self)
end

ShopFloor.Pips = Pips

-- ── Career: a claim landing on a row ────────────────────────────────────────

--[[ The pop's decay: Feel.PunchTime on a quad out, the curve and length a
     UiMotion.Punch kick decays on, so a row's pop and a pip's pop are the same
     beat. A tween rather than a Punch because a pop here never overlaps a
     second one on the same element: nothing needs a frame loop for it. ]]
local POP_INFO = TweenInfo.new(FEEL.PunchTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

--[[
	How far from clear a banked row's wash starts. The pip flashes solid
	AccentBright, and a row cannot: its name is drawn on top of the wash, and
	TextPrimary on solid AccentBright is about 1.5:1 for the first frames of
	the one moment that name is the point. At 0.45 over the panel the wash
	blends to roughly (150, 106, 43), which keeps the name at 4:1 while the
	row still visibly lights.
]]
local WASH_FROM = 0.45

local Pop = {}
Pop.__index = Pop

export type Pop = typeof(setmetatable(
	{} :: {
		scale: UIScale,
		-- Made once and replayed: it always lands on 1.
		decay: Tween,
	},
	Pop
))

--[[ A pop for `target`, which must be anchored where it should grow from: a
     UIScale scales a GuiObject about its AnchorPoint, so a left-aligned label
     anchored on its left middle grows out of its own first letter. The tween
     goes in `trove` with the screen. ]]
function Pop.new(target: GuiObject, trove: any): Pop
	local popScale = Instance.new("UIScale")
	popScale.Parent = target
	return setmetatable({
		scale = popScale,
		decay = trove:add(TweenService:Create(popScale, POP_INFO, { Scale = 1 })),
	}, Pop) :: any
end

--[[ Up to ClaimPunch at once, then back to its own size. Nothing at all under
     Reduce Motion: a pop is movement and carries no information the flash and
     the cue beside it do not. ]]
function Pop.kick(self: Pop)
	if UiMotion.isReduced() then
		return
	end
	self.decay:Cancel()
	self.scale.Scale = SHOP_FX.ClaimPunch
	self.decay:Play()
end

-- Ends a pop and puts the element at its own size. For the screen closing.
function Pop.settle(self: Pop)
	self.decay:Cancel()
	if self.scale.Scale ~= 1 then
		self.scale.Scale = 1
	end
end

ShopFloor.Pop = Pop

local RowBank = {}
RowBank.__index = RowBank

export type RowBank = typeof(setmetatable(
	{} :: {
		wash: Frame,
		-- Made once and replayed, like a pip's flash: it always ends clear.
		flash: Tween,
		pop: Pop,
	},
	RowBank
))

--[[
	A claim's landing on `row`, a list row, with the pop on `lamp`: the part of
	the row that names what was bought, anchored where it should grow from (see
	Pop.new).

	The wash fills the row UNDER its contents (ZIndex 0, below siblings at the
	default 1, whatever order they were made in) and rests fully clear, so it
	is never one of the colours the row's owner redraws. The owner can repaint
	the row mid-flash and neither write lands on the other.
]]
function RowBank.new(row: GuiObject, lamp: GuiObject, trove: any): RowBank
	local wash = Widgets.frame(row, "Bank", COLOR.AccentBright, 1)
	wash.Size = UDim2.fromScale(1, 1)
	wash.ZIndex = 0
	Widgets.round(wash, SHAPE.Row)
	return setmetatable({
		wash = wash,
		flash = trove:add(TweenService:Create(wash, CLAIM_INFO, { BackgroundTransparency = 1 })),
		pop = Pop.new(lamp, trove),
	}, RowBank) :: any
end

--[[ The row was just claimed: UI.Pickup, the wash from AccentBright back to
     the row's resting look over ClaimFlash, and a ClaimPunch pop. Pips.bank's
     three beats. Under Reduce Motion the pop is skipped and the flash and the
     cue still play, exactly as they do for a pip. ]]
function RowBank.bank(self: RowBank)
	UiSound.play(AudioConfig.UI.Pickup)
	self.flash:Cancel()
	self.wash.BackgroundTransparency = WASH_FROM
	self.flash:Play()
	Pop.kick(self.pop)
end

-- Everything lands now: clear, unpopped. For the screen closing.
function RowBank.settle(self: RowBank)
	self.flash:Cancel()
	if self.wash.BackgroundTransparency ~= 1 then
		self.wash.BackgroundTransparency = 1
	end
	Pop.settle(self.pop)
end

ShopFloor.RowBank = RowBank

return ShopFloor
