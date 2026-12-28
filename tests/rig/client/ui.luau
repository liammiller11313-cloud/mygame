--[[
	ui — the screens of the running client: when they are laid out, how large they say they are, and what of them
	is on the glass.

		local ui = loadchunk(readfile(".../ui.luau"))()(core, device, text, layoutModule)

	`core` is what the engine is made of: T types, A api, S scheduler, I instance. This file puts the hooks on the
	classes of the interface (it has to run before the first of them is made), keeps layout.luau told of what
	changed, and once a frame writes AbsoluteSize and its friends and fires what listens to them.

	Coordinates are Roblox's: (0, 0) is the corner under the top bar and inside the notch. `ui.glass` and `ui.real`
	turn them into points of the glass and back.
]]

return function(core, device, text, layoutModule)
	local T, A, S, I = core.T, core.A, core.S, core.I
	local Enum = A.enums
	local Vector2 = T.Vector2

	local ui = { device = device, playerGui = nil :: any, text = text }

	local bind = {
		get = function(object, name)
			return object._p[name]
		end,
		children = function(object)
			return object._k
		end,
		class = function(object)
			return object._c.name
		end,
		is = function(object, class)
			return object._c.isa[class] == true
		end,
		pair = T.Vector2.new,
		missing = function(what)
			A.missing[what] = (A.missing[what] or 0) + 1
		end,
		setCanvas = function(object, at)
			I.put(object, "CanvasPosition", at)
		end,
	}
	local layout = layoutModule(bind, text)
	ui.layout, ui.bind = layout, bind
	local touch = layout.touch

	-- ── what makes a piece be laid out again ────────────────────────────────

	local function whole(object)
		touch(object)
	end
	local function moved(object)
		touch(object, "place")
	end
	-- What a helper (UIScale, UIPadding, a constraint) says is about the piece it is in.
	local function helper(object)
		local parent = object._p.Parent
		if parent then
			touch(parent)
		end
	end
	local function hooks(class: string, names: { string }, after)
		local members = {}
		for _, name in names do
			members[name] = { after = after }
		end
		A.define(class, members)
	end
	hooks("GuiObject", { "Size", "SizeConstraint", "AutomaticSize" }, whole)
	hooks("GuiObject", { "Position", "AnchorPoint" }, moved)
	-- These matter to the parent's list, and to a parent that grows with what is in it.
	hooks("GuiObject", { "Visible", "LayoutOrder" }, helper)
	local WORDS = {
		"Text",
		"TextSize",
		"TextScaled",
		"TextWrapped",
		"RichText",
		"LineHeight",
		"TextTruncate",
	}
	for _, class in { "TextLabel", "TextButton", "TextBox" } do
		hooks(class, WORDS, whole)
	end
	hooks("TextBox", { "PlaceholderText" }, whole)
	hooks("ScrollingFrame", { "CanvasSize", "CanvasPosition", "AutomaticCanvasSize" }, whole)
	hooks("UIScale", { "Scale" }, helper)
	hooks("UIPadding", { "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" }, helper)
	hooks("UISizeConstraint", { "MinSize", "MaxSize" }, helper)
	hooks("UITextSizeConstraint", { "MinTextSize", "MaxTextSize" }, helper)
	hooks("UIAspectRatioConstraint", { "AspectRatio", "AspectType", "DominantAxis" }, helper)
	hooks(
		"UIGridStyleLayout",
		{ "FillDirection", "HorizontalAlignment", "VerticalAlignment", "SortOrder" },
		helper
	)
	hooks("UIListLayout", { "Padding", "Wraps" }, helper)
	hooks("UIGridLayout", { "CellSize", "CellPadding", "StartCorner", "FillDirectionMaxCells" }, helper)

	--[[ Font and FontFace are two names of one thing: whichever is set, the other follows. ]]
	local function fontOf(face)
		local family = string.match(face.Family, "([^/]+)%.json$")
		for _, item in Enum.Font:GetEnumItems() do
			if item.Name ~= "Unknown" then
				local ok, same = pcall(T.Font.fromEnum, item)
				if
					ok
					and same.Family == face.Family
					and same.Weight == face.Weight
					and same.Style == face.Style
				then
					return item
				end
			end
		end
		return Enum.Font:FromName(family or "") or Enum.Font.Unknown
	end
	local fontKnown = {}
	for _, class in { "TextLabel", "TextButton", "TextBox" } do
		A.define(class, {
			Font = {
				after = function(object, value)
					if value ~= Enum.Font.Unknown then
						I.put(object, "FontFace", T.Font.fromEnum(value))
					end
					touch(object)
				end,
			},
			FontFace = {
				after = function(object, value)
					local key = value.Family .. value.Weight.Value .. value.Style.Value
					fontKnown[key] = fontKnown[key] or fontOf(value)
					I.put(object, "Font", fontKnown[key])
					touch(object)
				end,
			},
		})
	end

	-- The words without their marks.
	for _, class in { "TextLabel", "TextButton", "TextBox" } do
		A.define(class, {
			ContentText = {
				get = function(object)
					local signs = {}
					for i, code in (text.read(object._p.Text, object._p.RichText)) do
						signs[i] = utf8.char(code)
					end
					return table.concat(signs)
				end,
			},
		})
	end

	--[[ IgnoreGuiInset is the old name of two of the ScreenInsets. ]]
	A.define("ScreenGui", {
		IgnoreGuiInset = {
			after = function(object, value)
				I.put(
					object,
					"ScreenInsets",
					if value then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.CoreUISafeInsets
				)
			end,
		},
		ScreenInsets = {
			after = function(object, value)
				I.put(
					object,
					"IgnoreGuiInset",
					value ~= Enum.ScreenInsets.CoreUISafeInsets
						and value ~= Enum.ScreenInsets.TopbarSafeInsets
				)
			end,
		},
	})

	-- A child that comes or goes: the piece it is in is laid out again.
	local function kin(parent, child)
		if child._c.isa.GuiObject or string.sub(child._c.name, 1, 2) == "UI" or child._c.name == "Folder" then
			touch(parent)
		end
	end
	for _, name in
		{
			"Frame",
			"TextLabel",
			"TextButton",
			"TextBox",
			"ImageLabel",
			"ImageButton",
			"ScrollingFrame",
			"ViewportFrame",
			"CanvasGroup",
			"VideoFrame",
			"ScreenGui",
			"SurfaceGui",
			"BillboardGui",
		}
	do
		local class = A.class(name)
		local added, removed = class.childAdded, class.childRemoved
		class.childAdded = function(parent, child)
			kin(parent, child)
			if added then
				added(parent, child)
			end
		end
		class.childRemoved = function(parent, child)
			kin(parent, child)
			if removed then
				removed(parent, child)
			end
		end
	end

	-- ── the glass ───────────────────────────────────────────────────────────

	-- The part between the notch and the home bar: what Camera.ViewportSize is.
	function ui.viewport(): (number, number)
		return device.w - device.left - device.right, device.h - device.top - device.bottom
	end
	-- From Roblox's coordinates to points of the glass, and back.
	function ui.glass(x: number, y: number): (number, number)
		return x + device.left, y + device.top + device.topbar
	end
	function ui.real(x: number, y: number): (number, number)
		return x - device.left, y - device.top - device.topbar
	end

	-- The rectangle each kind of ScreenInsets leaves.
	function ui.area(insets): (number, number, number, number)
		local w, h = ui.viewport()
		local name = insets.Name
		if name == "None" then
			return -device.left, -device.top - device.topbar, device.w, device.h
		elseif name == "DeviceSafeInsets" then
			return 0, -device.topbar, w, h
		elseif name == "TopbarSafeInsets" then
			return ui.topbarLeft, -device.topbar, w - ui.topbarLeft, device.topbar
		end
		return 0, 0, w, h - device.topbar
	end
	-- Where Roblox's own two buttons end: 12 off the edge, one round and one long one.
	ui.topbarLeft = 12 + 44 + 10 + 88

	-- What a ScreenGui may draw on at most.
	function ui.clip(screen)
		if screen._p.ClipToDeviceSafeArea and screen._p.ScreenInsets.Name ~= "None" then
			local x, y, w, h = ui.area(Enum.ScreenInsets.DeviceSafeInsets)
			return { x, y, w, h }
		end
		local x, y, w, h = ui.area(Enum.ScreenInsets.None)
		return { x, y, w, h }
	end

	--[[ The screens that are on, the highest first. Of two with one DisplayOrder the one that came later is higher. ]]
	function ui.screens()
		local out = {}
		if not ui.playerGui then
			return out
		end
		for index, child in ui.playerGui._k do
			if child._c.name == "ScreenGui" and child._p.Enabled then
				table.insert(out, { child, child._p.DisplayOrder, index })
			end
		end
		table.sort(out, function(a, b)
			if a[2] ~= b[2] then
				return a[2] > b[2]
			end
			return a[3] > b[3]
		end)
		local list = {}
		for i, row in out do
			list[i] = row[1]
		end
		return list
	end

	function ui.pile(screen)
		return layout.pile(screen, ui.clip(screen))
	end

	-- ── once a frame ────────────────────────────────────────────────────────

	--[[ Roblox measures a ScreenGui when it draws it, and until then it says 800 by 600. ]]
	A.class("ScreenGui").made = function(object)
		rawset(object._p, "AbsoluteSize", Vector2.new(800, 600))
	end

	local told = {}
	layout.moved = function(object, box)
		told[object] = box
	end

	-- The guis on things in the world: SurfaceGui and BillboardGui, wherever they are.
	ui.worldly = setmetatable({}, { __mode = "k" }) :: { [any]: true }
	for _, name in { "SurfaceGui", "BillboardGui" } do
		A.class(name).made = function(object)
			ui.worldly[object] = true
		end
	end

	local function worldSize(object): (number, number)
		local p = object._p
		if object._c.name == "BillboardGui" then
			-- Studs have no size without a picture; its points are what a script counts with.
			return math.max(p.Size.X.Offset, 0), math.max(p.Size.Y.Offset, 0)
		end
		if p.SizingMode.Name == "FixedSize" then
			return p.CanvasSize.X, p.CanvasSize.Y
		end
		local part = p.Adornee or p.Parent
		if part and part._c.isa.BasePart then
			local size, face = part._p.Size, p.Face.Name
			local wide = if face == "Left" or face == "Right" then size.Z else size.X
			local high = if face == "Top" or face == "Bottom" then size.Z else size.Y
			return wide * p.PixelsPerStud, high * p.PixelsPerStud
		end
		return p.CanvasSize.X, p.CanvasSize.Y
	end

	local measured = 0
	function ui.settle()
		for _, screen in ui.screens() do
			local x, y, w, h = ui.area(screen._p.ScreenInsets)
			layout.screen(screen, x, y, w, h)
		end
		for object in ui.worldly do
			if object._g and object._p.Enabled then
				local w, h = worldSize(object)
				layout.screen(object, 0, 0, w, h)
			end
		end
		if next(told) == nil then
			return false
		end
		-- Told after all of it stands, because what listens may change something, which is for the next frame.
		local list = told
		told = {}
		for object, box in list do
			if object._dead then
				continue
			end
			measured += 1
			local p = object._p
			local size, at = Vector2.new(box.w, box.h), Vector2.new(box.x, box.y)
			if p.AbsoluteSize ~= size then
				I.put(object, "AbsoluteSize", size)
			end
			if p.AbsolutePosition ~= at then
				I.put(object, "AbsolutePosition", at)
			end
			if box.text then
				local bounds =
					Vector2.new(math.ceil(box.text.width - 0.01), math.ceil(box.text.height - 0.01))
				if p.TextBounds ~= bounds then
					I.put(object, "TextBounds", bounds)
				end
				if p.TextFits ~= box.text.fits then
					I.put(object, "TextFits", box.text.fits)
				end
			end
			if box.canvas then
				if p.AbsoluteCanvasSize ~= box.canvas then
					I.put(object, "AbsoluteCanvasSize", box.canvas)
				end
				if p.AbsoluteWindowSize ~= box.window then
					I.put(object, "AbsoluteWindowSize", box.window)
				end
			end
			local list_ = box.own and (box.own.UIListLayout or box.own.UIGridLayout)
			if list_ and layout.of[list_] then
				local content = Vector2.new(layout.of[list_].w, layout.of[list_].h)
				if list_._p.AbsoluteContentSize ~= content then
					I.put(list_, "AbsoluteContentSize", content)
				end
			end
		end
		return true
	end

	-- ── asking ──────────────────────────────────────────────────────────────

	-- Whether a piece is to be seen as far as its Visible, those round it and its screen say.
	function ui.shown(object): boolean
		local at = object
		while at do
			if at._c.isa.GuiObject then
				if not at._p.Visible then
					return false
				end
			elseif at._c.isa.LayerCollector then
				return at._p.Enabled and at._g == true
			end
			at = at._p.Parent
		end
		return false
	end

	function ui.screenOf(object)
		local at = object
		while at do
			if at._c.isa.LayerCollector then
				return at
			end
			at = at._p.Parent
		end
		return nil
	end

	--[[ How much of a piece can be seen: its share that no list, no clipping and no edge of the glass cuts off. ]]
	function ui.item(object)
		local screen = ui.screenOf(object)
		if not screen then
			return nil
		end
		local found = nil
		local function look(items)
			for _, item in items do
				if item.object == object then
					found = item
					return
				end
				if item.children then
					look(item.children)
					if found then
						return
					end
				end
			end
		end
		look(ui.pile(screen))
		return found
	end

	-- x, y, w, h in points of the glass, and how much a point of its layer comes to.
	function ui.absolute(object): (number, number, number, number, number)
		local box = layout.of[object]
		if not box then
			return 0, 0, 0, 0, 1
		end
		local x, y = ui.glass(box.x, box.y)
		return x, y, box.w, box.h, box.scale or 1
	end

	return ui
end
