--!nonstrict
--[[
	ServiceRecord — the service record, drawn in CAREER's right column.

	Everything the game counts about a player, as ladders they can see themselves
	climbing, and the titles those ladders earn: the campaigns they have escaped,
	their personal bests, the lifetime counters, and their kills by class of
	weapon with the gun they reach for most. Each of those is a section with a
	heading of its own (RecordConfig.Ladders' `group`), and what is short comes
	first. It is the other half of the right column: CAREER shows the pass or
	this, never both, in the same rect, under one footer toggle that
	CareerController owns. A UI module rather than a controller, the way
	ShopFloor is: it owns no ScreenGui, no open and close, and no loop. CAREER
	hands it a parent and its trove, places its root, and asks it to redraw.

	── IT DECIDES NOTHING ───────────────────────────────────────────────────────
	Every number is read off ProgressionController's mirror of the lifetime row
	(getLifetime) and turned into marks and titles by RecordConfig, the same
	functions the server's title check uses. Wearing a title sends the existing
	SetWornReward request and draws nothing until the attribute comes back, the
	same as wearing a pass callsign from the tier list this view replaces. An
	owner holds every title by derivation (the server's own rule), so every row
	is wearable for one, and nothing is written for them.

	── WHAT IS BANKED AND WHAT IS NOT ───────────────────────────────────────────
	The values and the bars are lifetime: banked. While a round is live the
	five counters a round moves one kill at a time (RecordConfig.LiveStats) gain
	a dim "+14 PENDING" after the value, from pendingRound().live — this round's
	own count, which the record will not hold until the round ends. Dim and
	named, because a number the player could lose by leaving must not read like
	one they have.

	── THE ROWS ─────────────────────────────────────────────────────────────────
	A ladder row is 46 reference px: the caption and how many of its rungs are
	reached, the value under it with the next rung right-aligned beside it, and
	a 4-px bar from the last rung reached to the next. The next-rung text is
	given exactly the room the value leaves (measured with TextService), so the
	two can never draw over each other; on a window narrower than a phone it
	truncates instead. A personal best and the favourite weapon are one line, the
	name on the left and the number on the right, with a dash until there is one:
	they have nowhere to climb to, so they have no bar. Title rows are the pass's
	rows in shape — a mark down the left edge, the name, the state on the right —
	at the touch height on a phone, because a finger tapping the wrong title
	wears the wrong title.

	── IT FILLS IN ──────────────────────────────────────────────────────────────
	Whenever the record comes on screen its bars fill from empty, CareerStagger
	apart, like the quest bars beside it (ShopFloor.fillIn). A redraw heading to
	the same number leaves a fill alone; one with a new number writes over it.
	Under Reduce Motion the bars are simply there.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local GameConfig = require(Shared.Config.GameConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local GoalBook = require(script.Parent.GoalBook)
local ShopFloor = require(script.Parent.ShopFloor)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local RECORD = UITheme.Record
local TEXT = UITheme.TextSize

local player = Players.LocalPlayer

-- ── layout, in reference pixels ─────────────────────────────────────────────

local PAD = LAYOUT.PanelPadding

--[[ Rows stop short of the scroller's bar, as the pass's rows do, so the bar
     never sits on top of a row's right-hand text. ]]
local ROW_INSET = PANEL.ScrollBarWidth + 2

--[[ The ladder row, top to bottom inside RECORD.RowHeight (46): the caption's
     caps run about y 7-15, the value's 20-36 with its commas' tails to about
     40, and the bar takes 40-44. Measured against the Roboto Condensed file in
     the lane's port, so each line clears the next. ]]
local CAPTION_TOP = 4
local CAPTION_HEIGHT = TEXT.Tiny + 2
local VALUE_TOP = 16
local VALUE_HEIGHT = TEXT.Large + 2
local BAR_TOP = RECORD.RowHeight - RECORD.BarHeight - 2

--[[ A title row's split: the name on the left, the state on the right. At the
     narrowest phone (a 375-px row) "◆ GUARDIAN ANGEL" needs 128 px of 196 and
     "999 / 1,000 SHOTGUN KILLS" 157 of 159. ]]
local NAME_SHARE = 0.55

--[[ A best's one line, and the favourite weapon's. Its name takes what it needs
     and the number has the rest, so nothing but "CLASSIC ROCKET LAUNCHER ·
     12,345 KILLS" on that same narrowest phone is ever cut short. ]]
local FACT_HEIGHT = 30

-- What a best or a favourite reads as before there is one.
local NOTHING_YET = "—"

--[[ How much of the caption row the counts may take, right-aligned: the
     column caption (THE PASS / SERVICE RECORD) has the rest. "127 OF 127 MARKS ·
     26 OF 26 TITLES" is 208 px and the narrowest phone column offers 228. ]]
local COUNTS_SHARE = 0.6

--[[ A unit's singular, for "1 MORE VICTORY". A ladder added without a line
     here says "1 MORE <UNITS>", which is clumsy rather than wrong. INFECTED and
     WAVE are their own singulars. ]]
local SINGULAR = table.freeze({
	ESCAPES = "ESCAPE",
	ROUNDS = "ROUND",
	VICTORIES = "VICTORY",
	SPECIALS = "SPECIAL",
	BOSSES = "BOSS",
	HEADSHOTS = "HEADSHOT",
	REVIVES = "REVIVE",
	WEEKS = "WEEK",
	["PISTOL KILLS"] = "PISTOL KILL",
	["SMG KILLS"] = "SMG KILL",
	["RIFLE KILLS"] = "RIFLE KILL",
	["SHOTGUN KILLS"] = "SHOTGUN KILL",
	["SNIPER KILLS"] = "SNIPER KILL",
	["LMG KILLS"] = "LMG KILL",
	["MELEE KILLS"] = "MELEE KILL",
	["HEAVY KILLS"] = "HEAVY KILL",
})

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 100)
--[[ A Roboto Condensed character's width in ems if TextService will not
     answer: over its figures and capitals, so the room left beside a value
     measured on the fallback is a little short, never overlapping. ]]
local FALLBACK_EM = 0.6
--[[ Widths kept by size and text. Live counts make new strings every few
     seconds of a round, so the cache is emptied rather than left to grow. ]]
local MEASURE_CACHE_LIMIT = 256

local ServiceRecord = {}
ServiceRecord.__index = ServiceRecord

export type Options = {
	--[[ The CAREER footer's message line, the one place this screen says why
	     a tap did nothing. ]]
	say: (text: string, color: Color3) -> (),
	--[[ How tall the column caption row is. The counts share it. ]]
	captionHeight: number,
}

-- ── small helpers ───────────────────────────────────────────────────────────

local function progression()
	return Registry.find("ProgressionController")
end

local widths: { [string]: number } = {}
local widthCount = 0

local function textWidth(text: string, size: number): number
	local key = size .. "|" .. text
	local cached = widths[key]
	if cached then
		return cached
	end
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, FONT.Numeric, MEASURE_BOUND)
	end)
	if not (ok and typeof(bounds) == "Vector2") then
		-- Not kept: a fallback is retried the next time.
		return (utf8.len(text) or #text) * size * FALLBACK_EM
	end
	if widthCount >= MEASURE_CACHE_LIMIT then
		table.clear(widths)
		widthCount = 0
	end
	widths[key] = bounds.X
	widthCount += 1
	return bounds.X
end

local function commas(value: number): string
	local text = tostring(math.max(math.floor(value), 0))
	while true do
		local replaced, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			return text
		end
	end
end

local function hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

--[[ A run of RichText in `color`, at `size` when given. Every string this file
     tints is a number or a fixed word, so nothing needs escaping. ]]
local function tint(text: string, color: Color3, size: number?): string
	if size then
		return string.format('<font color="%s" size="%d">%s</font>', hex(color), size, text)
	end
	return string.format('<font color="%s">%s</font>', hex(color), text)
end

local function unitFor(stat: string, count: number): string
	local ladder = RecordConfig.ladder(stat)
	local unit = if ladder then ladder.unit else ""
	if count == 1 then
		return SINGULAR[unit] or unit
	end
	return unit
end

--[[ A ladder with one rung is something done or not done: a campaign. "0 OF 1"
     and "NEXT 1" would be true of it and mean nothing to anybody. ]]
local function isBadge(ladder: RecordConfig.Ladder): boolean
	return #ladder.rungs == 1
end

--[[ The lifetime row, or an empty one before the first sync carries it. ]]
local function lifetimeOf(store: any): { [string]: number }
	if store and typeof(store.getLifetime) == "function" then
		local row = store:getLifetime()
		if typeof(row) == "table" then
			return row
		end
	end
	return {}
end

--[[ Whether this player holds a title: the counter has reached its rung, or
     they own the game, which holds every title by derivation (ProfileService
     setWorn). The same two tests the server makes. ]]
local function holds(title: RecordConfig.Title, lifetime: { [string]: number }): boolean
	return GameConfig.isOwner(player) or RecordConfig.titleEarned(title.id, lifetime)
end

-- ── what it says ────────────────────────────────────────────────────────────

--[[ A ladder in words, for the row here and for the one in INVENTORY (UI/Inventory/Records), which is the same
     record on paper: the number, what comes next and how far it is, whether there is anything left to climb, and
     how much of the way to the next rung is done. ]]
function ServiceRecord.words(
	ladder: RecordConfig.Ladder,
	lifetime: { [string]: number }
): (string, string, boolean, number)
	local stat = ladder.stat
	local value = ProgressionConfig.statOf(lifetime, stat)
	local prev, nextAt = RecordConfig.nextRung(stat, value)
	local after
	if isBadge(ladder) then
		after = if nextAt then "NOT ESCAPED YET" else "BADGE EARNED"
	elseif nextAt then
		--[[ A rung with a name of its own reads as that name: NEXT ALL FIFTEEN,
		     NEXT FIRST BOSS. "NEXT 1 · 1 TO GO" says nothing a new player can
		     use. A counted rung says how far: NEXT 250 · 12 TO GO. ]]
		local named = ladder.labels ~= nil or (ladder.first ~= nil and nextAt == ladder.rungs[1])
		after = if named
			then "NEXT " .. RecordConfig.label(stat, nextAt)
			else string.format("NEXT %s · %s TO GO", commas(nextAt), commas(nextAt - value))
	else
		after = "LADDER COMPLETE"
	end
	local share = if nextAt then math.clamp((value - prev) / (nextAt - prev), 0, 1) else 1
	return commas(value), after, nextAt == nil, share
end

-- ── drawing ─────────────────────────────────────────────────────────────────

local function drawLadder(row: any, lifetime: { [string]: number }, live: { [string]: number }?)
	local ladder = row.ladder
	local stat = ladder.stat
	local valueText, after, complete, fraction = ServiceRecord.words(ladder, lifetime)

	row.caption.Text = if isBadge(ladder)
		then ladder.caption
		else string.format(
			"%s   %s",
			ladder.caption,
			tint(
				string.format(
					"%d OF %d",
					RecordConfig.reached(stat, ProgressionConfig.statOf(lifetime, stat)),
					#ladder.rungs
				),
				COLOR.TextSecondary
			)
		)

	--[[ This round's share, while there is one. pendingRound().live carries
	     the LiveStats keys only, so the end-of-round counters never get one. ]]
	local extra = if live then ProgressionConfig.statOf(live, stat) else 0
	local liveText = if extra > 0 then string.format(" +%s PENDING", commas(extra)) else ""
	row.value.Text = if liveText ~= ""
		then valueText .. tint(liveText, COLOR.TextDim, TEXT.Small)
		else valueText

	--[[ The next rung gets the room the value leaves, so the two cannot meet
	     whatever the numbers grow to. Written only when it moves. ]]
	local used = math.ceil(
		textWidth(valueText, TEXT.Large) + (if liveText ~= "" then textWidth(liveText, TEXT.Small) else 0)
	)
	if used ~= row.used then
		row.used = used
		row.nextLabel.Size = UDim2.new(1, -(PAD * 2 + LAYOUT.ElementGap + used), 0, VALUE_HEIGHT)
	end

	row.nextLabel.Text = after
	row.nextLabel.TextColor3 = if complete then COLOR.Accent else COLOR.TextSecondary

	--[[ A fill already heading for this number is left to land. A redraw with
	     a new one gives way to the true value, as the quest bars do. ]]
	if row.tween and row.target == fraction then
		return
	end
	if row.tween then
		row.tween:Cancel()
		row.tween = nil
	end
	Widgets.setFill(row.fill, fraction, RECORD.BarHeight)
	row.target = fraction
end

-- Returns whether the title is held, for the header's count.
local function drawTitle(row: any, lifetime: { [string]: number }, worn: string): boolean
	local title = row.title
	local held = holds(title, lifetime)
	if held and worn == title.id then
		row.name.TextColor3 = COLOR.TextPrimary
		row.status.Text = "WORN"
		row.status.TextColor3 = COLOR.Accent
		row.mark.BackgroundColor3 = COLOR.Accent
		row.mark.BackgroundTransparency = 0
	elseif held then
		row.name.TextColor3 = COLOR.TextPrimary
		row.status.Text = "EARNED"
		row.status.TextColor3 = COLOR.TextDim
		row.mark.BackgroundColor3 = COLOR.Border
		row.mark.BackgroundTransparency = 0
	else
		local value = ProgressionConfig.statOf(lifetime, title.stat)
		row.name.TextColor3 = COLOR.TextDim
		row.status.Text = string.format(
			"%s / %s %s",
			commas(math.min(value, title.at)),
			commas(title.at),
			unitFor(title.stat, title.at)
		)
		row.status.TextColor3 = COLOR.TextDim
		row.mark.BackgroundColor3 = COLOR.Border
		row.mark.BackgroundTransparency = 0.6
	end
	return held
end

--[[ A title row pressed. Held: worn, or taken off when it already is — the
     same second-tap rule as the pass, and the only way back to wearing a pass
     callsign or nothing. Not held: the footer says how far off it is, in the
     counter's own unit, because "locked" with no distance is a door with no
     handle. ]]
local function pressTitle(self: any, title: RecordConfig.Title)
	local store = progression()
	if not store then
		return
	end
	local lifetime = lifetimeOf(store)
	if not holds(title, lifetime) then
		local ladder = RecordConfig.ladder(title.stat)
		if ladder and isBadge(ladder) then
			-- "1 MORE ESCAPE" would not say from where.
			self.say("ESCAPE THE " .. ladder.caption .. " FIRST", COLOR.TextDim)
		else
			local left = title.at - ProgressionConfig.statOf(lifetime, title.stat)
			self.say(string.format("%s MORE %s", commas(left), unitFor(title.stat, left)), COLOR.TextDim)
		end
		UiSound.play(AudioConfig.UI.MenuBack)
		return
	end
	local callsign = store:getWorn()
	store:setWorn("Callsign", if callsign == title.id then "" else title.id)
	UiSound.play(AudioConfig.UI.MenuConfirm)
end

-- ── build ───────────────────────────────────────────────────────────────────

--[[ A section's heading inside the list, aligned with the column caption above
     it. Every one but the first has a row's padding of air over it, so it reads
     as a new section rather than as one more row. ]]
local function buildCaption(self: any, order: number, text: string, height: number)
	local caption = Widgets.label(self.list, "Caption" .. order, FONT.Heading, TEXT.Small, COLOR.TextDim)
	caption.LayoutOrder = order
	caption.Size = UDim2.new(1, -ROW_INSET, 0, height)
	caption.TextYAlignment = Enum.TextYAlignment.Bottom
	caption.Text = text
end

--[[ One line: a name on the left, a value on the right that `read` answers off
     the mirror and the record, "" for none. ]]
local function buildFactRow(self: any, order: number, text: string, read: (any, any) -> string)
	local frame = Widgets.frame(self.list, "Fact" .. order, COLOR.Panel, 1)
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, -ROW_INSET, 0, FACT_HEIGHT)

	local name = Widgets.label(frame, "Name", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	name.Position = UDim2.fromOffset(PAD, 0)
	name.Size = UDim2.new(1, -PAD * 2, 1, 0)
	name.Text = text

	local value = Widgets.label(frame, "Value", FONT.Numeric, TEXT.Small, COLOR.TextDim)
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -PAD, 0, 0)
	value.Size = UDim2.new(1, -(PAD * 2 + LAYOUT.ElementGap + math.ceil(textWidth(text, TEXT.Small))), 1, 0)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.TextTruncate = Enum.TextTruncate.AtEnd
	value.Text = NOTHING_YET

	table.insert(self.facts, { value = value, read = read })
end

local function drawFact(row: any, store: any, lifetime: { [string]: number })
	local text = row.read(store, lifetime)
	row.value.Text = if text ~= "" then text else NOTHING_YET
	row.value.TextColor3 = if text ~= "" then COLOR.TextPrimary else COLOR.TextDim
end

-- The gun they reach for most, and how many it has had: "" before there is one.
function ServiceRecord.favourite(store: any): string
	local favourite = if typeof(store.getFavourite) == "function" then store:getFavourite() else nil
	if not favourite then
		return ""
	end
	return string.format(
		"%s · %s KILL%s",
		GoalBook.nameOf(favourite.id),
		commas(favourite.kills),
		if favourite.kills == 1 then "" else "S"
	)
end

local function buildLadderRow(self: any, order: number, ladder: RecordConfig.Ladder)
	local frame = Widgets.frame(self.list, "Ladder" .. order, COLOR.Panel, 1)
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, -ROW_INSET, 0, RECORD.RowHeight)

	local caption = Widgets.label(frame, "Caption", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	caption.Position = UDim2.fromOffset(PAD, CAPTION_TOP)
	caption.Size = UDim2.new(1, -PAD * 2, 0, CAPTION_HEIGHT)
	caption.RichText = true
	caption.TextTruncate = Enum.TextTruncate.AtEnd
	caption.Text = ladder.caption

	local value = Widgets.label(frame, "Value", FONT.Numeric, TEXT.Large, COLOR.TextPrimary)
	value.Position = UDim2.fromOffset(PAD, VALUE_TOP)
	value.Size = UDim2.new(1, -PAD * 2, 0, VALUE_HEIGHT)
	value.RichText = true
	value.Text = "0"

	local nextLabel = Widgets.label(frame, "Next", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
	nextLabel.AnchorPoint = Vector2.new(1, 0)
	nextLabel.Position = UDim2.new(1, -PAD, 0, VALUE_TOP)
	nextLabel.Size = UDim2.new(0.5, 0, 0, VALUE_HEIGHT)
	nextLabel.TextXAlignment = Enum.TextXAlignment.Right
	nextLabel.TextTruncate = Enum.TextTruncate.AtEnd

	local track = Widgets.frame(frame, "Track", COLOR.Background, 0.25)
	track.Position = UDim2.fromOffset(PAD, BAR_TOP)
	track.Size = UDim2.new(1, -PAD * 2, 0, RECORD.BarHeight)
	Widgets.round(track)
	local fill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
	Widgets.round(fill)
	Widgets.setFill(fill, 0, RECORD.BarHeight)

	table.insert(self.ladders, {
		ladder = ladder,
		caption = caption,
		value = value,
		nextLabel = nextLabel,
		fill = fill,
		used = nil :: number?,
		tween = nil :: Tween?,
		target = nil :: number?,
	})
end

local function buildTitleRow(self: any, trove: any, order: number, title: RecordConfig.Title)
	local button = Widgets.button(self.list, "Title" .. order)
	button.LayoutOrder = order
	button.Size = UDim2.new(1, -ROW_INSET, 0, RECORD.TitleRowHeight)

	Widgets.round(button, SHAPE.Row)
	local plate = Widgets.plate(button)
	local mark = Widgets.stripe(button, "Mark", COLOR.Border)

	local name = Widgets.label(button, "Name", FONT.Heading, TEXT.Body, COLOR.TextDim)
	name.Position = UDim2.fromOffset(Widgets.StripeText, 0)
	name.Size = UDim2.new(NAME_SHARE, -Widgets.StripeText, 1, 0)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	-- Every row carries the mark: these are the earned titles, held or not yet.
	name.Text = RecordConfig.EarnedMark .. title.label

	local status = Widgets.label(button, "Status", FONT.Numeric, TEXT.Small, COLOR.TextDim)
	status.AnchorPoint = Vector2.new(1, 0)
	status.Position = UDim2.new(1, -PAD, 0, 0)
	status.Size = UDim2.new(1 - NAME_SHARE, -PAD, 1, 0)
	status.TextXAlignment = Enum.TextXAlignment.Right
	status.TextTruncate = Enum.TextTruncate.AtEnd

	trove:connect(button.Activated, function()
		pressTitle(self, title)
	end)
	Widgets.rowHover(trove, button, nil, plate)

	table.insert(self.titles, { title = title, button = button, mark = mark, name = name, status = status })
end

--[[
	The record, hidden, in `parent` (CAREER's panel). Place `root` over the
	column's caption row and the list under it: the counts sit right-aligned on
	the caption row, and the rows scroll beneath. Connections go in `trove`
	with the screen.
]]
function ServiceRecord.new(parent: Instance, trove: any, options: Options)
	local self = setmetatable({
		root = nil :: Frame?,
		counts = nil :: TextLabel?,
		list = nil :: ScrollingFrame?,
		ladders = {},
		facts = {},
		titles = {},
		say = options.say,
	}, ServiceRecord)

	local root = Widgets.frame(parent, "Record", COLOR.Panel, 1)
	root.Visible = false
	self.root = root

	--[[ In from the right by what the rows are, so the count right-aligns with
	     the text in the rows beneath it rather than with the scroller's bar. ]]
	local counts = Widgets.label(root, "Counts", FONT.Body, TEXT.Small, COLOR.TextSecondary)
	counts.AnchorPoint = Vector2.new(1, 0)
	counts.Position = UDim2.new(1, -(ROW_INSET + PAD), 0, 0)
	counts.Size = UDim2.new(COUNTS_SHARE, 0, 0, options.captionHeight)
	counts.TextXAlignment = Enum.TextXAlignment.Right
	counts.TextTruncate = Enum.TextTruncate.AtEnd
	self.counts = counts

	local list = Widgets.scroller(root, "Rows")
	list.Position = UDim2.fromOffset(0, options.captionHeight)
	list.Size = UDim2.new(1, 0, 1, -options.captionHeight)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	Widgets.list(list)
	self.list = list

	--[[ Every row's place in the list, in the order they are made here. The
	     first heading sits right under the column's own, so it has no air over
	     it. ]]
	local order = 0
	local function place(): number
		order += 1
		return order
	end
	local function section(text: string)
		buildCaption(self, place(), text, options.captionHeight + (if order > 1 then PAD else 0))
	end
	local bestsBuilt = false
	for index, ladder in RecordConfig.Ladders do
		if ladder.group then
			-- After the first section, so what is one of a kind comes before what is counted.
			if index > 1 and not bestsBuilt then
				bestsBuilt = true
				section("PERSONAL BESTS")
				for _, best in RecordConfig.Bests do
					-- The furthest wave has a ladder of its own further down.
					if not best.onLadder then
						buildFactRow(self, place(), best.caption, function(_store: any, lifetime: any)
							return RecordConfig.bestText(best.stat, lifetime[best.stat])
						end)
					end
				end
			end
			section(ladder.group)
			if ladder.stat == RecordConfig.Mastery.Pistol then
				buildFactRow(self, place(), "FAVORITE WEAPON", ServiceRecord.favourite)
			end
		end
		buildLadderRow(self, place(), ladder)
	end

	section("EARNED TITLES")
	for _, title in RecordConfig.Titles do
		buildTitleRow(self, trove, place(), title)
	end
	return self
end

function ServiceRecord.isVisible(self: any): boolean
	return self.root.Visible
end

--[[ Shown or hidden. Hiding lands every fill where it is, so the next showing
     starts from what refresh draws rather than from the middle of this one. ]]
function ServiceRecord.setVisible(self: any, visible: boolean)
	if self.root.Visible ~= visible then
		self.root.Visible = visible
	end
	if not visible then
		self:settle()
	end
end

--[[ The title rows at the height the input scheme wants. Called by CAREER's
     applyTouchSizing with everything else that depends on it. ]]
function ServiceRecord.setTouch(self: any, touch: boolean)
	local height = if touch then PANEL.RowHeightTouch else RECORD.TitleRowHeight
	for _, row in self.titles do
		row.button.Size = UDim2.new(1, -ROW_INSET, 0, height)
	end
end

--[[
	Redraws everything from the mirror. Nothing while hidden: CAREER calls this
	on every change, and a record nobody can see has nothing to say until it is
	shown, when it is redrawn first.

	On screen is seen, so this is also where the menu's NEW MARK and NEW TITLE
	are put out (clearNewMarks): when the record opens, and when a mark lands
	while it is open. Last, because clearing fires `changed` and CAREER redraws
	from inside it.
]]
function ServiceRecord.refresh(self: any)
	if not self.root.Visible then
		return
	end
	local store = progression()
	if not store then
		return
	end
	local lifetime = lifetimeOf(store)
	local pending = if typeof(store.pendingRound) == "function" then store:pendingRound() else nil
	local live = if pending and typeof(pending.live) == "table" then pending.live else nil

	for _, row in self.ladders do
		drawLadder(row, lifetime, live)
	end
	for _, row in self.facts do
		drawFact(row, store, lifetime)
	end

	local worn = store:getWorn()
	local held = 0
	for _, row in self.titles do
		if drawTitle(row, lifetime, worn) then
			held += 1
		end
	end
	self.counts.Text = string.format(
		"%d OF %d MARKS · %d OF %d TITLES",
		RecordConfig.marksOf(lifetime),
		RecordConfig.total(),
		held,
		#RecordConfig.Titles
	)

	if typeof(store.newMarks) == "function" and typeof(store.clearNewMarks) == "function" then
		local mark, title = store:newMarks()
		if mark or title then
			store:clearNewMarks()
		end
	end
end

--[[ The record coming on screen: every bar from empty back to its true value,
     CareerStagger apart down the column. The true value is written first —
     refresh leaves a fill that is still heading for it alone, and a fill
     cancelled part-way would otherwise become the new destination. ]]
function ServiceRecord.fillIn(self: any)
	for index, row in self.ladders do
		if row.tween then
			row.tween:Cancel()
		end
		if row.target then
			Widgets.setFill(row.fill, row.target, RECORD.BarHeight)
		end
		row.tween = ShopFloor.fillIn(row.fill, index)
	end
end

--[[ Every fill stops where it is, for the screen closing. The next showing
     draws every bar true before it fills anything. ]]
function ServiceRecord.settle(self: any)
	for _, row in self.ladders do
		if row.tween then
			row.tween:Cancel()
			row.tween = nil
		end
	end
end

return ServiceRecord
