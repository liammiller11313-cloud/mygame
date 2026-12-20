--!strict
--[[
	FilmGrain — scratches and dust on the picture, for the cold open's menu and
	for the map vote.

		local grain = FilmGrain.new(layer, { zIndex = 1 })  -- built once, all hidden
		grain:setActive(true)                               -- while its screen is up
		grain:step(dt)                                      -- from its owner's loop
		grain:reseed()                                      -- a clean frame, on a reopen

	── "A BALANCE" ─────────────────────────────────────────────────────────────
	The user asked for scratches that are clearly there on a desktop and on a
	phone, and that nobody ends up watching. The mockup's 0.07 to 0.11 opacity
	barely showed on a monitor and not at all on a phone, so UITheme.Cinema
	carries stronger numbers and fewer marks: about one scratch on screen at a
	time, a thin vertical line at 0.15 to 0.21 opacity that lives 0.3 to 1.5 s
	and twitches a pixel or two sideways while it does; and a few specks a
	frame, 2 to 4 px, at 0.22 to 0.30, most of them light (holes in the
	emulsion) and some dark (dust on it). They are re-rolled twelve times a
	second, the way a projector jumps, rather than sixty, which would read as
	video noise instead of film.

	── NEVER OVER A WORD ───────────────────────────────────────────────────────
	It keeps off text and buttons by WHERE it is built, not by steering round
	them: the owner creates it below everything readable (MenuCinema under the
	menu's whole content layer, the vote under its header and its cards), and
	with ZIndexBehavior.Sibling everything created after it draws over it. So a
	scratch can cross the photograph and the letterbox but never a word, and
	there is no list of rectangles to keep in step with the layout. Nothing in
	it is Active or Selectable, so it never takes a tap or the pad's selection
	either.

	── HALF ON A PHONE ─────────────────────────────────────────────────────────
	A touch-only device gets the smaller counts (two scratch slots, seven speck
	slots): the same density on a third of the screen area reads as twice as
	busy, and a phone's frame budget is the tighter one.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	None of it is drawn. It is motion and flicker and carries no information,
	so there is nothing to keep. Asked on every step, because the setting can
	change while the screen is up; the first step under it puts everything
	away, and the marks come back on the first tick after it is switched off.

	── COST ────────────────────────────────────────────────────────────────────
	Built once: a container and one Frame per slot, seventeen on a desktop. It
	has no loop of its own (the house rule: one RenderStepped per controller),
	so its owner calls step from the loop it already runs, and setActive with
	its own visibility. A tick writes a property only when its value changes
	and allocates nothing but the UDim2 a moved mark needs.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)

local CINEMA = UITheme.Cinema
local COLOR = UITheme.Color

--[[ A scratch never strikes in the outer 4% of the frame, where a vertical line
     reads as the edge of something rather than as a mark on the film. ]]
local SCRATCH_EDGE = 0.04
--[[ How far a scratch may wander from where it struck, in twitches: enough to
     look like film weaving in the gate, never enough to look like it moves. ]]
local WANDER = 4

export type Options = {
	-- The container's ZIndex among its siblings. 1 by default.
	zIndex: number?,
	-- Use the touch counts. By default: a touch screen with no mouse.
	touch: boolean?,
}

type Scratch = {
	frame: Frame,
	-- Seconds left on screen; 0 while idle.
	life: number,
	-- Where it struck, in scale, and how tall it is, as a share of the height.
	x: number,
	y: number,
	length: number,
	-- Its wander from x, in px.
	offset: number,
	-- What was last written.
	visible: boolean,
	transparency: number,
	shownX: number,
	shownOffset: number,
	shownY: number,
	shownLength: number,
}

type Speck = {
	frame: Frame,
	-- What was last written.
	visible: boolean,
	transparency: number,
	size: number,
	dark: boolean,
}

local FilmGrain = {}
FilmGrain.__index = FilmGrain

export type FilmGrain = typeof(setmetatable(
	{} :: {
		root: Frame,
		scratches: { Scratch },
		specks: { Speck },
		random: Random,
		active: boolean,
		-- Everything is hidden and every scratch idle, so there is nothing to put away.
		clear: boolean,
		-- Seconds since the last tick.
		since: number,
	},
	FilmGrain
))

-- ── small helpers ───────────────────────────────────────────────────────────

local function touchOnly(): boolean
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

local function newMark(parent: Instance, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = COLOR.TextPrimary
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = parent
	return frame
end

local function setScratchVisible(scratch: Scratch, visible: boolean)
	if scratch.visible ~= visible then
		scratch.visible = visible
		scratch.frame.Visible = visible
	end
end

local function setSpeckVisible(speck: Speck, visible: boolean)
	if speck.visible ~= visible then
		speck.visible = visible
		speck.frame.Visible = visible
	end
end

--[[ A scratch where it is now: struck at x, y, wandered `offset` px, `length`
     of the height tall. Each part written only when it moved. ]]
local function placeScratch(scratch: Scratch)
	if
		scratch.shownX ~= scratch.x
		or scratch.shownOffset ~= scratch.offset
		or scratch.shownY ~= scratch.y
	then
		scratch.shownX = scratch.x
		scratch.shownOffset = scratch.offset
		scratch.shownY = scratch.y
		scratch.frame.Position = UDim2.new(scratch.x, scratch.offset, scratch.y, 0)
	end
	if scratch.shownLength ~= scratch.length then
		scratch.shownLength = scratch.length
		scratch.frame.Size = UDim2.new(0, CINEMA.ScratchWidth, scratch.length, 0)
	end
end

local function setScratchTransparency(scratch: Scratch, transparency: number)
	if scratch.transparency ~= transparency then
		scratch.transparency = transparency
		scratch.frame.BackgroundTransparency = transparency
	end
end

--[[ Every mark hidden and every scratch idle. Once: after that `clear` holds
     until a tick draws something again. ]]
local function hideAll(self: FilmGrain)
	if self.clear then
		return
	end
	self.clear = true
	for _, scratch in self.scratches do
		scratch.life = 0
		setScratchVisible(scratch, false)
	end
	for _, speck in self.specks do
		setSpeckVisible(speck, false)
	end
end

--[[ One frame of film: every scratch slot ages, twitches or strikes, and
     every speck slot is rolled afresh. `interval` is a tick's length, which is
     what a scratch's life is counted down in. ]]
local function roll(self: FilmGrain, interval: number)
	local random = self.random
	self.clear = false

	for _, scratch in self.scratches do
		if scratch.life > 0 then
			scratch.life -= interval
			if scratch.life <= 0 then
				scratch.life = 0
				setScratchVisible(scratch, false)
			else
				local jitter = CINEMA.ScratchJitter
				local reach = WANDER * jitter
				scratch.offset =
					math.clamp(scratch.offset + random:NextInteger(-jitter, jitter), -reach, reach)
				placeScratch(scratch)
				setScratchTransparency(
					scratch,
					random:NextNumber(CINEMA.ScratchTransparencyMin, CINEMA.ScratchTransparencyMax)
				)
			end
		elseif random:NextNumber() < CINEMA.ScratchChance then
			local length = random:NextNumber(CINEMA.ScratchLengthMin, CINEMA.ScratchLengthMax)
			scratch.life = random:NextNumber(CINEMA.ScratchLifeMin, CINEMA.ScratchLifeMax)
			scratch.x = random:NextNumber(SCRATCH_EDGE, 1 - SCRATCH_EDGE)
			scratch.y = random:NextNumber(0, math.max(1 - length, 0))
			scratch.length = length
			scratch.offset = 0
			placeScratch(scratch)
			setScratchTransparency(
				scratch,
				random:NextNumber(CINEMA.ScratchTransparencyMin, CINEMA.ScratchTransparencyMax)
			)
			setScratchVisible(scratch, true)
		end
	end

	for _, speck in self.specks do
		if random:NextNumber() < CINEMA.SpeckChance then
			local frame = speck.frame
			frame.Position = UDim2.fromScale(random:NextNumber(), random:NextNumber())
			local size = random:NextInteger(CINEMA.SpeckMin, CINEMA.SpeckMax)
			if speck.size ~= size then
				speck.size = size
				frame.Size = UDim2.fromOffset(size, size)
			end
			local dark = random:NextNumber() < CINEMA.SpeckDarkChance
			if speck.dark ~= dark then
				speck.dark = dark
				frame.BackgroundColor3 = if dark then COLOR.Background else COLOR.TextPrimary
			end
			local transparency = random:NextNumber(CINEMA.SpeckTransparencyMin, CINEMA.SpeckTransparencyMax)
			if speck.transparency ~= transparency then
				speck.transparency = transparency
				frame.BackgroundTransparency = transparency
			end
			setSpeckVisible(speck, true)
		else
			setSpeckVisible(speck, false)
		end
	end
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ Builds the grain in `parent`, once, every mark hidden. `parent` must sit
     inside a scaled layer, so the marks' offsets are reference px; the caller
     decides the draw order by when it calls this and by `options.zIndex`. ]]
function FilmGrain.new(parent: GuiObject, options: Options?): FilmGrain
	local zIndex = if options and options.zIndex then options.zIndex else 1
	local touch = if options and options.touch ~= nil then options.touch else touchOnly()

	local root = Instance.new("Frame")
	root.Name = "Grain"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Size = UDim2.fromScale(1, 1)
	root.ZIndex = zIndex

	local scratchCount = if touch then CINEMA.ScratchesTouch else CINEMA.Scratches
	local speckCount = if touch then CINEMA.SpecksTouch else CINEMA.Specks

	local scratches: { Scratch } = {}
	for _ = 1, scratchCount do
		local frame = newMark(root, "Scratch")
		-- Hung from its top, so `y` is where the line starts.
		frame.AnchorPoint = Vector2.new(0.5, 0)
		table.insert(scratches, {
			frame = frame,
			life = 0,
			x = 0.5,
			y = 0,
			length = 0,
			offset = 0,
			visible = false,
			transparency = -1,
			shownX = -1,
			shownOffset = 0,
			shownY = -1,
			shownLength = -1,
		})
	end

	local specks: { Speck } = {}
	for _ = 1, speckCount do
		local frame = newMark(root, "Speck")
		-- Centred on its point, so a speck by an edge is clipped evenly.
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		table.insert(specks, {
			frame = frame,
			visible = false,
			transparency = -1,
			size = -1,
			dark = false,
		})
	end

	-- Parented last, after the pool exists, so the parent takes it in one piece.
	root.Parent = parent

	return setmetatable({
		root = root,
		scratches = scratches,
		specks = specks,
		random = Random.new(),
		active = false,
		clear = true,
		since = 0,
	}, FilmGrain) :: any
end

--[[ Runs the grain, or stops it and puts every mark away. Driven by the
     owner's own visibility: nothing is drawn behind a hidden screen. ]]
function FilmGrain.setActive(self: FilmGrain, on: boolean)
	local active = on == true
	if self.active == active then
		return
	end
	self.active = active
	self.since = 0
	if not active then
		hideAll(self)
	end
end

--[[ One frame from the owner's loop. Ticks at UITheme.Cinema.GrainFps: a frame
     that crosses a tick runs one, and a long frame runs only one, so a hitch
     is never made up afterwards in a burst. ]]
function FilmGrain.step(self: FilmGrain, dt: number)
	if not self.active then
		return
	end
	if UiMotion.isReduced() then
		hideAll(self)
		return
	end
	local interval = 1 / math.max(CINEMA.GrainFps, 1)
	self.since += dt
	if self.since < interval then
		return
	end
	self.since %= interval
	roll(self, interval)
end

--[[ Starts the grain again from a clean frame: every mark put away, every
     scratch idle, the tick clock at zero and a fresh random sequence, so a
     screen opened again does not pick up the last one's film where it left
     off. The menu's cinema calls it when the menu reopens. ]]
function FilmGrain.reseed(self: FilmGrain)
	self.since = 0
	self.random = Random.new()
	hideAll(self)
end

function FilmGrain.destroy(self: FilmGrain)
	self.active = false
	self.root:Destroy()
end

return FilmGrain
