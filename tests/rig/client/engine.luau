--[[
	engine — one player's machine: the core, the devices, Roblox's services and screens, and the game's own client
	in it, unmodified.

		local E = loadchunk(readfile(rig .. "/client/engine.luau"))()({ tree =, rig =, device =, options =, name = })
		E.boot()            -- runs src/client/init.client.lua until its banner stands
		E.run(seconds)      -- lets time pass
		E.hear(name, ...)   -- a remote arrives from the server
		E.sent              -- what the client sent, { name, args = { n =, ... }, at = }

	See README.md, "Screens".
]]

return function(setup)
	local rig, tree = setup.rig, setup.tree
	local function part(name: string)
		local path = `{rig}/client/{name}.luau`
		local f, message = loadchunk(assert(readfile(path), path), `=tests/rig/client/{name}.luau`)
		assert(f, message)
		return f()
	end

	local core = loadchunk(assert(readfile(rig .. "/core/init.luau")), "=tests/rig/core/init.luau")()(rig)
	local T, A, S, I = core.T, core.A, core.S, core.I
	local Enum = A.enums

	local E: any = {
		core = core,
		T = T,
		A = A,
		S = S,
		I = I,
		P = core.P,
		env = core.E,
		V = core.V,
		Enum = Enum,
		tree = tree,
		rig = rig,
		options = setup.options or {},
		device = table.clone(setup.device),
		sent = {} :: { any },
	}
	S.hz = tonumber(E.options.hz) or 30
	core.V.isServer = false
	core.V.isStudio = E.options.studio ~= nil and E.options.studio ~= "0"
	S.deferred = E.options.signals ~= "immediate"
	local device = E.device

	--[[ A.define counts for classes that are made afterwards. The core has made some already (Sound, Tween), so what
	     is defined here goes into those as well. ]]
	local define = A.define
	A.define = function(className: string, members)
		define(className, members)
		for _, class in A.classes do
			if class.isa[className] then
				for name, value in members do
					if type(value) == "function" then
						class.members[name] = value
					else
						local member = table.clone(class.members[name])
						for key, each in value do
							member[key] = each
						end
						class.members[name] = member
					end
				end
			end
		end
	end

	-- Old names Roblox still answers to, which the list of enums leaves out.
	for _, old in { { "KeyCode", "Unknown", "None" }, { "UserInputState", "Unknown", "None" } } do
		local items = (Enum :: any)[old[1]].items
		items[old[2]] = items[old[2]] or items[old[3]]
	end
	-- v["X"] with a name that is only known when it runs: Luau asks the metatable for that, Roblox answers it.
	local vectors = getmetatable(T.Vector3.zero :: any)
	if vectors and not pcall(function()
		return (T.Vector3.zero :: any)[string.upper("x")]
	end) then
		local others = vectors.__index
		vectors.__index = function(v, key)
			if key == "X" or key == "x" then
				return v.X
			elseif key == "Y" or key == "y" then
				return v.Y
			elseif key == "Z" or key == "z" then
				return v.Z
			end
			return others(v, key)
		end
	end
	-- An instance without any attribute answers nil. (core/instance.luau said false when this was written.)
	A.define("Instance", {
		GetAttribute = function(self, name: string)
			if type(name) ~= "string" then
				error("Argument 1 missing or nil", 2)
			end
			local own = self._a
			if own then
				return own[name]
			end
			return nil
		end,
	})

	-- ── the tree of the game ────────────────────────────────────────────────

	local game
	local services = {}
	function E.service(name: string)
		local known = services[name]
		if known then
			return known
		end
		local class = A.class(name)
		if not class or not (class.service or name == "Workspace") then
			error(string.format("'%s' is not a valid Service name", tostring(name)), 3)
		end
		known = I.make(name, nil, name)
		services[name] = known
		I.setParent(known, game)
		return known
	end

	-- ── small tools the other parts lean on ─────────────────────────────────

	function E.read(object, name: string)
		return object._p[name]
	end
	E.write = I.put
	function E.set(object, name: string, value)
		object[name] = value
	end
	E.emit = I.raise
	function E.make(class: string, values)
		local made = I.make(class)
		for name, value in values do
			rawset(made._p, name, value)
		end
		return made
	end
	function E.class(object): string
		return object._c.name
	end
	function E.isGui(object): boolean
		return object._c.isa.GuiObject == true
	end
	function E.isButton(object): boolean
		return object._c.isa.GuiButton == true
	end
	function E.alive(object): boolean
		return object ~= nil and not object._dead and object._g == true
	end
	--[[ Calls a script's function inside the engine's own line, and keeps its error. ]]
	function E.guard(f): boolean
		local ok = false
		S.call(function()
			f()
			ok = true
		end)
		return ok
	end

	-- ── the parts ───────────────────────────────────────────────────────────

	local text = part("text")(jsondecode(assert(readfile(rig .. "/client/fonts/metrics.json"))))
	local ui = part("ui")(core, device, text, part("layout"))
	E.ui, E.layout, E.text = ui, ui.layout, text
	E.screens, E.pile, E.shown, E.settle, E.viewport = ui.screens, ui.pile, ui.shown, ui.settle, ui.viewport
	E.dump = part("dump")(ui)
	function E.pointer(): string
		return if device.touch then "touch" else "mouse"
	end
	part("players")(E)
	part("services")(E)
	part("world")(E)
	part("server")(E)

	A.define("ServiceProvider", {
		GetService = function(_, name: string)
			return E.service(name)
		end,
		FindService = function(_, name: string)
			return services[name]
		end,
	})
	A.define("DataModel", {
		IsLoaded = function()
			return true
		end,
		BindToClose = function() end,
	})

	game = I.newGame()
	E.game = game
	E.workspace = E.service("Workspace")
	for _, name in
		{
			"Players",
			"Lighting",
			"ReplicatedStorage",
			"StarterGui",
			"StarterPlayer",
			"SoundService",
			"RunService",
			"UserInputService",
			"GuiService",
			"TextChatService",
			"Teams",
		}
	do
		E.service(name)
	end
	E.input = part("input")(E)
	ui.selected = function()
		return if device.pad then E.service("GuiService")._p.SelectedObject else nil
	end

	-- ── what the devices say of themselves ──────────────────────────────────

	local function describe()
		local uis, gui = E.service("UserInputService"), E.service("GuiService")
		I.put(uis, "TouchEnabled", device.touch)
		I.put(uis, "MouseEnabled", device.mouse)
		I.put(uis, "KeyboardEnabled", device.keyboard)
		I.put(uis, "GamepadEnabled", device.pad)
		I.put(
			uis,
			"PreferredInput",
			if device.touch
				then Enum.PreferredInput.Touch
				elseif device.pad then Enum.PreferredInput.Gamepad
				else Enum.PreferredInput.KeyboardAndMouse
		)
		I.put(gui, "ReducedMotionEnabled", E.options.reduced ~= nil and E.options.reduced ~= "0")
		local w, h = ui.viewport()
		--[[ The free part of the top bar. Counted from the corner of the glass, which is how this game's shop,
		     tour and gunsmith read it; Roblox does not write down whether it is that or the corner inside the
		     notch. topbar=safe is the other reading: what is right in one of them only is not safe. ]]
		local ox, oy = device.left, device.top
		if E.options.topbar == "safe" then
			ox, oy = 0, 0
		end
		I.put(gui, "TopbarInset", T.Rect.new(ox + ui.topbarLeft, oy, ox + w - 12, oy + device.topbar))
		local camera = E.workspace._p.CurrentCamera
		if camera and camera._p.ViewportSize ~= T.Vector2.new(w, h) then
			I.put(camera, "ViewportSize", T.Vector2.new(w, h))
		end
		if ui.playerGui then
			local upright = device.h > device.w
			I.put(
				ui.playerGui,
				"CurrentScreenOrientation",
				if upright then Enum.ScreenOrientation.Portrait else Enum.ScreenOrientation.LandscapeRight
			)
		end
	end
	E.input.last = if device.touch
		then Enum.UserInputType.Touch
		elseif device.pad then Enum.UserInputType.Gamepad1
		else Enum.UserInputType.MouseMovement

	--[[ Another glass: a phone that was turned, a window that was dragged. The numbers move at once, the screens
	     with the next frame. ]]
	function E.setDevice(new)
		for name in device do
			device[name] = nil
		end
		for name, value in new do
			device[name] = value
		end
		describe()
		S.drain()
	end

	-- ── the place, the player ───────────────────────────────────────────────

	E.env.root = tree
	core.P.mount(tree, E.service, {
		ReplicatedStorage = true,
		StarterPlayer = true,
		StarterGui = true,
		Workspace = true,
		Lighting = true,
		SoundService = true,
		Players = true,
	})
	I.put(game, "GameId", 9999)
	I.put(game, "PlaceId", if E.options.studio then 0 else 1234)
	I.put(game, "JobId", if E.options.studio then "" else "00000000-0000-4000-8000-000000000001")

	local camera = I.make("Camera", E.workspace, "Camera")
	E.workspace.CurrentCamera = camera
	camera.CFrame = T.CFrame.new(0, 12, 24)
	E.camera = camera

	E.players = {}
	function E.addPlayer(name: string, userId: number, displayName: string?)
		local player = I.make("Player", nil, name)
		I.put(player, "UserId", userId)
		player._p.DisplayName = displayName or name
		player._p.LocaleId = "en-us"
		I.make("Backpack", player, "Backpack")
		I.make("StarterGear", player, "StarterGear")
		table.insert(E.players, player)
		I.setParent(player, E.service("Players"))
		I.raise(E.service("Players"), "PlayerAdded", player)
		return player
	end
	local me = E.addPlayer("Tester", 1001)
	E.me = me
	I.put(E.service("Players"), "LocalPlayer", me)
	local playerGui = I.make("PlayerGui", me, "PlayerGui")
	E.playerGui, ui.playerGui = playerGui, playerGui
	I.make("PlayerScripts", me, "PlayerScripts")
	describe()

	E.env.globals(game, E.workspace)
	E.outfit()

	-- ── running ─────────────────────────────────────────────────────────────

	function E.step()
		S.step()
	end
	function E.run(seconds: number)
		for _ = 1, math.max(math.round(seconds * S.hz), 1) do
			S.step()
		end
	end

	--[[ The path of a module, "shared/Config/UITheme" or "client/UI/Widgets", as an instance. ]]
	function E.moduleAt(path: string)
		local first, rest = string.match(path, "^(%w+)/?(.*)$")
		local at = if first == "shared"
			then I.findChild(E.service("ReplicatedStorage"), "Shared")
			elseif first == "client" then E.client
			else error("moduleAt wants shared/... or client/..., got " .. path, 2)
		for name in string.gmatch(rest, "[^/]+") do
			at = I.findChild(at, (string.gsub(name, "%.luau?$", ""))) or error("no module at " .. path, 2)
		end
		return at
	end

	--[[ Copies StarterPlayerScripts to the player, as Roblox does at the start, and runs the client. Returns the
	     line of its banner. ]]
	function E.boot(): string?
		local scripts = I.findChild(I.findChild(E.service("StarterPlayer"), "StarterPlayerScripts"), "Client")
		local client = scripts:Clone()
		E.client = client
		client.Parent = me._p.PlayerScripts or I.findChild(me, "PlayerScripts")
		E.env.run(client)
		local banner
		for _ = 1, 20 * S.hz do
			S.step()
			for _, line in E.env.prints do
				if string.find(line, "client up in", 1, true) then
					banner = line
				end
			end
			if banner then
				break
			end
		end
		E.banner = banner
		return banner
	end

	return E
end
