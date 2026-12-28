--[[
	inventory_pack — what BRICKBATTLER'S PACK gives reaches its owner's machine, which is all INVENTORY can show: for
	somebody who had it before they came, and for somebody who buys it in the middle of a round.
]]

return {
	seconds = 400,
	run = function(S)
		local pack = S.lib("Config/PassConfig").Passes[1]
		local market = game and game:GetService("MarketplaceService") or S.G.services.MarketplaceService
		local before = S.join("Ana", { userId = 4001 })
		S.E.give(4001, pack.gamePassId)
		-- (Asked once when they came; whoever has it from the start is asked of at the join of a second visit.)
		S.leave(before)
		S.wait(3)
		local ana, ben = S.join("Ana", { userId = 4001 }), S.join("Ben", { userId = 4002 })
		local function owned(c)
			local last = c.last.ProfileSynced
			return if last then last[1].owned else {}
		end
		S.till(function()
			return owned(ana)[pack.grantsWeapons[1]]
		end, 30, "the pack of somebody who had it is in their profile")
		for _, id in pack.grantsWeapons do
			S.expect(owned(ana)[id] == true, "%s is Ana's", id)
			S.expect(owned(ben)[id] ~= true, "%s is not Ben's", id)
		end
		S.round({ map = "Zombieville", clients = { ana, ben } })
		S.wait(5)
		S.expect(S.attr("FL_RoundState") ~= "Lobby", "a round is on")
		market:PromptGamePassPurchase(ben.player, pack.gamePassId)
		S.till(function()
			local last = ben.last.PassesSynced
			return last and last[1][pack.id] and last[1][pack.id].owns
		end, 10, "the pass itself is Ben's a moment after he has paid")
		S.till(function()
			return owned(ben)[pack.grantsWeapons[1]]
		end, 5, "and the profile with its weapons")
		for _, id in pack.grantsWeapons do
			S.expect(owned(ben)[id] == true, "%s is Ben's in the middle of the round", id)
		end
		S.expect(S.attr("FL_RoundState") ~= "Lobby", "and the round goes on")
	end,
}
