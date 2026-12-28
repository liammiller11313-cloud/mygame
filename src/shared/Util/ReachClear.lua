--!strict
--[[
	ReachClear — whether there is a wall between a survivor and what they want to put a hand on.

	The prompt asks before it offers something nobody is looking at (UI/PromptController), and the server
	before it hands something over (SurvivorService). One rule for both, so that what is offered is given.

	── IT WOULD RATHER SAY YES ─────────────────────────────────────────────────
	A thing taken through a wall costs nobody anything. A medkit that can never be taken, or a friend who bleeds
	out behind a railing, costs somebody the round. So one open line is enough, and:

	  * The lines are drawn FROM the thing TO the survivor. A ray does not meet what it begins in, so whatever
	    the thing itself is in is no wall: a shelf that is one big mesh with a solid hull, the ground a book has
	    sunk into, the wall a keypad is let into.
	  * What cannot be seen is no wall either. A player who sees nothing in the way would call it broken.
	  * Nor are bodies, of friends or of the horde, and what is left of the horde. Otherwise a team of four could
	    not get at what one of them stands before.
	  * For a person there is one more way, over the top: up from both of them and across. A car, a counter or a
	    railing is something one reaches over. A wall goes up to the ceiling.

	Whoever hangs from a ledge is behind that ledge by nature. Nobody asks about them.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local ReachClear = {}

-- How many unseen things one line may go through.
local UNSEEN_PASSES = 4
-- Over the top of a thing, where a hand comes from; and how much of the way out to its edge is asked about.
local OVER, OUTWARD = 0.3, 0.6
-- For a person: how far up from the one who lies there, and from the eyes of the one who helps.
local LIFT_THEM, LIFT_SELF = 5, 2.5
-- As near as that to a ceiling, a line goes across under it.
local UNDER_CEILING = 0.4
-- Where the eyes are over the middle of a body that has no head to ask.
local EYES = 1.5
-- What is left of the horde can lie over anything, and is as solid as it is.
local BODY_FOLDERS = table.freeze({ "Infected", "FL_Gore" })

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
params.RespectCanCollide = true

local function leaveOut(target: Instance)
	local list: { Instance } = { target }
	for _, name in BODY_FOLDERS do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	params.FilterDescendantsInstances = list
end

-- How far one gets from `from` along `way` before something solid that can be seen, and what that is.
local function free(from: Vector3, way: Vector3): (number, Instance?)
	local length = way.Magnitude
	if length < 0.05 then
		return length, nil
	end
	local unit = way.Unit
	local gone = 0
	for _ = 1, UNSEEN_PASSES do
		local hit = Workspace:Raycast(from + unit * gone, unit * (length - gone), params)
		if not hit then
			return length, nil
		end
		gone += hit.Distance
		if hit.Instance.Transparency < 1 then
			return gone, hit.Instance
		end
		gone += 0.02
		if gone >= length then
			return length, nil
		end
	end
	return length, nil
end

-- The first thing in the way when every line is shut, or nil when one is open.
local function shutBy(points: { Vector3 }, ends: { Vector3 }): Instance?
	local first: Instance? = nil
	for _, point in points do
		for _, to in ends do
			local _, wall = free(point, to - point)
			if not wall then
				return nil
			end
			first = first or wall
		end
	end
	return first
end

-- Straight up from `at`, as far as `lift` or to just under what is there.
local function raised(at: Vector3, lift: number): Vector3
	local got, ceiling = free(at, Vector3.yAxis * lift)
	return at + Vector3.yAxis * (if ceiling then math.max(got - UNDER_CEILING, 0) else got)
end

--[[ The two places a survivor reaches from, the middle of the body and the eyes. The eyes are the body's and
     not the camera's, because the server has no camera to ask and the two have to say the same. ]]
function ReachClear.from(character: Model?): (Vector3?, Vector3?)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil, nil
	end
	local head = (character :: Model):FindFirstChild("Head")
	return root.Position,
		if head and head:IsA("BasePart") then head.Position else root.Position + Vector3.yAxis * EYES
end

local function boxOf(target: Instance): (CFrame?, Vector3)
	if target:IsA("Model") then
		return target:GetBoundingBox()
	elseif target:IsA("BasePart") then
		return target.CFrame, target.Size
	end
	return nil, Vector3.zero
end

-- Where the middle of it is, for whoever wants to know if somebody is looking straight at it.
function ReachClear.middle(target: Instance): Vector3?
	local frame = boxOf(target)
	return if frame then frame.Position else nil
end

--[[
	What is between somebody standing at `from`, with their eyes at `eyes`, and `target`: the first thing in the
	way, or nil when there is an open line.

	`thorough` looks at more of it, every limb of a body and the eight corners of a box. The server asks like that:
	the player can have a corner of the thing under the crosshair when its middle is out of sight, and what the
	crosshair is on may always be taken.
]]
function ReachClear.wallTo(from: Vector3, eyes: Vector3, target: Instance, thorough: boolean?): Instance?
	leaveOut(target)
	local ends = { from, eyes }

	if target:IsA("Model") and target:FindFirstChildOfClass("Humanoid") then
		local root, head = ReachClear.from(target)
		if not root or not head then
			-- Half a body, or one still on its way. Nothing can be said about it, so nothing is in the way.
			return nil
		end
		local wall = shutBy({ root, head }, ends)
		if not wall then
			return nil
		end
		local over = raised(eyes, LIFT_SELF)
		if not shutBy({ raised(root, LIFT_THEM) }, { over }) then
			return nil
		end
		if thorough then
			for _, limb in target:GetChildren() do
				if limb:IsA("BasePart") and not shutBy({ limb.Position }, { eyes }) then
					return nil
				end
			end
		end
		return wall
	end

	local frame, size = boxOf(target)
	if not frame then
		return nil
	end
	local half = size / 2
	-- The top of the box as it lies there: a gun on its side has its own up pointing at a wall.
	local up = math.abs(frame.XVector.Y) * half.X
		+ math.abs(frame.YVector.Y) * half.Y
		+ math.abs(frame.ZVector.Y) * half.Z
	local own = frame:PointToObjectSpace(from)
	--[[ The nearest point of it, but not all the way out: a crate that was pushed a little into the wall behind it
	     has its far side in that wall, and a line that begins in there would come out in the next room. ]]
	local near = frame:PointToWorldSpace(own:Max(-half):Min(half) * OUTWARD)
	local points = {
		Vector3.new(near.X, frame.Position.Y + up + OVER, near.Z),
		frame.Position,
	}
	local wall = shutBy(points, ends)
	if not wall or not thorough then
		return wall
	end
	for _, x in { -OUTWARD, OUTWARD } do
		for _, y in { -OUTWARD, OUTWARD } do
			for _, z in { -OUTWARD, OUTWARD } do
				local corner = frame:PointToWorldSpace(Vector3.new(half.X * x, half.Y * y, half.Z * z))
				if not shutBy({ corner }, { eyes }) then
					return nil
				end
			end
		end
	end
	return wall
end

function ReachClear.isOpen(from: Vector3, eyes: Vector3, target: Instance, thorough: boolean?): boolean
	return ReachClear.wallTo(from, eyes, target, thorough) == nil
end

return table.freeze(ReachClear)
