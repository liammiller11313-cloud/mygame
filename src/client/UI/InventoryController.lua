--!nonstrict
--[[
	InventoryController — INVENTORY: everything that belongs to a player, in one place.

	The main menu's light, and a locker in it. The player's own avatar stands under the bulb with their name card
	at their feet, the names of the six pages are taped to the locker as paper labels, and what is on the page is
	on the clipboard at the right. What is what is files of their own, in UI/Inventory:

	  Room      the light and the locker
	  Figure    the avatar, and turning it
	  Own       what somebody has, and what of it is new
	  Leaf      a page of things: Grid (the tiles), Tray (what can be done with one), Store (what one costs)
	  Kits, Weapons, Cosmetics, Cards, Badges, Records     the pages
	  Note      IN YOUR INVENTORY, said over whatever else is open

	── LOADOUT IS THE FIRST PAGE ───────────────────────────────────────────────
	This has the place in the menu's row that LOADOUTS had. Whoever comes for the three kits finds them as
	soon as it opens: always that page, unless something new is on another. EDIT at the start of a round goes
	on opening LoadoutController by itself, without any of this.

	── HOW MUCH ROOM A PAGE GETS ───────────────────────────────────────────────
	The labels never move, whatever page is up, or a thumb that goes from one to the next would miss. With room
	for all of it the avatar is at the left, the labels beside it and the clipboard at the right, the same on
	every page. On a tablet or a phone the labels are at the left edge and the avatar stands behind them: a page
	that needs more than is left (`least`) has its clipboard go over that place, and the avatar steps out. On a
	screen that stands upright the labels are three over three and the clipboard is under them.

	── LIKE THE SHOP ───────────────────────────────────────────────────────────
	It fills the screen, has no outside to press, eats every stray press, holds the cursor and the input, goes
	when a round begins for this player, and says VOTE NOW on its way out while a map vote waits behind it.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local BadgeConfig = require(Shared.Config.BadgeConfig)
local LookConfig = require(Shared.Config.LookConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local BadgePlate = require(script.Parent.BadgePlate)
local Covering = require(script.Parent.Covering)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local Later = require(script.Parent.Later)
local Paper = require(script.Parent.Gunsmith.Paper)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ShopTag = require(script.Parent.ShopTag)
local TabKeys = require(script.Parent.TabKeys)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local WeaponPreview = require(script.Parent.WeaponPreview)
local Widgets = require(script.Parent.Widgets)

local Folder = script.Parent.Inventory
local Card = require(Folder.Card)
local Figure = require(Folder.Figure)
local Note = require(Folder.Note)
local Own = require(Folder.Own)
local Room = require(Folder.Room)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

local player = Players.LocalPlayer
-- What there is to turn to: one whose part of the game is switched off is not among them.
local PAGES = Own.pages()

-- Under this height it is a phone lying down, and under this width a screen standing up.
local COMPACT, NARROW = 620, 760
-- With less than this beside the labels nobody can stand there.
local FIGURE_LEAST = 176
local FIGURE_WIDE = 264
-- What the widest page wants, and what no page gets more than.
local SHEET_LEAST, SHEET_MOST = 800, 900

-- Each page's file, and how wide its sheet has to be at the least.
local MADE_OF = table.freeze({
	Loadout = { file = "Kits", least = SHEET_LEAST },
	Weapons = { file = "Weapons", least = 0 },
	Cosmetics = { file = "Cosmetics", least = 0 },
	Cards = { file = "Cards", least = 0 },
	Badges = { file = "Badges", least = 0 },
	Records = { file = "Records", least = 690 },
})

local GAP = 14
-- The side of the locker that one sees, and a little air.
local DEEP_SIDE = 18
local SLATE = Color3.fromRGB(27, 30, 28)
local CHALK = SMITH.Chalk

local InventoryController = {}

-- () after anything somebody owns or wears has changed, and what is new: for the menu's row.
InventoryController.changed = Own.changed

local trove = Trove.new()
local gui: ScreenGui
local furnish = function() end
local ui: any = {}
local room: any
local figure: any
local note: any
local pages: { [string]: any } = {}
local tabs: { [string]: any } = {}

local state = {
	open = false,
	suppressed = false,
	page = "Loadout",
	-- Said when the menu is back: { page, words }
	owed = nil :: any,
	waiting = false,
	-- The name card or the color that is picked on its page: { Card = id } or { Color = id }, tried on by the avatar.
	trying = nil :: { [string]: string }?,
}

-- ── small helpers ───────────────────────────────────────────────────────────

local function callController(name: string, method: string, ...: any)
	Own.ask(name, method, ...)
end

local function menuIsOpen(): boolean
	return Own.ask("MainMenuController", "isOpen") == true
end

local function isTouch(): boolean
	return Own.ask("InputController", "isTouchScheme") == true
end

local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	callController("InputController", "setEnabled", not value)
	callController("CrosshairController", "setVisible", not value)
	callController("PromptController", "setEnabled", not value)
	callController("TouchController", "setVisible", not value)
end

local function count(list: { any }, has: (any) -> boolean): number
	local out = 0
	for _, each in list do
		out += if has(each) then 1 else 0
	end
	return out
end

-- ── what the labels say ─────────────────────────────────────────────────────

--[[ The small line of a label: the one thing of that page somebody might want to know from outside it. ]]
local LINES = {
	Loadout = function(): string
		local active = Own.ask("ProfileController", "getActiveIndex") or 1
		return Own.ask("ProfileController", "getLoadoutName", active) or ""
	end,
	Weapons = function(): string
		local _, have = Own.weapons()
		return if have == 1 then "1 of them" else have .. " of them"
	end,
	Cosmetics = function(): string
		local have = 0
		for _, shelf in Own.shelves() do
			have += count(shelf.things, function(thing: any)
				return thing.have
			end)
		end
		return if have == 0 then "none yet" else have .. " yours"
	end,
	Cards = function(): string
		local look = LookConfig.get(Own.worn("Card"))
		return if look then string.lower(look.name) else "the plain one"
	end,
	Badges = function(): string
		local config = Own.badgeConfig()
		if not config then
			return "soon"
		end
		local badges, list = Own.badges(), Own.badgeList()
		return string.format(
			"%d of %d",
			count(list, function(badge: any)
				return badges[badge.id] == true
			end),
			#list
		)
	end,
	Records = function(): string
		local lifetime = Own.ask("ProgressionController", "getLifetime")
		local wave = if typeof(lifetime) == "table" then lifetime.bestWave else nil
		return if typeof(wave) == "number" and wave > 0 then "best wave " .. wave else "none yet"
	end,
}

local function drawTabs()
	for _, page in PAGES do
		local tab = tabs[page.id]
		local ok, line = pcall(LINES[page.id])
		tab.tape:set(
			page.word,
			if ok then line else nil,
			if page.id == state.page then "open" else "plain",
			tab.tall,
			tab.wide
		)
		tab.tape:news(page.id ~= state.page and Own.hasNews(page.id))
	end
end

local function drawPurse()
	local dollars = Own.ask("ProfileController", "getDollars") or 0
	local scrip = Own.ask("ProgressionController", "getScrip") or 0
	ui.dollars:set(EconomyConfig.format(dollars), nil, "plain", ui.headTall)
	-- The same commas as the dollars beside it, without their sign.
	local worth = string.sub(EconomyConfig.format(scrip), 2)
	ui.scrip:set(ProgressionConfig.CurrencySymbol .. " " .. worth, nil, "plain", ui.headTall)
	local tall = ui.headTall
	local x = ui.right - ui.scrip.wide * 0.5
	ui.scrip.holder.Position = UDim2.fromOffset(x, ui.headTop + tall * 0.5)
	x -= ui.scrip.wide * 0.5 + 12 + ui.dollars.wide * 0.5
	ui.dollars.holder.Position = UDim2.fromOffset(x, ui.headTop + tall * 0.5)
	return x - ui.dollars.wide * 0.5
end

--[[ The card at the avatar's feet, and the badges on it. On the page with the cards the one that is picked is tried
     on, so that one sees it in its place before one has it. ]]
local function drawCard()
	if not ui.cardWide or ui.cardWide <= 0 then
		return
	end
	if not ui.card then
		ui.card = Card.new(ui.cardPlace, ui.cardWide)
	end
	ui.card:resize(ui.cardWide)
	ui.card:show(state.trying)
	local config = Own.badgeConfig()
	local worn = if config then Own.wornBadges() else {}
	local size = ui.badgeSize
	for index = 1, BadgeConfig.Worn do
		local plate = ui.plates[index]
		local badge = if worn[index] and config then config.get(worn[index]) else nil
		plate.frame.Visible = badge ~= nil
		if badge then
			plate:resize(size)
			-- Pinned to its upper edge.
			plate.frame.Position =
				UDim2.fromOffset(ui.cardWide * 0.5 + (index - (#worn + 1) * 0.5) * (size + 6), -size * 0.36)
			plate:set(worn[index], true)
		end
	end
end

-- ── the way out ─────────────────────────────────────────────────────────────

-- As the shop's: a vote that waits behind a screen that hides it.
local function drawBack()
	local waiting = Covering.voteWaiting()
	ui.back:set(
		if waiting then "VOTE NOW" else "< BACK",
		nil,
		if waiting then "open" else "plain",
		ui.headTall,
		ui.backWide
	)
end

-- ── the layout ──────────────────────────────────────────────────────────────

local function layoutPage()
	local page = pages[state.page]
	local slate = page.slate == true
	ui.paper.BackgroundColor3 = if slate then SLATE else SMITH.Paper
	ui.age.Enabled = not slate
	ui.title.TextColor3 = if slate then CHALK else SMITH.Ink
	ui.titleRule.BackgroundColor3 = if slate then SMITH.InkSoft else SMITH.Rule
	ui.shop:show(page.aside ~= nil)
	page:layout(ui.pageWide, ui.pageTall, isTouch())
end

local function layout()
	local wide, tall = SafeArea.usable(gui)
	if wide <= 0 or tall <= 0 then
		return
	end
	local insets = SafeArea.read()
	local compact, narrow = tall < COMPACT, wide < NARROW
	local side = math.max(
		if compact then 10 elseif narrow then 12 else math.clamp(wide * 0.02, 18, 34),
		insets.titleSafeX
	)
	local foot = tall - math.max(if compact then 8 else 20, insets.titleSafeY)
	ui.right = wide - side

	-- ── the top: clear of Roblox's own buttons, and of the lobby's clock in the middle ──
	local bar, buttons = insets.top, insets.left
	ui.headTall = if compact or narrow then 46 else 52
	ui.headTop = math.max(insets.titleSafeY, if narrow then bar + 4 else 8)
	local head = ui.headTop + ui.headTall + (if compact then 8 else 16)
	local from = if narrow or bar <= 0 then side else math.max(side, buttons + 14)
	ui.backWide = if narrow then 104 else 118
	ui.back.holder.Position = UDim2.fromOffset(from + ui.backWide * 0.5, ui.headTop + ui.headTall * 0.5)
	drawBack()
	local purse = drawPurse()
	local size = if compact then 21 else 27
	ui.name.size = size
	local nameWide = ShopTag.width("INVENTORY", size, FONT.Stencil) + 34
	local after = from + ui.backWide + 14
	local clockLeft, clockRight =
		wide * 0.5 - SMITH.ClockWide * 0.5 - 8, wide * 0.5 + SMITH.ClockWide * 0.5 + 8
	local nameAt = if after + nameWide <= clockLeft
		then after
		elseif clockRight + nameWide <= purse - 12 then clockRight
		else nil
	ui.name:show(nameAt ~= nil)
	if nameAt then
		ui.name:set("INVENTORY", nil, "plain", ui.headTall, nameWide)
		ui.name.holder.Position = UDim2.fromOffset(nameAt + nameWide * 0.5, ui.headTop + ui.headTall * 0.5)
	end

	-- ── the labels ──
	local tabWide = if narrow
		then (wide - side * 2 - 16) / 3
		else (if compact then 140 elseif wide >= 1500 then 196 else 168)
	local tabTall = if compact or narrow then 56 else 64
	local sheetTop, sheetLeft, sheetWide = head, side, wide - side * 2
	local tabsLeft, figureLeft, figureWide = side, side, 0
	local roomy = false
	-- What the avatar has beside a page that leaves it a place: the room is built for that, whatever page is up.
	local standing = 0
	if narrow then
		sheetTop = head + tabTall * 2 + 8 + 14
	else
		local free = wide - side * 2 - tabWide - GAP
		-- The widest page and the avatar beside each other: then nothing has to move at all.
		roomy = free - SHEET_LEAST >= FIGURE_LEAST * 1.5
		sheetWide = math.min(math.max(free * 0.6, SHEET_LEAST), SHEET_MOST)
		if not roomy then
			sheetWide = math.max(free - FIGURE_WIDE * (if compact then 0.8 else 1), free * 0.6)
			standing = free - sheetWide
			if sheetWide < MADE_OF[state.page].least then
				sheetWide = free
			end
		end
		figureWide = free - sheetWide
		sheetLeft = wide - side - sheetWide
		if roomy then
			tabsLeft = sheetLeft - GAP - tabWide
		else
			figureLeft = side + tabWide + GAP
		end
	end
	local keys = Own.ask("InputController", "getScheme") == "Gamepad"
	-- Under Roblox's own two buttons where the labels are at the edge.
	local tabsTop = if narrow or roomy then head else math.max(head, bar + 2)
	local tabsFoot = foot - (if keys and not narrow then 26 else 0)
	local step = if narrow then tabTall + 8 else math.min((tabsFoot - tabsTop) / #PAGES, tabTall + 26)
	if not narrow then
		tabsTop += math.max((tabsFoot - tabsTop - step * #PAGES) * 0.35, 0)
	end
	for index, page in PAGES do
		local tab = tabs[page.id]
		tab.wide, tab.tall = tabWide, math.min(tabTall, step - 4)
		tab.tape.size = if narrow then 16 elseif compact then 18 else 20
		local x, y
		if narrow then
			x = side + ((index - 1) % 3) * (tabWide + 8) + tabWide * 0.5
			y = tabsTop + ((index - 1) // 3) * step + tabTall * 0.5
		else
			x = tabsLeft + tabWide * 0.5
			y = tabsTop + (index - 0.5) * step
		end
		tab.tape.holder.Position = UDim2.fromOffset(x, y)
	end
	ui.keyPlace.Visible = not narrow
	ui.keyPlace.Position = UDim2.fromOffset(tabsLeft, math.min(tabsTop + step * #PAGES + 2, foot - 24))
	ui.keyPlace.Size = UDim2.fromOffset(tabWide, 22)

	-- ── the clipboard ──
	local edge = if compact or narrow then 9 else 14
	local clip = if compact then 0 else 8
	ui.board.Position = UDim2.fromOffset(sheetLeft, sheetTop + clip)
	ui.board.Size = UDim2.fromOffset(sheetWide, foot - sheetTop - clip)
	ui.boardShadow.Position = ui.board.Position + UDim2.fromOffset(6, 8)
	ui.boardShadow.Size = UDim2.fromOffset(sheetWide, foot - sheetTop - clip)
	ui.paper.Position = UDim2.fromOffset(edge, edge + (if compact then 2 else 6))
	ui.paper.Size = UDim2.new(1, -edge * 2, 1, -(edge * 2 + (if compact then 0 else 4)))
	ui.clip.Position = UDim2.new(0.5, 0, 0, if compact then 3 else 4)
	ui.clip.Size = UDim2.fromOffset(if compact then 120 else 168, if compact then 18 else 34)
	local pad = if compact or narrow then 12 else 20
	local paperWide = sheetWide - edge * 2
	local paperTall = foot - sheetTop - clip - edge * 2 - (if compact then 0 else 4)
	local titleTop = if compact then 7 else 18
	local titleTall = if compact then 28 else 34
	ui.title.TextSize = if compact then 21 elseif narrow then 23 else 26
	-- Beside the way to the shop where the sheet is too narrow for both.
	ui.title.TextXAlignment = if narrow then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	ui.title.Position = UDim2.fromOffset(pad, titleTop)
	ui.title.Size = UDim2.new(1, -pad * 2, 0, titleTall)
	ui.titleRule.Position = UDim2.fromOffset(pad, titleTop + titleTall + 1)
	ui.titleRule.Size = UDim2.new(1, -pad * 2, 0, 2)
	ui.shop:set("SHOP", nil, "open", if compact then 34 else 40, if compact then 82 else 100)
	ui.shop.holder.Position =
		UDim2.fromOffset(paperWide - pad - (if compact then 41 else 50), titleTop + titleTall * 0.5 - 1)
	local pageTop = titleTop + titleTall + 8
	ui.pageWide, ui.pageTall = paperWide - pad * 2, paperTall - pageTop - (if compact then 6 else 10)
	ui.host.Position = UDim2.fromOffset(pad, pageTop)
	ui.host.Size = UDim2.fromOffset(ui.pageWide, ui.pageTall)

	-- ── the avatar with its card, and the light over it ──
	local place = {
		wide = wide,
		tall = tall,
		bulbX = wide * 0.5,
		bulbY = head,
		glass = wide * 0.24,
		left = if narrow then wide * 0.62 else tabsLeft - (if compact then 24 else 12),
		right = if narrow then wide - side + 6 else tabsLeft + tabWide + (if compact then 7 else 12),
		top = if compact then 24 else 60,
		foot = tall * 0.88,
		ground = tall * 0.86,
		compact = compact or narrow,
	}
	local shown = figureWide > 0
	figure.grip.Visible = shown
	ui.cardPlace.Visible = shown
	if not narrow then
		-- (The light hangs where the avatar stands, whether this page leaves them their place or not.)
		local room_ = if roomy then figureWide - GAP else standing - GAP * 0.5
		ui.cardWide = math.floor(math.min(room_, if compact then 220 else 400))
		ui.badgeSize = if compact then 32 else 44
		local cardTall = ui.cardWide / 4
		local cardTop = foot - cardTall
		-- At the left where the light is beside it, and else in the middle.
		local middle = figureLeft + (if roomy then ui.cardWide * 0.5 else room_ * 0.5)
		ui.cardPlace.Position = UDim2.fromOffset(middle - ui.cardWide * 0.5, cardTop)
		ui.cardPlace.Size = UDim2.fromOffset(ui.cardWide, cardTall)
		-- What is pinned to the card is before the shoes where there is no room for it under them.
		local feet = cardTop - ui.badgeSize * (if compact then 0.1 else 0.9)
		local top = head + (if compact then 0 else 10)
		local windowTall = (feet - top) / Figure.Feet
		-- (With all that room it leaves some of it to the light.)
		local bodyWide = math.min(room_ * (if roomy then 0.78 else 1), windowTall * 0.72)
		figure:place(middle - bodyWide * 0.5, top, bodyWide, windowTall)
		if shown then
			drawCard()
		end

		--[[ The bulb is over the head, or beside it where that is where the room is: as large as it can be and
		     still be seen for what it is. (How tall somebody is in there: about so.) ]]
		local crown = feet - math.min(windowTall * 0.92, bodyWide * 1.2)
		if roomy then
			local from, to = middle + bodyWide * 0.24, place.left - DEEP_SIDE
			place.glass = math.clamp(to - from, 130, 270)
			place.bulbX = (from + to) * 0.5
			place.bulbY = head + place.glass
		else
			place.glass = math.min((crown - head) * 1.2, room_ * 0.76)
			place.bulbX = middle
			place.bulbY = math.max(head + place.glass * 0.5, crown - place.glass * 0.55)
		end
		place.ground = feet - (if compact then 22 else 44)
		-- On a phone the labels need all of the height, so there it stands right in front, down out of the picture.
		place.foot = if compact then tall + 40 else place.ground + 18
	end
	room:place(place)
	drawTabs()
	layoutPage()
end

-- ── turning to a page ───────────────────────────────────────────────────────

local function landing(): GuiObject?
	return pages[state.page]:landing() or tabs[state.page].tape.holder
end

local function turnTo(id: string)
	local before = pages[state.page]
	if state.page ~= id then
		-- What was on the page that is left has been seen.
		Own.seen(state.page)
	end
	before:hide()
	state.page = id
	for _, page in PAGES do
		if page.id == id then
			ui.title.Text = page.title
		end
	end
	-- First where it goes, then what is on it: a page that is shown knows how wide it is.
	layout()
	pages[id]:show()
	-- What is new there has a flag on itself now.
	drawTabs()
end

-- ── build ───────────────────────────────────────────────────────────────────

local function leaveTo(after: (() -> ())?)
	InventoryController:close()
	if after then
		after()
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Inventory"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
end

-- What is in it, built when somebody first reaches for it: see UI/Later.
local function fill()
	local layer = ScaleLayer.new(gui, "Scaled")
	-- The wall stands on it. It eats a stray press and reaches past the safe area to the glass.
	local scrim = Widgets.scrim(layer, 0)
	room = Room.new(scrim, function(level: number)
		if figure then
			figure:light(level)
		end
	end)
	trove:add(function()
		room:destroy()
	end)
	local front = Widgets.frame(layer, "Front", COLOR.Background, 1)
	front.Size = UDim2.fromScale(1, 1)
	front.Active = true

	figure = Figure.new(front, trove)
	trove:add(function()
		figure:destroy()
	end)
	ui.cardPlace = Widgets.frame(front, "Card", COLOR.Background, 1)
	ui.plates = {}
	for index = 1, BadgeConfig.Worn do
		local plate = BadgePlate.new(ui.cardPlace)
		plate.frame.AnchorPoint = Vector2.new(0.5, 0.5)
		plate.frame.Visible = false
		plate.frame.ZIndex = 5
		ui.plates[index] = plate
	end

	ui.headTall, ui.headTop, ui.right, ui.backWide = 50, 8, 0, 118
	ui.back = Paper.tape(front, "Back", 21, -0.8, trove, function()
		InventoryController:close()
	end)
	ui.name = Paper.tape(front, "Name", 27, 0.5)
	ui.dollars = Paper.tape(front, "Dollars", 20, 0.7)
	ui.scrip = Paper.tape(front, "Scrip", 20, -0.6)

	for index, page in PAGES do
		local tape = Paper.tape(front, page.id, 20, if index % 2 == 0 then 0.9 else -0.9, trove, function()
			if state.page == page.id then
				return
			end
			UiSound.play(AudioConfig.UI.MenuHover)
			turnTo(page.id)
			-- A controller that has chosen a page wants to be on it.
			GamepadFocus.capture(landing())
		end)
		local scale = Instance.new("UIScale")
		scale.Parent = tape.strip
		Widgets.press(trove, tape.holder, function(down: boolean)
			scale.Scale = if down and not UiMotion.isReduced() then 0.95 else 1
			tape.strip.BackgroundTransparency = if down then 0.18 else 0
		end)
		tabs[page.id] = { tape = tape, wide = 160, tall = 56 }
	end
	ui.keyPlace = Widgets.frame(front, "KeyPlace", COLOR.Background, 1)
	ui.keys = Widgets.frame(ui.keyPlace, "Keys", COLOR.Background, 1)
	ui.keys.Size = UDim2.fromScale(1, 1)

	ui.boardShadow = Widgets.frame(front, "BoardShadow", SMITH.Shadow, 0.5)
	Widgets.round(ui.boardShadow, 12)
	ui.board = Widgets.frame(front, "Board", SMITH.Wood, 0)
	Widgets.edge(ui.board, 12, SMITH.WoodEdge, 2)
	ui.paper = Widgets.frame(ui.board, "Paper", SMITH.Paper, 0)
	Widgets.round(ui.paper, 3)
	ui.age = Paper.aged(ui.paper)
	ui.clip = Widgets.frame(ui.board, "Clip", SMITH.Clip, 0)
	ui.clip.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.clip.ZIndex = 5
	Widgets.edge(ui.clip, 5, SMITH.ClipDark, 1.5)
	local steel = Instance.new("UIGradient")
	steel.Rotation = 90
	steel.Color = ColorSequence.new(Color3.new(1, 1, 1), SMITH.ClipDark)
	steel.Parent = ui.clip
	ui.title = Paper.centred(ui.paper, "Title", FONT.Stencil, 26, SMITH.Ink)
	ui.titleRule = Widgets.frame(ui.paper, "Rule", SMITH.Rule, 0)
	ui.shop = Paper.tape(ui.paper, "Shop", 18, 1, trove, function()
		local page = pages[state.page]
		if page.aside then
			UiSound.play(AudioConfig.UI.MenuConfirm)
			page.aside.press()
		end
	end)
	ui.host = Widgets.frame(ui.paper, "Page", SMITH.Paper, 1)

	for _, page in PAGES do
		local module = require(Folder[MADE_OF[page.id].file])
		pages[page.id] = module.new(ui.host, trove, {
			leave = leaveTo,
			try = function(look: { [string]: string }?)
				state.trying = look
				drawCard()
			end,
		})
	end
	trove:add(TabKeys.on(gui, ui.keys, function(step: number)
		local ids = {}
		for index, page in PAGES do
			ids[index] = page.id
		end
		UiSound.play(AudioConfig.UI.MenuHover)
		turnTo(TabKeys.beside(ids, state.page, step))
		return landing()
	end))
end

-- ── what arrives ────────────────────────────────────────────────────────────

-- What the line says of it: the pack's name, or the first thing's and how many more.
local function wordsFor(page: string, keys: { string }, pack: string?): string
	if pack then
		return pack
	end
	local name = Own.called(page, keys[1])
	return if #keys > 1 then string.format("%s AND %d MORE", name, #keys - 1) else name
end

--[[ Where the line may be said now: in the menu, and not over the bench, a tour or another word like it. A badge has
     a card of its own that comes up with it (UI/BadgeCard): that has the first word, and this comes after it. ]]
local function mayTell(): boolean
	if Own.ask("BadgeController", "isUp") == true or (Own.ask("BadgeController", "waiting") or 0) > 0 then
		return false
	end
	-- (`page` and not isOpen: the results are on the menu's screen as well, and this would lie on their first lines.)
	return Own.ask("MainMenuController", "page") ~= nil
		and Own.ask("GunsmithController", "isOpen") ~= true
		-- (Whoever takes something on the street is told there. This says where it is once they have left.)
		and Own.ask("SeasonController", "isOpen") ~= true
		and Own.ask("TourController", "isOpen") ~= true
		and Own.ask("TourController", "isDue") ~= true
		and Own.ask("AwardController", "isAtTop") ~= true
end

-- And only for as long as it may be: whoever opens THE STREET or the bench under it has the line over that page.
local function say(page: string, words: string)
	note:show(page, words)
	local mine = note.shown
	task.spawn(function()
		while note.shown == mine and mayTell() do
			task.wait(0.1)
		end
		if note.shown == mine then
			note:hide()
		end
	end)
end

local function tell(page: string, words: string)
	-- The profile with a badge in it comes before the word that it was earned: its card is asked again in a second.
	if page ~= "Badges" and mayTell() then
		say(page, words)
		return
	end
	-- The last of them is enough: the NEW marks have all of them.
	state.owed = { page = page, words = words }
	if state.waiting then
		return
	end
	state.waiting = true
	task.spawn(function()
		while state.owed do
			task.wait(1)
			if state.owed and not Own.hasNews(state.owed.page) then
				-- They have found it by themselves.
				state.owed = nil
			elseif state.owed and mayTell() then
				local owed = state.owed
				state.owed = nil
				say(owed.page, owed.words)
			end
		end
		state.waiting = false
	end)
end

local function onArrived(page: string, keys: { string }, pack: string?)
	if not state.open then
		-- What was bought at the bench is on the gun already.
		if page == "Cosmetics" and Own.ask("GunsmithController", "isOpen") == true then
			return
		end
		tell(page, wordsFor(page, keys, pack))
		return
	end
	UiSound.play(AudioConfig.UI.WaveCleared)
	if state.page == page then
		pages[page]:refresh()
		pages[page]:arrive(keys)
	end
	drawTabs()
end

-- ── public API ──────────────────────────────────────────────────────────────

function InventoryController:isOpen(): boolean
	return state.open
end

-- Whether IN YOUR INVENTORY is on the screen: UI/TourController comes after it.
function InventoryController:isTelling(): boolean
	return note ~= nil and note.gui.Enabled
end

-- Whether something waits here that has not been looked at: the orange square at the menu's word.
function InventoryController:hasNews(): boolean
	return Own.hasNews()
end

--[[ `page` is one of InventoryConfig.Pages. Without it, the one with something new on it, else the kits. ]]
function InventoryController:open(page: string?)
	if not InventoryConfig.Enabled then
		callController("LoadoutController", "open")
		return
	end
	furnish()
	local wanted = if typeof(page) == "string" and pages[page] then page else nil
	if not wanted then
		for _, each in PAGES do
			if Own.hasNews(each.id) then
				wanted = each.id
				break
			end
		end
	end
	wanted = wanted or "Loadout"
	if state.open then
		if state.page ~= wanted then
			turnTo(wanted)
			GamepadFocus.capture(landing())
		end
		return
	end
	state.open = true
	state.owed = nil
	note:hide()
	gui.Enabled = true
	setSuppressed(true)
	FreeCursor.take(restore)
	turnTo(wanted)
	room:wake()
	figure:wake()
	if ui.card then
		ui.card:live(true)
	end
	GamepadFocus.capture(landing())
	UiSound.play(AudioConfig.UI.PullChain)
end

-- Back from the workbench or the shop, on the page one went there from.
function InventoryController:reopen()
	self:open(state.page)
end

function InventoryController:close()
	if not state.open then
		return
	end
	state.open = false
	local selected = GuiService.SelectedObject
	Own.seen(state.page)
	pages[state.page]:hide()
	figure:rest()
	room:rest()
	if ui.card then
		ui.card:live(false)
	end
	gui.Enabled = false
	if selected and selected:IsDescendantOf(gui) then
		GamepadFocus.release(selected)
	end
	FreeCursor.giveBack(restore)
	setSuppressed(false)
	if menuIsOpen() then
		callController("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

function InventoryController:toggle()
	if state.open then
		self:close()
	else
		self:open()
	end
end

-- For UI/TourController: what to light of it by name, and the button a controller goes to.
function InventoryController:spot(name: string): ({ GuiObject }, GuiButton?)
	furnish()
	if name == "Close" then
		return { ui.back.holder }, ui.back.holder
	elseif tabs[name] then
		return { tabs[name].tape.holder }, tabs[name].tape.holder
	end
	return {}, nil
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function InventoryController:init()
	if InventoryConfig.Enabled then
		build()
		furnish = Later.on("InventoryController", fill)
		note = Note.new(trove, function(page: string)
			-- The way there from the shop: it goes, or two rooms would stand in each other.
			callController("ShopController", "close")
			InventoryController:open(page)
		end)
	end
end

function InventoryController:start()
	if not InventoryConfig.Enabled then
		return
	end
	WeaponPreview.awaitAssets()
	Own.start()
	trove:add(Own.destroy)
	trove:add(Own.arrived:connect(onArrived))
	trove:add(Own.changed:connect(function()
		if not state.open then
			return
		end
		drawPurse()
		drawCard()
		drawTabs()
		pages[state.page]:refresh()
	end))
	trove:add(Own.refused:connect(function(_id: string, reason: string)
		if state.open then
			UiSound.play(AudioConfig.UI.MenuBack)
			local page = pages[state.page]
			if page.say then
				page:say(reason)
			end
		end
	end))

	-- A round that begins for this player takes it down, as it does the shop.
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		local now = Workspace:GetAttribute(Attributes.Game.RoundState)
		local watching = Enums.SurvivorState.Spectating
		if
			state.open
			and (now == Enums.RoundState.Starting or now == Enums.RoundState.InProgress)
			and player:GetAttribute(Attributes.Player.LeftMatch) ~= true
			and Attributes.get(player, Attributes.Player.State, watching) ~= watching
		then
			InventoryController:close()
		end
	end)
	local function voteChanged()
		if state.open then
			drawBack()
		end
	end
	-- (Deferred, so that the vote has heard of it first.)
	for _, news in { Remotes.Event.MapVoteStarted, Remotes.Event.MapVoteResult } do
		trove:connect(news.OnClientEvent, function()
			task.defer(voteChanged)
		end)
	end
	local difficulty = Registry.find("DifficultyPage")
	if difficulty then
		trove:add(difficulty.changed:connect(voteChanged))
	end

	trove:add(SafeArea.changed:connect(function()
		if state.open then
			layout()
		end
	end))
	local input = Registry.find("InputController")
	if input and input.schemeChanged then
		trove:add(input.schemeChanged:connect(function()
			if state.open then
				layout()
				GamepadFocus.capture(landing())
			end
		end))
	end
	trove:add(WayBack.on(gui, function()
		if not pages[state.page]:back() then
			InventoryController:close()
		end
	end))
end

function InventoryController:destroy()
	trove:destroy()
end

Registry.register("InventoryController", InventoryController)

return InventoryController
