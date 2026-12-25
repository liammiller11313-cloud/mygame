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
	which is where the Sighting finds it. By a mast hundreds of studs tall it
	is 400 studs out, where the moonlight, the sheen and the grade below still
	left it a faint outline, with no rotor to it, on a black sky.

	── WHAT IT DOES ────────────────────────────────────────────────────────────
	Four things, all scaled by how dark the sky is (`nightOf`, from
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
	  * for the Sighting and the first second of Inbound only (`far`), what it
	    takes to read as a helicopter from as far as that: the sheen stronger,
	    by the distance (`farLook`); its rotors' blades solid, so they are
	    drawn in it (the engine draws no see-through part in a Highlight); its
	    searchlight's Beam brighter; and its own lamps as points of light, the
	    navigation lights, the searchlight's lens and the strobe, which
	    reddens the edges as it flashes. None of that is a light: nothing it
	    adds falls on a roof, or on the team, as it passes over them;
	  * a gentle lift of the film's own grade: its contrast eased off so the
	    darks are not crushed, a few points of brightness under everything,
	    and a cooler tint (`grade`). The sky stays black; what was a black
	    hull becomes a dark one with a shape.

	And one thing it takes away: where Spotted is filmed from beside the
	survivors or in front of them (CutsceneSpotted), with the lamp that finds
	them out at the side of the picture or behind the lens, none of its Beam
	is drawn (`shaft`): from there it is no shaft of light, but a veil.

	── GIVING IT BACK ──────────────────────────────────────────────────────────
	Nothing here writes to anything replicated, nor to Lighting: the lights,
	their holder and the Highlight are built inside the cutscene's own copy of
	the helicopter, whose blades and Beam are all else of it that changes; the
	grade is the cutscene's own ColorCorrectionEffect under the camera, and the
	far lamps' folder (FL_NightLamps) is in the cutscene's trove.
	CutsceneController's restore() destroys all of it with the rest of that
	trove however the film ends, run out, skipped or stopped, so the round
	comes back exactly as it was, and nothing needs putting back by hand. A
	fault in `step` takes the sheen and the far look down on its way out, so
	neither is left on for the shots after it.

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
local HelicopterModel = require(Shared.Models.HelicopterModel)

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
     floodlight the people sat in it. (With this much, somebody dressed in
     white is about as bright there as a real picture of the Boarding shows
     them, where nothing of them burns out: docs/LOOK.md has how strong a
     lamp in Roblox is.) ]]
local NEAR_FROM = 15
local NEAR_TO = 45
local NEAR_SCALE = 0.3
--[[ Those two brightnesses are fitted to the helicopter out of parts. The one
     out of meshes (CutsceneHelicopter) is painted with rivets, soot and dents,
     and comes out a little darker by them from the same places: with this
     many times as much, both are as bright as each other over the film. ]]
local PAINTED = 1.1

--[[ The sheen far out (a Highlight): its fill FILL_MAX opaque and its
     outline EDGE_MAX at the most, there from SHEEN_NEAR studs between the
     camera and the airframe's middle and full by SHEEN_FAR. ]]
local SHEEN_FILL = Color3.fromRGB(118, 138, 178)
--[[ Over the game's own helicopter it is that one's paint, as the moon has it: a gray fill over olive drab, and it was
     a gray cut-out of a helicopter in the real pictures of a win. A helicopter of the owner's may be of any color. ]]
local SHEEN_DRAB = Color3.fromRGB(112, 132, 100)
local SHEEN_EDGE = Color3.fromRGB(196, 214, 248)
local SHEEN_FILL_MAX = 0.16
local SHEEN_EDGE_MAX = 0.42
local SHEEN_NEAR = 60
local SHEEN_FAR = 180

--[[ The far look: whole from the Sighting's ramp until FAR_HOLD seconds into
     Inbound, and gone by FAR_GONE, by when the approach is close enough to
     read by the rest of this. From there to the end of the film every number
     is what it is without it (scripts/cutscene_previz.py, check_night).
     Each part of it comes in by its own distance, FROM studs to TO:
       the sheen's edge, FAR_EDGE opaque at the most for SHEEN_EDGE_MAX, and
       its fill, FAR_FILL for SHEEN_FILL_MAX, where the fog has taken the lit
       hull: pale enough to stand off a black sky, and still a dark hull.
       FAR_DRAB for the game's own: its fill has the hull's color, so less of
       it does, and the stripe, the numbers and the glass are seen through it;
       the Beam, FAR_BEAM times as bright, only past the distance a sweep of it
       can cross the lens from.
     The rotors' blades are solid through a Sighting that starts further out
     than SOLID_FROM: nearer, solid blades strobe. ]]
local FAR_HOLD = 0.4
local FAR_GONE = 1.2
local FAR_EDGE = 0.75
local FAR_EDGE_FROM = 70
local FAR_EDGE_TO = 170
local FAR_FILL = 0.42
local FAR_DRAB = 0.28
local FAR_FILL_FROM = 90
local FAR_FILL_TO = 220
local FAR_BEAM = 2.6
local FAR_BEAM_FROM = 150
local FAR_BEAM_TO = 300
local SOLID_FROM = 200

--[[ Its lamps from there: a ball at each of the model's own, so many studs
     across for each stud between it and the camera, so it stays the same few
     pixels on screen however far off: the navigation lights and the tail
     light (by name), the strobe (Anti-Collision Light) while the cutscene has
     it flashing, and the searchlight's lens, larger as it swings toward you.
     They are drawn by Highlights, one a colour, LAMP_FILL opaque with an edge
     of LAMP_EDGE for their glow: the fog that takes a Neon part leaves those
     alone, and they too are hidden by whatever is in front of them. Under
     Reduce Motion the strobe holds steady (driveHelicopter), no bigger than
     the rest. ]]
local LAMP_NAV = 0.0036
local LAMP_TAIL = 0.003
local LAMP_STROBE = 0.0065
local LAMP_SOURCE = 0.006
local LAMP_FILL = 0.95
local LAMP_EDGE = 0.5
local LAMP_MOST = 12
local LAMP_COLOR: { [string]: Color3 } = {
	white = Color3.fromRGB(255, 250, 238),
	red = Color3.fromRGB(255, 60, 48),
	green = Color3.fromRGB(64, 255, 116),
}
local STROBE_TINT = 0.5 -- how far its flash turns the sheen's edge to its own red

--[[ The grade, at full night and weight 1: LIFT more Brightness, contrast
     CONTRAST_DROP lower than the film's own (0.1 as built, so a touch under
     neutral), and the tint MOON_TINT of the way to a cool moonlight one. ]]
local LIFT = 0.035
local CONTRAST_DROP = 0.14
local MOON_TINT = Color3.fromRGB(212, 224, 255)

--[[ The searchlight's Beam in Spotted, by where its lamp is (`shaft`). The
     engine draws a Beam as one flat strip turned to face the lens: with the
     lamp in the picture that is a shaft of light coming down onto the team;
     with the lamp well out at the side, or behind, what there is of it in the
     picture is its wide end going past close by, a faint sheet with a
     straight edge to it. So there is all of it while the lamp is no further
     off the way the lens looks than SHAFT_ALL (the cosine of 60 degrees, beyond
     every corner of the picture), and none of it from SHAFT_NONE on (of 78).
     The light it throws on them stays. ]]
local SHAFT_ALL = 0.5
local SHAFT_NONE = 0.2

--[[ And what there is of the searchlight by day, by what it is at full night: of the light it throws, and of
     its Beam. In the sun a lamp is a bright lens and little more; at full strength its shaft was a white wedge
     across the sky in a real picture of a flight by day. ]]
local SEARCH_BY_DAY = 0.3
local SHAFT_BY_DAY = 0.25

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

--[[ How much of the far look there is at `t` (FAR_*), 0 to 1: whole through
     the Sighting, none from FAR_GONE seconds into Inbound to the end. ]]
function CutsceneNight.far(t: number): number
	local inbound = SHOT.Inbound.from
	if t < SHOT.Sighting.from - SIGHTING_RAMP or t >= inbound + FAR_GONE then
		return 0
	end
	return 1 - smooth((t - inbound - FAR_HOLD) / (FAR_GONE - FAR_HOLD))
end

--[[ What a helicopter `distance` studs from the camera is given, with `amount`
     (night times weight) of the night light and `far` of the far look: how
     opaque its sheen's fill and edge are, how many times as bright its Beam,
     and how much there is of its lamps. With no `far`: the sheen up to its
     own maxima, the Beam as it was built, and no lamps. `own`: it is the
     game's helicopter. ]]
function CutsceneNight.farLook(
	distance: number,
	amount: number,
	far: number,
	own: boolean?
): (number, number, number, number)
	local glow = amount * CutsceneNight.sheen(distance)
	local fill = far * smooth((distance - FAR_FILL_FROM) / (FAR_FILL_TO - FAR_FILL_FROM))
	local edge = far * smooth((distance - FAR_EDGE_FROM) / (FAR_EDGE_TO - FAR_EDGE_FROM))
	local beam = far * smooth((distance - FAR_BEAM_FROM) / (FAR_BEAM_TO - FAR_BEAM_FROM))
	return glow * (SHEEN_FILL_MAX + ((if own then FAR_DRAB else FAR_FILL) - SHEEN_FILL_MAX) * fill),
		glow * (SHEEN_EDGE_MAX + (FAR_EDGE - SHEEN_EDGE_MAX) * edge),
		1 + (FAR_BEAM - 1) * amount * beam,
		amount * edge
end

--[[ How much of the searchlight's Beam is drawn for a lens at `eye` looking
     along `look` with its lamp at `lamp`, 0 to 1 (SHAFT_ALL, SHAFT_NONE). ]]
function CutsceneNight.shaft(eye: Vector3, look: Vector3, lamp: Vector3): number
	local to = lamp - eye
	return if to.Magnitude > 1e-3
		then smooth((to.Unit:Dot(look) - SHAFT_NONE) / (SHAFT_ALL - SHAFT_NONE))
		else 1
end

--[[ Sets the searchlight to the hour, once, before anything else goes by what its Beam has (`build` does). A
     copy of the helicopter that is older than HelicopterModel's own number is brought down to that. ]]
function CutsceneNight.search(spot: SpotLight?, beam: Beam?)
	local night = CutsceneNight.nightOf(Lighting.ClockTime)
	if spot then
		spot.Brightness = math.min(spot.Brightness, HelicopterModel.SearchBrightness)
			* (SEARCH_BY_DAY + (1 - SEARCH_BY_DAY) * night)
	end
	if beam then
		beam.Brightness *= SHAFT_BY_DAY + (1 - SHAFT_BY_DAY) * night
	end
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

--[[ What play() hands over: its own copy of the helicopter, and that model's
     parts as resolveParts found them; the film's ColorCorrectionEffect, whose
     values as built are what the lift is added to; the searchlight's Beam;
     whether Reduce Motion is on; whether that copy is in meshes; whether it is
     the game's own helicopter, in meshes or not; and its trove. ]]
export type Spec = {
	model: Model,
	parts: { [string]: any },
	grade: ColorCorrectionEffect?,
	beam: Beam?,
	reduced: boolean,
	painted: boolean?,
	own: boolean?,
	trove: any,
}

type Lamp = { part: BasePart, ball: Part, kind: string }
type Place = (eye: Vector3, distance: number, share: number) -> ()

--[[ The far lamps: a ball for each of the model's own, under a Highlight for
     each colour, in a folder that is under the camera only while there is
     anything of them to see. Returned with what puts them where the model's
     lamps are now, for a camera at `eye`, `distance` studs from the airframe,
     with `share` of them there. ]]
local function buildLamps(spec: Spec): (Folder, Place)
	local folder = Instance.new("Folder")
	folder.Name = "FL_NightLamps"
	spec.trove:add(folder)
	local lamps: { Lamp } = {}
	local glows: { [string]: Highlight } = {}

	local function add(part: BasePart, kind: string, color: string)
		if #lamps >= LAMP_MOST then
			return
		end
		local glow = glows[color]
		if not glow then
			local group = Instance.new("Model")
			group.Name = color
			group.Parent = folder
			glow = Instance.new("Highlight")
			glow.Name = "FL_LampGlow"
			glow.Adornee = group
			glow.DepthMode = Enum.HighlightDepthMode.Occluded
			glow.FillColor = LAMP_COLOR[color]
			glow.OutlineColor = LAMP_COLOR[color]
			glow.FillTransparency = 1
			glow.OutlineTransparency = 1
			glow.Parent = group
			glows[color] = glow
		end
		local ball = Instance.new("Part")
		ball.Name = part.Name
		ball.Shape = Enum.PartType.Ball
		ball.Material = Enum.Material.Neon
		ball.Color = LAMP_COLOR[color]
		ball.Size = Vector3.one * 0.05
		ball.Transparency = 1
		ball.Anchored = true
		ball.CanCollide = false
		ball.CanQuery = false
		ball.CanTouch = false
		ball.CastShadow = false
		ball.Parent = glow.Parent
		table.insert(lamps, { part = part, ball = ball, kind = kind })
	end
	if spec.parts.lens then
		add(spec.parts.lens, "source", "white")
	end
	for _, lamp in spec.parts.antis or {} do
		add(lamp.part, "strobe", "red")
	end
	for _, descendant in spec.model:GetDescendants() do
		if descendant:IsA("BasePart") then
			local name = string.gsub(string.lower(descendant.Name), "[^%w]", "")
			if name == "navlight" then
				-- Red to port and green to starboard: whichever it was painted.
				local paint = descendant.Color
				add(descendant, "nav", if paint.G > paint.R then "green" else "red")
			elseif name == "taillight" then
				add(descendant, "tail", "white")
			end
		end
	end

	local shown = -1
	local function place(eye: Vector3, distance: number, share: number)
		if share <= EPSILON then
			if folder.Parent then
				folder.Parent = nil
			end
			return
		end
		for _, lamp in lamps do
			local part, at = lamp.part, lamp.part.Position
			local lit, size = true, LAMP_NAV
			if lamp.kind == "tail" then
				size = LAMP_TAIL
			elseif lamp.kind == "strobe" then
				-- Neon while it flashes, and all the while under Reduce Motion (driveHelicopter).
				lit = part.Material == Enum.Material.Neon
				size = if spec.reduced then LAMP_NAV else LAMP_STROBE
			elseif lamp.kind == "source" then
				lit = part.Material == Enum.Material.Neon
				local way = part.CFrame.RightVector
				local toward = math.max(way:Dot((eye - at).Unit), 0)
				size = LAMP_SOURCE * (0.7 + 0.6 * toward * toward)
				at += way * (size * distance / 2 + 0.3) -- in front of the lens, clear of its housing
			end
			lamp.ball.Transparency = if lit then 0 else 1
			lamp.ball.Size = Vector3.one * (size * distance)
			lamp.ball.CFrame = CFrame.new(at)
		end
		if math.abs(share - shown) > EPSILON then
			shown = share
			for _, glow in glows do
				glow.FillTransparency = 1 - LAMP_FILL * share
				glow.OutlineTransparency = 1 - LAMP_EDGE * share
			end
		end
		if not folder.Parent then
			folder.Parent = Workspace.CurrentCamera
		end
	end
	return folder, place
end

--[[
	Builds the night light for one cutscene into its copy of the helicopter
	and returns the rig that steps it, or nil when the sky is not dark
	(nothing is built then: a film by day is as it always was).
]]
function CutsceneNight.build(spec: Spec): Rig?
	local night = CutsceneNight.nightOf(Lighting.ClockTime)
	if night < 0.01 then
		return nil
	end
	local model, grade, beam = spec.model, spec.grade, spec.beam
	local centre: Vector3 = spec.parts.centre -- the airframe's middle in the model's pivot space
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
	local paint = if spec.painted then PAINTED else 1

	local sheen = Instance.new("Highlight")
	sheen.Name = "FL_MoonSheen"
	sheen.Adornee = model
	sheen.DepthMode = Enum.HighlightDepthMode.Occluded
	sheen.FillColor = if spec.own then SHEEN_DRAB else SHEEN_FILL
	sheen.OutlineColor = SHEEN_EDGE
	sheen.FillTransparency = 1
	sheen.OutlineTransparency = 1
	sheen.Enabled = false
	sheen.Parent = model

	--[[ The blades the cutscene made see-through over their blur discs, with
	     how far: solid through a Sighting that starts far enough out, and as
	     they were again by the cut out of it, where nobody sees them change. ]]
	local blades: { { part: BasePart, built: number } } = {}
	for _, rotor in { spec.parts.mainRotor or false, spec.parts.tailRotor or false } do
		for _, piece in if rotor then rotor:GetDescendants() else {} do
			if
				piece:IsA("BasePart")
				and piece ~= spec.parts.blur
				and piece ~= spec.parts.tailBlur
				and piece.Transparency > 0.01
				and piece.Transparency < 0.75
			then
				table.insert(blades, { part = piece, built = piece.Transparency })
			end
		end
	end
	local inSighting, solid = false, false
	local function setSolid(on: boolean)
		if on ~= solid then
			solid = on
			for _, blade in blades do
				blade.part.Transparency = if on then 0 else blade.built
			end
		end
	end

	local folder, placeLamps = buildLamps(spec)
	local strobe: BasePart? = spec.parts.antis and spec.parts.antis[1] and spec.parts.antis[1].part
	local baseBeam = if beam then beam.Brightness else 1

	local baseBrightness = if grade then grade.Brightness else 0
	local baseContrast = if grade then grade.Contrast else 0
	local baseTint = if grade then grade.TintColor else Color3.new(1, 1, 1)
	local lastAmount = -1

	local function advance(t: number, cf: CFrame)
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
		local lit = amount * CutsceneNight.nearness(distance) * paint
		local on = lit > EPSILON
		if fill.Enabled ~= on then
			fill.Enabled = on
			rim.Enabled = on
		end
		if math.abs(fill.Brightness - FILL_BRIGHTNESS * lit) > EPSILON then
			fill.Brightness = FILL_BRIGHTNESS * lit
			rim.Brightness = RIM_BRIGHTNESS * lit
		end

		local fillShare, edgeShare, bright, lamps =
			CutsceneNight.farLook(distance, amount, CutsceneNight.far(t), spec.own)
		local shown = amount * CutsceneNight.sheen(distance) > EPSILON
		if sheen.Enabled ~= shown then
			sheen.Enabled = shown
		end
		if
			shown
			and (
				math.abs(sheen.OutlineTransparency - (1 - edgeShare)) > EPSILON
				or math.abs(sheen.FillTransparency - (1 - fillShare)) > EPSILON
			)
		then
			sheen.FillTransparency = 1 - fillShare
			sheen.OutlineTransparency = 1 - edgeShare
		end
		-- The strobe's flash on those edges, as long as its lamps are there to see (and it flashes at all).
		local flash = lamps > EPSILON
			and not spec.reduced
			and strobe ~= nil
			and strobe.Material == Enum.Material.Neon
		local color = if flash then SHEEN_EDGE:Lerp(LAMP_COLOR.red, STROBE_TINT * lamps) else SHEEN_EDGE
		if sheen.OutlineColor ~= color then
			sheen.OutlineColor = color
		end
		placeLamps(eye, distance, lamps)
		if beam then
			local lamp: BasePart? = spec.parts.lens
			if lamp and t >= SHOT.Spotted.from and t < SHOT.Spotted.to then
				bright *= CutsceneNight.shaft(eye, camera.CFrame.LookVector, lamp.Position)
			end
			local wanted = baseBeam * bright
			local whole = bright == 0 or bright == 1
			if math.abs(beam.Brightness - wanted) > EPSILON or whole and beam.Brightness ~= wanted then
				beam.Brightness = wanted
			end
		end
		local sighting = t >= SHOT.Sighting.from - SIGHTING_RAMP and t < SHOT.Inbound.from
		if sighting ~= inSighting then
			inSighting = sighting
			setSolid(sighting and night > 0.5 and distance > SOLID_FROM)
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
		step = function(t: number, cf: CFrame)
			local stepped, failure = pcall(advance, t, cf)
			if not stepped then
				folder:Destroy() -- or its lamps would hang where the helicopter was
				sheen:Destroy()
				setSolid(false)
				if beam then
					beam.Brightness = baseBeam
				end
				error(failure, 0)
			end
		end,
	}
end

return CutsceneNight
