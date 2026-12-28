--[[
	jobs_waits — when the radio asks for nothing (Events/JobService): while a second thing to do is on, while a boss is up,
	while half of them are down; in no other mode, and not with the switch off.

	`mode=` one of the other modes (Versus with `players=4`), or `off=1` for Classic with the switch off; without either the refusals in Classic.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local Classic = S.lib("Config/ClassicConfig")
		local Events = S.lib("Config/EventConfig")
		local GA = Attributes.Game
		local W = S.world()
		local jobs = S.service("JobService")
		local mode = S.opt("mode", "Classic")
		if S.opt("off", 0) == 1 then
			Classic.Enabled = false
		end
		local clients =
			S.round({ map = S.opt("map", "Zombieville"), mode = mode, players = S.opt("players", 2) })
		S.ready(clients)
		local stop = checks.help(clients)
		S.wait(45)
		if mode ~= "Classic" or S.opt("off", 0) == 1 then
			local ok, said = checks.switch("Job:Signal")
			S.log("%s", tostring(said))
			S.expect(not ok, "a job in %s", mode)
			for _, definition in Events.Definitions do
				S.expect(not jobs:refuses(definition), "%s waits", definition.id)
			end
			S.expect(
				(S.attr(GA.JobId) or "") == "" and W:FindFirstChild("FL_Jobs") == nil,
				"something is there"
			)
			stop()
			return
		end

		local director = S.service("RandomEventDirector")
		local function refused(what: string, part: string)
			local ok, said = checks.switch("Job:Signal")
			S.log("%s: %s", what, tostring(said))
			S.expect(
				not ok and string.find(tostring(said), part, 1, true) ~= nil,
				"%s: %s",
				what,
				tostring(said)
			)
		end
		-- An event that is a thing to do, and one that is only the weather.
		S.expect(director:forceEvent("BonusObjective") ~= false, "the bonus can be called")
		S.wait(1)
		refused("beside the kill goal", "BonusObjective")
		-- It ends by itself.
		S.till(function()
			return director:getActiveId() == ""
		end, 120, "the kill goal is over")
		W:SetAttribute(GA.TankActive, true)
		refused("with a boss up", "boss")
		W:SetAttribute(GA.TankActive, false)
		stop()
		local survivors = S.service("SurvivorService")
		local ctx = S.lib("Types").newDamageContext({ damageType = "Bullet" })
		survivors:incapacitate(clients[1].player, ctx)
		S.wait(0.3)
		refused("one of two down", "half")
	end,
}
