--!strict
--[[
	VoteBoardLayout — where the map vote's case files go, as arithmetic.

	Pure: no instances, no services beyond the config, no state. MapVoteController
	asks fit() for a board every time the vote's screen changes size, the scheme
	changes, or a vote opens, and draws exactly what it says.

	scripts/vote_board.py is a line-for-line Python copy of cardIn and fit, run by
	check.sh over a sweep of screens, map counts, schemes and top-bar insets. Change
	one and change the other in the same commit: the statements marked PINNED are
	read out of this file by vote_board.py, so a change here that the Python does
	not copy fails the check.

	Everything is in reference px. The vote's usable rect is its ScreenGui's
	AbsoluteSize over the scale factor (SafeArea.usable). FL_MapVote ignores the
	GUI inset, which puts it in the device-safe area, so on a notched phone that
	rect already stops at the notch and the home bar.

	── THE RULE ───────────────────────────────────────────────────────────────
	Nothing goes above `top`, max(TopMin, the top-bar inset + TopClear): the
	LobbyClock strip and Roblox's own buttons live there. Two shells are tried:
	TOP (a header band above the cards, a footer under them) and SIDE (a column
	on the left). For each, grids of 1, 2 and 3 rows; three maps or fewer are
	always one row, and no grid may leave a row empty. The cell is shrunk by
	GrowRoom of its own size round the block, which is the room VoteWinner's
	1.06 winner and its spring's overshoot need. The card in a cell is the
	largest whose photo stays between AspectMin and AspectMax (cardIn), and the
	arrangement with the largest photo wins; one whose card is under
	CardMinShort on a side only wins when nothing else fits.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local BOARD = UITheme.VoteBoard

local SHELLS = table.freeze({ "TOP", "SIDE" })

export type Rect = { x: number, y: number, w: number, h: number }

export type CardMetrics = {
	w: number,
	h: number,
	border: number,
	strip: number,
	photoW: number,
	photoH: number,
}

export type Board = {
	shell: string,
	compact: boolean,
	touch: boolean,
	rows: number,
	cols: number,
	top: number,
	card: CardMetrics,
	cards: { Rect },
	header: Rect,
	footer: Rect?,
	kicker: Rect?,
	title: Rect,
	seconds: Rect,
	fuse: Rect,
	decided: Rect,
	turnout: Rect,
	dossier: Rect?,
	hint: Rect?,
	menu: Rect,
	hide: Rect,
}

local VoteBoardLayout = {}

local function rect(x: number, y: number, w: number, h: number): Rect
	return { x = x, y = y, w = w, h = h }
end

local function borderFor(w: number): number
	return math.clamp(BOARD.BorderFrac * w, BOARD.BorderMin, BOARD.BorderMax)
end

local function stripFor(h: number, compact: boolean): number
	local low = if compact then BOARD.StripMinCompact else BOARD.StripMin
	return math.clamp(BOARD.StripFrac * h, low, BOARD.StripMax)
end

--[[ The largest card a cellW x cellH cell holds whose photo stays between the
     aspect limits: the whole cell when it can, otherwise narrower (the photo
     would be too wide) or shorter (too tall). nil when no photo fits at all. ]]
function VoteBoardLayout.cardIn(cellW: number, cellH: number, compact: boolean): CardMetrics?
	local aspectMin = if compact then BOARD.AspectMinCompact else BOARD.AspectMin
	local aspectMax = BOARD.AspectMax
	local low = if compact then BOARD.StripMinCompact else BOARD.StripMin
	local w, h = cellW, cellH
	local b, s = borderFor(w), stripFor(h, compact)
	local photoW, photoH = w - 2 * b, h - b - s
	if photoW <= 0 or photoH <= 0 then
		return nil
	end
	if photoW / photoH > aspectMax then
		-- Too wide: narrow the card until the photo is aspectMax:1. PINNED
		photoW = aspectMax * photoH
		w = photoW + 2 * b
		for _ = 1, 4 do
			b = borderFor(w)
			w = photoW + 2 * b
		end
	elseif photoW / photoH < aspectMin then
		-- Too tall: shorten the card until the photo is aspectMin:1. PINNED
		photoH = photoW / aspectMin
		h = (photoH + b) / (1 - BOARD.StripFrac)
		s = BOARD.StripFrac * h
		if s < low then
			s = low
			h = photoH + b + s
		elseif s > BOARD.StripMax then
			s = BOARD.StripMax
			h = photoH + b + s
		end
	end
	b, s = borderFor(w), stripFor(h, compact)
	return { w = w, h = h, border = b, strip = s, photoW = w - 2 * b, photoH = h - b - s }
end

--[[ The header's (TOP) or the column's (SIDE) own rows, and the two buttons.
     Fixed offsets from BOARD, so vote_board.py can check every text and every
     target against the cards and against each other. ]]
local function placeChrome(
	board: Board,
	width: number,
	height: number,
	margin: number,
	gridLeft: number,
	gridRight: number
)
	local compact = board.compact
	local top = board.top
	local buttonHeight = if board.touch then BOARD.ButtonHeightTouch else BOARD.ButtonHeight
	if board.shell == "TOP" then
		local headerHeight = if compact then BOARD.HeaderTopCompact else BOARD.HeaderTop
		local footerHeight = if compact then BOARD.FooterTopCompact else BOARD.FooterTop
		local header = rect(margin, top, width - 2 * margin, headerHeight)
		local footer = rect(margin, height - margin - footerHeight, width - 2 * margin, footerHeight)
		board.header = header
		board.footer = footer
		if compact then
			local sw = BOARD.SecondsWidthCompact
			board.kicker = nil
			board.title = rect(
				header.x,
				header.y,
				header.w - sw - 8 - BOARD.DecidedWidthCompact - 8,
				BOARD.TitleRowCompact
			)
			board.seconds = rect(header.x + header.w - sw, header.y, sw, BOARD.TitleRowCompact)
			board.fuse = rect(header.x, header.y + 42, header.w, BOARD.FuseTrack)
			board.decided = rect(
				board.seconds.x - 8 - BOARD.DecidedWidthCompact,
				header.y + 6,
				BOARD.DecidedWidthCompact,
				BOARD.DecidedHeightCompact
			)
		else
			local sw = BOARD.SecondsWidth
			local side = BOARD.DecidedWidth + 8
			board.kicker = rect(header.x + side, header.y, header.w - 2 * side, BOARD.KickerRow)
			board.title = rect(header.x + side, header.y + 18, header.w - 2 * side, BOARD.TitleRow)
			local rowY = header.y + 18 + BOARD.TitleRow + 4
			board.seconds = rect(gridRight - sw, rowY, sw, BOARD.FuseRow - 2)
			board.fuse = rect(
				gridLeft,
				rowY + (BOARD.FuseRow - 2) / 2 - 2,
				gridRight - gridLeft - sw - 12,
				BOARD.FuseTrack
			)
			board.decided = rect(
				header.x,
				header.y + 18 + (BOARD.TitleRow - BOARD.DecidedHeight) / 2,
				BOARD.DecidedWidth,
				BOARD.DecidedHeight
			)
		end
		local menu = rect(footer.x, footer.y + footer.h - buttonHeight, BOARD.MenuButtonWidth, buttonHeight)
		local hide =
			rect(footer.x + footer.w - BOARD.HideButtonWidth, menu.y, BOARD.HideButtonWidth, buttonHeight)
		board.menu = menu
		board.hide = hide
		-- The centre line: turnout, then the dossier line, then the hint, in one label.
		board.turnout = rect(menu.x + menu.w + 16, menu.y, hide.x - 16 - (menu.x + menu.w + 16), buttonHeight)
		board.dossier = nil
		board.hint = nil
		return
	end

	local columnWidth = if compact then BOARD.ColumnCompact else BOARD.Column
	local pad = if compact then BOARD.ColumnPadCompact else BOARD.ColumnPad
	local column = rect(margin, top, columnWidth, height - margin - top)
	local inner = columnWidth - pad
	board.header = column
	board.footer = nil
	local y = column.y
	local sw, fuseRow, decidedW, decidedH, turnoutRow
	if compact then
		board.kicker = nil
		board.title = rect(column.x, y, inner, 2 * BOARD.TitleRowCompact)
		y = board.title.y + board.title.h + 6
		sw, fuseRow = BOARD.SecondsWidthCompact, BOARD.FuseRowCompact
		decidedW, decidedH, turnoutRow =
			BOARD.DecidedWidthCompact, BOARD.DecidedHeightCompact, BOARD.TurnoutRowCompact
	else
		board.kicker = rect(column.x, y, inner, BOARD.KickerRow)
		board.title = rect(column.x, y + 18, inner, 2 * BOARD.TitleRow)
		y = board.title.y + board.title.h + 10
		sw, fuseRow = BOARD.SecondsWidth, BOARD.FuseRowCompact
		decidedW, decidedH, turnoutRow = BOARD.DecidedWidth, BOARD.DecidedHeight, BOARD.TurnoutRow
	end
	board.seconds = rect(column.x + inner - sw, y, sw, fuseRow)
	board.fuse = rect(column.x, y + fuseRow / 2 - 2, inner - sw - 12, BOARD.FuseTrack)
	y += fuseRow + 4
	board.decided = rect(column.x, y, decidedW, decidedH)
	y += decidedH + BOARD.RowGap
	board.turnout = rect(column.x, y, inner, turnoutRow)
	y += turnoutRow + 12
	--[[ The two buttons share the column's foot, MAIN MENU on the left and HIDE
	     on the right, as they share the TOP shell's footer. HIDE used to sit
	     in the strip above `top`, which put it inside Roblox's top bar
	     wherever there is one. A phone's column is too narrow for both at
	     their own widths, so there they split it evenly. ]]
	local menuW, hideW = math.min(BOARD.MenuButtonWidth, inner), BOARD.HideButtonWidth
	if menuW + 8 + hideW > inner then
		menuW = (inner - 8) / 2
		hideW = menuW
	end
	local menu = rect(column.x, column.y + column.h - buttonHeight, menuW, buttonHeight)
	board.menu = menu
	board.hide = rect(column.x + inner - hideW, menu.y, hideW, buttonHeight)
	board.hint = rect(column.x, menu.y - BOARD.RowGap - BOARD.HintRow, inner, BOARD.HintRow)
	local slip = board.hint.y - 12 - y
	board.dossier = if slip >= BOARD.SlipMin then rect(column.x, y, inner, slip) else nil
end

--[[
	The board for `count` cards in a width x height usable rect (reference px).
	`topInset` is SafeArea.read().top, the bottom of Roblox's top bar; `touch`
	is whether the player is on the Touch scheme (taller buttons).
]]
function VoteBoardLayout.fit(
	width: number,
	height: number,
	count: number,
	topInset: number,
	touch: boolean
): Board
	local n = math.max(math.floor(count), 1)
	local compact = height < BOARD.CompactHeight
	local margin = if compact then BOARD.MarginCompact else BOARD.Margin
	local gap = if compact then BOARD.GapCompact else BOARD.Gap
	local top = math.max(BOARD.TopMin, topInset + BOARD.TopClear)
	local bottom = height - margin

	local best: any = nil
	for _, shell in SHELLS do
		local area: Rect
		if shell == "TOP" then
			local headerHeight = if compact then BOARD.HeaderTopCompact else BOARD.HeaderTop
			local footerHeight = if compact then BOARD.FooterTopCompact else BOARD.FooterTop
			area = rect(
				margin,
				top + headerHeight,
				width - 2 * margin,
				bottom - footerHeight - (top + headerHeight)
			)
		else
			local columnWidth = if compact then BOARD.ColumnCompact else BOARD.Column
			area = rect(margin + columnWidth + gap, top, width - 2 * margin - columnWidth - gap, bottom - top)
		end
		if area.w > 0 and area.h > 0 then
			for rows = 1, 3 do
				local cols = math.ceil(n / rows)
				local allowed = not (rows > 1 and n <= 3) and (rows - 1) * cols < n
				if allowed then
					local cellW = (area.w - (cols - 1) * gap) / (cols + BOARD.GrowRoom) -- PINNED
					local cellH = (area.h - (rows - 1) * gap) / (rows + BOARD.GrowRoom) -- PINNED
					local card = VoteBoardLayout.cardIn(cellW, cellH, compact)
					if card then
						local ok = math.min(card.w, card.h) >= BOARD.CardMinShort
						local score = card.photoW * card.photoH
						if
							best == nil
							or (ok and not best.ok)
							or (ok == best.ok and score > best.score + 1e-6)
						then
							best = {
								shell = shell,
								rows = rows,
								cols = cols,
								card = card,
								area = area,
								ok = ok,
								score = score,
							}
						end
					end
				end
			end
		end
	end

	-- A screen nothing fits on: one row of minimum cards, so the vote still draws.
	if best == nil then
		local side = BOARD.CardMinShort
		best = {
			shell = "TOP",
			rows = 1,
			cols = n,
			card = {
				w = side,
				h = side,
				border = BOARD.BorderMin,
				strip = 0,
				photoW = side - 2 * BOARD.BorderMin,
				photoH = side,
			},
			area = rect(margin, top, math.max(width - 2 * margin, side), math.max(bottom - top, side)),
			ok = false,
			score = 0,
		}
	end

	local card: CardMetrics = best.card
	local area: Rect = best.area
	local rows, cols = best.rows, best.cols
	local blockH = rows * card.h + (rows - 1) * gap
	local blockY = area.y + (area.h - blockH) / 2
	local cards: { Rect } = {}
	local gridLeft, gridRight = math.huge, -math.huge
	for index = 1, n do
		local row = (index - 1) // cols
		local col = (index - 1) % cols
		-- The last row may be short: it is centred, like the block.
		local inRow = if row == rows - 1 then n - row * cols else cols
		local rowW = inRow * card.w + (inRow - 1) * gap
		local rowX = area.x + (area.w - rowW) / 2
		local cell = rect(rowX + col * (card.w + gap), blockY + row * (card.h + gap), card.w, card.h)
		cards[index] = cell
		gridLeft = math.min(gridLeft, cell.x)
		gridRight = math.max(gridRight, cell.x + cell.w)
	end

	local board: Board = {
		shell = best.shell,
		compact = compact,
		touch = touch,
		rows = rows,
		cols = cols,
		top = top,
		card = card,
		cards = cards,
		header = area,
		footer = nil,
		kicker = nil,
		title = area,
		seconds = area,
		fuse = area,
		decided = area,
		turnout = area,
		dossier = nil,
		hint = nil,
		menu = area,
		hide = area,
	}
	placeChrome(board, width, height, margin, gridLeft, gridRight)
	return board
end

return VoteBoardLayout
