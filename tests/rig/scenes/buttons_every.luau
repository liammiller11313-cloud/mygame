--[[
	buttons_every — opens every page of the game and presses every button on it: each shows that it is held, gives up
	showing it when the finger slides off, and makes a sound when it is let go. What does not is a FAIL with its name.

	    python3 -I tests/rig/screens.py . buttons_every ipad10
	    only=Shop,Career     these pages and no others
	    v=1                  every press, with what was seen and heard
	    kinds=2              how many of a row of the same buttons are pressed (LIST.Item1, Item2, ...); 3 otherwise
	    shots=1              a picture of every page with one of its buttons held
	    owner=1 boot=0       the same as the owner of the game, who has REMOVE, BAN and a page more than anybody else

	In a tree with UITheme.Panel.PressEverywhere = false it fails nothing and lists what does not answer (LEFT), as it
	was up to alpha 79z.

	Pages are found in two ways. buttons_pages.luau beside this is the list: a name, how it is opened, and what a
	server says for it. And whatever stands in the Registry with open(), close() and isOpen() and is not on the list is
	opened as well, so a new page is looked at from its first day. What still has buttons and was never up is printed
	at the end (NEVER UP).
]]

local X = CFG.extra
if X.owner then
	me._p.UserId = require(moduleAt("shared/Config/GameConfig")).Owners[1]
	boot()
	Registry, PA =
		require(moduleAt("shared/Util/Registry")), require(moduleAt("shared/Net/Attributes")).Player
end
local UITheme = require(moduleAt("shared/Config/UITheme"))
local AudioConfig = require(moduleAt("shared/Config/AudioConfig"))
local OFF = UITheme.Panel.PressEverywhere == false
local UiSound = require(moduleAt("client/UI/UiSound"))
local KINDS = tonumber(X.kinds) or 3

--[[ Buttons that answer in a way of their own, or are none. { what of the path, why, which of
     the two ("both" otherwise), "touch" if only there }. ]]
local OWN = {
	{ "%.Scrim$", "the sheet behind a page, which closes it" },
	{ "%.Sink$", "keeps a press off what is under it" },
	{ "%.Catch$", "keeps a press off what is under it" },
	{ "^FL_Feedback%.Scaled%.Sheet$", "the paper itself: keeps a press off what is under it" },
	{ "^FL_Tour%..*Dark%d$", "the dark of the tour: the lit thing answers", "sight" },
	{ "%.Figure$", "is turned, not pressed" },
	{ "^FL_Hud%.", "a slot of the hotbar: the weapon answers" },
	{ "^FL_Touch", "the touch pad: every button of it does something at once" },
	{ "^FL_Prompt", "USE is held, and its bar fills" },
	{ "%.Knob$", "the dial: turns under the finger", "sound" },
	{ "^FL_Generator%..*%.Left$", "turns the dial for as long as it is held", "sound" },
	{ "^FL_Generator%..*%.Right$", "turns the dial for as long as it is held", "sound" },
	{ "%.Cord$", "the starter's cord: is pulled, and the motor answers", "sound" },
	{
		"%.Fuse%.Tile%d+$",
		"what a controller goes to; a finger presses the clear Over on top of it",
		"both",
		"touch",
	},
}

--[[ Screens too narrow for these two pages, a phone held upright and half an iPad: the workbench is laid out for a wide
     one, and so is the foot of LOADOUTS. The game itself is only played lying down. ]]
if DEVICE.w < 700 then
	table.insert(KNOWN, { "^FL_Gunsmith%..*cannot be pressed" })
	table.insert(KNOWN, { "^FL_Loadouts%..*cannot be pressed" })
end

-- What lies in the gunsmith's drawer is dragged to the gun.
local CARRIED = "%.Compartment%d+$"

-- ── what is heard ───────────────────────────────────────────────────────────

local heard = {}
do
	local play = UiSound.play
	UiSound.play = function(definition, ...)
		if AudioConfig.isConfigured(definition) then
			local name = "?"
			for _, bank in { "UI", "Generator", "Dial", "Crank", "Fuse", "Echo" } do
				for id, each in AudioConfig[bank] or {} do
					if each == definition then
						name = id
					end
				end
			end
			table.insert(heard, name)
		end
		return play(definition, ...)
	end
end

-- ── what is seen ────────────────────────────────────────────────────────────

local LOOKS = {
	"BackgroundColor3",
	"BackgroundTransparency",
	"TextColor3",
	"TextTransparency",
	"ImageColor3",
	"ImageTransparency",
	"Rotation",
	"Text",
}
local HAS = {
	Text = { TextLabel = true, TextButton = true, TextBox = true },
	Image = { ImageLabel = true, ImageButton = true, ViewportFrame = true },
}

--[[ How everything looks that is drawn where a button is: its own pieces, and what lies under or over it and is no
     larger than it. { [object .. property] = value }. ]]
local ids, last = {}, 0
local function look(gui, button)
	local out = {}
	ui.settle()
	local own = ui.layout.of[button]
	if not own then
		return out
	end
	for _, item in pieces(gui) do
		local box, object = item.box, item.object
		local wide = math.min(box.x + box.w, own.x + own.w) - math.max(box.x, own.x)
		local high = math.min(box.y + box.h, own.y + own.h) - math.max(box.y, own.y)
		local inside = object == button or object:IsDescendantOf(button)
		if inside or (wide > 0 and high > 0 and wide * high > box.w * box.h * 0.5) then
			if not ids[object] then
				last += 1
				ids[object] = last .. "_"
			end
			local function note(name: string, value: any)
				out[ids[object] .. name] = tostring(value)
			end
			note("at", string.format("%.1f %.1f %.1f %.1f", box.x, box.y, box.w, box.h))
			for _, name in LOOKS do
				local class = object.ClassName
				local fits = if string.sub(name, 1, 4) == "Text"
					then HAS.Text[class]
					elseif string.sub(name, 1, 5) == "Image" then HAS.Image[class]
					else true
				if fits then
					note(name, object[name])
				end
			end
			for _, child in object:GetChildren() do
				if child:IsA("UIStroke") then
					note("stroke", child.Color)
					note("strokeT", child.Transparency)
				elseif child:IsA("UIScale") then
					note("scale", child.Scale)
				end
			end
		end
	end
	return out
end

-- What is different in the third that was the same in the first two.
local function changed(a, b, c)
	local out, any = {}, false
	for key, value in c do
		if a[key] == b[key] and b[key] ~= value then
			out[key] = value
			any = true
		end
	end
	return any, out
end

-- ── the pages ───────────────────────────────────────────────────────────────

local BOOK = loadchunk(readfile(CFG.here .. "/buttons_pages.luau"), "=buttons_pages")()
local PAGES = BOOK.pages

-- Everything shut, as far as it can be.
local function shut()
	for _, name in Registry.getRegisteredNames() do
		local each = Registry.find(name)
		if
			name ~= "MainMenuController"
			and type(each) == "table"
			and type(each.isOpen) == "function"
			and type(each.close) == "function"
		then
			local ok, open = pcall(each.isOpen, each)
			if ok and open then
				pcall(each.close, each)
			end
		end
	end
	run(0.5)
end

-- Not somewhere the last page's pointer would light something.
local function away()
	if not DEVICE.touch and not DEVICE.pad then
		input.move(2, DEVICE.h * 0.5)
	elseif DEVICE.pad then
		game:GetService("GuiService").SelectedObject = nil
	end
	step(2)
end

local function screens()
	local out = {}
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			table.insert(out, gui)
		end
	end
	return out
end
local function whatIsUp(): string
	local names = {}
	for _, gui in screens() do
		for _, object in gui:GetDescendants() do
			if object:IsA("GuiButton") and shown(object) then
				table.insert(names, gui.Name)
				break
			end
		end
	end
	table.sort(names)
	return table.concat(names, " ")
end

-- ── every button ────────────────────────────────────────────────────────────

local done: { [string]: boolean } = {}
local kinds: { [string]: number } = {}
local seen: { [string]: boolean } = {} -- the screens that were up
local covered: { [string]: string } = {}
local count, left = 0, {}
local missing = { sight = 0, sound = 0 }

local function nameOf(object): string
	local name = pathOf(object)
	-- Those that are told apart by nothing but what they say or where they stand.
	local twins, at = 0, 0
	for _, other in object.Parent:GetChildren() do
		if other.Name == object.Name and other.ClassName == object.ClassName then
			twins += 1
			if other == object then
				at = twins
			end
		end
	end
	return if twins > 1 then name .. "#" .. at else name
end

--[[ Where a press on it lands: scrolls the lists round it, and answers x, y, or nil and what is in the way. ]]
local function place(object): (number?, any)
	ui.settle()
	local at = object.Parent
	while at and at ~= playerGui do
		if at:IsA("ScrollingFrame") then
			local box, list = ui.layout.of[object], ui.layout.of[at]
			if box and list and list.canvas then
				local up, down = box.y - list.y, (box.y + box.h) - (list.y + list.h)
				local before, after = box.x - list.x, (box.x + box.w) - (list.x + list.w)
				if up < -1 or down > 1 or before < -1 or after > 1 then
					input.scroll(
						at,
						if before < -1 then before elseif after > 1 then after else 0,
						if up < -1 then up elseif down > 1 then down else 0
					)
					step(2)
					ui.settle()
				end
			end
		end
		at = at.Parent
	end
	local item = ui.item(object)
	if not item or item.box.w <= 0 or item.box.h <= 0 then
		return nil, "it has no size"
	end
	local box = item.box
	local x, y = box.x + box.w / 2, box.y + box.h / 2
	if item.turn then
		local m = item.turn
		x, y = m[1] * x + m[3] * y + m[5], m[2] * x + m[4] * y + m[6]
	else
		local cut = ui.layout.meet(item.clip, { box.x, box.y, box.w, box.h })
		if cut[3] <= 1 or cut[4] <= 1 then
			return nil, "it is outside its list or the glass"
		end
		x, y = cut[1] + cut[3] / 2, cut[2] + cut[4] / 2
	end
	local taker = input.owner(x, y, if DEVICE.touch then "touch" else "mouse")
	if taker ~= object then
		return nil, "under " .. pathOf(taker)
	end
	return x, y
end

local function sheets(): any
	return playerGui:FindFirstChild("PressSheet", true)
end

local function own(name: string, object: any?): (string?, string?)
	if object and object:FindFirstChild("Up") and object:FindFirstChild("Down") then
		return "the row of a slider: its - and + are what is pressed", "both"
	end
	for _, each in OWN do
		if string.find(name, each[1]) and (each[4] ~= "touch" or DEVICE.touch) then
			return each[2], each[3] or "both"
		end
	end
	return nil, nil
end

local function say(name: string, what: string)
	if OFF then
		table.insert(left, name .. ": " .. what)
	else
		fail("%s: %s", name, what)
	end
end

local GuiService = game:GetService("GuiService")
local A = Enum.KeyCode.ButtonA

--[[ One button, held and let go twice: once with the finger off it again, so that nothing comes of it, and once whole. ]]
local function press(gui, object, name: string, page: any)
	local why, which = own(name, object)
	if which == "both" then
		return false
	end
	local x, y = place(object)
	if not x then
		covered[name] = y
		return nil
	end
	covered[name] = nil
	count += 1
	-- Over it first, for as long as a hover takes to settle.
	if DEVICE.pad then
		GuiService.SelectedObject = object
	elseif not DEVICE.touch then
		input.move(x, y)
	end
	run(0.35)
	if not shown(object) then
		return nil
	end
	if DEVICE.pad and GuiService.SelectedObject ~= object then
		-- The page has put the selection somewhere else, as it would for a player's stick.
		covered[name], count = "the page takes the selection away from it", count - 1
		return nil
	end
	local a = look(gui, object)
	run(0.12)
	local b = look(gui, object)
	if DEVICE.pad then
		input.keyDown(A)
	else
		input.down(x, y)
	end
	step(3)
	local c = look(gui, object)
	local sees, what = changed(a, b, c)
	local sheet = object:FindFirstChild("PressSheet")
	local how = if sheet then "goes dark" else "in its own way"
	local function judge()
		if not sees then
			how = "NOTHING SEEN"
			if which ~= "sight" then
				missing.sight += 1
				say(name, "nothing shows that it is held")
			end
		end
	end
	if sheet then
		-- Where it belongs, and no hindrance to the finger that is on its way up.
		local box, whole = ui.layout.of[sheet], ui.layout.of[object]
		expect(
			box
				and box.w > 4
				and box.h > 4
				and (
					sheet.Rotation ~= 0
					or box.x >= whole.x - 3
						and box.y >= whole.y - 3
						and box.x + box.w <= whole.x + whole.w + 3
						and box.y + box.h <= whole.y + whole.h + 3
				),
			"%s: the dark lies beside the button",
			name
		)
		if not DEVICE.pad then
			local taker = input.owner(x, y, if DEVICE.touch then "touch" else "mouse")
			expect(taker == object, "%s: the dark takes the press", name)
		end
		expect(not sheet.Active, "%s: the dark is Active", name)
	end
	if X.shots and page and not page.shot and sheet then
		page.shot = true
		SHOT("held_" .. page.name)
	end
	local from
	if DEVICE.pad then
		judge()
		from = #heard
		input.keyUp(A)
	else
		-- Off it, and up: nothing has been pressed. (What can be carried off is only held.)
		if not string.find(name, CARRIED) then
			for i = 1, 4 do
				input.move(x + 40 * i, y)
				step()
			end
			input.move(2, DEVICE.h * 0.5)
		end
		if sheet then
			expect(
				object:FindFirstChild("PressSheet") == nil or DEVICE.touch,
				"%s: still dark with the pointer off it",
				name
			)
		end
		input.up()
		run(0.35)
		if object.Parent and shown(object) then
			local d = look(gui, object)
			local back, stuck = false, nil
			for key, value in what do
				if d[key] ~= value then
					back = true
				elseif not DEVICE.touch then
					-- (A finger that has been on something leaves it lit, as if a mouse were over it.)
					stuck = key
				end
			end
			-- What the pointer lights as it comes is no answer to a press.
			sees = sees and back
			if stuck then
				say(name, "still looks held after it (" .. string.gsub(stuck, "^[%d_]+", "") .. ")")
			end
		end
		judge()
		x, y = place(object)
		if not x then
			-- It has shown that it is held, and is gone or covered now: there is nothing left to press.
			print(string.format("  %s: %s, and then not to be pressed: %s", name, how, tostring(y)))
			return true
		end
		if not DEVICE.touch then
			input.move(x, y)
			run(0.1)
		end
		input.down(x, y)
		run(0.07)
		from = #heard
		input.up()
	end
	run(0.15)
	local cue = heard[from + 1]
	if not cue and which ~= "sound" then
		missing.sound += 1
		say(name, "makes no sound")
	end
	expect(sheets() == nil, "%s: a dark sheet stays behind", name)
	if X.v or X.list then
		print(string.format("  %s: %s, %s", name, how, table.concat(heard, " ", from + 1, #heard)))
	end
	return true
end

-- Tabs after what is on the page they lead away from, and the ways out after those.
local LAST = { "Tab", "%.Nav%.", "%.Back$", "%.Close$", "%.Hide", "%.Leave", "%.Cancel$", "%.PickBack$" }

-- All that can be pressed now and was not yet.
local function candidates()
	local out = {}
	local w, h = ui.viewport()
	ui.settle()
	for _, gui in screens() do
		for _, object in gui:GetDescendants() do
			if
				object:IsA("GuiButton")
				and object.Active
				and shown(object)
				and (not DEVICE.pad or object.Selectable)
			then
				seen[gui.Name] = true
				local box = ui.layout.of[object]
				local name = nameOf(object)
				if box and not done[name] and not (box.w >= w * 0.9 and box.h >= h * 0.9) then
					local kind = string.gsub(name, "[%d#]+", "")
					-- The rows of a list are one kind, whatever they are called.
					if object.Parent:IsA("ScrollingFrame") then
						kind = string.gsub(pathOf(object.Parent), "%d+", "") .. ".*"
					end
					-- What leads away comes last, or half of a page is never seen.
					local turn = 1
					for index, each in LAST do
						if string.find(name, each) then
							turn = index + 1
						end
					end
					table.insert(
						out,
						{ gui = gui, object = object, name = name, kind = kind, turn = turn, at = #out }
					)
				end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.turn ~= b.turn then
			return a.turn < b.turn
		end
		return a.at < b.at
	end)
	return out
end

local function walk(page)
	local opened = pcall(shut)
	local ok, message = pcall(page.open)
	if not expect(ok, "%s does not open: %s", page.name, tostring(message)) then
		return
	end
	run(page.wait or 1.5)
	if X.shots then
		SHOT(page.name)
	end
	-- What has all been pressed already on a page before this one, over which it came up by itself.
	local once = false
	for _, gui in screens() do
		if gui.Name ~= "FL_MainMenu" and gui.Name ~= "FL_PeopleButton" and gui.Name ~= "FL_PauseButton" then
			for _, object in gui:GetDescendants() do
				once = once or object:IsA("GuiButton") and shown(object) and done[nameOf(object)] == true
			end
		end
	end
	local before = count
	local up, fresh, tries = whatIsUp(), true, 0
	while tries < 400 do
		tries += 1
		local pressed = false
		for _, each in candidates() do
			if
				(kinds[each.kind] or 0) >= (not X.kinds and page.kinds or KINDS)
				or (page.leave and string.find(each.name, page.leave))
			then
				done[each.name] = true
				continue
			end
			local answer = press(each.gui, each.object, each.name, page)
			if answer ~= nil then
				done[each.name] = true
			end
			if answer then
				kinds[each.kind] = (kinds[each.kind] or 0) + 1
				pressed, fresh = true, false
				break
			end
		end
		run(0.3)
		if not pressed then
			if fresh then
				break
			end
			-- Once more from the start: something may have been behind what a press opened.
			fresh = true
			away()
			shut()
			pcall(page.open)
			run(page.wait or 1.5)
			up = whatIsUp()
		elseif whatIsUp() ~= up then
			away()
			shut()
			pcall(page.open)
			run(page.wait or 1.5)
			up = whatIsUp()
			fresh = true
		end
	end
	expect(tries < 400, "%s never comes to an end", page.name)
	print(string.format("%s: %d buttons", page.name, count - before))
	if count == before and not page.none and not once then
		expect(OFF, "%s has something to press", page.name)
	end
	away()
	shut()
	if page.after then
		page.after()
	end
end

local function wanted(page): boolean
	if not X.only then
		return true
	end
	for part in string.gmatch(X.only, "[^,]+") do
		-- With a * at its end every page that begins so.
		local stem = string.match(part, "^(.*)%*$")
		if part == page.name or stem and string.sub(page.name, 1, #stem) == stem then
			return true
		end
	end
	return false
end

BOOK.begin()

-- What is not on the list and opens all the same.
if not X.only then
	local listed = {}
	for _, page in PAGES do
		for _, name in page.of or {} do
			listed[name] = true
		end
	end
	for _, name in Registry.getRegisteredNames() do
		local each = Registry.find(name)
		if
			not listed[name]
			and not BOOK.no[name]
			and type(each) == "table"
			and type(each.open) == "function"
			and type(each.close) == "function"
			and type(each.isOpen) == "function"
		then
			table.insert(PAGES, 1, {
				name = name,
				none = true,
				open = function()
					BOOK.menu()
					each:open()
				end,
			})
			print("NOT ON THE LIST: " .. name)
		end
	end
end

for _, page in PAGES do
	if wanted(page) then
		walk(page)
	end
end

for name, why in covered do
	if not done[name] then
		print(string.format("NEVER REACHED %s (%s)", name, why))
		-- Nothing of another page: something of its own lies over it, and a finger never gets to it.
		local screen = string.match(name, "^[%w_]+")
		expect(
			OFF or screen == "FL_MainMenu" or string.find(why, "under " .. screen, 1, true) == nil,
			"%s cannot be pressed: %s",
			name,
			why
		)
	end
end
if not X.only then
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and not seen[gui.Name] then
			local buttons = 0
			for _, object in gui:GetDescendants() do
				if object:IsA("GuiButton") and object.Active and not own(pathOf(object), object) then
					buttons += 1
				end
			end
			if buttons > 0 then
				print(string.format("NEVER UP %s (%d buttons)", gui.Name, buttons))
			end
		end
	end
end
table.sort(left)
for _, each in left do
	print("LEFT " .. each)
end
print(string.format("%d buttons: %d not seen, %d not heard", count, missing.sight, missing.sound))
