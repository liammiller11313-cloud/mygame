--!strict
--[[
	LaserSight — a laser under a barrel: a thin faint line, and a small dot where it ends.

	    local laser = LaserSight.new(parent, LaserSight.Own)
	    laser:show(lens, there, normal, eye)
	    laser:hide()

	The dot is what it is for, so it is never smaller than an eye can find, however far off the wall is.
	The line is nearly nothing: solid light from the gun to the wall would be the brightest thing in a
	dark street, and the player's own would lie across what they are looking at.

	One part and one Beam, made once. In the player's own hands Fitted moves it every frame, along the
	shot; for everybody else's Effects/TeamLasers does, less often and close by only. No light comes
	off it, and nobody is ever dazzled by one.
]]

local LaserSight = {}
LaserSight.__index = LaserSight

type Look = { width: number, line: NumberSequence, dot: number }

-- How it is drawn in the player's own hands, and in anybody else's.
LaserSight.Own = table.freeze({
	width = 0.018,
	line = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.35, 0.9),
		NumberSequenceKeypoint.new(1, 0.94),
	}),
	dot = 0.08,
}) :: Look
LaserSight.Theirs = table.freeze({
	width = 0.03,
	line = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	}),
	dot = 0.15,
}) :: Look

local COLOR = Color3.fromRGB(255, 58, 44)
-- Across, as a share of how far it is from the eye, and the least and the most in studs.
local ACROSS, LEAST, MOST = 0.0042, 0.04, 0.5
local THICK = 0.02

export type LaserSight = typeof(setmetatable(
	{} :: { part: Part, from: Attachment, to: Attachment, beam: Beam, look: Look, shown: boolean },
	LaserSight
))

function LaserSight.new(parent: Instance, look: Look): LaserSight
	local part = Instance.new("Part")
	part.Name = "FL_LaserDot"
	-- A flat round one: a cylinder lies along its own X.
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(THICK, LEAST, LEAST)
	part.Material = Enum.Material.Neon
	part.Color = COLOR
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.Transparency = 1

	local from = Instance.new("Attachment")
	from.Name = "From"
	from.Parent = part
	local to = Instance.new("Attachment")
	to.Name = "To"
	to.Parent = part

	local beam = Instance.new("Beam")
	beam.Name = "Line"
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.FaceCamera = true
	beam.Segments = 2
	beam.Width0 = look.width
	beam.Width1 = look.width
	beam.Color = ColorSequence.new(COLOR)
	beam.LightInfluence = 0
	beam.LightEmission = 1
	beam.Transparency = look.line
	beam.Enabled = false
	beam.Parent = part
	part.Parent = parent

	return setmetatable({
		part = part,
		from = from,
		to = to,
		beam = beam,
		look = look,
		shown = false,
	}, LaserSight)
end

--[[ From the lens to where it ends. `normal` is the face it ends on, or nil when it ends on nothing, and
     then there is no dot. `long` is how much of the line there is to see, all of it without. ]]
function LaserSight.show(
	self: LaserSight,
	lens: Vector3,
	there: Vector3,
	normal: Vector3?,
	eye: Vector3,
	long: number?
)
	local part = self.part
	self.shown = true
	if normal then
		local across = math.clamp((there - eye).Magnitude * ACROSS, LEAST, MOST)
		part.Size = Vector3.new(THICK, across, across)
		local at = there + normal * (THICK * 0.6)
		local up = if math.abs(normal.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
		part.CFrame = CFrame.lookAt(at, at + normal, up) * CFrame.Angles(0, math.pi / 2, 0)
		part.Transparency = self.look.dot
	else
		part.CFrame = CFrame.new(there)
		part.Transparency = 1
	end
	self.from.WorldCFrame = CFrame.new(lens)
	local way = there - lens
	self.to.WorldCFrame = CFrame.new(if long and way.Magnitude > long then lens + way.Unit * long else there)
	self.beam.Enabled = long ~= 0
end

function LaserSight.hide(self: LaserSight)
	if not self.shown then
		return
	end
	self.shown = false
	self.part.Transparency = 1
	self.beam.Enabled = false
end

function LaserSight.destroy(self: LaserSight)
	self.part:Destroy()
end

return LaserSight
