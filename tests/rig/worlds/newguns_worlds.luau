--[[
	newguns_worlds — the five guns that need their file (Shared/Util/NewGuns) in a profile that goes round: from a server
	with the file to one of an older build that has never heard of them, to one of this build without the file, and home.

	It has no stores and no servers of its own: newguns_worlds.py puts it behind those of saving_worlds.luau.
]]

local LIST = { "Economy/ProfileService" }
local FIVE = { "MAC10", "P90", "DesertEagle", "LeverAction", "Crossbow" }

-- A server of this build, with the file or without.
local function modern(file: boolean, only: { string }?): any
	return world("new", LIST, function(made)
		E.require(made.find("ReplicatedStorage/Shared/Util/NewGuns"))
			.settle(if file then only or FIVE else {})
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
-- Somebody with all five, and something of everything on them.
local function own(id: number)
	visit(modern(true), id, function(p, player)
		p:addDollars(player, 90000)
		for _, gun in FIVE do
			check("they get the " .. gun, p:grant(player, gun))
		end
		p:grant(player, "M4A1")
		p:setLoadout(player, 1, { Primary = "LeverAction", Secondary = "DesertEagle", Melee = "Knife" })
		p:setLoadout(player, 2, { Primary = "Crossbow", Secondary = "M1911A1", Melee = "Knife" })
		p:setLoadout(player, 3, { Primary = "P90", Secondary = "M1911A1", Melee = "Knife" })
		p:addGunXp(player, "LeverAction", 90000)
		p:setGunName(player, "LeverAction", "OLD FAITHFUL", "OLD FAITHFUL")
		p:recordWeapons(player, { LeverAction = 700, Crossbow = 31, M4A1 = 12 })
		p:setActiveLoadout(player, 1)
	end)
end
-- All of it, as it was.
local function whole(what: string, p: any, player: any, id: number, kits: { string })
	for _, gun in FIVE do
		check(what .. ": the " .. gun .. " is theirs", p:owns(player, gun))
	end
	for index, wanted in kits do
		check(what .. ": loadout " .. index, kit(p, player, index) == wanted, kit(p, player, index))
	end
	check(
		what .. ": the level",
		p:getGunLevel(player, "LeverAction") > 5,
		p:getGunLevel(player, "LeverAction")
	)
end
local FIRST = { "LeverAction DesertEagle", "Crossbow M1911A1", "P90 M1911A1" }

local older = {}
for name in BUILDS do
	if name ~= "new" then
		table.insert(older, name)
	end
end
table.sort(older)

for at, build in older do
	scene(build .. ": there and back, once and three times", function()
		local id = 5000 + at
		own(id)
		for turn = 1, 3 do
			visit(world(build, LIST), id, function(p, player)
				check(
					"a gun of that build is in the hand",
					kit(p, player, 1) == "UMP45 M1911A1",
					kit(p, player, 1)
				)
				p:addDollars(player, 100)
				p:recordWeapons(player, { UMP45 = 5 })
				p:addXp(player, 50)
			end)
			visit(modern(true), id, function(p, player)
				whole(build .. " " .. turn, p, player, id, FIRST)
			end)
		end
		local raw = profileOf(id)
		check("the kills of the rifle", raw.weaponKills.LeverAction == 700, raw.weaponKills.LeverAction)
		check("and of the crossbow", raw.weaponKills.Crossbow == 31, raw.weaponKills.Crossbow)
		check("and what was done over there", raw.weaponKills.UMP45 == 15, raw.weaponKills.UMP45)
		check("its name", raw.smith.guns.LeverAction.name == "OLD FAITHFUL")
	end)

	scene(build .. ": and over a server without the file, both ways round", function()
		local id = 5100 + at
		own(id)
		for turn = 1, 2 do
			visit(world(build, LIST), id)
			visit(modern(false), id, function(p, player)
				check(
					"nothing of the five is theirs without the file",
					not p:owns(player, "LeverAction") and not p:owns(player, "Crossbow")
				)
				check(
					"and another gun is in the hand",
					kit(p, player, 1) == "UMP45 M1911A1",
					kit(p, player, 1)
				)
			end)
			if turn == 2 then
				visit(world(build, LIST), id)
				visit(modern(false), id)
			end
		end
		visit(modern(true), id, function(p, player)
			whole(build .. " and none", p, player, id, FIRST)
		end)
	end)

	scene(build .. ": what somebody chooses over there stays", function()
		local id = 5200 + at
		own(id)
		visit(world(build, LIST), id, function(p, player)
			check(
				"the other rifle is taken",
				p:setLoadout(player, 1, { Primary = "M4A1", Secondary = "M1911A1", Melee = "Knife" }) ~= nil
			)
		end)
		visit(modern(true), id, function(p, player)
			whole(
				build .. " chosen",
				p,
				player,
				id,
				{ "M4A1 DesertEagle", "Crossbow M1911A1", "P90 M1911A1" }
			)
			-- And here, with the file, back to the first pistol: that is no gap to be filled.
			p:setLoadout(player, 1, { Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" })
		end)
		for _ = 1, 2 do
			visit(world(build, LIST), id)
			visit(modern(true), id, function(p, player)
				check("what was put away stays away", kit(p, player, 1) == "UMP45 M1911A1", kit(p, player, 1))
			end)
		end
	end)

	scene(build .. ": what is being saved for", function()
		local id = 5300 + at
		visit(modern(true), id, function(p, player)
			p:setGoal(player, "P90")
			check("the pin is set", p:getGoal(player) == "P90")
		end)
		visit(modern(false), id, function(p, player)
			check("without the file there is none", p:getGoal(player) == "", p:getGoal(player))
		end)
		visit(modern(true), id, function(p, player)
			check("and with it, it is there", p:getGoal(player) == "P90", p:getGoal(player))
		end)
		visit(world(build, LIST), id)
		visit(modern(true), id, function(p, player)
			check("over the older one too", p:getGoal(player) == "P90", p:getGoal(player))
			p:setGoal(player, "")
		end)
		visit(modern(true), id, function(p, player)
			check("and taken off it stays off", p:getGoal(player) == "", p:getGoal(player))
		end)
	end)

	scene(build .. ": somebody who has none of them", function()
		local id = 5400 + at
		visit(world(build, LIST), id, function(p, player)
			p:addDollars(player, 500)
			p:grant(player, "M4A1")
			p:setLoadout(player, 1, { Primary = "M4A1", Secondary = "M1911A1", Melee = "Knife" })
		end)
		local before = profileOf(id)
		visit(modern(true), id)
		local after = profileOf(id)
		equal("the guns", after.owned, before.owned)
		equal("the loadouts", after.loadouts, before.loadouts)
		check(
			"and nothing is written about guns",
			not (after.smith and after.smith.guns.Keepsakes and after.smith.guns.Keepsakes.arms)
		)
	end)
end

scene("two of them only", function()
	local id = 5500
	own(id)
	visit(modern(true, { "Crossbow", "MAC10" }), id, function(p, player)
		check(
			"one is there",
			p:owns(player, "Crossbow") and kit(p, player, 2) == "Crossbow M1911A1",
			kit(p, player, 2)
		)
		check(
			"one is not",
			not p:owns(player, "P90") and kit(p, player, 3) == "UMP45 M1911A1",
			kit(p, player, 3)
		)
	end)
	visit(modern(true), id, function(p, player)
		whole("two", p, player, id, FIRST)
	end)
end)

scene("wrong types in the second copy", function()
	local id = 5600
	own(id)
	local base = profileOf(id)
	local junk: { any } = {
		5,
		"text",
		{ 1, 2 },
		{ owned = 4, kills = "x", loadouts = true, goal = 7 },
		{
			owned = { LeverAction = "yes", Nothing = true },
			kills = { LeverAction = -4, Crossbow = "many", M4A1 = 1e300 },
		},
		{
			loadouts = {
				["1"] = {
					Primary = 5,
					Secondary = { gun = "M4A1", instead = "M1911A1" },
					Melee = { gun = {} },
				},
				x = 1,
			},
		},
		{ goal = "Nothing", callsign = 9 },
	}
	for at, value in junk do
		local record = decode(jsonencode(base))
		record.smith.guns.Keepsakes.arms = value
		putProfile(5600 + at, record)
		for _, file in { true, false, true } do
			visit(modern(file), 5600 + at, function(p, player)
				if file then
					whole("junk " .. at, p, player, 5600 + at, FIRST)
					check("and no other gun came of it", not p:owns(player, "AKM"))
				end
			end)
		end
		local raw = profileOf(5600 + at)
		check(
			"the kills stay what they were",
			raw.weaponKills.LeverAction == 700 and raw.weaponKills.M4A1 == 12,
			raw.weaponKills.LeverAction
		)
	end
end)

for _, warning in E.warnings do
	print("  warned x" .. warning.count .. ": " .. warning.message)
end
print(string.format("%d right, %d wrong, %d errors", passed, failed, #S.errors))
exit(if failed == 0 and #S.errors == 0 then 0 else 1)
