--!strict
--[[
	MenuNameplate — who you are and what you hold, top right of the main menu.

	The corner used to hold one number: the Dollars, with DOLLARS under it. It
	said what a player had and nothing about who they were or what the number
	was for. The plate puts the two halves of a career side by side, in the
	same place a player already looks before opening the shop:

	    [chip] MARCUS              │          $14,250
	    ━━━━━━━━━━━━━━━━━━━━━━━━━━ │
	    STEADY HAND · TIER 12 · ◈ 40 TO GO   $1,200 TO THE M4A1 · ~1 ROUND

	  left     the level as a graded chip (UI/ServiceTag) and the display name
	           in the worn accent; the XP bar under them, full at MAX LEVEL;
	           then the career line: the worn callsign or earned title in its
	           accent, and the next pass tier — or, once the pass is done, the
	           next level. Too wide for its 216 px and the goal half is
	           dropped; nothing worn and the goal stands alone.
	  right    the wallet, and GoalBook's line about the next thing to buy.
	           Once everything is owned it reads ARSENAL COMPLETE and the
	           wallet dims: Dollars have nothing left to be saved for.

	It also keeps a promise ProgressionConfig made when callsigns were added —
	"your callsign sits under your name on the menu" — which nothing drew.

	── THE GEOMETRY IS UITheme.Nameplate's ─────────────────────────────────────
	In reference px, right-anchored on the menu's right margin at Top. Below
	CompactBelow reference px tall the plate is one 26-px row, the chip and the
	wallet, which ends at Top + CompactHeight = 70: clear of the lobby panel's
	top at 0.15 x 480 = 72 on the smallest phone, where the old two-line balance
	ran over it.

	The name row shares its lines (y 44..70) with LobbyClock's chip, which sits
	top centre and draws ABOVE the menu whenever it is shown. On a wide screen
	the two are far apart; on a 4:3 one the chip reaches into the plate's left
	stack. So the name row starts where the clock ends and the name truncates
	there, and where that would leave the name no real room the plate takes its
	one-row form instead. The bar and the career line sit below the clock and
	keep their full width. Where the clock ends is LobbyClock.getRect's answer,
	asked at layout time, so the chip's size lives in one file.

	The menu may also say how tall its letterbox's top bar is (layout's second
	argument). The one-row plate is then centred in that bar rather than
	hanging at Top; the full plate stays at Top either way, and without the
	argument nothing moves.

	── IT IS ATTACHED, LIKE THE BACKDROP ───────────────────────────────────────
	MainMenuController builds the menu and hands this the layer to draw in
	(attach), and tells it how tall the screen is whenever it lays the menu out
	(layout). The menu file is a budget of top-level locals, so it reaches this
	through the Registry and keeps none of its pieces.

	── IT DRAWS WHEN SOMETHING MOVES, AND ONLY ON SCREEN ───────────────────────
	It redraws on ProfileController.changed (the balance, the pin, the owned
	set), ProgressionController.changed (level, Scrip, the pass), GoalBook's
	own `changed` (a RoundPayout moves the estimate and announces nothing
	else), and ServiceTag.watch on the local player (level, callsign, accent).
	Those arrive in bursts — every kill moves the balance — so a burst is one
	redraw at the end of the frame. While the menu's ScreenGui is switched off,
	which is the whole of every round, a redraw is only noted, and done the
	moment the menu comes back.

	refresh() redraws now, whatever is on screen: for anything that knows the
	plate is stale.

	── NOTHING HERE IS PRESSABLE ───────────────────────────────────────────────
	Not Active, no buttons: a tap in this corner belongs to whatever is under
	it. Nothing moves, so Reduce Motion has nothing to take away.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local GoalBook = require(script.Parent.GoalBook)
local LobbyClock = require(script.Parent.LobbyClock)
local MENU = require(script.Parent.MainMenuLayout)
local ServiceTag = require(script.Parent.ServiceTag)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local PLATE = UITheme.Nameplate
local TAG = UITheme.ServiceTag
local TEXT = UITheme.TextSize
local PA = Attributes.Player

local player = Players.LocalPlayer

--[[ The plate's one row: the name row in the full plate, the whole plate in
     the compact one. 26 either way, so the chip sits on the same line. ]]
local ROW_HEIGHT = PLATE.CompactHeight

-- The XP bar's empty part: a dim rule, the way every division on the menu is drawn.
local TRACK_FILL = 0.6

--[[ LobbyClock's chip sits centred at the top and draws above the menu; its
     place and size are LobbyClock.getRect's (190 wide, from y 14 to 60, off a
     console). The name row stops its half-width and this gap short of the
     screen's middle. ]]
local CLOCK_GAP = 8
--[[ The least the name row may keep once the clock has taken its share: a
     chip, its gap and about six letters of name. Under it, the compact plate. ]]
local NAME_ROW_MIN = 100

local JOIN = " · "
local OFFLINE = "OFFLINE · NOT SAVED THIS SESSION"

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local MEASURE_BOUND = Vector2.new(9999, 100)
-- A character's width in ems if TextService will not answer: wide, never clipped.
local CHAR_GUESS = 0.6
-- Widths kept before the cache starts over. Balances alone make new strings.
local CACHE_LIMIT = 256

local MenuNameplate = {}

local trove = Trove.new()

local root: Frame? = nil
local career: Frame
local nameLabel: TextLabel
local fill: Frame
local careerLine: TextLabel
local rule: Frame
local wallet: TextLabel
local walletLine: TextLabel
local chip: ServiceTag.Chip
--[[ The menu's ScreenGui: switched off for the whole of a round, when a redraw
     is noted rather than done. ]]
local screen: LayerCollector? = nil

local state = {
	compact = false,
	-- How far LobbyClock's chip reaches into the left stack, in reference px.
	reach = 0,
	queued = false,
	stale = false,
	-- What was last written, so a redraw that changed nothing writes nothing.
	fill = -1,
	nameRoom = -1,
	chipX = -1,
	chipY = -1,
	-- The plate's top edge; attach puts it at Top.
	top = PLATE.Top,
}

local measured: { [string]: number } = {}
local measuredCount = 0

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ A method on another controller, if it is registered and has it, with
     everything it returned; the first value is whether the call happened.
     Every one this file asks is optional — a plate with no profile yet draws
     blanks — so nothing here may throw because one of them is absent. ]]
local function callController(name: string, method: string, ...: any): (boolean, ...any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		return pcall(controller[method], controller, ...)
	end
	return false
end

-- How wide one line of `text` is. Cached: the same few strings come back.
local function measure(text: string, size: number, font: Enum.Font): number
	if text == "" then
		return 0
	end
	local key = font.Name .. "|" .. tostring(size) .. "|" .. text
	local cached = measured[key]
	if cached then
		return cached
	end
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, MEASURE_BOUND)
	end)
	if ok and typeof(bounds) == "Vector2" then
		if measuredCount >= CACHE_LIMIT then
			table.clear(measured)
			measuredCount = 0
		end
		measured[key] = bounds.X
		measuredCount += 1
		return bounds.X
	end
	return (utf8.len(text) or #text) * size * CHAR_GUESS
end

local function setText(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function setColor(label: TextLabel, color: Color3)
	if label.TextColor3 ~= color then
		label.TextColor3 = color
	end
end

--[[ How wide the screen is in reference px: the menu's own factor, from the
     same viewport its layers scale against. Nil while the camera has not
     resolved; the menu lays itself out again once it has. ]]
local function referenceWidth(): number?
	local camera = Workspace.CurrentCamera
	if not camera or camera.ViewportSize.Y <= 0 then
		return nil
	end
	return camera.ViewportSize.X / UITheme.scaleFor(camera.ViewportSize.Y)
end

-- ── drawing ─────────────────────────────────────────────────────────────────

--[[ The chip beside whatever it leads: the name in the full plate, the wallet
     in the compact one. Both right-aligned, so the chip's place follows the
     text's measured width. ]]
local function place()
	local x: number
	if state.compact then
		local walletWidth = math.min(measure(wallet.Text, TEXT.Large, FONT.Numeric), PLATE.WalletWidth)
		x = PLATE.Width - walletWidth - TAG.Gap
	else
		local room = math.max(PLATE.CareerWidth - state.reach - chip.getWidth() - TAG.Gap, 0)
		if room ~= state.nameRoom then
			state.nameRoom = room
			nameLabel.Size = UDim2.fromOffset(room, ROW_HEIGHT)
		end
		x = PLATE.CareerWidth - math.min(measure(nameLabel.Text, TEXT.Large, FONT.Heading), room) - TAG.Gap
	end
	local y = ROW_HEIGHT / 2
	if x ~= state.chipX or y ~= state.chipY then
		state.chipX = x
		state.chipY = y
		chip.frame.Position = UDim2.fromOffset(x, y)
	end
end

--[[ The career line: the worn callsign or title in its accent, then the next
     tier, or the next level once the pass is done — the goal half dropped when
     the two do not fit the stack together. Offline says so instead, in
     Warning: progress made this session will not be there tomorrow. ]]
local function drawCareerLine(tag: ServiceTag.Tag?, progressionReady: boolean, degraded: boolean)
	if degraded then
		setText(careerLine, OFFLINE)
		setColor(careerLine, COLOR.Warning)
		return
	end
	setColor(careerLine, COLOR.TextDim)

	local goal = ""
	if progressionReady then
		local gotTier, tier = pcall(GoalBook.tierLine, true)
		goal = if gotTier and typeof(tier) == "string" then tier else ""
		if goal == "" then
			local gotLevel, level = pcall(GoalBook.levelLine, true)
			goal = if gotLevel and typeof(level) == "string" then level else ""
		end
	end

	local worn = ServiceTag.titleText(tag, nil, COLOR.TextSecondary)
	local text = goal
	if worn ~= "" and tag then
		text = worn
		if goal ~= "" and measure(tag.title .. JOIN .. goal, TEXT.Tiny, FONT.Body) <= PLATE.CareerWidth then
			text = worn .. JOIN .. goal
		end
	end
	setText(careerLine, text)
end

local function draw()
	if not root then
		return
	end
	local _, profileReady = callController("ProfileController", "isReady")
	local _, progressionReady = callController("ProgressionController", "isReady")
	profileReady = profileReady == true
	progressionReady = progressionReady == true
	local _, profileOffline = callController("ProfileController", "isDegraded")
	local _, progressionOffline = callController("ProgressionController", "isDegraded")

	--[[ The chip waits for the level to be published: until then ServiceTag
	     reads level 1, which is a veteran's chip saying WICK for a second. ]]
	local tag = ServiceTag.read(player)
	chip.frame.Visible = player:GetAttribute(PA.Level) ~= nil
	chip.set(if tag then tag.level else 1)

	setText(nameLabel, string.upper(player.DisplayName))
	local accent = if tag then tag.accent else nil
	setColor(nameLabel, accent or COLOR.TextPrimary)

	-- Into this level, against what it costs; full at MAX, where it costs 0.
	local amount = 0
	if progressionReady then
		local gotProgress, _, into, cost = callController("ProgressionController", "getLevelProgress")
		if gotProgress and typeof(into) == "number" and typeof(cost) == "number" then
			amount = if cost <= 0 then 1 else math.clamp(into / cost, 0, 1)
		end
	end
	if amount ~= state.fill then
		state.fill = amount
		fill.Size = UDim2.fromScale(amount, 1)
	end

	drawCareerLine(tag, progressionReady, profileOffline == true or progressionOffline == true)

	-- Blank until the profile has arrived: a zero would be a claim.
	local money, line, complete = "", "", false
	if profileReady then
		local gotDollars, dollars = callController("ProfileController", "getDollars")
		if gotDollars and typeof(dollars) == "number" then
			money = EconomyConfig.format(dollars)
		end
		local gotLine, text, kind = pcall(GoalBook.purchase)
		if gotLine and typeof(text) == "string" then
			line = text
			complete = kind == "complete"
		end
	end
	setText(wallet, money)
	setColor(wallet, if complete then COLOR.TextSecondary else COLOR.Accent)
	setText(walletLine, line)

	place()
end

--[[ Every signal comes here: one redraw at the end of the frame however many
     fired in it, and only a note while the menu is switched off. ]]
local function flush()
	state.queued = false
	if screen and not screen.Enabled then
		state.stale = true
		return
	end
	state.stale = false
	draw()
end

local function schedule()
	if state.queued then
		return
	end
	state.queued = true
	task.defer(flush)
end

-- ── the API ─────────────────────────────────────────────────────────────────

-- For UI/TourController: the money, and the line under it where there is one.
function MenuNameplate:spot(): ({ GuiObject }, GuiButton?)
	return { wallet, walletLine }, nil
end

--[[ Builds the plate in `layer` — the menu's scaled content layer — and starts
     listening. Once; a second call does nothing. ]]
function MenuNameplate:attach(layer: Instance)
	if root or typeof(layer) ~= "Instance" then
		return
	end

	--[[ Passive: not Active, nothing on it a button. Transparent; the only fill
	     is the bar, and the only line the rule. ]]
	local plate = Widgets.frame(layer, "Nameplate", COLOR.Background, 1)
	plate.Active = false
	plate.AnchorPoint = Vector2.new(1, 0)
	plate.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 0, PLATE.Top)
	state.top = PLATE.Top
	plate.Size = UDim2.fromOffset(PLATE.Width, PLATE.Height)
	trove:add(plate)
	root = plate

	-- The left stack: who, and how far up the curve.
	career = Widgets.frame(plate, "Career", COLOR.Background, 1)
	career.Size = UDim2.fromOffset(PLATE.CareerWidth, PLATE.Height)

	nameLabel = Widgets.label(career, "Name", FONT.Heading, TEXT.Large, COLOR.TextPrimary)
	nameLabel.AnchorPoint = Vector2.new(1, 0)
	nameLabel.Position = UDim2.fromScale(1, 0)
	nameLabel.Size = UDim2.fromOffset(PLATE.CareerWidth, ROW_HEIGHT)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Right
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd

	local track = Widgets.frame(career, "XpTrack", COLOR.Border, TRACK_FILL)
	track.Position = UDim2.fromOffset(0, PLATE.BarY)
	track.Size = UDim2.new(1, 0, 0, PLATE.BarHeight)
	fill = Widgets.frame(track, "Fill", COLOR.Accent, 0)
	fill.Size = UDim2.fromScale(0, 1)

	careerLine = Widgets.label(career, "Line", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	careerLine.Position = UDim2.fromOffset(0, PLATE.LineY)
	careerLine.Size = UDim2.new(1, 0, 0, TEXT.Tiny + 4)
	careerLine.TextXAlignment = Enum.TextXAlignment.Right
	careerLine.TextTruncate = Enum.TextTruncate.AtEnd
	careerLine.RichText = true

	-- Between the two stacks, RuleGap clear of each.
	rule = Widgets.frame(plate, "Rule", COLOR.Border, 0)
	rule.Position = UDim2.fromOffset(
		PLATE.Width - PLATE.WalletWidth - PLATE.RuleGap,
		(PLATE.Height - PLATE.RuleHeight) / 2
	)
	rule.Size = UDim2.fromOffset(1, PLATE.RuleHeight)

	-- The right stack: what they hold, and what it is for.
	wallet = Widgets.label(plate, "Wallet", FONT.Numeric, TEXT.Heading, COLOR.Accent)
	wallet.AnchorPoint = Vector2.new(1, 0)
	wallet.Position = UDim2.fromScale(1, 0)
	wallet.Size = UDim2.fromOffset(PLATE.WalletWidth, TEXT.Heading + 4)
	wallet.TextXAlignment = Enum.TextXAlignment.Right

	walletLine = Widgets.label(plate, "WalletLine", FONT.Body, TEXT.Tiny, COLOR.TextDim)
	walletLine.AnchorPoint = Vector2.new(1, 0)
	walletLine.Position = UDim2.new(1, 0, 0, PLATE.LineY)
	walletLine.Size = UDim2.fromOffset(PLATE.WalletWidth, TEXT.Tiny + 4)
	walletLine.TextXAlignment = Enum.TextXAlignment.Right
	walletLine.TextTruncate = Enum.TextTruncate.AtEnd

	-- On the plate itself, so the compact row can put it beside the wallet.
	chip = ServiceTag.chip(plate, TAG.HeightPlate)
	chip.frame.AnchorPoint = Vector2.new(1, 0.5)
	chip.frame.Visible = false

	screen = layer:FindFirstAncestorWhichIsA("LayerCollector") :: LayerCollector?
	local gui = screen
	if gui then
		trove:connect(gui:GetPropertyChangedSignal("Enabled"), function()
			if gui.Enabled and state.stale then
				schedule()
			end
		end)
	end

	local profile = Registry.find("ProfileController")
	if profile and profile.changed then
		trove:add(profile.changed:connect(schedule))
	end
	local progression = Registry.find("ProgressionController")
	if progression and progression.changed then
		trove:add(progression.changed:connect(schedule))
	end
	trove:add(GoalBook.changed:connect(schedule))
	trove:add(ServiceTag.watch(player, schedule))

	draw()
end

--[[ The plate for a screen `referenceHeight` reference px tall: the full
     plate, or below UITheme.Nameplate.CompactBelow — or where LobbyClock
     would leave the name row under NAME_ROW_MIN — the one-row plate.

     `barHeight`, when the menu passes it, is how tall its letterbox's top bar
     is: the one-row plate is centred in it. Without it the plate hangs at
     Top, as it always has. ]]
function MenuNameplate:layout(referenceHeight: number, barHeight: number?)
	local plate = root
	if not plate or typeof(referenceHeight) ~= "number" then
		return
	end
	-- How far into the left stack LobbyClock's chip reaches, on this screen.
	local reach = 0
	local width = referenceWidth()
	if width then
		local clock = LobbyClock.getRect()
		local plateLeft = (1 - MENU.COLUMN_X) * width - PLATE.Width
		reach = math.max(width * 0.5 + clock.width * 0.5 + CLOCK_GAP - plateLeft, 0)
	end
	local compact = referenceHeight < PLATE.CompactBelow or PLATE.CareerWidth - reach < NAME_ROW_MIN

	local top = PLATE.Top
	if compact and typeof(barHeight) == "number" then
		top = math.max((barHeight - PLATE.CompactHeight) / 2, 0)
	end

	state.compact = compact
	state.reach = if compact then 0 else reach
	if top ~= state.top then
		state.top = top
		plate.Position = UDim2.new(1 - MENU.COLUMN_X, 0, 0, top)
	end
	plate.Size = UDim2.fromOffset(PLATE.Width, if compact then PLATE.CompactHeight else PLATE.Height)
	career.Visible = not compact
	rule.Visible = not compact
	walletLine.Visible = not compact
	wallet.TextSize = if compact then TEXT.Large else TEXT.Heading
	wallet.Size = UDim2.fromOffset(PLATE.WalletWidth, if compact then ROW_HEIGHT else TEXT.Heading + 4)
	place()
end

--[[ Where it begins on the left, in the same px, on a screen `wide` across: for what lies beside it in the bar
     (UI/LastCall). In the one-row plate that goes by the money, so there it is as far as a rich player's reaches. ]]
local COMPACT_REACH = 170
function MenuNameplate:left(wide: number): number
	return (1 - MENU.COLUMN_X) * wide - (if state.compact then COMPACT_REACH else PLATE.Width)
end

-- Redraws now, on screen or not.
function MenuNameplate:refresh()
	state.stale = false
	draw()
end

function MenuNameplate:destroy()
	trove:destroy()
	root = nil
	screen = nil
	table.clear(measured)
	measuredCount = 0
end

Registry.register("MenuNameplate", MenuNameplate)

return MenuNameplate
