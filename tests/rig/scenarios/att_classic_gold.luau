--[[
	att_classic_gold — the golden gun and who loses it: she has it and her line drops, comes back, dies with it, and the
	next round. There is one of it at the most at any time, it is nobody's in the profile, and a kill with it pays like
	any other. `how=die`: she does not leave but dies with it in her hands.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local GA = Attributes.Game
		local tags = S.G.game:GetService("CollectionService")
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 3 })
		local ana, ben = clients[1], clients[2]
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(1)
		local function golden(text: any): boolean
			return typeof(text) == "string" and string.find(text, "Gold", 1, true) ~= nil
		end
		-- In hands and on the floor.
		local function all(): (number, string)
			local n, where = 0, ""
			for _, c in clients do
				if not c.gone then
					for name, value in c.player:GetAttributes() do
						if golden(value) then
							n += 1
							where ..= string.format(" %s.%s=%s", c.name, name, tostring(value))
						end
					end
				end
			end
			for _, pickup in tags:GetTagged(Attributes.PickupTag) do
				if
					pickup:IsDescendantOf(S.world()) and golden(pickup:GetAttribute(Attributes.Pickup.Build))
				then
					n += 1
					where ..= " floor"
				end
			end
			return n, where
		end
		local ok, said = checks.switch("Gold:here")
		S.expect(ok, "Gold:here: %s", tostring(said))
		local gun
		for _, pickup in tags:GetTagged(Attributes.PickupTag) do
			if pickup:GetAttribute(Attributes.Pickup.Gold) then
				gun = pickup
			end
		end
		ana.place(gun:GetPivot().Position + vector.create(2, 0, 0))
		S.wait(0.3)
		ana.fire("BeginInteract", gun)
		S.wait(0.5)
		local n, where = all()
		S.log("in hand:%s", where)
		S.expect(n >= 1, "nobody has it")
		local had = n
		if S.opt("how", "leave") == "leave" then
			S.leave(ana)
			S.wait(3)
			n, where = all()
			S.log("she is gone:%s", where)
			S.expect(n <= 1, "%d of them while she is gone", n)
			ana = S.join("Ana")
			clients[1] = ana
			S.wait(12)
			n, where = all()
			S.log("she is back (%s):%s", tostring(ana.state()), where)
			S.expect(n <= had, "%d of them after she came back", n)
		end
		-- And now she dies with whatever it is.
		if ana.body() then
			S.expect(checks.switch("God:off"))
			for _ = 1, 3 do
				S.service("SurvivorService"):damage(ana.player, 1000, { damageType = "Test" })
				S.wait(1)
			end
			S.till(function()
				return ana.state() == "Dead" or ana.state() == "Incapacitated"
			end, 10, "she is down")
			S.wait(3)
			n, where = all()
			S.log("she is %s:%s", ana.state(), where)
			S.expect(n <= had, "%d of them after her death", n)
		end
		S.expect(checks.switch("EndRound:win"))
		S.wait(25)
		n, where = all()
		S.log("after the round:%s", where)
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress" or S.attr(GA.RoundState) == "Starting"
		end, 200, "the next round")
		S.wait(5)
		n, where = all()
		S.log("in the next round:%s", where)
		S.expect(n == 0, "it is there in the next round:%s", where)
	end,
}
