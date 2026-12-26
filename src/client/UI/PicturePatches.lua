--!strict
--[[
	PicturePatches — small patches over a picture of the menu, so that a red cross in it is not seen.

	Two of the owner's pictures of Zombieville show the army tent with a red cross on its roof, and
	that emblem may not be in a game. The picture itself nobody can change by script. So where the
	cross is lies a patch in the color of the roof beside it: PictureConfig.Covers has, by the
	picture's number, where, how large and which color. A picture that is not in that list costs one
	look at a table when it is put on, and nothing after.

		PicturePatches.attach(photo, COLOR.Background)

	Once for each label, after it is made. From then on it follows the label by itself: another
	picture, another size, ImageColor3, ImageTransparency, a UIScale in it.

	── WHERE ───────────────────────────────────────────────────────────────────
	The patches lie in a clear sheet that is laid out as the picture is. Crop makes a picture as large
	as it takes to fill the label and cuts off what stands out, so the sheet stands out of the label by
	as much, and in it a patch has the same share of the width and the height at every size. Only the
	label's shape changes anything, so a push, a drift and another screen cost nothing.

	Each patch is a pixel larger than it says. Roblox puts the edges of a frame on whole pixels, and
	a cross on an iPhone's card is four pixels high: half a one would leave a pink line.

	── WHICH COLOR ─────────────────────────────────────────────────────────────
	The label's tint, on the roof's color. And over a picture that is half clear the patch may not be
	half clear itself, or the red would come through it: it is solid, in the color that the roof has
	there together with what is behind the picture. For that `behind` has to be all there is behind it,
	so of two pictures that lie on each other the one with the patches goes underneath (`has`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PictureConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.PictureConfig)

local PicturePatches = {}

-- Less than this much of a picture is hardly there, and its patches come and go with it.
local FAINT = 0.1

-- Whether a picture, by its id, has something in it to lay a patch over.
function PicturePatches.has(image: string): boolean
	return PictureConfig.coverOf(image) ~= nil
end

--[[ How large the whole picture is, for the label that shows it, one number each way. ]]
function PicturePatches.spread(
	aspect: number,
	width: number,
	height: number,
	scaleType: Enum.ScaleType
): (number, number)
	if width <= 0 or height <= 0 then
		return 1, 1
	end
	-- How many times as wide the picture is as the label, when both are as high.
	local wider = aspect * height / width
	if scaleType == Enum.ScaleType.Crop then
		return math.max(wider, 1), math.max(1 / wider, 1)
	elseif scaleType == Enum.ScaleType.Fit then
		return math.min(wider, 1), math.min(1 / wider, 1)
	end
	return 1, 1
end

--[[ A patch's color, and how clear it is, over a picture that is tinted and `clear` see-through. ]]
function PicturePatches.paint(color: Color3, tint: Color3, clear: number, behind: Color3): (Color3, number)
	local tinted = Color3.new(color.R * tint.R, color.G * tint.G, color.B * tint.B)
	return tinted:Lerp(behind, clear), 1 - math.min((1 - clear) / FAINT, 1)
end

--[[ Keeps `label` covered, for as long as there is one. `behind` is the color it lies on. ]]
function PicturePatches.attach(label: ImageLabel, behind: Color3)
	local sheet: Frame? = nil
	local cover: PictureConfig.Cover? = nil
	local patches: { Frame } = {}
	local following: { RBXScriptConnection } = {}

	local function place()
		if sheet and cover then
			local size = label.AbsoluteSize
			sheet.Size = UDim2.fromScale(PicturePatches.spread(cover.aspect, size.X, size.Y, label.ScaleType))
		end
	end

	local function color()
		if not sheet or not cover then
			return
		end
		local clear = math.clamp(label.ImageTransparency, 0, 1)
		sheet.Visible = clear < 1
		if clear >= 1 then
			return
		end
		for index, patch in cover.patches do
			local frame = patches[index]
			frame.BackgroundColor3, frame.BackgroundTransparency =
				PicturePatches.paint(patch.color, label.ImageColor3, clear, behind)
		end
	end

	local function build(wanted: PictureConfig.Cover)
		local made = Instance.new("Frame")
		made.Name = "Patches"
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(0.5, 0.5)
		for _, patch in wanted.patches do
			local frame = Instance.new("Frame")
			frame.Name = "Patch"
			frame.BorderSizePixel = 0
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.Position = UDim2.fromScale(patch.x, patch.y)
			frame.Size = UDim2.new(patch.wide, 1, patch.high, 1)
			frame.Rotation = patch.turn or 0
			frame.Parent = made
			table.insert(patches, frame)
		end
		sheet = made
		place()
		color()
		made.Parent = label
		following = {
			label:GetPropertyChangedSignal("AbsoluteSize"):Connect(place),
			label:GetPropertyChangedSignal("ImageColor3"):Connect(color),
			label:GetPropertyChangedSignal("ImageTransparency"):Connect(color),
		}
	end

	local function look()
		local wanted = PictureConfig.coverOf(label.Image)
		if wanted == cover then
			return
		end
		for _, connection in following do
			connection:Disconnect()
		end
		table.clear(patches)
		if sheet then
			sheet:Destroy()
			sheet = nil
		end
		following = {}
		cover = wanted
		if wanted then
			build(wanted)
		end
	end

	-- The label takes this with it when it goes.
	label:GetPropertyChangedSignal("Image"):Connect(look)
	look()
end

return PicturePatches
