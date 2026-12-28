--[[
	text — how wide a sentence is and where its lines break, with the real fonts.

	Pure: numbers and strings in, numbers and strings out. The layout, TextService and the
	picture all ask here, so what is drawn is what was measured.

		local text = loadchunk(readfile(".../text.luau"))()(metrics)
		local set = text.set({ text = "HELLO", face = "Oswald:400:normal", size = 24, width = 200, ... })
		set.width, set.height, set.lines, set.size, set.fits, set.split, set.cut

	A face is "Family:weight:slant", as fonts/metrics.json names it. Roblox draws a font so that its
	line, ascent and descent together, is TextSize high; the em is therefore smaller than TextSize by
	the font's own (ascent + descent). Advances are thousandths of an em.
]]

return function(metrics)
	local text = {}

	-- What stands in for a sign that none of the fonts has (the arrows): the width it has in most fonts.
	local MISSING = 985
	-- A label sized to exactly what was measured must not wrap over a rounding of the 32-bit numbers.
	local SLACK = 0.05
	-- The largest text TextScaled makes.
	local SCALED_MOST = 100

	-- ── faces ───────────────────────────────────────────────────────────────

	local FAMILY = {
		Oswald = "Oswald",
		RobotoCondensed = "RobotoCondensed",
		SpecialElite = "SpecialElite",
		Roboto = "Roboto",
	}
	local ratios = {}
	for name, face in metrics do
		ratios[name] = (face.ascent + face.descent) / 1000
		local advance = {}
		for code, width in face.advance do
			advance[tonumber(code)] = width
		end
		face.advance = advance
		local kern = {}
		for pair, width in face.kern do
			local a, b = string.match(pair, "(%d+),(%d+)")
			kern[tonumber(a) * 1114112 + tonumber(b)] = width
		end
		face.kern = kern
	end

	--[[ The face nearest to a family, a weight and a slant. A family the engine has no file of is measured
	     as Roboto, and `text.unknown` keeps its name, so that a report can say so (`empty`: nothing is written in it). ]]
	text.unknown = {}
	local chosen = {}
	function text.face(family: string, weight: number?, italic: boolean?, empty: boolean?): string
		if not FAMILY[family] and not empty then
			text.unknown[family] = true
		end
		local key = `{family}:{weight or 400}:{italic}`
		local known = chosen[key]
		if known then
			return known
		end
		local real = FAMILY[family]
		if not real then
			real = "Roboto"
		end
		local best, bestOff
		for name in metrics do
			local f, w, s = string.match(name, "^(.-):(%d+):(.+)$")
			if f == real then
				local off = math.abs(tonumber(w) - (weight or 400))
					+ (if (s == "italic") ~= (italic == true) then 1000 else 0)
				if not bestOff or off < bestOff or (off == bestOff and name < best) then
					best, bestOff = name, off
				end
			end
		end
		chosen[key] = best
		return best
	end

	-- em = size / ratio
	function text.ratio(face: string): number
		return ratios[face]
	end

	-- ── reading a string ────────────────────────────────────────────────────

	local ENTITY = { lt = "<", gt = ">", amp = "&", quot = '"', apos = "'" }

	--[[ The signs of a string, each with the style it stands in. Plain text has one style, nil.
	     Returns codes, styles (nil when plain). Styles: { bold, italic, color, size, face, transparency, stroke }. ]]
	local function read(raw: string, rich: boolean)
		local codes, styles = {}, nil
		if not rich then
			local ok = pcall(function()
				for _, code in utf8.codes(raw) do
					table.insert(codes, code)
				end
			end)
			if not ok then
				-- Not UTF-8: a sign a byte, as good as anything.
				table.clear(codes)
				for i = 1, #raw do
					codes[i] = string.byte(raw, i)
				end
			end
			return codes, nil
		end
		styles = {}
		local stack = { {} }
		local at = 1
		local upper = 0
		while at <= #raw do
			local char = string.sub(raw, at, at)
			if char == "<" then
				local stop = string.find(raw, ">", at, true)
				if not stop then
					-- A tag that never closes: Roblox shows the whole string as it stands.
					return read(raw, false)
				end
				local body = string.sub(raw, at + 1, stop - 1)
				if string.sub(body, 1, 3) == "!--" then
					stop = select(2, string.find(raw, "-->", at, true)) or #raw
				elseif string.sub(body, 1, 1) == "/" then
					if #stack < 2 then
						return read(raw, false)
					end
					local gone = table.remove(stack)
					if gone.upper then
						upper -= 1
					end
				elseif string.match(body, "^br%s*/?$") then
					table.insert(codes, 10)
					styles[#codes] = stack[#stack]
				else
					local style = table.clone(stack[#stack])
					style.upper = nil
					local tag = string.match(body, "^(%a+)")
					if tag == "b" then
						style.bold = true
					elseif tag == "i" then
						style.italic = true
					elseif tag == "u" then
						style.under = true
					elseif tag == "s" then
						style.struck = true
					elseif tag == "uc" or tag == "uppercase" then
						style.upper = true
						upper += 1
					elseif
						tag == "font"
						or tag == "stroke"
						or tag == "mark"
						or tag == "sc"
						or tag == "smallcaps"
					then
						if tag == "font" then
							for name, value in string.gmatch(body, "(%a+)%s*=%s*[\"']([^\"']*)[\"']") do
								if name == "size" then
									style.size = tonumber(value)
								elseif name == "color" then
									local r, g, b =
										string.match(value, "rgb%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*%)")
									if not r then
										local hex = string.match(value, "^#(%x%x%x%x%x%x)$")
										if hex then
											r = tonumber(string.sub(hex, 1, 2), 16)
											g = tonumber(string.sub(hex, 3, 4), 16)
											b = tonumber(string.sub(hex, 5, 6), 16)
										end
									end
									if r then
										style.color = { tonumber(r), tonumber(g), tonumber(b) }
									end
								elseif name == "transparency" then
									style.transparency = tonumber(value)
								elseif name == "face" or name == "family" then
									style.family = string.match(value, "([^/]+)%.json$") or value
								elseif name == "weight" then
									style.weight = tonumber(value)
										or ({
											thin = 100,
											light = 300,
											regular = 400,
											medium = 500,
											semibold = 600,
											bold = 700,
											heavy = 900,
										})[string.lower(value)]
								end
							end
						end
					else
						-- Not a tag Roblox knows: the string is shown as it stands.
						return read(raw, false)
					end
					table.insert(stack, style)
				end
				at = stop + 1
			elseif char == "&" then
				local name = string.match(raw, "^&(%a+);", at)
				if name and ENTITY[name] then
					table.insert(codes, string.byte(ENTITY[name]))
					at += #name + 2
				else
					local number = string.match(raw, "^&#(%d+);", at)
					if number then
						table.insert(codes, tonumber(number))
						at += #number + 3
					else
						table.insert(codes, 38)
						at += 1
					end
				end
				styles[#codes] = stack[#stack]
			else
				local ok, code = pcall(utf8.codepoint, raw, at)
				if not ok then
					code = string.byte(raw, at)
					at += 1
				else
					at += #utf8.char(code)
				end
				if upper > 0 and code >= 97 and code <= 122 then
					code -= 32
				end
				table.insert(codes, code)
				styles[#codes] = stack[#stack]
			end
		end
		if #stack > 1 then
			return read(raw, false)
		end
		return codes, styles
	end
	text.read = read

	-- ── the widths of a string, once for every size ─────────────────────────

	--[[ `before[i]` is how far the line has come when sign i begins, `after[i]` when it ends, in thousandths
	     of the em of the base face. A sign of another size or face is counted in the base's em. ]]
	local function weigh(raw: string, face: string, rich: boolean, base: number)
		local codes, styles = read(raw, rich)
		local before, after = table.create(#codes, 0), table.create(#codes, 0)
		local tall = nil
		local at, last, lastFace = 0, nil, nil
		local family, weight, slant = string.match(face, "^(.-):(%d+):(.+)$")
		for i, code in codes do
			local own, times = face, 1
			local style = styles and styles[i]
			if style then
				if style.bold or style.italic or style.family or style.weight then
					own = text.face(
						style.family or family,
						style.weight or (if style.bold then 700 else tonumber(weight)),
						style.italic or slant == "italic"
					)
				end
				if style.size then
					times = style.size / base * (ratios[face] / ratios[own])
					tall = tall or {}
					tall[i] = style.size / base
				elseif own ~= face then
					times = ratios[face] / ratios[own]
				end
			end
			local m = metrics[own]
			if last and lastFace == own then
				at += (m.kern[last * 1114112 + code] or 0) * times
			end
			before[i] = at
			if code ~= 10 then
				at += (m.advance[code] or (metrics["Roboto:400:normal"].advance[code] or MISSING)) * times
			end
			after[i] = at
			last, lastFace = code, own
		end
		return { codes = codes, styles = styles, before = before, after = after, tall = tall }
	end

	local weighed, weighedCount = {}, 0
	local function widths(raw: string, face: string, rich: boolean, base: number)
		local key = if rich then `{face}|{base}|{raw}` else `{face}|{raw}`
		local known = weighed[key]
		if not known then
			known = weigh(raw, face, rich, base)
			weighedCount += 1
			if weighedCount > 6000 then
				table.clear(weighed)
				weighedCount = 0
			end
			weighed[key] = known
		end
		return known
	end

	-- ── lines ───────────────────────────────────────────────────────────────

	--[[ The lines of a string at a width, as { first, last, width } of signs. Breaks at spaces; a word that is
	     wider than the box by itself is split between its letters, which `split` says. ]]
	local function lines(of, em: number, room: number, wrapped: boolean)
		local codes, before, after = of.codes, of.before, of.after
		local out = {}
		local count = #codes
		local k = em / 1000
		local split = false
		local first = 1
		local function close(from: number, to: number)
			-- Spaces at the end of a line are not counted.
			local last = to
			while last >= from and codes[last] == 32 do
				last -= 1
			end
			table.insert(out, { from, to, if last >= from then (after[last] - before[from]) * k else 0 })
		end
		local i = 1
		local lastSpace = nil
		while i <= count do
			local code = codes[i]
			if code == 10 then
				close(first, i - 1)
				first, lastSpace = i + 1, nil
			elseif code == 32 then
				lastSpace = i
			elseif wrapped and (after[i] - before[first]) * k > room + SLACK then
				if lastSpace and lastSpace >= first then
					close(first, lastSpace)
					first, lastSpace = lastSpace + 1, nil
					-- The word that went down is looked at again from its first letter.
					i = first - 1
				elseif i > first then
					split = true
					close(first, i - 1)
					first = i
					i -= 1
				end
			end
			i += 1
		end
		close(first, count)
		return out, split
	end

	local function stringOf(of, from: number, to: number): string
		local bytes = {}
		for i = from, to do
			table.insert(bytes, utf8.char(of.codes[i]))
		end
		return table.concat(bytes)
	end

	local function measure(of, out, size: number, lineHeight: number)
		local wide, high = 0, 0
		for _, line in out do
			wide = math.max(wide, line[3])
			local tallest = 1
			if of.tall then
				local any = nil
				for i = line[1], line[2] do
					any = math.max(any or 0, of.tall[i] or 1)
				end
				tallest = any or 1
			end
			line[4] = size * tallest * lineHeight
			high += line[4]
		end
		return wide, high
	end

	--[[ Sets a text in a box.

	     options: text, face, size (px on the glass), rich, base (the TextSize that the sizes inside the rich
	     text are compared with), width, height (the box, px; huge when there is none), wrapped, scaled, least, most
	     (of a scaled one, px), truncate, lineHeight.

	     Returns size, lines (each { text, width, height, first sign, last sign }), width, height, fits
	     (nothing sticks out and nothing was cut), split (a word was broken in two), cut (an ellipsis stands). ]]
	local sets, setCount = {}, 0
	function text.set(options)
		local width, height = options.width or math.huge, options.height or math.huge
		local lineHeight = options.lineHeight or 1
		local base = options.base or options.size
		local key = string.format(
			"%s|%.3f|%.2f|%.2f|%.2f|%.2f|%s%s%s%s|%.2f|%.2f|%s",
			options.face,
			options.size,
			base,
			width,
			height,
			lineHeight,
			if options.rich then "r" else "-",
			if options.wrapped then "w" else "-",
			if options.scaled then "s" else "-",
			if options.truncate then "t" else "-",
			options.least or 0,
			options.most or 0,
			options.text
		)
		local known = sets[key]
		if known then
			return known
		end

		local of = widths(options.text, options.face, options.rich == true, base)
		local ratio = ratios[options.face]
		local size = options.size
		local wrapped = options.wrapped or options.scaled
		local out, split, wide, high
		if options.scaled then
			-- The largest whole size that stands in the box, words wrapping. Halving: a bigger size never fits where a smaller did not.
			local least = math.max(math.floor(options.least or 1), 1)
			local most = math.max(math.min(math.floor(options.most or SCALED_MOST), SCALED_MOST), least)
			most = math.max(math.min(most, math.floor(height / lineHeight + SLACK)), least)
			local function try(at: number): boolean
				out, split = lines(of, at / ratio, width, true)
				wide, high = measure(of, out, at, lineHeight)
				return wide <= width + SLACK and high <= height + SLACK
			end
			local low, top = least, most
			if not try(most) then
				while top - low > 1 do
					local middle = (low + top) // 2
					if try(middle) then
						low = middle
					else
						top = middle
					end
				end
				try(low)
				size = low
			else
				size = most
			end
		else
			out, split = lines(of, size / ratio, width, wrapped == true)
			wide, high = measure(of, out, size, lineHeight)
		end

		local em = size / ratio
		local fits = wide <= width + SLACK and high <= height + SLACK
		local cut = false
		local set = {}
		if options.truncate and not fits then
			-- The last line that stands in the box ends in an ellipsis, and whatever came after it is gone.
			cut = true
			local dots = (metrics[options.face].advance[0x2026] or 3 * metrics[options.face].advance[46])
				* em
				/ 1000
			local kept, used = {}, 0
			for i, line in out do
				if i > 1 and used + line[4] > height + SLACK then
					break
				end
				used += line[4]
				kept[i] = line
			end
			for i, line in kept do
				if (i == #kept and #kept < #out) or line[3] > width + SLACK then
					local last = line[2]
					while
						last >= line[1]
						and (of.after[last] - of.before[line[1]]) * em / 1000 + dots > width + SLACK
					do
						last -= 1
					end
					while last >= line[1] and of.codes[last] == 32 do
						last -= 1
					end
					line[2] = last
					line[5] = true
					line[3] = (
						if last >= line[1] then (of.after[last] - of.before[line[1]]) * em / 1000 else 0
					) + dots
				end
			end
			out = kept
			wide, high = 0, used
			for _, line in out do
				wide = math.max(wide, line[3])
			end
		end
		for i, line in out do
			set[i] = {
				text = stringOf(of, line[1], line[2]) .. (if line[5] then "…" else ""),
				width = line[3],
				height = line[4],
				first = line[1],
				last = line[2],
				dots = line[5] == true,
			}
		end
		local result = {
			size = size,
			em = em,
			lines = set,
			width = wide,
			height = high,
			fits = fits,
			split = split,
			cut = cut,
			of = of,
		}
		setCount += 1
		if setCount > 4000 then
			table.clear(sets)
			setCount = 0
		end
		sets[key] = result
		return result
	end

	-- The width of one line, in px.
	function text.width(raw: string, face: string, size: number): number
		return text.set({ text = raw, face = face, size = size }).width
	end

	return text
end
