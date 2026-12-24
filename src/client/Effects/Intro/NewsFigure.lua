--!nonstrict
--[[
	NewsFigure: how a body on the intro's TV is held together.

	A figure is solid shapes on bones, and a bone is only a CFrame: nothing is simulated, no
	joint is made, and a pose is worked out from the film's time alone. That is what lets a
	screen that comes in late show the right picture at once.

		local figure = NewsFigure.new(world, "Dana")
		figure:bone("Head", "Neck", CFrame.new(0, 0.3, 0))
		figure:add("Head", "Egg", size, offset, color)
		figure:set("Head", CFrame.Angles(0, 0.2, 0))     -- turns it from how it rests
		figure:reach("Right", CFrame)                    -- the arm finds its own elbow
		figure:draw(CFrame)                              -- where it stands; the parts are moved here

	Faces look along -Z, as every body in Roblox does, and one stud here is one stud there.
	`surface` gives a spot on an egg, which is how eyes, buttons and collars come to lie ON
	a head or a chest instead of near it.
]]

local TelevisionParts = require(script.Parent.TelevisionParts)

local solid = TelevisionParts.solid

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lies along X, a limb hangs along Y

local NewsFigure = {}
NewsFigure.__index = NewsFigure

function NewsFigure.new(world: Instance, name: string)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = world
	return setmetatable({
		model = model,
		order = {},
		bones = {},
		parts = {},
		limbs = {},
	}, NewsFigure)
end

--[[ A spot on the front of an egg of `size` round `middle`: `x` and `y` are studs from its middle, and the answer's
     -Z points straight out of the skin there. `lift` moves it off the skin. ]]
function NewsFigure.surface(middle: Vector3, size: Vector3, x: number, y: number, lift: number?): CFrame
	local a, b, c = size.X / 2, size.Y / 2, size.Z / 2
	local left = math.max(1 - (x / a) ^ 2 - (y / b) ^ 2, 0.02)
	local z = -c * math.sqrt(left)
	local out = Vector3.new(x / a ^ 2, y / b ^ 2, z / c ^ 2).Unit
	local spot = middle + Vector3.new(x, y, z) + out * (lift or 0)
	return CFrame.lookAt(spot, spot + out)
end

function NewsFigure:bone(name: string, parent: string?, rest: CFrame)
	local made = {
		name = name,
		parent = parent and self.bones[parent],
		rest = rest,
		turn = CFrame.identity,
		now = rest,
	}
	self.bones[name] = made
	table.insert(self.order, made)
	return made
end

function NewsFigure:add(
	bone: string,
	shape: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	local part = solid(self.model, shape, size, at, color, material)
	table.insert(self.parts, { part = part, bone = self.bones[bone], at = at })
	return part
end

-- A round piece that stands along the bone's own Y.
function NewsFigure:post(bone: string, size: Vector3, at: CFrame, color: Color3): BasePart
	return self:add(bone, "Cylinder", Vector3.new(size.Y, size.X, size.Z), at * UPRIGHT, color)
end

--[[ An arm or a leg out of two pieces: bones `side .. "Upper"` and `side .. "Lower"`, each hanging down its own -Y,
     and `side .. "End"` for the hand or the foot. `pole` is the way the elbow or the knee gives. ]]
function NewsFigure:limb(
	side: string,
	parent: string,
	at: Vector3,
	upper: number,
	lower: number,
	pole: Vector3
)
	self:bone(side .. "Upper", parent, CFrame.new(at))
	self:bone(side .. "Lower", side .. "Upper", CFrame.new(0, -upper, 0))
	self:bone(side .. "End", side .. "Lower", CFrame.new(0, -lower, 0))
	self.limbs[side] = {
		from = self.bones[parent],
		at = at,
		upper = upper,
		lower = lower,
		pole = pole,
		goal = nil,
	}
end

-- Turns a bone from how it rests.
function NewsFigure:set(name: string, turn: CFrame)
	self.bones[name].turn = turn
end

--[[ Where the hand or the foot of a limb is to be, in the figure's own frame, and how it is held there. With `pole` the
     elbow gives another way than it was built to. ]]
function NewsFigure:reach(side: string, goal: CFrame, pole: Vector3?)
	local limb = self.limbs[side]
	limb.goal = goal
	limb.way = pole or limb.pole
end

-- Down along `along`, with the bend toward `pole`.
local function hang(at: Vector3, along: Vector3, pole: Vector3): CFrame
	local up = -along.Unit
	local right = pole:Cross(up)
	right = if right.Magnitude < 1e-4 then Vector3.xAxis else right.Unit
	return CFrame.fromMatrix(at, right, up)
end

local function solve(self, side: string, limb)
	local goal: CFrame = limb.goal
	local from: CFrame = limb.from.now
	local shoulder = from * limb.at
	local to = goal.Position - shoulder
	local far = math.clamp(to.Magnitude, 0.05, limb.upper + limb.lower - 0.01)
	local along = if to.Magnitude > 1e-4 then to.Unit else -Vector3.yAxis
	-- The way the bend goes, with nothing of it along the limb.
	local way = limb.way - along * limb.way:Dot(along)
	way = if way.Magnitude < 1e-4 then Vector3.zAxis else way.Unit
	local near = (limb.upper ^ 2 - limb.lower ^ 2 + far ^ 2) / (2 * far)
	local side_ = math.sqrt(math.max(limb.upper ^ 2 - near ^ 2, 0))
	local elbow = shoulder + along * near + way * side_
	local hand = shoulder + along * far
	self.bones[side .. "Upper"].now = hang(shoulder, elbow - shoulder, way)
	self.bones[side .. "Lower"].now = hang(elbow, hand - elbow, way)
	self.bones[side .. "End"].now = CFrame.new(hand) * goal.Rotation
end

-- Works every bone out and puts the parts there. `at` is where the figure's own frame lies in the scene.
function NewsFigure:draw(at: CFrame)
	for _, bone in self.order do
		local parent = bone.parent
		local base = if parent then parent.now * bone.rest else bone.rest
		bone.now = base * bone.turn
	end
	for side, limb in self.limbs do
		if limb.goal then
			solve(self, side, limb)
		end
	end
	-- What hangs on a hand that has just been put somewhere, or on a part of a limb, comes after it.
	for _, bone in self.order do
		if bone.after then
			bone.now = bone.parent.now * bone.rest * bone.turn
		end
	end
	for _, row in self.parts do
		row.part.CFrame = at * row.bone.now * row.at
	end
end

-- A bone that hangs on the end of a limb (a finger, what is held in the hand).
function NewsFigure:held(name: string, parent: string, rest: CFrame)
	self:bone(name, parent, rest).after = true
end

return NewsFigure
