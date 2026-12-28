--[[
	dump — everything that is drawn, as a flat list for render.js.

		dump(ui) -> a table for jsonencode, see the head of render.js

	What Roblox draws and this does not: the 3D world (its colour is a plain backdrop), what is inside a
	ViewportFrame (a dashed box with its name), the darkening of a button under a pointer (AutoButtonColor),
	videos, and particles.
]]

return function(ui)
	local layout, text = ui.layout, ui.text
	local get = ui.bind.get

	local function rgb(color)
		return { math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255) }
	end

	local function gradientOf(own)
		local g = own.UIGradient
		if not g or not get(g, "Enabled") then
			return nil
		end
		local color, alpha = {}, {}
		for _, key in get(g, "Color").Keypoints do
			table.insert(color, { key.Time, rgb(key.Value) })
		end
		for _, key in get(g, "Transparency").Keypoints do
			table.insert(alpha, { key.Time, key.Value })
		end
		local offset = get(g, "Offset")
		return { color = color, alpha = alpha, rot = get(g, "Rotation"), off = { offset.X, offset.Y } }
	end

	local function strokeOf(stroke, scale: number)
		return {
			thickness = get(stroke, "Thickness") * scale,
			color = rgb(get(stroke, "Color")),
			transparency = get(stroke, "Transparency"),
			join = get(stroke, "LineJoinMode").Name,
			grad = gradientOf(layout.helpers(stroke)),
		}
	end

	-- The words of a label, line by line, each run in its own face and colour.
	local function wordsOf(object, box, own)
		local set = box.text
		if not set or #set.lines == 0 then
			return nil
		end
		local faint = get(object, "TextTransparency")
		local color = rgb(get(object, "TextColor3"))
		if object._c.name == "TextBox" and get(object, "Text") == "" then
			color = rgb(get(object, "PlaceholderColor3"))
		end
		local stroke, edge = nil, nil
		for _, child in object._k do
			if
				child._c.name == "UIStroke"
				and get(child, "Enabled")
				and get(child, "ApplyStrokeMode").Name == "Contextual"
			then
				stroke = strokeOf(child, box.scale)
				if stroke.transparency >= 1 or stroke.thickness <= 0 then
					stroke = nil
				end
			end
		end
		if get(object, "TextStrokeTransparency") < 1 then
			edge = {
				color = rgb(get(object, "TextStrokeColor3")),
				transparency = get(object, "TextStrokeTransparency"),
			}
		end
		if faint >= 1 and not stroke and not edge then
			return nil
		end

		local ax, ay = get(object, "TextXAlignment").Name, get(object, "TextYAlignment").Name
		local y = box.inY
			+ (box.inH - set.height) * (if ay == "Top" then 0 elseif ay == "Bottom" then 1 else 0.5)
		local limit = get(object, "MaxVisibleGraphemes")
		local face = layout.faceOf(object)
		local family, weight, slant = string.match(face, "^(.-):(%d+):(.+)$")
		local ratio = text.ratio(face)
		local lines = {}
		for _, line in set.lines do
			local x = box.inX
				+ (box.inW - line.width) * (if ax == "Left" then 0 elseif ax == "Right" then 1 else 0.5)
			local last = line.last
			if limit >= 0 then
				last = math.min(last, limit)
			end
			local runs = {}
			local styles, codes = set.of.styles, set.of.codes
			local i = line.first
			while i <= last do
				local style = styles and styles[i]
				local signs = {}
				while i <= last and (styles and styles[i]) == style do
					table.insert(signs, utf8.char(codes[i]))
					i += 1
				end
				local run = {
					text = table.concat(signs),
					family = family,
					weight = tonumber(weight),
					italic = slant == "italic",
					em = set.em,
					color = color,
					transparency = faint,
				}
				if style then
					if style.bold or style.italic or style.family or style.weight then
						local own_ = text.face(
							style.family or family,
							style.weight or (if style.bold then 700 else tonumber(weight)),
							style.italic or slant == "italic"
						)
						local f, w, s = string.match(own_, "^(.-):(%d+):(.+)$")
						run.family, run.weight, run.italic = f, tonumber(w), s == "italic"
						run.em = set.size / text.ratio(own_)
						if style.bold then
							run.weight = 700
						end
						run.italic = run.italic or style.italic == true
					end
					if style.size then
						run.em *= style.size / get(object, "TextSize")
					end
					run.color = style.color or color
					if style.transparency then
						run.transparency = 1 - (1 - faint) * (1 - style.transparency)
					end
					run.under, run.struck = style.under, style.struck
				end
				table.insert(runs, run)
			end
			if line.dots and last == line.last then
				table.insert(runs, {
					text = "…",
					family = family,
					weight = tonumber(weight),
					italic = slant == "italic",
					em = set.em,
					color = color,
					transparency = faint,
				})
			end
			if #runs > 0 then
				local gx, gy = ui.glass(x, y)
				table.insert(lines, { x = gx, y = gy, h = line.height, runs = runs })
			end
			y += line.height
		end
		if #lines == 0 then
			return nil
		end
		return { lines = lines, stroke = stroke, edge = edge, ratio = ratio }
	end

	local record

	local function clipOf(cut)
		if not cut then
			return nil
		end
		local x, y = ui.glass(cut[1], cut[2])
		return { x, y, cut[3], cut[4] }
	end

	function record(item, whole)
		local object, box = item.object, item.box
		local class = object._c.name
		local own = box.own or layout.helpers(object)
		local x, y = ui.glass(box.x, box.y)
		local cut = clipOf(item.clip)
		if cut and (cut[3] <= 0 or cut[4] <= 0) then
			return nil
		end
		local out: any = {
			n = object._p.Name,
			c = class,
			x = x,
			y = y,
			w = box.w,
			h = box.h,
			bg = rgb(get(object, "BackgroundColor3")),
			bgT = get(object, "BackgroundTransparency"),
			grad = gradientOf(own),
		}
		if item.turn then
			-- The matrix counts in Roblox's coordinates; the picture's corner is the glass.
			local m = item.turn
			local ox, oy = ui.glass(0, 0)
			out.m = {
				m[1],
				m[2],
				m[3],
				m[4],
				m[5] + ox - m[1] * ox - m[3] * oy,
				m[6] + oy - m[2] * ox - m[4] * oy,
			}
		end
		local corner = own.UICorner
		if corner then
			local radius = get(corner, "CornerRadius")
			local short = math.min(box.w, box.h)
			out.radius = math.clamp(radius.Scale * short + radius.Offset * box.scale, 0, short / 2)
		end
		-- A clip that cuts nothing off is left out.
		if cut and (cut[1] > whole[1] or cut[2] > whole[2] or cut[3] < whole[3] or cut[4] < whole[4]) then
			out.clip = cut
		end

		local label = layout.LABELS[class]
		local strokes = {}
		for _, child in object._k do
			if child._c.name == "UIStroke" and get(child, "Enabled") then
				if not label or get(child, "ApplyStrokeMode").Name == "Border" then
					local stroke = strokeOf(child, box.scale)
					if stroke.transparency < 1 and stroke.thickness > 0 then
						table.insert(strokes, stroke)
					end
				end
			end
		end
		-- The old border, on whatever has no corner.
		if get(object, "BorderSizePixel") > 0 and out.bgT < 1 and not corner then
			table.insert(strokes, {
				thickness = get(object, "BorderSizePixel"),
				color = rgb(get(object, "BorderColor3")),
				transparency = out.bgT,
				join = "Miter",
			})
		end
		if #strokes > 0 then
			out.strokes = strokes
		end

		if label then
			out.text = wordsOf(object, box, own)
		elseif class == "ImageLabel" or class == "ImageButton" then
			if get(object, "Image") ~= "" then
				local tile = get(object, "TileSize")
				out.image = {
					id = get(object, "Image"),
					color = rgb(get(object, "ImageColor3")),
					transparency = get(object, "ImageTransparency"),
					scaleType = get(object, "ScaleType").Name,
					tile = {
						tile.X.Scale * box.w + tile.X.Offset * box.scale,
						tile.Y.Scale * box.h + tile.Y.Offset * box.scale,
					},
				}
			end
		elseif class == "ViewportFrame" then
			out.view = object._p.Name
			out.viewT = get(object, "ImageTransparency")
		end
		if item.children then
			out.opacity = 1 - get(object, "GroupTransparency")
			out.groupColor = rgb(get(object, "GroupColor3"))
			out.children = {}
			for _, child in item.children do
				local made = record(child, whole)
				if made then
					table.insert(out.children, made)
				end
			end
			if #out.children == 0 then
				out.children = nil
			end
		end
		-- What draws nothing is not written.
		if
			out.bgT >= 1
			and not out.strokes
			and not out.text
			and not (out.image and out.image.transparency < 1)
			and not out.view
			and not out.children
		then
			return nil
		end
		return out
	end

	return function()
		ui.settle()
		local device = ui.device
		local items = {}
		local screens = ui.screens()
		for i = #screens, 1, -1 do
			for _, item in ui.pile(screens[i]) do
				local made = record(item, { 0, 0, device.w, device.h })
				if made then
					table.insert(items, made)
				end
			end
		end
		-- The mark round what a controller has selected, last because Roblox draws it over everything.
		local selected = ui.selected and ui.selected()
		if selected and ui.shown(selected) then
			local ring = get(selected, "SelectionImageObject")
			local item = ui.item(selected)
			if ring and item then
				local box = item.box
				local own = layout.place(ring, box.x, box.y, box.w, box.h, box.scale)
				local made = record(
					{ object = ring, box = own, clip = item.clip, turn = item.turn },
					{ 0, 0, device.w, device.h }
				)
				if made then
					table.insert(items, made)
				end
			end
		end
		return {
			device = {
				w = device.w,
				h = device.h,
				left = device.left,
				top = device.top,
				right = device.right,
				bottom = device.bottom,
				dsf = device.dsf,
			},
			items = items,
		}
	end
end
