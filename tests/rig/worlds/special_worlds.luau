--[[
	special_worlds — the two weapons out of a game pass (Shared/Util/NewGuns, PassConfig) in a profile that goes round:
	from a server with their file to one of an older build, or of this one without the file, and home. The build that
	brought the five guns before them knows the copy those are kept in and writes it again with nothing in it but the
	five, so these two have one of their own (ProfileService, "A GUN THAT IS NOT THERE TODAY").

	It has no stores and no servers of its own: special_worlds.py puts it behind those of saving_worlds.luau.
]]

local LIST = { "Economy/ProfileService" }
local FIVE = { "MAC10", "P90", "DesertEagle", "LeverAction", "Crossbow" }
local ALL = { "MAC10", "P90", "DesertEagle", "LeverAction", "Crossbow", "Lamplighter", "FourthOfJuly" }

-- A server of a build, with the guns that are in its files.
local function server(build: string, guns: { string }): any
	return world(build, LIST, function(made)
		local ok, new = pcall(function()
			return E.require(made.find("ReplicatedStorage/Shared/Util/NewGuns"))
		end)
		if ok and new then
			new.settle(guns)
		end
	end)
end
local function visit(w: any, id: number, f: ((any, any) -> ())?)
	local player = w.join(id)
	check("it loads on " .. w.build, ready(w, player) and not w.profiles:isDegraded(player))
	if f then
		f(w.profiles, player)
	end
	w.leave(player)
	run(3)
end
local function kit(p: any, player: any, index: number): string
	local loadout = p:getLoadouts(player)[index]
	return loadout.Primary .. " " .. loadout.Secondary
end
-- Somebody with both passes, and one of the five beside them.
local function own(id: number)
	visit(server("new", ALL), id, function(p, player)
		p:addDollars(player, 90000)
		p:grantPass(player, "LamplighterPass")
		p:grantPass(player, "FourthOfJulyPass")
		p:grant(player, "LeverAction")
		p:grant(player, "M4A1")
		p:setLoadout(player, 1, { Primary = "Lamplighter", Secondary = "FourthOfJuly", Melee = "Knife" })
		p:setLoadout(player, 2, { Primary = "LeverAction", Secondary = "FourthOfJuly", Melee = "Knife" })
		p:setLoadout(player, 3, { Primary = "M4A1", Secondary = "M1911A1", Melee = "Knife" })
		p:recordWeapons(player, { Lamplighter = 321, FourthOfJuly = 45, LeverAction = 700, M4A1 = 12 })
		p:setActiveLoadout(player, 1)
		check("it is taken", kit(p, player, 1) == "Lamplighter FourthOfJuly", kit(p, player, 1))
	end)
end
local FIRST = { "Lamplighter FourthOfJuly", "LeverAction FourthOfJuly", "M4A1 M1911A1" }
local function whole(what: string, p: any, player: any, kits: { string })
	for index, wanted in kits do
		check(what .. ": loadout " .. index, kit(p, player, index) == wanted, kit(p, player, index))
	end
	local spawn = p:activeLoadout(player)
	check(
		what .. ": in the hand",
		spawn.Primary .. " " .. spawn.Secondary == kits[1],
		spawn.Primary .. " " .. spawn.Secondary
	)
end
local function kills(what: string, id: number)
	local raw = profileOf(id)
	check(what .. ": the kills of the lamp", raw.weaponKills.Lamplighter == 321, raw.weaponKills.Lamplighter)
	check(what .. ": of the rocket", raw.weaponKills.FourthOfJuly == 45, raw.weaponKills.FourthOfJuly)
	check(what .. ": of the rifle", raw.weaponKills.LeverAction == 700, raw.weaponKills.LeverAction)
	check(what .. ": the passes", raw.passGrants.LamplighterPass and raw.passGrants.FourthOfJulyPass)
end

local older = {}
for name in BUILDS do
	if name ~= "new" then
		table.insert(older, name)
	end
end
table.sort(older)

for at, build in older do
	scene(build .. ": there and back, three times", function()
		local id = 6000 + at
		own(id)
		for turn = 1, 3 do
			for _ = 1, turn do
				visit(server(build, FIVE), id, function(p, player)
					local first = kit(p, player, 1)
					check("a gun of that build is in the hand", first == "UMP45 M1911A1", first)
					p:addDollars(player, 100)
					p:recordWeapons(player, { UMP45 = 5 })
				end)
			end
			visit(server("new", ALL), id, function(p, player)
				whole(build .. " " .. turn, p, player, FIRST)
			end)
			kills(build .. " " .. turn, id)
		end
		check(
			"what was done over there",
			profileOf(id).weaponKills.UMP45 == 30,
			profileOf(id).weaponKills.UMP45
		)
	end)

	scene(build .. ": and over servers of this build without the file", function()
		local id = 6100 + at
		own(id)
		for turn = 1, 2 do
			visit(server(build, FIVE), id)
			visit(server("new", if turn == 1 then FIVE else {}), id, function(p, player)
				check("no lamp without the file", kit(p, player, 1) == "UMP45 M1911A1", kit(p, player, 1))
				check("nor in the hand", p:activeLoadout(player).Primary == "UMP45")
				check("and nobody reads its name", p:get(player).weaponKills.Lamplighter == nil)
			end)
			visit(server(build, FIVE), id)
		end
		visit(server("new", ALL), id, function(p, player)
			whole(build .. " and none", p, player, FIRST)
		end)
		kills(build .. " and none", id)
	end)

	scene(build .. ": what somebody chooses over there stays", function()
		local id = 6200 + at
		own(id)
		visit(server(build, FIVE), id, function(p, player)
			p:setLoadout(player, 1, { Primary = "M4A1", Secondary = "M1911A1", Melee = "Knife" })
		end)
		visit(server("new", ALL), id, function(p, player)
			whole(
				build .. " chosen",
				p,
				player,
				{ "M4A1 FourthOfJuly", "LeverAction FourthOfJuly", "M4A1 M1911A1" }
			)
			p:setLoadout(player, 1, { Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" })
		end)
		for _ = 1, 2 do
			visit(server(build, FIVE), id)
			visit(server("new", ALL), id, function(p, player)
				check("what was put away stays away", kit(p, player, 1) == "UMP45 M1911A1", kit(p, player, 1))
			end)
		end
	end)

	scene(build .. ": somebody who has neither", function()
		local id = 6300 + at
		visit(server(build, FIVE), id, function(p, player)
			p:addDollars(player, 500)
			p:grant(player, "M4A1")
			p:setLoadout(player, 1, { Primary = "M4A1", Secondary = "M1911A1", Melee = "Knife" })
		end)
		local before = profileOf(id)
		visit(server("new", ALL), id, function(p, player)
			p:setLoadout(player, 2, { Primary = "Lamplighter", Secondary = "FourthOfJuly", Melee = "Knife" })
			local spawn = p:getLoadouts(player)[2]
			check(
				"neither is taken without a pass",
				spawn.Primary == "UMP45" and spawn.Secondary == "M1911A1"
			)
		end)
		local after = profileOf(id)
		equal("the guns", after.owned, before.owned)
		equal("the loadouts", after.loadouts, before.loadouts)
	end)
end

scene("wrong types in the copy", function()
	local id = 6400
	own(id)
	local base = profileOf(id)
	local junk: { any } = {
		5,
		"text",
		{ 1, 2 },
		{ owned = 4, kills = "x", loadouts = true, goal = 7, grants = 3 },
		{ kills = { Lamplighter = -4, FourthOfJuly = "many", M4A1 = 1e300, LeverAction = 9e9 } },
		{ grants = { Nothing = true, BrickbattlerPack = "yes", LamplighterPass = 4 } },
		{
			loadouts = {
				["1"] = {
					Primary = 5,
					Secondary = { gun = "M4A1", instead = "M1911A1" },
					Melee = { gun = {} },
				},
				["2"] = "x",
				x = 1,
			},
		},
		{ goal = "Lamplighter", callsign = 9 },
	}
	for at, value in junk do
		local record = decode(jsonencode(base))
		record.smith.guns.Keepsakes.arms7 = value
		putProfile(6400 + at, record)
		visit(server("new", ALL), 6400 + at, function(p, player)
			whole("junk " .. at, p, player, FIRST)
		end)
		kills("junk " .. at, 6400 + at)
	end
end)

for _, warning in E.warnings do
	print("  warned x" .. warning.count .. ": " .. warning.message)
end
print(string.format("%d right, %d wrong, %d errors", passed, failed, #S.errors))
exit(if failed == 0 and #S.errors == 0 then 0 else 1)
