--!strict
--[[
	BossBreak — the pieces a boss bar breaks into.

	A Tank is the one enemy in this game that four people take apart together,
	and the bar over it is the one thing all four are watching while they do. So
	the bar is allowed to BREAK. Each quarter of the health that goes cracks it
	at the notch the fill has just passed, and the kill shatters it into slices
	that fly up off the strip it hung in. It happens on the element the player
	was already looking at, so nobody has to look anywhere new to see it.

	── WHAT THIS IS, AND WHAT IT IS NOT ────────────────────────────────────────
	A pool and a little physics, nothing else. BossBarController decides WHEN
	the bar cracks and when it breaks. It owns the bar and steps this from the
	one frame loop it already has. This module owns no RenderStepped, reads no
	remote and never touches the bar. Its only Instances are its own ScreenGui
	and the shards inside it, all made once by build(), so a kill on a phone
	costs no Instance.new on the frame it lands.

	── ITS OWN LAYER ───────────────────────────────────────────────────────────
	FL_BossBreak has the bar's DisplayOrder (Hud) and is created after the bar,
	so the shards draw over the bar they came out of and under the wave poster
	(Hud + 1). It is a separate ScreenGui on purpose. After a kill the bar hides
	when its hold ends, or snaps straight onto a second Tank, and the shards have
	to keep flying through either.

	── WHERE A SHARD IS ALLOWED TO BE ──────────────────────────────────────────
	Coordinates are reference pixels inside a ScaleLayer, with x measured from
	the CENTRE of the screen, the line the bar hangs from. The caller therefore
	never needs to know how wide the screen is.

	Every shard is culled once it falls ShardFloor below the bar it left, and it
	fades out over the last FLOOR_FADE pixels above that line rather than
	vanishing on it. That floor keeps the effect in the top strip on a phone,
	where sixty pixels further down is already the middle of the screen. The
	test uses half the shard's diagonal, because a spinning slice reaches that
	far below its own centre.

	── LIMITS ──────────────────────────────────────────────────────────────────
	ShardPool (26) is the ceiling on shard Frames that exist at all: an enrage
	crack and a kill landing together, and not one more. A burst that finds the
	pool busy takes the OLDEST shard, which by then is most of the way through
	its fade.

	Under REDUCE MOTION nothing is thrown, and anything already in the air is
	cleared on the next step. The crack and the kill are still told, by the
	notch's flash, the sound and the bar's own fade. Those belong to
	BossBarController.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local BREAK = UITheme.BossBreak
local COLOR = UITheme.Color

--[[ A crack's chips: small, quick, mostly up. They leave the notch anywhere
     along its height, CRACK_SCATTER either side of the middle. A line through
     the bar breaks along the line; chips that all leave one point read as a
     spark rather than a crack. ]]
local CRACK_WIDTH = 6
local CRACK_HEIGHT = 4
local CRACK_DRIFT = 90 -- px/s, either way
local CRACK_RISE_MIN = 40 -- px/s, upward
local CRACK_RISE_MAX = 140
local CRACK_SCATTER = 4

--[[ The kill's slices are thrown outward from the middle of the bar, each
     KILL_SPREAD px/s harder than the slice inside it, with KILL_JITTER of
     noise. Without the noise the bar opens like a fan; with it, it breaks. ]]
local KILL_SPREAD = 18
local KILL_JITTER = 30
local KILL_RISE_MIN = 120
local KILL_RISE_MAX = 200

--[[ How round a piece is. The bar has no hard corner to break into, and a corner is
     also what makes the engine smooth the edges of a frame that is turned. ]]
local CORNER = 3

-- Degrees a second, either way.
local SPIN_MIN = 180
local SPIN_MAX = 540

-- The stretch above the floor over which a shard fades out.
local FLOOR_FADE = 20

type Shard = {
	frame: Frame,
	alive: boolean,
	x: number,
	y: number,
	vx: number,
	vy: number,
	rotation: number,
	spin: number,
	age: number,
	-- The y it is culled at: ShardFloor under the bottom of the bar it left.
	floor: number,
	-- Half its diagonal. However it is turned, no corner is further than this from its centre.
	reach: number,
	from: Color3,
	to: Color3,
	-- A kill's slice cools from `from` to `to` as it flies. A crack's chip keeps its colour.
	cools: boolean,
}

local BossBreak = {}

local random = Random.new()
local shards: { Shard } = {}
local cursor = 0
local live = 0

-- ── the pool ────────────────────────────────────────────────────────────────

local function retire(shard: Shard)
	shard.alive = false
	shard.frame.Visible = false
	live -= 1
end

--[[ The next shard round the ring. If it is still flying, this is the oldest
     shard in the air, and it is taken over rather than left to finish. ]]
local function claim(): Shard
	cursor = cursor % #shards + 1
	local shard = shards[cursor]
	if not shard.alive then
		live += 1
	end
	shard.alive = true
	return shard
end

local function spin(): number
	local speed = random:NextNumber(SPIN_MIN, SPIN_MAX)
	return if random:NextNumber() < 0.5 then -speed else speed
end

--[[ Draws a shard that has just been given its flight. This is the only
     place its size is written, so the per-frame step touches only what
     moves. ]]
local function show(shard: Shard, width: number, height: number)
	shard.age = 0
	shard.reach = math.sqrt(width * width + height * height) / 2
	local frame = shard.frame
	frame.Size = UDim2.fromOffset(width, height)
	frame.Position = UDim2.new(0.5, shard.x, 0, shard.y)
	frame.Rotation = shard.rotation
	frame.BackgroundColor3 = shard.from
	frame.BackgroundTransparency = 0
	frame.Visible = true
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ Builds the layer and the whole pool, hidden, inside `parent` (the player's
     PlayerGui). Returns the ScreenGui so the owner can put it in its Trove. ]]
function BossBreak.build(parent: Instance): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_BossBreak"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local layer = ScaleLayer.new(gui, "Scaled")
	table.clear(shards)
	cursor = 0
	live = 0
	for index = 1, BREAK.ShardPool do
		local frame = Instance.new("Frame")
		frame.Name = "Shard"
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BackgroundColor3 = COLOR.TextPrimary
		frame.BorderSizePixel = 0
		frame.Visible = false
		Widgets.round(frame, CORNER)
		frame.Parent = layer
		shards[index] = {
			frame = frame,
			alive = false,
			x = 0,
			y = 0,
			vx = 0,
			vy = 0,
			rotation = 0,
			spin = 0,
			age = 0,
			floor = 0,
			reach = 0,
			from = COLOR.TextPrimary,
			to = COLOR.TextPrimary,
			cools = false,
		}
	end

	gui.Parent = parent
	return gui
end

--[[
	A crack: `count` chips out of the point (x, y), in turn through `colors`.

	x is measured from the centre of the screen and y from its top, both in
	reference pixels. `floor` is the y the chips are culled at. Leave it out and
	it is ShardFloor under `y`; the bar passes its own bottom edge plus
	ShardFloor, so a chip never falls further than that below the bar.

	`colors` is read on this call and not kept, so the caller may reuse one
	table for every crack.
]]
function BossBreak.burst(x: number, y: number, count: number, colors: { Color3 }, floor: number?)
	if UiMotion.isReduced() or #shards == 0 or #colors == 0 then
		return
	end
	local bottom = floor or y + BREAK.ShardFloor
	for index = 1, math.min(math.floor(count), #shards) do
		local shard = claim()
		local color = colors[(index - 1) % #colors + 1]
		shard.x = x
		shard.y = y + random:NextNumber(-CRACK_SCATTER, CRACK_SCATTER)
		shard.vx = random:NextNumber(-CRACK_DRIFT, CRACK_DRIFT)
		shard.vy = -random:NextNumber(CRACK_RISE_MIN, CRACK_RISE_MAX)
		shard.rotation = random:NextNumber(0, 360)
		shard.spin = spin()
		shard.floor = bottom
		shard.from = color
		shard.to = color
		shard.cools = false
		show(shard, CRACK_WIDTH, CRACK_HEIGHT)
	end
end

--[[
	The kill: the rectangle (left, top, width, height) breaks into `count` equal
	slices across its width. Each slice starts exactly over its own part of the
	bar, so on its first frame the bar is all there, cracked. Each one cools from
	`fromColor` to `toColor` as it flies. The coordinates are the same as
	burst's: left from the centre of the screen, top from its top.
]]
function BossBreak.shatter(
	left: number,
	top: number,
	width: number,
	height: number,
	fromColor: Color3,
	toColor: Color3,
	count: number
)
	if UiMotion.isReduced() or #shards == 0 or count < 1 or width <= 0 then
		return
	end
	local pieces = math.min(math.floor(count), #shards)
	local slice = width / pieces
	local middle = (pieces + 1) / 2
	local bottom = top + height + BREAK.ShardFloor
	for index = 1, pieces do
		local shard = claim()
		shard.x = left + (index - 0.5) * slice
		shard.y = top + height / 2
		shard.vx = (index - middle) * KILL_SPREAD + random:NextNumber(-KILL_JITTER, KILL_JITTER)
		shard.vy = -random:NextNumber(KILL_RISE_MIN, KILL_RISE_MAX)
		shard.rotation = 0
		shard.spin = spin()
		shard.floor = bottom
		shard.from = fromColor
		shard.to = toColor
		shard.cools = true
		show(shard, slice, height)
	end
end

--[[ One step of flight for everything in the air. It returns at once when
     nothing is flying, so a round with no Tank costs one comparison a frame. ]]
function BossBreak.step(dt: number)
	if live <= 0 then
		return
	end
	if UiMotion.isReduced() then
		BossBreak.clear()
		return
	end
	local fadeFrom = BREAK.ShardLife - BREAK.ShardFade
	for _, shard in shards do
		if not shard.alive then
			continue
		end
		shard.age += dt
		shard.vy += BREAK.ShardGravity * dt
		shard.x += shard.vx * dt
		shard.y += shard.vy * dt
		local depth = shard.y + shard.reach
		if shard.age >= BREAK.ShardLife or depth >= shard.floor then
			retire(shard)
			continue
		end
		shard.rotation += shard.spin * dt

		--[[ Whichever is further gone: the end of its life, or the floor coming
		     up underneath it. ]]
		local fade = math.max(
			UiMotion.alpha(shard.age - fadeFrom, BREAK.ShardFade),
			UiMotion.alpha(depth - (shard.floor - FLOOR_FADE), FLOOR_FADE)
		)

		local frame = shard.frame
		frame.Position = UDim2.new(0.5, shard.x, 0, shard.y)
		frame.Rotation = shard.rotation
		frame.BackgroundTransparency = fade
		if shard.cools then
			frame.BackgroundColor3 =
				shard.from:Lerp(shard.to, UiMotion.ease.outQuad(shard.age / BREAK.ShardLife))
		end
	end
end

--[[ Every shard out of the air at once. For the end of a round, and for Reduce
     Motion being switched on mid-flight. ]]
function BossBreak.clear()
	for _, shard in shards do
		if shard.alive then
			retire(shard)
		end
	end
	live = 0
end

return BossBreak
