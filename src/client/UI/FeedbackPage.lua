--!nonstrict
--[[
	FeedbackPage — WHAT PLAYERS SAY, for the owner of the game: one day of faces and notes, leafed through day by day.

	Opened from a row in SETTINGS that only an owner's client draws. That row protects nothing: the server answers
	AskFeedback to owners alone (Economy/FeedbackService), and to everybody else with silence.

	On the left the count: the three faces with their numbers, the same for first rounds and for phones, and then by
	mode and map. On the right the notes, each a slip of paper with the face it came with and under it where they were.
	Where there is no room for two columns, on a phone held upright, one runs under the other in one list.

	Nothing here has a name on it, because none is kept.
]]

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local BouncerConfig = require(Shared.Config.BouncerConfig)
local FeedbackConfig = require(Shared.Config.FeedbackConfig)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Covering)
local FeedbackCard = require(script.Parent.FeedbackCard)
local FreeCursor = require(script.Parent.FreeCursor)
local GamepadFocus = require(script.Parent.GamepadFocus)
local Paper = require(script.Parent.Gunsmith.Paper)
local SafeArea = require(script.Parent.SafeArea)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TouchLayout = require(script.Parent.TouchLayout)
local TourFace = require(script.Parent.TourFace)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)
local Widgets = require(script.Parent.Widgets)

local player = Players.LocalPlayer

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SMITH = UITheme.Gunsmith

-- What the bar of a mode is filled in with: good, so-so, bad.
local SHARES =
	table.freeze({ Color3.fromRGB(214, 146, 48), Color3.fromRGB(150, 132, 92), Color3.fromRGB(110, 48, 38) })
-- So many slips at once, and as many again for a press on MORE: every face on them is thirty pieces.
local SLIPS = 30
-- The server reads eight keys, and may be asked for another day every three seconds.
local NO_ANSWER = 14
-- Two columns from this much room on, and how wide the count is then.
local TWO = 760
local COUNT = 336
local PAD = 14

local FeedbackPage = {}

local trove = Trove.new()
local drawn = Trove.new()
local gui: ScreenGui
local board: Frame
local title: TextLabel
local count: ScrollingFrame
local notes: ScrollingFrame
local before: any
local after: any
local day: any
local leave: any

local state = {
	open = false,
	suppressed = false,
	back = 0,
	page = nil :: any,
	asked = nil :: number?, -- when, while there is no answer yet
	silent = false,
	most = SLIPS,
	dirty = false,
	from = nil :: any, -- what a controller stood on as it opened
}

local restore = {
	cameraMode = nil :: any,
	cameraZoom = nil :: any,
	cameraMinZoom = nil :: any,
	mouseIcon = nil :: any,
}

local function ask(name: string, method: string, ...: any): any
	local controller = Registry.find(name)
	if not controller or typeof(controller[method]) ~= "function" then
		return nil
	end
	local ok, value = pcall(controller[method], controller, ...)
	return if ok then value else nil
end

-- A list of three counts, whatever came.
local function threes(raw: any): { number }
	local list = {}
	for index = 1, 3 do
		local value = if typeof(raw) == "table" then tonumber(raw[index]) else nil
		list[index] = math.max(math.floor(value or 0), 0)
	end
	return list
end

local function sum(list: { number }): number
	return list[1] + list[2] + list[3]
end

local function placeName(mode: any, map: any): string
	local parts = {}
	if typeof(mode) == "string" and mode ~= "" then
		table.insert(parts, GameModeConfig.modeTitle(mode, true))
	end
	if typeof(map) == "string" and map ~= "" then
		local known = MapConfig.get(map)
		table.insert(parts, if known then known.displayName else string.upper(map))
	end
	return if #parts > 0 then table.concat(parts, " · ") else "FROM THE MENU"
end

-- ── drawing ─────────────────────────────────────────────────────────────────

local function line(
	parent: Instance,
	text: string,
	font: Enum.Font,
	size: number,
	color: Color3,
	x: number,
	y: number,
	wide: number,
	rows: number?
): TextLabel
	local label = Widgets.label(parent, "Line", font, size, color)
	label.Text = text
	label.TextWrapped = rows ~= nil
	label.TextTruncate = if rows then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	label.TextYAlignment = if rows then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(wide, if rows then math.ceil(rows * size * 1.25) + 2 else size + 6)
	return label
end

local function paper(parent: Instance, name: string, x: number, y: number, wide: number, tall: number): Frame
	local holder = Widgets.frame(parent, name, SMITH.Paper, 1)
	holder.Position = UDim2.fromOffset(x, y)
	holder.Size = UDim2.fromOffset(wide, tall)
	Widgets.round(Paper.shadow(holder, 0, 4), 5)
	local ground = Widgets.frame(holder, "Ground", SMITH.Paper, 0)
	ground.Size = UDim2.fromScale(1, 1)
	Widgets.round(ground, 5)
	Paper.aged(ground)
	return holder
end

-- How three counts divide: a bar in three colors, each as long as its share.
local function bar(parent: Instance, counts: { number }, x: number, y: number, wide: number, tall: number)
	local slot = Widgets.frame(parent, "Bar", SMITH.Rule, 0)
	slot.Position = UDim2.fromOffset(x, y)
	slot.Size = UDim2.fromOffset(wide, tall)
	local all = sum(counts)
	local at = 0
	for index, value in counts do
		if value > 0 then
			local part = Widgets.frame(slot, "Share" .. index, SHARES[index], 0)
			part.Position = UDim2.fromScale(at / all, 0)
			part.Size = UDim2.new(value / all, if at + value < all then -1 else 0, 1, 0)
			at += value
		end
	end
end

-- The three numbers of a row, right under the three faces.
local function row(parent: Instance, words: string, counts: { number }, y: number, wide: number): number
	line(parent, words, FONT.Heading, 17, SMITH.Ink, PAD, y, wide - PAD * 2 - 118)
	for index, value in counts do
		local figure = line(
			parent,
			tostring(value),
			FONT.Numeric,
			17,
			if value > 0 then SMITH.Ink else SMITH.PencilOld,
			wide - PAD - 114 + (index - 1) * 38,
			y,
			38
		)
		figure.TextXAlignment = Enum.TextXAlignment.Right
	end
	bar(parent, counts, PAD, y + 25, wide - PAD * 2, 5)
	return y + 40
end

--[[ How many people of that day moved or shot like nobody can, a number for each thing, and out of how many. Nil when
     nobody played, or the server is one from before it counted. ]]
local function noticedWords(page: any): (string?, boolean)
	local played = tonumber(page.played) or 0
	if played <= 0 then
		return nil, false
	end
	local odd = if typeof(page.odd) == "table" then table.clone(page.odd) else {}
	local parts = {}
	for _, kind in BouncerConfig.Order do
		local people = tonumber(odd[kind]) or 0
		odd[kind] = nil
		if people > 0 then
			table.insert(
				parts,
				string.format("%s %d", BouncerConfig.word(kind) or string.upper(kind), people)
			)
		end
	end
	for kind, people in odd do
		table.insert(parts, string.format("%s %d", string.upper(tostring(kind)), tonumber(people) or 0))
	end
	local out = string.format("OF %d WHO PLAYED", played)
	return if #parts == 0 then "NOBODY, " .. out else table.concat(parts, " · ") .. ", " .. out, #parts > 0
end

-- The count. Answers how tall it is.
local function drawCount(parent: Instance, page: any, y: number, wide: number): number
	local by = if typeof(page.by) == "table" then page.by else {}
	local noticed, some = noticedWords(page)
	local noticedRows = if noticed
		then TouchLayout.textRows(noticed, 16, FONT.Body, wide - PAD * 2 - 4)
		else 0
	local noticedTall = if noticed then 34 + math.ceil(noticedRows * 16 * 1.25) + 8 else 0
	local tall = 172 + 2 * 40 + 34 + math.max(#by, 1) * 40 + noticedTall + 8
	local sheet = paper(parent, "Count", 2, y, wide, tall)
	local faces = threes(page.faces)
	local all = sum(faces)
	local cell = (wide - PAD * 2) / 3
	for index, mood in FeedbackCard.Moods do
		local wally = TourFace.new(sheet, 66)
		wally:mood(mood)
		wally:step(0)
		wally.frame.AnchorPoint = Vector2.new(0.5, 0)
		wally.frame.Position = UDim2.fromOffset(PAD + cell * (index - 0.5), 14)
		local figure = line(
			sheet,
			tostring(faces[index]),
			FONT.Stencil,
			34,
			SMITH.Ink,
			PAD + cell * (index - 1),
			84,
			cell
		)
		figure.TextXAlignment = Enum.TextXAlignment.Center
		local share = if all > 0
			then string.format("%d%%", math.floor(faces[index] * 100 / all + 0.5))
			else "-"
		local under = line(
			sheet,
			FeedbackConfig.Faces[index] .. " " .. share,
			FONT.Body,
			15,
			SMITH.InkSoft,
			PAD + cell * (index - 1),
			122,
			cell
		)
		under.TextXAlignment = Enum.TextXAlignment.Center
	end
	bar(sheet, faces, PAD, 148, wide - PAD * 2, 9)
	local at = row(sheet, "FIRST ROUNDS", threes(page.first), 172, wide)
	at = row(sheet, "ON PHONES", threes(page.phone), at, wide)
	line(sheet, "WHERE THEY PLAYED", FONT.Stencil, 17, SMITH.InkSoft, PAD, at + 6, wide - PAD * 2)
	at += 34
	if #by == 0 then
		line(sheet, "Nobody pressed a face that day.", FONT.Body, 16, SMITH.InkSoft, PAD, at, wide - PAD * 2)
	end
	for _, entry in by do
		if typeof(entry) == "table" then
			at = row(sheet, placeName(entry.mode, entry.map), threes(entry.faces), at, wide)
		end
	end
	if noticed then
		at = math.max(at, 172 + 2 * 40 + 34 + 40)
		line(sheet, "LOOKED LIKE CHEATING", FONT.Stencil, 17, SMITH.InkSoft, PAD, at + 6, wide - PAD * 2)
		local ink = if some then SMITH.Ink else SMITH.InkSoft
		line(sheet, noticed, FONT.Body, 16, ink, PAD, at + 34, wide - PAD * 2, noticedRows)
	end
	return tall
end

-- Under a note: CLASSIC · CLINTON · HARD · WAVE 7 · WON · FIRST ROUND · PHONE.
local function whereWords(note: any): string
	local parts = { placeName(note.mode, note.map) }
	local hardness = HardnessConfig.get(note.difficulty)
	if hardness then
		table.insert(parts, hardness.name)
	end
	if (tonumber(note.wave) or 0) > 0 then
		table.insert(parts, string.format("WAVE %d", note.wave))
	end
	if note.won == true then
		table.insert(parts, "WON")
	end
	if note.first == true then
		table.insert(parts, "FIRST ROUND")
	end
	if note.phone == true then
		table.insert(parts, "PHONE")
	end
	if (tonumber(note.version) or 0) > 0 then
		table.insert(parts, string.format("VERSION %d", note.version))
	end
	return table.concat(parts, " · ")
end

local function drawNote(parent: Instance, note: any, index: number, y: number, wide: number): number
	local text = if typeof(note.text) == "string" then note.text else ""
	local mood = FeedbackCard.Moods[tonumber(note.face) or 0]
	local left = if mood then 66 else PAD + 4
	local room = wide - left - PAD
	local where = whereWords(note)
	local rows = TouchLayout.textRows(text, 19, FONT.Stencil, room - 4)
	local under = TouchLayout.textRows(where, 15, FONT.Body, room - 4)
	local words, small = math.ceil(rows * 19 * 1.25) + 2, math.ceil(under * 15 * 1.25) + 2
	local tall = math.max(10 + words + 4 + small + 8, if mood then 66 else 0)
	local slip = paper(parent, "Note" .. index, 2, y, wide, tall)
	if mood then
		local wally = TourFace.new(slip, 46)
		wally:mood(mood)
		wally:step(0)
		wally.frame.Position = UDim2.fromOffset(10, 9)
	end
	line(slip, text, FONT.Stencil, 19, SMITH.Ink, left, 10, room, rows)
	line(slip, where, FONT.Body, 15, SMITH.InkSoft, left, 10 + words + 4, room, under)
	return tall
end

-- A word on the dark ground of the board, for what is not a note.
local function remark(parent: Instance, text: string, y: number, wide: number, color: Color3?): number
	local rows = TouchLayout.textRows(text, 17, FONT.Body, wide - 12)
	line(parent, text, FONT.Body, 17, color or COLOR.TextSecondary, 6, y, wide - 8, rows)
	return math.ceil(rows * 17 * 1.25) + 12
end

local function draw()
	state.dirty = false
	drawn:clean()
	for _, list in { count, notes } do
		for _, child in list:GetChildren() do
			child:Destroy()
		end
	end
	local wide, tall = SafeArea.usable(gui)
	local screen = TouchLayout.now()
	local tap = if screen.touch or UserInputService.TouchEnabled then math.max(screen.tap, 44) else 44

	-- The board, under Roblox's own row of buttons.
	local boardWide = math.min(wide - 16, 1180)
	local top = math.max(screen.topbar + 2, 8)
	local boardTall = math.min(tall - top - 6, 900)
	top = math.max(top, (tall - boardTall) / 2)
	board.Position = UDim2.fromOffset(math.floor((wide - boardWide) / 2), math.floor(top))
	board.Size = UDim2.fromOffset(math.floor(boardWide), math.floor(boardTall))

	--[[ The head: what this is, CLOSE, and the days. In one row where there is room for that, and on a phone held
	     upright in two. ]]
	local page = state.page
	local dayWords = if page and page.day
		then string.upper(page.day)
		else if state.back == 0 then "TODAY" else "READING"
	if state.back == 0 then
		dayWords = "TODAY"
	elseif state.back == 1 then
		dayWords = "YESTERDAY"
	end
	leave:set("CLOSE", nil, "plain", 32, nil, 92)
	leave.holder.Size = UDim2.fromOffset(100, tap)
	leave.holder.Position = UDim2.fromOffset(boardWide - PAD - 50, 6 + tap / 2)
	local one = boardWide >= 800
	local dayWide = if one then 250 else math.min(boardWide - PAD * 2 - (tap + 14) * 2 - 8, 300)
	local row2 = if one then 6 + tap / 2 else 6 + tap + 4 + tap / 2
	local middle = if one then boardWide - PAD - 100 - 24 - tap - dayWide / 2 - 14 else boardWide / 2
	title.TextSize = TouchLayout.fitText(
		title.Text,
		title.Font,
		(if one then middle - dayWide / 2 - tap - 14 else boardWide - 100 - PAD) - PAD * 2 - 8,
		28,
		18
	)
	title.Position = UDim2.fromOffset(PAD + 4, 6 + tap / 2 - 16)
	title.Size = UDim2.fromOffset(boardWide - 130, 36)
	day:set(dayWords, nil, if state.asked then "far" else "plain", 36, dayWide)
	day.holder.Size = UDim2.fromOffset(dayWide, tap)
	day.holder.Position = UDim2.fromOffset(middle, row2)
	for side, arrow in { [-1] = before, [1] = after } do
		local can = if side < 0 then state.back < FeedbackConfig.DaysBack else state.back > 0
		arrow:set(
			if side < 0 then "<" else ">",
			nil,
			if can then "open" else "far",
			36,
			math.max(tap - 6, 40)
		)
		arrow.holder.Size = UDim2.fromOffset(tap, tap)
		arrow.holder.Position = UDim2.fromOffset(middle + side * (dayWide / 2 + 10 + tap / 2), row2)
	end
	local headTall = (if one then tap else tap * 2 + 4) + 16

	-- The two lists, or the one.
	local two = boardWide >= TWO
	local bodyTall = boardTall - headTall - 8
	local gutter = 10
	count.Visible = two
	count.Position = UDim2.fromOffset(PAD, headTall)
	count.Size = UDim2.fromOffset(COUNT, bodyTall)
	local noteLeft = if two then PAD + COUNT + 12 else 8
	notes.Position = UDim2.fromOffset(noteLeft, headTall)
	notes.Size = UDim2.fromOffset(boardWide - noteLeft - 8, bodyTall)
	local noteWide = boardWide - noteLeft - 8 - gutter - 4
	local y = 2

	if not page then
		if state.silent then
			remark(notes, "NO ANSWER CAME. PRESS THE DAY TO ASK ONCE MORE.", y, noteWide, COLOR.Accent)
		else
			remark(notes, "READING WHAT THEY SAID.", y, noteWide)
		end
		count.CanvasSize, notes.CanvasSize = UDim2.new(), UDim2.new()
		return
	end
	if page.failed then
		remark(notes, "THE STORE DID NOT ANSWER. PRESS THE DAY TO ASK ONCE MORE.", y, noteWide, COLOR.Accent)
		count.CanvasSize, notes.CanvasSize = UDim2.new(), UDim2.new()
		return
	end

	if two then
		count.CanvasSize = UDim2.fromOffset(0, drawCount(count, page, 2, COUNT - gutter - 4) + 12)
	end
	if page.studio == true then
		y += remark(notes, "IN STUDIO NOTHING IS KEPT. THIS IS WHAT WAS SAID ON THIS SERVER.", y, noteWide)
	elseif (tonumber(page.missing) or 0) > 0 then
		y += remark(
			notes,
			string.format(
				"%d OF THE %d PARTS OF THIS DAY COULD NOT BE READ. PRESS THE DAY TO ASK ONCE MORE.",
				page.missing,
				FeedbackConfig.Shards
			),
			y,
			noteWide,
			COLOR.Accent
		)
	end
	if not two then
		y += drawCount(notes, page, y, noteWide) + 14
	end
	local list = if typeof(page.notes) == "table" then page.notes else {}
	if #list == 0 then
		y += remark(notes, "NOBODY WROTE ANYTHING THAT DAY.", y, noteWide)
	end
	for index, note in list do
		if index > state.most then
			break
		end
		if typeof(note) == "table" then
			y += drawNote(notes, note, index, y, noteWide) + 10
		end
	end
	if #list > state.most then
		local more = Paper.tape(notes, "More", 18, -1, drawn, function()
			UiSound.play(AudioConfig.UI.MenuPage)
			state.most += SLIPS
			local at = notes.CanvasPosition
			draw()
			notes.CanvasPosition = at
		end)
		more:set(string.format("%d MORE", #list - state.most), nil, "open", 36, nil, 130)
		more.holder.Size = UDim2.fromOffset(170, tap)
		more.holder.Position = UDim2.fromOffset(noteWide / 2, y + tap / 2)
		y += tap + 8
	elseif (tonumber(page.told) or 0) > #list then
		-- A shard keeps its newest hundred, and one page carries two hundred.
		y += remark(
			notes,
			string.format("%d WERE WRITTEN THAT DAY. THESE ARE THE NEWEST.", page.told),
			y,
			noteWide
		)
	end
	notes.CanvasSize = UDim2.fromOffset(0, y + 8)
end

-- ── asking ──────────────────────────────────────────────────────────────────

local function go(back: number)
	back = math.clamp(back, 0, FeedbackConfig.DaysBack)
	state.back, state.page, state.silent, state.most = back, nil, false, SLIPS
	state.asked = os.clock()
	count.CanvasPosition, notes.CanvasPosition = Vector2.zero, Vector2.zero
	Remotes.Event.AskFeedback:FireServer(back)
	draw()
end

local function onPage(page: any)
	-- (Somebody who leafs quickly is answered for days they have left already.)
	if not state.open or typeof(page) ~= "table" or page.back ~= state.back then
		return
	end
	state.page, state.asked, state.silent = page, nil, false
	draw()
end

-- ── coming and going ────────────────────────────────────────────────────────

local function setSuppressed(value: boolean)
	if state.suppressed == value then
		return
	end
	state.suppressed = value
	if not value and (ask("MainMenuController", "isOpen") == true or Covering.anyOpen()) then
		return
	end
	ask("InputController", "setEnabled", not value)
	ask("CrosshairController", "setVisible", not value)
	ask("PromptController", "setEnabled", not value)
	ask("TouchController", "setVisible", not value)
end

function FeedbackPage:isOpen(): boolean
	return state.open
end

function FeedbackPage:open()
	if
		state.open
		or not gui
		or not GameConfig.isOwner(player)
		or ask("CutsceneController", "isRunning") == true
	then
		return
	end
	state.open = true
	gui.Enabled = true
	setSuppressed(ask("MainMenuController", "isOpen") ~= true)
	FreeCursor.take(restore)
	UiSound.play(AudioConfig.UI.MenuPage)
	go(0)
	state.from = GuiService.SelectedObject
	GamepadFocus.capture(before.holder)
end

function FeedbackPage:close()
	if not state.open then
		return
	end
	state.open = false
	state.page, state.asked = nil, nil
	gui.Enabled = false
	-- Two hundred slips are not kept for a page that is shut.
	drawn:clean()
	count:ClearAllChildren()
	notes:ClearAllChildren()
	GamepadFocus.release(before.holder)
	FreeCursor.giveBack(restore)
	setSuppressed(false)
	if ask("MainMenuController", "isOpen") == true then
		ask("MainMenuController", "reassertSuppression")
	end
	-- A controller goes back to the row that led here.
	local from = state.from
	state.from = nil
	if from and ask("SettingsController", "isOpen") == true then
		GamepadFocus.capture(from)
	end
	UiSound.play(AudioConfig.UI.MenuBack)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_FeedbackPage"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	-- In front of SETTINGS, which it is opened from and which is still there after it.
	gui.DisplayOrder = UITheme.DisplayOrder.Settings + 1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)

	local layer = ScaleLayer.new(gui, "Scaled")
	-- It only keeps a press off what is behind it. CLOSE is on the board.
	Widgets.scrim(layer, 0.1)
	board = Widgets.frame(layer, "Board", Color3.fromRGB(24, 19, 15), 0.03)
	Widgets.edge(board, 8, SMITH.WoodEdge, 2)

	title = Widgets.label(board, "Title", FONT.Stencil, 28, SMITH.Chalk)
	title.Text = "WHAT PLAYERS SAY"
	before = Paper.tape(board, "Before", 24, -1.5, trove, function()
		if state.back < FeedbackConfig.DaysBack then
			UiSound.play(AudioConfig.UI.MenuPage)
			go(state.back + 1)
		end
	end)
	after = Paper.tape(board, "After", 24, 1.5, trove, function()
		if state.back > 0 then
			UiSound.play(AudioConfig.UI.MenuPage)
			go(state.back - 1)
		end
	end)
	day = Paper.tape(board, "Day", 19, 0.8, trove, function()
		-- Asked once more. A press on it while it is being read already changes nothing.
		if not state.asked then
			UiSound.play(AudioConfig.UI.MenuConfirm)
			go(state.back)
		end
	end)
	leave = Paper.tape(board, "Leave", 17, 1.2, trove, function()
		FeedbackPage:close()
	end)
	count = Widgets.scroller(board, "Counts")
	notes = Widgets.scroller(board, "Notes")
	trove:add(WayBack.on(gui, function()
		FeedbackPage:close()
	end))
end

function FeedbackPage:init()
	-- Nobody else has the screen at all.
	if FeedbackConfig.Enabled and GameConfig.isOwner(player) then
		build()
	end
end

function FeedbackPage:start()
	if not gui then
		return
	end
	trove:connect(Remotes.Event.FeedbackPage.OnClientEvent, onPage)
	trove:add(TouchLayout.onChanged(function()
		state.dirty = true
	end))
	trove:connect(RunService.Heartbeat, function()
		if not state.open then
			return
		end
		if state.asked and os.clock() - state.asked > NO_ANSWER then
			state.asked, state.silent = nil, true
			state.dirty = true
		end
		if ask("CutsceneController", "isRunning") == true then
			FeedbackPage:close()
		elseif state.dirty then
			draw()
		end
	end)
end

function FeedbackPage:destroy()
	FeedbackPage:close()
	drawn:destroy()
	trove:destroy()
end

Registry.register("FeedbackPage", FeedbackPage)

return FeedbackPage
