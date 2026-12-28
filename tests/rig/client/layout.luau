--[[
	layout — where every piece of a screen stands, as Roblox puts it.

		local layout = loadchunk(readfile(".../layout.luau"))()(bind, text)
		layout.screen(gui, x, y, w, h)     -- lays out one ScreenGui whose corner and size are known
		layout.of[object]                  -- its box, see Box below
		layout.touch(object)               -- something about it changed: it is laid out again next time

	Pure apart from what it reads through `bind`:
		bind.get(object, name)   a property's value
		bind.children(object)    its children in the order they came
		bind.class(object)       its ClassName
		bind.is(object, class)   IsA
		bind.pair(x, y)          a Vector2
		bind.setCanvas(object, at)   the engine's own write of CanvasPosition
		bind.missing(what)       something this file does not lay out

	Numbers are real points in Roblox's own coordinates: (0, 0) is under the top bar, inside the notch.

	THE RULES, as far as this game leans on them
	- A UIScale scales the object it is in: the object's own size and everything inside it. Offsets, TextSize,
	  corner radii, strokes and paddings inside are multiplied by every UIScale above; a scale component is not,
	  because the parent's size already is.
	- A piece is hung from its AnchorPoint after it was scaled.
	- UITextSizeConstraint and UISizeConstraint count real points, not the points of a scaled layer (seen on a
	  phone with this game's own menu, see refreshPlayLine in MainMenuController). SCALE_LIMITS turns that round.
	- CanvasPosition and the canvas' size are real points too.
	- Only what changed is laid out again; a box whose surroundings and insides are as they were is kept.
]]

return function(bind, text)
	local get, childrenOf, classOf, is = bind.get, bind.children, bind.class, bind.is

	--[[ Box: x, y, w, h; scale (every UIScale down to and with its own); text (what text.set answered, for
	     labels), inner (what the padding leaves), canvas { w, h } and window for a ScrollingFrame, content { w, h }
	     for one with a list. ]]
	local layout = { of = setmetatable({}, { __mode = "k" }), SCALE_LIMITS = false }
	local boxes = layout.of

	-- What changed since it was laid out, and everything above it.
	local stale = setmetatable({}, { __mode = "k" })
	--[[ `only` = "place" for a change that moves it and changes nothing in it (Position, AnchorPoint): then its
	     box is shifted and not worked out again. ]]
	function layout.touch(object, only: string?)
		if only ~= "place" then
			stale[object] = true
		end
		local at = get(object, "Parent")
		while at and not stale[at] do
			stale[at] = true
			at = get(at, "Parent")
		end
	end

	local LABELS = { TextLabel = true, TextButton = true, TextBox = true }
	layout.LABELS = LABELS

	-- ── what hangs in an object besides boxes ───────────────────────────────

	-- The first of each kind counts, as in Roblox.
	local function helpers(object)
		local found = {}
		for _, child in childrenOf(object) do
			local class = classOf(child)
			if string.sub(class, 1, 2) == "UI" and not found[class] then
				found[class] = child
				if class == "UITableLayout" or class == "UIPageLayout" or class == "UIFlexItem" then
					bind.missing("layout by " .. class)
				end
			end
		end
		return found
	end
	layout.helpers = helpers

	-- The face a label is written in, from Font or FontFace, whichever was set (the core keeps the two together).
	function layout.faceOf(object)
		local face = get(object, "FontFace")
		local family = string.match(face.Family, "([^/]+)%.json$") or face.Family
		return text.face(family, face.Weight.Value, face.Style.Value ~= 0, get(object, "Text") == "")
	end

	--[[ A label's words set in its box. `room` is the width and height they have; `free` leaves the height out
	     (AutomaticSize asks how high they get). ]]
	local function setText(object, own, scale: number, room: number, height: number)
		local size = get(object, "TextSize") * scale
		local limit = own.UITextSizeConstraint
		local least, most = 1, 100
		local times = if layout.SCALE_LIMITS then scale else 1
		if limit then
			least, most = get(limit, "MinTextSize") * times, get(limit, "MaxTextSize") * times
		end
		local scaled = get(object, "TextScaled")
		if limit and not scaled then
			size = math.clamp(size, least, math.max(least, most))
		end
		local words = get(object, "Text")
		if classOf(object) == "TextBox" and words == "" then
			words = get(object, "PlaceholderText")
		end
		return text.set({
			text = words,
			face = layout.faceOf(object),
			size = size,
			base = get(object, "TextSize"),
			rich = get(object, "RichText"),
			width = room,
			height = height,
			wrapped = get(object, "TextWrapped"),
			scaled = scaled,
			least = least,
			most = most,
			truncate = get(object, "TextTruncate").Value ~= 0,
			lineHeight = get(object, "LineHeight"),
		})
	end

	local function padding(own, w: number, h: number, scale: number): (number, number, number, number)
		local pad = own.UIPadding
		if not pad then
			return 0, 0, 0, 0
		end
		local left, right = get(pad, "PaddingLeft"), get(pad, "PaddingRight")
		local top, bottom = get(pad, "PaddingTop"), get(pad, "PaddingBottom")
		return left.Scale * w + left.Offset * scale,
			top.Scale * h + top.Offset * scale,
			right.Scale * w + right.Offset * scale,
			bottom.Scale * h + bottom.Offset * scale
	end

	-- Moves a box and everything in it.
	local function shift(object, dx: number, dy: number)
		local box = boxes[object]
		if box then
			box.x += dx
			box.y += dy
			if box.inX then
				box.inX += dx
				box.inY += dy
			end
			layout.moved(object, box)
		end
		for _, child in childrenOf(object) do
			if boxes[child] or classOf(child) == "Folder" then
				if boxes[child] == nil or boxes[child].x then
					shift(child, dx, dy)
				end
			end
		end
	end

	local place

	-- ── a UIListLayout ──────────────────────────────────────────────────────

	local ALIGN = { Left = 0, Top = 0, Center = 0.5, Right = 1, Bottom = 1 }

	local function sorted(list, kids)
		local byName = get(list, "SortOrder").Name == "Name"
		local rows = {}
		for index, child in kids do
			table.insert(
				rows,
				{ child, if byName then get(child, "Name") else get(child, "LayoutOrder"), index }
			)
		end
		table.sort(rows, function(a, b)
			if a[2] ~= b[2] then
				return a[2] < b[2]
			end
			return a[3] < b[3]
		end)
		return rows
	end
	layout.sorted = sorted

	-- Returns how much room its row or column takes.
	local function arrange(
		list,
		kids,
		x: number,
		y: number,
		w: number,
		h: number,
		scale: number
	): (number, number)
		local across = get(list, "FillDirection").Name == "Horizontal"
		local gap = get(list, "Padding")
		gap = gap.Scale * (if across then w else h) + gap.Offset * scale
		local wraps = get(list, "Wraps")
		local alongAt = ALIGN[get(list, if across then "HorizontalAlignment" else "VerticalAlignment").Name]
		local otherAt = ALIGN[get(list, if across then "VerticalAlignment" else "HorizontalAlignment").Name]
		local room = if across then w else h

		-- How large each is, then the rows they stand in.
		local lines, line = {}, nil
		for _, row in sorted(list, kids) do
			local box = place(row[1], x, y, w, h, scale, nil, nil, true)
			local long, thick = if across then box.w else box.h, if across then box.h else box.w
			if not line or (wraps and #line > 0 and line.long + gap + long > room + 0.01) then
				line = { long = 0, thick = 0 }
				table.insert(lines, line)
			end
			line.long += (if #line > 0 then gap else 0) + long
			line.thick = math.max(line.thick, thick)
			table.insert(line, { row[1], long, thick })
		end
		local longest, total = 0, 0
		for index, each in lines do
			longest = math.max(longest, each.long)
			total += each.thick + (if index > 1 then gap else 0)
		end
		local down = ((if across then h else w) - total) * otherAt
		for _, each in lines do
			local at = (room - each.long) * alongAt
			for i = 1, #each do
				local item = each[i]
				local off = down + (each.thick - item[3]) * otherAt
				if across then
					place(item[1], x, y, w, h, scale, x + at, y + off)
				else
					place(item[1], x, y, w, h, scale, x + off, y + at)
				end
				at += item[2] + gap
			end
			down += each.thick + gap
		end
		if across then
			return longest, total
		end
		return total, longest
	end

	-- ── a UIGridLayout ──────────────────────────────────────────────────────

	--[[ Cells of one size, whatever the pieces say of theirs, in rows (or columns) as long as there is room. ]]
	local function grid(
		list,
		kids,
		x: number,
		y: number,
		w: number,
		h: number,
		scale: number
	): (number, number)
		local across = get(list, "FillDirection").Name == "Horizontal"
		local cell, gap = get(list, "CellSize"), get(list, "CellPadding")
		local cw, ch = cell.X.Scale * w + cell.X.Offset * scale, cell.Y.Scale * h + cell.Y.Offset * scale
		local gx, gy = gap.X.Scale * w + gap.X.Offset * scale, gap.Y.Scale * h + gap.Y.Offset * scale
		local rows = sorted(list, kids)
		local count = #rows
		if count == 0 then
			return 0, 0
		end
		local fits = if across
			then math.floor((w + gx + 0.01) / math.max(cw + gx, 0.01))
			else math.floor((h + gy + 0.01) / math.max(ch + gy, 0.01))
		local most = get(list, "FillDirectionMaxCells")
		if most > 0 then
			fits = math.min(fits, most)
		end
		fits = math.max(fits, 1)
		local long, thick = math.min(count, fits), math.ceil(count / fits)
		local columns, lines = if across then long else thick, if across then thick else long
		local wide, high = columns * cw + (columns - 1) * gx, lines * ch + (lines - 1) * gy
		local left = x + (w - wide) * ALIGN[get(list, "HorizontalAlignment").Name]
		local top = y + (h - high) * ALIGN[get(list, "VerticalAlignment").Name]
		local corner = get(list, "StartCorner").Name
		for index, row in rows do
			local i, j = (index - 1) % fits, math.floor((index - 1) / fits)
			local column, line = if across then i else j, if across then j else i
			if string.find(corner, "Right", 1, true) then
				column = columns - 1 - column
			end
			if string.find(corner, "Bottom", 1, true) then
				line = lines - 1 - line
			end
			place(row[1], x, y, w, h, scale, left + column * (cw + gx), top + line * (ch + gy), nil, cw, ch)
		end
		return wide, high
	end

	-- ── what is inside an object ────────────────────────────────────────────

	--[[ Lays the children out in the room given and returns how far right and down they reach, measured from the
	     room's corner. What is not visible keeps its box and takes no room. ]]
	local function fill(
		object,
		own,
		x: number,
		y: number,
		w: number,
		h: number,
		scale: number
	): (number, number)
		local list = own.UIListLayout or own.UIGridLayout
		local kids, hidden = {}, {}
		for _, child in childrenOf(object) do
			if is(child, "GuiObject") then
				if list and not get(child, "Visible") then
					table.insert(hidden, child)
				else
					table.insert(kids, child)
				end
			elseif classOf(child) == "Folder" or classOf(child) == "Configuration" then
				-- A folder is nothing on a screen: what is in it stands in the folder's parent.
				for _, inner in childrenOf(child) do
					if is(inner, "GuiObject") then
						table.insert(kids, inner)
					end
				end
			end
		end
		for _, child in hidden do
			place(child, x, y, w, h, scale, nil, nil)
		end
		if list then
			local wide, high = (if own.UIListLayout then arrange else grid)(list, kids, x, y, w, h, scale)
			boxes[list] = { w = wide, h = high }
			return wide, high
		end
		local right, down = 0, 0
		for _, child in kids do
			local box = place(child, x, y, w, h, scale, nil, nil)
			if get(child, "Visible") then
				right, down = math.max(right, box.x + box.w - x), math.max(down, box.y + box.h - y)
			end
		end
		return right, down
	end

	-- ── one object ──────────────────────────────────────────────────────────

	--[[ `px..ph` is the room of the parent, `scale` every UIScale above. `atX, atY` is where a list puts it; without
	     them it hangs by its own Position. `still`: only its size is asked for, it may stay where it is. ]]
	function place(
		object,
		px: number,
		py: number,
		pw: number,
		ph: number,
		scale: number,
		atX: number?,
		atY: number?,
		still: boolean?,
		cellW: number?,
		cellH: number?
	)
		local box = boxes[object]
		if
			box
			and not stale[object]
			and box.pw == pw
			and box.ph == ph
			and box.above == scale
			and box.cellW == cellW
			and box.cellH == cellH
		then
			-- The same room and nothing new in it: at most it stands somewhere else.
			if still then
				return box
			end
			local x, y = atX, atY
			if not x then
				local position, anchor = get(object, "Position"), get(object, "AnchorPoint")
				x = px + position.X.Scale * pw + position.X.Offset * scale - anchor.X * box.w
				y = py + position.Y.Scale * ph + position.Y.Offset * scale - anchor.Y * box.h
			end
			local dx, dy = x - box.x, y - box.y
			if math.abs(dx) > 1e-6 or math.abs(dy) > 1e-6 then
				shift(object, dx, dy)
			end
			return box
		end

		local own = helpers(object)
		local size, position, anchor =
			get(object, "Size"), get(object, "Position"), get(object, "AnchorPoint")
		local sizeX, sizeY = size.X, size.Y
		local by = get(object, "SizeConstraint").Name
		local forW = if by == "RelativeYY" then ph else pw
		local forH = if by == "RelativeXX" then pw else ph
		local w = sizeX.Scale * forW + sizeX.Offset * scale
		local h = sizeY.Scale * forH + sizeY.Offset * scale
		if cellW then
			-- In a grid the cell says how large it is, and its own Size nothing.
			w, h = cellW, cellH :: number
		end
		w, h = math.max(w, 0), math.max(h, 0)

		local function limits(times: number)
			local ratio = own.UIAspectRatioConstraint
			if ratio then
				local wanted = get(ratio, "AspectRatio")
				local across = get(ratio, "DominantAxis").Name == "Width"
				if get(ratio, "AspectType").Name == "FitWithinMaxSize" then
					if across then
						h = w / wanted
					else
						w = h * wanted
					end
					-- Within what Size says: never larger than that on either side.
					local mostW = math.max(sizeX.Scale * forW + sizeX.Offset * scale, 0) * times
					local mostH = math.max(sizeY.Scale * forH + sizeY.Offset * scale, 0) * times
					if w > mostW + 1e-6 then
						w, h = mostW, mostW / wanted
					end
					if h > mostH + 1e-6 then
						w, h = mostH * wanted, mostH
					end
				elseif across then
					w, h = pw * sizeX.Scale + sizeX.Offset * scale, 0
					h = w / wanted
				else
					h = ph * sizeY.Scale + sizeY.Offset * scale
					w = h * wanted
				end
			end
			local bounds = own.UISizeConstraint
			if bounds then
				local least, most = get(bounds, "MinSize"), get(bounds, "MaxSize")
				local k = if layout.SCALE_LIMITS then scale else 1
				w = math.max(math.min(w, most.X * k), least.X * k)
				h = math.max(math.min(h, most.Y * k), least.Y * k)
			end
		end
		limits(1)
		local mine = if own.UIScale then get(own.UIScale, "Scale") else 1
		local all = scale * mine
		w, h = w * mine, h * mine

		local class = classOf(object)
		local auto = get(object, "AutomaticSize").Name
		local label = LABELS[class]
		local set = nil

		box = box or {}
		box.pw, box.ph, box.above, box.cellW, box.cellH = pw, ph, scale, cellW, cellH
		box.scale = all

		local function corner()
			if atX then
				return atX, atY
			end
			local x, y = position.X, position.Y
			return px + x.Scale * pw + x.Offset * scale - anchor.X * w,
				py + y.Scale * ph + y.Offset * scale - anchor.Y * h
		end

		--[[ Grows round what is in it. Its Size is the least it gets. Twice for a label that wraps: first how wide,
		     then how high at that width. ]]
		if auto ~= "None" then
			local wide, high = auto == "X" or auto == "XY", auto == "Y" or auto == "XY"
			local left, top, right, bottom = padding(own, w, h, all)
			local needW, needH = 0, 0
			if label then
				local room = if wide
					then (if own.UISizeConstraint then get(own.UISizeConstraint, "MaxSize").X else math.huge)
					else w - left - right
				set = setText(object, own, all, room, math.huge)
				needW, needH = math.ceil(set.width), set.height
			end
			local x, y = corner()
			local reachW, reachH =
				fill(object, own, x + left, y + top, w - left - right, h - top - bottom, all)
			if wide then
				w = math.max(w, math.max(needW, reachW) + left + right)
			end
			if high then
				h = math.max(h, math.max(needH, reachH) + top + bottom)
			end
			local bounds = own.UISizeConstraint
			if bounds then
				local least, most = get(bounds, "MinSize"), get(bounds, "MaxSize")
				w = math.max(math.min(w, most.X), least.X)
				h = math.max(math.min(h, most.Y), least.Y)
			end
		end

		local x, y = corner()
		box.x, box.y, box.w, box.h = x, y, w, h
		local left, top, right, bottom = padding(own, w, h, all)

		if class == "ScrollingFrame" then
			local canvas = get(object, "CanvasSize")
			local canW = math.max(canvas.X.Scale * w + canvas.X.Offset * all, w)
			local canH = math.max(canvas.Y.Scale * h + canvas.Y.Offset * all, h)
			local grows = get(object, "AutomaticCanvasSize").Name
			local at = get(object, "CanvasPosition")
			local function pour()
				return fill(
					object,
					own,
					x + left - at.X,
					y + top - at.Y,
					canW - left - right,
					canH - top - bottom,
					all
				)
			end
			local reachW, reachH = pour()
			if grows ~= "None" then
				local newW = if grows ~= "Y" then math.max(canW, reachW + left + right) else canW
				local newH = if grows ~= "X" then math.max(canH, reachH + top + bottom) else canH
				if newW ~= canW or newH ~= canH then
					-- The boxes in it keep the size they have for the window; only what hangs from its far end moves.
					canW, canH = newW, newH
				end
			end
			-- Roblox keeps the canvas in its window.
			local most = bind.pair(math.max(canW - w, 0), math.max(canH - h, 0))
			local held = bind.pair(math.clamp(at.X, 0, most.X), math.clamp(at.Y, 0, most.Y))
			if held ~= at then
				at = held
				bind.setCanvas(object, held)
				pour()
			end
			box.canvas, box.window = bind.pair(canW, canH), bind.pair(w, h)
		else
			fill(object, own, x + left, y + top, w - left - right, h - top - bottom, all)
		end

		box.text = nil
		if label then
			box.inX, box.inY = x + left, y + top
			box.inW, box.inH = math.max(w - left - right, 0), math.max(h - top - bottom, 0)
			box.text = setText(object, own, all, box.inW, box.inH)
		end
		box.own = own
		boxes[object] = box
		stale[object] = nil
		layout.moved(object, box)
		return box
	end

	layout.place = place

	-- Called with every box that was worked out again. The driver writes AbsoluteSize and its friends there.
	layout.moved = function(_object, _box) end

	--[[ A ScreenGui (or a SurfaceGui's canvas) with its corner and size. Returns whether anything was done. ]]
	function layout.screen(gui, x: number, y: number, w: number, h: number): boolean
		local box = boxes[gui]
		if box and not stale[gui] and box.x == x and box.y == y and box.w == w and box.h == h then
			return false
		end
		box = box or {}
		box.x, box.y, box.w, box.h, box.scale = x, y, w, h, 1
		local own = helpers(gui)
		if own.UIScale then
			box.scale = get(own.UIScale, "Scale")
		end
		box.own = own
		boxes[gui] = box
		local left, top, right, bottom = padding(own, w, h, box.scale)
		fill(gui, own, x + left, y + top, w - left - right, h - top - bottom, box.scale)
		stale[gui] = nil
		layout.moved(gui, box)
		return true
	end

	-- ── what lies over what ─────────────────────────────────────────────────

	local function meet(a, b)
		if not a then
			return b
		end
		local x1, y1 = math.max(a[1], b[1]), math.max(a[2], b[2])
		local x2, y2 = math.min(a[1] + a[3], b[1] + b[3]), math.min(a[2] + a[4], b[2] + b[4])
		return { x1, y1, math.max(x2 - x1, 0), math.max(y2 - y1, 0) }
	end
	layout.meet = meet

	local function mul(m, n)
		-- Column vectors: first n, then m.
		return {
			m[1] * n[1] + m[3] * n[2],
			m[2] * n[1] + m[4] * n[2],
			m[1] * n[3] + m[3] * n[4],
			m[2] * n[3] + m[4] * n[4],
			m[1] * n[5] + m[3] * n[6] + m[5],
			m[2] * n[5] + m[4] * n[6] + m[6],
		}
	end

	local function about(degrees: number, cx: number, cy: number)
		local c, s = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
		return { c, s, -s, c, cx - c * cx + s * cy, cy - s * cx - c * cy }
	end

	--[[ Everything of a screen that is there to be seen or pressed, the lowest first:
	     { object, box, clip = { x, y, w, h } or nil, turn = matrix or nil, group = the CanvasGroup it is drawn in, z }.

	     With ZIndexBehavior.Sibling a piece lies over its parent and among its siblings by ZIndex, then by age.
	     With Global all of the screen is one pile by ZIndex, then in the order of the tree. ClipsDescendants does
	     nothing for what is turned, nor under it. ]]
	function layout.pile(gui, clip)
		local out = {}
		local global = get(gui, "ZIndexBehavior").Name == "Global"
		local count = 0

		local function visit(object, into, cut, turn, group, depth)
			if not get(object, "Visible") then
				return
			end
			local box = boxes[object]
			if not box then
				return
			end
			local angle = get(object, "Rotation")
			if angle ~= 0 then
				local own = about(angle, box.x + box.w / 2, box.y + box.h / 2)
				turn = if turn then mul(turn, own) else own
			end
			count += 1
			local item = {
				object = object,
				box = box,
				clip = cut,
				turn = turn,
				group = group,
				z = get(object, "ZIndex"),
				order = count,
				depth = depth,
			}
			table.insert(into, item)
			local class = classOf(object)
			local inside = cut
			if
				not turn
				and (class == "ScrollingFrame" or class == "CanvasGroup" or get(object, "ClipsDescendants"))
			then
				inside = meet(cut, { box.x, box.y, box.w, box.h })
			end
			local target = into
			local inner = group
			if class == "CanvasGroup" then
				item.children = {}
				target, inner = item.children, item
			end
			local kids = {}
			for _, child in childrenOf(object) do
				if is(child, "GuiObject") then
					table.insert(kids, { child, get(child, "ZIndex"), #kids })
				elseif classOf(child) == "Folder" then
					for _, deeper in childrenOf(child) do
						if is(deeper, "GuiObject") then
							table.insert(kids, { deeper, get(deeper, "ZIndex"), #kids })
						end
					end
				end
			end
			if not global then
				table.sort(kids, function(a, b)
					if a[2] ~= b[2] then
						return a[2] < b[2]
					end
					return a[3] < b[3]
				end)
			end
			for _, kid in kids do
				visit(kid[1], target, inside, turn, inner, depth + 1)
			end
			if global and target ~= into then
				table.sort(target, function(a, b)
					if a.z ~= b.z then
						return a.z < b.z
					end
					return a.order < b.order
				end)
			end
		end

		local kids = {}
		for _, child in childrenOf(gui) do
			if is(child, "GuiObject") then
				table.insert(kids, { child, get(child, "ZIndex"), #kids })
			end
		end
		if not global then
			table.sort(kids, function(a, b)
				if a[2] ~= b[2] then
					return a[2] < b[2]
				end
				return a[3] < b[3]
			end)
		end
		for _, kid in kids do
			visit(kid[1], out, clip, nil, nil, 1)
		end
		if global then
			table.sort(out, function(a, b)
				if a.z ~= b.z then
					return a.z < b.z
				end
				return a.order < b.order
			end)
		end
		return out
	end

	-- Whether a point is on a piece as it is drawn: turned back, inside its box and inside what clips it.
	function layout.over(item, x: number, y: number): boolean
		local cut = item.clip
		if cut and (x < cut[1] or y < cut[2] or x >= cut[1] + cut[3] or y >= cut[2] + cut[4]) then
			return false
		end
		local turn = item.turn
		if turn then
			local det = turn[1] * turn[4] - turn[2] * turn[3]
			local dx, dy = x - turn[5], y - turn[6]
			x, y = (turn[4] * dx - turn[3] * dy) / det, (turn[1] * dy - turn[2] * dx) / det
		end
		local box = item.box
		return x >= box.x and y >= box.y and x < box.x + box.w and y < box.y + box.h
	end

	return layout
end
