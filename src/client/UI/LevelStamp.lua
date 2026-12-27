--!strict
--[[
	LevelStamp — LEVEL UP's chip: LEVEL N, stencilled, slammed onto the award
	card on the first level a round crosses, and then left in the card's corner.
	It lands beside the XP that earned it and never on it: `+83 XP` counts to its
	end in the same second, and nobody saw the end of it.

	ProgressionConfig calls the first level-up "the single most important moment
	this system has", and until this the award card marked it by turning one
	line of text a brighter orange. This is the moment given a shape: a chip in
	the sign face the panels are titled in, slammed down beside the number that
	earned it, with one square shockwave off its edges and the card knocked by
	the blow — then it gets out of the way, into the top-right corner the detail
	line used to have, and stays there for as long as the card does.

	── THE STAMP, IN TIME ──────────────────────────────────────────────────────
	Seconds after play(), every one of them from UITheme.AwardFx:

	    0.00   the chip appears at StampFrom (2.4x), over where it will land
	    0.10   impact: down to StampRest (1.25, less beside a long number) on
	           inQuad. UI.LevelUp and UI.Stamp, one square shockwave, the card
	           jolts Jolt pixels
	    0.70   it has held StampHold beside the headline; now it glides to its
	           slot, shrinking to StampSlot over StampSettle
	    0.90   at rest in the corner, for good

	A round worth two levels does not stamp twice. The second crossing only
	bumps the number — a punch to BumpPunch and back, and UI.Stamp — because a
	second shockwave would say the second level was a second event, and it is
	the same round. A milestone level (ProgressionConfig.MilestoneEvery) gets a
	strip of hazard tape sliding in under the chip, at whichever crossing reached
	it, and keeps it.

	No flare cross and no confetti. Confetti is the victory's flourish and stays
	the victory's alone (Confetti.lua's own header); this has the one impact.

	── REDUCE MOTION ───────────────────────────────────────────────────────────
	The chip is simply there, in its corner, at its resting size: no slam, no
	glide, no punch, no shockwave and no jolt. UI.LevelUp is still heard once,
	because "you went up a level" is information and Reduce Motion never takes
	information away. Turned on mid-stamp, everything jumps to that same rest.

	── PURE, AND STEPPED BY ITS OWNER ──────────────────────────────────────────
	No ScreenGui and no loop. AwardController builds its card, hands it to new(),
	and steps step(dt) from its one RenderStepped. The chip, its tape and the
	shockwave are made in new() and reused by every card after; nothing here
	creates an instance once the game is running. While it moves a property is
	written only when its value changed, and at rest step() costs one test.

	The jolt is the card's, not the chip's: step() works it out and offset()
	hands it over, and the card adds it to the position it already owns —
	UiMotion.Shake's rule that nothing animates a Position it does not own.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local AWARD = UITheme.AwardFx
local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local MOTION = UITheme.Motion
local STRIPE = UITheme.Stripe
local TEXT = UITheme.TextSize

local CUE = AudioConfig.UI

local ease = UiMotion.ease
local lerp = UiMotion.lerp
local alpha = UiMotion.alpha

-- ── the chip's own measurements ─────────────────────────────────────────────

--[[ The chip's border, and how dark its fill is. Three pixels rather than the
     house hairline because this is a stamp, not a panel: the ink sits heavy on
     the edge. The fill is the dark the badges on the results poster rest on,
     so the chip reads over the bar it lands on. ]]
local BORDER = 2
local FILL = 0.15

--[[ The shockwave's stroke, from the moment of impact to the moment it is
     gone. It thins as it grows: a ring that kept its weight would read as a
     second frame flying off rather than as the blow spreading out. ]]
local SHOCK_FROM = 3
local SHOCK_TO = 1

--[[ The milestone tape: how far under the chip's border it hangs, how far it
     travels as it slides in, and how long that takes. It slides rather than
     growing, because a gradient stretched as its frame widens squeezes the
     stripes into an accordion — and it fades with the slide instead of hiding
     behind a clip, because the chip is rotated and Roblox does not clip a
     rotated frame's children (UITheme's note on the hazard tape). ]]
local BAND_GAP = 2
local BAND_SLIDE = 24
local BAND_TIME = MOTION.FastOut

--[[ A later crossing's punch, relative to wherever the chip rests: 1.25 to 1.4
     and back while it holds beside the headline, the same proportion once it is
     in its corner. ]]
local BUMP = AWARD.BumpPunch / AWARD.StampRest
local BUMP_TIME = FEEL.PunchTime

-- Over the card's own lines; the shockwave just under the chip it comes from.
local CHIP_Z = 8
local SHOCK_Z = 7

-- When each beat begins, in seconds since play().
local GLIDE_AT = AWARD.StampTime + AWARD.StampHold
local REST_AT = GLIDE_AT + AWARD.StampSettle

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 100)

--[[ How much room the words have: the chip less its border and a little air
     either side, so the widest number this game can print still sits inside
     the ink. ]]
local TEXT_ROOM = AWARD.StampWidth - BORDER * 2 - 8

local LevelStamp = {}
LevelStamp.__index = LevelStamp

--[[ The chip's border, for an owner laying its card out around the chip: the
     stroke draws outside the frame, so the chip covers StampWidth plus this on
     each side. ]]
LevelStamp.Border = BORDER

type Phase = "hidden" | "slam" | "hold" | "glide" | "rest"

export type LevelStamp = typeof(setmetatable(
	{} :: {
		chip: Frame,
		label: TextLabel,
		stroke: UIStroke,
		scale: UIScale,
		band: Frame,
		shock: Frame,
		shockStroke: UIStroke,
		jolt: UiMotion.Shake,

		-- Where it lands and where it rests, in the card's own pixels.
		centreX: number,
		centreY: number,
		landScale: number,
		slotX: number,
		slotY: number,
		slotScale: number,
		turn: number,

		phase: Phase,
		t: number,
		level: number,
		-- Whether UI.LevelUp has been heard for this card. Once, however it got here.
		heard: boolean,
		-- The os.clock() it landed, for landedAt().
		landed: number?,
		banded: boolean,
		bandPending: boolean,
		-- Seconds into a running beat, or -1 when that beat is not running.
		bandT: number,
		bumpT: number,
		shockT: number,
		joltLeft: number,
		offsetY: number,
		ink: number,

		-- What is on screen, so nothing is written twice.
		shownX: number,
		shownY: number,
		shownScale: number,
		shownTurn: number,
		shownInk: number,
		shownBand: number,
		shownShock: number,
	},
	LevelStamp
))

-- ── what is on screen ───────────────────────────────────────────────────────

local function apply(self: LevelStamp)
	local phase = self.phase
	if phase == "hidden" then
		return
	end

	local size, x, y = self.slotScale, self.slotX, self.slotY
	if phase == "slam" then
		size = lerp(AWARD.StampFrom, self.landScale, ease.inQuad(alpha(self.t, AWARD.StampTime)))
		x, y = self.centreX, self.centreY
	elseif phase == "hold" then
		size = self.landScale
		x, y = self.centreX, self.centreY
	elseif phase == "glide" then
		local glide = ease.outQuad(alpha(self.t - GLIDE_AT, AWARD.StampSettle))
		size = lerp(self.landScale, self.slotScale, glide)
		x = lerp(self.centreX, self.slotX, glide)
		y = lerp(self.centreY, self.slotY, glide)
	end
	if self.bumpT >= 0 then
		size *= lerp(BUMP, 1, ease.outQuad(alpha(self.bumpT, BUMP_TIME)))
	end

	if size ~= self.shownScale then
		self.shownScale = size
		self.scale.Scale = size
	end
	if x ~= self.shownX or y ~= self.shownY then
		self.shownX = x
		self.shownY = y
		self.chip.Position = UDim2.fromOffset(x, y)
	end
	if self.turn ~= self.shownTurn then
		self.shownTurn = self.turn
		self.chip.Rotation = self.turn
		self.shock.Rotation = self.turn
	end

	local ink = self.ink
	if ink ~= self.shownInk then
		self.shownInk = ink
		self.chip.BackgroundTransparency = 1 - ink * (1 - FILL)
		self.label.TextTransparency = 1 - ink
		self.stroke.Transparency = 1 - ink
		-- Both depend on the ink as well; -1 is never a real value, so they redraw.
		self.shownBand = -1
		self.shownShock = -1
	end

	if self.banded then
		local slide = if self.bandT >= 0 then alpha(self.bandT, BAND_TIME) else 1
		if slide ~= self.shownBand then
			self.shownBand = slide
			local band = self.band
			band.Position =
				UDim2.new(0, -BORDER - BAND_SLIDE * (1 - ease.outQuad(slide)), 1, BORDER + BAND_GAP)
			band.BackgroundTransparency = 1 - ink * slide * (1 - STRIPE.Transparency)
		end
	end

	if self.shockT >= 0 then
		local spread = alpha(self.shockT, AWARD.ShockTime)
		if spread ~= self.shownShock then
			self.shownShock = spread
			local grown = ease.outQuad(spread)
			self.shock.Size = UDim2.fromOffset(
				lerp(AWARD.StampWidth * self.landScale, AWARD.ShockWidth, grown),
				lerp(AWARD.StampHeight * self.landScale, AWARD.ShockHeight, grown)
			)
			self.shockStroke.Thickness = lerp(SHOCK_FROM, SHOCK_TO, spread)
			self.shockStroke.Transparency = 1 - ink * (1 - spread)
		end
	end
end

local function hideShock(self: LevelStamp)
	self.shockT = -1
	if self.shock.Visible then
		self.shock.Visible = false
	end
end

local function startBand(self: LevelStamp)
	self.banded = true
	self.bandPending = false
	self.bandT = if UiMotion.isReduced() then -1 else 0
	self.shownBand = -1
	self.band.Visible = true
end

--[[ The level-up being heard: once per card, whichever way the chip arrived —
     its own impact, a static chip, or Reduce Motion cutting a slam short. ]]
local function announce(self: LevelStamp)
	self.landed = os.clock()
	if not self.heard then
		self.heard = true
		UiSound.play(CUE.LevelUp)
	end
end

--[[ The blow. Everything the spec calls the impact happens on this frame: the
     two cues, the shockwave off the chip's edges, the jolt, and the tape if
     this level is a milestone. ]]
local function impact(self: LevelStamp)
	self.phase = "hold"
	announce(self)
	UiSound.play(CUE.Stamp)

	self.shockT = 0
	self.shownShock = -1
	self.shock.Position = UDim2.fromOffset(self.centreX, self.centreY)
	self.shock.Visible = true

	if UiMotion.shakeAllowed() then
		self.jolt:kick(AWARD.Jolt, AWARD.JoltTime)
		self.joltLeft = AWARD.JoltTime
	end
	if self.bandPending then
		startBand(self)
	end
end

--[[ Everything to its last frame at once: Reduce Motion arriving mid-stamp.
     The chip goes to its corner, the shockwave and the jolt simply stop, and
     the tape is down if it was owed. ]]
local function settle(self: LevelStamp)
	if self.phase == "hidden" then
		return
	end
	if self.phase == "slam" then
		announce(self)
	end
	self.phase = "rest"
	self.bumpT = -1
	hideShock(self)
	if self.bandPending then
		startBand(self)
	end
	self.bandT = -1
	self.joltLeft = 0
	self.jolt:settle()
	self.offsetY = 0
	apply(self)
end

local function setLevel(self: LevelStamp, level: number)
	self.level = level
	self.label.Text = "LEVEL " .. tostring(level)
end

-- ── construction ────────────────────────────────────────────────────────────

--[[
	Builds the chip, its tape and the shockwave inside `card`, all hidden. The
	card owns where the chip sits through layout(); nothing here knows how big
	the card is.

	The words are measured once, against the widest level this game can reach:
	the sign face is a typewriter's and runs wide, and "LEVEL 200" at Heading
	is a close thing in a 170-pixel chip. If it does not fit, every level is set
	at the size that does — never below Large — rather than the last few
	spilling over the border.
]]
function LevelStamp.new(card: Frame): LevelStamp
	local chip = Widgets.frame(card, "LevelStamp", COLOR.Background, FILL)
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Size = UDim2.fromOffset(AWARD.StampWidth, AWARD.StampHeight)
	chip.ZIndex = CHIP_Z
	chip.Visible = false
	local stroke = Widgets.edge(chip, UITheme.Shape.Piece, COLOR.Accent, BORDER)

	local label = Widgets.label(chip, "Label", FONT.Sign, TEXT.Heading, COLOR.AccentBright)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.ZIndex = CHIP_Z

	local widest = "LEVEL " .. tostring(ProgressionConfig.MaxLevel)
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(widest, TEXT.Heading, FONT.Sign, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" and bounds.X > TEXT_ROOM then
		label.TextSize = math.max(math.floor(TEXT.Heading * TEXT_ROOM / bounds.X), TEXT.Large)
	end

	local scale = Instance.new("UIScale")
	scale.Parent = chip

	--[[ The tape hangs off the chip itself, so it tilts, shrinks and glides with
	     it; the slide in apply() is its only motion of its own. ]]
	local band = Widgets.hazardBand(chip, "Milestone")
	band.Size = UDim2.new(1, BORDER * 2, 0, STRIPE.Height)
	band.Position = UDim2.new(0, -BORDER, 1, BORDER + BAND_GAP)
	band.ZIndex = CHIP_Z
	band.Visible = false
	Widgets.round(band)

	--[[ The shockwave is the card's child rather than the chip's, so the chip's
	     own scale does not multiply the size it grows to. Sized in apply(). ]]
	local shock = Widgets.frame(card, "Shockwave", COLOR.AccentBright, 1)
	shock.AnchorPoint = Vector2.new(0.5, 0.5)
	shock.ZIndex = SHOCK_Z
	shock.Visible = false
	Widgets.round(shock, UITheme.Shape.Card)
	local shockStroke = Widgets.stroke(shock, COLOR.AccentBright, SHOCK_FROM)

	return setmetatable({
		chip = chip,
		label = label,
		stroke = stroke,
		scale = scale,
		band = band,
		shock = shock,
		shockStroke = shockStroke,
		jolt = UiMotion.Shake.new(),

		centreX = 0,
		centreY = 0,
		landScale = AWARD.StampRest,
		slotX = 0,
		slotY = 0,
		slotScale = AWARD.StampSlot,
		turn = AWARD.StampRotation,

		phase = "hidden" :: Phase,
		t = 0,
		level = 0,
		heard = false,
		landed = nil,
		banded = false,
		bandPending = false,
		bandT = -1,
		bumpT = -1,
		shockT = -1,
		joltLeft = 0,
		offsetY = 0,
		ink = 1,

		shownX = math.huge,
		shownY = math.huge,
		shownScale = -1,
		shownTurn = math.huge,
		shownInk = -1,
		shownBand = -1,
		shownShock = -1,
	}, LevelStamp) :: any
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[
	Where the stamp lands and where it rests, in the card's own pixels.

	`centreX/centreY` is where the middle of the chip comes down, beside the
	headline, and `landScale` how big it is there. `slotX/slotY` is the middle of the chip once it is in its
	corner, at `slotScale`. On a phone the chip is square to the card: a tilted
	one that size clips the headline beside it.
]]
function LevelStamp.layout(
	self: LevelStamp,
	centreX: number,
	centreY: number,
	landScale: number,
	slotX: number,
	slotY: number,
	slotScale: number,
	compact: boolean
)
	self.centreX = centreX
	self.centreY = centreY
	self.landScale = landScale
	self.slotX = slotX
	self.slotY = slotY
	self.slotScale = slotScale
	self.turn = if compact then 0 else AWARD.StampRotation
	apply(self)
end

--[[ The round's first level crossed: the slam, the hold beside the headline, the
     glide into the corner. Under Reduce Motion the chip is simply placed, and
     the level-up is still heard. ]]
function LevelStamp.play(self: LevelStamp, level: number, milestone: boolean)
	if UiMotion.isReduced() then
		LevelStamp.place(self, level, milestone, true)
		return
	end
	setLevel(self, level)
	self.phase = "slam"
	self.t = 0
	self.bumpT = -1
	hideShock(self)
	self.bandPending = milestone and not self.banded
	self.chip.Visible = true
	apply(self)
end

--[[
	A later crossing in the same round: the number moves on, and the chip
	punches and is stamped again — but there is no second shockwave and no
	second LevelUp. During the slam itself only the number changes; the impact
	that is about to land is the stamp for both.
]]
function LevelStamp.bump(self: LevelStamp, level: number, milestone: boolean)
	if self.phase == "hidden" then
		LevelStamp.play(self, level, milestone)
		return
	end
	setLevel(self, level)
	if milestone and not self.banded then
		if self.phase == "slam" then
			self.bandPending = true
		else
			startBand(self)
		end
	end
	if self.phase == "slam" or UiMotion.isReduced() then
		apply(self)
		return
	end
	self.bumpT = 0
	UiSound.play(CUE.Stamp)
	apply(self)
end

--[[ The chip straight into its corner, with no slam: Reduce Motion, and a card
     drawn final because the mirror could not be trusted to count from.
     `withCue` plays UI.LevelUp, once per card. ]]
function LevelStamp.place(self: LevelStamp, level: number, milestone: boolean, withCue: boolean)
	setLevel(self, level)
	self.phase = "rest"
	self.t = REST_AT
	self.bumpT = -1
	hideShock(self)
	if milestone and not self.banded then
		startBand(self)
	end
	self.bandT = -1
	self.chip.Visible = true
	if withCue then
		announce(self)
	else
		self.landed = os.clock()
	end
	apply(self)
end

--[[ One frame. Returns whether anything is still moving; false means the chip
     is at rest (or hidden) and this call wrote nothing. ]]
function LevelStamp.step(self: LevelStamp, dt: number): boolean
	if self.phase == "hidden" then
		return false
	end
	if UiMotion.isReduced() then
		if
			self.phase ~= "rest"
			or self.bumpT >= 0
			or self.shockT >= 0
			or self.bandT >= 0
			or self.joltLeft > 0
		then
			settle(self)
		end
		return false
	end

	local moving = false
	--[[ Running beats first, so one that the impact below starts this frame is
	     drawn at its own first frame rather than a frame in. ]]
	if self.bumpT >= 0 then
		self.bumpT += dt
		if self.bumpT >= BUMP_TIME then
			self.bumpT = -1
		else
			moving = true
		end
	end
	if self.shockT >= 0 then
		self.shockT += dt
		if self.shockT >= AWARD.ShockTime then
			hideShock(self)
		else
			moving = true
		end
	end
	if self.bandT >= 0 then
		self.bandT += dt
		if self.bandT >= BAND_TIME then
			self.bandT = -1
			self.shownBand = -1
		else
			moving = true
		end
	end
	if self.joltLeft > 0 then
		self.joltLeft -= dt
		moving = true
	end
	self.offsetY = self.jolt:step(dt)

	if self.phase ~= "rest" then
		self.t += dt
		if self.phase == "slam" and self.t >= AWARD.StampTime then
			impact(self)
		end
		if self.phase == "hold" and self.t >= GLIDE_AT then
			self.phase = "glide"
		end
		if self.phase == "glide" and self.t >= REST_AT then
			self.phase = "rest"
		end
		moving = moving or self.phase ~= "rest" or self.shockT >= 0 or self.bandT >= 0 or self.joltLeft > 0
	end

	apply(self)
	return moving
end

--[[ This frame's jolt, in reference pixels down the screen, for the card to add
     to the position it already owns. 0 whenever nothing is shaking. ]]
function LevelStamp.offset(self: LevelStamp): number
	return self.offsetY
end

--[[ The os.clock() the chip landed — its impact, or the moment a static chip
     was placed — or nil while there is no chip. The card stays up at least
     AwardFx.MinShow past this. ]]
function LevelStamp.landedAt(self: LevelStamp): number?
	return if self.phase == "hidden" then nil else self.landed
end

function LevelStamp.isShown(self: LevelStamp): boolean
	return self.phase ~= "hidden"
end

--[[ How much of the chip shows, 0-1, with the card it sits on. The card fades
     in and out as a whole under Reduce Motion, and the chip goes with it. ]]
function LevelStamp.setInk(self: LevelStamp, ink: number)
	if ink == self.ink then
		return
	end
	self.ink = ink
	apply(self)
end

--[[ Gone, and forgotten: the next card starts clean. Called whenever a card is
     replaced or put away. ]]
function LevelStamp.clear(self: LevelStamp)
	self.phase = "hidden"
	self.t = 0
	self.level = 0
	self.heard = false
	self.landed = nil
	self.banded = false
	self.bandPending = false
	self.bandT = -1
	self.bumpT = -1
	self.joltLeft = 0
	self.offsetY = 0
	self.jolt:settle()
	hideShock(self)
	self.chip.Visible = false
	self.band.Visible = false
	self.shownBand = -1
	self.shownScale = -1
	self.shownX = math.huge
	self.shownY = math.huge
end

function LevelStamp.destroy(self: LevelStamp)
	LevelStamp.clear(self)
	self.chip:Destroy()
	self.shock:Destroy()
end

return LevelStamp
