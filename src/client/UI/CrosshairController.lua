--!nonstrict
--[[
	CrosshairController — four ticks that open with the cone of fire.

	The crosshair IS the accuracy readout. A player should never have to be told
	their spread, or learn a weapon's bloom from a wiki: the gap between the
	ticks is the cone, live, every frame. Fire an SMG on the move and it blows
	open; stop, aim, and it closes down to a point. That single behaviour teaches
	the entire accuracy model without one word of UI text.

	The gap is UITheme.Crosshair.GapPerDegree pixels per degree of half-angle,
	clamped between MinGap and MaxGap, and smoothed at SmoothSpeed so that the
	per-shot bloom steps read as a swell rather than as a stutter.

	── WHEN IT HIDES ───────────────────────────────────────────────────────────
	Aiming a scoped weapon (the scope is the aim), incapacitated or dead (a
	pistol on the floor does not get a crosshair), and during a cinematic. In
	every one of those cases the crosshair would be lying about something.

	── WHAT TAKES ITS PLACE AT A SCOPE ─────────────────────────────────────────
	A gun with a scope on it (WeaponConfig's `scope`) is aimed through it: UI/ScopeView
	draws that, and this says when the eye is there, where the bullet goes and in what
	color its middle is lit. It is the same place and the same color the crosshair has.

	── AND AT ANY OTHER SIGHT ──────────────────────────────────────────────────
	A red dot, a holo sight and a prism from the workbench (WeaponDefinition's `optic`) are
	one mark, and the four ticks beside it would be a second one. So with the gun up at the
	eye the ticks go and the sight's own mark is drawn here instead, where the crosshair
	stood: a camera takes all of a kick and the shot only a part of it, so in a burst a dot
	painted on the glass would point at a place no round goes to. The one modeled in the
	glass is dark meanwhile (Weapon/Guns/Fitted).

	── WHAT A PLAYER MAY CHANGE ────────────────────────────────────────────────
	How it looks: the colour, how long and how thick the ticks are, a dot in the
	middle, and how solid it all is (SETTINGS > CROSSHAIR, through setStyle). Never
	the gap: a spread that could be turned off would be a crosshair that no longer
	says where the next shot can go. And never the flashes: a hit, a kill and a
	headshot kill are news, told in the hitmarker's own colours.

	── COUPLING ────────────────────────────────────────────────────────────────
	WeaponController owns the spread; this reads it at call time through the
	Registry and degrades to a static cone if that method is ever missing, so a
	half-written weapon system costs the player a crosshair that does not open,
	not a client that fails to boot.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local ScaleLayer = require(script.Parent.ScaleLayer)
local ScopeView = require(script.Parent.ScopeView)
local SightMark = require(script.Parent.SightMark)

local CROSSHAIR = UITheme.Crosshair
local HITMARKER = UITheme.Hitmarker
local PA = Attributes.Player
local STATE = Enums.SurvivorState

--[[ Any weapon that pulls the FOV below this is wearing a scope rather than
     iron sights, and its own optic is the aiming reticle. The Hunting Rifle
     (aimFov 32) is the only one today; the test is on the number so a new
     scoped weapon needs no code change. ]]
local SCOPE_FOV = 45

-- How far up a gun has to be, from 0 to 1, before the eye is at its scope.
local AT_THE_EYE = 0.9
-- By when, on the way up to a sight with a mark of its own, the four ticks are gone.
local GONE_BY = 0.35
-- And how far from the middle of the screen its picture may go, as a share of the height: no kick comes near it.
local SCOPE_LIMIT = 0.25

-- Sub-pixel gap changes are not visible and are not worth a property write.
--[[ How far down the aim ray the reticle's screen position is measured. Far
     enough that the answer is the ANGLE between the camera and the aim rather
     than a parallax artefact of the two having very slightly different origins;
     any distance past a few hundred studs gives the same pixels. ]]
local AIM_PROJECT_DISTANCE = 600

--[[ The reticle may never travel further than this from the centre, in layer
     pixels. Nothing legitimate comes close — the largest recoil in the roster is
     a couple of degrees of aim — so this only ever catches a frame where the
     projection returned nonsense. ]]
local AIM_OFFSET_LIMIT = 260

-- Sub-pixel movement is not worth a property write.
local OFFSET_EPSILON = 0.25

local GAP_EPSILON = 0.15

--[[ How far apart the settings panel's picture holds the ticks: two degrees of
     cone, about what a gun has at the hip in the hands of somebody standing
     still. ]]
local SAMPLE_GAP = CROSSHAIR.MinGap + 2 * CROSSHAIR.GapPerDegree

local HIDDEN_STATES: { [string]: boolean } = {
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
	[STATE.Pinned] = true,
}

local CrosshairController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local gui: ScreenGui
--[[ The scaled content layer. The gap is a tuned pixel figure rather than a
     projection of the real cone, so scaling it keeps the reticle the same
     apparent size on every display instead of a four-pixel speck at 4K. ]]
local root: Frame
--[[ Everything the reticle is made of hangs off this, and this is what MOVES.
     The ticks stay laid out around their own centre and never learn that the
     crosshair is not at the middle of the screen. ]]
local reticle: Frame

--[[ One set of marks: the four ticks and the dot. The real crosshair is one, and
     each picture of it in the settings panel is another. ]]
type Marks = { ticks: { Frame }, dot: Frame }

local live: Marks
local samples: { Marks } = {}

--[[ How the marks look, which starts as the theme has it and is the player's to
     change. See setStyle. ]]
local style = {
	color = CROSSHAIR.Color,
	length = CROSSHAIR.Length,
	thickness = CROSSHAIR.Thickness,
	dot = false,
	transparency = CROSSHAIR.Transparency,
}

local weapons: any = nil

local state = {
	gap = CROSSHAIR.MinGap,
	appliedGap = -1,
	color = CROSSHAIR.Color,
	flashColor = CROSSHAIR.Color,
	flashUntil = 0,
	survivorState = STATE.Spectating,
	cinematic = false,
	visible = true,
	shown = true,
	-- The gun whose scope the eye could be at, or nil. See stepScope.
	scoped = nil :: any,
	-- Whether the mark of a sight is drawn just now in place of the ticks. See stepSight.
	sighted = false,
	-- Where the reticle currently sits relative to the middle of the screen, in
	-- layer pixels. Held so the Position write is skipped on a frame that did not
	-- move, which is most of them.
	offsetX = 0,
	offsetY = 0,
}

--[[ A dark edge round one tick. The ticks are pale because most of this game
     is dark, and in front of a pale stone wall in daylight the crosshair was
     the wall: a tester's screenshot has one that can only be found by knowing
     where to look. It is drawn outside the tick, so neither the tick's size nor
     the gap a player reads as the cone changes. ]]
local function edge(tick: Frame)
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.LineJoinMode = Enum.LineJoinMode.Miter
	line.Color = CROSSHAIR.EdgeColor
	line.Thickness = CROSSHAIR.EdgeThickness
	line.Parent = tick
end

--[[ Puts the player's style onto a set of marks: every size, how solid they are,
     and whether there is a dot. The edge fades with its tick, in proportion, or
     a faint crosshair would be four dark outlines round nothing. ]]
local function dress(marks: Marks)
	local solid = (1 - style.transparency) / (1 - CROSSHAIR.Transparency)
	local edgeTransparency = 1 - (1 - CROSSHAIR.EdgeTransparency) * solid
	local function finish(mark: Frame, width: number, height: number)
		mark.Size = UDim2.fromOffset(width, height)
		mark.BackgroundTransparency = style.transparency
		local line = mark:FindFirstChildOfClass("UIStroke")
		if line then
			line.Transparency = edgeTransparency
		end
	end
	for index, tick in marks.ticks do
		if index <= 2 then
			finish(tick, style.thickness, style.length)
		else
			finish(tick, style.length, style.thickness)
		end
	end
	finish(marks.dot, style.thickness, style.thickness)
	marks.dot.Visible = style.dot
end

local function paint(marks: Marks, color: Color3)
	for _, tick in marks.ticks do
		tick.BackgroundColor3 = color
	end
	marks.dot.BackgroundColor3 = color
end

local function spread(marks: Marks, gap: number)
	--[[ The ticks sit gap+half-length from centre, so the GAP is the empty space
	     the player reads as the cone, not the distance to the far end of a tick. ]]
	local offset = gap + style.length * 0.5
	local ticks = marks.ticks
	ticks[1].Position = UDim2.new(0.5, 0, 0.5, -offset)
	ticks[2].Position = UDim2.new(0.5, 0, 0.5, offset)
	ticks[3].Position = UDim2.new(0.5, -offset, 0.5, 0)
	ticks[4].Position = UDim2.new(0.5, offset, 0.5, 0)
end

--[[ The four ticks, built as one vertical and one horizontal pair, and the dot,
     round the middle of `parent`. Each tick is offset from dead centre by the
     gap, which is the only thing that moves. Made here for the real crosshair
     and for the settings panel's picture of it alike, so the picture cannot come
     to be of something else. ]]
local function makeMarks(parent: Instance): Marks
	local function mark(name: string): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BorderSizePixel = 0
		edge(frame)
		frame.Parent = parent
		return frame
	end
	local marks: Marks = { ticks = {}, dot = mark("Dot") }
	marks.dot.Position = UDim2.fromScale(0.5, 0.5)
	for index = 1, 4 do
		marks.ticks[index] = mark("Tick" .. index)
	end
	dress(marks)
	paint(marks, style.color)
	return marks
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Crosshair"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Crosshair
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	root = ScaleLayer.new(gui, "Scaled")

	reticle = Instance.new("Frame")
	reticle.Name = "Reticle"
	reticle.BackgroundTransparency = 1
	reticle.BorderSizePixel = 0
	reticle.Size = UDim2.fromScale(1, 1)
	reticle.Parent = root

	live = makeMarks(reticle)
	SightMark.build(reticle)
	trove:add(ScopeView.build(gui.Parent :: Instance))
end

local function weaponController(): any
	if weapons == nil then
		weapons = Registry.find("WeaponController") or false
	end
	return weapons or nil
end

--[[ The live cone half-angle in degrees. WeaponController publishes it; if that
     method is ever missing we fall back to the definition's hip spread, which
     is wrong while moving but never wrong enough to be worth an error. ]]
local function currentSpread(): number
	local controller = weaponController()
	if not controller then
		return 0
	end
	if typeof(controller.getSpread) == "function" then
		local ok, spread = pcall(controller.getSpread, controller)
		if ok and typeof(spread) == "number" then
			return spread
		end
	end
	if typeof(controller.getDefinition) == "function" then
		local ok, definition = pcall(controller.getDefinition, controller)
		if ok and typeof(definition) == "table" then
			return definition.spreadHip or 0
		end
	end
	return 0
end

local function shouldShow(): boolean
	if not state.visible or state.cinematic then
		return false
	end
	if HIDDEN_STATES[state.survivorState] then
		return false
	end

	local controller = weaponController()
	if controller and typeof(controller.isAiming) == "function" then
		local ok, aiming = pcall(controller.isAiming, controller)
		if ok and aiming and typeof(controller.getDefinition) == "function" then
			local gotDefinition, definition = pcall(controller.getDefinition, controller)
			if gotDefinition and typeof(definition) == "table" and definition.aimFov <= SCOPE_FOV then
				-- (A prism sees as far as some scopes do, and has its mark drawn here.)
				return definition.optic == true and not definition.scope
			end
		end
	end
	return true
end

--[[
	Puts the reticle where the bullet is actually going.

	The shot is fired along CameraController's AIM CFrame, which carries only a
	share of the recoil and none of the shake — so during a burst the aim and the
	middle of the screen are no longer the same place. A crosshair pinned to the
	centre would quietly lie about where the next round lands, which is the one
	thing a crosshair must never do.

	Projecting a far point along the aim ray and measuring how far it falls from
	the centre of the viewport turns that angular difference into pixels, exactly
	as the renderer would. The reticle drifts down under recoil and settles back,
	and that drift is also the clearest read of "you are climbing" the game has.

	In the screen's own pixels.
]]
local function aimPixels(): (number, number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0, 0
	end
	local controller = Registry.find("CameraController")
	if not controller or typeof(controller.getAimCFrame) ~= "function" then
		return 0, 0
	end
	local ok, aim = pcall(controller.getAimCFrame, controller)
	if not ok or typeof(aim) ~= "CFrame" then
		return 0, 0
	end

	local point, onScreen = camera:WorldToViewportPoint(aim.Position + aim.LookVector * AIM_PROJECT_DISTANCE)
	if not onScreen then
		return 0, 0
	end
	return point.X - camera.ViewportSize.X * 0.5, point.Y - camera.ViewportSize.Y * 0.5
end

local function aimOffset(): (number, number)
	-- Real viewport pixels out, layer pixels in: the reticle lives inside the
	-- scale layer, where an offset is multiplied by the factor before it is drawn.
	local factor = ScaleLayer.getFactor()
	local dx, dy = aimPixels()

	-- A pathological frame must not fling the reticle across the screen.
	return math.clamp(dx / factor, -AIM_OFFSET_LIMIT, AIM_OFFSET_LIMIT),
		math.clamp(dy / factor, -AIM_OFFSET_LIMIT, AIM_OFFSET_LIMIT)
end

-- What the crosshair is in just now: a hit and a kill have a color of their own for a moment.
local function colorNow(): Color3
	return if os.clock() < state.flashUntil then state.flashColor else style.color
end

--[[ The gun in hand whose scope an eye could be at: it has one, and first person is what is on the
     screen, with nothing over it, in the hands of somebody on their feet. And whether the eye
     belongs there now: the gun is up, and nobody is loading it. ]]
local function atScope(): (any, boolean)
	local controller = weaponController()
	local definition = if controller then controller:getDefinition() else nil
	if not definition or not definition.scope then
		return nil, false
	end
	if not state.visible or state.cinematic or HIDDEN_STATES[state.survivorState] then
		return nil, false
	end
	local hands = Registry.find("ViewmodelController")
	if not hands or not hands:isVisible() then
		return nil, false
	end
	local camera = Registry.find("CameraController")
	return definition,
		controller:isAiming()
			and controller:getReloadProgress() < 0
			and camera ~= nil
			and camera:getAimAlpha() >= AT_THE_EYE
end

local function stepScope(dt: number)
	local gun, wanted = atScope()
	if gun ~= state.scoped then
		-- Another gun, a menu, down: not a frame longer.
		state.scoped = gun
		ScopeView.off()
	end
	local camera = Workspace.CurrentCamera
	if not gun or not camera or not wanted and ScopeView.getShare() <= 0 then
		return
	end
	local dx, dy = aimPixels()
	local most = camera.ViewportSize.Y * SCOPE_LIMIT
	ScopeView.step(dt, wanted, math.clamp(dx, -most, most), math.clamp(dy, -most, most), colorNow(), camera)
end

--[[ Whether the eye is behind a sight that has a mark of its own, and which. The ticks are gone from
     the moment the gun comes up, and the mark is there once it is up. ]]
local function stepSight()
	local controller = weaponController()
	local definition = if controller then controller:getDefinition() else nil
	local raised = 0
	if definition and definition.optic and not definition.scope then
		local hands = Registry.find("ViewmodelController")
		local camera = Registry.find("CameraController")
		if hands and hands:isVisible() and camera then
			raised = camera:getAimAlpha()
		end
	end
	local sighted = state.shown and raised >= AT_THE_EYE
	if sighted ~= state.sighted then
		state.sighted = sighted
		SightMark.show(if sighted then SightMark.of(player, definition.id) else nil)
	end
	if sighted then
		-- Its own red, but for a player who has chosen a color, and for the flash of a hit.
		local flashes = os.clock() < state.flashUntil
		SightMark.paint(if flashes or style.color ~= CROSSHAIR.Color then colorNow() else SightMark.Color)
	end
	local ticks = raised < GONE_BY
	if live.ticks[1].Visible ~= ticks then
		for _, tick in live.ticks do
			tick.Visible = ticks
		end
	end
	live.dot.Visible = ticks and style.dot
end

local function update(dt: number)
	stepScope(dt)

	--[[ Written whenever the screen disagrees, not only when the answer changes.
	     Anything else that touches Enabled is corrected on the next frame: a
	     cutscene used to switch every screen it had hidden back on as it ended,
	     and a reticle switched on behind this cache's back stayed over a downed
	     player, or through a round's result card, until the answer next changed. ]]
	local show = shouldShow()
	state.shown = show
	if gui.Enabled ~= show then
		gui.Enabled = show
	end
	stepSight()
	if not show then
		return
	end

	--[[
		Crouching pulls the whole reticle in, not only the cone-proportional part.

		currentSpread() already carries the crouch multiplier — WeaponController
		applies it, and BallisticsService applies the same one to the shot — so the
		second term tightens on its own. What does not is MinGap, which is an
		OFFSET added to every reading rather than a floor under it, and it is most
		of the gap for a weapon that is already accurate: a rifle at 0.4 degrees of
		aim spends three of its five pixels on it. Left alone, crouching with the
		most precise gun in the game would move the reticle by two thirds of a
		pixel, which is to say by nothing.

		Scaling it by the same factor makes the reticle contract by exactly that
		factor whatever is in your hands — a rifle behaves like the SMG behaves —
		and it stays honest, because it is the same number the cone moved by.
	]]
	local floor = CROSSHAIR.MinGap
	-- A slide is braced like a crouch, and WeaponController's cone goes by the same two answers.
	local slides = Registry.find("SlideController")
	local braced = if slides
		then slides:isSliding() or slides:isCrouched()
		else Attributes.get(player, PA.IsCrouching, false)
	if braced then
		floor *= GameConfig.Survivor.CrouchSpreadMultiplier
	end
	local target = math.clamp(floor + currentSpread() * CROSSHAIR.GapPerDegree, floor, CROSSHAIR.MaxGap)
	state.gap += (target - state.gap) * math.min(dt * CROSSHAIR.SmoothSpeed, 1)

	if math.abs(state.gap - state.appliedGap) > GAP_EPSILON then
		state.appliedGap = state.gap
		spread(live, state.gap)
	end

	local wanted = colorNow()
	if wanted ~= state.color then
		state.color = wanted
		paint(live, wanted)
	end

	local dx, dy = aimOffset()
	if math.abs(dx - state.offsetX) > OFFSET_EPSILON or math.abs(dy - state.offsetY) > OFFSET_EPSILON then
		state.offsetX, state.offsetY = dx, dy
		reticle.Position = UDim2.fromOffset(dx, dy)
	end
end

local function refreshState()
	state.survivorState = Attributes.get(player, PA.State, STATE.Spectating)
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ Flashes the ticks. A kill holds longer and in the kill colour, because the
     two events have to be distinguishable without looking directly at them.

     A HEADSHOT kill flashes the headshot gold. It used to flash the same red
     as any other kill while the hitmarker drew that kill gold — two marks a
     few pixels apart disagreeing about what had just happened, on the single
     most rewarded shot in the game. The gold is the hitmarker's own
     HeadshotKillColor, so the reticle, the X, the damage number and the kill
     diamond all say it in one colour. A headshot that does not kill is still
     a hit, and still flashes as one. ]]
function CrosshairController:flash(killed: boolean, isHeadshot: boolean?)
	if killed then
		state.flashColor = if isHeadshot then HITMARKER.HeadshotKillColor else CROSSHAIR.KillColor
	else
		state.flashColor = if isHeadshot then HITMARKER.HeadshotColor else CROSSHAIR.HitColor
	end
	local duration = if killed then HITMARKER.KillDuration else HITMARKER.Duration
	state.flashUntil = os.clock() + duration
end

--[[ What each of SETTINGS > CROSSHAIR's rows does to the style, by its key in
     SettingsConfig. A length is a whole number of pixels, because that is what an
     offset is and which way half a one falls is the engine's to say. ]]
local STYLE: { [string]: (value: any) -> () } = {
	crosshairColor = function(value)
		style.color = CROSSHAIR.Colors[value] or CROSSHAIR.Color
	end,
	crosshairSize = function(value)
		style.length = math.max(math.floor(CROSSHAIR.Length * value + 0.5), 1)
	end,
	crosshairThickness = function(value)
		style.thickness = CROSSHAIR.Thicknesses[value] or CROSSHAIR.Thickness
	end,
	crosshairDot = function(value)
		style.dot = value == true
	end,
	crosshairOpacity = function(value)
		style.transparency = 1 - value
	end,
}

--[[ One of the player's choices, put onto the crosshair and onto every picture of
     it still on screen. The colour of the real one is left to the frame loop, which
     may be holding it at a flash. ]]
function CrosshairController:setStyle(key: string, value: any)
	local set = STYLE[key]
	if not set then
		return
	end
	set(value)
	dress(live)
	spread(live, state.gap)
	for _, marks in samples do
		dress(marks)
		paint(marks, style.color)
		spread(marks, SAMPLE_GAP)
	end
end

--[[ A picture of the crosshair in the middle of `parent`, as the player has it,
     drawn again by setStyle for as long as `parent` is there. ]]
function CrosshairController:sample(parent: Instance)
	local marks = makeMarks(parent)
	spread(marks, SAMPLE_GAP)
	table.insert(samples, marks)
	parent.Destroying:Once(function()
		local index = table.find(samples, marks)
		if index then
			table.remove(samples, index)
		end
	end)
end

function CrosshairController:setVisible(value: boolean)
	state.visible = value
end

function CrosshairController:setCinematic(value: boolean)
	state.cinematic = value
end

function CrosshairController:isVisible(): boolean
	return state.shown
end

--[[ How far the eye is at the scope of the gun in hand, from 0 to 1. The gun itself is out of the picture
     then: see ViewmodelController. ]]
function CrosshairController:getScope(): number
	return ScopeView.getShare()
end

-- Whether the mark of the gun's own sight is drawn here just now, and the one in its glass is not to be.
function CrosshairController:drawsDot(): boolean
	return state.sighted
end

--[[ The gap currently drawn, in pixels. ViewmodelController and any future
     laser-sight code can align to it rather than guessing. ]]
function CrosshairController:getGap(): number
	return state.gap
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function CrosshairController:init()
	build()
	spread(live, state.gap)
	refreshState()
	trove:connect(player:GetAttributeChangedSignal(PA.State), refreshState)
end

function CrosshairController:start()
	trove:connect(Remotes.Event.HitConfirmed.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		CrosshairController:flash(payload.killed == true, payload.isHeadshot == true)
	end)

	trove:connect(RunService.RenderStepped, update)
end

function CrosshairController:onInitialState(_payload: any)
	refreshState()
end

function CrosshairController:destroy()
	trove:destroy()
end

Registry.register("CrosshairController", CrosshairController)

return CrosshairController
