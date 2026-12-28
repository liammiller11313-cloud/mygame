--[[
	fix_near_nowhere — a round of bots in the Backrooms, eight on DEVIL unless it is asked for otherwise (map= players=
	difficulty= mode= skill=), whom nothing can hurt (god=0: it can), and what became of everything the Director wanted to put down: how many searches found no
	place, for whom, by which rule, and how many of those were lost. A special, or one of a panic, is asked for once, and
	has to come all the same; what the horde is short of is asked for again by itself.
]]

return {
	seconds = 3000,
	config = { studio = true },
	run = function(S)
		local bots = S.use("bots")
		local director = S.service("DirectorService")
		local searches, starved, reasons, options = 0, {}, {}, {}
		local place = director._placeFor
		director._placeFor = function(self, request, now)
			local at, why = place(self, request, now)
			searches += 1
			if not at then
				local source = tostring(request.source)
				starved[source] = (starved[source] or 0) + 1
				local kind = source
					.. (if request.anchor then " anchored " .. tostring(request.radius) else "")
					.. (if request.flank then " flank" else "")
					.. " "
					.. tostring(request.kind)
				options[kind] = (options[kind] or 0) + 1
				local short = string.gsub(string.match(why or "", "%((.-);") or tostring(why), "%d+ ", "")
				reasons[short] = (reasons[short] or 0) + 1
			end
			return at, why
		end
		local asked, came = {}, {}
		local enqueue = director._enqueue
		director._enqueue = function(self, source, kind, ...)
			local ok = enqueue(self, source, kind, ...)
			asked[tostring(source)] = (asked[tostring(source)] or 0) + 1
			return ok
		end
		-- Lost: no place, and not in the queue again.
		local lost, once = 0, 0
		local drain = director._drainQueue
		director._drainQueue = function(self, now)
			local before, queued = self._starved, {}
			for _, source in { "panic", "event", "special" } do
				queued[source] = self:_queuedCount(source)
			end
			local spawned = self._waveSpawned
			drain(self, now)
			local gone = self._starved - before
			if gone > 0 then
				lost += gone
				local fewer = 0
				for source, count in queued do
					fewer += count - self:_queuedCount(source)
				end
				once += math.clamp(fewer - (self._waveSpawned - spawned), 0, gone)
			end
		end
		local r = bots.playRound({
			map = S.opt("map", "Backrooms"),
			mode = S.opt("mode", "Classic"),
			players = S.opt("players", 8),
			skill = S.opt("skill", 0.7),
			difficulty = S.opt("difficulty", "Devil"),
			played = 5,
			limit = 1500,
			started = function()
				if S.opt("god", 1) == 1 then
					S.use("checks").switch("God:on")
				end
			end,
		})
		S.log("%s in wave %d after %.1f min, %d at once", r.outcome, r.wave, r.minutes, r.most)
		local function say(title, from)
			local list = {}
			for key, count in from do
				table.insert(list, { key, count })
			end
			table.sort(list, function(a, b)
				return a[2] > b[2]
			end)
			for i = 1, math.min(#list, 12) do
				S.log("%s %5d  %s", title, list[i][2], list[i][1])
			end
		end
		S.log("%d searches", searches)
		S.log("%d lost for good, %d of them asked for once", lost, once)
		say("asked", asked)
		say("no place", starved)
		say("no place for", options)
		say("because", reasons)
		S.expect(once <= S.opt("most", 1), "%d that are asked for once had nowhere to go and were lost", once)
	end,
}
