--[[
	company_table — every state a survivor can be in, against every way out of a round: closing the game, REMOVE, BAN, a
	BAN that Roblox takes ten seconds for, and LEAVE MATCH. Each on a server of its own, with six people. What the others
	are left with is looked at three times: a second after, six seconds after, and once the round is lost and the next one
	runs. REMOVE and BAN have to be what closing the game is; LEAVE MATCH has to leave nobody held, helped or without a
	body, and the next round has to come after all of them.

	It takes a quarter of an hour, so without `only=` it does a handful of them.

	    only=whole                                 all of them
	    only=hunter ways=leaves,removed            a part of it; the first way is what the others are held against
	    ways=leavematch,twice,putout,matchgone     LEAVE MATCH pressed twice, done by the server (Round/LeaveMatch.putOut),
	                                               and by somebody who closes the game in the same moment
]]

return {
	seconds = 60000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local V, vec = vector.create, vector.magnitude
		local WAYS = string.split(S.opt("ways", "leaves,removed,slowban,leavematch"), ",")
		local tags = S.G.services.CollectionService
		local spawn = S.G.core.S.task.spawn

		local open = V(-200, 0.2, 0) -- the street of Clinton
		local W -- what one cell has: owner, ana, ben, cat, dan, eve, all, others, and the services

		local function classic(options)
			return { mode = "Classic", map = "Clinton", options = options }
		end

		-- ── small helpers ───────────────────────────────────────────────────
		local function calm()
			W.director:setActive(false)
			W.infected:despawnAll()
		end
		local function beside(c, other, dx, dz)
			local at = other.root().Position
			c.place(at + V(dx or 2.5, -2.5, dz or 0))
			S.wait(0.2)
		end
		local function away()
			-- Everybody on the street, a little apart.
			for i, c in W.all do
				if c.root() then
					c.place(open + V(0, 0, i * 7))
				end
			end
			S.wait(0.5)
		end
		local function held(kind)
			return function()
				away()
				-- The others far off, or it goes for one of them.
				for i, c in W.others do
					c.place(open + V(i * 4, 0, 85))
				end
				W.ana.place(open)
				S.wait(0.5)
				local by = W.infected:spawn(kind, open + V(0, 0, -26))
				local from, steps = S.now(), 0
				S.till(function()
					-- Those that leap need room for it.
					if S.now() > from + 7 * (steps + 1) then
						steps += 1
						W.ana.place(open + V(0, 0, if steps % 2 == 1 then -24 else 24))
					end
					return W.ana.state() == "Pinned"
				end, 60, kind .. " has Ana")
				S.wait(0.4)
				W.by = by
			end
		end
		local function free()
			-- Whoever had her must hold nobody and must go for somebody else.
			local by = W.by
			if not by or not by.Parent then
				return "gone"
			end
			local who = W.survivors:heldBy(by)
			W.infected:despawnAll() -- (or it has the next one, now here and now there)
			return if who and who.Parent == nil then "holds somebody who is gone" else "lets go"
		end

		local STATES = {
			{ "healthy", classic(), away },
			{
				"dead",
				classic(),
				function()
					away()
					W.survivors:kill(W.ana.player, nil)
					S.wait(1)
				end,
			},
			{
				"down",
				classic(),
				function()
					away()
					W.survivors:incapacitate(W.ana.player, nil)
					S.wait(1)
				end,
			},
			{
				"helped",
				classic(),
				function()
					away()
					W.survivors:incapacitate(W.ana.player, nil)
					S.wait(1)
					beside(W.ben, W.ana)
					W.ben.press(W.ana.body())
					S.wait(1.5)
					S.expect(W.ana.get("Player", "HelpedBy") == W.ben.userId, "Ben helps Ana")
				end,
				function()
					return string.format(
						"Ben: bar %s, slot %s, seconds %s",
						tostring(W.ben.get("Player", "ReviveProgress")),
						tostring(W.ben.get("Player", "HelpEndsAt")),
						tostring(W.ben.humanoid().WalkSpeed)
					)
				end,
			},
			{
				"helping",
				classic(),
				function()
					away()
					W.survivors:incapacitate(W.ben.player, nil)
					S.wait(1)
					beside(W.ana, W.ben)
					W.ana.press(W.ben.body())
					S.wait(1.5)
					S.expect(W.ben.get("Player", "HelpedBy") == W.ana.userId, "Ana helps Ben")
				end,
				function()
					-- Somebody else gets him up.
					local said = string.format(
						"by %s, bar %s, %s",
						tostring(W.ben.get("Player", "HelpedBy")),
						tostring(W.ben.get("Player", "ReviveProgress") or 0),
						W.ben.state()
					)
					beside(W.cat, W.ben)
					W.cat.press(W.ben.body())
					S.wait(8)
					return said .. ", then " .. W.ben.state()
				end,
			},
			{
				"hanging",
				classic(),
				function()
					away()
					local at = W.ana.root().CFrame
					W.survivors:ledgeHang(W.ana.player, at, at.Position)
					S.wait(1)
				end,
			},
			{
				"pulled_up",
				classic(),
				function()
					away()
					local at = W.ana.root().CFrame
					W.survivors:ledgeHang(W.ana.player, at, at.Position)
					S.wait(1)
					beside(W.ben, W.ana)
					W.ben.press(W.ana.body())
					S.wait(0.8)
				end,
			},
			{ "hunter", classic(), held("Hunter"), free },
			{ "jockey", classic(), held("Jockey"), free },
			{ "charger", classic(), held("Charger"), free },
			{ "tongue", classic(), held("Tongue"), free },
			{
				"healing",
				classic(),
				function()
					away()
					W.survivors:damage(W.ana.player, 50, { damageType = "Test" })
					W.inventory:giveItem(W.ana.player, "Health", "Medkit")
					S.wait(0.3)
					W.ana.use("Health")
					S.wait(1.5)
					S.expect(W.ana.get("Player", "Healing") == "Self", "Ana heals herself")
				end,
			},
			{
				"heals_ben",
				classic(),
				function()
					away()
					W.survivors:damage(W.ben.player, 50, { damageType = "Test" })
					W.inventory:giveItem(W.ana.player, "Health", "Medkit")
					S.wait(0.3)
					beside(W.ana, W.ben)
					W.ana.fire("SwitchSlot", "Health")
					S.wait(0.2)
					W.ana.press(W.ben.body())
					S.wait(1)
					S.expect(
						W.ben.get("Player", "Healing") ~= "",
						"Ana heals Ben: %s",
						tostring(W.ben.get("Player", "Healing"))
					)
				end,
				function()
					return string.format(
						"Healing %q by %s",
						tostring(W.ben.get("Player", "Healing")),
						tostring(W.ben.get("Player", "HelpedBy"))
					)
				end,
			},
			{
				"healed_by_ben",
				classic(),
				function()
					away()
					W.survivors:damage(W.ana.player, 50, { damageType = "Test" })
					W.inventory:giveItem(W.ben.player, "Health", "Medkit")
					S.wait(0.3)
					beside(W.ben, W.ana)
					W.ben.fire("SwitchSlot", "Health")
					S.wait(0.2)
					W.ben.press(W.ana.body())
					S.wait(1)
				end,
				function()
					return "Ben still has " .. tostring(W.ben.get("Loadout", "HealthItemId"))
				end,
			},
			{
				"defibbing",
				classic(),
				function()
					away()
					W.survivors:kill(W.ben.player, nil)
					S.wait(1)
					W.inventory:giveItem(W.ana.player, "Health", "Defibrillator")
					S.wait(0.3)
					W.ana.use("Health")
					S.wait(0.6)
				end,
				function()
					return W.ben.state()
				end,
			},
			{
				"in_turret",
				classic(),
				function()
					away()
					W.profiles:grantAbility(W.ana.player, "Turret")
					W.profiles:setAbilitySlot(W.ana.player, 1, "Turret")
					S.wait(0.5)
					local at = W.ana.root().Position
					local done
					W.ana.on("AbilityResult", function(said)
						done = said.ok
					end)
					for turn = 1, 12 do
						W.ana.fire(
							"RequestAbility",
							{ slot = 1, target = at + V(8 * math.cos(turn), -3, 8 * math.sin(turn)) }
						)
						S.wait(0.5)
						if done then
							break
						end
					end
					S.expect(done, "a turret")
					local seat = S.world():FindFirstChild("FL_TurretSeat", true)
					if S.expect(seat ~= nil, "it has a seat") then
						W.ana.root().CFrame = seat.CFrame + S.G.core.T.Vector3.new(0, 2.5, 0)
						S.wait(1.5)
						if not W.ana.get("Player", "ManningTurret") then
							seat:Sit(W.ana.humanoid())
							S.wait(1)
						end
						S.expect(W.ana.get("Player", "ManningTurret"), "Ana sits in it")
					end
				end,
				function()
					local n, manned = 0, 0
					for _, item in S.world():GetDescendants() do
						if item:GetAttribute("FL_TurretHealth") then
							n += 1
							manned += if item:GetAttribute("FL_TurretManned") then 1 else 0
						end
					end
					return string.format("%d turrets, %d manned", n, manned)
				end,
			},
			{
				"others_turret",
				classic(),
				function()
					away()
					W.profiles:grantAbility(W.ben.player, "Turret")
					W.profiles:setAbilitySlot(W.ben.player, 1, "Turret")
					S.wait(0.5)
					local at = W.ben.root().Position
					local done
					W.ben.on("AbilityResult", function(said)
						done = said.ok
					end)
					for turn = 1, 12 do
						W.ben.fire(
							"RequestAbility",
							{ slot = 1, target = at + V(8 * math.cos(turn), -3, 8 * math.sin(turn)) }
						)
						S.wait(0.5)
						if done then
							break
						end
					end
					local seat = S.world():FindFirstChild("FL_TurretSeat", true)
					if S.expect(seat ~= nil, "it has a seat") then
						W.ana.root().CFrame = seat.CFrame + S.G.core.T.Vector3.new(0, 2.5, 0)
						S.wait(1.5)
						if not W.ana.get("Player", "ManningTurret") then
							seat:Sit(W.ana.humanoid())
							S.wait(1)
						end
					end
				end,
				function()
					local seat = S.world():FindFirstChild("FL_TurretSeat", true)
					if not seat then
						return "no turret"
					end
					W.ben.root().CFrame = seat.CFrame + S.G.core.T.Vector3.new(0, 2.5, 0)
					S.wait(1.5)
					return "Ben can sit in it: " .. tostring(W.ben.get("Player", "ManningTurret"))
				end,
			},
			{
				"wally",
				classic(),
				function()
					away()
					local real = tags:GetTagged("FL_Wally")[1]
					if S.expect(real ~= nil, "there is a Wally") then
						W.ana.place(real:GetPivot().Position + V(2, 0, 0))
						S.wait(0.3)
						W.ana.press(real)
						S.wait(0.5)
					end
				end,
				function()
					local list = tags:GetTagged("FL_Wally")
					local real = list[1]
					return string.format(
						"%d Wally, on the ground: %s",
						#list,
						tostring(
							real ~= nil and real:IsDescendantOf(S.world()) and real:GetPivot().Position.Y < 8
						)
					)
				end,
			},
			{
				"bench",
				classic(),
				function()
					away()
					local bench = tags:GetTagged("FL_GunBench")[1]
					if bench then
						W.ana.place(bench:GetPivot().Position + V(3, -1, 0))
						S.wait(0.3)
						W.ana.press(bench)
						S.wait(1)
					end
				end,
			},
			{
				"walrus",
				classic(),
				function()
					away()
					W.profiles:grantAbility(W.ana.player, "BecomeWalrus")
					W.profiles:setAbilitySlot(W.ana.player, 1, "BecomeWalrus")
					S.wait(0.5)
					W.ana.fire("RequestAbility", { slot = 1, target = W.ana.root().Position })
					S.wait(1)
				end,
			},
			{
				"pipe_bomb",
				classic(),
				function()
					away()
					W.inventory:giveItem(W.ana.player, "Throwable", "PipeBomb")
					for i = 1, 4 do
						W.infected:spawn("Common", open + V(30, 1, i * 4))
					end
					S.wait(0.3)
					W.ana.use("Throwable", open + V(25, 0, 0))
					S.wait(0.8)
				end,
				function()
					return string.format(
						"%d Commons, %d of theirs live",
						W.infected:getCount("Common"),
						S.errors()
					)
				end,
			},
			{
				"molotov",
				classic(),
				function()
					away()
					W.inventory:giveItem(W.ana.player, "Throwable", "Molotov")
					for i = 1, 4 do
						W.infected:spawn("Common", open + V(24, 1, i * 3))
					end
					S.wait(0.3)
					W.ana.use("Throwable", open + V(24, 0, 6))
					S.wait(1.8)
				end,
			},
			{
				"last_up",
				classic(),
				function()
					away()
					for _, c in W.others do
						W.survivors:kill(c.player, nil)
					end
					S.wait(0.5)
				end,
				function()
					S.till(function()
						return S.attr(GA.RoundState) ~= "InProgress"
					end, 60, "the round is lost")
					return tostring(S.attr(GA.RoundState))
				end,
			},
			{
				"gate",
				{ mode = "Classic", map = "Clinton", at = "gate" },
				function()
					W.ben.fire("SetReady", true)
					W.cat.fire("SetReady", true)
					S.wait(1)
				end,
				function()
					local said = string.format(
						"%s of %s ready",
						tostring(S.attr(GA.ReadyCount)),
						tostring(S.attr(GA.ReadyNeeded))
					)
					for _, c in W.others do
						c.fire("SetReady", true)
					end
					S.wait(3)
					return said .. ", gate " .. tostring(S.attr(GA.ReadyHold))
				end,
			},
			{
				"gate_last_one",
				{ mode = "Classic", map = "Clinton", at = "gate" },
				function()
					for _, c in W.others do
						c.fire("SetReady", true)
					end
					S.wait(1)
				end,
				function()
					S.wait(2)
					return "gate " .. tostring(S.attr(GA.ReadyHold))
				end,
			},
			{
				"gold",
				classic(),
				function()
					away()
					local did, line = S.service("FindService"):test("Gold", "here")
					S.expect(did == "done", "the golden gun: %s", line)
					W.gold = function()
						for _, pickup in tags:GetTagged("FL_Pickup") do
							local build = pickup:GetAttribute("FL_Build")
							if
								pickup:IsDescendantOf(S.world())
								and type(build) == "string"
								and string.find(build, "Paint=Gold", 1, true)
							then
								return pickup
							end
						end
						return nil
					end
					local gun = W.gold()
					W.ana.place(gun:GetPivot().Position + V(2, 0, 0))
					S.wait(0.3)
					W.ana.press(gun)
					S.wait(0.6)
					S.expect(W.gold() == nil, "Ana has it")
				end,
				function()
					local gun = W.gold()
					if not gun then
						return "the golden gun is gone"
					end
					W.ben.place(gun:GetPivot().Position + V(2, 0, 0))
					S.wait(0.3)
					W.ben.press(gun)
					S.wait(0.6)
					local has = string.find(
						tostring(W.ben.get("Loadout", "PrimaryBuild")),
						"Paint=Gold",
						1,
						true
					) or string.find(
						tostring(W.ben.get("Loadout", "SecondaryBuild")),
						"Paint=Gold",
						1,
						true
					)
					return "it lies there, and Ben can take it: " .. tostring(has ~= nil)
				end,
			},
			{ "clues", { mode = "Classic", map = "Clinton" }, "room" },
			{ "generators", { mode = "Classic", map = "Zombieville" }, "room" },
			{ "beacons", { mode = "Classic", map = "Crossroads" }, "room" },
			{ "boxes", { mode = "Classic", map = "Backrooms" }, "room" },
			{ "first_second", { mode = "Classic", map = "Clinton", at = "first" }, function() end },
			{
				"last_second",
				classic(),
				function()
					away()
					spawn(function()
						S.wait(0.05)
						W.round:endRound("Victory")
					end)
				end,
			},
			{
				"poster",
				classic(),
				function()
					away()
					W.round:endRound("Victory")
					S.wait(2)
				end,
			},
			{
				"escape_film",
				{ mode = "Campaign", map = "Clinton" },
				function()
					W.round:endRound("Victory")
					S.wait(0.5)
				end,
			},
			{
				"film",
				{ mode = "Campaign", map = "Clinton", at = "film" },
				function()
					S.wait(3)
				end,
				function()
					S.till(function()
						return S.attr(GA.RoundState) == "InProgress" or S.attr(GA.WavePhase) == "Active"
					end, 200, "the Campaign goes on")
					return "it goes on"
				end,
			},
			{ "fuse", { mode = "Campaign", map = "Clinton", puzzle = "Fuse" }, "carry" },
			{ "fuel", { mode = "Campaign", map = "Clinton", puzzle = "Fuel" }, "carry" },
			-- (`loud`: the horde stays, and who it has got is not the same twice.)
			{ "key", { mode = "Campaign", map = "Clinton", puzzle = "Key", loud = true }, "carry" },
			{ "pouring", { mode = "Campaign", map = "Clinton", puzzle = "Fuel" }, "pour" },
			{ "panel", { mode = "Campaign", map = "Clinton", puzzle = "Fuse" }, "panel" },
			{ "ring", { mode = "Campaign", map = "Clinton" }, "ring" },
			{
				"rival",
				{ mode = "EveryMan", map = "Clinton", loud = true },
				function()
					S.wait(10)
				end,
				function()
					return tostring(S.attr(GA.RivalsLeft)) .. " are left"
				end,
			},
			{ "versus_ghost", { mode = "Versus", map = "Clinton" }, "ghost" },
			{ "versus_special", { mode = "Versus", map = "Clinton" }, "special" },
			{ "versus_holds", { mode = "Versus", map = "Clinton" }, "holds" },
			{ "versus_survivor", { mode = "Versus", map = "Clinton" }, "survivor" },
		}

		-- ── the towers and VERSUS, which need more ──────────────────────────
		local function towerWork(kind)
			return function()
				W.index = S.till(function()
					local target = S.attr("FL_CampaignTarget")
					return target and target > 0 and target
				end, 180, "a tower is the next one")
				W.tower = S.puzzles.towers()[W.index]
				S.till(function()
					return W.tower:GetAttribute("FL_TowerState") ~= "Locked"
				end, 180, "it can be worked on")
				if kind == "ring" then
					S.expect(S.puzzles.solveTower(W.ben, W.index, 300), "the puzzle is done")
					local at = W.tower:GetPivot().Position
					for i, c in W.all do
						c.place(at + V(5 * math.cos(i), 0, 5 * math.sin(i)))
					end
					S.wait(3)
					return
				end
				-- Ana does it by herself until she has what is wanted.
				local function has()
					return (W.ana.get("Player", "CarryingWhat") or "") ~= ""
				end
				local at = W.tower:GetPivot().Position
				local going = true
				spawn(function()
					S.puzzles.solveTower(W.ana, W.index, if kind == "carry" then 400 else 240)
					going = false
				end)
				if kind == "carry" then
					S.till(has, 400, "Ana carries it")
					W.carried = W.ana.get("Player", "CarryingWhat")
				elseif kind == "pour" then
					S.till(function()
						return has()
								and W.ana.count.x == nil
								and (W.ana.get("Player", "ReviveProgress") or 0) > 0
							or not going
					end, 200, "Ana pours")
				else
					S.till(function()
						return W.ana.get("Player", "ConnectingFuse") == true or not going
					end, 200, "Ana is at the fuse box")
				end
				local _ = at
			end
		end
		local function towerAfter()
			-- Somebody else does what is left of it.
			local ok = S.puzzles.solveTower(W.ben, W.index, 300)
			return if ok then "Ben finishes the puzzle" else "Ben CANNOT finish the puzzle"
		end
		local function side(name)
			local list = {}
			for _, c in W.all do
				if c.get("Player", "VersusRole") == name then
					table.insert(list, c)
				end
			end
			return list
		end
		local function versusWork(kind)
			return function()
				local infectedSide, survivorSide = side("Infected"), side("Survivor")
				S.expect(#infectedSide >= 1 and #survivorSide >= 1, "there are two sides")
				local function notOwner(list)
					for _, c in list do
						if c ~= W.owner then
							return c
						end
					end
					return nil
				end
				W.ana = notOwner(if kind == "survivor" then survivorSide else infectedSide)
				W.others = {}
				for _, c in W.all do
					if c ~= W.ana then
						table.insert(W.others, c)
					end
				end
				if kind == "special" or kind == "holds" then
					S.till(function()
						local kinds = W.versus:getAvailableKinds(W.ana.player)
						W.ana.fire(
							"RequestInfectedSpawn",
							if table.find(kinds, "Hunter") then "Hunter" else kinds[1] or ""
						)
						S.wait(0.3)
						return W.versus:getControlledModel(W.ana.player)
					end, 90, "a special of one's own")
					S.wait(1)
				end
				if kind == "holds" then
					local model = W.versus:getControlledModel(W.ana.player)
					local prey = survivorSide[1]
					W.prey = prey
					W.survivors:setPinned(prey.player, model, model:GetAttribute("FL_Kind"))
					S.wait(0.5)
					S.expect(prey.state() == "Pinned", "%s is held", prey.name)
				end
			end
		end
		local function versusAfter()
			local said = {}
			for _, c in W.others do
				table.insert(said, string.format("%s %s", c.name, tostring(c.get("Player", "VersusRole"))))
			end
			if W.prey then
				table.insert(said, "the prey is " .. W.prey.state())
			end
			return table.concat(said, ", ")
		end
		--[[ The loot room's objective: Ana has done the first of it, is at the second, with its panel open where there is one,
		     and goes. Ben does the rest. ]]
		local function roomWork()
			spawn(function()
				local ana = W.ana
				while not ana.gone and not W.stop do
					S.puzzles.openLootRoom(ana, 3)
				end
			end)
			S.till(function()
				return (S.attr("FL_ClueStepOrder") or 0) >= 2 or (S.attr("FL_CluesFound") or 0) >= 1
			end, 240, "the first of it is done")
			W.ana.last.GeneratorPanel = nil
			S.till(function()
				return S.attr("FL_ClueStep") ~= "Machine" or W.ana.last.GeneratorPanel ~= nil
			end, 120, "she is at the second")
			W.stop = true
		end
		local function roomAfter()
			local ok = S.puzzles.openLootRoom(W.ben, 400)
			return if ok then "Ben opens the room" else "Ben CANNOT open the room"
		end
		for _, row in STATES do
			if row[3] == "room" then
				row[3], row[4] = roomWork, roomAfter
			end
			if row[3] == "carry" or row[3] == "pour" or row[3] == "panel" or row[3] == "ring" then
				row[3], row[4] = towerWork(row[3]), if row[3] == "ring" then row[4] else towerAfter
			elseif type(row[3]) == "string" then
				row[3], row[4] = versusWork(row[3]), versusAfter
			end
		end

		-- ── one cell ────────────────────────────────────────────────────────
		local function look(tag: string, seen)
			-- The state of everybody who is left, and what still speaks of whoever has gone.
			for _, c in W.others do
				local key = tag .. " " .. c.name
				seen[key] = string.format(
					"%s%s by=%s bar=%s pin=%s heal=%s anch=%s",
					c.state(),
					if c.body() then "" else " no body",
					tostring(c.get("Player", "HelpedBy") or 0),
					tostring((c.get("Player", "ReviveProgress") or 0) > 0),
					tostring(c.get("Player", "PinnedBy") or ""),
					tostring(c.get("Player", "Healing") or ""),
					tostring(c.root() ~= nil and c.root().Anchored)
				)
				if W.way ~= "leavematch" then
					S.expect(
						c.get("Player", "HelpedBy") ~= W.ana.userId,
						"%s: %s is helped by somebody who has gone",
						W.name,
						c.name
					)
				end
				local by = c.state() == "Pinned" and W.survivors:getPinnedBy(c.player)
				S.expect(
					c.state() ~= "Pinned" or (by and by.Parent),
					"%s: %s is held by nobody",
					W.name,
					c.name
				)
			end
			seen[tag .. " round"] = tostring(S.attr(GA.RoundState))
			seen[tag .. " phase"] = tostring(S.attr(GA.WavePhase))
			seen[tag .. " roster"] = tostring(W.survivors:getRosterCount())
			seen[tag .. " recover"] = tostring(W.survivors:canTeamRecover())
			if W.way ~= "leavematch" then
				-- Nothing in the world has her name or her number.
				for _, item in S.world():GetDescendants() do
					if item.Name == W.ana.name then
						seen[tag .. " left behind"] = item:GetFullName()
					end
					for name, value in item:GetAttributes() do
						-- (Whom an infected goes for is thought over again a few times a second.)
						local hers = value == W.ana.userId or value == tostring(W.ana.userId)
						if hers and (name ~= "FL_Target" or tag ~= "1 s") then
							seen[tag .. " still says " .. name] = item.Name
						end
					end
				end
			end
		end

		local function cell(row, way)
			local how = row[2]
			local seen = {}
			local stays = way == "leavematch" or way == "twice" or way == "putout"
			W = { way = if stays then "leavematch" else way, name = row[1] .. "/" .. way }
			S.E.banDelay = if way == "slowban" then 10 else 0.3
			local B = S.use("bouncer_lib")
			W.owner = B.owner()
			W.ana, W.ben, W.cat = S.join("Ana"), S.join("Ben"), S.join("Cat")
			W.dan, W.eve = S.join("Dan"), S.join("Eve")
			W.all = { W.owner, W.ana, W.ben, W.cat, W.dan, W.eve }
			W.others = { W.owner, W.ben, W.cat, W.dan, W.eve }
			W.survivors, W.infected = S.service("SurvivorService"), S.service("InfectedService")
			W.director, W.round = S.service("DirectorService"), S.service("RoundService")
			W.inventory, W.profiles = S.service("InventoryService"), S.service("ProfileService")
			W.versus, W.campaign = S.service("VersusService"), S.service("CampaignService")
			if how.puzzle then
				S.module("Round/Campaign/TowerPuzzles").setTest(how.puzzle, 1)
			end
			if how.at == "film" then
				for _, c in W.all do
					c.keepFilm = true
				end
			end
			S.puzzles.watchDeals()
			S.round({ clients = W.all, mode = how.mode, map = how.map })
			local keep = true
			if how.at == "first" then
				S.ready(W.all, 1)
				S.till(function()
					for _, c in W.all do
						c.fire("SetReady", true)
					end
					return S.attr(GA.WavePhase) == "Active"
				end, 120, "the first wave")
			elseif not how.at then
				S.ready(W.all, 120)
				S.till(function()
					return S.attr(GA.WavePhase) == "Active"
				end, 120, "the first wave")
				S.wait(1)
				if how.loud then
					for _, c in W.all do
						c.fight({ fetch = false })
					end
					spawn(function()
						while keep do
							for _, c in W.all do
								if c.state() == "Incapacitated" then
									W.survivors:revive(c.player, nil)
								elseif c.standing() then
									W.survivors:heal(c.player, 40, false, nil)
								end
							end
							S.wait(0.4)
						end
					end)
				else
					calm()
					spawn(function()
						while keep do
							W.director:setActive(false)
							S.wait(0.5)
						end
					end)
				end
			end
			row[3]()
			local before = S.errors()
			seen["state before"] = W.ana.state()
			local from = S.now()
			local B2 = B
			if way == "leaves" then
				S.leave(W.ana)
			elseif way == "leavematch" then
				W.ana.fire("LeaveMatch")
			elseif way == "twice" then
				W.ana.fire("LeaveMatch")
				W.ana.fire("LeaveMatch")
			elseif way == "putout" then
				S.module("Round/LeaveMatch").putOut(W.ana.player)
			elseif way == "matchgone" then
				-- LEAVE MATCH, and the game closed in the frame the server hears of it.
				W.ana.fire("LeaveMatch")
				S.wait(0.05)
				S.leave(W.ana)
			elseif way == "removed" then
				local done = B2.act(W.owner, { what = "Remove", id = W.ana.userId }, "Done")
				S.expect(done and done.ok, "%s: REMOVE did not work", W.name)
			else
				local done = B2.act(
					W.owner,
					{ what = "Ban", id = W.ana.userId, span = "Day" },
					"Done",
					if way == "slowban" then 14 else 8
				)
				S.expect(done and done.ok, "%s: BAN did not work", W.name)
			end
			S.till(function()
				return W.ana.gone or stays
			end, 6, W.name .. ": out")
			S.wait(math.max(1, (if way == "slowban" then 0 else 1)))
			look("1 s", seen)
			if row[4] then
				seen["after"] = row[4]()
			end
			S.wait(5)
			look("6 s", seen)
			S.expect(S.errors() == before, "%s: %d errors", W.name, S.errors() - before)
			-- And the round can be lost, and the next one comes.
			keep = false
			local start = S.now()
			while S.attr(GA.RoundState) ~= "Lobby" and S.now() - start < 150 do
				if S.attr(GA.RoundState) == "InProgress" then
					if how.mode == "Versus" or how.mode == "EveryMan" then
						W.round:endRound("TeamWipe")
					else
						for _, c in W.others do
							if not c.gone and c.state() ~= "Spectating" and c.state() ~= "Dead" then
								W.survivors:kill(c.player, nil)
							end
						end
					end
				end
				S.wait(1)
			end
			S.expect(
				S.attr(GA.RoundState) == "Lobby",
				"%s: no lobby after 150 s, it is %s",
				W.name,
				tostring(S.attr(GA.RoundState))
			)
			S.wait(3)
			for _, c in W.others do
				c.fire("RequestMode", "Classic")
			end
			local got = S.till(function()
				if S.attr(GA.RoundState) ~= "Starting" and S.attr(GA.RoundState) ~= "InProgress" then
					return false
				end
				for _, c in W.others do
					if not c.root() then
						return false
					end
				end
				return true
			end, 120, W.name .. ": the next round, with a body for everybody")
			seen["next round"] = tostring(got ~= nil)
			seen.took = nil
			local _ = from
			return seen
		end

		local first = true
		local only = S.opt("only", "helping,charger,gold,in_turret,gate,fuse,versus_holds")
		for _, row in STATES do
			if only ~= "whole" and not table.find(string.split(only, ","), row[1]) then
				continue
			end
			local book = {}
			for _, way in WAYS do
				if not first then
					S.restart()
				end
				first = false
				S.E.bans = S.E.bans
				for id in S.E.bans do
					S.E.bans[id] = nil
				end
				book[way] = cell(row, way)
			end
			-- The first of the ways is what the others are held against.
			local base = WAYS[1]
			local plain = book[base]
			S.log("== %-16s %s; after: %s", row[1], tostring(plain["state before"]), tostring(plain.after))
			for way, seen in book do
				if way == base then
					continue
				end
				local keys = {}
				for key in plain do
					keys[key] = true
				end
				for key in seen do
					keys[key] = true
				end
				for key in keys do
					if plain[key] ~= seen[key] then
						local text = string.format(
							"%s/%s %s: %s, and %s after %s",
							row[1],
							way,
							key,
							tostring(seen[key]),
							tostring(plain[key]),
							base
						)
						local dice = row[2].loud and key ~= "after" and key ~= "next round"
						if dice or way == "leavematch" or way == "slowban" or way == "matchgone" then
							S.log("   (%s)", text)
						else
							S.expect(false, "%s", text)
						end
					end
				end
			end
		end
	end,
}
