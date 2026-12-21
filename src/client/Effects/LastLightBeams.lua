--!strict
--[[
	LastLightBeams — Last Light's beams, faded on this screen where its camera
	stands in or right beside one.

	── WHY ─────────────────────────────────────────────────────────────────────
	ExtractionService draws the flare's pillar and the searchlight's shaft as
	camera-facing Beams: a flat ribbon that turns to face whoever looks at it.
	From across the map that is what makes them read from every side. From
	inside one it is a flat see-through sheet standing across the lens, with
	straight edges, turning as the player turns. The pillar's foot is a stud
	and a half over the flare, a stud and a half wide, red and two thirds
	opaque, and added to the picture (LightEmission 1), and Last Light sends
	every survivor to the flare: one standing on it looked out through a red
	sheet that filled the screen. The searchlight's shaft now ends over the
	head of anybody the circle counts (ExtractionService), but a survivor on a
	roof in the circle can still be under it.

	So each Beam in Workspace.FL_Extraction is faded on this screen alone as
	the camera comes within FADE_OUTER studs of its edge, and is gone by
	FADE_INNER: measured from the nearest point on the line between its two
	attachments, less half the beam's width there. From further out it is
	exactly what the server built.

	── WHAT IT WRITES ──────────────────────────────────────────────────────────
	Only each Beam's Transparency, locally (a client's write to a replicated
	property is never sent back), scaled from the sequence the server built,
	which is kept the first time a beam is seen and written back the moment
	the camera is clear of it. The beams go with the folder when the flare
	does, and this forgets them.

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

--[[ Gone with the camera within FADE_INNER studs of a beam's edge, whole from
     FADE_OUTER: wide enough that the ribbon never fills the lens before it
     has faded (at 5 studs a 1.4-stud pillar is a sliver of the screen), and
     close enough that anybody a few steps off still sees it rise. ]]
local FADE_INNER = 0.5
local FADE_OUTER = 5
-- Steps finer than this are not written: nothing on screen changes for them.
local STEP = 0.02

local LastLightBeams = {}

type Entry = { original: NumberSequence, shown: number }

local entries: { [Beam]: Entry } = {}

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

--[[ How much of a beam from `from` to `to`, `width0` wide at `from` and
     `width1` at `to`, a camera at `eye` sees: 0 inside it, 1 from FADE_OUTER
     off its edge. Pure, for the offline check. ]]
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

local function step()
	local folder = Workspace:FindFirstChild(FOLDER)
	if not folder then
		if next(entries) ~= nil then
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
	local eye = camera.CFrame.Position
	for _, beam in folder:GetDescendants() do
		if beam:IsA("Beam") then
			local a0, a1 = beam.Attachment0, beam.Attachment1
			if a0 and a1 then
				local entry = entries[beam]
				if not entry then
					entry = { original = beam.Transparency, shown = 1 }
					entries[beam] = entry
				end
				local shown = LastLightBeams.visibility(
					eye,
					a0.WorldPosition,
					a1.WorldPosition,
					beam.Width0,
					beam.Width1
				)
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
					beam.Transparency = LastLightBeams.faded(entry.original, shown)
				end
			end
		end
	end
	for beam in entries do
		if not beam:IsDescendantOf(folder) then
			entries[beam] = nil
		end
	end
end

-- Connects the fade into `trove`, which ends it.
function LastLightBeams.start(trove: Trove.Trove)
	trove:connect(RunService.RenderStepped, step)
end

return LastLightBeams
