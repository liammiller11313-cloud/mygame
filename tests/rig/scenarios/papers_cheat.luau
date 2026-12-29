--[[
	papers_cheat — "The cheat" of docs/PLAYTEST_ALPHA_80D.md as it is written there: 200 studs to the side, by a line typed into a
	client's command bar. Whoever types stands still and sends nothing, and that is what a dead line looks like: a body that
	stood for ten seconds may have walked that far (MoveWatch's `tooFar`), so nothing is noted, and that is right. So the
	line in the document waits eight seconds, and in them the player aims and lets go again and again. Then their line is
	known to be alive, the jump is noticed, and with Watch:act they are back where they stood.
]]

return {
	seconds = 400,
	config = { studio = true },
	run = function(S)
		local L = S.use("watch_lib")
		local checks = S.use("checks")
		local T = S.G.core.T
		local V, CF = T.Vector3, T.CFrame
		local clients = S.round({ map = S.opt("map", "Clinton"), players = 2 })
		S.ready(clients)
		local ana = clients[1]
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(8)
		local open = L.open(ana.root().Position, 60)

		local function there()
			ana.body():PivotTo(CF.new(open))
			ana.stand()
			L.watch:excuse(ana.player, 0.1, "a test")
			S.wait(2.5)
			ana.walkTo(open + V.new(8, -3, 0), 3)
			ana.stand()
			S.wait(15)
		end
		-- By hand: two presses of the right mouse button a second.
		local function aims()
			for turn = 1, 20 do
				ana.fire("SetAimState", turn % 2 == 1)
				S.wait(0.25)
			end
		end
		local function jump()
			table.clear(L.notes)
			ana.body():PivotTo(CF.new(ana.root().Position + V.new(200, 0, 0)))
			S.wait(0.5)
		end

		there()
		jump()
		S.expect(L.count("Far") == 0, "15 seconds of typing are enough to have walked there")

		there()
		aims()
		jump()
		S.expect(L.count("Far") == 1, "with a hand on the mouse it is noticed: %d", L.count("Far"))

		S.expect(checks.switch("Watch:act"))
		there()
		aims()
		local from = ana.root().Position
		jump()
		S.expect(L.count("Far") == 1, "and with Watch:act: %d", L.count("Far"))
		S.wait(1)
		local off = (ana.root().Position - from).Magnitude
		S.expect(off < 7, "back where they stood, %.0f studs off", off)
		S.expect(checks.switch("Watch:on"))
	end,
}
