--!nonstrict
--[[
	SplashFoot: what stands at the foot of the loading screen. A tip, the bar, and how to get past it.

		     TIP  Stay together. A friend can pick you up when you go down.

		LOADING                                                              64%
		==============================-------------------
		                          PRESS ANYTHING

	Quiet, and it stays where it is: the light above is what moves. The bar is the HUD's own kind,
	round and thin, warm light in dark metal. UI/SplashController says when; this draws a frame at a
	time.

	── A BAR THAT DOES NOT LIE AND DOES NOT STAND STILL ────────────────────────
	It goes to what is there (UI/SplashLoad) and never back. It is not faster than RUN, because most
	of it is there at once on a second visit and a bar that is full in its first moment is not
	one. And while a lot is on its way it creeps on, slower and slower, towards what will be there
	when that has come and never as far: so it is at most that lot ahead of the truth, and it is only
	full when everything is answered for, or when the screen has waited as long as it ever does.

	── THE TIPS ────────────────────────────────────────────────────────────────
	Shared/Config/TipConfig has the words, and says whose they are. One at a time; the old one goes
	before the new one comes, a few pixels upward, or under Reduce Motion where it stands. A tip that
	names a button is read again when the player takes up another device.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local TipConfig = require(Shared.Config.TipConfig)
local UITheme = require(Shared.Config.UITheme)

local KeyCap = require(script.Parent.KeyCap)
local RoundBar = require(script.Parent.RoundBar)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FACE = UITheme.Face
local FONT = UITheme.Font
local SHAPE = UITheme.Shape

local alpha = UiMotion.alpha
local inOutQuad, outQuad = UiMotion.ease.inOutQuad, UiMotion.ease.outQuad

-- ── sizes, in reference px ──────────────────────────────────────────────────

-- The bar: how long at most, how much of the screen, how thick.
local LONG, SHARE, THICK = 820, 0.72, 8
-- Under everything, and between the lines of it.
local MARGIN, MARGIN_LOW = 40, 14
local LOW = 620 -- a phone, by the same line as the menu's
local AIR_HINT, AIR_ROW, AIR_TIP = 10, 8, 20
-- Type, and how small it may get in real pixels on a phone.
local ROW_SIZE, ROW_LEAST = 17, 12
local TIP_SIZE, TIP_LEAST = 23, 16

-- ── times, in seconds ───────────────────────────────────────────────────────

local COME, GO = 0.7, 0.26
-- The whole bar in this long at the fastest, and at the very end in this.
local RUN, RUN_SHORT, RUSH = 3.2, 1.3, 0.45
local CREEP = 0.35 -- of what is still in front of it, a second
local CREEP_TO = 0.85 -- of the lot that is on its way
local RISE = 5 -- px a tip moves as it comes and goes

local HINT = { Desktop = "PRESS ANYTHING", Touch = "TAP TO SKIP", Gamepad = "PRESS ANYTHING" }

local METAL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(116, 110, 100)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(180, 172, 158)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 246, 232)),
})
-- Dim where it began, and nearly white at its end: a filament.
local WARM = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 92, 30)),
	ColorSequenceKeypoint.new(0.7, COLOR.Accent),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 214, 144)),
})

-- What it throws round itself: from top to bottom, and from its beginning to its end.
local SPILL_HIGH, SPILL_PAST = 6, 14 -- times the bar's height, and px past each end
local SPILL = {
	NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.9),
		NumberSequenceKeypoint.new(0.5, 0.7),
		NumberSequenceKeypoint.new(0.75, 0.9),
		NumberSequenceKeypoint.new(1, 1),
	}),
	NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.12, 0.75),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(0.94, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	}),
}

local SplashFoot = {}
SplashFoot.__index = SplashFoot

local function scheme(): string
	local input = Registry.find("InputController")
	if input and typeof(input.getScheme) == "function" then
		local ok, said = pcall(input.getScheme, input)
		if ok and typeof(said) == "string" then
			return said
		end
	end
	return "Desktop"
end

-- `under` is the frame of the screen that is clear of a notch and a home bar.
function SplashFoot.new(under: GuiObject)
	local self = setmetatable({
		clock = 0,
		come = false,
		goneAt = nil :: number?,
		run = RUN,
		shown = 0,
		rush = false,
		tips = {} :: { TipConfig.Tip },
		tip = 0,
		tipFor = 0,
		read = "", -- the scheme the tip is written for
		hintAt = nil :: number?,
		laid = "",
	}, SplashFoot)

	local layer = ScaleLayer.new(under, "Foot")
	self.layer = layer

	local tip = Widgets.label(layer, "Tip", FONT.Body, TIP_SIZE, COLOR.TextPrimary)
	tip.FontFace = FACE.Credit
	tip.RichText = true
	tip.TextWrapped = true
	tip.AnchorPoint = Vector2.new(0.5, 1)
	tip.TextXAlignment = Enum.TextXAlignment.Center
	tip.TextYAlignment = Enum.TextYAlignment.Bottom
	self.tipLabel = tip

	local row = Widgets.frame(layer, "Row", COLOR.Panel, 1)
	row.AnchorPoint = Vector2.new(0.5, 1)
	self.row = row
	local function word(name: string, side: Enum.TextXAlignment, color: Color3): TextLabel
		local label = Widgets.label(row, name, FONT.Heading, ROW_SIZE, color)
		label.FontFace = FACE.Label
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = side
		return label
	end
	self.loading = word("Loading", Enum.TextXAlignment.Left, COLOR.TextSecondary)
	self.loading.Text = "LOADING"
	self.percent = word("Percent", Enum.TextXAlignment.Right, COLOR.Accent)

	local bar = Widgets.frame(layer, "Bar", COLOR.PanelRaised, 0)
	bar.AnchorPoint = Vector2.new(0.5, 1)
	self.bar = bar
	local metal = Instance.new("UIGradient")
	metal.Rotation = 90
	metal.Color = METAL
	metal.Parent = bar
	self.edge = Widgets.edge(bar, nil, COLOR.Border)
	--[[ What falls out of it onto what is round it: soft above and below by the one gradient, and at
	     both of its ends by the other. ]]
	local spill = Instance.new("CanvasGroup")
	spill.Name = "Spill"
	spill.BackgroundTransparency = 1
	spill.BorderSizePixel = 0
	spill.AnchorPoint = Vector2.new(0, 0.5)
	spill.ZIndex = 0
	spill.Parent = bar
	local light = Widgets.frame(spill, "Light", COLOR.Accent, 0)
	light.Size = UDim2.fromScale(1, 1)
	for index, keys in SPILL do
		local soft = Instance.new("UIGradient")
		soft.Rotation = if index == 1 then 90 else 0
		soft.Transparency = keys
		soft.Parent = if index == 1 then spill else light
	end
	self.spill = spill
	-- White, for its gradient to be the color.
	self.fill = RoundBar.fill(bar, "Fill", Color3.new(1, 1, 1), 2)
	local warm = Instance.new("UIGradient")
	warm.Color = WARM
	warm.Parent = self.fill

	local hint = Widgets.label(layer, "Hint", FONT.Heading, ROW_SIZE, COLOR.TextSecondary)
	hint.FontFace = FACE.Label
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	self.hint = hint

	self:_layout()
	self:_draw()
	return self
end

function SplashFoot:_layout()
	local size = self.layer.AbsoluteSize
	local factor = ScaleLayer.getFactor()
	local laid = string.format("%d %d %.3f", size.X, size.Y, factor)
	if laid == self.laid then
		return
	end
	self.laid = laid
	local wide, high = size.X / factor, size.Y / factor
	local safe = SafeArea.read()

	local small = math.max(ROW_SIZE, math.ceil(ROW_LEAST / factor))
	local letters = math.max(TIP_SIZE, math.ceil(TIP_LEAST / factor))
	self.loading.TextSize, self.percent.TextSize, self.hint.TextSize = small, small, small
	self.tipLabel.TextSize = letters

	local long = math.floor(math.min(LONG, wide * SHARE) + 0.5)
	local up = math.max(if high < LOW then MARGIN_LOW else MARGIN, safe.titleSafeY)
	local line = small + 4
	local function at(piece: GuiObject, width: number, height: number)
		piece.Position = UDim2.new(0.5, 0, 1, -up)
		piece.Size = UDim2.fromOffset(width, height)
		up += height
	end
	at(self.hint, long, line)
	up += AIR_HINT
	at(self.bar, long, THICK)
	up += AIR_ROW
	at(self.row, long, line)
	up += AIR_TIP
	-- Room for two lines, which is what the longest takes where a tablet is shared with another app.
	at(self.tipLabel, math.floor(math.min(wide - MARGIN * 2, LONG * 1.2)), letters * 2 + 8)
	self.tipRest = self.tipLabel.Position
	self.aspect = long / THICK
	self.fill.Size = RoundBar.size(self.shown, self.aspect)
end

-- It comes up out of the dark. `short` is for a screen that is only there for two seconds.
function SplashFoot:show(short: boolean)
	self.come = true
	self.run = if short then RUN_SHORT else RUN
end

--[[ The tips of this visit, in their order. The first one that can be read is up from now on, and
     is what this answers. ]]
function SplashFoot:setTips(tips: { TipConfig.Tip }): string?
	self.tips = tips
	self.tip = 0
	return self:_nextTip()
end

function SplashFoot:_write(tip: TipConfig.Tip, mode: string): boolean
	local key = if tip.action and mode ~= "Touch" then KeyCap.words(tip.action, mode) else ""
	--[[ What is pushed in is called PRESS WHEEL on a cap. In a sentence that says press already it is
	     the MOUSE WHEEL: there is nothing round the word to say which wheel. ]]
	key = string.gsub(string.gsub(key, "^PRESS WHEEL$", "the MOUSE WHEEL"), "^PRESS ", "the ")
	local said = TipConfig.read(tip, mode, key)
	if not said then
		return false
	end
	-- A key may be one of the three signs RichText reads as its own.
	said = string.gsub(string.gsub(string.gsub(said, "&", "&amp;"), "<", "&lt;"), ">", "&gt;")
	local ink = COLOR.AccentBright
	self.tipLabel.Text = string.format(
		'<font face="Oswald" color="rgb(%d,%d,%d)">%s</font>  %s',
		math.round(ink.R * 255),
		math.round(ink.G * 255),
		math.round(ink.B * 255),
		TipConfig.Label,
		said
	)
	self.read = mode
	return true
end

function SplashFoot:_nextTip(): string?
	local mode = scheme()
	for _ = 1, #self.tips do
		self.tip = self.tip % #self.tips + 1
		if self:_write(self.tips[self.tip], mode) then
			self.tipFor = 0
			return self.tips[self.tip].id
		end
	end
	self.tips = {}
	self.tipLabel.Text = ""
	return nil
end

-- A press gets past it from now on, and that is said.
function SplashFoot:offerSkip()
	self.hintAt = self.hintAt or self.clock
end

-- To the end now, whatever is missing.
function SplashFoot:complete()
	self.rush = true
end

function SplashFoot:isFull(): boolean
	return self.shown >= 1
end

--[[ It goes with the lamp, and as it is: full if everything came, and if somebody was through the
     screen before that, not. ]]
function SplashFoot:leave()
	self.goneAt = self.goneAt or self.clock
end

--[[ One frame. `share` is how much is there, and `coming` how much will be when what is being
     fetched has come. ]]
function SplashFoot:step(dt: number, share: number, coming: number)
	self.clock += dt
	if not self.come then
		return
	end
	self.since = (self.since or 0) + dt
	self:_layout()

	local shown = self.shown
	local limit = if self.rush then 1 else share
	-- On its way out it stands as it is.
	local moves = not self.goneAt
	if moves and shown < limit then
		local fastest = dt / (if self.rush then RUSH else self.run)
		-- Easing into where it is going, so that it does not bump against it.
		local ease = if self.rush then fastest else (limit - shown) * 5 * dt + 0.03 * dt
		shown = math.min(shown + math.min(fastest, ease), limit)
	elseif moves and limit < 1 then
		local reach = math.min(share + (coming - share) * CREEP_TO, 0.99)
		shown += math.max(reach - shown, 0) * (1 - math.exp(-CREEP * dt))
	end
	self.shown = shown

	if #self.tips > 0 then
		--[[ With the bar all but full the screen is about to go, and nobody could read another one:
		     the one that is up stays. ]]
		local last = self.shown >= 0.9 and self.tipFor < TipConfig.Hold - TipConfig.Change
		self.tipFor = if last
			then math.min(self.tipFor + dt, TipConfig.Hold - TipConfig.Change - 0.01)
			else self.tipFor + dt
		if self.tipFor >= TipConfig.Hold and not self.goneAt then
			self:_nextTip()
		else
			local mode = scheme()
			if mode ~= self.read and not self:_write(self.tips[self.tip], mode) then
				self:_nextTip()
			end
		end
	end
	self:_draw()
end

function SplashFoot:_draw()
	local there = if self.come then inOutQuad(alpha(self.since or 0, COME)) else 0
	if self.goneAt then
		there *= 1 - alpha(self.clock - self.goneAt, GO)
	end
	local clear = 1 - there

	self.fill.Size = RoundBar.size(self.shown, self.aspect)
	self.spill.Position = UDim2.new(0, -SPILL_PAST, 0.5, 0)
	self.spill.Size = UDim2.new(self.shown, SPILL_PAST * 2, SPILL_HIGH, 0)
	self.fill.BackgroundTransparency = clear
	self.spill.GroupTransparency = clear
	self.bar.BackgroundTransparency = clear
	self.edge.Transparency = 1 - (1 - SHAPE.EdgeRest) * there
	self.loading.TextTransparency = clear
	self.percent.TextTransparency = clear
	local percent = string.format("%d%%", math.floor(self.shown * 100 + 1e-4))
	if self.percent.Text ~= percent then
		self.percent.Text = percent
	end

	local ink, lift = 0, 0
	if #self.tips > 0 then
		local come = alpha(self.tipFor, TipConfig.Change)
		local go = alpha(self.tipFor - (TipConfig.Hold - TipConfig.Change), TipConfig.Change)
		ink = come * (1 - go) * there
		lift = if UiMotion.isReduced() then 0 else (1 - outQuad(come)) * RISE - go * go * RISE
	end
	self.tipLabel.TextTransparency = 1 - ink
	self.tipLabel.Position = self.tipRest + UDim2.fromOffset(0, lift)

	local hint = if self.hintAt then alpha(self.clock - self.hintAt, 0.6) * there else 0
	self.hint.TextTransparency = 1 - hint * 0.85
	if self.hintAt then
		local text = HINT[scheme()] or HINT.Desktop
		if self.hint.Text ~= text then
			self.hint.Text = text
		end
	end
end

function SplashFoot:destroy()
	self.layer:Destroy()
end

return SplashFoot
