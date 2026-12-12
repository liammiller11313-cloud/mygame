--!strict
--[[
	ServiceTag — a player's level as a graded chip, and the callsign beside it.

	Every surface that says who somebody is — the debrief rows, RANKS, the menu
	nameplate, CAREER's banner, a teammate's nametag — draws the same three facts
	the same way: the LEVEL as a number in a box whose shape is the grade
	(RecordConfig.gradeFor), the CALLSIGN or earned TITLE they wear, and the
	ACCENT it is drawn in. This file is that one way. It owns no ScreenGui and no
	loop and draws nothing until asked: a screen hands it a parent and gets a chip
	back, or hands it a player and gets the three facts back.

	── IT READS ATTRIBUTES AND NOTHING ELSE ────────────────────────────────────
	FL_Level, FL_Callsign and FL_Accent are Player attributes (Shared/Net/
	Attributes), published by ProfileService for every player and replicated to
	every client for free. So a chip for somebody else costs no request, and a
	player who has not published a level yet — still loading — reads as level 1,
	WICK, which is what they are about to be anyway.

	── A TITLE IS RESOLVED BEFORE A CALLSIGN ───────────────────────────────────
	The callsign slot holds a pass callsign OR an earned title (RecordConfig).
	Titles are looked up first, here, rather than through
	ProgressionConfig.getReward's fall-through, so nothing drawn from this file
	depends on that fall-through existing, and a title can never come back
	without its mark. The mark is RecordConfig.EarnedMark; nothing here spells it.

	── THE CHIP ────────────────────────────────────────────────────────────────
	The level in FONT.Heading at TextSize.Tiny, in a box as tall as the caller
	asks (UITheme.ServiceTag has one height per surface) and as wide as the number
	needs — max(MinWidth, text + Pad), measured with TextService, so a "1" and a
	"188" are both snug and every chip of the same level is the same width
	everywhere. The style comes from UITheme.ServiceTag.Grades by grade id:

	  stroke    a UIStroke outline (WICK, CANDLE, TORCH; LANTERN round its fill)
	  fill      a solid box (LANTERN and up); transparent otherwise
	  barAbove  a bar over the box (LIGHTHOUSE, DAYBREAK)
	  barBelow  a bar under it (DAYBREAK)

	Shape carries the grade as well as colour, so it still reads for a player who
	cannot tell the oranges apart. The bars sit OUTSIDE the box, one stroke clear
	of it: the box is always exactly the height asked for, and a barred chip is
	taller only by its insignia. A UIStroke in Border mode is drawn outside the
	box too (see Widgets.stroke), so the two never land on each other — and no
	grade has both.

	── CALLED WITH A DOT ───────────────────────────────────────────────────────
	Like ScaleLayer and Widgets. Screens that must not add a top-level local reach
	this through Registry, and a module found that way is easily called with a
	colon — which would hand the module itself in as the player and draw nothing,
	silently. So every entry point drops a leading ServiceTag, and a chip's own
	functions drop a leading chip; both spellings work.

	── WHAT IT DOES NOT DO ─────────────────────────────────────────────────────
	It never animates. A chip changes when its level does and fades when its
	owner says so (chip.fade), and that is all: whether a promotion deserves a
	moment is the screen's decision — the debrief deliberately draws the level a
	player brought into the round and leaves the award card to stamp the new one.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local TAG = UITheme.ServiceTag
local TEXT = UITheme.TextSize
local PA = Attributes.Player

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 100)
--[[ A figure's width in ems if TextService will not answer. Oswald's figures
     run under it, so a chip drawn on the fallback is a hair wide, never clipped. ]]
local FALLBACK_EM = 0.6

--[[ One grade's look. Every field but `text` is optional: a style with no
     `fill` is an outline on nothing, and one with no `stroke` is a plain box. ]]
type GradeStyle = {
	fill: Color3?,
	stroke: Color3?,
	text: Color3,
	barAbove: Color3?,
	barBelow: Color3?,
}

--[[ Read by grade id, which a frozen literal cannot be indexed by in strict
     mode without help. audit.py checks every RecordConfig grade has an entry
     with a `text`, so the fallback below is for a theme edited mid-session. ]]
local GRADES = (TAG.Grades :: any) :: { [string]: GradeStyle }
-- WICK's look, for a grade the theme has no style for.
local FALLBACK_STYLE: GradeStyle = table.freeze({ stroke = COLOR.TextDim, text = COLOR.TextSecondary })

export type Tag = {
	level: number,
	gradeIndex: number,
	grade: RecordConfig.Grade,
	--[[ What to draw in the callsign slot: "◆ LIFELINE", "STEADY HAND", or ""
	     for somebody wearing nothing. ]]
	title: string,
	-- Whether `title` is an earned title (RecordConfig) rather than a pass callsign.
	earned: boolean,
	-- The worn accent's colour, or nil for none.
	accent: Color3?,
}

export type Chip = {
	frame: Frame,
	set: (...any) -> (),
	getWidth: (...any) -> number,
	destroy: (...any) -> (),
	fade: (...any) -> (),
}

local ServiceTag = {}

--[[ Widths by text. At most MaxLevel distinct strings exist, and a list of a
     hundred rows asks for the same few over and over. Only real measurements
     are kept: a fallback is retried the next time. ]]
local widths: { [string]: number } = {}

local function textWidth(text: string): number
	local cached = widths[text]
	if cached then
		return cached
	end
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, TEXT.Tiny, FONT.Heading, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" then
		widths[text] = bounds.X
		return bounds.X
	end
	return #text * TEXT.Tiny * FALLBACK_EM
end

--[[ A level made safe to draw: a non-number or NaN is 1 (a player still
     loading), and anything else is a whole level on the curve. ]]
local function levelOf(value: any): number
	if typeof(value) ~= "number" or value ~= value then
		return 1
	end
	return math.clamp(math.floor(value), 1, ProgressionConfig.MaxLevel)
end

local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

--[[ RichText's three reserved characters. No callsign or title has one today;
     the day one does, it draws as itself instead of breaking the whole line. ]]
local function escape(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- ── reading ─────────────────────────────────────────────────────────────────

--[[
	The three facts for a player, or nil when `target` is not a Player.

	`level` is always a usable number (1 while loading), `title` is always a
	string ("" for nothing worn), and `accent` is nil when no accent is worn — so
	a caller draws what it gets without checking each field.
]]
function ServiceTag.read(target: any, extra: any?): Tag?
	if target == ServiceTag then
		target = extra
	end
	if typeof(target) ~= "Instance" or not target:IsA("Player") then
		return nil
	end

	local level = levelOf(target:GetAttribute(PA.Level))
	local gradeIndex, grade = RecordConfig.gradeFor(level)

	local title, earned = "", false
	local callsign = target:GetAttribute(PA.Callsign)
	if typeof(callsign) == "string" and callsign ~= "" then
		local earnedTitle = RecordConfig.getTitle(callsign)
		if earnedTitle then
			title, earned = RecordConfig.EarnedMark .. earnedTitle.label, true
		else
			local reward = ProgressionConfig.getReward("Callsign", callsign)
			if reward then
				title = reward.label
			end
		end
	end

	local accent: Color3? = nil
	local accentId = target:GetAttribute(PA.Accent)
	if typeof(accentId) == "string" and accentId ~= "" then
		local reward = ProgressionConfig.getReward("Accent", accentId)
		if reward then
			accent = reward.color
		end
	end

	return {
		level = level,
		gradeIndex = gradeIndex,
		grade = grade,
		title = title,
		earned = earned,
		accent = accent,
	}
end

--[[
	The worn title as RichText, ready to drop into a line: the label in the
	accent, else in `color`, else in whatever colour the label it lands in
	already has; at `size` when one is given (for a line that mixes sizes). ""
	for nobody, or for somebody wearing nothing — so a caller can test for that
	and draw its own placeholder, the way CAREER says NO CALLSIGN.
]]
function ServiceTag.titleText(tag: any, size: any, color: any?, extra: any?): string
	if tag == ServiceTag then
		tag, size, color = size, color, extra
	end
	if typeof(tag) ~= "table" or typeof(tag.title) ~= "string" or tag.title == "" then
		return ""
	end
	local tint: Color3? = if typeof(tag.accent) == "Color3"
		then tag.accent
		elseif typeof(color) == "Color3" then color
		else nil
	local open = ""
	if tint then
		open ..= string.format(' color="%s"', hex(tint))
	end
	if typeof(size) == "number" and size > 0 then
		open ..= string.format(' size="%d"', math.floor(size + 0.5))
	end
	local text = escape(tag.title)
	if open == "" then
		return text
	end
	return string.format("<font%s>%s</font>", open, text)
end

--[[
	Calls `fn(tag)` whenever any of the three attributes changes on `target`,
	and returns the function that stops it. Not called on connect: a caller
	draws once from read() and is told about changes after that.

	The three are published together on a join and on a claim, so a change is
	deferred to the end of the frame and the three arrive as one call rather
	than three redraws. Safe to stop more than once, and from inside `fn`.
]]
function ServiceTag.watch(target: any, fn: any, extra: any?): () -> ()
	if target == ServiceTag then
		target, fn = fn, extra
	end
	if typeof(target) ~= "Instance" or not target:IsA("Player") or typeof(fn) ~= "function" then
		return function() end
	end
	local live = true
	local queued = false
	local connections: { RBXScriptConnection } = {}

	local function deliver()
		queued = false
		if live then
			fn(ServiceTag.read(target))
		end
	end
	local function changed()
		if live and not queued then
			queued = true
			task.defer(deliver)
		end
	end
	for _, name in { PA.Level, PA.Callsign, PA.Accent } do
		table.insert(connections, target:GetAttributeChangedSignal(name):Connect(changed))
	end

	return function()
		live = false
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end
end

-- ── the chip ────────────────────────────────────────────────────────────────

--[[
	A chip `height` tall (UITheme.ServiceTag.Height when not given) in `parent`,
	showing level 1 until set. Position it through `frame`; leave its size to
	it — set() writes the width the level needs.

	  frame       the box; bars hang outside it
	  set(level?) shows a level (nil reads as 1) and restyles for its grade
	  getWidth()  the box's width in px, for whatever is laid out after it
	  fade(t)     0 is as styled, 1 is invisible, for a chip in the world that
	              comes and goes with distance
	  destroy()   takes the whole chip away
]]
function ServiceTag.chip(parent: any, height: any, extra: any?): Chip
	if parent == ServiceTag then
		parent, height = height, extra
	end
	local tall: number = if typeof(height) == "number" and height > 0 then height else TAG.Height

	local frame = Widgets.frame(parent, "ServiceTag", COLOR.Panel, 1)
	frame.Size = UDim2.fromOffset(TAG.MinWidth, tall)

	local stroke = Widgets.stroke(frame, COLOR.TextDim, TAG.Stroke)
	stroke.Enabled = false

	local above = Widgets.frame(frame, "BarAbove", COLOR.Accent, 0)
	above.Position = UDim2.fromOffset(0, -(TAG.BarHeight + TAG.Stroke))
	above.Size = UDim2.new(1, 0, 0, TAG.BarHeight)
	above.Visible = false

	local below = Widgets.frame(frame, "BarBelow", COLOR.Accent, 0)
	below.Position = UDim2.new(0, 0, 1, TAG.Stroke)
	below.Size = UDim2.new(1, 0, 0, TAG.BarHeight)
	below.Visible = false

	local label = Widgets.label(frame, "Level", FONT.Heading, TEXT.Tiny, COLOR.TextSecondary)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center

	local shown = 0
	local width = TAG.MinWidth
	local faded = 0
	local style: GradeStyle = FALLBACK_STYLE

	--[[ Every transparency at once. Each part rests fully opaque or (a box with
	     no fill) fully clear, so the fade is the transparency itself. ]]
	local function paintAlpha()
		frame.BackgroundTransparency = if style.fill then faded else 1
		stroke.Transparency = faded
		label.TextTransparency = faded
		above.BackgroundTransparency = faded
		below.BackgroundTransparency = faded
	end

	local chip: Chip
	chip = {
		frame = frame,
		set = function(first: any?, second: any?)
			local level = levelOf(if first == chip then second else first)
			if level == shown then
				return
			end
			shown = level
			local text = tostring(level)
			label.Text = text
			width = math.max(TAG.MinWidth, math.ceil(textWidth(text)) + TAG.Pad)
			frame.Size = UDim2.fromOffset(width, tall)

			local _, grade = RecordConfig.gradeFor(level)
			style = GRADES[grade.id] or FALLBACK_STYLE
			frame.BackgroundColor3 = style.fill or COLOR.Panel
			stroke.Enabled = style.stroke ~= nil
			stroke.Color = style.stroke or COLOR.TextDim
			-- Never nil into TextColor3, which throws inside whichever screen is building.
			label.TextColor3 = style.text or FALLBACK_STYLE.text
			above.Visible = style.barAbove ~= nil
			above.BackgroundColor3 = style.barAbove or COLOR.Accent
			below.Visible = style.barBelow ~= nil
			below.BackgroundColor3 = style.barBelow or COLOR.Accent
			paintAlpha()
		end,
		getWidth = function(): number
			return width
		end,
		fade = function(first: any?, second: any?)
			local amount = if first == chip then second else first
			local clean = if typeof(amount) == "number" and amount == amount
				then math.clamp(amount, 0, 1)
				else 0
			if clean == faded then
				return
			end
			faded = clean
			paintAlpha()
		end,
		destroy = function()
			frame:Destroy()
		end,
	}
	chip.set(1)
	return chip
end

Registry.register("ServiceTag", ServiceTag)

return ServiceTag
