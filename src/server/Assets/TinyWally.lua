--!strict
--[[
	TinyWally — what the RPG-7 Walrus Spec fires.

	Its owner's words: "make sure it shoots out tiny wally's as its rockets." So what leaves the tube is
	Wally the Night-Light himself (Round/WallyService), whichever model of him the game has, theirs if
	the place has one: small, head first, rolling as he goes, with his belly lit and a tail of sparks
	behind him. The same one is in the hand of whoever loads the next (AmmoFactory), and looks out of
	the front of a loaded launcher (Shared/Util/Warhead).

	Which way he is turned is read off him. The game's own Wally sits up: his head is at the top, and he
	leans forward to fly. The owner's lies on his belly, a good deal longer than he is high. Leaned over
	like the other he flew sideways, and measured by his height he came out three times too long.
	One that lies is flown the way he lies: his long side is his way, his back is up.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local ModelFacing = require(Shared.Util.ModelFacing)
local Registry = require(Shared.Util.Registry)

local TinyWally = {}

--[[ How one that sits up flies: his head leans this far forward, in degrees. Upright he would be a
     passenger, and flat on his belly nobody ahead of him would see his face. ]]
local LEANS = 55
--[[ One that is this many times longer than he is high lies already. The owner's is three times that, and
     the game's own, who sits, a third longer than high for the tail behind him. ]]
local LIES = 1.7
--[[ What a face is made of, in the names of parts. They say which end of one that lies is his head, when
     they are this far from his middle at least, as a share of his length. ]]
local FACE = { "eye", "tusk", "nose", "whisker" }
local OFF_MIDDLE = 0.1

local BELLY = Color3.fromRGB(255, 214, 140)
local SPARKS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 170)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 150, 52)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 60, 44)),
})

--[[ The way one that lies looks, in the axes of his box: `along` is its long side. By his face where he
     has parts that say so. A model that is one piece with a picture on it, as the owner's is, does not:
     then his head is at +X, where the owner's has it, and at -Z along the other, where a model looks by
     itself. ]]
local function headOf(model: Model, box: CFrame, size: Vector3, along: Vector3): Vector3
	local sum, count = 0, 0
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local name = string.lower(part.Name)
			for _, word in FACE do
				if string.find(name, word, 1, true) then
					sum += box:PointToObjectSpace(part.Position):Dot(along)
					count += 1
					break
				end
			end
		end
	end
	local face = if count > 0 then sum / count else 0
	if math.abs(face) > size:Dot(along) * OFF_MIDDLE then
		return along * math.sign(face)
	end
	return if along.X > 0 then along else -along
end

--[[ The axes he is built along. Mostly the model's own. But somebody may have turned him about where he
     lay in the place, and then he lies across the corners of his box. So where his largest part, set
     to whichever quarter turn is nearest, has the smaller box round all of him, it is that part's. ]]
local function axesOf(model: Model, upright: CFrame): CFrame
	local largest: BasePart? = nil
	local most = -1
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local size = part.Size
			if size.X * size.Y * size.Z > most then
				largest, most = part, size.X * size.Y * size.Z
			end
		end
	end
	if not largest then
		return upright
	end
	local turn = largest.CFrame
	local sides = { turn.XVector, turn.YVector, turn.ZVector }
	local function nearest(to: Vector3): Vector3
		local which, best = 1, -1
		for index, side in sides do
			if math.abs(side:Dot(to)) > best then
				which, best = index, math.abs(side:Dot(to))
			end
		end
		local side = table.remove(sides, which) :: Vector3
		return if side:Dot(to) < 0 then -side else side
	end
	local up = nearest(upright.YVector)
	local right = nearest(upright.XVector)
	local own = CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
	local function room(axes: CFrame): number
		local low, high = ModelFacing.extents(model, axes)
		local size = high - low
		return size.X * size.Y * size.Z
	end
	return if room(own) < room(upright) * 0.98 then own else upright
end

--[[ One of him, `long` studs from head to tail. Its pivot is his middle, and -Z of that is the way he
     flies. Every part of it can be seen, and nothing holds them together: that is for whoever takes
     him. Nil when no model of him can be built. ]]
function TinyWally.build(long: number): Model?
	local factory: any = Registry.find("PlaceholderFactory")
	local model: Model? = if factory
		then factory:buildLoosePickup(Enums.Slot.Throwable, Enums.Throwable.Wally)
		else nil
	if not model then
		return nil
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency >= 1 then
			-- (The root a pickup is found by. What hangs on it went with the joints.)
			item:Destroy()
		elseif item:IsA("Light") or item:IsA("LuaSourceContainer") then
			item:Destroy()
		end
	end
	local upright = axesOf(model, model:GetPivot().Rotation)
	model.PrimaryPart = nil
	model.WorldPivot = upright
	local box, size = model:GetBoundingBox()
	if size.Y < 1e-3 then
		model:Destroy()
		return nil
	end
	local lies = math.max(size.X, size.Z)
	if lies > size.Y * LIES then
		local ahead = headOf(model, box, size, if size.X >= size.Z then Vector3.xAxis else Vector3.zAxis)
		model.WorldPivot = CFrame.lookAt(box.Position, box * ahead, box.UpVector)
		model:ScaleTo(model:GetScale() * long / lies)
	else
		model.WorldPivot = CFrame.new(box.Position) * upright * CFrame.Angles(math.rad(LEANS), 0, 0)
		model:ScaleTo(model:GetScale() * long / size.Y)
	end
	model.Name = "Tiny Wally"
	return model
end

-- What he trails behind him, on the body that flies: two ribbons that wind round each other as he rolls.
function TinyWally.trail(body: BasePart)
	local back = body.Size.Z / 2
	for _, side in { 1, -1 } do
		local near, far = Instance.new("Attachment"), Instance.new("Attachment")
		near.Name, far.Name = "FL_TrailNear", "FL_TrailFar"
		near.Position = Vector3.new(0.12 * side, 0, back)
		far.Position = Vector3.new(0.5 * side, 0, back)
		near.Parent, far.Parent = body, body
		local ribbon = Instance.new("Trail")
		ribbon.Name = "FL_Trail"
		ribbon.Attachment0, ribbon.Attachment1 = near, far
		ribbon.Color = SPARKS
		ribbon.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		ribbon.WidthScale = NumberSequence.new(1, 0.25)
		ribbon.LightEmission = 0.7
		ribbon.LightInfluence = 0
		ribbon.Lifetime = 0.32
		ribbon.Parent = body
	end
	local glow = Instance.new("PointLight")
	glow.Name = "FL_Belly"
	glow.Color = BELLY
	glow.Range = 16
	glow.Brightness = 1.6
	glow.Shadows = false
	glow.Parent = body
end

return TinyWally
