--[[
	fix_again — PLAY AGAIN while the others here want another mode: it asks for the mode that was just played, as its
	words say, and whoever pressed it is told what starts here instead, after a win and after a wipe, with EVERY MAN
	next and out of EVERY MAN.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		for _, how in { "Victory", "TeamWipe" } do
			for _, played in { "Classic", "EveryMan" } do
				local other = if played == "Classic" then "EveryMan" else "Classic"
				local tag = string.format("%s, then %s, %s", played, other, how)
				local clients = S.round({ mode = played, map = "Clinton", players = 3 })
				local ana = clients[1]
				local answer, search = "", ""
				ana.on("LobbyStateChanged", function(payload)
					answer = payload.message or answer
				end)
				ana.on("QuickMatchState", function(payload)
					search = if payload.text ~= "" then payload.text else search
				end)
				S.ready(clients)
				S.till(function()
					return S.attr(GA.RoundState) == "InProgress"
				end, 60, "the round runs")
				S.wait(8)
				S.service("RoundService"):endRound(how)
				S.wait(3)
				answer = ""
				-- The poster's button reads the mode of the round it is about, whatever the others press.
				for _, i in { 2, 3 } do
					clients[i].fire("LeaveMatch")
					clients[i].fire("RequestMode", other)
				end
				S.wait(1)
				S.expect(S.attr(GA.Mode) == played, "%s: the poster would ask for %s", tag, S.attr(GA.Mode))
				ana.fire("LeaveMatch")
				ana.fire("RequestMode", played)
				S.wait(2)
				local said = if played == "Classic" then answer else search
				S.log("%s: reads '%s'", tag, said)
				S.expect(
					string.find(
						string.upper(said),
						if other == "EveryMan" then "STARTING EVERY MAN" else "CLASSIC STARTS HERE",
						1,
						true
					) ~= nil,
					"%s: it does not say what comes instead ('%s')",
					tag,
					said
				)
				S.till(function()
					local state = S.attr(GA.RoundState)
					return S.attr(GA.Mode) == other and (state == "Starting" or state == "InProgress")
				end, 90, "what it said does start")
				S.restart()
			end
		end
	end,
}
