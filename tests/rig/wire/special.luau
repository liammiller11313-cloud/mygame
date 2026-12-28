--[[
	special — the round the scenes `special_*` begin with: the real server with the two weapons out of a game pass in its
	place (scenarios/special_lib.luau), Ana on the glass and `others` beside her, a wave that has begun, and nobody
	who bites. boot=0.

	    local round = loadchunk(readfile(CFG.rig .. "/wire/special.luau"), "=special")()(E, CFG, { others = { "Ben" } })
	    round.give("Lamplighter", ammo?, who?)     -- in Ana's hands and drawn, or in somebody else's
	    Registry = round.registry                  -- a file loaded has globals of its own
	    round.others, round.live, round.server, round.till(f, seconds, what), round.pieces(model)
]]

return function(E: any, CFG: any, options: any)
	local X = CFG.extra
	local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
		E,
		CFG,
		{ map = X.map, studio = true }
	)
	local lib =
		loadchunk(readfile(CFG.here .. "/../scenarios/special_lib.luau"), "=special_lib")()(live.server)
	lib.on = true
	loadchunk(readfile(CFG.rig .. "/wire/eyes.luau"), "=tests/rig/wire/eyes.luau")()()
	live.start()
	live.join()
	expect(E.boot() ~= nil, "the client came up")
	Registry = require(moduleAt("shared/Util/Registry"))
	local Weapons = require(moduleAt("shared/Config/WeaponConfig"))
	local GunPieces = require(moduleAt("shared/Util/GunPieces"))
	local server = live.server
	local w, h = ui.viewport()
	local round: any = { live = live, server = server, lib = lib, others = {}, registry = Registry }

	function round.till(f, seconds: number, what: string)
		for _ = 1, seconds * 10 do
			if f() then
				return true
			end
			run(0.1)
		end
		return expect(false, "after %d s still not: %s", seconds, what)
	end
	run(4)
	if Registry.find("SplashController"):isRunning() then
		input.down(w / 2, h / 2)
		run(0.07)
		input.up()
	end
	round.till(function()
		return Registry.find("MainMenuController"):page() == "Root"
	end, 40, "the menu")
	for _, name in options.others or {} do
		table.insert(
			round.others,
			live.behind(function()
				return server.join(name)
			end)
		)
	end
	local all = { live.ana, table.unpack(round.others) }
	live.behind(function()
		server.wait(1)
		for _, c in all do
			c.fire("RequestMode", "Classic")
		end
		server.till(function()
			for _, c in all do
				c.fire("CastMapVote", X.map or "Zombieville")
			end
			server.wait(0.5)
			for _, c in all do
				if not c.root() then
					return false
				end
			end
			return true
		end, 90, "a round begins")
		return true
	end)
	round.till(function()
		return me.Character ~= nil and workspace:GetAttribute("FL_RoundState") == "InProgress"
	end, 60, "a round")
	live.behind(function()
		server.till(function()
			for _, c in all do
				c.fire("SetReady", true)
			end
			server.wait(1)
			return server.attr("FL_WavePhase") == "Active"
		end, 120, "a wave")
		local checks = server.use("checks")
		checks.switch("God:on")
		checks.switch("Calm:on")
		for _, body in server.K.infected() do
			body.model:Destroy()
		end
		return true
	end)
	run(3)

	function round.give(id: string, ammo: number?, who: any?)
		live.behind(function()
			local c = who or live.ana
			server.service("InventoryService"):giveWeapon(c.player, id, ammo)
			if who then
				c.switch(Weapons.get(id).slot)
			end
			return true
		end)
		if not who then
			run(0.2)
			key(if Weapons.get(id).slot == "Primary" then Enum.KeyCode.One else Enum.KeyCode.Two)
		end
		run(1.4)
	end
	function round.pieces(model: any): { [string]: any }
		local out = {}
		for _, part in model and model:GetDescendants() or {} do
			local name = part:GetAttribute(GunPieces.Attribute)
			if name then
				out[name] = part
			elseif part:IsA("BasePart") and string.sub(part.Name, -5) == "_Body" then
				out.Body = part
			end
		end
		return out
	end
	-- Where one shoots: anywhere with a mouse, and with a thumb on FIRE.
	function round.trigger(): (number, number)
		if DEVICE.touch then
			-- (A key has been pressed for the thumb before, and the pad goes away for whoever has keys.)
			input.down(w * 0.56, h * 0.6, "touch")
			run(0.07)
			input.up()
			run(0.2)
			for _, each in buttons(me.PlayerGui:FindFirstChild("FL_Touch")) do
				if each.object.Name == "Fire" then
					local ok, x, y = reaches(each.object, "FIRE")
					if ok then
						return x, y
					end
				end
			end
			expect(false, "there is no FIRE on the pad")
		end
		return w / 2, h / 2
	end
	function round.pull(seconds: number)
		input.down(round.trigger())
		run(seconds)
		input.up()
	end
	-- Every frame of so many seconds, with something looked at after each.
	function round.watch(seconds: number, f)
		for _ = 1, math.ceil(seconds * 30) do
			run(1 / 30)
			f()
		end
	end

	-- The same for as long as `on` says so, and not for longer than `most` seconds.
	function round.during(on, most: number, what: string, f)
		for _ = 1, most * 30 do
			run(1 / 30)
			f()
			if not on() then
				return true
			end
		end
		return expect(false, "after %d s it is still not over: %s", most, what)
	end

	--[[ Where the gun is looked at from. In this engine something moves the camera a little after the game has set the
	     gun before it, always by the same: with a gun aimed, its sight says by how much. ]]
	local off = CFrame.identity
	function round.eye(): CFrame
		return workspace.CurrentCamera.CFrame * off
	end
	function round.level()
		local sight = Registry.find("ViewmodelController"):getModel():FindFirstChild("Sight", true)
		local at = workspace.CurrentCamera.CFrame:PointToObjectSpace(sight.WorldPosition)
		off = CFrame.new(at.X, at.Y, 0)
	end

	--[[ What stands before the camera of what these two weapons bring, as a file: look=<folder> on the command line.
	     The engine of this test draws nothing in three dimensions; whoever wants to see it draws it from this. ]]
	function round.picture(name: string, more: any?)
		if not X.look then
			return
		end
		local camera = workspace.CurrentCamera
		local out: any = {
			camera = { round.eye():GetComponents() },
			fov = camera.FieldOfView,
			parts = {},
			lights = {},
			more = more,
		}
		local function add(part: any)
			for _, child in part:GetChildren() do
				if child:IsA("PointLight") and child.Enabled and child.Brightness > 0 then
					local at, color = part.Position, child.Color
					table.insert(
						out.lights,
						{ at.X, at.Y, at.Z, color.R, color.G, color.B, child.Brightness, child.Range }
					)
				end
			end
			if part.Transparency >= 0.98 or part.Position.Y < -1000 then
				return
			end
			local size, color = part.Size, part.Color
			table.insert(out.parts, {
				name = part.Name,
				size = { size.X, size.Y, size.Z },
				at = { part.CFrame:GetComponents() },
				color = { color.R, color.G, color.B },
				clear = part.Transparency,
				glows = part.Material == Enum.Material.Neon,
				-- (A mark on a wall is a part with an oval of a mesh in it.)
				shape = if part:FindFirstChildOfClass("SpecialMesh")
					then part:FindFirstChildOfClass("SpecialMesh").MeshType.Name
					elseif part:IsA("Part") then part.Shape.Name
					else "Mesh",
			})
		end
		local roots = { Registry.find("ViewmodelController"):getModel() or camera, camera }
		for _, each in { "FL_LampFlames", "FL_Fireworks" } do
			table.insert(roots, workspace:FindFirstChild(each))
		end
		-- Whoever is there besides, players and infected, and with `ground` the floor of its own.
		for _, humanoid in workspace:GetDescendants() do
			if humanoid:IsA("Humanoid") and humanoid.Parent ~= me.Character then
				table.insert(roots, humanoid.Parent)
			elseif more and more.ground and humanoid.Name == "SpecialGround" then
				table.insert(roots, humanoid)
			end
		end
		local seen = {}
		for _, root in roots do
			for _, part in root:GetDescendants() do
				if part:IsA("BasePart") and not seen[part] then
					seen[part] = true
					add(part)
				end
			end
		end
		writefile(string.format("%s/%s.json", X.look, name), jsonencode(out))
	end

	-- On the server. (An error there is said, or whoever waits for it would wait for ever.)
	local function safe(f, ...)
		local fine, answer = xpcall(f, debug.traceback, ...)
		expect(fine, "on the server: %s", if fine then "" else tostring(answer))
		return answer or true
	end
	function round.behind(f)
		return live.behind(function()
			return safe(f)
		end)
	end

	-- A floor of its own over the map (scenarios/special_ground.luau), with Ana on it. The scene's `f(ground)` runs there.
	function round.ground(f)
		return live.behind(function()
			local folder = CFG.here .. "/../scenarios/"
			local G = round.G
			if not G then
				G = loadchunk(readfile(folder .. "special_ground.luau"), "=special_ground")()(server)(
					live.ana
				)
				-- Of a map only what says something comes over to the client (wire/tape.luau).
				G.home:SetAttribute("ToBeSeen", true)
				round.G = G
			end
			return safe(f, G)
		end)
	end

	function round.ended()
		for _, line in live.errors() do
			expect(false, "the server: %s", line)
		end
	end
	return round
end
