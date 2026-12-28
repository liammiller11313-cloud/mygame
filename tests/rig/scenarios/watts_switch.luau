--[[
	watts_switch — FL_DebugTest "Season:<watts>" in a Studio: a street to look at with no season in the game, gifts taken
	and bought with it, a whole round on it, and all of it gone with "Season:off" and never in the store.

	    python3 -I tests/rig/server.py . tests/rig/scenarios/watts_switch.luau studio=true
]]

return {
	seconds = 1200,
	run = function(S)
		if not S.G.core.V.isStudio then
			S.log("only with studio=true")
			return
		end
		local function saved(client: any): any
			return S.E.peek("FL_Profiles_v1", "player_" .. client.userId)
		end
		local all = S.round({ map = "Crossroads", mode = "Classic", players = 2 })
		local ana, ben = all[1], all[2]
		local profiles = S.service("ProfileService")
		profiles:addScrip(ana.player, 10)
		local scrip = profiles:getScrip(ana.player)
		-- The day the real season begins, which "off" gives back. (The engine's clock is before it.)
		local begins = S.lib("Config/SeasonConfig").StartsAt
		S.attr("FL_DebugTest", "Season:lots")
		S.wait(1)
		S.expect(S.printed("Season takes a number of watts", 0) ~= nil, "nonsense is refused with a word")
		S.expect(not S.service("SeasonService"):isOn(), "and begins nothing")

		S.attr("FL_DebugTest", "Season:900")
		S.wait(1)
		local season = ana.last.ProgressionSynced[1].season
		S.expect(
			season ~= nil and season.watts == 900 and season.endsAt > 0,
			"the page has %s",
			tostring(season and season.watts)
		)
		S.expect(ben.last.ProgressionSynced[1].season.watts == 900, "Ben as well")
		S.expect(
			ana.last.ProgressionSynced[1].seasonStartsAt == S.lib("Config/SeasonConfig").StartsAt,
			"and when it began"
		)
		ana.fire("TakeGift", 4)
		S.wait(0.5)
		S.expect(
			ana.last.GiftTaken[1].ok and profiles:getScrip(ana.player) == scrip + 40,
			"taken: %s",
			tostring(ana.last.GiftTaken[1].reason)
		)
		ana.fire("BuyGift", 2)
		S.wait(0.5)
		S.expect(
			ana.last.GiftTaken[1].ok and ana.last.GiftTaken[1].gift.id == "Candle",
			"bought: %s",
			tostring(ana.last.GiftTaken[1].reason)
		)
		S.expect(ana.last.ProfileSynced[1].smith.owned.Candle == true, "and at the bench")
		S.wait(8)
		local store = saved(ana)
		S.expect(store == nil or store.season == nil and store.scrip == scrip, "the store has some of it")

		S.ready(all, 120)
		S.till(function()
			return S.attr("FL_WaveIndex") >= 1 and S.attr("FL_WavePhase") == "Active"
		end, 200, "a wave")
		S.service("StatsService"):credit(ana.player, "lights", 1)
		S.attr("FL_DebugTest", "EndRound:wipe")
		S.wait(3)
		local award = ana.last.ProgressionAwarded and ana.last.ProgressionAwarded[1]
		S.expect(award and award.season and award.season.watts >= 52, "a round lights something too")

		S.attr("FL_DebugTest", "Season:off")
		S.wait(1)
		S.expect(
			ana.last.ProgressionSynced[1].season == nil
				and ana.last.ProgressionSynced[1].seasonStartsAt == begins,
			"no season again"
		)
		S.expect(
			profiles:getScrip(ana.player) == scrip and profiles:getSeason(ana.player).watts == 0,
			"all is as it was"
		)
		S.expect(ana.last.ProfileSynced[1].smith.owned.Candle == nil, "the candle too")
		S.leave(ana)
		S.wait(4)
		store = saved(ana)
		S.expect(
			store.season == nil and store.scrip == scrip and store.lock == nil,
			"and that is what is saved"
		)
	end,
}
