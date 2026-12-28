--[[
	alone_wally — Wally gets somebody up who is alone (WallyConfig.Alone), and nobody else.

	One round is started and its state put back before each part: what is looked at is a fall and what
	comes of it, and the round's end is only counted, not let happen, until the last part.

	off=1 is a tree with WallyConfig.Alone.Enabled = false: a fall is the end, as it was. leave=1 is somebody who
	leaves the match while he is at it, and leave=2 the server.
]]

return {
	seconds = 900,
	run = function(S)
		local Wally = S.lib("Config/WallyConfig").Alone
		local clients =
			S.round({ map = S.opt("map", "Zombieville"), mode = S.opt("mode", "Classic"), players = 1 })
		local me = clients[1]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 90, "wave 1")
		local survivors, wally, round =
			S.service("SurvivorService"), S.service("WallyService"), S.service("RoundService")
		local infected, pause = S.service("InfectedService"), S.service("PauseService")
		S.service("DirectorService"):setPaused(true)

		-- The end of the round is only written down.
		local ends, endRound = {}, round.endRound
		function round:endRound(how)
			if S.real then
				return endRound(self, how)
			end
			if #ends == 0 or ends[#ends].how ~= how or S.now() - ends[#ends].at > 1 then
				table.insert(ends, { how = how, at = S.now() })
			end
		end
		local said = {}
		me.on("Subtitle", function(line)
			table.insert(said, tostring(line.speaker) .. ": " .. tostring(line.text))
		end)
		local function heard(words)
			for _, line in said do
				if string.find(line, words, 1, true) then
					return true
				end
			end
			return false
		end

		local home = me.root().CFrame
		local function fresh(difficulty)
			infected:despawnAll()
			table.clear(ends)
			table.clear(said)
			wally:onPrep()
			S.attr("FL_Difficulty", difficulty)
			survivors:setSpawnCFrame(me.player, home)
			survivors:spawnSurvivor(me.player)
			S.till(function()
				return me.state() == "Healthy" and me.root() ~= nil
			end, 10, "standing")
			S.wait(0.5)
		end
		local function fall(client)
			survivors:incapacitate((client or me).player, nil)
		end
		local function counted(client)
			return S.service("StatsService"):get(client.player).revives or 0
		end
		local function lights()
			local n = 0
			for _, thing in S.world():GetChildren() do
				n += if thing.Name == "WallyHelpingLight" or thing.Name == "WallyHelping" then 1 else 0
			end
			return n
		end

		if S.opt("off", 0) == 1 then
			fresh("Easy")
			fall()
			S.wait(4)
			S.expect(#ends > 0 and me.state() ~= "Hurt", "with the switch off somebody was got up")
			S.expect(
				lights() == 0 and (me.get("Player", "HelpedBy") or 0) == 0,
				"something of his is there (%d, %s)",
				lights(),
				tostring(me.get("Player", "HelpedBy"))
			)
			S.expect(not heard("Up you get"), "he says he did it")
			return
		end
		if S.opt("leave", 0) > 0 then
			fresh("Medium")
			fall()
			S.wait(2)
			if S.opt("leave", 0) == 2 then
				S.leave(me)
				S.wait(6)
				S.expect(lights() == 0, "he is still at it with nobody on the server (%d)", lights())
				return
			end
			me.fire("LeaveMatch")
			S.wait(1)
			S.expect(lights() == 0, "he is still at it with nobody there (%d)", lights())
			S.wait(6)
			S.expect(
				me.state() ~= "Hurt" and me.state() ~= "Healthy",
				"somebody who left was got up (%s)",
				me.state()
			)
			return
		end

		-- ── once on MEDIUM ──────────────────────────────────────────────────
		fresh("Medium")
		local crowd = {}
		for i = 1, 4 do
			local at = home.Position + vector.create(math.cos(i) * 6, 0, math.sin(i) * 6)
			local body = infected:spawn("Common", at)
			if body then
				table.insert(crowd, body)
			end
		end
		local boss = infected:spawn("Tank", home.Position + vector.create(8, 0, 0))
		infected:setPaused(true)
		S.expect(#crowd >= 3, "only %d Commons stand round", #crowd)
		local revives = counted(me)
		fall()
		S.expect(
			me.get("Player", "HelpedBy") == Wally.HelperId,
			"HelpedBy says %s",
			tostring(me.get("Player", "HelpedBy"))
		)
		S.expect(lights() == 2, "his light and his likeness are not there (%d)", lights())
		local fell = S.now()
		S.wait(2.5)
		local half = me.get("Player", "ReviveProgress")
		S.expect(half > 0.4 and half < 0.6, "the bar says %.2f at half time", half)
		S.till(function()
			return me.state() == "Hurt"
		end, 4, "up again")
		local took = S.now() - fell
		S.expect(math.abs(took - Wally.Seconds) < 0.3, "it took %.2f s", took)
		S.expect(#ends == 0, "the round ended while he was at it")
		S.expect(
			math.abs(survivors:getEffectiveHealth(me.player) - 40) < 1,
			"up with %.1f",
			survivors:getEffectiveHealth(me.player)
		)
		S.expect(lights() == 0, "%d things of his are left", lights())
		S.expect(
			me.get("Player", "HelpedBy") == 0 and me.get("Player", "ReviveProgress") == 0,
			"his help is not taken off the screen"
		)
		S.expect(counted(me) == revives, "it counted as a revive")
		local reeling = 0
		for _, body in crowd do
			reeling += if body:GetAttribute("FL_Shoved") ~= nil then 1 else 0
		end
		S.expect(reeling == #crowd, "%d of %d stumble", reeling, #crowd)
		S.expect(boss == nil or boss:GetAttribute("FL_Shoved") == nil, "the Tank stumbles too")
		infected:setPaused(false)
		infected:despawnAll()
		S.wait(3.2)
		S.expect(
			heard("WALLY: Up you get") and heard("That was all I had"),
			"he says: %s",
			table.concat(said, " | ")
		)

		-- And no more: the second fall is the end, three seconds later.
		fall()
		S.expect(me.get("Player", "HelpedBy") == 0, "he comes a second time")
		S.wait(2.5)
		S.expect(#ends == 0, "the end came too soon")
		S.wait(1)
		S.expect(#ends > 0 and ends[1].how == "TeamWipe", "no wipe after the second fall")

		-- ── twice on EASY, and the third fall kills ─────────────────────────
		fresh("Easy")
		for turn = 1, 2 do
			fall()
			S.till(function()
				return me.state() == "Hurt"
			end, 6, "up on EASY, " .. turn)
			S.wait(3.2)
			S.expect(
				heard(if turn == 1 then "once more" else "all I had"),
				"turn %d: %s",
				turn,
				table.concat(said, " | ")
			)
		end
		S.expect(me.get("Player", "IsBlackAndWhite") == true, "not black and white after two falls")
		fall()
		S.expect(me.state() == "Dead", "the third fall leaves them %s", me.state())

		-- ── none on DEVIL, none in pieces, none with the switch off ─────────
		fresh("Devil")
		fall()
		S.wait(4)
		S.expect(#ends == 1 and me.get("Player", "HelpedBy") == 0, "DEVIL: %d ends", #ends)

		fresh("Medium")
		S.expect(not wally:isBroken(), "he is broken from the start")
		local model
		for _, thing in S.world():GetChildren() do
			model = if thing.Name == "Wally" then thing else model
		end
		S.expect(model ~= nil, "no Wally on the floor")
		if model then
			wally:damage(model, 1e6)
		end
		S.expect(wally:isBroken(), "he is whole after that")
		S.wait(0.2)
		S.expect(heard("Nobody gets you up now"), "nothing is said of it: %s", table.concat(said, " | "))
		fall()
		S.wait(4)
		S.expect(#ends == 1, "smashed, and the round goes on")

		-- ── he lies at their feet: no second one, and nothing claws at him ──
		fresh("Medium")
		for _, thing in S.world():GetChildren() do
			model = if thing.Name == "Wally" then thing else model
		end
		me.place(model:GetPivot().Position + vector.create(0, 3, 2))
		S.wait(0.3)
		wally:claim(me.player, model)
		S.expect(me.get("Loadout", "ThrowableId") == "Wally", "he is not in the hand")
		me.place(home.Position)
		S.wait(0.4)
		fall()
		S.wait(1)
		S.expect(lights() == 1, "%d things, and he is there himself", lights())
		S.wait(2) -- past the grace after a landing
		S.expect(wally:nearest(home.Position, 60) == nil, "the horde may claw at him meanwhile")
		S.till(function()
			return me.state() == "Hurt"
		end, 4, "up with him beside")
		S.expect(wally:nearest(home.Position, 60) ~= nil, "nothing goes for him afterwards")

		-- ── a pause in second 2 ─────────────────────────────────────────────
		fresh("Medium")
		fall()
		S.wait(2)
		me.fire("SetPause", true)
		S.wait(0.3)
		S.expect(pause:isPaused(), "no pause")
		local share, left = me.get("Player", "ReviveProgress"), me.get("Player", "IncapLeft")
		S.wait(200)
		S.expect(me.state() == "Incapacitated", "%s in a pause", me.state())
		S.expect(me.get("Player", "ReviveProgress") == share, "the bar went on in a pause")
		S.expect(me.get("Player", "IncapLeft") == left, "they bled in a pause")
		local shown = me.get("Player", "HelpEndsAt")
			- math.max(S.world():GetServerTimeNow(), me.get("Player", "HelpHeldUntil"))
		S.expect(shown > 2.3 and shown < 3.2, "the clock says %.2f in the pause", shown)
		me.fire("SetPause", false)
		local on = S.now()
		S.till(function()
			return me.state() == "Hurt"
		end, 5, "up after the pause")
		S.expect(math.abs(S.now() - on - (1 - share) * 5) < 0.4, "%.2f s after the pause", S.now() - on)
		S.expect(#ends == 0, "the pause ended the round")

		-- ── dead in the middle of it ────────────────────────────────────────
		fresh("Medium")
		fall()
		S.wait(2)
		survivors:kill(me.player, nil)
		S.expect(lights() == 0 and me.get("Player", "HelpedBy") == 0, "he goes on over a body")
		S.wait(4)
		S.expect(#ends == 1 and me.state() == "Dead", "dead under his hands: %d ends, %s", #ends, me.state())

		-- ── a special's blow does not send him away ─────────────────────────
		fresh("Medium")
		fall()
		S.wait(1)
		local hunter = infected:spawn("Hunter", home.Position + vector.create(5, 0, 0))
		survivors:damage(me.player, 5, S.lib("Types").newDamageContext({ attackerModel = hunter }))
		S.expect(me.get("Player", "HelpedBy") == Wally.HelperId, "a blow sent him away")
		infected:despawnAll()
		S.till(function()
			return me.state() == "Hurt"
		end, 6, "up in spite of a blow")

		-- ── a ledge ─────────────────────────────────────────────────────────
		fresh("Medium")
		local root = me.root()
		survivors:ledgeHang(me.player, root.CFrame + vector.create(0, 4, 0), root.Position)
		S.expect(me.get("Player", "HelpedBy") == Wally.HelperId, "he leaves them hanging")
		S.till(function()
			return me.state() == "Healthy"
		end, 6, "pulled up")
		S.expect(not me.root().Anchored and #ends == 0, "held at the ledge, or over")

		-- ── a friend who joins in second 3, and helps ───────────────────────
		fresh("Medium")
		fall()
		S.wait(2.6)
		local bea = S.join("Bea")
		survivors:setSpawnCFrame(bea.player, home + vector.create(4, 0, 0))
		survivors:spawnSurvivor(bea.player)
		S.till(function()
			return bea.root() ~= nil and bea.state() == "Healthy"
		end, 1.5, "Bea stands")
		bea.place(me.root().Position + vector.create(4, 0, 0))
		S.wait(0.3)
		if me.state() == "Incapacitated" then
			S.expect(me.get("Player", "HelpedBy") == Wally.HelperId, "he left because somebody came")
			local before = me.get("Player", "ReviveProgress")
			bea.fire("BeginInteract", me.body())
			S.wait(0.2)
			S.expect(
				me.get("Player", "HelpedBy") == bea.player.UserId,
				"Bea cannot take over (%s)",
				tostring(me.get("Player", "HelpedBy"))
			)
			S.expect(
				me.get("Player", "ReviveProgress") >= before - 0.02,
				"she starts from the beginning: %.2f after %.2f",
				me.get("Player", "ReviveProgress"),
				before
			)
			S.expect(lights() == 0, "he is still there")
			S.till(function()
				return me.state() == "Hurt"
			end, 5, "up by Bea")
			S.expect(counted(bea) == 1, "Bea's revive did not count")
		else
			S.expect(false, "Bea came too late to look at it")
		end
		S.expect(wally:mayHelp(), "his turn is gone though Bea did it")

		-- ── two of them: he never comes ─────────────────────────────────────
		S.wait(1)
		fall()
		S.wait(0.2)
		S.expect(me.get("Player", "HelpedBy") == 0, "he comes for one of two")
		-- And whoever is left alone while down fell in a team.
		S.leave(bea)
		S.wait(0.3)
		S.expect(me.get("Player", "HelpedBy") == 0, "he comes when the friend leaves")
		S.wait(4)
		S.expect(#ends > 0, "no wipe once the friend has left")

		-- ── somebody alone who leaves under his hands, and the last second of the round ─────────────
		fresh("Medium")
		fall()
		S.wait(4)
		S.real = true
		local ended = 0
		me.on("RoundEnded", function()
			ended += 1
		end)
		round:endRound("Victory")
		S.wait(3)
		S.expect(ended == 1, "the round ended %d times", ended)
		S.expect(lights() == 0 and me.get("Player", "HelpedBy") == 0, "he goes on after the end")
	end,
}
