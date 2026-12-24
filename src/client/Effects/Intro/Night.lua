--!strict
--[[
	Night — the light of the world while THE LAST QUIET NIGHT is on, and the round's own light
	again when it is over.

	── WHAT THE FILM NEEDS ─────────────────────────────────────────────────────
	Midnight, whatever hour the round begins at: it opens under a low sun, and that sun came in
	at the window of a living room at 9:58 PM. Next to no light from the sky, because the room
	is lit by what is on in it and each of those things goes out in turn. No fog: the round's is
	made for a street, and ten studs of living room were grey with it. And a grade of the film's
	own, warm while the bulb is on and cold and thin once it is not.

	── WHOSE LIGHTING IT IS ────────────────────────────────────────────────────
	Not this file's. The server writes it ten times a second (AtmosphereService), a write from
	here lasts until its next one, and the owner's place has a Sky and effects of its own. So
	every value the film wants is written again every frame. Before it is, the value there is
	read: when it is not what was put there last, the server has written since, and that is what
	it wants now. At the end each property is given exactly that. Nothing in Lighting is ever
	destroyed, moved or renamed, and the film's own grade hangs on the camera.

	Something put into Lighting while it runs is taken in the same way, and something that is
	taken out of it is let go.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IntroConfig = require(Shared.Config.IntroConfig)

local EVENTS = IntroConfig.Events

--[[ The world, from first to last. None of these is a round number the server would ever
     write by itself, because a value of its own that is the same as the film's cannot be told
     from the film's. ]]
local WORLD: { [string]: any } = {
	ClockTime = 0.0137,
	Brightness = 0.1537,
	ExposureCompensation = 0.2537,
	Ambient = Color3.fromRGB(31, 31, 39),
	OutdoorAmbient = Color3.fromRGB(30, 36, 51),
	EnvironmentDiffuseScale = 0.0337,
	EnvironmentSpecularScale = 0.1137,
	FogStart = 9037,
	FogEnd = 99937,
}

-- What hangs in Lighting, by class: put out, or made clear. What is not named here is left alone.
local HUNG: { [string]: { [string]: any } } = {
	Atmosphere = { Density = 0.00037, Haze = 0.00037, Glare = 0.00037 },
	Sky = { StarCount = 37, CelestialBodiesShown = false },
	ColorCorrectionEffect = { Enabled = false },
	BloomEffect = { Enabled = false },
	BlurEffect = { Enabled = false },
	DepthOfFieldEffect = { Enabled = false },
	SunRaysEffect = { Enabled = false },
}
-- The overlay's grade is this client's own and goes neutral for a film by itself (OverlayController).
local NOT_OURS = "FL_Overlay"

--[[ The grade, over the film: { from, brightness, contrast, saturation, tint }. Each eases
     into the next over BLEND. ]]
local BLEND = 1.2
local GRADE: { { any } } = {
	{ 0, 0, 0.06, 0.02, Color3.fromRGB(255, 247, 236) },
	{ EVENTS.SirenNear, 0, 0.09, -0.04, Color3.fromRGB(250, 246, 244) },
	{ EVENTS.Slam, 0.005, 0.12, -0.1, Color3.fromRGB(238, 242, 250) },
	{ EVENTS.BulbDies[1], 0.01, 0.1, -0.16, Color3.fromRGB(226, 235, 250) },
}

type Held = { instance: any, wants: { [string]: any }, ours: { [string]: any }, theirs: { [string]: any } }

local Night = {}
Night.__index = Night

export type Night = typeof(setmetatable(
	{} :: {
		held: { Held },
		grade: ColorCorrectionEffect,
		bloom: BloomEffect,
		watch: RBXScriptConnection?,
		done: boolean,
	},
	Night
))

local function hold(self: Night, instance: any, wants: { [string]: any })
	table.insert(self.held, { instance = instance, wants = wants, ours = {}, theirs = {} })
end

local function take(self: Night, child: Instance)
	local wants = HUNG[child.ClassName]
	for _, held in self.held do
		if held.instance == child then
			-- Out of Lighting and back in it between two frames: it is held as it was, or its own values would be lost.
			return
		end
	end
	if wants and child.Name ~= NOT_OURS then
		hold(self, child, wants)
	end
end

--[[ One thing's values as the film wants them, and theirs written down first. What was put
     there is read back, because a number is kept shorter than it was given. ]]
local function press(held: Held)
	local instance = held.instance
	for property, wanted in held.wants do
		local there = instance[property]
		if held.ours[property] == nil or there ~= held.ours[property] then
			held.theirs[property] = there
			instance[property] = wanted
			held.ours[property] = instance[property]
		end
	end
end

local function release(held: Held)
	local instance = held.instance
	for property, value in held.theirs do
		-- Written since the last frame: that is newer than what was written down.
		if instance[property] == held.ours[property] then
			instance[property] = value
		end
	end
	table.clear(held.theirs)
end

--[[ Everything it will need, with nothing written yet: `step` does that. `parent` is where the film's own two effects hang: the camera. ]]
function Night.new(parent: Instance, phone: boolean): Night
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "FL_IntroGrade"
	grade.Parent = parent
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "FL_IntroBloom"
	bloom.Intensity = 0.55
	bloom.Size = 22
	bloom.Threshold = 1.15
	bloom.Enabled = not phone
	bloom.Parent = parent
	local self: Night = setmetatable({
		held = {},
		grade = grade,
		bloom = bloom,
		watch = nil,
		done = false,
	}, Night) :: any
	hold(self, Lighting, WORLD)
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

local function mix(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

function Night.step(self: Night, t: number)
	if self.done then
		return
	end
	for index = #self.held, 1, -1 do
		local held = self.held[index]
		if held.instance ~= Lighting and held.instance.Parent ~= Lighting then
			release(held)
			table.remove(self.held, index)
		else
			press(held)
		end
	end

	local at = 1
	for index, row in GRADE do
		if t >= row[1] then
			at = index
		end
	end
	local now, before = GRADE[at], GRADE[math.max(at - 1, 1)]
	local alpha = math.clamp((t - now[1]) / BLEND, 0, 1)
	local grade = self.grade
	grade.Brightness = mix(before[2], now[2], alpha)
	grade.Contrast = mix(before[3], now[3], alpha)
	grade.Saturation = mix(before[4], now[4], alpha)
	grade.TintColor = before[5]:Lerp(now[5], alpha)
end

-- Everything as whoever owns it last wanted it. Each thing by itself: one that fails costs none of the others.
function Night.destroy(self: Night)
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
	self.bloom:Destroy()
end

return Night
