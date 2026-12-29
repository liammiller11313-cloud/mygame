--[[
	truth_pass: somebody buys a pass in the game and pays for it, and Roblox goes on answering what it answered as they
	came in, which is no, until they come back (E.passMemory, and why, in server/cloud.luau). They have the pass, nobody
	writes anything into the book about them, they are in no count of cheats, and on the next visit Roblox says yes.
]]

return {
	seconds = 4000,
	config = { studio = false },
	run = function(S)
		local E = S.E
		local Watchbook = S.module("Security/Watchbook")
		local profiles, passes = S.service("ProfileService"), S.service("PassService")
		local pass
		for _, one in S.lib("Config/PassConfig").Passes do
			if #one.grantsWeapons > 0 then
				pass = pass or one
			end
		end
		S.expect(E.passMemory == true, "Roblox remembers its answers here")
		local noted = 0
		Watchbook.noted:connect(function(_, kind)
			noted += if kind == "Pass" then 1 else 0
		end)
		local market = S.G.game:GetService("MarketplaceService")
		local pia = S.join("Pia")
		S.till(function()
			return pia.loaded and profiles:isReady(pia.player) and passes:isKnown(pia.player, pass.id)
		end, 60, "Pia is there")
		S.expect(not passes:owns(pia.player, pass.id), "she has it before she has bought it")
		E.give(pia.userId, pass.gamePassId)
		S.G.core.I.raise(market, "PromptGamePassPurchaseFinished", pia.player, pass.gamePassId, true)
		S.wait(2)
		S.expect(passes:owns(pia.player, pass.id), "what she paid for is there at once")
		S.expect(not market:UserOwnsGamePassAsync(pia.userId, pass.gamePassId), "and Roblox still says no")
		S.wait(1500)
		S.expect(passes:owns(pia.player, pass.id), "and is still there")
		local page = Watchbook.of(pia.player)
		S.expect(page == nil or page.Pass == nil, "somebody who has paid stands in the book")
		S.expect(noted == 0, "and goes into the count LOOKED LIKE CHEATING and to Roblox's graphs")
		S.leave(pia)
		S.wait(5)
		pia = S.join("Pia")
		S.till(function()
			return pia.loaded and passes:isKnown(pia.player, pass.id)
		end, 60, "Pia is back")
		S.expect(passes:owns(pia.player, pass.id), "the next visit knows that she has paid")
	end,
}
