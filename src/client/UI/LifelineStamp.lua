--!strict
--[[
	LifelineStamp — SAVED, stamped on the screen of the people in a rescue.
	Built into LifelineController's layer and stepped from its loop; it owns no
	ScreenGui and no loop of its own.

	── ONE STAMP, TWO PLACES ───────────────────────────────────────────────────
	The same slab says both halves of a rescue, and where it lands says which:

	  YOU SAVED SOMEBODY  at Lifeline.StampY (0.63), exactly where the REVIVE
	                      hold bar you were watching has just emptied
	                      (PromptController draws it there). The line under
	                      SAVED is their name, in their colour, and under that
	                      what it was worth: +40 XP, +$25. It is the server's
	                      figure, already paid, and there is no line for nothing.
	  SOMEBODY SAVED YOU  at Lifeline.CreditY (0.58), where YOU ARE DOWN was,
	                      or just over it on touch and on a phone
	                      (OverlayController's status card). The line reads BY
	                      and their name, in their colour, and holds a little
	                      longer — it is the one moment in a round the game says
	                      thank you on somebody else's behalf.

	The line under SAVED is Heading at Small and never Tiny: it is the part of
	the stamp that matters, and at the phone's 0.75 floor Tiny is nine real
	pixels.

	── HOW IT LANDS ────────────────────────────────────────────────────────────
	A Background slab with round corners inside a 2 px Accent line, tilted three
	degrees like a rubber stamp (level on a phone, where a tilt across a narrow
	screen reads as a mistake). It slams down from Lifeline.StampFrom to 1 over
	StampTime on inQuad — slow at first and fast at the end, which is how a stamp
	hits paper rather than how a card floats in — with UI.Saved under it. Then it
	holds, and fades.

	It never queues. A new stamp replaces the one on screen, which is the screen
	contract's rule for anything personal: the newest thing that happened to YOU
	is the one worth reading. Under REDUCE MOTION it fades in and out with no
	slam; the sound and the words are the same.

	── PERFORMANCE ─────────────────────────────────────────────────────────────
	Six Instances, built once. A stamp measures its lines when it starts —
	a handful of times a round — and its step writes a property only when its
	value has changed, and nothing at all when no stamp is up.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local UITheme = require(Shared.Config.UITheme)

local Stage = require(script.Parent.Stage)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FEEL = UITheme.Feel
local FONT = UITheme.Font
local LIFE = UITheme.Lifeline
local TEXT = UITheme.TextSize

local CUE = AudioConfig.UI

local WORD = "SAVED"

--[[ Room inside the box: either side of the longer line, and above SAVED and
     below the name. Enough that the 2 px box never touches a glyph even at the
     top of the slam. ]]
local PAD_X = 16
local PAD_Y = 6
-- The name line's box, a little taller than its type so descenders clear the edge.
local SUB_HEIGHT = TEXT.Small + 4
local HEIGHT = PAD_Y + TEXT.Heading + SUB_HEIGHT + PAD_Y
-- And how much taller it is with a third line, for what it was worth.
local WORTH_HEIGHT = TEXT.Small + 2
--[[ Never narrower than this, so a short name ("BY JO") still gets a stamp
     rather than a tag. ]]
local MIN_WIDTH = 132

-- One line, as wide as it likes: GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 200)

local LifelineStamp = {}

local slab: Frame? = nil
local box: UIStroke
local scaler: UIScale
local word: TextLabel
local sub: TextLabel
local worth: TextLabel

-- SAVED's own width, measured the first time a stamp needs it. It never changes.
local wordWidth = -1

local live = false
local clock = 0
local hold = 0
-- When the stamp is down and readable: the end of the slam, or of the fade in.
local landAt = 0
local reducedRun = false
-- What was last written, so a stamp holding still writes nothing.
local shownAlpha = -1
local shownScale = -1

--[[ A line's width at a size, in the reference pixels the layer is drawn in.
     A conservative guess if the service refuses: every face this measures
     runs under 0.6 em a glyph. ]]
local function textWidth(text: string, font: Enum.Font, size: number): number
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" then
		return bounds.X
	end
	return #text * size * 0.6
end

--[[ Every part of the stamp at one visibility, 0 to 1. The slab rests at
     Lifeline.StampSlabAlpha (a transparency, like every alpha in the theme),
     so a stamp at full strength still lets the scene through a little. ]]
local function paint(alpha: number)
	local frame = slab
	if not frame or alpha == shownAlpha then
		return
	end
	shownAlpha = alpha
	local clear = 1 - alpha
	frame.BackgroundTransparency = 1 - (1 - LIFE.StampSlabAlpha) * alpha
	box.Transparency = clear
	word.TextTransparency = clear
	sub.TextTransparency = clear
	worth.TextTransparency = clear
end

local function setScale(value: number)
	if slab and value ~= shownScale then
		shownScale = value
		scaler.Scale = value
	end
end

--[[ Builds the stamp, hidden, into `parent` — LifelineController's scaled
     layer. Once. ]]
function LifelineStamp.build(parent: Instance)
	local frame = Widgets.frame(parent, "Saved", COLOR.Background, 1)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, LIFE.StampY)
	frame.Size = UDim2.fromOffset(MIN_WIDTH, HEIGHT)
	frame.Visible = false
	slab = frame

	box = Widgets.edge(frame, UITheme.Shape.Tile, COLOR.Accent, LIFE.Stroke)
	box.Transparency = 1

	-- Scales from the slab's centre, which is its anchor, so the slam lands in place.
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	scaler = scale

	word = Widgets.label(frame, "Word", FONT.Stencil, TEXT.Heading, COLOR.TextPrimary)
	word.Position = UDim2.fromOffset(0, PAD_Y)
	word.Size = UDim2.new(1, 0, 0, TEXT.Heading)
	word.TextXAlignment = Enum.TextXAlignment.Center
	word.Text = WORD
	word.TextTransparency = 1

	sub = Widgets.label(frame, "Name", FONT.Heading, TEXT.Small, COLOR.TextPrimary)
	sub.Position = UDim2.fromOffset(0, PAD_Y + TEXT.Heading)
	sub.Size = UDim2.new(1, 0, 0, SUB_HEIGHT)
	sub.TextXAlignment = Enum.TextXAlignment.Center
	sub.TextTransparency = 1

	worth = Widgets.label(frame, "Worth", FONT.Heading, TEXT.Small, COLOR.AccentBright)
	worth.Position = UDim2.fromOffset(0, PAD_Y + TEXT.Heading + SUB_HEIGHT - 2)
	worth.Size = UDim2.new(1, 0, 0, WORTH_HEIGHT)
	worth.TextXAlignment = Enum.TextXAlignment.Center
	worth.TextTransparency = 1
end

--[[
	Stamps SAVED with `line` under it, in `tone`, centred at `y` (a fraction of
	the screen's height) and held `seconds` once it has landed. Replaces any
	stamp already up, from its first frame. `reward` is the third line, or "".
]]
function LifelineStamp.show(line: string, tone: Color3, y: number, seconds: number, reward: string)
	local frame = slab
	if not frame then
		return
	end
	reducedRun = UiMotion.isReduced()
	live = true
	clock = 0
	hold = seconds
	landAt = if reducedRun then FEEL.ReducedFade else LIFE.StampTime

	sub.Text = line
	sub.TextColor3 = tone
	worth.Text = reward
	worth.Visible = reward ~= ""
	if wordWidth < 0 then
		wordWidth = textWidth(WORD, FONT.Stencil, TEXT.Heading)
	end
	local width = math.max(
		wordWidth,
		textWidth(line, FONT.Heading, TEXT.Small),
		if reward ~= "" then textWidth(reward, FONT.Heading, TEXT.Small) else 0
	)
	frame.Size = UDim2.fromOffset(
		math.max(math.ceil(width) + PAD_X * 2, MIN_WIDTH),
		HEIGHT + (if reward ~= "" then WORTH_HEIGHT else 0)
	)
	frame.Position = UDim2.fromScale(0.5, y)
	frame.Rotation = if Stage.isCompact() then 0 else LIFE.StampRotation
	frame.Visible = true

	shownAlpha = -1
	if reducedRun then
		setScale(1)
		paint(0)
	else
		-- Full strength from the first frame: a stamp is already ink when it is in the air.
		setScale(LIFE.StampFrom)
		paint(1)
	end
	UiSound.play(CUE.Saved)
end

--[[ Advances the stamp. Returns whether one is up; false costs nothing. ]]
function LifelineStamp.step(dt: number): boolean
	if not live then
		return false
	end
	clock += dt
	local fadeAt = landAt + hold
	if clock >= fadeAt + LIFE.StampFade then
		LifelineStamp.clear()
		return false
	end

	if reducedRun then
		setScale(1)
	else
		-- inQuad: the stamp falls slowly and lands hard.
		local a = UiMotion.ease.inQuad(UiMotion.alpha(clock, LIFE.StampTime))
		setScale(UiMotion.lerp(LIFE.StampFrom, 1, a))
	end

	local alpha = 1
	if reducedRun and clock < landAt then
		alpha = UiMotion.alpha(clock, landAt)
	elseif clock >= fadeAt then
		alpha = 1 - UiMotion.alpha(clock - fadeAt, LIFE.StampFade)
	end
	paint(alpha)
	return true
end

-- Whether a stamp is up. The controller's loop asks before it decides it is idle.
function LifelineStamp.isActive(): boolean
	return live
end

--[[ Takes the stamp down at once. For a cinematic, the menu, a round ending —
     and the end of its own fade. ]]
function LifelineStamp.clear()
	live = false
	local frame = slab
	if frame and frame.Visible then
		frame.Visible = false
	end
	paint(0)
	setScale(1)
end

return LifelineStamp
