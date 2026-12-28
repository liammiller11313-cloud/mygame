--[[
	first_off — all three switches off (EconomyConfig.FirstMatchPay = 0, EconomyConfig.Newcomers.Enabled = false,
	ProgressionConfig.FirstMatchEnabled = false): a new player's first round is paid and equipped as before. For a copy
	of the tree in which they are off; with them on it has nothing to look at and says so.
]]

return {
	seconds = 900,
	run = function(S)
		local Economy, Progression = S.lib("Config/EconomyConfig"), S.lib("Config/ProgressionConfig")
		if Economy.FirstMatchPay ~= 0 or Economy.Newcomers.Enabled or Progression.FirstMatchEnabled then
			S.log("the switches are on in this tree: nothing to see here")
			return
		end
		local GA = S.lib("Net/Attributes").Game
		local ana = S.join("Ana")
		local told = 0
		ana.on("Notice", function(payload)
			told += if string.find(payload.text or "", "TO START WITH", 1, true) then 1 else 0
		end)
		S.till(function()
			return S.service("ProfileService"):isReady(ana.player)
		end, 30, "the profile")
		local clients = S.round({ map = "Clinton", clients = { ana, S.join("Ben") } })
		S.wait(1)
		local bag = S.service("InventoryService")
		S.expect(
			not bag:getItem(ana.player, "Health") and not bag:getItem(ana.player, "Pills"),
			"there is something in the bag"
		)
		S.ready(clients)
		S.till(function()
			return S.attr(GA.RoundState) == "InProgress" and (S.attr(GA.WaveIndex) or 0) >= 1
		end, 200, "the first wave")
		S.service("RoundService"):endRound("TeamWipe")
		S.wait(3)
		local paid, card = ana.last.RoundPayout[1], ana.last.ProgressionAwarded[1]
		S.expect(
			paid.first == nil and paid.bonus == Economy.DefeatBonus + Economy.WaveBonus,
			"it paid a bonus of %d",
			paid.bonus
		)
		for _, each in card.bonuses or {} do
			S.expect(each.id ~= "firstmatch", "the card has a first match")
		end
		S.expect(told == 0, "there was a notice")
		S.expect(#Progression.questsForDay(20000) == Progression.DailyQuests + 1, "the day has another list")
		S.expect(Progression.getQuest("firstmatch") ~= nil, "a day that was begun with it on is forgotten")
	end,
}
