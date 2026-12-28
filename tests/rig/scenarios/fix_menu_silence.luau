--[[
	fix_menu_silence — whoever has not picked a mode yet is no vote for one. Four people in the menu: with nobody deciding
	the lobby waits; one picks CAMPAIGN and that is what comes, whatever three do not say; somebody else's CLASSIC is one
	vote against it and no more; and where the only pick is one that cannot start here, it is CLASSIC as it always was.
]]

return {
	seconds = 300,
	run = function(S)
		local clients = { S.join("Ana"), S.join("Ben"), S.join("Cat"), S.join("Dan") }
		S.till(function()
			for _, c in clients do
				if not c.loaded then
					return false
				end
			end
			return true
		end, 30, "everybody has loaded")
		local ana, ben, cat = clients[1], clients[2], clients[3]
		local function lobby(): any
			return ana.last.LobbyStateChanged[1]
		end
		S.wait(6)
		S.expect(lobby().awaitingChoice == true, "nobody has decided, and it counts down")

		ana.fire("RequestMode", "Campaign")
		S.wait(2)
		S.expect(lobby().mode == "Campaign", "one of four picks CAMPAIGN and it is %s", lobby().mode)
		S.expect(lobby().pickedBy == "Ana", "picked by %s", tostring(lobby().pickedBy))

		-- One each is a tie, which stays what it is.
		ben.fire("RequestMode", "Classic")
		S.wait(2)
		S.expect(lobby().mode == "Campaign", "one against one is %s", lobby().mode)
		cat.fire("RequestMode", "Classic")
		S.wait(2)
		S.expect(lobby().mode == "Classic", "two against one is %s", lobby().mode)

		-- A mode for four that one person asks for, on a new server.
		S.restart()
		local eve = S.join("Eve")
		local others = { S.join("Fay"), S.join("Gus"), S.join("Hal") }
		S.till(function()
			return eve.loaded and others[1].loaded and others[2].loaded and others[3].loaded
		end, 30, "they have loaded")
		eve.fire("RequestMode", "Versus")
		S.wait(2)
		local now = eve.last.LobbyStateChanged[1]
		S.expect(now.mode == "Classic", "VERSUS for one of four is %s", now.mode)
	end,
}
