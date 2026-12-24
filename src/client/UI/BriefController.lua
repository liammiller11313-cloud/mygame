--!nonstrict
--[[
	BriefController — what there is to do, on one page: once by itself, and whenever
	somebody asks.

	── TONIGHT'S JOB ───────────────────────────────────────────────────────────
	Comes up at the ready gate of a player's first round of Campaign, in the place of
	REQUISITIONS: three pictures with a line under each, and READY. It is the calmest half
	minute there is, nobody is shooting, and the page it stands in for is five things a new
	player cannot pay for. SHOP on it opens that one.

	Put away in any way it says READY, as REQUISITIONS does, or whoever closed it would be
	waited for. And like that page it takes only the trigger: the legs, the prompts and the
	touch pad stay, because a team that is getting ready walks about.

	Once. That it was seen is written down like a tip (LessonConfig.BriefMark, with the
	player's settings), and it asks whether that is known before it comes, as they do.

	── HOW TO PLAY ─────────────────────────────────────────────────────────────
	The same three pictures, smaller, over every button there is, each by the key it is on
	at that moment. From PAUSE and from SETTINGS. SHOW TIPS AGAIN forgets everything that
	was ever taught, this page included. Alone, the round stands still behind it, as it
	does behind PAUSE.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local LessonConfig = require(Shared.Config.LessonConfig)
local Registry = require(Shared.Util.Registry)
local Rivals = require(Shared.Util.Rivals)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Covering)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local KeyCap = require(script.Parent.KeyCap)
local PadGlyph = require(script.Parent.PadGlyph)
local RivalsKit = require(script.Parent.RivalsKit)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local GA = Attributes.Game
local PA = Attributes.Player

local TAUGHT = "taught" -- SettingsConfig's row of marks

-- The two pages there are.
local GATE = "Gate"
local HOW_TO = "HowTo"

--[[ In reference px, on a computer and a tablet, and on a phone, which draws all of it at
     three quarters and has half the height. The three pictures stand over their words at the
     gate, and beside them where the buttons need the room. A button's row is its key, and
     beside that its name over what it is for. ]]
local WIDE = table.freeze({ [GATE] = 800, [HOW_TO] = 1040 })
local PAD = 16
local GAP = 12
local FULL = table.freeze({
	[GATE] = table.freeze({ picture = 92, say = 22, why = 16 }),
	[HOW_TO] = table.freeze({ picture = 56, say = 20, why = 16 }),
	row = table.freeze({ tall = 50, cap = 42, name = 20, what = 16, over = 6 }),
})
local PHONE = table.freeze({
	[GATE] = table.freeze({ picture = 72, say = 22, why = 18 }),
	[HOW_TO] = table.freeze({ picture = 46, say = 19, why = 16 }),
	row = table.freeze({ tall = 46, cap = 40, name = 19, what = 16, over = 4 }),
})
local COLUMNS = 3
-- READY and GOT IT, and the quieter one beside them on each page.
local FIRST_WIDE = 200
local SECOND_WIDE = table.freeze({ [GATE] = 110, [HOW_TO] = 190 })

-- How long it waits at the gate to hear whether it was seen before, and between two times of asking.
local WAIT = 6
local ASK = 0.25
-- Up this long, it has been seen, whoever put it away.
local SEEN = 4

--[[ What REQUISITIONS takes at the ready gate: whatever does something to the world with a
     weapon, a controller's two buttons that change it, and the two keys that open another
     panel over this one. ]]
local MUTED = {
	"Fire",
	"Aim",
	"Reload",
	"Melee",
	"Shove",
	"Throw",
	"UseItem",
	"Heal",
	"NextWeapon",
	"PreviousWeapon",
	"Backpack",
	"Requisitions",
}

local BriefController = {}
local trove = Trove.new()
local player = Players.LocalPlayer

local gui: ScreenGui
local chrome: any
local panel: Frame
local ui: any = { cards = {} }

local state = {
	page = nil :: string?, -- which of the two is up
	gate = false, -- TONIGHT'S JOB is up, or is to be again when HOW TO PLAY over it is done
	openedAt = 0,
	above = 0, -- the foot of what hangs from the top of the screen, as the page was placed
	askedSince = nil :: number?, -- when the gate first asked, while it is not known
	asking = false, -- and it is going to again
	holds = nil :: string?, -- "Soft" or "Hard": what it has taken from the player
	free = false, -- and whether that was there to take, or another panel had it
	from = nil :: Instance?, -- where a controller's highlight was
}
local restore =
	{ cameraMode = nil :: any, cameraZoom = nil :: any, cameraMinZoom = nil :: any, mouseIcon = nil :: any }

local function ask(controllerName: string, method: string, ...: any): any
	local controller = Registry.find(controllerName)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller, ...)
		return if ok then answer else nil
	end
	return nil
end

local function holding(): boolean
	return Workspace:GetAttribute(GA.ReadyHold) == true
end

local function isReady(): boolean
	return Attributes.get(player, PA.Ready, false) == true
end

-- ── what it takes from the player while it is up ────────────────────────────

--[[ Whether another full panel or the menu is up as well, and has the controls. They are
     that one's to give back then. REQUISITIONS at the gate has only the trigger. ]]
local function sharesScreen(): boolean
	for _, name in Covering.Screens do
		local other = name ~= "BriefController" and ask(name, "isOpen") == true
		if other and ask(name, "leavesControls") ~= true then
			return true
		end
	end
	return ask("MainMenuController", "isOpen") == true
end

--[[ "Soft" is the trigger only, "Hard" is everything, nil gives it all back. The scrim is a
     button that eats every tap on the screen, so there is none while the pad is in use. ]]
local function hold(how: string?)
	local free = not sharesScreen()
	if state.holds == how and state.free == free then
		return
	end
	if how == "Soft" or state.holds == "Soft" then
		ask("InputController", "setMuted", if how == "Soft" then MUTED else nil)
	end
	state.holds, state.free = how, free
	chrome.scrim.Visible = how ~= "Soft"
	if not free then
		return
	end
	ask("CrosshairController", "setVisible", how == nil and not Covering.anyOpen())
	ask("InputController", "setEnabled", how ~= "Hard")
	ask("PromptController", "setEnabled", how ~= "Hard")
	ask("TouchController", "setVisible", how ~= "Hard")
end

-- ── the page ────────────────────────────────────────────────────────────────

local function lines(parent: Instance, name: string, font: Enum.Font, size: number, color: Color3)
	local label = Widgets.label(parent, name, font, size, color)
	label.TextWrapped = true
	return label
end

local function buildButton(name: string, first: boolean, onPress: () -> ())
	local button = Widgets.button(panel, name)
	button.BackgroundColor3 = if first then COLOR.AccentDim else COLOR.PanelRaised
	button.BackgroundTransparency = if first then 0 else 0.1
	local stroke = Widgets.edge(button, SHAPE.Tile, if first then COLOR.AccentBright else COLOR.Border)
	local size = if first then 24 else 18
	local label = Widgets.label(button, "Label", FONT.Heading, size, COLOR.TextPrimary)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	if not first then
		Widgets.outlineHover(trove, button, stroke)
	end
	trove:connect(button.Activated, onPress)
	return { frame = button, label = label }
end

--[[ What this page is written down as. The Backrooms' Campaign is another job than every other map's,
     so whoever has read the one still gets the other. ]]
local function markOf(): string
	return if CampaignConfig.wayOut() then LessonConfig.WayOutMark else LessonConfig.BriefMark
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Brief"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Settings - 1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	local layer = ScaleLayer.new(gui, "Scaled")

	chrome = Widgets.panel(layer, trove, CampaignConfig.TowersJob.Title, function()
		BriefController:dismiss()
	end)
	panel = chrome.frame
	-- A panel is thinner toward its foot. This one is read to its last line, and on a phone the health bars were read with it.
	local fade = panel:FindFirstChildWhichIsA("UIGradient")
	if fade then
		fade.Enabled = false
	end

	for index = 1, 3 do
		local card = Widgets.frame(panel, "Card" .. index, COLOR.PanelRaised, 0.2)
		Widgets.edge(card, SHAPE.Card, COLOR.Border)
		local box = Widgets.frame(card, "Picture", COLOR.PanelRaised, 1)
		ui.cards[index] = {
			frame = card,
			box = box,
			say = lines(card, "Say", FONT.Heading, FULL[GATE].say, COLOR.TextPrimary),
			why = lines(card, "Why", FONT.Body, FULL[GATE].why, COLOR.TextSecondary),
		}
	end
	ui.keys = Widgets.frame(panel, "Buttons", COLOR.Panel, 1)

	ui.count = Widgets.label(panel, "Count", FONT.Heading, 18, COLOR.TextSecondary)
	ui.count.RichText = true
	ui.first = buildButton("Ready", true, function()
		BriefController:dismiss()
	end)
	ui.second = buildButton("Second", false, function()
		if state.page == HOW_TO then
			ask("LessonController", "again")
			ui.second.label.Text = "TIPS WILL SHOW"
			UiSound.play(AudioConfig.UI.MenuConfirm)
		else
			-- Seen, and not READY yet: that is on the page this opens.
			ask("SettingsController", "addMark", TAUGHT, markOf())
			BriefController:close()
			ask("RequisitionController", "openAtGate")
		end
	end)
end

--[[ How big one of the two lines of three cards may be set, and how many rows it takes: on
     one row, all three of them, if a little smaller does it, and otherwise on as many as the
     longest needs. ]]
local function fit(cards: any, line: string, size: number, font: Enum.Font, room: number): (number, number)
	local small, rows = size, 1
	for _, card in cards do
		small = math.min(small, TouchLayout.fitText(card[line], font, room, size, size - 2))
	end
	for _, card in cards do
		if TouchLayout.textWidth(card[line], small, font) > room then
			rows = math.max(rows, TouchLayout.textRows(card[line], size, font, room))
		end
	end
	return if rows > 1 then size else small, rows
end

--[[ As narrow as `text` can be set without taking another row, so that two rows come out
     about as long as each other and none has a last word to itself. ]]
local function evenly(text: string, size: number, font: Enum.Font, room: number): number
	local rows = TouchLayout.textRows(text, size, font, room)
	if rows < 2 then
		return room
	end
	while room > 40 and TouchLayout.textRows(text, size, font, room - 6) == rows do
		room -= 6
	end
	return room
end

--[[ The three pictures and their words, all three rows of them level: `flat` with the
     picture beside the words. Returns how tall they come out. ]]
local function dressCards(cards: any, top: number, wide: number, flat: boolean, size: any): number
	local across = math.floor((wide - PAD * 2 - GAP * 2) / 3)
	local inset = 10
	local left = if flat then inset + size.picture + 10 else inset
	local room = across - left - inset
	local saySize, over = fit(cards, "say", size.say, FONT.Heading, room)
	local whySize, under = fit(cards, "why", size.why, FONT.Body, room)
	local sayTall, whyTall = over * (size.say + 2) + 2, under * (size.why + 2) + 2
	local words = sayTall + 2 + whyTall
	local tall = if flat
		then math.max(size.picture, words) + inset * 2
		else inset * 2 + size.picture + 10 + words
	for index, card in cards do
		local shown = ui.cards[index]
		shown.frame.Position = UDim2.fromOffset(PAD + (index - 1) * (across + GAP), top)
		shown.frame.Size = UDim2.fromOffset(across, tall)
		shown.box.AnchorPoint = if flat then Vector2.new(0, 0.5) else Vector2.new(0.5, 0)
		shown.box.Position = if flat then UDim2.new(0, inset, 0.5, 0) else UDim2.new(0.5, 0, 0, inset)
		shown.box.Size = UDim2.fromOffset(size.picture, size.picture)
		if shown.glyph then
			shown.glyph:destroy()
		end
		shown.glyph = PadGlyph.build(shown.box, card.picture, size.picture)
		if shown.glyph then
			shown.glyph:setColor(COLOR.AccentBright)
			shown.glyph:setVisible(true)
		end
		local first = if flat then (tall - words) / 2 else inset + size.picture + 10
		for _, line in
			{
				{ shown.say, card.say, saySize, FONT.Heading, first, sayTall },
				{ shown.why, card.why, whySize, FONT.Body, first + sayTall + 2, whyTall },
			}
		do
			local label = line[1]
			label.Text, label.TextSize = line[2], line[3]
			label.TextXAlignment = if flat then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
			local narrow = if flat then room else evenly(line[2], line[3], line[4], room)
			label.Position = UDim2.fromOffset(left + (room - narrow) / 2, line[5])
			label.Size = UDim2.fromOffset(narrow, line[6])
		end
	end
	return tall
end

--[[ What stands on each button for somebody playing this way, and beside it what it is
     for: three columns, read downwards. One with no key on what is in their hands is left
     out. Returns how tall they come out. ]]
local function dressKeys(top: number, wide: number, size: any): number
	for _, child in ui.keys:GetChildren() do
		child:Destroy()
	end
	local mode = ask("InputController", "getScheme") or "Desktop"
	local rows = {}
	for _, button in LessonConfig.Buttons :: any do
		local way = (button.on and button.on[mode]) or {}
		local action = way.action or button.action
		local fits = not button.schemes or table.find(button.schemes, mode) ~= nil
		local sign = if fits then KeyCap.of(action, mode, way.picture) else nil
		local instead = way.instead and not sign
		if instead then
			sign = KeyCap.of(way.instead, mode)
		end
		if sign then
			local also = if way.also and not instead then KeyCap.of(way.also, mode) else nil
			table.insert(rows, { signs = { sign, also }, name = button.name, what = way.what or button.what })
		end
	end

	local down = math.ceil(#rows / COLUMNS)
	local across = (wide - PAD * 2 - GAP * (COLUMNS - 1)) / COLUMNS
	for column = 0, COLUMNS - 1 do
		-- The words of a column start on one line, clear of its widest key.
		local caps = 0
		local mine = {}
		for index = column * down + 1, math.min((column + 1) * down, #rows) do
			local y = (#mine + 0.5) * size.tall + #mine * size.over
			local x = column * (across + GAP)
			for _, sign in rows[index].signs do
				local cap = KeyCap.new(ui.keys, size.cap)
				cap.frame.Position = UDim2.fromOffset(x, y)
				x += cap:show(sign) + 6
			end
			caps = math.max(caps, x - column * (across + GAP) - 6)
			table.insert(mine, { row = rows[index], y = y })
		end
		for _, entry in mine do
			local x = column * (across + GAP) + caps + 10
			local room = across - caps - 10
			local name = Widgets.label(ui.keys, "Name", FONT.Heading, size.name, COLOR.TextPrimary)
			name.Position = UDim2.fromOffset(x, entry.y - size.name - 1)
			name.Size = UDim2.fromOffset(room, size.name + 2)
			name.Text = entry.row.name
			local what = Widgets.label(ui.keys, "What", FONT.Body, size.what, COLOR.TextSecondary)
			what.Position = UDim2.fromOffset(x, entry.y + 2)
			what.Size = UDim2.fromOffset(room, size.what + 2)
			what.TextSize = TouchLayout.fitText(entry.row.what, FONT.Body, room, size.what, 11)
			what.Text = entry.row.what
		end
	end
	local tall = down * size.tall + (down - 1) * size.over
	ui.keys.Position = UDim2.fromOffset(PAD, top)
	ui.keys.Size = UDim2.fromOffset(wide - PAD * 2, tall)
	return tall
end

--[[ Who is ready, and on a phone the seconds to the start, whose big number the page has the
     place of there. In the words REQUISITIONS has for them. ]]
local function refresh()
	if state.page ~= GATE then
		return
	end
	local left = ask("WaveController", "getWaveTimeRemaining") or 0
	local ready = tonumber(Workspace:GetAttribute(GA.ReadyCount)) or 0
	local needed = tonumber(Workspace:GetAttribute(GA.ReadyNeeded)) or 0
	local words = {}
	if left > 0 and TouchLayout.now().short then
		local what = if holding() then "STARTS IN" else "FIRST WAVE IN"
		table.insert(words, string.format("%s %d", what, math.ceil(left)))
	end
	if holding() and needed > 1 then
		table.insert(words, string.format("%d / %d READY", ready, needed))
	end
	ui.count.Text = table.concat(words, "\n")
	-- Still reading as the gate lifts, there is nothing left to be ready for.
	ui.first.label.Text = if holding() then "READY" else "GOT IT"
end

--[[ The whole page for the screen as it is, the way they are playing and which of the two it
     is. At the gate on a tablet it is beside the pad, as REQUISITIONS is, and under the big
     number wherever there is room for both. ]]
local function place()
	if not state.page then
		return
	end
	local screen = TouchLayout.now()
	local howTo = state.page == HOW_TO
	local left, right = LAYOUT.ScreenMargin, screen.width - LAYOUT.ScreenMargin
	if not howTo and screen.touch and not screen.short then
		left, right = TouchLayout.promptRoom(screen)
	end
	local wide = math.min(WIDE[state.page], right - left)
	local size = if screen.short then PHONE else FULL
	local gap = if screen.short then 8 else GAP + 2

	--[[ Campaign's job, but for somebody who is in a round of the other kind. ]]
	local round = Workspace:GetAttribute(GA.RoundState)
	local on = round == Enums.RoundState.Starting or round == Enums.RoundState.InProgress
	local waves = howTo and on and Workspace:GetAttribute(GA.Mode) ~= "Campaign"
	-- The job on this map, which between rounds is only the one played last.
	local job = if on then CampaignConfig.Guide.Brief else CampaignConfig.TowersJob
	local top = PANEL.HeaderHeight + gap + 2
	local cards = if waves and Rivals.isOn()
		then RivalsKit.HowTo
		elseif waves then LessonConfig.Waves
		else job.Rows
	top += dressCards(cards, top, wide, howTo, size[state.page]) + gap
	ui.keys.Visible = howTo
	if howTo then
		top += dressKeys(top, wide, size.row) + gap
	end

	local tall = math.max(screen.tap, 48)
	local second = SECOND_WIDE[state.page]
	ui.first.label.Text = "GOT IT"
	ui.first.frame.Position = UDim2.fromOffset(wide - PAD - FIRST_WIDE, top)
	ui.first.frame.Size = UDim2.fromOffset(FIRST_WIDE, tall)
	ui.second.label.Text = if howTo then "SHOW TIPS AGAIN" else "SHOP"
	ui.second.frame.Position = UDim2.fromOffset(wide - PAD - FIRST_WIDE - GAP - second, top)
	ui.second.frame.Size = UDim2.fromOffset(second, tall)
	ui.count.Visible = not howTo
	ui.count.Position = UDim2.fromOffset(PAD, top)
	ui.count.Size = UDim2.fromOffset(wide - PAD * 2 - FIRST_WIDE - GAP * 2 - second, tall)

	chrome.close.Visible = howTo
	Widgets.fitTitle(chrome.title, if howTo then "HOW TO PLAY" else job.Title, wide)
	-- Never past the edges: `screen` is camera.ViewportSize over ScaleLayer.getFactor(), less the notch.
	local high = math.min(top + tall + PAD, screen.height - 8)
	local y = (screen.height - high) / 2
	state.above = TopStack.bottom()
	if not howTo then
		-- Under it, or with no room for that over the whole of it, caption and all.
		local clock = TouchLayout.countdown(screen.height, state.above, true)
		local under = clock.centre + clock.height / 2 + LAYOUT.ElementGap
		local over = clock.centre - clock.height / 2 - LAYOUT.ElementGap
		y = if under + high <= screen.height - LAYOUT.ScreenMargin
			then math.max(y, under)
			else math.min(y, over)
	end
	panel.Position = UDim2.fromOffset((left + right) / 2, y + high / 2)
	panel.Size = UDim2.fromOffset(wide, high)
	refresh()
end

-- ── coming and going ────────────────────────────────────────────────────────

local function show(page: string)
	state.page = page
	-- HOW TO PLAY is asked for from SETTINGS, which stays up under it. PAUSE is over both.
	gui.DisplayOrder = UITheme.DisplayOrder.Settings + (if page == HOW_TO then 1 else -1)
	gui.Enabled = true
	place()
	hold(if page == GATE and holding() then "Soft" else "Hard")
	FreeCursor.take(restore)
	GamepadFocus.capture(ui.first.frame)
end

local function hide()
	state.page = nil
	gui.Enabled = false
	GamepadFocus.release(ui.first.frame)
	hold(nil)
	FreeCursor.giveBack(restore)
	if ask("MainMenuController", "isOpen") == true then
		ask("MainMenuController", "reassertSuppression")
	end
end

-- That it was seen, for somebody who was there to see it.
local function noteSeen()
	if os.clock() - state.openedAt >= SEEN and Attributes.get(player, PA.Idle, false) ~= true then
		ask("SettingsController", "addMark", TAUGHT, markOf())
	end
end

--[[ Asked by REQUISITIONS as it is about to open by itself at the ready gate: whether the
     gate is this page's. `again` asks once more, for as long as it is not known yet
     whether the player has seen it: a page that comes back every evening is worse than a
     shop that opens a second late. ]]
function BriefController:takesGate(again: () -> ()): boolean
	if state.gate then
		return true
	end
	if Workspace:GetAttribute(GA.Mode) ~= "Campaign" or not holding() then
		return false
	end
	local marks = ask("SettingsController", "getMarks", TAUGHT) or {}
	if marks[markOf()] then
		return false
	end
	if ask("LessonController", "knows") ~= true then
		local since = state.askedSince
		if since and os.clock() - since > WAIT then
			return false
		end
		state.askedSince = since or os.clock()
		if not state.asking then
			state.asking = true
			task.delay(ASK, function()
				state.asking = false
				again()
			end)
		end
		return true
	end
	state.gate, state.openedAt = true, os.clock()
	show(GATE)
	return true
end

-- HOW TO PLAY. Not over a film, like PAUSE and SETTINGS, which lead here.
function BriefController:openHowTo()
	if state.page == HOW_TO or ask("CutsceneController", "isRunning") == true then
		return
	end
	state.from = GuiService.SelectedObject
	--[[ The solo pause is PAUSE's to ask for and to let go (UI/PauseController): this may be
	     over SETTINGS, which may be holding the round still itself. ]]
	if ask("MainMenuController", "isOpen") ~= true then
		ask("PauseController", "holdRound", "HowTo", true)
	end
	show(HOW_TO)
end

function BriefController:isOpen(): boolean
	return state.page ~= nil
end

-- PAUSE asks: its list comes back when HOW TO PLAY goes, and not the ready gate's page.
function BriefController:isHowTo(): boolean
	return state.page == HOW_TO
end

-- Whether it takes only the trigger, as it does at the ready gate. PAUSE asks, opened over it.
function BriefController:leavesControls(): boolean
	return state.holds == "Soft"
end

local function leave(sound: any)
	-- Whatever page is up now: the gate's can have taken the place of HOW TO PLAY.
	ask("PauseController", "holdRound", "HowTo", false)
	state.gate = false
	hide()
	UiSound.play(sound)
end

--[[ Away with it, whichever it is, and nobody is told anything: the gate has lifted, the
     player has left the round, or a film has begun. ]]
function BriefController:close()
	if state.page then
		leave(AudioConfig.UI.MenuBack)
	end
end

--[[ Put away by the player. At the gate that is an answer. From HOW TO PLAY it goes back to
     what that was opened over. ]]
function BriefController:dismiss()
	if state.page == HOW_TO then
		local gate, from = state.gate and holding(), state.from
		leave(AudioConfig.UI.MenuBack)
		if gate then
			state.gate = true
			show(GATE)
		elseif from and from:IsDescendantOf(game) then
			GamepadFocus.capture(from)
		end
	elseif state.page == GATE then
		ask("SettingsController", "addMark", TAUGHT, markOf())
		if holding() and not isReady() then
			Remotes.Event.SetReady:FireServer(true)
		end
		leave(AudioConfig.UI.MenuConfirm)
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function BriefController:init()
	build()
end

function BriefController:start()
	trove:add(TouchLayout.onChanged(place))
	trove:add(WayBack.on(gui, function()
		BriefController:dismiss()
	end))

	--[[ And away by itself with the window it came for, as REQUISITIONS goes: at once as the
	     gate lifts, and with the first wave for somebody the gate did not wait for, who may
	     be sitting right there reading it (Attributes.Player.Idle). ]]
	local function followGate()
		if holding() then
			return
		end
		state.askedSince = nil
		if not state.gate then
			return
		end
		local prep = Workspace:GetAttribute(GA.WavePhase) == "Prep"
		if prep and Attributes.get(player, PA.Idle, false) == true and state.page == GATE then
			return
		end
		noteSeen()
		if state.page == HOW_TO then
			state.gate = false
		else
			self:close()
		end
	end
	trove:connect(Workspace:GetAttributeChangedSignal(GA.ReadyHold), followGate)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.WavePhase), followGate)
	trove:connect(player:GetAttributeChangedSignal(PA.LeftMatch), function()
		if player:GetAttribute(PA.LeftMatch) == true and state.gate then
			self:close()
		end
	end)

	-- The seconds, and the controls again if the panel or the menu that had them is gone.
	trove:add(task.spawn(function()
		while true do
			task.wait(0.2)
			if state.page then
				if state.page == GATE and TopStack.bottom() ~= state.above then
					place()
				end
				refresh()
				hold(state.holds)
			end
		end
	end))
end

function BriefController:destroy()
	trove:destroy()
end

Registry.register("BriefController", BriefController)

return BriefController
