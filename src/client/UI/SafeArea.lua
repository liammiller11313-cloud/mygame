--!strict
--[[
	SafeArea — where Roblox's own chrome ends, in the reference px every screen
	in this game draws in.

		local inset = SafeArea.read()               -- at layout time, never per frame
		local width, height = SafeArea.usable(gui)  -- a ScreenGui's own drawable size
		SafeArea.changed:connect(relayout)          -- at most once a frame
		SafeArea.bleed(gui)                         -- a screen that is only a tint or a fade
		SafeArea.cover(scrim)                       -- the backdrop of a screen with words on it
		local safe = SafeArea.inner(gui)            -- a picture with a whole menu on it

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
	ScreenGui's own AbsoluteSize, or a frame's, which is the honest measure of
	what that screen can draw on whatever insets it has, once it has been drawn.

	── A SCREEN THAT HAS NEVER BEEN DRAWN SAYS 800 BY 600 ──────────────────────
	Roblox measures a ScreenGui when it draws it, and not before. One that is
	switched on for the first time answers 800 by 600 until the end of that
	frame, whatever it is on, and one that was off while a window was dragged
	answers the old size. A screen that measures itself as it opens, which is
	when every one of them does, was laid out for that: the first shop and the
	first gunsmith of every visit stood in the top left corner of the picture,
	and stayed there, because nothing said that the size had come. So usable()
	works the size out from the camera until the ScreenGui has been drawn, and
	`changed` fires when its own answer turns out to be another one. A simulator
	that always answers right cannot show this; it takes one that says 800x600.

	── THE PICTURE IS WIDER THAN THE SAFE AREA ─────────────────────────────────
	A phone with a notch draws the world to the edges of its glass and keeps
	every ScreenGui, even one that ignores the top bar's inset, inside the
	device's safe area: on an iPhone 14 held sideways, 47 points in from each
	end. That is right for anything read or pressed and wrong for anything that
	is meant to be the picture itself. The tint, the vignette and the fade to
	black all stopped at that line, so the world stood bright in a strip down
	each side of a darkened screen. Camera.ViewportSize is the safe area too,
	so nothing in the numbers ever showed it.

	bleed(gui) is for a screen that is only decoration: it goes to the true
	edges and nothing on it can be read or pressed, so nothing can be lost
	behind the notch.

	cover(piece) is for the backdrop of a screen that has words or buttons on
	it as well: a panel's scrim, a poster's band, the bars of the film. The
	screen stays in the safe area and that one piece hangs over its edge. This
	is the one to reach for first, because of what it leaves alone. The
	ScreenGui keeps its corner and its size, so a layout measured from it, and
	a mark placed from WorldToViewportPoint, mean what they always meant; and a
	margin reported wrong would cost a strip of light, never a word under the
	notch. Widgets.scrim does it for every panel.

	inner(gui) is for a picture with a whole menu on it: the ScreenGui goes to
	the edges, and the frame handed back is the safe rect, for the layer
	everything readable lives in. Its corner is then the corner of the glass,
	some 60 points from the one WorldToViewportPoint counts from, so nothing
	that follows the world may hang from it, nor from a screen that bleeds.
	edges() is the margins themselves, in reference px like the rest, for a
	screen that lays its own bands out.

	Roblox has an older answer of its own: a piece that fills the safe area is
	stretched to the glass by itself (SafeAreaCompatibility's
	FullscreenExtension, on by default), where ClipToDeviceSafeArea lets it
	show, which by default it does not. Roblox asks for it not to be used in
	new work, it does nothing for a band that is only as wide as the screen,
	and what it makes of a picture already bigger than the glass is not
	written down. So every call here sizes its own pieces and switches it off,
	except on an engine that cannot report the margins, where cover() leaves
	it to do what this module could not.

	── TopbarInset, GUARDED ────────────────────────────────────────────────────
	GuiService.TopbarInset is the free part of Roblox's top bar, as a Rect in
	real pixels: Min.X is the right edge of Roblox's buttons on the left, Max.X
	the right edge of the room left over, Max.Y the bar's height. It changes at
	runtime, when the bar's own controls open and close. It is also a property
	Roblox added, so both the read and the changed signal are asked inside a
	pcall, as OrdersController does: an engine without it, or a bar with no
	height, falls back to GetGuiInset's height and no horizontal answer (left
	0, right the screen's width), which is what every screen assumed before.

	Nobody says whether that Rect counts from the corner of the glass or from
	the corner inside the notch, and this game had it both ways: five screens
	took the notch off it again, the others did not. GetInsetArea gives the
	same strip in the coordinates the notch is given in, so read() measures it
	from there, and what it answers counts from the corner of a ScreenGui that
	keeps clear of the notch, which is where every screen here lays itself out
	from. Nobody takes anything off it. Where the two do not agree on how wide
	the strip is, the Rect is taken as it stands: too far in at worst, and
	never under the buttons.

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
	camera being replaced, the top bar changing, or a phone being turned over,
	which takes a notch from one end of the picture to the other and leaves
	the viewport exactly the size it was. Those come in bursts — a window
	being dragged is a resize every frame — so a burst is one deferred fire,
	at the end of the frame, after ScaleLayer has rescaled its layers.
	Connected once, when this module loads; no screen has to watch the camera
	itself.

	Pure apart from that, inner()'s one frame and the pieces handed to cover():
	it owns no loop.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared.Util.Signal)

local ScaleLayer = require(script.Parent.ScaleLayer)

--[[ The share of each edge a television may cut off, which is the margin
     consoles ask anything readable to keep inside. ]]
local TITLE_SAFE = 0.05

--[[ How long after a phone is turned over the margins are asked for a second
     time. Nothing says whether they have moved yet when the turn is reported,
     and half a second is past the end of the phone's own animation. ]]
local TURN_SETTLE = 0.5

--[[ How far a scale may miss an edge by and still be at it. A scale is kept as a
     32-bit number, so a third and two thirds need not make a whole. ]]
local SCALE_SLACK = 0.001

-- How far Roblox's two answers for the free strip of its bar may differ in width and still be the same strip.
local STRIP_SLACK = 24

--[[ What Roblox answers for the size of a ScreenGui it has never drawn, on every screen. ]]
local NEVER_DRAWN = Vector2.new(800, 600)

export type Insets = {
	-- All of them from the corner inside the notch, where a screen's own layout begins.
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

-- What is known of a ScreenGui whose size has been asked for.
type Measured = {
	-- Whether its own AbsoluteSize can be believed: it has been drawn on the screen there is now.
	drawn: boolean,
	-- The size that was answered last, in real px: what its screen is laid out for.
	given: Vector2,
	-- Whether the second look, two frames on, is under way.
	looking: boolean,
}
local measured: { [ScreenGui]: Measured } = {}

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

-- How far the device's safe area stands in from each edge of the picture.
export type Edges = { left: number, top: number, right: number, bottom: number }

-- The sides a piece goes past the safe area on: the ones that are true.
export type Sides = { left: boolean?, top: boolean?, right: boolean?, bottom: boolean? }

--[[ The device's own margins in REAL px, or nil on an engine that cannot say.
     GetInsetArea gives each area as a Rect measured from the same corner, so
     the margin is the difference between the whole picture's and the safe
     one's, edge by edge. ]]
local function deviceEdges(): Edges?
	local ok, full, safe = pcall(function()
		local service = GuiService :: any
		return service:GetInsetArea(Enum.ScreenInsets.None),
			service:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
	end)
	if not ok or typeof(full) ~= "Rect" or typeof(safe) ~= "Rect" then
		return nil
	end
	return {
		left = math.max(safe.Min.X - full.Min.X, 0),
		top = math.max(safe.Min.Y - full.Min.Y, 0),
		right = math.max(full.Max.X - safe.Max.X, 0),
		bottom = math.max(full.Max.Y - safe.Max.Y, 0),
	}
end

--[[ Where the free strip of Roblox's bar lies, in REAL px from the corner inside the notch, or nil if it cannot be
     had that way. `wide` is how wide TopbarInset says it is. ]]
local function freeStrip(wide: number): Edges?
	local ok, strip, safe = pcall(function()
		local service = GuiService :: any
		return service:GetInsetArea(Enum.ScreenInsets.TopbarSafeInsets),
			service:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
	end)
	if not ok or typeof(strip) ~= "Rect" or typeof(safe) ~= "Rect" then
		return nil
	end
	if strip.Height <= 0 or strip.Height > safe.Height / 2 or math.abs(strip.Width - wide) > STRIP_SLACK then
		return nil
	end
	return {
		left = strip.Min.X - safe.Min.X,
		top = strip.Min.Y - safe.Min.Y,
		right = strip.Max.X - safe.Min.X,
		bottom = strip.Max.Y - safe.Min.Y,
	}
end

--[[ What one px of offset inside `object` comes to on the screen: every UIScale
     from it up to its ScreenGui, multiplied. The scale factor in a ScaleLayer,
     1 straight on a ScreenGui, so the pieces below are measured right in
     either. ]]
local function scaleInside(object: Instance?): number
	local scale = 1
	local each = object
	while each and not each:IsA("LayerCollector") do
		local own = each:FindFirstChildOfClass("UIScale")
		if own then
			scale *= own.Scale
		end
		each = each.Parent
	end
	return math.max(scale, 0.01)
end

--[[ A margin of `real` px as an offset drawn at `scale`, rounded up. An offset
     is stored as a whole number, so an iPhone's 47 px at the 0.75 floor would
     go in as 62 and come out as 46.5: half a px of daylight left down the edge
     of the glass. ]]
local function offsetFor(real: number, scale: number): number
	return math.ceil(real / scale)
end

--[[ Whether `piece` is at the edge of its layer, or past it, on every side it is
     to go past. One that has not been given its Size or its Position yet is not. ]]
local function reaches(piece: GuiObject, sides: Sides?): boolean
	local position, size, anchor = piece.Position, piece.Size, piece.AnchorPoint
	local left = position.X.Scale - anchor.X * size.X.Scale
	local top = position.Y.Scale - anchor.Y * size.Y.Scale
	local function short(gap: number, wanted: boolean?): boolean
		return (sides == nil or wanted == true) and gap > SCALE_SLACK
	end
	return not (
		short(left, sides and sides.left)
		or short(top, sides and sides.top)
		or short(1 - left - size.X.Scale, sides and sides.right)
		or short(1 - top - size.Y.Scale, sides and sides.bottom)
	)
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

--[[ Another size of screen. The ScreenGuis that are off are not measured again until they are drawn, so what
     they say of themselves is the old one from here on. ]]
local function resized()
	for gui, known in measured do
		if not gui.Enabled then
			known.drawn = false
		end
	end
	schedule()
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
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(resized)
	end
end

--[[ The size `gui` will have when it is drawn, in real px, worked out without asking it: the camera's own
     viewport is the device-safe area, which is what a screen that ignores the top bar has. ]]
local function sizeToCome(gui: ScreenGui): Vector2
	local size = viewport()
	if gui.ScreenInsets == Enum.ScreenInsets.None then
		local real = deviceEdges()
		return if real then size + Vector2.new(real.left + real.right, real.top + real.bottom) else size
	elseif gui.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets then
		return size - Vector2.new(0, GuiService:GetGuiInset().Y)
	end
	return size
end

--[[ `gui` has been drawn, so it knows its own size now. When that is not the one it was laid out for, everybody
     lays out again. ]]
local function hasBeenDrawn(gui: ScreenGui, known: Measured)
	known.drawn = true
	if gui.AbsoluteSize ~= known.given then
		schedule()
	end
end

--[[ The size of `gui` in real px: its own word once it has been drawn, and what it is going to be until then.
     See the top of this file. ]]
local function sizeOf(gui: ScreenGui): Vector2
	local known = measured[gui]
	if not known then
		local new: Measured = { drawn = false, given = Vector2.zero, looking = false }
		known = new
		measured[gui] = new
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			hasBeenDrawn(gui, new)
		end)
		gui.Destroying:Once(function()
			measured[gui] = nil
		end)
	end
	local size = gui.AbsoluteSize
	if not known.drawn then
		local toCome = sizeToCome(gui)
		if toCome.X >= 1 and toCome.Y >= 1 then
			size = toCome
		end
		--[[ And its own word two frames on, in case the size it had already was the right one: nothing changes
		     then, and no signal comes. ]]
		if not known.looking then
			known.looking = true
			task.spawn(function()
				task.wait()
				task.wait()
				known.looking = false
				if measured[gui] == known and gui.Enabled and gui.AbsoluteSize ~= NEVER_DRAWN then
					hasBeenDrawn(gui, known)
				end
			end)
		end
	end
	known.given = size
	return size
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
		local strip = freeStrip(rect.Width)
		top = (if strip then strip.bottom else rect.Max.Y) / scale
		left = (if strip then strip.left else rect.Min.X) / scale
		right = (if strip then strip.right else rect.Max.X) / scale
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
     it: the device-safe area for one that ignores the inset, and the whole
     picture for one that bleeds, whose readable room is its inner() frame's.
     Right from the moment it is switched on, before it has ever been drawn.
     Listen to `changed` as well: it fires when a screen that was asked about
     turns out to have another size. ]]
function SafeArea.usable(gui: GuiBase2d): (number, number)
	local scale = factor()
	local size = if gui:IsA("ScreenGui") then sizeOf(gui) else gui.AbsoluteSize
	return size.X / scale, size.Y / scale
end

--[[ How far the picture runs past the safe area on each side, in whole
     reference px, rounded up: what a bar or a scrim hanging inside a safe
     frame has to grow by to reach the glass. All 0 on a screen with no notch,
     and on an engine that cannot say. ]]
function SafeArea.edges(): Edges
	local scale = factor()
	local real = deviceEdges()
	if not real then
		return { left = 0, top = 0, right = 0, bottom = 0 }
	end
	return {
		left = offsetFor(real.left, scale),
		top = offsetFor(real.top, scale),
		right = offsetFor(real.right, scale),
		bottom = offsetFor(real.bottom, scale),
	}
end

--[[ `gui` out to the picture's true edges. Only for a screen nothing is read
     from or pressed on: whatever it draws near an edge can be behind the
     notch. Set IgnoreGuiInset first, as every screen here does.

     It is also a witness. Where a screen like this has its corner is the
     margin itself, so the engine moves it at the moment a notch changes ends,
     which no other signal is promised to follow. ]]
function SafeArea.bleed(gui: ScreenGui)
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(schedule)
end

--[[ `piece`, which already fills its safe layer, on out to the glass: a scrim,
     a fade, or a clear frame holding several such layers. `sides` names the
     sides it goes past, for a piece that only touches some of them (a band
     across the screen is left and right); left out, it is all four.

     Call it once, with the piece parented and at the Position and Size it has
     on a screen with no notch, and leave both alone from then on: they are
     kept right here as the screen changes. A piece its owner goes on resizing
     goes inside a clear frame that is covered instead. Its parent has to
     reach the safe area's edge on every side it goes past: a ScaleLayer, a
     plain ScreenGui or inner()'s frame does.

     Called before the piece is ready it leaves it alone and says so, on every
     screen, since neither mistake shows on one with no notch when it is made.
     With no ScreenGui above it yet there is no clipping to switch off, and the
     strip stays. With no Size yet it would keep that empty one as the Size to
     go back to, and take the piece off the screen the next time a window is
     dragged or a phone turned over.

     One px further than the margin wherever there is one. Nothing says how
     GetInsetArea rounds, and a px of scrim past the glass is nothing where a
     px short of it is a line of light. ]]
function SafeArea.cover(piece: GuiObject, sides: Sides?)
	local gui = piece:FindFirstAncestorWhichIsA("ScreenGui")
	if not gui or not reaches(piece, sides) then
		warn(
			string.format(
				"[SafeArea] cover(%s) came before the piece had %s. It is left inside the safe area, so on a "
					.. "phone with a notch the picture stays bright beside it",
				piece:GetFullName(),
				if gui then "its Size and Position" else "a ScreenGui above it"
			)
		)
		return
	end
	gui.ClipToDeviceSafeArea = false
	if not deviceEdges() then
		return
	end
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None

	local position, size, anchor = piece.Position, piece.Size, piece.AnchorPoint
	local function place()
		local real = deviceEdges()
		if not real then
			return
		end
		local scale = scaleInside(piece.Parent)
		local function past(margin: number, wanted: boolean?): number
			local goes = sides == nil or wanted == true
			return if goes and margin > 0 then offsetFor(margin + 1, scale) else 0
		end
		local left = past(real.left, sides and sides.left)
		local top = past(real.top, sides and sides.top)
		local across = left + past(real.right, sides and sides.right)
		local down = top + past(real.bottom, sides and sides.bottom)
		piece.Size = size + UDim2.fromOffset(across, down)
		piece.Position = position + UDim2.fromOffset(anchor.X * across - left, anchor.Y * down - top)
	end
	place()
	local connection = SafeArea.changed:connect(place)
	piece.Destroying:Once(function()
		connection:disconnect()
	end)
end

--[[ `gui` out to the true edges, and a clear frame over the device-safe rect
     back: the parent for its ScaleLayer and everything else that has to be
     read or pressed. What is parented to `gui` itself reaches the glass.
     `parent` is for a screen whose pieces hang from one full-size root of its
     own (the main menu's, switched on and off as one): the frame goes in there
     instead, in creation order with the rest.

     The frame follows the device (a phone turned over swaps its notch from one
     side to the other) for as long as the ScreenGui lives. On an engine that
     cannot measure the margins the ScreenGui is left as it was, inside the safe
     area, and the frame fills it: the strip at the edges stays, and nothing
     ends up under a notch. ]]
function SafeArea.inner(gui: ScreenGui, name: string?, parent: GuiObject?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name or "Safe"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = parent or gui

	if not deviceEdges() then
		return frame
	end
	SafeArea.bleed(gui)

	local function place()
		local real = deviceEdges()
		if real then
			local scale = scaleInside(frame.Parent)
			local left, top = offsetFor(real.left, scale), offsetFor(real.top, scale)
			frame.Position = UDim2.fromOffset(left, top)
			frame.Size =
				UDim2.new(1, -left - offsetFor(real.right, scale), 1, -top - offsetFor(real.bottom, scale))
		end
	end
	place()
	local connection = SafeArea.changed:connect(place)
	gui.Destroying:Once(function()
		connection:disconnect()
	end)
	return frame
end

-- ── wiring, once ────────────────────────────────────────────────────────────

Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	watchCamera()
	resized()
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

--[[ A phone turned over. A notch at one end only leaves the safe area the size
     it was, so the viewport never changes, and the margins have to be asked
     for because of the turn itself. In a thread of its own: PlayerGui may
     have to be waited for, and loading this module must not wait. ]]
task.spawn(function()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	playerGui:GetPropertyChangedSignal("CurrentScreenOrientation"):Connect(function()
		schedule()
		task.delay(TURN_SETTLE, schedule)
	end)
end)

return SafeArea
