--[[
	saving_rounds — the whole server, with a player whose profile alpha 79z wrote: nothing old is lost, a card is
	bought and worn through the real remotes, rounds and a match go into the history, somebody leaves in the middle
	and comes back, and a second server has all of it.
]]

-- As 79z's own ProfileService wrote it (saving_worlds makes one the same way).
local OLD = {
	abilities = {
		Shield = true,
	},
	abilitySlots = {
		"",
		"",
	},
	accent = "",
	active = 2,
	callsign = "survivor",
	codeWeapons = {},
	dollars = 14845,
	lifetime = {
		bestRevives = 7,
		bestRound = 7,
		bestWave = 7,
		bossKills = 7,
		campaignWins = 7,
		escBackrooms = 7,
		escClinton = 7,
		escCrossroads = 7,
		escZombieville = 7,
		fastestEscape = 7,
		headshots = 7,
		kills = 7,
		revives = 7,
		rounds = 7,
		specialKills = 7,
		victories = 7,
		weeklies = 7,
	},
	loadoutNames = {
		"LOADOUT 1",
		"NIGHT KIT",
		"LOADOUT 3",
	},
	loadouts = {
		{
			Ability1 = "",
			Ability2 = "",
			Melee = "Knife",
			Primary = "UMP45",
			Secondary = "M1911A1",
		},
		{
			Ability1 = "",
			Ability2 = "",
			Melee = "Knife",
			Primary = "UMP45",
			Secondary = "M1911A1",
		},
		{
			Ability1 = "",
			Ability2 = "",
			Melee = "Knife",
			Primary = "UMP45",
			Secondary = "M1911A1",
		},
	},
	loginClaimedDay = 20700,
	loginStreak = 1,
	owned = {
		Knife = true,
		M1911A1 = true,
		M4A1 = true,
		UMP45 = true,
	},
	passGrants = {},
	passTier = 1,
	questDay = 20700,
	questWeek = 0,
	quests = {},
	redeemed = {},
	scrip = 3980,
	smith = {
		guns = {
			M4A1 = {
				charm = "Wally",
				name = "OLD FAITHFUL",
				paint = "Tiger",
				parts = {
					Muzzle = "Suppressor",
				},
				xp = 30210,
			},
			UMP45 = {
				xp = 800,
			},
		},
		owned = {
			BoughtTiger = true,
			BoughtWally = true,
			Suppressor = true,
			Tiger = true,
			Wally = true,
		},
		terms = 2,
	},
	tourPaid = true,
	version = 1,
	weaponKills = {
		Knife = 5,
		M4A1 = 700,
		UMP45 = 80,
	},
	weekly = {},
	xp = 60000,
}

local STORE = "FL_Profiles_v1"

local function same(a: any, b: any, path: string): string?
	if type(a) ~= "table" or type(b) ~= "table" then
		return if a == b then nil else string.format("%s: %s and %s", path, tostring(a), tostring(b))
	end
	for key, value in a do
		local problem = same(value, b[key], path .. "." .. tostring(key))
		if problem then
			return problem
		end
	end
	for key in b do
		if a[key] == nil then
			return path .. "." .. tostring(key) .. " is new"
		end
	end
	return nil
end

return {
	seconds = 1500,
	run = function(S)
		local function profileOf(client: any): any
			return S.E.peek(STORE, "player_" .. client.userId)
		end
		local function synced(client: any): any
			return client.last.ProfileSynced and client.last.ProfileSynced[1]
		end
		local function loaded(client: any): any
			local profiles = S.service("ProfileService")
			S.till(function()
				return profiles:isReady(client.player)
			end, 30, client.name .. " has a profile")
			S.expect(not profiles:isDegraded(client.player), "%s has a blank one", client.name)
			return profiles
		end
		local function press(client: any, id: string): any
			client.last.PurchaseResult = nil
			client.fire("BuyLook", id)
			S.till(function()
				return client.last.PurchaseResult
			end, 3, "an answer about " .. id)
			return client.last.PurchaseResult and client.last.PurchaseResult[1] or {}
		end

		-- An old profile, only looked at.
		S.E.poke(STORE, "player_5001", OLD)
		local ana = S.join("Ana", { userId = 5001 })
		local profiles = loaded(ana)
		S.wait(2)
		local sent = synced(ana)
		S.expect(sent and #sent.history == 0 and next(sent.looks.worn) == nil, "the new fields are not empty")
		S.expect(
			sent and sent.looks.owned.CardClinton == true and sent.looks.owned.CardNeon == nil,
			"what the record earns is not had"
		)
		S.expect(ana.attr("FL_WornCard") == "", "the card is %s", tostring(ana.attr("FL_WornCard")))
		S.leave(ana)
		S.wait(3)
		local after = profileOf(ana)
		-- A new day has its own orders: the only thing a visit alone changes.
		for _, name in { "quests", "questDay", "weekly", "questWeek" } do
			after[name] = OLD[name]
		end
		-- And whoever had done things before there were badges is given those on the first visit (BadgeService).
		local kept = after.smith.guns.Keepsakes
		S.expect(after.badges and after.badges.AlphaSurvivor == true, "ALPHA SURVIVOR is not saved")
		S.expect(kept and next(kept.badges) ~= nil, "the badges are not in the spare place")
		-- And the stamps of the mission sheets for maps that were escaped from before there were any (SheetService).
		local stamps = 0
		for _, sheet in after.sheets or {} do
			for _ in sheet do
				stamps += 1
			end
		end
		S.expect(
			stamps == 4 and after.scrip == OLD.scrip + stamps * S.lib("Config/SheetConfig").Scrip,
			"%d stamps and %d Scrip",
			stamps,
			after.scrip
		)
		-- While a season is on, each of those stamps lights a bit of the street as well. Without one nothing of it is written.
		local Season = S.lib("Config/SeasonConfig")
		local clock = S.G.core.S
		local on = Season.isOn(math.floor(clock.epoch + clock.now))
		local street = after.season
		if on then
			S.expect(
				street
					and street.id == Season.Id
					and street.watts == stamps * Season.Watts.Stamp
					and street.taken == 0
					and street.bought == 0,
				"the street after a visit: %s watts",
				tostring(street and street.watts)
			)
			S.expect(kept and kept.season ~= nil, "the season is not in the spare place")
		else
			S.expect(street == nil, "a street was written without a season")
		end
		for key in kept or {} do
			S.expect(
				key == "badges" or key == "sheets" or key == "counts" or (on and key == "season"),
				"the spare place has %s as well",
				key
			)
		end
		after.badges, after.sheets, after.scrip, after.smith.guns.Keepsakes = OLD.badges, nil, OLD.scrip, nil
		after.season = nil
		-- What the record counts since then is there from the first visit on, and starts at nothing.
		for key, value in after.lifetime do
			if OLD.lifetime[key] == nil then
				S.expect(value == 0, "%s starts at %s", key, tostring(value))
				after.lifetime[key] = nil
			end
		end
		local problem = same(OLD, after, "profile")
		S.expect(problem == nil, "a visit changed something: %s", tostring(problem))

		-- Bought and put on.
		ana = S.join("Ana", { userId = 5001 })
		loaded(ana)
		S.wait(2)
		local scrip = ana.get("Player", "Scrip")
		local answer = press(ana, "CardMovieTicket")
		S.expect(answer.ok == true and answer.price == 120, "not bought: %s", tostring(answer.reason))
		S.expect(
			ana.get("Player", "Scrip") == scrip - 120,
			"paid %s",
			tostring(scrip - ana.get("Player", "Scrip"))
		)
		answer = press(ana, "CardMovieTicket")
		S.expect(answer.ok == false and ana.get("Player", "Scrip") == scrip - 120, "bought twice")
		ana.fire("WearLook", "Card", "CardMovieTicket")
		ana.fire("WearLook", "Color", "ColorMint")
		profiles:earnBadge(ana.player, "FirstLight")
		S.wait(0.5)
		ana.fire("WearLook", "Badges", "FirstLight,BigGame")
		S.wait(1)
		S.expect(
			ana.attr("FL_WornCard") == "CardMovieTicket",
			"the card is %s",
			tostring(ana.attr("FL_WornCard"))
		)
		S.expect(ana.attr("FL_WornColor") == "", "a color that was not bought is worn")
		S.expect(
			ana.attr("FL_WornBadges") == "FirstLight",
			"the badges are %s",
			tostring(ana.attr("FL_WornBadges"))
		)
		S.expect(
			synced(ana).looks.worn.Card == "CardMovieTicket" and synced(ana).badges.FirstLight == true,
			"the screen was not told"
		)

		-- A round that is won, with somebody who goes in the middle.
		local ben, cat, reader = S.join("Ben"), S.join("Cat"), nil
		local clients = S.round({ map = "Clinton", clients = { ana, ben, cat } })
		reader = S.join("Dan")
		for _, c in clients do
			c.fight({ home = c.root().Position, sway = 1.2 })
		end
		S.ready(clients)
		local GA = S.lib("Net/Attributes").Game
		S.till(function()
			return (S.attr(GA.WaveIndex) or 0) >= 1
				and (ben.get("Player", "RoundKills") or 0) > 0
				and (ana.get("Player", "RoundKills") or 0) > 0
		end, 200, "a wave and a kill each")
		local kills = ben.get("Player", "RoundKills")
		S.leave(ben)
		S.wait(3)
		local rows = profileOf(ben).history
		S.expect(
			rows
				and #rows == 1
				and rows[1].won == false
				and rows[1].kills >= kills
				and rows[1].mode == "Classic"
				and rows[1].map == "Clinton"
				and rows[1].wave >= 1,
			"Ben has no row of what he left"
		)
		cat.fire("LeaveMatch")
		S.wait(1)
		S.expect(
			#profiles:getHistory(cat.player) == 1 and not profiles:getHistory(cat.player)[1].won,
			"Cat has no row of what she left"
		)
		kills = ana.get("Player", "RoundKills")
		S.service("RoundService"):endRound("Victory")
		S.wait(2)
		rows = synced(ana).history
		S.expect(
			#rows == 1 and rows[1].won == true and rows[1].kills >= kills and rows[1].difficulty ~= nil,
			"Ana's row is wrong"
		)
		S.expect(#profiles:getHistory(cat.player) == 1, "Cat has %d rows", #profiles:getHistory(cat.player))
		S.expect(#profiles:getHistory(reader.player) == 0, "who never played has a round")
		S.leave(cat)
		S.leave(reader)
		ana.rest()

		-- The server goes down, and the next one has it all.
		local before = profiles:getLooks(ana.player)
		S.restart()
		ana = S.join("Ana", { userId = 5001 })
		profiles = loaded(ana)
		S.wait(2)
		problem = same(before, profiles:getLooks(ana.player), "looks")
		S.expect(problem == nil, "after a restart %s", tostring(problem))
		S.expect(
			ana.attr("FL_WornCard") == "CardMovieTicket" and ana.attr("FL_WornBadges") == "FirstLight",
			"not worn any more"
		)
		S.expect(#profiles:getHistory(ana.player) == 1, "the round is gone")

		-- A match of two halves.
		ben = S.join("Ben", { userId = ben.userId })
		local eve, fox = S.join("Eve"), S.join("Fox")
		clients = S.round({ mode = "Versus", clients = { ana, ben, eve, fox }, map = "Clinton" })
		GA = S.lib("Net/Attributes").Game
		local versus, round = S.service("VersusService"), S.service("RoundService")
		for half = 1, 2 do
			S.till(function()
				return round:isRunning() and versus:getHalf() == half
			end, 120, "half " .. half)
			S.ready(clients)
			S.till(function()
				return round:getWaveIndex() >= 1 and S.attr(GA.RoundState) == "InProgress"
			end, 200, "the first wave of half " .. half)
			S.wait(half * 15)
			round:endRound("TeamWipe")
			S.wait(1)
			if half == 1 then
				S.expect(#profiles:getHistory(ana.player) == 1, "a row at half time")
			end
		end
		local a, b = profiles:getHistory(ana.player), profiles:getHistory(ben.player)
		S.expect(
			#a == 2 and #b == 2 and a[1].mode == "Versus" and a[1].difficulty == nil,
			"the match is %d and %d rows",
			#a,
			#b
		)
		local won = 0
		for _, c in clients do
			local rows = profiles:getHistory(c.player)
			S.expect(rows[1] and rows[1].mode == "Versus", "%s has no row of the match", c.name)
			won += if rows[1] and rows[1].won then 1 else 0
			S.expect(
				(rows[1] and rows[1].won)
					== (versus:getSide(c.player) == versus:getSide(ana.player))
					== a[1].won,
				"%s is on the wrong side of it",
				c.name
			)
		end
		S.expect(won == 2, "%d of four have won it", won)
		S.leave(ana)
		S.leave(ben)
		S.wait(4)
		S.expect(#profileOf(ana).history == 2 and profileOf(ana).lock == nil, "not saved at the end")
	end,
}
