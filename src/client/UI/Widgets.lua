--!nonstrict
--[[
	Widgets — the small pieces every screen in this game is built out of.

	Six controllers had grown their own private `newFrame`, `newLabel` and
	`newButton`, all subtly different: one set BorderSizePixel and one did not,
	two disagreed about the default text alignment, and the gamepad highlight was
	applied in some and forgotten in others. That is how two screens drift apart
	while both look correct on their own.

	This is that set, once. Every modal panel — settings, the shop, the loadout
	screen, the pause menu — now takes its chrome from `Widgets.panel` below, so
	there is exactly one definition of what a panel looks like, and the main menu
	and the HUD build their pieces from the primitives here rather than from
	copies of them.

	Five screens still keep private copies: the overlay, the map vote, the wave
	card, the infected HUD and the touch pad. Those are NOT the same functions
	with a different name — their `newLabel` centres text by default where this
	one aligns left, so folding them in would silently re-align every label on
	four screens at once. That is a separate change with its own verification,
	not a rename, and it is deliberately not being made here.

	── EVERYTHING HERE IS UNSTYLED BEYOND THE THEME ─────────────────────────────
	No sizes, no positions, no layout. A widget takes its colours and its font
	from UITheme and nothing else, because the moment one of these knows where it
	sits it stops being reusable and becomes a copy of whichever screen it was
	written for.

	── THE ONE THING HERE THAT MOVES ────────────────────────────────────────────
	Every modal panel rises in when its screen is switched on: a hair of scale and
	the scrim fading up behind it, with a page turn under both. It lives in
	`Widgets.panel` rather than in twelve `open` functions because the panel is
	the one thing all twelve share, and twelve hand-written copies of an entrance
	are twelve entrances that drift — see the rise, further down, for how it knows
	when to play without any of those screens telling it.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local UITheme = require(Shared.Config.UITheme)
local Registry = require(Shared.Util.Registry)

local GamepadFocus = require(script.Parent.GamepadFocus)
local SafeArea = require(script.Parent.SafeArea)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local MOTION = UITheme.Motion
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local BRACKET = UITheme.Bracket
local GRIME = UITheme.Grime
local SHOP_FX = UITheme.ShopFx
local STRIPE = UITheme.Stripe
local TEXT = UITheme.TextSize

local Widgets = {}

function Widgets.frame(parent: Instance, name: string, color: Color3?, transparency: number?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = color or COLOR.Panel
	frame.BackgroundTransparency = transparency or 0
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

--[[ A hairline, side to side: what the menu's own page and the vote divide with. On
     a panel or a board, where it would run into the round line, it is Widgets.glow
     in the border's grey. ]]
function Widgets.rule(parent: Instance, name: string, color: Color3?): Frame
	local rule = Widgets.frame(parent, name, color or COLOR.Border, 0)
	rule.Size = UDim2.new(1, 0, 0, LAYOUT.BorderThickness)
	return rule
end

function Widgets.label(
	parent: Instance,
	name: string,
	font: Enum.Font,
	size: number,
	color: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = ""
	label.Parent = parent
	return label
end

--[[
	A dark edge round a line of text that sits straight on the world.

	The strip along the top of the screen has no plate behind it, and its quiet
	lines (the wave's number, the round's modifier, a boss's health) are greys and
	an orange picked against a dark room. In front of a sunlit stone wall they were
	the wall's own colour, and in a tester's screenshots two of the three could not
	be made out at all. On a dark screen the edge does not show.

	TextStrokeTransparency does not follow TextTransparency, so a line that fades
	out would leave its edge standing. This follows it here, off the property
	itself, so nothing that fades one of these labels has to know about the edge.
]]
local TEXT_EDGE = 0.35
function Widgets.outlined(label: TextLabel, transparency: number?): TextLabel
	local rest = transparency or TEXT_EDGE
	local function follow()
		label.TextStrokeTransparency = 1 - (1 - rest) * (1 - label.TextTransparency)
	end
	label.TextStrokeColor3 = COLOR.Background
	follow()
	label:GetPropertyChangedSignal("TextTransparency"):Connect(follow)
	return label
end

-- What every button does when it is pressed: its body is with Widgets.press, further down.
local answerPress: (button: TextButton) -> ()

--[[ A button with no chrome of its own. Selectable by a controller from the
     moment it exists, which is the part that kept being forgotten: a screen
     whose buttons are not Selectable is a dead screen on a console, and it looks
     perfect in Studio. And from the same moment it goes dark while it is held and
     makes a sound, which was forgotten as often (EVERY BUTTON ANSWERS, below). ]]
function Widgets.button(parent: Instance, name: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Text = ""
	button.Parent = parent
	GamepadFocus.style(button)
	answerPress(button)
	return button
end

--[[ An outline on an existing object, in the theme's border colour. Returned so a
     caller can recolour it on hover without looking it up. A box that is round has
     Widgets.edge below instead. ]]
function Widgets.stroke(parent: GuiObject, color: Color3?, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	--[[ Border, always. Every caller means an outline, and the default
	     (Contextual) strokes the TEXT of a TextButton or TextBox instead: on the
	     empty-text buttons this game builds, that was no outline at all. ]]
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color or COLOR.Border
	stroke.Thickness = thickness or LAYOUT.BorderThickness
	stroke.Parent = parent
	return stroke
end

--[[
	Rounds an object: by a radius of UITheme.Shape, or with none given all the way,
	which is what a bar, a pip and a dot want at any size. Asked again, it changes
	the corner it made.

	A corner does not clip what is inside the box. A fill, a stripe or a picture
	that reaches into one draws its own square corner over it, so it gets a corner
	of its own or stands clear.
]]
function Widgets.round(object: GuiObject, radius: number?): UICorner
	local corner = object:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = if radius then UDim.new(0, radius) else UDim.new(0.5, 0)
	corner.Parent = object
	return corner
end

--[[
	The line round a box of the HUD, a board or a panel: thin, round with the box,
	and half see-through while it is the resting grey. Any other colour is saying
	something (in your hands, running out, yours) and is drawn solid, so a caller
	only ever sets its Color, as on Widgets.stroke.
]]
function Widgets.edge(object: GuiObject, radius: number?, color: Color3?, thickness: number?): UIStroke
	Widgets.round(object, radius)
	local stroke = Widgets.stroke(object, color, thickness or SHAPE.Edge)
	local function follow()
		stroke.Transparency = if stroke.Color == COLOR.Border then SHAPE.EdgeRest else 0
	end
	follow()
	stroke:GetPropertyChangedSignal("Color"):Connect(follow)
	return stroke
end

--[[ A line of light: what stands under a title, where the tape was. As wide as its
     parent, bright in the middle and gone before either end, so it never meets a
     round corner. ]]
function Widgets.glow(parent: Instance, name: string, tone: Color3?, height: number?): Frame
	local line = Widgets.frame(parent, name, tone or COLOR.Accent, 0)
	line.Size = UDim2.new(1, 0, 0, height or SHAPE.Glow)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(SHAPE.GlowFade, 0.1),
		NumberSequenceKeypoint.new(1 - SHAPE.GlowFade, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = line
	return line
end

--[[ A colour down the left of a card or a row: whose it is, what state it is in. A
     short round pill, clear of both corners. The words beside it start at
     StripeText. ]]
Widgets.StripeText = SHAPE.StripeInset + SHAPE.StripeWidth + 8
function Widgets.stripe(parent: GuiObject, name: string, color: Color3?): Frame
	local stripe = Widgets.frame(parent, name, color or COLOR.Accent, 0)
	stripe.AnchorPoint = Vector2.new(0, 0.5)
	stripe.Position = UDim2.new(0, SHAPE.StripeInset, 0.5, 0)
	stripe.Size = UDim2.new(0, SHAPE.StripeWidth, 1, -SHAPE.Row * 2)
	Widgets.round(stripe)
	return stripe
end

--[[ The size of the fill in a round bar `height` tall, `alpha` (0 to 1) of the way
     along. Never narrower than it is tall: a sliver would be cut square, and stick
     out of the bar's round end. A bar with nothing in it hides its fill. ]]
function Widgets.fillSize(alpha: number, height: number): UDim2
	local share = math.clamp(alpha, 0, 1)
	return UDim2.new(share, (1 - share) * height, 1, 0)
end

-- Fills a bar whose fill nothing is moving.
function Widgets.setFill(fill: GuiObject, alpha: number, height: number)
	fill.Size = Widgets.fillSize(alpha, height)
	fill.Visible = alpha > 0
end

--[[
	What a row of a list stands on: a soft round plate a hair shorter than the row.
	The rows themselves go on touching, so a finger that lands between two is still on
	one of them, and it is the plates that stand apart.

	`plateLook` says which of its three looks it has: at rest, under the cursor, or
	the one that is picked.
]]
local PLATE_GAP = 4
local PLATE_LOOKS = table.freeze({
	rest = table.freeze({ color = COLOR.PanelRaised, transparency = 0.45 }),
	-- Enough to answer the pointer, and less than what the picked one has.
	over = table.freeze({ color = COLOR.TextPrimary, transparency = 0.88 }),
	picked = table.freeze({ color = COLOR.Accent, transparency = 0.86 }),
})

function Widgets.plateLook(plate: GuiObject, look: "rest" | "over" | "picked")
	local paint = PLATE_LOOKS[look]
	plate.BackgroundColor3 = paint.color
	plate.BackgroundTransparency = paint.transparency
end

-- `left` and `right`: how far in from the ends of the row it stands, where a row is wider than what is drawn of it.
function Widgets.plate(row: GuiObject, left: number?, right: number?): Frame
	local plate = Widgets.frame(row, "Plate")
	plate.Position = UDim2.fromOffset(left or 0, PLATE_GAP / 2)
	plate.Size = UDim2.new(1, -(left or 0) - (right or 0), 1, -PLATE_GAP)
	-- Under everything else on the row, whatever is made first.
	plate.ZIndex = 0
	Widgets.round(plate, SHAPE.Row)
	Widgets.plateLook(plate, "rest")
	return plate
end

-- One line, as wide as it likes. GetTextSize wraps at the bound it is given.
local TITLE_BOUND = Vector2.new(9999, 100)
-- Ems a character if TextService will not answer: wider than any capital in SpecialElite.
local TITLE_GUESS = 0.75

-- How wide a line of text is drawn, or nil if Roblox cannot say. It never yields.
local function inkWidth(text: string, size: number, font: Enum.Font): number?
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, size, font, TITLE_BOUND)
	end)
	return if ok and typeof(bounds) == "Vector2" then bounds.X else nil
end

--[[
	A word on a small round plate: what a thing costs, that it is yours, that it is
	the one in use. `say` puts the word on it, makes the plate as wide as that needs
	and returns how wide; with nothing to say it is not there.
]]
export type Chip = {
	box: Frame,
	label: TextLabel,
	say: (text: string, color: Color3?) -> number,
}
local CHIP_PAD = 8

function Widgets.chip(parent: Instance, name: string, font: Enum.Font, size: number, color: Color3): Chip
	local box = Widgets.frame(parent, name, color, 0.88)
	Widgets.round(box, SHAPE.Piece)
	local label = Widgets.label(box, "Label", font, size, color)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center

	local function say(text: string, tone: Color3?): number
		label.Text = text
		if tone then
			label.TextColor3 = tone
			box.BackgroundColor3 = tone
		end
		box.Visible = text ~= ""
		local ink = inkWidth(text, size, font) or (utf8.len(text) or #text) * size * TITLE_GUESS
		local width = math.ceil(ink) + CHIP_PAD * 2
		box.Size = UDim2.fromOffset(width, size + CHIP_PAD)
		return width
	end
	return { box = box, label = label, say = say }
end

--[[
	A switch: a round knob in a round slot, at the left end for off and at the right,
	with the slot lit, for on. `set` slides it there, or with `still` (a page being
	drawn) and under Reduce Motion has it there at once.
]]
export type Switch = { slot: Frame, set: (on: boolean, still: boolean?) -> () }
local SWITCH_WIDTH = 34
local SWITCH_HEIGHT = 18
local SWITCH_INSET = 3
local SWITCH_INFO = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

function Widgets.switch(parent: Instance, name: string): Switch
	local slot = Widgets.frame(parent, name, COLOR.Background, 0.2)
	slot.Size = UDim2.fromOffset(SWITCH_WIDTH, SWITCH_HEIGHT)
	local line = Widgets.edge(slot, nil, COLOR.Border)
	local across = SWITCH_HEIGHT - SWITCH_INSET * 2
	local knob = Widgets.frame(slot, "Knob", COLOR.TextDim, 0)
	knob.Size = UDim2.fromOffset(across, across)
	Widgets.round(knob)

	local function set(on: boolean, still: boolean?)
		local goal = {
			Position = UDim2.fromOffset(
				if on then SWITCH_WIDTH - SWITCH_INSET - across else SWITCH_INSET,
				SWITCH_INSET
			),
			BackgroundColor3 = if on then COLOR.AccentBright else COLOR.TextDim,
		}
		slot.BackgroundColor3 = if on then COLOR.AccentDim else COLOR.Background
		line.Color = if on then COLOR.Accent else COLOR.Border
		if still or UiMotion.isReduced() then
			knob.Position = goal.Position
			knob.BackgroundColor3 = goal.BackgroundColor3
		else
			TweenService:Create(knob, SWITCH_INFO, goal):Play()
		end
	end
	set(false, true)
	return { slot = slot, set = set }
end

--[[
	One tab of a row: its word, and while it is the one that is open a soft round
	plate behind it with a pill of light at its foot. The button is the whole of its
	share of the row, so there is no gap between two tabs for a finger to land in.
]]
export type Tab = { button: TextButton, label: TextLabel, choose: (on: boolean) -> () }
local TAB_GAP = 6
local TAB_LIGHT = 3

-- The `index`th of `total` in a row that runs from one side of a panel to the other.
function Widgets.tab(parent: Instance, name: string, text: string, index: number, total: number): Tab
	local button = Widgets.button(parent, name)
	button.Size = UDim2.new(1 / total, 0, 1, 0)
	button.Position = UDim2.new((index - 1) / total, 0, 0, 0)
	Widgets.round(button, SHAPE.Row)

	-- The outermost two stop where the panel's words do.
	local left = if index == 1 then LAYOUT.PanelPadding else TAB_GAP / 2
	local right = if index == total then LAYOUT.PanelPadding else TAB_GAP / 2
	local plate = Widgets.plate(button, left, right)
	Widgets.plateLook(plate, "picked")
	local light = Widgets.frame(plate, "Light", COLOR.Accent, 0)
	light.AnchorPoint = Vector2.new(0.5, 1)
	light.Position = UDim2.new(0.5, 0, 1, -2)
	light.Size = UDim2.new(0.4, 0, 0, TAB_LIGHT)
	Widgets.round(light)
	local label = Widgets.label(button, "Label", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	label.Position = UDim2.fromOffset(left, 0)
	label.Size = UDim2.new(1, -left - right, 1, 0)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = text

	local function choose(on: boolean)
		plate.BackgroundTransparency = if on then PLATE_LOOKS.picked.transparency else 1
		light.Visible = on
		label.TextColor3 = if on then COLOR.AccentBright else COLOR.TextSecondary
	end
	choose(false)
	return { button = button, label = label, choose = choose }
end

--[[
	Tells what is drawn on a button when it is held down: `show(true)` as the mouse, a
	finger or a controller's A goes down on it, `show(false)` as that lets go or slides
	off.

	The button itself stays where it is (MenuFeel, THE HIT RECT NEVER MOVES): a press
	that moved or shrank it would take its edge out from under the pointer, and a
	button let go outside itself is never pressed. What moves is what is drawn on it.
]]
local presses: { [GuiButton]: (down: boolean) -> () } = {}
local held: ((down: boolean) -> ())? = nil

local function letGo()
	local show = held
	held = nil
	if show then
		show(false)
	end
end

local function goDown(show: (down: boolean) -> ())
	if held ~= show then
		letGo()
		held = show
		show(true)
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject)
	local selected = if input.KeyCode == Enum.KeyCode.ButtonA then GuiService.SelectedObject else nil
	local show = selected and presses[selected :: GuiButton]
	if show then
		goDown(show)
	end
end)
-- Wherever it lets go: a finger lifted off a button never tells the button.
UserInputService.InputEnded:Connect(function(input: InputObject)
	local kind = input.UserInputType
	if
		kind == Enum.UserInputType.MouseButton1
		or kind == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.ButtonA
	then
		letGo()
	end
end)

function Widgets.press(trove: any, button: GuiButton, show: (down: boolean) -> ())
	presses[button] = show
	trove:connect(button.MouseButton1Down, function()
		goDown(show)
	end)
	trove:connect(button.MouseLeave, function()
		if held == show then
			letGo()
		end
	end)
	trove:add(function()
		presses[button] = nil
		if held == show then
			held = nil
		end
	end)
end

--[[
	── EVERY BUTTON ANSWERS ────────────────────────────────────────────────────

	About half of the buttons gave no sign of a press: some changed color under a
	mouse, which a finger never sees, and a few made no sound either. A button that
	does not answer is pressed again. So each one Widgets.button makes answers by
	itself, unless its screen has given it something better:

	  * SEEN: a dark sheet over it for as long as it is held. Widgets.press puts
	    something else in its place, Widgets.still nothing, and Widgets.downOn says
	    which piece of it the sheet is as large as. Without that it is as large as
	    the button, or as the piece named Plate in one that is itself clear.
	  * HEARD: a press after which nothing was heard makes the menu's quiet tick.
	    Widgets.silent is for the ones that sound by what is done with them, a lever
	    or a dial, or that repeat while they are held.

	THE SHEET IS THERE ONLY WHILE SOMETHING IS HELD. A clear sheet that stays over a
	page takes every press of an iPad (docs/LOOK.md), so it is not Active, it is
	inside its own button and over nothing else, and it is destroyed when the
	finger lifts, slides off or turns out to be scrolling the list.

	All of it is UITheme.Panel.PressEverywhere.
]]
type Answer = { show: (down: boolean) -> (), like: GuiObject?, silent: boolean? }
local answers: { [GuiButton]: Answer } = {}

-- Over whatever is drawn on a button; the highest there is among them is 8.
local SHEET_ZINDEX = 100
-- A press after which this long nothing was heard has made no sound.
local SOUNDLESS = 0.05
-- So far a finger goes on a button in a list before it is the list that it moves.
local SCROLLS_AFTER = 10

-- The piece the sheet is as large as, when that is not the button itself.
local function pieceOf(button: GuiButton, like: GuiObject?): GuiObject?
	if like then
		return like
	end
	local plate = if button.BackgroundTransparency >= 1 then button:FindFirstChild("Plate") else nil
	return if plate and plate:IsA("GuiObject") then plate else nil
end

local function laySheet(button: GuiButton, like: GuiObject?): Frame
	local sheet = Instance.new("Frame")
	sheet.Name = "PressSheet"
	sheet.Active = false
	sheet.Selectable = false
	sheet.BackgroundColor3 = COLOR.Background
	sheet.BackgroundTransparency = PANEL.PressSheet
	sheet.BorderSizePixel = 0
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.ZIndex = SHEET_ZINDEX
	local piece = pieceOf(button, like)
	if piece then
		sheet.AnchorPoint = piece.AnchorPoint
		sheet.Position = piece.Position
		sheet.Size = piece.Size
		sheet.Rotation = piece.Rotation
	end
	local corner = (piece or button):FindFirstChildOfClass("UICorner")
	if corner then
		local round = Instance.new("UICorner")
		round.CornerRadius = corner.CornerRadius
		round.Parent = sheet
	end
	sheet.Parent = button
	return sheet
end

function answerPress(button: TextButton)
	if not PANEL.PressEverywhere then
		return
	end
	local answer: Answer
	local sheet: Frame? = nil
	local watching: { RBXScriptConnection } = {}
	local function darken(down: boolean)
		for _, connection in watching do
			connection:Disconnect()
		end
		table.clear(watching)
		if sheet then
			sheet:Destroy()
			sheet = nil
		end
		if not down then
			return
		end
		sheet = laySheet(button, answer.like)
		table.insert(
			watching,
			button.MouseLeave:Connect(function()
				if held == darken then
					letGo()
				end
			end)
		)
		--[[ A finger that goes on to scroll the list has not pressed the row it landed
		     on, and the list carries that row along under it: it never leaves it. ]]
		if button:FindFirstAncestorWhichIsA("ScrollingFrame") then
			local from: Vector3? = nil
			table.insert(
				watching,
				UserInputService.TouchMoved:Connect(function(input: InputObject)
					from = from or input.Position - input.Delta
					if held == darken and (input.Position - from).Magnitude > SCROLLS_AFTER then
						letGo()
					end
				end)
			)
		end
	end
	answer = { show = darken }
	answers[button] = answer
	presses[button] = darken

	button.MouseButton1Down:Connect(function()
		-- Unless its screen has given it an answer of its own since.
		if presses[button] == darken then
			goDown(darken)
		end
	end)
	button.Activated:Connect(function()
		if answer.silent then
			return
		end
		-- After everything else that this press does, so that what has a sound has made it.
		task.defer(function()
			if UiSound.since() > SOUNDLESS then
				UiSound.play(AudioConfig.UI.MenuHover)
			end
		end)
	end)
	button.Destroying:Connect(function()
		if held == darken then
			letGo()
		end
		answers[button] = nil
		if presses[button] == darken then
			presses[button] = nil
		end
	end)
end

-- A press on a window that has gone to the back never ends.
if PANEL.PressEverywhere then
	UserInputService.WindowFocusReleased:Connect(letGo)
end

--[[ The sheet is as large as `piece`, which is drawn in the button or lies under it just as
     the button does: a strip of tape in the square a finger needs, a card on its nail. ]]
function Widgets.downOn(button: GuiButton, piece: GuiObject)
	if answers[button] then
		answers[button].like = piece
	end
end

--[[ No sheet: what is held here shows it in another way, or there is nothing on it to go
     dark. It is still heard. ]]
function Widgets.still(button: GuiButton)
	local answer = answers[button]
	if answer and presses[button] == answer.show then
		presses[button] = nil
	end
end

-- No tick of its own after a press that made no sound.
function Widgets.silent(button: GuiButton)
	if answers[button] then
		answers[button].silent = true
	end
end

--[[ A sound for a press that had none up to alpha 79z, for the few places that know better
     than the tick which one it is. ]]
function Widgets.heard(cue: any)
	if PANEL.PressEverywhere then
		UiSound.play(cue)
	end
end

--[[
	A full-screen click-eater.

	Every modal in this game needs one: without it a click that misses the panel
	lands on whatever is behind it — a menu button, or the trigger. A TextButton
	rather than a Frame because only a button consumes the click, and explicitly
	NOT Selectable because a full-screen one is a place the D-pad can land, where
	a single press of A would close the panel the player was trying to walk
	through.

	Full-screen means the glass. On a phone with a notch the screen it is built
	on stops short of both ends, so it hangs over (SafeArea.cover), here once
	rather than in every screen that asks for one. The panel in front of it
	stays in the safe area, where it was.
]]
function Widgets.scrim(parent: Instance, transparency: number): TextButton
	local scrim = Instance.new("TextButton")
	scrim.Name = "Scrim"
	scrim.BackgroundColor3 = COLOR.Background
	scrim.BackgroundTransparency = transparency
	scrim.BorderSizePixel = 0
	scrim.AutoButtonColor = false
	scrim.Selectable = false
	scrim.Text = ""
	scrim.Size = UDim2.fromScale(1, 1)
	scrim.Parent = parent
	SafeArea.cover(scrim)
	return scrim
end

--[[
	The chrome every modal panel in this game wears.

	Scrim, centred panel, round corners and a quiet line round it, a title on the
	left, a CLOSE on the right, and the line of light that separates the header from
	the body. Four screens built that same sequence by hand and no two of them agreed
	on the numbers — see UITheme.Panel for what the drift actually looked like.

	The caller supplies only what is genuinely its own: how wide it wants to be
	and what happens when the player leaves. Everything else comes from the
	theme, which is the point — a fifth screen written next month gets the same
	header without anybody having to remember what the fourth one used.

	Height is deliberately NOT set here. Every one of these screens measures its
	own content against the viewport and picks a height from that, and a default
	imposed from here would only be overwritten a frame later.
]]
--[[
	Four corner brackets on an existing frame: the main menu's PLAY and its one-sheet,
	and nothing that is round (docs/LOOK.md).

	Parented to the frame and sized in offsets, so they follow it through every
	resize without anything recomputing them. Drawn OVER the content on purpose:
	a bracket that a scrolling list slides under stops reading as part of the
	frame's edge.
]]
function Widgets.brackets(frame: GuiObject, color: Color3?): ()
	local tint = color or COLOR.Accent
	local length, thickness = BRACKET.Length, BRACKET.Thickness
	--[[ Each corner is two bars, and the table is (anchor, x, y) per corner so
	     the four are one loop rather than eight hand-placed frames that drift
	     apart the first time the length changes. ]]
	local corners = {
		{ Vector2.new(0, 0), 0, 0 },
		{ Vector2.new(1, 0), 1, 0 },
		{ Vector2.new(0, 1), 0, 1 },
		{ Vector2.new(1, 1), 1, 1 },
	}
	for index, corner in corners do
		local anchor, x, y = corner[1], corner[2], corner[3]
		local horizontal = Widgets.frame(frame, "BracketH" .. index, tint, 0)
		horizontal.AnchorPoint = anchor
		horizontal.Position = UDim2.fromScale(x, y)
		horizontal.Size = UDim2.fromOffset(length, thickness)
		horizontal.ZIndex = frame.ZIndex + 6

		local vertical = Widgets.frame(frame, "BracketV" .. index, tint, 0)
		vertical.AnchorPoint = anchor
		vertical.Position = UDim2.fromScale(x, y)
		vertical.Size = UDim2.fromOffset(thickness, length)
		vertical.ZIndex = frame.ZIndex + 6
	end
end

--[[
	A band of quarantine tape — hard-edged diagonal caution stripes: on the menu's
	paper and the vote's, on a wave's card and a boss's. A panel's title has a line of
	light under it instead (Widgets.glow).

	Built from a UIGradient rather than an image, which matters for three
	reasons: it needs no uploaded asset (and this place's asset permissions are
	exactly the thing that has been failing), it cannot arrive late or moderated,
	and it rescales with whatever it is parented to instead of tiling wrong.

	The stripes are hard-edged because a gradient is not: each band is TWO
	keypoints at the same colour, one at its start and one a hair before the next
	band begins, so the interpolation between them has nowhere to go. That is
	also what caps the count — Roblox allows twenty keypoints on a ColorSequence
	and this spends two per band.
]]
--[[ How far before the next band a band's second keypoint sits. Small enough to
     read as a hard edge, large enough that two keypoints never collide into the
     same offset, which Roblox rejects outright. ]]
local STRIPE_EPSILON = 0.004

--[[ `tone` paints the tape in another colour — a boss's tier on its card, the
     Danger red of a boss wave's poster. It takes Caution's place in both spots
     Caution is used, the band's own fill and the light stripes, so the tape is
     drawn exactly as the yellow one is (the fill and the stripe colour multiply)
     and only the hue changes. Left out, this is the yellow tape it always was. ]]
function Widgets.hazardBand(parent: Instance, name: string, height: number?, tone: Color3?): Frame
	local light = tone or STRIPE.Caution
	local band = Widgets.frame(parent, name, light, STRIPE.Transparency)
	band.Size = UDim2.new(1, 0, 0, height or STRIPE.Height)

	local keys: { ColorSequenceKeypoint } = {}
	local count = STRIPE.Count
	for index = 0, count - 1 do
		local shade = if index % 2 == 0 then light else STRIPE.Dark
		local from = index / count
		local to = (index + 1) / count
		--[[ The first keypoint must sit exactly at 0 and the last exactly at 1,
		     so the epsilon is applied only to the edges that have a neighbour. ]]
		if index > 0 then
			from += STRIPE_EPSILON
		end
		if index < count - 1 then
			to -= STRIPE_EPSILON
		end
		table.insert(keys, ColorSequenceKeypoint.new(from, shade))
		table.insert(keys, ColorSequenceKeypoint.new(to, shade))
	end

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(keys)
	gradient.Rotation = STRIPE.Rotation
	gradient.Parent = band
	return band
end

--[[ The grime gradient. One call, one instance, and the panel stops being a flat
     value — see UITheme.Grime for why it is deliberately almost invisible. ]]
function Widgets.grime(frame: GuiObject): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = GRIME.Rotation
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, GRIME.TopTransparency),
		NumberSequenceKeypoint.new(1, GRIME.BottomTransparency),
	})
	gradient.Parent = frame
	return gradient
end

export type Panel = {
	scrim: TextButton,
	frame: Frame,
	title: TextLabel,
	close: TextButton,
	rule: Frame,
}

export type PanelOptions = {
	--[[ "shutter": the body below the header is behind a roller door that rolls
	     up every time the screen opens. The shop passes it and nothing else
	     should — it is the one screen where the metaphor is literal, and a door
	     on every panel would be a door nobody notices by the third. ]]
	door: string?,
	--[[ Whole all the way down, without the fade toward its foot. For what opens over
	     the HUD: on a phone the hotbar is under it, and was read through its last line. ]]
	whole: boolean?,
}

-- ── the rise ────────────────────────────────────────────────────────────────

--[[
	How a panel arrives: from UITheme.ShopFx.RiseFrom of its size to all of it,
	while the scrim behind it fades up from nothing to its PANEL.Scrim, and
	UI.MenuPage turns under both — a cue that sat in AudioConfig unplayed until
	this.

	Played from the panel's OWN ScreenGui switching on, not from a call in each
	screen's `open`. All twelve screens built on this panel show themselves the
	same way, by setting their ScreenGui's Enabled, so watching that one property
	from here is the whole hook: there are no twelve call sites to keep in step,
	and a thirteenth screen written next month rises without anybody having to
	remember that it should. It plays on the edge only, off to on, so a screen
	that is redrawn or re-pointed while it stays open never replays it.

	What it must never do is get in the way. Nothing is blocked while it plays:
	every button on the panel is live on the first frame, the scrim eats a stray
	click from the first frame (a TextButton does at any transparency), and a
	gamepad's first selection lands exactly where the screen put it. Closing is
	instant, as it always was — the rise is put back to rest at the moment the
	screen switches off, so the next open starts clean.

	TweenService rather than a frame loop: these screens have none, the rise is
	a single fire-and-forget beat per open, and the tweens are made once per
	panel here and replayed, so an open costs no new instance. Under Reduce
	Motion all of it is skipped and the panel is simply there; the page turn
	still plays, because a sound is not motion.
]]
local RISE_INFO = TweenInfo.new(SHOP_FX.RiseTime, MOTION.Easing, MOTION.EasingDirection)
local SCRIM_INFO = TweenInfo.new(SHOP_FX.ScrimTime, MOTION.Easing, MOTION.EasingDirection)

--[[
	The shop's door.

	A slatted shutter over everything below the header, which rolls up into the
	header on every open while the line of light above it runs in from the left, as
	if the roller were winding it. When the bottom rail reaches the top it flashes
	AccentBright for one frame — the door hitting its stop — and the whole thing
	is gone.

	── WHY IT SLIDES INSIDE A CLIP RATHER THAN SHRINKING ───────────────────────
	The slats are one UIGradient, and a UIGradient is drawn across its frame's own
	box: shrink the frame and the nine slats squash with it, an accordion folding
	rather than a door rolling. So the DOOR is a clipping frame the size of the
	body, and the SHUTTER inside it slides up and out through the door's top edge
	at its full size. What the player sees is exactly the brief — the visible
	shutter goes from the whole body to nothing, anchored at the top — with every
	slat staying the size it was.

	It stops ShopFx.RailThickness short of the top, so the rail is still inside
	the clip, just under the line of light, for the frame it flashes in.

	── WHY IT IS TALLER THAN THE BODY ──────────────────────────────────────────
	The panel's two lower corners are round, and a clip cuts square, so the shutter
	has the panel's corner itself. Its upper two would leave gaps under the header:
	it starts that much higher up, where the clip cuts them off.

	── ITS PLACE IN THE STACK ──────────────────────────────────────────────────
	At the panel's ZIndex + 5. Everything a screen builds on the panel takes the
	default ZIndex, so the door covers all of it. A screen that wants this door must
	not give its own children a ZIndex of 6 or more.

	It is a Frame, and a Frame never takes a click, so the rows under it are as
	live while it rolls as they are after.
]]
-- In, not out: the door accelerates into its housing and stops dead at the top.
local ROLL_INFO = TweenInfo.new(SHOP_FX.ShutterTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local LIGHT_INFO = TweenInfo.new(SHOP_FX.ShutterTime, Enum.EasingStyle.Linear)

local SHUTTER_DOWN = UDim2.fromOffset(0, -SHAPE.Modal)
local SHUTTER_UP = UDim2.new(0, 0, -1, SHOP_FX.RailThickness - SHAPE.Modal)

--[[ The rail's flash is held for this many frame-starts. A tween finishes
     wherever in the frame Roblox steps it, so hiding on the first one can land
     before the flash was ever drawn; the second always comes after at least one
     frame that showed it. ]]
local FLASH_FRAMES = 2

--[[ Roblox caps a ColorSequence at twenty keypoints and the slats spend two
     each, so this is the most there can ever be. ]]
local MAX_SLATS = 10

--[[ A slat's lit face and the groove under it, as MULTIPLIERS on the shutter's
     PanelRaised fill — a UIGradient's colour multiplies the frame's. TextPrimary leaves the face at very nearly PanelRaised and
     Border takes the groove down to about the Background black: dark metal,
     lit from above, in the panel's own colours. No new colour, and no literal
     one. ]]
local SLAT_FACE = COLOR.TextPrimary
local SLAT_GROOVE = COLOR.Border

-- Where the line of light starts from as the door goes up: a whole width to the left, all of it out of sight.
local LIGHT_BACK = Vector2.new(-1, 0)

--[[ The slats: each one a ramp from lit face to groove, then a hard edge into
     the next — the hazard tape's STRIPE_EPSILON trick, two keypoints a slat. ]]
local function slatSequence(count: number): ColorSequence
	local keys: { ColorSequenceKeypoint } = {}
	for index = 0, count - 1 do
		local from = index / count
		local to = (index + 1) / count
		if index > 0 then
			from += STRIPE_EPSILON
		end
		if index < count - 1 then
			to -= STRIPE_EPSILON
		end
		table.insert(keys, ColorSequenceKeypoint.new(from, SLAT_FACE))
		table.insert(keys, ColorSequenceKeypoint.new(to, SLAT_GROOVE))
	end
	return ColorSequence.new(keys)
end

local SLATS = slatSequence(math.clamp(SHOP_FX.ShutterSlats, 1, MAX_SLATS))

type Door = {
	play: () -> (),
	stop: () -> (),
}

--[[ Builds the door, hidden, over `frame`'s body. `rule` is the line of light under
     the title: its height says where the body starts, and it runs in on its gradient. ]]
local function buildDoor(frame: Frame, rule: Frame, trove: any): Door
	local top = PANEL.HeaderHeight + rule.Size.Y.Offset

	local door = Widgets.frame(frame, "Door", COLOR.PanelRaised, 1)
	door.Position = UDim2.fromOffset(0, top)
	door.Size = UDim2.new(1, 0, 1, -top)
	door.ZIndex = frame.ZIndex + 5
	door.ClipsDescendants = true
	door.Visible = false

	local shutter = Widgets.frame(door, "Shutter", COLOR.PanelRaised, 0)
	shutter.Size = UDim2.new(1, 0, 1, SHAPE.Modal)
	shutter.Position = SHUTTER_DOWN
	Widgets.round(shutter, SHAPE.Modal)
	local slats = Instance.new("UIGradient")
	slats.Name = "Slats"
	-- Ninety degrees runs the gradient top to bottom, so the slats lie flat.
	slats.Rotation = 90
	slats.Color = SLATS
	slats.Parent = shutter

	-- A child of the shutter, so the slats' gradient never touches it. From corner to corner of its foot.
	local rail = Widgets.frame(shutter, "Rail", COLOR.Accent, 0)
	rail.AnchorPoint = Vector2.new(0.5, 1)
	rail.Position = UDim2.fromScale(0.5, 1)
	rail.Size = UDim2.new(1, -SHAPE.Modal * 2, 0, SHOP_FX.RailThickness)
	Widgets.round(rail)

	local light = rule:FindFirstChildWhichIsA("UIGradient")
	local roll = trove:add(TweenService:Create(shutter, ROLL_INFO, { Position = SHUTTER_UP }))
	local run = if light
		then trove:add(TweenService:Create(light, LIGHT_INFO, { Offset = Vector2.zero }))
		else nil

	local flash: RBXScriptConnection? = nil
	local flashFrames = 0

	local function endFlash()
		if flash then
			flash:Disconnect()
			flash = nil
		end
	end

	-- Everything back at rest and out of sight. Safe to call at any point.
	local function stop()
		roll:Cancel()
		if run then
			run:Cancel()
		end
		endFlash()
		door.Visible = false
		shutter.Position = SHUTTER_DOWN
		rail.BackgroundColor3 = COLOR.Accent
		if light then
			light.Offset = Vector2.zero
		end
	end

	local function onFlashFrame()
		flashFrames += 1
		if flashFrames >= FLASH_FRAMES then
			stop()
		end
	end

	--[[ Only a roll that FINISHED flashes. Cancelling fires Completed too, with
	     a different state, and a door closed mid-roll has nothing to hit. ]]
	trove:connect(roll.Completed, function(playback: Enum.PlaybackState)
		if playback ~= Enum.PlaybackState.Completed then
			return
		end
		rail.BackgroundColor3 = COLOR.AccentBright
		flashFrames = 0
		endFlash()
		flash = RunService.RenderStepped:Connect(onFlashFrame)
	end)
	trove:add(function()
		roll:Cancel()
		if run then
			run:Cancel()
		end
		endFlash()
	end)

	local function play()
		stop()
		door.Visible = true
		if light then
			light.Offset = LIGHT_BACK
		end
		roll:Play()
		if run then
			run:Play()
		end
	end

	return { play = play, stop = stop }
end

--[[ Wires the rise (and the door, if asked for) to the ScreenGui `parent` is
     drawn in. A panel built somewhere with no ScreenGui above it yet simply does
     not rise: it is still a working panel, which is the part that matters. ]]
local function riseWith(
	parent: Instance,
	trove: any,
	scrim: TextButton,
	frame: Frame,
	rule: Frame,
	opts: PanelOptions?
)
	local screen = if parent:IsA("ScreenGui") then parent else parent:FindFirstAncestorWhichIsA("ScreenGui")
	if not screen then
		return
	end

	--[[ Its own UIScale, at rest at 1. A panel's controller never scales the
	     panel frame itself, so this is the only writer it has. ]]
	local rise = Instance.new("UIScale")
	rise.Name = "Rise"
	rise.Parent = frame

	local riseTween = trove:add(TweenService:Create(rise, RISE_INFO, { Scale = 1 }))
	local scrimTween =
		trove:add(TweenService:Create(scrim, SCRIM_INFO, { BackgroundTransparency = PANEL.Scrim }))
	local menuTween =
		trove:add(TweenService:Create(scrim, SCRIM_INFO, { BackgroundTransparency = PANEL.ScrimOverMenu }))
	local function stopTweens()
		riseTween:Cancel()
		scrimTween:Cancel()
		menuTween:Cancel()
	end
	trove:add(stopTweens)

	local function overMenu(): boolean
		local menu = Registry.find("MainMenuController")
		return menu ~= nil and menu:isOpen()
	end

	local door = if opts and opts.door == "shutter" then buildDoor(frame, rule, trove) else nil

	-- At rest: full size, full scrim, door away. What a closed panel waits in.
	local function settle()
		stopTweens()
		rise.Scale = 1
		scrim.BackgroundTransparency = if overMenu() then PANEL.ScrimOverMenu else PANEL.Scrim
		if door then
			door.stop()
		end
	end

	local function play()
		UiSound.play(AudioConfig.UI.MenuPage)
		if UiMotion.isReduced() then
			settle()
			return
		end
		stopTweens()
		rise.Scale = SHOP_FX.RiseFrom
		scrim.BackgroundTransparency = 1
		riseTween:Play()
		if overMenu() then
			menuTween:Play()
		else
			scrimTween:Play()
		end
		if door then
			door.play()
		end
	end

	--[[ Compared against what it last saw rather than trusted to fire only on a
	     change, so the same value written twice — or an on and an off landing in
	     one batch of deferred events — can never play it twice or not at all. ]]
	local shown = screen.Enabled
	trove:connect(screen:GetPropertyChangedSignal("Enabled"), function()
		local now = screen.Enabled
		if now == shown then
			return
		end
		shown = now
		if now then
			play()
		else
			settle()
		end
	end)
end

-- What CLOSE says. Widgets.fitTitle measures the same word, so the two cannot disagree.
local CLOSE_WORD = "CLOSE"
-- The titles Widgets.fitTitle has fitted, and what fits each again where it has to start further in.
local refits: { [TextLabel]: () -> () } = {}

function Widgets.panel(
	parent: Instance,
	trove: any,
	titleText: string,
	onClose: () -> (),
	opts: PanelOptions?
): Panel
	local scrim = Widgets.scrim(parent, PANEL.Scrim)
	trove:connect(scrim.Activated, onClose)

	local frame = Widgets.frame(parent, "Panel", COLOR.Panel, PANEL.Transparency)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	--[[ Its shape and its surface, once here rather than twelve times. Every modal in
	     the game comes through this function — the shop, the loadout screen,
	     settings, career, play and the boards — so none of them can drift. ]]
	Widgets.edge(frame, SHAPE.Modal)
	if not (opts and opts.whole) then
		Widgets.grime(frame)
	end

	--[[ Vertically centred in the header rather than sat at a fixed offset, so
	     the title and the CLOSE opposite it share a baseline no matter what the
	     header height becomes. The width leaves room for the CLOSE plus whatever
	     a screen puts beside it — the shop hangs a balance there. A screen whose
	     titles come from data, and can run long, fits each one with
	     Widgets.fitTitle below instead. ]]
	--[[ The one place per panel set in the stencil face. See UITheme.Font.Sign:
	     scoped to the line that says what the screen IS, because a battered
	     typewriter face in quantity is exhausting and at body sizes is
	     unreadable. ]]
	local title = Widgets.label(frame, "Title", FONT.Sign, TEXT.Heading, COLOR.TextPrimary)
	title.Position = UDim2.fromOffset(LAYOUT.PanelPadding, 0)
	title.Size = UDim2.new(0.5, -LAYOUT.PanelPadding, 0, PANEL.HeaderHeight)
	title.Text = titleText
	--[[ And clear of Roblox's own buttons where the header is as high up as they
	     are, which is every page on a phone: CAREER, SHOP and PLAY were wholly
	     behind them. The title starts where they end instead. ]]
	local function clearOfRoblox()
		local insets = SafeArea.read()
		local factor = frame.AbsoluteSize.X / math.max(frame.Size.X.Offset, 1)
		local x = LAYOUT.PanelPadding
		-- Roblox counts AbsolutePosition from under its bar, and SafeArea from the top of the glass.
		local top = frame.AbsolutePosition.Y + GuiService:GetGuiInset().Y
		if factor > 0 and top / factor < insets.top then
			x = math.max(x, insets.left - frame.AbsolutePosition.X / factor + LAYOUT.PanelPadding)
		end
		title.Position = UDim2.fromOffset(math.ceil(x), 0)
		if refits[title] then
			refits[title]()
		end
	end
	trove:connect(frame:GetPropertyChangedSignal("AbsolutePosition"), clearOfRoblox)
	trove:connect(frame:GetPropertyChangedSignal("AbsoluteSize"), clearOfRoblox)
	trove:add(function()
		refits[title] = nil
	end)

	local close = Widgets.button(frame, "Close")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
	close.Size = UDim2.fromOffset(PANEL.CloseWidth, PANEL.HeaderHeight)
	-- Nothing is drawn on it: this is the shape of a controller's outline round it.
	Widgets.round(close, SHAPE.Row)
	local closeLabel = Widgets.label(close, "Label", FONT.Heading, TEXT.Body, COLOR.TextSecondary)
	closeLabel.Size = UDim2.fromScale(1, 1)
	closeLabel.TextXAlignment = Enum.TextXAlignment.Right
	closeLabel.Text = CLOSE_WORD
	Widgets.hover(trove, close, closeLabel)
	trove:connect(close.Activated, onClose)
	Widgets.closeReach(close, PANEL.HeaderHeight)

	--[[ A line of light, gone before it gets to either side, so it never meets the
	     round line of the panel. ]]
	local rule = Widgets.glow(frame, "HeadRule")
	rule.Position = UDim2.fromOffset(0, PANEL.HeaderHeight)

	riseWith(parent, trove, scrim, frame, rule, opts)

	return { scrim = scrim, frame = frame, title = title, close = close, rule = rule }
end

--[[
	What a finger can press is larger than what is drawn: `up`, `down`, `left` and
	`right` are how far it reaches past the drawing. The drawing stays where it is,
	because all that is on the button is held in by as much (UIPadding). So the button
	itself has to be clear, and its face, if it has one, a piece in it: Widgets.face.

	For a button that has just been given its place and its size, and only on glass that
	can be touched. A mouse on such a glass has the same large buttons and never knows.
]]
function Widgets.reach(button: GuiObject, up: number, down: number, left: number?, right: number?)
	if not UserInputService.TouchEnabled or PANEL.Thumb <= 0 then
		return
	end
	local west, east = left or 0, right or 0
	local anchor = button.AnchorPoint
	button.Position += UDim2.fromOffset(anchor.X * (west + east) - west, anchor.Y * (up + down) - up)
	button.Size += UDim2.fromOffset(west + east, up + down)
	local held = button:FindFirstChild("Reach") :: UIPadding?
	if not held then
		held = Instance.new("UIPadding")
		held.Name = "Reach"
		held.Parent = button
	end
	held.PaddingTop, held.PaddingBottom = UDim.new(0, up), UDim.new(0, down)
	held.PaddingLeft, held.PaddingRight = UDim.new(0, west), UDim.new(0, east)
end

-- What is drawn of a button that is itself clear: as large as it is, less how far it reaches. Made before its words.
function Widgets.face(button: GuiButton): Frame
	local face = Widgets.frame(button, "Face")
	face.Size = UDim2.fromScale(1, 1)
	Widgets.downOn(button, face)
	return face
end

--[[ CLOSE of a panel: it reaches up, over the edge of the panel, where nothing else is and a press closes it
     anyway. `foot` is where it ends, which is the header's unless something under it needs the room. ]]
function Widgets.closeReach(close: TextButton, foot: number)
	close.Position = UDim2.new(1, -LAYOUT.PanelPadding, 0, 0)
	close.Size = UDim2.fromOffset(PANEL.CloseWidth, foot)
	Widgets.reach(close, math.max(PANEL.Thumb - foot, 0), 0)
	local label = close:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.Size = UDim2.new(1, 0, 0, PANEL.HeaderHeight)
	end
end

--[[
	CLOSE for a thumb: it reaches a little below the header, where a board or a page has
	nothing to press, because the header is 33 real pixels of a phone. The word stays
	where it is. For the panels somebody opens in the middle of a fight.
]]
local THUMB = 60

function Widgets.thumbClose(close: TextButton, touch: boolean)
	Widgets.closeReach(close, if touch then THUMB else PANEL.HeaderHeight)
	local label = close:FindFirstChild("Label")
	if label and label:IsA("TextLabel") then
		label.Size = UDim2.new(1, 0, 0, PANEL.HeaderHeight)
	end
end

--[[
	A panel title that can run long, fitted between the panel's left edge and
	CLOSE.

	Widgets.panel sets its title at TEXT.Heading in a label half the panel
	wide, and nothing clips it, so a longer title draws on through CLOSE:
	GENERATOR 4 — FUEL PRESSURE did, by 33 reference pixels, on the 500-wide
	generator board. The screens with fixed names never come near that, and
	the shop needs the room beside its title for the balance, so the panel is
	left as it is. The two screens whose titles come from data, the generator
	board and the keypad and reader, pass every title through here with the
	width they just gave the panel, and again whenever they refit it.

	The label then runs from the left padding to two paddings short of
	CLOSE's lettering, so it is four paddings (the one before it, the one
	after CLOSE and two between, so the gap survives the scale layer drawing
	type at whole pixels at its 0.75 floor) and the word narrower than the
	panel, and a title wider than that is set smaller, measured by Roblox in
	the face it is drawn in. A title that fits keeps TEXT.Heading and looks
	exactly as it did. `clearButton` keeps it clear of CLOSE's whole button
	and a gamepad's highlight round it instead, for a screen that gives CLOSE
	the first focus (the reader): there the highlight would sit over the end
	of the headline.

	Measured rather than TextScaled under a UITextSizeConstraint: TextScaled
	wraps a long title onto two lines once the panel is narrow, and whether a
	constraint caps the size text is laid out at or the size it is drawn at
	under the scale layer's UIScale is the engine detail KillRun declines to
	bet on. GetTextSize never yields; text it cannot measure is guessed wide,
	so a failure errs small rather than into CLOSE. Never under TEXT.Tiny,
	which no title here reaches, even in a panel clamped to its narrowest.
]]
-- How far GamepadFocus's highlight reaches outside a button: its 3-px margin and 3-px stroke.
local CLOSE_FOCUS_RING = 6

function Widgets.fitTitle(title: TextLabel, text: string, width: number, clearButton: boolean?)
	-- CLOSE's lettering, as Widgets.panel draws it; the whole button, and the
	-- highlight GamepadFocus draws round it, when asked or if it cannot be measured.
	local lettering = if clearButton then nil else inkWidth(CLOSE_WORD, TEXT.Body, FONT.Heading)
	local inset = LAYOUT.PanelPadding * 4 + (lettering or PANEL.CloseWidth + CLOSE_FOCUS_RING)
	-- On a phone it starts further in, past Roblox's own buttons (Widgets.panel).
	inset += title.Position.X.Offset - LAYOUT.PanelPadding
	refits[title] = function()
		Widgets.fitTitle(title, text, width, clearButton)
	end
	local room = width - inset
	local function measure(size: number): number
		return inkWidth(text, size, title.Font) or (utf8.len(text) or #text) * size * TITLE_GUESS
	end
	local size = TEXT.Heading
	local wide = measure(size)
	if wide > room then
		size = math.max(math.floor(size * room / wide), TEXT.Tiny)
		while size > TEXT.Tiny and measure(size) > room do
			size -= 1
		end
	end
	title.Size = UDim2.new(1, -inset, 0, PANEL.HeaderHeight)
	title.TextSize = size
	title.Text = text
end

--[[
	A button to press, on a round key cap: LB, L1. For a sign that stands by itself
	beside what the button does, at the ends of a row of tabs (UI/TabKeys) and of the
	gun tiles on the hotbar.

	`say` puts a name on it (UI/Glyph has them) and makes the cap as wide as that
	needs, and returns how wide that is.
]]
export type KeySign = {
	box: Frame,
	label: TextLabel,
	stroke: UIStroke,
	say: (name: string) -> number,
}

function Widgets.keySign(parent: Instance, name: string): KeySign
	local box = Widgets.frame(parent, name, COLOR.PanelRaised, 0.15)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, LAYOUT.KeySignRadius)
	round.Parent = box
	local label = Widgets.label(box, "Key", FONT.Heading, TEXT.Small, COLOR.TextSecondary)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center

	local function say(text: string): number
		label.Text = text
		local ink = inkWidth(text, TEXT.Small, FONT.Heading) or #text * TEXT.Small * TITLE_GUESS
		local width = math.max(math.ceil(ink) + LAYOUT.KeySignPad * 2, LAYOUT.KeySignHeight)
		box.Size = UDim2.fromOffset(width, LAYOUT.KeySignHeight)
		return width
	end
	local stroke = Widgets.stroke(box, COLOR.BorderBright, LAYOUT.KeySignEdge)
	return { box = box, label = label, stroke = stroke, say = say }
end

--[[ A scrolling surface with the theme's hairline bar. Four screens wrote these
     same eight properties; two of them forgot ScrollingDirection, which is how
     a vertical list ends up draggable sideways into empty space. ]]
function Widgets.scroller(parent: Instance, name: string): ScrollingFrame
	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = name
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.CanvasSize = UDim2.fromOffset(0, 0)
	scroller.ScrollBarThickness = PANEL.ScrollBarWidth
	scroller.ScrollBarImageColor3 = COLOR.Border
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.Parent = parent
	return scroller
end

--[[ Room at the sides of a list for the lines round its rows. A line is drawn outside
     its box, and a list cuts off what is outside itself: rows as wide as the list kept
     their corners and lost their sides. ]]
Widgets.LineRoom = 2
function Widgets.lineRoom(list: ScrollingFrame)
	local room = UDim.new(0, Widgets.LineRoom)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = room
	padding.PaddingRight = room
	padding.PaddingTop = room
	padding.PaddingBottom = room
	padding.Parent = list
end

--[[ A vertical list layout with even spacing. The single most repeated four
     lines in the interface. ]]
function Widgets.list(parent: Instance, padding: number?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, padding or 0)
	layout.Parent = parent
	return layout
end

--[[ Lights a label up on hover and puts it back on leave, which every clickable
     row in this interface does identically. Takes the trove so the connections
     die with the screen rather than with the process. ]]
function Widgets.hover(trove: any, button: GuiButton, label: TextLabel, color: Color3?)
	local base = label.TextColor3
	local lit = color or COLOR.AccentBright
	trove:connect(button.MouseEnter, function()
		label.TextColor3 = lit
	end)
	trove:connect(button.MouseLeave, function()
		label.TextColor3 = base
	end)
end

--[[
	The wash a list row gets under the cursor: on the row itself, which has a round
	corner of its own, or on the plate it stands on.

	Every row in this interface is a target and until now only the settings rows
	admitted it: a shop row and a loadout pick row did nothing at all on hover, so
	the same-looking row in two panels behaved differently.

	`restore` is for a list whose rows also have a RESTING fill — a selected shop
	row sits at 0.9 — because putting it back to nothing on mouse-leave would wipe
	the selection until the next redraw. Pass the function that owns that state and
	it stays the only thing that decides it.
]]
function Widgets.rowHover(trove: any, button: GuiButton, restore: (() -> ())?, plate: GuiObject?)
	trove:connect(button.MouseEnter, function()
		Widgets.plateLook(plate or button, "over")
	end)
	trove:connect(button.MouseLeave, function()
		if restore then
			restore()
		elseif plate then
			Widgets.plateLook(plate, "rest")
		else
			button.BackgroundTransparency = 1
		end
	end)
end

--[[ The outline lift a raised card or entry gets under the cursor, and the dark it
     goes while it is held down. Four screens wrote this by hand. Returns nothing;
     the caller keeps its own reference to the stroke for the SELECTED state, which
     is a different thing and outlives the pointer. ]]
local PRESSED = 0.55
function Widgets.outlineHover(trove: any, button: GuiButton, stroke: UIStroke)
	trove:connect(button.MouseEnter, function()
		stroke.Color = COLOR.BorderBright
	end)
	trove:connect(button.MouseLeave, function()
		stroke.Color = COLOR.Border
	end)
	-- With the sheet there is one answer for all: a plate this dark hardly shows that it has gone darker.
	if answers[button] then
		return
	end
	local rest, down = button.BackgroundColor3, button.BackgroundColor3
	Widgets.press(trove, button, function(pressed: boolean)
		if pressed then
			rest = button.BackgroundColor3
			down = rest:Lerp(COLOR.Background, PRESSED)
			button.BackgroundColor3 = down
		elseif button.BackgroundColor3 == down then
			-- Unless what the press did has given it another colour meanwhile.
			button.BackgroundColor3 = rest
		end
	end)
end

return Widgets
