--[[
	company_evening — the two evenings of the dice (att_rounds_evening, att_rounds_chaos) with an owner of the game among
	the people: whoever would have closed the game there is removed or banned here, sometimes while Roblox is slow and
	sometimes the owner is dead or in the menu, and is let back in after a while or knocks at a shut door. Everybody talks
	with the wheel all the time. What has to hold is what those two hold everybody to.

	    which=evening or chaos, and their own options; play=1 the owner wants rounds as well
]]

return {
	seconds = 9000,
	run = function(S)
		local which = S.opt("which", "evening")
		local source = readfile(S.config.tree .. "/tests/rig/scenarios/att_rounds_" .. which .. ".luau")
		local plan = assert(loadchunk(source, "=att_rounds_" .. which .. ".luau"))()
		local B = S.use("bouncer_lib")
		local owner = B.owner()
		local GA = S.lib("Net/Attributes").Game
		local rng = S.G.core.T.Random.new(S.opt("seed", 1) * 31 + 5)
		local counts = { removed = 0, banned = 0, back = 0, knocked = 0, lines = 0 }
		local over = false
		-- The owner never leaves. In the menu, or along with the rest.
		S.G.core.S.task.spawn(function()
			while not over do
				S.wait(5)
				for _, c in S.G.clients do
					if c.loaded and not c.gone then
						c.fire("SendCallout", rng:NextInteger(1, 8))
						counts.lines += 1
					end
				end
				if S.opt("play", 0) == 1 then
					local mode = S.attr(GA.Mode)
					if S.attr(GA.RoundState) ~= "InProgress" then
						owner.fire("RequestMode", S.opt("mode", "Classic"))
					elseif mode == "Classic" and rng:NextNumber() < 0.2 then
						owner.fire("RequestMode", mode)
					end
					owner.fire("SetReady", true)
				end
				owner.fire("BouncerAct", { what = if rng:NextNumber() < 0.5 then "Look" else "Away" })
			end
		end)
		local two = setmetatable({}, { __index = S })
		function two.leave(c)
			if c.gone then
				return
			end
			local dice = rng:NextNumber()
			if dice < 0.15 then
				S.leave(c)
				return
			end
			S.E.banDelay = if rng:NextNumber() < 0.3 then 7 else 0.3
			S.E.banDown = rng:NextNumber() < 0.2
			local ban = dice > 0.6
			owner.fire(
				"BouncerAct",
				if ban
					then { what = "Ban", id = c.userId, span = "Day" }
					else { what = "Remove", id = c.userId }
			)
			counts[if ban then "banned" else "removed"] += 1
			S.till(function()
				return c.gone
			end, 5.5, c.name .. " is out")
			if rng:NextNumber() < 0.8 then
				S.G.core.S.task.spawn(function()
					S.wait(8)
					S.E.banDown = false
					S.E.banDelay = 0.3
					local back = B.act(owner, { what = "Back", id = c.userId }, "Done", 12)
					S.expect(back ~= nil, "no answer to LET BACK IN for %s", c.name)
					counts.back += 1
				end)
			end
		end
		local ends = S.now() + S.opt("minutes", if which == "evening" then 30 else 12) * 60 - 1
		function two.join(name, options)
			local c = S.join(name, options)
			S.wait(0.2)
			if (c.gone or c.refused) and (S.now() > ends or rng:NextNumber() < 0.6) then
				-- The owner thinks better of it.
				S.E.banDown, S.E.banDelay = false, 0.3
				counts.knocked += 1
				S.wait(3)
				owner.fire("BouncerAct", { what = "Back", id = c.userId })
				S.wait(1.5)
				c = S.join(name, options)
				S.wait(0.2)
				S.expect(not c.gone, "%s was let back in and is not let in", name)
			end
			if c.gone or c.refused then
				counts.knocked += 1
			end
			if c.refused then
				-- Banned: Roblox has let nobody in, so there are no hands and no eyes. The dice ask for them all the same.
				local function none() end
				c.on, c.fire, c.attr, c.get, c.root, c.body = none, none, none, none, none, none
				c.last, c.count = {}, {}
				function c.state()
					return "Spectating"
				end
			end
			return c
		end
		plan.run(two)
		over = true
		S.log(
			"%d removed, %d banned, %d let back in, %d knocked at a shut door, %d lines",
			counts.removed,
			counts.banned,
			counts.back,
			counts.knocked,
			counts.lines
		)
		S.expect(counts.removed + counts.banned > 5, "hardly anybody was put out")
		S.expect(not owner.gone, "the owner is gone")
		S.expect(S.errors() == 0, "%d errors", S.errors())
	end,
}
