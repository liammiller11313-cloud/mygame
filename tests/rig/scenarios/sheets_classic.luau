--[[
	sheets_classic — the mission sheets in Classic: PISTOLS AND BLADES with a real pistol up to wave 8 and forty kills, the
	same with one rifle kill among them, the loot room for whoever was alive as it opened, all fifteen waves for whoever was
	there for them, and a round with test switches, which is worth nothing. Stand-ins as in sheets_campaign.
]]

return {
	seconds = 3600,
	run = function(S)
		local Sheets = S.lib("Config/SheetConfig")
		local GA = S.lib("Net/Attributes").Game
		local registry = S.lib("Util/Registry")
		local profiles, rounds = S.service("ProfileService"), S.service("RoundService")
		local survivors, sheets = S.service("SurvivorService"), S.service("SheetService")
		local stats = S.service("StatsService")

		if typeof(profiles.stamp) ~= "function" then
			local book = {}
			function profiles:getSheets(player)
				return table.clone(book[player] or {})
			end
			function profiles:stamp(player, map, id)
				local mine = book[player] or {}
				book[player] = mine
				mine[map] = mine[map] or {}
				if mine[map][id] then
					return false
				end
				mine[map][id] = true
				return true
			end
			sheets:start()
		end
		if not registry.find("SeasonService") then
			rounds.roundEnded:connect(function(outcome)
				local rows = stats:snapshot()
				for _, player in S.G.services.Players:GetPlayers() do
					sheets:settleRound(
						player,
						rows[player.Name],
						S.attr("FL_WaveIndex") or 0,
						outcome == "Victory"
					)
				end
			end)
		end

		local function is(c, want: string, when: string)
			local sheet, list = profiles:getSheets(c.player)[S.attr(GA.CurrentMap)] or {}, {}
			for _, stamp in Sheets.Stamps do
				if sheet[stamp.id] then
					table.insert(list, stamp.id)
				end
			end
			local got = table.concat(list, " ")
			S.expect(got == want, "%s, %s: has [%s], should have [%s]", when, c.name, got, want)
		end
		local function begin(clients)
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 120, "the lobby")
			S.wait(0.5)
			S.round({ clients = clients, mode = "Classic", map = "Clinton", difficulty = "Easy" })
			S.wait(1.5)
			local dare = S.attr(GA.Dare)
			S.ready(clients)
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
			end, 120, "the first wave")
			return dare
		end
		-- Nobody here fights for the other or runs: nothing hurts them, and what holds one of them is pushed off.
		survivors.damage = function() end
		local function skipTo(wave: number)
			S.till(function()
				for _, c in S.G.clients do
					local by = not c.gone and c.state() == "Pinned" and survivors:getPinnedBy(c.player)
					if by then
						survivors:setPinned(c.player, nil)
						S.service("InfectedService"):stagger(by, S.G.core.T.Vector3.new(0, 0, 1), 1.5)
					end
				end
				return (S.attr(GA.WaveIndex) or 0) >= wave
			end, 900, "wave " .. wave)
		end

		local ana, ben = S.join("Ana"), S.join("Ben")
		S.wait(4)

		-- To wave 8 with what is in the holster. Ana shoots; Ben stands beside her and is seen to have used a rifle.
		local dare = begin({ ana, ben })
		S.expect(dare == "Clinton:Room" or dare == "Clinton:Quiet", "the dare is %s", tostring(dare))
		-- What everybody starts with is a submachine gun. She lays it down, and it stays there.
		S.service("InventoryService"):dropWeapon(ana.player, "Primary")
		ana.fight({ home = ana.root().Position, sway = 0.5, aim = "Head", fetch = false })
		skipTo(8)
		for id, kills in stats:weaponKills(ana.player) do
			S.log("Ana, %s: %d", id, kills)
		end
		S.till(function()
			for _, c in { ana, ben } do
				if c.standing() then
					survivors:heal(c.player, 60, false, nil)
				elseif c.state() == "Incapacitated" then
					survivors:revive(c.player, nil)
				end
			end
			local kills = 0
			for _, count in stats:weaponKills(ana.player) do
				kills += count
			end
			return kills >= Sheets.Quiet.Kills
		end, 400, "forty kills")
		-- Ben's page of the same book: Ana's kills, and one with a rifle.
		local real = stats.weaponKills
		stats.weaponKills = function(self, player)
			local own = real(self, player)
			if player == ben.player then
				return { M9 = 60, M4A1 = 1 }
			end
			return own
		end
		ana.rest()
		rounds:endRound("TeamWipe")
		S.wait(2)
		stats.weaponKills = real
		is(ana, "Quiet", "wave 8 with a pistol")
		is(ben, "", "one rifle kill among sixty")

		-- The loot room: Ben is dead as it opens. Then the last wave, won, and Cat has only just come.
		dare = begin({ ana, ben })
		survivors:kill(ben.player, { kind = "Test" })
		S.wait(1)
		S.attr(GA.VaultSolved, true)
		S.wait(1)
		S.expect(not survivors:isAlive(ben.player), "Ben is dead")
		rounds:endRound("TeamWipe")
		S.wait(2)
		is(ana, "Room Quiet", "there as it opened, and lost")
		is(ben, "", "dead as it opened")

		dare = begin({ ana, ben })
		skipTo(4)
		local cat = S.join("Cat")
		S.wait(4)
		cat.fire("RequestMode", "Classic")
		skipTo(5)
		S.wait(1)
		S.log("Cat is %s, since %s", tostring(cat.state()), tostring(stats:since(cat.player)))
		rounds:endRound("Victory")
		S.wait(2)
		is(ana, "Held Room Quiet", "won")
		is(ben, "Held", "won")
		is(cat, "", "came for the end of it")
	end,
}
