--[[
	power_off — THE POWER's switch, and the rounds that have none: with ClassicConfig.Jobs.Power off, with the jobs off,
	and in a Campaign and an Every Man round no generator is ever put up and nothing of the map is touched.
	`way=noplace`: a map where it fits nowhere has none, says nothing about it, and the radio does not ask for it.
	`way=power|jobs|classic|noplace|Campaign|EveryMan`.
]]

return {
	seconds = 400,
	config = { studio = true },
	run = function(S)
		local way = S.opt("way", "power")
		local Attributes = S.lib("Net/Attributes")
		local Classic = S.lib("Config/ClassicConfig")
		local tags = S.G.game:GetService("CollectionService")
		-- A frozen table takes no other value: the one inside is put back whole, with the switch off.
		local function off(from: any, key: string)
			local copy = table.clone(from[key])
			copy.Enabled = false
			return copy
		end
		if way == "classic" then
			S.expect(
				pcall(function()
					Classic.Enabled = false
				end),
				"the switch over all of it can be set"
			)
		elseif way == "jobs" then
			Classic.Jobs = off(Classic, "Jobs")
		elseif way == "power" then
			local jobs = table.clone(Classic.Jobs)
			jobs.Power = off(Classic.Jobs, "Power")
			Classic.Jobs = jobs
		elseif way == "noplace" then
			local spot = S.module("Level/StationSpot")
			spot.on = function()
				return nil, false
			end
			spot.search = spot.on
		end
		local mode = if way == "Campaign" or way == "EveryMan" then way else "Classic"
		S.round({ map = S.opt("map", "Zombieville"), mode = mode, players = 2 })
		local n = 0
		for _ = 1, 45 do
			S.wait(1)
			n += #tags:GetTagged(Attributes.JobStationTag)
		end
		S.expect(n == 0, "there is a generator with it off")
		if way == "noplace" and typeof(S.service("JobService").test) == "function" then
			S.till(function()
				return S.attr("FL_WavePhase") == "Active"
			end, 90, "the first wave")
			local ok, said = S.use("checks").switch("Job:Power")
			S.log("%s", tostring(said))
			S.expect(
				not ok and #tags:GetTagged(Attributes.JobStationTag) == 0,
				"it is asked for without a place"
			)
		end
	end,
}
