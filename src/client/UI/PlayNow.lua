--!nonstrict
--[[
	PlayNow — PLAY for somebody who has never finished a round: one press, and they are in one.

	Everybody else presses PLAY and then a mode. Whoever is here for the first time cannot know what
	four modes are before having played one, and every press between them and a zombie is one more at
	which to leave. So for them PLAY says PLAY NOW and asks for a round at once, and what it used to do
	is a smaller button by it, ALL MODES.

	── FOR WHOM ────────────────────────────────────────────────────────────────
	`rounds` is 0 for certain: the progression has come and is not a makeshift one. Until then PLAY is
	PLAY, for a player of many evenings whose profile is late must not be told what to do.

	── WHAT GOES FIRST ─────────────────────────────────────────────────────────
	An invitation, and a friend who has picked: PLAY keeps those words and that press (refreshPlayLine).
	And Wally's way round, whose last step is PLAY and then a mode.

	── WHICH ROUND ─────────────────────────────────────────────────────────────
	The one that is running or being counted down here, where it is CLASSIC or CAMPAIGN and somebody is in
	it. Else CAMPAIGN, which says where to go, or CLASSIC while there is no Campaign. The server decides
	what comes of it, as for a press on a mode's card.

	MainMenuController makes it, tells it where PLAY stands and steps it with its own frame. With
	TourConfig.PlayNow off it is never made. ]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local TourConfig = require(Shared.Config.TourConfig)
local UITheme = require(Shared.Config.UITheme)

local MENU = require(script.Parent.MainMenuLayout)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local MODES = GameModeConfig.Modes
local WORDS = TourConfig.Now

-- As tall as a thumb wants it on the smallest phone, and as wide as its two words.
local TALL = MENU.ENTRY_TAP_MIN
local WIDE = 132
local WIDE_COMPACT = 112
local GAP = 12
local GAP_COMPACT = 8

local PlayNow = {}
PlayNow.__index = PlayNow

-- Whether this player has never finished a round, as far as it is known.
local function isFirst(): boolean
	local progress = Registry.find("ProgressionController")
	if not progress or not progress:isReady() or progress:isDegraded() then
		return false
	end
	if progress:getLifetime().rounds ~= 0 then
		return false
	end
	local tour = Registry.find("TourController")
	return not (tour and tour:isWalking())
end

--[[ `play` is PLAY's button, `feel` the menu's MenuFeel, `fit` buildPlay's own fitting of the words to a
     room, and `modes` turns the page to the cards. ]]
function PlayNow.new(play: GuiButton, feel: any, fit: (number) -> (), modes: () -> ())
	local self = setmetatable({}, PlayNow)
	self.play = play
	self.fit = fit
	-- What PLAY says now: nil for its usual self, "Now", or "Coming" once a round has been asked for.
	self.says = nil :: string?
	self.busy = false
	self.waiting = false
	self.base = nil :: any
	self.under = false

	local all = Widgets.button(play.Parent, "AllModes")
	all.Visible = false
	all.Size = UDim2.fromOffset(WIDE, TALL)
	-- The look of the mode page's own row of buttons (buildModes): it is the way there.
	local plate = Widgets.frame(all, "Plate", COLOR.Panel, UITheme.ModeCard.HeadingFill)
	plate.Size = UDim2.fromScale(1, 1)
	local edge = Widgets.stroke(plate, COLOR.Border, 1)
	local label =
		Widgets.label(all, "Label", UITheme.Font.Heading, UITheme.ModeCard.HeadingSize, COLOR.TextSecondary)
	label.FontFace = UITheme.Face.Label
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = WORDS.all
	feel:track(all, function(on: boolean)
		edge.Color = if on then COLOR.BorderBright else COLOR.Border
		label.TextColor3 = if on then COLOR.TextPrimary else COLOR.TextSecondary
	end)
	all.Activated:Connect(modes)
	all.NextSelectionLeft = play
	all.NextSelectionUp = play
	self.all = all
	return self
end

--[[ What PLAY has to say, or nil for its own words. `busy` is somebody else's word on it, an invitation or
     a friend's pick, and `waiting` that this player has asked for a round and has not got it yet. ]]
function PlayNow:words(busy: boolean, waiting: boolean): (string?, string?)
	self.busy, self.waiting = busy, waiting
	local says = if busy or not isFirst() then nil elseif waiting then "Coming" else "Now"
	if says ~= self.says then
		self.says = says
		self:place()
	end
	if says == "Now" then
		return WORDS.word, WORDS.line
	elseif says == "Coming" then
		return WORDS.coming, WORDS.comingLine
	end
	return nil, nil
end

-- What the poster's foot says while nobody here has picked, or nil for its own words.
function PlayNow:caption(): string?
	return if self.says == "Now"
		then WORDS.caption
		elseif self.says == "Coming" then WORDS.captionComing
		else nil
end

--[[ The mode one press asks for, or nil where a press turns the page to the modes as ever. By what PLAY
     says at that moment, so that nobody presses one thing and gets another. ]]
function PlayNow:mode(lobby: any): string?
	if self.says ~= "Now" then
		return nil
	end
	local here = if lobby.inProgress then lobby.players > 0 else not lobby.awaitingChoice
	if here and (lobby.mode == MODES.Classic or lobby.mode == MODES.Campaign) then
		return lobby.mode
	end
	return if CampaignConfig.Enabled then MODES.Campaign else MODES.Classic
end

--[[ Where PLAY stands on this screen, and what is right of it and under it: tonight's poster and the row at
     the foot. From layoutColumns once it has placed all three, in reference px. ]]
function PlayNow:layout(
	left: number,
	top: number,
	width: number,
	height: number,
	compact: boolean,
	poster: number,
	foot: number
)
	self.base = {
		left = left,
		top = top,
		width = width,
		height = height,
		compact = compact,
		poster = poster,
		foot = foot,
	}
	self:place()
end

--[[ ALL MODES, on PLAY's own foot between it and the poster, where a window is wide enough. Under PLAY on a
     screen that stands upright, clear of the subtitle line. On a phone there is neither, and PLAY makes the
     room: two words in 260 are still the biggest thing on the screen. ]]
function PlayNow:place()
	local base = self.base
	if not base then
		return
	end
	local wide = if base.compact then WIDE_COMPACT else WIDE
	local gap = if base.compact then GAP_COMPACT else GAP
	local tall = if base.compact then base.height else TALL
	local width = base.width
	local x, y = base.left + width + gap, base.top + base.height - tall
	local over = x + wide + GAP - base.poster
	if self.says ~= "Now" then
		over = 0
	elseif over > 0 and base.foot - (y + tall) >= gap + TALL + UITheme.Cinema.SubtitleRoom then
		x, y, tall, over = base.left, base.top + base.height + gap, TALL, 0
	elseif over > 0 then
		width -= over
		x -= over
	end
	self.play.Position = UDim2.fromOffset(base.left + width * 0.5, base.top + base.height * 0.5)
	self.play.Size = UDim2.fromOffset(width, base.height)
	self.fit(width - MENU.ENTRY_TEXT_INSET * 2 - 2)
	self.all.Position = UDim2.fromOffset(x, y)
	self.all.Size = UDim2.fromOffset(wide, tall)
	self.under = y > base.top + base.height
end

--[[ Once a frame. ALL MODES comes and goes with PLAY, and stays away while the lights are still coming on.
     True where PLAY has to be written anew: the profile has come, or a round has been asked for. ]]
function PlayNow:step(level: number, playing: boolean, waiting: boolean): boolean
	local shown = self.says == "Now" and self.play.Visible and (not playing or level > 0.6)
	if self.all.Visible ~= shown then
		self.all.Visible = shown
		local beside = shown and not self.under
		self.play.NextSelectionRight = if beside then self.all else nil
		self.play.NextSelectionDown = if shown and self.under then self.all else nil
		if not shown and GuiService.SelectedObject == self.all and self.play.Visible then
			GuiService.SelectedObject = self.play
		end
	end
	local says = if self.busy or not isFirst() then nil elseif waiting then "Coming" else "Now"
	return says ~= self.says
end

return PlayNow
