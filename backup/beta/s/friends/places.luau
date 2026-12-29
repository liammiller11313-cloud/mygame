-- The phone's pad in a round, with the page BUTTON PLACES over it (page=1), or alone.
menu()
round({ wave = 3 })
run(0.5)
for _, each in playerGui:GetDescendants() do
	if each:IsA('TextLabel') and each.Text == 'TESTER' then each.Text = 'WICK' end
	if each:IsA('TextLabel') and each.Text == 'LAMPLIGHTER_XL' then each.Text = 'MOTH' end
end
if CFG.extra.page ~= "1" then
	SHOT("pad")
	return
end
local UITheme = require(moduleAt("shared/Config/UITheme"))
local Widgets = require(moduleAt("client/UI/Widgets"))
local C, FONT, TEXT, SHAPE, PANEL = UITheme.Color, UITheme.Font, UITheme.TextSize, UITheme.Shape, UITheme.Panel
local tablet = DEVICE.w > 1000 or string.find(DEVICE.name or "", "ipad") ~= nil
local order = 0
for _, gui in playerGui:GetChildren() do
	if gui:IsA("ScreenGui") then
		order = math.max(order, gui.DisplayOrder)
	end
end
local gui = Instance.new("ScreenGui")
gui.Name = "FL_ButtonPlaces"
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None
gui.DisplayOrder = order + 1
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui
local dark = Widgets.frame(gui, "Dark", C.Background, 0.2)
dark.Size = UDim2.fromScale(1, 1)
for _, each in playerGui:GetChildren() do
	if each:IsA("ScreenGui") and string.find(each.Name, "Touch") then
		print("pad", each.Name)
		each.DisplayOrder = order + 2
	end
end
local box = Widgets.frame(gui, "Page", C.Panel, PANEL.Transparency)
Widgets.edge(box, SHAPE.Panel or 18)
box.Position = if tablet then UDim2.fromOffset(60, 200) else UDim2.fromOffset(112, 74)
box.Size = if tablet then UDim2.fromOffset(470, 270) else UDim2.fromOffset(400, 236)
Widgets.grime(box)
if tablet then
	local big = Instance.new("UIScale")
	big.Scale = 1.6
	big.Parent = box
	box.Position = UDim2.fromOffset(50, 150)
end
local title = Widgets.label(box, "Title", FONT.Sign, 36, C.TextPrimary)
title.Position = UDim2.fromOffset(20, 14)
title.Size = UDim2.new(1, -40, 0, 40)
title.Text = "BUTTON PLACES"
local line = Widgets.glow(box, "Line")
line.Position = UDim2.fromOffset(0, 62)
local say = Widgets.label(box, "Say", FONT.Heading, 24, C.AccentBright)
say.Position = UDim2.fromOffset(20, 80)
say.Size = UDim2.new(1, -40, 0, 34)
say.Text = if tablet then "MOVE ALL OF THEM" else "TAP ONE, THEN ANOTHER"
local function key(text, x, y, w, h, loud, size)
	local b = Widgets.button(box, text)
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(w, h)
	b.BackgroundColor3 = if loud then C.Accent else C.PanelRaised
	b.BackgroundTransparency = if loud then 0 else PANEL.ActionFill
	Widgets.edge(b, SHAPE.Row, if loud then C.Accent else nil)
	local label = Widgets.label(b, "Label", FONT.Heading, size or TEXT.Large, if loud then C.Background else C.TextPrimary)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = text
end
if tablet then
	key("HIGHER", 20, 128, 210, 56, true, 24)
	key("LOWER", 240, 128, 210, 56, false, 24)
	key("RESET", 20, 200, 100, 48)
	key("DONE", 350, 200, 100, 48)
else
	local small = Widgets.label(box, "Small", FONT.Body, TEXT.Body, C.TextSecondary)
	small.Position = UDim2.fromOffset(20, 114)
	small.Size = UDim2.new(1, -40, 0, 26)
	small.Text = "JUMP and AIM change places."
	key("RESET", 20, 164, 110, 50)
	key("DONE", 220, 164, 160, 50, true)
end
run(0.4)
SHOT("page")
