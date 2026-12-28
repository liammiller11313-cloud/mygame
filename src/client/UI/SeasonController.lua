--!nonstrict
--[[
	SeasonController — THE STREET, the page of THE LONG NIGHT (Shared/Config/SeasonConfig): a dark street in the rain
	whose lamps go on as one plays, a gift hanging from each.

	What it is made of has files of its own, in UI/Season:

	  Street, Lamp   the night, the road, and the thirty lamps with what hangs from them
	  GiftCard       the gift that is picked, large, and the one button there is for it
	  Meter          LAMP 9 OF 30, and how much of the next one there is
	  Ways           what lights the most tonight, where there is room to say it
	  Sheets         MISSIONS, the second tab. Somebody else's: there is no tab while it is not there

	── THE SERVER DECIDES ──────────────────────────────────────────────────────
	A press says which lamp, and nothing else is ever sent. Whether it is lit, what it costs and what is under it are the
	server's (Economy/SeasonService). Its answer is GiftTaken; what is true after it comes with the next
	ProgressionSynced, as it does after every round. An answer that never comes lets go of the button after six seconds,
	and whatever happened meanwhile the next sync says.

	── WHEN IT IS THERE ────────────────────────────────────────────────────────
	Only while a season is on. The menu's row then has THE STREET where CODES is otherwise, and codes are typed in from
	GOT A CODE? on this page or in SETTINGS. With no season nothing of this is shown and the row is what it was.

	── LIKE THE SHOP AND INVENTORY ─────────────────────────────────────────────
	It fills the screen, eats every stray press, holds the cursor and the input, goes when a round begins for this
	player, and is left with BACK, with B and with BACKSPACE. The papers lie on the street as pieces of their own: there
	is no clear sheet over the lamps, because on an iPad such a sheet eats every press on what is under it.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local LookConfig = require(Shared.Config.LookConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local SeasonConfig = require(Shared.Config.SeasonConfig)
local SheetConfig = require(Shared.Config.SheetConfig)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local Later = require(script.Parent.Later)
local Paper = require(script.Parent.Gunsmith.Paper)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local ShopTag = require(script.Parent.ShopTag)
local TabKeys = require(script.Parent.TabKeys)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local Folder = script.Parent.Season
local GiftCard = require(Folder.GiftCard)
local Meter = require(Folder.Meter)
local Street = require(Folder.Street)
local Ways = require(Folder.Ways)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith
local PA = Attributes.Player
local SIGN = ProgressionConfig.CurrencySymbol
local COUNT = #SeasonConfig.Lamps

local player = Players.LocalPlayer

-- Under this height it is a phone lying down, and under this width a screen standing up.
local COMPACT, NARROW = 620, 760
-- How long a press waits for its answer.
local ANSWER = 6
-- How long something that has just been put on counts as worn before the server has said so.
local STANDS = 4

local TABS = table.freeze({ "Street", "Sheets" })

-- Where the server says what of each kind is worn.
local WORN = table.freeze({
	Card = PA.WornCard,
	Color = PA.WornColor,
	Light = PA.WornLight,
	Callsign = PA.Callsign,
})

local SeasonController = {}

-- () after anything on the street has changed: for the menu's row.
SeasonController.changed = Signal.new()

local trove = Trove.new()
local gui: ScreenGui
local furnish = function() end
local ui: any = {}
local street: any
local card: any
local meter: any
local ways: any
local sheets: any = nil
local sheetsShape = ""

local state = {
	open = false,
	suppressed = false,
	tab = "Street",
	picked = 1,
	more = false,
	-- What has been pressed and not answered: { lamp, more, at }
	waits = nil :: { lamp: number, more: boolean, at: number }?,
	-- What stands on the card in place of what the thing is for, until another one is picked.
	note = nil :: string?,
	-- What the server has given since it last told us everything: bits as in the season itself.
	taken = 0,
	bought = 0,
	-- The lamps that were lit when the page was last looked at. Nil: not yet since they came.
	seen = nil :: number?,
	put = {} :: { [string]: { id: string, at: number } },
}

-- ── small helpers ───────────────────────────────────────────────────────────

local function ask(name: string, method: string, ...: any): any
	local controller: any = Registry.find(name)
	if not controller or typeof(controller[method]) ~= "function" then
		return nil
	end
	local ok, answer = pcall(controller[method], controller, ...)
	return if ok then answer else nil
end

local function menuIsOpen(): boolean
	return ask("MainMenuController", "isOpen") == true
end

local function now(): number
	return Workspace:GetServerTimeNow()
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
	ask("InputController", "setEnabled", not value)
	ask("CrosshairController", "setVisible", not value)
	ask("PromptController", "setEnabled", not value)
	ask("TouchController", "setVisible", not value)
end

local function scrip(): number
	return tonumber(ask("ProgressionController", "getScrip")) or 0
end

--[[ The season as it is now: what the server has written down, and what it has given since. Nil before it has said
     anything, and when it speaks of another season than this one. ]]
local function season(): any
	local kept = ask("ProgressionController", "getSeason")
	if typeof(kept) ~= "table" or kept.id ~= SeasonConfig.Id then
		return nil
	end
	return {
		watts = kept.watts,
		lit = SeasonConfig.litBy(kept.watts),
		taken = bit32.bor(kept.taken, state.taken),
		bought = bit32.bor(kept.bought, state.bought),
		endsAt = kept.endsAt,
	}
end

local function endsAt(): number
	local kept = season()
	return if kept and kept.endsAt > 0 then kept.endsAt else SeasonConfig.endsAt()
end

-- The gifts of the first row that are lit and still hang there, the first one of them, and the last.
local function waiting(kept: any): (number, number?, number?)
	local count, first, last = 0, nil, nil
	if kept then
		for index = 1, kept.lit do
			if not SeasonConfig.has(kept.taken, index) then
				count += 1
				first = first or index
				last = index
			end
		end
	end
	return count, first, last
end

-- MISSIONS, when that file is there and the sheets are switched on.
local function sheetsModule(): any
	if not SheetConfig.Enabled then
		return nil
	end
	local module = Folder:FindFirstChild("Sheets")
	if not module or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, made = pcall(require, module)
	return if ok and typeof(made) == "table" and typeof(made.new) == "function" then made else nil
end

local function wornNow(kind: string): string
	local put = state.put[kind]
	if put and os.clock() - put.at < STANDS then
		return put.id
	end
	local at = WORN[kind]
	local value = if at then player:GetAttribute(at) else nil
	return if typeof(value) == "string" then value else ""
end

-- ── what can be done with a gift ────────────────────────────────────────────

local refresh: () -> ()
local pick: (lamp: number, more: boolean, how: string?) -> ()

local function say(note: string?)
	state.note = note
	refresh()
end

-- Watts that are missing until a lamp is lit.
local function missing(lamp: number, watts: number): number
	local sum = 0
	for index = 1, lamp do
		sum += SeasonConfig.Lamps[index].cost
	end
	return math.max(sum - watts, 0)
end

local function take(lamp: number, more: boolean)
	if state.waits then
		return
	end
	local mine = { lamp = lamp, more = more, at = os.clock() }
	state.waits = mine
	state.note = nil
	UiSound.play(AudioConfig.UI.MenuConfirm)
	if more then
		Remotes.Event.BuyGift:FireServer(lamp)
	else
		Remotes.Event.TakeGift:FireServer(lamp)
	end
	refresh()
	task.delay(ANSWER, function()
		if state.waits == mine then
			state.waits = nil
			ask("ProgressionController", "ask")
			say("No answer. Try again.")
		end
	end)
end

local function wear(kind: string, id: string)
	local wanted = if wornNow(kind) == id then "" else id
	local mine = { id = wanted, at = os.clock() }
	state.put[kind] = mine
	UiSound.play(if wanted == "" then AudioConfig.UI.MenuBack else AudioConfig.UI.MenuConfirm)
	if kind == "Callsign" then
		ask("ProgressionController", "setWorn", kind, wanted)
	else
		Remotes.Event.WearLook:FireServer(kind, wanted)
	end
	refresh()
	task.delay(STANDS + 0.1, function()
		if state.put[kind] == mine then
			state.put[kind] = nil
			refresh()
		end
	end)
end

-- To the workbench, which is not to be had in the middle of a vote or away from the menu.
local function bench()
	if
		not menuIsOpen()
		or ask("MapVoteController", "isOpen") == true
		or ask("DifficultyPage", "isOpen") == true
	then
		say("Not right now. Try again in the menu.")
		return
	end
	SeasonController:close()
	ask("GunsmithController", "open", nil, "menu")
end

-- What one does with a thing that is one's own.
local function useOf(gift: any): any
	if gift.kind == "Paint" or gift.kind == "Charm" then
		return {
			word = "GUNSMITH",
			line = if gift.kind == "Paint" then "put it on" else "hang it on",
			look = "open",
			press = bench,
		}
	elseif gift.kind == "Look" then
		local look = LookConfig.get(gift.id)
		-- (With looks switched off nothing can be worn, and a button for it would do nothing.)
		if look and WORN[look.kind] and LookConfig.Enabled then
			local on = wornNow(look.kind) == look.id
			return {
				word = if on then "WORN" else "WEAR IT",
				line = if on then "press to take off" else nil,
				look = if on then "plain" else "open",
				press = function()
					wear(look.kind, look.id)
				end,
			}
		end
	end
	return nil
end

--[[ The card for the lamp that is picked: which one it is, what the line under it says and which buttons it has. ]]
local function cardFor(kept: any): any
	local lamp, more = state.picked, state.more
	local entry = SeasonConfig.Lamps[lamp]
	local gift = if more and entry.more then entry.more else entry.gift
	more = gift == entry.more
	local look = if gift.kind == "Look" then LookConfig.get(gift.id) else nil
	local over = not SeasonConfig.isOn(now())
	local lit = kept ~= nil and lamp <= kept.lit
	local yours = kept ~= nil and SeasonConfig.has(if more then kept.bought else kept.taken, lamp)
	local waits = state.waits
	local acts = {}
	local info = {
		lamp = lamp,
		gift = gift,
		also = if more then nil else entry.also,
		what = if look then look.kind else gift.kind,
		yours = yours,
		note = state.note,
		loud = state.note ~= nil,
		acts = acts,
	}
	if waits and waits.lamp == lamp and waits.more == more then
		table.insert(acts, { word = "ONE MOMENT", look = "far", press = function() end })
	elseif yours then
		local use = useOf(gift)
		if use then
			table.insert(acts, use)
		end
		-- The last lamp has a name card with its paint, and that is worn from here.
		local other = if info.also then useOf(info.also) else nil
		if other then
			other.line = other.line or "the name card"
			table.insert(acts, other)
		end
	elseif not kept then
		table.insert(acts, { word = "ONE MOMENT", look = "far", press = function() end })
	elseif over then
		info.note = "The night is over. Whatever you lit was given to you."
	elseif not lit then
		local left = missing(lamp, kept.watts)
		table.insert(acts, {
			word = string.format("LAMP %d FIRST", lamp),
			line = string.format("%d watts to go", left),
			look = "far",
			press = function()
				UiSound.play(AudioConfig.UI.MenuBack)
				say(string.format("Every round you play gives watts. %d more and it is lit.", left))
			end,
		})
	elseif more then
		local price = gift.price or 0
		local have = scrip()
		table.insert(acts, {
			word = string.format("%s %d", SIGN, price),
			line = if have >= price then "buy it" else string.format("you have %d", have),
			look = if have >= price then "open" else "far",
			press = function()
				if scrip() < price then
					UiSound.play(AudioConfig.UI.MenuBack)
					say(
						string.format(
							"%d %s short. Orders and levels pay some.",
							price - scrip(),
							string.lower(ProgressionConfig.CurrencyName)
						)
					)
				else
					take(lamp, true)
				end
			end,
		})
	else
		table.insert(acts, {
			word = "TAKE IT",
			look = "open",
			press = function()
				take(lamp, false)
			end,
		})
	end
	-- And on to the next one that hangs there, once this one has nothing more to give.
	local count, first = waiting(kept)
	if count > 0 and #acts < 2 and not over and (yours or not lit) and not waits then
		for index = lamp + 1, kept.lit do
			if not SeasonConfig.has(kept.taken, index) then
				first = index
				break
			end
		end
		table.insert(acts, {
			word = "NEXT GIFT",
			line = if count == 1 then "1 waiting" else count .. " waiting",
			look = if #acts == 0 then "open" else "plain",
			press = function()
				UiSound.play(AudioConfig.UI.MenuHover)
				pick(first :: number, false, "go")
			end,
		})
	end
	return info
end

-- ── what the page says ──────────────────────────────────────────────────────

local function drawBack()
	-- As the shop's: a vote that waits behind a screen that hides it.
	local vote: any = Registry.find("MapVoteController")
	local page: any = Registry.find("DifficultyPage")
	local waits = vote ~= nil
		and vote:isOpen()
		and (vote:getDecided() == nil or (page ~= nil and page:isOpen()))
	ui.back:set(
		if waits then "VOTE NOW" else "< BACK",
		nil,
		if waits then "open" else "plain",
		ui.headTall,
		ui.backWide
	)
end

local function drawPurse()
	ui.scrip:set(
		SIGN .. " " .. string.sub(EconomyConfig.format(scrip()), 2),
		nil,
		"plain",
		ui.headTall,
		nil,
		84
	)
	ui.scrip.holder.Position =
		UDim2.fromOffset(ui.right - ui.scrip.wide * 0.5, ui.headTop + ui.headTall * 0.5)
	-- What stands to the left of it was placed beside a shorter number: it makes room for a longer one.
	local wide = math.max(ui.scrip.wide, 84)
	local more = UDim2.fromOffset(wide - (ui.purse or wide), 0)
	ui.purse = wide
	ui.code.holder.Position -= more
	if ui.oneTab then
		for _, id in TABS do
			ui.tabs[id].holder.Position -= more
		end
	end
end

local function drawTabs()
	local one = ui.oneTab == true
	for _, id in TABS do
		local tape = ui.tabs[id]
		tape:show(ui.hasSheets and (not one or state.tab ~= id))
		if ui.hasSheets then
			local on = state.tab == id
			local line = nil
			if id == "Street" and not on then
				local count = waiting(season())
				line = if count > 0
					then (if count == 1 then "1 gift waiting" else count .. " gifts waiting")
					else nil
			end
			tape:set(
				if id == "Street" then "THE STREET" else "MISSIONS",
				line,
				if on then "open" else "plain",
				ui.tabTall,
				ui.tabWide
			)
			-- A new stamp is told of before that page has been drawn for the first time as well.
			local ok, news = pcall(function()
				if id ~= "Sheets" or on then
					return false
				elseif sheets then
					return sheets.news()
				end
				local module = sheetsModule()
				return module ~= nil and module.hasNews ~= nil and module.hasNews()
			end)
			tape:news(ok and news == true)
		end
	end
end

function refresh()
	if not state.open then
		return
	end
	local kept = season()
	drawPurse()
	drawTabs()
	meter:set(kept, endsAt())
	street:refresh({
		lit = if kept then kept.lit else 0,
		taken = if kept then kept.taken else 0,
		bought = if kept then kept.bought else 0,
		scrip = scrip(),
	})
	street:pick(state.picked, state.more)
	card:show(cardFor(kept))
	if ui.ways then
		ways.sheets = ui.hasSheets
		ways:refresh(kept)
	end
	street:outs(
		ui.back.holder,
		if ui.low then ui.back.holder else card:button() or ui.back.holder,
		nil,
		if ui.low then card:button() else nil
	)
	-- Along the header, and down from it to the lamp one was at.
	local head = { ui.back.holder }
	for _, id in TABS do
		if ui.tabs[id].holder.Visible then
			table.insert(head, ui.tabs[id].holder)
		end
	end
	table.insert(head, if ui.low then #head + 1 else 2, ui.code.holder)
	local onStreet = state.tab == "Street"
	for index, button in head do
		button.NextSelectionLeft = head[index - 1] or button
		button.NextSelectionRight = head[index + 1] or button
		button.NextSelectionDown = if onStreet then street:button(state.picked, state.more) else nil
	end
	for index = 1, 2 do
		local button = card:button(index)
		if button then
			local paper = street:button(state.picked, state.more)
			button.NextSelectionUp = if ui.low then ui.code.holder else paper
			button.NextSelectionLeft = if index == 2 then card:button(1) elseif ui.low then paper else nil
			button.NextSelectionRight = if index == 1 then card:button(2) else nil
		end
	end
end

-- ── the layout ──────────────────────────────────────────────────────────────

local function layoutSheets()
	local module = if ui.hasSheets then sheetsModule() else nil
	local shape = string.format("%s %d %d", ui.shape, ui.sheetWide, ui.sheetTall)
	if not module or (sheets and shape == sheetsShape) then
		return
	end
	if sheets then
		pcall(sheets.destroy)
		sheets = nil
	end
	sheetsShape = shape
	local ok, made = pcall(module.new, ui.sheetHost, ui.shape)
	if ok and typeof(made) == "table" then
		sheets = made
	else
		warn("[SeasonController] MISSIONS could not be drawn: " .. tostring(made))
		ui.hasSheets = false
		state.tab = "Street"
	end
end

local function layout()
	local wide, tall = SafeArea.usable(gui)
	if wide <= 0 or tall <= 0 then
		return
	end
	local insets, edges = SafeArea.read(), SafeArea.edges()
	local low = tall < COMPACT
	local narrow = not low and wide < NARROW
	ui.low, ui.shape = low, if low then "low" elseif narrow then "narrow" else "wide"
	local side =
		math.max(if low then 10 elseif narrow then 12 else math.clamp(wide * 0.02, 18, 34), insets.titleSafeX)
	local foot = tall - math.max(if low then 8 elseif narrow then 10 else 20, insets.titleSafeY)
	ui.right = wide - side
	ui.hasSheets = sheetsModule() ~= nil

	-- ── the top: clear of Roblox's own buttons, and of the lobby's clock in the middle ──
	local bar, buttons = insets.top, insets.left
	ui.headTall = if low or narrow then 46 else 52
	ui.headTop = math.max(insets.titleSafeY, if narrow then bar + 4 else 8)
	local mid = ui.headTop + ui.headTall * 0.5
	local head = ui.headTop + ui.headTall + (if low then 6 else 12)
	local from = if narrow or bar <= 0 then side else math.max(side, buttons + 14)
	ui.backWide = if low or narrow then 104 else 118
	ui.back.holder.Position = UDim2.fromOffset(from + ui.backWide * 0.5, mid)
	drawBack()
	drawPurse()
	local clockLeft, clockRight =
		wide * 0.5 - SMITH.ClockWide * 0.5 - 8, wide * 0.5 + SMITH.ClockWide * 0.5 + 8
	-- From the right: the purse, the codes, and on a phone the way to the other page.
	local x = ui.right - math.max(ui.scrip.wide, 84) - 12
	local small = low and wide < 940
	local codeWide = if small then 98 elseif low or narrow then 140 else 168
	ui.code.size = if low or narrow then 17 else 20
	ui.code:set(if small then "CODES" else "GOT A CODE?", nil, "plain", ui.headTall, codeWide)
	ui.code.holder.Position = UDim2.fromOffset(x - codeWide * 0.5, mid)
	x -= codeWide + 12
	ui.oneTab = low
	ui.tabTall = if low then ui.headTall else 50
	ui.tabWide = if low
		then math.min(x - clockRight, 132)
		elseif narrow then (wide - side * 2 - 12) / 2
		else 172
	for index, id in TABS do
		local tape = ui.tabs[id]
		tape.size = if low then 17 else 19
		if low then
			tape.holder.Position = UDim2.fromOffset(x - ui.tabWide * 0.5, mid)
		else
			tape.holder.Position = UDim2.fromOffset(
				side + (index - 0.5) * ui.tabWide + (index - 1) * 12,
				head + ui.tabTall * 0.5
			)
		end
	end
	local pad = ask("InputController", "getScheme") == "Gamepad"
	ui.keyPlace.Visible = pad and ui.hasSheets and not narrow
	if low then
		-- The two bumpers under the one tab.
		ui.keyPlace.Position = UDim2.fromOffset(x - ui.tabWide, head)
		ui.keyPlace.Size = UDim2.fromOffset(ui.tabWide, 22)
	else
		ui.keyPlace.Position = UDim2.fromOffset(side + ui.tabWide * 2 + 24, head + ui.tabTall * 0.5 - 11)
		ui.keyPlace.Size = UDim2.fromOffset(96, 22)
	end
	local title = if wide >= 1500 then "THE LONG NIGHT" else nil
	ui.name:show(title ~= nil)
	if title then
		local after = from + ui.backWide + 14
		local nameWide = math.min(ShopTag.width(title, 27, FONT.Stencil) + 34, clockLeft - after)
		ui.name:set(title, nil, "plain", ui.headTall, nameWide)
		ui.name.holder.Position = UDim2.fromOffset(after + nameWide * 0.5, mid)
	end
	if ui.hasSheets and not low then
		head += ui.tabTall + 10
	end

	-- ── the papers at the foot, or on a phone the one at the side ──
	local streetRight = wide + edges.right
	local ground
	ui.ways = false
	if low then
		local across = math.floor(math.clamp(wide * 0.38, 326, 420))
		local left = wide - side - across
		card:layout(left, head + 2, across, foot - head - 2, "tall")
		streetRight = left - 12
		local strip = 60
		meter:layout(side, foot - strip, streetRight - side, strip)
		ground = foot - strip - 52
	elseif narrow then
		local high = math.clamp(math.floor(tall * 0.31), 226, 290)
		card:layout(side, foot - high, wide - side * 2, high, "narrow")
		local strip = 60
		meter:layout(side, foot - high - 12 - strip, wide - side * 2, strip)
		ground = foot - high - strip - 12 - 48
	else
		local high = math.clamp(math.floor(tall * 0.295), 258, 280)
		local gap = if wide >= 1500 then 26 else 16
		local room = wide - side * 2 - gap * 2
		local meterWide = math.clamp(room * 0.24, 268, 350)
		local waysWide = math.clamp(room * 0.29, 292, 430)
		local cardWide = room - meterWide - waysWide
		card:layout(side, foot - high, cardWide, high, "wide")
		meter:layout(side + cardWide + gap, foot - high, meterWide, high)
		ways:layout(side + cardWide + meterWide + gap * 2, foot - high, waysWide, high)
		ui.ways = true
		ground = foot - high - 84
	end

	-- ── the street behind them, to the edges of the glass ──
	local dx, dy = edges.left, edges.top
	local glass, high = dx + wide + edges.right, dy + tall + edges.bottom
	ui.front.Position = UDim2.fromOffset(-dx, -dy)
	ui.front.Size = UDim2.fromOffset(glass, high)
	local factor = ScaleLayer.getFactor()
	local function snap(value: number): number
		return math.floor(value * factor + 0.5) / factor
	end
	local listWide = dx + streetRight
	local cell = if low
		then math.clamp((streetRight - side) / 5.2, 108, 124)
		elseif narrow then math.clamp(wide / 4, 116, 140)
		else math.clamp(wide / 10.4, 124, 158)
	-- The arm is clear of the header, and the papers between it and the pavement.
	local arm = dy + head + (if low then 4 elseif narrow then 12 else 20)
	local string_ = if low then 14 else 24
	local below = arm + (if low then 19 else 24) + string_
	local gap = if low then 9 else 13
	local free = dy + ground - below - (if low then 34 else 46) - gap
	local tagTall = math.floor(math.clamp(free * 0.54, 66, 116))
	local moreTall = math.floor(math.clamp(free * 0.46, 60, 100))
	street:layout({
		glass = glass,
		wide = listWide,
		tall = math.ceil(high),
		cell = snap(cell),
		head = arm,
		ground = dy + ground,
		kerb = dy + ground + (if low then 11 else 15),
		tagWide = math.floor(cell * 0.77),
		tagTall = tagTall,
		moreTall = moreTall,
		string = string_,
		gap = gap,
		compact = low or narrow,
		snap = snap,
		lead = dx + side,
		tail = if low then 24 else side + edges.right,
	})
	-- Five lamps on or back, for whoever has no finger to push the street with.
	local touch = ask("InputController", "isTouchScheme") == true
	for step, tape in ui.steps do
		tape:show(not touch and not pad and state.tab == "Street")
		tape:set(if step < 0 then "<" else ">", nil, "plain", 58, 46)
		tape.holder.Position = UDim2.fromOffset(
			if step < 0 then side + 14 else (if low then streetRight - 34 else wide - side - 14),
			ground - (if low then 20 else 34)
		)
	end

	-- ── MISSIONS, in all the room under the header ──
	ui.sheetWide, ui.sheetTall = wide - side * 2, foot - head
	ui.sheetHost.Position = UDim2.fromOffset(side, head)
	ui.sheetHost.Size = UDim2.fromOffset(ui.sheetWide, ui.sheetTall)
	if state.tab == "Sheets" then
		layoutSheets()
	end
end

-- ── turning to a tab, and to a lamp ─────────────────────────────────────────

local function landing(): GuiObject?
	if state.tab == "Sheets" and sheets then
		local ok, button = pcall(sheets.focus)
		return if ok and button then button else ui.back.holder
	end
	return street:button(state.picked, state.more) or card:button() or ui.back.holder
end

local function turnTo(tab: string)
	if tab == "Sheets" and sheetsModule() == nil then
		tab = "Street"
	end
	state.tab = tab
	layout()
	tab = state.tab
	local on = tab == "Street"
	street:show(on)
	card.root.Visible = on
	meter.root.Visible = on
	ways.root.Visible = on and ui.ways
	ui.sheetHost.Visible = not on
	ui.veil.BackgroundTransparency = if on then 1 else 0.42
	if not on and sheets then
		pcall(sheets.refresh)
	end
	refresh()
end

--[[ `how`: "go" brings the lamp into the middle, "reach" no further than it takes to see it, nil leaves the street. ]]
function pick(lamp: number, more: boolean, how: string?)
	local entry = SeasonConfig.Lamps[lamp]
	if not entry then
		return
	end
	state.picked, state.more = lamp, more and entry.more ~= nil
	state.note = nil
	refresh()
	if how == "go" then
		street:goTo(lamp)
		GamepadFocus.capture(card:button())
	elseif how then
		street:goTo(lamp, false, true)
	end
end

-- ── build ───────────────────────────────────────────────────────────────────

--[[ Codes are typed in over this page. When that goes, a controller is back on the word it went there with. ]]
local function openCodes()
	UiSound.play(AudioConfig.UI.MenuHover)
	ask("CodesController", "open")
	local codes = player:WaitForChild("PlayerGui"):FindFirstChild("FL_Codes_Panel")
	if codes and codes:IsA("ScreenGui") and codes.Enabled then
		local heard: RBXScriptConnection
		heard = codes:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not codes.Enabled then
				heard:Disconnect()
				if state.open then
					setSuppressed(false)
					setSuppressed(true)
					GamepadFocus.capture(ui.code.holder)
				end
			end
		end)
	end
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Season"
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
	-- The night is drawn on it. It eats a stray press and reaches past the safe area to the glass.
	local scrim = Widgets.scrim(layer, 0)
	-- The list with the lamps, from the corner of the glass as well. Nothing of it is there to be pressed but the papers.
	ui.front = Widgets.frame(layer, "Front", COLOR.Background, 1)
	street = Street.new(scrim, ui.front, function(lamp: number, more: boolean)
		UiSound.play(AudioConfig.UI.MenuHover)
		pick(lamp, more, "reach")
		-- A controller that has chosen one wants to do something with it.
		GamepadFocus.capture(card:button())
	end)
	-- The card follows the stick: what it comes to is what is picked.
	trove:connect(GuiService:GetPropertyChangedSignal("SelectedObject"), function()
		local selected = GuiService.SelectedObject
		if not state.open or state.tab ~= "Street" or not selected or not selected:IsDescendantOf(gui) then
			return
		end
		local lamp, more = street:whose(selected)
		if lamp and (state.picked ~= lamp or state.more ~= more) then
			pick(lamp, more, "reach")
		end
	end)
	trove:add(function()
		street:destroy()
	end)
	-- Over the night and under the papers, for MISSIONS. It is on the scrim, which no press has to get through.
	ui.veil = Widgets.frame(scrim, "Veil", COLOR.Background, 1)
	ui.veil.Size = UDim2.fromScale(1, 1)
	ui.veil.ZIndex = 5

	card = GiftCard.new(layer, trove)
	meter = Meter.new(layer)
	ways = Ways.new(layer)
	ui.sheetHost = Widgets.frame(layer, "Sheets", COLOR.Background, 1)
	ui.sheetHost.Visible = false

	ui.headTall, ui.headTop, ui.right, ui.backWide = 50, 8, 0, 118
	ui.back = Paper.tape(layer, "Back", 21, -0.8, trove, function()
		SeasonController:close()
	end)
	ui.name = Paper.tape(layer, "Name", 27, 0.5)
	ui.scrip = Paper.tape(layer, "Scrip", 20, -0.6)
	ui.code = Paper.tape(layer, "Code", 20, 0.7, trove, openCodes)
	ui.tabs = {}
	for index, id in TABS do
		ui.tabs[id] = Paper.tape(layer, id .. "Tab", 19, if index == 1 then -0.7 else 0.8, trove, function()
			if state.tab ~= id then
				UiSound.play(AudioConfig.UI.MenuPage)
				turnTo(id)
				GamepadFocus.capture(landing())
			end
		end)
	end
	ui.steps = {}
	for _, step in { -5, 5 } do
		ui.steps[step] = Paper.tape(layer, if step < 0 then "Before" else "After", 26, 0, trove, function()
			UiSound.play(AudioConfig.UI.MenuHover)
			street:step(step)
		end)
		ui.steps[step].holder.Selectable = false
	end
	ui.keyPlace = Widgets.frame(layer, "KeyPlace", COLOR.Background, 1)
	ui.keys = Widgets.frame(ui.keyPlace, "Keys", COLOR.Background, 1)
	ui.keys.Size = UDim2.fromScale(1, 1)
	trove:add(TabKeys.on(gui, ui.keys, function(step: number)
		if not ui.hasSheets then
			return false
		end
		UiSound.play(AudioConfig.UI.MenuPage)
		turnTo(TabKeys.beside(TABS :: { string }, state.tab, step))
		return landing()
	end))
end

-- ── what arrives ────────────────────────────────────────────────────────────

-- The server's own words when it has sent some, in the voice of this page.
local function wordsFor(reason: any): string
	if typeof(reason) == "string" and #reason < 120 and string.find(reason, " ") then
		local text = string.lower(reason)
		return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
	end
	return "That did not work. Try again in a moment."
end

local function onGift(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local lamp, more = payload.lamp, payload.more == true
	if typeof(lamp) ~= "number" or not SeasonConfig.Lamps[lamp] then
		return
	end
	local waits = state.waits
	if waits and waits.lamp == lamp and waits.more == more then
		state.waits = nil
	end
	local shown = state.open and state.tab == "Street" and state.picked == lamp and state.more == more
	if payload.ok ~= true then
		if shown then
			UiSound.play(AudioConfig.UI.MenuBack)
			say(wordsFor(payload.reason))
		end
		-- What it says no to may have been true here: the whole of it again.
		ask("ProgressionController", "ask")
		return
	end
	if more then
		state.bought = SeasonConfig.with(state.bought, lamp)
	else
		state.taken = SeasonConfig.with(state.taken, lamp)
	end
	SeasonController.changed:fire()
	if not state.open then
		return
	end
	local entry = SeasonConfig.Lamps[lamp]
	local given = payload.gift
	local instead = typeof(given) == "table"
		and given.kind == "Scrip"
		and typeof(given.amount) == "number"
		and (if more then entry.more else entry.gift).kind ~= "Scrip"
	if shown then
		state.note = if instead
			then string.format("You had it already. %s %d instead.", SIGN, given.amount)
			else nil
	end
	refresh()
	if shown then
		card:land()
		UiSound.play(AudioConfig.UI.WaveCleared)
		GamepadFocus.capture(card:button())
	end
end

-- ── public API ──────────────────────────────────────────────────────────────

function SeasonController:isOpen(): boolean
	return state.open
end

-- Whether there is a season for this page to show.
function SeasonController:isOn(): boolean
	return SeasonConfig.isOn(now())
end

-- Whether a gift waits to be taken: the orange square at the menu's word.
function SeasonController:hasNews(): boolean
	return SeasonConfig.isOn(now()) and (waiting(season())) > 0
end

-- What the menu's row says under THE STREET.
function SeasonController:line(): string
	local kept = season()
	if not kept or not SeasonConfig.isOn(now()) then
		return "30  LAMPS  30  GIFTS"
	end
	local count = waiting(kept)
	if count > 0 then
		return if count == 1 then "GIFT  WAITING" else count .. "  GIFTS  WAITING"
	end
	return if kept.lit >= COUNT
		then "ALL  30  LAMPS  LIT"
		else string.format("LAMP  %d  OF  %d", kept.lit, COUNT)
end

-- Which lamp a thing of the season lies under, in either row. Nil for what is not of it.
function SeasonController:lampOf(kind: string, id: string): number?
	for index, lamp in SeasonConfig.Lamps do
		for _, gift in { lamp.gift, lamp.also or lamp.gift, lamp.more or lamp.gift } do
			if gift.kind == kind and gift.id ~= nil and gift.id == id then
				return index
			end
		end
	end
	return nil
end

-- Where to begin: the newest gift that waits, else the lamp that is next.
local function begin(kept: any): (number, number)
	if not kept then
		return 1, 1
	end
	local _, first, last = waiting(kept)
	local newest = math.max(kept.lit, 1)
	if last == newest then
		return newest, newest
	elseif first then
		return first :: number, first :: number
	end
	return math.min(kept.lit + 1, COUNT), newest
end

local function come(tab: string, lamp: number?)
	-- (After its last day it can still be looked at, before its first there is nothing to see.)
	if not gui or not (SeasonConfig.isOn(now()) or SeasonConfig.isOver(now())) then
		return
	end
	furnish()
	local kept = season()
	local asked = if typeof(lamp) == "number" and SeasonConfig.Lamps[lamp] then lamp else nil
	if state.open then
		if state.tab ~= tab then
			turnTo(tab)
		end
		if asked and tab == "Street" then
			pick(asked, false, "go")
		else
			GamepadFocus.capture(landing())
		end
		return
	end
	state.open = true
	state.note = nil
	ask("ProgressionController", "ask")
	gui.Enabled = true
	setSuppressed(true)
	FreeCursor.take(restore)
	local target, middle = begin(kept)
	state.picked, state.more = asked or target, false
	turnTo(tab)
	street:goTo(asked or middle, true)
	-- What has been lit since the last look goes on while they watch: for the first look, what still waits there.
	if kept then
		local from = state.seen
		if not from then
			from = kept.lit
			while from > 0 and not SeasonConfig.has(kept.taken, from) do
				from -= 1
			end
		end
		if tab == "Street" and from < kept.lit then
			street:strike(from + 1, kept.lit)
			refresh()
		end
		state.seen = kept.lit
	end
	street:wake()
	GamepadFocus.capture(landing())
	UiSound.play(AudioConfig.UI.PullChain)
end

--[[ `lamp` for a certain one, as when somebody comes from a thing in INVENTORY that lies under it. ]]
function SeasonController:open(lamp: number?)
	come("Street", lamp)
end

function SeasonController:openSheets()
	come("Sheets")
end

function SeasonController:close()
	--[[ The menu's row shuts whatever its words have opened when a round begins. CODES is not one of them while this
	     page has its place, so it goes from here: over the street, or by itself out of SETTINGS. ]]
	if ask("CodesController", "isOpen") == true then
		ask("CodesController", "close")
	end
	if not state.open then
		return
	end
	state.open = false
	local selected = GuiService.SelectedObject
	street:rest()
	gui.Enabled = false
	if selected and selected:IsDescendantOf(gui) then
		GamepadFocus.release(selected)
	end
	FreeCursor.giveBack(restore)
	setSuppressed(false)
	if menuIsOpen() then
		ask("MainMenuController", "reassertSuppression")
	end
	UiSound.play(AudioConfig.UI.MenuBack)
	SeasonController.changed:fire()
end

function SeasonController:toggle()
	if state.open then
		self:close()
	else
		self:open()
	end
end

-- For UI/TourController: what to light of it by name, and the button a controller goes to.
function SeasonController:spot(name: string): ({ GuiObject }, GuiButton?)
	if not gui then
		return {}, nil
	end
	furnish()
	if name == "Close" then
		return { ui.back.holder }, ui.back.holder
	elseif name == "Take" then
		local button = card:button()
		return { button }, button
	elseif name == "Lamp" then
		local button = street:button(state.picked, state.more)
		return { button }, button
	elseif name == "Codes" then
		return { ui.code.holder }, ui.code.holder
	end
	return {}, nil
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function SeasonController:init()
	-- No season is announced, so there is nothing to build: a day that is set is set before the server starts.
	if SeasonConfig.Enabled and SeasonConfig.StartsAt > 0 then
		build()
		furnish = Later.on("SeasonController", fill)
	end
end

function SeasonController:start()
	if not gui then
		return
	end
	trove:connect(Remotes.Event.GiftTaken.OnClientEvent, onGift)
	local mirror: any = Registry.find("ProgressionController")
	if mirror then
		trove:add(mirror.changed:connect(function()
			-- The server has said all of it now: what we had added is in there, or it was never so.
			if not state.waits then
				local kept = mirror:getSeason()
				if kept then
					state.taken = bit32.band(state.taken, bit32.bnot(kept.taken))
					state.bought = bit32.band(state.bought, bit32.bnot(kept.bought))
				end
			end
			local kept = season()
			if state.open and kept and state.tab == "Street" then
				-- Lit while they stand here: it goes on in front of them.
				local seen = state.seen
				if seen and kept.lit > seen then
					street:strike(seen + 1, kept.lit)
				end
				state.seen = kept.lit
			end
			if state.open and state.tab == "Sheets" and sheets then
				pcall(sheets.refresh)
			end
			refresh()
			SeasonController.changed:fire()
		end))
	end
	for _, at in WORN do
		if at then
			trove:connect(player:GetAttributeChangedSignal(at), refresh)
		end
	end
	trove:connect(player:GetAttributeChangedSignal(PA.Scrip), refresh)

	-- A round that begins for this player takes it down, as it does the shop.
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		local round = Workspace:GetAttribute(Attributes.Game.RoundState)
		local watching = Enums.SurvivorState.Spectating
		if
			state.open
			and (round == Enums.RoundState.Starting or round == Enums.RoundState.InProgress)
			and player:GetAttribute(PA.LeftMatch) ~= true
			and Attributes.get(player, PA.State, watching) ~= watching
		then
			SeasonController:close()
		end
	end)
	-- (Deferred, so that the vote has heard of it first.)
	for _, news in
		{ Remotes.Event.MapVoteStarted, Remotes.Event.MapVoteResult, Remotes.Event.DifficultyVoteState }
	do
		trove:connect(news.OnClientEvent, function()
			task.defer(function()
				if state.open then
					drawBack()
				end
			end)
		end)
	end

	trove:add(SafeArea.changed:connect(function()
		if state.open then
			turnTo(state.tab)
		end
	end))
	local input: any = Registry.find("InputController")
	if input and input.schemeChanged then
		trove:add(input.schemeChanged:connect(function()
			if state.open then
				turnTo(state.tab)
				GamepadFocus.capture(landing())
			end
		end))
	end
	trove:add(WayBack.on(gui, function()
		SeasonController:close()
	end))
end

function SeasonController:destroy()
	if sheets then
		pcall(sheets.destroy)
		sheets = nil
	end
	trove:destroy()
end

Registry.register("SeasonController", SeasonController)

return SeasonController
