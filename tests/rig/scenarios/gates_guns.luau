--[[
	gates_guns — more shots, hits and rounds than there are, by a client that has been changed: every gun of the shop asked
	to fire three times too fast, two guns by turns, a blade and a shove by the packet, a shot from somewhere else and from
	behind a wall, a zombie "seen" where it never was, a direction that is no direction, a gun from the floor, from a pin,
	from the grave. None of it may do more than an honest hand does. And who does it is noticed (Security/Habits) where
	an honest hand cannot look like it; one whose line hangs for `hang` seconds, again and again, is not, and loses no
	shot to it that they did not lose before.

	`only=pace/swap/blade/origin/states/tool/honest`
]]

return {
	seconds = 6000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local V = vector.create
		local T = S.G.core.T
		local Weapons, Pattern = S.lib("Config/WeaponConfig"), S.lib("Util/ShotPattern")
		local only = S.opt("only", nil)
		local ok, Watchbook = pcall(S.module, "Security/Watchbook")
		local mended = pcall(S.module, "Security/Habits")
		local function noted(c: any, kind: string): number
			local page = ok and Watchbook.of(c.player)
			return page and page[kind] and page[kind].count or 0
		end
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 2 })
		local eve, ana = clients[1], clients[2]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("God:on"))
		S.expect(checks.switch("Calm:on"))
		local infected, inventory = S.service("InfectedService"), S.service("InventoryService")
		local survivors = S.service("SurvivorService")
		local function clear()
			for _, body in S.K.infected() do
				body.model:Destroy()
			end
			S.wait(0.3)
		end
		clear()
		local home = eve.root().Position
		ana.place(home + V(0, 0, -25))
		local shots: { [any]: number } = {}
		S.service("BallisticsService").fired:connect(function(who)
			shots[who] = (shots[who] or 0) + 1
		end)
		local function send(c: any, id: string?, options: any?)
			options = options or {}
			c.shots += 1
			c.fire("FireWeapon", {
				origin = options.origin or c.eye(),
				direction = options.way or V(0, 1, 0),
				seed = Pattern.seedFor(c.get("Player", "ShotSeed") or 0, c.shots),
				clientTime = S.G.core.S.epoch + S.now(),
				weaponId = id or c.weapon().id,
				seen = options.seen,
			})
		end
		local function arm(c: any, id: string)
			local gun = Weapons.get(id)
			inventory:giveWeapon(c.player, id)
			c.switch(gun.slot)
			S.wait(1)
		end
		local function fresh(c: any)
			-- A new player to the book: what stood there was for the attack before.
			if ok then
				Watchbook.forget(c.player)
			end
			if mended then
				S.module("Security/Habits").forget(c.player)
			end
		end
		local function part(what: string): boolean
			return only == nil or only == what
		end

		-- ── three times too fast ────────────────────────────────────────────

		if part("pace") then
			for _, id in
				{
					"UMP45",
					"M4A1",
					"AK12",
					"M1911A1",
					"MagnumPistol",
					"Shotgun",
					"TacticalShotty",
					"FlareGun",
				}
			do
				local gun = Weapons.get(id)
				if not gun or gun.fireMode == "Melee" then
					continue
				end
				arm(eve, id)
				fresh(eve)
				shots[eve.player] = 0
				local pace = Weapons.getFireDelay(gun)
				local from, due = S.now(), S.now()
				while S.now() - from < 15 do
					while due <= S.now() do
						send(eve, id)
						due += pace / 3
					end
					-- The magazine is somebody else's question here (gates_guns only=rounds is newguns_rules).
					inventory:restock(eve.player, gun.slot)
					S.wait(0.05)
				end
				S.wait(0.3)
				local most = (15.3 + 0.3) / pace + 1
				S.log(
					"%s: %d shots in 15 s, %.0f are right, noticed %d times",
					id,
					shots[eve.player],
					most,
					noted(eve, "Shots")
				)
				S.expect(
					shots[eve.player] <= most,
					"%s fired %d times, %.1f are right",
					id,
					shots[eve.player],
					most
				)
				if mended then
					S.expect(noted(eve, "Shots") > 0, "%s three times too fast is not noticed", id)
				end
				S.wait(2)
			end
		end

		-- ── one gun and the other by turns ──────────────────────────────────

		if part("swap") then
			arm(eve, "UMP45")
			arm(eve, "M1911A1")
			fresh(eve)
			shots[eve.player] = 0
			local from = S.now()
			while S.now() - from < 12 do
				for _, slot in { "Primary", "Secondary" } do
					eve.switch(slot)
					send(eve, if slot == "Primary" then "UMP45" else "M1911A1")
				end
				inventory:restock(eve.player, "Primary")
				inventory:restock(eve.player, "Secondary")
				S.wait(0.1)
			end
			S.log(
				"two guns by turns: %d shots in 12 s, noticed %d times",
				shots[eve.player],
				noted(eve, "Shots")
			)
			if mended then
				S.expect(noted(eve, "Shots") > 0, "two guns at once are not noticed")
			end
			S.wait(2)
		end

		-- ── blades and shoves ───────────────────────────────────────────────

		if part("blade") then
			local damage = S.service("DamageService")
			local real = damage.applyDamage
			local hits = 0
			damage.applyDamage = function(...)
				hits += 1
				return real(...)
			end
			eve.switch("Melee")
			S.wait(1)
			fresh(eve)
			local gun = eve.weapon()
			local tank = infected:spawn("Tank", eve.root().Position + V(5, 0, 0))
			S.wait(0.5)
			hits = 0
			local from, shoved = S.now(), eve.count.CameraImpulse or 0
			while S.now() - from < 12 do
				for _ = 1, 5 do
					local at = tank:FindFirstChild("HumanoidRootPart")
					local way = if at then at.Position - eve.eye() else V(1, 0, 0)
					eve.fire("SwingMelee", { origin = eve.eye(), direction = way, lunge = true, side = 1 })
					eve.fire("Shove", { origin = eve.eye(), direction = way })
				end
				S.wait(0.05)
			end
			damage.applyDamage = real
			local most = 12.3 / (Weapons.getFireDelay(gun) * 0.85) + 1
			S.log(
				"%s: %d hits in 12 s, %.0f are right, %d shoves, noticed %d times",
				gun.id,
				hits,
				most,
				(eve.count.CameraImpulse or 0) - shoved,
				noted(eve, "Shots")
			)
			S.expect(hits <= most, "%d hits with the %s, %.0f are right", hits, gun.id, most)
			S.expect((eve.count.CameraImpulse or 0) - shoved < 30, "shoved without end")
			if mended then
				S.expect(noted(eve, "Shots") > 0, "a hundred swings a second are not noticed")
			end
			clear()
		end

		-- ── from somewhere else ─────────────────────────────────────────────

		if part("origin") then
			arm(eve, "UMP45")
			fresh(eve)
			local W = S.world()
			local wall = S.G.core.I.Instance.new("Part")
			wall.Size = T.Vector3.new(1, 30, 60)
			wall.Anchored = true
			wall.Position = T.Vector3.new(home.X + 8, home.Y, home.Z)
			wall.Parent = W
			eve.place(home - V(0, 3, 0))
			S.wait(0.5)
			local target = infected:spawn("Tank", home + V(20, 0, 0))
			target:FindFirstChild("HumanoidRootPart").Anchored = true
			S.wait(0.5)
			local health = target:GetAttribute("FL_Health")
			local eye = eve.eye()
			local function try(name: string, origin: any)
				shots[eve.player] = 0
				local before = target:GetAttribute("FL_Health")
				for _ = 1, 100 do
					local to = target:FindFirstChild("HumanoidRootPart").Position
					send(
						eve,
						"UMP45",
						{ origin = origin, way = to - origin, seen = { { model = target, position = to } } }
					)
					S.wait(0.2)
					inventory:restock(eve.player, "Primary")
				end
				local lost = before - target:GetAttribute("FL_Health")
				S.log(
					"%s: %d of 100 shots taken, %d harm, noticed: Hits %d",
					name,
					shots[eve.player],
					lost,
					noted(eve, "Hits")
				)
				return lost
			end
			S.expect(try("behind the wall in front of them", eye + V(10, 0, 0)) == 0, "through the wall")
			-- (Ten studs is as far as a camera may be off, so nothing is written down for it. It is refused, and that is all.)
			S.expect(noted(eve, "Hits") == 0, "ten studs off is noticed")
			fresh(eve)
			S.expect(try("from across the map", eye + V(60, 0, 0)) == 0, "from sixty studs away")
			if mended then
				S.expect(noted(eve, "Hits") > 0, "shots from sixty studs away are not noticed")
			end
			-- Round the corner of the wall: it is seventeen studs, open, and their body never went there.
			fresh(eve)
			wall.Size = T.Vector3.new(1, 30, 20)
			S.wait(0.2)
			local round = try("round the corner", eye + V(6, 0, 13))
			S.log("round the corner does %d harm", round)
			if mended then
				S.expect(noted(eve, "Hits") > 0, "shots from round the corner are not noticed")
			end
			fresh(eve)
			S.expect(health > 0, "nothing to shoot at")
			-- "Seen", where it was not: behind the wall, claimed to stand in the open.
			wall.Size = T.Vector3.new(1, 30, 60)
			S.wait(0.2)
			local before = target:GetAttribute("FL_Health")
			for _ = 1, 20 do
				local lie = eye + V(4, 0, 0)
				send(eve, "UMP45", { way = lie - eye, seen = { { model = target, position = lie } } })
				S.wait(0.2)
			end
			S.expect(target:GetAttribute("FL_Health") == before, "a zombie was hit where it never stood")
			wall:Destroy()
			-- A way that is none.
			local errors = S.errors()
			for _, way in
				{
					V(1e30, 1e30, 1e30),
					V(3e38, 0, 0),
					V(0, 0, 0),
					V(1e-30, 0, 0),
					V(0 / 0, 1, 0),
					V(math.huge, 0, 0),
				}
			do
				send(eve, "UMP45", { way = way })
				eve.fire("SwingMelee", { origin = eve.eye(), direction = way })
				eve.fire("Shove", { origin = eve.eye(), direction = way })
				eve.fire("ThrowItem", { origin = eve.eye(), direction = way, power = 0 / 0 })
				S.wait(0.4)
			end
			S.expect(S.errors() == errors, "a way that is none threw")
			clear()
		end

		-- ── from the floor, from a pin, from the grave ──────────────────────

		if part("states") then
			S.expect(checks.switch("God:off"))
			arm(eve, "UMP45")
			fresh(eve)
			shots[eve.player] = 0
			survivors:incapacitate(eve.player, { kind = "Test" })
			S.wait(0.5)
			for _ = 1, 10 do
				eve.switch("Primary")
				send(eve, "UMP45")
				eve.fire("UseItem", "Health")
				eve.fire("UseItem", "Pills")
				eve.fire("ThrowItem", { origin = eve.eye(), direction = V(1, 0, 0), power = 1 })
				S.wait(0.2)
			end
			S.expect(shots[eve.player] == 0, "%d rifle shots from the floor", shots[eve.player])
			survivors:revive(eve.player, nil)
			S.wait(0.5)
			-- (Whoever holds them: any body will do, and one with a mind of its own lets go again.)
			local hunter = S.world():FindFirstChildWhichIsA("Model", true)
			survivors:setPinned(eve.player, hunter, "Hunter")
			S.wait(0.2)
			shots[eve.player] = 0
			for _ = 1, 10 do
				survivors:setPinned(eve.player, hunter, "Hunter")
				S.expect(eve.state() == "Pinned", "the pin does not hold")
				send(eve)
				eve.fire("SwingMelee", { origin = eve.eye(), direction = V(1, 0, 0) })
				eve.fire("UseItem", "Health")
				S.wait(0.1)
			end
			S.expect(shots[eve.player] == 0, "%d shots out of a pin", shots[eve.player])
			survivors:clearPinned(eve.player)
			clear()
			survivors:kill(eve.player, { kind = "Test" })
			S.wait(1)
			shots[eve.player] = 0
			for _ = 1, 10 do
				eve.shots += 1
				eve.fire("FireWeapon", { origin = home, direction = V(1, 0, 0), weaponId = "UMP45" })
				eve.fire("SwitchSlot", "Primary")
				S.wait(0.1)
			end
			S.expect(shots[eve.player] == 0, "%d shots from the grave", shots[eve.player])
			S.expect(checks.switch("God:on"))
			survivors:spawnSurvivor(eve.player)
			S.wait(2)
			S.expect(noted(eve, "Shots") + noted(eve, "Hits") == 0, "somebody is noticed for being dead")
		end

		-- ── a Tool of Roblox's own that is empty ────────────────────────────

		if part("tool") then
			local I = S.G.core.I
			local id = S.lib("Enums").Weapon.ClassicRocketLauncher
			local storage = S.G.game:GetService("ReplicatedStorage")
			local function folder(under: any, name: string): any
				local there = under:FindFirstChild(name)
				if not there then
					there = I.Instance.new("Folder")
					there.Name = name
					there.Parent = under
				end
				return there
			end
			local model = I.Instance.new("Tool")
			model.Name = Weapons.get(id).modelName or id
			local handle = I.Instance.new("Part")
			handle.Name = "Handle"
			handle.Parent = model
			model.Parent = folder(folder(storage, "Assets"), "Weapons")
			arm(eve, id)
			local tool = eve.body():FindFirstChildOfClass("Tool")
				or eve.player:FindFirstChildOfClass("Backpack"):FindFirstChildOfClass("Tool")
			S.expect(tool ~= nil, "there is no Tool in the hand")
			if tool then
				fresh(eve)
				--[[ As it is meant: the magazine, a reload, and now and then one press too many, as a slow line does.
				     Then without ever reloading. ]]
				local gun = Weapons.get(id)
				for round = 1, 12 do
					for _ = 1, gun.magSize + (if round % 4 == 0 then 1 else 0) do
						I.raise(tool, "Activated")
						S.wait(Weapons.getFireDelay(gun))
					end
					S.wait(gun.reloadTime)
					inventory:restock(eve.player, gun.slot)
				end
				S.expect(noted(eve, "Shots") == 0, "one press too many now and then is noticed")
				S.wait(10)
				for _ = 1, 20 do
					I.raise(tool, "Activated")
					S.wait(Weapons.getFireDelay(gun))
				end
				S.log("a Tool that is empty and fires: noticed %d times", noted(eve, "Shots"))
				if mended then
					S.expect(noted(eve, "Shots") > 0, "a Tool that fires and is empty is not noticed")
				end
			end
		end

		-- ── an honest hand on a bad line ────────────────────────────────────

		if part("honest") then
			local hang = S.opt("hang", 3)
			-- (The start of a round can be at the edge of the map.)
			ana.place(home + V(if home.X < 0 then 45 else -45, -3, -10))
			S.wait(1)
			local start = ana.root().Position
			for _, id in { "UMP45", "AK12", "M1911A1", "Shotgun" } do
				arm(ana, id)
				local gun = Weapons.get(id)
				fresh(ana)
				-- Everything she sends while her line hangs comes at once when it is back, her place as well.
				local held, real = nil :: any, ana.fire
				ana.fire = function(...)
					if held then
						table.insert(held, table.pack(...))
					else
						real(...)
					end
				end
				local pace = Weapons.getFireDelay(gun)
				shots[ana.player] = 0
				local from, due, sent = S.now(), S.now(), 0
				local x = 0
				while S.now() - from < 60 do
					local t = (S.now() - from) % (hang + 4)
					if t < hang and not held then
						held = {}
					elseif t >= hang and held then
						local late = held
						held = nil
						for _, args in late do
							real(table.unpack(args, 1, args.n))
						end
						ana.root().CFrame = T.CFrame.new(start.X + x, start.Y, start.Z)
						ana.root().AssemblyLinearVelocity = V(0, 0, 0)
					end
					-- She walks up and down as she fires; the server sees it when the line is there.
					x = 20 * math.sin((S.now() - from) * 0.8)
					if not ana.root() then
						error("Ana is " .. tostring(ana.state()) .. " and has no body")
					end
					ana.root().Anchored = held ~= nil -- nothing is heard of her, and nothing moves her
					if not held then
						ana.root().CFrame = T.CFrame.new(start.X + x, start.Y, start.Z)
						ana.root().AssemblyLinearVelocity = V(0, 0, 0)
					end
					while due <= S.now() do
						local head = start + V(x, 1.5, 0)
						send(ana, id, { origin = head })
						sent += 1
						due += pace
					end
					inventory:restock(ana.player, gun.slot)
					S.wait(0.05)
				end
				ana.fire = real
				ana.root().Anchored = false
				S.log(
					"%s on a line that hangs for %g s of every %g: %d of %d shots taken, noticed: Shots %d, Hits %d, Flood %d",
					id,
					hang,
					hang + 4,
					shots[ana.player],
					sent,
					noted(ana, "Shots"),
					noted(ana, "Hits"),
					noted(ana, "Flood")
				)
				S.expect(
					noted(ana, "Shots") + noted(ana, "Hits") + noted(ana, "Flood") == 0,
					"an honest hand is noticed"
				)
				S.wait(1)
			end
		end
	end,
}
