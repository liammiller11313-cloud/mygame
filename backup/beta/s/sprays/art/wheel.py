# the copy's wheel gets its new tab: only in this folder's copy of the project, never in the project itself
import re
p='/tmp/claude-0/s/685061719814/scratchpad/beta/s/sprays/tree/src/client/UI/CalloutWheel.lua';s=open(p).read()
def r(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a); s=s.replace(a,b)
r('local SAY = "LET GO\\nTO SAY IT"','local SAY = "LET GO\\nTO SPRAY IT"\nlocal TILE = 84\nlocal RX, RY = 186, 134')
r("	for index, phrase in PHRASES do\n		local around","""	for tab, word in { "WORDS", "PICTURES" } do
		local on = tab == 2
		local frame = Widgets.frame(wheel, "Tab" .. tab, if on then COLOR.Accent else COLOR.Panel, if on then 0 else REST)
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromOffset(if on then 62 else -62, -(RY + TILE / 2 + 34))
		frame.Size = UDim2.fromOffset(116, WHEEL.PlateHeight)
		Widgets.round(frame, SHAPE.Row)
		Widgets.stroke(frame, if on then COLOR.AccentBright else COLOR.BorderBright, if on then EDGE_LIT else EDGE)
		local label = Widgets.label(frame, "Words", FONT.Heading, TEXT.Body, if on then COLOR.Background else COLOR.TextPrimary)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.Text = word
	end
	for index, phrase in PHRASES do
		local around""")
r("* WHEEL.RadiusX","* RX"); r("-math.cos(around) * WHEEL.RadiusY","-math.cos(around) * RY")
r("""		local width =
			math.ceil(TouchLayout.textWidth(phrase.label, TEXT.Body, FONT.Heading) + WHEEL.PlatePad * 2)""","		local width = TILE")
r("UDim2.fromOffset(width, WHEEL.PlateHeight)","UDim2.fromOffset(TILE, TILE)")
r("Widgets.round(frame, SHAPE.Row)\n		-- Not","Widgets.round(frame, SHAPE.Tile)\n		-- Not")
r("		label.Text = phrase.label\n","""		label.Text = ""
		local picture = Instance.new("ImageLabel")
		picture.BackgroundTransparency = 1
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.5)
		picture.Size = UDim2.fromOffset(TILE - 8, TILE - 8)
		picture.Image = "rbxassetid://9900" .. index
		picture.Parent = frame
""")
open(p,'w').write(s)
