--!strict
--[[
	MoneyStack — bills, for a pile of money that has lost its picture.

	The Dollar Stackpile of every loot room is its owner's own model. What made it money was a picture,
	and that picture is gone from Roblox: what stood in the room was a heap of white boxes, and the
	flashlight made it a white glow. So the copy that is played is given paper of its own: each box
	green, no two quite alike, parted into bundles as long and as wide as a bill is, with a light paper
	band round every one and a printed edge on those that lie on top. No words and nobody's face.

	Only a pile that has no picture of any kind, and nothing on it but white and gray. The day its owner
	gives it a picture or a color, that is what everybody sees and none of this runs. The model in the
	place is never touched.

	`dress(pile)` answers whether it did anything. Nothing it adds is in anybody's way.
]]

local MoneyStack = {}

-- A bill is this many times as long as it is wide, and a bundle about half as thick as it is wide.
local BILL = 2.35
local THICK = 0.5
-- Less color than this is white or gray.
local PLAIN = 0.16

local PAPER = Color3.fromRGB(116, 140, 100)
local BAND = Color3.fromRGB(202, 198, 164)
local SEAM = Color3.fromRGB(58, 74, 54)
local INK = Color3.fromRGB(62, 86, 60)
local PALE = Color3.fromRGB(148, 168, 130)

-- What a band takes of a bundle's length, and how far it stands off the paper, in studs.
local BAND_WIDE = 0.16
local BAND_OFF = 0.025
local SEAM_WIDE = 0.035
local SEAM_OFF = 0.012
-- A heap of a thousand boxes gets its green and no more than this on top of it.
local MOST_PIECES = 160
local MOST_PRINTS = 40
local MOST_BUNDLES = 10

--[[ Whether anything of the owner's is drawn on it. (A Texture is a Decal.) ]]
local function hasPicture(item: Instance): boolean
	if item:IsA("Decal") then
		return item.Texture ~= ""
	elseif item:IsA("MeshPart") then
		return item.TextureID ~= ""
	elseif item:IsA("FileMesh") then
		return item.TextureId ~= ""
	end
	return item:IsA("SurfaceAppearance") or item:IsA("SurfaceGui")
end

local function isPlain(color: Color3): boolean
	local _, much = color:ToHSV()
	return much < PLAIN
end

--[[ The boxes one can see of it, or nil for a pile that is somebody's finished work. ]]
local function bare(pile: Instance): { BasePart }?
	local parts: { BasePart } = {}
	local all = pile:GetDescendants()
	table.insert(all, pile)
	for _, item in all do
		if hasPicture(item) then
			return nil
		end
		if item:IsA("BasePart") and item.Transparency < 0.9 then
			if not isPlain(item.Color) or item.MaterialVariant ~= "" then
				return nil
			end
			table.insert(parts, item)
		end
	end
	return if #parts > 0 then parts else nil
end

-- A box, seen from above: `frame` has its Y up and its X along the longer side.
type Lying = { frame: CFrame, long: number, high: number, wide: number }

local function lie(part: BasePart): Lying
	local axes = {
		{ way = part.CFrame.XVector, size = part.Size.X },
		{ way = part.CFrame.YVector, size = part.Size.Y },
		{ way = part.CFrame.ZVector, size = part.Size.Z },
	}
	table.sort(axes, function(a, b)
		return math.abs(a.way.Y) > math.abs(b.way.Y)
	end)
	local up, one, two = axes[1], axes[2], axes[3]
	if two.size > one.size then
		one, two = two, one
	end
	local y = if up.way.Y < 0 then -up.way else up.way
	return {
		frame = CFrame.fromMatrix(part.Position, one.way, y, one.way:Cross(y)),
		long = one.size,
		high = up.size,
		wide = two.size,
	}
end

--[[ How many bundles a box is, and whether they lie end to end along it or side by side across it:
     whichever comes nearer to the shape of a bill. ]]
local function bundles(at: Lying): (number, boolean)
	local ends = math.clamp(math.round(at.long / (BILL * at.wide)), 1, MOST_BUNDLES)
	local sides = math.clamp(math.round(BILL * at.long / at.wide), 1, MOST_BUNDLES)
	local asEnds = math.abs(math.log(at.long / ends / at.wide / BILL))
	local asSides = math.abs(math.log(at.wide / (at.long / sides) / BILL))
	if asEnds <= asSides then
		return ends, true
	end
	return sides, false
end

-- A strap that was a part of the model: standing on edge, as the paper round a bundle does.
local function isStrap(at: Lying): boolean
	return at.wide < at.high * 0.6 and at.wide < at.long * 0.3
end

--[[ The printed edge of the bills on top, and the empty oval in the middle of them. ]]
local function engrave(part: BasePart, at: Lying, count: number, endToEnd: boolean)
	local up = part.CFrame:VectorToObjectSpace(at.frame.YVector)
	local face = if math.abs(up.X) > 0.7
		then (if up.X > 0 then Enum.NormalId.Right else Enum.NormalId.Left)
		elseif math.abs(up.Z) > 0.7 then (if up.Z > 0 then Enum.NormalId.Back else Enum.NormalId.Front)
		else (if up.Y > 0 then Enum.NormalId.Top else Enum.NormalId.Bottom)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Print"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	-- Paper is as bright as what falls on it.
	gui.LightInfluence = 1
	gui.MaxDistance = 90
	gui.ResetOnSpawn = false
	--[[ Which way a face counts its width: a top or a bottom along the part's X, a front or a back
	     along its X too, a side along its Z. ]]
	local across = if face == Enum.NormalId.Right or face == Enum.NormalId.Left
		then part.CFrame.ZVector
		else part.CFrame.XVector
	local alongWidth = (math.abs(across:Dot(at.frame.XVector)) > 0.7)
	for index = 1, count do
		local bill = Instance.new("Frame")
		bill.Name = "Bill"
		bill.BackgroundTransparency = 1
		local share = 1 / count
		if alongWidth then
			bill.Position = UDim2.fromScale((index - 1) * share, 0)
			bill.Size = UDim2.fromScale(share, 1)
		else
			bill.Position = UDim2.fromScale(0, (index - 1) * share)
			bill.Size = UDim2.fromScale(1, share)
		end
		bill.Parent = gui

		-- (Clear of the band, which runs over the middle.)
		local edge = Instance.new("Frame")
		edge.AnchorPoint = Vector2.new(0.5, 0.5)
		edge.Position = UDim2.fromScale(0.5, 0.5)
		edge.Size = UDim2.fromScale(0.88, 0.8)
		edge.BackgroundColor3 = PALE
		edge.BackgroundTransparency = 0.35
		edge.BorderSizePixel = 0
		edge.Parent = bill
		local line = Instance.new("UIStroke")
		line.Color = INK
		line.Thickness = 2
		line.Transparency = 0.25
		line.Parent = edge
		-- Something printed at either end of the bill, as pale shapes.
		local longways = alongWidth == endToEnd
		for _, side in { 0.2, 0.8 } do
			local mark = Instance.new("Frame")
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.Position = if longways then UDim2.fromScale(side, 0.5) else UDim2.fromScale(0.5, side)
			mark.Size = if longways then UDim2.fromScale(0.17, 0.5) else UDim2.fromScale(0.5, 0.17)
			mark.BackgroundColor3 = INK
			mark.BackgroundTransparency = 0.45
			mark.BorderSizePixel = 0
			mark.Parent = edge
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = mark
		end
	end
	gui.Parent = part
end

function MoneyStack.dress(pile: Instance): boolean
	local parts = bare(pile)
	if not parts then
		return false
	end
	-- The same pile is the same every round.
	local random = Random.new(1861)
	local function near(color: Color3, by: number): Color3
		local hue, much, bright = color:ToHSV()
		return Color3.fromHSV(
			math.clamp(hue + random:NextNumber(-0.012, 0.012), 0, 1),
			math.clamp(much * random:NextNumber(1 - by, 1 + by), 0, 1),
			math.clamp(bright * random:NextNumber(1 - by, 1 + by), 0, 1)
		)
	end

	local lying: { [BasePart]: Lying } = {}
	local straps = 0
	local highest: { BasePart } = {}
	for _, part in parts do
		local at = lie(part)
		lying[part] = at
		straps += if isStrap(at) then 1 else 0
		table.insert(highest, part)
	end
	table.sort(highest, function(a, b)
		return a.Position.Y + lying[a].high / 2 > b.Position.Y + lying[b].high / 2
	end)

	local pieces, prints = 0, 0
	local function piece(host: BasePart, name: string, size: Vector3, frame: CFrame, color: Color3)
		if pieces >= MOST_PIECES then
			return
		end
		pieces += 1
		local made = Instance.new("Part")
		made.Name = name
		made.Size = size
		made.CFrame = frame
		made.Color = color
		made.Material = Enum.Material.SmoothPlastic
		made.TopSurface = Enum.SurfaceType.Smooth
		made.BottomSurface = Enum.SurfaceType.Smooth
		made.Anchored = true
		made.CanCollide = false
		made.CanTouch = false
		made.CanQuery = false
		made.CastShadow = false
		made.Parent = host
	end
	--[[ Whether one of its own boxes lies on this one, or right over it. ]]
	local function covered(part: BasePart, at: Lying): boolean
		local over = at.frame.Position + Vector3.new(0, at.high / 2 + 0.06, 0)
		for _, other in parts do
			if other ~= part then
				local within = lying[other].frame:PointToObjectSpace(over)
				local box = lying[other]
				if
					math.abs(within.X) < box.long / 2
					and math.abs(within.Y) < box.high / 2
					and math.abs(within.Z) < box.wide / 2
				then
					return true
				end
			end
		end
		return false
	end

	-- From the top down: what is seen first has its bands even in a heap that runs out of them.
	for _, part in highest do
		local at = lying[part]
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = 0
		if straps < #parts and isStrap(at) then
			part.Color = near(BAND, 0.05)
			continue
		end
		part.Color = near(PAPER, 0.1)
		--[[ A mesh is only as large as its box and may be any shape in it: a whole heap in one is
		     green and is left at that. ]]
		local block = part:IsA("Part")
			and part.Shape == Enum.PartType.Block
			and part:FindFirstChildWhichIsA("DataModelMesh") == nil
		if not (block or at.high < at.wide * 0.6) or math.min(at.long, at.high, at.wide) < 0.05 then
			continue
		end
		local count, endToEnd = bundles(at)
		local length = if endToEnd then at.long / count else at.wide
		local off = 2 * BAND_OFF
		if straps == 0 then
			local wide = length * BAND_WIDE
			if endToEnd then
				for index = 1, count do
					local x = (index - 0.5) * length - at.long / 2 + random:NextNumber(-0.05, 0.05) * length
					piece(
						part,
						"Band",
						Vector3.new(wide, at.high + off, at.wide + off),
						at.frame * CFrame.new(x, 0, 0),
						near(BAND, 0.05)
					)
				end
			else
				local z = random:NextNumber(-0.05, 0.05) * length
				piece(
					part,
					"Band",
					Vector3.new(at.long + off, at.high + off, wide),
					at.frame * CFrame.new(0, 0, z),
					near(BAND, 0.05)
				)
			end
		end
		-- Where one bundle ends and the next begins, beside it and on top of it.
		local thin = 2 * SEAM_OFF
		for index = 1, count - 1 do
			local x = index * at.long / count - at.long / 2
			piece(
				part,
				"Seam",
				Vector3.new(SEAM_WIDE, at.high + thin, at.wide + thin),
				at.frame * CFrame.new(x, 0, 0),
				SEAM
			)
		end
		local width = if endToEnd then at.wide else at.long / count
		local layers = math.clamp(math.round(at.high / (THICK * width)), 1, MOST_BUNDLES)
		for index = 1, layers - 1 do
			local y = index * at.high / layers - at.high / 2
			piece(
				part,
				"Seam",
				Vector3.new(at.long + thin, SEAM_WIDE, at.wide + thin),
				at.frame * CFrame.new(0, y, 0),
				SEAM
			)
		end
		if prints < MOST_PRINTS and block and not covered(part, at) then
			prints += 1
			engrave(part, at, count, endToEnd)
		end
	end
	return true
end

return MoneyStack
