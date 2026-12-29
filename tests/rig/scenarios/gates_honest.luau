--[[
	gates_honest — whole rounds in every mode by people who only play, on lines that hang: for `hang` seconds now and then
	nothing of what one of them does arrives, and then all of it at once. Not one of them may stand in the Watchbook for
	what Security/Habits, GateService and PassService look at, and nothing they pressed may be refused by the limits that
	are new.

	`mode=` and `map=` for one of them, `hang=` seconds (4), `every=` seconds from one to the next (25), `skill=` (1).
]]

return {
	seconds = 20000,
	run = function(S)
		local bots = S.use("bots")
		local KINDS = { Shots = true, Hits = true, Reach = true, Flood = true, Pass = true }
		local hang, every = S.opt("hang", 4), S.opt("every", 25)
		local rounds = {
			{ mode = "Classic", map = "Zombieville" },
			{ mode = "Campaign", map = "Clinton" },
			{ mode = "Versus", map = "Crossroads" },
			{ mode = "EveryMan", map = "Backrooms" },
		}
		local first = true
		for _, round in rounds do
			if S.opt("mode", round.mode) ~= round.mode then
				continue
			end
			if not first then
				S.restart()
			end
			first = false
			local Watchbook = S.module("Security/Watchbook")
			local Habits = S.module("Security/Habits")
			local noted, refused = 0, 0
			Watchbook.noted:connect(function(player, kind, how)
				if KINDS[kind] then
					noted += 1
					S.expect(
						false,
						"%s: %s stands in the book for %s, %.1f times",
						round.mode,
						player.Name,
						kind,
						how
					)
				end
			end)
			local mayAsk = Habits.mayAsk
			Habits.mayAsk = function(...)
				local may = mayAsk(...)
				refused += if may then 0 else 1
				return may
			end
			local over, hangs = false, 0
			local task, random = S.G.core.S.task, S.G.core.T.Random.new(S.opt("seed", 1))
			local wired: { [any]: boolean } = {}
			task.spawn(function()
				while not over do
					for _, c in S.G.clients do
						if wired[c] then
							continue
						end
						wired[c] = true
						local real = c.fire
						local held: { any }? = nil
						c.fire = function(...)
							if held then
								table.insert(held, table.pack(...))
							else
								real(...)
							end
						end
						task.spawn(function()
							while not over and not c.gone do
								S.wait(every * (0.5 + random:NextNumber()))
								held = {}
								S.wait(hang * (0.5 + random:NextNumber() * 0.5))
								local late = held or {}
								held = nil
								hangs += 1
								for _, args in late do
									real(table.unpack(args, 1, args.n))
								end
							end
						end)
					end
					S.wait(1)
				end
			end)
			local out = bots.playRound({
				mode = round.mode,
				map = S.opt("map", round.map),
				players = S.opt("players", 4),
				skill = S.opt("skill", 1),
				difficulty = "Easy",
			})
			over = true
			S.log(
				"%s on %s: %s after %.0f min, %d hangs, in the book %d, not answered %d",
				round.mode,
				S.opt("map", round.map),
				if out.won then "won" else "over",
				out.minutes or 0,
				hangs,
				noted,
				refused
			)
			S.expect(refused == 0, "%s: %d presses were not answered", round.mode, refused)
		end
	end,
}
