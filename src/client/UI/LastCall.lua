--!nonstrict
--[[
	LastCall — the strip of paper at the top of the menu that says Beta is coming, and what ends with Alpha.

	    [badge]  BETA IN 5 DAYS                                              YOU HAVE IT
	             ALPHA SURVIVOR IS ONLY FOR PLAYERS WHO WERE HERE BEFORE

	What it says is Config/BetaConfig's: no day, no count. MainMenuController makes one, tells it how the menu is laid
	out and steps it with its own frame. With BetaConfig.LastCall off, or once Beta is out, it is never made.

	── WHERE IT LIES ───────────────────────────────────────────────────────────
	In the letterbox's top bar, in the room that is free there: between the film credit on the left and who you are on
	the right. It is the one place on the menu with nothing in it on every screen, and nothing that can be pressed is
	near it. All of it where there is room for all of it, which is a computer; elsewhere the first line alone, and a
	press unfolds the rest under it. In a window too narrow for that the credit makes room, and on a phone held upright
	it lies in the row under Roblox's own buttons. In one with no room there either it is not there at all.

	── WHAT IT GIVES WAY TO ────────────────────────────────────────────────────
	Everything. It is there on PLAY's page only, while nothing else has something to say: not while Wally shows
	somebody around, nor under an invitation, a card about a badge or a round's pay, the note about the inventory, the
	question how that round was, or a search for a game. Those look for a place of their own on a phone (UI/FreeSpot),
	and this strip does not count for them: it is gone as soon as one of them is up.

	── WHO DOES NOT SEE IT ─────────────────────────────────────────────────────
	Whoever has never finished a round. They have PLAY NOW to press, and what Alpha was is nothing to them yet. As long
	as nobody knows how many rounds somebody has, it is not there either.

	── THE REST OF IT ──────────────────────────────────────────────────────────
	Unfolded it goes away again with the next press, wherever that lands; the press does there what it does anyway.
	With B or BACKSPACE as well, and by itself after a while.

	FL_DebugTest "Beta:5" in Studio shows it as it is five days before, to everybody, "Beta:0" without a day, and
	"Beta:off" as it really is.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BetaConfig = require(Shared.Config.BetaConfig)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local BadgePlate = require(script.Parent.BadgePlate)
local Covering = require(script.Parent.Covering)
local GamepadFocus = require(script.Parent.GamepadFocus)
local MenuIntro = require(script.Parent.MenuIntro)
local Paper = require(script.Parent.Gunsmith.Paper)
local ShopTag = require(script.Parent.ShopTag)
local UiMotion = require(script.Parent.UiMotion)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local CALL = UITheme.LastCall

local BADGE = "AlphaSurvivor"
-- In two halves: on two lines it is broken there, and not before its last word.
local WHAT, WHOSE = "ALPHA SURVIVOR IS ONLY FOR PLAYERS", "WHO WERE HERE BEFORE"
local SENTENCE = WHAT .. " " .. WHOSE
local HAVE_IT = "YOU HAVE IT"

-- How often it looks round whether something else is up, in seconds, and how long the rest stays unfolded.
local LOOK_EVERY = 0.1
local FOLDS_AFTER = 12

--[[ The room kept free on either side of it, and what it is made of, in reference px. The typewriter's line sits high
     in its box, as everywhere (Gunsmith/Paper). ]]
local GAP = 16
local PAD = 12
local BETWEEN = 10
local SITS = 0.1
local LINE = table.freeze({ Most = 26, Least = 17 })
-- With both lines: the first one, the second, and the stamp.
local WHOLE = table.freeze({ Title = 25, Line = 16, Stamp = 16, Tall = 66 })
local TALL = 54
-- Shorter than this there is no strip a thumb could hit in Roblox's own bar.
local BAR_LEAST = 48
-- The rest, unfolded.
local REST = table.freeze({
	Wide = 640,
	Narrow = 520,
	Plate = 104,
	PlateNarrow = 76,
	Title = 40,
	Line = 24,
	Stamp = 22,
})
local REST_TURN = -0.8

--[[ The cards that come by themselves and have a ScreenGui of their own, and what else is asked, each by its own word. ]]
local CARDS = { "FL_PartyInvite", "FL_InventoryNote", "FL_BadgeCard", "FL_Feedback", "FL_QuickMatch" }
local BUSY = {
	{ "TourController", "isWalking" },
	{ "TourController", "isOpen" },
	{ "TourController", "isDue" },
	{ "BadgeController", "isUp" },
	{ "AwardController", "isUp" },
	{ "MenuParty", "isAsking" },
	{ "QuickMatchController", "isSearching" },
	{ "SplashController", "isRunning" },
}

local LastCall = {}
LastCall.__index = LastCall

local function ask(name: string, method: string): any
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller)
		return if ok then answer else nil
	end
	return nil
end

-- The day a tester wants to see, in Studio: a number of days, 0 for none, or nil for what is really so.
local function preview(): number?
	local wanted = if RunService:IsStudio() then Workspace:GetAttribute(Attributes.Game.DebugBeta) else nil
	return if typeof(wanted) == "number" then wanted else nil
end

--[[ The first line. The clock is the server's: a phone whose own is a day ahead would be a day ahead with this as
     well. ]]
local function words(): string
	local shown = preview()
	local days = if shown == nil
		then BetaConfig.daysLeft(Workspace:GetServerTimeNow())
		elseif shown > 0 then shown
		else nil
	if days == nil then
		return "BETA IS COMING"
	elseif days <= 1 then
		return "LAST DAY OF ALPHA"
	end
	return string.format("BETA IN %d DAYS", days)
end

local function isUp(name: string): boolean
	local gui = Players.LocalPlayer.PlayerGui:FindFirstChild(name)
	return gui ~= nil and gui:IsA("ScreenGui") and gui.Enabled
end

local function hasFinishedOne(): boolean
	local progress = Registry.find("ProgressionController")
	return progress ~= nil and progress:isReady() and (progress:getLifetime().rounds or 0) > 0
end

local function hasIt(): boolean
	local badges = ask("ProfileController", "getBadges")
	return typeof(badges) == "table" and badges[BADGE] == true
end

-- ── the paper ───────────────────────────────────────────────────────────────

local function stamp(parent: GuiObject, size: number, turn: number): (Frame, number)
	local frame = Widgets.frame(parent, "Stamp", CALL.Stamp, 1)
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Rotation = turn
	frame.ZIndex = 4
	Widgets.stroke(frame, CALL.Stamp, 2)
	local label = Paper.centred(frame, "Word", FONT.Heading, size, CALL.Stamp)
	label.Size = UDim2.fromScale(1, 1)
	label.Text = HAVE_IT
	label.ZIndex = 5
	local wide = ShopTag.width(HAVE_IT, size, FONT.Heading) + size + 6
	frame.Size = UDim2.fromOffset(wide, math.floor(size * 1.75))
	return frame, wide
end

--[[ One piece of paper that is a button, the badge on it, the two lines and the stamp. The strip in the bar and the one
     that unfolds under it are both this. ]]
local function piece(parent: Instance, name: string, turn: number, stampSize: number, stampTurn: number): any
	local button = Widgets.button(parent, name)
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Visible = false
	local shadow = Paper.shadow(button, turn, 5)
	local paper = Widgets.frame(button, "Paper", SMITH.Paper, 0)
	paper.AnchorPoint = Vector2.new(0.5, 0.5)
	paper.Position = UDim2.fromScale(0.5, 0.5)
	paper.Rotation = turn
	Paper.aged(paper, SMITH.TapeFoot)
	Widgets.downOn(button, paper)
	local plate = BadgePlate.new(paper)
	plate:set(BADGE, true)
	plate.frame.AnchorPoint = Vector2.new(0, 0.5)
	plate.frame.ZIndex = 3
	local title = Widgets.label(paper, "Title", FONT.Stencil, LINE.Most, SMITH.Ink)
	title.ZIndex = 3
	local line = Widgets.label(paper, "What", FONT.Heading, WHOLE.Line, SMITH.InkSoft)
	line.ZIndex = 3
	line.TextWrapped = true
	line.TextYAlignment = Enum.TextYAlignment.Top
	line.Text = SENTENCE
	local mark, wide = stamp(paper, stampSize, stampTurn)
	return {
		button = button,
		shadow = shadow,
		paper = paper,
		plate = plate,
		title = title,
		line = line,
		stamp = mark,
		stampWide = wide,
	}
end

local function sized(which: any, wide: number, tall: number)
	which.paper.Size = UDim2.fromOffset(wide, tall)
	which.shadow.Size = which.paper.Size
end

--[[ `layer` is the menu's, `kicker` the credit in its top bar, which makes room in a narrow window, and `gui` the menu's
     ScreenGui, for the way back. Nil when there is nothing to say any more. ]]
function LastCall.new(layer: Frame, gui: ScreenGui, kicker: TextLabel, trove: any)
	if not BetaConfig.LastCall or BetaConfig.Out then
		return nil
	end
	local self = setmetatable({}, LastCall)
	self.kicker = kicker
	self.strip = piece(layer, "LastCall", 0, WHOLE.Stamp, 2.5)
	self.rest = piece(layer, "LastCallRest", REST_TURN, REST.Stamp, 3.5)
	self.rest.button.ZIndex = 30
	-- How the menu is laid out, as layout was told it last.
	self.ground = nil :: any
	self.fits = false
	self.whole = false
	-- Whether the credit is in its way as it lies now.
	self.pushes = false
	self.kickerRests = true
	self.shown = false
	self.open = false
	self.openedAt = 0
	self.lookIn = 0
	self.said = ""
	self.had = false

	trove:connect(self.strip.button.Activated, function()
		if not self.whole then
			self:unfold(not self.open)
		end
	end)
	trove:connect(self.rest.button.Activated, function()
		self:unfold(false)
	end)
	--[[ Any other press as well. Nothing here takes it: it lands on whatever it hit. The strip and the paper are left
	     to their own words above, or a press would close it and open it again. ]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject)
		if not self.open or not MenuIntro.isPress(input) then
			return
		end
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
			return
		end
		for _, which in { self.strip.button, self.rest.button } do
			local at, size = which.AbsolutePosition, which.AbsoluteSize
			local x, y = input.Position.X - at.X, input.Position.Y - at.Y
			if which.Visible and x >= 0 and y >= 0 and x <= size.X and y <= size.Y then
				return
			end
		end
		self:unfold(false)
	end)
	trove:add(WayBack.on(gui, function()
		self:unfold(false)
	end, function(): boolean
		return self.open and self.shown
	end))
	return self
end

--[[ The menu's own px, on every change of the screen: how wide it is, how tall the letterbox's top bar, where the plate
     with the name and the money begins, where the title's first letter begins, and SafeArea's insets. `rests` is
     whether the credit is there at all on a screen like this. ]]
function LastCall:layout(
	wide: number,
	bar: number,
	plateLeft: number,
	titleTop: number,
	insets: any,
	rests: boolean
)
	self.ground = {
		wide = wide,
		bar = bar,
		right = plateLeft - GAP,
		titleTop = titleTop,
		insets = insets,
	}
	self.kickerRests = rests
	self:place()
end

-- How wide the strip is with the first line alone, in type of that size.
local function shortWidth(title: string, size: number, tall: number): number
	return PAD + tall - 8 + BETWEEN + ShopTag.width(title, size, FONT.Stencil) + PAD + 4
end

-- The largest type the first line has room in, or nil.
local function fitting(title: string, room: number, tall: number): number?
	for size = LINE.Most, LINE.Least, -1 do
		if shortWidth(title, size, tall) <= room then
			return size
		end
	end
	return nil
end

function LastCall:place()
	local ground = self.ground
	if not ground then
		return
	end
	local title = words()
	local have = hasIt()
	self.said, self.had = title, have
	local strip = self.strip
	local insets = ground.insets
	local bar = ground.bar
	local touch = UserInputService.TouchEnabled

	local buttons = math.max(insets.left, insets.titleSafeX, 0) + GAP
	local kicker = self.kicker
	local credit = kicker.Position.X.Offset
		+ ShopTag.width(kicker.Text, kicker.TextSize, FONT.Body) * 1.08
		+ GAP
	local left = if self.kickerRests then math.max(credit, buttons) else buttons
	local right = ground.right
	local middle = math.max(bar / 2, insets.titleSafeY + TALL / 2)
	self.pushes = false

	-- All of it.
	local both = math.max(
		ShopTag.width(title, WHOLE.Title, FONT.Stencil),
		ShopTag.width(SENTENCE, WHOLE.Line, FONT.Heading)
	)
	local whole = PAD
		+ WHOLE.Tall
		- 8
		+ BETWEEN
		+ both
		+ (if have then BETWEEN * 2 + strip.stampWide else 0)
		+ PAD
		+ 4
	self.whole = bar >= WHOLE.Tall + 16 and whole <= right - left
	local tall = if self.whole then WHOLE.Tall else math.min(TALL, bar - 10)
	local length, size = whole, WHOLE.Title :: number?
	if not self.whole then
		size = if bar >= BAR_LEAST then fitting(title, right - left, tall) else nil
		if not size and self.kickerRests and bar >= BAR_LEAST then
			-- The credit makes room.
			self.pushes = true
			left = buttons
			size = fitting(title, right - left, tall)
		end
		if not size then
			-- Under Roblox's buttons, over the title. The credit is as high as that, and would lie on it.
			self.pushes = self.kickerRests
			local top = insets.top + 6
			tall = math.min(TALL, ground.titleTop - top - 4)
			left, right = GAP, ground.wide - GAP
			middle = top + tall / 2
			size = if tall >= 42 then fitting(title, right - left, tall) else nil
		end
		if size then
			length = math.ceil(shortWidth(title, size, tall))
		end
	end
	self.fits = size ~= nil
	if size then
		local x =
			math.clamp(ground.wide / 2, left + length / 2, math.max(right - length / 2, left + length / 2))
		strip.button.Position = UDim2.fromOffset(math.floor(x), math.floor(middle))
		-- What a thumb has to hit is as tall as it wants it, up to the edge of the glass.
		local press = if touch then math.min(math.max(tall, SMITH.Tap + 3), math.floor(middle) * 2) else tall
		strip.button.Size = UDim2.fromOffset(length, press)
		-- Where all of it is there already there is nothing to press, and a controller goes past it.
		strip.button.Active = not self.whole
		strip.button.Selectable = not self.whole
		sized(strip, length, tall)
		local plate = tall - 8
		strip.plate:resize(plate)
		strip.plate.frame.Position = UDim2.new(0, PAD - 4, 0.5, 0)
		local from = PAD + plate + BETWEEN - 4
		strip.title.Text = title
		strip.title.TextSize = size
		strip.line.Visible = self.whole
		strip.stamp.Visible = self.whole and have
		if self.whole then
			strip.title.Position = UDim2.fromOffset(from, 5 + math.floor(size * SITS))
			strip.title.Size = UDim2.fromOffset(both + 4, size + 6)
			strip.line.Position = UDim2.fromOffset(from, 5 + size + 6)
			strip.line.Size = UDim2.fromOffset(both + 4, WHOLE.Line + 6)
			strip.line.TextSize = WHOLE.Line
			strip.stamp.Position = UDim2.new(1, -PAD - 2, 0.5, 0)
		else
			strip.title.Position = UDim2.fromOffset(from, math.floor(size * SITS))
			strip.title.Size = UDim2.new(1, -from, 1, 0)
		end
	end
	self:placeRest(title, have, middle + tall / 2)
end

--[[ Where the button for who is here begins on the left, in the layer's px, if it is as low as the paper that unfolds:
     in a narrow window it is, beside the title, and it lies over everything on the menu (UI/PlayerListController). ]]
local function peopleAt(layer: GuiObject, wide: number, top: number, bottom: number): number
	local gui = Players.LocalPlayer.PlayerGui:FindFirstChild("FL_PeopleButton")
	local button = if gui and gui.Enabled then gui:FindFirstChild("People", true) else nil
	if not button or layer.AbsoluteSize.X <= 0 then
		return wide
	end
	local factor = layer.AbsoluteSize.X / wide
	local at = (button.AbsolutePosition - layer.AbsolutePosition) / factor
	local tall = button.AbsoluteSize.Y / factor
	return if at.Y < bottom and at.Y + tall > top then at.X else wide
end

-- The one that unfolds, under the strip: `under` is where that ends.
function LastCall:placeRest(title: string, have: boolean, under: number)
	local ground, rest = self.ground, self.rest
	local wide = math.min(REST.Wide, ground.wide - GAP * 2)
	local middle = ground.wide / 2
	local people = peopleAt(rest.button.Parent, ground.wide, under, under + 200) - GAP / 2
	if middle + wide / 2 > people then
		wide = math.min(wide, people - GAP)
		middle = people - wide / 2
	end
	local narrow = wide < REST.Narrow
	local plate = if narrow then REST.PlateNarrow else REST.Plate
	local from = PAD * 1.5 + plate + BETWEEN * 1.5
	local aside = have and not narrow
	local room = wide - from - PAD * 1.5 - (if aside then rest.stampWide + BETWEEN * 2 else 0)
	local size = REST.Title
	while size > 20 and ShopTag.width(title, size, FONT.Stencil) > room do
		size -= 1
	end
	-- (Measured, with a little to spare: a line that breaks where it was not meant to would be a third one.)
	local halves = ShopTag.width(WHAT, REST.Line, FONT.Heading) * 1.03 <= room
	local lines = if halves
		then 2
		else math.ceil(ShopTag.width(SENTENCE, REST.Line, FONT.Heading) * 1.15 / room)
	rest.line.Text = if halves then WHAT .. "\n" .. WHOSE else SENTENCE
	local text = size + 8 + lines * (REST.Line + 4)
	local foot = if have and narrow then REST.Stamp * 1.75 + 12 else 0
	local tall = math.max(text + foot, plate) + PAD * 2
	rest.button.Size = UDim2.fromOffset(wide, tall)
	rest.button.Position = UDim2.fromOffset(math.floor(middle), math.floor(under + 12 + tall / 2))
	self.restAt = rest.button.Position
	sized(rest, wide, tall)
	rest.plate:resize(plate)
	rest.plate.frame.Position = UDim2.new(0, PAD * 1.5, 0.5, 0)
	local top = math.floor((tall - text - foot) / 2)
	rest.title.Text = title
	rest.title.TextSize = size
	rest.title.Position = UDim2.fromOffset(from, top + math.floor(size * SITS))
	rest.title.Size = UDim2.fromOffset(room, size + 6)
	rest.line.TextSize = REST.Line
	rest.line.Position = UDim2.fromOffset(from, top + size + 10)
	rest.line.Size = UDim2.fromOffset(room, lines * (REST.Line + 4) + 6)
	rest.stamp.Visible = have
	rest.stamp.AnchorPoint = if narrow then Vector2.new(0, 1) else Vector2.new(1, 0.5)
	rest.stamp.Position = if narrow
		then UDim2.new(0, from + 2, 1, -PAD - 2)
		else UDim2.new(1, -PAD * 2, 0.5, 0)
end

--[[ A controller that stood on something that has just gone stands on PLAY then: with nothing selected its stick would
     do nothing at all. ]]
local function toPlay()
	GuiService.SelectedObject = nil
	local menu = Registry.find("MainMenuController")
	local _, play = menu:spot("Play")
	GamepadFocus.capture(play)
end

function LastCall:unfold(on: boolean)
	-- (The head of a page lets a press through to what is behind it, and on a phone that is this.)
	on = on and self.shown and self.fits and not Covering.anyOpen()
	if self.open == on then
		return
	end
	self.open = on
	self.openedAt = os.clock()
	if on then
		-- Where everything stands now.
		self:place()
	end
	local button = self.rest.button
	button.Visible = on
	Paper.tick()
	if on then
		if not UiMotion.isReduced() then
			button.Position = self.restAt - UDim2.fromOffset(0, 14)
			TweenService:Create(
				button,
				TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
				{ Position = self.restAt }
			):Play()
		end
		if GuiService.SelectedObject ~= nil then
			GamepadFocus.capture(button)
		end
	elseif GuiService.SelectedObject == button then
		-- Back to where the press came from, if that is still there.
		if self.shown then
			GamepadFocus.capture(self.strip.button)
		else
			toPlay()
		end
	end
end

local function isFree(): boolean
	if ask("MainMenuController", "page") ~= "Root" then
		return false
	end
	for _, name in CARDS do
		if isUp(name) then
			return false
		end
	end
	for _, each in BUSY do
		if ask(each[1], each[2]) == true then
			return false
		end
	end
	return preview() ~= nil or hasFinishedOne()
end

-- The menu comes on: nothing of it, until the lights are up and there is nothing else.
function LastCall:hide()
	self.shown = false
	self.lookIn = 0
	self:unfold(false)
	self.strip.button.Visible = false
end

-- Once a frame while the menu is open.
function LastCall:step(dt: number)
	self.lookIn -= dt
	if self.lookIn > 0 then
		return
	end
	self.lookIn = LOOK_EVERY
	if not self.ground then
		return
	end
	-- Another day has begun, or the badge has come.
	if words() ~= self.said or hasIt() ~= self.had then
		self:place()
	end
	local shown = self.fits and isFree()
	if shown ~= self.shown then
		self.shown = shown
		if not shown and self.open then
			self:unfold(false)
		end
		if not shown and GuiService.SelectedObject == self.strip.button then
			toPlay()
		end
		self.strip.button.Visible = shown
	end
	local credit = self.kickerRests and not (shown and self.pushes)
	if self.kicker.Visible ~= credit then
		self.kicker.Visible = credit
	end
	if self.open and (os.clock() - self.openedAt >= FOLDS_AFTER or Covering.anyOpen()) then
		self:unfold(false)
	end
end

return LastCall
