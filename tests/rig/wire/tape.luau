--[[
	tape — writes down what the server sends to one player's machine, in the order it goes out: `tape=<file> of=<player>`
	of server.py. A line is one thing, as JSON; what comes after a line { "t", seconds } happened then.

	    { "+", number, class, name, parent's number, properties, attributes, tags }   an instance is there
	    { "-", number }                                                               and gone
	    { "p", number, property, value }   { "a", number, attribute, value }   { "g", number, tag, is it on }
	    { "m", number, parent's number }
	    { "c", number, frame, velocity }     where a body or a loose part is now (`tape_every=` seconds, 0.2)
	    { "r", remote, how many, arguments } a remote to this player
	    { "f", remote, answer }              what a RemoteFunction gave back
	    { "s", remote, how many, arguments } what this player's machine sent (the bot; for reading, nobody replays it)

	Of the map only what carries a tag, an attribute or a light comes over, and its largest floor: `tape_map=all` for the
	whole of it. client: wire/play.luau, scenes/replay.luau.
]]

return function(core: any, G: any, rig: string, options: any)
	local T, S, I, A = core.T, core.S, core.I, core.A
	local W =
		loadchunk(assert(readfile(rig .. "/wire/values.luau")), "=tests/rig/wire/values.luau")()(T, A.enums)
	local lines: { string } = {}
	local numbers: { [any]: number } = {}
	local count = 0
	local running, client = false, nil
	local lastTime = -1
	local every = tonumber(options.tape_every) or 0.2

	-- `sink`: whoever wants the lines as they come (wire/live.luau) gets them as tables, and nothing is kept.
	local sink = options.sink
	local function put(line: { any })
		if sink then
			sink(line)
		else
			table.insert(lines, jsonencode(line))
		end
	end
	local function say(line: { any })
		if S.now ~= lastTime then
			lastTime = S.now
			put({ "t", math.round(S.now * 1000) / 1000 })
		end
		put(line)
	end

	-- ── what is of interest ─────────────────────────────────────────────────

	local ROOTS = { "Workspace", "ReplicatedStorage", "Lighting", "SoundService", "Players" }
	local NOT = { -- classes the client has of its own, or cannot use
		Script = true,
		LocalScript = true,
		ModuleScript = true,
		Camera = true,
		Terrain = true,
		PlayerGui = true,
		PlayerScripts = true,
		Backpack = true,
		StarterGear = true,
		HumanoidDescription = true,
		RemoteEvent = true,
		RemoteFunction = true,
		UnreliableRemoteEvent = true,
		PathfindingModifier = true,
		NoCollisionConstraint = true,
	}
	local DERIVED = {
		Parent = true,
		Name = false,
		ClassName = true,
		Position = true,
		Orientation = true,
		Rotation = true,
		WorldPivot = true,
		WorldPosition = true,
		WorldCFrame = true,
		WorldAxis = true,
		WorldSecondaryAxis = true,
		AssemblyLinearVelocity = true,
		AssemblyAngularVelocity = true,
		Velocity = true,
		RotVelocity = true,
		MoveDirection = true,
		FloorMaterial = true,
		WalkToPoint = true,
		WalkToPart = true,
		Occupant = true,
		SeatPart = true,
		RootPart = true,
		CurrentCamera = true,
		Archivable = true,
		TimePosition = true,
		CollisionGroup = true,
		CustomPhysicalProperties = true,
		brickColor = true,
		CollisionGroupId = true,
		DistributedGameTime = true,
		LocalPlayer = true,
		IsLoaded = true,
		TimeLength = true,
		IsPlaying = true,
	}

	local function mapOf(instance: any): any
		local at = instance
		while at do
			local up = at._p.Parent
			if up and up._p.Name == "CurrentMap" then
				return at
			end
			at = up
		end
		return nil
	end
	-- Something in it, or it, says something of itself.
	local function speaks(instance: any): boolean
		if (instance._t and next(instance._t)) or (instance._a and next(instance._a)) then
			return true
		end
		if instance._c.isa.Light or instance._c.name == "Sound" or instance._c.name == "ProximityPrompt" then
			return true
		end
		for _, child in instance._k do
			if speaks(child) then
				return true
			end
		end
		return false
	end
	local function plain(instance: any): boolean
		if options.tape_map == "all" then
			return false
		end
		local map = mapOf(instance)
		if not map or map == instance or speaks(instance) then
			return false
		end
		if instance._c.isa.BasePart then
			local s = instance.Size
			if s.X * s.Z > 40000 then
				return false -- the ground
			end
		end
		local at = instance._p.Parent
		while at and at ~= map do
			if (at._t and next(at._t)) or (at._a and next(at._a)) then
				return false -- a part of something that is asked for
			end
			at = at._p.Parent
		end
		return true
	end

	-- ── instances ───────────────────────────────────────────────────────────

	local bodies: { [any]: any } = {} -- a model with a Humanoid -> its root's last frame
	local loose: { [any]: any } = {} -- a part by itself that is not anchored -> its last frame
	local moved: { [any]: boolean } = {}
	local owed: { [any]: { any } } = {} -- not there yet -> who points at it

	local function numberOf(instance: any): number?
		return numbers[instance]
	end
	local function bodyOf(part: any): any
		local at = part._p.Parent
		while at do
			if bodies[at] ~= nil then
				return at
			end
			at = at._p.Parent
		end
		return nil
	end
	local function property(instance: any, key: string)
		local value = rawget(instance._p, key)
		if value == nil then
			local ok, read = pcall(function()
				return instance[key]
			end)
			value = if ok then read else nil
		end
		if I.isInstance(value) and not numbers[value] then
			owed[value] = owed[value] or {}
			table.insert(owed[value], { instance, key })
			return
		end
		local packed = W.pack(value, numberOf)
		if packed ~= nil then
			say({ "p", numbers[instance], key, packed })
		end
	end
	local function kept(instance: any, key: any): boolean
		if DERIVED[key] or type(key) ~= "string" then
			return false
		end
		local member = instance._c.members[key]
		return type(member) == "table" and member.prop ~= nil and member.name == key
	end

	local function add(instance: any, later: { any })
		if numbers[instance] or NOT[instance._c.name] or plain(instance) then
			return
		end
		local parent = instance._p.Parent
		local above = parent and numbers[parent]
		if not above then
			return
		end
		count += 1
		local number = count
		numbers[instance] = number
		if instance._c.name == "Model" and I.findChild(instance, "Humanoid") then
			bodies[instance] = false
		end
		local properties, attributes, tags = {}, {}, {}
		for key, value in instance._p do
			if kept(instance, key) and key ~= "Name" then
				if I.isInstance(value) then
					table.insert(later, { instance, key })
				else
					properties[key] = W.pack(value, numberOf)
				end
			end
		end
		if instance._c.isa.BasePart then
			properties.CFrame = W.pack(instance.CFrame, numberOf)
			if not instance.Anchored and not bodyOf(instance) then
				loose[instance] = instance.CFrame
			end
		end
		for name, value in instance._a or {} do
			attributes[name] = W.pack(value, numberOf)
		end
		for tag in instance._t or {} do
			table.insert(tags, tag)
		end
		table.sort(tags)
		say({ "+", number, instance._c.name, instance._p.Name, above, properties, attributes, tags })
		for _, child in table.clone(instance._k) do
			add(child, later)
		end
	end
	local function arrive(instance: any)
		local later = {}
		add(instance, later)
		for _, pair in later do
			property(pair[1], pair[2])
		end
		local function settle(each: any)
			local list = owed[each]
			if list and numbers[each] then
				owed[each] = nil
				for _, pair in list do
					if numbers[pair[1]] and rawget(pair[1]._p, pair[2]) == each then
						property(pair[1], pair[2])
					end
				end
			end
			for _, child in each._k do
				settle(child)
			end
		end
		if next(owed) then
			settle(instance)
		end
	end
	local function forget(instance: any)
		if numbers[instance] then
			numbers[instance], bodies[instance], loose[instance], moved[instance] = nil, nil, nil, nil
			for _, child in instance._k do
				forget(child)
			end
		end
	end

	-- ── what changes ────────────────────────────────────────────────────────

	I.heard = function(instance: any, key: string)
		if not running then
			return
		end
		local number = numbers[instance]
		if key == "Parent" then
			local parent = instance._p.Parent
			if not number then
				if parent and numbers[parent] then
					arrive(instance)
				end
			elseif not parent or not numbers[parent] then
				say({ "-", number })
				forget(instance)
			else
				say({ "m", number, numbers[parent] })
			end
		elseif not number then
			return
		elseif key == "CFrame" then
			moved[instance] = true
		elseif key == "Anchored" and not instance.Anchored and not bodyOf(instance) then
			loose[instance] = instance.CFrame
			property(instance, key)
		elseif kept(instance, key) then
			property(instance, key)
		end
	end
	I.heardAttribute = function(instance: any, name: string, value: any)
		local number = running and numbers[instance]
		if number then
			say({ "a", number, name, W.pack(value, numberOf) })
		elseif running and instance._g and mapOf(instance) then
			I.heard(instance, "Parent") -- a piece of the map that says something from now on
		end
	end
	I.heardTag = function(instance: any, tag: string, on: boolean)
		local number = running and numbers[instance]
		if number then
			say({ "g", number, tag, on })
		elseif running and instance._g and mapOf(instance) then
			I.heard(instance, "Parent")
		end
	end

	local function rounded(frame: any): { number }
		local out = { frame:GetComponents() }
		for i, value in out do
			out[i] = math.round(value * 1000) / 1000
		end
		return out
	end
	local due = 0
	local function where()
		for model, last in bodies do
			local root = I.findChild(model, "HumanoidRootPart")
			if root then
				local frame = root.CFrame
				if
					last == false
					or vector.magnitude(frame.Position - last.Position) > 0.05
					or vector.dot(frame.LookVector, last.LookVector) < 0.999
				then
					bodies[model] = frame
					local speed = root.AssemblyLinearVelocity
					say({ "c", numbers[model], rounded(frame), { speed.X, speed.Y, speed.Z } })
				end
			end
		end
		for part in moved do
			if numbers[part] and not loose[part] and not bodyOf(part) then
				say({ "c", numbers[part], rounded(part.CFrame) })
			end
		end
		table.clear(moved)
		for part, last in loose do
			local frame = part.CFrame
			if vector.magnitude(frame.Position - last.Position) > 0.05 then
				loose[part] = frame
				say({ "c", numbers[part], rounded(frame) })
			end
		end
	end

	-- ── what is said ────────────────────────────────────────────────────────

	local function packed(args: any): { any }
		local out = {}
		for i = 1, args.n do
			local value = W.pack(args[i], numberOf)
			if value == nil then
				value = { ["$"] = "nil", v = { T.typeof(args[i]) } }
			end
			out[i] = value
		end
		return out
	end
	G.onSend = function(to: any, name: string, args: any)
		if running and to == client then
			say({ "r", name, args.n, packed(args) })
		end
	end
	G.onFire = function(from: any, name: string, args: any)
		if running and from == client then
			say({ "s", name, args.n, packed(args) })
		end
	end
	G.onAnswer = function(to: any, name: string, answer: any)
		if running and to == client then
			say({ "f", name, W.pack(answer, numberOf) })
		end
	end

	-- ── from when to when ───────────────────────────────────────────────────

	local wanted = options.of or "Ana"
	local before = G.join
	G.join = function(name: string, given: any)
		if name ~= wanted or running then
			return before(name, given)
		end
		running = true
		put({ "tape", 1, S.epoch, S.now, name })
		for _, service in ROOTS do
			count += 1
			numbers[G.services[service]] = count
			local attributes = {}
			for key, value in G.services[service]._a or {} do
				attributes[key] = W.pack(value, numberOf)
			end
			say({ "service", count, service, attributes })
		end
		for _, service in ROOTS do
			for _, child in table.clone(G.services[service]._k) do
				if child._p.Name ~= "Shared" and child._p.Name ~= "FadingLightNet" then
					arrive(child)
				end
			end
		end
		-- The player is made in there; what the server sends in the same breath has to find its way here.
		G.onJoined = function(made)
			client = made
			G.onJoined = nil
		end
		return before(name, given)
	end
	local late = S.phases.late
	S.phases.late = function(dt)
		if late then
			late(dt)
		end
		if running and S.now >= due then
			due = S.now + every
			where()
		end
	end

	local X = { numbers = numbers }
	--[[ What the other side says with its numbers, as this side's instances: for live.luau. ]]
	function X.unpack(value: any): any
		local back = {}
		for instance, number in numbers do
			back[number] = instance
		end
		return W.unpack(value, back)
	end
	function X.pack(value: any): any
		return W.pack(value, numberOf)
	end
	function X.write()
		if not running then
			print("TAPE nobody called " .. wanted .. " has joined")
			return
		end
		say({ "end" })
		writefile(options.tape, table.concat(lines, "\n") .. "\n")
		print(string.format("TAPE %s: %d lines, %.0f s of %s", options.tape, #lines, S.now, wanted))
	end
	return X
end
