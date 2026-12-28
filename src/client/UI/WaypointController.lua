--!nonstrict
--[[
	WaypointController — the arrow to the room the generators opened.

	One arrow, on a ring around the crosshair, pointing at whatever the server
	has marked. It exists because "GET TO THE LOOT ROOM" is only useful to
	somebody who already knows where the loot room is, and after five generators
	across a map that size the team is very often standing somewhere they have
	never been.

	── WHY IT IS A RING ARROW AND NOT A PIN OVER THE DOOR ──────────────────────
	A BillboardGui over the room is invisible the moment a building is between
	you and it, which on a street map is most of the time and exactly when a
	player needs it. A ring arrow answers a different question — WHICH WAY do I
	turn — and it answers it from anywhere, through anything.

	It is the same geometry OverlayController's damage arrows use, and
	deliberately so: this game already teaches its players that a mark on that
	ring means "over there", and a second convention for the same idea would be a
	second thing to learn.

	── DRIVEN BY AN ATTRIBUTE, NOT AN EVENT ────────────────────────────────────
	Where to point is a Vector3 on Workspace. A survivor who joins late, dies and
	respawns, or alt-tabs back in gets the current answer for free; a remote
	fired once at the moment the gate opened would have missed all three of them.
	Nil takes the arrow down, which is how the round ending removes it.

	── EVAC ────────────────────────────────────────────────────────────────────
	The same arrow points at the Last Light flare, and two things change for it.
	It stays up until you are inside the extraction circle itself
	(GameModeConfig.Extraction.Radius) rather than the doorway-and-a-bit a room
	gets: an arrow that came down at twenty-two studs from a circle that only
	counts at fourteen told a team they had arrived while they were standing
	outside the light. And it LAUNCHES: when the label turns to EVAC the arrow
	appears on the crosshair at twice its size and flies out to its ring, then
	pulses twice — the one moment in the round it is the most important thing
	on the screen. Under Reduce Motion it fades in on its ring instead.

	"In" has a height as well. The server counts a survivor in the light only
	within RadiusHeight of the pad up or down, so a player on a balcony over it,
	or in the street under a roof it stands on, is inside the circle across the
	ground and still not in. Their arrow still comes down — a bearing to a spot
	straight overhead means nothing — but not as if they had arrived: the
	caption stays, at the bottom of its ring, to say which way and how far.
	EVAC  BELOW 18m.

	── OFF THE COUNTDOWN ───────────────────────────────────────────────────────
	The top of the ring is where WaveController's countdown sits, about 0.30 of
	the way down the screen, and from the flare to the bell the countdown is up
	the whole time and the flare is where everybody turns to look — which on a
	desktop put the chevron and EVAC  45m on the seconds themselves for the
	entire run to the light. So while the arrow or its caption crosses the countdown's ink
	(WaveController:getCountdownRect) the pair fades out, and fades back as it
	leaves. A player facing the flare needs no arrow, and the countdown is
	already saying GET TO THE FLARE. Any arrow, any countdown: the loot room's
	arrow over a breather's NEXT WAVE IN was the same mistake. The strip at the
	top of the screen gets the same answer (TopStack.bottom): on a phone the
	ring's top reaches the round clock and the cards under it, and an arrow
	pointing straight ahead at a light tower sat on Campaign's card, its
	caption on the objective line that already named the tower.

	── A CAMPAIGN ROUND ────────────────────────────────────────────────────────
	Has more to say than one spot on the map: the box, the note, the switch itself, and
	never nothing. There a sign stands over the next thing (UI/Signpost, which this
	builds, steps and answers for), and this arrow is not drawn for what the sign is
	already over. A side puzzle's loot room still gets it, in grey: it is worth the walk,
	and it is not what the team is there for. A Classic round has the sign over the next clue
	on the way to its loot room, and over the room once it is open (UI/ClueGuide), so there
	this arrow is the flare's alone. Versus has no sign, and its arrow is the one it always
	was.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local CampaignGuide = require(script.Parent.CampaignGuide)
local ClueGuide = require(script.Parent.ClueGuide)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Signpost = require(script.Parent.Signpost)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local INDICATOR = UITheme.DamageIndicator
local LAST = UITheme.LastLight
local MOTION = UITheme.Motion

local EXTRACTION = GameModeConfig.Extraction
local GA = Attributes.Game

local player = Players.LocalPlayer

--[[ A little outside the damage ring, so the two never sit on top of each other
     when something hits you from the direction you are heading. Same radius
     would make one read as the other. ]]
local RADIUS = INDICATOR.Radius + 26
local ARROW_WIDTH = 26
local ARROW_HEIGHT = 26
--[[ How far the chevron reaches either side of its centre, at its own size,
     pointing straight up, down or sideways: it is a 26 px square turned 45
     degrees off its bearing, so that is half its diagonal, 18 px. On a
     diagonal bearing it is a square standing straight and reaches half its
     side, 13. The box the countdown test puts round it is this times the
     larger of the bearing's sine and cosine, which is exactly both. ]]
local ARROW_REACH = ARROW_WIDTH / math.sqrt(2)
--[[ The caption rides just outside the arrow, on the same bearing. Far enough
     that the two do not overlap at any angle, close enough to read as one
     mark. ]]
local CAPTION_RADIUS = RADIUS + 26
local CAPTION_WIDTH = 190
-- The caption's label over the size of its type, which is the screen's to say: see sizeCaption.
local CAPTION_LEADING = 4
--[[ The caption's outline. Roblox draws a text stroke at its own transparency
     whatever the text's, so anything that fades the caption fades this with
     it — or the words go and leave their outline standing on the screen. ]]
local CAPTION_STROKE = 0.4

--[[
	How close counts as arrived.

	Inside this the arrow comes down: a mark that keeps pointing at a room you
	are standing in is a mark that says "you are lost" to somebody who is not,
	and on a ring an arrow to a target two studs away swings wildly with every
	step. Twenty-two studs is about a doorway and a bit.

	Not for EVAC, which uses the extraction circle's own radius instead — see
	arrivedAt. "Nearly there" is not "in", and only "in" counts at the bell.
]]
local ARRIVED = 22

--[[
	How far the camera sits above the body's root, which is where the server
	measures the light from: ExtractionService.inLight asks for Radius across
	the ground and RadiusHeight up or down from the HumanoidRootPart.

	The camera is locked first person on Roblox's own camera, which sits it on
	the character's head offset: 1.5 studs above the root for R6 and for an R15
	with automatic scaling, the default (2 for an R15 with scaling off), and
	half a stud either way with the pitch, from the 0.5 zoom. So the flare's
	height over the root is its height over the camera plus this, and that is
	what is held to RadiusHeight — the server's own test, not an allowance
	round it. Padding RadiusHeight by two studs both ways would have been near
	enough for a player standing over the pad and wrong for one under it: it
	hid the arrow from a player up to 3.5 studs further under the pad than the
	light reaches. A crouch lowers the camera by
	GameConfig.Survivor.CrouchCameraDrop and this leaves it out, which is 1.6
	studs at the edge of a band 20 tall.
]]
local EYE_HEIGHT = 1.5

--[[ How much of the fade is left at the far end. The arrow is never fully
     opaque — it is a hint over a horde, not a piece of the HUD — and it firms up
     as the room gets closer, which is the cheapest possible way to say "warmer".
     ]]
local FAR_TRANSPARENCY = 0.45
local NEAR_TRANSPARENCY = 0.1
--[[ The distance over which that fade happens. Beyond it the arrow sits at its
     dimmest, which on a map this size is most of the walk. ]]
local FADE_OVER = 260

local WaypointController = {}

local trove = Trove.new()

local gui: ScreenGui
local arrow: Frame
local caption: TextLabel
--[[ The arrow's size, for the EVAC launch and its two pulses. The Punch is the
     only writer of the UIScale: the launch moves its REST from double size
     down to 1, and the pulses kick on top of that. Read back, never written,
     by the test that keeps the arrow off the countdown. ]]
local arrowPunch: UiMotion.Punch
local arrowScale: UIScale

--[[ WaveController, found at start(), for where its countdown is (see
     getCountdownRect). Optional: without it nothing fades off the countdown. ]]
local wave: any = nil
-- LessonController, found at start(), for where a tip's card is. Optional in the same way.
local lesson: any = nil
local badge: any = nil

local state = {
	--[[ Whether the ring is being drawn at all. Held rather than read off
	     `gui.Enabled` so the step function can bail on one boolean rather than on
	     a property lookup plus an attribute read, every frame, for the whole of
	     every round that has no waypoint in it — which is most of them. ]]
	active = false,
	position = Vector3.zero,
	label = "",
	cinematic = false,
	-- What the caption last said, so it is rebuilt only when it changes.
	shownMetres = -1,
	shownLabel = "",
	shownSide = 0, -- 0 across the ground, 1 ABOVE, -1 BELOW: see overhead
	captionInk = -1, -- the words' width, measured when first needed: see captionInk
	captionHeight = 0, -- the caption's label, as sizeCaption last set it

	-- Where the two were last put, from the middle of the screen: see getBoxes.
	arrowX = 0,
	arrowY = 0,
	captionX = 0,
	captionY = 0,

	--[[ How far the arrow and its caption have faded off the countdown, 0 to 1,
	     and whether they were drawn last frame: marks that come back on screen
	     take the answer at once rather than fading from where they left off.
	     Then what was last written to the transparencies, so each is written
	     only when it moves — the arrow and the caption's words share one. ]]
	cover = 0,
	drawn = false,
	markAlpha = -1,
	strokeAlpha = -1,

	--[[ The EVAC launch: running from the frame the label turns to EVAC until
	     the second pulse has been kicked. `clock` counts only frames the arrow
	     is actually drawn on, so a launch nobody could see — the player already
	     standing in the circle — plays when the arrow first appears instead. ]]
	launching = false,
	launchClock = 0,
	pulses = 0,

	aside = false, -- drawn in grey, for a loot room in a Campaign round
}

--[[ How close counts as arrived for whatever the arrow is pointing at now. ]]
local function arrivedAt(label: string): number
	return if label == EXTRACTION.Label then EXTRACTION.Radius else ARRIVED
end

--[[ Inside the radius across the ground, how far the target is still over the
     body's root (above it, positive) or under it (negative) — or 0 when it is
     in reach. Always 0 for a room, which has no height to be outside of; for
     the light it is the server's own test, from the root (see EYE_HEIGHT), so
     anything but 0 is more than RadiusHeight either way. `height` is the
     target's height over the camera. ]]
local function overhead(height: number): number
	if state.label ~= EXTRACTION.Label then
		return 0
	end
	local overRoot = height + EYE_HEIGHT
	if math.abs(overRoot) <= EXTRACTION.RadiusHeight then
		return 0
	end
	return overRoot
end

--[[ The countdown's ink as WaveController reports it, or nothing while there
     is no countdown — or no WaveController to ask. ]]
local function countdownRect(): (number?, number?, number?, number?)
	if wave and typeof(wave.getCountdownRect) == "function" then
		return wave:getCountdownRect()
	end
	return nil, nil, nil, nil
end

--[[ How wide the caption's words are, in reference pixels. The label is
     CAPTION_WIDTH so any label can centre in it, and "EVAC  45m" is a quarter
     of that: tested by its label, the caption would fade off the countdown at
     twice the angle it actually crosses it. Measured once per new text (step
     forgets the old width when it writes one), and only while there is a
     countdown to keep off or a friend's mark to keep off this; a measure the
     service refuses counts as the whole label. ]]
local function captionInk(): number
	if state.captionInk < 0 then
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(
				caption.Text,
				caption.TextSize,
				FONT.Heading,
				Vector2.new(9999, 999)
			)
		end)
		state.captionInk = if ok and typeof(bounds) == "Vector2" then bounds.X else CAPTION_WIDTH
	end
	return state.captionInk
end

--[[ Whether a box `halfWidth` by `halfHeight` either side of (x, y) crosses
     the countdown's ink, given as getCountdownRect gives it. Everything is in
     reference pixels from the middle of the screen, where this layer and the
     countdown's agree. ]]
local function crosses(
	x: number,
	y: number,
	halfWidth: number,
	halfHeight: number,
	left: number,
	top: number,
	right: number,
	bottom: number
): boolean
	return x + halfWidth > left and x - halfWidth < right and y + halfHeight > top and y - halfHeight < bottom
end

-- `value` moved toward `target` by at most `step`.
local function approach(value: number, target: number, step: number): number
	if target > value then
		return math.min(value + step, target)
	end
	return math.max(value - step, target)
end

--[[ Starts the EVAC launch from the crosshair at LastLight.EvacLaunchScale. ]]
local function launch()
	state.launching = true
	state.launchClock = 0
	state.pulses = 0
	arrowPunch:settle()
	arrowPunch:setRest(if UiMotion.isReduced() then 1 else LAST.EvacLaunchScale)
end

-- Ends any launch with the arrow on its ring at its own size.
local function land()
	state.launching = false
	arrowPunch:setRest(1)
	arrowPunch:settle()
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Waypoint"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	--[[ On the crosshair's layer rather than the HUD's. It is a mark about where
	     you are looking, and under the prompt and the subtitles, which are marks
	     about what is in front of you. ]]
	gui.DisplayOrder = UITheme.DisplayOrder.Crosshair
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")

	--[[ A chevron, drawn as a square rotated 45 degrees with its lower half cut
	     off by a gradient. Cheaper and sharper than an image asset, and it
	     inherits the theme's accent rather than baking a colour into a texture.
	     ]]
	arrow = Widgets.frame(layer, "Arrow", COLOR.AccentBright, 0)
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(ARROW_WIDTH, ARROW_HEIGHT)
	arrow.Rotation = 45
	arrow.Visible = false

	local fade = Instance.new("UIGradient")
	fade.Rotation = 45
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(0.55, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = arrow

	--[[ Scales about the arrow's centre (its AnchorPoint), so the launch and the
	     pulses swell the chevron where it stands rather than from a corner. ]]
	arrowScale = Instance.new("UIScale")
	arrowScale.Parent = arrow
	arrowPunch = UiMotion.Punch.new(arrowScale)

	-- Its size and its type are sizeCaption's.
	caption = Widgets.label(layer, "Caption", FONT.Heading, UITheme.TextSize.Tiny, COLOR.AccentBright)
	caption.AnchorPoint = Vector2.new(0.5, 0.5)
	caption.TextXAlignment = Enum.TextXAlignment.Center
	caption.TextStrokeTransparency = CAPTION_STROKE
	caption.Visible = false
end

--[[ The caption at the size this screen reads its small type at, larger on a
     phone and under a thumb. The width of its words is measured again after. ]]
local function sizeCaption()
	local size = TouchLayout.smallText(TouchLayout.now())
	state.captionHeight = size + CAPTION_LEADING
	state.captionInk = -1
	caption.TextSize = size
	caption.Size = UDim2.fromOffset(CAPTION_WIDTH, state.captionHeight)
end

--[[ Reads the two attributes and decides whether there is anything to draw. The
     only thing that turns the ScreenGui on, so a map with no waypoint costs one
     attribute read per change rather than anything per frame. ]]
local function refresh()
	local wasEvac = state.active and state.label == EXTRACTION.Label
	local position = Attributes.get(Workspace, GA.WaypointPosition, nil)
	state.active = typeof(position) == "Vector3" and not state.cinematic
	state.position = if typeof(position) == "Vector3" then position else Vector3.zero
	state.label = tostring(Attributes.get(Workspace, GA.WaypointLabel, "") or "")

	gui.Enabled = state.active
	if not state.active then
		arrow.Visible = false
		caption.Visible = false
		-- The next arrow takes its answer off the countdown on its first frame.
		state.drawn = false
	end

	--[[ The label turning to EVAC is the launch — whichever of the two
	     attributes landed second, since the server writes the position and
	     then the label and a client may see them in either order. A cinematic
	     lifting over a flare that is already up counts too: the arrow is
	     arriving on this player's screen for the first time either way. ]]
	local evac = state.active and state.label == EXTRACTION.Label
	if evac and not wasEvac then
		launch()
	elseif not evac and state.launching then
		land()
	end
end

-- The accent, or grey while the sign over the Campaign's next thing has it.
local function tint(aside: boolean)
	if aside ~= state.aside then
		state.aside = aside
		local tone = if aside then COLOR.TextSecondary else COLOR.AccentBright
		arrow.BackgroundColor3 = tone
		caption.TextColor3 = tone
	end
end

local function step(dt: number)
	local signed = Signpost.step(dt, state.cinematic)
	if not state.active then
		return
	end
	if (signed and CampaignGuide.owns(state.label)) or ClueGuide.owns(state.label) then
		arrow.Visible = false
		caption.Visible = false
		state.drawn = false
		return
	end
	tint(signed)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	--[[ In a yaw-only frame. The full camera frame tilts with the view, so the
	     distance shrank and the bearing skewed as a player looked down, and the
	     arrow vanished looking at their feet with the room 100 studs away. ]]
	local cf = camera.CFrame
	local look = cf.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 1e-3 then
		-- Straight up or down: the camera's up vector is the screen's "forward".
		local up = cf.UpVector
		forward = Vector3.new(up.X, 0, up.Z) * (if look.Y < 0 then 1 else -1)
	end
	if forward.Magnitude < 1e-3 then
		return
	end
	local yaw = CFrame.lookAt(cf.Position, cf.Position + forward.Unit)
	local relative = yaw:PointToObjectSpace(state.position)
	--[[
		A target you are standing on has no direction.

		atan2(0, 0) is zero, and zero is straight ahead — so a room you have
		walked into would draw a confident arrow at the horizon in front of you,
		which is not a missing arrow but a wrong one. The horizontal magnitude is
		what matters: a loot room one floor up is still "here", and telling a
		player to walk north because of it would be worse than saying nothing.

		Same reasoning, and the same fix, as OverlayController's damage ring.
	]]
	local flat = Vector2.new(relative.X, relative.Z)
	local arrived = arrivedAt(state.label)
	--[[ Inside the radius is arrived — unless the light is still over or under
	     you (overhead). Then there is nothing for the arrow to point at but a
	     spot on the floor above or below, so it comes down, and the caption
	     stays to say which way. ]]
	local above = 0
	if flat.Magnitude < arrived then
		above = overhead(relative.Y)
		if above == 0 then
			arrow.Visible = false
			caption.Visible = false
			state.drawn = false
			return
		end
	end
	local pointing = above == 0

	--[[ The EVAC launch, on the frames the arrow is drawn. Out from the
	     crosshair to the ring on outBack while its size comes down from double,
	     the caption held back until it lands; then two pulses, the second
	     kicked as the first settles. Under Reduce Motion there is no flight and
	     no pulse — the arrow fades up where it belongs. ]]
	local radius = RADIUS
	local shown = 1
	local captionShown = state.label ~= ""
	if pointing then
		-- Stepped before the launch can kick it, so each pulse shows its peak on the frame it lands.
		arrowPunch:step(dt)
	end
	if pointing and state.launching then
		--[[ Drawn at the clock as it stands and advanced after, so the first
		     frame the arrow is seen on is the launch's first: on the crosshair,
		     at double size. ]]
		local t = state.launchClock
		state.launchClock += dt
		if UiMotion.isReduced() then
			arrowPunch:setRest(1)
			shown = UiMotion.alpha(t, FEEL.ReducedFade)
			if shown >= 1 then
				land()
			end
		else
			local a = UiMotion.alpha(t, LAST.EvacLaunchTime)
			radius = RADIUS * UiMotion.ease.outBack(a)
			if a < 1 then
				arrowPunch:setRest(UiMotion.lerp(LAST.EvacLaunchScale, 1, UiMotion.ease.outQuad(a)))
				captionShown = false
			elseif state.pulses == 0 then
				state.pulses = 1
				arrowPunch:setRest(1)
				arrowPunch:kick(LAST.EvacPulse, LAST.EvacPulseTime)
			elseif t >= LAST.EvacLaunchTime + LAST.EvacPulseTime then
				state.pulses = 2
				state.launching = false
				arrowPunch:kick(LAST.EvacPulse, LAST.EvacPulseTime)
			end
		end
	end

	arrow.Visible = pointing
	caption.Visible = captionShown

	local angle = math.atan2(relative.X, -relative.Z)
	local sin, cos = math.sin(angle), math.cos(angle)

	--[[ With no arrow the caption sits at the bottom of its ring, not on the
	     bearing: from inside the circle the bearing swings with every step,
	     and the bottom is the one part of the ring the countdown, at the top,
	     never reaches — so ABOVE and BELOW are never faded off it. ]]
	local captionX, captionY = 0, CAPTION_RADIUS
	if pointing then
		state.arrowX, state.arrowY = sin * radius, -cos * radius
		arrow.Position = UDim2.new(0.5, state.arrowX, 0.5, state.arrowY)
		arrow.Rotation = math.deg(angle) + 45
		captionX, captionY = sin * CAPTION_RADIUS, -cos * CAPTION_RADIUS
	end
	state.captionX, state.captionY = captionX, captionY
	caption.Position = UDim2.new(0.5, captionX, 0.5, captionY)

	--[[ The distance, in whole studs, under the name. It is the difference
	     between an arrow that says "that way" and one that says "that way, and
	     you are nearly there" — which is what stops a team giving up on a room
	     they cannot see yet. Over or under the light it is how far up or down
	     instead, from the root as the server measures it: EVAC  BELOW 18m from
	     a balcony over the pad. Plain words, because Oswald has no arrows. ]]
	local side = math.sign(above)
	local metres = math.floor(if pointing then flat.Magnitude else math.abs(above))
	if metres ~= state.shownMetres or state.label ~= state.shownLabel or side ~= state.shownSide then
		state.shownMetres = metres
		state.shownLabel = state.label
		state.shownSide = side
		state.captionInk = -1
		caption.Text = if side == 0
			then string.format("%s  %dm", state.label, metres)
			else string.format("%s  %s %dm", state.label, if side > 0 then "ABOVE" else "BELOW", metres)
	end

	--[[
		Off the countdown. The arrow, at its size this frame — the launch's
		double size and the pulses included — and the caption, at the width of
		its words: if either crosses the countdown's ink, the pair fades out
		over Motion.FastOut, and back over Motion.Normal once neither does. One
		mark, not two: a caption left floating where its arrow went is half an
		answer, and on a phone, facing the flare, it sat on the round clock.

		Tested on this frame's positions, which do not depend on the fade, so
		an arrow on the edge cannot flicker: at worst it holds part-faded while
		it stays there. A launch flies through the same test, so the arrow
		leaves the crosshair visible and fades as it reaches the seconds.
	]]
	local covered = false
	local left, top, right, bottom = countdownRect()
	local reach = ARROW_REACH * arrowScale.Scale * math.max(math.abs(sin), math.abs(cos))
	if left then
		if pointing then
			covered = crosses(sin * radius, -cos * radius, reach, reach, left, top, right, bottom)
		end
		if captionShown and not covered then
			covered = crosses(
				captionX,
				captionY,
				captionInk() / 2,
				state.captionHeight / 2,
				left,
				top,
				right,
				bottom
			)
		end
	end
	--[[ And off the strip at the top: the round clock and every card TopStack
	     hangs under it (the objective line, Campaign's light-tower card, a
	     boss bar), which are centred and wider than the ring, so only how far
	     up the mark reaches is asked. On a phone the ring's top reaches them:
	     walking straight at a light tower put the chevron on the card's pips
	     and its caption on the objective line, both naming what the arrow
	     points at. The caption is tested at its label's height alone, so
	     nothing is measured for it. ]]
	if not covered then
		local strip = TopStack.bottom() - camera.ViewportSize.Y / ScaleLayer.getFactor() / 2
		covered = (pointing and -cos * radius - reach < strip)
			or (captionShown and captionY - state.captionHeight / 2 < strip)
	end
	--[[ And off a wave's card, which has the countdown's place and the width of
	     the screen: walking at the objective put the arrow on the letters of
	     THEY KNOW WHERE YOU ARE, and on what the wave had paid. ]]
	if not covered and wave and typeof(wave.getCardBand) == "function" then
		local cardTop, cardFoot = wave:getCardBand()
		if cardTop then
			local up, half = -cos * radius, state.captionHeight / 2
			covered = (pointing and up + reach > cardTop and up - reach < cardFoot)
				or (captionShown and captionY + half > cardTop and captionY - half < cardFoot)
		end
	end
	-- And off the sign over a Campaign's next thing, which comes first.
	if not covered and signed then
		covered = (pointing and Signpost.meets(sin * radius, -cos * radius, reach, reach))
			or (
				captionShown and Signpost.meets(captionX, captionY, captionInk() / 2, state.captionHeight / 2)
			)
	end
	--[[ And off a tip's card, under the crosshair or on a phone at its side: LOOT ROOM and
	     its arrow, pointing back, were printed over TAKE YOUR PILLS. ]]
	if not covered and lesson then
		local tipLeft, tipTop, tipRight, tipFoot = lesson:getRect()
		-- A badge's card has the same place, and is never there together with a tip.
		if not tipLeft and badge then
			tipLeft, tipTop, tipRight, tipFoot = badge:getRect()
		end
		if tipLeft then
			covered = (
				pointing
				and crosses(sin * radius, -cos * radius, reach, reach, tipLeft, tipTop, tipRight, tipFoot)
			)
				or (
					captionShown
					and crosses(
						captionX,
						captionY,
						captionInk() / 2,
						state.captionHeight / 2,
						tipLeft,
						tipTop,
						tipRight,
						tipFoot
					)
				)
		end
	end
	local cover = if covered then 1 else 0
	if state.drawn then
		cover = approach(state.cover, cover, dt / (if covered then MOTION.FastOut else MOTION.Normal))
	end
	state.cover = cover
	state.drawn = true

	--[[ Firms up as you close. `alpha` is 1 at the far end and 0 on arrival, so
	     the arrow is dimmest exactly when the player has the least to do about
	     it. The outline goes with the words. ]]
	local alpha = math.clamp((flat.Magnitude - arrived) / FADE_OVER, 0, 1)
	local transparency = NEAR_TRANSPARENCY + (FAR_TRANSPARENCY - NEAR_TRANSPARENCY) * alpha
	local seen = shown * (1 - cover)
	transparency = 1 - (1 - transparency) * seen
	if transparency ~= state.markAlpha then
		state.markAlpha = transparency
		arrow.BackgroundTransparency = transparency
		caption.TextTransparency = transparency
	end
	local stroke = 1 - (1 - CAPTION_STROKE) * seen
	if stroke ~= state.strokeAlpha then
		state.strokeAlpha = stroke
		caption.TextStrokeTransparency = stroke
	end
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[ Hidden during a cinematic, like every other piece of the HUD. A chevron over
     a chapter card is a chevron over the one moment the game is not asking the
     player to do anything. ]]
function WaypointController:setCinematic(value: boolean)
	state.cinematic = value
	refresh()
end

--[[ Where the arrow and its caption are this frame, for whoever has to stay off
     them: boxes in reference px, four numbers each (left, top, right, bottom),
     written into `into` after the `count` that are there already. Returns how many
     there are then. A teammate's ping asks before it is given a place
     (UI/CalloutController): what a friend points at in a defence is very often
     where this arrow is pointing, and their mark was printed through its words.
     None while the pair is down, or has faded off the countdown. A Campaign's
     sign is one of them, for the same reason. ]]
function WaypointController:getBoxes(into: { number }, count: number): number
	count = Signpost.getBoxes(into, count)
	if not state.active or state.cover >= 0.5 then
		return count
	end
	local screen = TouchLayout.now()
	local function add(x: number, y: number, halfWidth: number, halfHeight: number)
		local base = count * 4
		x += screen.width / 2
		y += screen.height / 2
		into[base + 1], into[base + 2] = x - halfWidth, y - halfHeight
		into[base + 3], into[base + 4] = x + halfWidth, y + halfHeight
		count += 1
	end
	if arrow.Visible then
		local reach = ARROW_REACH * arrowScale.Scale
		add(state.arrowX, state.arrowY, reach, reach)
	end
	if caption.Visible then
		add(state.captionX, state.captionY, captionInk() / 2, state.captionHeight / 2)
	end
	return count
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function WaypointController:init()
	build()
	sizeCaption()
	trove:add(Signpost.build())
end

function WaypointController:start()
	-- Asked every frame the arrow is drawn for where the countdown is; see countdownRect.
	wave = Registry.find("WaveController")
	lesson = Registry.find("LessonController")
	badge = Registry.find("BadgeController")
	trove:add(TouchLayout.onChanged(sizeCaption))
	sizeCaption()
	trove:connect(Workspace:GetAttributeChangedSignal(GA.WaypointPosition), refresh)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.WaypointLabel), refresh)
	-- RADIO reminds a team that is getting nowhere, and the sign swells with the card.
	trove:connect(Remotes.Event.CampaignBeat.OnClientEvent, function(payload: any)
		if typeof(payload) == "table" and payload.kind == "Nudge" then
			Signpost.swell()
		end
	end)
	trove:connect(RunService.RenderStepped, step)
	--[[ Read once at boot as well as on change, so a player who joins after the
	     gate is already open sees the arrow rather than waiting for a change that
	     has already happened. ]]
	refresh()
end

function WaypointController:destroy()
	trove:destroy()
end

Registry.register("WaypointController", WaypointController)

return WaypointController
