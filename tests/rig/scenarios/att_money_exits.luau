--[[
	att_money_exits — the way out at the worst moment: gone in the frame a round is paid, a gift taken, a stamp given or
	something bought, with a store that takes seconds; the server closing in that same frame; back before the write is
	through; the store away and back. What a client was told it has is what the next server has, and never both the
	thing and the price of it.
]]

local STORE = "FL_Profiles_v1"

return {
	seconds = 6000,
	run = function(S)
		local clock = S.G.core.S
		local GA = S.lib("Net/Attributes").Game
		local function begin()
			S.lib("Config/SeasonConfig").StartsAt = math.floor(clock.epoch + clock.now) - 2 * 86400
		end
		begin()
		local function here(name: string, seconds: number?): any
			local c = S.join(name)
			S.till(function()
				return S.service("ProfileService"):isReady(c.player)
			end, seconds or 60, name .. " has a profile")
			return c
		end
		local function holds(c: any): any
			local profiles = S.service("ProfileService")
			local season = profiles:getSeason(c.player)
			return {
				dollars = profiles:getDollars(c.player),
				xp = profiles:getXp(c.player),
				scrip = profiles:getScrip(c.player),
				watts = season.watts,
				taken = season.taken,
				bought = season.bought,
				candle = profiles:hasOnBench(c.player, "Candle"),
				rounds = profiles:getLifetime(c.player).rounds,
				stamps = profiles:getSheets(c.player).Clinton ~= nil,
			}
		end
		local function same(what: string, a: any, b: any)
			for name, value in a do
				S.expect(
					b[name] == value,
					"%s: %s was %s and is %s",
					what,
					name,
					tostring(value),
					tostring(b[name])
				)
			end
		end
		local function written(c: any): any
			return S.E.peek(STORE, "player_" .. c.userId) or {}
		end

		for _, how in { "leave", "close", "back" } do
			for _, delay in { 0.1, 6 } do
				local what = string.format("%s, a store of %.1f s", how, delay)
				S.log(what)
				-- A round that is paid, and out in that very frame.
				S.E.dataDelay = 0.1
				local name = string.format("P%s%d", how, delay * 10)
				local mate = here("Mate" .. name)
				local c = here(name)
				S.round({ difficulty = "Medium", clients = { c, mate } })
				S.ready({ c, mate })
				S.till(function()
					return S.attr(GA.RoundState) == "InProgress" and (S.attr(GA.WaveIndex) or 0) >= 1
				end, 300, "wave 1")
				S.service("StatsService"):credit(c.player, "lights", 1)
				S.wait(1)
				S.E.dataDelay = delay
				S.service("RoundService"):endRound("Victory")
				local has = holds(c)
				S.expect(has.rounds == 1 and has.watts > 0 and has.xp > 0, "%s: the round was paid", what)
				local id = c.userId
				if how == "close" then
					S.restart()
					begin()
				else
					S.leave(c)
					S.wait(if how == "back" then 0.2 else 40)
				end
				c = here(name, 120)
				S.expect(c.userId == id, "somebody else came back")
				same(what .. ", the round", has, holds(c))

				-- A gift, one that is bought and a stamp.
				S.E.dataDelay = 0.1
				S.wait(2)
				local profiles = S.service("ProfileService")
				profiles:addWatts(c.player, 100)
				profiles:addScrip(c.player, 60)
				S.wait(6)
				S.E.dataDelay = delay
				c.fire("TakeGift", 1)
				S.wait(0.5)
				c.fire("BuyGift", 2)
				S.wait(0.1)
				profiles:stamp(c.player, "Clinton", "Held")
				has = holds(c)
				S.expect(
					has.candle and has.taken == 1 and has.bought == 2 and has.stamps,
					"%s: it is theirs",
					what
				)
				if how == "close" then
					S.restart()
					begin()
				else
					S.leave(c)
					S.wait(if how == "back" then 0.2 else 40)
				end
				c = here(name, 120)
				same(what .. ", the gifts", has, holds(c))
				S.E.dataDelay = 0.1
				S.leave(c)
				if not mate.gone and how ~= "close" then
					S.leave(mate)
				end
				S.wait(12)
				S.expect(written(c).lock == nil, "%s: the lock is still on it", what)
				same(what .. ", in the store", { scrip = has.scrip, dollars = has.dollars }, written(c))
			end
		end

		-- The store goes away in the frame a round is paid, and is back a minute later.
		S.allow("502: API Services rejected request")
		local c = here("Zed")
		S.round({ difficulty = "Medium", clients = { c } })
		S.ready({ c })
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress" and (S.attr(GA.WaveIndex) or 0) >= 1
		end, 300, "wave 1")
		S.E.dataDown = true
		S.service("RoundService"):endRound("TeamWipe")
		local has = holds(c)
		S.leave(c)
		S.wait(55)
		S.E.dataDown = false
		S.wait(20)
		c = here("Zed")
		same("the store away for a minute", has, holds(c))
	end,
}
