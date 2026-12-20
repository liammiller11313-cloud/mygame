--!strict
--[[
	SafeArea — where Roblox's own chrome ends, in the reference px every screen
	in this game draws in.

		local inset = SafeArea.read()               -- at layout time, never per frame
		local width, height = SafeArea.usable(gui)  -- a ScreenGui's own drawable size
		SafeArea.changed:connect(relayout)          -- at most once a frame

	── WHY ONE MODULE ──────────────────────────────────────────────────────────
	The menu's kicker is moving into the letterbox's top bar, right beside
	Roblox's buttons; the map vote has to keep its header clear of the same
	buttons; LobbyClock's chip has to come down to a television's safe line.
	OrdersController already answers half of this question for itself (its
	card sits under the top bar), and three more private copies of the same
	guarded read would be three answers that drift apart the next time Roblox
	moves its chrome. So the question is asked here, once, the way
	OrdersController learned to ask it.

	── REAL PX OVER THE FACTOR ─────────────────────────────────────────────────
	Roblox reports its insets in real pixels. Everything in this interface is
	laid out inside a ScaleLayer, in reference pixels, so every number returned
	here is already divided by ScaleLayer's factor and can be used as an offset
	inside any scaled layer as it stands. usable() does the same for a
	ScreenGui's own AbsoluteSize, which is the honest measure of what a screen
	can draw on: a ScreenGui that ignores the inset still stays inside the
	device's safe area on a phone with a notch, and the camera's viewport does
	not know that.

	── TopbarInset, GUARDED ────────────────────────────────────────────────────
	GuiService.TopbarInset is the free part of Roblox's top bar, as a Rect in
	real pixels: Min.X is the right edge of Roblox's buttons on the left, Max.X
	the right edge of the room left over, Max.Y the bar's height. It changes at
	runtime, when the bar's own controls open and close. It is also a property
	Roblox added, so both the read and the changed signal are asked inside a
	pcall, as OrdersController does: an engine without it, or a bar with no
	height, falls back to GetGuiInset's height and no horizontal answer (left
	0, right the screen's width), which is what every screen assumed before.

	── THE CONSOLE'S FIVE PERCENT ──────────────────────────────────────────────
	A television may lose the outer edge of the picture to overscan, and
	consoles ask for anything that must be read to stay inside a title-safe
	margin. On a ten-foot interface titleSafeX and titleSafeY are 5% of the
	screen's width and height; everywhere else they are 0, so a caller that
	takes max(its own margin, the title-safe one) changes nothing off a
	console.

	── changed ─────────────────────────────────────────────────────────────────
	Fired with no arguments whenever any of these numbers may have moved: the
	viewport resizing (which also moves the factor they are divided by), the
	camera being replaced, or the top bar changing. Those come in bursts — a
	window being dragged is a resize every frame — so a burst is one deferred
	fire, at the end of the frame, after ScaleLayer has rescaled its layers.
	Connected once, when this module loads; no screen has to watch the camera
	itself.

	Pure apart from that: it builds nothing and owns no loop.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)

local ScaleLayer = require(script.Parent.ScaleLayer)

--[[ The share of each edge a television may cut off, which is the margin
     consoles ask anything readable to keep inside. ]]
local TITLE_SAFE = 0.05

export type Insets = {
	-- The bottom edge of Roblox's top bar (0 when there is none).
	top: number,
	-- The right edge of Roblox's buttons on the left (0 when unknown).
	left: number,
	-- The right edge of the top bar's free room (the screen's width when unknown).
	right: number,
	-- 5% of the screen's width on a console, else 0.
	titleSafeX: number,
	-- 5% of the screen's height on a console, else 0.
	titleSafeY: number,
}

local SafeArea = {}

--[[ () — the insets may have moved. At most once a frame; read() again. ]]
SafeArea.changed = Signal.new()

local queued = false
local viewportConnection: RBXScriptConnection? = nil

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ The factor every layer is drawn at. Floored above zero only so nothing can
     divide by it into infinity; UITheme.scaleFor never returns less than its
     own Min. ]]
local function factor(): number
	return math.max(ScaleLayer.getFactor(), 0.01)
end

--[[ The camera's viewport in real px, or zero before the camera exists, which
     happens for a frame or two at boot. ]]
local function viewport(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.zero
end

--[[ Whether this is a console on a television. Asked inside a pcall like
     everything else here: a missing answer is "not a console", which costs a
     margin rather than the caller. ]]
local function tenFoot(): boolean
	local ok, answer = pcall(GuiService.IsTenFootInterface, GuiService)
	return ok and answer == true
end

local function flush()
	queued = false
	SafeArea.changed:fire()
end

--[[ One fire at the end of the frame however many causes arrived in it. ]]
local function schedule()
	if queued then
		return
	end
	queued = true
	task.defer(flush)
end

--[[ The viewport's changed signal belongs to one camera, and the camera is
     replaced on death, on spectate and on rejoin, so the connection is moved to
     each new one rather than left on a camera nobody renders through. The
     same arrangement as ScaleLayer's. ]]
local function watchCamera()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = Workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(schedule)
	end
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ The insets as they are now, in reference px. A fresh table each call, so
     ask at layout time and keep the numbers, never once a frame. ]]
function SafeArea.read(): Insets
	local scale = factor()
	local size = viewport()

	-- Without a usable TopbarInset: the bar's height, and no horizontal answer.
	local top, left, right = 0, 0, size.X / scale
	local ok, rect = pcall(function()
		return GuiService.TopbarInset
	end)
	if ok and typeof(rect) == "Rect" and rect.Height > 0 then
		top = rect.Max.Y / scale
		left = rect.Min.X / scale
		right = rect.Max.X / scale
	else
		top = GuiService:GetGuiInset().Y / scale
	end

	local console = tenFoot()
	return {
		top = top,
		left = left,
		right = right,
		titleSafeX = if console then TITLE_SAFE * size.X / scale else 0,
		titleSafeY = if console then TITLE_SAFE * size.Y / scale else 0,
	}
end

--[[ How much room `gui` has to draw in, in reference px: its own AbsoluteSize
     over the factor. For a ScreenGui that is the rect its ScreenInsets leave
     it (the device-safe area, for one that ignores the inset), not the
     camera's whole viewport. ]]
function SafeArea.usable(gui: GuiBase2d): (number, number)
	local scale = factor()
	local size = gui.AbsoluteSize
	return size.X / scale, size.Y / scale
end

-- ── wiring, once ────────────────────────────────────────────────────────────

Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	watchCamera()
	schedule()
end)
watchCamera()

--[[ Guarded, because asking for a changed signal on a property the running
     engine does not have throws. Losing it costs a re-layout when the top bar
     changes underneath a screen, not this module. ]]
local gotSignal, topbarChanged = pcall(function()
	return GuiService:GetPropertyChangedSignal("TopbarInset")
end)
if gotSignal and topbarChanged then
	topbarChanged:Connect(schedule)
end

return SafeArea
