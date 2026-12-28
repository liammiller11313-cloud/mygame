--[[
	att_rounds_tally — the results say how many of the radio's jobs were done. JobService lets go of its round when the
	round's state changes, and the results are written after that: where a handler runs inside the line that changes an
	attribute (Workspace.SignalBehavior Immediate) nothing was left to count.

	all also runs it with: signals=deferred
]]
-- all also runs it with: signals=deferred

return {
	seconds = 600,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local clients = S.round({ map = S.opt("map", "Zombieville"), mode = "Classic", players = 2 })
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "wave 1")
		local jobs, how, why = S.service("JobService"), nil, nil
		S.wait(12)
		for _, id in { "Nest", "Signal", "Power" } do
			how, why = jobs:test("Job", id)
			if how == "done" then
				break
			end
		end
		S.expect(how == "done", "no job could be asked for (%s)", tostring(why))
		S.wait(2)
		S.expect(jobs:tally().asked == 1, "%d jobs were asked for", jobs:tally().asked)
		S.service("RoundService"):endRound("TeamWipe")
		S.wait(1)
		local payload = clients[1].last.RoundEnded and clients[1].last.RoundEnded[1]
		S.expect(
			payload and type(payload.jobs) == "table" and payload.jobs.asked == 1,
			"the results know nothing of the job (%s)",
			tostring(payload and payload.jobs)
		)
		S.expect(S.world():FindFirstChild("FL_Jobs") == nil, "what the job put up is still there")
	end,
}
