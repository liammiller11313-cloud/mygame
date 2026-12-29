--[[
	words_off — CalloutConfig.ByTheRules = false: the lines and the clocks of the message wheel are alpha 80c's. For a copy
	of the tree in which it is off, and for 80c itself; with the rules on it has nothing to look at and says so.
]]

return {
	seconds = 200,
	run = function(S)
		local CalloutConfig = S.lib("Config/CalloutConfig")
		if CalloutConfig.ByTheRules then
			S.log("the rules are on in this tree: nothing to see here")
			return
		end
		local wanted = {
			"HELP!",
			"LET'S GO!",
			"AMMO HERE!",
			"THANKS!",
			"RELOADING!",
			"WAIT!",
			"I NEED HEALING!",
			"YES!",
		}
		for index, label in wanted do
			S.expect(CalloutConfig.Phrases[index].label == label, "line %d", index)
		end
		S.expect(CalloutConfig.line("Item", "MEDKIT") == "MEDKIT here!", "a ping")
		S.expect(CalloutConfig.line("InTrouble", "NICK") == "Help NICK!", "a ping on a friend")
		local plain, asked = S.E.filter, 0
		S.E.filter = function(text)
			asked += 1
			return plain(text)
		end
		local clients = S.round({ map = "Clinton", players = 2 })
		S.ready(clients)
		asked = 0
		local said = {}
		clients[2].on("Callout", function(payload)
			if payload.phrase then
				table.insert(said, S.now())
			end
		end)
		local from = S.now()
		while S.now() - from < 14 do
			clients[1].fire("SendCallout", 1)
			S.wait(0.05)
		end
		S.expect(#said == 5, "%d lines in 14 s, and not five", #said)
		S.expect(#said >= 2 and said[2] - said[1] < 1.8, "the second came late")
		S.expect(asked == 0, "the filter was asked %d times", asked)
	end,
}
