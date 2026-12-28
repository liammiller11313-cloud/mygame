--!strict
--[[
	BadgePlate — one badge as a thing: a round enamel plate in a metal rim, held by four rivets.

		local plate = BadgePlate.new(parent)
		plate:resize(64)                    -- px across, 28 to 160
		plate:set("Lifeline", true)         -- which one, and whether it has been earned
		plate.frame.Position = ...          -- where it stands is its owner's business

	For the card that says one has been earned (UI/BadgeCard), the page they hang on and the card a name is on.

	── ITS PICTURE ─────────────────────────────────────────────────────────────
	Is the one the owner has uploaded to Roblox, once there is one (BadgeConfig.picture). It comes over the network,
	so until it is here the plate has the badge's letter, stamped into the enamel, and a badge whose picture never
	comes keeps it: a wrong id, or one that is still being looked at by Roblox, is a badge with a letter and not a hole.

	── NOT EARNED ──────────────────────────────────────────────────────────────
	Dark and flat: a blank of bare metal with no enamel in it, no shine, and the letter or the picture only just to be
	made out. It says what is missing, and nobody takes it for one that is there.

	── ANY SIZE ────────────────────────────────────────────────────────────────
	Everything is a share of the plate, and what Roblox only takes in px (type, a line's thickness) is worked out in
	resize. Under SMALL the thin line in the enamel goes, which would be mud there, and the letter is set larger.

	Pure: no loop, no ScreenGui, and nothing on it takes a press.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BadgeConfig = require(Shared.Config.BadgeConfig)
local UITheme = require(Shared.Config.UITheme)

local Widgets = require(script.Parent.Widgets)

local FONT = UITheme.Font

local SMALL = 44
-- How long a picture is waited for, and how often it is asked whether it is here. IsLoaded is not promised to say.
local LOOKS = 60
local LOOK_EVERY = 0.25

type Metal = { light: Color3, body: Color3, dark: Color3 }

local BRASS: Metal = table.freeze({
	light = Color3.fromRGB(250, 220, 146),
	body = Color3.fromRGB(190, 142, 66),
	dark = Color3.fromRGB(98, 66, 28),
})
local STEEL: Metal = table.freeze({
	light = Color3.fromRGB(226, 226, 220),
	body = Color3.fromRGB(142, 144, 142),
	dark = Color3.fromRGB(66, 68, 70),
})
-- A blank: what is under the enamel.
local BLANK: Metal = table.freeze({
	light = Color3.fromRGB(64, 61, 55),
	body = Color3.fromRGB(54, 51, 46),
	dark = Color3.fromRGB(38, 36, 32),
})
local BLANK_FACE = Color3.fromRGB(27, 26, 23)
local BLANK_INK = Color3.fromRGB(110, 104, 92)
-- What the picture is drawn in on a blank: nearly all of its light gone, its shapes still there.
local BLANK_PICTURE = Color3.fromRGB(62, 59, 54)
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(246, 236, 212)

--[[ The enamel of each, and its rim: brass for what is done once and told about, steel for the evening's work. A badge
     with none here is slate in steel. LIFELINE's sign is a plus, and it stands on green: red and white with a cross
     is somebody else's. ]]
type Look = { enamel: Color3, metal: Metal }
local function look(red: number, green: number, blue: number, metal: Metal): Look
	return table.freeze({ enamel = Color3.fromRGB(red, green, blue), metal = metal })
end
local PLAIN = look(62, 72, 80, STEEL)
local LOOKS_OF: { [string]: Look } = table.freeze({
	FirstNight = look(34, 50, 84, STEEL),
	FirstLight = look(196, 118, 26, BRASS),
	EscapedZombieville = look(46, 92, 56, BRASS),
	EscapedClinton = look(28, 82, 104, BRASS),
	EscapedCrossroads = look(126, 74, 38, BRASS),
	EscapedBackrooms = look(156, 134, 48, BRASS),
	AlphaSurvivor = look(112, 28, 30, BRASS),
	LightsOn = look(184, 134, 34, STEEL),
	LootRoom = look(26, 92, 84, STEEL),
	FoundWally = look(96, 70, 52, STEEL),
	Lifeline = look(42, 104, 74, STEEL),
	CloseWork = look(82, 84, 88, STEEL),
	BigGame = look(94, 48, 92, STEEL),
	MyOwnGun = look(58, 66, 44, STEEL),
	SevenNights = look(52, 44, 96, BRASS),
	LastOneStanding = look(24, 24, 28, BRASS),
	AllAlone = look(38, 62, 78, STEEL),
	SurvivedHard = look(178, 72, 24, BRASS),
	SurvivedDevil = look(132, 12, 16, BRASS),
}) :: any

-- Shares of the plate: the rim, the dark groove inside it, the rivets and how far out they sit.
local RIM = 0.115
local GROOVE = 0.022
local RIVET = 0.066
local RIVET_AT = (0.5 - RIM / 2) * math.sqrt(0.5)

local BadgePlate = {}
BadgePlate.__index = BadgePlate

export type Plate = typeof(setmetatable(
	{} :: {
		frame: Frame,
		rim: Frame,
		rimShine: UIGradient,
		face: Frame,
		faceShade: UIGradient,
		line: Frame,
		lineStroke: UIStroke,
		letter: TextLabel,
		picture: ImageLabel,
		gloss: Frame,
		rivets: { Frame },
		id: string,
		earned: boolean,
		size: number,
	},
	BadgePlate
))

-- A disc in the middle of `parent`, so much of it across.
local function disc(parent: Instance, name: string, share: number, z: number): Frame
	local frame = Widgets.frame(parent, name, WHITE, 0)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(share, share)
	frame.ZIndex = z
	Widgets.round(frame)
	return frame
end

local function shade(parent: Instance, rotation: number): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = rotation
	gradient.Parent = parent
	return gradient
end

function BadgePlate.new(parent: Instance): Plate
	local frame = Widgets.frame(parent, "Badge", WHITE, 1)

	-- What it stands on, a little under it: a thing with a weight, and an edge on any ground.
	local shadow = disc(frame, "Shadow", 1, 1)
	shadow.Position = UDim2.fromScale(0.5, 0.53)
	shadow.BackgroundColor3 = Color3.new(0, 0, 0)
	shadow.BackgroundTransparency = 0.55

	local rim = disc(frame, "Rim", 1, 2)
	local rimShine = shade(rim, 60)
	local groove = disc(frame, "Groove", 1 - RIM * 2, 3)
	groove.BackgroundColor3 = Color3.fromRGB(14, 12, 10)
	local face = disc(frame, "Enamel", 1 - (RIM + GROOVE) * 2, 4)
	local faceShade = shade(face, 90)

	-- The thin line a badge of this kind has along its edge.
	local line = disc(frame, "Line", 1 - (RIM + GROOVE) * 2 - 0.085, 5)
	line.BackgroundTransparency = 1
	local lineStroke = Widgets.stroke(line, INK, 1)
	lineStroke.Transparency = 0.45

	local letter = Widgets.label(frame, "Letter", FONT.Display, 20, INK)
	letter.AnchorPoint = Vector2.new(0.5, 0.5)
	letter.Position = UDim2.fromScale(0.5, 0.5)
	letter.Size = UDim2.fromScale(1, 1)
	letter.TextXAlignment = Enum.TextXAlignment.Center
	letter.TextStrokeColor3 = Color3.new(0, 0, 0)
	letter.ZIndex = 6

	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.BorderSizePixel = 0
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = face.Size
	picture.ScaleType = Enum.ScaleType.Crop
	picture.ZIndex = 7
	picture.Parent = frame
	Widgets.round(picture)

	-- The lamp in the glaze: over the picture as well, or it would be a sticker on the plate.
	local gloss = disc(frame, "Gloss", 1 - (RIM + GROOVE) * 2, 8)
	local fade = shade(gloss, 70)
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.62),
		NumberSequenceKeypoint.new(0.32, 0.88),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(1, 1),
	})

	local rivets = {}
	for index, turn in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local rivet = disc(frame, "Rivet" .. index, RIVET, 9)
		rivet.Position = UDim2.fromScale(0.5 + turn[1] * RIVET_AT, 0.5 + turn[2] * RIVET_AT)
		shade(rivet, 60)
		rivets[index] = rivet
	end

	local self = setmetatable({
		frame = frame,
		rim = rim,
		rimShine = rimShine,
		face = face,
		faceShade = faceShade,
		line = line,
		lineStroke = lineStroke,
		letter = letter,
		picture = picture,
		gloss = gloss,
		rivets = rivets,
		id = "",
		earned = false,
		size = 0,
	}, BadgePlate) :: any
	self:resize(64)
	return self
end

--[[ The letter for as long as there is no picture to see. IsLoaded is asked in a pcall as everywhere: an engine that
     will not answer has the letter under a picture that is there or is not. ]]
local function isHere(plate: Plate): boolean
	local ok, loaded = pcall(function()
		return plate.picture.IsLoaded
	end)
	return plate.picture.Image ~= "" and ok and loaded == true
end

local function showFace(plate: Plate)
	local here = isHere(plate)
	plate.letter.Visible = not here
	plate.line.Visible = not here and plate.size >= SMALL
end

local function await(plate: Plate, image: string)
	task.spawn(function()
		for _ = 1, LOOKS do
			if plate.picture.Image ~= image or not plate.frame.Parent then
				return
			end
			if isHere(plate) then
				showFace(plate)
				return
			end
			task.wait(LOOK_EVERY)
		end
	end)
end

local function metalShine(metal: Metal): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, metal.light),
		ColorSequenceKeypoint.new(0.36, metal.body),
		ColorSequenceKeypoint.new(0.62, metal.dark),
		ColorSequenceKeypoint.new(0.86, metal.body),
		ColorSequenceKeypoint.new(1, metal.light:Lerp(metal.body, 0.4)),
	})
end

--[[ Which badge it is, and whether it has been earned. One this build does not know is a blank with nothing on it. ]]
function BadgePlate.set(self: Plate, id: string, earned: boolean)
	local entry = BadgeConfig.get(id)
	earned = earned and entry ~= nil
	self.id, self.earned = id, earned

	local kind = LOOKS_OF[id] or PLAIN
	local metal = if earned then kind.metal else BLANK
	-- The gradients carry the colors, and what is under them is white: a gradient multiplies.
	self.rimShine.Color = metalShine(metal)
	self.faceShade.Color = if earned
		then ColorSequence.new(kind.enamel:Lerp(WHITE, 0.12), kind.enamel:Lerp(Color3.new(0, 0, 0), 0.34))
		else ColorSequence.new(BLANK_FACE, BLANK_FACE)
	for _, rivet in self.rivets do
		local gradient = rivet:FindFirstChildOfClass("UIGradient") :: UIGradient
		gradient.Color = ColorSequence.new(metal.light, metal.dark)
	end
	self.gloss.Visible = earned
	self.lineStroke.Color = if earned then INK else BLANK_INK
	self.lineStroke.Transparency = if earned then 0.45 else 0.7

	self.letter.Text = if entry then entry.letter else ""
	self:_letter()
	self.letter.TextColor3 = if earned then INK else BLANK_INK
	self.letter.TextStrokeTransparency = if earned then 0.72 else 1

	local image = BadgeConfig.picture(id)
	self.picture.ImageColor3 = if earned then WHITE else BLANK_PICTURE
	if self.picture.Image ~= image then
		self.picture.Image = image
		if image ~= "" then
			await(self, image)
		end
	end
	showFace(self)
end

-- A sign is drawn smaller than a capital of the same size, and stands as large on the plate all the same.
function BadgePlate._letter(self: Plate)
	local share = if self.size < SMALL then 0.62 else 0.56
	if string.find(self.letter.Text, "%p") then
		share *= 1.5
	end
	self.letter.TextSize = math.min(math.floor(self.size * share + 0.5), 100)
end

function BadgePlate.resize(self: Plate, size: number)
	if self.size == size then
		return
	end
	self.size = size
	self.frame.Size = UDim2.fromOffset(size, size)
	self:_letter()
	self.lineStroke.Thickness = math.max(math.floor(size * 0.014 * 2 + 0.5) / 2, 1)
	showFace(self)
end

function BadgePlate.destroy(self: Plate)
	self.frame:Destroy()
end

return BadgePlate
