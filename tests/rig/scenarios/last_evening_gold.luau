--[[
	last_evening_gold — the golden gun of a Classic round that was won with it in somebody's hands is not in the next one:
	whoever had it closes the game, or leaves the match, just as the next round is being set up (`after=` seconds later).
]]

return {
	seconds = 2000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local GA, PICKUP = Attributes.Game, Attributes.Pickup
		local tags = S.G.services.CollectionService
		local function golden(text: any): boolean
			return typeof(text) == "string" and string.find(text, "Paint=Gold", 1, true) ~= nil
		end
		local function lying(): number
			local n = 0
			for _, pickup in tags:GetTagged(Attributes.PickupTag) do
				if pickup:IsDescendantOf(S.world()) and golden(pickup:GetAttribute(PICKUP.Build)) then
					n += 1
				end
			end
			return n
		end
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 3 })
		for turn, after in { 0, 0.3, 1, 2, 4 } do
			S.ready(clients)
			S.till(function()
				return S.attr(GA.WavePhase) == "Active"
			end, 120, "the first wave")
			checks.switch("Calm:on")
			S.wait(1)
			S.expect(checks.switch("Gold:here"))
			S.wait(0.3)
			local ana = clients[1]
			for _, pickup in tags:GetTagged(Attributes.PickupTag) do
				if pickup:GetAttribute(PICKUP.Gold) == true then
					ana.place(pickup:GetPivot().Position + vector.create(2, 1, 0))
					S.wait(0.3)
					ana.fire("BeginInteract", pickup)
					S.wait(0.5)
					break
				end
			end
			S.expect(
				golden(ana.get("Loadout", "PrimaryBuild")),
				"turn %d: %s has no golden gun",
				turn,
				ana.name
			)
			S.expect(checks.switch("EndRound:win"))
			S.wait(3)
			for _, c in clients do
				c.fire("RequestMode", "Classic")
			end
			S.till(function()
				return S.attr(GA.RoundState) == "Starting"
			end, 120, "the next round")
			S.wait(after)
			local still = golden(ana.get("Loadout", "PrimaryBuild"))
			if turn % 2 == 1 then
				S.leave(ana)
				table.remove(clients, 1)
			else
				ana.fire("LeaveMatch")
				S.wait(0.2)
				ana.fire("RequestMode", "Classic")
			end
			S.wait(1)
			S.log(
				"%.1f s into it: %s it still, %d on the floor",
				after,
				if still then "has" else "has not",
				lying()
			)
			S.expect(
				lying() == 0,
				"%.1f s into the next round %d golden guns lie on the floor",
				after,
				lying()
			)
			if turn % 2 == 1 then
				table.insert(clients, S.join("New" .. turn))
				S.wait(3)
				clients[#clients].fire("RequestMode", "Classic")
			end
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
			end, 120, "it is on")
			S.till(function()
				for _, c in clients do
					if not c.root() then
						return false
					end
				end
				return true
			end, 90, "everybody is in it")
		end
	end,
}
