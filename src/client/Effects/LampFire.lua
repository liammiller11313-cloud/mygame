--!strict
--[[
	LampFire — a drop of fire, as the Lamplighter has it: in its lantern, in the air, on a wall and on a body.

	It is the model's own flame (the mesh Lamplighter_Flame), twice: a clear orange one, and a small, nearly
	white one in the middle of it, both of them light by themselves. A lick of light runs up through it,
	which is a Beam and so looks the same from everywhere. Nothing of it is a picture: Roblox has none of a
	flame that ships with the client.

	A drop that only stood there would be a bulb. It draws itself up and sinks back, gets thin as it gets
	long, and leans, each of them on its own, so that two flames side by side never do the same. That is
	eleven numbers a frame and two parts, and whoever calls it says how often.

	`level` is how much of it there is: 1 burns as it should, 0 is out, and above 1 it flares. `blue` is
	what is left when the gas gives out: a bead that burns blue. Whoever owns the light under it asks
	`color` and `bright` what to give it.

	With no model of a flame in the place (the flare gun's needs none, and a test has none) it is a ball.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LampFire = {}

export type Fire = {
	outer: BasePart,
	inner: BasePart,
	lick: Beam,
	foot: Attachment,
	tip: Attachment,
	-- Of the outer one when it burns as it should.
	size: Vector3,
	-- Where on its own clock it is: no two are together.
	seed: number,
	shown: boolean,
	-- What was last written, so that it is not written again.
	blue: number,
	flare: boolean,
}

local MESH = "Lamplighter_Flame"
-- As large as the mesh is, for when there is none.
local PLAIN = Vector3.new(0.19, 0.4, 0.19)

LampFire.HOT = Color3.fromRGB(255, 108, 22)
LampFire.CORE = Color3.fromRGB(255, 218, 138)
LampFire.LIGHT = Color3.fromRGB(255, 160, 78)
LampFire.BLUE = Color3.fromRGB(58, 112, 255)
local BLUE_CORE = Color3.fromRGB(168, 204, 255)
LampFire.FLARE = Color3.fromRGB(255, 66, 48)
local FLARE_CORE = Color3.fromRGB(255, 226, 206)

-- How clear the outer one is, and how large the one in it.
local CLEAR = 0.42
local WITHIN = 0.6
--[[ When in a reload the bottle is off and the flame with it, and when the new gas lights: shares of it, for
     the hands (Weapon/Guns/Plays), the lantern in them and everybody else's. ]]
LampFire.OUT, LampFire.LIT = 0.16, 0.9
-- The bead that is left: how high and how wide, as a share of the whole.
local BEAD_HIGH, BEAD_WIDE = 0.24, 0.42

local LICK = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.55),
	NumberSequenceKeypoint.new(0.35, 0.35),
	NumberSequenceKeypoint.new(1, 1),
})
local LICKS = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 190, 96)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 122, 30)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(196, 38, 10)),
})
local FLARES = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 190)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 72, 52)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 14, 20)),
})

local template: BasePart? = nil

--[[ The mesh of the flame, out of the gun it came with. Looked for until it is there. ]]
function LampFire.template(): BasePart?
	if template and template.Parent then
		return template
	end
	template = nil
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local found = assets and assets:FindFirstChild(MESH, true)
	if found and found:IsA("BasePart") then
		template = found
	end
	return template
end

-- Whatever is copied out of a gun, as a thing that only is to be seen.
function LampFire.plain(part: BasePart, name: string)
	for _, child in part:GetChildren() do
		child:Destroy()
	end
	for attribute in part:GetAttributes() do
		part:SetAttribute(attribute, nil)
	end
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Massless = true
end

local function drop(from: BasePart?, name: string, parent: Instance): BasePart
	local part: BasePart
	if from then
		part = from:Clone()
	else
		local ball = Instance.new("Part")
		ball.Shape = Enum.PartType.Ball
		part = ball
	end
	LampFire.plain(part, name)
	if part:IsA("MeshPart") then
		pcall(function()
			part.TextureID = ""
		end)
	end
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	part.Parent = parent
	return part
end

local seeds = 0

--[[ One more, out. `size` is how large it burns; without it as large as the mesh is. ]]
function LampFire.new(parent: Instance, name: string, from: BasePart?, size: Vector3?): Fire
	local mesh = from or LampFire.template()
	local whole = size or (if mesh then mesh.Size else PLAIN)
	local outer = drop(mesh, name, parent)
	local inner = drop(mesh, name .. "Core", parent)
	inner.Color = LampFire.CORE
	outer.Color = LampFire.HOT
	local foot = Instance.new("Attachment")
	foot.Name = "Foot"
	foot.Parent = outer
	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.Parent = outer
	local lick = Instance.new("Beam")
	lick.Name = "Lick"
	lick.Attachment0 = foot
	lick.Attachment1 = tip
	lick.FaceCamera = true
	lick.Segments = 6
	lick.LightInfluence = 0
	lick.LightEmission = 0.9
	lick.Brightness = 1.3
	lick.Color = LICKS
	lick.Transparency = LICK
	lick.Enabled = false
	lick.Parent = outer
	seeds += 1
	return {
		outer = outer,
		inner = inner,
		lick = lick,
		foot = foot,
		tip = tip,
		size = whole,
		seed = (seeds * 7.31) % 40,
		shown = false,
		blue = 0,
		flare = false,
	}
end

-- Whether it is a flare's, which burns red and white, or a lantern's.
function LampFire.wear(fire: Fire, flare: boolean)
	fire.blue = 0
	fire.flare = flare
	fire.outer.Color = if flare then LampFire.FLARE else LampFire.HOT
	fire.inner.Color = if flare then FLARE_CORE else LampFire.CORE
	fire.lick.Color = if flare then FLARES else LICKS
end

function LampFire.hide(fire: Fire)
	if fire.shown then
		fire.shown = false
		fire.outer.Transparency = 1
		fire.inner.Transparency = 1
		fire.lick.Enabled = false
	end
end

-- Between -1 and 1, never twice the same for long, and never quick enough to be a flash.
local function wave(at: number): number
	return math.sin(at) * 0.6 + math.sin(at * 1.73 + 1.1) * 0.4
end

--[[ Puts it on `foot`, its own top along that frame's Y. `clear` is how much of it is to be seen through
     besides (one right before somebody's eyes), and `lean` where its tip is drawn to, in its own frame. ]]
function LampFire.put(
	fire: Fire,
	foot: CFrame,
	level: number,
	blue: number,
	clock: number,
	clear: number?,
	lean: Vector3?
)
	if level <= 0.02 and blue <= 0.02 then
		LampFire.hide(fire)
		return
	end
	local at = clock * 6.1 + fire.seed
	local up = wave(at)
	local high = (0.35 + 0.65 * math.min(level, 1.6)) * (1 + 0.17 * up * (1 - blue))
	local wide = (0.55 + 0.45 * math.min(level, 1.35)) * (1 - 0.09 * up * (1 - blue))
	high += (BEAD_HIGH - high) * blue
	wide += (BEAD_WIDE - wide) * blue
	local size = Vector3.new(fire.size.X * wide, fire.size.Y * high, fire.size.Z * wide)
	local still = 1 - blue
	local tilt = CFrame.Angles(
		0.1 * wave(at * 0.71 + 4) * still,
		clock * 0.9 + fire.seed,
		0.1 * wave(at * 0.83) * still
	)
	local frame = foot * tilt
	local outer, inner = fire.outer, fire.inner
	outer.Size = size
	outer.CFrame = frame * CFrame.new(0, size.Y / 2, 0)
	local small = size * WITHIN
	inner.Size = small
	inner.CFrame = frame * CFrame.new(0, small.Y / 2 + size.Y * 0.05, 0)

	local through = clear or 0
	outer.Transparency = CLEAR + (1 - CLEAR) * through
	inner.Transparency = 0.04 + 0.96 * through
	if math.abs(blue - fire.blue) > 0.02 then
		fire.blue = blue
		if not fire.flare then
			outer.Color = LampFire.HOT:Lerp(LampFire.BLUE, blue)
			inner.Color = LampFire.CORE:Lerp(BLUE_CORE, blue)
		end
	end

	local lick = fire.lick
	local licks = blue < 0.5 and through < 0.7
	if licks then
		local own = outer.CFrame
		local over = foot.Position
			+ foot.UpVector * (size.Y * (1.3 + 0.25 * wave(at * 1.31 + 2)))
			+ foot:VectorToWorldSpace(lean or Vector3.zero)
		fire.foot.Position = Vector3.new(0, -size.Y * 0.42, 0)
		fire.tip.Position = own:PointToObjectSpace(over)
		lick.Width0 = size.X * 1.5
		lick.Width1 = size.X * 0.15
		lick.CurveSize0 = size.Y * 0.3 * wave(at * 0.9)
		lick.CurveSize1 = size.Y * 0.35 * wave(at * 1.1 + 3)
	end
	if lick.Enabled ~= licks then
		lick.Enabled = licks
	end
	fire.shown = true
end

-- What the light under it is, and how strong, as a share. It breathes, and it does not flicker.
function LampFire.color(blue: number): Color3
	return LampFire.LIGHT:Lerp(LampFire.BLUE, blue)
end

function LampFire.bright(fire: Fire, level: number, blue: number, clock: number): number
	return math.min(level, 1.35) * (1 + 0.07 * wave(clock * 4.3 + fire.seed)) * (1 - blue) + 0.14 * blue
end

--[[ How much a lantern burns with `ammo` of `full` left in its bottle: a little less with every one that
     leaves. With none left it is the bead. ]]
function LampFire.levelOf(ammo: number, full: number): (number, number)
	if ammo <= 0 then
		return 0, 1
	end
	return 0.62 + 0.38 * math.clamp(ammo / math.max(full, 1), 0, 1), 0
end

function LampFire.destroy(fire: Fire)
	fire.outer:Destroy()
	fire.inner:Destroy()
end

return LampFire
