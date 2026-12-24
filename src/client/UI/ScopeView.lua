--!strict
--[[
	ScopeView — what an eye at a scope sees: a round picture with a cross in it, and black round that.

	A rifle with a scope has nothing to be aimed along from outside. Aimed, the scope itself stood
	in front of what it was aimed at, and the crosshair is gone for such a gun, because its scope is
	its mark. So once the rifle is up at the eye this is drawn, and for as long as it is the gun is
	down out of the picture (ViewmodelController).

	It draws and nothing else. CrosshairController says when the eye is there, where on the screen
	the bullet goes, and in what color the middle is lit: the player's own crosshair color, or the
	flash of a hit and of a kill.

	── HOW THE BLACK IS MADE ───────────────────────────────────────────────────
	Without a picture. The hole is a round Frame with nothing in it. Black UIStrokes round it, one
	outside of the other, fill what the circle leaves of its square, and four black Frames are
	everything outside of that square. So no stroke is wider than an eighth of the circle, however
	wide the screen is.
	None of the black is ever half see-through, because two of its pieces lie over each other. As
	the eye comes to the glass it closes in from the edges of the screen instead, and it opens the
	same way.

	── WHAT ONE SEES IN THE DARK ───────────────────────────────────────────────
	Black lines on a black night are nothing, and most of this game is night. The small cross in the
	middle is lit. It has the dark edge the crosshair has as well, for a pale wall in daylight.

	── IT COSTS NOTHING WHILE NOBODY LOOKS THROUGH ONE ─────────────────────────
	Every piece is made once. While one is up only what has changed is written: where the cross is,
	its color, and the shadow that comes in at one side when the view turns or the gun kicks.

	Sizes are real pixels, out of the screen's height: a scope takes the same share of every screen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local SCOPE = UITheme.Scope
local CROSSHAIR = UITheme.Crosshair

local ScopeView = {}

-- Moves smaller than this many pixels are not seen and not written.
local SMALLEST = 0.25
-- What lies over what, inside of the round picture and round it.
local LINES, LIT, SHADE, MOON, BLACK, RIM = 1, 2, 3, 4, 5, 6

type Mark = { frame: Frame, clear: number, edge: UIStroke? }

local gui: ScreenGui? = nil
-- Everything hangs off this one. It is the square the circle stands in, and its middle is where the bullet goes.
local eye: Frame
-- What fades in with the eye: the cross and all that belongs to it.
local marks: { Mark } = {}
local across: Frame, down: Frame
local posts: { Frame } = {}
local dots: { Frame } = {}
local ticks: { Frame } = {}
local rings: { UIStroke } = {}
local rim: UIStroke
local shades: { UIStroke } = {}
-- The shadow: rings of its own, in a frame that goes to one side with all of them.
local moon: Frame
local moonRings: { UIStroke } = {}

local state = {
	-- How far the eye is at the glass, from 0 to 1.
	up = 0,
	-- The screen it was last sized for, and how wide the circle is on it.
	width = 0,
	height = 0,
	across = 0,
	x = 0,
	y = 0,
	color = CROSSHAIR.Color,
	-- Where the camera looked a frame ago, and how far the shadow has come in, in pixels.
	look = nil :: Vector3?,
	shadowX = 0,
	shadowY = 0,
	putX = 0,
	putY = 0,
}

-- ── making it ───────────────────────────────────────────────────────────────

local function box(
	name: string,
	color: Color3,
	layer: number,
	anchor: Vector2,
	at: UDim2,
	parent: Frame?
): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.AnchorPoint = anchor
	frame.Position = at
	frame.ZIndex = layer
	frame.Parent = parent or eye
	return frame
end

local function round(frame: Frame)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
end

-- A circle with nothing in it, `share` of the picture wide, and a band round the outside of it.
local function band(
	name: string,
	share: number,
	color: Color3,
	clear: number,
	layer: number,
	parent: Frame?
): UIStroke
	local frame = box(name, color, layer, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), parent)
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(share, share)
	round(frame)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Transparency = clear
	stroke.Parent = frame
	return stroke
end

local function mark(name: string, layer: number, anchor: Vector2, at: UDim2, clear: number): Frame
	local frame = box(name, SCOPE.Line, layer, anchor, at)
	table.insert(marks, { frame = frame, clear = clear })
	return frame
end

local function middle(x: number, y: number): UDim2
	return UDim2.fromScale(0.5 + x, 0.5 + y)
end

function ScopeView.build(parent: Instance): ScreenGui
	local screen = Instance.new("ScreenGui")
	screen.Name = "FL_Scope"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	-- The black goes on past the safe area, or the world stands bright beside a phone's notch: UI/SafeArea.
	screen.ClipToDeviceSafeArea = false
	screen.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	screen.DisplayOrder = UITheme.DisplayOrder.Scope
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false

	eye = Instance.new("Frame")
	eye.Name = "Eye"
	eye.BackgroundTransparency = 1
	eye.BorderSizePixel = 0
	eye.AnchorPoint = Vector2.new(0.5, 0.5)
	eye.Position = UDim2.fromScale(0.5, 0.5)
	eye.Parent = screen

	-- ── the cross ───────────────────────────────────────────────────────────
	local centre = Vector2.new(0.5, 0.5)
	across = mark("Across", LINES, centre, middle(0, 0), SCOPE.LineClear)
	down = mark("Down", LINES, centre, middle(0, 0), SCOPE.LineClear)
	posts = {
		mark("Left", LINES, Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), SCOPE.LineClear),
		mark("Right", LINES, Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), SCOPE.LineClear),
		mark("Below", LINES, Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), SCOPE.LineClear),
	}
	for step = 1, SCOPE.Dots do
		local far = SCOPE.PostFrom * step / (SCOPE.Dots + 1)
		for _, way in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
			local dot = mark("Dot", LINES, centre, middle(way[1] * far, way[2] * far), SCOPE.LineClear)
			round(dot)
			table.insert(dots, dot)
		end
	end
	for index = 1, 4 do
		local tick = box("Tick" .. index, state.color, LIT, centre, middle(0, 0))
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.LineJoinMode = Enum.LineJoinMode.Miter
		edge.Color = CROSSHAIR.EdgeColor
		edge.Thickness = CROSSHAIR.EdgeThickness
		edge.Parent = tick
		table.insert(marks, { frame = tick, clear = SCOPE.LitClear, edge = edge })
		table.insert(ticks, tick)
	end

	-- ── the glass gets darker toward its rim ────────────────────────────────
	for step = 1, SCOPE.Shades do
		local share = 1 - 2 * SCOPE.ShadeWide * step / SCOPE.Shades
		table.insert(shades, band("Shade", share, SCOPE.Black, SCOPE.ShadeClear, SHADE))
	end
	-- Behind the black while the eye is in the middle, and in the picture once it is not.
	moon = box("Moon", SCOPE.Black, MOON, centre, middle(0, 0))
	moon.BackgroundTransparency = 1
	moon.Size = UDim2.fromScale(1, 1)
	for step = 1, SCOPE.Moons do
		local share = 1.01 + 2 * SCOPE.MoonSoft * step / SCOPE.Moons
		table.insert(moonRings, band("Ring", share, SCOPE.Black, SCOPE.MoonClear, MOON, moon))
	end

	-- ── and black round it ──────────────────────────────────────────────────
	for step = 1, SCOPE.Rings do
		local share = 1 + 2 * SCOPE.Corner * (step - 1) / SCOPE.Rings
		table.insert(rings, band("Round", share, SCOPE.Black, 0, BLACK))
	end
	for _, side in
		{
			{ "Top", Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0) },
			{ "Bottom", Vector2.new(0.5, 0), UDim2.fromScale(0.5, 1) },
			{ "LeftSide", Vector2.new(1, 0.5), UDim2.fromScale(0, 0.5) },
			{ "RightSide", Vector2.new(0, 0.5), UDim2.fromScale(1, 0.5) },
		} :: { { any } }
	do
		-- (However wide the screen is: the square is nearly as high as it, and these are many times that.)
		box(side[1], SCOPE.Black, BLACK, side[2], side[3]).Size =
			UDim2.fromScale(SCOPE.Outside, SCOPE.Outside)
	end
	rim = band("Rim", 1, SCOPE.Rim, SCOPE.RimClear, RIM)

	screen.Parent = parent
	gui = screen
	return screen
end

-- ── putting it on the screen ────────────────────────────────────────────────

-- Every size that is in pixels, for a screen this large.
local function fit(width: number, height: number)
	local wide = math.floor(math.min(height * SCOPE.Height, width * SCOPE.Width))
	-- As even or odd as the screen: then its middle is the middle of the screen to the pixel.
	wide -= (wide - math.floor(height)) % 2
	state.width, state.height, state.across = width, height, wide

	local function pixels(share: number, least: number): number
		return math.max(math.floor(wide * share + 0.5), least)
	end
	local thin = math.max(math.floor(wide / SCOPE.ThinEvery), 1)
	across.Size = UDim2.new(1, 0, 0, thin)
	down.Size = UDim2.new(0, thin, 1, 0)
	-- As even or odd as the thin line they are the end of.
	local thick = pixels(SCOPE.PostWide, 3)
	thick += (thick - thin) % 2
	local long = 0.5 - SCOPE.PostFrom
	posts[1].Size = UDim2.new(long, 0, 0, thick)
	posts[2].Size = UDim2.new(long, 0, 0, thick)
	posts[3].Size = UDim2.new(0, thick, long, 0)
	local dot = pixels(SCOPE.DotWide, 3)
	dot += (dot - thin) % 2
	for _, frame in dots do
		frame.Size = UDim2.fromOffset(dot, dot)
	end
	local tick, gap = pixels(SCOPE.TickLong, 5), pixels(SCOPE.TickGap, 2)
	local off = gap + tick / 2
	for index, way in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
		ticks[index].Position = UDim2.new(0.5, way[1] * off, 0.5, way[2] * off)
		ticks[index].Size = if way[1] ~= 0 then UDim2.fromOffset(tick, thin) else UDim2.fromOffset(thin, tick)
	end
	-- (Each as far as the next one is, while the black is still open as well.)
	for _, one in rings do
		one.Thickness = math.ceil(wide * SCOPE.Corner / SCOPE.Rings * SCOPE.Open) + 1
	end
	rim.Thickness = pixels(SCOPE.RimWide, 1)
	for step, shade in shades do
		-- (As far as the rim is then, too. What goes past it lies under the black.)
		shade.Thickness = math.ceil(wide * SCOPE.ShadeWide * step / SCOPE.Shades * SCOPE.Open) + 1
	end
	for _, one in moonRings do
		one.Thickness = math.ceil(wide * SCOPE.MoonWide)
	end
end

-- How far the eye is there: the black, and the cross that comes with it.
local function show(up: number)
	local open = 1 + (SCOPE.Open - 1) * (1 - up) * (1 - up)
	local wide = state.across * open
	eye.Size = UDim2.fromOffset(wide, wide)
	local solid = math.clamp((up - SCOPE.MarksFrom) / (1 - SCOPE.MarksFrom), 0, 1)
	for _, one in marks do
		one.frame.BackgroundTransparency = 1 - (1 - one.clear) * solid
		if one.edge then
			one.edge.Transparency = 1 - (1 - CROSSHAIR.EdgeTransparency) * solid
		end
	end
end

local function put(x: number, y: number)
	state.x, state.y = x, y
	eye.Position = UDim2.new(0.5, x, 0.5, y)
end

local function paint(color: Color3)
	state.color = color
	for _, frame in ticks do
		frame.BackgroundColor3 = color
	end
end

-- How fast the view turns toward `axis`, from -1 to 1, by where it looked `dt` ago.
local function swing(before: Vector3, axis: Vector3, dt: number): number
	-- (How far the old way lies to one side of the new one is the angle between them, near enough.)
	return math.clamp(-before:Dot(axis) / math.max(dt, 1e-3) / SCOPE.MoonAt, -1, 1)
end

--[[ The eye is never quite behind the glass while the view swings: a soft shadow comes in from the side it
     swings toward, and a shot brings one in from above or below, because it kicks the view. ]]
local function shadow(dt: number, camera: Camera)
	local frame = camera.CFrame
	local look = frame.LookVector
	local before = state.look or look
	state.look = look
	local most = state.across * SCOPE.MoonMost
	local follow = 1 - math.exp(-dt / SCOPE.MoonEase)
	state.shadowX += (-swing(before, frame.RightVector, dt) * most - state.shadowX) * follow
	state.shadowY += (swing(before, frame.UpVector, dt) * most - state.shadowY) * follow
	if math.abs(state.shadowX - state.putX) > SMALLEST or math.abs(state.shadowY - state.putY) > SMALLEST then
		state.putX, state.putY = state.shadowX, state.shadowY
		moon.Position = UDim2.new(0.5, state.putX, 0.5, state.putY)
	end
end

-- Nobody looks through it, from now on.
function ScopeView.off()
	state.up = 0
	state.look = nil
	state.shadowX, state.shadowY = 0, 0
	if gui and gui.Enabled then
		gui.Enabled = false
	end
end

-- How far the eye is at the glass, from 0 to 1.
function ScopeView.getShare(): number
	return state.up
end

--[[ One frame of it. `wanted` is whether the eye belongs at the glass; `x` and `y` are how far from the
     middle of the screen the bullet goes, in pixels; `color` is what the middle is lit in. ]]
function ScopeView.step(dt: number, wanted: boolean, x: number, y: number, color: Color3, camera: Camera)
	if not gui then
		return
	end
	local before = state.up
	state.up = if wanted
		then math.min(before + dt / SCOPE.Comes, 1)
		else math.max(before - dt / SCOPE.Leaves, 0)
	if state.up <= 0 then
		ScopeView.off()
		return
	end
	local view = camera.ViewportSize
	local sized = view.X ~= state.width or view.Y ~= state.height
	if sized then
		fit(view.X, view.Y)
	end
	if sized or state.up ~= before then
		show(state.up)
	end
	if math.abs(x - state.x) > SMALLEST or math.abs(y - state.y) > SMALLEST then
		put(x, y)
	end
	if color ~= state.color then
		paint(color)
	end
	shadow(dt, camera)
	if not gui.Enabled then
		gui.Enabled = true
	end
end

return ScopeView
