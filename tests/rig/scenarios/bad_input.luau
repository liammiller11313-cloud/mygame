--[[
	bad_input — a client that does not play by the rules: every remote the server listens to, with everything a remote
	can carry that the game never sends. In the menu, in the middle of a round, and lying on the floor. The server must
	not throw, nobody gains anything (Dollars, Scrip, XP, guns, health, a badge), the round goes on, and somebody who
	plays honestly afterwards still can.

	`remote=` sends to one of them only.
]]

return {
	seconds = 3000,
	run = function(S)
		local checks = S.use("checks")
		local create = vector.create

		-- ── what is sent ────────────────────────────────────────────────────

		local long = string.rep("A", 20000)
		local many = {}
		for i = 1, 10000 do
			many[i] = i
		end
		local some = table.move(many, 1, 200, 1, {})
		local wide = {}
		for i = 1, 10000 do
			wide["key" .. i] = i
		end
		local deep: any = {}
		for _ = 1, 60 do
			deep = { next = deep }
		end
		local nan, inf = 0 / 0, math.huge
		-- The names the handlers read out of a table, all at once, so that a bad value gets past the first question.
		local FIELDS = {
			"id",
			"weaponId",
			"build",
			"parts",
			"paint",
			"charm",
			"text",
			"name",
			"index",
			"slots",
			"kind",
			"to",
			"origin",
			"direction",
			"clientTime",
			"hits",
			"pellets",
			"seed",
			"position",
			"target",
			"act",
			"value",
			"values",
			"answer",
			"code",
			"slot",
			"itemId",
			"mapId",
			"mode",
			"userId",
			"jobId",
			"key",
			"cursor",
			"lunge",
			"side",
			"tower",
			"step",
			"order",
			"board",
			"settings",
			"aim",
			"look",
			"pitch",
			"yaw",
			"fire",
			"message",
		}
		local function full(value: any): any
			local out = {}
			for _, field in FIELDS do
				out[field] = value
			end
			return out
		end
		local function values(c: any): { { any } }
			local root = c.root()
			local list: { { any } } = {
				{ n = 0 },
				{ nan },
				{ inf },
				{ -inf },
				{ 0 },
				{ -1 },
				{ 1.5 },
				{ 2 ^ 53 },
				{ -2 ^ 53 },
				{ 1e308 },
				{ true },
				{ false },
				{ "" },
				{ long },
				{ "%s%n%d" },
				{ "\0\1\2" },
				{ "\255\254" },
				{ "nan" },
				{ "../../x" },
				{ "__index" },
				{ {} },
				{ many },
				{ wide },
				{ deep },
				{ create(nan, nan, nan) },
				{ create(inf, 0, -inf) },
				{ create(1e30, 1e30, 1e30) },
				{ c.player },
				{ S.world() },
				{ root },
				{ full(nan) },
				{ full(inf) },
				{ full(-1) },
				{ full("x") },
				{ full(long) },
				{ full({}) },
				{ full(some) },
				{ full(create(nan, nan, nan)) },
				{ full(true) },
				{ full(c.player) },
				{ full({ x = nan }) },
				{ nan, nan, nan, nan },
				{ "Classic", nan },
				{ "Classic", {} },
				{ 1, 2, 3, 4, 5, 6, 7, 8 },
				{ root, nan },
				{ root, {} },
				{ root, long },
				{ 1, nan },
				{ 1, long },
				{ 1, {} },
				{ {}, {} },
				{ "Primary", nan },
				{ "Zombieville", {} },
				{ "Zombieville", { reason = many, waited = nan, have = {} } },
			}
			return list
		end
		-- Tables that hold themselves do not go over the wire: Roblox refuses them in the client, before anything is sent.
		local ring: any = {}
		ring.ring = ring
		local crossed = pcall(function()
			S.join("Zoe", { quiet = true }).fire("RequestMode", ring)
		end)
		S.expect(not crossed, "a table that holds itself went over the wire")

		-- ── who listens ─────────────────────────────────────────────────────

		-- Those that do what they say, and nothing is wrong with doing it: the honest way out of a match, and the like.
		local LEAVES = { LeaveMatch = true, RequestMode = true, QuickMatch = true, FindAnotherServer = true }
		local listeners = {}
		for _, name in S.G.listeners() do
			if S.opt("remote", name) == name then
				table.insert(listeners, name)
			end
		end
		S.log("%d remotes have a listener on the server", #listeners)
		S.expect(S.opt("remote", nil) or #listeners > 55, "only %d remotes have a listener", #listeners)

		local bad, good = S.join("Bad"), S.join("Good")
		local profiles = S.service("ProfileService")
		for _, c in { bad, good } do
			S.till(function()
				return c.loaded and profiles:isReady(c.player)
			end, 30, c.name .. "'s profile is there")
		end
		local function worth(c: any): { [string]: any }
			local owned = 0
			for id in S.lib("Config/WeaponConfig").all() do
				if profiles:owns(c.player, id) then
					owned += 1
				end
			end
			for _ in profiles:getAbilities(c.player) do
				owned += 1
			end
			return {
				dollars = profiles:getDollars(c.player),
				scrip = profiles:getScrip(c.player),
				xp = profiles:getXp(c.player),
				owned = owned,
				badges = S.E.badges[c.userId] and 1 or 0,
			}
		end

		--[[
			All of it to every listener: one value to all of them, a second later the next one, because most listeners
			take only so many messages a second and would never look at the rest. The ways out come by themselves.
		]]
		local function storm(where: string)
			local before = { [bad] = worth(bad), [good] = worth(good) }
			local errors = S.errors()
			local sent = 0
			for i, args in values(bad) do
				for _, name in listeners do
					if not LEAVES[name] then
						bad.fire(name, table.unpack(args, 1, args.n or #args))
						sent += 1
					end
				end
				S.wait(1.1)
				if S.errors() > errors then
					S.expect(false, "%s: the server threw after bad value %d (the error is below)", where, i)
					errors = S.errors()
				end
				for _, c in { bad, good } do
					local now = worth(c)
					for what, value in now do
						S.expect(
							value == before[c][what] or (what ~= "owned" and value < before[c][what]),
							"%s: bad value %d gave %s %s: %s became %s",
							where,
							i,
							c.name,
							what,
							tostring(before[c][what]),
							tostring(value)
						)
					end
					before[c] = now
				end
			end
			S.wait(3)
			S.expect(not bad.gone, "%s: Bad was sent away", where)
			S.log("%s: %d bad messages", where, sent)
		end

		-- ── in the menu ─────────────────────────────────────────────────────

		-- What everybody is given once for the asking is asked for first, so that nothing is left to be given.
		for _, c in { bad, good } do
			c.fire("TourDone")
			c.fire("ClaimDailyLogin")
			c.fire("TakeGift", 1) -- while a season is on: its first lamp is lit for everybody
		end
		S.wait(3)
		storm("in the menu")
		S.expect(S.attr("FL_RoundState") ~= nil, "the server has no round state any more")

		-- The ways to another server and into a round: whoever is sent away by one comes back for the next.
		for _, args in values(bad) do
			local errors = S.errors()
			for name in LEAVES do
				if bad.gone then
					bad = S.join("Bad")
				end
				bad.fire(name, table.unpack(args, 1, args.n or #args))
				S.wait(0.6)
			end
			S.expect(S.errors() == errors, "one of the ways out threw (the error is below)")
		end
		S.wait(5)
		if bad.gone then
			bad = S.join("Bad")
		end
		bad.fire("LeaveMatch")
		S.till(function()
			return bad.loaded and profiles:isReady(bad.player) and S.attr("FL_RoundState") == "Lobby"
		end, 120, "Bad is in the menu again")

		-- ── in a round ──────────────────────────────────────────────────────

		local clients = S.round({ clients = { bad, good }, map = "Zombieville" })
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 60, "the first wave is on")
		local help = checks.help(clients)
		storm("in a round")
		S.expect(
			S.attr("FL_RoundState") == "InProgress",
			"the round is %s",
			tostring(S.attr("FL_RoundState"))
		)
		local root = bad.root()
		local at = root and root.Position
		S.expect(at and at == at and vector.magnitude(at) < 5000, "Bad stands at %s", tostring(at))
		S.expect(
			(bad.get("Player", "Health") or 0) <= 100,
			"Bad has %s health",
			tostring(bad.get("Player", "Health"))
		)
		help()

		-- ── on the floor ────────────────────────────────────────────────────

		if bad.state() ~= "Incapacitated" then
			S.service("SurvivorService"):incapacitate(bad.player, { kind = "Test" })
		end
		local stop = checks.help({ good })
		storm("on the floor")
		stop()

		-- ── and the honest one still plays ──────────────────────────────────

		S.service("SurvivorService"):spawnSurvivor(bad.player)
		S.wait(2)
		local kills = good.get("Player", "RoundKills") or 0
		good.fight({ home = good.root().Position, sway = 0.5, aim = "Head" })
		local again = checks.help({ good })
		S.till(function()
			return (good.get("Player", "RoundKills") or 0) > kills + 3
		end, 120, "Good can play on")
		again()
		for _, c in clients do
			c.fire("LeaveMatch")
		end
		checks.menu(clients, "left")
		S.leave(bad)
		S.wait(5)
		local saved = S.E.peek("FL_Profiles_v1", "player_" .. bad.userId)
		S.expect(saved ~= nil and saved.lock == nil, "Bad's profile was not saved and let go")
		S.expect(saved and saved.dollars == saved.dollars, "Bad's Dollars are not a number")
	end,
}
