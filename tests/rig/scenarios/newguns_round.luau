--[[
	newguns_round — the five guns that come with their own file (Shared/Util/NewGuns), used in a round: each shoots and
	costs one round a shot, no faster than it says; the lever-action is loaded one by one and shoots in the middle of
	that; the crossbow's bolt goes through three and stops in a Tank and in a Witch, every other gun's does what it did,
	nobody hears it, and drawing it again is its reload; a pistol of the five never runs out. Then the floor: one is
	dropped, lies there as itself, and is picked up as it was; and the loot has them, with the file and only then.
]]

local lib: any
return {
	seconds = 1500,
	config = { studio = true },
	before = function(S)
		lib = loadchunk(readfile(S.opt("tree") .. "/tests/rig/scenarios/guns_lib.luau"), "=guns_lib")()(S)
		lib.on = true
	end,
	run = function(S)
		local checks = S.use("checks")
		local Weapons = S.lib("Config/WeaponConfig")
		local Attributes = S.lib("Net/Attributes")
		local GunPieces = S.lib("Util/GunPieces")
		local V = vector.create
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 2 })
		local ana, ben = clients[1], clients[2]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 300, "the first wave")
		S.expect(checks.switch("God:on"))
		S.expect(checks.switch("Calm:on"))
		local infected, inventory = S.service("InfectedService"), S.service("InventoryService")
		local function clear()
			for _, body in S.K.infected() do
				body.model:Destroy()
			end
			S.wait(0.3)
		end
		clear()

		-- ── every one of them in the hand ───────────────────────────────────

		for _, id in lib.IDS do
			local definition = Weapons.get(id)
			S.expect(inventory:giveWeapon(ana.player, id), "%s cannot be given", id)
			ana.switch(definition.slot)
			S.wait(1.2)
			local held = ana.body():FindFirstChild("FL_CarriedHands")
			local here = {}
			for _, part in held and held:GetDescendants() or {} do
				local piece = part:GetAttribute(GunPieces.Attribute)
				if piece then
					here[piece] = part
				end
			end
			for short in lib.SIZES[id] do
				if
					table.find({
						"Mag",
						"Bolt",
						"Slide",
						"Lever",
						"Arrow",
						"String",
						"StringShot",
						"Limbs",
						"LimbsShot",
					}, short)
				then
					S.expect(here[short] ~= nil, "%s is carried without its %s", id, short)
				end
			end
			S.expect(
				here.Shell == nil or here.Shell.Transparency == 1,
				"%s is carried with a round beside it",
				id
			)
			for _, name in { "StringShot", "LimbsShot" } do
				S.expect(
					here[name] == nil or here[name].Transparency == 1,
					"%s is carried drawn and shot at once",
					id
				)
			end
			-- A second and a half of pulling as fast as a finger can.
			local before, spare = ana.ammo()
			S.expect(before == definition.magSize, "%s has %d of %d", id, before, definition.magSize)
			local at = S.now()
			local far = ana.eye() + V(0, 60, 0)
			while S.now() - at < 1.5 and ana.ammo() > 0 do
				ana.nextShot = 0
				ana.shoot(far)
				S.wait(0)
			end
			local shot = before - ana.ammo()
			local most = math.min(1.5 / Weapons.getFireDelay(definition) + 7, before)
			S.expect(
				shot >= 1 and shot <= most,
				"%s shot %d in a second and a half, %.1f are right",
				id,
				shot,
				most
			)
			S.wait(0.6)
			-- Loaded again, by the book.
			local had = ana.ammo()
			local from = S.now()
			ana.nextReload = 0
			ana.reload()
			S.wait(0.2)
			S.expect(ana.get("Loadout", "IsReloading") == true, "%s is not loaded", id)
			S.till(function()
				return ana.ammo() >= definition.magSize and not ana.get("Loadout", "IsReloading")
			end, 20, id .. " is full")
			local seconds = S.now() - from
			local book = if definition.reloadPerShell
				then definition.reloadTime + definition.reloadPerShell * (definition.magSize - had)
				else definition.reloadTime
			S.expect(
				math.abs(seconds - book) < 0.6,
				"%s took %.2f s to load, %.2f are right",
				id,
				seconds,
				book
			)
			local _, left = ana.ammo()
			if definition.reserveMax < 0 then
				S.expect(left == spare, "%s used up what is endless", id)
			else
				S.expect(left == spare - (definition.magSize - had), "%s: %d spare are %d", id, spare, left)
			end
		end

		-- ── the lever-action, in the middle of loading ──────────────────────

		S.expect(inventory:giveWeapon(ana.player, "LeverAction", 2, 60))
		ana.switch("Primary")
		S.wait(1.2)
		ana.nextReload = 0
		ana.reload()
		S.till(function()
			return ana.ammo() >= 4
		end, 5, "two are in")
		S.expect(ana.ammo() == 4 and ana.get("Loadout", "IsReloading") == true, "it is loaded all at once")
		local origin = ana.eye()
		ana.shots += 1
		ana.fire("FireWeapon", {
			origin = origin,
			direction = V(0, 1, 0),
			seed = S.lib("Util/ShotPattern").seedFor(ana.get("Player", "ShotSeed") or 0, ana.shots),
			clientTime = S.G.core.S.epoch + S.now(),
			weaponId = "LeverAction",
		})
		S.wait(0.3)
		S.expect(ana.get("Loadout", "IsReloading") ~= true, "a shot does not stop the loading")
		local after = ana.ammo()
		S.expect(after == 3 or after == 4, "four and a shot are %d", after)

		-- ── the crossbow's bolt ─────────────────────────────────────────────

		local ground = ana.root().Position
		local ahead = V(1, 0, 0)
		-- The way with the longest clear line from here.
		do
			local params = S.G.core.T.RaycastParams.new()
			params.FilterDescendantsInstances = { ana.body(), ben.body() }
			local best = 0
			for step = 0, 15 do
				local way = V(math.cos(step * math.pi / 8), 0, math.sin(step * math.pi / 8))
				local hit = S.world():Raycast(ground, way * 90, params)
				local free = if hit then hit.Distance else 90
				if free > best then
					best, ahead = free, way
				end
			end
			S.log("%.0f studs are clear", best)
		end
		ben.place(ground - ahead * 12)
		--[[ A row of bodies one behind the other that stand still, one shot, and who has been hit. ]]
		local function row(gun: string, kinds: { string }): { boolean }
			clear()
			S.expect(inventory:giveWeapon(ana.player, gun))
			ana.switch(Weapons.get(gun).slot)
			S.wait(1.2)
			-- (Calm lets nobody come but the bosses.)
			checks.switch("Calm:off")
			local bodies, health = {}, {}
			for index, kind in kinds do
				local body = infected:spawn(kind, ground + ahead * (9 + 7 * index))
				S.expect(body ~= nil, "no %s", kind)
				bodies[index] = body
			end
			S.wait(0.1)
			-- With the middle of the body as high as the eye, whether it stands or cowers.
			local high = V(0, ana.eye().Y - ground.Y, 0)
			for index, body in bodies do
				local root = body:FindFirstChild("HumanoidRootPart")
				root.Anchored = true
				body:PivotTo(S.G.core.T.CFrame.new(ground + high + ahead * (9 + 7 * index)))
				health[index] = body:FindFirstChildOfClass("Humanoid").Health
			end
			S.wait(0.4)
			ana.nextShot = 0
			ana.aim = "HumanoidRootPart"
			-- Aimed, or it is luck who stands in the way of it.
			ana.fire("SetAimState", true)
			S.wait(0.6)
			local eye = ana.eye()
			S.expect(
				ana.shoot(V(bodies[1]:GetPivot().Position.X, eye.Y, bodies[1]:GetPivot().Position.Z)),
				"no shot"
			)
			S.wait(0.4)
			local hit = {}
			for index, body in bodies do
				local humanoid = body:FindFirstChildOfClass("Humanoid")
				S.log(
					"%s %d %s: %s of %s",
					gun,
					index,
					kinds[index],
					tostring(humanoid and humanoid.Health),
					tostring(health[index])
				)
				hit[index] = not humanoid or humanoid.Health < health[index]
			end
			ana.fire("SetAimState", false)
			checks.switch("Calm:on")
			return hit
		end
		local function said(hit: { boolean }): string
			local out = {}
			for _, one in hit do
				table.insert(out, if one then "x" else "-")
			end
			return table.concat(out)
		end
		local C = "Common"
		local four = said(row("Crossbow", { C, C, C, C }))
		S.expect(four == "xxx-", "a bolt into four: %s", four)
		local tank = said(row("Crossbow", { "Tank", C, C }))
		S.expect(tank == "x--", "a bolt into a Tank: %s", tank)
		local witch = said(row("Crossbow", { C, "Witch", C }))
		S.expect(witch == "xx-", "a bolt into a Witch behind one: %s", witch)
		local lever = said(row("LeverAction", { C, C, C, C }))
		S.expect(lever == "xxx-", "the lever-action into four: %s", lever)
		local eagle = said(row("DesertEagle", { C, C, C, C }))
		S.log("DesertEagle into four: %s", eagle)

		-- ── who hears it ────────────────────────────────────────────────────

		clear()
		local function heard(gun: string): number
			inventory:giveWeapon(ana.player, gun)
			ana.switch("Primary")
			S.wait(3)
			ana.nextShot = 0
			ana.shoot(ana.eye() + V(0, 60, 0))
			S.wait(0.3)
			local noise = infected._noise[ana.player]
			return if noise then noise.weight * noise.reach else 0
		end
		local quiet, loud = heard("Crossbow"), heard("P90")
		S.log("noise: Crossbow %.3f, P90 %.3f", quiet, loud)
		S.expect(
			quiet < 0.05 * 0.46 + 1e-6 and quiet < loud * 0.1,
			"the crossbow is heard: %.3f of %.3f",
			quiet,
			loud
		)

		-- ── on the floor ────────────────────────────────────────────────────

		inventory:giveWeapon(ana.player, "LeverAction", 5, 31)
		ana.switch("Primary")
		S.wait(1)
		local lies = inventory:dropWeapon(ana.player, "Primary")
		S.expect(lies ~= nil, "it cannot be dropped")
		S.wait(0.5)
		local meshes = 0
		for _, part in lies:GetDescendants() do
			if
				part:IsA("MeshPart")
				and string.sub(part.Name, 1, 12) == "LeverAction_"
				and part.Transparency < 1
			then
				meshes += 1
			end
		end
		S.expect(meshes >= 7, "%d of its pieces lie there", meshes)
		ben.place(lies:GetPivot().Position + V(2, 0, 0))
		S.wait(0.5)
		S.expect(inventory:pickup(ben.player, lies), "it cannot be picked up")
		S.expect(inventory:getItem(ben.player, "Primary") == "LeverAction", "Ben has another one")
		ben.switch("Primary")
		S.wait(0.3)
		local five, spare = ben.ammo()
		S.expect(five == 5 and spare == 31, "with %d and %d", five, spare)

		-- The loot takes what is in the game, by the class and by the slot, wherever guns are laid out.
		local seen = {}
		local placer = S.service("ItemPlacer")
		for _ = 1, 600 do
			for _, slot in { "Primary", "Secondary" } do
				local id = placer:_rollItem(slot)
				if id then
					seen[id] = true
				end
			end
		end
		for _, id in lib.IDS do
			S.expect(seen[id], "%s is never found", id)
		end
		clear()
	end,
}
