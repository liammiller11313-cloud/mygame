--!native
--[[
	world — the little of a 3D world a client's screens need: models that can be measured and moved, a character
	that stands, rays that meet boxes.

	There is no physics here. Nothing falls and nobody walks: a scene puts bodies where it wants them. The server
	engine (tests/rig/server) has the real thing. Parts are taken for their boxes, whatever their shape.
]]

return function(E)
	local T, A, S, I, Enum = E.T, E.A, E.S, E.I, E.Enum
	local CFrame, Vector3 = T.CFrame, T.Vector3

	--[[ Position and Orientation are the CFrame's other names, never kept beside it. ]]
	local function follow(self)
		I.notify(self, "Position")
		I.notify(self, "Orientation")
	end

	-- ── pivots ──────────────────────────────────────────────────────────────

	local gather = I.gather
	local function partsOf(model)
		local list, out = {}, {}
		gather(model, list)
		for _, each in list do
			if each._c.isa.BasePart then
				table.insert(out, each)
			end
		end
		return out
	end

	-- The box round some parts in the frame given.
	local function bounds(parts, frame)
		local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
		for _, each in parts do
			local at = frame:ToObjectSpace(each._p.CFrame)
			local s = each._p.Size / 2
			local r, u, l = at.RightVector, at.UpVector, at.LookVector
			local reach = Vector3.new(
				math.abs(r.X * s.X) + math.abs(u.X * s.Y) + math.abs(l.X * s.Z),
				math.abs(r.Y * s.X) + math.abs(u.Y * s.Y) + math.abs(l.Y * s.Z),
				math.abs(r.Z * s.X) + math.abs(u.Z * s.Y) + math.abs(l.Z * s.Z)
			)
			low, high = low:Min(at.Position - reach), high:Max(at.Position + reach)
		end
		return low, high
	end

	local function boxOf(model)
		local parts = partsOf(model)
		local main = model._p.PrimaryPart
		local frame = if main
			then main._p.CFrame.Rotation
			elseif model._b and model._b.pivot then model._b.pivot.Rotation
			else CFrame.identity
		if #parts == 0 then
			return if model._b and model._b.pivot then model._b.pivot else CFrame.identity, Vector3.zero
		end
		local low, high = bounds(parts, frame)
		return frame * CFrame.new((low + high) / 2), high - low
	end

	local function pivotOf(object)
		if object._c.isa.BasePart then
			return object._p.CFrame * object._p.PivotOffset
		elseif object._c.isa.Model then
			local main = object._p.PrimaryPart
			if main then
				return main._p.CFrame * main._p.PivotOffset
			end
			local own = object._b and object._b.pivot
			if own then
				return own
			end
			local at = boxOf(object)
			return at
		elseif object._c.name == "Camera" then
			return object._p.CFrame
		end
		return CFrame.identity
	end

	local function moveAll(object, by)
		-- `by` is what every part's frame is multiplied with from the left.
		for _, each in object._k do
			if each._c.isa.BasePart then
				I.put(each, "CFrame", T.straight(by * each._p.CFrame))
				follow(each)
			elseif each._c.isa.Model and each._b and each._b.pivot then
				each._b.pivot = by * each._b.pivot
			end
			moveAll(each, by)
		end
	end

	A.define("PVInstance", {
		GetPivot = pivotOf,
		PivotTo = function(self, to)
			local from = pivotOf(self)
			local by = to * from:Inverse()
			if self._c.isa.BasePart then
				I.put(self, "CFrame", T.straight(to * self._p.PivotOffset:Inverse()))
				follow(self)
			elseif self._c.name == "Camera" then
				I.put(self, "CFrame", to)
				return
			else
				self._b = self._b or {}
				self._b.pivot = to
			end
			moveAll(self, by)
		end,
	})

	A.define("Model", {
		GetBoundingBox = boxOf,
		GetExtentsSize = function(self)
			local _, size = boxOf(self)
			return size
		end,
		GetScale = function(self)
			return self._b and self._b.scale or 1
		end,
		ScaleTo = function(self, scale: number)
			if scale <= 0 then
				error("Scale must be greater than 0", 2)
			end
			self._b = self._b or {}
			local by = scale / (self._b.scale or 1)
			self._b.scale = scale
			local pivot = pivotOf(self)
			local list = {}
			gather(self, list)
			for _, each in list do
				if each._c.isa.BasePart then
					local at = pivot:ToObjectSpace(each._p.CFrame)
					I.put(each, "Size", each._p.Size * by)
					I.put(each, "CFrame", pivot * (CFrame.new(at.Position * by) * at.Rotation))
					follow(each)
				elseif each._c.isa.JointInstance then
					local c0, c1 = each._p.C0, each._p.C1
					I.put(each, "C0", CFrame.new(c0.Position * by) * c0.Rotation)
					I.put(each, "C1", CFrame.new(c1.Position * by) * c1.Rotation)
				elseif each._c.name == "Attachment" then
					local at = each._p.CFrame
					I.put(each, "CFrame", CFrame.new(at.Position * by) * at.Rotation)
				elseif each._c.name == "SpecialMesh" then
					I.put(each, "Scale", each._p.Scale * by)
				end
			end
		end,
		MoveTo = function(self, at)
			self:PivotTo(CFrame.new(at) * pivotOf(self).Rotation)
		end,
		TranslateBy = function(self, by)
			self:PivotTo(pivotOf(self) + by)
		end,
		SetPrimaryPartCFrame = function(self, to)
			self:PivotTo(to)
		end,
		GetPrimaryPartCFrame = pivotOf,
	})

	A.define("BasePart", {
		CFrame = {
			after = follow,
		},
		Position = {
			get = function(self)
				return self._p.CFrame.Position
			end,
			set = function(self, value)
				self.CFrame = CFrame.new(value) * self._p.CFrame.Rotation
			end,
		},
		Orientation = {
			get = function(self)
				local x, y, z = self._p.CFrame:ToOrientation()
				return Vector3.new(math.deg(x), math.deg(y), math.deg(z))
			end,
			set = function(self, value)
				self.CFrame = CFrame.new(self._p.CFrame.Position)
					* CFrame.fromOrientation(math.rad(value.X), math.rad(value.Y), math.rad(value.Z))
			end,
		},
		Rotation = {
			get = function(self)
				local x, y, z = self._p.CFrame:ToEulerAnglesXYZ()
				return Vector3.new(math.deg(x), math.deg(y), math.deg(z))
			end,
			set = function(self, value)
				self.CFrame = CFrame.new(self._p.CFrame.Position)
					* CFrame.Angles(math.rad(value.X), math.rad(value.Y), math.rad(value.Z))
			end,
		},
	})

	-- ── what a ray meets ────────────────────────────────────────────────────

	local solid: { [any]: true } = {} -- every part under Workspace
	table.insert(I.onEnterWorkspace, function(each)
		if each._c.isa.BasePart then
			solid[each] = true
		end
	end)
	table.insert(I.onLeaveWorkspace, function(each)
		solid[each] = nil
	end)

	local function wanted(part, params, listed: boolean?): boolean
		if part._p.CanQuery == false then
			return false
		end
		if not params then
			return true
		end
		if params.RespectCanCollide and not part._p.CanCollide then
			return false
		end
		local list = params.FilterDescendantsInstances or {}
		local inside = listed or false
		local at = part
		while at and not inside do
			inside = table.find(list, at) ~= nil
			at = at._p.Parent
		end
		return inside == (params.FilterType == Enum.RaycastFilterType.Include)
	end

	local FACES = { "RightVector", "UpVector", "LookVector" }
	--[[ The first box on a way, grown by `fat` for a thick ray. ]]
	local function cast(origin, way, params, fat)
		local best, bestAt, bestNormal = nil, 1, nil
		local long = vector.dot(way, way)
		local thick = vector.magnitude(fat)
		for part in solid do
			-- First whether the way comes near its ball at all: a round has hundreds of parts and tens of rays a frame.
			local props = part._p
			local to = props.CFrame.Position - origin
			local along_ = if long > 0 then math.clamp(vector.dot(to, way) / long, 0, bestAt) else 0
			if
				vector.magnitude(to - way * along_) <= vector.magnitude(props.Size) / 2 + thick
				and wanted(part, params)
			then
				local frame = part._p.CFrame
				local from = frame:PointToObjectSpace(origin)
				local along = frame:VectorToObjectSpace(way)
				local half = part._p.Size / 2 + fat
				local near, far, axis, sign = -math.huge, math.huge, 0, 0
				local miss = false
				for i, name in { "X", "Y", "Z" } do
					local p, d, h = (from :: any)[name], (along :: any)[name], (half :: any)[name]
					if math.abs(d) < 1e-9 then
						if math.abs(p) > h then
							miss = true
							break
						end
					else
						local a, b = (-h - p) / d, (h - p) / d
						if a > b then
							a, b = b, a
						end
						if a > near then
							near, axis, sign = a, i, if d > 0 then -1 else 1
						end
						far = math.min(far, b)
					end
				end
				-- A ray that starts inside a part does not meet it.
				if not miss and near <= far and near >= 0 and near < bestAt then
					best, bestAt = part, near
					local normal = (frame :: any)[FACES[axis]] * sign
					bestNormal = if axis == 3 then -normal else normal
				end
			end
		end
		if not best then
			return nil
		end
		return setmetatable({
			Instance = best,
			Position = origin + way * bestAt,
			Normal = bestNormal,
			Material = best._p.Material,
			Distance = way.Magnitude * bestAt,
		}, { __type = "RaycastResult" })
	end
	local function near(at, size, params)
		local out = {}
		local low, high = at - size / 2, at + size / 2
		for part in solid do
			if wanted(part, params) then
				local p, reach = part._p.CFrame.Position, part._p.Size.Magnitude / 2
				if
					p.X + reach > low.X
					and p.X - reach < high.X
					and p.Y + reach > low.Y
					and p.Y - reach < high.Y
					and p.Z + reach > low.Z
					and p.Z - reach < high.Z
				then
					table.insert(out, part)
				end
			end
		end
		return out
	end
	A.define("WorldRoot", {
		Raycast = function(_, origin, way, params)
			return cast(origin, way, params, Vector3.zero)
		end,
		Spherecast = function(_, origin, radius: number, way, params)
			return cast(origin, way, params, Vector3.one * radius)
		end,
		Blockcast = function(_, frame, size, way, params)
			return cast(frame.Position, way, params, size / 2)
		end,
		GetPartBoundsInBox = function(_, frame, size, params)
			return near(frame.Position, size, params)
		end,
		GetPartBoundsInRadius = function(_, at, radius: number, params)
			return near(at, Vector3.one * radius * 2, params)
		end,
		GetPartsInPart = function(_, part, params)
			return near(part._p.CFrame.Position, part._p.Size, params)
		end,
		BulkMoveTo = function(_, parts, frames)
			for i, part in parts do
				part.CFrame = frames[i]
			end
		end,
		IsCollisionGroupRegistered = function()
			return true
		end,
		RegisterCollisionGroup = function() end,
		CollisionGroupSetCollidable = function() end,
	})
	A.define("Workspace", {
		GetServerTimeNow = function()
			return S.epoch + S.now
		end,
		GetRealPhysicsFPS = function()
			return 60
		end,
	})
	A.define("BasePart", {
		GetMass = function(self)
			local s = self._p.Size
			return s.X * s.Y * s.Z * 0.7
		end,
		ApplyImpulse = function() end,
		ApplyAngularImpulse = function() end,
		GetTouchingParts = function()
			return {}
		end,
		GetConnectedParts = function(self)
			return { self }
		end,
		GetVelocityAtPosition = function(self)
			return self._p.AssemblyLinearVelocity
		end,
	})

	--[[ An Attachment's place in the world is worked out from what it hangs in. ]]
	local function attachedAt(self)
		local parent = self._p.Parent
		local own = self._p.CFrame
		if parent and parent._c.isa.BasePart then
			return parent._p.CFrame * own
		elseif parent and parent._c.name == "Attachment" then
			return attachedAt(parent) * own
		end
		return own
	end
	A.define("Attachment", {
		WorldCFrame = {
			get = attachedAt,
			set = function(self, value)
				self.CFrame = attachedAt(self) and (self._p.CFrame * attachedAt(self):Inverse() * value)
			end,
		},
		WorldPosition = {
			get = function(self)
				return attachedAt(self).Position
			end,
			set = function(self, value)
				local parent = self._p.Parent
				local base = if parent and parent._c.isa.BasePart then parent._p.CFrame else CFrame.identity
				self.CFrame = CFrame.new(base:PointToObjectSpace(value)) * self._p.CFrame.Rotation
			end,
		},
		Position = {
			get = function(self)
				return self._p.CFrame.Position
			end,
			set = function(self, value)
				self.CFrame = CFrame.new(value) * self._p.CFrame.Rotation
			end,
		},
	})

	-- (Nobody sees a particle here, but how many were asked for all at once can be counted.)
	E.emitted = 0
	A.define("ParticleEmitter", {
		Emit = function(_, count: number?)
			E.emitted += count or 16
		end,
		Clear = function() end,
	})
	A.define("Trail", {
		Clear = function() end,
	})
	A.define("Beam", {
		SetTextureOffset = function() end,
	})

	-- ── a body ──────────────────────────────────────────────────────────────

	A.define("Humanoid", {
		GetState = function(self)
			return self._b and self._b.state or Enum.HumanoidStateType.Running
		end,
		ChangeState = function(self, state)
			self._b = self._b or {}
			local before_ = self._b.state or Enum.HumanoidStateType.Running
			if state and state ~= before_ then
				self._b.state = state
				I.raise(self, "StateChanged", before_, state)
			end
		end,
		SetStateEnabled = function() end,
		GetStateEnabled = function()
			return true
		end,
		Move = function(self, way)
			I.put(self, "MoveDirection", way)
		end,
		MoveTo = function() end,
		TakeDamage = function(self, much: number)
			self.Health = math.max(self._p.Health - much, 0)
		end,
		GetAppliedDescription = function()
			return I.make("HumanoidDescription")
		end,
		ApplyDescription = function() end,
		ApplyDescriptionAsync = function() end,
		EquipTool = function() end,
		UnequipTools = function() end,
		GetAccessories = function()
			return {}
		end,
		Health = {
			after = function(self, value, old)
				I.raise(self, "HealthChanged", value)
				if value <= 0 and old > 0 then
					I.raise(self, "Died")
				end
			end,
		},
		RootPart = {
			get = function(self)
				local body = self._p.Parent
				return body and I.findChild(body, "HumanoidRootPart")
			end,
		},
	})
	-- A Tool does something only in a hand. What its own scripts make of it is theirs.
	A.define("Tool", {
		Activate = function(self)
			if self._p.Parent and I.findChild(self._p.Parent, "Humanoid") then
				I.raise(self, "Activated")
			end
		end,
		Deactivate = function(self)
			if self._p.Parent and I.findChild(self._p.Parent, "Humanoid") then
				I.raise(self, "Deactivated")
			end
		end,
	})
	-- name, size, middle, the part it hangs on
	local R15 = {
		{ "HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 0, 0) },
		{ "LowerTorso", Vector3.new(2, 0.4, 1), Vector3.new(0, -0.8, 0), "HumanoidRootPart", "Root" },
		{ "UpperTorso", Vector3.new(2, 1.6, 1), Vector3.new(0, 0.2, 0), "LowerTorso", "Waist" },
		{ "Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.6, 0), "UpperTorso", "Neck" },
		{ "LeftUpperArm", Vector3.new(1, 1.2, 1), Vector3.new(-1.5, 0.4, 0), "UpperTorso", "LeftShoulder" },
		{ "LeftLowerArm", Vector3.new(1, 1.1, 1), Vector3.new(-1.5, -0.3, 0), "LeftUpperArm", "LeftElbow" },
		{ "LeftHand", Vector3.new(1, 0.3, 1), Vector3.new(-1.5, -0.95, 0), "LeftLowerArm", "LeftWrist" },
		{ "RightUpperArm", Vector3.new(1, 1.2, 1), Vector3.new(1.5, 0.4, 0), "UpperTorso", "RightShoulder" },
		{ "RightLowerArm", Vector3.new(1, 1.1, 1), Vector3.new(1.5, -0.3, 0), "RightUpperArm", "RightElbow" },
		{ "RightHand", Vector3.new(1, 0.3, 1), Vector3.new(1.5, -0.95, 0), "RightLowerArm", "RightWrist" },
		{ "LeftUpperLeg", Vector3.new(1, 1.2, 1), Vector3.new(-0.5, -1.5, 0), "LowerTorso", "LeftHip" },
		{ "LeftLowerLeg", Vector3.new(1, 1.1, 1), Vector3.new(-0.5, -2.2, 0), "LeftUpperLeg", "LeftKnee" },
		{ "LeftFoot", Vector3.new(1, 0.3, 1), Vector3.new(-0.5, -2.85, 0), "LeftLowerLeg", "LeftAnkle" },
		{ "RightUpperLeg", Vector3.new(1, 1.2, 1), Vector3.new(0.5, -1.5, 0), "LowerTorso", "RightHip" },
		{ "RightLowerLeg", Vector3.new(1, 1.1, 1), Vector3.new(0.5, -2.2, 0), "RightUpperLeg", "RightKnee" },
		{ "RightFoot", Vector3.new(1, 0.3, 1), Vector3.new(0.5, -2.85, 0), "RightLowerLeg", "RightAnkle" },
	}
	--[[ A plain R15 body with its joints, a Humanoid with an Animator, and the sounds Roblox gives it. ]]
	function E.body(name: string, at)
		local model = I.make("Model", nil, name)
		local made = {}
		for _, row in R15 do
			local part = I.make("Part", nil, row[1])
			part.Size = row[2]
			part.CFrame = CFrame.new(at + row[3])
			made[row[1]] = part
			if row[1] == "HumanoidRootPart" then
				part.Transparency = 1
				for _, sound in { "Running", "Jumping", "Landing", "Climbing", "Died" } do
					I.make("Sound", part, sound)
				end
				I.make("Attachment", part, "RootRigAttachment")
			end
			I.setParent(part, model)
			if row[4] then
				local joint = I.make("Motor6D", nil, row[5])
				joint.Part0, joint.Part1 = made[row[4]], part
				joint.C0 = CFrame.new((made[row[4]].CFrame:ToObjectSpace(part.CFrame)).Position)
				I.setParent(joint, part)
			end
		end
		for _, side in { "Left", "Right" } do
			I.make("Attachment", made[side .. "Hand"], side .. "GripAttachment")
		end
		model.PrimaryPart = made.HumanoidRootPart
		local humanoid = I.make("Humanoid", nil, "Humanoid")
		I.make("Animator", humanoid, "Animator")
		humanoid.RigType = Enum.HumanoidRigType.R15
		humanoid.HipHeight = 2
		I.setParent(humanoid, model)
		return model
	end
	-- Puts a player's body into the world, as a spawn does.
	function E.spawn(player, at)
		local body = E.body(player._p.Name, at or Vector3.new(0, 3, 0))
		I.put(player, "Character", body)
		I.setParent(body, E.workspace)
		I.raise(player, "CharacterAdded", body)
		I.raise(player, "CharacterAppearanceLoaded", body)
		return body
	end
end
