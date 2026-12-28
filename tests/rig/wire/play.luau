--[[
	play — a tape (wire/tape.luau) put into the client's world: what the server made, changed and took away, where the
	bodies are, and every remote, each at its time.

		local wire = play(E, readfile(tape))
		wire.start()       -- what was there when the player came; then E.boot() while the tape runs on
		wire.now()         -- seconds of the server's clock
		wire.done()        -- the tape is over
		wire.onRemote = function(name, args) end      -- just after it has been heard
		wire.unheard       -- remote -> how often it came with nobody there to hear it

	A remote that comes before anybody listens waits for the first who does, as in Roblox.
]]

return function(E: any, text: any)
	local T, S, I, A = E.T, E.S, E.I, E.A
	local W =
		loadchunk(assert(readfile(E.rig .. "/wire/values.luau")), "=tests/rig/wire/values.luau")()(T, E.Enum)
	-- A tape's text, or the lines themselves while they are still being made (wire/live.luau).
	local lines = if type(text) == "table" then text else string.split(text, "\n")
	assert(#lines > 0, "an empty tape")
	local function read(line: any): any
		return if type(line) == "table" then line else jsondecode(line)
	end
	local head = read(lines[1])
	assert(head[1] == "tape", "this is no tape")
	local X: any =
		{ unheard = {}, heard = {}, sent = {}, name = head[5], answers = {}, troubles = {}, epoch = head[3] }
	X.numbers = {} :: { [any]: number }
	function X.pack(value: any): any
		return W.pack(value, function(instance)
			return X.numbers[instance]
		end)
	end
	function X.unpack(value: any): any
		return W.unpack(value, X.by)
	end
	local by: { [number]: any } = {}
	X.by = by
	local at = 2 -- the next line
	local clock0 = head[4]
	local time = clock0 -- of the line that was read last
	local waiting: { [string]: { any } } = {}

	local function trouble(what: string)
		X.troubles[what] = (X.troubles[what] or 0) + 1
	end

	-- What a RemoteFunction gives back is known before it is asked.
	for _, line in if type(text) == "table" then {} else lines do
		if string.sub(line, 1, 4) == '["f"' then
			local entry = jsondecode(line)
			X.answers[entry[2]] = X.answers[entry[2]] or entry[3]
		end
	end

	local function set(instance: any, key: string, packed: any)
		local member = instance._c.members[key]
		if type(member) ~= "table" then
			return
		end
		local value = W.unpack(packed, by)
		if instance == E.me and key == "Character" then
			value = value
		end
		if instance._c.name == "Player" and key == "Character" then
			local old = instance._p.Character
			if old == value then
				return
			end
			if old then
				I.raise(instance, "CharacterRemoving", old)
			end
			I.put(instance, "Character", value)
			if value then
				I.raise(instance, "CharacterAdded", value)
				I.raise(instance, "CharacterAppearanceLoaded", value)
			end
			return
		end
		if member.readOnly then
			I.put(instance, key, value)
			return
		end
		local ok = pcall(function()
			instance[key] = value
		end)
		if not ok then
			I.put(instance, key, value)
		end
	end

	local DO: { [string]: (any) -> () } = {}
	DO.service = function(e)
		local service = E.service(e[3])
		by[e[2]] = service
		X.numbers[service] = e[2]
		for name, value in e[4] do
			service:SetAttribute(name, W.unpack(value, by))
		end
	end
	DO["+"] = function(e)
		local number, class, name, above = e[2], e[3], e[4], by[e[5]]
		if not above then
			return
		end
		local made
		if class == "Player" then
			local id = e[6].UserId
			if name == X.name then
				made = E.me
				made._p.Name = name
				made._p.DisplayName = e[6].DisplayName or name
				I.put(made, "UserId", id)
			else
				made = E.addPlayer(name, id, e[6].DisplayName or name)
			end
		else
			if not X.running then
				-- What both sides have out of the project itself.
				local own = I.findChild(above, name)
				if own and own._c.name == class and not table.find(X.bound or {}, own) then
					made = own
				end
			end
			made = made or I.make(class, nil, name)
		end
		by[number] = made
		X.numbers[made] = number
		for key, value in e[6] do
			set(made, key, value)
		end
		for key, value in e[7] do
			made:SetAttribute(key, W.unpack(value, by))
		end
		for _, tag in e[8] do
			made:AddTag(tag)
		end
		-- Its children come in the lines after it: they are put in where it stands already, as Roblox does it.
		if made._p.Parent ~= above then
			I.setParent(made, above)
		end
	end
	DO["-"] = function(e)
		local gone = by[e[2]]
		if not gone or gone == E.me then
			return
		end
		if gone._c.name == "Player" then
			I.raise(E.service("Players"), "PlayerRemoving", gone)
			local index = table.find(E.players, gone)
			if index then
				table.remove(E.players, index)
			end
		end
		gone:Destroy()
		by[e[2]] = nil
	end
	DO.p = function(e)
		local instance = by[e[2]]
		if instance and not instance._dead then
			set(instance, e[3], e[4])
		end
	end
	DO.a = function(e)
		local instance = by[e[2]]
		if instance and not instance._dead then
			instance:SetAttribute(e[3], W.unpack(e[4], by))
		end
	end
	DO.g = function(e)
		local instance = by[e[2]]
		if instance and not instance._dead then
			if e[4] then
				instance:AddTag(e[3])
			else
				instance:RemoveTag(e[3])
			end
		end
	end
	DO.m = function(e)
		local instance, above = by[e[2]], by[e[3]]
		if instance and above and not instance._dead then
			I.setParent(instance, above)
		end
	end
	DO.c = function(e)
		local instance = by[e[2]]
		if not instance or instance._dead then
			return
		end
		local frame = T.CFrame.new(table.unpack(e[3]))
		if instance._c.isa.BasePart then
			instance.CFrame = frame
			return
		end
		local root = I.findChild(instance, "HumanoidRootPart")
		if root then
			-- (Straightened: the tape has three places of each number, and a turn that is a little long grows with every step.)
			frame = frame:Orthonormalize()
			instance:PivotTo(
				(frame * root.CFrame:Orthonormalize():Inverse() * instance:GetPivot()):Orthonormalize()
			)
			root.CFrame = frame
			if e[4] then
				I.put(root, "AssemblyLinearVelocity", T.Vector3.new(table.unpack(e[4])))
				local humanoid = I.findChild(instance, "Humanoid")
				local flat = T.Vector3.new(e[4][1], 0, e[4][3])
				if humanoid then
					I.put(
						humanoid,
						"MoveDirection",
						if flat.Magnitude > 0.5 then flat.Unit else T.Vector3.zero
					)
				end
			end
		end
	end
	local function listened(name: string): (any, boolean)
		local remote = I.findChild(E.net, name)
		if not remote then
			return nil, false
		end
		local signal = rawget(remote._p, "OnClientEvent")
		return remote, signal ~= nil and #signal._list > 0
	end
	local function deliver(name: string, remote: any, args: any)
		X.heard[name] = (X.heard[name] or 0) + 1
		I.raise(remote, "OnClientEvent", table.unpack(args, 1, args.n))
		S.drain()
		if X.onRemote then
			X.onRemote(name, args)
		end
	end
	DO.r = function(e)
		local name = e[2]
		local args = { n = e[3] }
		for i = 1, e[3] do
			args[i] = W.unpack(e[4][i], by)
		end
		local remote, heard = listened(name)
		if not remote then
			trouble("the client has no remote named " .. name)
		elseif heard then
			deliver(name, remote, args)
		else
			waiting[name] = waiting[name] or {}
			table.insert(waiting[name], args)
			X.unheard[name] = (X.unheard[name] or 0) + 1
		end
	end
	DO.s = function(e)
		X.sent[e[2]] = (X.sent[e[2]] or 0) + 1
	end

	--[[ Everything that has happened up to a time of the server's. ]]
	local function upTo(limit: number)
		while at <= #lines and lines[at] ~= "" do
			local e = read(lines[at])
			if e[1] == "t" then
				if e[2] > limit + 1e-6 then
					return
				end
				time = e[2]
			elseif DO[e[1]] then
				DO[e[1]](e)
			end
			at += 1
		end
	end
	function X.now(): number
		return clock0 + S.now
	end
	function X.at(): number
		return time
	end
	function X.done(): boolean
		return at > #lines or lines[at] == ""
	end
	function X.start()
		-- The same clock on both sides, or every countdown is wrong.
		S.epoch = head[3] + clock0
		for name, answer in X.answers do
			E.answers[name] = W.unpack(answer, by)
		end
		upTo(clock0)
		X.running = true
		local before = S.phases.input
		S.phases.input = function(dt)
			if X.ahead then
				X.ahead(clock0 + S.now) -- live: the server first
			end
			upTo(clock0 + S.now)
			for name, list in waiting do
				local remote, heard = listened(name)
				if heard then
					waiting[name] = nil
					X.unheard[name] = nil
					for _, args in list do
						deliver(name, remote, args)
					end
				end
			end
			if before then
				before(dt)
			end
		end
	end
	return X
end
