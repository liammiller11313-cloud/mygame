--[[
	input — a finger, a mouse, keys and a controller, and who hears them.

		local input = loadchunk(readfile(".../input.luau"))()(E)      -- E is client/engine.luau's own table
		input.owner(x, y, "touch")     -> who would get a press there, and what lies over it
		input.down(x, y) / input.move(x, y) / input.up()               a finger or the left mouse button
		input.keyDown(keyCode) / input.keyUp(keyCode), input.wheel(x, y, steps), input.stick(keyCode, x, y)

	Positions are Roblox's own: (0, 0) is under the top bar, inside the notch. engine.luau turns the points of the
	glass into them.

	WHO GETS A PRESS
	The screens are asked from the highest DisplayOrder down. In one screen
	- a mouse goes to the highest piece under it that takes a press (Active: every button, box and list is, unless
	  it was told not to be); what is not Active lets it through.
	- a finger is given to what lies on top, seen or not, or to the nearest piece round it that takes a press.
	  When neither takes it, nothing else of that screen gets it. (docs/LOOK.md, "A sheet nobody sees": it is how
	  an iPad behaved in the shop of alpha 74.)
	What no screen took is the world's. Pieces that are not Active never stop it on its way to the next screen.
]]

return function(E)
	local S, T, Enum = E.S, E.T, E.Enum
	local read, write, emit = E.read, E.write, E.emit
	local Vector3, Vector2 = T.Vector3, T.Vector2
	local KIND, STATE, KEY = Enum.UserInputType, Enum.UserInputState, Enum.KeyCode
	local layout = E.layout
	local uis, gui = E.service("UserInputService"), E.service("GuiService")

	-- A finger that moved this far in a list is scrolling and presses nothing any more.
	local DRAG = 10

	local input = {
		mouse = Vector2.new(0, 0), -- where the pointer is
		held = nil :: any, -- the press that is on, see down()
		keys = {} :: { [any]: any }, -- the keys that are down, each with its InputObject
		pad = {} :: { [any]: any },
		focused = nil :: any, -- the TextBox that is written in
		last = KIND.None,
		over = {}, -- what the pointer is on, for MouseEnter and MouseLeave
		actions = {} :: { any }, -- ContextActionService's
	}

	-- ── the pile of everything on the glass ─────────────────────────────────

	-- A list with more in it than it shows, which a hand can move.
	local function moves(object): boolean
		if E.class(object) ~= "ScrollingFrame" or not read(object, "ScrollingEnabled") then
			return false
		end
		local box = layout.of[object]
		return box ~= nil and box.canvas ~= nil and (box.canvas.Y > box.h + 0.5 or box.canvas.X > box.w + 0.5)
	end

	--[[ Whether a piece takes presses. Interactable off is Roblox's other way to switch one off. A list that can be
	     scrolled takes a finger whether it is Active or not. ]]
	local function takes(object): boolean
		return read(object, "Interactable") ~= false and (read(object, "Active") == true or moves(object))
	end

	local function within(object, ancestor): boolean
		local at = object
		while at do
			if at == ancestor then
				return true
			end
			at = read(at, "Parent")
		end
		return false
	end

	--[[ Who gets a press at a point: the piece that takes it (or nil), the topmost piece there, everything that
	     hears it on the way, the highest first, and what lies on top in each screen. ]]
	function input.owner(x: number, y: number, how: string): (any, any, { any }, { [any]: any })
		local heard, topmost, tops = {}, nil, {}
		for _, screen in E.screens() do
			local first, taker = nil, nil
			local pile = E.pile(screen)
			local flat = {}
			local function flatten(items)
				for _, item in items do
					table.insert(flat, item)
					if item.children then
						-- A group clips what is in it, and is drawn as one: its pieces lie right over it.
						flatten(item.children)
					end
				end
			end
			flatten(pile)
			for i = #flat, 1, -1 do
				local item = flat[i]
				if layout.over(item, x, y) then
					first = first or item.object
					if how == "touch" then
						-- On top, or round what is on top.
						if within(first, item.object) then
							table.insert(heard, item.object)
							if takes(item.object) then
								taker = item.object
								break
							end
						end
					else
						table.insert(heard, item.object)
						if takes(item.object) then
							taker = item.object
							break
						end
					end
				end
			end
			topmost = topmost or first
			tops[screen] = first
			if taker then
				return taker, first, heard, tops
			end
		end
		return nil, topmost, heard, tops
	end

	-- ── telling scripts ─────────────────────────────────────────────────────

	local function newInput(kind, key, position)
		return E.make("InputObject", {
			UserInputType = kind,
			KeyCode = key or KEY.Unknown,
			Position = position or Vector3.new(),
			Delta = Vector3.new(),
			UserInputState = STATE.Begin,
		})
	end

	local function used(kind)
		if input.last ~= kind then
			input.last = kind
			emit(uis, "LastInputTypeChanged", kind)
		end
	end

	--[[ ContextActionService: the highest priority first, the newest among equals. What answers Sink, or nothing,
	     keeps it. Returns whether it was kept. ]]
	local function act(object, state): boolean
		local key, kind = read(object, "KeyCode"), read(object, "UserInputType")
		for _, action in table.clone(input.actions) do
			local wants = table.find(action.inputs, key) or table.find(action.inputs, kind)
			if wants and table.find(input.actions, action) then
				local answer = nil
				local ok = E.guard(function()
					answer = action.f(action.name, state, object)
				end)
				if not ok or answer ~= Enum.ContextActionResult.Pass then
					return true
				end
			end
		end
		return false
	end

	function input.bind(name: string, f, _button: boolean, priority: number, inputs)
		input.unbind(name)
		local at = 1
		while input.actions[at] and input.actions[at].priority > priority do
			at += 1
		end
		table.insert(input.actions, at, { name = name, f = f, priority = priority, inputs = inputs })
	end
	function input.unbind(name: string)
		for i, action in input.actions do
			if action.name == name then
				table.remove(input.actions, i)
				return
			end
		end
	end

	-- ── a press ─────────────────────────────────────────────────────────────

	local function listOf(object)
		local at = object
		while at do
			if moves(at) then
				return at
			end
			at = read(at, "Parent")
		end
		return nil
	end

	local function inside(object, x: number, y: number): boolean
		for _, screen in E.screens() do
			if within(object, screen) then
				local found = false
				local function look(items)
					for _, item in items do
						if item.object == object then
							found = layout.over(item, x, y)
							return
						end
						if item.children then
							look(item.children)
						end
					end
				end
				look(E.pile(screen))
				return found
			end
		end
		return false
	end
	input.inside = inside

	--[[ What the pointer is on, for MouseEnter and MouseLeave. A finger that is lifted leaves nothing: Roblox
	     fires MouseEnter for a tap and never the other. ]]
	local function hover(heard, x: number, y: number, keep: boolean?)
		local now = {}
		for _, object in heard do
			now[object] = true
			if not input.over[object] then
				emit(object, "MouseEnter", x, y)
			end
		end
		for object in input.over do
			if not now[object] and not keep and E.alive(object) then
				emit(object, "MouseLeave", x, y)
			end
		end
		input.over = now
	end

	function input.down(x: number, y: number, how: string?, button)
		local touch = (how or E.pointer()) == "touch"
		local taker, topmost, heard = input.owner(x, y, if touch then "touch" else "mouse")
		local kind = if touch then KIND.Touch else (button or KIND.MouseButton1)
		local object = newInput(kind, nil, Vector3.new(x, y, 0))
		local press = {
			object = object,
			taker = taker,
			topmost = topmost,
			heard = heard,
			touch = touch,
			x = x,
			y = y,
			startX = x,
			startY = y,
			list = if touch and taker then listOf(taker) else nil,
			left = {},
			kind = kind,
		}
		input.held = press
		input.mouse = Vector2.new(x, y)
		used(kind)
		if input.focused and taker ~= input.focused then
			input.release(false, object)
		end
		hover(heard, x, y, touch)
		local kept = taker ~= nil
		if not kept then
			kept = act(object, STATE.Begin)
			press.acted = kept
		end
		for _, each in heard do
			emit(each, "InputBegan", object)
		end
		if taker and E.isButton(taker) then
			if kind == KIND.MouseButton2 then
				emit(taker, "MouseButton2Down", x, y)
			elseif kind ~= KIND.MouseButton3 then
				emit(taker, "MouseButton1Down", x, y)
			end
		end
		emit(uis, "InputBegan", object, kept)
		if touch then
			emit(uis, "TouchStarted", object, kept)
		end
		S.drain()
		return taker, topmost
	end

	function input.move(x: number, y: number)
		local press = input.held
		local before = input.mouse
		input.mouse = Vector2.new(x, y)
		local delta = Vector3.new(x - before.X, y - before.Y, 0)
		if E.pointer() ~= "touch" and (not press or not press.touch) then
			local _, _, heard = input.owner(x, y, "mouse")
			local object = input.motion or newInput(KIND.MouseMovement)
			input.motion = object
			write(object, "Position", Vector3.new(x, y, 0))
			write(object, "Delta", delta)
			write(object, "UserInputState", STATE.Change)
			used(KIND.MouseMovement)
			hover(heard, x, y)
			for _, each in heard do
				emit(each, "InputChanged", object)
				emit(each, "MouseMoved", x, y)
			end
			input.moved = Vector2.new(delta.X, delta.Y)
			emit(uis, "InputChanged", object, #heard > 0)
		end
		if press and press.touch then
			press.x, press.y = x, y
			local object = press.object
			write(object, "Position", Vector3.new(x, y, 0))
			write(object, "Delta", delta)
			write(object, "UserInputState", STATE.Change)
			if
				press.list
				and not press.scrolls
				and math.max(math.abs(x - press.startX), math.abs(y - press.startY)) > DRAG
			then
				press.scrolls = true
				-- The list catches up with the finger: what it moved so far was not lost.
				input.scroll(press.list, press.startX - x, press.startY - y)
			elseif press.scrolls then
				input.scroll(press.list, -delta.X, -delta.Y)
			end
			for _, each in press.heard do
				if E.alive(each) and not press.left[each] then
					if inside(each, x, y) then
						emit(each, "InputChanged", object)
					else
						-- A finger that runs off a piece has ended for it, though it is still on the glass.
						press.left[each] = true
						emit(each, "InputEnded", object)
					end
				end
			end
			if press.acted then
				act(object, STATE.Change)
			end
			emit(uis, "InputChanged", object, press.taker ~= nil)
			emit(uis, "TouchMoved", object, press.taker ~= nil)
		end
		S.drain()
	end

	function input.up(cancelled: boolean?)
		local press = input.held
		if not press then
			return
		end
		input.held = nil
		local object, taker, x, y = press.object, press.taker, press.x, press.y
		if not press.touch then
			x, y = input.mouse.X, input.mouse.Y
		end
		write(object, "Position", Vector3.new(x, y, 0))
		write(object, "Delta", Vector3.new())
		write(object, "UserInputState", if cancelled then STATE.Cancel else STATE.End)
		for _, each in press.heard do
			if E.alive(each) and not press.left[each] then
				emit(each, "InputEnded", object)
			end
		end
		if taker and E.alive(taker) and not cancelled then
			local on = not press.scrolls and E.shown(taker) and inside(taker, x, y)
			if E.isButton(taker) then
				if press.kind == KIND.MouseButton2 then
					if on then
						emit(taker, "MouseButton2Up", x, y)
						emit(taker, "MouseButton2Click")
					end
				elseif press.kind ~= KIND.MouseButton3 then
					if on then
						emit(taker, "MouseButton1Up", x, y)
						emit(taker, "MouseButton1Click")
						if press.touch then
							emit(taker, "TouchTap", { Vector2.new(x, y) })
						end
						emit(taker, "Activated", object, 1)
					end
				end
			elseif E.class(taker) == "TextBox" and on then
				input.focus(taker)
			end
		end
		if press.acted then
			act(object, if cancelled then STATE.Cancel else STATE.End)
		end
		emit(uis, "InputEnded", object, taker ~= nil)
		if press.touch then
			emit(uis, "TouchEnded", object, taker ~= nil)
		end
		S.drain()
	end

	-- ── lists ───────────────────────────────────────────────────────────────

	--[[ Moves a list by real points. Kept in its canvas. Returns whether it moved. ]]
	function input.scroll(list, dx: number, dy: number): boolean
		local box = layout.of[list]
		if not box or not box.canvas or not read(list, "ScrollingEnabled") then
			return false
		end
		local way = read(list, "ScrollingDirection").Name
		local at = read(list, "CanvasPosition")
		local new = Vector2.new(
			math.clamp(at.X + (if way == "Y" then 0 else dx), 0, math.max(box.canvas.X - box.w, 0)),
			math.clamp(at.Y + (if way == "X" then 0 else dy), 0, math.max(box.canvas.Y - box.h, 0))
		)
		if new == at then
			return false
		end
		E.set(list, "CanvasPosition", new)
		return true
	end

	function input.wheel(x: number, y: number, steps: number)
		input.move(x, y)
		local taker, _, heard = input.owner(x, y, "mouse")
		local object = newInput(KIND.MouseWheel, nil, Vector3.new(x, y, steps))
		write(object, "UserInputState", STATE.Change)
		local list = nil
		for _, each in heard do
			emit(each, "InputChanged", object)
			emit(each, if steps > 0 then "MouseWheelForward" else "MouseWheelBackward", x, y)
			list = list or (if E.class(each) == "ScrollingFrame" then listOf(each) else nil)
		end
		list = list or (taker and listOf(taker))
		if list then
			input.scroll(list, 0, -steps * 100)
		end
		emit(uis, "InputChanged", object, taker ~= nil)
		S.drain()
		return list
	end

	-- ── writing ─────────────────────────────────────────────────────────────

	function input.focus(box)
		if input.focused == box then
			return
		end
		if input.focused then
			input.release(false)
		end
		-- One whose TextEditable is off takes no words, and a phone shows no keyboard for it.
		if not read(box, "TextEditable") then
			return
		end
		input.focused = box
		if read(box, "ClearTextOnFocus") then
			E.set(box, "Text", "")
		end
		write(box, "CursorPosition", #read(box, "Text") + 1)
		if not E.device.keyboard then
			local w, h = E.viewport()
			local tall = math.floor(h * (if w > h then 0.5 else 0.38))
			write(uis, "OnScreenKeyboardSize", Vector2.new(w, tall))
			write(uis, "OnScreenKeyboardPosition", Vector2.new(0, h - tall))
			write(uis, "OnScreenKeyboardVisible", true)
		end
		emit(uis, "TextBoxFocused", box)
		emit(box, "Focused")
	end

	function input.release(entered: boolean, object)
		local box = input.focused
		if not box then
			return
		end
		input.focused = nil
		if read(uis, "OnScreenKeyboardVisible") then
			write(uis, "OnScreenKeyboardVisible", false)
			write(uis, "OnScreenKeyboardSize", Vector2.new(0, 0))
		end
		write(box, "CursorPosition", -1)
		if gui and read(gui, "SelectedObject") == box and E.device.pad then
			E.set(gui, "SelectedObject", nil)
		end
		emit(uis, "TextBoxFocusReleased", box)
		emit(box, "FocusLost", entered, object)
	end

	-- Types into the box that has the focus, a letter at a time as a person does.
	function input.type(words: string)
		local box = assert(input.focused, "nobody is writing: no TextBox has the focus")
		for _, code in utf8.codes(words) do
			E.set(box, "Text", read(box, "Text") .. utf8.char(code))
			write(box, "CursorPosition", #read(box, "Text") + 1)
			S.drain()
		end
	end

	-- ── a controller's selection ────────────────────────────────────────────

	local WAY = {
		[KEY.DPadUp] = { 0, -1, "NextSelectionUp", "SelectionBehaviorUp" },
		[KEY.DPadDown] = { 0, 1, "NextSelectionDown", "SelectionBehaviorDown" },
		[KEY.DPadLeft] = { -1, 0, "NextSelectionLeft", "SelectionBehaviorLeft" },
		[KEY.DPadRight] = { 1, 0, "NextSelectionRight", "SelectionBehaviorRight" },
	}

	-- Everything a controller can stand on, with its box, clipped things of a list included.
	function input.selectable()
		local out = {}
		for _, screen in E.screens() do
			local function look(items)
				for _, item in items do
					local object, box = item.object, item.box
					if
						read(object, "Selectable")
						and box.w > 0
						and box.h > 0
						and read(object, "Interactable") ~= false
					then
						table.insert(out, { object = object, box = box, item = item })
					end
					if item.children then
						look(item.children)
					end
				end
			end
			look(E.pile(screen))
		end
		return out
	end

	local function group(object)
		local at = read(object, "Parent")
		while at do
			if E.isGui(at) and read(at, "SelectionGroup") then
				return at
			end
			at = read(at, "Parent")
		end
		return nil
	end

	--[[ The next piece in a direction: what the game says itself, else the nearest one that way. How far it is off
	     to the side counts double, which is what keeps a row a row. ]]
	local function nearest(from, way, only)
		local box = layout.of[from]
		if not box then
			return nil
		end
		local best, bestCost
		for _, each in input.selectable() do
			if
				each.object ~= from
				and (not only or within(each.object, only))
				and not within(each.object, from)
			then
				local other = each.box
				-- Along the way: from edge to edge; aside: how far the two miss each other.
				local along, aside
				if way[1] ~= 0 then
					along = if way[1] > 0 then other.x - (box.x + box.w) else box.x - (other.x + other.w)
					aside = math.max(other.y - (box.y + box.h), box.y - (other.y + other.h), 0)
				else
					along = if way[2] > 0 then other.y - (box.y + box.h) else box.y - (other.y + other.h)
					aside = math.max(other.x - (box.x + box.w), box.x - (other.x + other.w), 0)
				end
				local middle = way[1] * ((other.x + other.w / 2) - (box.x + box.w / 2))
					+ way[2] * ((other.y + other.h / 2) - (box.y + box.h / 2))
				if along > -math.min(if way[1] ~= 0 then box.w else box.h, 24) and middle > 0 then
					local off = if way[1] ~= 0
						then math.abs((other.y + other.h / 2) - (box.y + box.h / 2))
						else math.abs((other.x + other.w / 2) - (box.x + box.w / 2))
					local cost = math.max(along, 0) + 2 * aside + 0.1 * off
					if not bestCost or cost < bestCost then
						best, bestCost = each.object, cost
					end
				end
			end
		end
		return best
	end

	-- Brings a selected piece into the window of the lists round it.
	local function reveal(object)
		local at = read(object, "Parent")
		while at do
			if E.class(at) == "ScrollingFrame" then
				local box, list = layout.of[object], layout.of[at]
				if box and list and list.canvas then
					local up, down = box.y - list.y, (box.y + box.h) - (list.y + list.h)
					local left, right = box.x - list.x, (box.x + box.w) - (list.x + list.w)
					input.scroll(
						at,
						if left < 0 then left elseif right > 0 then right else 0,
						if up < 0 then up elseif down > 0 then down else 0
					)
				end
			end
			at = read(at, "Parent")
		end
	end

	-- Where a press of the D-pad leads from a piece, without going there.
	function input.next(from, key)
		local way = WAY[key]
		local told = read(from, way[3])
		if told and E.alive(told) and E.shown(told) then
			return told
		end
		local inGroup = group(from)
		local to = if inGroup then nearest(from, way, inGroup) else nil
		if not to and (not inGroup or read(inGroup, way[4]).Name ~= "Stop") then
			to = nearest(from, way, nil)
		end
		return to
	end

	function input.step(key): boolean
		local from = read(gui, "SelectedObject")
		if not from or not read(gui, "GuiNavigationEnabled") then
			return false
		end
		local to = input.next(from, key)
		if to then
			E.set(gui, "SelectedObject", to)
			E.settle()
			reveal(to)
			E.settle()
		end
		return true
	end

	-- ── keys ────────────────────────────────────────────────────────────────

	local PADS = {}
	for _, name in
		{
			"ButtonA",
			"ButtonB",
			"ButtonX",
			"ButtonY",
			"ButtonL1",
			"ButtonR1",
			"ButtonL2",
			"ButtonR2",
			"ButtonL3",
			"ButtonR3",
			"ButtonStart",
			"ButtonSelect",
			"DPadUp",
			"DPadDown",
			"DPadLeft",
			"DPadRight",
			"Thumbstick1",
			"Thumbstick2",
		}
	do
		PADS[KEY[name]] = true
	end
	input.PADS = PADS

	function input.keyDown(key)
		local pad = PADS[key]
		local held = if pad then input.pad else input.keys
		if held[key] then
			return
		end
		local kind = if pad then KIND.Gamepad1 else KIND.Keyboard
		local object = newInput(kind, key)
		if pad then
			write(object, "Position", Vector3.new(0, 0, 1))
		end
		local press = { object = object }
		held[key] = press
		used(kind)
		-- Words first: what is typed is typed, and the game is told so.
		if input.focused and not pad then
			emit(uis, "InputBegan", object, true)
			if key == KEY.Return or key == KEY.KeypadEnter then
				input.release(true, object)
			elseif key == KEY.Escape then
				input.release(false, object)
			elseif key == KEY.Backspace then
				local words = read(input.focused, "Text")
				E.set(
					input.focused,
					"Text",
					string.sub(words, 1, math.max((utf8.offset(words, -1) or 1) - 1, 0))
				)
			end
			S.drain()
			return
		end
		local kept = act(object, STATE.Begin)
		press.acted = kept
		local selected = read(gui, "SelectedObject")
		if not kept and pad and selected then
			if WAY[key] then
				kept = input.step(key)
			elseif key == KEY.ButtonA then
				kept = true
				if E.shown(selected) and E.isButton(selected) and read(selected, "Active") then
					press.on = selected
					emit(selected, "InputBegan", object)
					emit(selected, "MouseButton1Down", 0, 0)
				end
			end
		end
		emit(uis, "InputBegan", object, kept)
		S.drain()
	end

	function input.keyUp(key)
		local held = if PADS[key] then input.pad else input.keys
		local press = held[key]
		if not press then
			return
		end
		held[key] = nil
		local object = press.object
		write(object, "UserInputState", STATE.End)
		write(object, "Position", Vector3.new())
		if press.acted then
			act(object, STATE.End)
		end
		local on = press.on
		if on and E.alive(on) then
			emit(on, "InputEnded", object)
			if read(gui, "SelectedObject") == on and E.shown(on) then
				emit(on, "MouseButton1Up", 0, 0)
				emit(on, "MouseButton1Click")
				emit(on, "Activated", object, 1)
			end
		end
		emit(uis, "InputEnded", object, press.acted or on ~= nil)
		S.drain()
	end

	-- A stick pushed to a place, or a trigger pulled (x is how far).
	function input.stick(key, x: number, y: number)
		local object = input["stick" .. key.Name] or newInput(KIND.Gamepad1, key)
		input["stick" .. key.Name] = object
		local before = read(object, "Position")
		local now = Vector3.new(x, y, 0)
		write(object, "Position", now)
		write(object, "Delta", now - before)
		write(object, "UserInputState", STATE.Change)
		used(KIND.Gamepad1)
		local kept = act(object, STATE.Change)
		emit(uis, "InputChanged", object, kept)
		S.drain()
	end

	-- Everything is let go: the window lost the focus.
	function input.letGo()
		input.up(true)
		for key in table.clone(input.keys) do
			input.keyUp(key)
		end
		for key in table.clone(input.pad) do
			input.keyUp(key)
		end
	end

	return input
end
