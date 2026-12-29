--[[
	gates_flood — a client that sends as fast as it can: `per` messages in one second to every remote with a listener, one
	remote after the other, with arguments that make sense, in the menu and in a round of four. What a message costs the
	server, what comes back out of it to everybody else's screen, and that the round goes on. Then who is noticed for it
	(Security/GateService): the one who floods, and nobody who plays, whose line hangs, or who hammers one key.

	`table=1` prints every remote, `per=` how many messages (2000).
]]

return {
	seconds = 6000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local V = vector.create
		local per = S.opt("per", 2000)
		local ok, Watchbook = pcall(S.module, "Security/Watchbook")
		local ruled, Rules = pcall(S.module, "Security/GateRules")
		local function flood(c: any): number
			local page = ok and Watchbook.of(c.player)
			return page and page.Flood and page.Flood.count or 0
		end
		local function cpu(): number
			local fields =
				string.split(string.match(readfile("/proc/self/stat") :: string, "%) (.*)$") :: string, " ")
			return (tonumber(fields[12]) + tonumber(fields[13])) * 10
		end
		local eve, ana, ben, cat = S.join("Eve"), S.join("Ana"), S.join("Ben"), S.join("Cat")
		local all = { eve, ana, ben, cat }
		local profiles = S.service("ProfileService")
		for _, c in all do
			S.till(function()
				return c.loaded and profiles:isReady(c.player)
			end, 30, c.name .. " is there")
		end
		S.wait(5)

		-- What a message of each kind looks like when it is meant to do something.
		local n = 0
		local function flip(): boolean
			n += 1
			return n % 2 == 0
		end
		local function body(): any
			return S.K.infected()[1] and S.K.infected()[1].model
		end
		local function aim(): any
			return {
				origin = eve.eye() or V(0, 5, 0),
				direction = V(1, 0, 0),
				power = 1,
				clientTime = 0,
				side = 1,
			}
		end
		local make: { [string]: () -> ...any } = {
			AskFeedback = function()
				return 0
			end,
			BeginInteract = function()
				return if flip() then ana.body() else eve.body()
			end,
			BuyGift = function()
				return 1
			end,
			BuyLook = function()
				return "Plain"
			end,
			CastDifficultyVote = function()
				return if flip() then "Easy" else "Hard"
			end,
			CastMapVote = function()
				return if flip() then "Clinton" else "Zombieville"
			end,
			ClaimStockpile = function()
				return S.world():FindFirstChildWhichIsA("Model")
			end,
			CollectClue = function()
				return S.world():FindFirstChildWhichIsA("Model")
			end,
			CreateLobby = function()
				return if flip() then "Classic" else "Campaign"
			end,
			FireWeapon = function()
				local shot = aim()
				shot.weaponId = eve.weapon() and eve.weapon().id
				local target = body()
				shot.seen = {}
				for i = 1, 8 do
					shot.seen[i] = { model = target, position = V(0, 0, 0) }
				end
				return shot
			end,
			JoinLobby = function()
				return "ABCDEF"
			end,
			LightBeacon = function()
				return S.world():FindFirstChildWhichIsA("Model")
			end,
			MapReady = function()
				return S.attr("FL_MapId") or "Zombieville", { reason = "complete", waited = 1, have = 1 }
			end,
			OpenGenerator = function()
				return S.world():FindFirstChildWhichIsA("Model")
			end,
			PartyInvite = function()
				return ana.userId, "Classic"
			end,
			PartyReady = flip,
			PartyRemove = function()
				return ana.userId
			end,
			PartyRespond = flip,
			PingLocation = function()
				return {
					position = eve.root() and eve.root().Position + V(4, 0, 0) or V(0, 0, 0),
					target = S.world():FindFirstChildWhichIsA("BasePart", true),
				}
			end,
			PullFuse = function()
				return S.world():FindFirstChildWhichIsA("Model")
			end,
			PurchaseAbility = function()
				return "Shield"
			end,
			PurchaseItem = function()
				return "AK12"
			end,
			QuickMatch = flip,
			RedeemCode = function()
				return "NOTHING-HERE"
			end,
			ReloadWeapon = function()
				return eve.weapon() and eve.weapon().id
			end,
			RequestAbility = function()
				return { slot = 1, target = V(0, 0, 0) }
			end,
			RequestInfectedSpawn = function()
				return "Hunter"
			end,
			RequestLeaderboard = function()
				return if flip() then "Kills" else "Wins"
			end,
			RequestMode = function()
				return "Classic"
			end,
			RequestPassPurchase = function()
				return "BrickbattlersPack"
			end,
			RequestRequisition = function()
				return S.lib("Config/RequisitionConfig").Entries and "Airdrop" or "Airdrop"
			end,
			RequestServerList = function()
				return "Classic"
			end,
			SaveSettings = function()
				return { fov = if flip() then 80 else 90, difficulty = "Easy" }
			end,
			SendCallout = function()
				return 1
			end,
			SendFeedback = function()
				return { face = 1, text = "it is fun", from = "Menu" }
			end,
			SetAbilitySlot = function()
				return { slot = 1, id = "Shield" }
			end,
			SetActiveLoadout = function()
				return if flip() then 1 else 2
			end,
			SetAimState = flip,
			SetCrouchState = flip,
			SetDifficulty = function()
				return if flip() then "Easy" else "Normal"
			end,
			SetIdle = flip,
			SetLoadout = function()
				return { index = 1, slots = { Primary = "UMP45", Secondary = "M1911A1", Melee = "Knife" } }
			end,
			SetLoadoutName = function()
				return { index = 1, name = if flip() then "ONE" else "TWO" }
			end,
			SetPause = flip,
			SetPurchaseGoal = function()
				return if flip() then "AK12" else ""
			end,
			SetReady = flip,
			SetSlideState = flip,
			SetSprintState = flip,
			SetWornReward = function()
				return "Accent", ""
			end,
			Shove = aim,
			SlideTackle = function()
				return { body(), body() }
			end,
			SmithBuy = function()
				return "Rust"
			end,
			SmithFit = function()
				return { weaponId = "UMP45", build = { parts = {}, paint = if flip() then "Rust" else nil } }
			end,
			SmithName = function()
				return { weaponId = "UMP45", text = if flip() then "MINE" else "YOURS" }
			end,
			SubmitGenerator = function()
				return { generator = S.world():FindFirstChildWhichIsA("Model"), answer = { 1, 2, 3 } }
			end,
			SubmitVaultCode = function()
				return { code = "1234" }
			end,
			SwingMelee = aim,
			SwitchSlot = function()
				return if flip() then "Primary" else "Secondary"
			end,
			TakeGift = function()
				return 1
			end,
			ThrowItem = aim,
			TowerPuzzleAct = function()
				return { target = S.world():FindFirstChildWhichIsA("Model"), act = "leave", answer = { 1, 2 } }
			end,
			TurretInput = function()
				return { point = V(10, 5, 10), firing = flip() }
			end,
			UseDoorway = function()
				return S.world():FindFirstChildWhichIsA("Model")
			end,
			UseItem = function()
				return "Health", flip()
			end,
			WalrusInput = function()
				return { aim = V(1, 0, 0), firing = flip() }
			end,
			WearLook = function()
				return "Card", ""
			end,
		}
		local WAYS_OUT = {
			FindAnotherServer = true,
			LeaveMatch = true,
			RequestMode = true,
			QuickMatch = true,
			PartyLaunch = true,
		}

		local out: { [string]: number } = {}
		local from = S.now()
		local function everything(): (number, number)
			local others, own = 0, 0
			for _, c in all do
				for _, many in c.count do
					if c == eve then
						own += many
					else
						others += many
					end
				end
			end
			return own, others
		end
		local function second(name: string?): (number, number, number)
			local own, others = everything()
			local before = cpu()
			for _ = 1, 20 do
				if name then
					for _ = 1, per / 20 do
						eve.fire(name, (make[name] or function() end)())
					end
				end
				S.wait(0.05)
			end
			local ownNow, othersNow = everything()
			return cpu() - before, ownNow - own, othersNow - others
		end
		local worst: { any } = {}
		local function storm(where: string)
			local errors = S.errors()
			second()
			local idle, idleOwn, idleOthers = 0, 0, 0
			for _ = 1, 4 do
				local a, b, c = second()
				idle, idleOwn, idleOthers = idle + a / 4, idleOwn + b / 4, idleOthers + c / 4
			end
			for _, name in S.G.listeners() do
				if WAYS_OUT[name] then
					continue
				end
				local cost, own, others = second(name)
				table.insert(worst, {
					name = name,
					where = where,
					cost = (cost - idle) / per * 1000,
					own = own - idleOwn,
					others = others - idleOthers,
				})
				S.expect(S.errors() == errors, "%s: %s threw", where, name)
				errors = S.errors()
				S.expect(not eve.gone and not ana.gone, "%s: somebody was sent away by %s", where, name)
			end
		end
		storm("menu")
		eve.fire("PartyLeave")
		S.wait(3)
		local clients = S.round({ clients = all, map = S.opt("map", "Zombieville") })
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("God:on"))
		eve.switch("Primary")
		storm("round")
		-- The one function there is.
		do
			local before, errors = cpu(), S.errors()
			local left = 0
			for _ = 1, 2000 do
				left += 1
				S.G.core.S.task.spawn(function()
					eve.invoke("RequestInitialState")
					left -= 1
				end)
			end
			S.wait(2)
			S.expect(left == 0 and S.errors() == errors, "RequestInitialState: %d are not answered", left)
			S.log("RequestInitialState: %.0f us a call", (cpu() - before) / 2000 * 1000)
		end
		-- The ways out of a round do what they say, so they come last: the same, and it is for Eve alone.
		-- (Read before each: the last of them takes her to another server, and her page in the book goes with her.)
		local noticed = 0
		for _, name in { "LeaveMatch", "RequestMode", "QuickMatch", "FindAnotherServer", "PartyLaunch" } do
			noticed = math.max(noticed, flood(eve))
			local errors = S.errors()
			local cost, own, others = second(name)
			table.insert(
				worst,
				{ name = name, where = "round", cost = cost / per * 1000, own = own, others = others }
			)
			S.expect(S.errors() == errors, "%s threw", name)
			S.wait(2)
			if eve.gone then
				break
			end
		end
		S.expect(S.attr("FL_RoundState") == "InProgress", "the round of the others is over")
		for _, c in { ana, ben, cat } do
			S.expect(c.root() ~= nil, "%s has no body any more", c.name)
		end
		table.sort(worst, function(a, b)
			return a.cost > b.cost
		end)
		for i, row in worst do
			if i <= 14 or S.opt("table", 0) == 1 then
				S.log(
					"%-20s %-6s %6.0f us a message, back %5.0f, others %5.0f",
					row.name,
					row.where,
					row.cost,
					row.own,
					row.others
				)
			end
			S.expect(row.cost < 150, "%s costs %.0f us a message (%s)", row.name, row.cost, row.where)
			S.expect(
				row.others < 200,
				"%s: %d messages to the others for %d (%s)",
				row.name,
				row.others,
				per,
				row.where
			)
			S.expect(row.own < per / 2, "%s: %d answers for %d (%s)", row.name, row.own, per, row.where)
		end
		if not ruled then
			return
		end
		S.expect(noticed > 0, "whoever sent %d a second is not noticed", per)
		for _, c in { ana, ben, cat } do
			S.expect(flood(c) == 0, "%s is noticed for sending nothing", c.name)
		end
	end,
}
