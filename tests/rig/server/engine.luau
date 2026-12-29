--[[
	engine — a server: the tree of the place, its services, its players, and the switches a scenario may turn.

	    local G = loadchunk(readfile(rig .. "/server/engine.luau"), ...)()(core, rig, config)
	    G.start()         -- a new place, src/server/init.server.lua runs
	    G.step()          -- one frame
	    G.join(name, options)   -- a player, and the client that stands for their machine
	    G.stop()          -- everybody leaves, BindToClose runs

	What is written here is only what a server does and a client does not. The world and its physics are in
	world.luau and physics.luau, everything outside a server in cloud.luau.
]]

return function(core: any, rig: string, config: any)
	local T, A, S, I, P, E, V = core.T, core.A, core.S, core.I, core.P, core.E, core.V
	local G: any = { config = config, core = core, clients = {}, seenByServer = {} }

	local function part(name: string)
		local path = rig .. "/server/" .. name .. ".luau"
		local f, message = loadchunk(assert(readfile(path), path), "=tests/rig/server/" .. name .. ".luau")
		assert(f, message)
		return f()
	end
	local W = part("world")(core)
	local F = part("physics")(core, W)
	local X = part("cloud")(core)
	local N = part("path")(core, W)
	local newBody = part("avatar")(core)
	G.W, G.F, G.X, G.N, G.newBody = W, F, X, N, newBody

	S.hz = config.hz or 20
	S.deferred = config.signals == "deferred"
	V.isStudio = config.studio == true
	T.randomSeed = (config.seed or 1) * 7919
	X.dataDown = config.datastore == "down"
	X.memoryDown = config.memorystore == "down"
	if config.teleport then
		X.teleport = config.teleport
	end
	G.ping = tonumber(config.ping) or 0.05 -- seconds one way

	-- ── services ────────────────────────────────────────────────────────────

	local SERVICES = {
		"Workspace",
		"Players",
		"Lighting",
		"ReplicatedFirst",
		"ReplicatedStorage",
		"ServerScriptService",
		"ServerStorage",
		"StarterGui",
		"StarterPack",
		"StarterPlayer",
		"SoundService",
		"Teams",
		"Chat",
		"TextChatService",
		"RunService",
	}
	local function serviceOf(name: string): any
		local found = G.services[name]
		if found then
			return found
		end
		local class = A.class(name)
		if not class or not class.service then
			return nil
		end
		found = I.make(name, nil, name)
		G.services[name] = found
		I.setParent(found, G.game)
		I.rare(found).locked = true
		return found
	end
	A.define("ServiceProvider", {
		GetService = function(_, name)
			if type(name) ~= "string" then
				error("Argument 1 missing or nil", 2)
			end
			local service = serviceOf(name)
			if not service then
				error(string.format("'%s' is not a valid Service name", name), 2)
			end
			return service
		end,
		FindService = function(_, name)
			return G.services[name]
		end,
	})
	A.define("DataModel", {
		BindToClose = function(_, f)
			table.insert(G.closing, f)
		end,
		IsLoaded = function()
			return true
		end,
		Workspace = {
			get = function()
				return G.services.Workspace
			end,
		},
		workspace = {
			get = function()
				return G.services.Workspace
			end,
		},
	})
	A.define("Workspace", {
		GetServerTimeNow = function()
			return S.epoch + S.now
		end,
		GetRealPhysicsFPS = function()
			return 60
		end,
		DistributedGameTime = {
			get = function()
				return S.now
			end,
		},
		CurrentCamera = {
			get = function(self)
				return self:FindFirstChildOfClass("Camera")
			end,
		},
		Terrain = {
			get = function(self)
				return self:FindFirstChildOfClass("Terrain")
			end,
		},
	})
	A.define("Lighting", {
		TimeOfDay = {
			get = function(self)
				local t = self.ClockTime
				return string.format("%02d:%02d:%02d", t // 1, t * 60 % 60 // 1, t * 3600 % 60 // 1)
			end,
			set = function(self, value)
				local h, m, s = string.match(value, "(%d+):?(%d*):?(%d*)")
				self.ClockTime = (tonumber(h) or 0) + (tonumber(m) or 0) / 60 + (tonumber(s) or 0) / 3600
			end,
		},
		GetMinutesAfterMidnight = function(self)
			return self.ClockTime * 60
		end,
		SetMinutesAfterMidnight = function(self, minutes)
			self.ClockTime = minutes / 60 % 24
		end,
		GetSunDirection = function(self)
			local a = (self.ClockTime - 6) / 24 * 2 * math.pi
			return vector.normalize(vector.create(math.cos(a), math.sin(a), 0.3))
		end,
		GetMoonDirection = function(self)
			return -self:GetSunDirection()
		end,
	})
	A.define("ParticleEmitter", {
		Emit = function() end,
		Clear = function() end,
	})
	A.define("Trail", { Clear = function() end })
	A.define("Beam", { SetTextureOffset = function() end })
	A.define("GuiService", {
		IsTenFootInterface = function()
			return false
		end,
	})
	A.define("ForceField", {})
	local function copyDescription(description: any): any
		return if description then description:Clone() else I.make("HumanoidDescription")
	end
	local function applied(self): any
		local own = self:FindFirstChildOfClass("HumanoidDescription")
		return own and own:Clone()
	end
	local function apply(self, description)
		S.sleep(X.avatarDelay)
		local own = self:FindFirstChildOfClass("HumanoidDescription")
		if own then
			own:Destroy()
		end
		local copy = description:Clone()
		copy.Name = "HumanoidDescription"
		copy.Parent = self
	end
	A.define("Humanoid", {
		GetAppliedDescription = applied,
		ApplyDescription = apply,
		ApplyDescriptionAsync = apply,
		ApplyDescriptionReset = apply,
		ApplyDescriptionResetAsync = apply,
	})

	-- ── players ─────────────────────────────────────────────────────────────

	local function playersOf(): { any }
		local list = {}
		for _, child in G.services.Players._k do
			if child._c.name == "Player" then
				table.insert(list, child)
			end
		end
		return list
	end
	local function playerOf(model: any): any
		if model then
			for _, player in playersOf() do
				if rawget(player._p, "Character") == model then
					return player
				end
			end
		end
		return nil
	end
	F.playerOf = playerOf
	local function description(_, id)
		S.sleep(X.avatarDelay)
		if X.avatarsDown == true or (type(X.avatarsDown) == "function" and X.avatarsDown(id)) then
			error("HTTP 429 (Too Many Requests)", 0)
		end
		local d = I.make("HumanoidDescription")
		d.HeadColor = T.Color3.fromRGB(200 + id % 50, 160, 120)
		d.Shirt = 100000 + id % 1000
		d.Pants = 200000 + id % 1000
		return d
	end
	local function modelFrom(_, from, _rig)
		S.sleep(X.avatarDelay)
		if X.avatarsDown == true then
			error("HTTP 500 (Internal Server Error)", 0)
		end
		return newBody("Player", T.CFrame.new(0, 3, 0), copyDescription(from))
	end
	-- ── bans: what stays at Roblox from one server to the next ──
	X.bans = {} :: { [number]: any } -- userId -> { ends, duration, told, private, universe, sparesOthers }
	X.banCalls = {} :: { any }
	X.banning = true -- Players.BanningEnabled, which is on unless somebody has switched it off in Studio
	X.banDown = false :: any -- true, or the words Roblox throws
	X.banDelay = 0.3
	X.banKicks = true -- false: Roblox takes the ban and is slow to put them out
	local BAN_KEYS = {
		UserIds = true,
		ApplyToUniverse = true,
		Duration = true,
		DisplayReason = true,
		PrivateReason = true,
		ExcludeAltAccounts = true,
	}
	local function banApi(name: string)
		if V.isStudio then
			error("Players:" .. name .. "() is not supported in Studio", 0)
		elseif not X.banning then
			error("Players:" .. name .. "() failed: Players.BanningEnabled is not enabled for this place", 0)
		elseif X.banDown then
			S.sleep(X.banDelay)
			error(if type(X.banDown) == "string" then X.banDown else "HTTP 500 (Internal Server Error)", 0)
		end
	end
	local function banIds(name: string, how: any): { number }
		local ids = type(how) == "table" and how.UserIds
		if type(ids) ~= "table" or #ids == 0 or #ids > 50 then
			error("Players:" .. name .. "(): UserIds must be an array of 1 to 50 ids", 0)
		end
		for _, id in ids do
			if type(id) ~= "number" or id % 1 ~= 0 or id <= 0 then
				error("Players:" .. name .. "(): invalid UserId", 0)
			end
		end
		return ids
	end
	-- What keeps somebody out: a ban of their own, or one of an account Roblox knows to be theirs as well.
	local function banOf(id: number, others: { number }?): any
		local own = X.bans[id]
		if own and own.ends > S.os.time() then
			return own
		end
		for _, other in others or {} do
			local ban = X.bans[other]
			if ban and not ban.sparesOthers and ban.ends > S.os.time() then
				return ban
			end
		end
		return nil
	end
	A.define("Players", {
		GetPlayers = function()
			return playersOf()
		end,
		GetPlayerFromCharacter = function(_, model)
			return playerOf(model)
		end,
		GetPlayerByUserId = function(_, id)
			for _, player in playersOf() do
				if player.UserId == id then
					return player
				end
			end
			return nil
		end,
		GetHumanoidDescriptionFromUserId = description,
		GetHumanoidDescriptionFromUserIdAsync = description,
		CreateHumanoidModelFromDescription = modelFrom,
		CreateHumanoidModelFromDescriptionAsync = modelFrom,
		CreateHumanoidModelFromUserId = function(self, id)
			return modelFrom(self, description(self, id))
		end,
		GetNameFromUserIdAsync = function(_, id)
			S.sleep(0.1)
			if X.usersDown then
				error("HTTP 500 (Internal Server Error)", 0)
			end
			return X.nameOf(id)
		end,
		GetUserIdFromNameAsync = function(_, name)
			S.sleep(0.1)
			if X.usersDown == true then
				error("HTTP 500 (Internal Server Error)", 0)
			end
			-- Capital letters make no difference to Roblox.
			for id, known in X.names do
				if string.lower(known) == string.lower(name) then
					return id
				end
			end
			error("Players:GetUserIdFromNameAsync() failed: Unknown user", 0)
		end,
		--[[ The ban API. It throws for everything it will not have, and in Studio in any case. Whether it is on is a
		     property a script can neither read nor write (`BanningEnabled`): here it is X.banning. ]]
		BanAsync = function(_, how)
			banApi("BanAsync")
			local ids = banIds("BanAsync", how)
			local duration, told, private = how.Duration, how.DisplayReason, how.PrivateReason
			if type(duration) ~= "number" or duration % 1 ~= 0 or (duration <= 0 and duration ~= -1) then
				error("Duration must be a positive integer or -1", 0)
			elseif type(told) ~= "string" or #told > 400 then
				error("DisplayReason must be a string of at most 400 characters", 0)
			elseif type(private) ~= "string" or #private > 1000 then
				error("PrivateReason must be a string of at most 1000 characters", 0)
			end
			for key in how do
				if not BAN_KEYS[key] then
					error("Unexpected key in the ban configuration: " .. tostring(key), 0)
				end
			end
			S.sleep(X.banDelay)
			for _, id in ids do
				X.bans[id] = {
					ends = if duration < 0 then math.huge else S.os.time() + duration,
					duration = duration,
					told = told,
					private = private,
					universe = how.ApplyToUniverse ~= false,
					sparesOthers = how.ExcludeAltAccounts == true,
				}
				table.insert(X.banCalls, { what = "Ban", id = id, how = X.bans[id], at = S.now })
				-- Roblox puts them out by itself, from every server.
				for _, client in table.clone(G.clients) do
					if client.userId == id and X.banKicks then
						client.kicked = told
						S.task.defer(function()
							G.leave(client)
						end)
					end
				end
			end
		end,
		UnbanAsync = function(_, how)
			banApi("UnbanAsync")
			local ids = banIds("UnbanAsync", how)
			S.sleep(X.banDelay)
			for _, id in ids do
				X.bans[id] = nil
				table.insert(X.banCalls, { what = "Unban", id = id, at = S.now })
			end
		end,
		GetUserThumbnailAsync = function(_, id)
			S.sleep(0.1)
			return "rbxthumb://type=AvatarHeadShot&id=" .. id .. "&w=150&h=150", true
		end,
		NumPlayers = {
			get = function()
				return #playersOf()
			end,
		},
		MaxPlayers = { default = 8 },
	})
	A.class("Players").childAdded = function(self, child)
		if child._c.name == "Player" then
			I.raise(self, "PlayerAdded", child)
		end
	end

	local function spawnPlace(): any
		for _, item in G.services.Workspace:GetDescendants() do
			if item._c.name == "SpawnLocation" and item.Enabled then
				return item.CFrame * T.CFrame.new(0, item.Size.Y / 2 + 3, 0)
			end
		end
		return T.CFrame.new(0, 60, 0)
	end
	local function removeCharacter(player: any)
		local old = rawget(player._p, "Character")
		if old then
			if not old._dead then
				I.raise(player, "CharacterRemoving", old)
				old:Destroy()
			end
			I.put(player, "Character", nil)
		end
	end
	local function loadCharacter(player: any, worn: any?)
		if not player.Parent then
			error("Player:LoadCharacter can only be called when Player is in the world", 3)
		end
		S.sleep(G.bodyDelay or 0.15)
		if not player.Parent then
			return
		end
		removeCharacter(player)
		local starter = G.services.StarterPlayer
		local body = newBody(player.Name, spawnPlace(), worn)
		local humanoid = body:FindFirstChildOfClass("Humanoid")
		humanoid.DisplayName = player.DisplayName
		humanoid.WalkSpeed = starter.CharacterWalkSpeed
		humanoid.JumpPower = starter.CharacterJumpPower
		humanoid.JumpHeight = starter.CharacterJumpHeight
		humanoid.UseJumpPower = starter.CharacterUseJumpPower
		-- Roblox puts these in when the place has none of its own.
		local health = I.make("Script", body, "Health")
		I.rare(health).source = ""
		local animate = I.make("LocalScript", body, "Animate")
		I.rare(animate).source = ""
		I.put(player, "Character", body)
		I.setParent(body, G.services.Workspace)
		F.stateOf(humanoid).player = player
		I.raise(player, "CharacterAdded", body)
		S.task.delay(0.3, function()
			if player.Parent and player.Character == body then
				I.raise(player, "CharacterAppearanceLoaded", body)
			end
		end)
	end
	A.define("Player", {
		LoadCharacter = function(self)
			loadCharacter(self)
		end,
		LoadCharacterAsync = function(self)
			loadCharacter(self)
		end,
		LoadCharacterWithHumanoidDescription = function(self, worn)
			loadCharacter(self, worn)
		end,
		LoadCharacterWithHumanoidDescriptionAsync = function(self, worn)
			loadCharacter(self, worn)
		end,
		GetJoinData = function(self)
			return X.copy(self._b.joinData or {})
		end,
		Kick = function(self, message)
			self._b.kicked = message or ""
			S.task.defer(function()
				G.leave(self._b)
			end)
		end,
		GetNetworkPing = function()
			return G.ping
		end,
		HasAppearanceLoaded = function(self)
			return self.Character ~= nil
		end,
		DistanceFromCharacter = function(self, point)
			local body = self.Character
			local root = body and body:FindFirstChild("HumanoidRootPart")
			return if root then vector.magnitude(root.Position - point) else 0
		end,
		GetMouse = function()
			error("GetMouse can only be called from a LocalScript", 2)
		end,
		IsFriendsWith = function(self, id)
			S.sleep(0.1)
			return self._b.friends ~= nil and self._b.friends[id] == true
		end,
		IsFriendsWithAsync = function(self, id)
			S.sleep(0.1)
			return self._b.friends ~= nil and self._b.friends[id] == true
		end,
		IsInGroup = function()
			return false
		end,
		GetRankInGroup = function()
			return 0
		end,
		GetRankInGroupAsync = function()
			return 0
		end,
	})

	-- ── remotes ─────────────────────────────────────────────────────────────

	local mail: { any } = {} -- what is on its way, in order

	--[[ Whether a client has an instance: what lies in the server's own folders, or nowhere, it does not. ]]
	local function seen(instance: any): boolean
		if not instance._g then
			return false
		end
		local at = instance
		while at do
			local name = at._c.name
			if name == "ServerStorage" or name == "ServerScriptService" then
				return false
			end
			at = rawget(at._p, "Parent")
		end
		return true
	end
	G.seen = seen

	local function send(remote: any, player: any, ...)
		if not I.isInstance(player) or player._c.name ~= "Player" then
			error("FireClient: player argument must be a Player object", 3)
		end
		local client = player._b
		if not client or client.gone then
			return
		end
		local args = table.pack(V.wire(seen, ...))
		if remote._c.name == "UnreliableRemoteEvent" then
			local size = 0
			for i = 1, args.n do
				size += V.sizeOf(args[i])
			end
			if size > 900 then
				E.warn(
					string.format(
						"UnreliableRemoteEvent %s: %d bytes are more than the 900 it may have; it is dropped",
						remote.Name,
						size
					)
				)
				return
			end
		end
		if G.onSend then -- the wire (wire/tape.luau)
			G.onSend(client, remote.Name, args)
		end
		table.insert(mail, { at = S.now + G.ping, client = client, name = remote.Name, args = args })
	end
	local function hear(remote: any, player: any, args: any)
		I.raise(remote, "OnServerEvent", player, table.unpack(args, 1, args.n))
	end
	for _, class in { "RemoteEvent", "UnreliableRemoteEvent" } do
		A.define(class, {
			FireClient = function(self, player, ...)
				send(self, player, ...)
			end,
			FireAllClients = function(self, ...)
				for _, player in playersOf() do
					send(self, player, ...)
				end
			end,
			FireServer = function()
				error("FireServer can only be called from the client", 2)
			end,
		})
	end
	A.define("RemoteFunction", {
		InvokeServer = function()
			error("InvokeServer can only be called from the client", 2)
		end,
		InvokeClient = function(self, player, ...)
			local f = player._b and player._b.answers[self.Name]
			S.sleep(G.ping * 2)
			if not f then
				error("the client has no answer for " .. self.Name, 2)
			end
			return V.wire(seen, f(V.wire(seen, ...)))
		end,
	})
	local function deliver()
		if #mail == 0 then
			return
		end
		local due, later = {}, {}
		for _, letter in mail do
			table.insert(if letter.at <= S.now + 1e-9 then due else later, letter)
		end
		mail = later
		for _, letter in due do
			if letter.remote then
				if not letter.client.gone then
					hear(letter.remote, letter.client.player, letter.args)
				end
			elseif not letter.client.gone then
				local client = letter.client
				client.last[letter.name] = letter.args
				client.count[letter.name] = (client.count[letter.name] or 0) + 1
				client.at[letter.name] = S.now
				for _, f in client.handlers[letter.name] or {} do
					S.call(f, table.unpack(letter.args, 1, letter.args.n))
				end
			end
		end
	end

	-- ── clients ─────────────────────────────────────────────────────────────

	local function net(): any
		return G.services.ReplicatedStorage:FindFirstChild("FadingLightNet")
	end
	local function remoteNamed(name: string): any
		local folder = net()
		local remote = folder and folder:FindFirstChild(name, true)
		if not remote then
			error("no remote called " .. name, 3)
		end
		return remote
	end
	G.remote = remoteNamed
	--[[ The names of the remotes a client can fire and the server listens to. Not those that only somebody hears who
	     listens to every remote there is (Security/GateService, which counts): what all of them have is nobody's answer. ]]
	function G.listeners(): { string }
		local out, heard, least = {}, {}, math.huge
		for _, remote in net():GetDescendants() do
			if remote:IsA("RemoteEvent") or remote:IsA("UnreliableRemoteEvent") then
				local signal = rawget(remote._p, "OnServerEvent")
				heard[remote.Name] = signal and #signal._list or 0
				least = math.min(least, heard[remote.Name])
			end
		end
		for name, count in heard do
			if count > least then
				table.insert(out, name)
			end
		end
		table.sort(out)
		return out
	end

	local nextId = 1000
	--[[
		A player joins. `options`: userId, displayName, joinData (TeleportData, SourcePlaceId ...), quiet = true for
		a client that never finishes loading, load = seconds until it has, friends = { [userId] = true }, others =
		{ userId } the accounts Roblox knows to be the same person's. Whoever is banned does not get in: no Player is
		made, and what comes back is a client that is gone, with `refused` the words Roblox shows.
	]]
	function G.join(name: string, options: any?): any
		options = options or {}
		nextId += 1
		local id = options.userId or X.idOf and X.idOf[name] or nextId
		X.idOf = X.idOf or {}
		X.idOf[name] = id
		X.names[id] = name
		local banned = banOf(id, options.others)
		if banned then
			return {
				gone = true,
				refused = banned.told,
				name = name,
				userId = id,
				last = {},
				count = {},
				at = {},
			}
		end
		local player = I.make("Player", nil, name)
		I.put(player, "UserId", id)
		I.put(player, "DisplayName", options.displayName or name)
		I.put(player, "AccountAge", options.accountAge or 400)
		I.put(player, "LocaleId", "en-us")
		local client: any = {
			player = player,
			name = name,
			userId = id,
			last = {}, -- remote -> its last arguments, as an array with n
			count = {}, -- remote -> how often
			at = {}, -- remote -> when
			handlers = {},
			answers = {},
			joinData = options.joinData,
			friends = options.friends,
			gone = false,
			loaded = false,
			joinedAt = S.now,
		}
		player._b = client
		if G.onJoined then -- the wire
			G.onJoined(client)
		end
		for _, child in { "Backpack", "PlayerGui", "PlayerScripts", "StarterGear" } do
			I.make(child, player, child)
		end
		function client.on(remote: string, f: (...any) -> ())
			client.handlers[remote] = client.handlers[remote] or {}
			table.insert(client.handlers[remote], f)
		end
		function client.answer(remote: string, f: (...any) -> ...any)
			client.answers[remote] = f
		end
		function client.fire(remote: string, ...)
			if client.gone then
				return
			end
			local args = table.pack(V.wire(seen, ...))
			if G.onFire then -- the wire
				G.onFire(client, remote, args)
			end
			table.insert(
				mail,
				{ at = S.now + G.ping, client = client, remote = remoteNamed(remote), args = args }
			)
		end
		function client.invoke(remote: string, ...)
			local f = remoteNamed(remote)
			S.sleep(G.ping)
			local x = f._x
			if not x or not x.OnServerInvoke then
				error("nobody answers " .. remote, 2)
			end
			local result = table.pack(V.wire(seen, x.OnServerInvoke(player, V.wire(seen, ...))))
			if G.onAnswer then -- the wire
				G.onAnswer(client, remote, result[1])
			end
			S.sleep(G.ping)
			return table.unpack(result, 1, result.n)
		end
		function client.body(): any
			local body = player.Character
			return if body and body.Parent then body else nil
		end
		function client.root(): any
			local body = client.body()
			return body and body:FindFirstChild("HumanoidRootPart")
		end
		function client.humanoid(): any
			local body = client.body()
			return body and body:FindFirstChildOfClass("Humanoid")
		end
		table.insert(G.clients, client)
		I.setParent(player, G.services.Players)
		-- What init.client.lua does at the end of its boot.
		if not options.quiet then
			S.task.delay(options.load or 1.5, function()
				if not client.gone and net() then
					client.initial = client.invoke("RequestInitialState")
					client.loaded = true
				end
			end)
			if G.clientBoots then
				G.clientBoots(client)
			end
		end
		return client
	end

	function G.leave(client: any)
		if client.gone then
			return
		end
		client.gone = true
		local at = table.find(G.clients, client)
		if at then
			table.remove(G.clients, at)
		end
		local player = client.player
		I.raise(G.services.Players, "PlayerRemoving", player)
		S.drain()
		X.passSaid[player.UserId] = nil -- what Roblox remembers of their passes goes with their visit
		removeCharacter(player)
		player:Destroy()
	end
	X.onGone = function(player)
		G.leave(player._b)
	end

	-- ── the frame ───────────────────────────────────────────────────────────

	local function setPhases()
		local run = serviceOf("RunService")
		S.phases.input = deliver
		S.phases.preSimulation = function(dt)
			V.preSimulation(run, dt)
		end
		S.phases.physics = F.step
		S.phases.postSimulation = function(dt)
			V.postSimulation(run, dt)
		end
		local regen = 0
		S.phases.heartbeat = function(dt)
			V.stepTweens(dt)
			I.raise(run, "Heartbeat", dt)
			-- The "Health" script Roblox puts into a body: one part in a hundred a second.
			regen += dt
			if regen >= 1 then
				regen = 0
				for _, client in G.clients do
					local body = client.body()
					local humanoid = client.humanoid()
					if
						humanoid
						and I.findChild(body, "Health")
						and humanoid.Health > 0
						and humanoid.Health < humanoid.MaxHealth
					then
						humanoid.Health =
							math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth / 100)
					end
				end
			end
		end
	end
	G.step = S.step

	-- ── the place ───────────────────────────────────────────────────────────

	G.servers = 0
	G.furnish = nil :: ((any) -> ())? -- puts the owner's maps and models into a new place

	function G.start()
		G.servers += 1
		G.services, G.closing, G.clients = {}, {}, {}
		mail = {}
		W.reset()
		F.reset()
		N.reset()
		X.newServer()
		local game = I.newGame()
		G.game = game
		I.put(
			game,
			"JobId",
			if V.isStudio then "" else string.format("job-%d-%d", config.seed or 1, G.servers)
		)
		I.put(game, "PlaceId", if V.isStudio then 0 else 1234567)
		I.put(game, "GameId", if V.isStudio then 0 else 7654321)
		I.put(game, "PlaceVersion", 1)
		I.put(game, "PrivateServerId", config.private or "")
		for _, name in SERVICES do
			serviceOf(name)
		end
		local workspace = G.services.Workspace
		W.workspace = workspace
		I.make("Terrain", workspace, "Terrain")
		I.make("Camera", workspace, "Camera")
		E.root = config.tree
		P.mount(config.tree, serviceOf)
		if G.furnish then
			G.furnish(G)
		end
		setPhases()
		E.globals(game, workspace)
		if G.beforeBoot then
			G.beforeBoot(G)
		end
		for _, item in G.services.ServerScriptService:GetDescendants() do
			if item._c.name == "Script" and item.Enabled then
				E.run(item)
			end
		end
		S.drain()
	end

	--[[ The server shuts down: everybody goes, and what is bound to the close has thirty seconds. ]]
	function G.stop()
		for _, client in table.clone(G.clients) do
			G.leave(client)
		end
		local left = #G.closing
		for _, f in G.closing do
			S.task.spawn(function()
				local ok, message = xpcall(f, function(m)
					return tostring(m) .. "\n" .. debug.traceback()
				end)
				if not ok then
					S.report(message, "")
				end
				left -= 1
			end)
		end
		local ends = S.now + 30
		while left > 0 and S.now < ends do
			S.sleep(0)
		end
		S.reset()
	end

	--[[ A module of src/shared by its path, as the server has it. ]]
	function G.lib(path: string): any
		local at = G.services.ReplicatedStorage:FindFirstChild("Shared")
		for name in string.gmatch(path, "[^/]+") do
			at = at and at:FindFirstChild(name)
		end
		assert(at, "no src/shared/" .. path)
		return E.require(at)
	end
	--[[ A module of src/server by its path. ]]
	function G.module(path: string): any
		local at = G.services.ServerScriptService:FindFirstChild("Server")
		for name in string.gmatch(path, "[^/]+") do
			at = at and at:FindFirstChild(name)
		end
		assert(at, "no src/server/" .. path)
		return E.require(at)
	end

	return G
end
