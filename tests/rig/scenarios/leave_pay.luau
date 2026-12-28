--[[
	leave_pay — whether what LEAVE MATCH says before it leaves is true on the server (UI/PauseController's `leaving`):
	no XP and no bonus for whoever left, the money from their kills kept, no way back in, a round that goes on for the
	others and ends for somebody alone; and that somebody out of lives is paid if they stay and is not if they go. Then
	a body in VERSUS, which has to carry what a zombie player's own line reads (UI/PlayedInfected).
]]

return {
	seconds = 3000,
	run = function(S)
		local PA = S.lib("Net/Attributes").Player
		local first = true
		local function round(players)
			if not first then
				S.restart()
			end
			first = false
			local all = S.round({ map = "Crossroads", mode = "Classic", players = players })
			S.service("DamageService").applyDamage = function()
				return S.lib("Types").blockedResult(100)
			end
			S.ready(all, 120)
			S.till(function()
				return S.attr("FL_WaveIndex") >= 2 and S.attr("FL_WavePhase") == "Active"
			end, 400, "wave 2")
			S.wait(1)
			return all
		end
		local function has(c)
			local profiles = S.service("ProfileService")
			return { dollars = profiles:getDollars(c.player), xp = profiles:getXp(c.player) }
		end

		-- ── one of two leaves ───────────────────────────────────────────────
		local all = round(2)
		local ana, ben = all[1], all[2]
		local before = { has(ana), has(ben) }
		ana.fire("LeaveMatch")
		S.wait(1)
		S.expect(ana.player:GetAttribute(PA.LeftMatch) == true, "Ana has left")
		S.expect(S.attr("FL_RoundState") == "InProgress", "the round goes on")
		S.expect(has(ana).dollars >= before[1].dollars, "and nothing is taken from her")
		ana.fire("RequestMode", "Classic")
		S.wait(3)
		S.expect(
			ana.state() == "Spectating" or ana.player:GetAttribute(PA.LeftMatch) == true,
			"she is %s",
			ana.state()
		)
		S.service("RoundService"):endRound("Victory")
		S.wait(3)
		S.log("Ben has $%+d and %+d XP", has(ben).dollars - before[2].dollars, has(ben).xp - before[2].xp)
		S.expect(has(ben).dollars > before[2].dollars and has(ben).xp > before[2].xp, "Ben is paid")
		S.log("Ana has $%+d and %+d XP", has(ana).dollars - before[1].dollars, has(ana).xp - before[1].xp)

		-- ── out of lives: staying pays, leaving does not ────────────────────
		for _, stays in { true, false } do
			all = round(2)
			ana = all[1]
			before = { has(ana) }
			ana.player:SetAttribute(PA.Deaths, 99)
			S.service("SurvivorService"):kill(ana.player)
			S.wait(1)
			ana.player:SetAttribute(PA.Eliminated, true)
			if not stays then
				ana.fire("LeaveMatch")
				S.wait(1)
			end
			S.service("RoundService"):endRound("Victory")
			S.wait(3)
			local got = has(ana)
			S.log(
				"out, and %s: $%+d, %+d XP",
				if stays then "stays" else "leaves",
				got.dollars - before[1].dollars,
				got.xp - before[1].xp
			)
			S.expect((got.xp > before[1].xp) == stays, "XP, and %s", if stays then "stayed" else "left")
			S.expect(
				(got.dollars > before[1].dollars) == stays,
				"bonus, and %s",
				if stays then "stayed" else "left"
			)
		end

		-- ── alone ───────────────────────────────────────────────────────────
		all = round(1)
		ana = all[1]
		before = { has(ana) }
		ana.fire("LeaveMatch")
		S.till(function()
			return S.attr("FL_RoundState") ~= "InProgress"
		end, 20, "the round ends with her")
		S.wait(3)
		S.expect(has(ana).xp == before[1].xp and has(ana).dollars == before[1].dollars, "and pays nothing")

		-- ── a body in VERSUS ────────────────────────────────────────────────
		S.restart()
		all = S.round({ map = "Crossroads", mode = "Versus", players = 4 })
		local mine
		S.till(function()
			for _, c in all do
				if c.player:GetAttribute(PA.VersusRole) == "Infected" then
					mine = c
				end
			end
			return mine ~= nil
		end, 60, "somebody is a zombie")
		S.expect(mine.state() == "Spectating", "whose state is %s", mine.state())
		S.till(function()
			mine.fire("RequestInfectedSpawn", "Charger")
			S.wait(1)
			local last = mine.last.VersusTeamChanged
			return last and last[1].player == mine.player and last[1].model ~= nil
		end, 200, "a body")
		local model = mine.last.VersusTeamChanged[1].model
		local folder = S.world():FindFirstChild("Infected")
		S.expect(model.Parent == folder, "it stands in Workspace.Infected")
		S.expect(
			model:GetAttribute("FL_Kind") == "Charger",
			"its kind is %s",
			tostring(model:GetAttribute("FL_Kind"))
		)
		S.expect(model:GetAttribute("FL_Controller") == mine.player.UserId, "and it is his")
		S.expect(
			(model:GetAttribute("FL_Health") or 0) > 0 and (model:GetAttribute("FL_MaxHealth") or 0) > 0,
			"with its health"
		)
		mine.fire("LeaveMatch")
		S.wait(1)
		S.expect(mine.player:GetAttribute(PA.VersusRole) == nil, "and whoever leaves has no side")
	end,
}
