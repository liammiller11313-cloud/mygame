--!nonstrict
--[[
	AwardLamp — what a round did for THE LONG NIGHT, beside the card that says what it was worth.

	+157 WATTS, LAMP 9 IS LIT, and a small street lamp that goes on; and the stamps a mission sheet got. The card is
	UI/AwardController's: this is the one part of it that is about the season, drawn in one of two ways.

	── A SCRAP OF PAPER, OR A LINE ─────────────────────────────────────────────
	At the top of a wide screen the card cannot grow (it ends eight pixels over the outcome's letters) and there is
	nothing beside it. So a scrap of paper is taped to its right edge, with the lamp in a little window on it. It is
	the card's child, so it comes and goes with it and nobody has to move it.

	On a phone and at the foot of a team's poster there is no room beside the card. There it is one line on it, at the
	right end of the detail line's row, under the LEVEL chip, with the lamp in front of it. The stamps have no room on
	that line: AwardController puts them where the round's named XP is.

	── WHEN ────────────────────────────────────────────────────────────────────
	When the XP has counted up, and not before: one thing at a time. It has said all there is to say in under a second
	and never keeps the card a moment longer than the vote allows (AwardFx.LeaveBy). Under Reduce Motion it is simply
	there, with the lamp lit.

	With no season the server says nothing of watts, `read` answers false, and nothing in here is ever seen.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local SheetConfig = require(Shared.Config.SheetConfig)
local UITheme = require(Shared.Config.UITheme)

local Paper = require(script.Parent.Gunsmith.Paper)
local ShopTag = require(script.Parent.ShopTag)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local TEXT = UITheme.TextSize

local rgb = Color3.fromRGB
local NIGHT, FOOT = rgb(16, 19, 28), rgb(38, 35, 36)
local IRON, GLASS = rgb(92, 88, 82), rgb(70, 66, 58)
-- The ink of a lamp that has gone on: the bench's orange, dark enough to be read on paper from a sofa.
local LIT = SMITH.Better:Lerp(SMITH.Ink, 0.18)
local WARM, HOT = rgb(255, 196, 104), rgb(255, 238, 196)

-- The scrap, and how far it lies from the card. AwardController asks whether there is that much room.
local WIDE, TALL = 252, 80
local BESIDE = 10
local PICTURE = Vector2.new(46, 64)
-- The lamp on the line, and the room it takes with the gap after it.
local SMALL = Vector2.new(15, 18)
local SMALL_ROOM = 20

local APPEARS = 0.16
-- From how far left the scrap comes to its place.
local SLIDES = 14
--[[ How a cold lamp comes on, counted from the moment the words are there: it catches, goes out, catches again, and
     stays. The click is heard with the last of them. ]]
local COMES_ON = {
	{ at = 0.30, level = 0.7 },
	{ at = 0.36, level = 0.05 },
	{ at = 0.45, level = 0.5 },
	{ at = 0.50, level = 0 },
	{ at = 0.62, level = 1 },
}
local LIT_AT = COMES_ON[#COMES_ON].at

local DOT = " · "

local AwardLamp = {}
AwardLamp.__index = AwardLamp
AwardLamp.Wide = WIDE + BESIDE

-- ── the lamp ────────────────────────────────────────────────────────────────

--[[ A street lamp in `host`, `wide` by `tall`: a post with an arm, and what it throws on the street. `glow` are the
     parts that are only there while it is lit, each with how much is seen through it then. ]]
local function drawLamp(host: GuiObject, wide: number, tall: number, keep: (GuiObject, number) -> ())
	local lamp = { glow = {}, glass = nil }
	local function piece(
		name: string,
		x: number,
		y: number,
		w: number,
		h: number,
		color: Color3,
		clear: number?
	): Frame
		local part = Widgets.frame(host, name, color, clear or 0)
		part.Position = UDim2.fromOffset(x * wide, y * tall)
		part.Size = UDim2.fromOffset(math.max(w * wide, 1), math.max(h * tall, 1))
		return part
	end
	local function light(
		x: number,
		y: number,
		w: number,
		h: number,
		color: Color3,
		clear: number,
		round: boolean?
	)
		local part = piece("Glow", x - w / 2, y, w, h, color, 1)
		if round then
			Widgets.round(part)
		end
		table.insert(lamp.glow, { part = part, clear = clear })
	end
	local head = 0.6
	local big = tall > 30
	--[[ What it throws: panes of light one behind the other, each wider than the one before it and beginning further
	     down. Where they lie over each other it is brighter, so the edge is soft and there is no seam in it, on any
	     screen: a frame has no other way to be wider at one end. ]]
	local panes = if big then 11 else 5
	for pane = 1, panes do
		local far = (pane - 1) / (panes - 1)
		local top = 0.25 + 0.42 * far
		light(head, top, 0.18 + 0.56 * far, 0.87 - top, WARM, if big then 0.86 else 0.74)
	end
	if big then
		-- Where it lands, and round the glass itself.
		light(head, 0.83, 0.76, 0.1, WARM, 0.6, true)
		for _, halo in { { 0.6, 0.88 }, { 0.4, 0.82 }, { 0.24, 0.62 } } do
			light(head, 0.24 - halo[1] * wide / tall / 2, halo[1], halo[1] * wide / tall, WARM, halo[2], true)
		end
	end
	local post = math.max(0.05, 1.5 / wide)
	keep(piece("Post", 0.2, 0.13, post, 0.75, IRON), 0)
	keep(piece("Foot", 0.15, 0.86, 0.1 + post, 0.05, IRON), 0)
	keep(piece("Arm", 0.2, 0.13, head - 0.2, math.max(0.03, 1.2 / tall), IRON), 0)
	local shade = piece("Shade", head - 0.15, 0.13, 0.3, 0.09, IRON)
	Widgets.round(shade, 2)
	keep(shade, 0)
	lamp.glass = piece("Glass", head - 0.1, 0.215, 0.2, 0.05, GLASS)
	keep(lamp.glass, 0)
	return lamp
end

-- ── the two of them ─────────────────────────────────────────────────────────

function AwardLamp.new(card: GuiObject)
	local self = setmetatable({
		-- What the round did, as `read` has it.
		watts = 0,
		lit = false,
		line = "",
		forms = {} :: { string },
		stamps = {} :: { string },
		dare = false,
		has = false,
		-- "tag", "line" or "" for neither.
		mode = "",
		x = 0,
		y = 0,
		t = -1,
		fast = false,
		heard = false,
		shownInk = -1,
		shownLevel = -1,
		shownX = math.huge,
	}, AwardLamp)

	local function kept(list: { any }): (GuiObject, number) -> ()
		return function(object: GuiObject, clear: number)
			table.insert(list, { object = object, clear = clear })
		end
	end

	-- The scrap.
	local tag = Widgets.frame(card, "Season", SMITH.Paper, 1)
	tag.Size = UDim2.fromOffset(WIDE, TALL)
	tag.Visible = false
	tag.Rotation = 1.2
	local parts = {}
	local keep = kept(parts)
	local shadow = Paper.shadow(tag, 0, 5)
	Widgets.round(shadow, 3)
	keep(shadow, 0.62)
	local sheet = Widgets.frame(tag, "Paper", SMITH.Paper, 0)
	sheet.Size = UDim2.fromScale(1, 1)
	Widgets.round(sheet, 3)
	Paper.aged(sheet)
	keep(sheet, 0)
	-- What holds it: a strip over its edge and the card's.
	local strip = Widgets.frame(tag, "Strip", SMITH.Tape, 0.12)
	strip.Size = UDim2.fromOffset(31, 13)
	strip.Position = UDim2.fromOffset(-22, 5)
	strip.Rotation = -9
	strip.ZIndex = 3
	keep(strip, 0.12)
	local window = Widgets.frame(sheet, "Window", NIGHT, 0)
	window.Position = UDim2.fromOffset(9, (TALL - PICTURE.Y) / 2)
	window.Size = UDim2.fromOffset(PICTURE.X, PICTURE.Y)
	window.ClipsDescendants = true
	keep(window, 0)
	local street = Widgets.frame(window, "Street", FOOT, 0)
	street.Position = UDim2.fromOffset(0, PICTURE.Y - 9)
	street.Size = UDim2.fromOffset(PICTURE.X, 9)
	keep(street, 0)
	self.tagLamp = drawLamp(window, PICTURE.X, PICTURE.Y, keep)
	local left = PICTURE.X + 19
	local function words(name: string, font: Enum.Font, size: number, color: Color3): TextLabel
		local label = Widgets.label(sheet, name, font, size, color)
		label.Position = UDim2.fromOffset(left, 0)
		label.Size = UDim2.fromOffset(WIDE - left - 9, size + 6)
		keep(label, 0)
		return label
	end
	self.tag = tag
	self.tagParts = parts
	self.wattsWord = words("Watts", FONT.Stencil, 21, SMITH.Ink)
	self.lampWord = words("Lamp", FONT.Heading, 17, SMITH.InkSoft)
	self.stampWord = words("Stamp", FONT.Heading, 16, SMITH.Label)

	-- The line.
	local row = Widgets.frame(card, "SeasonLine", COLOR.Panel, 1)
	row.AnchorPoint = Vector2.new(1, 0)
	row.Visible = false
	local small = {}
	local keepSmall = kept(small)
	local place = Widgets.frame(row, "Lamp", COLOR.Panel, 1)
	place.Size = UDim2.fromOffset(SMALL.X, SMALL.Y)
	self.rowLamp = drawLamp(place, SMALL.X, SMALL.Y, keepSmall)
	self.rowWord = Widgets.label(row, "Word", FONT.Heading, TEXT.Small, COLOR.AccentBright)
	keepSmall(self.rowWord, 0)
	self.row = row
	self.rowParts = small
	return self
end

--[[ Which lamps went on: LAMP 9 IS LIT, LAMPS 2 AND 3 ARE LIT, LAMPS 2 TO 5 ARE LIT. The shorter one is for the line. ]]
local function litWords(from: number, to: number): (string, string)
	if to == from then
		return string.format("LAMP %d IS LIT", to), string.format("LAMP %d", to)
	end
	local both = string.format(if to == from + 1 then "LAMPS %d AND %d" else "LAMPS %d TO %d", from, to)
	return both .. " ARE LIT", both
end

--[[ What an award says of the season. Whether there is anything of it: a round that lit nothing, in or out of a season,
     has no lamp beside it. The stamps are kept in any case (AwardLamp.stampForms). ]]
function AwardLamp.read(self: any, payload: any): boolean
	local season = if typeof(payload) == "table" and typeof(payload.season) == "table"
		then payload.season
		else {}
	table.clear(self.stamps)
	if SheetConfig.Enabled and typeof(season.stamps) == "table" then
		for _, id in season.stamps do
			local stamp = SheetConfig.get(id)
			if stamp then
				table.insert(self.stamps, stamp.name)
			end
		end
	end
	self.dare = season.dare == true
	local watts = math.floor(tonumber(season.watts) or 0)
	self.watts = watts
	self.has = SeasonConfig.Enabled and watts > 0
	if not self.has then
		return false
	end
	local after = math.max(math.floor(tonumber(season.after) or watts), 0)
	local before = math.clamp(math.floor(tonumber(season.before) or (after - watts)), 0, after)
	local was, now = SeasonConfig.litBy(before), SeasonConfig.litBy(after)
	local worth = string.format("+%d WATTS", watts)
	self.lit = now > was
	if self.lit then
		local long, short = litWords(was + 1, now)
		self.line = long
		self.forms = { worth .. DOT .. long, worth .. DOT .. short, long, short }
	elseif now >= #SeasonConfig.Lamps then
		self.line = string.format("ALL %d LAMPS ARE LIT", now)
		self.forms = { worth }
	else
		local lamp, have, need = SeasonConfig.into(after)
		self.line = string.format("%d MORE FOR LAMP %d", math.max(need - have, 1), lamp)
		self.forms = { worth .. DOT .. self.line, worth }
	end
	return true
end

--[[ The round's stamps for the row of named XP, longest way of saying it first, or nil with none: STAMP · NEVER DOWN,
     NEVER DOWN, 1 STAMP. The one Wally dared everybody to get is his. ]]
function AwardLamp.stampForms(self: any): { string }?
	local count = #self.stamps
	if count == 0 then
		return nil
	elseif count == 1 then
		return {
			(if self.dare then "WALLY'S DARE" else "STAMP") .. DOT .. self.stamps[1],
			self.stamps[1],
			"1 STAMP",
		}
	end
	return {
		string.format("%d NEW STAMPS", count),
		string.format("%d STAMPS", count),
		string.format("%d STAMPS", count),
	}
end

--[[ The scrap beside a card `wide` by `tall`: the words on it, and where it lies. ]]
function AwardLamp.placeTag(self: any, wide: number, tall: number)
	self.mode = "tag"
	self.x, self.y = wide + BESIDE, math.floor((tall - TALL) / 2)
	local room = WIDE - (PICTURE.X + 19) - 9
	local stamp = self:stampForms()
	self.wattsWord.Text = string.format("+%d WATTS", self.watts)
	self.lampWord.Text = self.line
	self.lampWord.TextColor3 = if self.lit then LIT else SMITH.InkSoft
	self.stampWord.Text = if stamp then stamp[1] else ""
	ShopTag.fit(self.lampWord, room, 17, 11)
	ShopTag.fit(self.stampWord, room, 16, 10)
	-- Three lines, or two in the middle.
	local top = if stamp then 5 else 15
	self.wattsWord.Position = UDim2.fromOffset(PICTURE.X + 19, top)
	self.lampWord.Position = UDim2.fromOffset(PICTURE.X + 19, top + 25)
	self.stampWord.Position = UDim2.fromOffset(PICTURE.X + 19, top + 47)
end

--[[ The line on a card, its right end at `right`, in no more than `limit` pixels: how many it takes. ]]
function AwardLamp.placeLine(self: any, right: number, y: number, limit: number): number
	self.mode = "line"
	self.x, self.y = right, y
	local text, wide = "", 0
	for _, form in self.forms do
		text, wide = form, ShopTag.width(form, TEXT.Small, FONT.Heading) + 2
		if wide + SMALL_ROOM <= limit then
			break
		end
	end
	local tall = TEXT.Small + 4
	self.rowWord.Text = text
	self.rowWord.TextColor3 = if self.lit then COLOR.AccentBright else COLOR.Accent
	self.rowWord.Position = UDim2.fromOffset(SMALL_ROOM, 0)
	self.rowWord.Size = UDim2.fromOffset(wide, tall)
	self.row.Size = UDim2.fromOffset(wide + SMALL_ROOM, tall)
	self.row.Lamp.Position = UDim2.fromOffset(0, math.floor((tall - SMALL.Y) / 2))
	return wide + SMALL_ROOM
end

-- Nothing of it on this card.
function AwardLamp.clear(self: any)
	self.mode = ""
	self.t = -1
	self.fast = false
	self.heard = false
	self.shownInk, self.shownLevel, self.shownX = -1, -1, math.huge
	self.tag.Visible = false
	self.row.Visible = false
end

--[[ It comes now. `still` is Reduce Motion's, and a debrief somebody has skipped: all of it at once. ]]
function AwardLamp.begin(self: any, still: boolean)
	if self.mode == "" or self.t >= 0 then
		return
	end
	self.t = 0
	self.fast = still
end

-- Everything it still has to say, now.
function AwardLamp.finish(self: any)
	self.fast = true
end

-- Whether anything of it is still moving.
function AwardLamp.step(self: any, dt: number): boolean
	if self.mode == "" or self.t < 0 then
		return false
	end
	self.t += dt
	local last = if self.lit then LIT_AT else APPEARS
	if self.fast then
		self.t = math.max(self.t, last)
	end
	if self.lit and self.t >= LIT_AT and not self.heard then
		self.heard = true
		UiSound.play(AudioConfig.UI.PullChain)
	end
	return self.t < last
end

local function levelAt(self: any): number
	local level = 0
	if self.lit then
		for _, key in COMES_ON do
			if self.t >= key.at then
				level = key.level
			end
		end
	end
	return level
end

--[[ `ink` is the card's own, which is under 1 only while Reduce Motion fades it. Writes what has changed. ]]
function AwardLamp.draw(self: any, ink: number)
	if self.mode == "" or self.t < 0 then
		return
	end
	local tagged = self.mode == "tag"
	local holder = if tagged then self.tag else self.row
	local lamp = if tagged then self.tagLamp else self.rowLamp
	local come = if self.fast then 1 else UiMotion.alpha(self.t, APPEARS)
	local shown = ink * come
	if not holder.Visible then
		holder.Visible = true
	end
	local x = if tagged and not self.fast then self.x - SLIDES * (1 - UiMotion.ease.outQuad(come)) else self.x
	if x ~= self.shownX then
		self.shownX = x
		holder.Position = UDim2.fromOffset(x, self.y)
	end
	local level = levelAt(self)
	if shown == self.shownInk and level == self.shownLevel then
		return
	end
	if shown ~= self.shownInk then
		for _, each in if tagged then self.tagParts else self.rowParts do
			local clear = 1 - shown * (1 - each.clear)
			if each.object:IsA("TextLabel") then
				each.object.TextTransparency = clear
			else
				each.object.BackgroundTransparency = clear
			end
		end
	end
	for _, each in lamp.glow do
		each.part.BackgroundTransparency = 1 - shown * level * (1 - each.clear)
	end
	lamp.glass.BackgroundColor3 = GLASS:Lerp(HOT, level)
	self.shownInk, self.shownLevel = shown, level
end

return AwardLamp
