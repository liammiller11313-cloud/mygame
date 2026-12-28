--[[
	engine — the test engine tested: layout, words, presses, lists, keys and a controller on screens made here, whose
	right answers are worked out by hand from Roblox's rules. When this fails, nothing else here can be believed.
]]

menu()
run(1)
-- A screen of our own over everything.
local screen = Instance.new("ScreenGui")
screen.Name = "Proof"
screen.IgnoreGuiInset = true
screen.DisplayOrder = 100000
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
expect(screen.AbsoluteSize == Vector2.new(800, 600), "a ScreenGui that was never drawn says 800 x 600")
screen.Parent = playerGui
expect(screen.ScreenInsets == Enum.ScreenInsets.DeviceSafeInsets, "IgnoreGuiInset is DeviceSafeInsets")

local function make(class: string, parent, values)
	local made = Instance.new(class)
	for name, value in values do
		made[name] = value
	end
	made.Parent = parent
	return made
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.02
end
local function stands(object, x: number, y: number, w: number, h: number, what: string)
	local p, s = object.AbsolutePosition, object.AbsoluteSize
	expect(
		near(p.X, x) and near(p.Y, y) and near(s.X, w) and near(s.Y, h),
		"%s: %.2f, %.2f  %.2f x %.2f, wanted %.2f, %.2f  %.2f x %.2f",
		what,
		p.X,
		p.Y,
		s.X,
		s.Y,
		x,
		y,
		w,
		h
	)
end
-- The corner of a screen that ignores the bar is 58 over Roblox's own zero.
local vw, vh = DEVICE.w - DEVICE.left - DEVICE.right, DEVICE.h - DEVICE.top - DEVICE.bottom
local top = -58

local cover = make("TextButton", screen, {
	Size = UDim2.fromScale(1, 1),
	Text = "",
	BackgroundColor3 = Color3.fromRGB(30, 34, 40),
	AutoButtonColor = false,
	Selectable = false,
})
local host = make(
	"Frame",
	cover,
	{ Size = UDim2.fromOffset(300, 240), Position = UDim2.fromOffset(20, 70), BackgroundTransparency = 1 }
)
run(0.1)
stands(screen, 0, top, vw, vh, "the screen")
stands(host, 20, top + 70, 300, 240, "offsets")

-- ── anchors, scales, limits ──
local half = make(
	"Frame",
	host,
	{ Size = UDim2.new(0.5, 10, 0.25, 0), Position = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(1, 1) }
)
local scale = make("UIScale", half, { Scale = 0.5 })
local inner = make("Frame", half, { Size = UDim2.new(0.5, 20, 0, 10), Position = UDim2.fromOffset(8, 4) })
run(0.1)
stands(half, 320 - 80, top + 310 - 30, 80, 30, "a UIScale shrinks towards the anchor")
stands(inner, 244, top + 282, 50, 5, "and what is in it: offsets by the scale, shares of the shrunken parent")
scale.Scale = 1
make("UIAspectRatioConstraint", half, { AspectRatio = 1 })
run(0.1)
stands(half, 320 - 60, top + 310 - 60, 60, 60, "an aspect ratio stays within the size")
half:Destroy()

-- ── a list, its padding, its order ──
local list = make("Frame", host, { Size = UDim2.fromOffset(200, 100) })
make(
	"UIPadding",
	list,
	{ PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingRight = UDim.new(0, 10) }
)
local layoutOf = make("UIListLayout", list, {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 5),
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	SortOrder = Enum.SortOrder.LayoutOrder,
})
local b = make("Frame", list, { Size = UDim2.fromOffset(40, 20), LayoutOrder = 2 })
local a = make("Frame", list, { Size = UDim2.new(0, 30, 1, 0), LayoutOrder = 1 })
local gone = make("Frame", list, { Size = UDim2.fromOffset(40, 20), LayoutOrder = 3, Visible = false })
run(0.1)
stands(a, 20 + 190 - 75, top + 76, 30, 94, "the first of a list, from the right")
stands(b, 20 + 190 - 40, top + 76, 40, 20, "and the second beside it")
expect(
	layoutOf.AbsoluteContentSize == Vector2.new(75, 94),
	"the list's own size is %s",
	tostring(layoutOf.AbsoluteContentSize)
)
gone.Visible = true
run(0.1)
stands(b, 20 + 190 - 85, top + 76, 40, 20, "one that is shown takes its place")
list.Size = UDim2.fromOffset(200, 0)
list.AutomaticSize = Enum.AutomaticSize.Y
a.Size = UDim2.fromOffset(30, 50)
run(0.1)
stands(list, 20, top + 70, 200, 56, "AutomaticSize grows round the tallest and the padding")
list:Destroy()

-- ── a grid ──
local field = make("Frame", host, { Size = UDim2.fromOffset(200, 100) })
make("UIGridLayout", field, {
	CellSize = UDim2.fromOffset(60, 20),
	CellPadding = UDim2.fromOffset(10, 5),
	SortOrder = Enum.SortOrder.LayoutOrder,
})
local cells = {}
for i = 1, 4 do
	cells[i] = make("Frame", field, { LayoutOrder = i, Size = UDim2.fromOffset(5, 5) })
end
run(0.1)
stands(cells[3], 20 + 140, top + 70, 60, 20, "three cells stand in a row of a grid")
stands(cells[4], 20, top + 70 + 25, 60, 20, "and the fourth under the first")
field:Destroy()

-- ── words ──
local TextService = game:GetService("TextService")
local label = make("TextLabel", host, {
	Size = UDim2.fromOffset(120, 30),
	Font = Enum.Font.Oswald,
	TextSize = 20,
	Text = "HOLD THE LINE UNTIL DAWN",
	TextXAlignment = Enum.TextXAlignment.Left,
})
run(0.1)
local one = TextService:GetTextSize(label.Text, 20, Enum.Font.Oswald, Vector2.new(9999, 100))
expect(one.Y == 20, "a line is as high as its TextSize (%d)", one.Y)
expect(
	label.TextBounds == one,
	"TextBounds %s and GetTextSize %s agree",
	tostring(label.TextBounds),
	tostring(one)
)
expect(not label.TextFits and one.X > 120, "it does not fit in 120 (%d)", one.X)
label.TextWrapped = true
run(0.1)
expect(
	label.TextBounds.Y == 40 and label.TextBounds.X <= 120,
	"wrapped it stands in two lines: %s",
	tostring(label.TextBounds)
)
label.TextScaled = true
run(0.1)
expect(label.TextFits and label.TextBounds.Y <= 30, "scaled it fits: %s", tostring(label.TextBounds))
local limit = make("UITextSizeConstraint", label, { MaxTextSize = 9 })
run(0.1)
expect(label.TextBounds.Y == 9, "and no larger than its limit: %s", tostring(label.TextBounds))
limit:Destroy()
label.TextScaled, label.TextWrapped = false, false
label.RichText = true
label.Text = '<font size="10">AB</font>&amp;<b>C</b>'
run(0.1)
expect(label.ContentText == "AB&C", "rich text without its marks: %s", label.ContentText)
label.AutomaticSize = Enum.AutomaticSize.X
label.Size = UDim2.fromOffset(0, 30)
run(0.1)
expect(
	near(label.AbsoluteSize.X, label.TextBounds.X),
	"AutomaticSize.X is as wide as the words (%.1f, %.1f)",
	label.AbsoluteSize.X,
	label.TextBounds.X
)
label:Destroy()

-- ── who gets a press ──
local log = {}
local under =
	make("TextButton", host, { Name = "Under", Size = UDim2.fromOffset(100, 60), Text = "UNDER", ZIndex = 1 })
under.Activated:Connect(function()
	table.insert(log, "under")
end)
make("TextLabel", under, { Size = UDim2.fromScale(1, 1), Text = "", BackgroundTransparency = 1 })
if not DEVICE.pad then
	tap(under)
	expect(log[1] == "under", "a button with a label on it is pressed")
	local sheet = make(
		"Frame",
		host,
		{ Name = "Sheet", Size = UDim2.fromOffset(100, 60), BackgroundTransparency = 1, ZIndex = 2 }
	)
	run(0.1)
	local x, y = ui.real(absolute(under))
	local taker = input.owner(x + 50, y + 30, if DEVICE.touch then "touch" else "mouse")
	if DEVICE.touch then
		-- The cover behind takes nothing either: the sheet is on top and is no part of it... but it stands in it.
		expect(
			taker == cover,
			"a finger on a clear sheet does not reach the button under it (%s)",
			pathOf(taker)
		)
	else
		expect(taker == under, "a mouse goes through a clear sheet (%s)", pathOf(taker))
	end
	sheet.Active = true
	expect(input.owner(x + 50, y + 30, "mouse") == sheet, "a sheet that is Active keeps it from both")
	sheet:Destroy()
	local other =
		make("ScreenGui", playerGui, { Name = "ProofOver", IgnoreGuiInset = true, DisplayOrder = 100001 })
	make("Frame", other, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	run(0.1)
	tap(under)
	expect(#log == 2, "a clear sheet of another screen lets it through")
	other:Destroy()
	-- Let go beside it: nothing.
	drag(under, 180, 0, 0.2)
	expect(#log == 2, "let go beside the button it does nothing")
end
under:Destroy()

-- ── a list that scrolls ──
local scroller = make("ScrollingFrame", host, {
	Size = UDim2.fromOffset(200, 100),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 4,
})
make("UIListLayout", scroller, { SortOrder = Enum.SortOrder.LayoutOrder })
local rows = {}
local pressed = {}
for i = 1, 6 do
	rows[i] = make(
		"TextButton",
		scroller,
		{ Name = "Row" .. i, Size = UDim2.new(1, 0, 0, 50), Text = "ROW " .. i, LayoutOrder = i }
	)
	rows[i].Activated:Connect(function()
		table.insert(pressed, i)
	end)
end
run(0.1)
expect(
	scroller.AbsoluteCanvasSize == Vector2.new(200, 300),
	"the canvas is as high as its rows: %s",
	tostring(scroller.AbsoluteCanvasSize)
)
if DEVICE.touch then
	drag(rows[2], 0, -60, 0.3)
	expect(#pressed == 0, "a finger that scrolls presses nothing")
	expect(near(scroller.CanvasPosition.Y, 60), "and the list follows it (%.1f)", scroller.CanvasPosition.Y)
elseif not DEVICE.pad then
	wheel(scroller, -1)
	expect(scroller.CanvasPosition.Y > 0, "the wheel scrolls (%.1f)", scroller.CanvasPosition.Y)
end
scroller.CanvasPosition = Vector2.new(0, 9999)
run(0.1)
expect(
	near(scroller.CanvasPosition.Y, 200),
	"the canvas stays in its window (%.1f)",
	scroller.CanvasPosition.Y
)
stands(rows[6], 20, top + 70 + 50, 200, 50, "the last row at the foot of it")
if not DEVICE.pad then
	tap(rows[1])
	expect(pressed[1] == 1, "a row that is scrolled away is brought back and pressed")
end

-- ── writing ──
local box = make("TextBox", host, {
	Size = UDim2.fromOffset(200, 50),
	Position = UDim2.fromOffset(0, 120),
	Text = "",
	PlaceholderText = "NAME",
})
local left = nil
box.FocusLost:Connect(function(entered: boolean)
	left = entered
end)
run(0.1)
if DEVICE.pad then
	box:CaptureFocus()
else
	tap(box)
end
expect(box:IsFocused(), "a press on a box is where the words go")
if DEVICE.touch then
	expect(game:GetService("UserInputService").OnScreenKeyboardVisible, "and the glass shows its keys")
end
type_("Wally")
expect(box.Text == "Wally", "what is typed is there: %s", box.Text)
key(Enum.KeyCode.Return)
expect(left == true and not box:IsFocused(), "ENTER ends it")
box:Destroy()

-- ── a controller ──
if DEVICE.pad then
	local GuiService = game:GetService("GuiService")
	GuiService.SelectedObject = rows[1]
	run(0.1)
	pad(Enum.KeyCode.DPadDown)
	expect(
		GuiService.SelectedObject == rows[2],
		"the D-pad goes one down (%s)",
		pathOf(GuiService.SelectedObject)
	)
	for _ = 1, 3 do
		pad(Enum.KeyCode.DPadDown)
	end
	expect(GuiService.SelectedObject == rows[5], "and on (%s)", pathOf(GuiService.SelectedObject))
	expect(near(scroller.CanvasPosition.Y, 150), "the list comes along (%.1f)", scroller.CanvasPosition.Y)
	pad(Enum.KeyCode.ButtonA)
	expect(pressed[#pressed] == 5, "A presses it")
	expect(walk(rows[2]) == 3, "the second is three presses away")
	GuiService.SelectedObject = nil
end

-- ── what throws ──
expect(not pcall(function()
	screen.Active = true
end), "a member the class does not have throws")
expect(not pcall(function()
	host.Size = 5
end), "a value of the wrong type throws")
expect(not pcall(function()
	return math.clamp(1, 3, 2)
end), "math.clamp with its ends crossed throws")

-- ── a screen that is turned ──
if DEVICE.left > 0 then
	local was = DEVICE
	local up = table.clone(DEVICE)
	up.w, up.h, up.left, up.right, up.top, up.bottom = was.h, was.w, 0, 0, 47, 34
	local heard = 0
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		heard += 1
	end)
	setDevice(up, true)
	run(0.2)
	stands(screen, 0, top, was.h, was.w - 81, "turned upright")
	setDevice(was, true)
	run(0.2)
	stands(screen, 0, top, vw, vh, "and back")
	expect(heard == 2, "AbsoluteSize was said to change %d times", heard)
end
SHOT("proof")
screen:Destroy()
