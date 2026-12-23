--!strict
--[[
	LightRingController — the wall of light that closes in, in EVERY MAN FOR THEMSELVES.

	It stands on the circle that hurts and nowhere else: its width is Rivals.radiusAt, which is
	what the server burns by, worked out again here every time it moves.

	── HOW IT IS BUILT ─────────────────────────────────────────────────────────
	A ring of straight pieces, each lying along the ground from one point of the circle to the
	next, and each as tall as the wall. A Beam that faces the camera turns about its own length,
	so a piece lying along the wall is seen upright and stays on the line however close somebody
	stands to it. (Upright posts of light turn the other way: beside one, the wall was half a
	piece's width out of its place.) That holds while the pieces are at the height of the eye,
	so the whole ring goes up and down with the camera, in steps.

	Five of them lie over each other, one in the other, all about the height of the eye:
	bright to the head, thinner over it, and gone at the top. What reaches under the ground
	is behind the ground.

	The straight pieces run a little inside the circle, a stud or two where it is widest: what
	is seen is never further out than what is safe.

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	One part and one attachment for each point. The points are moved only while the circle
	moves, MOVE_EVERY apart, and a camera that goes up or down moves the one part. Nothing is
	there at all until there is a light, and half as many pieces on a tablet and a phone.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local Rivals = require(Shared.Util.Rivals)
local Attributes = require(Shared.Net.Attributes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local TouchLayout = require(script.Parent.Parent.UI.TouchLayout)

local GA = Attributes.Game

local MOVE_EVERY = 1 / 15
local LOOK_EVERY = 0.25 -- while there is no light, and for the camera's height
local PIECES = 36
local PIECES_SMALL = 20
-- Under this there is nothing left to stand in.
local LEAST = 2
-- How far the eye may be from the wall's middle before the wall goes after it.
local RISE = 2

type Band = { tall: number, clear: number, white: number }
--[[ How tall, how see-through, and how far from warm to white. One over the other they are
     brightest where the feet are. Many and thin, so that no edge shows between them, and thin
     altogether: whoever is on the other side of the wall has to be seen through it. ]]
local BANDS: { Band } = {
	{ tall = 14, clear = 0.945, white = 0.5 },
	{ tall = 23, clear = 0.96, white = 0.3 },
	{ tall = 34, clear = 0.973, white = 0.15 },
	{ tall = 48, clear = 0.98, white = 0 },
	{ tall = 66, clear = 0.988, white = 0 },
}
local WARM = UITheme.Color.AccentBright
local WHITE = Color3.new(1, 1, 1)

local LightRingController = {}

local trove = Trove.new()

local ring: Part? = nil
local points: { Attachment } = {}

local state = {
	nextAt = 0,
	radius = -1,
	height = 0,
	centre = Vector3.zero,
}

local function clear()
	if ring then
		ring:Destroy()
	end
	ring = nil
	table.clear(points)
	state.radius = -1
end

local function build(): Part
	local screen = TouchLayout.now()
	local pieces = if screen.touch or screen.short then PIECES_SMALL else PIECES
	local part = Instance.new("Part")
	part.Name = "FL_LightRing"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one
	for index = 1, pieces do
		local point = Instance.new("Attachment")
		point.Parent = part
		points[index] = point
	end
	for index = 1, pieces do
		for _, band in BANDS do
			local beam = Instance.new("Beam")
			beam.Attachment0 = points[index]
			beam.Attachment1 = points[index % pieces + 1]
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Width0 = band.tall
			beam.Width1 = band.tall
			beam.Color = ColorSequence.new(WARM:Lerp(WHITE, band.white))
			beam.Transparency = NumberSequence.new(band.clear)
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Parent = part
		end
	end
	ring = part
	return part
end

local function step()
	local now = os.clock()
	if now < state.nextAt then
		return
	end
	local radius = Rivals.radiusAt(Workspace:GetServerTimeNow())
	local camera = Workspace.CurrentCamera
	if radius == nil or radius < LEAST or not camera then
		state.nextAt = now + LOOK_EVERY
		if ring then
			clear()
		end
		return
	end
	local part = ring or build()
	local moving = math.abs(radius - state.radius) > 0.01
	state.nextAt = now + (if moving then MOVE_EVERY else LOOK_EVERY)
	if moving then
		state.radius = radius
		for index, point in points do
			local angle = (index - 1) / #points * math.pi * 2
			point.Position = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		end
	end

	local centre = Workspace:GetAttribute(GA.LightCentre) :: Vector3
	local eye = camera.CFrame.Position.Y
	if part.Parent == nil or centre ~= state.centre or math.abs(eye - state.height) > RISE then
		state.centre = centre
		state.height = eye
		part.CFrame = CFrame.new(centre.X, eye, centre.Z)
	end
	if part.Parent == nil then
		part.Parent = Workspace
	end
end

function LightRingController:init() end

function LightRingController:start()
	trove:connect(RunService.Heartbeat, step)
end

function LightRingController:destroy()
	clear()
	trove:destroy()
end

Registry.register("LightRingController", LightRingController)

return LightRingController
