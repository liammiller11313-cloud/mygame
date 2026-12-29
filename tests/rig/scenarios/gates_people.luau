--[[
	gates_people — what a client that has been changed can do to the others: an invitation in somebody's face again and
	again, pings and lines, votes for two, somebody else thrown out of a party or answered for, a round paused in company,
	READY for a team, a teammate's things, a revive or a heal in no time or from across the map, an ability before it is
	ready, a way out of a round and back into it with a new body. And that somebody who plays can do each of it.
]]

return {
	seconds = 6000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local V = vector.create
		local ruled, Rules = pcall(S.module, "Security/GateRules")
		local found, Watchbook = pcall(S.module, "Security/Watchbook")
		local profiles, survivors = S.service("ProfileService"), S.service("SurvivorService")
		local inventory = S.service("InventoryService")
		local eve, ana, ben = S.join("Eve"), S.join("Ana"), S.join("Ben")
		local all = { eve, ana, ben }
		for _, c in all do
			S.till(function()
				return c.loaded and profiles:isReady(c.player)
			end, 30, c.name .. " is there")
		end
		S.wait(3)

		-- ── an invitation again and again ───────────────────────────────────

		local cards, up = 0, false
		ana.on("PartyState", function(state)
			local now = type(state) == "table" and state.invitedBy ~= nil
			if now and not up then
				cards += 1
			end
			up = now
		end)
		-- Never answered, and taken back each time before it can be.
		local from = S.now()
		while S.now() - from < 110 do
			eve.fire("PartyInvite", ana.userId, "Classic")
			S.wait(1)
			eve.fire("PartyLeave")
			S.wait(1.2)
		end
		S.log("%d invitations came up on Ana's screen in 110 s", cards)
		S.expect(
			cards <= (if ruled then Rules.Invites.Times else 8),
			"%d invitations on somebody's screen in 110 s",
			cards
		)
		-- Somebody else may ask her all the same, and she can say yes.
		ben.fire("PartyInvite", ana.userId, "Classic")
		S.wait(1)
		S.expect(up, "Ben's invitation does not come up")
		ana.fire("PartyRespond", true)
		S.wait(1)
		local function party(c: any): any
			return c.last.PartyState and c.last.PartyState[1]
		end
		S.expect(party(ana) and party(ana).inParty, "Ana is not in Ben's party")
		-- Eve is in no party: she throws nobody out, starts nothing, answers for nobody.
		eve.fire("PartyRemove", ana.userId)
		S.wait(0.5)
		eve.fire("PartyRespond", false)
		S.wait(0.5)
		eve.fire("PartyLaunch")
		S.wait(2.5)
		S.expect(
			party(ana).inParty and #party(ana).members == 2,
			"Ben's party has been broken up by somebody else"
		)
		S.expect(#S.E.teleports == 0, "somebody was sent away")
		-- Ana, who is no host, neither.
		ana.fire("PartyRemove", ben.userId)
		S.wait(0.5)
		S.expect(#party(ben).members == 2, "a guest threw the host out")
		ana.fire("PartyLeave")
		S.wait(0.5)
		ben.fire("PartyLeave")
		S.wait(1)

		-- ── votes ───────────────────────────────────────────────────────────

		for _, c in all do
			c.fire("RequestMode", "Classic")
		end
		S.till(function()
			return eve.last.MapVoteStarted ~= nil
		end, 60, "the vote for the map")
		for _ = 1, 5 do
			for _, id in { "Clinton", "Zombieville" } do
				eve.fire("CastMapVote", id)
				S.wait(0.4)
			end
		end
		eve.fire("CastMapVote", "Nowhere")
		S.wait(1)
		local tally = eve.last.MapVoteUpdated and eve.last.MapVoteUpdated[1]
		local sum = 0
		for _, votes in tally and tally.tally or {} do
			sum += votes
		end
		S.expect(sum <= 1, "one player has %d votes", sum)
		local clients = S.round({ clients = all, map = S.opt("map", "Zombieville") })

		-- ── the gate and the pause ──────────────────────────────────────────

		S.till(function()
			return S.attr("FL_RoundState") == "Starting"
		end, 60, "prep")
		for _ = 1, 100 do
			eve.fire("SetReady", true)
			eve.fire("SetPause", true)
			eve.fire("IntroDone")
			S.wait(0.05)
		end
		S.expect((S.attr("FL_ReadyCount") or 0) <= 1, "READY counts %s", tostring(S.attr("FL_ReadyCount")))
		S.expect(S.attr("FL_Paused") ~= true, "the round is paused in company")
		-- READY and not READY as fast as it goes: a light that flickers on everybody's screen.
		local flips = 0
		local flicker = eve.player:GetAttributeChangedSignal("FL_Ready"):Connect(function()
			flips += 1
		end)
		for i = 1, 200 do
			eve.fire("SetReady", i % 2 == 0)
			S.wait(0.05)
		end
		flicker:Disconnect()
		S.log("READY has changed %d times in 10 s", flips)
		S.expect(not ruled or flips <= 35, "READY has changed %d times in 10 s", flips)
		S.wait(4)
		eve.fire("SetReady", true)
		S.wait(0.5)
		S.expect(eve.attr("FL_Ready") == true, "READY does not count any more")
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.wait(1)
		local home = ana.root().Position

		-- ── a revive in no time, from anywhere ──────────────────────────────

		local ReviveTime = S.lib("Config/GameConfig").Survivor.ReviveTime
		survivors:incapacitate(ana.player, { kind = "Test" })
		eve.place(home + V(0, 60, 0))
		eve.root().Anchored = true
		for _ = 1, 30 do
			eve.fire("BeginInteract", ana.body())
			S.wait(0.2)
		end
		S.expect(ana.state() == "Incapacitated", "revived from sixty studs away")
		eve.root().Anchored = false
		eve.place(home + V(3, -3, 0))
		S.wait(0.5)
		from = S.now()
		-- Let go of and taken hold of twenty times a second.
		while S.now() - from < 20 and ana.state() == "Incapacitated" do
			eve.fire("BeginInteract", ana.body())
			eve.fire("CancelInteract")
			eve.fire("BeginInteract", ana.body())
			S.wait(0.05)
		end
		local took = S.now() - from
		S.log("a revive begun and dropped all the time took %.1f s, %g is right", took, ReviveTime)
		S.expect(took >= ReviveTime * 0.9, "revived in %.1f s", took)
		if ana.state() == "Incapacitated" then
			eve.fire("CancelInteract")
			S.wait(0.3)
			eve.fire("BeginInteract", ana.body())
			S.till(function()
				return ana.state() ~= "Incapacitated"
			end, 10, "an honest hold gets her up")
		end

		-- ── a medkit without its time, and one that is not there ────────────

		S.expect(checks.switch("God:off"))
		local MedkitUseTime = S.lib("Config/GameConfig").Survivor.MedkitUseTime
		survivors:damage(eve.player, 60, { kind = "Test" })
		S.wait(0.5)
		local health = eve.get("Player", "Health")
		inventory:clearAll(eve.player)
		inventory:giveStartingLoadout(eve.player)
		for _ = 1, 20 do
			eve.fire("UseItem", "Health")
			eve.fire("UseItem", "Pills")
			eve.fire("UseItem", "Throwable")
			S.wait(0.1)
		end
		S.expect(eve.get("Player", "Health") <= health, "healed with nothing")
		inventory:giveItem(eve.player, "Health", "Medkit")
		from = S.now()
		while S.now() - from < MedkitUseTime - 0.5 do
			eve.fire("UseItem", "Health")
			eve.fire("BeginInteract", eve.body())
			S.wait(0.05)
		end
		S.expect(
			eve.get("Player", "Health") <= health,
			"healed in less than the %g s it takes",
			MedkitUseTime
		)
		S.wait(2)
		S.expect(eve.get("Player", "Health") > health, "and an honest heal does not work")
		S.expect((eve.get("Loadout", "HealthItemId") or "") == "", "the kit is still there")

		-- ── an ability before it is ready ───────────────────────────────────

		profiles:grantAbility(eve.player, "FieldMedic")
		local used = 0
		eve.on("AbilityResult", function(result)
			used += if result.ok then 1 else 0
		end)
		profiles:setAbilitySlot(eve.player, 1, "FieldMedic")
		for _ = 1, 60 do
			for slot = 1, 4 do
				eve.fire("RequestAbility", { slot = slot, target = V(0, 0, 0) })
			end
			eve.fire("SetAbilitySlot", { slot = 2, id = "FieldMedic" })
			eve.fire("SetAbilitySlot", { slot = 1, id = "FieldMedic" })
			S.wait(0.2)
		end
		S.log("%d uses of one ability in 12 s", used)
		S.expect(used <= 1, "an ability used %d times in 12 s", used)

		-- ── out of the round and back for a new body ────────────────────────

		survivors:damage(eve.player, 70, { kind = "Test" })
		S.wait(0.3)
		local low = eve.get("Player", "Health")
		for _ = 1, 10 do
			eve.fire("LeaveMatch")
			S.wait(0.2)
			eve.fire("RequestMode", "Classic")
			S.wait(1.1)
		end
		S.wait(2)
		S.expect(
			not eve.root() or eve.get("Player", "Health") <= low + 1 or eve.state() == "Spectating",
			"a trip to the menu heals: %s with %s",
			eve.state(),
			tostring(eve.get("Player", "Health"))
		)
		S.log("after ten trips to the menu Eve is %s", eve.state())

		-- ── pings and lines ─────────────────────────────────────────────────

		local lines = ben.count.Callout or 0
		for _ = 1, 200 do
			ana.fire("PingLocation", { position = ana.root().Position + V(5, 0, 5), target = nil })
			ana.fire("SendCallout", 1)
			S.wait(0.05)
		end
		lines = (ben.count.Callout or 0) - lines
		S.log("%d pings and lines on Ben's screen in 10 s", lines)
		S.expect(lines <= 8, "%d pings in ten seconds", lines)
		S.expect(S.attr("FL_RoundState") == "InProgress", "the round is over")
	end,
}
