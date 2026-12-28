--[[
	att_rounds_chaos — everything that can happen to people in a round, in no order at all: falls, hangs, pins, holds that
	are begun, broken off and carried away from, Wally taken, thrown and smashed, pauses, LEAVE MATCH, a dropped line and
	the way back, deaths. Nobody plays; the dice do. What is looked at is what must hold whatever happened before it:

	  the round ends when nobody can get anybody up any more, and never while somebody stands;
	  nobody is told of a helper who has gone, or keeps half a bar;
	  nobody stays hanging, held, frozen or without a body;
	  after the end there is a lobby, and out of it comes the next round.

	    players=3 mode=Classic map=Zombieville minutes=12 seed=1
]]

return {
	seconds = 6000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local minutes, mode = S.opt("minutes", 12), S.opt("mode", "Classic")
		local size = S.opt("players", 3)
		math.randomseed(S.opt("seed", 1) * 7919)
		local names = { "Ana", "Ben", "Cat", "Dan", "Eve", "Fay", "Gil", "Hal" }
		local people = {} -- name -> client, or nil while they are away
		local function add(name)
			local c = S.join(name)
			people[name] = c
			c.wants = true
			return c
		end
		for i = 1, size do
			add(names[i])
		end
		local survivors, wally, infected =
			S.service("SurvivorService"), S.service("WallyService"), S.service("InfectedService")
		local function roll(n)
			return math.random(1, n)
		end
		local trail = {}
		local function note(text, ...)
			table.insert(trail, string.format("%.1f " .. text, S.now(), ...))
			if #trail > 24 then
				table.remove(trail, 1)
			end
		end
		local told = {}
		local function bad(key, format, ...)
			if not told[key] then
				told[key] = true
				S.expect(
					false,
					"%s\n      before it: %s",
					string.format(format, ...),
					table.concat(trail, "; ")
				)
			end
		end
		local UP = { Healthy = true, Hurt = true }
		local function anyOf(fits)
			local list = {}
			for _, c in people do
				if not c.gone and fits(c) then
					table.insert(list, c)
				end
			end
			return list[#list > 0 and roll(#list) or 1]
		end
		local function up(c)
			return UP[c.state()] and c.root() ~= nil
		end
		local function down(c)
			return (c.state() == "Incapacitated" or c.state() == "LedgeHanging") and c.root() ~= nil
		end

		local deeds = {
			{
				10,
				function()
					local c = anyOf(up)
					if c then
						note("%s falls", c.name)
						survivors:incapacitate(c.player, nil)
					end
				end,
			},
			{
				5,
				function()
					local c = anyOf(up)
					if c then
						note("%s hangs", c.name)
						local at = c.root().CFrame
						survivors:ledgeHang(c.player, at, at.Position)
					end
				end,
			},
			{
				22,
				function()
					local c, who = anyOf(up), anyOf(down)
					if c and who then
						note("%s helps %s", c.name, who.name)
						c.place(who.root().Position + vector.create(2.5, -2.5, 0))
						S.wait(0.15)
						if who.body() then
							c.press(who.body())
						end
					end
				end,
			},
			{
				6,
				function()
					local c = anyOf(up)
					if c then
						note("%s lets go", c.name)
						c.release()
					end
				end,
			},
			{
				4,
				function()
					local c = anyOf(up)
					if c then
						note("%s is far away", c.name)
						c.place(c.root().Position + vector.create(roll(60) - 30, 3, roll(60) - 30))
					end
				end,
			},
			{
				8,
				function()
					local c = anyOf(function(c)
						return up(c) or down(c)
					end)
					if c then
						local by = infected:getAlive()[1]
						note("%s is hit by %s", c.name, tostring(by and by:GetAttribute("FL_Kind")))
						survivors:damage(c.player, 4 + roll(20), { attackerModel = by, damageType = "Claw" })
					end
				end,
			},
			{
				5,
				function()
					local c = anyOf(up)
					local kind = ({ "Hunter", "Jockey", "Charger", "Smoker", "Common" })[roll(5)]
					if c then
						local by = infected:spawn(kind, c.root().Position + vector.create(5, 0, 5))
						note("%s has %s on them", c.name, kind)
						if by and kind ~= "Common" then
							survivors:setPinned(c.player, by, kind)
						end
					end
				end,
			},
			{
				4,
				function()
					for _, body in infected:getAlive() do
						body:Destroy()
					end
					note("the horde is gone")
				end,
			},
			{
				3,
				function()
					local c = anyOf(function(c)
						return up(c) or down(c)
					end)
					if c then
						note("%s dies", c.name)
						survivors:kill(c.player, nil)
					end
				end,
			},
			{
				5,
				function()
					local c = anyOf(function(c)
						return c.state() == "Dead"
					end)
					if c then
						note("%s is back", c.name)
						survivors:spawnSurvivor(c.player)
					end
				end,
			},
			{
				3,
				function()
					local c = anyOf(function()
						return true
					end)
					if c then
						note("%s pauses", c.name)
						c.fire("SetPause", true)
						S.wait(roll(9))
						c.fire("SetPause", false)
					end
				end,
			},
			{
				4,
				function()
					local c = anyOf(up)
					local real = S.G.services.CollectionService:GetTagged("FL_Wally")[1]
					if c and real then
						note("%s takes Wally", c.name)
						c.place(real:GetPivot().Position + vector.create(2, 0, 0))
						S.wait(0.15)
						c.press(real)
					end
				end,
			},
			{
				2,
				function()
					local real = S.G.services.CollectionService:GetTagged("FL_Wally")[1]
					if real then
						note("Wally is hit")
						wally:damage(real, 60)
					end
				end,
			},
			{
				3,
				function()
					local c = anyOf(function()
						return true
					end)
					if c then
						note("%s loses the line", c.name)
						S.leave(c)
						people[c.name] = nil
					end
				end,
			},
			{
				7,
				function()
					for i = 1, size do
						if not people[names[i]] then
							note("%s joins", names[i])
							add(names[i])
							break
						end
					end
				end,
			},
			{
				2,
				function()
					local c = anyOf(function(c)
						return c.attr("FL_LeftMatch") ~= true
					end)
					if c then
						note("%s leaves the match", c.name)
						c.fire("LeaveMatch")
						c.wants = false
					end
				end,
			},
		}
		local total = 0
		for _, deed in deeds do
			total += deed[1]
		end

		-- ── what must hold ──────────────────────────────────────────────────
		local since, stood, rounds, over = {}, 0, 0, false
		local function hold(key, is, seconds, format, ...)
			if not is then
				since[key] = nil
				return
			end
			since[key] = since[key] or S.now()
			if S.now() - since[key] > seconds then
				bad(key, format, ...)
			end
		end
		local lastState = S.attr(GA.RoundState)
		S.G.core.S.task.spawn(function()
			while not over do
				S.G.core.S.sleep(0.25)
				local state = S.attr(GA.RoundState)
				local running = state == "InProgress"
				local paused = S.attr(GA.Paused) == true
				local standing, inIt = 0, 0
				for name, c in people do
					if c.gone then
						continue
					end
					local at = c.state()
					if at ~= "Spectating" then
						inIt += 1
					end
					if UP[at] and c.root() then
						standing += 1
					end
					local isDown = at == "Incapacitated" or at == "LedgeHanging"
					local by = c.get("Player", "HelpedBy") or 0
					local helper = nil
					for _, other in people do
						if other.userId == by and not other.gone then
							helper = other
						end
					end
					hold(
						name .. " helped",
						running and by ~= 0 and by ~= -7000 and (not helper or not UP[helper.state()]),
						0.6,
						"%s is helped by %s, who is not there to do it",
						name,
						tostring(by)
					)
					hold(
						name .. " wally",
						not paused and by == -7000,
						7,
						"Wally has been at %s for longer than he takes",
						name
					)
					hold(
						name .. " wally2",
						by == -7000 and not isDown,
						0.6,
						"Wally helps %s, who is %s",
						name,
						at
					)
					hold(
						name .. " bar",
						running
							and not paused
							and (c.get("Player", "ReviveProgress") or 0) > 0
							and by == 0
							and UP[at] == nil,
						6,
						"%s keeps %.2f of a bar and nobody helps",
						name,
						c.get("Player", "ReviveProgress") or 0
					)
					hold(
						name .. " body",
						running and at ~= "Spectating" and at ~= "Dead" and c.body() == nil,
						30,
						"%s is %s and has no body",
						name,
						at
					)
					hold(
						name .. " stuck",
						running and not paused and UP[at] ~= nil and c.root() ~= nil and c.root().Anchored,
						20,
						"%s is %s and cannot move",
						name,
						at
					)
					hold(
						name .. " pinned",
						running
							and at == "Pinned"
							and not (
								survivors:getPinnedBy(c.player) and survivors:getPinnedBy(c.player).Parent
							),
						1,
						"%s is held by nobody",
						name
					)
					hold(
						name .. " black",
						running
							and c.attr("FL_LeftMatch") ~= true
							and at == "Spectating"
							and c.loaded
							and c.wants
							and S.attr(GA.WavePhase) == "Breather",
						25,
						"%s wants in, it is quiet, and nothing comes",
						name
					)
				end
				if standing > 0 then
					stood = S.now()
				end
				hold(
					"wipe",
					running and not paused and inIt > 0 and not survivors:canTeamRecover(),
					8,
					"nobody can help anybody and the round goes on"
				)
				hold("lost", running and inIt == 0, 40, "the round goes on with nobody in it")
				if state ~= lastState then
					note("(%s)", state)
					if state == "TeamWipe" then
						if inIt > 0 and standing > 0 then
							bad("early" .. rounds, "the round is lost and %d stand", standing)
						end
					elseif state == "InProgress" then
						rounds += 1
					end
					lastState = state
				end
				hold(
					"lobby",
					state == "Lobby" and next(people) ~= nil,
					150,
					"no round has come out of the lobby"
				)
			end
		end)

		-- ── and the dice ────────────────────────────────────────────────────
		local ends = S.now() + minutes * 60
		while S.now() < ends do
			local state = S.attr(GA.RoundState)
			if state ~= "InProgress" then
				for _, c in people do
					if not c.gone and c.loaded then
						c.fire("RequestMode", mode)
						c.wants = true
						if roll(3) == 1 then
							c.fire("CastMapVote", S.opt("map", "Zombieville"))
							c.fire("CastDifficultyVote", ({ "Easy", "Medium", "Hard", "Devil" })[roll(4)])
						end
					end
				end
				if roll(25) == 1 then
					deeds[14][2]()
				end
				if roll(8) == 1 or next(people) == nil then
					deeds[15][2]()
				end
				S.wait(2)
				continue
			end
			for _, c in people do
				if not c.gone and not c.wants and roll(12) == 1 then
					c.fire("RequestMode", mode)
					c.wants = true
				end
				if not c.gone and roll(6) == 1 then
					c.fire("SetReady", true)
				end
			end
			local pick = roll(total)
			for _, deed in deeds do
				pick -= deed[1]
				if pick <= 0 then
					deed[2]()
					break
				end
			end
			S.wait(roll(12) / 5)
		end
		over = true
		S.log("%d rounds", rounds)
		S.expect(rounds >= 2, "only %d rounds in %d minutes", rounds, minutes)
	end,
}
