--!strict
--[[
	Fireworks — the Fourth of July, away from the gun: its rocket in the air, and the five bursts.

	── THE ROCKET ──────────────────────────────────────────────────────────────
	The server flies one small part nobody sees (Attributes.FireworkTag). This dresses it: the red rocket out of
	the gun, a screw of sparks that winds round its way, smoke that stays behind, and a whistle that goes
	along with it. It leaves the mouth of the tube, and is where the server has it within a moment.

	── THE BURST ───────────────────────────────────────────────────────────────
	The FireworkBurst remote says where, on what, and which of the five. What a star does is
	Effects/FireworkShapes: here it is a small ball that glows, with a Trail behind it, and all of those of a
	burst are moved in one call. Smoke, embers and the cracks of the golden one are particles, and never more
	than PARTICLES of them a burst.

	── A MOMENT OF LIGHT ───────────────────────────────────────────────────────
	Each lights everything round it once and lets go. Never the screen: the light is in the place, less of it
	the nearer the eye is, and less in front of something white (FlashlightController.getShare). And never more
	than three in a second: a fourth burst in that second comes with its stars and without its flash.

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	Everything is made once, with the first rocket anybody fires, and lent out after that. A fifth burst at
	the same time takes the oldest one's things. A round without the gun makes nothing.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Device = require(Shared.Util.Device)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local Client = script.Parent.Parent
local Buses = require(Client.Audio.Buses)
local UiMotion = require(Client.UI.UiMotion)
local FireworkShapes = require(script.Parent.FireworkShapes)
local LampFire = require(script.Parent.LampFire)
local SpecialCarriers = require(script.Parent.SpecialCarriers)
local SpecialSound = require(script.Parent.SpecialSound)

local Fireworks = {}

local FA = Attributes.Firework

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local AWAY = CFrame.new(0, -4000, 0)

-- How many at once, and how many particles one may have. Both are less on a weak device.
local BURSTS, ROCKETS = 4, 6
local PARTICLES = 110
-- How many of the golden stars that end crack with sparks of their own, and how many each.
local CRACKS, SPLINTERS = 9, 6
-- Beyond this, in studs, a burst has half of its stars and nothing small.
local FAR = 220

-- The light: how strong, how far on something and in the air, how soon it is all there.
local LIGHT, REACH, REACH_AIR, RISES = 5, 44, 60, 0.05
local FLASHES, FLASH_SPAN = 3, 1
-- Nearer than this the eye is spared, and at this share for whoever wants less motion.
local SPARED, CALM = 26, 0.4

-- The rocket: how fast it turns, how wide the screw of its sparks is, and how soon it is on its real way.
local TURNS, SCREW, JOINS = 5, 0.34, 0.2
local WHISTLE_FADES = 0.12

type Star = FireworkShapes.Star

type Burst = {
	root: Part,
	light: PointLight,
	smoke: ParticleEmitter,
	embers: ParticleEmitter,
	core: Part,
	balls: { Part },
	trails: { Trail },
	cracks: { { at: Attachment, sparks: ParticleEmitter } },
	-- Of the one it shows now.
	live: boolean,
	from: number,
	look: number,
	at: Vector3,
	out: Vector3?,
	bright: number,
	stars: { Star },
	put: { CFrame },
	moved: { BasePart },
	cracked: number,
	-- What each ball was last given: its color's step and whether it is seen.
	step: { number },
	heard: boolean,
}

type Rocket = {
	body: { BasePart },
	-- Where each of those is on the rocket, whose front is -Z.
	rest: { CFrame },
	tail: Part,
	inner: Part,
	screw: Attachment,
	screwEdge: Attachment,
	trail: Trail,
	sparks: ParticleEmitter,
	smoke: ParticleEmitter,
	light: PointLight,
	sound: Sound,
	loud: number,
	-- What it is on, from when, and how far beside its real way it began.
	part: BasePart?,
	from: number,
	beside: Vector3,
	ended: number,
}

local trove = Trove.new()
local folder: Folder? = nil
local bursts: { Burst } = {}
local rockets: { Rocket } = {}
local cursor = 0
local quality = 1
local flashes: { number } = {}
local random = Random.new()

local function weak(): boolean
	return Device.pick({ Mobile = true, Tablet = true }, false) == true or quality < 0.6
end

-- ── made once ───────────────────────────────────────────────────────────────

local function newPart(name: string, shape: Enum.PartType, size: Vector3): Part
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	LampFire.plain(part, name)
	part.Transparency = 1
	part.CFrame = AWAY
	part.Parent = folder
	return part
end

local function keys(list: { { number } }): NumberSequence
	local all = {}
	for _, key in list do
		table.insert(all, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	return NumberSequence.new(all)
end

local TRAIL_FADE = keys({ { 0, 0.05 }, { 0.3, 0.3 }, { 1, 1 } })
local TRAIL_THIN = keys({ { 0, 1 }, { 0.5, 0.55 }, { 1, 0.08 } })

-- What a trail is colored like, made once for each color of each look.
local COLORS: { { ColorSequence } } = {}
for i, look in FireworkShapes.Looks do
	COLORS[i] = {}
	for k, tones in look.colors do
		COLORS[i][k] = ColorSequence.new({
			ColorSequenceKeypoint.new(0, tones[1]),
			ColorSequenceKeypoint.new(0.35, tones[2]),
			ColorSequenceKeypoint.new(1, tones[3]),
		})
	end
end

local function newBurst(): Burst
	local root = newPart("FL_FireworkBurst", Enum.PartType.Block, Vector3.new(0.4, 0.4, 0.4))
	local light = Instance.new("PointLight")
	light.Shadows = false
	light.Enabled = false
	light.Parent = root

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = SMOKE
	smoke.Size = keys({ { 0, 2.5 }, { 0.3, 6 }, { 1, 9 } })
	smoke.Transparency = keys({ { 0, 0.86 }, { 0.15, 0.78 }, { 1, 1 } })
	smoke.Lifetime = NumberRange.new(1.6, 2.6)
	smoke.Speed = NumberRange.new(4, 9)
	smoke.Drag = 2.4
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-14, 14)
	smoke.LightInfluence = 0.7
	smoke.Rate = 0
	smoke.Enabled = false
	smoke.Parent = root

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Texture = SPARK
	embers.Size = keys({ { 0, 0.42 }, { 0.6, 0.26 }, { 1, 0 } })
	embers.Transparency = keys({ { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } })
	embers.Lifetime = NumberRange.new(0.7, 1.5)
	embers.Speed = NumberRange.new(14, 42)
	embers.Drag = 3
	embers.Acceleration = Vector3.new(0, -9, 0)
	embers.SpreadAngle = Vector2.new(180, 180)
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Rate = 0
	embers.Enabled = false
	embers.Parent = root

	local burst: Burst = {
		root = root,
		light = light,
		smoke = smoke,
		embers = embers,
		core = newPart("Heart", Enum.PartType.Ball, Vector3.new(1.5, 1.5, 1.5)),
		balls = {},
		trails = {},
		cracks = {},
		live = false,
		from = 0,
		look = 1,
		at = Vector3.zero,
		out = nil,
		bright = 0,
		stars = {},
		put = {},
		moved = {},
		cracked = 0,
		step = {},
		heard = false,
	}
	burst.core.Material = Enum.Material.Neon

	local most = 0
	for _, look in FireworkShapes.Looks do
		most = math.max(most, if weak() then look.least else look.most)
	end
	for i = 1, most do
		local ball = newPart("Star", Enum.PartType.Ball, Vector3.new(0.34, 0.34, 0.34))
		ball.Material = Enum.Material.Neon
		local above = Instance.new("Attachment")
		above.Position = Vector3.new(0, 0.2, 0)
		above.Parent = ball
		local below = Instance.new("Attachment")
		below.Position = Vector3.new(0, -0.2, 0)
		below.Parent = ball
		local trail = Instance.new("Trail")
		trail.Attachment0 = above
		trail.Attachment1 = below
		trail.FaceCamera = true
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Brightness = 1.6
		trail.Transparency = TRAIL_FADE
		trail.WidthScale = TRAIL_THIN
		trail.MinLength = 0.05
		trail.Enabled = false
		trail.Parent = ball
		burst.balls[i], burst.trails[i] = ball, trail
		burst.put[i] = AWAY
		burst.step[i] = 0
	end
	for i = 1, if weak() then math.ceil(CRACKS / 2) else CRACKS do
		local at = Instance.new("Attachment")
		at.Name = "Crack"
		at.Parent = root
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = SPARK
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 246, 214), Color3.fromRGB(255, 178, 60))
		sparks.Size = keys({ { 0, 0.5 }, { 0.5, 0.36 }, { 1, 0 } })
		sparks.Lifetime = NumberRange.new(0.12, 0.34)
		sparks.Speed = NumberRange.new(9, 20)
		sparks.Drag = 4
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.LightEmission = 1
		sparks.LightInfluence = 0
		sparks.Rate = 0
		sparks.Enabled = false
		sparks.Parent = at
		burst.cracks[i] = { at = at, sparks = sparks }
	end
	return burst
end

--[[ What the rocket is made of: the one out of the gun, or, where that has none, a red stick with a cone. Each
     part with its place on it, whose front is -Z. ]]
local function newBody(): ({ BasePart }, { CFrame })
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local mesh = assets and assets:FindFirstChild("FourthOfJuly_Mag", true)
	if mesh and mesh:IsA("BasePart") then
		local part = mesh:Clone()
		LampFire.plain(part, "FL_FireworkRocket")
		-- (It keeps its picture, which `plain` takes off with everything else that hangs on it.)
		for _, child in mesh:GetChildren() do
			if child:IsA("SurfaceAppearance") then
				child:Clone().Parent = part
			end
		end
		part.Transparency = 1
		part.CFrame = AWAY
		part.Parent = folder
		return { part }, { CFrame.identity }
	end
	local stick = newPart("FL_FireworkRocket", Enum.PartType.Block, Vector3.new(0.3, 0.3, 0.9))
	stick.Color = Color3.fromRGB(186, 34, 30)
	local cone = newPart("FL_FireworkRocketTip", Enum.PartType.Ball, Vector3.new(0.34, 0.34, 0.34))
	cone.Color = Color3.fromRGB(232, 226, 214)
	return { stick, cone }, { CFrame.new(0, 0, 0.1), CFrame.new(0, 0, -0.42) }
end

local function newRocket(): Rocket
	local body, rest = newBody()
	local tail = newPart("FL_FireworkTail", Enum.PartType.Ball, Vector3.new(0.34, 0.34, 0.8))
	tail.Material = Enum.Material.Neon
	tail.Color = LampFire.HOT
	local inner = newPart("FL_FireworkTailCore", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.46))
	inner.Material = Enum.Material.Neon
	inner.Color = LampFire.CORE
	local screw = Instance.new("Attachment")
	screw.Name = "Screw"
	screw.Parent = tail
	local edge = Instance.new("Attachment")
	edge.Name = "ScrewEdge"
	edge.Parent = tail
	local trail = Instance.new("Trail")
	trail.Attachment0 = screw
	trail.Attachment1 = edge
	trail.FaceCamera = true
	trail.Lifetime = 0.55
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Brightness = 1.5
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 200)),
		ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 160, 52)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 40, 20)),
	})
	trail.Transparency = TRAIL_FADE
	trail.WidthScale = TRAIL_THIN
	trail.Enabled = false
	trail.Parent = tail

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Texture = SPARK
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 230, 170), Color3.fromRGB(255, 120, 36))
	sparks.Size = keys({ { 0, 0.3 }, { 1, 0 } })
	sparks.Lifetime = NumberRange.new(0.25, 0.6)
	sparks.Speed = NumberRange.new(3, 9)
	sparks.Drag = 2
	sparks.Acceleration = Vector3.new(0, -8, 0)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Rate = 46
	sparks.Enabled = false
	sparks.Parent = screw

	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(196, 186, 178), Color3.fromRGB(92, 90, 96))
	smoke.Size = keys({ { 0, 0.4 }, { 1, 2.1 } })
	smoke.Transparency = keys({ { 0, 0.55 }, { 0.2, 0.62 }, { 1, 1 } })
	smoke.Lifetime = NumberRange.new(0.8, 1.4)
	smoke.Speed = NumberRange.new(0.3, 1.2)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.LightInfluence = 1
	smoke.Rate = 34
	smoke.Enabled = false
	smoke.Parent = tail

	local light = Instance.new("PointLight")
	light.Color = LampFire.LIGHT
	light.Range = 13
	light.Brightness = 1.4
	light.Shadows = false
	light.Enabled = false
	light.Parent = tail

	local whistle = Instance.new("Sound")
	whistle.Name = "Whistle"
	whistle.RollOffMode = Enum.RollOffMode.InverseTapered
	whistle.Parent = tail
	return {
		body = body,
		rest = rest,
		tail = tail,
		inner = inner,
		screw = screw,
		screwEdge = edge,
		trail = trail,
		sparks = sparks,
		smoke = smoke,
		light = light,
		sound = whistle,
		loud = 0,
		part = nil,
		from = 0,
		beside = Vector3.zero,
		ended = -math.huge,
	}
end

--[[ All of it, before the first burst: a frame with half a hundred new parts belongs behind the trigger, not
     into the middle of the picture. ]]
local function ready()
	if #bursts > 0 or not folder then
		return
	end
	for i = 1, if weak() then BURSTS - 1 else BURSTS do
		bursts[i] = newBurst()
	end
end

-- ── a burst ─────────────────────────────────────────────────────────────────

local function hush(burst: Burst)
	burst.live = false
	burst.light.Enabled = false
	burst.core.Transparency = 1
	for i, ball in burst.balls do
		ball.Transparency = 1
		burst.trails[i].Enabled = false
		burst.trails[i]:Clear()
		burst.step[i] = 0
	end
end

-- How much of its light a burst gets: nothing of it when there have been enough in the last second.
local function lit(at: Vector3, now: number): number
	while flashes[1] and now - flashes[1] > FLASH_SPAN do
		table.remove(flashes, 1)
	end
	if #flashes >= FLASHES then
		return 0
	end
	table.insert(flashes, now)
	local camera = Workspace.CurrentCamera
	local near = if camera then (camera.CFrame.Position - at).Magnitude else SPARED
	local share = 0.35 + 0.65 * math.clamp(near / SPARED, 0, 1)
	if near < SPARED * 1.5 then
		local torch: any = Registry.find("FlashlightController")
		if torch and typeof(torch.getShare) == "function" then
			share *= torch:getShare() ^ 0.5
		end
	end
	return share * (if UiMotion.isReduced() then CALM else 1)
end

--[[ A firework goes off: `position` is where, `out` the way out of what it hit, or nil in the air, and
     `number` which of the five it is. ]]
function Fireworks:burst(position: Vector3, out: Vector3?, number: number)
	ready()
	local camera = Workspace.CurrentCamera
	if #bursts == 0 or not camera then
		return
	end
	local now = os.clock()
	local which = ((math.floor(number) - 1) % FireworkShapes.Count) + 1
	local look = FireworkShapes.Looks[which]
	cursor = cursor % #bursts + 1
	for i = 1, #bursts do
		local free = (cursor + i - 2) % #bursts + 1
		if not bursts[free].live then
			cursor = free
			break
		end
	end
	local burst = bursts[cursor]
	if burst.live then
		hush(burst)
	end

	local at = if out then position + out * FireworkShapes.Lift else position
	local eye = camera.CFrame.Position - at
	local away = eye.Magnitude
	local far = away > FAR
	local count = if weak() then look.least else look.most
	count = math.min(if far then math.ceil(count * 0.6) else count, #burst.balls)
	burst.live = true
	burst.from = now
	burst.look = which
	burst.at = at
	burst.out = out
	burst.cracked = 0
	burst.heard = false
	burst.stars = FireworkShapes.stars(
		which,
		count,
		out,
		if away > 0.1 then eye.Unit else Vector3.zAxis,
		function()
			return random:NextNumber()
		end
	)
	burst.root.CFrame = CFrame.new(at)

	table.clear(burst.moved)
	table.clear(burst.put)
	for i, star in burst.stars do
		local ball, trail = burst.balls[i], burst.trails[i]
		burst.moved[i], burst.put[i] = ball, CFrame.new(at)
		burst.step[i] = 0
		trail.Color = COLORS[which][star.color]
		trail.Lifetime = star.trail
		-- (From far off a trail as thin as it is up close is thinner than a pixel.)
		local wide = star.wide * math.clamp(away / 60, 1, 3)
		local above, below = trail.Attachment0, trail.Attachment1
		if above and below then
			above.Position = Vector3.new(0, wide / 2, 0)
			below.Position = Vector3.new(0, -wide / 2, 0)
		end
		ball.Size = Vector3.one * wide * 0.8
	end
	Workspace:BulkMoveTo(burst.moved, burst.put, Enum.BulkMoveMode.FireCFrameChanged)
	-- (Cleared once they are there, or each would draw a line from wherever it was.)
	for i in burst.stars do
		burst.trails[i]:Clear()
	end

	burst.bright = lit(at, now)
	burst.light.Color = look.light
	burst.light.Range = if out then REACH else REACH_AIR
	burst.light.Brightness = 0
	burst.light.Enabled = burst.bright > 0
	burst.core.CFrame = CFrame.new(at)
	burst.core.Color = look.light:Lerp(Color3.new(1, 1, 1), 0.7)
	burst.core.Transparency = if burst.bright > 0 and away > 8 then 0 else 1

	if not far then
		local share = (if weak() then 0.5 else 1) * math.clamp(quality, 0.35, 1)
		local tones = look.colors[1]
		burst.smoke.Color =
			ColorSequence.new(tones[2]:Lerp(Color3.fromRGB(120, 118, 124), 0.6), Color3.fromRGB(70, 70, 76))
		burst.embers.Color = ColorSequence.new(tones[1], tones[3])
		-- What cracks at its end has its own sparks later: the two together are never more than PARTICLES.
		local later = if which == 4 then #burst.cracks * SPLINTERS else 0
		local puffs = math.ceil(12 * share)
		burst.smoke:Emit(puffs)
		burst.embers:Emit(math.floor((PARTICLES - later - 12) * share * (if which == 2 then 0.35 else 0.55)))
	end
	SpecialSound.play("FireworkBurst", at)
end

local function stepBurst(burst: Burst, now: number)
	local t = now - burst.from
	local look = FireworkShapes.Looks[burst.look]
	local still = false
	for i, star in burst.stars do
		local glow = FireworkShapes.glow(star, t)
		local gone = t - star.from
		still = still or gone < star.life + star.trail
		if gone < star.life then
			burst.put[i] = CFrame.new(burst.at + FireworkShapes.over(star, t, burst.out, FireworkShapes.Lift))
		end
		--[[ White for a moment, then its color, then it goes: a few steps, and nothing is written in the frames
		     between them. ]]
		local tones = look.colors[star.color]
		local step = if gone < 0
			then 0
			elseif glow <= 0 then 7
			elseif gone < 0.12 then 1
			elseif glow >= 0.95 then 2
			elseif glow > 0.7 then 3
			elseif glow > 0.45 then 4
			elseif glow > 0.2 then 5
			else 6
		if step ~= burst.step[i] then
			burst.step[i] = step
			local ball, trail = burst.balls[i], burst.trails[i]
			if step == 7 then
				ball.Transparency = 1
				trail.Enabled = false
				if star.cracks and burst.cracked < #burst.cracks * 3 then
					burst.cracked += 1
					local crack = burst.cracks[(burst.cracked - 1) % #burst.cracks + 1]
					if burst.cracked <= #burst.cracks then
						crack.at.Position = burst.put[i].Position - burst.at
						crack.sparks:Emit(SPLINTERS)
					end
					if burst.cracked % 4 == 1 then
						SpecialSound.play("FireworkCrackle", burst.put[i].Position)
					end
				end
			else
				ball.Color = if step == 1
					then Color3.new(1, 1, 1)
					else tones[1]:Lerp(tones[2], math.min((step - 2) / 3, 1))
				ball.Transparency = if step <= 2 then 0 else (step - 2) * 0.2
				trail.Enabled = true
			end
		end
	end
	if #burst.moved > 0 then
		Workspace:BulkMoveTo(burst.moved, burst.put, Enum.BulkMoveMode.FireCFrameChanged)
	end

	if burst.bright > 0 then
		local up = math.clamp(t / RISES, 0, 1)
		local down = math.clamp(1 - (t - RISES) / look.fades, 0, 1)
		local bright = LIGHT * burst.bright * up * down * down
		burst.light.Brightness = bright
		burst.light.Enabled = bright > 0.01
		-- Its heart swells and is gone long before the stars are out.
		local swell = math.clamp(t / 0.16, 0, 1)
		if burst.core.Transparency < 1 then
			burst.core.Size = Vector3.one * (1 + 2.4 * swell)
			burst.core.Transparency = if swell >= 1 then 1 else 0.15 + 0.8 * swell
		end
	end
	if not still or t > look.long + 1.5 then
		hush(burst)
	end
end

-- ── the rocket ──────────────────────────────────────────────────────────────

-- The way a thing goes whose front is -Z.
local function wayOf(part: BasePart): Vector3
	local speed = part.AssemblyLinearVelocity
	return if speed.Magnitude > 5 then speed.Unit else part.CFrame.LookVector
end

local function show(rocket: Rocket, seen: boolean)
	local through = if seen then 0 else 1
	for _, part in rocket.body do
		part.Transparency = through
	end
	rocket.tail.Transparency = if seen then 0.35 else 1
	rocket.inner.Transparency = through
	rocket.trail.Enabled = seen
	rocket.sparks.Enabled = seen
	rocket.smoke.Enabled = seen
	rocket.light.Enabled = seen
end

local function began(part: Instance)
	if not part:IsA("BasePart") or not folder then
		return
	end
	ready()
	local now = os.clock()
	local rocket: Rocket? = nil
	for _, each in rockets do
		-- (One whose smoke still stands keeps it.)
		if not each.part and now - each.ended > 1.2 then
			rocket = each
			break
		end
	end
	if not rocket then
		if #rockets >= ROCKETS then
			return
		end
		rocket = newRocket()
		table.insert(rockets, rocket :: Rocket)
	end
	local mine = rocket :: Rocket
	part.Transparency = 1
	mine.part = part
	mine.from = now
	local by = part:GetAttribute(FA.By)
	local mouth = SpecialCarriers.mouthOf(if typeof(by) == "number" then by else nil)
	mine.beside = if mouth and (mouth - part.Position).Magnitude < 30
		then mouth - part.Position
		else Vector3.zero
	local share = if weak() then 0.5 else 1
	mine.sparks.Rate = 46 * share
	mine.smoke.Rate = 34 * share
	local frame = CFrame.lookAlong(part.Position + mine.beside, wayOf(part))
	mine.tail.CFrame = frame
	mine.trail:Clear()
	show(mine, true)

	local definition = AudioConfig.Special.RocketWhistle
	if AudioConfig.isConfigured(definition) then
		local whistle = mine.sound
		whistle.SoundId = AudioConfig.pickId(definition)
		mine.loud = definition.volume * Buses:join(whistle, "World")
		whistle.Volume = mine.loud
		whistle.PlaybackSpeed = random:NextNumber(definition.pitchMin, definition.pitchMax)
		whistle.RollOffMinDistance = definition.rollOffMin
		whistle.RollOffMaxDistance = definition.rollOffMax
		whistle.TimePosition = 0
		whistle:Play()
	end
end

local function ended(part: Instance)
	for _, rocket in rockets do
		if rocket.part == part then
			rocket.part = nil
			rocket.ended = os.clock()
			show(rocket, false)
		end
	end
end

local function stepRocket(rocket: Rocket, now: number)
	local part = rocket.part
	if not part then
		-- The whistle is cut off by the burst, softly enough not to click.
		if rocket.sound.IsPlaying then
			local left = 1 - (now - rocket.ended) / WHISTLE_FADES
			if left <= 0 then
				rocket.sound:Stop()
			else
				rocket.sound.Volume = rocket.loud * left
			end
		end
		return
	end
	if not part.Parent then
		ended(part)
		return
	end
	local age = now - rocket.from
	local join = math.clamp(age / JOINS, 0, 1)
	local over = 1 - join * join * (3 - 2 * join)
	local at = part.Position + rocket.beside * over
	local frame = CFrame.lookAlong(at, wayOf(part))
	local turned = frame * CFrame.Angles(0, 0, age * TURNS * 2 * math.pi)
	for i, piece in rocket.body do
		piece.CFrame = turned * rocket.rest[i]
	end
	local long = 0.8 + 0.25 * math.sin(age * 41)
	rocket.tail.Size = Vector3.new(0.34, 0.34, long)
	-- (It is put behind the rocket and does not turn: what screws round it is the attachment.)
	local behind = rocket.body[1].Size.Z / 2
	rocket.tail.CFrame = frame * CFrame.new(0, 0, behind + long * 0.35)
	rocket.inner.CFrame = frame * CFrame.new(0, 0, behind + 0.12)
	local angle = age * TURNS * 2 * math.pi
	local way = Vector3.new(math.cos(angle), math.sin(angle), 0)
	rocket.screw.Position = way * SCREW
	rocket.screwEdge.Position = way * (SCREW + 0.3)
end

-- ── what is asked from outside ──────────────────────────────────────────────

-- EFFECT QUALITY, from SettingsController.
function Fireworks:setQuality(value: number)
	quality = math.clamp(tonumber(value) or 1, 0, 1)
end

-- What is in the picture just now, for a test and for a look at what it costs.
function Fireworks:getCounts(): { bursts: number, stars: number, lights: number, rockets: number, parts: number }
	local counts = { bursts = 0, stars = 0, lights = 0, rockets = 0, parts = 0 }
	for _, burst in bursts do
		if burst.live then
			counts.bursts += 1
		end
		if burst.light.Enabled then
			counts.lights += 1
		end
		for _, ball in burst.balls do
			if ball.Transparency < 1 then
				counts.stars += 1
			end
		end
	end
	for _, rocket in rockets do
		if rocket.part then
			counts.rockets += 1
			counts.lights += 1
		end
	end
	counts.parts = if folder then #folder:GetChildren() else 0
	return counts
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function Fireworks:init()
	local made = Instance.new("Folder")
	made.Name = "FL_Fireworks"
	made.Parent = Workspace
	folder = trove:add(made)
end

function Fireworks:start()
	trove:connect(CollectionService:GetInstanceAddedSignal(Attributes.FireworkTag), began)
	trove:connect(CollectionService:GetInstanceRemovedSignal(Attributes.FireworkTag), ended)
	for _, part in CollectionService:GetTagged(Attributes.FireworkTag) do
		began(part)
	end
	trove:connect(Remotes.Event.FireworkBurst.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or typeof(payload.position) ~= "Vector3" then
			return
		end
		local out = if payload.inAir ~= true and typeof(payload.normal) == "Vector3"
			then payload.normal
			else nil
		self:burst(
			payload.position,
			if out and out.Magnitude > 0.1 then out.Unit else nil,
			tonumber(payload.look) or 1
		)
	end)
	trove:connect(RunService.RenderStepped, function()
		local now = os.clock()
		for _, burst in bursts do
			if burst.live then
				stepBurst(burst, now)
			end
		end
		for _, rocket in rockets do
			stepRocket(rocket, now)
		end
	end)
end

function Fireworks:destroy()
	trove:destroy()
	folder = nil
	table.clear(bursts)
	table.clear(rockets)
end

Registry.register("Fireworks", Fireworks)

return Fireworks
