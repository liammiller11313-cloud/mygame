--!native
--[[
	world — the parts of Workspace as turned boxes: where they are, what holds together, and every question the
	game asks about space (Raycast, Blockcast, Spherecast, GetPartBoundsInBox ...).

	Bodies. Every BasePart under Workspace has a record in `part._b`: its place as three axes and a point, half its
	size, whether it is hit and by which collision group. Parts that stand still lie in a grid of squares on the
	ground; what moves (characters, thrown things) is in a short list, each with a sphere round it, so that a horde
	of sixty costs no work on the grid.

	Assemblies. Welds, Motor6Ds and WeldConstraints hold parts together. Only the root of an assembly has a place of
	its own; that of every other part is worked out when somebody asks, and kept until the root has moved. That is
	what makes a walking body with fifteen limbs cost as much as one part.
]]

return function(core: any)
	local T, A, S, I = core.T, core.A, core.S, core.I
	local W = {}

	local create, dot, magnitude = vector.create, vector.dot, vector.magnitude
	local vmin, vmax, vabs = vector.min, vector.max, vector.abs
	local min, max, floor, huge = math.min, math.max, math.floor, math.huge
	local makeCFrame = T.makeCFrame
	local IDENTITY = T.CFrame.identity
	local ONE = create(1, 1, 1)

	W.casts = 0 -- how many rays, casts and overlaps were asked for
	W.workspace = nil :: any

	-- ── collision groups ────────────────────────────────────────────────────

	local groups: { [string]: { [string]: boolean } } = {}
	W.groups = groups
	local function groupRow(name: string): { [string]: boolean }
		local row = groups[name]
		if not row then
			row = groups.Default
		end
		return row
	end
	local groupMembers = {
		RegisterCollisionGroup = function(_, name: string)
			if groups[name] then
				error(
					string.format("Could not register collision group %s: it is already registered", name),
					2
				)
			end
			groups[name] = {}
		end,
		UnregisterCollisionGroup = function(_, name: string)
			groups[name] = nil
		end,
		IsCollisionGroupRegistered = function(_, name: string)
			return groups[name] ~= nil
		end,
		RenameCollisionGroup = function(_, from: string, to: string)
			groups[to], groups[from] = groups[from], nil
		end,
		CollisionGroupSetCollidable = function(_, a: string, b: string, yes: boolean)
			if not groups[a] or not groups[b] then
				error("Both collision groups must be valid", 2)
			end
			-- Kept only where they pass through each other.
			groups[a][b] = if yes then nil else true
			groups[b][a] = if yes then nil else true
		end,
		CollisionGroupsAreCollidable = function(_, a: string, b: string)
			return not groupRow(a)[b]
		end,
		GetMaxCollisionGroups = function()
			return 32
		end,
		GetRegisteredCollisionGroups = function()
			local list = {}
			for name in groups do
				table.insert(list, { name = name, mask = 0 })
			end
			return list
		end,
	}
	local onService = {}
	for name, f in groupMembers do
		if table.find(A.raw.classes.PhysicsService.m, name) then
			onService[name] = f
		end
	end
	A.define("PhysicsService", onService)
	local onWorld = {}
	for name, f in groupMembers do
		if table.find(A.raw.classes.WorldRoot.m, name) then
			onWorld[name] = f
		end
	end
	A.define("WorldRoot", onWorld)

	-- ── bodies ──────────────────────────────────────────────────────────────

	local CELL = 16
	local grid: { [number]: { any } } = {}
	local wide: { any } = {} -- parts that cover too many squares: the ground
	local moving: { any } = {} -- assemblies that move
	W.moving = moving
	local bodies: { [any]: boolean } = {}
	W.bodies = bodies
	local stampNow = 0

	local function shapeOf(part: any): number
		local class = part._c.name
		if class == "Part" then
			local shape = part.Shape.Name
			return if shape == "Ball"
				then 1
				elseif shape == "Cylinder" then 2
				elseif shape == "Wedge" then 3
				else 0
		elseif class == "WedgePart" then
			return 3
		end
		return 0
	end

	local function setAxes(b: any, cf: any)
		b.cf = cf
		b.p, b.r, b.u, b.k = cf.Position, cf.RightVector, cf.UpVector, cf.LookVector
	end

	--[[ Takes the size and the switches of a part over into its record. ]]
	local function takeOver(b: any)
		local part = b.part
		local half: vector = part.Size * 0.5
		b.half = half
		b.reach = magnitude(half)
		b.shape = shapeOf(part)
		b.group = part.CollisionGroup
		b.collide = part.CanCollide
		-- CanQuery counts only while CanCollide is off.
		b.query = part.CanCollide or part.CanQuery
	end

	local function gridOut(b: any)
		local cells = b.cells
		if cells then
			for _, key in cells do
				local list = grid[key]
				local at = table.find(list, b)
				if at then
					list[at] = list[#list]
					list[#list] = nil
				end
			end
			b.cells = false
		elseif b.wide then
			local at = table.find(wide, b)
			if at then
				table.remove(wide, at)
			end
			b.wide = false
		end
	end
	local function gridIn(b: any)
		local h: vector, p: vector = b.half, b.p
		local ex: vector = vabs(b.r) * h.X + vabs(b.u) * h.Y + vabs(b.k) * h.Z
		b.low, b.high = p - ex, p + ex -- the upright box round it: what does not touch that is not looked at closer
		local x0, x1 = floor((p.X - ex.X) / CELL), floor((p.X + ex.X) / CELL)
		local z0, z1 = floor((p.Z - ex.Z) / CELL), floor((p.Z + ex.Z) / CELL)
		if not (x1 - x0 < 1000 and z1 - z0 < 1000) or (x1 - x0 + 1) * (z1 - z0 + 1) > 100 then
			b.wide = true
			table.insert(wide, b)
			return
		end
		local cells = b.cells
		-- Where it is already is left as it is: a door that turns stays in its square.
		if cells and b.x0 == x0 and b.x1 == x1 and b.z0 == z0 and b.z1 == z1 then
			return
		end
		if cells then
			gridOut(b)
		end
		cells = {}
		b.x0, b.x1, b.z0, b.z1 = x0, x1, z0, z1
		for x = x0, x1 do
			for z = z0, z1 do
				local key = x * 65536 + z
				local list = grid[key]
				if not list then
					list = {}
					grid[key] = list
				end
				table.insert(list, b)
				table.insert(cells, key)
			end
		end
		b.cells = cells
	end
	local function gridAgain(b: any)
		if b.wide then
			gridOut(b)
		end
		gridIn(b)
	end

	-- ── assemblies ──────────────────────────────────────────────────────────

	local dirty: { [any]: boolean } = {} -- bodies whose joints have changed
	local anyDirty = false
	-- Assemblies that lie in the grid and have been given another pose since the last look at it.
	local posing: { [any]: boolean } = {}
	local function markDirty(b: any)
		if b then
			dirty[b] = true
			anyDirty = true
		end
	end
	W.markDirty = markDirty

	local RIGID = {
		Weld = true,
		Motor6D = true,
		Motor = true,
		ManualWeld = true,
		Snap = true,
		WeldConstraint = true,
		RigidConstraint = true,
		VelocityMotor = false,
	}
	W.RIGID = RIGID

	local function jointParts(joint: any): (any, any)
		if joint._c.name == "RigidConstraint" then
			local a, b = joint._p.Attachment0, joint._p.Attachment1
			return a and a._p.Parent, b and b._p.Parent
		end
		return rawget(joint._p, "Part0"), rawget(joint._p, "Part1")
	end

	--[[ Where Part1 is as Part0 sees it. ]]
	local function jointOffset(joint: any): any
		local class = joint._c.name
		if class == "WeldConstraint" then
			return joint._b and joint._b.offset or IDENTITY
		elseif class == "RigidConstraint" then
			return joint.Attachment0.CFrame * joint.Attachment1.CFrame:Inverse()
		end
		local c0 = joint.C0
		if class == "Motor6D" then
			local transform = joint.Transform
			if transform ~= IDENTITY then
				c0 = c0 * transform
			end
		end
		return c0 * T.inverseCFrame(joint.C1)
	end

	local function register(joint: any, on: boolean)
		local x = joint._b
		if x then
			for _, b in { x.b0, x.b1 } do
				local at = b.joints and table.find(b.joints, joint)
				if at then
					table.remove(b.joints, at)
				end
				markDirty(b)
			end
			joint._b = false
		end
		if not on or not joint._w or joint._p.Enabled == false then
			return
		end
		local p0, p1 = jointParts(joint)
		local b0, b1 = p0 and p0._b, p1 and p1._b
		if not b0 or not b1 or b0 == b1 then
			return
		end
		joint._b = { b0 = b0, b1 = b1 }
		b0.joints = b0.joints or {}
		b1.joints = b1.joints or {}
		table.insert(b0.joints, joint)
		table.insert(b1.joints, joint)
		if joint._c.name == "WeldConstraint" then
			-- It keeps what it finds.
			joint._b.offset = W.cframeOf(b0):ToObjectSpace(W.cframeOf(b1))
		end
		markDirty(b0)
		markDirty(b1)
	end
	W.registerJoint = register

	local function rank(b: any): number
		local part = b.part
		return (if part.Anchored then 1e12 else 0)
			+ part.RootPriority * 1e9
			+ (if part._p.Name == "HumanoidRootPart" then 1e8 else 0)
			+ (if part.Massless then 0 else b.half.X * b.half.Y * b.half.Z)
	end

	--[[ Works out again where every part of an assembly is as its root sees it: a pose has changed. ]]
	local function poseAgain(a: any)
		a.posed = false
		a.version += 1
		for _, step in a.chain do
			local b = step.b
			local offset = jointOffset(step.joint)
			if not step.forward then
				offset = T.inverseCFrame(offset)
			end
			b.offset = if step.from.offset then step.from.offset * offset else offset
		end
	end

	local function rootCFrame(a: any)
		return a.root.cf
	end

	--[[ The place of a part right now. ]]
	local function cframeOf(b: any): any
		local a = b.asm
		if not a or a.root == b then
			return b.cf
		end
		if a.posed then
			poseAgain(a)
		end
		if b.version ~= a.version then
			b.version = a.version
			setAxes(b, rootCFrame(a) * b.offset)
		end
		return b.cf
	end
	W.cframeOf = cframeOf

	local function leaveMoving(a: any)
		if a.moving then
			a.moving = false
			local at = table.find(moving, a)
			if at then
				moving[at] = moving[#moving]
				moving[#moving] = nil
			end
		end
	end
	local function enterMoving(a: any)
		if not a.moving then
			a.moving = true
			a.rest = 0
			for _, b in a.parts do
				gridOut(b)
			end
			table.insert(moving, a)
		end
	end
	--[[ An assembly that lies still lies in the grid like a wall. ]]
	local function settle(a: any)
		leaveMoving(a)
		for _, b in a.parts do
			cframeOf(b)
			gridAgain(b)
		end
	end
	W.settle = settle
	function W.wake(a: any)
		if a and not a.anchored and not a.moving then
			enterMoving(a)
		end
	end

	--[[ Puts the place of a root down, for the game to read. ]]
	local function putRoot(b: any, cf: any)
		setAxes(b, cf)
		local props = b.part._p
		rawset(props, "CFrame", cf)
		rawset(props, "Position", cf.Position)
	end

	local function take(b: any, a: any)
		local old = b.asm
		if old and old ~= a then
			if old.moving then
				leaveMoving(old)
			end
			old.gone = true
		end
		b.asm = a
	end

	--[[ Builds the assembly that a part belongs to from its joints. ]]
	local function build(first: any)
		local parts, seen = { first }, { [first] = true }
		local best, bestRank = first, rank(first)
		local i = 1
		while i <= #parts do
			local b = parts[i]
			i += 1
			for _, joint in b.joints or {} do
				local x = joint._b
				local other = if x.b0 == b then x.b1 else x.b0
				if not seen[other] then
					-- Two anchored parts are never one body: each stays where it was put.
					if other.part.Anchored and (b.part.Anchored or best.part.Anchored) then
						continue
					end
					if b.part.Anchored and other.part.Anchored then
						continue
					end
					seen[other] = true
					table.insert(parts, other)
					local r = rank(other)
					if r > bestRank then
						best, bestRank = other, r
					end
				end
			end
		end
		-- The places as they are now, before anything is changed.
		for _, b in parts do
			cframeOf(b)
		end
		local velocity, spin, character = create(0, 0, 0), create(0, 0, 0), nil
		local massBest = -1
		for _, b in parts do
			local old = b.asm
			if old then
				if old.root == b or b.half.X * b.half.Y * b.half.Z > massBest then
					massBest = b.half.X * b.half.Y * b.half.Z
					velocity, spin = old.velocity, old.spin
				end
				if old.character and old.root == best then
					character = old.character
				end
			end
		end
		local a = {
			root = best,
			parts = parts,
			chain = {},
			version = 1,
			posed = false,
			moving = false,
			anchored = best.part.Anchored,
			velocity = velocity,
			spin = spin,
			character = character,
			rest = 0,
			radius = 0,
			gone = false,
			owner = false,
		}
		for _, b in parts do
			local old = b.asm
			if old and old.owner then
				a.owner = old.owner
			end
			take(b, a)
			b.version = 0
			b.offset = nil
		end
		-- Outwards from the root, each part by the joint that reached it first.
		local order, reached = { best }, { [best] = true }
		i = 1
		while i <= #order do
			local b = order[i]
			i += 1
			for _, joint in b.joints or {} do
				local x = joint._b
				local other = if x.b0 == b then x.b1 else x.b0
				if seen[other] and not reached[other] then
					reached[other] = true
					table.insert(order, other)
					table.insert(a.chain, { b = other, from = b, joint = joint, forward = x.b0 == b })
				end
			end
		end
		best.version = 1
		putRoot(best, best.cf)
		for _, b in parts do
			if b ~= best then
				-- Its own numbers go: they are asked for from now on.
				rawset(b.part._p, "CFrame", nil)
				rawset(b.part._p, "Position", nil)
			end
		end
		poseAgain(a)
		local radius = best.reach
		for _, step in a.chain do
			radius = max(radius, magnitude(step.b.offset.Position) + step.b.reach)
		end
		a.radius = radius + 1.5 -- a pose reaches further than the body at rest
		if a.anchored then
			settle(a)
		else
			enterMoving(a)
		end
		return a
	end

	local function flush()
		if not anyDirty then
			return
		end
		anyDirty = false
		-- A body that is held still and moves its arms: where they are now is where a ray has to look for them.
		if next(posing) then
			local still = posing
			posing = {}
			for a in still do
				if not a.moving and a.posed and bodies[a.root] and a.root.asm == a then
					for _, b in a.parts do
						cframeOf(b)
						gridAgain(b)
					end
				end
			end
		end
		local list = dirty
		dirty = {}
		for b in list do
			if bodies[b] and list[b] then
				if not b.joints or #b.joints == 0 then
					list[b] = false
					if b.part.Anchored then
						cframeOf(b)
						local a = b.asm
						if a then
							take(b, nil)
							leaveMoving(a)
						end
						b.asm = nil
						putRoot(b, b.cf)
						gridAgain(b)
					else
						build(b)
					end
				else
					for _, other in build(b).parts do
						list[other] = false
					end
				end
			end
		end
	end
	W.flush = flush

	--[[ The assembly of a part, made if it has none. An anchored part by itself has none and gets none. ]]
	function W.assemblyOf(part: any): any
		flush()
		local b = part._b
		return b and b.asm
	end

	-- ── placing parts ───────────────────────────────────────────────────────

	local function placeAssembly(a: any, cf: any)
		putRoot(a.root, T.straight(cf))
		a.version += 1
		if not a.moving then
			if a.anchored then
				for _, b in a.parts do
					cframeOf(b)
					gridAgain(b)
				end
			else
				enterMoving(a)
			end
		end
		a.rest = 0
	end
	W.placeAssembly = placeAssembly

	--[[ What `part.CFrame = cf` does. ]]
	local function setCFrame(part: any, cf: any)
		cf = T.straight(cf)
		local b = part._b
		if not b then
			local props = part._p
			rawset(props, "CFrame", cf)
			rawset(props, "Position", cf.Position)
		else
			if dirty[b] then
				flush()
			end
			local a = b.asm
			if not a then
				putRoot(b, cf)
				gridAgain(b)
			elseif a.root == b then
				placeAssembly(a, cf)
			else
				if a.posed then
					poseAgain(a)
				end
				placeAssembly(a, cf * T.inverseCFrame(b.offset))
			end
		end
		I.notify(part, "CFrame")
		I.notify(part, "Position")
	end
	W.setCFrame = setCFrame
	local function getCFrame(part: any): any
		local b = part._b
		if b then
			return cframeOf(b)
		end
		return IDENTITY
	end

	local function resized(part: any)
		local b = part._b
		if b then
			takeOver(b)
			if b.asm then
				b.asm.radius =
					max(b.asm.radius, b.reach + (if b.offset then magnitude(b.offset.Position) else 0) + 1.5)
			end
			if not (b.asm and b.asm.moving) then
				gridAgain(b)
			end
		end
	end
	local function switched(part: any)
		if part._b then
			takeOver(part._b)
		end
	end

	local function volumeMass(part: any): number
		local size = part.Size
		local custom = part.CustomPhysicalProperties
		local density = if custom then custom.Density else (T.density[part.Material.Name] or 0.7)
		return max(size.X * size.Y * size.Z * density, 0.001)
	end
	local function assemblyMass(part: any): number
		local a = W.assemblyOf(part)
		if not a then
			return volumeMass(part)
		end
		if a.anchored then
			return huge
		end
		local mass = 0
		for _, b in a.parts do
			if b == a.root or not b.part.Massless then
				mass += volumeMass(b.part)
			end
		end
		return mass
	end
	W.assemblyMass = assemblyMass

	local ZERO = create(0, 0, 0)
	A.define("BasePart", {
		CFrame = { get = getCFrame, set = setCFrame },
		Position = {
			get = function(part)
				return getCFrame(part).Position
			end,
			set = function(part, value)
				local cf = part.CFrame
				setCFrame(part, makeCFrame(value, cf.RightVector, cf.UpVector, cf.LookVector))
			end,
		},
		Orientation = {
			get = function(part)
				local x, y, z = part.CFrame:ToOrientation()
				return create(math.deg(x), math.deg(y), math.deg(z))
			end,
			set = function(part, value)
				setCFrame(
					part,
					T.CFrame.fromOrientation(math.rad(value.X), math.rad(value.Y), math.rad(value.Z))
						+ part.Position
				)
			end,
		},
		Rotation = {
			get = function(part)
				local x, y, z = part.CFrame:ToEulerAnglesXYZ()
				return create(math.deg(x), math.deg(y), math.deg(z))
			end,
			set = function(part, value)
				setCFrame(
					part,
					T.CFrame.Angles(math.rad(value.X), math.rad(value.Y), math.rad(value.Z)) + part.Position
				)
			end,
		},
		Size = {
			after = resized,
		},
		CanCollide = { after = switched },
		CanQuery = { after = switched },
		CollisionGroup = { after = switched },
		Anchored = {
			after = function(part)
				if part._b then
					markDirty(part._b)
				end
			end,
		},
		Massless = {
			after = function(part)
				markDirty(part._b)
			end,
		},
		RootPriority = {
			after = function(part)
				markDirty(part._b)
			end,
		},
		BrickColor = {
			get = function(part)
				return T.BrickColor.new(part.Color)
			end,
			set = function(part, value)
				part.Color = value.Color
			end,
		},
		Mass = { get = volumeMass },
		AssemblyMass = { get = assemblyMass },
		AssemblyRootPart = {
			get = function(part)
				if not part._b then
					return nil
				end
				local a = W.assemblyOf(part)
				return if a then a.root.part else part
			end,
		},
		AssemblyCenterOfMass = {
			get = function(part)
				local a = W.assemblyOf(part)
				if not a then
					return part.Position
				end
				local sum, mass = ZERO, 0
				for _, b in a.parts do
					if b == a.root or not b.part.Massless then
						local m = volumeMass(b.part)
						sum += cframeOf(b).Position * m
						mass += m
					end
				end
				return sum / mass
			end,
		},
		AssemblyLinearVelocity = {
			get = function(part)
				local a = W.assemblyOf(part)
				return if a then a.velocity else (part._x and part._x.velocity or ZERO)
			end,
			set = function(part, value)
				local a = W.assemblyOf(part)
				if a then
					a.velocity = value
					if not a.anchored and magnitude(value) > 0 then
						W.wake(a)
						a.rest = 0
					end
				else
					I.rare(part).velocity = value
				end
			end,
		},
		AssemblyAngularVelocity = {
			get = function(part)
				local a = W.assemblyOf(part)
				return if a then a.spin else ZERO
			end,
			set = function(part, value)
				local a = W.assemblyOf(part)
				if a then
					a.spin = value
				end
			end,
		},
		GetMass = volumeMass,
		ApplyImpulse = function(part, impulse)
			local a = W.assemblyOf(part)
			-- Something anchored weighs without end, and a push reckoned from that is no number. It moves nothing.
			if a and not a.anchored then
				I.sayNoNumber(impulse, "BasePart:ApplyImpulse")
				a.velocity += impulse / assemblyMass(part)
				W.wake(a)
				a.rest = 0
			end
		end,
		ApplyImpulseAtPosition = function(part, impulse)
			part:ApplyImpulse(impulse)
		end,
		ApplyAngularImpulse = function() end,
		GetVelocityAtPosition = function(part, position)
			local a = W.assemblyOf(part)
			return if a then a.velocity + vector.cross(a.spin, position - part.AssemblyCenterOfMass) else ZERO
		end,
		IsGrounded = function(part)
			local a = W.assemblyOf(part)
			return a == nil or a.anchored
		end,
		GetRootPart = function(part)
			return part.AssemblyRootPart
		end,
		GetConnectedParts = function(part, all: boolean?)
			local list = {}
			local a = W.assemblyOf(part)
			if not a then
				return { part }
			end
			if all then
				for _, b in a.parts do
					table.insert(list, b.part)
				end
			else
				for _, joint in part._b.joints or {} do
					local x = joint._b
					table.insert(list, if x.b0 == part._b then x.b1.part else x.b0.part)
				end
			end
			return list
		end,
		GetJoints = function(part)
			flush()
			return if part._b and part._b.joints then table.clone(part._b.joints) else {}
		end,
		BreakJoints = function(part)
			for _, joint in part:GetJoints() do
				joint:Destroy()
			end
		end,
		CanCollideWith = function(part, other)
			return part.CanCollide
				and other.CanCollide
				and not groupRow(part.CollisionGroup)[other.CollisionGroup]
		end,
		CanSetNetworkOwnership = function(part)
			if not part._w then
				return false, "The part is not a descendant of Workspace"
			end
			local a = W.assemblyOf(part)
			if a == nil or a.anchored then
				return false,
					"Network Ownership API cannot be called on Anchored parts or parts welded to Anchored parts."
			end
			return true
		end,
		SetNetworkOwner = function(part, player)
			local can, why = part:CanSetNetworkOwnership()
			if not can then
				error(why, 2)
			end
			W.assemblyOf(part).owner = player or "server"
		end,
		SetNetworkOwnershipAuto = function(part)
			local can, why = part:CanSetNetworkOwnership()
			if not can then
				error(why, 2)
			end
			W.assemblyOf(part).owner = false
		end,
		GetNetworkOwner = function(part)
			local can, why = part:CanSetNetworkOwnership()
			if not can then
				error(why, 2)
			end
			local a = W.assemblyOf(part)
			if a.owner == "server" then
				return nil
			end
			return a.owner or (a.character and a.character.player) or nil
		end,
		GetNetworkOwnershipAuto = function(part)
			local a = W.assemblyOf(part)
			return a ~= nil and a.owner == false
		end,
		GetTouchingParts = function(part)
			if not part._b then
				return {}
			end
			return W.overlapBox(cframeOf(part._b), part.Size, nil, part)
		end,
		GetClosestPointOnSurface = function(part, position)
			local at = part.CFrame:PointToObjectSpace(position)
			local half = part.Size / 2
			return part.CFrame:PointToWorldSpace(vmax(-half, vmin(half, at)))
		end,
	})

	-- joints whose numbers change
	local function jointChanged(joint: any)
		if joint._w then
			register(joint, true)
		end
	end
	local function posed(joint: any)
		local x = joint._b
		if x then
			local a = x.b0.asm
			if a then
				a.posed = true
				if not a.moving then
					markDirty(x.b0)
				end
			end
		end
	end
	A.define("JointInstance", {
		Part0 = { after = jointChanged },
		Part1 = { after = jointChanged },
		Enabled = { after = jointChanged },
		C0 = { after = posed },
		C1 = { after = posed },
	})
	A.define("Motor6D", {
		Transform = {
			-- Written for every joint of every body in every frame: no signal, nothing but the number.
			set = function(joint, value)
				rawset(joint._p, "Transform", value)
				local x = joint._b
				local a = x and x.b0.asm
				if a then
					a.posed = true
					if not a.moving then
						posing[a] = true
						anyDirty = true
					end
				end
			end,
		},
	})
	A.define("WeldConstraint", {
		Part0 = { after = jointChanged },
		Part1 = { after = jointChanged },
		Enabled = { after = jointChanged },
		Active = {
			get = function(joint)
				return joint._b ~= false
			end,
		},
	})
	for _, name in { "Motor6D", "Weld", "WeldConstraint" } do
		A.class(name).copied = function(_, copy)
			copy._b = false
		end
	end

	-- ── coming and going ────────────────────────────────────────────────────

	table.insert(I.onEnterWorkspace, function(self: any)
		local isa = self._c.isa
		if isa.Terrain then
			return -- a part by class, and nowhere: there is no ground of that kind here
		elseif isa.BasePart then
			local cf = rawget(self._p, "CFrame") or IDENTITY
			local b: any = {
				part = self,
				stamp = 0,
				cells = false,
				wide = false,
				joints = false,
				asm = nil,
				version = 0,
				offset = nil,
			}
			self._b = b
			setAxes(b, cf)
			rawset(self._p, "CFrame", cf)
			rawset(self._p, "Position", cf.Position)
			takeOver(b)
			bodies[b] = true
			if self.Anchored then
				gridIn(b)
			else
				markDirty(b)
			end
			-- A joint that came first is waiting for its part.
			local waiting = self._x and self._x.jointsWaiting
			if waiting then
				self._x.jointsWaiting = nil
				for _, joint in waiting do
					if joint._w and not joint._b then
						register(joint, true)
					end
				end
			end
		elseif isa.JointInstance or isa.WeldConstraint or isa.RigidConstraint then
			register(self, true)
			if not self._b then
				local p0, p1 = jointParts(self)
				for _, part in { p0 or false, p1 or false } do
					if part and not part._b then
						local x = I.rare(part)
						x.jointsWaiting = x.jointsWaiting or {}
						table.insert(x.jointsWaiting, self)
					end
				end
			end
		end
	end)
	table.insert(I.onLeaveWorkspace, function(self: any)
		local isa = self._c.isa
		if isa.BasePart then
			local b = self._b
			if b then
				local cf = cframeOf(b)
				for _, joint in table.clone(b.joints or {}) do
					local x = joint._b
					register(joint, false)
					-- Out there it holds on as soon as both are back.
					for _, part in { x.b0.part, x.b1.part } do
						local rare = I.rare(part)
						rare.jointsWaiting = rare.jointsWaiting or {}
						table.insert(rare.jointsWaiting, joint)
					end
				end
				local a = b.asm
				if a then
					if #a.parts == 1 then
						leaveMoving(a)
						a.gone = true
					else
						for _, other in a.parts do
							if other ~= b then
								cframeOf(other)
								markDirty(other)
							end
						end
						leaveMoving(a)
						a.gone = true
					end
				end
				gridOut(b)
				bodies[b] = nil
				dirty[b] = nil
				self._b = false
				rawset(self._p, "CFrame", cf)
				rawset(self._p, "Position", cf.Position)
			end
		elseif isa.JointInstance or isa.WeldConstraint or isa.RigidConstraint then
			register(self, false)
		end
	end)

	-- ── who counts ──────────────────────────────────────────────────────────

	--[[ The set of a RaycastParams' list, made once for every list that is put into one. ]]
	local function filterSet(params: any): { [any]: boolean }?
		local set = rawget(params, "_set")
		if set then
			return set
		end
		local list = rawget(params, "_list")
		if not list or #list == 0 then
			return nil
		end
		set = {}
		for _, instance in list do
			set[instance] = true
		end
		rawset(params, "_set", set)
		return set
	end

	local function under(part: any, set: { [any]: boolean }): boolean
		local at = part
		while at do
			if set[at] then
				return true
			end
			at = rawget(at._p, "Parent")
		end
		return false
	end

	local EXCLUDE = A.enums.RaycastFilterType.Exclude
	local current = {
		set = nil :: { [any]: boolean }?,
		include = false,
		row = nil :: any,
		collideOnly = false,
		root = nil :: any,
	}
	local function useParams(params: any, root: any)
		if params then
			current.set = filterSet(params)
			current.include = params.FilterType ~= EXCLUDE
			current.row = groupRow(params.CollisionGroup)
			current.collideOnly = params.RespectCanCollide
		else
			current.set, current.include, current.row, current.collideOnly =
				nil, false, groupRow("Default"), false
		end
		current.root = root
	end
	local function counts(b: any): boolean
		if not b.query or (current.collideOnly and not b.collide) or current.row[b.group] then
			return false
		end
		local set = current.set
		if set then
			return under(b.part, set) == current.include
		elseif current.include then
			return false
		end
		return true
	end

	-- ── rays ────────────────────────────────────────────────────────────────

	--[[ How far along `d` (0 to 1) a ray from `o` meets a body blown up by `fat`; 2 when it does not. What it
	     starts in it does not see, as in Roblox. ]]
	local function meet(b: any, o: vector, d: vector, fat: vector?): number
		local r: vector, u: vector, k: vector = b.r, b.u, b.k
		local rel: vector = o - b.p
		local lo = create(dot(rel, r), dot(rel, u), dot(rel, k))
		local ld = create(dot(d, r), dot(d, u), dot(d, k))
		local half: vector = b.half
		local shape = b.shape
		if fat then
			-- The thick thing's own half size as this part sees it.
			half += fat
		elseif shape == 1 then
			local radius = min(half.X, half.Y, half.Z)
			local aa = dot(ld, ld)
			local bb = dot(lo, ld)
			local cc = dot(lo, lo) - radius * radius
			local disc = bb * bb - aa * cc
			if cc < 0 or disc < 0 or aa == 0 then
				return 2
			end
			local t = (-bb - math.sqrt(disc)) / aa
			return if t >= 0 and t <= 1 then t else 2
		end
		if ld.X == 0 or ld.Y == 0 or ld.Z == 0 then
			ld += create(
				if ld.X == 0 then 1e-9 else 0,
				if ld.Y == 0 then 1e-9 else 0,
				if ld.Z == 0 then 1e-9 else 0
			)
		end
		local a: vector, c: vector = (-half - lo) / ld, (half - lo) / ld
		local low: vector, high: vector = vmin(a, c), vmax(a, c)
		local near = max(low.X, low.Y, low.Z)
		local far = min(high.X, high.Y, high.Z)
		if shape == 3 and not fat then
			-- A wedge is a box with everything above the slope taken away; `k` looks forward, where it is low.
			local ny, nz = half.Z, half.Y
			local over = lo.Y * ny + lo.Z * nz
			local goes = ld.Y * ny + ld.Z * nz
			if over > 0 then
				if goes >= 0 then
					return 2
				end
				near = max(near, -over / goes)
			elseif goes > 0 then
				far = min(far, -over / goes)
			end
			if near < 0 and over <= 0 and near <= far then
				return 2
			end
		end
		if near > far or near < 0 or near > 1 then
			return 2
		end
		return near
	end

	local function normalAt(b: any, o: vector, d: vector, t: number, fat: vector?): vector
		local at: vector = o + d * t - b.p
		local r: vector, u: vector, k: vector = b.r, b.u, b.k
		local x, y, z = dot(at, r), dot(at, u), dot(at, k)
		local half: vector = b.half
		if fat then
			half += fat
		elseif b.shape == 1 then
			return at / magnitude(at)
		elseif b.shape == 3 and math.abs(y * half.Z + z * half.Y) < 0.01 * half.Y * half.Z + 1e-3 then
			local slope: vector = u * half.Z + k * half.Y
			if dot(slope, d) < 0 then
				return slope / magnitude(slope)
			end
		elseif b.shape == 2 and math.abs(math.abs(x) - half.X) > 1e-2 then
			local side: vector = u * y + k * z
			local length = magnitude(side)
			if length > 0 then
				return side / length
			end
		end
		local dx, dy, dz = half.X - math.abs(x), half.Y - math.abs(y), half.Z - math.abs(z)
		if dx <= dy and dx <= dz then
			return if x > 0 then r else -r
		elseif dy <= dz then
			return if y > 0 then u else -u
		end
		return if z > 0 then k else -k
	end

	--[[ The first body on the way from `o` along `d`, for what useParams said. `thick` gives a part's blow-up.
	     Returns the body and how far, or nil. ]]
	local function sweep(
		o: vector,
		d: vector,
		thick: ((any) -> vector)?,
		reach: number,
		noMoving: boolean?
	): (any, number)
		stampNow += 1
		local stamp = stampNow
		local best, bestT = nil, 1.0000001
		local collideOnly = current.collideOnly
		local e: vector = o + d
		local low: vector, high: vector = vmin(o, e), vmax(o, e)
		for _, b in wide do
			local t = meet(b, o, d, thick and thick(b))
			if t < bestT and counts(b) then
				best, bestT = b, t
			end
		end

		if thick then
			-- Every square under the way, with the thing's own size round it.
			local round = ONE * reach
			low, high = low - round, high + round
			local x0, x1 = floor((min(o.X, e.X) - reach) / CELL), floor((max(o.X, e.X) + reach) / CELL)
			local z0, z1 = floor((min(o.Z, e.Z) - reach) / CELL), floor((max(o.Z, e.Z) + reach) / CELL)
			for x = x0, x1 do
				for z = z0, z1 do
					local list = grid[x * 65536 + z]
					if list then
						for _, b in list do
							if b.stamp ~= stamp then
								b.stamp = stamp
								local gap: vector = vmax(b.low - high, low - b.high)
								if
									gap.X > 0
									or gap.Y > 0
									or gap.Z > 0
									or not b.query
									or (collideOnly and not b.collide)
								then
									continue
								end
								local t = meet(b, o, d, thick(b))
								if t < bestT and counts(b) then
									best, bestT = b, t
								end
							end
						end
					end
				end
			end
		else
			local ox, oz, dx, dz = o.X / CELL, o.Z / CELL, d.X / CELL, d.Z / CELL
			local x, z = floor(ox), floor(oz)
			local sx, sz = if dx > 0 then 1 else -1, if dz > 0 then 1 else -1
			local tx = if dx == 0 then huge else ((if dx > 0 then x + 1 else x) - ox) / dx
			local tz = if dz == 0 then huge else ((if dz > 0 then z + 1 else z) - oz) / dz
			local wx, wz =
				if dx == 0 then huge else math.abs(1 / dx), if dz == 0 then huge else math.abs(1 / dz)
			local entered = 0
			while entered <= bestT and entered <= 1 do
				local list = grid[x * 65536 + z]
				if list then
					for _, b in list do
						if b.stamp ~= stamp then
							b.stamp = stamp
							local gap: vector = vmax(b.low - high, low - b.high)
							if
								gap.X > 0
								or gap.Y > 0
								or gap.Z > 0
								or not b.query
								or (collideOnly and not b.collide)
							then
								continue
							end
							local t = meet(b, o, d)
							if t < bestT and counts(b) then
								best, bestT = b, t
							end
						end
					end
				end
				if tx < tz then
					entered = tx
					tx += wx
					x += sx
				elseif tz < huge then
					entered = tz
					tz += wz
					z += sz
				else
					break
				end
			end
		end

		if not noMoving then
			local dd = dot(d, d)
			for _, a in moving do
				local rel: vector = a.root.p - o
				local along = if dd > 0 then max(0, min(1, dot(rel, d) / dd)) else 0
				local off: vector = rel - d * along
				local radius = a.radius + reach
				if dot(off, off) <= radius * radius then
					local root = a.root
					for _, b in a.parts do
						if b ~= root and (a.posed or b.version ~= a.version) then
							cframeOf(b)
						end
						local t = meet(b, o, d, thick and thick(b))
						if t < bestT and counts(b) then
							best, bestT = b, t
						end
					end
				end
			end
		end
		return best, bestT
	end

	local resultMeta = T.newType("RaycastResult", {})
	local function result(b: any, o: vector, d: vector, t: number, position: vector, normal: vector)
		return table.freeze(setmetatable({
			Instance = b.part,
			Position = position,
			Normal = normal,
			Material = b.part.Material,
			Distance = magnitude(d) * t,
		}, resultMeta))
	end

	local function needVector(value: any, n: number)
		if type(value) ~= "vector" then
			error(string.format("invalid argument #%d (Vector3 expected, got %s)", n, T.typeof(value)), 3)
		end
	end

	local WR = {}
	function WR.Raycast(root, origin, direction, params)
		needVector(origin, 1)
		needVector(direction, 2)
		if params ~= nil and T.typeof(params) ~= "RaycastParams" then
			error("Unable to cast " .. T.typeof(params) .. " to RaycastParams", 2)
		end
		flush()
		W.casts += 1
		useParams(params, root)
		local b, t = sweep(origin, direction, nil, 0)
		if not b then
			return nil
		end
		return result(b, origin, direction, t, origin + direction * t, normalAt(b, origin, direction, t))
	end
	--[[ The engine's own ray: body and share of the way, no table made. `params` as in Raycast. ]]
	function W.ray(origin: vector, direction: vector, params: any, noMoving: boolean?): (any, number, vector?)
		useParams(params, nil)
		local b, t = sweep(origin, direction, nil, 0, noMoving)
		if not b then
			return nil, 1
		end
		return b, t, normalAt(b, origin, direction, t)
	end

	local function cast(
		origin: vector,
		direction: vector,
		params: any,
		thick: (any) -> vector,
		reach: number,
		support: (vector) -> vector
	)
		if magnitude(direction) > 1024.01 then
			error("The direction vector's magnitude must not be greater than 1024", 3)
		end
		flush()
		W.casts += 1
		useParams(params, nil)
		local b, t = sweep(origin, direction, thick, reach)
		if not b then
			return nil
		end
		local normal = normalAt(b, origin, direction, t, thick(b))
		return result(b, origin, direction, t, origin + direction * t - support(normal), normal)
	end
	function WR.Spherecast(_, origin, radius: number, direction, params)
		needVector(origin, 1)
		needVector(direction, 3)
		local fat = ONE * radius
		return cast(
			origin,
			direction,
			params,
			function()
				return fat
			end,
			radius,
			function(normal)
				return normal * radius
			end
		)
	end
	function WR.Blockcast(_, cf, size, direction, params)
		if T.typeof(cf) ~= "CFrame" then
			error("Unable to cast " .. T.typeof(cf) .. " to CoordinateFrame", 2)
		end
		needVector(size, 2)
		needVector(direction, 3)
		local half: vector = size * 0.5
		local r: vector, u: vector, k: vector = cf.RightVector, cf.UpVector, cf.LookVector
		return cast(
			cf.Position,
			direction,
			params,
			function(b)
				local br: vector, bu: vector, bk: vector = b.r, b.u, b.k
				return create(
					math.abs(dot(r, br)) * half.X
						+ math.abs(dot(u, br)) * half.Y
						+ math.abs(dot(k, br)) * half.Z,
					math.abs(dot(r, bu)) * half.X
						+ math.abs(dot(u, bu)) * half.Y
						+ math.abs(dot(k, bu)) * half.Z,
					math.abs(dot(r, bk)) * half.X
						+ math.abs(dot(u, bk)) * half.Y
						+ math.abs(dot(k, bk)) * half.Z
				)
			end,
			magnitude(half),
			function(normal)
				return normal
					* (
						math.abs(dot(r, normal)) * half.X
						+ math.abs(dot(u, normal)) * half.Y
						+ math.abs(dot(k, normal)) * half.Z
					)
			end
		)
	end
	function WR.Shapecast(self, part, direction, params)
		return WR.Blockcast(self, part.CFrame, part.Size, direction, params)
	end

	-- ── what is in a place ──────────────────────────────────────────────────

	--[[ Whether two turned boxes meet (the fifteen axes along which they could be apart). ]]
	local function boxesMeet(p: vector, r: vector, u: vector, k: vector, h: vector, b: any): boolean
		local br: vector, bu: vector, bk: vector, bh: vector = b.r, b.u, b.k, b.half
		local t: vector = b.p - p
		local e = 1e-4
		local r00, r01, r02 = dot(r, br), dot(r, bu), dot(r, bk)
		local r10, r11, r12 = dot(u, br), dot(u, bu), dot(u, bk)
		local r20, r21, r22 = dot(k, br), dot(k, bu), dot(k, bk)
		local tx, ty, tz = dot(t, r), dot(t, u), dot(t, k)
		local hx, hy, hz, bx, by, bz = h.X, h.Y, h.Z, bh.X, bh.Y, bh.Z
		local a00, a01, a02 = math.abs(r00) + e, math.abs(r01) + e, math.abs(r02) + e
		local a10, a11, a12 = math.abs(r10) + e, math.abs(r11) + e, math.abs(r12) + e
		local a20, a21, a22 = math.abs(r20) + e, math.abs(r21) + e, math.abs(r22) + e
		if math.abs(tx) >= hx + bx * a00 + by * a01 + bz * a02 then
			return false
		elseif math.abs(ty) >= hy + bx * a10 + by * a11 + bz * a12 then
			return false
		elseif math.abs(tz) >= hz + bx * a20 + by * a21 + bz * a22 then
			return false
		elseif math.abs(tx * r00 + ty * r10 + tz * r20) >= hx * a00 + hy * a10 + hz * a20 + bx then
			return false
		elseif math.abs(tx * r01 + ty * r11 + tz * r21) >= hx * a01 + hy * a11 + hz * a21 + by then
			return false
		elseif math.abs(tx * r02 + ty * r12 + tz * r22) >= hx * a02 + hy * a12 + hz * a22 + bz then
			return false
		elseif a00 > 0.9999 or a01 > 0.9999 or a02 > 0.9999 then
			return true -- two axes lie the same way: the rest would say nothing new
		elseif math.abs(tz * r10 - ty * r20) >= hy * a20 + hz * a10 + by * a02 + bz * a01 then
			return false
		elseif math.abs(tz * r11 - ty * r21) >= hy * a21 + hz * a11 + bx * a02 + bz * a00 then
			return false
		elseif math.abs(tz * r12 - ty * r22) >= hy * a22 + hz * a12 + bx * a01 + by * a00 then
			return false
		elseif math.abs(tx * r20 - tz * r00) >= hx * a20 + hz * a00 + by * a12 + bz * a11 then
			return false
		elseif math.abs(tx * r21 - tz * r01) >= hx * a21 + hz * a01 + bx * a12 + bz * a10 then
			return false
		elseif math.abs(tx * r22 - tz * r02) >= hx * a22 + hz * a02 + bx * a11 + by * a10 then
			return false
		elseif math.abs(ty * r00 - tx * r10) >= hx * a10 + hy * a00 + by * a22 + bz * a21 then
			return false
		elseif math.abs(ty * r01 - tx * r11) >= hx * a11 + hy * a01 + bx * a22 + bz * a20 then
			return false
		elseif math.abs(ty * r02 - tx * r12) >= hx * a12 + hy * a02 + bx * a21 + by * a20 then
			return false
		end
		return true
	end

	local function overlap(
		center: vector,
		extent: vector,
		params: any,
		test: (any) -> boolean,
		skip: any?
	): { any }
		flush()
		W.casts += 1
		useParams(params, nil)
		stampNow += 1
		local stamp = stampNow
		local out = {}
		local most = if params then params.MaxParts else 0
		if most <= 0 then
			most = huge
		end
		local function try(b: any)
			if #out < most and b.part ~= skip and test(b) and counts(b) then
				table.insert(out, b.part)
			end
		end
		for _, b in wide do
			try(b)
		end
		local x0, x1 = floor((center.X - extent.X) / CELL), floor((center.X + extent.X) / CELL)
		local z0, z1 = floor((center.Z - extent.Z) / CELL), floor((center.Z + extent.Z) / CELL)
		if (x1 - x0 + 1) * (z1 - z0 + 1) > 4000 then
			-- More squares than there can be parts in: ask the parts.
			for b in bodies do
				if b.cells then
					try(b)
				end
			end
		else
			for x = x0, x1 do
				for z = z0, z1 do
					local list = grid[x * 65536 + z]
					if list then
						for _, b in list do
							if b.stamp ~= stamp then
								b.stamp = stamp
								try(b)
							end
						end
					end
				end
			end
		end
		local reach = magnitude(extent)
		for _, a in moving do
			if magnitude(a.root.p - center) <= a.radius + reach then
				for _, b in a.parts do
					cframeOf(b)
					try(b)
				end
			end
		end
		return out
	end
	function W.overlapBox(cf: any, size: vector, params: any, skip: any?): { any }
		local h: vector = vabs(size) * 0.5
		local p: vector, r: vector, u: vector, k: vector =
			cf.Position, cf.RightVector, cf.UpVector, cf.LookVector
		local extent = vabs(r) * h.X + vabs(u) * h.Y + vabs(k) * h.Z
		return overlap(p, extent, params, function(b)
			return boxesMeet(p, r, u, k, h, b)
		end, skip)
	end
	function WR.GetPartBoundsInBox(_, cf, size, params)
		if T.typeof(cf) ~= "CFrame" then
			error("Unable to cast " .. T.typeof(cf) .. " to CoordinateFrame", 2)
		end
		needVector(size, 2)
		return W.overlapBox(cf, size, params)
	end
	function WR.GetPartBoundsInRadius(_, position, radius: number, params)
		needVector(position, 1)
		return overlap(position, ONE * radius, params, function(b)
			local rel: vector = position - b.p
			local at = create(dot(rel, b.r), dot(rel, b.u), dot(rel, b.k))
			local half: vector = b.half
			local off: vector = at - vmax(-half, vmin(half, at))
			return dot(off, off) <= radius * radius
		end)
	end
	function WR.GetPartsInPart(_, part, params)
		return W.overlapBox(part.CFrame, part.Size, params, part)
	end
	function WR.ArePartsTouchingOthers(_, list, _overlap)
		for _, part in list do
			if #W.overlapBox(part.CFrame, part.Size, nil, part) > 0 then
				return true
			end
		end
		return false
	end
	function WR.BulkMoveTo(_, list, frames)
		for i, part in list do
			setCFrame(part, frames[i])
		end
	end
	A.define("WorldRoot", WR)

	-- ── models ──────────────────────────────────────────────────────────────

	local function partsOf(model: any): { any }
		local list = {}
		if model._c.isa.BasePart then
			table.insert(list, model)
		end
		local function go(at)
			for _, child in at._k do
				if child._c.isa.BasePart then
					table.insert(list, child)
				end
				if #child._k > 0 then
					go(child)
				end
			end
		end
		go(model)
		return list
	end
	W.partsOf = partsOf

	--[[ The box round some parts, along the axes of `cf`. ]]
	local function boxRound(parts: { any }, cf: any): (any, vector)
		if #parts == 0 then
			return cf, ZERO
		end
		local r: vector, u: vector, k: vector = cf.RightVector, cf.UpVector, cf.LookVector
		local low, high = ONE * huge, ONE * -huge
		for _, part in parts do
			local at = part.CFrame
			local h: vector = part.Size * 0.5
			local p: vector = at.Position
			local pr: vector, pu: vector, pk: vector =
				at.RightVector * h.X, at.UpVector * h.Y, at.LookVector * h.Z
			local c = create(dot(p, r), dot(p, u), dot(p, k))
			local e = create(
				math.abs(dot(pr, r)) + math.abs(dot(pu, r)) + math.abs(dot(pk, r)),
				math.abs(dot(pr, u)) + math.abs(dot(pu, u)) + math.abs(dot(pk, u)),
				math.abs(dot(pr, k)) + math.abs(dot(pu, k)) + math.abs(dot(pk, k))
			)
			low, high = vmin(low, c - e), vmax(high, c + e)
		end
		local c = (low + high) * 0.5
		return makeCFrame(r * c.X + u * c.Y + k * c.Z, r, u, k), high - low
	end

	local function getPivot(model: any): any
		if model._c.isa.BasePart then
			return model.CFrame * model.PivotOffset
		elseif model._c.isa.Model then
			local primary = rawget(model._p, "PrimaryPart")
			if primary then
				return primary.CFrame * primary.PivotOffset
			end
			local set = rawget(model._p, "WorldPivot")
			if set then
				return set
			end
			local cf = boxRound(partsOf(model), IDENTITY)
			return cf
		elseif model._c.isa.Camera then
			return model.CFrame
		end
		return IDENTITY
	end
	local function pivotTo(model: any, target: any)
		if T.typeof(target) ~= "CFrame" then
			error("Unable to cast " .. T.typeof(target) .. " to CoordinateFrame", 3)
		end
		I.sayNoNumber(target, "PVInstance:PivotTo")
		if model._c.isa.BasePart then
			setCFrame(model, target * T.inverseCFrame(model.PivotOffset))
			if #model._k == 0 then
				return
			end
		end
		flush()
		local move = target * T.inverseCFrame(getPivot(model))
		if model._c.isa.BasePart then
			return
		end
		local done = {}
		for _, part in partsOf(model) do
			local b = part._b
			local a = b and b.asm
			if a then
				if not done[a] then
					done[a] = true
					placeAssembly(a, move * a.root.cf)
				end
			else
				setCFrame(part, move * part.CFrame)
			end
		end
		if model._c.isa.Model then
			if not rawget(model._p, "PrimaryPart") then
				rawset(model._p, "WorldPivot", target)
			end
		end
	end
	A.define("PVInstance", {
		GetPivot = getPivot,
		PivotTo = pivotTo,
	})

	local function scaleTo(model: any, factor: number)
		local rare = I.rare(model)
		local was = rare.scale or 1
		if factor <= 0 then
			error("Scale must be greater than 0", 3)
		end
		local by = factor / was
		if by == 1 then
			return
		end
		rare.scale = factor
		local pivot = getPivot(model)
		local list = {}
		I.gather(model, list)
		local places = {}
		for _, item in list do
			if item._c.isa.BasePart then
				places[item] = pivot:ToObjectSpace(item.CFrame)
			end
		end
		for _, item in list do
			local isa = item._c.isa
			if isa.BasePart then
				item.Size = item.Size * by
			elseif isa.JointInstance then
				item.C0 = item.C0.Rotation + item.C0.Position * by
				item.C1 = item.C1.Rotation + item.C1.Position * by
			elseif isa.Attachment then
				item.CFrame = item.CFrame.Rotation + item.CFrame.Position * by
			elseif isa.FileMesh then
				item.Scale = item.Scale * by
			end
		end
		flush()
		local done = {}
		for part, at in places do
			local cf = pivot * (at.Rotation + at.Position * by)
			local a = part._b and part._b.asm
			if a then
				if a.root == part._b and not done[a] then
					done[a] = true
					placeAssembly(a, cf)
				end
			else
				setCFrame(part, cf)
			end
		end
		for part in places do
			for _, joint in part._b and part._b.joints or {} do
				if joint._c.name == "WeldConstraint" and joint._b.b0 == part._b then
					joint._b.offset = joint._b.offset.Rotation + joint._b.offset.Position * by
					markDirty(part._b)
				end
			end
		end
	end
	A.define("Model", {
		GetBoundingBox = function(model)
			local pivot = getPivot(model)
			return boxRound(partsOf(model), pivot)
		end,
		GetExtentsSize = function(model)
			local _, size = boxRound(partsOf(model), getPivot(model))
			return size
		end,
		GetScale = function(model)
			return model._x and model._x.scale or 1
		end,
		ScaleTo = function(model, factor: number)
			scaleTo(model, factor)
		end,
		MoveTo = function(model, position)
			local pivot = getPivot(model)
			pivotTo(model, pivot.Rotation + position)
		end,
		TranslateBy = function(model, by)
			pivotTo(model, getPivot(model) + by)
		end,
		SetPrimaryPartCFrame = function(model, cf)
			pivotTo(model, cf)
		end,
		GetPrimaryPartCFrame = function(model)
			return model.PrimaryPart.CFrame
		end,
		BreakJoints = function(model)
			local list = {}
			I.gather(model, list)
			for _, item in list do
				if item._c.isa.JointInstance or item._c.isa.WeldConstraint then
					item:Destroy()
				end
			end
		end,
		WorldPivot = {
			get = function(model)
				return getPivot(model)
			end,
			set = function(model, value)
				rawset(model._p, "WorldPivot", value)
				I.notify(model, "WorldPivot")
			end,
		},
	})
	A.class("Model").copied = function(from, to)
		if from._x and from._x.scale then
			I.rare(to).scale = from._x.scale
		end
	end

	-- ── attachments ─────────────────────────────────────────────────────────

	local function parentFrame(attachment: any): any
		local parent = rawget(attachment._p, "Parent")
		if not parent then
			return IDENTITY
		elseif parent._c.isa.Attachment then
			return parent.WorldCFrame
		elseif parent._c.isa.BasePart then
			return parent.CFrame
		end
		return IDENTITY
	end
	A.define("Attachment", {
		CFrame = {
			after = function(self, value)
				rawset(self._p, "Position", value.Position)
			end,
		},
		Position = {
			get = function(self)
				return self.CFrame.Position
			end,
			set = function(self, value)
				self.CFrame = self.CFrame.Rotation + value
			end,
		},
		Orientation = {
			get = function(self)
				local x, y, z = self.CFrame:ToOrientation()
				return create(math.deg(x), math.deg(y), math.deg(z))
			end,
			set = function(self, value)
				self.CFrame = T.CFrame.fromOrientation(
					math.rad(value.X),
					math.rad(value.Y),
					math.rad(value.Z)
				) + self.CFrame.Position
			end,
		},
		Axis = {
			get = function(self)
				return self.CFrame.RightVector
			end,
			set = function(self, value)
				local second = if math.abs(value.Y) > 0.99 then create(1, 0, 0) else create(0, 1, 0)
				local z = vector.normalize(vector.cross(value, second))
				self.CFrame = T.CFrame.fromMatrix(self.CFrame.Position, value, vector.cross(z, value), z)
			end,
		},
		SecondaryAxis = {
			get = function(self)
				return self.CFrame.UpVector
			end,
			set = function(self, value)
				local x = self.CFrame.RightVector
				self.CFrame = T.CFrame.fromMatrix(self.CFrame.Position, x, value, vector.cross(x, value))
			end,
		},
		WorldCFrame = {
			get = function(self)
				return parentFrame(self) * self.CFrame
			end,
			set = function(self, value)
				self.CFrame = parentFrame(self):ToObjectSpace(value)
			end,
		},
		WorldPosition = {
			get = function(self)
				return (parentFrame(self) * self.CFrame).Position
			end,
			set = function(self, value)
				self.CFrame = self.CFrame.Rotation + parentFrame(self):PointToObjectSpace(value)
			end,
		},
		WorldAxis = {
			get = function(self)
				return (parentFrame(self) * self.CFrame).RightVector
			end,
		},
		WorldSecondaryAxis = {
			get = function(self)
				return (parentFrame(self) * self.CFrame).UpVector
			end,
		},
		WorldOrientation = {
			get = function(self)
				local x, y, z = (parentFrame(self) * self.CFrame):ToOrientation()
				return create(math.deg(x), math.deg(y), math.deg(z))
			end,
		},
	})
	A.define("Bone", {
		TransformedCFrame = {
			get = function(self)
				return self.CFrame * self.Transform
			end,
		},
		TransformedWorldCFrame = {
			get = function(self)
				return parentFrame(self) * self.CFrame * self.Transform
			end,
		},
	})
	A.define("Terrain", {
		CellCenterToWorld = function(_, x, y, z)
			return create(x * 4 + 2, y * 4 + 2, z * 4 + 2)
		end,
		WorldToCell = function(_, p)
			return vector.floor(p / 4)
		end,
		ReadVoxels = function()
			return {}, {}
		end,
		GetMaterialColor = function()
			return T.Color3.fromRGB(106, 127, 63)
		end,
		SetMaterialColor = function() end,
		FillBlock = function() end,
		FillBall = function() end,
		Clear = function() end,
	})

	--[[ A new, empty world: for a server that starts again. ]]
	function W.reset()
		table.clear(grid)
		table.clear(wide)
		table.clear(moving)
		table.clear(bodies)
		table.clear(groups)
		groups.Default = {}
		dirty = {}
		anyDirty = false
	end
	W.reset()

	W.meet, W.normalAt, W.useParams = meet, normalAt, useParams
	return W
end
