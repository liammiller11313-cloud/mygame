--!nonstrict
--[[
	NotesController — the papers the team has read, one press away for the whole round.

	A paper on a wall says its piece once, and then it is a walk back through whatever
	came in behind you. The server keeps every one that has been read (NotesService) and
	sends the list; this is the tile it is carried in and the way through it.

	── A TILE, BESIDE WHAT ELSE YOU CARRY ──────────────────────────────────────
	It stands at the hotbar's end and looks like one of its tiles, because that is where
	everything a player has on them is. There is none until the first paper. A new one
	lights its edge until it has been looked at, and says its name beside the tile for a
	few seconds. A thumb taps it; a keyboard has N, which SETTINGS can move; a controller
	the view button held, and ▲ (InputController's ability layer).

	── THE SAME PAGE ───────────────────────────────────────────────────────────
	The page itself is VaultController's reader, by openKept: one page in the game, so
	that a paper in the hand cannot look different from the one on the wall. What is
	added is the line under it: whose find it was, which of how many, and an arrow either
	way. The bumpers turn the pages as well (UI/TabKeys).

	── WHAT PUTS IT AWAY ───────────────────────────────────────────────────────
	The key that opened it, CLOSE, B, going down, and a hard hit (HARD_HIT): somebody a
	Hunter has found wants to see it. Walking does not. That rule is for a paper that is
	still on its wall.

	── IT ONLY SHOWS WHAT IT WAS SENT ──────────────────────────────────────────
	Nothing here asks the server for a paper, and there is nothing to ask with. The list
	is replaced whole by each message, and thrown away here as well the moment the round
	is not running, so no paper outlives the round it was true in.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Arrow = require(script.Parent.Arrow)
local Glyph = require(script.Parent.Glyph)
local ScaleLayer = require(script.Parent.ScaleLayer)
local TabKeys = require(script.Parent.TabKeys)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize
local GA = Attributes.Game
local PA = Attributes.Player
local STATE = Enums.SurvivorState

local player = Players.LocalPlayer

--[[ Off their feet, or out of it. VaultController's reader closes on these and would not
     open on them. The dead and the watching have no hotbar, so no tile beside it either. ]]
local CANNOT_READ: { [string]: boolean } = {
	[STATE.Incapacitated] = true,
	[STATE.LedgeHanging] = true,
	[STATE.Pinned] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
}

--[[ Health lost at one go that puts the page away. A common's swipe is 4 and costs
     nobody their place; the least of the specials' own attacks is a Hunter's 11. ]]
local HARD_HIT = 10

local TILE_WIDTH = 62
local TILE_HEIGHT = LAYOUT.HotbarSlotHeight
-- A little more than between two of the hotbar's own, because it is not a slot.
local TILE_GAP = LAYOUT.ItemSlotGap + 6
local SHEET = Vector2.new(20, 25)
local PAPER = Color3.fromRGB(224, 214, 192)
local PAPER_SHADE = Color3.fromRGB(166, 155, 132)
local INK = Color3.fromRGB(104, 93, 78)

-- How long a new paper's name stands beside the tile, and how long its last part fades.
local SAY_SECONDS = 4.5
local SAY_FADE = 0.5
local PULSE = 2.2

-- The line under a page. A thumb's height for a thumb.
local FOOT_HEIGHT = 36
local FOOT_WIDTH = 540
local ARROW = 16

-- Two things this close together, in seconds, are one press heard twice.
local SAME_PRESS = 0.1

type Note = {
	key: string,
	headline: string,
	text: string,
	font: string,
	ink: Color3?,
	by: number,
	name: string,
	place: number?,
}

local NotesController = {}

local trove = Trove.new()

local gui: ScreenGui
local tile: Frame
local edge: UIStroke
local second: Frame
local keyLabel: TextLabel
local countLabel: TextLabel
local tap: TextButton
local say: TextLabel
local foot: Frame
local whose: TextLabel
local which: TextLabel
local turns: { [number]: { button: TextButton, stroke: UIStroke } } = {}

local state = {
	notes = {} :: { Note },
	-- By key, because a tower's paper goes and the numbers of the rest move.
	at = "",
	unread = {} :: { [string]: boolean },
	openedAt = -math.huge,
	vital = 0,
	-- The new paper's name, and how long is left of it.
	sayLeft = 0,
	-- What the tile was last laid out for.
	left = -1,
	reach = -1,
	up = false,
}

-- ── helpers ─────────────────────────────────────────────────────────────────

local function vault(): any
	return Registry.find("VaultController")
end

local function scheme(): string
	local input = Registry.find("InputController")
	return if input then input:getScheme() else "Desktop"
end

-- What opens it, for the player to press: a key, the controller's two, or nothing for a thumb.
local function keyName(): string
	local how = scheme()
	if how == "Touch" then
		return ""
	end
	return if how == "Gamepad" then "VIEW+▲" else Glyph.forAction("Notes", how)
end

-- A round is on, or being got ready for: the papers can be read before the first wave.
local function live(): boolean
	local round = Workspace:GetAttribute(GA.RoundState)
	return round == Enums.RoundState.InProgress or round == Enums.RoundState.Starting
end

local function vitals(): number
	return (Attributes.get(player, PA.Health, 0) or 0) + (Attributes.get(player, PA.TempHealth, 0) or 0)
end

local function indexOf(key: string): number?
	for index, note in state.notes do
		if note.key == key then
			return index
		end
	end
	return nil
end

local function reading(): boolean
	local reader = vault()
	return reader ~= nil and reader:isKeptOpen()
end

-- A Campaign's paper is about one light tower, and there can be two of one name. (The Backrooms have no
-- towers: there the arrow says LIGHT 2, and so does the paper.)
local function headlineOf(note: Note): string
	return if note.place
		then string.format(
			"%s · %s",
			note.headline,
			string.format(CampaignConfig.Copy.ArrowTower, note.place)
		)
		else note.headline
end

--[[ One paper out of the server's message, or nil for anything that is not one. A field
     of the wrong kind would otherwise be an error in the middle of a round. ]]
local function readNote(raw: any): Note?
	if typeof(raw) ~= "table" or typeof(raw.key) ~= "string" or typeof(raw.text) ~= "string" then
		return nil
	end
	return {
		key = raw.key,
		headline = tostring(raw.headline or "NOTE"),
		text = raw.text,
		font = tostring(raw.font or ""),
		ink = if typeof(raw.ink) == "Color3" then raw.ink else nil,
		by = tonumber(raw.by) or 0,
		name = tostring(raw.name or ""),
		place = tonumber(raw.place),
	}
end

-- ── the tile ────────────────────────────────────────────────────────────────

local function drawTile()
	countLabel.Text = tostring(#state.notes)
	second.Visible = #state.notes > 1
	keyLabel.Text = keyName()
	keyLabel.Font = if scheme() == "Gamepad" then FONT.Heading else FONT.Stencil
	local reader = vault()
	if reader then
		reader:refreshCounter()
	end
end

--[[ At the hotbar's left end, on its line. The hotbar is as wide as the screen lets it
     be, so where that is is asked every frame and written when it moves. On a window with
     no room beside it the tile stands on the hotbar's end instead. ]]
local function placeTile()
	local hud = Registry.find("HudController")
	local screen = TouchLayout.now()
	local left = (if hud then hud:getHotbarLeft() else LAYOUT.ScreenMargin) + TILE_GAP
	-- A finger's height, up from the foot of the tile: what is under the tile is the screen's edge.
	local reach = math.max(screen.tap, TILE_HEIGHT)
	if left == state.left and reach == state.reach then
		return
	end
	state.left = left
	state.reach = reach
	local beside = screen.width - left - TILE_WIDTH >= LAYOUT.ScreenMargin
	local up = LAYOUT.ScreenMargin + (if beside then 0 else TILE_HEIGHT + LAYOUT.ElementGap)
	tile.Position = UDim2.new(1, -(if beside then left else left - TILE_WIDTH - TILE_GAP), 1, -up)
	tap.Size = UDim2.new(1, TILE_GAP, 0, reach)
	-- The name stands between the tile and the thumbstick, or half way across where there is none.
	local room = screen.width - left - TILE_WIDTH - math.max(screen.stickRight, screen.width * 0.25)
	say.Size = UDim2.fromOffset(math.clamp(room, 60, 320), TEXT.Body + 4)
end

-- ── the page ────────────────────────────────────────────────────────────────

local function drawFoot(index: number)
	local note = state.notes[index]
	local total = #state.notes
	whose.Text = if note.by == player.UserId
		then "FOUND BY YOU"
		else string.format("FOUND BY %s", string.upper(note.name))
	which.Text = if total > 1 then string.format("NOTE %d OF %d", index, total) else ""
	-- With one paper there is nowhere to turn to, and its line stands in the middle.
	whose.Position = UDim2.new(0.5, 0, if total > 1 then 0.34 else 0.5, 0)
	for _, side in turns do
		side.button.Visible = total > 1
	end
end

local function sizeFoot()
	local tall = if scheme() == "Touch" then math.max(TouchLayout.now().tap, FOOT_HEIGHT) else FOOT_HEIGHT
	foot.Size = UDim2.new(1, -LAYOUT.PanelPadding * 2, 0, tall)
	for _, side in turns do
		side.button.Size = UDim2.new(0, math.max(tall, 52), 1, 0)
	end
end

-- Puts paper `index` up, over whichever of them is up now.
local function show(index: number): boolean
	local reader = vault()
	local note = state.notes[index]
	if not reader or not note then
		return false
	end
	local fresh = not reading()
	sizeFoot()
	local page = { headline = headlineOf(note), text = note.text, font = note.font, ink = note.ink }
	if not reader:openKept(page, foot) then
		return false
	end
	if fresh then
		state.openedAt = os.clock()
		state.vital = vitals()
	end
	state.at = note.key
	state.unread[note.key] = nil
	state.sayLeft = 0
	drawFoot(index)
	return true
end

local function turn(step: number)
	local total = #state.notes
	if total < 2 or not reading() then
		return
	end
	local index = indexOf(state.at) or total
	if show((index - 1 + step) % total + 1) then
		UiSound.play(AudioConfig.UI.MenuConfirm)
	end
end

local function shut()
	if reading() then
		vault():close()
	end
end

-- ── the list ────────────────────────────────────────────────────────────────

local function onNotes(payload: any)
	local given = if typeof(payload) == "table" and typeof(payload.notes) == "table"
		then payload.notes
		else {}
	local before = state.notes
	local had: { [string]: boolean } = {}
	for _, note in before do
		had[note.key] = true
	end

	local notes: { Note } = {}
	local new: Note? = nil
	if live() then
		for _, raw in given do
			local note = readNote(raw)
			if note then
				table.insert(notes, note)
				if not had[note.key] then
					new = note
				end
			end
		end
	end
	state.notes = notes
	for key in state.unread do
		if not indexOf(key) then
			state.unread[key] = nil
		end
	end

	if new then
		-- The last one in is the one the key opens. Your own you have just read.
		if not reading() then
			state.at = new.key
		end
		if new.by ~= player.UserId then
			state.unread[new.key] = true
		end
		say.Text = string.format("KEPT: %s", headlineOf(new))
		state.sayLeft = SAY_SECONDS
	end
	if reading() then
		-- The one in the hand can go (its tower was opened), change number, or be reprinted.
		local index = indexOf(state.at)
		if index then
			show(index)
		else
			shut()
		end
	end
	if not indexOf(state.at) then
		state.at = if #notes > 0 then notes[#notes].key else ""
	end
	drawTile()
end

local function forget()
	shut()
	if #state.notes > 0 then
		onNotes(nil)
	end
	state.sayLeft = 0
end

-- ── each frame ──────────────────────────────────────────────────────────────

local function step(dt: number)
	local hud = Registry.find("HudController")
	local survivor = Attributes.get(player, PA.State, "")
	local up = #state.notes > 0
		and hud ~= nil
		and hud:isVisible()
		and survivor ~= STATE.Dead
		and survivor ~= STATE.Spectating
	if up ~= state.up then
		state.up = up
		gui.Enabled = up
	end
	if not up then
		return
	end
	placeTile()

	local glow = 0
	if next(state.unread) then
		-- Steady for somebody who asked for nothing to move.
		glow = if UiMotion.isReduced() then 1 else 0.5 + 0.5 * math.sin(os.clock() * PULSE * math.pi)
	end
	local rest = if next(state.unread) then COLOR.Accent else COLOR.BorderBright
	edge.Color = rest:Lerp(COLOR.AccentBright, glow)
	edge.Thickness = SHAPE.Edge + glow
	countLabel.TextColor3 = if next(state.unread) then COLOR.AccentBright else COLOR.TextSecondary

	-- Nothing is said to somebody with a page over the screen: it waits for them.
	local reader = vault()
	if state.sayLeft > 0 and not (reader and reader:isOpen()) then
		state.sayLeft = math.max(state.sayLeft - dt, 0)
	end
	local ink = math.clamp(state.sayLeft / SAY_FADE, 0, 1)
	if say.TextTransparency ~= 1 - ink then
		say.TextTransparency = 1 - ink
	end
end

-- ── build ───────────────────────────────────────────────────────────────────

local function sheet(parent: Instance, name: string, tone: Color3, turned: number): Frame
	local paper = Widgets.frame(parent, name, tone, 0)
	paper.AnchorPoint = Vector2.new(0.5, 0)
	paper.Position = UDim2.new(0.5, 0, 0, 8)
	paper.Size = UDim2.fromOffset(SHEET.X, SHEET.Y)
	paper.Rotation = turned
	Widgets.round(paper, 3)
	return paper
end

local function buildTile()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Notes"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hud
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	local layer = ScaleLayer.new(gui, "Scaled")

	tile = Widgets.frame(layer, "Tile", COLOR.Panel, 0.35)
	tile.AnchorPoint = Vector2.new(1, 1)
	tile.Size = UDim2.fromOffset(TILE_WIDTH, TILE_HEIGHT)
	edge = Widgets.edge(tile, SHAPE.Tile, COLOR.BorderBright)

	second = sheet(tile, "Second", PAPER_SHADE, 12)
	local first = sheet(tile, "First", PAPER, -5)
	for line, long in { 0.62, 0.62, 0.4 } do
		local ink = Widgets.frame(first, "Line", INK, 0)
		ink.Position = UDim2.new(0.19, 0, 0, 1 + line * 5)
		ink.Size = UDim2.new(long, 0, 0, 2)
		Widgets.round(ink)
	end

	keyLabel = Widgets.label(tile, "Key", FONT.Stencil, TEXT.Small, COLOR.TextDim)
	keyLabel.AnchorPoint = Vector2.new(0, 1)
	keyLabel.Position = UDim2.new(0, 7, 1, -5)
	keyLabel.Size = UDim2.new(1, -14, 0, 14)
	countLabel = Widgets.label(tile, "Count", FONT.Numeric, TEXT.Small, COLOR.TextSecondary)
	countLabel.AnchorPoint = Vector2.new(1, 1)
	countLabel.Position = UDim2.new(1, -7, 1, -5)
	countLabel.Size = UDim2.new(1, -14, 0, 14)
	countLabel.TextXAlignment = Enum.TextXAlignment.Right

	-- Over the tile and up to a finger's height, whatever the tile is drawn at.
	tap = Widgets.button(tile, "Tap")
	tap.AnchorPoint = Vector2.new(0.5, 1)
	tap.Position = UDim2.fromScale(0.5, 1)
	tap.Selectable = false
	tap.ZIndex = 4
	-- What of it is seen, and goes dark: the tile and not all that a finger may hit.
	local plate = Widgets.frame(tap, "Plate", COLOR.Panel, 1)
	plate.AnchorPoint = Vector2.new(0.5, 1)
	plate.Position = UDim2.fromScale(0.5, 1)
	plate.Size = UDim2.new(1, -TILE_GAP, 0, TILE_HEIGHT)
	Widgets.round(plate, SHAPE.Tile)
	trove:connect(tap.Activated, function()
		NotesController:open()
	end)

	say = Widgets.label(tile, "Say", FONT.Heading, TEXT.Small, COLOR.TextPrimary)
	say.AnchorPoint = Vector2.new(1, 0.5)
	say.Position = UDim2.new(0, -10, 0.5, 0)
	say.TextXAlignment = Enum.TextXAlignment.Right
	say.TextTruncate = Enum.TextTruncate.AtEnd
	say.TextTransparency = 1
	Widgets.outlined(say)
end

local function buildFoot()
	-- Handed to the reader, which stands it under its page and puts it away.
	foot = Widgets.frame(nil :: any, "Notes", COLOR.Panel, 1)
	foot.Visible = false
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(FOOT_WIDTH, math.huge)
	size.Parent = foot
	trove:add(foot)

	local row = Widgets.frame(foot, "Row", COLOR.Panel, 1)
	row.Size = UDim2.fromScale(1, 1)
	for _, way in { -1, 1 } do
		local button = Widgets.button(row, if way < 0 then "Before" else "Next")
		button.BackgroundColor3 = COLOR.PanelRaised
		button.BackgroundTransparency = 0.2
		button.AnchorPoint = Vector2.new(if way < 0 then 0 else 1, 0)
		button.Position = UDim2.fromScale(if way < 0 then 0 else 1, 0)
		local stroke = Widgets.edge(button, SHAPE.Row)
		local arrow = Arrow.new(button, "Arrow", ARROW, COLOR.TextPrimary)
		arrow.AnchorPoint = Vector2.new(0.5, 0.5)
		arrow.Position = UDim2.fromScale(0.5, 0.5)
		arrow.Rotation = 90 * way
		trove:connect(button.Activated, function()
			turn(way)
		end)
		Widgets.outlineHover(trove, button, stroke)
		turns[way] = { button = button, stroke = stroke }
	end

	whose = Widgets.label(row, "Whose", FONT.Heading, TEXT.Small, COLOR.TextPrimary)
	which = Widgets.label(row, "Which", FONT.Body, TEXT.Tiny, COLOR.TextSecondary)
	for _, label in { whose, which } do
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Size = UDim2.new(1, -140, 0, TEXT.Small + 4)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextTruncate = Enum.TextTruncate.AtEnd
	end
	which.Position = UDim2.fromScale(0.5, 0.76)

	trove:add(TabKeys.on(vault():getScreen(), row, function(way: number)
		if #state.notes < 2 or not reading() then
			return false
		end
		turn(way)
		return nil
	end))
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[ The last paper to come in, or the one looked at since. From the key, the controller's
     two buttons and the tile. Nothing with no paper, off their feet, or with another
     screen up. ]]
function NotesController:open()
	if #state.notes == 0 or not live() or CANNOT_READ[Attributes.get(player, PA.State, "")] then
		return
	end
	if reading() then
		return
	end
	show(indexOf(state.at) or #state.notes)
end

--[[ What the counter of clues says at its other end: that they can be opened, and with
     what. "" while there is nothing to open. ]]
function NotesController:getInvitation(): string
	if #state.notes == 0 then
		return ""
	end
	local key = keyName()
	return if key ~= "" then string.format("READ: %s", key) else "TAP NOTES TO READ"
end

function NotesController:count(): number
	return #state.notes
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function NotesController:init()
	buildTile()
	buildFoot()
end

function NotesController:start()
	trove:connect(Remotes.Event.NotesKept.OnClientEvent, onNotes)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		-- Starting is the next round, whatever this screen still has of the last.
		if Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress then
			forget()
		end
	end)

	local function struck()
		local now = vitals()
		if reading() and state.vital - now >= HARD_HIT then
			shut()
		end
		state.vital = now
	end
	trove:connect(player:GetAttributeChangedSignal(PA.Health), struck)
	trove:connect(player:GetAttributeChangedSignal(PA.TempHealth), struck)

	--[[ The key that opened it puts it away, and not on the press that did: this hears that
	     one as well. InputController is off for as long as a page is up. ]]
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if processed or not reading() or os.clock() - state.openedAt < SAME_PRESS then
			return
		end
		local bindings = Registry.find("InputController")
		for _, binding in if bindings then bindings:getBindings() else {} do
			if binding.action == "Notes" and table.find(binding.keys, input.KeyCode) then
				shut()
				return
			end
		end
	end)

	local input = Registry.find("InputController")
	if input then
		trove:add(input.schemeChanged:connect(drawTile))
	end
	trove:connect(RunService.Heartbeat, step)
	drawTile()
end

function NotesController:destroy()
	trove:destroy()
end

Registry.register("NotesController", NotesController)

return NotesController
