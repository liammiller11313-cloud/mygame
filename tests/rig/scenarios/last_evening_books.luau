--[[
	last_evening_books — one evening of four people who own and carry the five new guns, over two servers: the first has
	their file, the second has not, and then it is there again. Classic lost, EVERY MAN, Classic won, Campaign and
	VERSUS with both of its halves, one after the other, with real fighting in each. After every round
	the poster, the row in RECORDS, the record of a life and the kills by gun have to say the same number of kills, and
	what is written when somebody goes is what they had. A gun somebody has put down is somebody else's in that round and
	nobody's in the next; the one who has it takes it to the workbench.

	    seconds=40 (of fighting in each round)
]]

local lib: any
return {
	seconds = 6000,
	config = { studio = true },
	before = function(S)
		lib = loadchunk(readfile(S.opt("tree") .. "/tests/rig/scenarios/guns_lib.luau"), "=guns_lib")()(S)
		lib.on = true
	end,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local PICKUP = S.lib("Net/Attributes").Pickup
		local names = { "Ana", "Ben", "Cat", "Dan" }
		local guns = { "MAC10", "P90", "LeverAction", "Crossbow" }
		local function profiles(): any
			return S.service("ProfileService")
		end
		local function stored(c: any): any
			return S.E.peek("FL_Profiles_v1", "player_" .. c.player.UserId)
		end
		local clients: { any } = {}
		local function come()
			clients = {}
			for _, name in names do
				table.insert(clients, S.join(name))
			end
			for _, c in clients do
				S.till(function()
					return c.loaded and profiles():isReady(c.player)
				end, 40, c.name .. " has a profile")
			end
		end
		local function sum(kills: any): number
			local n = 0
			for _, count in kills or {} do
				n += count
			end
			return n
		end
		-- What a gun has killed in somebody's life, whether it is there today or not, by what would be written.
		local function book(c: any): any
			local life = profiles():getLifetime(c.player)
			local profile = profiles():get(c.player)
			return {
				kills = life.kills,
				rounds = life.rounds,
				guns = sum(profile.weaponKills) + sum(profile.arms.kills),
				rows = #profiles():getHistory(c.player),
				dollars = profiles():getDollars(c.player),
			}
		end

		local function play(mode: string, outcome: string, map: string?, act: (() -> ())?)
			local tag = mode .. " " .. outcome
			local round = S.service("RoundService")
			S.round({ mode = mode, map = map, clients = clients, difficulty = nil })
			S.ready(clients)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
					and (S.attr(GA.WavePhase) == "Active" or mode == "Campaign")
			end, 240, tag .. ": it is on")
			local before, poster = {}, nil
			for _, c in clients do
				before[c.name] = book(c)
				c.on("RoundEnded", function(payload)
					poster = payload
				end)
			end
			local help = S.use("checks").help(clients)
			if act then
				act()
			end
			local team = S.use("bots").team(clients, { skill = 0.9 })
			S.wait(S.opt("seconds", 40))
			S.use("bots").stop(team)
			help()
			poster = nil
			round:endRound(outcome)
			S.wait(4)
			S.expect(poster ~= nil, "%s: no poster", tag)
			local all = 0
			for _, c in clients do
				local now, was = book(c), before[c.name]
				local said = poster and poster.scores[c.name]
				local kills = said and said.kills or 0
				all += kills
				S.expect(
					now.rows == math.min(was.rows + 1, 8),
					"%s: %s has %d rows after %d",
					tag,
					c.name,
					now.rows,
					was.rows
				)
				local row = profiles():getHistory(c.player)[1]
				S.expect(
					row and row.mode == mode,
					"%s: the last row of %s is %s",
					tag,
					c.name,
					tostring(row and row.mode)
				)
				S.expect(
					row and row.kills == kills,
					"%s: %s: %s in RECORDS, %d on the poster",
					tag,
					c.name,
					tostring(row and row.kills),
					kills
				)
				if mode ~= "EveryMan" then
					S.expect(
						now.kills - was.kills == kills,
						"%s: %s: %d in the record, %d on the poster",
						tag,
						c.name,
						now.kills - was.kills,
						kills
					)
				end
				S.expect(
					now.guns - was.guns <= kills,
					"%s: %s: %d by gun, %d in all",
					tag,
					c.name,
					now.guns - was.guns,
					kills
				)
				S.log(
					"%s, %s: %d kills, %d by gun, $%d",
					tag,
					c.name,
					kills,
					now.guns - was.guns,
					now.dollars - was.dollars
				)
			end
			S.expect(all > 0, "%s: nobody has killed anything", tag)
			return poster
		end
		-- (After a win the vote for the next map is held before the lobby is back.)
		local function menu(map: string?)
			local asked = 0
			S.till(function()
				if map and S.now() - asked > 1 then
					asked = S.now()
					for _, c in clients do
						c.fire("CastMapVote", map)
					end
				end
				return S.attr(GA.RoundState) == "Lobby"
			end, 90, "the lobby")
			S.wait(2)
		end

		-- ── a server with the file ──────────────────────────────────────────

		come()
		for index, c in clients do
			profiles():addDollars(c.player, 40000)
			for _, id in { guns[index], "DesertEagle" } do
				c.fire("PurchaseItem", id)
				S.wait(0.6)
				S.expect(profiles():owns(c.player, id), "%s has not bought the %s", c.name, id)
			end
			c.fire(
				"SetLoadout",
				{ index = 1, slots = { Primary = guns[index], Secondary = "DesertEagle", Melee = "Knife" } }
			)
			S.wait(0.5)
		end
		local ana, ben = clients[1], clients[2]
		play("Classic", "TeamWipe", "Clinton", function()
			for index, c in clients do
				S.expect(
					c.get("Loadout", "PrimaryId") == guns[index],
					"%s carries a %s",
					c.name,
					tostring(c.get("Loadout", "PrimaryId"))
				)
			end
			-- Ana puts the MAC-10 down, Ben takes it for the P90, and the P90 lies there.
			local inventory = S.service("InventoryService")
			local down = inventory:dropWeapon(ana.player, "Primary")
			ben.place(down:GetPivot().Position + vector.create(2, 1, 0))
			S.wait(0.4)
			ben.fire("BeginInteract", down)
			S.wait(0.8)
			S.expect(
				ben.get("Loadout", "PrimaryId") == "MAC10",
				"Ben has a %s",
				tostring(ben.get("Loadout", "PrimaryId"))
			)
			local left = nil
			for _, thing in S.world():GetDescendants() do
				if
					thing:GetAttribute(PICKUP.ItemId) == "P90"
					and thing:GetAttribute(PICKUP.Slot) == "Primary"
				then
					left = thing
				end
			end
			S.expect(left ~= nil, "the P90 is gone")
			if left then
				ana.place(left:GetPivot().Position + vector.create(2, 1, 0))
				S.wait(0.4)
				ana.fire("BeginInteract", left)
				S.wait(0.8)
				S.expect(
					ana.get("Loadout", "PrimaryId") == "P90",
					"Ana has a %s",
					tostring(ana.get("Loadout", "PrimaryId"))
				)
			end
			S.expect(not profiles():owns(ben.player, "MAC10"), "a gun off the floor is Ben's for good")
			-- At the workbench: Ben's own P90 is changed while Ana carries it.
			local bench = S.service("GunBench")
			local isAt = bench.isAt
			bench.isAt = function()
				return true
			end
			profiles():addGunXp(ben.player, "P90", 1e9)
			profiles():grantOnBench(ben.player, "Rust")
			profiles():grantOnBench(ben.player, "Compact")
			ben.fire("SmithFit", { weaponId = "P90", build = { paint = "Rust" } })
			ben.fire("SmithFit", { weaponId = "MAC10", build = { paint = "Rust" } })
			S.wait(3)
			S.expect(
				string.find(S.service("GunsmithService"):getBuild(ben.player, "P90"), "Rust", 1, true) ~= nil,
				"Ben's P90 is not painted"
			)
			S.expect(
				string.find(tostring(ben.get("Loadout", "PrimaryBuild")), "Rust", 1, true) == nil,
				"Ana's MAC-10 is painted by Ben"
			)
			S.expect(
				string.find(tostring(ana.get("Loadout", "PrimaryBuild")), "Rust", 1, true) == nil,
				"what Ana carries changes under her hands"
			)
			bench.isAt = isAt
		end)
		menu()
		play("EveryMan", "Victory", "Zombieville", function()
			for index, c in clients do
				S.log("%s has a %s", c.name, tostring(c.get("Loadout", "PrimaryId")))
			end
		end)
		menu("Backrooms")
		play("Classic", "Victory", "Backrooms", function()
			for index, c in clients do
				S.expect(
					c.get("Loadout", "PrimaryId") == guns[index],
					"in the next round %s carries a %s",
					c.name,
					tostring(c.get("Loadout", "PrimaryId"))
				)
			end
			S.expect(
				string.find(tostring(ben.get("Loadout", "PrimaryBuild")), "Rust", 1, true) ~= nil,
				"Ben's P90 comes without its paint"
			)
		end)
		-- Whoever closes the game is written, and comes back with it.
		local had, was = book(ben), profiles():getGunLevel(ben.player, "P90")
		S.leave(ben)
		S.wait(4)
		local record = stored(ben)
		S.expect(record.dollars == had.dollars and record.lifetime.kills == had.kills, "Ben was not written")
		S.expect(record.lock == nil or record.lock == false or type(record.lock) == "table", "a lock")
		clients[2] = S.join("Ben")
		ben = clients[2]
		S.till(function()
			return ben.loaded and profiles():isReady(ben.player)
		end, 60, "Ben is back")
		S.expect(
			profiles():getGunLevel(ben.player, "P90") == was and book(ben).kills == had.kills,
			"Ben has lost something"
		)
		menu()

		-- ── one without ─────────────────────────────────────────────────────

		local books = {}
		for _, c in clients do
			books[c.name] = book(c)
		end
		lib.on = false
		S.restart()
		S.wait(1)
		come()
		for _, c in clients do
			local now = book(c)
			for key, value in books[c.name] do
				S.expect(
					now[key] == value,
					"without the file %s has %d %s, not %d",
					c.name,
					now[key],
					key,
					value
				)
			end
		end
		play("Campaign", "TeamWipe", "Crossroads", function()
			for _, c in clients do
				S.expect(
					c.get("Loadout", "PrimaryId") == "UMP45",
					"without the file %s carries a %s",
					c.name,
					tostring(c.get("Loadout", "PrimaryId"))
				)
				S.expect(
					c.get("Loadout", "SecondaryId") == "M1911A1",
					"and a %s",
					tostring(c.get("Loadout", "SecondaryId"))
				)
			end
		end)
		menu()
		-- ── and with it again ───────────────────────────────────────────────

		for _, c in clients do
			books[c.name] = book(c)
		end
		lib.on = true
		S.restart()
		S.wait(1)
		come()
		for index, c in clients do
			local now = book(c)
			for key, value in books[c.name] do
				S.expect(
					now[key] == value,
					"back with the file %s has %d %s, not %d",
					c.name,
					now[key],
					key,
					value
				)
			end
			S.expect(
				profiles():activeLoadout(c.player).Primary == guns[index],
				"%s has a %s",
				c.name,
				profiles():activeLoadout(c.player).Primary
			)
		end
		-- VERSUS is one row for its two halves, with the kills of both.
		local round, versus = S.service("RoundService"), S.service("VersusService")
		S.round({ mode = "Versus", map = "Clinton", clients = clients })
		local kills, posters = {}, 0
		ana = clients[1]
		ana.on("RoundEnded", function(payload)
			posters += 1
			for _, c in clients do
				kills[c.name] = (kills[c.name] or 0) + (payload.scores[c.name].kills or 0)
			end
		end)
		local before = {}
		for _, c in clients do
			before[c.name] = book(c)
		end
		for half = 1, 2 do
			S.till(function()
				return round:isRunning() and versus:getHalf() == half
			end, 120, "half " .. half)
			S.ready(clients)
			S.till(function()
				return S.attr(GA.WavePhase) == "Active"
			end, 200, "the first wave of half " .. half)
			local team = S.use("bots").team(clients, { skill = 0.9 })
			S.wait(S.opt("seconds", 40))
			S.use("bots").stop(team)
			if S.attr(GA.RoundState) == "InProgress" and versus:getHalf() == half then
				round:endRound("TeamWipe")
			end
			S.till(function()
				return posters == half
			end, 20, "the poster of half " .. half)
			S.wait(4)
		end
		for _, c in clients do
			local now, was_ = book(c), before[c.name]
			local row = profiles():getHistory(c.player)[1]
			S.log("VERSUS, %s: %d kills, %s in RECORDS", c.name, kills[c.name], tostring(row and row.kills))
			S.expect(
				now.rows == was_.rows + 1,
				"VERSUS: %s has %d rows after %d",
				c.name,
				now.rows,
				was_.rows
			)
			S.expect(
				row.mode == "Versus" and row.kills == kills[c.name],
				"VERSUS: %s has %s in RECORDS, %d on the posters",
				c.name,
				tostring(row.kills),
				kills[c.name]
			)
			S.expect(
				now.kills - was_.kills == kills[c.name],
				"VERSUS: %d in the record of %s",
				now.kills - was_.kills,
				c.name
			)
			-- PLAY AGAIN, by two of them while it is up.
			if c == clients[1] or c == clients[2] then
				c.fire("RequestMode", "Classic")
			end
		end
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress" and clients[1].root() and clients[2].root()
		end, 150, "a round for the two who play again")
		S.expect(
			clients[3].get("Player", "LeftMatch") == true and clients[3].root() == nil,
			"Cat asked for nothing and is in the round"
		)
	end,
}
