-- The PARTY page with a party of three and one more on the server, and the host's strip under the modes.
-- host=1: this player is the host (NIGHTOWL_77's own screen); without it NIGHTOWL_77 is somebody else.
local mine = CFG.extra.host == "1"
guns()
menu()
local names = if mine then { "WICK", "BRICKLAYER", "MOTH" } else { "NIGHTOWL_77", "BRICKLAYER", "MOTH" }
for index, name in names do
	local other = E.addPlayer(name, 2000 + index, name)
	other:SetAttribute(PA.LeftMatch, false)
end
run(0.5)
hear("PartyState", {
	inParty = true, host = if mine then me.Name else "NIGHTOWL_77",
	members = if mine then { me.Name, "WICK", "BRICKLAYER" } else { "NIGHTOWL_77", me.Name, "BRICKLAYER" },
	ready = { if mine then "WICK" else me.Name }, invited = {}, mode = "Classic", code = "WALLY7",
})
Registry.find("PlayController"):openAt("Create")
run(2)
SHOT("today")

local UITheme = require(moduleAt("shared/Config/UITheme"))
local Widgets = require(moduleAt("client/UI/Widgets"))
local PartyFace = require(moduleAt("client/UI/PartyFace"))
local C, FONT, TEXT, SHAPE, PANEL = UITheme.Color, UITheme.Font, UITheme.TextSize, UITheme.Shape, UITheme.Panel
local gui = playerGui.FL_Play
local modes = gui:FindFirstChild("Modes", true)
local list = gui:FindFirstChild("Others", true)
local panel = modes.Parent
local touch = DEVICE.touch

-- No pictures of real accounts: the game's own letter on its plate.
for _, each in gui:GetDescendants() do
	if each.Name == "Picture" and each:IsA("ImageLabel") then
		each.Visible = false
		each.Parent.Letter.Visible = each.Parent.Letter.Text ~= "+"
		if each.Parent.Letter.Text == "T" then
			each.Parent.Letter.Text = if mine then "N" else "W"
		end
		each.Parent.Letter.TextSize = if touch then 26 else 34
	end
end

local top = modes.Position.Y.Offset + modes.Size.Y.Offset + (if touch then 4 else 12)
local strip = Widgets.frame(panel, "Evening", C.Panel, 1)
local tall = if touch then 20 + 50 else 22 + 3 * 42
strip.Position = UDim2.new(modes.Position.X.Scale, modes.Position.X.Offset, 0, top)
strip.Size = UDim2.new(modes.Size.X.Scale, modes.Size.X.Offset - 6, 0, tall)
run(0.1)

local by = Widgets.label(strip, "By", FONT.Heading, TEXT.Small, C.TextSecondary)
by.Position = UDim2.fromOffset(2, 0)
by.Size = UDim2.fromOffset(44, 18)
by.Text = "SET BY"
local crown = PartyFace.new(strip, "Crown", 48)
crown.frame.Position = UDim2.fromOffset(6, -15)
crown.plate.Visible = false
crown.crown.Visible = true
crown.crown.Position = UDim2.fromOffset(43, 24)
local who = Widgets.label(strip, "Who", FONT.Heading, TEXT.Small, C.AccentBright)
who.Position = UDim2.fromOffset(62, 0)
who.Size = UDim2.fromOffset(200, 18)
who.Text = if mine then "YOU" else "NIGHTOWL_77"

local function tile(x, xo, w, wo, y, h, text, lit, more)
	local b = Widgets.button(strip, text)
	b.Position = UDim2.new(x, xo, 0, y)
	b.Size = UDim2.new(w, wo, 0, h)
	b.BackgroundColor3 = C.PanelRaised
	b.BackgroundTransparency = PANEL.RaisedFill
	Widgets.edge(b, SHAPE.Row, if lit then C.Accent else nil)
	local label = Widgets.label(b, "Label", FONT.Heading, if more then TEXT.Large else TEXT.Body, if lit then C.AccentBright else C.TextDim)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = text
	label.Size = UDim2.fromScale(1, 1)
	if more then
		local head = Widgets.label(b, "Head", FONT.Heading, TEXT.Small, C.TextSecondary)
		head.TextXAlignment = Enum.TextXAlignment.Center
		head.Size = UDim2.new(1, 0, 0, 16)
		head.Position = UDim2.fromOffset(0, 5)
		head.Text = more
		label.Position = UDim2.fromOffset(0, 18)
		label.Size = UDim2.new(1, 0, 1, -21)
	end
end

if touch then
	for index, each in { { "MAP", "CLINTON" }, { "HOW HARD", "HARD" }, { "RULE", "TREASURE NIGHT" } } do
		tile((index - 1) / 3, if index > 1 then 2 else 0, 1 / 3, -4, 22, 48, each[2], true, each[1])
	end
else
	local rows = {
		{ "MAP", "CLINTON", { "VOTE", 0.72 }, { "ZOMBIEVILLE", 1.12 }, { "CLINTON", 0.95 }, { "CROSSROADS", 1.12 }, { "BACKROOMS", 1.09 } },
		{ "HOW HARD", "HARD", { "VOTE", 0.72 }, { "EASY", 1.07 }, { "MEDIUM", 1.07 }, { "HARD", 1.07 }, { "DEVIL", 1.07 } },
		{ "RULE", "TREASURE NIGHT", { "DRAWN", 0.9 }, { "NONE", 0.8 }, { "THE HUNT", 1.05 }, { "TREASURE NIGHT", 1.5 }, { "MORE", 0.75 } },
	}
	for index, row in rows do
		local y = 24 + (index - 1) * 42
		local head = Widgets.label(strip, "Head", FONT.Heading, TEXT.Small, C.TextSecondary)
		head.Position = UDim2.fromOffset(2, y)
		head.Size = UDim2.fromOffset(62, 36)
		head.Text = row[1]
		local room = strip.AbsoluteSize.X / (strip.AbsoluteSize.Y / tall) - 64
		local x = 64
		for at = 3, #row do
			local w = room * row[at][2] / 5
			tile(0, x, 0, w - (if at == #row then 0 else 5), y, 36, row[at][1], row[at][1] == row[2])
			x += w
		end
	end
end
local down = tall + (if touch then 4 else 8)
list.Position += UDim2.fromOffset(0, down)
list.Size -= UDim2.fromOffset(0, down)
run(0.3)
SHOT("strip")
