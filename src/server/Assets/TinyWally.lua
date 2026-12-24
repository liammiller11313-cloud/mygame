--!strict
--[[
	TinyWally — what the RPG-7 Walrus Spec fires.

	Its owner's words: "make sure it shoots out tiny wally's as its rockets." So what leaves the tube is
	Wally the Night-Light himself (Round/WallyService), whichever model of him the game has, theirs if
	the place has one: small, head first, rolling as he goes, with his belly lit and a tail of sparks
	behind him. The same one is in the hand of whoever loads the next (AmmoFactory).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)

local TinyWally = {}

--[[ How he flies: his head leans this far forward, in degrees. Upright he would be a passenger, and
     flat on his belly nobody ahead of him would see his face. ]]
local LEANS = 55

local BELLY = Color3.fromRGB(255, 214, 140)
local SPARKS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 170)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 150, 52)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 60, 44)),
})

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
	local upright = model:GetPivot().Rotation
	model.PrimaryPart = nil
	model.WorldPivot = upright
	local box, size = model:GetBoundingBox()
	if size.Y < 1e-3 then
		model:Destroy()
		return nil
	end
	model.WorldPivot = CFrame.new(box.Position) * upright * CFrame.Angles(math.rad(LEANS), 0, 0)
	model:ScaleTo(model:GetScale() * long / size.Y)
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
