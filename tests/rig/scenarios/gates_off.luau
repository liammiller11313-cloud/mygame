--[[
	gates_off — every switch of Security/GateRules off: nobody is noticed for anything, everything is answered as often as it
	is asked for, and a pause is what it was in alpha 80c.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local V = vector.create
		local Rules, Watchbook = S.module("Security/GateRules"), S.module("Security/Watchbook")
		Rules.Enabled = false
		Rules.Pass.Ask = {}
		Rules.Answers.Burst = 0
		Rules.Invites.Times = 0
		Rules.Paused.Refuse = false
		local noted = 0
		Watchbook.noted:connect(function(player, kind)
			noted += 1
			S.expect(false, "%s is noticed for %s", player.Name, kind)
		end)
		local eve, ana = S.join("Eve"), S.join("Ana")
		S.till(function()
			return eve.loaded and ana.loaded
		end, 30, "they are there")
		S.wait(3)
		local cards, up = 0, false
		ana.on("PartyState", function(state)
			local now = type(state) == "table" and state.invitedBy ~= nil
			cards += if now and not up then 1 else 0
			up = now
		end)
		for _ = 1, 8 do
			eve.fire("PartyInvite", ana.userId, "Classic")
			S.wait(1)
			eve.fire("PartyLeave")
			S.wait(1.2)
		end
		S.expect(cards == 8, "%d of 8 invitations came", cards)
		local answers = eve.count.RequisitionResult or 0
		for _ = 1, 100 do
			eve.fire("RequestRequisition", "Airdrop")
			S.wait(0.05)
		end
		S.wait(0.5)
		S.expect(
			(eve.count.RequisitionResult or 0) - answers == 100,
			"%d of 100 are answered",
			(eve.count.RequisitionResult or 0) - answers
		)
		S.leave(ana)

		local clients = S.round({ clients = { eve }, map = "Zombieville" })
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "the first wave")
		for _ = 1, 400 do
			for _ = 1, 10 do
				eve.shots += 1
				eve.fire("FireWeapon", {
					origin = eve.eye() and eve.eye() + V(15, 0, 0),
					direction = V(0, 1, 0),
					weaponId = eve.weapon() and eve.weapon().id,
				})
				eve.fire("SwingMelee", { origin = eve.eye(), direction = V(0, 1, 0) })
				eve.fire("Shove", { origin = eve.eye(), direction = V(0, 1, 0) })
			end
			S.wait(0.05)
		end
		S.service("InventoryService"):restock(eve.player, "Primary")
		eve.fire("SetPause", true)
		S.till(function()
			return S.attr("FL_Paused") == true
		end, 3, "the pause")
		S.wait(1)
		local ammo = eve.ammo()
		eve.nextShot = 0
		for _ = 1, 8 do
			eve.shoot(eve.eye() + V(0, 20, 5))
			S.wait(1)
		end
		S.expect(eve.ammo() < ammo, "a shot in a pause is refused")
		S.expect(S.attr("FL_Paused") == true, "the pause has ended")
		S.expect(noted == 0, "%d notes", noted)
	end,
}
