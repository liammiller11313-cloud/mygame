--[[
	shopping — a gun at the shop, and a part, paint and a charm at the gunsmith's: each costs what its label says, once,
	however often the button is pressed; what cannot be paid is not handed out; and everything, what is fitted to the gun
	included, is there after the player has left and come back on another server, in the menu and in the hand.
]]

return {
	seconds = 900,
	run = function(S)
		local checks = S.use("checks")
		local Economy, Smith = S.lib("Config/EconomyConfig"), S.lib("Config/GunsmithConfig")
		local c = S.join("Ana")
		local function profiles(): any
			return S.service("ProfileService")
		end
		local function ready()
			S.till(function()
				return c.loaded and profiles():isReady(c.player)
			end, 30, "the profile is there")
		end
		ready()
		local function purse(): (number, number)
			return profiles():getDollars(c.player), profiles():getScrip(c.player)
		end

		-- ── the shop ────────────────────────────────────────────────────────

		-- The cheapest gun for the first slot that has parts at the bench too.
		local gun, price
		for id, definition in S.lib("Config/WeaponConfig").all() do
			local entry, cost = Economy.get(id), Economy.priceOf(id)
			if
				entry
				and not entry.soon
				and cost
				and cost > 0
				and definition.slot == "Primary"
				and Smith.takes(id)
				and not profiles():owns(c.player, id)
				and (not price or cost < price or (cost == price and id < gun))
			then
				gun, price = id, cost
			end
		end
		S.expect(gun ~= nil, "the shop has no gun with parts")
		S.log("%s for $%d", tostring(gun), price or 0)

		-- Without the money.
		local had = purse()
		if had >= price then
			profiles():trySpend(c.player, had - price + 1)
			had = purse()
		end
		c.fire("PurchaseItem", gun)
		S.wait(1)
		S.expect(not profiles():owns(c.player, gun), "%s was handed out for $%d of $%d", gun, had, price)
		S.expect(c.last.PurchaseResult and c.last.PurchaseResult[1].ok == false, "the shop did not say no")
		S.expect(purse() == had, "a refusal costs $%d", had - purse())

		-- With it, and a finger that presses five times.
		profiles():addDollars(c.player, price + 5000)
		had = purse()
		-- The buyer's screen waits for the answer: one yes for what is bought.
		local yes = {}
		c.on("PurchaseResult", function(answer)
			yes[answer.itemId] = (yes[answer.itemId] or 0) + (if answer.ok then 1 else 0)
		end)
		c.on("SmithAnswer", function(answer)
			yes[answer.id] = (yes[answer.id] or 0) + (if answer.ok then 1 else 0)
		end)
		for _ = 1, 5 do
			c.fire("PurchaseItem", gun)
			S.wait(0.3)
		end
		S.wait(1)
		S.expect(profiles():owns(c.player, gun), "%s was paid for and is not owned", gun)
		S.expect(yes[gun] == 1, "the shop said yes %s times", tostring(yes[gun]))
		S.expect(had - purse() == price, "%s costs $%d, and $%d are gone", gun, price, had - purse())

		-- ── the gunsmith ────────────────────────────────────────────────────

		local function cheapest(list: any): any
			local best
			for id, definition in list do
				if
					Smith.fits(gun, id)
					and definition.price > 0
					and (
						not best
						or definition.price < best.price
						or (definition.price == best.price and id < best.id)
					)
				then
					best = definition
				end
			end
			return best
		end
		local part, paint, charm = cheapest(Smith.Parts), cheapest(Smith.Paints), cheapest(Smith.Charms)
		-- Before the gun has the level nothing is sold.
		if part.level > 1 then
			local dollars = purse()
			profiles():addDollars(c.player, part.price)
			c.fire("SmithBuy", part.id)
			S.wait(1)
			S.expect(not profiles():hasOnBench(c.player, part.id), "%s was sold below its level", part.id)
			S.expect(purse() == dollars + part.price, "a refusal of the gunsmith costs money")
		end
		profiles():addGunXp(c.player, gun, Smith.xpFor(math.max(part.level, paint.level, charm.level)))
		profiles():addDollars(c.player, part.price)
		profiles():addScrip(c.player, paint.price + charm.price + 7)
		S.wait(1)
		for _, item in { part, paint, charm } do
			local dollars, scrip = purse()
			local inDollars = Smith.currencyOf(item.id) == "Dollars"
			for _ = 1, 4 do
				c.fire("SmithBuy", item.id)
				S.wait(0.4)
			end
			local dollars2, scrip2 = purse()
			S.expect(
				yes[item.id] == 1,
				"the gunsmith said yes %s times to %s",
				tostring(yes[item.id]),
				item.id
			)
			S.log("%s for %d %s", item.id, item.price, Smith.currencyOf(item.id))
			S.expect(profiles():hasOnBench(c.player, item.id), "%s was paid for and is not there", item.id)
			S.expect(
				dollars - dollars2 == (if inDollars then item.price else 0),
				"%s took $%d",
				item.id,
				dollars - dollars2
			)
			S.expect(
				scrip - scrip2 == (if inDollars then 0 else item.price),
				"%s took %d Scrip",
				item.id,
				scrip - scrip2
			)
		end
		c.fire("SmithFit", {
			weaponId = gun,
			build = { parts = { [part.slot] = part.id }, paint = paint.id, charm = charm.id },
		})
		c.fire("SetLoadout", { index = 1, slots = { Primary = gun, Secondary = "M1911A1", Melee = "Knife" } })
		c.fire("SetActiveLoadout", 1)
		S.wait(8)
		local build = profiles():getGun(c.player, gun)
		S.log("the gun is built as %q", build)
		S.expect(build ~= "", "nothing is fitted to the gun")

		-- ── and the next day ────────────────────────────────────────────────

		local dollars, scrip = purse()
		S.leave(c)
		S.wait(5)
		S.restart()
		c = S.join("Ana")
		ready()
		local dollars2, scrip2 = purse()
		S.expect(
			dollars2 == dollars and scrip2 == scrip,
			"$%d and %d became $%d and %d",
			dollars,
			scrip,
			dollars2,
			scrip2
		)
		S.expect(profiles():owns(c.player, gun), "%s is gone", gun)
		for _, item in { part, paint, charm } do
			S.expect(profiles():hasOnBench(c.player, item.id), "%s is gone", item.id)
		end
		S.expect(
			profiles():getGun(c.player, gun) == build,
			"the gun is built as %q",
			(profiles():getGun(c.player, gun))
		)
		local clients = S.round({ clients = { c }, map = "Zombieville" })
		S.till(function()
			return c.get("Loadout", "PrimaryId") == gun
		end, 10, "the bought gun is in the hand")
		S.expect(
			c.get("Loadout", "PrimaryId") == gun,
			"in the hand is %s",
			tostring(c.get("Loadout", "PrimaryId"))
		)
		S.expect((c.get("Loadout", "PrimaryBuild") or "") ~= "", "the gun in the hand has nothing on it")
		c.fire("LeaveMatch")
		checks.menu(clients, "left")
	end,
}
