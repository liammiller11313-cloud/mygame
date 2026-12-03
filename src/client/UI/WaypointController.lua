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
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local INDICATOR = UITheme.DamageIndicator
local LAST = UITheme.LastLight
local TEXT = UITheme.TextSize

local EXTRACTION = GameModeConfig.Extraction
local GA = Attributes.Game

local player = Players.LocalPlayer

--[[ A little outside the damage ring, so the two never sit on top of each other
     when something hits you from the direction you are heading. Same radius
     would make one read as the other. ]]
local RADIUS = INDICATOR.Radius + 26
local ARROW_WIDTH = 26
local ARROW_HEIGHT = 26
--[[ The caption rides just outside the arrow, on the same bearing. Far enough
     that the two do not overlap at any angle, close enough to read as one
     mark. ]]
local CAPTION_RADIUS = RADIUS + 26
local CAPTION_WIDTH = 190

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
     down to 1, and the pulses kick on top of that. ]]
local arrowPunch: UiMotion.Punch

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

	--[[ The EVAC launch: running from the frame the label turns to EVAC until
	     the second pulse has been kicked. `clock` counts only frames the arrow
	     is actually drawn on, so a launch nobody could see — the player already
	     standing in the circle — plays when the arrow first appears instead. ]]
	launching = false,
	launchClock = 0,
	pulses = 0,
}

--[[ How close counts as arrived for whatever the arrow is pointing at now. ]]
local function arrivedAt(label: string): number
	return if label == EXTRACTION.Label then EXTRACTION.Radius else ARRIVED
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
	local size = Instance.new("UIScale")
	size.Parent = arrow
	arrowPunch = UiMotion.Punch.new(size)

	caption = Widgets.label(layer, "Caption", FONT.Heading, TEXT.Tiny, COLOR.AccentBright)
	caption.AnchorPoint = Vector2.new(0.5, 0.5)
	caption.Size = UDim2.fromOffset(CAPTION_WIDTH, TEXT.Tiny + 4)
	caption.TextXAlignment = Enum.TextXAlignment.Center
	caption.TextStrokeTransparency = 0.4
	caption.Visible = false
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

local function step(dt: number)
	if not state.active then
		return
	end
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
	if flat.Magnitude < arrived then
		arrow.Visible = false
		caption.Visible = false
		return
	end

	--[[ The EVAC launch, on the frames the arrow is drawn. Out from the
	     crosshair to the ring on outBack while its size comes down from double,
	     the caption held back until it lands; then two pulses, the second
	     kicked as the first settles. Under Reduce Motion there is no flight and
	     no pulse — the arrow fades up where it belongs. ]]
	local radius = RADIUS
	local shown = 1
	local captionShown = state.label ~= ""
	-- Stepped before the launch can kick it, so each pulse shows its peak on the frame it lands.
	arrowPunch:step(dt)
	if state.launching then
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

	arrow.Visible = true
	caption.Visible = captionShown

	local angle = math.atan2(relative.X, -relative.Z)
	local sin, cos = math.sin(angle), math.cos(angle)

	arrow.Position = UDim2.new(0.5, sin * radius, 0.5, -cos * radius)
	arrow.Rotation = math.deg(angle) + 45

	caption.Position = UDim2.new(0.5, sin * CAPTION_RADIUS, 0.5, -cos * CAPTION_RADIUS)

	--[[ Firms up as you close. `alpha` is 1 at the far end and 0 on arrival, so
	     the arrow is dimmest exactly when the player has the least to do about
	     it. ]]
	local alpha = math.clamp((flat.Magnitude - arrived) / FADE_OVER, 0, 1)
	local transparency = NEAR_TRANSPARENCY + (FAR_TRANSPARENCY - NEAR_TRANSPARENCY) * alpha
	transparency = 1 - (1 - transparency) * shown
	arrow.BackgroundTransparency = transparency
	caption.TextTransparency = transparency
	--[[ The distance, in whole studs, under the name. It is the difference
	     between an arrow that says "that way" and one that says "that way, and
	     you are nearly there" — which is what stops a team giving up on a room
	     they cannot see yet. ]]
	local metres = math.floor(flat.Magnitude)
	if metres ~= state.shownMetres or state.label ~= state.shownLabel then
		state.shownMetres = metres
		state.shownLabel = state.label
		caption.Text = string.format("%s  %dm", state.label, metres)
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

-- ── lifecycle ───────────────────────────────────────────────────────────────

function WaypointController:init()
	build()
end

function WaypointController:start()
	trove:connect(Workspace:GetAttributeChangedSignal(GA.WaypointPosition), refresh)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.WaypointLabel), refresh)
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
