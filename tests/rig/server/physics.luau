--!native
--[[
	physics — what moves by itself: Humanoids that walk, jump and fall, loose parts that drop and come to rest, and
	the few constraints that push something.

	It is a stand-in, not a solver. A character is an upright post that slides along walls, climbs what is lower
	than its hips and falls with the world's gravity; a loose part is a ball the size of its lower half that
	bounces a little and then lies still. Bodies turn nothing over and push nothing but each other's way.
]]

return function(core: any, W: any)
	local T, A, S, I = core.T, core.A, core.S, core.I
	local F = {}

	local create, dot, magnitude = vector.create, vector.dot, vector.magnitude
	local min, max, abs = math.min, math.max, math.abs
	local makeCFrame = T.makeCFrame
	local E = A.enums
	local STATE = E.HumanoidStateType
	local ZERO, UP = create(0, 0, 0), create(0, 1, 0)
	local FLAT = create(1, 0, 1)

	local WALK_ACCEL = 260 -- studs a second, each second: a walk is there almost at once
	local AIR_ACCEL = 90
	local BODY = 1 -- how near a body's middle gets to a wall
	local MOVE_TIMEOUT = 8 -- Humanoid:MoveTo gives up after so long
	local FALL_LIMIT = 260

	F.gravity = 196.2
	F.humanoids = {} :: { any } -- the state of every Humanoid under Workspace
	F.dead = {} :: { any }

	-- ── Humanoid ────────────────────────────────────────────────────────────

	local function newState(humanoid: any)
		local h = {
			humanoid = humanoid,
			state = STATE.Running,
			walkTo = nil, -- MoveTo's goal
			walkPart = nil,
			walkSince = 0,
			heading = ZERO, -- Move's
			off = {}, -- states switched off
			grounded = false,
			model = nil,
			root = nil,
			player = nil,
			floorAt = 0,
			airSince = 0,
			skip = 0,
		}
		humanoid._b = h
		return h
	end
	local function stateOf(humanoid: any)
		return humanoid._b or newState(humanoid)
	end
	F.stateOf = stateOf

	local EVENTS: { [any]: { string } } = {
		[STATE.Jumping] = { "Jumping" },
		[STATE.Freefall] = { "FreeFalling" },
		[STATE.Seated] = { "Seated" },
		[STATE.PlatformStanding] = { "PlatformStanding" },
		[STATE.Ragdoll] = { "Ragdoll" },
		[STATE.GettingUp] = { "GettingUp" },
		[STATE.FallingDown] = { "FallingDown" },
	}
	local function enter(h: any, state: any)
		local old = h.state
		if old == state then
			return
		end
		if h.off[state] then
			return
		end
		h.state = state
		local humanoid = h.humanoid
		for _, event in EVENTS[old] or {} do
			I.raise(humanoid, event, false)
		end
		for _, event in EVENTS[state] or {} do
			I.raise(humanoid, event, true)
		end
		I.raise(humanoid, "StateChanged", old, state)
	end
	F.enter = enter

	local function rootOf(h: any): any
		local model = h.humanoid._p.Parent
		if not model then
			h.root = nil
			return nil
		end
		local root = h.root
		if root and root._p.Parent == model and root._b then
			return root
		end
		root = I.findChild(model, "HumanoidRootPart")
		if not root or not root._b then
			root = nil
		end
		h.root, h.model = root, model
		return root
	end
	F.rootOf = rootOf

	local function isR6(humanoid: any): boolean
		return humanoid.RigType.Name == "R6"
	end
	--[[ How high the middle of the root stands over the floor. ]]
	local function standHeight(h: any, root: any): number
		local humanoid = h.humanoid
		local height = humanoid.HipHeight + root.Size.Y / 2
		if isR6(humanoid) then
			local leg = I.findChild(h.model, "Left Leg") or I.findChild(h.model, "Right Leg")
			height += if leg then leg.Size.Y else 2
		end
		return height
	end
	F.standHeight = standHeight

	local function die(h: any)
		if h.died then
			return
		end
		h.died = true
		h.walkTo = nil
		enter(h, STATE.Dead)
		local humanoid = h.humanoid
		if humanoid.BreakJointsOnDeath and h.model and h.model._w then
			local list = {}
			I.gather(h.model, list)
			for _, item in list do
				if item._c.name == "Motor6D" or item._c.name == "Weld" then
					if not (item._p.Parent and item._p.Parent._c.isa.Accoutrement) then
						W.registerJoint(item, false)
					end
				end
			end
		end
		I.raise(humanoid, "Died")
	end

	local function endWalk(h: any, reached: boolean)
		h.walkTo, h.walkPart = nil, nil
		I.raise(h.humanoid, "MoveToFinished", reached)
	end

	A.define("Humanoid", {
		Health = {
			set = function(self, value)
				local h = stateOf(self)
				local old = self.Health
				if value ~= value then
					value = 0
				end
				value = math.clamp(value, 0, max(self.MaxHealth, 0))
				if h.died then
					value = 0
				end
				if value == old then
					return
				end
				rawset(self._p, "Health", value)
				I.notify(self, "Health")
				I.raise(self, "HealthChanged", value)
				if value <= 0 and self._w then
					h.model = self._p.Parent
					die(h)
				end
			end,
		},
		MaxHealth = {
			after = function(self, value)
				if self.Health > value then
					self.Health = value
				end
			end,
		},
		TakeDamage = function(self, amount)
			local model = self.Parent
			if model and model:FindFirstChildOfClass("ForceField") then
				return
			end
			self.Health -= amount
		end,
		MoveTo = function(self, position, part)
			if type(position) ~= "vector" then
				error("Argument 1 missing or nil", 2)
			end
			I.sayNoNumber(position, "Humanoid:MoveTo")
			local h = stateOf(self)
			h.walkTo, h.walkPart, h.walkSince = position, part, S.now
			h.heading = ZERO
			h.idle = false
			rawset(self._p, "WalkToPoint", position)
		end,
		Move = function(self, direction, _relative)
			local h = stateOf(self)
			I.sayNoNumber(direction, "Humanoid:Move")
			h.walkTo = nil
			h.idle = false
			local length = magnitude(direction)
			h.heading = if length > 1 then direction / length else direction
		end,
		ChangeState = function(self, state)
			state = A.checkFor("Enum:HumanoidStateType")(state)
			local h = stateOf(self)
			h.idle = false
			if state == STATE.Dead then
				self.Health = 0
				return
			end
			if state == STATE.Jumping and not h.off[STATE.Jumping] then
				local root = rootOf(h)
				local a = root and W.assemblyOf(root)
				if a then
					local power = if self.UseJumpPower
						then self.JumpPower
						else math.sqrt(2 * F.gravity * self.JumpHeight)
					a.velocity = create(a.velocity.X, max(a.velocity.Y, power), a.velocity.Z)
					h.grounded = false
					h.airSince = S.now
				end
			end
			enter(h, state)
		end,
		GetState = function(self)
			return stateOf(self).state
		end,
		SetStateEnabled = function(self, state, on)
			state = A.checkFor("Enum:HumanoidStateType")(state)
			stateOf(self).off[state] = if on then nil else true
			I.raise(self, "StateEnabledChanged", state, on)
		end,
		GetStateEnabled = function(self, state)
			return not stateOf(self).off[A.checkFor("Enum:HumanoidStateType")(state)]
		end,
		--[[ True from the press until the jump is taken or the key let go. In the air, or with no power to jump, there
		     is no jump, and whoever listens hears of the press all the same: a special's attack in VERSUS is one. ]]
		Jump = {
			get = function(self)
				return stateOf(self).pressed == true
			end,
			set = function(self, value)
				local h = stateOf(self)
				if (h.pressed == true) ~= value then
					h.pressed = value
					I.notify(self, "Jump")
				end
				if h.pressed and h.grounded and self.JumpPower > 0 then
					self:ChangeState(STATE.Jumping)
					h.pressed = false
					I.notify(self, "Jump")
				end
			end,
		},
		Sit = {
			get = function(self)
				return stateOf(self).state == STATE.Seated
			end,
			set = function(self, value)
				local h = stateOf(self)
				if value then
					enter(h, STATE.Seated)
				elseif h.state == STATE.Seated then
					F.unseat(self)
				end
			end,
		},
		SeatPart = {
			get = function(self)
				return stateOf(self).seat
			end,
		},
		PlatformStand = {
			after = function(self, value)
				local h = stateOf(self)
				h.idle = false
				if not h.died then
					enter(h, if value then STATE.PlatformStanding else STATE.Running)
				end
			end,
		},
		MoveDirection = {
			get = function(self)
				return stateOf(self).direction or ZERO
			end,
		},
		FloorMaterial = {
			get = function(self)
				local h = stateOf(self)
				if h.grounded then
					return h.floorMaterial or E.Material.Plastic
				end
				return E.Material.Air
			end,
		},
		RootPart = {
			get = function(self)
				local model = self.Parent
				return model and I.findChild(model, "HumanoidRootPart")
			end,
		},
		HipHeight = {
			after = function(self)
				stateOf(self).idle = false
			end,
		},
		EquipTool = function(self, tool)
			local model = self.Parent
			for _, child in model:GetChildren() do
				if child:IsA("Tool") and child ~= tool then
					local player = F.playerOf and F.playerOf(model)
					child.Parent = player and player:FindFirstChildOfClass("Backpack") or nil
				end
			end
			tool.Parent = model
		end,
		UnequipTools = function(self)
			local model = self.Parent
			local player = F.playerOf and F.playerOf(model)
			for _, child in model:GetChildren() do
				if child:IsA("Tool") then
					child.Parent = player and player:FindFirstChildOfClass("Backpack") or nil
				end
			end
		end,
		AddAccessory = function(self, accessory)
			accessory.Parent = self.Parent
			local handle = accessory:FindFirstChild("Handle")
			local head = self.Parent and self.Parent:FindFirstChild("Head")
			if handle and head and not handle:FindFirstChild("AccessoryWeld") then
				local weld = I.make("Weld", nil, "AccessoryWeld")
				weld.Part0, weld.Part1 = handle, head
				weld.Parent = handle
			end
		end,
		GetAccessories = function(self)
			local list = {}
			for _, child in self.Parent:GetChildren() do
				if child:IsA("Accoutrement") then
					table.insert(list, child)
				end
			end
			return list
		end,
		RemoveAccessories = function(self)
			for _, child in self:GetAccessories() do
				child:Destroy()
			end
		end,
		GetLimb = function(_, part)
			local name = part.Name
			for _, limb in { "Head", "Torso" } do
				if name == limb then
					return E.Limb[limb]
				end
			end
			for _, side in { "Left", "Right" } do
				if string.find(name, side, 1, true) then
					if string.find(name, "Arm") or string.find(name, "Hand") then
						return E.Limb[side .. "Arm"]
					elseif string.find(name, "Leg") or string.find(name, "Foot") then
						return E.Limb[side .. "Leg"]
					end
				end
			end
			return if string.find(name, "Torso") then E.Limb.Torso else E.Limb.Unknown
		end,
		GetBodyPartR15 = function(_, part)
			return E.BodyPartR15:FromName(part.Name) or E.BodyPartR15.Unknown
		end,
		LoadAnimation = function(self, animation)
			local animator = self:FindFirstChildOfClass("Animator") or I.make("Animator", self)
			return animator:LoadAnimation(animation)
		end,
		GetPlayingAnimationTracks = function(self)
			local animator = self:FindFirstChildOfClass("Animator")
			return if animator then animator:GetPlayingAnimationTracks() else {}
		end,
		BuildRigFromAttachments = function() end,
		GetMoveVelocity = function(self)
			return (stateOf(self).direction or ZERO) * self.WalkSpeed
		end,
	})
	A.class("Humanoid").copied = function(_, copy)
		copy._b = false
	end

	-- ── seats ───────────────────────────────────────────────────────────────

	function F.unseat(humanoid: any)
		local h = stateOf(humanoid)
		local seat = h.seat
		h.seat = nil
		if h.state == STATE.Seated then
			enter(h, STATE.Running)
		end
		if seat and not seat._dead then
			I.put(seat, "Occupant", nil)
			local weld = I.findChild(seat, "SeatWeld")
			if weld then
				weld:Destroy()
			end
		end
		I.notify(humanoid, "SeatPart")
	end
	A.define("Seat", {
		Sit = function(self, humanoid)
			local h = stateOf(humanoid)
			local root = rootOf(h)
			if not root or self.Occupant or self.Disabled then
				return
			end
			h.seat = self
			enter(h, STATE.Seated)
			local weld = I.make("Weld", nil, "SeatWeld")
			weld.C0 = T.CFrame.new(0, self.Size.Y / 2 + standHeight(h, root) - 0.5, 0)
			weld.Part0, weld.Part1 = self, root
			weld.Parent = self
			I.put(self, "Occupant", humanoid)
		end,
	})

	-- ── walking ─────────────────────────────────────────────────────────────

	local ray = T.RaycastParams.new()
	ray.RespectCanCollide = true
	local IGNORE = {}

	local function approach(from: vector, to: vector, most: number): vector
		local d = to - from
		local length = magnitude(d)
		if length <= most then
			return to
		end
		return from + d * (most / length)
	end

	--[[ Where a flat step really gets a body to, with walls in the way: it slides along the first and stops at
	     the second. Returns the step and the wall it touched. ]]
	local function slide(at: vector, step: vector, radius: number): (vector, vector?)
		local touched
		for _ = 1, 2 do
			local length = magnitude(step)
			if length < 1e-4 then
				return ZERO, touched
			end
			local way = step / length
			local b, t, normal = W.ray(at, way * (length + radius), ray, true)
			local side = 0
			if not b then
				-- The shoulders: a post that only looks from its middle walks through corners.
				local across = create(-way.Z, 0, way.X) * (radius * 0.8)
				b, t, normal = W.ray(at + across, way * (length + radius * 0.6), ray, true)
				side = -1
				if not b then
					b, t, normal = W.ray(at - across, way * (length + radius * 0.6), ray, true)
					side = 1
				end
				if not b then
					return step, touched
				end
				if side ~= 0 and dot(normal :: vector, way) < -0.9 then
					-- A door frame met with a shoulder: round it.
					local free = max(0, t * (length + radius * 0.6) - radius * 0.6)
					return way * free + create(-way.Z, 0, way.X) * (side * length * 0.7), normal
				end
			end
			local n: vector = (normal :: vector) * FLAT
			local flat = magnitude(n)
			if flat < 0.2 then
				return step, touched -- a slope, which the floor takes care of
			end
			n /= flat
			touched = n
			local free = if side == 0 then max(0, t * (length + radius) - radius) else 0
			local gone = way * min(free, length)
			local rest = step - gone
			-- What is left of the step, without the part that goes into the wall.
			rest -= n * dot(rest, n)
			if magnitude(gone) > 1e-3 then
				local _, _, blocked = W.ray(at + gone, rest, ray, true)
				return gone + (if blocked then ZERO else rest), touched
			end
			step = rest
		end
		return ZERO, touched
	end

	local function movers(a: any, dt: number): boolean
		local list = a.movers
		if not list then
			return false
		end
		local pushed = false
		for _, mover in list do
			if F.push(mover, a, dt) then
				pushed = true
			end
		end
		return pushed
	end

	--[[ One Humanoid, one frame. ]]
	local function walk(h: any, dt: number, now: number)
		local humanoid = h.humanoid
		local root = rootOf(h)
		if not root then
			return
		end
		local a = root._b.asm
		if not a then
			return
		end
		a.character = h
		if a.anchored or h.died then
			return
		end
		local props = humanoid._p
		local state = h.state
		if props.PlatformStand or state == STATE.Physics or state == STATE.Ragdoll or a.root ~= root._b then
			h.grounded = false
			h.direction = ZERO
			h.loose = true
			return
		end
		h.loose = false
		if state == STATE.Seated then
			h.direction = ZERO
			return
		end

		local velocity: vector = a.velocity
		-- Where it wants to go.
		local at: vector = a.root.p
		local want = ZERO
		local goal = h.walkTo
		if goal then
			if h.walkPart then
				goal = if h.walkPart._w then h.walkPart.CFrame * goal else nil
			end
			if not goal then
				endWalk(h, false)
			else
				local flat: vector = (goal - at) * FLAT
				local left = magnitude(flat)
				if left < 1 then
					endWalk(h, true)
				elseif now - h.walkSince > MOVE_TIMEOUT then
					endWalk(h, false)
				else
					want = flat / left
				end
			end
		else
			want = h.heading * FLAT
		end
		local speed = props.WalkSpeed
		h.direction = if speed > 0 then want else ZERO
		local still = magnitude(want) < 1e-3 or speed <= 0
		if still and h.idle and magnitude(velocity) < 0.05 and not a.movers then
			-- It stands. The floor under it is looked at now and then.
			h.skip += 1
			if h.skip % 10 ~= 0 then
				return
			end
		end

		if not h.floorHeight or h.hip ~= props.HipHeight or h.rootSize ~= root.Size then
			h.hip, h.rootSize = props.HipHeight, root.Size
			h.floorHeight = standHeight(h, root)
		end
		local stand: number = h.floorHeight
		ray.CollisionGroup = a.root.group

		local flatVelocity: vector = velocity * FLAT
		local target: vector = if still then ZERO else want * speed
		local accel = if h.grounded then WALK_ACCEL else AIR_ACCEL
		-- In the air with nowhere to go a body brakes, as it does in Roblox.
		flatVelocity = approach(flatVelocity, target, accel * dt)
		local fall = velocity.Y
		local pushed = false
		if a.movers then
			a.velocity = create(flatVelocity.X, fall, flatVelocity.Z)
			pushed = movers(a, dt)
			flatVelocity, fall = a.velocity * FLAT, a.velocity.Y
		end

		local step: vector = flatVelocity * dt
		if magnitude(step) > 1e-4 then
			local wall
			step, wall = slide(at, step, BODY)
			if wall then
				local into = dot(flatVelocity, wall)
				if into < 0 then
					flatVelocity -= wall * into
				end
			end
			if F.apart then
				step = F.apart(h, a, at, step)
			end
		end

		-- Down to the floor, or on through the air.
		local rising = fall > 1
		local nextAt = at + step
		local reach = if h.grounded then stand + 1.2 else stand + max(0, -fall * dt)
		local floorBody, share, normal
		if not rising then
			floorBody, share, normal = W.ray(nextAt, create(0, -reach, 0), ray, true)
			if not floorBody and h.grounded and magnitude(step) > 0 then
				-- Its middle is over an edge already, its heel is not.
				floorBody, share, normal =
					W.ray(nextAt - step / magnitude(step) * 0.7, create(0, -reach, 0), ray, true)
			end
		end
		local y
		if floorBody and (normal :: vector).Y > 0.3 then
			local floorY = nextAt.Y - reach * share
			y = floorY + stand
			-- Up a step it climbs, but not all at once.
			if y > at.Y and h.grounded then
				y = min(y, at.Y + max(18 * dt, abs(step.X) + abs(step.Z)))
			end
			fall = 0
			h.floorMaterial = floorBody.part.Material
			h.floorPart = floorBody.part
			if not h.grounded then
				h.grounded = true
				if state ~= STATE.Running then
					enter(h, STATE.Landed)
				end
				enter(h, STATE.Running)
			end
		else
			fall = max(fall - F.gravity * dt, -FALL_LIMIT)
			y = at.Y + (velocity.Y + fall) / 2 * dt
			if rising then
				local roof = W.ray(nextAt, create(0, y - at.Y + 1.5, 0), ray, true)
				if roof then
					fall, y = 0, at.Y
				end
			end
			if h.grounded then
				h.grounded = false
				h.airSince = now
			end
			if state ~= STATE.Freefall and (state ~= STATE.Jumping or now - h.airSince > 0.1) then
				enter(h, STATE.Freefall)
			end
		end

		local to = create(nextAt.X, y, nextAt.Z)
		a.velocity = create(flatVelocity.X, fall, flatVelocity.Z)
		local cf = a.root.cf
		local turned = false
		if not still and props.AutoRotate and not pushed then
			local look: vector = cf.LookVector * FLAT
			local cosine = dot(look, want)
			if cosine < 0.9999 then
				turned = true
				-- About three quarters of a turn a second is what a Humanoid manages.
				local angle = math.acos(math.clamp(cosine, -1, 1))
				local turn = min(angle, 12 * dt)
				local way = if look.X * want.Z - look.Z * want.X > 0 then turn else -turn
				local c, s = math.cos(way), math.sin(way)
				local facing = create(look.X * c - look.Z * s, 0, look.X * s + look.Z * c)
				facing /= magnitude(facing)
				cf = makeCFrame(to, vector.cross(facing, UP), UP, facing)
			end
		end
		if turned or magnitude(to - at) > 1e-4 then
			h.idle = false
			W.placeAssembly(
				a,
				if turned then cf else makeCFrame(to, cf.RightVector, cf.UpVector, cf.LookVector)
			)
		elseif still and h.grounded then
			h.idle = true
		end
		a.spin = ZERO

		if h.grounded then
			local running = magnitude(flatVelocity)
			if abs(running - (h.running or 0)) > 0.5 then
				h.running = running
				I.raise(humanoid, "Running", running)
			end
		end
	end

	-- ── bodies in each other's way ──────────────────────────────────────────

	local TOUCH = 2 -- how near two bodies' middles get
	local posts: { any } = {} -- the players' bodies, taken once a frame
	local function takePosts()
		table.clear(posts)
		for _, h in F.humanoids do
			if h.player and not h.died and h.root and h.root._b and h.root._b.asm then
				table.insert(posts, h.root._b.asm)
			end
		end
	end
	--[[ An infected walks up to a survivor and not through them, unless their groups let it. The survivor is not
	     pushed: whose machine moves them is their own. ]]
	function F.apart(h: any, a: any, at: vector, step: vector): vector
		if h.player then
			return step
		end
		local pass = W.groups[a.root.group]
		for _, other in posts do
			local d: vector = (at + step - other.root.p) * FLAT
			local far = magnitude(d)
			if
				far < TOUCH
				and far > 1e-3
				and abs(at.Y - other.root.p.Y) < 5
				and not (pass and pass[other.root.group])
			then
				step += d * ((TOUCH - far) / far)
			end
		end
		return step
	end

	-- ── loose parts ─────────────────────────────────────────────────────────

	local function support(b: any): number
		local half: vector = b.half
		if b.shape == 1 then
			return min(half.X, half.Y, half.Z)
		end
		return abs(b.r.Y) * half.X + abs(b.u.Y) * half.Y + abs(b.k.Y) * half.Z
	end

	local loose = T.RaycastParams.new()
	loose.RespectCanCollide = true
	local function drop(a: any, dt: number)
		local b = a.root
		local velocity: vector = a.velocity
		local pushed = a.movers and movers(a, dt)
		-- (A force has changed how fast it is, and a frame's way is from what it was before that to what it is after.)
		local was = if pushed then a.velocity else velocity
		velocity = a.velocity
		velocity = create(velocity.X, max(velocity.Y - F.gravity * dt, -FALL_LIMIT), velocity.Z)
		local at: vector = b.p
		local step: vector = (velocity + was) * 0.5 * dt
		if not b.collide then
			-- Nothing holds it: does any other part of it stand on something?
			for _, other in a.parts do
				if other.collide then
					b = other
					W.cframeOf(other)
					break
				end
			end
		end
		local cf = a.root.cf
		if b.collide then
			loose.CollisionGroup = b.group
			local length = magnitude(step)
			local low = support(b)
			local from: vector = b.p
			local down = velocity.Y < 0
			if length > 1e-5 then
				local way = step / length
				local flat = magnitude(step * FLAT)
				local lead = if flat > 0.05 then min(b.half.X, b.half.Y, b.half.Z) else 0
				if flat > 0.05 then
					local hit, t, normal = W.ray(from, way * (length + lead), loose, true)
					if hit and hit.asm ~= a and abs((normal :: vector).Y) < 0.5 then
						-- Off the wall again, with a good deal less.
						velocity = (velocity - (normal :: vector) * (dot(velocity, normal :: vector) * 1.25))
							* 0.6
						step = way * max(0, t * (length + lead) - lead)
						a.hit = hit.part
					end
				end
				if down then
					local hit, t, normal = W.ray(from + step * FLAT, create(0, step.Y - low, 0), loose, true)
					if hit and hit.asm ~= a and (normal :: vector).Y > 0.3 then
						local floorY = from.Y + (step.Y - low) * t
						step = create(step.X, floorY + low - from.Y, step.Z)
						local bounce = if velocity.Y < -14 then -velocity.Y * 0.25 else 0
						local keep = max(0, 1 - 5 * dt)
						velocity = create(velocity.X * keep, bounce, velocity.Z * keep)
						a.spin *= keep
						a.hit = hit.part
						if magnitude(velocity) < 1.5 and not pushed then
							a.rest += dt
							if a.rest > 0.25 then
								a.velocity, a.spin = ZERO, ZERO
								if step ~= ZERO then
									W.placeAssembly(
										a,
										makeCFrame(at + step, cf.RightVector, cf.UpVector, cf.LookVector)
									)
								end
								W.settle(a)
								return
							end
						end
					end
				end
			end
		end
		a.velocity = velocity
		local spin: vector = a.spin
		local turn = magnitude(spin)
		if turn > 0.2 then
			cf = T.CFrame.fromAxisAngle(spin / turn, turn * dt) * cf.Rotation + (at + step)
		else
			cf = makeCFrame(at + step, cf.RightVector, cf.UpVector, cf.LookVector)
		end
		local rest = a.rest
		W.placeAssembly(a, cf)
		a.rest = rest
	end

	-- ── what pushes ─────────────────────────────────────────────────────────

	local MOVERS = {
		LinearVelocity = true,
		VectorForce = true,
		AlignPosition = true,
		AlignOrientation = true,
		AngularVelocity = true,
		Torque = true,
		LineForce = true,
		BodyVelocity = true,
		BodyForce = true,
		BodyPosition = true,
		BodyGyro = true,
		BodyAngularVelocity = true,
	}
	local function partOfMover(mover: any): any
		if mover._c.isa.BodyMover then
			return mover._p.Parent
		end
		local attachment = mover.Attachment0
		return attachment and attachment._p.Parent
	end
	local active: { [any]: boolean } = {}
	F.active = active

	--[[ What one of them does to an assembly in a frame; true when it had a say. ]]
	function F.push(mover: any, a: any, dt: number): boolean
		local name = mover._c.name
		if mover._c.isa.Constraint and not mover.Enabled then
			return false
		end
		local mass = W.assemblyMass(a.root.part)
		local function toward(goal: vector, force: number)
			a.velocity = approach(a.velocity, goal, force / mass * dt)
		end
		if name == "LinearVelocity" then
			local goal: vector
			local mode = mover.VelocityConstraintMode.Name
			if mode == "Vector" then
				goal = mover.VectorVelocity
				if mover.RelativeTo.Name == "Attachment0" then
					goal = mover.Attachment0.WorldCFrame:VectorToWorldSpace(goal)
				end
			elseif mode == "Line" then
				local line = vector.normalize(mover.LineDirection)
				goal = a.velocity + line * (mover.LineVelocity - dot(a.velocity, line))
			else
				local first, second =
					vector.normalize(mover.PrimaryTangentAxis), vector.normalize(mover.SecondaryTangentAxis)
				local plane = mover.PlaneVelocity
				local out = vector.cross(first, second)
				goal = first * plane.X + second * plane.Y + out * dot(a.velocity, out)
			end
			if mover.ForceLimitsEnabled then
				if mover.ForceLimitMode.Name == "PerAxis" then
					local most: vector = mover.MaxAxesForce / mass * dt
					local d: vector = goal - a.velocity
					a.velocity += vector.max(-most, vector.min(most, d))
				else
					toward(goal, mover.MaxForce)
				end
			else
				a.velocity = goal
			end
			return true
		elseif name == "VectorForce" then
			local force = mover.Force
			if mover.RelativeTo.Name == "Attachment0" then
				force = mover.Attachment0.WorldCFrame:VectorToWorldSpace(force)
			end
			a.velocity += force / mass * dt
			return false
		elseif name == "AlignPosition" then
			local goal = if mover.Mode.Name == "OneAttachment"
				then mover.Position
				else (mover.Attachment1 and mover.Attachment1.WorldPosition)
			if goal then
				local d = goal - mover.Attachment0.WorldPosition
				if mover.RigidityEnabled then
					a.velocity = d / dt
				else
					local speed =
						min(magnitude(d) * mover.Responsiveness, mover.MaxVelocity, magnitude(d) / dt)
					toward(if magnitude(d) > 1e-3 then vector.normalize(d) * speed else ZERO, mover.MaxForce)
				end
			end
			return true
		elseif name == "AlignOrientation" then
			local goal = if mover.Mode.Name == "OneAttachment"
				then mover.CFrame
				else (mover.Attachment1 and mover.Attachment1.WorldCFrame)
			if goal then
				local cf = a.root.cf
				local own = mover.Attachment0.CFrame.Rotation
				local to = goal.Rotation * own:Inverse()
				local share = if mover.RigidityEnabled then 1 else min(1, mover.Responsiveness * dt)
				W.placeAssembly(a, cf.Rotation:Lerp(to, share) + cf.Position)
			end
			return false
		elseif name == "BodyVelocity" then
			local most: vector = mover.MaxForce / mass * dt
			local d: vector = mover.Velocity - a.velocity
			a.velocity += vector.max(-most, vector.min(most, d))
			return true
		elseif name == "BodyForce" then
			a.velocity += mover.Force / mass * dt
		elseif name == "BodyPosition" then
			local d = mover.Position - a.root.p
			a.velocity = approach(a.velocity, d * 6, magnitude(mover.MaxForce) / mass * dt)
			return true
		elseif name == "BodyGyro" then
			local cf = a.root.cf
			W.placeAssembly(a, cf.Rotation:Lerp(mover.CFrame.Rotation, min(1, 10 * dt)) + cf.Position)
		elseif name == "AngularVelocity" or name == "BodyAngularVelocity" then
			a.spin = mover.AngularVelocity
		end
		return false
	end

	local function gatherMovers()
		for _, a in W.moving do
			a.movers = nil
		end
		for mover in active do
			local part = partOfMover(mover)
			local a = part and part._b and part._b.asm
			if a and not a.anchored then
				if not a.moving then
					W.wake(a)
				end
				a.movers = a.movers or {}
				table.insert(a.movers, mover)
			end
		end
	end

	-- ── coming and going ────────────────────────────────────────────────────

	table.insert(I.onEnterWorkspace, function(self: any)
		local name = self._c.name
		if name == "Humanoid" then
			local h = stateOf(self)
			h.idle = false
			h.root = nil
			h.floorHeight = nil
			table.insert(F.humanoids, h)
			h.model = self._p.Parent
			if self.Health <= 0 then
				die(h)
			end
		elseif MOVERS[name] then
			active[self] = true
		end
	end)
	table.insert(I.onLeaveWorkspace, function(self: any)
		local name = self._c.name
		if name == "Humanoid" then
			local at = table.find(F.humanoids, self._b)
			if at then
				table.remove(F.humanoids, at)
			end
		elseif MOVERS[name] then
			active[self] = nil
		end
	end)

	--[[ The physics of one frame. ]]
	function F.step(dt: number)
		W.flush()
		local world = W.workspace
		F.gravity = world.Gravity
		gatherMovers()
		takePosts()
		local now = S.now
		for _, h in table.clone(F.humanoids) do
			if h.humanoid._w then
				walk(h, dt, now)
			end
		end
		W.flush()
		local fallen = world.FallenPartsDestroyHeight
		local gone
		for _, a in table.clone(W.moving) do
			if a.gone or not a.moving then
				continue
			end
			local h = a.character
			if not h or h.loose or h.died or not h.humanoid._w then
				drop(a, dt)
			end
			if a.root.p.Y < fallen then
				gone = gone or {}
				table.insert(gone, a)
			end
		end
		for _, a in gone or {} do
			for _, b in table.clone(a.parts) do
				if b.part._w and not b.part._dead then
					b.part:Destroy()
				end
			end
		end
		-- RequiresNeck: a body whose head has come off is dead.
		if S.frame % 5 == 0 then
			for _, h in table.clone(F.humanoids) do
				if
					not h.died
					and h.humanoid.RequiresNeck
					and h.humanoid.Health > 0
					and h.model
					and h.root
				then
					local head = I.findChild(h.model, "Head")
					local torso = I.findChild(h.model, "UpperTorso") or I.findChild(h.model, "Torso")
					if not head or (torso and head._b and torso._b and head._b.asm ~= torso._b.asm) then
						h.humanoid.Health = 0
					end
				end
			end
		end
	end

	function F.reset()
		table.clear(F.humanoids)
		table.clear(active)
	end
	F.IGNORE = IGNORE

	return F
end
