--!strict
--[[
	LastLightBeams — Last Light's beams, fire and smoke, faded on this screen
	where its camera stands in or right beside them.

	── WHY ─────────────────────────────────────────────────────────────────────
	ExtractionService draws the flare's pillar and the searchlight's shaft as
	columns of camera-facing Beams: flat ribbons that turn to face whoever looks
	at them. From across the map that is what makes them read from every side.
	From inside one it is a see-through sheet standing across the lens, with
	straight edges, turning as the player turns. The pillar rises out of the
	flare's fire with a column of red smoke round it, and Last Light sends every
	survivor to the flare: one standing on it looked out through a red sheet
	that filled the screen. The searchlight's shaft ends over the head of
	anybody the circle counts (ExtractionService), but a survivor on a roof in
	the circle can still be under it.

	So each Beam and each ParticleEmitter in Workspace.FL_Extraction is faded on
	this screen alone as the camera comes within FADE_OUTER studs of its edge,
	and is gone by FADE_INNER: measured from the nearest point on the line up
	the middle of it, less half its width there (`reach`). From further out it
	is exactly what the server built.

	── WHAT IT WRITES ──────────────────────────────────────────────────────────
	Only each one's Transparency, locally (a client's write to a replicated
	property is never sent back), scaled from the sequence the server built,
	which is kept the first time it is seen and written back the moment the
	camera is clear of it. An emitter's reaches the smoke already in the air as
	well as what it sends up next. They all go with the folder when the flare
	does, and this forgets them.

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	The folder also holds the flares, the circle and the light sticks, a couple
	of hundred things that are neither. So it is walked when it comes and when
	something is added to it, not every frame; and where each beam and emitter
	stands is asked for once, because none of them moves or changes once built.

	LastLightController starts it (one RenderStepped, which returns at once
	while there is no flare).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Trove = require(Shared.Util.Trove)

-- ExtractionService's folder for the flare, its circle and the searchlight.
local FOLDER = "FL_Extraction"

--[[ Gone with the camera within FADE_INNER studs of the edge, whole from
     FADE_OUTER: wide enough that a ribbon never fills the lens before it has
     faded (at 5 studs a 1.4-stud pillar is a sliver of the screen), and close
     enough that anybody a few steps off still sees the pillar rise. ]]
local FADE_INNER = 0.5
local FADE_OUTER = 5
-- Steps finer than this are not written: nothing on screen changes for them.
local STEP = 0.02

local LastLightBeams = {}

type Entry = {
	original: NumberSequence,
	shown: number,
	-- Where it is, as visibility() takes it; `from` is nil until a beam has both its ends.
	from: Vector3?,
	to: Vector3,
	width0: number,
	width1: number,
}

local entries: { [Instance]: Entry } = {}
-- The folder they came out of, and whether something has been added to it since it was walked.
local walked: Instance? = nil
local fresh = false

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

--[[ How much of a column of light or smoke from `from` to `to`, `width0` wide
     at `from` and `width1` at `to`, a camera at `eye` sees: 0 inside it, 1 from
     FADE_OUTER off its edge. Pure, for the offline check. ]]
function LastLightBeams.visibility(
	eye: Vector3,
	from: Vector3,
	to: Vector3,
	width0: number,
	width1: number
): number
	local along = to - from
	local length2 = along:Dot(along)
	local u = if length2 > 1e-9 then math.clamp((eye - from):Dot(along) / length2, 0, 1) else 0
	local nearest = from + along * u
	local half = (width0 + (width1 - width0) * u) / 2
	local gap = (eye - nearest).Magnitude - half
	return smooth((gap - FADE_INNER) / (FADE_OUTER - FADE_INNER))
end

--[[ The sequence the server built, with every keypoint's opacity scaled by
     `shown` (1: the sequence itself). ]]
function LastLightBeams.faded(original: NumberSequence, shown: number): NumberSequence
	if shown >= 1 then
		return original
	end
	local points = {}
	for _, point in original.Keypoints do
		local value = 1 - (1 - point.Value) * shown
		-- An envelope may never reach past 0 or 1 from its value.
		local envelope = math.min(point.Envelope * shown, value, 1 - value)
		table.insert(points, NumberSequenceKeypoint.new(point.Time, value, envelope))
	end
	return NumberSequence.new(points)
end

--[[ The column a beam or an emitter fills, as visibility() takes it: from one
     of a beam's attachments to the other; and from where an emitter stands
     straight up, as far as its fastest and longest-lived particle gets, as wide
     as a particle is when it is born and when it dies. Nil for anything else. ]]
function LastLightBeams.reach(light: Instance): (Vector3?, Vector3, number, number)
	if light:IsA("Beam") then
		local low, high = light.Attachment0, light.Attachment1
		if low and high then
			return low.WorldPosition, high.WorldPosition, light.Width0, light.Width1
		end
	elseif light:IsA("ParticleEmitter") then
		local source = light.Parent
		local from = if source and source:IsA("Attachment")
			then source.WorldPosition
			elseif source and source:IsA("BasePart") then source.Position
			else nil
		if from then
			local sizes = light.Size.Keypoints
			local rise = Vector3.yAxis * light.Speed.Max * light.Lifetime.Max
			return from, from + rise, sizes[1].Value, sizes[#sizes].Value
		end
	end
	return nil, Vector3.zero, 0, 0
end

local function step()
	local folder = Workspace:FindFirstChild(FOLDER)
	if not folder then
		if walked then
			walked = nil
			table.clear(entries)
		end
		return
	end
	--[[ No camera this frame (one being swapped in): nothing to measure from,
	     and what is kept stays kept. Forgotten now, a beam faded at this
	     moment would be taken for the server's own the next frame, and stay
	     faded on this screen for as long as the flare burned. ]]
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	if folder ~= walked then
		walked, fresh = folder, true
		table.clear(entries)
		folder.DescendantAdded:Connect(function() -- goes with the folder
			fresh = true
		end)
	end
	if fresh then
		fresh = false
		for _, light in folder:GetDescendants() do
			if not entries[light] and (light:IsA("Beam") or light:IsA("ParticleEmitter")) then
				entries[light] = {
					original = light.Transparency,
					shown = 1,
					from = nil,
					to = Vector3.zero,
					width0 = 0,
					width1 = 0,
				}
			end
		end
	end
	local eye = camera.CFrame.Position
	for light, entry in entries do
		if not entry.from then
			entry.from, entry.to, entry.width0, entry.width1 = LastLightBeams.reach(light)
		end
		local from = entry.from
		if from then
			local look = light :: any -- a Beam or a ParticleEmitter, and both have a Transparency
			local shown = LastLightBeams.visibility(eye, from, entry.to, entry.width0, entry.width1)
			-- Whole and gone exactly, steps in between.
			if shown > 1 - STEP then
				shown = 1
			elseif shown < STEP then
				shown = 0
			end
			if
				math.abs(shown - entry.shown) >= STEP
				or (shown ~= entry.shown and (shown == 0 or shown == 1))
			then
				entry.shown = shown
				look.Transparency = LastLightBeams.faded(entry.original, shown)
			end
		end
	end
end

-- Connects the fade into `trove`, which ends it.
function LastLightBeams.start(trove: Trove.Trove)
	trove:connect(RunService.RenderStepped, step)
end

return LastLightBeams
