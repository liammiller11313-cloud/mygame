--!strict
--[[
	ServiceTag — a player's level as a graded chip, the callsign beside it, and
	their card under both.

	Every surface that says who somebody is — the debrief rows, RANKS, the menu
	nameplate, CAREER's banner, a teammate's nametag, BACKPACK, the PARTY page —
	draws the same facts the same way: the LEVEL as a number in a box whose shape
	is the grade (RecordConfig.gradeFor), the CALLSIGN or earned TITLE they wear,
	and the ACCENT it is drawn in. This file is that one way. It owns no ScreenGui
	and no loop and draws nothing until asked: a screen hands it a parent and gets
	a chip back, or hands it a player and gets the facts back.

	── THE CARD ────────────────────────────────────────────────────────────────
	One line of what somebody has done, for a list with room for a line under a
	name:

	    3 CAMPAIGNS WON · 14 MARKS · FAVORITE M4A1

	The marks are the ones their SERVICE RECORD counts, and the weapon is the one
	most of their kills are with. It is a line of type on a row that was there
	already, with nothing to open and nothing to press for it, so it is the same
	with a mouse and with a finger. BACKPACK has it for the people in the round
	with you and the PARTY page for the people in the lobby.

	── IT READS ATTRIBUTES AND NOTHING ELSE ────────────────────────────────────
	FL_Level, FL_Callsign, FL_Accent and the card's three are Player attributes
	(Shared/Net/Attributes), published by ProfileService for every player and
	replicated to every client for free. So a chip or a card for somebody else
	costs no request, and a player who has not published a level yet — still
	loading — reads as level 1, WICK, which is what they are about to be anyway,
	with nothing on their card.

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
local WeaponConfig = require(Shared.Config.WeaponConfig)

local TouchLayout = require(script.Parent.TouchLayout)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local TAG = UITheme.ServiceTag
local TEXT = UITheme.TextSize
local PA = Attributes.Player

-- The card's three.
local WINS_ATTRIBUTE = PA.CampaignWins
local MARKS_ATTRIBUTE = PA.Marks
local WEAPON_ATTRIBUTE = PA.FavouriteWeapon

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
	-- The card: 0, 0 and "" until there is something to put on it.
	campaignWins: number,
	marks: number,
	weapon: string, -- the favourite's name in capitals, as the shop has it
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

-- A count made safe to print: whole, and 0 for anything that is not a number.
local function countOf(value: any): number
	if typeof(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, 999_999)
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
     the day one does, or somebody's name does, it draws as itself instead of
     breaking the whole line. ]]
local function escape(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

-- ── reading ─────────────────────────────────────────────────────────────────

--[[
	The facts for a player, or nil when `target` is not a Player.

	`level` is always a usable number (1 while loading), `title` is always a
	string ("" for nothing worn), `accent` is nil when no accent is worn, and the
	card's three are always there to be read — so a caller draws what it gets
	without checking each field. A favourite this build has no weapon for is
	nothing, not an id printed at somebody.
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

	local weaponId = target:GetAttribute(WEAPON_ATTRIBUTE)
	local weapon = if typeof(weaponId) == "string" then WeaponConfig.get(weaponId) else nil

	return {
		level = level,
		gradeIndex = gradeIndex,
		grade = grade,
		title = title,
		earned = earned,
		accent = accent,
		campaignWins = countOf(target:GetAttribute(WINS_ATTRIBUTE)),
		marks = countOf(target:GetAttribute(MARKS_ATTRIBUTE)),
		weapon = if weapon then string.upper(weapon.displayName) else "",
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
	The card as one line, "3 CAMPAIGNS WON · 14 MARKS · FAVORITE M4A1", or "" for
	somebody with nothing on theirs yet. What there is none of is left out rather
	than counted at nought. The weapon goes last because the end is what a narrow
	list cuts, and half a weapon's name still says which.
]]
function ServiceTag.cardText(tag: any, extra: any?): string
	if tag == ServiceTag then
		tag = extra
	end
	if typeof(tag) ~= "table" then
		return ""
	end
	local parts: { string } = {}
	local wins, marks = countOf(tag.campaignWins), countOf(tag.marks)
	if wins > 0 then
		table.insert(parts, string.format("%d CAMPAIGN%s WON", wins, if wins == 1 then "" else "S"))
	end
	if marks > 0 then
		table.insert(parts, string.format("%d MARK%s", marks, if marks == 1 then "" else "S"))
	end
	if typeof(tag.weapon) == "string" and tag.weapon ~= "" then
		table.insert(parts, "FAVORITE " .. tag.weapon)
	end
	return table.concat(parts, " · ")
end

--[[
	Calls `fn(tag)` whenever any of the attributes read() reads changes on
	`target`, and returns the function that stops it. Not called on connect: a
	caller draws once from read() and is told about changes after that.

	They are published together on a join and on a claim, so a change is
	deferred to the end of the frame and arrives as one call rather than a
	redraw for each. Safe to stop more than once, and from inside `fn`.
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
	for _, name in { PA.Level, PA.Callsign, PA.Accent, WINS_ATTRIBUTE, MARKS_ATTRIBUTE, WEAPON_ATTRIBUTE } do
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

-- ── a name in a list ────────────────────────────────────────────────────────

--[[
	Puts a tag on a name that is already in a list: the chip in front of `label`,
	which moves over to make room for it, and the worn title after the name on
	the same line. `label` holds the plain name, placed and sized, and anchored
	at its top left; `room` is how wide the three of them may be, when that is
	more than the name had to itself. Drawn once: a list draws its rows again
	when watch() says so.
]]
function ServiceTag.wear(label: any, tag: any, room: any?, extra: any?)
	if label == ServiceTag then
		label, tag, room = tag, room, extra
	end
	if typeof(label) ~= "Instance" or typeof(tag) ~= "table" then
		return
	end
	local at: UDim2 = label.Position
	local size: UDim2 = label.Size
	if typeof(room) == "number" then
		size = UDim2.new(0, room, size.Y.Scale, size.Y.Offset)
	end
	local chip = ServiceTag.chip(label.Parent, TAG.HeightSmall)
	chip.set(tag.level)
	chip.frame.AnchorPoint = Vector2.new(0, 0.5)
	chip.frame.Position = at + UDim2.new(0, 0, size.Y.Scale / 2, size.Y.Offset / 2)

	local over = UDim2.fromOffset(chip.getWidth() + TAG.Gap, 0)
	label.Position = at + over
	label.Size = size - over
	local title = ServiceTag.titleText(tag, TEXT.Small, COLOR.TextSecondary)
	if title ~= "" then
		label.RichText = true
		label.Text = escape(label.Text) .. "  " .. title
	end
end

--[[
	The card as a label in `parent`, or nil for somebody with nothing on theirs.
	In TextSize.Small wherever `room` (reference px) holds it, smaller where it
	does not, down to Tiny, and cut at its end past that. The caller places it.
]]
function ServiceTag.card(parent: any, tag: any, room: any, extra: any?): TextLabel?
	if parent == ServiceTag then
		parent, tag, room = tag, room, extra
	end
	local text = ServiceTag.cardText(tag)
	if text == "" or typeof(room) ~= "number" then
		return nil
	end
	local size = TouchLayout.fitText(text, FONT.Body, room, TEXT.Small, TEXT.Tiny)
	local label = Widgets.label(parent, "Card", FONT.Body, size, COLOR.TextDim)
	label.Size = UDim2.fromOffset(room, TEXT.Small + 2)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = text
	return label
end

Registry.register("ServiceTag", ServiceTag)

return ServiceTag
