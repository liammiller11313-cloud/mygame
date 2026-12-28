--[[
	newguns_rules — the five guns that come with their own file (Shared/Util/NewGuns) against somebody whose client has been
	changed: no gun is had without paying for it, none stands in a slot it does not belong in, none takes a part it has no
	place for, none shoots faster than it may, whatever is sent and however often. And what a gun is quiet for: a nest and a
	Witch sleep on beside the crossbow, and wake for any other.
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
		local Economy = S.lib("Config/EconomyConfig")
		local Pattern = S.lib("Util/ShotPattern")
		local V = vector.create
		local profiles = S.service("ProfileService")

		-- ── in the menu ─────────────────────────────────────────────────────

		local eve = S.join("Eve")
		S.till(function()
			return eve.loaded and profiles:isReady(eve.player)
		end, 30, "a profile")
		local function kit(): string
			local now = profiles:activeLoadout(eve.player)
			return now.Primary .. " " .. now.Secondary
		end
		local poor = profiles:getDollars(eve.player)
		for _, id in lib.IDS do
			eve.fire("PurchaseItem", id)
			S.wait(0.4)
			eve.fire("SetLoadout", { index = 1, slots = { Primary = id, Secondary = id, Melee = id } })
			S.wait(0.4)
			eve.fire("SmithFit", { weaponId = id, build = { parts = {}, paint = "Rust" } })
			eve.fire("SmithName", { weaponId = id, text = "MINE" })
			S.wait(0.6)
			S.expect(not profiles:holds(eve.player, id), "%s is had without paying", id)
			S.expect(kit() == "UMP45 M1911A1", "%s asked for, and there is %s", id, kit())
			S.expect(profiles:getGun(eve.player, id) == "", "somebody else's %s was worked on", id)
		end
		S.expect(profiles:getDollars(eve.player) == poor, "something was paid for nothing")

		-- Bought with one press after the other in the same moment: once.
		profiles:addDollars(eve.player, 90000)
		for _, id in lib.IDS do
			local before = profiles:getDollars(eve.player)
			for _ = 1, 5 do
				eve.fire("PurchaseItem", id)
			end
			S.wait(1)
			local paid = before - profiles:getDollars(eve.player)
			S.expect(paid == Economy.priceOf(id), "five presses for the %s cost $%d", id, paid)
		end
		-- And each only where it belongs.
		for _, id in lib.IDS do
			eve.fire("SetLoadout", { index = 1, slots = { Primary = id, Secondary = id, Melee = id } })
			S.wait(0.6)
			local now = profiles:activeLoadout(eve.player)
			local slot = Weapons.get(id).slot
			S.expect(now[slot] == id, "%s is not taken", id)
			S.expect(now.Melee == "Knife", "%s for a blade", id)
			S.expect(now.Primary ~= now.Secondary, "%s twice", id)
		end
		-- At the bench: everything there is, on every one of them. What it has no place for is not on it.
		local Smith = S.lib("Config/GunsmithConfig")
		for id in Smith.Parts do
			profiles:grantOnBench(eve.player, id)
		end
		for _, id in lib.IDS do
			profiles:addGunXp(eve.player, id, 1e6)
			for part, definition in Smith.Parts do
				profiles:setBuild(eve.player, id, { parts = { [definition.slot] = part } })
				local on = profiles:get(eve.player).smith.guns[id].parts or {}
				S.expect(
					(on[definition.slot] == part) == Smith.fits(id, part),
					"%s: %s is %s",
					id,
					part,
					tostring(on[definition.slot])
				)
			end
			profiles:setBuild(eve.player, id, { parts = {} })
		end
		--[[ And what it does take does something for it. One round and then the string: nothing about how fast the
		     trigger comes back, or how the next shot of a row flies, is worth a cent on such a gun. ]]
		for id, places in Smith.guns() do
			if Weapons.get(id).magSize == 1 then
				S.expect(
					places.Action == nil and places.Mag == nil,
					"%s is sold what does nothing for it",
					id
				)
			end
		end
		S.leave(eve)
		S.wait(1)

		-- ── in a round ──────────────────────────────────────────────────────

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
		local home = ana.root().Position

		local function send(id: string, way: any?)
			ana.shots += 1
			ana.fire("FireWeapon", {
				origin = ana.eye(),
				direction = way or V(0, 1, 0),
				seed = Pattern.seedFor(ana.get("Player", "ShotSeed") or 0, ana.shots),
				clientTime = S.G.core.S.epoch + S.now(),
				weaponId = id,
			})
		end
		local spent = 0
		local counting = S.service("BallisticsService").fired:connect(function(who)
			if who == ana.player then
				spent += 1
			end
		end)

		--[[ A shot and new rounds, asked for again and again, whatever the gun is doing. How many come of it is what
		     the gun's own pace allows, with what is given for a bad line (EARLY, once in a magazine). ]]
		local EARLY = 0.3
		for _, id in lib.IDS do
			local gun = Weapons.get(id)
			inventory:giveWeapon(ana.player, if gun.slot == "Primary" then "M1911A1" else "UMP45", 1)
			inventory:giveWeapon(ana.player, id)
			ana.switch(gun.slot)
			S.wait(1.5)
			spent = 0
			local at = S.now()
			--[[ Somebody at an ammo crate has it filled in between, and the gun in the other hand with it: that one
			     shoots nothing here, so its count tells. ]]
			local other = if gun.slot == "Primary" then "SecondaryAmmo" else "PrimaryAmmo"
			local had, filled = ana.player:GetAttribute("FL_" .. other) or 0, 0
			-- (Not more than twenty a second: past that the server hears none of them.)
			while S.now() - at < 12 do
				send(id)
				ana.fire("ReloadWeapon", id)
				S.wait(0.05)
				local now = ana.player:GetAttribute("FL_" .. other) or 0
				filled += if now > had then 1 else 0
				had = now
			end
			local pace = Weapons.getFireDelay(gun)
			local most
			if gun.reloadPerShell > 0 then
				most = (12 + EARLY) / pace + 1
			else
				local round = (gun.magSize - 1) * pace + math.max(gun.reloadTime - 0.25, pace) - EARLY
				local whole = math.floor(12 / round)
				most = whole * gun.magSize + math.min((12 - whole * round + EARLY) / pace + 1, gun.magSize)
			end
			most += filled * gun.magSize
			S.log("%s: %d shots in 12 s, %.1f at the most, filled %d times", id, spent, most, filled)
			S.expect(spent <= most, "%s shot %d times, %.1f are right", id, spent, most)
			S.expect(spent >= most * 0.5, "%s shot %d times only, of %.1f", id, spent, most)
		end

		-- The one in the other hand does not shoot, and neither does one that nobody has.
		inventory:giveWeapon(ana.player, "Crossbow")
		inventory:giveWeapon(ana.player, "DesertEagle")
		ana.switch("Secondary")
		S.wait(1)
		spent = 0
		for _, id in { "Crossbow", "P90", "crossbow", "Lever-Action" } do
			send(id)
			S.wait(0.7)
		end
		S.expect(spent == 0, "%d shots with a gun that is not in the hand", spent)
		-- Drawn by changing hands: the string is not quicker for that.
		ana.switch("Primary")
		S.wait(1)
		spent = 0
		local at = S.now()
		while S.now() - at < 6 do
			send("Crossbow")
			ana.fire("ReloadWeapon", "Crossbow")
			S.wait(0.1)
			ana.switch("Secondary")
			S.wait(0.1)
			ana.switch("Primary")
			S.wait(0.1)
		end
		S.expect(spent <= 1, "%d bolts by changing hands", spent)
		-- And nothing is loaded that is not carried.
		inventory:giveWeapon(ana.player, "Crossbow", 1, 1)
		ana.switch("Primary")
		S.wait(1)
		spent = 0
		at = S.now()
		while S.now() - at < 6 do
			send("Crossbow")
			ana.fire("ReloadWeapon", "Crossbow")
			S.wait(0.1)
		end
		S.expect(spent == 2, "two bolts are %d", spent)

		-- ── who wakes ───────────────────────────────────────────────────────

		local sleepers = S.service("SleeperService")
		checks.switch("Calm:off")
		clear()
		local function shootOnce(gun: string)
			inventory:giveWeapon(ana.player, gun)
			ana.switch(Weapons.get(gun).slot)
			S.wait(1.2)
			local had = spent
			send(gun)
			S.wait(0.3)
			S.expect(spent == had + 1, "the %s did not shoot", gun)
		end
		local nest
		for _ = 1, 40 do
			nest = sleepers:layFor(5, 40, 200)
			if nest then
				break
			end
			S.wait(1)
		end
		if S.expect(nest ~= nil, "no nest can be laid") ~= false and nest then
			S.till(function()
				return not nest.pending
			end, 20, "the nest lies there")
			-- Half as far from it as a shot is heard, and too far for them to feel somebody there.
			local spot = nest.centre + V(23, 0, 0)
			ana.place(spot)
			ben.place(home)
			S.wait(0.1)
			for _ = 1, 3 do
				shootOnce("Crossbow")
			end
			S.expect(sleepers:isAsleep(nest), "a nest wakes for the crossbow")
			if sleepers:isAsleep(nest) then
				shootOnce("LeverAction")
				S.expect(not sleepers:isAsleep(nest), "a nest sleeps through the lever-action")
			end
		end
		clear()
		ana.place(home)
		S.wait(1)
		local witch = infected:spawn("Witch", home + V(40, 0, 0))
		if S.expect(witch ~= nil, "no Witch") ~= false and witch then
			S.wait(1)
			local function sits(): boolean
				return string.sub(tostring(witch:GetAttribute("FL_Act")), 1, 5) == "mourn"
			end
			for _ = 1, 3 do
				shootOnce("Crossbow")
			end
			S.expect(sits(), "the Witch gets up for the crossbow")
			shootOnce("LeverAction")
			S.wait(0.5)
			S.expect(not sits(), "the Witch sits through the lever-action")
		end
		counting:disconnect()
	end,
}
