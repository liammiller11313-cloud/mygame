--!strict
--[[
	CutsceneNight — the escape film's night light: what lets the helicopter
	read against the dark without turning the night into day.

	── WHY ─────────────────────────────────────────────────────────────────────
	The escape plays at the end of a Campaign finale, at night, and the
	built-in helicopter is olive drab over a darker belly. At night the only
	light on it was its own: navigation lights six studs across, a cabin lamp
	and a door light that reach the boarding and nothing else. So from the
	Sighting to the dust-off the airframe was a hole in a black sky, and the
	film was its lights and its searchlight with nothing behind them (the
	Boarding read, because there the door light and the cabin glow fall on
	everything in the frame). Two things made it worse. The night's own grade
	(AtmosphereService's FL_AtmosphereGrade, contrast 0.22) and the film's
	(contrast 0.1) both pivot their contrast on mid-grey, so every colour
	darker than about a tenth of white is pushed to pure black twice over,
	and that is exactly what an unlit olive hull is at night. And the finale's
	fog takes most of what is left of anything a couple of hundred studs out,
	which is where the Sighting finds it.

	── WHAT IT DOES ────────────────────────────────────────────────────────────
	Three things, all scaled by how dark the sky is (`nightOf`, from
	Lighting.ClockTime: nothing at all before dusk) and by the shot
	(`weight`: none on the climb up the mast, full from the Sighting, easing
	off as the helicopter comes down to the team and back up as it lifts):

	  * moonlight on the airframe: a cool fill light on the camera's side of
	    it and above, so the side the lens sees has a shape, and a cooler rim
	    light behind and above it, catching the edges of the roof, the boom
	    and the rotor; both carried by the helicopter, placed round it every
	    frame from where the camera is, so they work from any angle and
	    for a supplied model of any size (`lights`), dimmed a little when the
	    camera is close (`nearness`) so a door-side shot is not floodlit;
	  * a moonlit sheen on the silhouette far out, where the fog has taken
	    the lit hull: a Highlight on the helicopter, its fill all but clear
	    and its outline faint and cold, hidden by anything in front of it
	    (DepthMode Occluded, never through a wall), there only from SHEEN_NEAR
	    studs out and full by SHEEN_FAR (`sheen`), so it never shows on the
	    close shots, where it would read as a game outline;
	  * a gentle lift of the film's own grade: its contrast eased off so the
	    darks are not crushed, a few points of brightness under everything,
	    and a cooler tint (`grade`). The sky stays black; what was a black
	    hull becomes a dark one with a shape.

	── GIVING IT BACK ──────────────────────────────────────────────────────────
	Nothing here writes to anything replicated, nor to Lighting: the lights,
	their holder and the Highlight are built inside the cutscene's own copy of
	the helicopter, and the grade is the cutscene's own ColorCorrectionEffect
	under the camera. CutsceneController's restore() destroys both with the
	rest of the cutscene's trove however it ends, so the round comes back
	exactly as it was, and nothing needs putting back by hand.

	── HOW IT IS CALLED ────────────────────────────────────────────────────────
	CutsceneController requires this inside play() (its own top level is at
	its local limit) and keeps the rig `build` returns on its state: `step` is
	called every frame after the camera is placed. `build` returns nil when
	the sky is not dark enough to need it, and then nothing is built and
	nothing is stepped.

	The rest are pure functions of numbers, exported so the shape of the
	night can be checked without Roblox.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)

local CUT = CampaignConfig.Cutscene

local SHOT: { [string]: any } = {}
for _, shot in CUT.Shots do
	SHOT[shot.name] = shot
end

--[[ Dusk and dawn, in Lighting.ClockTime hours. AtmosphereService's round
     runs 17.2 (a low sun) to 22.6 (Last Light), its "night" keyframe at
     20.4, and Campaign's finale is past that: the film is at full night from
     DUSK_TO, and untouched before DUSK_FROM, as a preview early in a round
     is. ]]
local DUSK_FROM = 18
local DUSK_TO = 20
local DAWN_FROM = 4.5
local DAWN_TO = 6.5

--[[ The shot envelope (`weight`). Up across the cut into the Sighting over
     SIGHTING_RAMP either side of it; full through the Sighting and Inbound;
     down to SPOTTED_END over Spotted, as the searchlight finds the team and
     the helicopter comes near enough for its own lights to read; on down to
     TOUCHDOWN_END over Touchdown, and to BOARDING over the first
     BOARDING_EASE seconds of the Boarding, which read well by the door light
     and the cabin glow, and would only be flattened by more; back up to
     full over the first DUSTOFF_RISE seconds of the dust-off, and full to
     the end. ]]
local SIGHTING_RAMP = 0.5
local SPOTTED_END = 0.6
local TOUCHDOWN_END = 0.35
local BOARDING = 0.2
local BOARDING_EASE = 1
local DUSTOFF_RISE = 1.5

--[[ The moonlight. Both lights are PointLights without shadows, placed in
     proportion to the airframe's length (46 studs for the built-in one) so a
     supplied model of any size is lit alike: the fill FILL_OUT of a length
     out toward the camera and FILL_UP of one above the airframe's middle,
     the rim RIM_OUT of one out on the far side from the camera, level, and
     RIM_UP above. Brightness is what each has at full night and weight 1
     (Roblox caps Range at 60). Cool, not blue: moonlight on olive paint.
     Roblox lights every part in reach, not only the airframe, so while the
     helicopter flies low (Inbound) these may also throw a cool pool on the
     roofs, the mast and the team below that travels with it; if that shows,
     bring both ranges down toward 30 (about two thirds of the built-in
     airframe's length) rather than the brightness. ]]
local MOON = Color3.fromRGB(150, 176, 226)
local FILL_RANGE = 52
local FILL_BRIGHTNESS = 2.2
local FILL_OUT = 0.35
local FILL_UP = 0.2
local RIM = Color3.fromRGB(186, 206, 242)
local RIM_RANGE = 46
local RIM_BRIGHTNESS = 1.6
local RIM_OUT = 0.3
local RIM_UP = 0.28
--[[ A camera nearer the airframe's middle than NEAR_FROM studs takes the
     lights at NEAR_SCALE, rising to full by NEAR_TO: the ride out sits beside
     the open door, where full moonlight from just past the lens would
     floodlight the people sat in it. ]]
local NEAR_FROM = 15
local NEAR_TO = 45
local NEAR_SCALE = 0.6

--[[ The sheen far out (a Highlight): its fill FILL_MAX opaque and its
     outline EDGE_MAX at the most, there from SHEEN_NEAR studs between the
     camera and the airframe's middle and full by SHEEN_FAR. ]]
local SHEEN_FILL = Color3.fromRGB(118, 138, 178)
local SHEEN_EDGE = Color3.fromRGB(196, 214, 248)
local SHEEN_FILL_MAX = 0.16
local SHEEN_EDGE_MAX = 0.42
local SHEEN_NEAR = 60
local SHEEN_FAR = 180

--[[ The grade, at full night and weight 1: LIFT more Brightness, contrast
     CONTRAST_DROP lower than the film's own (0.1 as built, so a touch under
     neutral), and the tint MOON_TINT of the way to a cool moonlight one. ]]
local LIFT = 0.035
local CONTRAST_DROP = 0.14
local MOON_TINT = Color3.fromRGB(212, 224, 255)

-- Writes smaller than this are skipped: nothing on screen changes for them.
local EPSILON = 0.002

local CutsceneNight = {}

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function smooth(x: number): number
	x = clamp01(x)
	return x * x * (3 - 2 * x)
end

--[[ How dark the sky is at `clockTime` (Lighting.ClockTime), 0 to 1: none
     through the day, rising over dusk to full night, and falling over dawn. ]]
function CutsceneNight.nightOf(clockTime: number): number
	local hour = clockTime % 24
	if hour >= 12 then
		return smooth((hour - DUSK_FROM) / (DUSK_TO - DUSK_FROM))
	end
	return smooth((DAWN_TO - hour) / (DAWN_TO - DAWN_FROM))
end

--[[ How much of the night light the film has at `t` (see the shot envelope
     above), 0 to 1, before `nightOf` scales it. Never a jump inside a shot:
     every change is eased, and the one that crosses a cut (into the
     Sighting) eases across it. ]]
function CutsceneNight.weight(t: number): number
	local sighting, spotted, touchdown = SHOT.Sighting, SHOT.Spotted, SHOT.Touchdown
	local boarding, dustOff = SHOT.Boarding, SHOT.DustOff
	if t < sighting.from - SIGHTING_RAMP then
		return 0
	elseif t < sighting.from + SIGHTING_RAMP then
		return smooth((t - (sighting.from - SIGHTING_RAMP)) / (2 * SIGHTING_RAMP))
	elseif t < spotted.from then
		return 1
	elseif t < touchdown.from then
		return 1 + (SPOTTED_END - 1) * smooth((t - spotted.from) / (spotted.to - spotted.from))
	elseif t < boarding.from then
		return SPOTTED_END
			+ (TOUCHDOWN_END - SPOTTED_END)
				* smooth((t - touchdown.from) / (touchdown.to - touchdown.from))
	elseif t < dustOff.from then
		return TOUCHDOWN_END + (BOARDING - TOUCHDOWN_END) * smooth((t - boarding.from) / BOARDING_EASE)
	end
	return BOARDING + (1 - BOARDING) * smooth((t - dustOff.from) / DUSTOFF_RISE)
end

--[[ Where the two moonlights go, for an airframe whose middle is at
     `centre` and whose longest side is `length` studs, seen from a camera at
     `camera`: the fill on the camera's side and above, the rim on the far
     side, on the same line across the ground, and higher. With the camera
     straight overhead or under (no level line to it), that line is the
     airframe's own: the fill toward its tail, the rim toward its nose. ]]
function CutsceneNight.lights(
	centre: Vector3,
	camera: Vector3,
	length: number,
	look: Vector3?
): (Vector3, Vector3)
	local toward = camera - centre
	local level = Vector3.new(toward.X, 0, toward.Z)
	local across: Vector3
	if level.Magnitude > 1e-3 then
		across = level.Unit
	elseif look and Vector3.new(look.X, 0, look.Z).Magnitude > 1e-3 then
		across = -Vector3.new(look.X, 0, look.Z).Unit
	else
		across = Vector3.zAxis
	end
	local fill = centre + across * (FILL_OUT * length) + Vector3.yAxis * (FILL_UP * length)
	local rim = centre - across * (RIM_OUT * length) + Vector3.yAxis * (RIM_UP * length)
	return fill, rim
end

-- The lights' share for a camera `distance` studs from the airframe's middle (NEAR_*).
function CutsceneNight.nearness(distance: number): number
	return NEAR_SCALE + (1 - NEAR_SCALE) * smooth((distance - NEAR_FROM) / (NEAR_TO - NEAR_FROM))
end

-- The sheen's share for a camera `distance` studs from the airframe's middle (SHEEN_*).
function CutsceneNight.sheen(distance: number): number
	return smooth((distance - SHEEN_NEAR) / (SHEEN_FAR - SHEEN_NEAR))
end

--[[ The film's grade with `amount` (night times weight, 0 to 1) of the
     night lift on it, from its own values as built: Brightness, Contrast and
     TintColor, in that order. At 0 they are exactly what was passed in. ]]
function CutsceneNight.grade(
	brightness: number,
	contrast: number,
	tint: Color3,
	amount: number
): (number, number, Color3)
	local a = clamp01(amount)
	return brightness + LIFT * a, contrast - CONTRAST_DROP * a, tint:Lerp(MOON_TINT, a)
end

export type Rig = {
	night: number,
	step: (t: number, cf: CFrame) -> (),
}

--[[
	Builds the night light for one cutscene into `model` (the cutscene's own
	copy of the helicopter) and returns the rig that steps it, or nil when
	the sky is not dark (nothing is built then). `centre` is the airframe's
	middle in the model's pivot space (CutsceneController's parts.centre);
	`grade` the film's own ColorCorrectionEffect, whose values as built are
	what the lift is added to.
]]
function CutsceneNight.build(model: Model, centre: Vector3, grade: ColorCorrectionEffect?): Rig?
	local night = CutsceneNight.nightOf(Lighting.ClockTime)
	if night < 0.01 then
		return nil
	end
	local _, size = model:GetBoundingBox()
	local length = math.max(size.X, size.Y, size.Z, 1)

	-- An invisible holder that nothing hits, carried with the helicopter.
	local holder = Instance.new("Part")
	holder.Name = "FL_NightLight"
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.CFrame = model:GetPivot() * CFrame.new(centre)
	holder.Parent = model

	local function moonlight(name: string, color: Color3, range: number): (Attachment, PointLight)
		local at = Instance.new("Attachment")
		at.Name = name
		at.Parent = holder
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = range
		light.Brightness = 0
		light.Shadows = false
		light.Parent = at
		return at, light
	end
	local fillAt, fill = moonlight("FL_MoonFill", MOON, FILL_RANGE)
	local rimAt, rim = moonlight("FL_MoonRim", RIM, RIM_RANGE)

	local sheen = Instance.new("Highlight")
	sheen.Name = "FL_MoonSheen"
	sheen.Adornee = model
	sheen.DepthMode = Enum.HighlightDepthMode.Occluded
	sheen.FillColor = SHEEN_FILL
	sheen.OutlineColor = SHEEN_EDGE
	sheen.FillTransparency = 1
	sheen.OutlineTransparency = 1
	sheen.Enabled = false
	sheen.Parent = model

	local baseBrightness = if grade then grade.Brightness else 0
	local baseContrast = if grade then grade.Contrast else 0
	local baseTint = if grade then grade.TintColor else Color3.new(1, 1, 1)
	local lastAmount = -1

	local function step(t: number, cf: CFrame)
		local camera = Workspace.CurrentCamera
		if not camera or not holder.Parent then
			return
		end
		local amount = night * CutsceneNight.weight(t)
		local middle = cf:PointToWorldSpace(centre)
		local eye = camera.CFrame.Position
		local distance = (eye - middle).Magnitude

		holder.CFrame = CFrame.new(middle)
		local fillAtWorld, rimAtWorld = CutsceneNight.lights(middle, eye, length, cf.LookVector)
		fillAt.Position = fillAtWorld - middle
		rimAt.Position = rimAtWorld - middle
		local lit = amount * CutsceneNight.nearness(distance)
		local on = lit > EPSILON
		if fill.Enabled ~= on then
			fill.Enabled = on
			rim.Enabled = on
		end
		if math.abs(fill.Brightness - FILL_BRIGHTNESS * lit) > EPSILON then
			fill.Brightness = FILL_BRIGHTNESS * lit
			rim.Brightness = RIM_BRIGHTNESS * lit
		end

		local glow = amount * CutsceneNight.sheen(distance)
		local shown = glow > EPSILON
		if sheen.Enabled ~= shown then
			sheen.Enabled = shown
		end
		if shown and math.abs(sheen.OutlineTransparency - (1 - SHEEN_EDGE_MAX * glow)) > EPSILON then
			sheen.FillTransparency = 1 - SHEEN_FILL_MAX * glow
			sheen.OutlineTransparency = 1 - SHEEN_EDGE_MAX * glow
		end

		if grade and grade.Parent and math.abs(amount - lastAmount) > EPSILON then
			lastAmount = amount
			local brightness, contrast, tint =
				CutsceneNight.grade(baseBrightness, baseContrast, baseTint, amount)
			grade.Brightness = brightness
			grade.Contrast = contrast
			grade.TintColor = tint
		end
	end

	return {
		night = night,
		step = step,
	}
end

return CutsceneNight
