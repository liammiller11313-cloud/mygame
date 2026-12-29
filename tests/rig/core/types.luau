--!native
--[[
	types — Roblox's value types: Vector3, CFrame, Color3, UDim2, sequences, Random, RaycastParams and the rest.

	Vector3 is Luau's own vector, so that a horde of sixty costs nothing to move; its members and operators are
	looked up in the table given to setvectormeta. Every other type is a frozen table with a metatable whose
	`__type` is its name, which is what the engine's own `typeof` reads. A CFrame keeps its position and three of
	its directions as vectors: those four are what game code reads most, and a read of them calls nothing.

	Numbers are 32 bits wide in both, as they are in Roblox.
]]

local T = {}

local create, dot, cross, magnitude = vector.create, vector.dot, vector.cross, vector.magnitude
local freeze = table.freeze

local function bad(argument: number, expected: string, value: any)
	error(string.format("invalid argument #%d (%s expected, got %s)", argument, expected, T.typeof(value)), 3)
end

-- ── typeof and type, as the game sees them ──────────────────────────────────

function T.typeof(value: any): string
	local kind = type(value)
	if kind == "table" then
		local meta = getmetatable(value)
		if meta then
			local name = rawget(meta, "__type")
			if name and rawget(meta, "__rig") ~= false then
				return name
			end
		end
		return "table"
	elseif kind == "vector" then
		return "Vector3"
	end
	return kind
end
local typeof = T.typeof

function T.type(value: any): string
	local kind = type(value)
	if kind == "table" then
		local meta = getmetatable(value)
		if meta and rawget(meta, "__type") then
			return "userdata"
		end
	end
	return kind
end

--[[ A type with named fields that are all set at birth. `fields` are its members, everything else a script asks
     for is an error, as in Roblox. ]]
local function newType(name: string, methods: { [string]: any }, computed: { [string]: (any) -> any }?)
	local meta = { __type = name }
	function meta.__index(self, key)
		local method = methods[key]
		if method then
			return method
		end
		local get = computed and computed[key]
		if get then
			return get(self)
		end
		error(string.format("%s is not a valid member of %s", tostring(key), name), 2)
	end
	function meta.__newindex(_, key)
		error(string.format("%s cannot be assigned to", tostring(key)), 2)
	end
	return meta
end
T.newType = newType

local function float(value: number): number
	return create(value, 0, 0).X
end
T.float = float

-- ── Vector3 ─────────────────────────────────────────────────────────────────

local Vector3 = {}
T.Vector3 = Vector3

function Vector3.new(x: any?, y: any?, z: any?)
	return create(
		if type(x) == "number" then x else tonumber(x) or 0,
		if type(y) == "number" then y else tonumber(y) or 0,
		if type(z) == "number" then z else tonumber(z) or 0
	)
end
Vector3.zero = create(0, 0, 0)
Vector3.one = create(1, 1, 1)
Vector3.xAxis = create(1, 0, 0)
Vector3.yAxis = create(0, 1, 0)
Vector3.zAxis = create(0, 0, 1)

function Vector3.FromNormalId(normal)
	local name = normal.Name
	return if name == "Right"
		then create(1, 0, 0)
		elseif name == "Left" then create(-1, 0, 0)
		elseif name == "Top" then create(0, 1, 0)
		elseif name == "Bottom" then create(0, -1, 0)
		elseif name == "Back" then create(0, 0, 1)
		else create(0, 0, -1)
end
function Vector3.FromAxis(axis)
	return if axis.Name == "X"
		then create(1, 0, 0)
		elseif axis.Name == "Y" then create(0, 1, 0)
		else create(0, 0, 1)
end

local function isVector(value: any, argument: number)
	if type(value) ~= "vector" then
		error(string.format("invalid argument #%d (Vector3 expected, got %s)", argument, typeof(value)), 3)
	end
end

local V = {}
function V.Dot(a, b)
	isVector(b, 1)
	return dot(a, b)
end
function V.Cross(a, b)
	isVector(b, 1)
	return cross(a, b)
end
function V.Lerp(a, b, t: number)
	isVector(b, 1)
	return a + (b - a) * t
end
function V.Min(a, ...)
	return vector.min(a, ...)
end
function V.Max(a, ...)
	return vector.max(a, ...)
end
function V.Abs(a)
	return vector.abs(a)
end
function V.Floor(a)
	return vector.floor(a)
end
function V.Ceil(a)
	return vector.ceil(a)
end
function V.Sign(a)
	return vector.sign(a)
end
function V.FuzzyEq(a, b, epsilon: number?)
	local e = epsilon or 1e-5
	return magnitude(a - b) <= e * math.max(1, magnitude(a))
		or (math.abs(a.X - b.X) <= e and math.abs(a.Y - b.Y) <= e and math.abs(a.Z - b.Z) <= e)
end
function V.Angle(a, b, axis)
	return vector.angle(a, b, axis)
end
V.lerp, V.isClose = V.Lerp, V.FuzzyEq

local vectorMeta = { __type = "Vector3" }
function vectorMeta.__index(self: vector, key: string)
	if key == "Magnitude" or key == "magnitude" then
		return magnitude(self)
	elseif key == "Unit" or key == "unit" then
		return self / magnitude(self)
	end
	local method = V[key]
	if method then
		return method
	end
	error(string.format("%s is not a valid member of Vector3", tostring(key)), 2)
end
function vectorMeta.__tostring(self)
	return string.format("%.9g, %.9g, %.9g", self.X, self.Y, self.Z)
end
setvectormeta(vectorMeta)

-- ── Vector2 ─────────────────────────────────────────────────────────────────

local Vector2 = {}
T.Vector2 = Vector2
local vector2Methods = {}
local vector2Meta = newType("Vector2", vector2Methods, {
	Magnitude = function(self)
		return math.sqrt(self.X * self.X + self.Y * self.Y)
	end,
	Unit = function(self)
		local m = math.sqrt(self.X * self.X + self.Y * self.Y)
		return Vector2.new(self.X / m, self.Y / m)
	end,
})
function Vector2.new(x: number?, y: number?)
	local v = create(tonumber(x) or 0, tonumber(y) or 0, 0)
	return freeze(setmetatable({ X = v.X, Y = v.Y }, vector2Meta))
end
Vector2.zero = Vector2.new(0, 0)
Vector2.one = Vector2.new(1, 1)
Vector2.xAxis = Vector2.new(1, 0)
Vector2.yAxis = Vector2.new(0, 1)
local function both(a, b, what: string)
	if getmetatable(a) ~= vector2Meta or getmetatable(b) ~= vector2Meta then
		error(string.format("attempt to perform arithmetic (%s) on %s and %s", what, typeof(a), typeof(b)), 3)
	end
end
function vector2Meta.__add(a, b)
	both(a, b, "add")
	return Vector2.new(a.X + b.X, a.Y + b.Y)
end
function vector2Meta.__sub(a, b)
	both(a, b, "sub")
	return Vector2.new(a.X - b.X, a.Y - b.Y)
end
function vector2Meta.__mul(a, b)
	if type(a) == "number" then
		return Vector2.new(a * b.X, a * b.Y)
	elseif type(b) == "number" then
		return Vector2.new(a.X * b, a.Y * b)
	end
	both(a, b, "mul")
	return Vector2.new(a.X * b.X, a.Y * b.Y)
end
function vector2Meta.__div(a, b)
	if type(b) == "number" then
		return Vector2.new(a.X / b, a.Y / b)
	elseif type(a) == "number" then
		return Vector2.new(a / b.X, a / b.Y)
	end
	both(a, b, "div")
	return Vector2.new(a.X / b.X, a.Y / b.Y)
end
function vector2Meta.__idiv(a, b)
	if type(b) == "number" then
		return Vector2.new(a.X // b, a.Y // b)
	end
	return Vector2.new(a.X // b.X, a.Y // b.Y)
end
function vector2Meta.__unm(a)
	return Vector2.new(-a.X, -a.Y)
end
function vector2Meta.__eq(a, b)
	return a.X == b.X and a.Y == b.Y
end
function vector2Meta.__tostring(a)
	return string.format("%.9g, %.9g", a.X, a.Y)
end
function vector2Methods.Dot(a, b)
	return a.X * b.X + a.Y * b.Y
end
function vector2Methods.Cross(a, b)
	return a.X * b.Y - a.Y * b.X
end
function vector2Methods.Lerp(a, b, t: number)
	return Vector2.new(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t)
end
local function each2(f)
	return function(a, ...)
		local x, y = a.X, a.Y
		for _, b in { ... } do
			x, y = f(x, b.X), f(y, b.Y)
		end
		return Vector2.new(x, y)
	end
end
vector2Methods.Min, vector2Methods.Max = each2(math.min), each2(math.max)
function vector2Methods.Abs(a)
	return Vector2.new(math.abs(a.X), math.abs(a.Y))
end
function vector2Methods.Floor(a)
	return Vector2.new(math.floor(a.X), math.floor(a.Y))
end
function vector2Methods.Ceil(a)
	return Vector2.new(math.ceil(a.X), math.ceil(a.Y))
end
function vector2Methods.Sign(a)
	return Vector2.new(math.sign(a.X), math.sign(a.Y))
end
function vector2Methods.Angle(a, b, signed: boolean?)
	local angle = math.atan2(a.X * b.Y - a.Y * b.X, a.X * b.X + a.Y * b.Y)
	return if signed then angle else math.abs(angle)
end
function vector2Methods.FuzzyEq(a, b, epsilon: number?)
	local e = epsilon or 1e-5
	return math.abs(a.X - b.X) <= e and math.abs(a.Y - b.Y) <= e
end

-- ── CFrame ──────────────────────────────────────────────────────────────────

local CFrame = {}
T.CFrame = CFrame
local C = {}
local cframeMeta = { __type = "CFrame" }
T.cframeMeta = cframeMeta
local X, Y, NZ, ZERO = create(1, 0, 0), create(0, 1, 0), create(0, 0, -1), create(0, 0, 0)

-- `look` is where it faces, which is the third column of the matrix turned round.
local function make(position: vector, right: vector, up: vector, look: vector)
	return freeze(
		setmetatable(
			{ Position = position, RightVector = right, UpVector = up, LookVector = look },
			cframeMeta
		)
	)
end
T.makeCFrame = make

local function isCFrame(value: any, argument: number)
	if type(value) ~= "table" or getmetatable(value) ~= cframeMeta then
		error(string.format("invalid argument #%d (CFrame expected, got %s)", argument, typeof(value)), 3)
	end
end

local function lookAlong(position: vector, direction: vector, up: vector?)
	local look: vector = direction / magnitude(direction)
	if look ~= look then
		return make(position, X, Y, NZ)
	end
	local right: vector = cross(look, up or Y)
	local length = magnitude(right)
	if length < 1e-6 then
		-- Straight up or down: Roblox turns it about the X axis then.
		right = if up == nil or math.abs(up.X) < 0.9
			then cross(look, create(0, 0, if look.Y > 0 then 1 else -1))
			else cross(look, Y)
		length = magnitude(right)
		if length < 1e-6 then
			right, length = X, 1
		end
	end
	right /= length
	return make(position, right, cross(right, look), look)
end

function CFrame.new(
	a: any?,
	b: any?,
	c: any?,
	d: any?,
	e: any?,
	f: any?,
	g: any?,
	h: any?,
	i: any?,
	j: any?,
	k: any?,
	l: any?
)
	if a == nil then
		return CFrame.identity
	end
	if type(a) == "vector" then
		if b == nil then
			return make(a, X, Y, NZ)
		end
		if type(b) ~= "vector" then
			bad(2, "Vector3", b)
		end
		return lookAlong(a, b - a)
	end
	if type(a) ~= "number" then
		bad(1, "Vector3", a)
	elseif type(b) ~= "number" then
		bad(2, "number", b)
	elseif type(c) ~= "number" then
		bad(3, "number", c)
	end
	local position = create(a, b, c)
	if d == nil then
		return make(position, X, Y, NZ)
	end
	if h == nil then
		-- A quaternion.
		local n = math.sqrt(d * d + e * e + f * f + g * g)
		if n == 0 then
			return make(position, X, Y, NZ)
		end
		local x, y, z, w = d / n, e / n, f / n, g / n
		return make(
			position,
			create(1 - 2 * (y * y + z * z), 2 * (x * y + z * w), 2 * (x * z - y * w)),
			create(2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w)),
			create(-2 * (x * z + y * w), -2 * (y * z - x * w), -(1 - 2 * (x * x + y * y)))
		)
	end
	return make(position, create(d, g, j), create(e, h, k), create(-f, -i, -l))
end
CFrame.identity = make(ZERO, X, Y, NZ)

function CFrame.lookAt(at, target, up)
	isVector(at, 1)
	isVector(target, 2)
	return lookAlong(at, target - at, up)
end
function CFrame.lookAlong(at, direction, up)
	isVector(at, 1)
	isVector(direction, 2)
	return lookAlong(at, direction, up)
end
function CFrame.fromMatrix(position, right, up, back)
	isVector(position, 1)
	isVector(right, 2)
	isVector(up, 3)
	back = back or cross(right, up) / magnitude(cross(right, up))
	return make(position, right, up, -back)
end

-- Rx * Ry * Rz
function CFrame.Angles(rx: number, ry: number, rz: number)
	if type(rx) ~= "number" then
		bad(1, "number", rx)
	elseif type(ry) ~= "number" then
		bad(2, "number", ry)
	elseif type(rz) ~= "number" then
		bad(3, "number", rz)
	end
	local cx, sx, cy, sy, cz, sz =
		math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
	return make(
		ZERO,
		create(cy * cz, cx * sz + sx * sy * cz, sx * sz - cx * sy * cz),
		create(-cy * sz, cx * cz - sx * sy * sz, sx * cz + cx * sy * sz),
		create(-sy, sx * cy, -cx * cy)
	)
end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
-- Ry * Rx * Rz
function CFrame.fromEulerAnglesYXZ(rx: number, ry: number, rz: number)
	local cx, sx, cy, sy, cz, sz =
		math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
	return make(
		ZERO,
		create(cy * cz + sy * sx * sz, cx * sz, -sy * cz + cy * sx * sz),
		create(-cy * sz + sy * sx * cz, cx * cz, sy * sz + cy * sx * cz),
		create(-sy * cx, sx, -cy * cx)
	)
end
CFrame.fromOrientation = CFrame.fromEulerAnglesYXZ
function CFrame.fromEulerAngles(rx: number, ry: number, rz: number, order: any?)
	local name = if order then (if type(order) == "string" then order else order.Name) else "XYZ"
	local out = CFrame.identity
	for letter in string.gmatch(name, "%a") do
		out *= if letter == "X"
			then CFrame.Angles(rx, 0, 0)
			elseif letter == "Y" then CFrame.Angles(0, ry, 0)
			else CFrame.Angles(0, 0, rz)
	end
	return out
end
function CFrame.fromAxisAngle(axis, angle: number)
	isVector(axis, 1)
	local u = axis / magnitude(axis)
	if u ~= u then
		return CFrame.identity
	end
	local s, w = math.sin(angle / 2), math.cos(angle / 2)
	return CFrame.new(0, 0, 0, u.X * s, u.Y * s, u.Z * s, w)
end
-- The shortest turn from one direction to another.
function CFrame.fromRotationBetweenVectors(from, to)
	local a, b = from / magnitude(from), to / magnitude(to)
	local d = dot(a, b)
	if d < -0.999999 then
		local side = if math.abs(a.X) < 0.9 then cross(a, X) else cross(a, Y)
		return CFrame.fromAxisAngle(side, math.pi)
	end
	local c = cross(a, b)
	return CFrame.new(0, 0, 0, c.X, c.Y, c.Z, 1 + d)
end

function cframeMeta.__mul(a, b)
	if getmetatable(a) ~= cframeMeta then
		error("attempt to perform arithmetic (mul) on " .. typeof(a) .. " and CFrame", 2)
	end
	local right: vector, up: vector, look: vector = a.RightVector, a.UpVector, a.LookVector
	if type(b) == "vector" then
		return right * b.X + up * b.Y - look * b.Z + a.Position
	end
	if type(b) ~= "table" or getmetatable(b) ~= cframeMeta then
		error("attempt to perform arithmetic (mul) on CFrame and " .. typeof(b), 2)
	end
	local p: vector, r: vector, u: vector, l: vector = b.Position, b.RightVector, b.UpVector, b.LookVector
	local at: vector = a.Position
	return make(
		right * p.X + up * p.Y - look * p.Z + at,
		right * r.X + up * r.Y - look * r.Z,
		right * u.X + up * u.Y - look * u.Z,
		right * l.X + up * l.Y - look * l.Z
	)
end
function cframeMeta.__add(a, b)
	if getmetatable(a) ~= cframeMeta or type(b) ~= "vector" then
		error("attempt to perform arithmetic (add) on " .. typeof(a) .. " and " .. typeof(b), 2)
	end
	return make(a.Position + b, a.RightVector, a.UpVector, a.LookVector)
end
function cframeMeta.__sub(a, b)
	if getmetatable(a) ~= cframeMeta or type(b) ~= "vector" then
		error("attempt to perform arithmetic (sub) on " .. typeof(a) .. " and " .. typeof(b), 2)
	end
	return make(a.Position - b, a.RightVector, a.UpVector, a.LookVector)
end
function cframeMeta.__eq(a, b)
	return a.Position == b.Position
		and a.RightVector == b.RightVector
		and a.UpVector == b.UpVector
		and a.LookVector == b.LookVector
end
function cframeMeta.__newindex(_, key)
	error(string.format("%s cannot be assigned to", tostring(key)), 2)
end
function cframeMeta.__tostring(self)
	local parts = {}
	for i, v in { self:GetComponents() } do
		parts[i] = string.format("%.9g", v)
	end
	return table.concat(parts, ", ")
end

local function inverse(self)
	local p: vector, r: vector, u: vector, l: vector =
		self.Position, self.RightVector, self.UpVector, self.LookVector
	-- The transposed matrix: its columns are the rows of this one.
	return make(
		create(-dot(p, r), -dot(p, u), dot(p, l)),
		create(r.X, u.X, -l.X),
		create(r.Y, u.Y, -l.Y),
		create(-r.Z, -u.Z, l.Z)
	)
end
T.inverseCFrame = inverse
C.Inverse, C.inverse = inverse, inverse

function C.ToWorldSpace(self, other)
	isCFrame(other, 1)
	return self * other
end
function C.ToObjectSpace(self, other)
	isCFrame(other, 1)
	local r: vector, u: vector, l: vector = self.RightVector, self.UpVector, self.LookVector
	local p: vector = other.Position - self.Position
	local or_: vector, ou: vector, ol: vector = other.RightVector, other.UpVector, other.LookVector
	return make(
		create(dot(p, r), dot(p, u), -dot(p, l)),
		create(dot(or_, r), dot(or_, u), -dot(or_, l)),
		create(dot(ou, r), dot(ou, u), -dot(ou, l)),
		create(dot(ol, r), dot(ol, u), -dot(ol, l))
	)
end
function C.PointToWorldSpace(self, v: vector)
	isVector(v, 1)
	return self.RightVector * v.X + self.UpVector * v.Y - self.LookVector * v.Z + self.Position
end
function C.PointToObjectSpace(self, v: vector)
	isVector(v, 1)
	local p = v - self.Position
	return create(dot(p, self.RightVector), dot(p, self.UpVector), -dot(p, self.LookVector))
end
function C.VectorToWorldSpace(self, v: vector)
	isVector(v, 1)
	return self.RightVector * v.X + self.UpVector * v.Y - self.LookVector * v.Z
end
function C.VectorToObjectSpace(self, v: vector)
	isVector(v, 1)
	return create(dot(v, self.RightVector), dot(v, self.UpVector), -dot(v, self.LookVector))
end
function C.GetComponents(self)
	local p: vector, r: vector, u: vector, l: vector =
		self.Position, self.RightVector, self.UpVector, self.LookVector
	return p.X, p.Y, p.Z, r.X, u.X, -l.X, r.Y, u.Y, -l.Y, r.Z, u.Z, -l.Z
end
C.components = C.GetComponents

local function clampUnit(v: number): number
	return if v > 1 then 1 elseif v < -1 then -1 else v
end
function C.ToEulerAnglesXYZ(self)
	local _, _, _, r00, r01, r02, _, _, r12, _, _, r22 = self:GetComponents()
	return math.atan2(-r12, r22), math.asin(clampUnit(r02)), math.atan2(-r01, r00)
end
function C.ToEulerAnglesYXZ(self)
	local _, _, _, _, _, r02, r10, r11, r12, _, _, r22 = self:GetComponents()
	return math.asin(clampUnit(-r12)), math.atan2(r02, r22), math.atan2(r10, r11)
end
C.ToOrientation = C.ToEulerAnglesYXZ
C.toEulerAnglesXYZ = C.ToEulerAnglesXYZ
function C.ToEulerAngles(self, order: any?)
	local name = if order then (if type(order) == "string" then order else order.Name) else "XYZ"
	if name == "YXZ" then
		return self:ToEulerAnglesYXZ()
	end
	return self:ToEulerAnglesXYZ()
end

local function quaternion(self): (number, number, number, number)
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = self:GetComponents()
	local trace = r00 + r11 + r22
	if trace > 0 then
		local s = math.sqrt(trace + 1) * 2
		return (r21 - r12) / s, (r02 - r20) / s, (r10 - r01) / s, s / 4
	elseif r00 > r11 and r00 > r22 then
		local s = math.sqrt(math.max(1e-12, 1 + r00 - r11 - r22)) * 2
		return s / 4, (r01 + r10) / s, (r02 + r20) / s, (r21 - r12) / s
	elseif r11 > r22 then
		local s = math.sqrt(math.max(1e-12, 1 + r11 - r00 - r22)) * 2
		return (r01 + r10) / s, s / 4, (r12 + r21) / s, (r02 - r20) / s
	end
	local s = math.sqrt(math.max(1e-12, 1 + r22 - r00 - r11)) * 2
	return (r02 + r20) / s, (r12 + r21) / s, s / 4, (r10 - r01) / s
end
function C.ToAxisAngle(self)
	local x, y, z, w = quaternion(self)
	local s = math.sqrt(x * x + y * y + z * z)
	if s < 1e-7 then
		return X, 0
	end
	local angle = 2 * math.atan2(s, w)
	local axis = create(x / s, y / s, z / s)
	if angle > math.pi then
		return -axis, 2 * math.pi - angle
	end
	return axis, angle
end
C.toAxisAngle = C.ToAxisAngle
function C.AngleBetween(self, other)
	local _, angle = self:ToObjectSpace(other):ToAxisAngle()
	return angle
end
function C.Lerp(self, other, t: number)
	isCFrame(other, 1)
	if t == 0 then
		return self
	elseif t == 1 then
		return other
	end
	local ax, ay, az, aw = quaternion(self)
	local bx, by, bz, bw = quaternion(other)
	local d = ax * bx + ay * by + az * bz + aw * bw
	if d < 0 then
		bx, by, bz, bw, d = -bx, -by, -bz, -bw, -d
	end
	local s0, s1 = 1 - t, t
	if d < 0.9995 then
		local theta = math.acos(d)
		local s = math.sin(theta)
		s0, s1 = math.sin((1 - t) * theta) / s, math.sin(t * theta) / s
	end
	local p = self.Position + (other.Position - self.Position) * t
	return CFrame.new(
		p.X,
		p.Y,
		p.Z,
		ax * s0 + bx * s1,
		ay * s0 + by * s1,
		az * s0 + bz * s1,
		aw * s0 + bw * s1
	)
end
C.lerp = C.Lerp
function C.Orthonormalize(self)
	local up = self.UpVector / magnitude(self.UpVector)
	local look = self.LookVector - up * dot(self.LookVector, up)
	look /= magnitude(look)
	return make(self.Position, cross(look, up), up, look)
end
--[[ What Roblox does to whatever a part's CFrame is given (CFrame:Orthonormalize says so). Without it a body moved from
     its own pivot in every frame has three times the rounding of one frame in the next: at the end of a long charge it
     was infinitely far away, and then its place was not a number. ]]
local STRAIGHT = 1e-6
function T.straight(cf: any): any
	local r: vector, u: vector, k: vector = cf.RightVector, cf.UpVector, cf.LookVector
	local long = create(dot(r, r) - 1, dot(u, u) - 1, dot(k, k) - 1)
	local skew = create(dot(r, u), dot(u, k), dot(r, k))
	if magnitude(long) > STRAIGHT or magnitude(skew) > STRAIGHT then
		return C.Orthonormalize(cf)
	end
	return cf
end
function C.FuzzyEq(self, other, epsilon: number?)
	local e = epsilon or 1e-5
	return V.FuzzyEq(self.Position, other.Position, e)
		and V.FuzzyEq(self.RightVector, other.RightVector, e)
		and V.FuzzyEq(self.UpVector, other.UpVector, e)
		and V.FuzzyEq(self.LookVector, other.LookVector, e)
end

function cframeMeta.__index(self, key)
	local method = C[key]
	if method then
		return method
	elseif key == "Rotation" then
		return make(ZERO, self.RightVector, self.UpVector, self.LookVector)
	elseif key == "X" or key == "x" then
		return self.Position.X
	elseif key == "Y" or key == "y" then
		return self.Position.Y
	elseif key == "Z" or key == "z" then
		return self.Position.Z
	elseif key == "XVector" or key == "rightVector" then
		return self.RightVector
	elseif key == "YVector" or key == "upVector" then
		return self.UpVector
	elseif key == "ZVector" then
		return -self.LookVector
	elseif key == "p" then
		return self.Position
	elseif key == "lookVector" then
		return self.LookVector
	end
	error(string.format("%s is not a valid member of CFrame", tostring(key)), 2)
end

-- ── Color3, BrickColor ──────────────────────────────────────────────────────

local Color3 = {}
T.Color3 = Color3
local colorMethods = {}
local colorMeta = newType("Color3", colorMethods)
function Color3.new(r: number?, g: number?, b: number?)
	local v = create(tonumber(r) or 0, tonumber(g) or 0, tonumber(b) or 0)
	return freeze(setmetatable({ R = v.X, G = v.Y, B = v.Z }, colorMeta))
end
function Color3.fromRGB(r: number?, g: number?, b: number?)
	return Color3.new((tonumber(r) or 0) / 255, (tonumber(g) or 0) / 255, (tonumber(b) or 0) / 255)
end
function Color3.fromHSV(h: number, s: number, v: number)
	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	i %= 6
	if i == 0 then
		return Color3.new(v, t, p)
	elseif i == 1 then
		return Color3.new(q, v, p)
	elseif i == 2 then
		return Color3.new(p, v, t)
	elseif i == 3 then
		return Color3.new(p, q, v)
	elseif i == 4 then
		return Color3.new(t, p, v)
	end
	return Color3.new(v, p, q)
end
function Color3.fromHex(hex: string)
	local text = string.gsub(hex, "#", "")
	if #text == 3 then
		text = string.gsub(text, "(.)", "%1%1")
	end
	local n = tonumber(text, 16)
	if #text ~= 6 or not n then
		error("Unable to convert characters to hex value", 2)
	end
	return Color3.fromRGB(n // 65536, n // 256 % 256, n % 256)
end
function Color3.toHSV(color)
	return color:ToHSV()
end
function colorMethods.ToHSV(self)
	local r, g, b = self.R, self.G, self.B
	local high, low = math.max(r, g, b), math.min(r, g, b)
	local d = high - low
	local h = 0
	if d > 0 then
		if high == r then
			h = ((g - b) / d) % 6
		elseif high == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end
		h /= 6
	end
	return h, if high == 0 then 0 else d / high, high
end
function colorMethods.ToHex(self)
	local function c(v)
		return math.clamp(math.round(v * 255), 0, 255)
	end
	return string.format("%02x%02x%02x", c(self.R), c(self.G), c(self.B))
end
function colorMethods.Lerp(self, other, t: number)
	return Color3.new(
		self.R + (other.R - self.R) * t,
		self.G + (other.G - self.G) * t,
		self.B + (other.B - self.B) * t
	)
end
colorMethods.lerp = colorMethods.Lerp
function colorMeta.__eq(a, b)
	return a.R == b.R and a.G == b.G and a.B == b.B
end
function colorMeta.__tostring(a)
	return string.format("%.9g, %.9g, %.9g", a.R, a.G, a.B)
end

-- Only the colours a script is likely to name; the rest of the palette is grey here.
local PALETTE = {
	{ 1, "White", 242, 243, 243 },
	{ 5, "Brick yellow", 215, 197, 154 },
	{ 21, "Bright red", 196, 40, 28 },
	{ 23, "Bright blue", 13, 105, 172 },
	{ 24, "Bright yellow", 245, 205, 48 },
	{ 26, "Black", 27, 42, 53 },
	{ 28, "Dark green", 40, 127, 71 },
	{ 37, "Bright green", 75, 151, 75 },
	{ 38, "Dark orange", 160, 95, 53 },
	{ 106, "Bright orange", 218, 133, 65 },
	{ 125, "Light orange", 234, 184, 146 },
	{ 192, "Reddish brown", 105, 64, 40 },
	{ 194, "Medium stone grey", 163, 162, 165 },
	{ 199, "Dark stone grey", 99, 95, 98 },
	{ 208, "Light stone grey", 229, 228, 223 },
	{ 1001, "Institutional white", 248, 248, 248 },
	{ 1002, "Mid gray", 205, 205, 205 },
	{ 1003, "Really black", 17, 17, 17 },
	{ 1004, "Really red", 255, 0, 0 },
	{ 1009, "New Yeller", 255, 255, 0 },
	{ 1010, "Really blue", 0, 0, 255 },
	{ 1020, "Lime green", 0, 255, 0 },
}
local BrickColor = {}
T.BrickColor = BrickColor
local brickMeta = newType("BrickColor", {})
local brickByName, brickByNumber = {}, {}
for _, row in PALETTE do
	local brick = freeze(setmetatable({
		Number = row[1],
		Name = row[2],
		Color = Color3.fromRGB(row[3], row[4], row[5]),
		r = row[3] / 255,
		g = row[4] / 255,
		b = row[5] / 255,
	}, brickMeta))
	brickByName[row[2]], brickByNumber[row[1]] = brick, brick
end
local GREY = brickByName["Medium stone grey"]
local function nearestBrick(color)
	local best, distance = GREY, math.huge
	for _, row in PALETTE do
		local d = (row[3] / 255 - color.R) ^ 2 + (row[4] / 255 - color.G) ^ 2 + (row[5] / 255 - color.B) ^ 2
		if d < distance then
			best, distance = brickByNumber[row[1]], d
		end
	end
	return best
end
function BrickColor.new(a: any, g: number?, b: number?)
	if type(a) == "string" then
		return brickByName[a] or GREY
	elseif type(a) == "number" and g == nil then
		return brickByNumber[a] or GREY
	elseif type(a) == "number" then
		return nearestBrick(Color3.new(a, g, b))
	end
	return nearestBrick(a)
end
function BrickColor.White()
	return brickByName.White
end
function BrickColor.Red()
	return brickByName["Bright red"]
end
function BrickColor.Black()
	return brickByName.Black
end
function BrickColor.Gray()
	return GREY
end
function BrickColor.random()
	return brickByNumber[PALETTE[math.random(#PALETTE)][1]]
end
function brickMeta.__tostring(a)
	return a.Name
end

-- ── UDim, UDim2, Rect, NumberRange, Region3, Ray ────────────────────────────

local UDim, UDim2 = {}, {}
T.UDim, T.UDim2 = UDim, UDim2
local udimMeta = newType("UDim", {})
function UDim.new(scale: number?, offset: number?)
	return freeze(
		setmetatable(
			{ Scale = float(tonumber(scale) or 0), Offset = math.round(tonumber(offset) or 0) },
			udimMeta
		)
	)
end
function udimMeta.__add(a, b)
	return UDim.new(a.Scale + b.Scale, a.Offset + b.Offset)
end
function udimMeta.__sub(a, b)
	return UDim.new(a.Scale - b.Scale, a.Offset - b.Offset)
end
function udimMeta.__unm(a)
	return UDim.new(-a.Scale, -a.Offset)
end
function udimMeta.__eq(a, b)
	return a.Scale == b.Scale and a.Offset == b.Offset
end
function udimMeta.__tostring(a)
	return string.format("%.9g, %d", a.Scale, a.Offset)
end
local udim2Methods = {}
local udim2Meta = newType("UDim2", udim2Methods, {
	Width = function(self)
		return self.X
	end,
	Height = function(self)
		return self.Y
	end,
})
function UDim2.new(a: any?, b: any?, c: any?, d: any?)
	if getmetatable(a) == udimMeta then
		return freeze(setmetatable({ X = a, Y = b or UDim.new() }, udim2Meta))
	end
	return freeze(setmetatable({ X = UDim.new(a, b), Y = UDim.new(c, d) }, udim2Meta))
end
function UDim2.fromScale(x: number?, y: number?)
	return UDim2.new(x, 0, y, 0)
end
function UDim2.fromOffset(x: number?, y: number?)
	return UDim2.new(0, x, 0, y)
end
function udim2Meta.__add(a, b)
	return UDim2.new(a.X + b.X, a.Y + b.Y)
end
function udim2Meta.__sub(a, b)
	return UDim2.new(a.X - b.X, a.Y - b.Y)
end
function udim2Meta.__unm(a)
	return UDim2.new(-a.X, -a.Y)
end
function udim2Meta.__eq(a, b)
	return a.X == b.X and a.Y == b.Y
end
function udim2Meta.__tostring(a)
	return string.format("{%s}, {%s}", tostring(a.X), tostring(a.Y))
end
function udim2Methods.Lerp(a, b, t: number)
	return UDim2.new(
		a.X.Scale + (b.X.Scale - a.X.Scale) * t,
		a.X.Offset + (b.X.Offset - a.X.Offset) * t,
		a.Y.Scale + (b.Y.Scale - a.Y.Scale) * t,
		a.Y.Offset + (b.Y.Offset - a.Y.Offset) * t
	)
end

local Rect = {}
T.Rect = Rect
local rectMeta = newType("Rect", {}, {
	Width = function(self)
		return self.Max.X - self.Min.X
	end,
	Height = function(self)
		return self.Max.Y - self.Min.Y
	end,
})
function Rect.new(a: any?, b: any?, c: any?, d: any?)
	if getmetatable(a) == vector2Meta then
		return freeze(setmetatable({ Min = a, Max = b }, rectMeta))
	end
	return freeze(setmetatable({ Min = Vector2.new(a, b), Max = Vector2.new(c, d) }, rectMeta))
end
function rectMeta.__eq(a, b)
	return a.Min == b.Min and a.Max == b.Max
end
function rectMeta.__tostring(a)
	return tostring(a.Min) .. ", " .. tostring(a.Max)
end

local NumberRange = {}
T.NumberRange = NumberRange
local rangeMeta = newType("NumberRange", {})
function NumberRange.new(low: number, high: number?)
	if type(low) ~= "number" then
		bad(1, "number", low)
	end
	high = high or low
	if low > high then
		error("NumberRange: invalid range", 2)
	end
	return freeze(setmetatable({ Min = float(low), Max = float(high) }, rangeMeta))
end
function rangeMeta.__eq(a, b)
	return a.Min == b.Min and a.Max == b.Max
end
function rangeMeta.__tostring(a)
	return string.format("%.9g %.9g ", a.Min, a.Max)
end

local Ray = {}
T.Ray = Ray
local rayMethods = {}
local rayMeta = newType("Ray", rayMethods, {
	Unit = function(self)
		return Ray.new(self.Origin, self.Direction / magnitude(self.Direction))
	end,
})
function Ray.new(origin, direction)
	return freeze(setmetatable({ Origin = origin or ZERO, Direction = direction or ZERO }, rayMeta))
end
function rayMethods.ClosestPoint(self, point)
	local unit = self.Direction / magnitude(self.Direction)
	return self.Origin + unit * math.max(0, dot(point - self.Origin, unit))
end
function rayMethods.Distance(self, point)
	return magnitude(point - self:ClosestPoint(point))
end

local Region3 = {}
T.Region3 = Region3
local regionMeta = newType("Region3", {
	ExpandToGrid = function(self)
		return self
	end,
})
function Region3.new(low, high)
	return freeze(setmetatable({ CFrame = CFrame.new((low + high) / 2), Size = high - low }, regionMeta))
end

for _, name in { "Vector3int16", "Vector2int16" } do
	local meta = newType(name, {})
	T[name] = {
		new = function(x, y, z)
			local fields = { X = math.floor(x or 0), Y = math.floor(y or 0) }
			if name == "Vector3int16" then
				(fields :: any).Z = math.floor(z or 0)
			end
			return freeze(setmetatable(fields, meta))
		end,
	}
end
local region16Meta = newType("Region3int16", {})
T.Region3int16 = {
	new = function(low, high)
		return freeze(setmetatable({ Min = low, Max = high }, region16Meta))
	end,
}

-- ── sequences ───────────────────────────────────────────────────────────────

local NumberSequenceKeypoint, NumberSequence = {}, {}
T.NumberSequenceKeypoint, T.NumberSequence = NumberSequenceKeypoint, NumberSequence
local nkMeta, nsMeta = newType("NumberSequenceKeypoint", {}), newType("NumberSequence", {})
function NumberSequenceKeypoint.new(time: number, value: number, envelope: number?)
	if type(time) ~= "number" then
		bad(1, "number", time)
	elseif type(value) ~= "number" then
		bad(2, "number", value)
	end
	return freeze(
		setmetatable({ Time = float(time), Value = float(value), Envelope = float(envelope or 0) }, nkMeta)
	)
end
function nkMeta.__eq(a, b)
	return a.Time == b.Time and a.Value == b.Value and a.Envelope == b.Envelope
end
local ColorSequenceKeypoint, ColorSequence = {}, {}
T.ColorSequenceKeypoint, T.ColorSequence = ColorSequenceKeypoint, ColorSequence
local ckMeta, csMeta = newType("ColorSequenceKeypoint", {}), newType("ColorSequence", {})
function ColorSequenceKeypoint.new(time: number, value: any)
	if type(time) ~= "number" then
		bad(1, "number", time)
	elseif getmetatable(value) ~= colorMeta then
		bad(2, "Color3", value)
	end
	return freeze(setmetatable({ Time = float(time), Value = value }, ckMeta))
end
function ckMeta.__eq(a, b)
	return a.Time == b.Time and a.Value == b.Value
end

local function checkKeypoints(name: string, points: { any }, meta: any)
	if #points < 2 then
		error(name .. ": requires at least 2 keypoints", 3)
	elseif #points > 20 then
		error(name .. ": table is too long (20 keypoints at most)", 3)
	end
	local last = -1
	for _, point in points do
		if getmetatable(point) ~= meta then
			error(name .. ".new: table must be an array of keypoints", 3)
		end
		if point.Time < last then
			error(name .. ": all keypoints must be ordered by time", 3)
		end
		last = point.Time
	end
	if points[1].Time ~= 0 then
		error(name .. " must start at time=0.0", 3)
	elseif math.abs(last - 1) > 1e-6 then
		error(name .. " must end at time=1.0", 3)
	end
end
function NumberSequence.new(a: any, b: number?)
	local points
	if type(a) == "number" then
		points =
			{ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, if b == nil then a else b) }
	elseif type(a) == "table" and getmetatable(a) == nil then
		checkKeypoints("NumberSequence", a, nkMeta)
		points = table.clone(a)
	else
		bad(1, "number", a)
	end
	return freeze(setmetatable({ Keypoints = freeze(points) }, nsMeta))
end
function ColorSequence.new(a: any, b: any?)
	local points
	if getmetatable(a) == colorMeta then
		points = { ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(1, b or a) }
	elseif type(a) == "table" and getmetatable(a) == nil then
		checkKeypoints("ColorSequence", a, ckMeta)
		points = table.clone(a)
	else
		bad(1, "Color3", a)
	end
	return freeze(setmetatable({ Keypoints = freeze(points) }, csMeta))
end
local function sameSequence(a, b)
	if #a.Keypoints ~= #b.Keypoints then
		return false
	end
	for i, point in a.Keypoints do
		if point ~= b.Keypoints[i] then
			return false
		end
	end
	return true
end
nsMeta.__eq, csMeta.__eq = sameSequence, sameSequence

-- ── Random ──────────────────────────────────────────────────────────────────
-- Not Roblox's own numbers, but the same ones for the same seed, on both sides: that is what shot patterns need.

local band, bxor, lshift, rshift, lrotate = bit32.band, bit32.bxor, bit32.lshift, bit32.rshift, bit32.lrotate
local Random = {}
T.Random = Random
local R = {}
local randomMeta = { __type = "Random" }
function randomMeta.__index(_, key)
	local method = R[key]
	if method then
		return method
	end
	error(string.format("%s is not a valid member of Random", tostring(key)), 2)
end

local function step(self): number
	local a, b, c, d = self[1], self[2], self[3], self[4]
	local t = band(a + b + d, 0xFFFFFFFF)
	self[4] = band(d + 1, 0xFFFFFFFF)
	self[1] = bxor(b, rshift(b, 9))
	self[2] = band(c + lshift(c, 3), 0xFFFFFFFF)
	self[3] = band(lrotate(c, 21) + t, 0xFFFFFFFF)
	return t
end

T.randomSeed = 1 -- what a Random without a seed of its own starts from; the scenario's seed is put here
function Random.new(seed: number?)
	if seed == nil then
		T.randomSeed = (T.randomSeed * 1103515245 + 12345) % 2147483648
		seed = T.randomSeed
	elseif type(seed) ~= "number" then
		bad(1, "number", seed)
	end
	local s = seed :: number
	if s ~= s or math.abs(s) == math.huge then
		s = 0
	end
	s = math.floor(s)
	local self =
		setmetatable({ s % 4294967296, math.floor(s / 4294967296) % 4294967296, 0x9E3779B9, 1 }, randomMeta)
	for _ = 1, 12 do
		step(self)
	end
	return self
end
function R.NextNumber(self, low: number?, high: number?)
	local n = step(self) / 4294967296
	if low == nil then
		return n
	end
	if type(low) ~= "number" then
		bad(1, "number", low)
	elseif type(high) ~= "number" then
		bad(2, "number", high)
	end
	return low + n * ((high :: number) - low)
end
function R.NextInteger(self, low: number, high: number)
	if type(low) ~= "number" then
		bad(1, "number", low)
	elseif type(high) ~= "number" then
		bad(2, "number", high)
	end
	low, high = math.floor(low), math.floor(high)
	if low > high then
		error("invalid argument #2 to 'NextInteger' (interval is empty)", 2)
	end
	return low + math.floor(step(self) / 4294967296 * (high - low + 1))
end
function R.NextUnitVector(self)
	local z = 2 * step(self) / 4294967296 - 1
	local a = 2 * math.pi * step(self) / 4294967296
	local r = math.sqrt(math.max(0, 1 - z * z))
	return create(r * math.cos(a), r * math.sin(a), z)
end
function R.Shuffle(self, list: { any })
	for i = #list, 2, -1 do
		local j = 1 + math.floor(step(self) / 4294967296 * i)
		list[i], list[j] = list[j], list[i]
	end
end
function R.Clone(self)
	return setmetatable({ self[1], self[2], self[3], self[4] }, randomMeta)
end
T.globalRandom = Random.new(1)

-- ── the parameter objects: these may be written to ──────────────────────────

--[[ An object whose fields may be changed, but only those it has. ]]
local function openType(name: string, defaults: { [string]: any }, methods: { [string]: any }?)
	local meta = { __type = name }
	meta.__index = function(_, key)
		local method = methods and methods[key]
		if method then
			return method
		end
		if defaults[key] ~= nil then
			return defaults[key]
		end
		error(string.format("%s is not a valid member of %s", tostring(key), name), 2)
	end
	meta.__newindex = function(self, key, value)
		if defaults[key] == nil then
			error(string.format("%s is not a valid member of %s", tostring(key), name), 2)
		end
		rawset(self, key, value)
	end
	return meta
end
T.openType = openType

local paramMethods = {}
function paramMethods.AddToFilter(self, add: any)
	local list = table.clone(self.FilterDescendantsInstances)
	if typeof(add) == "Instance" then
		table.insert(list, add)
	else
		table.move(add, 1, #add, #list + 1, list)
	end
	self.FilterDescendantsInstances = list
end
T.paramMethods = paramMethods

--[[ The defaults need Enum.RaycastFilterType, so they are made once the enums are there. ]]
function T.finish(Enum: any)
	local filter = { FilterDescendantsInstances = freeze({}), FilterType = Enum.RaycastFilterType.Exclude }
	filter.CollisionGroup = "Default"
	filter.RespectCanCollide = false
	filter.BruteForceAllSlow = false
	local ray = table.clone(filter) :: any
	ray.IgnoreWater = false
	local overlap = table.clone(filter) :: any
	overlap.MaxParts = 0
	overlap.Tolerance = 0
	local rayMetaP, overlapMeta =
		openType("RaycastParams", ray, paramMethods), openType("OverlapParams", overlap, paramMethods)
	-- The list is copied as it is put in, as Roblox does: a table that is filled again later changes nothing until
	-- it is put in again. `_list` is the copy, `_set` what the world makes of it.
	for _, meta in { rayMetaP, overlapMeta } do
		local index, newindex = meta.__index, meta.__newindex
		meta.__index = function(self, key)
			if key == "FilterDescendantsInstances" then
				local list = rawget(self, "_list")
				return if list then table.clone(list) else {}
			end
			return index(self, key)
		end
		meta.__newindex = function(self, key, value)
			if key == "FilterDescendantsInstances" then
				if type(value) ~= "table" or getmetatable(value) ~= nil then
					error("Unable to cast " .. typeof(value) .. " to Objects", 2)
				end
				rawset(self, "_list", table.clone(value))
				rawset(self, "_set", nil)
				return
			end
			newindex(self, key, value)
		end
	end
	T.RaycastParams = {
		new = function()
			return setmetatable({}, rayMetaP)
		end,
	}
	T.OverlapParams = {
		new = function()
			return setmetatable({}, overlapMeta)
		end,
	}

	local tweenMeta = newType("TweenInfo", {})
	T.TweenInfo = {
		new = function(
			time: number?,
			style: any?,
			direction: any?,
			count: number?,
			reverses: boolean?,
			delayTime: number?
		)
			return freeze(setmetatable({
				Time = time or 1,
				EasingStyle = style or Enum.EasingStyle.Quad,
				EasingDirection = direction or Enum.EasingDirection.Out,
				RepeatCount = count or 0,
				Reverses = reverses or false,
				DelayTime = delayTime or 0,
			}, tweenMeta))
		end,
	}

	local waypointMeta = newType("PathWaypoint", {})
	T.PathWaypoint = {
		new = function(position, action, label)
			return freeze(setmetatable({
				Position = position or ZERO,
				Action = action or Enum.PathWaypointAction.Walk,
				Label = label or "",
			}, waypointMeta))
		end,
	}

	local FAMILY = {
		Legacy = "LegacyArial",
		Arial = "Arial",
		ArialBold = "Arial",
		SourceSans = "SourceSansPro",
		SourceSansBold = "SourceSansPro",
		SourceSansSemibold = "SourceSansPro",
		SourceSansLight = "SourceSansPro",
		SourceSansItalic = "SourceSansPro",
		Gotham = "GothamSSm",
		GothamMedium = "GothamSSm",
		GothamBold = "GothamSSm",
		GothamBlack = "GothamSSm",
		Code = "Inconsolata",
		Arcade = "PressStart2P",
		Fantasy = "Balthazar",
		Antique = "Guru",
		Garamond = "Guru",
		Cartoon = "ComicNeueAngular",
		Highway = "HighwayGothic",
		SciFi = "Zekton",
		Bodoni = "AccanthisADFStd",
	}
	local Font = {}
	T.Font = Font
	local fontMeta = newType("Font", {}, {
		Bold = function(self)
			return self.Weight.Value >= 600
		end,
	})
	function fontMeta.__eq(a, b)
		return a.Family == b.Family and a.Weight == b.Weight and a.Style == b.Style
	end
	function fontMeta.__tostring(a)
		return string.format(
			"Font { Family = %s, Weight = %s, Style = %s }",
			a.Family,
			a.Weight.Name,
			a.Style.Name
		)
	end
	function Font.new(family: string, weight: any?, style: any?)
		if type(family) ~= "string" then
			bad(1, "string", family)
		end
		return freeze(setmetatable({
			Family = family,
			Weight = weight or Enum.FontWeight.Regular,
			Style = style or Enum.FontStyle.Normal,
		}, fontMeta))
	end
	function Font.fromEnum(item: any)
		if typeof(item) ~= "EnumItem" then
			bad(1, "Enum.Font", item)
		end
		local name = item.Name
		local weight = if string.find(name, "Black$")
			then Enum.FontWeight.Heavy
			elseif string.find(name, "Bold$") then Enum.FontWeight.Bold
			elseif string.find(name, "Semibold$") then Enum.FontWeight.SemiBold
			elseif string.find(name, "Medium$") then Enum.FontWeight.Medium
			elseif string.find(name, "Light$") then Enum.FontWeight.Light
			else Enum.FontWeight.Regular
		return Font.new(
			"rbxasset://fonts/families/" .. (FAMILY[name] or name) .. ".json",
			weight,
			if string.find(name, "Italic$") then Enum.FontStyle.Italic else nil
		)
	end
	function Font.fromName(name: string, weight: any?, style: any?)
		return Font.new("rbxasset://fonts/families/" .. name .. ".json", weight, style)
	end
	function Font.fromId(id: number, weight: any?, style: any?)
		return Font.new("rbxassetid://" .. tostring(id), weight, style)
	end

	-- density, friction, elasticity: near enough to the engine's own table for a mass or a slide.
	local DENSITY = {
		Wood = 0.35,
		WoodPlanks = 0.35,
		Metal = 7.85,
		DiamondPlate = 7.85,
		CorrodedMetal = 7.85,
		Concrete = 2.4,
		Brick = 1.92,
		Grass = 0.9,
		Fabric = 0.7,
		Ice = 0.92,
		Glass = 2.4,
		ForceField = 2.4,
		Neon = 0.7,
		Sand = 1.6,
	}
	local physicalMeta = newType("PhysicalProperties", {})
	T.PhysicalProperties = {
		new = function(
			density: any,
			friction: number?,
			elasticity: number?,
			frictionWeight: number?,
			elasticityWeight: number?
		)
			if typeof(density) == "EnumItem" then
				density, friction, elasticity = DENSITY[density.Name] or 0.7, 0.3, 0.5
			end
			return freeze(setmetatable({
				Density = float(density),
				Friction = float(friction or 0.3),
				Elasticity = float(elasticity or 0.5),
				FrictionWeight = float(frictionWeight or 1),
				ElasticityWeight = float(elasticityWeight or 1),
				AcousticAbsorption = 0,
			}, physicalMeta))
		end,
	}
	function physicalMeta.__eq(a, b)
		return a.Density == b.Density and a.Friction == b.Friction and a.Elasticity == b.Elasticity
	end
	T.density = DENSITY

	local function flags(name: string, names: { string })
		local meta = newType(name, {})
		T[name] = {
			new = function(...)
				local fields = {}
				for _, n in names do
					fields[n] = false
				end
				for _, item in { ... } do
					if fields[item.Name] ~= nil then
						fields[item.Name] = true
					end
				end
				return freeze(setmetatable(fields, meta))
			end,
		}
	end
	flags("Faces", { "Top", "Bottom", "Left", "Right", "Back", "Front" })
	flags("Axes", { "X", "Y", "Z", "Top", "Bottom", "Left", "Right", "Back", "Front" })

	local pointMeta = newType("Path2DControlPoint", {})
	T.Path2DControlPoint = {
		new = function(position, left, right)
			return freeze(setmetatable({
				Position = position or UDim2.new(),
				LeftTangent = left or UDim2.new(),
				RightTangent = right or UDim2.new(),
			}, pointMeta))
		end,
	}

	local contentMeta = newType("Content", {})
	T.Content = {
		fromUri = function(uri: string)
			return freeze(setmetatable({ SourceType = Enum.ContentSourceType.Uri, Uri = uri }, contentMeta))
		end,
		fromAssetId = function(id: number)
			return T.Content.fromUri("rbxassetid://" .. tostring(id))
		end,
		fromObject = function(object)
			return freeze(
				setmetatable({ SourceType = Enum.ContentSourceType.Object, Object = object }, contentMeta)
			)
		end,
	}
	T.Content.none = freeze(setmetatable({ SourceType = Enum.ContentSourceType.None }, contentMeta))
end

-- ── DateTime ────────────────────────────────────────────────────────────────

T.now = function(): number -- seconds since 1970 on the virtual clock; the scheduler puts its own here
	return 0
end
local DateTime = {}
T.DateTime = DateTime
local dateMethods = {}
local dateMeta = newType("DateTime", dateMethods, {
	UnixTimestamp = function(self)
		return self.UnixTimestampMillis // 1000
	end,
})
function DateTime.fromUnixTimestampMillis(ms: number)
	return freeze(setmetatable({ UnixTimestampMillis = math.floor(ms) }, dateMeta))
end
function DateTime.fromUnixTimestamp(seconds: number)
	return DateTime.fromUnixTimestampMillis(math.floor(seconds) * 1000)
end
function DateTime.now()
	return DateTime.fromUnixTimestampMillis(T.now() * 1000)
end
function DateTime.fromUniversalTime(
	year: number?,
	month: number?,
	day: number?,
	hour: number?,
	minute: number?,
	second: number?,
	ms: number?
)
	local t = os.time({
		year = year or 1970,
		month = month or 1,
		day = day or 1,
		hour = hour or 0,
		min = minute or 0,
		sec = second or 0,
	})
	return DateTime.fromUnixTimestampMillis(t * 1000 + (ms or 0))
end
DateTime.fromLocalTime = DateTime.fromUniversalTime
function DateTime.fromIsoDate(text: string)
	local y, m, d, h, min, s = string.match(text, "^(%d+)-(%d+)-(%d+)T?(%d*):?(%d*):?(%d*)")
	if not y then
		return nil
	end
	return DateTime.fromUniversalTime(
		tonumber(y),
		tonumber(m),
		tonumber(d),
		tonumber(h),
		tonumber(min),
		tonumber(s)
	)
end
function dateMethods.ToUniversalTime(self)
	local d = os.date("!*t", self.UnixTimestampMillis // 1000)
	return {
		Year = d.year,
		Month = d.month,
		Day = d.day,
		Hour = d.hour,
		Minute = d.min,
		Second = d.sec,
		Millisecond = self.UnixTimestampMillis % 1000,
	}
end
dateMethods.ToLocalTime = dateMethods.ToUniversalTime
function dateMethods.ToIsoDate(self)
	return os.date("!%Y-%m-%dT%H:%M:%SZ", self.UnixTimestampMillis // 1000)
end
function dateMethods.FormatUniversalTime(self, format: string)
	local d = os.date("!*t", self.UnixTimestampMillis // 1000)
	local parts = {
		YYYY = string.format("%04d", d.year),
		MMMM = os.date("!%B", self.UnixTimestampMillis // 1000),
		MMM = os.date("!%b", self.UnixTimestampMillis // 1000),
		MM = string.format("%02d", d.month),
		DD = string.format("%02d", d.day),
		D = tostring(d.day),
		HH = string.format("%02d", d.hour),
		mm = string.format("%02d", d.min),
		ss = string.format("%02d", d.sec),
		-- The hour as whoever reads it has it: here an American.
		LT = string.format("%d:%02d %s", (d.hour + 11) % 12 + 1, d.min, if d.hour < 12 then "AM" else "PM"),
	}
	return (string.gsub(format, "%a+", parts))
end
--[[ Not every language a player can have has its file for this, and then it throws: creators have reported it for
     Swedish and for Filipino. What it writes is American here for all the others. ]]
local NO_DATES = { ["sv-se"] = true, ["fil-ph"] = true }
function dateMethods.FormatLocalTime(self, format: string, locale: string)
	if type(format) ~= "string" or type(locale) ~= "string" then
		error("DateTime:FormatLocalTime() takes a format and a locale", 2)
	elseif NO_DATES[string.lower(locale)] then
		error("Error in loading DateTimeLocaleConfig file of " .. locale, 2)
	end
	return dateMethods.FormatUniversalTime(self, format)
end
function dateMeta.__eq(a, b)
	return a.UnixTimestampMillis == b.UnixTimestampMillis
end

return T
