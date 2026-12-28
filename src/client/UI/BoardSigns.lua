--!nonstrict
--[[
	BoardSigns — what the light towers' own three boards say with: a line at the top in
	their largest type, how far along they are, a hand that shows what to do once, and
	a check, a cross, an arrow. EchoBoard, DialBoard and CrankBoard are made of these and
	of BoardPieces, and stand on one kind of face (`face`).

	── ONE LINE, AT MOST FIVE WORDS ────────────────────────────────────────────
	A board is read by somebody who has never seen it and is being chased. So there is
	one line and it changes with what is to be done now. A right try and a wrong one are
	said in three ways at once, a word, a mark and a color, and heard besides: none of
	the four is needed to understand the others.

	── DISCS ───────────────────────────────────────────────────────────────────
	A slanted bar is a flight of stairs in Roblox (BoardPieces' header), so anything at an
	angle here is a row of discs (`stroke`), which is smooth whichever way it runs.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local BoardPieces = require(script.Parent.BoardPieces)
local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local BoardSigns = {}

-- The line at the top of a board, and a button at the foot of one: 44 real pixels on the smallest phone.
BoardSigns.Line = 38
BoardSigns.Button = 60

BoardSigns.Hot = Color3.fromRGB(255, 250, 236)
BoardSigns.Good = COLOR.Hazard
BoardSigns.Bad = Color3.fromRGB(255, 104, 84)

-- The size of that line's letters.
local SAY = 27
-- How far a row of discs may be off a straight line, in pixels (BoardPieces, needle).
local ROUGH = 0.35
-- Seconds: a new line's jump, and a board's shake when a try was wrong.
local JUMP_TIME = 0.18
local SHAKE_TIME = 0.3
local SHAKE_FAR = 7

--[[ A line through `points`, `wide` across and round at its ends and corners, on
     `parent`. Every stretch of it is a column of discs in a Frame of its own, and that is
     what is turned: put down one by one at an angle they would each be on a whole pixel,
     and the line would have lumps in it. Returns what gives it another color. ]]
function BoardSigns.stroke(
	sheet: any,
	points: { Vector2 },
	wide: number,
	color: Color3,
	parent: Instance?
): (color: Color3) -> ()
	local step = math.max(math.floor(math.sqrt(4 * ROUGH * wide)), 1)
	local bits = {}
	wide = math.max(wide // 2, 1) * 2
	for index = 2, #points do
		local from, to = points[index - 1], points[index]
		local way = to - from
		local long = math.max(math.round(way.Magnitude), 1)
		local middle = (from + to) / 2
		local holder = Widgets.frame(parent or sheet.frame, "Stretch", color, 1)
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromOffset(math.round(middle.X), math.round(middle.Y))
		holder.Size = UDim2.fromOffset(wide, long + wide)
		holder.Rotation = math.deg(math.atan2(way.X, -way.Y))
		if way.X == 0 then
			table.insert(bits, sheet:box("Bit", 0, 0, wide, long + wide, color, nil, holder))
			continue
		end
		for at = 0, long + step - 1, step do
			table.insert(bits, sheet:box("Bit", 0, math.min(at, long), wide, wide, color, nil, holder))
		end
	end
	return function(tone: Color3)
		for _, bit in bits do
			bit.BackgroundColor3 = tone
		end
	end
end

-- A check about `x`, `y`, a cross, and an arrow that points left (-1) or right (1). `size` is in the sheet's pixels.
function BoardSigns.check(sheet: any, x: number, y: number, size: number, color: Color3, parent: Instance?)
	local at = Vector2.new(x, y)
	return BoardSigns.stroke(sheet, {
		at + Vector2.new(-0.42, 0.04) * size,
		at + Vector2.new(-0.12, 0.32) * size,
		at + Vector2.new(0.42, -0.3) * size,
	}, math.max(math.round(size * 0.18), 2), color, parent)
end

function BoardSigns.cross(sheet: any, x: number, y: number, size: number, color: Color3, parent: Instance?)
	local wide, half = math.max(math.round(size * 0.18), 2), size * 0.34
	local at = Vector2.new(x, y)
	local one = BoardSigns.stroke(sheet, {
		at + Vector2.new(-half, -half),
		at + Vector2.new(half, half),
	}, wide, color, parent)
	local other = BoardSigns.stroke(sheet, {
		at + Vector2.new(half, -half),
		at + Vector2.new(-half, half),
	}, wide, color, parent)
	return function(tone: Color3)
		one(tone)
		other(tone)
	end
end

function BoardSigns.arrow(
	sheet: any,
	x: number,
	y: number,
	size: number,
	way: number,
	color: Color3,
	parent: Instance?
)
	local at = Vector2.new(x, y)
	return BoardSigns.stroke(sheet, {
		at + Vector2.new(-0.22 * way, -0.42) * size,
		at + Vector2.new(0.24 * way, 0) * size,
		at + Vector2.new(-0.22 * way, 0.42) * size,
	}, math.max(math.round(size * 0.2), 3), color, parent)
end

-- ── the face a board stands on ──────────────────────────────────────────────

--[[ A plate of sheet metal from `x`, `y`, `w` by `h`, with a screw in each corner, on
     the sheet: what the boards' instruments are let into. ]]
function BoardSigns.metal(sheet: any, name: string, x: number, y: number, w: number, h: number): Frame
	local plate = sheet:box(name, x, y, w, h, COLOR.PanelRaised, SHAPE.Tile)
	sheet:edge(plate, SHAPE.Tile)
	local inset, across = sheet:px(13), sheet:even(9)
	for _, sx in { inset, w - inset } do
		for _, sy in { inset, h - inset } do
			sheet:disc("Screw", sx, sy, across, BoardPieces.MetalDark, plate)
			sheet:box(
				"Slot",
				sx - across // 2 + sheet:px(2),
				sy - sheet:px(1) // 2,
				across - sheet:px(2) * 2,
				sheet:px(1),
				BoardPieces.Hollow,
				nil,
				plate
			)
		end
	end
	return plate
end

export type Options = {
	challenge: any, -- the server's deal, its drawable half
	progress: any, -- how far somebody got on it, the board's own and kept while it is closed; `misses` always
	width: number, -- of the parent, in reference pixels
	height: number,
	touch: boolean,
	keyboard: boolean, -- a keyboard is what the player drives with: hints of its keys
	close: GuiButton?, -- the panel's CLOSE, up from the board
	accepting: () -> boolean, -- whether a press counts right now
}

export type Face = {
	sheet: any,
	-- What the line at the top says; tone: nil plain, "go" (now it is you), "good", "bad".
	say: (text: string, tone: string?) -> (),
	-- The steps of the board, one by one: "won", "now" or "open".
	step: (index: number, look: string) -> (),
	shake: () -> (),
	move: (dt: number) -> (),
	top: number, -- where the board itself starts, under the line
}

--[[ The sheet of a board with its bed, its line, and `steps` places for how far along it
     is on the right of that. One step needs none. ]]
function BoardSigns.face(parent: Instance, options: Options, steps: number): Face
	local sheet = BoardPieces.sheet(parent, options.width, options.height)
	sheet:bed()
	local high = sheet:px(BoardSigns.Line)
	local middle = high // 2

	local across, apart = sheet:even(22), sheet:px(6)
	local pips = {}
	if steps > 1 then
		for index = 1, steps do
			local x = sheet.width - sheet:px(8) - across // 2 - (steps - index) * (across + apart)
			local disc = sheet:disc("Step", x, middle, across, BoardPieces.Hollow)
			local line = sheet:edge(disc)
			local dot = sheet:disc("Dot", across // 2, across // 2, sheet:even(8), COLOR.AccentBright, disc)
			local mark = Widgets.frame(disc, "Check", COLOR.Panel, 1)
			mark.Size = UDim2.fromScale(1, 1)
			BoardSigns.check(sheet, across // 2, across // 2, across * 0.62, BoardPieces.Hollow, mark)
			pips[index] = { disc = disc, line = line, dot = dot, mark = mark }
		end
	end

	local label = sheet:label(sheet.frame, "Say", FONT.Heading, SAY, COLOR.TextPrimary)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromOffset(sheet.width // 2, middle)
	label.Size = UDim2.fromOffset(sheet.width, high)
	local jump = Instance.new("UIScale")
	jump.Parent = label
	local jumped, shaken = math.huge, math.huge

	local TONES = {
		go = COLOR.AccentBright,
		good = BoardSigns.Good,
		bad = BoardSigns.Bad,
	}
	return {
		sheet = sheet,
		top = high + sheet:px(BoardPieces.Gap),
		say = function(text: string, tone: string?)
			if label.Text ~= text then
				jumped = 0
			end
			label.Text = text
			label.TextColor3 = TONES[tone or ""] or COLOR.TextPrimary
		end,
		step = function(index: number, look: string)
			local pip = pips[index]
			if pip then
				pip.disc.BackgroundColor3 = if look == "won" then BoardSigns.Good else BoardPieces.Hollow
				pip.line.Color = if look == "won"
					then BoardSigns.Good
					elseif look == "now" then COLOR.AccentBright
					else COLOR.Border
				pip.dot.Visible = look == "now"
				pip.mark.Visible = look == "won"
			end
		end,
		shake = function()
			shaken = if UiMotion.shakeAllowed() then 0 else math.huge
		end,
		move = function(dt: number)
			if jumped < JUMP_TIME then
				jumped += dt
				local left = 1 - UiMotion.alpha(jumped, JUMP_TIME)
				jump.Scale = if UiMotion.isReduced() then 1 else 1 + 0.16 * left * left
			end
			if shaken < SHAKE_TIME then
				shaken += dt
				local left = 1 - UiMotion.alpha(shaken, SHAKE_TIME)
				local off = math.sin(shaken * 60) * SHAKE_FAR * left
				sheet.frame.Position = UDim2.fromOffset(math.round(off), 0)
			end
		end,
	}
end

-- ── the hand ────────────────────────────────────────────────────────────────

export type Hand = { show: (x: number?, y: number?, down: boolean?, on: GuiObject?) -> () }

--[[ A hand that points up with one finger, to show once what is pressed or turned: its
     fingertip is put at a place, `down` while it presses, or nowhere at all. It lies
     over everything and takes no press: `on` is the button it shows, and it hangs in that,
     because a finger is given to what lies on top unless that is inside the button. ]]
function BoardSigns.hand(sheet: any): Hand
	local holder = Widgets.frame(sheet.frame, "Hand", COLOR.Panel, 1)
	holder.Size = UDim2.fromOffset(0, 0)
	holder.ZIndex = 30
	holder.Visible = false
	local function part(
		x: number,
		y: number,
		w: number,
		h: number,
		round: number?,
		color: Color3,
		grow: number
	)
		return sheet:box(
			"Part",
			sheet:px(x + 40) - sheet:px(40) - grow,
			sheet:px(y + 40) - sheet:px(40) - grow,
			sheet:px(w) + grow * 2,
			sheet:px(h) + grow * 2,
			color,
			round,
			holder
		)
	end
	local press = sheet:disc("Press", 0, 0, sheet:even(44), COLOR.AccentBright, holder)
	press.BackgroundTransparency = 0.45
	--[[ The dark edge first and all of it, so that no part's edge lies over another's
	     skin: the finger, the other three folded in, the thumb, the back of the hand. ]]
	for _, edge in { sheet:px(2), 0 } do
		local skin = if edge > 0 then COLOR.Background else BoardSigns.Hot
		part(-6, -4, 13, 40, nil, skin, edge)
		part(7, 18, 11, 20, nil, skin, edge)
		part(17, 20, 11, 20, nil, skin, edge)
		part(26, 23, 10, 18, nil, skin, edge)
		part(-18, 24, 14, 24, nil, skin, edge)
		part(-8, 28, 44, 28, 12, skin, edge)
	end
	-- Between the folded fingers.
	for _, x in { 7, 17, 26 } do
		part(x, 24, 1, 12, nil, COLOR.Border, 0)
	end
	return {
		show = function(x: number?, y: number?, down: boolean?, on: GuiObject?)
			holder.Visible = x ~= nil
			if x and y then
				-- What it is given counts from the board's corner, so what it hangs in is taken off again.
				local at: any = on
				holder.Parent = on or sheet.frame
				while at and at ~= sheet.frame do
					x -= at.Position.X.Offset
					y -= at.Position.Y.Offset
					at = at.Parent
				end
				holder.Position = UDim2.fromOffset(math.round(x), math.round(y))
				press.Visible = down == true
			end
		end,
	}
end

-- A small sign of the key that does the same as a button, in its corner: on a keyboard alone.
function BoardSigns.keyCap(sheet: any, parent: GuiObject, word: string): Frame
	local wide, high = sheet:px(if #word > 1 then 18 + #word * 7 else 22), sheet:px(20)
	local inset = sheet:px(SHAPE.Row)
	local cap = sheet:box("Cap", inset, inset, wide, high, BoardPieces.Hollow, SHAPE.Piece, parent)
	sheet:edge(cap, SHAPE.Piece)
	sheet:label(cap, "Key", FONT.Numeric, TEXT.Tiny, COLOR.TextDim).Text = word
	return cap
end

return BoardSigns
