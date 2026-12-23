--!nonstrict
--[[
	KeyCap — what to press, drawn: a key, a controller's button, or the touch pad's
	own picture.

		local cap = KeyCap.new(parent, 40)
		local wide = cap:show(KeyCap.of("Shove", scheme))

	For whatever tells a player how to do a thing: a tip (UI/LessonController) and the
	HOW TO PLAY page (UI/BriefController). Which key it is comes off the live keymap by
	way of UI/Glyph, so a verb moved in SETTINGS is drawn where it was moved to, and
	nothing here knows what any verb ships on.

	Three shapes, because a hand knows them apart before the eye has read anything: a
	key is a square with soft corners, a controller's button is round, and a button on
	the glass is the circle it is there, with the same picture in it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local Glyph = require(script.Parent.Glyph)
local PadGlyph = require(script.Parent.PadGlyph)
local TouchLayout = require(script.Parent.TouchLayout)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local SHAPE = UITheme.Shape

--[[ What the short names mean, for whoever has never seen them: a player who knows calls
     it LMB, and R3 is written on no controller at all. The wheel and the sticks can be
     turned and pushed as well, so those say that it is the press. ]]
local SPOKEN: { [string]: string } = {
	LMB = "LEFT CLICK",
	RMB = "RIGHT CLICK",
	MMB = "PRESS WHEEL",
	L3 = "PRESS L STICK",
	R3 = "PRESS R STICK",
}

-- Of the cap: the type, the room either side of it, and a picture's share of it.
local TYPE = 0.45
local AIR = 0.24
local PICTURE = 0.62
-- How see-through its face is at rest.
local FACE = 0.1
--[[ The tick over it, as two strokes in hundredths of the cap: where the middle of each is,
     how long, how thick, and how it is turned. ]]
local TICK = { { 36, 58, 32, 11, 45 }, { 58, 49, 56, 11, -48 } }

-- What stands on a cap: words, or a PadGlyph's name.
export type Sign = { words: string, picture: string?, round: boolean }

local KeyCap = {}
local Cap = {}
Cap.__index = Cap

--[[ The key or button `action` is on for somebody playing with `scheme`, by its name, or ""
     for none. A D-pad's arrow says whose it is, where Glyph can say so. ]]
function KeyCap.words(action: string, scheme: string): string
	local words = Glyph.forAction(action, scheme)
	if words == "" or words == "?" then
		return ""
	end
	if scheme == "Gamepad" and typeof((Glyph :: any).spelled) == "function" then
		words = (Glyph :: any).spelled(words)
	end
	return SPOKEN[words] or words
end

--[[ What to draw for `action`: its key, or with a finger its picture on the pad. `picture`
     is drawn in place of the pad's own there, for what is not a button of its (the medkit's
     tile), and for a verb with no key at all. Nil when there is nothing to draw. ]]
function KeyCap.of(action: string?, scheme: string, picture: string?): Sign?
	if scheme ~= "Touch" and action then
		local words = KeyCap.words(action, scheme)
		if words ~= "" then
			return { words = words, picture = nil, round = scheme == "Gamepad" }
		end
	end
	local name = if picture and PadGlyph.has(picture) then picture else nil
	if not name and scheme == "Touch" then
		name = PadGlyph.forAction(action or "")
	end
	return if name then { words = "", picture = name, round = true } else nil
end

-- A cap with nothing on it, `size` reference px tall, at the left end of its parent's middle.
function KeyCap.new(parent: Instance, size: number)
	local frame = Widgets.frame(parent, "Cap", COLOR.PanelRaised, FACE)
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.fromScale(0, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	local label = Widgets.label(frame, "Key", FONT.Heading, math.floor(size * TYPE + 0.5), COLOR.TextPrimary)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	local function middle(name: string, share: number): Frame
		local box = Widgets.frame(frame, name, COLOR.PanelRaised, 1)
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		box.Size = UDim2.fromOffset(size * share, size * share)
		return box
	end
	local tick = middle("Tick", 1)
	tick.Visible = false
	local strokes = {}
	for index, stroke in TICK do
		local part = Widgets.frame(tick, "Stroke", COLOR.Background, 0)
		part.AnchorPoint = Vector2.new(0.5, 0.5)
		part.Position = UDim2.fromScale(stroke[1] / 100, stroke[2] / 100)
		part.Size = UDim2.fromScale(stroke[3] / 100, stroke[4] / 100)
		part.Rotation = stroke[5]
		Widgets.round(part)
		strokes[index] = part
	end
	return setmetatable({
		frame = frame,
		stroke = Widgets.edge(frame, SHAPE.Piece, COLOR.TextSecondary),
		label = label,
		box = middle("Picture", PICTURE),
		tick = tick,
		strokes = strokes,
		size = size,
		shown = nil :: string?, -- the picture's name
		glyph = nil :: any,
	}, Cap)
end

-- Puts a sign on it, as wide as the sign needs. Returns how wide that is.
function Cap:show(sign: Sign): number
	if self.shown ~= sign.picture then
		if self.glyph then
			self.glyph:destroy()
			self.glyph = nil
		end
		self.shown = sign.picture
		if sign.picture then
			self.glyph = PadGlyph.build(self.box, sign.picture, self.size * PICTURE)
			if self.glyph then
				self.glyph:setColor(COLOR.TextPrimary)
				self.glyph:setVisible(true)
			end
		end
	end
	self.label.Text = sign.words
	Widgets.round(self.frame, if sign.round then nil else SHAPE.Piece)
	self:setEdge(if sign.picture then COLOR.BorderBright else COLOR.TextSecondary)
	self:setDone(false)
	local wide = self.size
	if sign.words ~= "" then
		local ink = TouchLayout.textWidth(sign.words, self.label.TextSize, FONT.Heading)
		wide = math.max(math.ceil(ink + self.size * AIR * 2), wide)
	end
	self.frame.Size = UDim2.fromOffset(wide, self.size)
	return wide
end

-- The line round it: a warning's is red.
function Cap:setEdge(color: Color3)
	self.stroke.Color = color
end

-- The tick, bright, in place of what was on it; and back.
function Cap:setDone(done: boolean)
	self.frame.BackgroundColor3 = if done then COLOR.AccentBright else COLOR.PanelRaised
	self.tick.Visible = done
	self.label.Visible = not done
	self.box.Visible = not done
end

-- How see-through the whole of it is on its way in or out: 0 as it rests, 1 gone.
function Cap:setFade(clear: number)
	self.frame.BackgroundTransparency = FACE + (1 - FACE) * clear
	self.stroke.Transparency = clear
	self.label.TextTransparency = clear
	for _, part in self.strokes do
		part.BackgroundTransparency = clear
	end
	if self.glyph then
		self.glyph:setFade(clear)
	end
end

return KeyCap
