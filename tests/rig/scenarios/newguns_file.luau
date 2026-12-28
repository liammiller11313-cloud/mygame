--[[
	newguns_file — the five guns that are only there once their file is (Shared/Util/NewGuns), on one server after the
	other with the same stores: no file, the file, no file again, the file again, and files that are not right.

	Without it nobody can find a trace of the five. With it they are bought, carried, built at the bench and used like any
	other. When it is gone somebody who owns one has the gun a new player has in its place, and nothing they had is lost.
]]

local lib: any
return {
	seconds = 1500,
	config = { maps = "none" },
	before = function(S)
		lib = loadchunk(readfile(S.opt("tree") .. "/tests/rig/scenarios/guns_lib.luau"), "=guns_lib")()(S)
	end,
	run = function(S)
		local E = S.E
		local FIVE = lib.IDS
		local function profiles(): any
			return S.service("ProfileService")
		end
		local function join(name: string): any
			local c = S.join(name)
			S.till(function()
				return c.loaded and profiles():isReady(c.player)
			end, 30, name .. "'s profile is there")
			return c
		end
		local function stored(c: any): any
			return E.peek("FL_Profiles_v1", "player_" .. c.player.UserId)
		end
		-- A server that is told again whether it has the file.
		local function server(on: boolean)
			lib.on = on
			S.restart()
			S.wait(1)
		end

		--[[ Every list there is, and whether `id` is in it. ]]
		local function listed(id: string): { string }
			local found = {}
			local function look(where: string, is: boolean)
				if is then
					table.insert(found, where)
				end
			end
			local Weapons, Economy = S.lib("Config/WeaponConfig"), S.lib("Config/EconomyConfig")
			local Smith, Loadouts = S.lib("Config/GunsmithConfig"), S.lib("Config/LoadoutConfig")
			look("WeaponConfig.get", Weapons.get(id) ~= nil)
			look("WeaponConfig.all", Weapons.all()[id] ~= nil)
			look("EconomyConfig.get", Economy.get(id) ~= nil)
			look("EconomyConfig.priceOf", Economy.priceOf(id) ~= nil)
			for _, entry in Economy.stock() do
				look("EconomyConfig.stock", entry.id == id)
			end
			for _, slot in { "Primary", "Secondary" } do
				for _, entry in Economy.inCategory(string.upper(slot)) do
					look("EconomyConfig.inCategory", entry.id == id)
				end
				look("LoadoutConfig.candidates", table.find(Loadouts.candidates(slot), id) ~= nil)
				look("WeaponConfig.idsForSlot", table.find(Weapons.idsForSlot(slot), id) ~= nil)
			end
			look("GunsmithConfig.takes", Smith.takes(id))
			look("GunsmithConfig.guns", Smith.guns()[id] ~= nil)
			look(
				"GunsmithConfig.fits",
				Smith.fits(id, "Trigger") or Smith.fits(id, "Spring") or Smith.fits(id, "ButtPad")
			)
			return found
		end
		-- Nothing in the place is called after one of them, and nothing says a word of them.
		local function traces(tag: string)
			local names = {}
			for _, id in FIVE do
				names[id] = true
				names[S.lib("Config/WeaponConfig").Definitions[id].displayName] = true
			end
			for _, service in { "ReplicatedStorage", "ServerStorage", "Workspace" } do
				for _, thing in S.G.services[service]:GetDescendants() do
					S.expect(not names[thing.Name], "%s: there is a %s in %s", tag, thing.Name, service)
				end
			end
		end

		-- ── no file ─────────────────────────────────────────────────────────

		for _, id in FIVE do
			local found = listed(id)
			S.expect(#found == 0, "without the file %s is in %s", id, table.concat(found, ", "))
		end
		S.expect(
			S.attr("FL_NewGuns") == "",
			"the server says %s without a file",
			tostring(S.attr("FL_NewGuns"))
		)
		traces("without the file")
		local ana = join("Ana")
		profiles():addDollars(ana.player, 60000)
		local had = profiles():getDollars(ana.player)
		for _, id in FIVE do
			ana.fire("PurchaseItem", id)
			S.wait(0.5)
			ana.fire("SetPurchaseGoal", id)
			S.expect(not profiles():owns(ana.player, id), "%s was sold without its file", id)
		end
		S.expect(profiles():getDollars(ana.player) == had, "something was paid for")
		S.expect(profiles():getGoal(ana.player) == "", "one can be saved for without its file")
		S.expect(profiles():grant(ana.player, "UMP45") == false, "the free gun is not theirs")

		-- ── the file ────────────────────────────────────────────────────────

		server(true)
		S.expect(
			S.attr("FL_NewGuns") == table.concat(FIVE, ","),
			"with the file the server says %s",
			tostring(S.attr("FL_NewGuns"))
		)
		for _, id in FIVE do
			local found = listed(id)
			S.expect(#found >= 11, "with the file %s is only in %s", id, table.concat(found, ", "))
		end
		ana = join("Ana")
		for _, id in FIVE do
			local price = S.lib("Config/EconomyConfig").priceOf(id)
			local before = profiles():getDollars(ana.player)
			ana.fire("PurchaseItem", id)
			S.wait(1)
			S.expect(profiles():owns(ana.player, id), "%s was not sold", id)
			S.expect(
				before - profiles():getDollars(ana.player) == price,
				"%s costs something else than $%d",
				id,
				price
			)
		end
		ana.fire(
			"SetLoadout",
			{ index = 1, slots = { Primary = "LeverAction", Secondary = "DesertEagle", Melee = "Knife" } }
		)
		S.wait(0.5)
		ana.fire(
			"SetLoadout",
			{ index = 2, slots = { Primary = "Crossbow", Secondary = "M1911A1", Melee = "Knife" } }
		)
		S.wait(0.5)
		ana.fire(
			"SetLoadout",
			{ index = 3, slots = { Primary = "P90", Secondary = "M1911A1", Melee = "Knife" } }
		)
		S.wait(0.5)
		local first = profiles():activeLoadout(ana.player)
		S.expect(
			first.Primary == "LeverAction" and first.Secondary == "DesertEagle",
			"the loadout is %s",
			first.Primary
		)
		-- At the bench: a level, and a part of each that has one.
		profiles():addGunXp(ana.player, "LeverAction", 40000)
		S.expect(
			profiles():setGunName(ana.player, "LeverAction", "OLD FAITHFUL", "OLD FAITHFUL"),
			"it takes no name"
		)
		profiles():recordWeapons(ana.player, { LeverAction = 120, Crossbow = 7, UMP45 = 3 })
		local level = profiles():getGunLevel(ana.player, "LeverAction")
		S.expect(level > 1, "it has no level")
		local bob = join("Bob")
		profiles():addDollars(bob.player, 100)
		bob.fire("SetPurchaseGoal", "P90")
		S.wait(0.5)
		S.expect(profiles():getGoal(bob.player) == "P90", "Bob saves for %s", profiles():getGoal(bob.player))

		-- ── gone ────────────────────────────────────────────────────────────

		server(false)
		for _, id in FIVE do
			S.expect(#listed(id) == 0, "with the file gone %s is in %s", id, table.concat(listed(id), ", "))
		end
		traces("with the file gone")
		ana, bob = join("Ana"), join("Bob")
		local now = profiles():activeLoadout(ana.player)
		S.expect(
			now.Primary == "UMP45" and now.Secondary == "M1911A1",
			"in its place there is %s, %s",
			now.Primary,
			now.Secondary
		)
		S.expect(not profiles():owns(ana.player, "LeverAction"), "it is owned without being there")
		S.expect(
			profiles():getGoal(bob.player) == "",
			"Bob still saves for %s",
			profiles():getGoal(bob.player)
		)
		local sent = ana.last.ProfileSynced and ana.last.ProfileSynced[1]
		S.expect(sent ~= nil, "no profile was sent")
		local function said(value: any): string?
			if type(value) == "string" then
				return if table.find(FIVE, value) then value else nil
			elseif type(value) == "table" then
				for key, inner in value do
					local found = said(key) or said(inner)
					if found then
						return found
					end
				end
			end
			return nil
		end
		S.expect(said(sent) == nil, "the client is told of the %s", tostring(said(sent)))
		-- Another gun in the third loadout, and in the first one only another knife: the wish for a rifle stays there.
		profiles():addDollars(ana.player, 20000)
		ana.fire("PurchaseItem", "M4A1")
		S.wait(1)
		ana.fire(
			"SetLoadout",
			{ index = 3, slots = { Primary = "M4A1", Secondary = "M1911A1", Melee = "Knife" } }
		)
		S.wait(0.5)
		ana.fire("SetLoadout", {
			index = 1,
			slots = { Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife", Ability1 = "" },
		})
		S.wait(0.5)
		profiles():recordWeapons(ana.player, { M4A1 = 5 })
		S.expect(profiles():flush(ana.player), "it could not be saved")
		local raw = stored(ana)
		S.expect(
			raw.owned.LeverAction == true and raw.owned.P90 == true,
			"what is owned was written without the gun"
		)
		S.expect(
			raw.weaponKills.LeverAction == 120,
			"its kills were written as %s",
			tostring(raw.weaponKills.LeverAction)
		)
		S.expect(
			raw.loadouts[1].Primary == "LeverAction",
			"the loadout was written with a %s",
			tostring(raw.loadouts[1].Primary)
		)
		S.expect(
			raw.loadouts[3].Primary == "M4A1",
			"the third one was written with a %s",
			tostring(raw.loadouts[3].Primary)
		)

		-- ── back ────────────────────────────────────────────────────────────

		server(true)
		ana, bob = join("Ana"), join("Bob")
		now = profiles():activeLoadout(ana.player)
		S.expect(
			now.Primary == "LeverAction" and now.Secondary == "DesertEagle",
			"back, and there is a %s",
			now.Primary
		)
		local kits = profiles():getLoadouts(ana.player)
		S.expect(kits[2].Primary == "Crossbow", "the second loadout has a %s", kits[2].Primary)
		S.expect(kits[3].Primary == "M4A1", "the one they changed has a %s", kits[3].Primary)
		for _, id in FIVE do
			S.expect(profiles():owns(ana.player, id), "%s has to be bought again", id)
		end
		S.expect(profiles():getGunLevel(ana.player, "LeverAction") == level, "its level is gone")
		S.expect(stored(ana).smith.guns.LeverAction.name == "OLD FAITHFUL", "its name is gone")
		S.expect(profiles():getGoal(bob.player) == "P90", "Bob saves for %s", profiles():getGoal(bob.player))

		-- ── files that are not right ────────────────────────────────────────

		lib.without = "Lever"
		server(true)
		S.expect(
			S.attr("FL_NewGuns") == "MAC10,P90,DesertEagle,Crossbow",
			"a lever is missing: %s",
			tostring(S.attr("FL_NewGuns"))
		)
		S.expect(S.printed("not in the game", 0) ~= nil, "nobody is told why it is not there")
		S.expect(#listed("LeverAction") == 0, "half a gun is in the game")
		lib.without, lib.picture = nil, false
		server(true)
		S.expect(S.attr("FL_NewGuns") == "", "gray guns are in the game: %s", tostring(S.attr("FL_NewGuns")))
		lib.picture, lib.only = nil, { "Crossbow", "MAC10" }
		server(true)
		S.expect(
			S.attr("FL_NewGuns") == "MAC10,Crossbow",
			"two were imported: %s",
			tostring(S.attr("FL_NewGuns"))
		)
		ana = join("Ana")
		now = profiles():getLoadouts(ana.player)
		S.expect(
			now[1].Primary == "UMP45" and now[2].Primary == "Crossbow",
			"%s and %s",
			now[1].Primary,
			now[2].Primary
		)
	end,
}
