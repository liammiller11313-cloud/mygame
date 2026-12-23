--!strict
--[[
	LensBlood — blood on the visor: what lands on it, runs down it, and is wiped off it.

	It draws and nothing else. OverlayController says when (a hit, a kill close by, a
	medkit) and owns the layer; GoreController uses the same drawing if that controller is
	missing. How much there is of it is GoreConfig.ScreenBlood's.

	── WHAT A SPLAT IS ─────────────────────────────────────────────────────────
	The same idea as on a wall (Effects/GoreShapes): a wet middle, lobes that break its
	outline, and drops thrown on ahead, the way it was going. Of circles here, because a
	Frame with round corners is a circle or a pill and never an oval; a thread of blood is
	the thinnest of pills with a drop at its end. Then what glass adds: a fainter rim round
	the middle, a dark heart where it is thickest and a wet light spot that stays at the top
	left whichever way the splat lies. No picture is needed for any of it.

	── IT STAYS OUT OF THE WAY ─────────────────────────────────────────────────
	Anything big sits on the rim of the screen on the side it came from, half outside it,
	and never in the middle third, over the hotbar or where a thumb's buttons are. The whole
	layer is under the HUD. A thread is a few pixels wide.

	── A FIXED NUMBER ──────────────────────────────────────────────────────────
	Every piece is made once, when the screen is, and used again: the oldest splat gives its
	place up. With nothing on the glass there is nothing to step.

	── WHERE BODIES STAY WHOLE ─────────────────────────────────────────────────
	GoreConfig.staysWhole: two or three small drops at the rim after a bad hit, gone in a
	second and a half, and none of the rest: no kill reaches the glass, nothing runs, and
	there are no veins. The red edge of somebody nearly dead is OverlayController's and stays.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Device = require(Shared.Util.Device)
local GoreConfig = require(Shared.Config.GoreConfig)

local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)

local LENS = GoreConfig.ScreenBlood
local WHOLE = GoreConfig.staysWhole()
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local LensBlood = {}

-- What each oval of a splat is, back to front.
local RIM, FLESH, HEART, SHINE = 1, 2, 3, 4

type Oval = {
	frame: Frame,
	part: number,
	clear: number, -- how see-through it is when it is fresh
}

type Splat = {
	holder: Frame,
	pop: UIScale,
	ovals: { Oval },
	live: boolean,
	age: number,
	life: number,
	fresh: Color3,
	at: Vector2, -- the middle of it, in shares of the screen
	push: Vector2, -- and where it came from, in pixels, while it is landing
	threads: number, -- how many are still to run out of it, and when the next does
	nextThread: number,
	size: number,
	wiped: number, -- seconds since the hand went over it, or below 0
	painted: number,
}

type Thread = {
	line: Frame,
	fall: UIGradient,
	bead: Frame,
	live: boolean,
	age: number,
	at: Vector2, -- pixels
	long: number,
	wide: number,
	life: number,
	fresh: Color3,
	wiped: number,
	painted: number,
}

type Vein = { frame: Frame, from: number }

local slots = LENS.Slots.Mobile
local layer: Frame? = nil
local splats: { Splat } = {}
local threads: { Thread } = {}
local veins: { Vein } = {}
local veinLayer: Frame? = nil
local splatCursor, threadCursor = 0, 0
local live = false
local share = 1
local random = Random.new()

-- The wipe: how far across the hand is, in seconds since it started.
local wiping = -1
local wipeFrom = 1

-- The jolt of the whole layer when something lands on it.
local jolt = Vector2.zero
local joltShown = Vector2.zero

local veinShown = 0
local veinPainted = -1

-- ── made once ───────────────────────────────────────────────────────────────

local function oval(parent: Instance, zIndex: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function newSplat(parent: Instance, index: number): Splat
	local holder = Instance.new("Frame")
	holder.Name = "Splat" .. index
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Visible = false
	holder.ZIndex = 2
	local pop = Instance.new("UIScale")
	pop.Parent = holder

	local ovals: { Oval } = {}
	local function add(count: number, part: number, clear: number)
		for _ = 1, count do
			table.insert(ovals, { frame = oval(holder, part), part = part, clear = clear })
		end
	end
	local shape = slots.Shape
	add(shape.Rims, RIM, 0.66)
	add(shape.Core + shape.Lobes + shape.Spikes * 2 + shape.Drops, FLESH, 0.1)
	add(2, HEART, 0.72)
	add(1, SHINE, 0.55)
	holder.Parent = parent
	return {
		holder = holder,
		pop = pop,
		ovals = ovals,
		live = false,
		age = 0,
		life = 1,
		fresh = BLACK,
		at = Vector2.zero,
		push = Vector2.zero,
		threads = 0,
		nextThread = 0,
		size = 0,
		wiped = -1,
		painted = -1,
	}
end

local function newThread(parent: Instance, index: number): Thread
	local line = Instance.new("Frame")
	line.Name = "Thread" .. index
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.BackgroundTransparency = 0.14
	line.BorderSizePixel = 0
	line.Visible = false
	line.ZIndex = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = line
	-- It empties from the top: what is left of a thread is its lower end.
	local fall = Instance.new("UIGradient")
	fall.Rotation = 90
	fall.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.75),
		NumberSequenceKeypoint.new(0.45, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	fall.Parent = line
	line.Parent = parent
	local bead = oval(parent, 1)
	bead.Name = "Bead" .. index
	bead.Visible = false
	return {
		line = line,
		fall = fall,
		bead = bead,
		live = false,
		age = 0,
		at = Vector2.zero,
		long = 0,
		wide = 0,
		life = 1,
		fresh = BLACK,
		wiped = -1,
		painted = -1,
	}
end

--[[ The veins: thin lines that bend as they go, out of the corners and along the edges,
     with a branch or two. Drawn from the same numbers every time, so they are the player's
     own and not new ones at each hit. A vein's `from` is how hurt they have to be, 0 to 1,
     before that much of it shows. Each corner is a square, so that one is as long upright
     as it is lying down. ]]
local function growVeins(parent: Frame)
	local rng = Random.new(41)
	for corner = 1, 4 do
		local side = if corner % 2 == 1 then 0 else 1
		local down = if corner <= 2 then 0 else 1
		local square = Instance.new("Frame")
		square.Name = "Corner" .. corner
		square.AnchorPoint = Vector2.new(side, down)
		square.Position = UDim2.fromScale(side, down)
		square.SizeConstraint = Enum.SizeConstraint.RelativeYY
		square.Size = UDim2.fromScale(0.62, 0.62)
		square.BackgroundTransparency = 1
		square.BorderSizePixel = 0
		square.Parent = parent

		local inX, inY = if side == 0 then 1 else -1, if down == 0 then 1 else -1
		local function piece(at: Vector2, way: number, long: number, wide: number, from: number): Vector2
			local to = at + Vector2.new(math.cos(way) * inX, math.sin(way) * inY) * long
			local frame = oval(square, 1)
			frame.BackgroundColor3 = LENS.VeinColor
			local middle = (at + to) / 2
			frame.Position = UDim2.fromScale(middle.X, middle.Y)
			frame.Size = UDim2.fromScale(long + wide, wide)
			frame.Rotation = math.deg(way) * inX * inY
			frame.Visible = false
			table.insert(veins, { frame = frame, from = from })
			return to
		end
		for which = 1, slots.Veins do
			-- By turns off the one edge and off the other, and more along it than inward.
			local flat = which % 2 == 1
			local off = 0.08 + 0.62 * (which - 1) / slots.Veins
			local at = Vector2.new(side, down)
				+ (if flat then Vector2.new(off * inX, 0) else Vector2.new(0, off * inY))
			local way = if flat then rng:NextNumber(0.5, 1) else rng:NextNumber(0.55, 1.05)
			local long, wide = rng:NextNumber(0.06, 0.08), 0.0135
			for step = 1, slots.VeinLong do
				local from = (step - 1) / slots.VeinLong
				at = piece(at, way, long, wide, from)
				if step == 2 or step == 4 then
					local aside = rng:NextNumber(0.55, 0.95) * (if step == 2 then 1 else -1)
					piece(at, way + aside, long * 0.8, wide * 0.55, from + 0.15)
				end
				way = math.clamp(way + rng:NextNumber(-0.75, 0.75), 0, 1.55)
				long *= 0.9
				wide *= 0.82
			end
		end
	end
end

--[[ Makes every piece this device may have, in `parent`: a layer that fills the screen,
     under everything the player has to read. ]]
function LensBlood.build(parent: Instance)
	slots = if WHOLE then LENS.Whole.Slots else LENS.Slots[Device.get()] or LENS.Slots.Mobile

	local holder = Instance.new("Frame")
	holder.Name = "LensBlood"
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = parent
	layer = holder

	local veiny = Instance.new("Frame")
	veiny.Name = "Veins"
	veiny.BackgroundTransparency = 1
	veiny.BorderSizePixel = 0
	veiny.Size = UDim2.fromScale(1, 1)
	veiny.Visible = false
	veiny.Parent = holder
	veinLayer = veiny

	table.clear(splats)
	table.clear(threads)
	table.clear(veins)
	growVeins(veiny)
	for index = 1, slots.Threads do
		threads[index] = newThread(holder, index)
	end
	for index = 1, slots.Splats do
		splats[index] = newSplat(holder, index)
	end
	splatCursor, threadCursor = 0, 0
	live = false
end

-- ── what lands ──────────────────────────────────────────────────────────────

local function between(range: { number }): number
	return random:NextNumber(range[1], range[2])
end

local function screenSize(): Vector2
	local holder = layer
	local size = if holder then holder.AbsoluteSize else Vector2.zero
	return if size.X > 1 then size else Vector2.new(1280, 720)
end

--[[ Lays out one splat's ovals for a size, all in the splat's own frame with X the way it
     was going. The order is newSplat's. ]]
local function shapeSplat(splat: Splat, size: number, power: number, turn: number, fresh: Color3)
	local shape = slots.Shape
	local ovals = splat.ovals
	local at = 0
	local function put(x: number, y: number, w: number, h: number, spin: number)
		at += 1
		local frame = ovals[at].frame
		frame.Position = UDim2.new(0.5, x * size, 0.5, y * size)
		frame.Size = UDim2.fromOffset(math.max(w * size, 2), math.max(h * size, 2))
		frame.Rotation = math.deg(spin)
	end

	-- The middle: a few big circles that do not quite cover each other.
	local core: { { number } } = {}
	for index = 1, shape.Core do
		local wide = random:NextNumber(0.3, 0.42) * (if index == 1 then 1.12 else 0.85)
		local along = if index == 1 then 0 else random:NextNumber(0.08, 0.17) * (if index == 2 then 1 else -1)
		core[index] = { along * (1 + power), random:NextNumber(-0.09, 0.09), wide }
	end
	for index = 1, shape.Rims do
		local under = core[index]
		put(under[1], under[2], under[3] * 1.2, under[3] * 1.2, 0)
	end
	for _, round in core do
		put(round[1], round[2], round[3], round[3], 0)
	end
	-- Small ones all round it, which is what tears the outline.
	local start = random:NextNumber(0, math.pi * 2)
	for index = 1, shape.Lobes do
		local angle = start + index / shape.Lobes * math.pi * 2 + random:NextNumber(-0.5, 0.5)
		local far = random:NextNumber(0.17, 0.27)
		local wide = random:NextNumber(0.09, 0.2)
		put(math.cos(angle) * far * (1.1 + 0.4 * power), math.sin(angle) * far, wide * 1.15, wide, angle)
	end
	-- Threads thrown out of the edge, each with its drop, and more of them the way it went.
	for index = 1, shape.Spikes do
		local ahead = index <= math.ceil(shape.Spikes * 0.65)
		local angle = if ahead then random:NextNumber(-0.85, 0.85) else math.pi + random:NextNumber(-1.3, 1.3)
		local long = random:NextNumber(0.14, 0.34) * (if ahead then 1 + 0.7 * power else 0.7)
		local thin = random:NextNumber(0.014, 0.034)
		local x, y = math.cos(angle), math.sin(angle)
		put(x * (0.16 + long / 2), y * (0.16 + long / 2), long, thin, angle)
		local bead = thin * random:NextNumber(1.7, 2.6)
		put(x * (0.16 + long), y * (0.16 + long), bead * 1.35, bead, angle)
	end
	-- And drops further on, smaller the further.
	for index = 1, shape.Drops do
		local angle = random:NextNumber(-0.75, 0.75) + (if index % 4 == 0 then math.pi else 0)
		local far = 0.36 + random:NextNumber(0.03, 0.1) * index * (0.7 + power)
		local wide = random:NextNumber(0.018, 0.062) * (1 - 0.04 * index)
		put(math.cos(angle) * far, math.sin(angle) * far, wide * (1.1 + 0.9 * power), wide, angle)
	end
	local main = core[1]
	-- Two, one in the other, so that it gets darker by steps and is no hard disc.
	put(main[1] + main[3] * 0.05, main[2] + main[3] * 0.05, main[3] * 0.8, main[3] * 0.74, 0)
	put(main[1] + main[3] * 0.12, main[2] + main[3] * 0.09, main[3] * 0.5, main[3] * 0.44, 0.6)
	-- The light spot, up and to the left on the screen whichever way the splat is turned.
	local lit = CFrame.Angles(0, 0, -turn) * Vector3.new(-main[3] * 0.24, -main[3] * 0.3, 0)
	put(main[1] + lit.X, main[2] + lit.Y, 0.075, 0.02, -turn - 0.6)

	splat.holder.Rotation = math.deg(turn)
	splat.fresh = fresh
	for index, piece in ovals do
		-- A small one is a drop: it has no room for a heart, or for more than its first spikes.
		piece.frame.Visible = index <= at and (size > 34 or piece.part == FLESH)
	end
end

--[[ How dry, and how nearly gone. In steps and not every frame: a splat is painted a dozen
     times in its life. ]]
local function paint(splat: Splat, gone: number)
	local dry = math.clamp(splat.age / splat.life, 0, 1)
	local step = math.floor(dry * 12) + math.floor(gone * 24) * 100
	if step == splat.painted then
		return
	end
	splat.painted = step
	local body = splat.fresh:Lerp(BLACK, 0.5 * dry)
	for _, piece in splat.ovals do
		local color, clear = body, piece.clear
		if piece.part == HEART then
			color = body:Lerp(BLACK, 0.45)
		elseif piece.part == SHINE then
			-- It stops shining as it dries.
			color = splat.fresh:Lerp(WHITE, 0.55)
			clear += (1 - clear) * math.min(dry * 1.6, 1)
		end
		piece.frame.BackgroundColor3 = color
		piece.frame.BackgroundTransparency = clear + (1 - clear) * gone
	end
end

local function put(
	at: Vector2,
	size: number,
	way: Vector2,
	power: number,
	fresh: Color3,
	runs: number,
	life: number
)
	local count = math.max(math.floor(#splats * share + 0.5), 1)
	if not layer or #splats == 0 then
		return
	end
	splatCursor = splatCursor % count + 1
	local splat = splats[splatCursor]
	shapeSplat(splat, size, power, math.atan2(way.Y, way.X), fresh)
	splat.at = at
	splat.size = size
	splat.age = 0
	splat.life = life
	splat.wiped = -1
	splat.painted = -1
	splat.threads = if UiMotion.isReduced() then 0 else runs
	splat.nextThread = random:NextNumber(0.25, 0.7)
	splat.push = if UiMotion.isReduced() then Vector2.zero else way * -size * 0.45
	splat.pop.Scale = 1
	splat.holder.Position = UDim2.fromScale(at.X, at.Y)
	splat.holder.Visible = true
	splat.live = true
	live = true
	paint(splat, 0)
end

--[[
	A place on the rim of the screen for something that came from `side` (a unit vector on
	the screen, X right and Y down), `along` it by -1 to 1. Shares of the screen.

	The lower quarter is left alone, where the health, the hotbar and the ammo are, and on a
	thumb's screen everything beside the buttons but the very edge.
]]
local function rimSpot(side: Vector2, along: number): Vector2
	local handheld = Device.isHandheld()
	if math.abs(side.X) >= math.abs(side.Y) * 0.9 then
		local x = if side.X < 0 then random:NextNumber(0, 0.06) else 1 - random:NextNumber(0, 0.06)
		if handheld then
			x = if side.X < 0 then random:NextNumber(-0.01, 0.03) else 1 - random:NextNumber(-0.01, 0.03)
		end
		return Vector2.new(x, math.clamp(0.4 + side.Y * 0.2 + along * 0.27, 0.06, 0.7))
	elseif side.Y < 0 then
		return Vector2.new(
			math.clamp(0.5 + side.X * 0.3 + along * 0.4, 0.08, 0.92),
			random:NextNumber(-0.02, 0.03)
		)
	end
	-- From behind, or below: low on both sides, since the bottom of the screen is taken.
	local left = along < 0
	return Vector2.new(
		if left then random:NextNumber(-0.01, 0.05) else 1 - random:NextNumber(-0.01, 0.05),
		0.5 + math.abs(along) * 0.2
	)
end

local function unitOf(side: Vector2?): Vector2
	if side and side.Magnitude > 0.05 then
		return side / side.Magnitude
	end
	-- Nobody says where from: either side.
	return Vector2.new(if random:NextNumber() < 0.5 then -1 else 1, random:NextNumber(-0.3, 0.3)).Unit
end

local function kick(side: Vector2, pixels: number)
	if not UiMotion.isReduced() then
		jolt = side * -pixels * ScaleLayer.getFactor()
	end
end

--[[ The player was hit from `side`. `count` splats there, the first the biggest, and a few
     loose drops further in. ]]
function LensBlood.hit(side: Vector2?, count: number, fresh: Color3)
	if not layer or share <= 0 then
		return
	end
	local from = unitOf(side)
	local factor = ScaleLayer.getFactor()
	if WHOLE then
		local little = LENS.Whole
		for index = 1, random:NextInteger(little.Drops[1], little.Drops[2]) do
			local at = rimSpot(from, (index - 2) * 0.55 + random:NextNumber(-0.2, 0.2))
			put(
				at,
				between(little.Size) * factor,
				(Vector2.new(0.5, 0.45) - at).Unit,
				0.1,
				fresh,
				0,
				little.Life
			)
		end
		return
	end
	local many = math.max(math.ceil(count * slots.Share * share), 1)
	for index = 1, many do
		local along = if index == 1
			then random:NextNumber(-0.35, 0.35)
			else random:NextNumber(0.35, 1) * (if index % 2 == 0 then 1 else -1)
		local at = rimSpot(from, along)
		local size = between(if index == 1 then LENS.Big else LENS.Middle) * factor * slots.Size
		-- Into the screen, off the edge it came over.
		local inward = (Vector2.new(0.5, 0.45) - at).Unit
		put(at, size, inward, 0.35, fresh, if index == 1 then 3 else 1, LENS.Life)
	end
	kick(from, LENS.Jolt)
end

--[[ A kill close enough to wear: `count` splats in a fan across the side it was thrown to,
     smaller and longer toward its far end. ]]
function LensBlood.fan(side: Vector2?, count: number, fresh: Color3)
	if not layer or share <= 0 or WHOLE then
		return
	end
	local from = unitOf(side)
	local factor = ScaleLayer.getFactor()
	local many = math.max(math.ceil(count * slots.Share * share), 1)
	local first = if random:NextNumber() < 0.5 then -1 else 1
	for index = 1, many do
		local far = if many > 1 then (index - 1) / (many - 1) else 0
		local at = rimSpot(from, first * (-0.75 + 1.5 * far))
		local size = (LENS.Big[2] * (1 - 0.55 * far)) * random:NextNumber(0.85, 1.1) * factor * slots.Size
		-- Along the arc it was thrown in, and a little inward.
		local across = Vector2.new(-from.Y, from.X) * first
		local way = (across * 0.8 - from * 0.6).Unit
		put(at, size, way, 0.9, fresh, if index <= 2 then 2 else 0, LENS.KillLife)
	end
	kick(from, LENS.Jolt * 0.6)
end

--[[ Somebody used a medkit, or pills: a hand goes over the glass. ]]
function LensBlood.wipe()
	if live and wiping < 0 then
		wiping = 0
		wipeFrom = if random:NextNumber() < 0.5 then -1 else 1
	end
end

-- All of it gone, now: a new round, a new body, or GORE turned off.
function LensBlood.clear()
	for _, splat in splats do
		splat.live = false
		splat.holder.Visible = false
	end
	for _, thread in threads do
		thread.live = false
		thread.line.Visible = false
		thread.bead.Visible = false
	end
	live = false
	wiping = -1
end

-- How much of it this player wants: 1 is all, LOW is less, and 0 is none, with no veins.
function LensBlood.setShare(value: number)
	share = math.clamp(value, 0, 1)
	if share <= 0 then
		LensBlood.clear()
	end
end

-- ── every frame ─────────────────────────────────────────────────────────────

local function startThread(splat: Splat, screen: Vector2)
	if #threads == 0 then
		return
	end
	threadCursor = threadCursor % #threads + 1
	local thread = threads[threadCursor]
	local factor = ScaleLayer.getFactor()
	local x = splat.at.X * screen.X + random:NextNumber(-0.26, 0.26) * splat.size
	-- One that would start outside the glass starts at its edge.
	x = math.clamp(x, 6 * factor, screen.X - 6 * factor)
	local y = splat.at.Y * screen.Y + splat.size * random:NextNumber(0.06, 0.16)
	local floor = screen.Y * LENS.ThreadFloor
	thread.at = Vector2.new(x, y)
	thread.long = math.min(between(LENS.ThreadLong) * factor, floor - y)
	thread.wide = math.max(between(LENS.ThreadWide) * factor, 2)
	thread.age = 0
	thread.life = math.max(splat.life - splat.age, 1.5)
	thread.fresh = splat.fresh
	thread.wiped = -1
	thread.painted = -1
	thread.live = thread.long > 12 * factor
	thread.line.Visible = thread.live
	thread.bead.Visible = thread.live
end

--[[ Down it goes, quick at first and slower as it runs out of blood, and thinner all the
     while. ]]
local function stepThread(thread: Thread, dt: number)
	thread.age += dt
	local gone = math.clamp((thread.age / thread.life - LENS.FadeFrom) / (1 - LENS.FadeFrom), 0, 1)
	if thread.wiped >= 0 then
		thread.wiped += dt
		gone = math.max(gone, thread.wiped / LENS.WipeFade)
	end
	if gone >= 1 then
		thread.live = false
		thread.line.Visible = false
		thread.bead.Visible = false
		return
	end
	local run = 1 - (1 - math.clamp(thread.age / LENS.ThreadTime, 0, 1)) ^ 2.4
	local long = thread.long * run
	local wide = math.max(thread.wide * (1 - 0.5 * run), 1.5)
	if run < 1 or thread.painted < 0 then
		thread.line.Position = UDim2.fromOffset(thread.at.X, thread.at.Y)
		thread.line.Size = UDim2.fromOffset(wide, math.max(long, wide))
		thread.bead.Position = UDim2.fromOffset(thread.at.X, thread.at.Y + long)
		thread.bead.Size = UDim2.fromOffset(wide * 1.7, wide * 2.6)
	end
	local dry = math.clamp(thread.age / thread.life, 0, 1)
	local step = math.floor(dry * 12) + math.floor(gone * 24) * 100
	if step ~= thread.painted then
		thread.painted = step
		local color = thread.fresh:Lerp(BLACK, 0.12 + 0.45 * dry)
		thread.line.BackgroundColor3 = color
		thread.bead.BackgroundColor3 = color
		thread.line.BackgroundTransparency = 0.14 + 0.86 * gone
		thread.bead.BackgroundTransparency = 0.1 + 0.9 * gone
	end
end

local function stepSplat(splat: Splat, dt: number, screen: Vector2, still: boolean)
	splat.age += dt
	local gone = math.clamp((splat.age / splat.life - LENS.FadeFrom) / (1 - LENS.FadeFrom), 0, 1)
	local offset = Vector2.zero
	if splat.wiped >= 0 then
		splat.wiped += dt
		local smear = math.min(splat.wiped / LENS.WipeFade, 1)
		gone = math.max(gone, smear)
		if not still then
			offset = Vector2.new(wipeFrom * smear * splat.size * 0.8, 0)
		end
	end
	if gone >= 1 then
		splat.live = false
		splat.holder.Visible = false
		return
	end
	local landing = splat.age < LENS.Land
	if landing and not still then
		-- Flat against the glass: small and off to its side, a little too big, and then right.
		local t = splat.age / LENS.Land
		local eased = 1 - (1 - t) ^ 3
		splat.pop.Scale = 0.45 + 0.55 * eased + 0.16 * math.sin(t * math.pi)
		offset += splat.push * (1 - eased)
	elseif splat.pop.Scale ~= 1 then
		splat.pop.Scale = 1
	end
	if landing or splat.wiped >= 0 then
		splat.holder.Position = UDim2.new(splat.at.X, offset.X, splat.at.Y, offset.Y)
	end
	if splat.threads > 0 and splat.wiped < 0 and splat.age > splat.nextThread then
		splat.threads -= 1
		splat.nextThread = splat.age + random:NextNumber(0.2, 0.8)
		startThread(splat, screen)
	end
	paint(splat, gone)
end

local function stepWipe(dt: number, screen: Vector2)
	wiping += dt
	local across = math.min(wiping / LENS.WipeTime, 1) * 1.1
	local front = if wipeFrom > 0 then across else 1 - across
	local function under(x: number): boolean
		return if wipeFrom > 0 then x <= front else x >= front
	end
	for _, splat in splats do
		if splat.live and splat.wiped < 0 and under(splat.at.X) then
			splat.wiped = 0
		end
	end
	for _, thread in threads do
		if thread.live and thread.wiped < 0 and under(thread.at.X / screen.X) then
			thread.wiped = 0
		end
	end
	if wiping >= LENS.WipeTime then
		wiping = -1
	end
end

--[[ The veins: how far in they have crept is `hurt`, 0 to 1, and `beat` is the heart's, the
     same one the red edge has. ]]
local function stepVeins(dt: number, hurt: number, beat: number)
	local holder = veinLayer
	if not holder then
		return
	end
	local target = if share > 0 then math.clamp(hurt, 0, 1) else 0
	veinShown += (target - veinShown) * math.min(dt * 2.2, 1)
	if veinShown < 0.02 and target <= 0 then
		if holder.Visible then
			holder.Visible = false
			veinShown = 0
			veinPainted = -1
		end
		return
	end
	holder.Visible = true
	local step = math.floor(veinShown * 40) * 100 + math.floor(beat * 8)
	if step == veinPainted then
		return
	end
	veinPainted = step
	for _, vein in veins do
		local inside = math.clamp((veinShown * 1.35 - vein.from) * 3, 0, 1)
		vein.frame.Visible = inside > 0
		if inside > 0 then
			vein.frame.BackgroundTransparency = 1 - inside * LENS.VeinStrength * (0.62 + 0.38 * beat)
		end
	end
end

--[[ `hurt` is how near to dead the player is, 0 to 1, and `beat` where their heart is in
     its beat, 0 to 1. ]]
function LensBlood.step(dt: number, hurt: number, beat: number)
	local holder = layer
	if not holder then
		return
	end
	stepVeins(dt, hurt, beat)
	if jolt ~= Vector2.zero or joltShown ~= Vector2.zero then
		jolt = if jolt.Magnitude < 0.4 then Vector2.zero else jolt * math.exp(-dt * 13)
		joltShown = jolt
		holder.Position = UDim2.fromOffset(jolt.X, jolt.Y)
	end
	if not live then
		return
	end
	local screen = screenSize()
	local still = UiMotion.isReduced()
	if wiping >= 0 then
		stepWipe(dt, screen)
	end
	local any = false
	for _, splat in splats do
		if splat.live then
			stepSplat(splat, dt, screen, still)
			any = any or splat.live
		end
	end
	for _, thread in threads do
		if thread.live then
			stepThread(thread, dt)
			any = any or thread.live
		end
	end
	live = any
	if not any then
		wiping = -1
	end
end

-- What is on the glass, and how many pieces there will ever be, for a test.
function LensBlood.counts(): { splats: number, threads: number, pieces: number }
	local lying, running = 0, 0
	for _, splat in splats do
		lying += if splat.live then 1 else 0
	end
	for _, thread in threads do
		running += if thread.live then 1 else 0
	end
	return {
		splats = lying,
		threads = running,
		pieces = #splats * (if splats[1] then #splats[1].ovals else 0) + #threads * 2 + #veins,
	}
end

return LensBlood
