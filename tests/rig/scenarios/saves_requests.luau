--[[
	saves_requests — what an evening of eight asks of the stores: two rounds by bots, minutes in the menu before and after,
	everybody leaves. Every call is counted by store and kind of key, and none of it comes near what Roblox gives a server
	(60 + 10 a player, a minute, for each kind of call). Runs on an older tree as well, to compare; `mode=` and `map=`.
	Between one write of a key and the next there have to be six seconds, or Roblox puts it into its queue: how often that
	is not so is said, and it must not be the rule.
]]

return {
	seconds = 5000,
	run = function(S)
		local bots = S.use("bots")
		local E = S.E
		local began = S.now()
		local out = bots.playRound({
			mode = S.opt("mode", "Classic"),
			map = S.opt("map", "Zombieville"),
			players = 8,
			skill = 0.5,
		})
		S.wait(120)
		for _, c in out.clients do
			S.leave(c)
		end
		S.wait(30)
		local minutes = (S.now() - began) / 60
		local sums: { [string]: number }, busiest = {}, {}
		local lastWrite, close, writes = {}, 0, 0
		for _, one in E.dataCalls do
			local kind = string.format(
				"%s %s %s",
				one.store,
				string.gsub(tostring(one.key or ""), "%d+", "N"),
				one.call
			)
			sums[kind] = (sums[kind] or 0) + 1
			local slot = one.call .. " " .. one.at // 60
			busiest[one.call] = busiest[one.call] or {}
			busiest[one.call][slot] = (busiest[one.call][slot] or 0) + 1
			if one.call == "UpdateAsync" or one.call == "SetAsync" then
				local key = one.store .. "/" .. tostring(one.key)
				writes += 1
				if lastWrite[key] and one.at - lastWrite[key] < 6 then
					close += 1
				end
				lastWrite[key] = one.at
			end
		end
		local list = {}
		for kind, count in sums do
			table.insert(list, string.format("%5d  %s", count, kind))
		end
		table.sort(list)
		S.log("%.1f minutes, %d calls, wave %s", minutes, #E.dataCalls, tostring(out.wave))
		for _, line in list do
			S.log("%s", line)
		end
		for call, slots in busiest do
			local most = 0
			for _, count in slots do
				most = math.max(most, count)
			end
			S.log("the busiest minute of %s: %d", call, most)
			S.expect(most <= 140, "%d %s in one minute", most, call)
		end
		S.log("%d of %d writes sooner than six seconds after the last of the same key", close, writes)
	end,
}
