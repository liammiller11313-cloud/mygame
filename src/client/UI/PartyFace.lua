--!nonstrict
--[[
	PartyFace — one round place in a party: somebody's face, or a "+".

	Four screens draw the same thing at four sizes (the main menu's row, the
	invitation, the PARTY page's places and the list under them), so it is made in
	one place and they cannot come to disagree about what READY looks like.

	From the back to the front: a colored round plate, always the same color for
	the same person; the first letter of their name; their Roblox headshot over
	both. The picture is the only part that comes from outside. One that never
	loads, or a guest who has none, leaves the letter on its plate, which looks
	like it was meant.

	The headshot has no background of its own, so once it is there the letter has
	to go, or it is read through somebody's hair.

	The place itself does nothing when it is pressed. Whoever makes it decides that.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local PARTY = UITheme.Party
local SHAPE = UITheme.Shape

local HEADSHOT = "rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"

local PartyFace = {}
PartyFace.__index = PartyFace

export type Face = typeof(setmetatable(
	{} :: {
		frame: Frame,
		plate: Frame,
		letter: TextLabel,
		picture: ImageLabel,
		ring: UIStroke,
		tick: Frame,
		crown: Frame,
		scale: UIScale,
		who: number?,
		size: number,
	},
	PartyFace
))

-- The first letter somebody would call them by: a name can start with a mark or a digit.
local function initial(name: string): string
	return string.upper(string.match(name, "%a") or string.match(name, "%w") or "?")
end

--[[ A short stroke of a mark, from a point to a point, in a badge measured from 0 to 1.
     Drawn rather than typed: no font here is sure to have a tick or a crown in it. ]]
local function stroke(
	parent: Frame,
	x1: number,
	y1: number,
	x2: number,
	y2: number,
	thick: number,
	color: Color3
)
	local dx, dy = x2 - x1, y2 - y1
	local line = Widgets.frame(parent, "Stroke", color, 0)
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale((x1 + x2) / 2, (y1 + y2) / 2)
	line.Size = UDim2.fromScale(math.sqrt(dx * dx + dy * dy) + thick, thick)
	line.Rotation = math.deg(math.atan2(dy, dx))
	Widgets.round(line)
end

local function badge(parent: Frame, name: string, color: Color3, x: number, y: number): Frame
	local disc = Widgets.frame(parent, name, color, 0)
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(x, y)
	disc.Size = UDim2.fromScale(0.36, 0.36)
	disc.ZIndex = 4
	disc.Visible = false
	Widgets.round(disc)
	-- A dark line round it, so it stands clear of whatever hair it lands on.
	Widgets.stroke(disc, COLOR.Background, 2)
	return disc
end

function PartyFace.new(parent: Instance, name: string, size: number): Face
	local frame = Widgets.frame(parent, name, COLOR.Background, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	local plate = Widgets.frame(frame, "Plate", COLOR.PanelRaised, 0)
	plate.Size = UDim2.fromScale(1, 1)
	Widgets.round(plate)
	local ring = Widgets.stroke(plate, COLOR.Border, SHAPE.Edge)

	local letter = Widgets.label(plate, "Letter", FONT.Heading, 20, COLOR.TextPrimary)
	letter.Size = UDim2.fromScale(1, 1)
	letter.TextXAlignment = Enum.TextXAlignment.Center

	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.BorderSizePixel = 0
	picture.Size = UDim2.fromScale(1, 1)
	picture.ScaleType = Enum.ScaleType.Crop
	picture.ZIndex = 2
	picture.Parent = plate
	Widgets.round(picture)

	local tick = badge(frame, "Ready", PARTY.Ready, 0.86, 0.86)
	stroke(tick, 0.27, 0.53, 0.43, 0.69, 0.13, COLOR.Background)
	stroke(tick, 0.43, 0.69, 0.74, 0.34, 0.13, COLOR.Background)

	local crown = badge(frame, "Host", COLOR.AccentBright, 0.86, 0.14)
	stroke(crown, 0.28, 0.66, 0.72, 0.66, 0.13, COLOR.Background)
	stroke(crown, 0.28, 0.62, 0.26, 0.36, 0.1, COLOR.Background)
	stroke(crown, 0.28, 0.62, 0.5, 0.3, 0.1, COLOR.Background)
	stroke(crown, 0.72, 0.62, 0.5, 0.3, 0.1, COLOR.Background)
	stroke(crown, 0.72, 0.62, 0.74, 0.36, 0.1, COLOR.Background)

	local self = setmetatable({
		frame = frame,
		plate = plate,
		letter = letter,
		picture = picture,
		ring = ring,
		tick = tick,
		crown = crown,
		scale = scale,
		who = nil,
		size = 0,
	}, PartyFace) :: any

	self:resize(size)
	self:clear()
	return self
end

function PartyFace._letter(self: Face)
	self.letter.Visible = self.who == nil or self.picture.Image == "" or not self.picture.IsLoaded
end

-- Asked now and then for a while: IsLoaded is not promised to say when it changes.
function PartyFace._await(self: Face, userId: number)
	task.spawn(function()
		for _ = 1, 40 do
			if self.who ~= userId or not self.frame.Parent then
				return
			end
			if self.picture.IsLoaded then
				self:_letter()
				return
			end
			task.wait(0.25)
		end
	end)
end

function PartyFace.resize(self: Face, size: number)
	if self.size == size then
		return
	end
	self.size = size
	self.frame.Size = UDim2.fromOffset(size, size)
	self.letter.TextSize = math.floor(size * 0.46)
end

--[[ Somebody in it. By UserId and the name they are called by, so that it can be
     somebody whose Player has already gone. ]]
function PartyFace.set(self: Face, userId: number, name: string)
	if self.who ~= userId then
		self.who = userId
		-- A guest has no headshot, and neither has a made-up player in Studio.
		self.picture.Image = if userId > 0 then string.format(HEADSHOT, userId) else ""
		if userId > 0 then
			self:_await(userId)
		end
		self.plate.BackgroundColor3 = PARTY.Plates[math.abs(math.floor(userId)) % #PARTY.Plates + 1]
	end
	self.plate.BackgroundTransparency = 0
	self.letter.Text = initial(name)
	self.letter.TextColor3 = COLOR.TextPrimary
	self.letter.TextTransparency = 0
	self:_letter()
	self:mark(false, false)
end

-- Nobody: a faint round place with a "+", or an empty one where there is nothing to press.
function PartyFace.clear(self: Face, plain: boolean?)
	self.who = nil
	self.picture.Image = ""
	self.plate.BackgroundColor3 = COLOR.PanelRaised
	self.plate.BackgroundTransparency = 0.45
	self.letter.Text = if plain then "" else "+"
	self.letter.TextColor3 = COLOR.TextSecondary
	self:_letter()
	self:mark(false, false)
end

--[[ What is said round a face: whose party it is, and who is READY. The ring goes
     green with the tick, for a screen across the room. ]]
function PartyFace.mark(self: Face, host: boolean, ready: boolean)
	local filled = self.who ~= nil
	self.crown.Visible = filled and host
	self.tick.Visible = filled and ready
	self.ring.Color = if filled and ready
		then PARTY.Ready
		elseif filled then COLOR.BorderBright
		else COLOR.Border
	self.ring.Transparency = if filled then 0 else SHAPE.EdgeRest
end

-- Lights an empty place while the pointer, a finger or a pad is on it.
function PartyFace.glow(self: Face, on: boolean)
	if self.who == nil then
		self.letter.TextColor3 = if on then COLOR.AccentBright else COLOR.TextSecondary
		self.ring.Color = if on then COLOR.Accent else COLOR.Border
		self.ring.Transparency = if on then 0 else SHAPE.EdgeRest
	end
end

-- Somebody has just taken this place: it comes up to its size. Still, with motion turned down.
function PartyFace.arrive(self: Face)
	if UiMotion.isReduced() then
		self.scale.Scale = 1
		return
	end
	self.scale.Scale = 0.6
	TweenService
		:Create(
			self.scale,
			TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		)
		:Play()
end

return PartyFace
