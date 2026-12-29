--[[
	honest_hands — hands that are quick and honest, and nobody who stands in the book for them (Security/Habits). What they
	send is what the real client sends (Weapon/WeaponController): never a shot before the gun is out or before its own
	pace, no shot from an empty magazine, none in a reload.

	`only=swap`   every shot out of another gun than the one before, the slow gun's wait spent on the quick one: each
	              pair of a primary and a secondary for a minute
	`only=sling`  the Classic Tools, whose own scripts say how soon they fire again, by a finger that is quicker than the
	              number on our card; and with a line that hears of the empty magazine half a second late
	`only=hang`   a trigger held down for ten seconds while nothing of it arrives, with the guns that have the rounds for it
	`only=late`   a line that hangs again and again on somebody who runs and shoots: the newest place comes before the
	              shots that were fired on the way to it
	`only=blade`  a blade and a shove as fast as they go, for two minutes
]]

return {
	seconds = 60000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local V = vector.create
		local I = S.G.core.I
		local Weapons, Pattern = S.lib("Config/WeaponConfig"), S.lib("Util/ShotPattern")
		local Shove = S.lib("Config/GameConfig").Shove
		local Watchbook, Habits = S.module("Security/Watchbook"), S.module("Security/Habits")
		local only = S.opt("only", nil)
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 2 })
		local eve = clients[1]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("God:on"))
		S.expect(checks.switch("Calm:on"))
		local inventory = S.service("InventoryService")
		local function part(what: string): boolean
			return only == nil or only == what
		end
		local function fresh()
			Watchbook.forget(eve.player)
			Habits.forget(eve.player)
		end
		local function book(): string
			local words = {}
			for kind, entry in Watchbook.of(eve.player) or {} do
				table.insert(words, string.format("%s x%d (%.1f)", kind, entry.count, entry.worst))
			end
			return table.concat(words, ", ")
		end
		local function send(id: string)
			eve.shots += 1
			eve.fire("FireWeapon", {
				origin = eve.eye(),
				direction = V(0, 1, 0),
				seed = Pattern.seedFor(eve.get("Player", "ShotSeed") or 0, eve.shots),
				clientTime = S.G.core.S.epoch + S.now(),
				weaponId = id,
			})
		end

		-- ── one shot each ───────────────────────────────────────────────────

		if part("swap") then
			local first, second = {}, {}
			for _, gun in Weapons.all() do
				if gun.fireMode ~= "Melee" and not gun.nativeTool then
					if gun.slot == "Primary" then
						table.insert(first, gun)
					elseif gun.slot == "Secondary" then
						table.insert(second, gun)
					end
				end
			end
			local function byName(a, b)
				return a.id < b.id
			end
			table.sort(first, byName)
			table.sort(second, byName)
			local said = 0
			for _, a in first do
				-- (The slowest ones are where it could go wrong. Every pair with `all=true`.)
				if Weapons.getFireDelay(a) < 0.5 and not S.opt("all", false) then
					continue
				end
				for _, b in second do
					inventory:giveWeapon(eve.player, a.id)
					inventory:giveWeapon(eve.player, b.id)
					eve.switch("Primary")
					S.wait(2)
					fresh()
					local from = S.now()
					while S.now() - from < 60 do
						for _, gun in { a, b } do
							eve.switch(gun.slot)
							-- A finger on the wheel, the way there and back, and the gun coming out.
							S.wait(0.1)
							while (eve.weapon() or {}).id ~= gun.id and S.now() - from < 60 do
								eve.switch(gun.slot)
								S.wait(0.2)
							end
							S.wait(gun.drawTime)
							if eve.ammo() <= 0 then
								-- They would have reloaded; the other one goes on.
								inventory:restock(eve.player, gun.slot)
								S.wait(
									if gun.reloadPerShell > 0
										then gun.reloadPerShell * gun.magSize
										else gun.reloadTime
								)
							end
							send(gun.id)
							S.wait(0.12)
						end
					end
					if book() ~= "" then
						said += 1
						S.log("  %s and %s by turns: %s", a.id, b.id, book())
					end
				end
			end
			S.expect(said == 0, "%d pairs of guns put somebody into the book for changing them", said)
		end

		-- ── a Tool of Roblox's own ──────────────────────────────────────────

		if part("sling") then
			local storage = S.G.game:GetService("ReplicatedStorage")
			local shelf = storage
			for _, name in { "Assets", "Weapons" } do
				local folder = shelf:FindFirstChild(name)
				if not folder then
					folder = I.Instance.new("Folder")
					folder.Name, folder.Parent = name, shelf
				end
				shelf = folder
			end
			for _, id in { "ClassicSlingshot", "ClassicPaintballGun", "ClassicRocketLauncher" } do
				local gun = Weapons.get(id)
				local old = shelf:FindFirstChild(gun.modelName)
				if old then
					old:Destroy()
				end
				local model = I.Instance.new("Tool")
				model.Name = gun.modelName
				local handle = I.Instance.new("Part")
				handle.Name, handle.Parent = "Handle", model
				model.Parent = shelf
				-- Clicks a second, the Tool's own wait between two, and how late the empty magazine is seen.
				for _, hand in
					{
						{ clicks = 6, wait = 0.12, late = 0.1 },
						{ clicks = 9, wait = 0.12, late = 0.5 },
						{ clicks = 4, wait = 0.5, late = 0.2 },
					}
				do
					inventory:giveWeapon(eve.player, id)
					eve.switch(gun.slot)
					S.wait(1)
					local tool = eve.body():FindFirstChildOfClass("Tool")
					S.expect(tool ~= nil, "the Tool is in the hand")
					if not tool then
						continue
					end
					fresh()
					local from, last, shots, emptyAt = S.now(), 0, 0, nil :: number?
					local wait = if gun.blastDamage then 3 else hand.wait -- (the launcher is shut for three seconds by itself)
					while S.now() - from < 60 do
						S.wait(1 / hand.clicks)
						local empty = eve.ammo() <= 0 or eve.get("Loadout", "IsReloading") == true
						if empty then
							emptyAt = emptyAt or S.now()
						else
							emptyAt = nil
						end
						if empty and S.now() - (emptyAt :: number) >= hand.late then
							inventory:beginReload(eve.player)
							if eve.ammo() <= 0 and eve.get("Loadout", "IsReloading") ~= true then
								-- (Out of rockets: a crate.)
								inventory:restock(eve.player, gun.slot)
								S.wait(gun.reloadTime)
							end
						elseif S.now() - last >= wait then
							last = S.now()
							shots += 1
							I.raise(tool, "Activated")
						end
					end
					S.log("%s, %d clicks a second: %d shots in a minute, %s", id, hand.clicks, shots, book())
					S.expect(book() == "", "%s at %d clicks a second: %s", id, hand.clicks, book())
				end
			end
		end

		-- ── ten seconds in one go ───────────────────────────────────────────

		if part("hang") then
			for _, id in { "M60E4", "M249", "FlintLock", "NostalgicPump", "M24", "UMP45" } do
				local gun = Weapons.get(id)
				inventory:giveWeapon(eve.player, id)
				eve.switch("Primary")
				S.wait(2)
				fresh()
				-- (Nothing reloads while nobody answers: the magazine is all they have.)
				local many = math.min(math.floor(10 / Weapons.getFireDelay(gun)) + 1, gun.magSize)
				for _ = 1, 3 do
					for _ = 1, many do
						send(id)
					end
					S.wait(0.3)
					for _ = 1, 8 do
						send(id)
						S.wait(Weapons.getFireDelay(gun))
					end
					inventory:restock(eve.player, "Primary")
					S.wait(12)
				end
				S.expect(book() == "", "%s, a trigger held for ten seconds of a dead line: %s", id, book())
			end
		end

		-- ── the place first, and the shots after it ─────────────────────────

		if part("late") then
			inventory:giveWeapon(eve.player, "UMP45")
			eve.switch("Primary")
			S.wait(2)
			fresh()
			-- Round and round on open ground, shooting; four seconds of every five nothing arrives.
			local T = S.G.core.T
			local middle = eve.root().Position + V(0, 120, 0)
			local floor = I.Instance.new("Part")
			floor.Size, floor.Anchored = T.Vector3.new(200, 1, 200), true
			floor.CFrame = T.CFrame.new(middle - V(0, 3.5, 0))
			floor.Parent = S.world()
			local began, due, waiting = S.now(), 0, {}
			while S.now() - began < 60 do
				S.wait(0)
				local t = S.now() - began
				local at = middle + V(math.cos(t * 0.8) * 28, 0, math.sin(t * 0.8) * 28)
				if t >= due then
					due = t + 0.3
					table.insert(waiting, at + V(0, 1.5, 0))
				end
				if t % 5 >= 4 then
					eve.body():PivotTo(T.CFrame.new(at))
					eve.root().AssemblyLinearVelocity = V(0, 0, 0)
					S.wait(0)
					for _, origin in waiting do
						eve.shots += 1
						eve.fire("FireWeapon", {
							origin = origin,
							direction = V(0, 1, 0),
							seed = Pattern.seedFor(eve.get("Player", "ShotSeed") or 0, eve.shots),
							clientTime = S.G.core.S.epoch + S.now(),
							weaponId = "UMP45",
						})
					end
					table.clear(waiting)
				end
				inventory:restock(eve.player, "Primary")
			end
			floor:Destroy()
			S.expect(book() == "", "shots that come after the place they led to: %s", book())
		end

		-- ── arms ────────────────────────────────────────────────────────────

		if part("blade") then
			eve.switch("Melee")
			S.wait(1)
			fresh()
			local gun = eve.weapon()
			local swung, shoved = 0, 0
			local from = S.now()
			while S.now() - from < 120 do
				S.wait(0)
				if S.now() >= swung then
					swung = S.now() + Weapons.getFireDelay(gun)
					eve.fire("SwingMelee", { origin = eve.eye(), direction = V(1, 0, 0), side = 1 })
				end
				if S.now() >= shoved then
					shoved = S.now() + Shove.Cooldown
					eve.fire("Shove", { origin = eve.eye(), direction = V(1, 0, 0) })
				end
			end
			S.expect(book() == "", "a blade and a shove as fast as they go: %s", book())
		end
	end,
}
