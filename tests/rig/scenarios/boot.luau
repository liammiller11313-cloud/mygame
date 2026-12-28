--[[
	boot — the server starts: every module of init.server.lua loads, registers and starts, and the four maps of the
	place are found.
]]

return {
	seconds = 60,
	run = function(S)
		local maps = S.opt("maps", "all")
		S.wait(5)
		local Registry = S.lib("Util/Registry")
		local names = Registry.getRegisteredNames()
		S.expect(#names >= 45, "only %d services registered", #names)
		for _, name in
			{
				"MapService",
				"RoundService",
				"ProfileService",
				"DirectorService",
				"InfectedService",
				"SurvivorService",
				"CampaignService",
				"MatchmakingService",
			}
		do
			S.expect(Registry.isRegistered(name), "%s is not registered", name)
		end
		for _, line in S.G.core.E.prints do
			local ran, failed = string.match(line, "(%d+) ran, (%d+) failed")
			if ran then
				S.expect(tonumber(failed) == 0, "the banner says: %s", line)
			end
			local got, all = string.match(line, "(%d+) of (%d+) loaded")
			if got then
				S.expect(got == all, "the banner says: %s", line)
			end
		end
		if maps == "all" then
			local found = S.G.services.ServerStorage.Maps
			local MapConfig = S.lib("Config/MapConfig")
			for _, map in MapConfig.Maps do
				S.expect(found:FindFirstChild(map.id) ~= nil, "%s is not in ServerStorage.Maps", map.id)
			end
		end
		S.expect(
			S.attr("FL_RoundState") == "Lobby",
			"the server starts in %s",
			tostring(S.attr("FL_RoundState"))
		)
		S.wait(20)
		S.expect(
			S.attr("FL_RoundState") == "Lobby",
			"an empty server went to %s by itself",
			tostring(S.attr("FL_RoundState"))
		)
	end,
}
