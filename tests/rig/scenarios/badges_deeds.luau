--[[
	badges_deeds — what is done in the middle of a round: a friend got up for the 25th time, 500 with a blade, 10
	bosses, Wally, a loot room, a tower, a gun of one's own. In a server that runs, through the services that do it.
	Needs ProfileService's badges.
]]

return {
	seconds = 1500,
	config = { maps = "Zombieville,Crossroads" },
	-- For the switches that open the loot room and keep the horde away (Round/TestSwitches).
	before = function(S)
		S.G.core.V.isStudio = true
	end,
	run = function(S)
		local profiles, survivors = S.service("ProfileService"), S.service("SurvivorService")
		local infected, stats = S.service("InfectedService"), S.service("StatsService")
		local GA = S.lib("Net/Attributes").Game
		local function has(c, id: string): boolean
			return profiles:getBadges(c.player)[id] == true
		end

		S.expect(S.G.core.V.isStudio, "this one runs as Studio")
		local ana, ben = S.join("Ana"), S.join("Ben")
		S.wait(4)
		profiles:recordLifetime(ana.player, { revives = 23, bossKills = 9 })
		profiles:recordWeapons(ana.player, { FireAxe = 499 })
		S.wait(2)
		S.round({ clients = { ana, ben }, mode = "Classic", map = "Zombieville" })
		S.ready({ ana, ben })
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress"
		end, 90, "the first wave")
		S.wait(1)
		S.attr("FL_DebugTest", "Calm:on")
		S.wait(1)

		-- Ben goes down and Ana gets him up, twice.
		for turn = 1, 2 do
			S.expect(not has(ana, "Lifeline"), "%d friends are not 25", 22 + turn)
			survivors:incapacitate(ben.player, { kind = "Test" })
			S.wait(0.5)
			survivors:revive(ben.player, ana.player)
			S.wait(1.5)
		end
		S.expect(
			has(ana, "Lifeline"),
			"25, there and then (%d in the record)",
			profiles:getLifetime(ana.player).revives
		)
		S.expect(not has(ben, "Lifeline"), "and not whoever was got up")

		-- A Common with the axe, and a Tank with a gun.
		local damage = S.service("DamageService")
		local function fell(kind: string, weaponId: string)
			local at = ana.root().Position + vector.create(14, 0, 0)
			local model = infected:spawn(kind, at)
			S.expect(model ~= nil, "a %s stands there", kind)
			if not model then
				return
			end
			S.wait(0.3)
			infected.died:fire(model, kind, { attacker = ana.player, weaponId = weaponId, region = "Torso" })
			infected:despawnAll()
			S.wait(1.5)
		end
		S.expect(not has(ana, "CloseWork") and not has(ana, "BigGame"), "one short of either")
		S.attr("FL_DebugTest", "Calm:off")
		S.wait(0.3)
		fell("Common", "AKM")
		S.expect(not has(ana, "CloseWork"), "a gun is no blade")
		fell("Common", "FireAxe")
		S.expect(has(ana, "CloseWork"), "500 with a blade")
		S.expect(not has(ana, "BigGame"), "still nine bosses")
		fell("Tank", "AKM")
		S.expect(has(ana, "BigGame"), "10 bosses")
		S.expect(damage ~= nil and stats ~= nil, "the services are there")

		-- Wally, wherever he stands tonight.
		local wally = S.service("WallyService")
		local at
		for _, each in S.world():GetDescendants() do
			if each.Name == "Wally" and each:IsA("Model") then
				at = each
			end
		end
		if S.expect(at ~= nil, "Wally is on the map") then
			wally:claim(ben.player, at)
			S.expect(not has(ben, "FoundWally"), "from across the map he is not picked up")
			ben.place(at:GetPivot().Position + vector.create(2, 0, 0))
			S.wait(0.3)
			wally:claim(ben.player, at)
			S.wait(0.3)
			S.expect(has(ben, "FoundWally"), "Ben has him")
			S.expect(not has(ana, "FoundWally"), "and Ana has not")
		end

		-- The loot room.
		S.expect(not has(ana, "LootRoom"), "it is shut")
		S.attr("FL_DebugTest", "LootRoom")
		S.wait(1)
		S.expect(S.attr(GA.VaultSolved) == true, "the loot room is open")
		S.expect(has(ana, "LootRoom") and has(ben, "LootRoom"), "for both of them")

		-- The switch that only shows a card earns nobody anything.
		S.attr("FL_DebugTest", "Badge:SurvivedDevil")
		S.wait(0.3)
		S.expect(
			(ana.last.BadgeEarned or {})[1] ~= nil and ana.last.BadgeEarned[1].ids[1] == "SurvivedDevil",
			"the card is shown"
		)
		S.expect(not has(ana, "SurvivedDevil"), "and not earned")

		-- A gun: named, painted and with a charm, through the bench's own remotes.
		local Smith = S.lib("Config/GunsmithConfig")
		local gun = "M1911A1"
		local paint, charm = next(Smith.Paints), next(Smith.Charms)
		S.expect(Smith.takes(gun), "%s goes on the bench", gun)
		profiles:addGunXp(ana.player, gun, 1e9)
		profiles:grantOnBench(ana.player, paint)
		profiles:grantOnBench(ana.player, charm)
		ana.fire("SmithName", { weaponId = gun, text = "BETSY" })
		S.wait(3)
		ana.fire("SmithFit", { weaponId = gun, build = { paint = paint } })
		S.wait(2)
		S.expect(not has(ana, "MyOwnGun"), "a name and a paint")
		ana.fire("SmithFit", { weaponId = gun, build = { paint = paint, charm = charm } })
		S.wait(2)
		S.expect(has(ana, "MyOwnGun"), "and a charm")

		-- A tower, in a Campaign.
		S.service("RoundService"):endRound("TeamWipe")
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 120, "the lobby")
		S.round({ clients = { ana, ben }, mode = "Campaign", map = "Crossroads" })
		S.ready({ ana, ben }, 120)
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress"
		end, 150, "the Campaign has begun")
		S.attr("FL_DebugTest", "God:on")
		S.wait(0.2)
		S.attr("FL_DebugTest", "Calm:on")
		local campaign = S.service("CampaignService")
		local tower = campaign:getContext().towers[1]
		-- Its puzzle is another test's: it is given up, as the game does with one that cannot be put up.
		local puzzles = S.module("Round/Campaign/TowerPuzzles")
		puzzles.askAgain = function()
			return false, "the test has no hands"
		end
		S.till(function()
			if tower.state == "Sealed" then
				campaign:testPuzzle("Fuse", 1)
			end
			return tower.state ~= "Locked" and tower.state ~= "Sealed"
		end, 60, "the first tower can be lit")
		S.till(function()
			ana.place(tower.site.position + vector.create(2, 0, 0))
			S.wait(0.4)
			S.expect(tower.everLit or not has(ana, "LightsOn"), "it is not lit yet")
			return tower.everLit
		end, 120, "the tower is lit")
		S.wait(0.5)
		S.expect(has(ana, "LightsOn"), "Ana stood in its ring")
		S.expect(not has(ben, "LightsOn"), "Ben did not")
		S.wait(20)
		S.expect(#S.E.awarded == 0, "and from Studio nothing went to Roblox")
	end,
}
