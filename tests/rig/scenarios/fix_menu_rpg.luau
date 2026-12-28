--[[
	fix_menu_rpg — what the shop says of the RPG-7 is what it does: all the rockets there are for it, each of them right on
	the Tank of four players, leave him standing. (Alone he has an eighth of his health, and one or two are enough: that
	is why the words say that it hurts him, and not that it does not kill him.)
]]

return {
	seconds = 300,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local definition = S.lib("Config/WeaponConfig").get("RPG7")
		local words = S.lib("Config/EconomyConfig").get("RPG7").blurb
		local rockets = definition.magSize + definition.reserveMax
		S.expect(
			rockets == 4 and string.find(words, "Four rockets"),
			"%d rockets, and it says: %s",
			rockets,
			words
		)

		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 4 })
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 60, "the first wave is on")
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("Tank"))
		local tank = S.till(function()
			return S.service("InfectedService"):getAlive("Tank")[1]
		end, 40, "the Tank is there")
		local full = tank:GetAttribute("FL_Health")
		S.log("he stands with %d of %d", full, tank:GetAttribute("FL_MaxHealth"))
		for _ = 1, rockets do
			S.service("DamageService"):applyExplosion(
				tank:GetPivot().Position,
				definition.blastRadius,
				definition.blastDamage,
				{ attacker = clients[1].player, damageType = "Explosive", weaponId = "RPG7" }
			)
			S.wait(0.5)
		end
		local left = tank:GetAttribute("FL_Health") or 0
		S.log("a Tank of %d has %d left after %d rockets", full, left, rockets)
		S.expect(left < full, "the rockets do hurt him")
		S.expect(left > 0, "%d rockets killed him", rockets)
		S.expect(string.find(words, "Kills the Tank") == nil, "and it says that they kill him: %s", words)
	end,
}
