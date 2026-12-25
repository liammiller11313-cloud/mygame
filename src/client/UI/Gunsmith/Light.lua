--!strict
--[[
	Light — the lamp over the workbench, and the world's light put away for as long as somebody sits at it.

	── THE KEY LIGHT IS THE SUN ────────────────────────────────────────────────
	A gun that lies on a mat without a shadow under it floats. The place's Lighting draws a sharp shadow
	for the sun and for nothing else, so the lamp's light on the bench is the sun: stood where the lamp
	hangs, colored like it, and it flickers and dips by Lighting.Brightness. The SpotLight in the lamp makes
	the pool of light on the wood and throws no shadow. Up here nothing else is in the sun's way.

	The board on the wall faces the room, with the lamp's light behind it, so for whoever looks at the board
	or holds a gun up in front of it the light comes from the front. It wanders round while the camera does.

	── WHOSE LIGHTING IT IS ────────────────────────────────────────────────────
	Not this file's: the server writes it ten times a second and the place has a Sky and effects of its
	own. This is done as the Campaign's film does it (Effects/Intro/Night, which has the whole of why):
	every value is written again on every frame, what the server wrote in between is remembered, and at the
	end each property gets exactly that. None of these numbers is one the server or the film would write.
]]

local Lighting = game:GetService("Lighting")

local Light = {}
Light.__index = Light

-- Toward the lamp, in the bench's frame, which stands square to the world.
local OVER = Vector3.new(-0.42, 1, -0.2).Unit
local FRONT = Vector3.new(-0.42, 0.72, 0.62).Unit

--[[ How much of the sky is mirrored while a gun in gold lies there, for WORLD's share of it otherwise. Roblox makes
     a metal of what is metal only as far as this goes, and lights the rest of it like wood: the bench's steel is
     dark and worn and looks right with little of it. This is what a round has in the evening. ]]
local GILT = 0.6137

-- What the world is lit with while the lamp is fully on, and what is left of it with the lamp out.
local BRIGHT = 2.1137
local WARM = Color3.fromRGB(63, 37, 13)
local WORLD: { [string]: any } = {
	ExposureCompensation = 0.1237,
	Ambient = Color3.fromRGB(37, 33, 41),
	OutdoorAmbient = Color3.fromRGB(43, 41, 53),
	EnvironmentDiffuseScale = 0.1237,
	EnvironmentSpecularScale = 0.3137,
	FogStart = 9137,
	FogEnd = 99137,
	GlobalShadows = true,
}
local HUNG: { [string]: { [string]: any } } = {
	Atmosphere = { Density = 0.00041, Haze = 0.00041, Glare = 0.00041 },
	Sky = { StarCount = 41, CelestialBodiesShown = false },
	ColorCorrectionEffect = { Enabled = false },
	BloomEffect = { Enabled = false },
	BlurEffect = { Enabled = false },
	DepthOfFieldEffect = { Enabled = false },
	SunRaysEffect = { Enabled = false },
}
-- The client's own grade: the player's brightness setting is in it.
local NOT_OURS = "FL_Overlay"

type Held = { instance: any, wants: { [string]: any }, ours: { [string]: any }, theirs: { [string]: any } }

--[[
	The hour and the latitude at which the sun stands there.

	The sun goes round from +X at six to -X at six in the evening, and that circle is tilted toward Z by the
	latitude less the tilt of the earth on the day the place's clock is at. Which day that is, and with it
	the sign and the size of the tilt, is the engine's to say, so the answer is asked for: the four ways it
	can be are tried once and the sun itself says which was right.
]]
local EARTH = 23.44
local function hourOf(toward: Vector3): number
	return 12 - math.deg(math.atan2(toward.X, toward.Y)) / 15
end
local function tiltOf(toward: Vector3): number
	return math.deg(math.asin(math.clamp(toward.Z, -1, 1)))
end

type Rule = { base: number, sign: number }
local RULES: { Rule } = {
	{ base = EARTH, sign = 1 },
	{ base = 0, sign = 1 },
	{ base = -EARTH, sign = 1 },
	{ base = 0, sign = -1 },
}

local function learn(): Rule
	local hour, latitude = Lighting.ClockTime, Lighting.GeographicLatitude
	local best, how = -math.huge, RULES[1]
	pcall(function()
		for _, rule in RULES do
			Lighting.ClockTime = hourOf(FRONT)
			Lighting.GeographicLatitude = math.clamp(rule.base + rule.sign * tiltOf(FRONT), -90, 90)
			local near = Lighting:GetSunDirection():Dot(FRONT)
			if near > best + 1e-3 then
				best, how = near, rule
			end
		end
	end)
	Lighting.ClockTime, Lighting.GeographicLatitude = hour, latitude
	return how
end

export type Light = typeof(setmetatable(
	{} :: {
		held: { Held },
		lighting: Held,
		rule: Rule,
		grade: ColorCorrectionEffect,
		watch: RBXScriptConnection?,
		pool: SpotLight,
		glow: { { light: any, full: number } },
		bulb: { BasePart },
		level: number,
		front: number,
		done: boolean,
	},
	Light
))

local function hold(self: Light, instance: any, wants: { [string]: any }): Held
	local held = { instance = instance, wants = wants, ours = {}, theirs = {} }
	table.insert(self.held, held)
	return held
end

local function take(self: Light, child: Instance)
	local wants = HUNG[child.ClassName]
	for _, held in self.held do
		if held.instance == child then
			return
		end
	end
	if wants and child.Name ~= NOT_OURS then
		hold(self, child, wants)
	end
end

local function press(held: Held)
	local instance = held.instance
	for property, wanted in held.wants do
		local there = instance[property]
		if held.ours[property] == nil or there ~= held.ours[property] then
			held.theirs[property] = there
		end
		instance[property] = wanted
		-- Read back: a number is kept shorter than it was given.
		held.ours[property] = instance[property]
	end
end

local function release(held: Held)
	local instance = held.instance
	for property, value in held.theirs do
		if instance[property] == held.ours[property] then
			instance[property] = value
		end
	end
	table.clear(held.theirs)
end

-- A small thing nobody sees, for a light to be in.
local function carrier(parent: Instance, name: string, at: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = at
	part.Parent = parent
	return part
end

--[[ `set` is where the bench stands, `at` its frame, `lamp` where the lamp's mouth is in it. The effect it
     brings hangs on the camera. Nothing of the world is written yet: `step` does that. ]]
function Light.new(set: Instance, camera: Instance, at: CFrame, lamp: Vector3): Light
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "FL_BenchGrade"
	grade.Contrast = 0.08
	grade.Saturation = 0.05
	grade.TintColor = Color3.fromRGB(255, 249, 241)
	grade.Parent = camera

	local shade = carrier(set, "LampLight", at * CFrame.new(lamp))
	local pool = Instance.new("SpotLight")
	pool.Face = Enum.NormalId.Bottom
	pool.Angle = 96
	pool.Range = 22
	pool.Brightness = 2.4
	pool.Color = Color3.fromRGB(255, 208, 154)
	pool.Shadows = false
	pool.Parent = shade

	local window = carrier(set, "WindowLight", at * CFrame.new(9, 4.5, 2))
	local cold = Instance.new("PointLight")
	cold.Range = 16
	cold.Brightness = 0.7
	cold.Color = Color3.fromRGB(140, 170, 220)
	cold.Shadows = false
	cold.Parent = window

	local self: Light = setmetatable({
		held = {},
		lighting = nil :: any,
		rule = learn(),
		grade = grade,
		watch = nil,
		pool = pool,
		glow = {},
		bulb = {},
		level = 0,
		front = 0,
		done = false,
	}, Light) :: any
	--[[ What comes back from the wood: without it the near side of everything is a hole. (A phone went without it until
	     a real picture showed the wall behind the bench black and the cans on the shelf too dark to choose from.) ]]
	local fill = carrier(set, "FillLight", at * CFrame.new(-0.4, 3.2, 7))
	local warm = Instance.new("PointLight")
	warm.Range = 14
	warm.Brightness = 0.35
	warm.Color = Color3.fromRGB(255, 196, 140)
	warm.Shadows = false
	warm.Parent = fill
	table.insert(self.glow, { light = warm, full = warm.Brightness })
	table.insert(self.glow, { light = pool, full = pool.Brightness })

	self.lighting = hold(self, Lighting, table.clone(WORLD))
	for _, child in Lighting:GetChildren() do
		take(self, child)
	end
	self.watch = Lighting.ChildAdded:Connect(function(child: Instance)
		if not self.done then
			take(self, child)
		end
	end)
	return self
end

-- The glass in the lamp, which is as bright as the lamp is.
function Light.shine(self: Light, parts: { BasePart })
	self.bulb = parts
end

--[[ One frame of it. `level` is how bright the lamp burns, 0 to 1, `front` how far round the light has come to
     the front, 0 over the bench to 1, and `gilt` how much of a golden gun lies there. ]]
function Light.step(self: Light, level: number, front: number, gilt: number)
	if self.done then
		return
	end
	self.level, self.front = level, front
	local toward = OVER:Lerp(FRONT, front).Unit
	local wants = self.lighting.wants
	wants.ClockTime = hourOf(toward)
	wants.GeographicLatitude = math.clamp(self.rule.base + self.rule.sign * tiltOf(toward), -90, 90)
	wants.Brightness = 0.0337 + BRIGHT * level
	wants.ColorShift_Top = Color3.new():Lerp(WARM, level)
	wants.EnvironmentSpecularScale = WORLD.EnvironmentSpecularScale
		+ (GILT - WORLD.EnvironmentSpecularScale) * gilt
	for index = #self.held, 1, -1 do
		local held = self.held[index]
		if held.instance ~= Lighting and held.instance.Parent ~= Lighting then
			release(held)
			table.remove(self.held, index)
		else
			press(held)
		end
	end
	for _, glow in self.glow do
		glow.light.Brightness = glow.full * level
	end
	for _, part in self.bulb do
		part.Color = Color3.fromRGB(58, 44, 30):Lerp(Color3.fromRGB(255, 226, 172), level)
	end
end

-- Everything as whoever owns it last wanted it. One thing that fails costs none of the others.
function Light.destroy(self: Light)
	if self.done then
		return
	end
	self.done = true
	if self.watch then
		self.watch:Disconnect()
		self.watch = nil
	end
	for _, held in self.held do
		pcall(release, held)
	end
	table.clear(self.held)
	self.grade:Destroy()
end

return Light
