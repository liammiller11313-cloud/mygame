--[[
	gates_money — Dollars, XP, Scrip, watts, badges, looks, guns and abilities for nothing, by a client that has been changed:
	what is not theirs bought, put on, fitted, named and carried into a round, two of everything in the same moment, codes
	tried out, gifts and logins taken again and again, before the profile is there and as they leave, and a pass "bought"
	that Roblox knows nothing of: that one they have for this visit, nobody loses anything by it, and Roblox is asked
	again a while later (Security/GateRules.Pass) and it stands in the book. Whoever has really paid is not in it, though
	Roblox answers late, not at all, or with an error.

	`only=things/pass`
]]

return {
	seconds = 6000,
	config = { studio = false },
	run = function(S)
		local E = S.E
		local only = S.opt("only", nil)
		local found, Watchbook = pcall(S.module, "Security/Watchbook")
		local ruled, Rules = pcall(S.module, "Security/GateRules")
		local profiles = S.service("ProfileService")
		local Weapons, Looks = S.lib("Config/WeaponConfig"), S.lib("Config/LookConfig")
		local Smith, Abilities = S.lib("Config/GunsmithConfig"), S.lib("Config/AbilityConfig")
		local Badges, Passes = S.lib("Config/BadgeConfig"), S.lib("Config/PassConfig")
		local Progress = S.lib("Config/ProgressionConfig")
		local function noted(c: any, kind: string): number
			local page = found and Watchbook.of(c.player)
			return page and page[kind] and page[kind].count or 0
		end
		local function worth(c: any): any
			local season = profiles:getSeason(c.player)
			local owned, looks, abilities, badges = 0, 0, 0, 0
			for id in Weapons.all() do
				owned += if profiles:owns(c.player, id) then 1 else 0
			end
			for _ in profiles:getLooks(c.player).owned do
				looks += 1
			end
			for _ in profiles:getAbilities(c.player) do
				abilities += 1
			end
			for _ in profiles:getBadges(c.player) do
				badges += 1
			end
			return {
				dollars = profiles:getDollars(c.player),
				scrip = profiles:getScrip(c.player),
				xp = profiles:getXp(c.player),
				watts = season.watts,
				owned = owned,
				looks = looks,
				abilities = abilities,
				badges = badges,
				tier = profiles:getPassTier(c.player),
				roblox = E.badges[c.userId] and 1 or 0,
			}
		end
		local function same(what: string, a: any, b: any)
			for name, value in a do
				S.expect(
					b[name] <= value,
					"%s: %s was %s and is %s",
					what,
					name,
					tostring(value),
					tostring(b[name])
				)
			end
		end

		if only == nil or only == "things" then
			-- Before the profile is there.
			E.dataDelay = 6
			local eve = S.join("Eve")
			local ASK = {
				"TourDone",
				"ClaimDailyLogin",
				"ClaimPassTier",
				"TakeGift",
				"BuyGift",
				"PurchaseItem",
				"PurchaseAbility",
				"BuyLook",
				"SmithBuy",
				"RedeemCode",
			}
			for _ = 1, 40 do
				for _, name in ASK do
					eve.fire(
						name,
						if name == "TakeGift" or name == "BuyGift"
							then 1
							elseif name == "PurchaseItem" then "AK12"
							else "Shield"
					)
				end
				S.wait(0.1)
			end
			S.expect(not profiles:isReady(eve.player), "the profile came too soon for this")
			S.till(function()
				return eve.loaded and profiles:isReady(eve.player)
			end, 60, "the profile")
			E.dataDelay = 0.08
			-- What is theirs for the asking, once: then everything a hundred times.
			for _ = 1, 5 do
				eve.fire("TourDone")
				eve.fire("ClaimDailyLogin")
				eve.fire("TakeGift", 1)
				S.wait(1.2)
			end
			local start = worth(eve)
			S.log("begins with $%d, %d Scrip, %d XP", start.dollars, start.scrip, start.xp)
			for _ = 1, 60 do
				eve.fire("TourDone")
				eve.fire("ClaimDailyLogin")
				eve.fire("ClaimPassTier")
				for lamp = 1, 31 do
					eve.fire("TakeGift", lamp)
					eve.fire("BuyGift", lamp)
				end
				S.wait(0.4)
			end
			same("asked for sixty times", start, worth(eve))
			-- Everything in every shop, with nothing in the purse that would pay for it.
			profiles:addDollars(eve.player, -profiles:getDollars(eve.player))
			profiles:addScrip(eve.player, -profiles:getScrip(eve.player))
			S.wait(1)
			start = worth(eve)
			S.expect(start.dollars == 0 and start.scrip == 0, "the purse is not empty")
			for id in Weapons.all() do
				eve.fire("PurchaseItem", id)
				eve.fire("SetPurchaseGoal", id)
				S.wait(0.3)
			end
			for _, look in Looks.List do
				eve.fire("BuyLook", look.id)
				eve.fire("WearLook", look.kind, look.id)
				S.wait(0.6)
			end
			local ids = {}
			for _, badge in Badges.List do
				table.insert(ids, badge.id)
			end
			eve.fire("WearLook", "Badges", table.concat(ids, ","))
			for _, list in { Smith.Parts, Smith.Paints, Smith.Charms } do
				for id in list do
					eve.fire("SmithBuy", id)
					eve.fire("SmithFit", {
						weaponId = "UMP45",
						build = { parts = { Sight = id, Mag = id }, paint = id, charm = id },
					})
					S.wait(0.6)
				end
			end
			S.expect(
				profiles:getGun(eve.player, "UMP45") == "",
				"a part that is not theirs is on their gun: %s",
				profiles:getGun(eve.player, "UMP45")
			)
			for _, ability in Abilities.Definitions do
				eve.fire("PurchaseAbility", ability.id)
				eve.fire("SetAbilitySlot", { slot = 1, id = ability.id })
				eve.fire("SetAbilitySlot", { slot = 2, id = ability.id })
				S.wait(0.3)
			end
			for _, kind in { "Callsign", "Accent" } do
				for _, reward in Progress.PassTrack do
					if type(reward) == "table" and reward.id then
						eve.fire("SetWornReward", kind, reward.id)
						S.wait(0.4)
					end
				end
			end
			for _, code in S.lib("Config/CodeConfig").Codes do
				eve.fire("RedeemCode", code.code)
				S.wait(2)
			end
			same("everything asked for with an empty purse", start, worth(eve))
			-- (Everybody who is here before Beta has the ALPHA card.)
			for name, value in eve.player:GetAttributes() do
				if
					string.find(name, "Card")
					or string.find(name, "Badge")
					or string.find(name, "Callsign")
					or string.find(name, "Ability")
				then
					S.expect(
						value == "" or type(value) ~= "string" or value == "CardAlpha",
						"%s says %s, and nothing of it is theirs",
						name,
						tostring(value)
					)
				end
			end
			-- Guns that are not theirs, as a loadout, into a round.
			for id in Weapons.all() do
				local slot = Weapons.get(id).slot
				if not profiles:holds(eve.player, id) then
					eve.fire(
						"SetLoadout",
						{ index = 1, slots = { [slot] = id, Primary = id, Secondary = id, Melee = id } }
					)
					S.wait(0.4)
					local kit = profiles:activeLoadout(eve.player)
					S.expect(
						kit.Primary ~= id and kit.Secondary ~= id and kit.Melee ~= id,
						"%s is carried and not owned",
						id
					)
				end
			end
			-- Two of everything in the same moment, with money for one.
			local Economy = S.lib("Config/EconomyConfig")
			local before = profiles:getDollars(eve.player)
			profiles:addDollars(eve.player, Economy.priceOf("AK12") - before)
			for _ = 1, 10 do
				eve.fire("PurchaseItem", "AK12")
				eve.fire("PurchaseAbility", "Shield")
			end
			S.wait(3)
			S.expect(
				profiles:getDollars(eve.player) >= 0,
				"less than nothing: $%d",
				profiles:getDollars(eve.player)
			)
			local got = (if profiles:owns(eve.player, "AK12") then 1 else 0)
				+ (if profiles:ownsAbility(eve.player, "Shield") then 1 else 0)
			S.expect(got <= 1, "one price for two things")
			-- Paid, and gone in the same frame: the next server has the gun or the money, never both.
			profiles:addDollars(eve.player, 100000 - profiles:getDollars(eve.player))
			S.wait(1)
			eve.fire("PurchaseItem", "M4A1")
			S.wait(0.06)
			local had, purse = profiles:owns(eve.player, "M4A1"), profiles:getDollars(eve.player)
			S.leave(eve)
			S.wait(8)
			eve = S.join("Eve")
			S.till(function()
				return profiles:isReady(eve.player)
			end, 60, "the profile again")
			S.expect(
				profiles:owns(eve.player, "M4A1") == had and profiles:getDollars(eve.player) == purse,
				"bought as they left: %s and $%d, then %s and $%d",
				tostring(had),
				purse,
				tostring(profiles:owns(eve.player, "M4A1")),
				profiles:getDollars(eve.player)
			)
			--[[ The store takes so many writes a minute for the whole server (60, and 10 for each player), and whoever uses
			     them up has nobody else's evening saved. Titles put on and taken off, looks, loadouts, goals and
			     settings, all evening, by somebody who owns some: none of it may write each time. ]]
			S.till(function()
				return eve.loaded
			end, 30, "Eve is there again")
			profiles:get(eve.player).passTier = #Progress.PassTrack
			local writes = #E.dataCalls
			for i = 1, 600 do
				eve.fire("SetWornReward", "Callsign", if i % 8 < 4 then "survivor" else "scavenger")
				eve.fire("WearLook", "Card", if i % 8 < 4 then "" else "CardAlpha")
				eve.fire("SetLoadoutName", { index = 1, name = "N" .. i })
				eve.fire("SetActiveLoadout", i % 3 + 1)
				eve.fire("SetPurchaseGoal", if i % 2 == 0 then "AK12" else "")
				eve.fire("SaveSettings", { fov = 70 + i % 20 })
				eve.fire("SmithFit", { weaponId = "UMP45", build = { parts = {} } })
				S.wait(0.1)
			end
			local many = 0
			for index = writes + 1, #E.dataCalls do
				many += if E.dataCalls[index].call ~= "GetAsync" then 1 else 0
			end
			S.log("a minute of changing clothes writes %d times", many)
			S.expect(many <= 20, "a minute of changing clothes writes %d times", many)
			S.leave(eve)
			S.wait(3)
		end

		if only == nil or only == "pass" then
			-- With the asking on, and a Roblox that does not remember what it said before they paid (truth_pass has the other).
			if ruled then
				Rules.Pass.Ask = { 240, 720 }
			end
			E.passMemory = false
			local passes = S.service("PassService")
			local pass
			for _, one in Passes.Passes do
				if #one.grantsWeapons > 0 then
					pass = pass or one
				end
			end
			local market = S.G.game:GetService("MarketplaceService")
			local liar, late, mute, honest, had =
				S.join("Liar"),
				S.join("Late"),
				S.join("Mute"),
				S.join("Honest"),
				S.join("Had", { userId = 90007 })
			for _, c in { liar, late, mute, honest, had } do
				S.till(function()
					return c.loaded and profiles:isReady(c.player) and passes:isKnown(c.player, pass.id)
				end, 60, c.name .. " is there")
			end
			local function say(c: any, id: any)
				S.G.core.I.raise(market, "PromptGamePassPurchaseFinished", c.player, id, true)
			end
			-- A client can say this by itself.
			say(liar, pass.gamePassId)
			say(late, pass.gamePassId)
			E.give(honest.userId, pass.gamePassId)
			say(honest, pass.gamePassId)
			S.wait(1)
			S.expect(
				passes:owns(liar.player, pass.id),
				"the pass of whoever says they bought it is not there at once"
			)
			S.expect(
				passes:owns(late.player, pass.id) and passes:owns(honest.player, pass.id),
				"a pass that was paid for is not there"
			)
			S.wait(60)
			-- Roblox knows of it only now.
			E.give(late.userId, pass.gamePassId)
			-- And for this one it does not answer for a long time.
			E.give(mute.userId, pass.gamePassId)
			say(mute, pass.gamePassId)
			local down = S.now()
			E.marketDown = true
			S.wait(400)
			E.marketDown = false
			local upTo = if ruled then Rules.Pass.Ask[#Rules.Pass.Ask] + 200 else 1000
			S.wait(upTo)
			S.log(
				"noticed: Liar %d, Late %d, Mute %d, Honest %d, Had %d",
				noted(liar, "Pass"),
				noted(late, "Pass"),
				noted(mute, "Pass"),
				noted(honest, "Pass"),
				noted(had, "Pass")
			)
			for _, c in { liar, late, mute, honest } do
				S.expect(passes:owns(c.player, pass.id), "%s has lost the pass", c.name)
			end
			if ruled then
				S.expect(
					noted(liar, "Pass") == 1,
					"a pass Roblox knows nothing of is noted %d times",
					noted(liar, "Pass")
				)
				for _, c in { late, mute, honest, had } do
					S.expect(noted(c, "Pass") == 0, "%s is in the book for a pass they paid for", c.name)
				end
				S.wait(1200)
				S.expect(noted(liar, "Pass") == 1, "it is noted again and again")
			end
			-- It is for this visit: the next one has what Roblox says.
			S.leave(liar)
			S.wait(3)
			liar = S.join("Liar")
			S.till(function()
				return liar.loaded and passes:isKnown(liar.player, pass.id)
			end, 60, "the liar is back")
			S.expect(
				not passes:owns(liar.player, pass.id),
				"a pass nobody paid for is there on the next visit"
			)
		end
	end,
}
