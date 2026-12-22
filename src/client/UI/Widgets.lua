--!nonstrict
--[[
	Widgets — the small pieces every screen in this game is built out of.

	Six controllers had grown their own private `newFrame`, `newLabel` and
	`newButton`, all subtly different: one set BorderSizePixel and one did not,
	two disagreed about the default text alignment, and the gamepad highlight was
	applied in some and forgotten in others. That is how two screens drift apart
	while both look correct on their own.

	This is that set, once. Every modal panel — settings, the shop, the loadout
	screen, the pause menu — now takes its chrome from `Widgets.panel` below, so
	there is exactly one definition of what a panel looks like, and the main menu
	and the HUD build their pieces from the primitives here rather than from
	copies of them.

	Five screens still keep private copies: the overlay, the map vote, the wave
	card, the infected HUD and the touch pad. Those are NOT the same functions
	with a different name — their `newLabel` centres text by default where this
	one aligns left, so folding them in would silently re-align every label on
	four screens at once. That is a separate change with its own verification,
	not a rename, and it is deliberately not being made here.

	── EVERYTHING HERE IS UNSTYLED BEYOND THE THEME ─────────────────────────────
	No sizes, no positions, no layout. A widget takes its colours and its font
	from UITheme and nothing else, because the moment one of these knows where it
	sits it stops being reusable and becomes a copy of whichever screen it was
	written for.

	── THE ONE THING HERE THAT MOVES ────────────────────────────────────────────
	Every modal panel rises in when its screen is switched on: a hair of scale and
	the scrim fading up behind it, with a page turn under both. It lives in
	`Widgets.panel` rather than in twelve `open` functions because the panel is
	the one thing all twelve share, and twelve hand-written copies of an entrance
	are twelve entrances that drift — see the rise, further down, for how it knows
	when to play without any of those screens telling it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local UITheme = require(Shared.Config.UITheme)
local Registry = require(Shared.Util.Registry)

local GamepadFocus = require(script.Parent.GamepadFocus)
local SafeArea = require(script.Parent.SafeArea)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local PANEL = UITheme.Panel
local BRACKET = UITheme.Bracket
local GRIME = UITheme.Grime
local SHOP_FX = UITheme.ShopFx
local STRIPE = UITheme.Stripe
local TEXT = UITheme.TextSize

local Widgets = {}

function Widgets.frame(parent: Instance, name: string, color: Color3?, transparency: number?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color or COLOR.Panel
	frame.BackgroundTransparency = transparency or 0
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

--[[ A hairline. Every division in this interface is one pixel of border or
     accent — never a panel, never a card, never a drop shadow. ]]
function Widgets.rule(parent: Instance, name: string, color: Color3?): Frame
	local rule = Widgets.frame(parent, name, color or COLOR.Border, 0)
	rule.Size = UDim2.new(1, 0, 0, LAYOUT.BorderThickness)
	return rule
end

function Widgets.label(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = ""
	label.Parent = parent
	return label
end

--[[
	A dark edge round a line of text that sits straight on the world.

	The strip along the top of the screen has no plate behind it, and its quiet
	lines (the wave's number, the round's modifier, a boss's health) are greys and
	an orange picked against a dark room. In front of a sunlit stone wall they were
	the wall's own colour, and in a tester's screenshots two of the three could not
	be made out at all. On a dark screen the edge does not show.

	TextStrokeTransparency does not follow TextTransparency, so a line that fades
	out would leave its edge standing. This follows it here, off the property
	itself, so nothing that fades one of these labels has to know about the edge.
]]
local TEXT_EDGE = 0.35
function Widgets.outlined(label: TextLabel, transparency: number?): TextLabel
	local rest = transparency or TEXT_EDGE
	local function follow()
		label.TextStrokeTransparency = 1 - (1 - rest) * (1 - label.TextTransparency)
	end
	label.TextStrokeColor3 = COLOR.Background
	follow()
	label:GetPropertyChangedSignal("TextTransparency"):Connect(follow)
	return label
end

--[[ A button with no chrome of its own. Selectable by a controller from the
     moment it exists, which is the part that kept being forgotten: a screen
     whose buttons are not Selectable is a dead screen on a console, and it looks
     perfect in Studio. ]]
function Widgets.button(parent: Instance, name: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.Parent = parent
	GamepadFocus.style(button)
	return button
end

--[[ A one-pixel outline on an existing object, in the theme's border colour.
     Returned so a caller can recolour it on hover without looking it up. ]]
function Widgets.stroke(parent: GuiObject, color: Color3?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	--[[ Border, always. Every caller means an outline, and the default
	     (Contextual) strokes the TEXT of a TextButton or TextBox instead: on the
	     empty-text buttons this game builds, that was no outline at all. ]]
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color or COLOR.Border
	stroke.Thickness = thickness or LAYOUT.BorderThickness
	stroke.Parent = parent
	return stroke
end

--[[
	A full-screen click-eater.

	Every modal in this game needs one: without it a click that misses the panel
	lands on whatever is behind it — a menu button, or the trigger. A TextButton
	rather than a Frame because only a button consumes the click, and explicitly
	NOT Selectable because a full-screen one is a place the D-pad can land, where
	a single press of A would close the panel the player was trying to walk
	through.

	Full-screen means the glass. On a phone with a notch the screen it is built
	on stops short of both ends, so it hangs over (SafeArea.cover), here once
	rather than in every screen that asks for one. The panel in front of it
	stays in the safe area, where it was.
]]
function Widgets.scrim(parent: Instance, transparency: number): TextButton
	local scrim = Instance.new("TextButton")
	scrim.Name = "Scrim"
	scrim.BackgroundColor3 = COLOR.Background
	scrim.BackgroundTransparency = transparency
	scrim.BorderSizePixel = 0
	scrim.AutoButtonColor = false
	scrim.Selectable = false
	scrim.Text = ""
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.Parent = parent
	SafeArea.cover(scrim)
	return scrim
end

--[[
	The chrome every modal panel in this game wears.

	Scrim, centred panel, one-pixel outline, a title on the left, a CLOSE on the
	right, and the accent rule that separates the header from the body. Four
	screens built that same sequence by hand and no two of them agreed on the
	numbers — see UITheme.Panel for what the drift actually looked like.

	The caller supplies only what is genuinely its own: how wide it wants to be
	and what happens when the player leaves. Everything else comes from the
	theme, which is the point — a fifth screen written next month gets the same
	header without anybody having to remember what the fourth one used.

	Height is deliberately NOT set here. Every one of these screens measures its
	own content against the viewport and picks a height from that, and a default
	imposed from here would only be overwritten a frame later.
]]
--[[
	Four corner brackets on an existing frame.

	Parented to the frame and sized in offsets, so they follow it through every
	resize without anything recomputing them. Drawn OVER the content on purpose:
	a bracket that a scrolling list slides under stops reading as part of the
	panel's edge.
]]
function Widgets.brackets(frame: GuiObject, color: Color3?): ()
	local tint = color or COLOR.Accent
	local length, thickness = BRACKET.Length, BRACKET.Thickness
	--[[ Each corner is two bars, and the table is (anchor, x, y) per corner so
	     the four are one loop rather than eight hand-placed frames that drift
	     apart the first time the length changes. ]]
	local corners = {
		{ Vector2.new(0, 0), 0, 0 },
		{ Vector2.new(1, 0), 1, 0 },
		{ Vector2.new(0, 1), 0, 1 },
		{ Vector2.new(1, 1), 1, 1 },
	}
	for index, corner in corners do
		local anchor, x, y = corner[1], corner[2], corner[3]
		local horizontal = Widgets.frame(frame, "BracketH" .. index, tint, 0)
		horizontal.AnchorPoint = anchor
		horizontal.Position = UDim2.fromScale(x, y)
		horizontal.Size = UDim2.fromOffset(length, thickness)
		horizontal.ZIndex = frame.ZIndex + 6

		local vertical = Widgets.frame(frame, "BracketV" .. index, tint, 0)
		vertical.AnchorPoint = anchor
		vertical.Position = UDim2.fromScale(x, y)
		vertical.Size = UDim2.fromOffset(thickness, length)
		vertical.ZIndex = frame.ZIndex + 6
	end
end

--[[
	A band of quarantine tape — hard-edged diagonal caution stripes.

	Built from a UIGradient rather than an image, which matters for three
	reasons: it needs no uploaded asset (and this place's asset permissions are
	exactly the thing that has been failing), it cannot arrive late or moderated,
	and it rescales with whatever it is parented to instead of tiling wrong.

	The stripes are hard-edged because a gradient is not: each band is TWO
	keypoints at the same colour, one at its start and one a hair before the next
	band begins, so the interpolation between them has nowhere to go. That is
	also what caps the count — Roblox allows twenty keypoints on a ColorSequence
	and this spends two per band.
]]
--[[ How far before the next band a band's second keypoint sits. Small enough to
     read as a hard edge, large enough that two keypoints never collide into the
     same offset, which Roblox rejects outright. ]]
local STRIPE_EPSILON = 0.004

--[[ `tone` paints the tape in another colour — a boss's tier on its card, the
     Danger red of a boss wave's poster. It takes Caution's place in both spots
     Caution is used, the band's own fill and the light stripes, so the tape is
     drawn exactly as the yellow one is (the fill and the stripe colour multiply)
     and only the hue changes. Left out, this is the yellow tape it always was. ]]
function Widgets.hazardBand(parent: Instance, name: string, height: number?, tone: Color3?): Frame
	local light = tone or STRIPE.Caution
	local band = Widgets.frame(parent, name, light, STRIPE.Transparency)
	band.Size = UDim2.new(1, 0, 0, height or STRIPE.Height)

	local keys: { ColorSequenceKeypoint } = {}
	local count = STRIPE.Count
	for index = 0, count - 1 do
		local shade = if index % 2 == 0 then light else STRIPE.Dark
		local from = index / count
		local to = (index + 1) / count
		--[[ The first keypoint must sit exactly at 0 and the last exactly at 1,
		     so the epsilon is applied only to the edges that have a neighbour. ]]
		if index > 0 then
			from += STRIPE_EPSILON
		end
		if index < count - 1 then
			to -= STRIPE_EPSILON
		end
		table.insert(keys, ColorSequenceKeypoint.new(from, shade))
		table.insert(keys, ColorSequenceKeypoint.new(to, shade))
	end

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(keys)
	gradient.Rotation = STRIPE.Rotation
	gradient.Parent = band
	return band
end

--[[ The grime gradient. One call, one instance, and the panel stops being a flat
     value — see UITheme.Grime for why it is deliberately almost invisible. ]]
function Widgets.grime(frame: GuiObject): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = GRIME.Rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, GRIME.TopTransparency),
		NumberSequenceKeypoint.new(1, GRIME.BottomTransparency),
	})
	gradient.Parent = frame
	return gradient
end

export type Panel = {
	scrim: TextButton,
	frame: Frame,
	title: TextLabel,
	close: TextButton,
	rule: Frame,
}

export type PanelOptions = {
	--[[ "shutter": the body below the header is behind a roller door that rolls
	     up every time the screen opens. The shop passes it and nothing else
	     should — it is the one screen where the metaphor is literal, and a door
	     on every panel would be a door nobody notices by the third. ]]
	door: string?,
}

-- ── the rise ────────────────────────────────────────────────────────────────

--[[
	How a panel arrives: from UITheme.ShopFx.RiseFrom of its size to all of it,
	while the scrim behind it fades up from nothing to its PANEL.Scrim, and
	UI.MenuPage turns under both — a cue that sat in AudioConfig unplayed until
	this.

	Played from the panel's OWN ScreenGui switching on, not from a call in each
	screen's `open`. All twelve screens built on this panel show themselves the
	same way, by setting their ScreenGui's Enabled, so watching that one property
	from here is the whole hook: there are no twelve call sites to keep in step,
	and a thirteenth screen written next month rises without anybody having to
	remember that it should. It plays on the edge only, off to on, so a screen
	that is redrawn or re-pointed while it stays open never replays it.

	What it must never do is get in the way. Nothing is blocked while it plays:
	every button on the panel is live on the first frame, the scrim eats a stray
	click from the first frame (a TextButton does at any transparency), and a
	gamepad's first selection lands exactly where the screen put it. Closing is
	instant, as it always was — the rise is put back to rest at the moment the
	screen switches off, so the next open starts clean.

	TweenService rather than a frame loop: these screens have none, the rise is
	a single fire-and-forget beat per open, and the tweens are made once per
	panel here and replayed, so an open costs no new instance. Under Reduce
	Motion all of it is skipped and the panel is simply there; the page turn
	still plays, because a sound is not motion.
]]
local RISE_INFO = TweenInfo.new(SHOP_FX.RiseTime, MOTION.Easing, MOTION.EasingDirection)
local SCRIM_INFO = TweenInfo.new(SHOP_FX.ScrimTime, MOTION.Easing, MOTION.EasingDirection)

--[[
	The shop's door.

	A slatted shutter over everything below the header, which rolls up into the
	header on every open while the tape above it crawls one stripe, as if the
	roller were dragging it. When the bottom rail reaches the top it flashes
	AccentBright for one frame — the door hitting its stop — and the whole thing
	is gone.

	── WHY IT SLIDES INSIDE A CLIP RATHER THAN SHRINKING ───────────────────────
	The slats are one UIGradient, and a UIGradient is drawn across its frame's own
	box: shrink the frame and the nine slats squash with it, an accordion folding
	rather than a door rolling. So the DOOR is a clipping frame the size of the
	body, and the SHUTTER inside it slides up and out through the door's top edge
	at its full size. What the player sees is exactly the brief — the visible
	shutter goes from the whole body to nothing, anchored at the top — with every
	slat staying the size it was.

	It stops ShopFx.RailThickness short of the top, so the rail is still inside
	the clip, just under the tape, for the frame it flashes in.

	── ITS PLACE IN THE STACK ──────────────────────────────────────────────────
	At the panel's ZIndex + 5. Everything a screen builds on the panel takes the
	default ZIndex, so the door covers all of it; the corner brackets are at +6
	and stay crisp on top of the door, which is what keeps the panel reading as
	one object through the whole roll. A screen that wants this door must not
	give its own children a ZIndex of 6 or more.

	It is a Frame, and a Frame never takes a click, so the rows under it are as
	live while it rolls as they are after.
]]
-- In, not out: the door accelerates into its housing and stops dead at the top.
local ROLL_INFO = TweenInfo.new(SHOP_FX.ShutterTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local CRAWL_INFO = TweenInfo.new(SHOP_FX.ShutterTime, Enum.EasingStyle.Linear)

local SHUTTER_DOWN = UDim2.fromScale(0, 0)
local SHUTTER_UP = UDim2.new(0, 0, -1, SHOP_FX.RailThickness)

--[[ The rail's flash is held for this many frame-starts. A tween finishes
     wherever in the frame Roblox steps it, so hiding on the first one can land
     before the flash was ever drawn; the second always comes after at least one
     frame that showed it. ]]
local FLASH_FRAMES = 2

--[[ Roblox caps a ColorSequence at twenty keypoints and the slats spend two
     each, so this is the most there can ever be. ]]
local MAX_SLATS = 10

--[[ A slat's lit face and the groove under it, as MULTIPLIERS on the shutter's
     PanelRaised fill — a UIGradient's colour multiplies the frame's, exactly as
     the tape's does. TextPrimary leaves the face at very nearly PanelRaised and
     Border takes the groove down to about the Background black: dark metal,
     lit from above, in the panel's own colours. No new colour, and no literal
     one. ]]
local SLAT_FACE = COLOR.TextPrimary
local SLAT_GROOVE = COLOR.Border

--[[
	One stripe of the tape, as a distance in the gradient's Offset.

	The tape is STRIPE.Count bands of alternating light and dark, laid along a
	gradient turned STRIPE.Rotation degrees, so one stripe — a light band and the
	dark one after it — is 2 / Count of the gradient's length along that turned
	axis. Offset moves the gradient along the band's own width, so the same
	stripe measured that way is longer by 1 / cos(Rotation). A crawl of exactly
	that much lands the pattern on itself, which is what lets it start one stripe
	back and end at rest with nothing to snap.
]]
local TAPE_STRIPE = (2 / STRIPE.Count) / math.max(math.abs(math.cos(math.rad(STRIPE.Rotation))), 0.05)
local TAPE_BACK = Vector2.new(-TAPE_STRIPE, 0)

--[[ The slats: each one a ramp from lit face to groove, then a hard edge into
     the next — the hazard tape's STRIPE_EPSILON trick, two keypoints a slat. ]]
local function slatSequence(count: number): ColorSequence
	local keys: { ColorSequenceKeypoint } = {}
	for index = 0, count - 1 do
		local from = index / count
		local to = (index + 1) / count
		if index > 0 then
			from += STRIPE_EPSILON
		end
		if index < count - 1 then
			to -= STRIPE_EPSILON
		end
		table.insert(keys, ColorSequenceKeypoint.new(from, SLAT_FACE))
		table.insert(keys, ColorSequenceKeypoint.new(to, SLAT_GROOVE))
	end
	return ColorSequence.new(keys)
end

local SLATS = slatSequence(math.clamp(SHOP_FX.ShutterSlats, 1, MAX_SLATS))

type Door = {
	play: () -> (),
	stop: () -> (),
}

--[[ Builds the door, hidden, over `frame`'s body. `rule` is the header tape: its
     height says where the body starts and its gradient is what crawls. ]]
local function buildDoor(frame: Frame, rule: Frame, trove: any): Door
	local top = PANEL.HeaderHeight + rule.Size.Y.Offset

	local door = Widgets.frame(frame, "Door", COLOR.PanelRaised, 1)
	door.Position = UDim2.fromOffset(0, top)
	door.Size = UDim2.new(1, 0, 1, -top)
	door.ZIndex = frame.ZIndex + 5
	door.ClipsDescendants = true
	door.Visible = false

	local shutter = Widgets.frame(door, "Shutter", COLOR.PanelRaised, 0)
	shutter.Size = UDim2.fromScale(1, 1)
	shutter.Position = SHUTTER_DOWN
	local slats = Instance.new("UIGradient")
	slats.Name = "Slats"
	-- Ninety degrees runs the gradient top to bottom, so the slats lie flat.
	slats.Rotation = 90
	slats.Color = SLATS
	slats.Parent = shutter

	-- A child of the shutter, so the slats' gradient never touches it.
	local rail = Widgets.frame(shutter, "Rail", COLOR.Accent, 0)
	rail.AnchorPoint = Vector2.new(0, 1)
	rail.Position = UDim2.fromScale(0, 1)
	rail.Size = UDim2.new(1, 0, 0, SHOP_FX.RailThickness)

	local tape = rule:FindFirstChildWhichIsA("UIGradient")
	local roll = trove:add(TweenService:Create(shutter, ROLL_INFO, { Position = SHUTTER_UP }))
	local crawl = if tape
		then trove:add(TweenService:Create(tape, CRAWL_INFO, { Offset = Vector2.zero }))
		else nil

	local flash: RBXScriptConnection? = nil
	local flashFrames = 0

	local function endFlash()
		if flash then
			flash:Disconnect()
			flash = nil
		end
	end

	-- Everything back at rest and out of sight. Safe to call at any point.
	local function stop()
		roll:Cancel()
		if crawl then
			crawl:Cancel()
		end
		endFlash()
		door.Visible = false
		shutter.Position = SHUTTER_DOWN
		rail.BackgroundColor3 = COLOR.Accent
		if tape then
			tape.Offset = Vector2.zero
		end
	end

	local function onFlashFrame()
		flashFrames += 1
		if flashFrames >= FLASH_FRAMES then
			stop()
		end
	end

	--[[ Only a roll that FINISHED flashes. Cancelling fires Completed too, with
	     a different state, and a door closed mid-roll has nothing to hit. ]]
	trove:connect(roll.Completed, function(playback: Enum.PlaybackState)
		if playback ~= Enum.PlaybackState.Completed then
			return
		end
		rail.BackgroundColor3 = COLOR.AccentBright
		flashFrames = 0
		endFlash()
		flash = RunService.RenderStepped:Connect(onFlashFrame)
	end)
	trove:add(function()
		roll:Cancel()
		if crawl then
			crawl:Cancel()
		end
		endFlash()
	end)

	local function play()
		stop()
		door.Visible = true
		if tape then
			tape.Offset = TAPE_BACK
		end
		roll:Play()
		if crawl then
			crawl:Play()
		end
	end

	return { play = play, stop = stop }
end

--[[ Wires the rise (and the door, if asked for) to the ScreenGui `parent` is
     drawn in. A panel built somewhere with no ScreenGui above it yet simply does
     not rise: it is still a working panel, which is the part that matters. ]]
local function riseWith(
	parent: Instance,
	trove: any,
	scrim: TextButton,
	frame: Frame,
	rule: Frame,
	opts: PanelOptions?
)
	local screen = if parent:IsA("ScreenGui") then parent else parent:FindFirstAncestorWhichIsA("ScreenGui")
	if not screen then
		return
	end

	--[[ Its own UIScale, at rest at 1. A panel's controller never scales the
	     panel frame itself, so this is the only writer it has. ]]
	local rise = Instance.new("UIScale")
	rise.Name = "Rise"
	rise.Parent = frame

	local riseTween = trove:add(TweenService:Create(rise, RISE_INFO, { Scale = 1 }))
	local scrimTween =
		trove:add(TweenService:Create(scrim, SCRIM_INFO, { BackgroundTransparency = PANEL.Scrim }))
	local menuTween =
		trove:add(TweenService:Create(scrim, SCRIM_INFO, { BackgroundTransparency = PANEL.ScrimOverMenu }))
	local function stopTweens()
		riseTween:Cancel()
		scrimTween:Cancel()
		menuTween:Cancel()
	end
	trove:add(stopTweens)

	local function overMenu(): boolean
		local menu = Registry.find("MainMenuController")
		return menu ~= nil and menu:isOpen()
	end

	local door = if opts and opts.door == "shutter" then buildDoor(frame, rule, trove) else nil

	-- At rest: full size, full scrim, door away. What a closed panel waits in.
	local function settle()
		stopTweens()
		rise.Scale = 1
		scrim.BackgroundTransparency = if overMenu() then PANEL.ScrimOverMenu else PANEL.Scrim
		if door then
			door.stop()
		end
	end

	local function play()
		UiSound.play(AudioConfig.UI.MenuPage)
		if UiMotion.isReduced() then
			settle()
			return
		end
		stopTweens()
		rise.Scale = SHOP_FX.RiseFrom
		scrim.BackgroundTransparency = 1
		riseTween:Play()
		if overMenu() then
			menuTween:Play()
		else
			scrimTween:Play()
		end
		if door then
			door.play()
		end
	end

	--[[ Compared against what it last saw rather than trusted to fire only on a
	     change, so the same value written twice — or an on and an off landing in
	     one batch of deferred events — can never play it twice or not at all. ]]
	local shown = screen.Enabled
	trove:connect(screen:GetPropertyChangedSignal("Enabled"), function()
		local now = screen.Enabled
		if now == shown then
			return
		end
		shown = now
		if now then
			play()
		else
			settle()
		end
	end)
end

-- What CLOSE says. Widgets.fitTitle measures the same word, so the two cannot disagree.
local CLOSE_WORD = "CLOSE"

function Widgets.panel(
	parent: Instance,
	trove: any,
	titleText: string,
	onClose: () -> (),
	opts: PanelOptions?
): Panel
	local scrim = Widgets.scrim(parent, PANEL.Scrim)
	trove:connect(scrim.Activated, onClose)

	local frame = Widgets.frame(parent, "Panel", COLOR.Panel, PANEL.Transparency)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	Widgets.stroke(frame, COLOR.Border)
	--[[ The genre pass, applied once here rather than five times. Every modal in
	     the game comes through this function — the shop, the loadout screen,
	     settings, career and play — so a surface treatment added here is a
	     treatment the whole interface gets, and one that cannot drift between
	     screens because there is only one of it. ]]
	Widgets.grime(frame)
	Widgets.brackets(frame)

	--[[ Vertically centred in the header rather than sat at a fixed offset, so
	     the title and the CLOSE opposite it share a baseline no matter what the
	     header height becomes. The width leaves room for the CLOSE plus whatever
	     a screen puts beside it — the shop hangs a balance there. A screen whose
	     titles come from data, and can run long, fits each one with
	     Widgets.fitTitle below instead. ]]
	--[[ The one place per panel set in the stencil face. See UITheme.Font.Sign:
	     scoped to the line that says what the screen IS, because a battered
	     typewriter face in quantity is exhausting and at body sizes is
	     unreadable. ]]
	local title = Widgets.label(frame, "Title", FONT.Sign, TEXT.Heading, COLOR.TextPrimary)
	title.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 0)
	title.Size = UDim2.new(0.5, -LAYOUT.PanelPadding, 0, PANEL.HeaderHeight)
	title.Text = titleText
	--[[ And clear of Roblox's own buttons where the header is as high up as they
	     are, which is every page on a phone: CAREER, SHOP and PLAY were wholly
	     behind them. The title starts where they end instead. ]]
	local function clearOfRoblox()
		local insets = SafeArea.read()
		local factor = frame.AbsoluteSize.X / math.max(frame.Size.X.Offset, 1)
		local x = LAYOUT.PanelPadding
		if factor > 0 and frame.AbsolutePosition.Y / factor < insets.top then
			x = math.max(x, insets.left - frame.AbsolutePosition.X / factor + LAYOUT.PanelPadding)
		end
		title.Position = UDim2.fromOffset(math.ceil(x), 0)
	end
	trove:connect(frame:GetPropertyChangedSignal("AbsolutePosition"), clearOfRoblox)
	trove:connect(frame:GetPropertyChangedSignal("AbsoluteSize"), clearOfRoblox)

	local close = Widgets.button(frame, "Close")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
	close.Size = UDim2.fromOffset(PANEL.CloseWidth, PANEL.HeaderHeight)
	local closeLabel = Widgets.label(close, "Label", FONT.Heading, TEXT.Body, COLOR.TextSecondary)
	closeLabel.Size = UDim2.fromScale(1, 1)
	closeLabel.TextXAlignment = Enum.TextXAlignment.Right
	closeLabel.Text = CLOSE_WORD
	Widgets.hover(trove, close, closeLabel)
	trove:connect(close.Activated, onClose)

	--[[ Tape, not a rule. This was a two-pixel bright line, which is the header
	     underline of every dark app ever made. Every modal in the game comes
	     through this function, so one change here puts a band of caution stripes
	     under the title of the shop, the loadout, settings, career and play at
	     once — and it is the single loudest thing available for saying what kind
	     of game this is. ]]
	local rule = Widgets.hazardBand(frame, "HeadRule")
	rule.Position = UDim2.fromOffset(0, PANEL.HeaderHeight)

	riseWith(parent, trove, scrim, frame, rule, opts)

	return { scrim = scrim, frame = frame, title = title, close = close, rule = rule }
end

--[[
	A panel title that can run long, fitted between the panel's left edge and
	CLOSE.

	Widgets.panel sets its title at TEXT.Heading in a label half the panel
	wide, and nothing clips it, so a longer title draws on through CLOSE:
	GENERATOR 4 — FUEL PRESSURE did, by 33 reference pixels, on the 500-wide
	generator board. The screens with fixed names never come near that, and
	the shop needs the room beside its title for the balance, so the panel is
	left as it is. The two screens whose titles come from data, the generator
	board and the keypad and reader, pass every title through here with the
	width they just gave the panel, and again whenever they refit it.

	The label then runs from the left padding to two paddings short of
	CLOSE's lettering, so it is four paddings (the one before it, the one
	after CLOSE and two between, so the gap survives the scale layer drawing
	type at whole pixels at its 0.75 floor) and the word narrower than the
	panel, and a title wider than that is set smaller, measured by Roblox in
	the face it is drawn in. A title that fits keeps TEXT.Heading and looks
	exactly as it did. `clearButton` keeps it clear of CLOSE's whole button
	and a gamepad's highlight round it instead, for a screen that gives CLOSE
	the first focus (the reader): there the highlight would sit over the end
	of the headline.

	Measured rather than TextScaled under a UITextSizeConstraint: TextScaled
	wraps a long title onto two lines once the panel is narrow, and whether a
	constraint caps the size text is laid out at or the size it is drawn at
	under the scale layer's UIScale is the engine detail KillRun declines to
	bet on. GetTextSize never yields; text it cannot measure is guessed wide,
	so a failure errs small rather than into CLOSE. Never under TEXT.Tiny,
	which no title here reaches, even in a panel clamped to its narrowest.
]]
-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local TITLE_BOUND = Vector2.new(9999, 100)
-- How far GamepadFocus's highlight reaches outside a button: its 3-px margin and 3-px stroke.
local CLOSE_FOCUS_RING = 6
-- Ems a character if TextService will not answer: wider than any capital in SpecialElite.
local TITLE_GUESS = 0.75

local function inkWidth(text: string, size: number, font: Enum.Font): number?
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, TITLE_BOUND)
	end)
	return if ok and typeof(bounds) == "Vector2" then bounds.X else nil
end

function Widgets.fitTitle(title: TextLabel, text: string, width: number, clearButton: boolean?)
	-- CLOSE's lettering, as Widgets.panel draws it; the whole button, and the
	-- highlight GamepadFocus draws round it, when asked or if it cannot be measured.
	local lettering = if clearButton then nil else inkWidth(CLOSE_WORD, TEXT.Body, FONT.Heading)
	local inset = LAYOUT.PanelPadding * 4 + (lettering or PANEL.CloseWidth + CLOSE_FOCUS_RING)
	local room = width - inset
	local function measure(size: number): number
		return inkWidth(text, size, title.Font) or (utf8.len(text) or #text) * size * TITLE_GUESS
	end
	local size = TEXT.Heading
	local wide = measure(size)
	if wide > room then
		size = math.max(math.floor(size * room / wide), TEXT.Tiny)
		while size > TEXT.Tiny and measure(size) > room do
			size -= 1
		end
	end
	title.Size = UDim2.new(1, -inset, 0, PANEL.HeaderHeight)
	title.TextSize = size
	title.Text = text
end

--[[ A scrolling surface with the theme's hairline bar. Four screens wrote these
     same eight properties; two of them forgot ScrollingDirection, which is how
     a vertical list ends up draggable sideways into empty space. ]]
function Widgets.scroller(parent: Instance, name: string): ScrollingFrame
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = name
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.CanvasSize = UDim2.fromOffset(0, 0)
	scroller.ScrollBarThickness = PANEL.ScrollBarWidth
	scroller.ScrollBarImageColor3 = COLOR.Border
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.Parent = parent
	return scroller
end

--[[ A vertical list layout with even spacing. The single most repeated four
     lines in the interface. ]]
function Widgets.list(parent: Instance, padding: number?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, padding or 0)
	layout.Parent = parent
	return layout
end

--[[ Lights a label up on hover and puts it back on leave, which every clickable
     row in this interface does identically. Takes the trove so the connections
     die with the screen rather than with the process. ]]
function Widgets.hover(trove: any, button: GuiButton, label: TextLabel, color: Color3?)
	local base = label.TextColor3
	local lit = color or COLOR.AccentBright
	trove:connect(button.MouseEnter, function()
		label.TextColor3 = lit
	end)
	trove:connect(button.MouseLeave, function()
		label.TextColor3 = base
	end)
end

--[[
	The wash a list row gets under the cursor.

	Every row in this interface is a target and until now only the settings rows
	admitted it: a shop row and a loadout pick row did nothing at all on hover, so
	the same-looking row in two panels behaved differently. A near-invisible white
	at 0.88 is enough — this is a pointer confirmation, not a selection state, and
	anything stronger competes with the row that IS selected.
]]
local ROW_HOVER = 0.88

--[[ `restore` is for a list whose rows also have a RESTING fill — a selected
     shop row sits at 0.9 — because clearing to fully transparent on mouse-leave
     would wipe the selection until the next redraw. Pass the function that owns
     that state and it stays the only thing that decides it. ]]
function Widgets.rowHover(trove: any, button: GuiButton, restore: (() -> ())?)
	trove:connect(button.MouseEnter, function()
		button.BackgroundColor3 = COLOR.TextPrimary
		button.BackgroundTransparency = ROW_HOVER
	end)
	trove:connect(button.MouseLeave, function()
		if restore then
			restore()
		else
			button.BackgroundTransparency = 1
		end
	end)
end

--[[ The outline lift a raised card or entry gets under the cursor. Four screens
     wrote this same two-connection pair by hand. Returns nothing; the caller
     keeps its own reference to the stroke for the SELECTED state, which is a
     different thing and outlives the pointer. ]]
function Widgets.outlineHover(trove: any, button: GuiButton, stroke: UIStroke)
	trove:connect(button.MouseEnter, function()
		stroke.Color = COLOR.BorderBright
	end)
	trove:connect(button.MouseLeave, function()
		stroke.Color = COLOR.Border
	end)
end

return Widgets
