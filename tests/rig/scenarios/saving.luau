--[[
	saving — what a player owns is there the next time.

	With stores that work: join, earn, buy, leave, a new server, join again: the same Dollars and the same gun; the lock
	is taken while they play and let go when they leave; a profile that another server holds is waited for, and loaded
	as soon as that server lets go; one whose server died is taken after the lock's life.
	With `datastore=down`: the player plays, buys, and nothing is written anywhere.
]]

local STORE = "FL_Profiles_v1"

return {
	seconds = 900,
	run = function(S)
		local E = S.E
		local Economy = S.lib("Config/EconomyConfig")
		local function dollars(c)
			return S.service("ProfileService"):getDollars(c.player)
		end
		local function ready(c, seconds, what)
			return S.till(function()
				return S.service("ProfileService"):isReady(c.player)
			end, seconds, what)
		end
		-- Something with a price that a new player does not have and can pay.
		local gun, price
		for id in S.lib("Config/WeaponConfig").all() do
			local entry = Economy.get(id)
			local cost = Economy.priceOf(id)
			if
				entry
				and not entry.soon
				and cost
				and cost > 0
				and not Economy.defaultOwned()[id]
				and (price == nil or cost < price)
			then
				gun, price = id, cost
			end
		end
		S.expect(gun ~= nil, "the shop has nothing to buy")

		if E.dataDown then
			S.allow("502: API Services rejected request")
			local a = S.join("Ana")
			ready(a, 150, "a player without a store has a profile to play with")
			S.expect(
				S.service("ProfileService"):isDegraded(a.player),
				"the profile does not say that it is not saved"
			)
			S.service("ProfileService"):addDollars(a.player, price)
			a.fire("PurchaseItem", gun)
			S.wait(3)
			S.expect(
				S.service("ProfileService"):owns(a.player, gun),
				"%s could not be bought without a store",
				gun
			)
			S.leave(a)
			S.wait(100)
			S.expect(
				next(E.data) == nil or next(E.data[STORE] or {}) == nil,
				"something was written although the store was down"
			)
			return
		end

		local a = S.join("Ana")
		local key = "player_" .. a.userId
		ready(a, 30, "the profile loads")
		local start = dollars(a)
		S.expect(start == Economy.StartingDollars or start > 0, "a new player has $%d", start)
		S.till(function()
			local saved = E.peek(STORE, key)
			return saved and saved.lock
		end, 20, "the lock is in the store while Ana plays")
		S.service("EconomyService"):award(a.player, 100)
		S.service("ProfileService"):addDollars(a.player, price)
		S.wait(1)
		a.fire("PurchaseItem", gun)
		S.till(function()
			return a.last.PurchaseResult and a.last.PurchaseResult[1].ok
		end, 10, "the shop says yes")
		S.expect(S.service("ProfileService"):owns(a.player, gun), "%s was paid and is not owned", gun)
		local had = dollars(a)
		local xp = S.service("ProfileService"):getXp(a.player)
		S.expect(had == start + 100, "the money is $%d, and should be $%d", had, start + 100)
		S.leave(a)
		S.till(function()
			local saved = E.peek(STORE, key)
			return saved and saved.lock == nil
		end, 30, "the lock is let go after Ana left")

		S.restart()
		a = S.join("Ana")
		ready(a, 30, "the profile loads on the next server")
		S.expect(dollars(a) == had, "Ana had $%d and comes back with $%d", had, dollars(a))
		S.expect(S.service("ProfileService"):owns(a.player, gun), "%s is gone", gun)
		S.expect(S.service("ProfileService"):getXp(a.player) == xp, "the XP is another one")
		S.leave(a)
		S.wait(5)

		-- Another server has it, and lets go after a while.
		local saved = E.peek(STORE, key)
		saved.lock = { jobId = "another-server", session = "other", at = S.G.core.T.now() }
		saved.dollars = had + 777
		E.poke(STORE, key, saved)
		a = S.join("Ana")
		S.wait(15)
		S.expect(
			not S.service("ProfileService"):isReady(a.player),
			"a profile was taken that another server holds"
		)
		saved.lock = nil
		E.poke(STORE, key, saved)
		ready(a, 40, "the profile loads as soon as the other server lets go")
		S.expect(dollars(a) == had + 777, "what the other server wrote last is lost: $%d", dollars(a))
		S.leave(a)
		S.wait(5)

		-- Another server had it and died.
		saved = E.peek(STORE, key)
		saved.lock = { jobId = "dead-server", session = "gone", at = S.G.core.T.now() }
		E.poke(STORE, key, saved)
		a = S.join("Ana")
		ready(a, 130, "the profile of a server that died is taken in the end")
		S.expect(not S.service("ProfileService"):isDegraded(a.player), "and it is one that is saved")
		S.expect(S.service("ProfileService"):owns(a.player, gun), "%s is gone after the dead server", gun)
	end,
}
