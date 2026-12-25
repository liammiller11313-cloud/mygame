--!nonstrict
--[[
	OnMat — the gun that lies on the mat: how big, which way round, in pieces or whole, and held up to be
	looked at.

	It is a copy of the prepared model (ReplicatedStorage.Assets.Weapons), as the shop's window and the
	hotbar's tiles take theirs, and what the build says is on it is put on by Util/GunParts before anything
	is measured. It lies on its right side with its muzzle to the left, so what one sees is its left side.

	── HOW BIG ─────────────────────────────────────────────────────────────────
	A pistol at its true size beside a rifle at its true size is a pistol nobody can work on. Short guns are
	shown larger than they are and the longest a little smaller, and a gun's length here is its length
	WITHOUT what was put on: a suppressor must not make the rest of it shrink.

	── IN PIECES ───────────────────────────────────────────────────────────────
	A gun made for this game comes in pieces that have names (Body, Barrel, Mag). Each has a direction it
	lifts off in and moves a little way out along it, one after the other. A part from the bench goes with
	the piece whose place it took. Nothing is unscrewed and nothing is created for it: every piece only has
	an offset, and is written when that changes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunBuild = require(Shared.Util.GunBuild)
local GunParts = require(Shared.Util.GunParts)
local GunPieces = require(Shared.Util.GunPieces)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local ModelFacing = require(Shared.Util.ModelFacing)
local SmithPieces = require(Shared.Util.SmithPieces)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local UiMotion = require(script.Parent.Parent.UiMotion)
local Pieces = require(script.Parent.Pieces)

local OnMat = {}
OnMat.__index = OnMat

-- From a gun's own axes (barrel -Z, top +Y, right +X) to how it lies on the mat.
OnMat.Lie =
	CFrame.fromMatrix(Vector3.zero, Vector3.new(0, -1, 0), Vector3.new(0, 0, -1), Vector3.new(1, 0, 0))
-- And to how it is held up: upright, its left side to whoever looks.
local UPRIGHT = CFrame.Angles(0, math.rad(90), 0)

local MIDDLE = Vector3.new(-0.35, 0.05, 0.05)
local HELD = Vector3.new(-0.35, 2.05, 0.9)
-- How much room there is from the shelf to the block, for a gun that is whole.
local DEEP = 2.3
-- A pair: how far the first of the two lies from the middle, up and back, in studs of its own true size, and the
-- other the other way. So the one's grip lies behind the other, and neither on the other.
local PAIR = Vector3.new(0, 0.34, 0.5)

-- How far a piece lifts off, in the gun's own axes, at the size it has as a rifle of true size.
local OUT = {
	Muzzle = Vector3.new(0, 0, -0.36),
	Barrel = Vector3.new(0, 0, -0.17),
	Guard = Vector3.new(0, 0, -0.05),
	SightFront = Vector3.new(0, 0.14, -0.05),
	Stock = Vector3.new(0, 0, 0.34),
	Grip = Vector3.new(0, -0.18, 0.04),
	Sight = Vector3.new(0, 0.26, 0),
	SightRear = Vector3.new(0, 0.26, 0),
	Charge = Vector3.new(0, 0, 0.08),
	Foregrip = Vector3.new(0, -0.25, -0.08),
	Pump = Vector3.new(0, -0.08, -0.1),
	Slide = Vector3.new(0, 0.14, 0),
	Bipod = Vector3.new(0, -0.2, -0.1),
	Mag = Vector3.new(0, -0.3, 0),
}
local MAG_OUT = 0.3
-- And a part from the bench, by its place. One that rides on a slide goes up with that as well.
local SLOT_OUT = {
	Sight = OUT.Sight,
	Muzzle = OUT.Muzzle,
	Grip = Vector3.new(0, -0.2, -0.05),
	Mag = OUT.Mag,
	Stock = OUT.Stock,
}
-- Which pieces say where a place on the gun is, the first there is.
local WHERE = {
	Sight = { "Sight", "SightRear", "Slide", "Body" },
	Muzzle = { "Muzzle", "Barrel", "Slide", "Barrels", "Body" },
	Grip = { "Foregrip", "Guard", "Pump", "Barrel", "Body" },
	Mag = { "Mag", "Cylinder", "Belt", "Body" },
	Stock = { "Stock", "Body" },
	Action = { "Trigger", "Hammer", "Body" },
}

-- One piece after the other: how long each takes, and how much later the next one starts.
local LIFT = 0.24
local GAP = 0.05

local STRIPPED = {
	"LuaSourceContainer",
	"BodyMover",
	"ProximityPrompt",
	"ClickDetector",
	"Sound",
	"Fire",
	"Smoke",
	"ParticleEmitter",
}
-- And what may not be left on it once it is put together. Every piece is set where it is by itself here, and
-- one that is still welded to another would take that along.
local LOOSE = { "JointInstance", "WeldConstraint", "Light" }

-- ── finding it ──────────────────────────────────────────────────────────────

--[[ The prepared model by the names it can be there under, in the order every other place that shows a gun
     asks them in (UI/WeaponPreview). ]]
function OnMat.find(weaponId: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Weapons")
	if not folder then
		return nil
	end
	local definition = WeaponConfig.get(weaponId)
	local names = { weaponId }
	if definition then
		table.insert(names, 1, definition.modelName)
		table.insert(names, definition.displayName)
	end
	for _, name in names do
		local entry = if typeof(name) == "string" then folder:FindFirstChild(name) else nil
		if entry and entry:IsA("Model") then
			return entry
		elseif entry and entry:IsA("Folder") then
			local first = entry:FindFirstChildWhichIsA("Model")
			if first then
				return first
			end
		end
	end
	return nil
end

-- Whether parts can be put on it: a gun somebody else made is one piece and has no places.
function OnMat.takesParts(weaponId: string): boolean
	local model = OnMat.find(weaponId)
	return model ~= nil and model:GetAttribute(GunPieces.Made) == true
end

local function copyOf(weaponId: string, text: string?, tag: string?): Model?
	local template = OnMat.find(weaponId)
	if not template then
		return nil
	end
	local model = template:Clone()
	for _, each in model:GetDescendants() do
		for _, class in STRIPPED do
			if each:IsA(class) then
				each:Destroy()
				break
			end
		end
	end
	-- A build that cannot be put on leaves the gun as it came: better than no gun.
	local ok, why = pcall(GunParts.fit, model, weaponId, text, tag)
	if not ok then
		warn(string.format("[Gunsmith] %s could not be put together: %s", weaponId, tostring(why)))
	end
	for _, each in model:GetDescendants() do
		for _, class in LOOSE do
			if each:IsA(class) then
				each:Destroy()
				break
			end
		end
	end
	for _, each in model:GetDescendants() do
		if each:IsA("BasePart") then
			each.Anchored = true
			each.CanCollide = false
			each.CanTouch = false
			each.CanQuery = false
			local piece = each:GetAttribute(GunPieces.Attribute)
			if typeof(piece) == "string" and GunPieces.Brought[piece] then
				each.Transparency = 1
			end
		end
	end
	return model
end

-- ── the pieces ──────────────────────────────────────────────────────────────

-- "Mag" of M4A1_Mag, whatever a part's name has before it.
local function nameOf(part: BasePart): string
	return string.match(part.Name, "_(%a+)$") or part.Name
end

local function outOf(part: BasePart, frame: CFrame): Vector3
	local slot = part:GetAttribute(SmithPieces.Mark)
	local on = part:GetAttribute(GunPieces.On)
	if typeof(slot) == "string" then
		local own = SLOT_OUT[slot]
		if on == GunPieces.Slide then
			return OUT.Slide + (if slot == "Sight" then Vector3.new(0, 0.12, 0) else own or Vector3.zero)
		end
		if own then
			return own
		end
	end
	local name = if typeof(on) == "string" then on else nameOf(part)
	if name == GunPieces.Magazine or name == GunPieces.Rounds then
		-- A magazine goes the way it goes when it is changed: some of them lean.
		local axle = part:FindFirstChild(GunPieces.Axle)
		if axle and axle:IsA("Attachment") then
			local way = frame:VectorToObjectSpace(axle.WorldCFrame.RightVector)
			if way.Y < -0.3 then
				return way.Unit * MAG_OUT
			end
		end
	end
	return OUT[name] or Vector3.zero
end

local function boxOf(part: BasePart, frame: CFrame): (Vector3, Vector3)
	local at = frame:ToObjectSpace(part.CFrame)
	local half = part.Size * 0.5
	local x, y, z = at.RightVector * half.X, at.UpVector * half.Y, at.LookVector * half.Z
	local reach = Vector3.new(
		math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
		math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
		math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
	)
	return at.Position - reach, at.Position + reach
end

local function halfOf(model: Model, weaponId: string, handle: BasePart?, aside: Vector3)
	local definition = WeaponConfig.get(weaponId)
	local reading = ModelFacing.read(
		model,
		definition and definition.modelRotation,
		handle,
		ModelFacing.isMelee(definition or {})
	)
	-- (Nil for a model with nothing in it.)
	return { model = model, frame = if reading then reading.frame else model:GetPivot(), aside = aside }
end

--[[ Everything of `model` with where it belongs, in the gun's own axes at the size it is shown at, its
     middle at the origin. The second of a pair lies beside the first. ]]
local function takeApart(model: Model, weaponId: string)
	local guns = {}
	-- Asked of a pair only: somebody's own gun can be put together out of two that each have a Handle.
	local definition = WeaponConfig.get(weaponId)
	local halves = if definition and definition.dualWield then ModelFacing.halvesOf(model) else nil
	if halves then
		table.insert(guns, halfOf(halves[1].model, weaponId, halves[1].handle, PAIR))
		table.insert(guns, halfOf(halves[2].model, weaponId, halves[2].handle, -PAIR))
	else
		table.insert(guns, halfOf(model, weaponId, nil, Vector3.zero))
	end
	local pieces = {}
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, gun in guns do
		for _, part in gun.model:GetDescendants() do
			if not part:IsA("BasePart") or part.Transparency >= 1 then
				continue
			end
			local from, to = boxOf(part, gun.frame)
			from += gun.aside
			to += gun.aside
			local slot = part:GetAttribute(SmithPieces.Mark)
			if slot == nil then
				low, high = low:Min(from), high:Max(to)
			end
			table.insert(pieces, {
				part = part,
				name = nameOf(part),
				slot = slot,
				rest = gun.frame:ToObjectSpace(part.CFrame) + gun.aside,
				out = outOf(part, gun.frame),
				low = from,
				high = to,
				size = part.Size,
				at = 0,
				begins = 0,
				told = true,
			})
		end
	end
	if #pieces == 0 then
		return nil
	end
	-- What is screwed to the magazine goes the way that goes: some of them lean, and slide out of a sleeve that
	-- does not.
	for _, magazine in pieces do
		if magazine.slot == nil and magazine.name == GunPieces.Magazine then
			for _, piece in pieces do
				if piece.slot and piece.part:GetAttribute(GunPieces.On) == GunPieces.Magazine then
					piece.out = magazine.out
				end
			end
			break
		end
	end
	if low.X > high.X then
		low, high = -Vector3.one, Vector3.one
	end
	local long = math.max(high.Z - low.Z, 0.2)
	local size = math.clamp(3.35 + 0.57 * (long - 1.2), 3.3, 7) / long
	-- A short gun with a long magazine, or two of them side by side, must not lie in the shelf or on the block.
	size = math.min(size, DEEP / math.max(high.Y - low.Y, 0.1))
	local middle = Vector3.new(0, (low.Y + high.Y) * 0.5, (low.Z + high.Z) * 0.5)
	local right = 0
	for _, piece in pieces do
		right = math.max(right, piece.high.X)
		piece.rest = CFrame.new((piece.rest.Position - middle) * size) * piece.rest.Rotation
		piece.out *= size
		piece.low = (piece.low - middle) * size
		piece.high = (piece.high - middle) * size
	end
	-- From the muzzle to the butt: that is the way they come off, and the way paint goes on.
	table.sort(pieces, function(a, b)
		return a.rest.Position.Z < b.rest.Position.Z
	end)
	return {
		pieces = pieces,
		size = size,
		-- How high over the mat its middle is, so that the side it lies on just touches it.
		lift = right * size,
		long = long * size,
		low = (low - middle) * size,
		high = (high - middle) * size,
	}
end

-- ── one that hangs on the board ─────────────────────────────────────────────

-- How thick one that is only painted is, next to one that is there.
local FLAT = 0.03

local Hung = {}
Hung.__index = Hung

-- One flat color, whatever its model is made of.
local function painted(model: Model, color: Color3)
	for _, each in model:GetDescendants() do
		if each:IsA("SpecialMesh") then
			each.TextureId = ""
		elseif each:IsA("Decal") or each:IsA("SurfaceGui") or each:IsA("BillboardGui") then
			-- (A Texture is a Decal.)
			each:Destroy()
		elseif each:IsA("UnionOperation") then
			each.UsePartColor = true
		end
	end
	Pieces.tint(model, color)
	Pieces.shadow(model, false)
end

--[[ A gun whole and still, upright, its left side to whoever looks: no wider than `wide` and no taller than
     `tall`, its middle at `frame`. With `paint` it is not there: its shape is painted on the wall in that
     color, as flat as paint. Nil when there is no model of it. ]]
function OnMat.hang(
	parent: Instance,
	weaponId: string,
	text: string?,
	tag: string?,
	frame: CFrame,
	wide: number,
	tall: number,
	paint: Color3?
)
	local model = copyOf(weaponId, text, tag)
	local gun = if model then takeApart(model, weaponId) else nil
	if not model or not gun then
		if model then
			model:Destroy()
		end
		return nil
	end
	local high = gun.high.Y - gun.low.Y
	local by = math.min(wide / gun.long, tall / math.max(high, 0.1), 1.05)
	-- Not every gun fills its place: a pistol beside a rifle is still the smaller of the two.
	local thick = if paint then FLAT else 1
	local place = frame * CFrame.new(0, 0, gun.lift * by * thick) * UPRIGHT
	for _, piece in gun.pieces do
		local size, at = piece.size * gun.size * by, piece.rest.Position * by
		if paint then
			-- Thinner along the gun's own right, whichever of the piece's sides that is.
			local turn = piece.rest.Rotation
			local function along(way: Vector3): number
				return 1 - (1 - thick) * math.abs(turn:VectorToWorldSpace(way).X)
			end
			size *= Vector3.new(along(Vector3.xAxis), along(Vector3.yAxis), along(Vector3.zAxis))
			at *= Vector3.new(thick, 1, 1)
		end
		piece.part.Size = size
		piece.part.CFrame = place * CFrame.new(at) * piece.rest.Rotation
	end
	if paint then
		painted(model, paint)
	end
	model.Parent = parent
	return setmetatable({ model = model, long = gun.long * by, high = high * by }, Hung)
end

function Hung.destroy(self)
	self.model:Destroy()
end

-- ── the gun on the mat ──────────────────────────────────────────────────────

--[[ `bench` is the bench's frame. `heard` is called with "off" or "on" as a piece comes off or goes back
     on, once for each, so that whoever has the sounds can make one. ]]
function OnMat.new(parent: Instance, bench: CFrame, heard: (what: string) -> ())
	return setmetatable({
		parent = parent,
		bench = bench,
		heard = heard,
		model = nil,
		weaponId = "",
		gun = nil,
		-- 0 whole, 1 in pieces; what it is on its way to; and since when.
		open = false,
		clock = 0,
		busy = false,
		-- 0 on the mat, 1 held up; and how it has been turned up there.
		raised = 0,
		wantRaised = 0,
		yaw = 0,
		pitch = 0,
		dirty = false,
		-- The coat that is going on: what it was, and how far along the gun the can is.
		under = nil,
		sweep = 0,
		golden = false,
	}, OnMat)
end

local function drop(self)
	if self.under then
		for _, piece in self.under.pieces do
			piece.part:Destroy()
		end
		self.under.model:Destroy()
		self.under = nil
	end
end

function OnMat.isThere(self): boolean
	return self.gun ~= nil
end

-- Whether it is painted gold: there is a light for that (Light).
function OnMat.isGolden(self): boolean
	return self.gun ~= nil and self.golden
end

--[[ Lays that gun there with that on it, in the state (in pieces, held up) the one before it was in.
     Answers false when there is no model of it. `coat` leaves the one before under it until `paint` has
     gone from one end to the other. ]]
function OnMat.show(self, weaponId: string, text: string?, tag: string?, coat: boolean?): boolean
	local before = if self.model then { model = self.model, pieces = self.gun.pieces } else nil
	drop(self)
	local model = copyOf(weaponId, text, tag)
	local gun = if model then takeApart(model, weaponId) else nil
	local same = weaponId == self.weaponId
	self.weaponId = weaponId
	self.gun, self.model = nil, nil
	if before and not (coat and same and gun) then
		before.model:Destroy()
		before = nil
	end
	if not model or not gun then
		if model then
			model:Destroy()
		end
		return false
	end
	self.model, self.gun = model, gun
	local build = GunBuild.decode(weaponId, text)
	local paint = build and build.paint and GunsmithConfig.Paints[build.paint]
	self.golden = paint ~= nil and paint.pattern == "Gold"
	model.Parent = self.parent
	for _, piece in gun.pieces do
		piece.part.Size = piece.size * gun.size
		piece.at = if self.open and same then 1 else 0
	end
	-- The points in it, the plate with its words and the like are sized with it.
	if before then
		self.under = before
		self.sweep = -math.huge
		for _, piece in gun.pieces do
			piece.part.Parent = nil
		end
	end
	if not same then
		self.clock = 0
		self.busy = self.open
		self:_order()
	elseif not self.busy then
		for _, piece in gun.pieces do
			piece.at = if self.open then 1 else 0
			piece.told = true
		end
	end
	self.dirty = true
	self:_write()
	return true
end

-- When each piece starts: from the muzzle on, and only those that go anywhere.
function OnMat._order(self)
	local index = 0
	for _, piece in self.gun.pieces do
		piece.told = piece.out.Magnitude < 1e-3
		if not piece.told then
			piece.begins = index * GAP
			index += 1
		end
	end
end

-- Takes it to pieces, or puts it together again. `still` without anything to see or hear.
function OnMat.apart(self, open: boolean, still: boolean?)
	if self.open == open and not still then
		return
	end
	self.open = open
	self.clock = 0
	if not self.gun then
		return
	end
	if still then
		self.busy = false
		for _, piece in self.gun.pieces do
			piece.at = if open then 1 else 0
			piece.told = true
		end
	else
		self.busy = true
		self:_order()
	end
	self.dirty = true
end

--[[ Off the mat and up in front of whoever looks at it, or back down. ]]
function OnMat.raise(self, up: boolean, still: boolean?)
	self.wantRaised = if up then 1 else 0
	if up then
		self.yaw, self.pitch = 0, 0
	end
	if still then
		self.raised = self.wantRaised
		self.dirty = true
	end
end

-- A hand on it while it is held up, in radians.
function OnMat.turnBy(self, yaw: number, pitch: number)
	self.yaw += yaw
	self.pitch = math.clamp(self.pitch + pitch, -0.9, 0.9)
	self.dirty = true
end

-- The coat goes on from the muzzle to the butt: `share` of the way.
function OnMat.paint(self, share: number)
	if not self.under or not self.gun then
		return
	end
	local edge = self.gun.low.Z - 0.3 + (self.gun.long + 0.6) * share
	if edge <= self.sweep and share < 1 then
		return
	end
	self.sweep = edge
	for _, piece in self.gun.pieces do
		if (share >= 1 or piece.rest.Position.Z < edge) and piece.part.Parent == nil then
			piece.part.Parent = self.model
		end
	end
	for _, piece in self.under.pieces do
		if (share >= 1 or piece.rest.Position.Z < edge) and piece.part.Parent ~= nil then
			piece.part.Parent = nil
		end
	end
	if share >= 1 then
		drop(self)
	end
	self.dirty = true
end

-- Where the gun's own axes are, as it lies or is held this moment.
function OnMat._place(self): CFrame
	local lying = CFrame.new(MIDDLE + Vector3.new(0, self.gun.lift, 0)) * OnMat.Lie
	if self.raised <= 0 then
		return self.bench * lying
	end
	local held = CFrame.new(HELD) * CFrame.Angles(self.pitch, self.yaw, 0) * UPRIGHT
	return self.bench * lying:Lerp(held, UiMotion.ease.outCubic(self.raised))
end

function OnMat._write(self)
	if not self.gun then
		return
	end
	local place = self:_place()
	local ease = UiMotion.ease.outCubic
	local function lay(pieces)
		for _, piece in pieces do
			local offset = piece.out * ease(math.clamp(piece.at, 0, 1))
			piece.part.CFrame = place * (piece.rest + offset)
		end
	end
	if self.under then
		-- It lies where the new coat lies.
		for _, piece in self.under.pieces do
			piece.at = if self.open then 1 else 0
		end
		lay(self.under.pieces)
	end
	lay(self.gun.pieces)
	self.dirty = false
end

--[[ Where in the world that place on the gun is, for a tape, a key and a flight. The part that is on it if
     there is one, else the piece whose place it is. ]]
function OnMat.point(self, slot: string): Vector3
	if not self.gun then
		return self.bench * MIDDLE
	end
	local place = self:_place()
	local function middleOf(match: (any) -> boolean): (Vector3?, Vector3?, Vector3?)
		local low, high, found = Vector3.one * math.huge, -Vector3.one * math.huge, false
		for _, piece in self.gun.pieces do
			if match(piece) then
				local offset = piece.out * (if self.open then 1 else 0)
				low, high, found = low:Min(piece.low + offset), high:Max(piece.high + offset), true
			end
		end
		if not found then
			return nil, nil, nil
		end
		return (low + high) * 0.5, low, high
	end
	local on = middleOf(function(piece)
		return piece.slot == slot
	end)
	if on then
		return place * on
	end
	for _, name in WHERE[slot] or {} do
		local at, low, high = middleOf(function(piece)
			return piece.slot == nil and piece.name == name
		end)
		if at and low and high then
			if name == "Body" or name == "Slide" or name == "Barrel" then
				-- The piece is long: which end of it, or which side.
				if slot == "Muzzle" then
					at = Vector3.new(0, at.Y, low.Z)
				elseif slot == "Stock" then
					at = Vector3.new(0, at.Y, high.Z)
				elseif slot == "Sight" then
					at = Vector3.new(0, high.Y, at.Z + (if name == "Slide" then self.gun.long * 0.2 else 0))
				elseif slot == "Mag" then
					-- The port of a gun that is loaded shell by shell.
					at = Vector3.new(0, low.Y + (high.Y - low.Y) * 0.35, at.Z + (high.Z - low.Z) * 0.16)
				end
			end
			return place * at
		end
	end
	return place * Vector3.zero
end

-- The four corners of the gun as it lies whole, in the world: what the words round it keep off.
function OnMat.box(self): (Vector3, Vector3)
	if not self.gun then
		return self.bench * MIDDLE, self.bench * MIDDLE
	end
	local place = self:_place()
	return place * Vector3.new(0, self.gun.high.Y, self.gun.low.Z),
		place * Vector3.new(0, self.gun.low.Y, self.gun.high.Z)
end

--[[ How far it reaches as it is held up, with all that was put on it: to the muzzle's side, to the butt's, down
     and up, from the point it turns about. ]]
function OnMat.reach(self): (number, number, number, number)
	if not self.gun then
		return -1.6, 1.6, -0.6, 0.6
	end
	local low, high = self.gun.low, self.gun.high
	for _, piece in self.gun.pieces do
		low, high = low:Min(piece.low), high:Max(piece.high)
	end
	return low.Z, high.Z, low.Y, high.Y
end

-- How big what is on that place is, next to a part of its true size.
function OnMat.size(self): number
	return if self.gun then self.gun.size else 1
end

-- What was put on that place, shown or not: a part that is still in the air is not on the gun yet.
function OnMat.reveal(self, slot: string, shown: boolean)
	if not self.gun then
		return
	end
	for _, piece in self.gun.pieces do
		if piece.slot == slot then
			piece.part.Parent = if shown then self.model else nil
		end
	end
end

-- One frame. Answers whether anything of it moved.
function OnMat.step(self, dt: number, reduced: boolean): boolean
	if not self.gun then
		return false
	end
	if self.busy then
		self.clock += dt
		local done = true
		for _, piece in self.gun.pieces do
			local share = math.clamp((self.clock - piece.begins) / LIFT, 0, 1)
			if reduced then
				share = 1
			end
			-- Off is heard as it lets go, on as it arrives.
			if not piece.told and (if self.open then share > 0 else share >= 1) then
				piece.told = true
				self.heard(if self.open then "off" else "on")
			end
			piece.at = if self.open then share else 1 - share
			done = done and share >= 1
		end
		self.busy = not done
		self.dirty = true
	end
	if self.raised ~= self.wantRaised then
		local by = if reduced then 1 else dt / 0.4
		self.raised = if self.wantRaised > self.raised
			then math.min(self.raised + by, 1)
			else math.max(self.raised - by, 0)
		self.dirty = true
	end
	if not self.dirty then
		return false
	end
	self:_write()
	return true
end

function OnMat.destroy(self)
	drop(self)
	if self.gun then
		-- Some of them may be out of the model, waiting to be shown.
		for _, piece in self.gun.pieces do
			piece.part:Destroy()
		end
	end
	if self.model then
		self.model:Destroy()
	end
	self.gun, self.model = nil, nil
end

return OnMat
