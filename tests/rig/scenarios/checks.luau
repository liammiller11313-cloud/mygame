--[[
	checks — what must hold in every round, whoever plays it and however it ends. A library for the scenarios of whole
	rounds, no scenario itself:

	    local checks = S.use("checks")
	    local books = checks.books(clients)     -- before the round: who has how much
	    local watch = checks.watch(clients)     -- from now on: nobody held by the dead, nothing dead that walks …
	    …
	    watch.stop()
	    books.check(won)                         -- the pay came once, and is what the kills and the waves were worth
	    checks.menu(clients)                     -- everybody is back in the menu, and the server is an empty lobby
]]

return function(S: any)
	local C = {}
	local clock = S.G.core.S
	local GA = S.lib("Net/Attributes").Game

	local UP = { Healthy = true, Hurt = true }

	-- ── the money ───────────────────────────────────────────────────────────

	--[[
		A second set of books beside the game's. What each kill is worth is asked of EconomyConfig, whom it belongs to
		of the infected's own death signal; `check` then holds the payout's card and the balance against it. Only for
		one round, and for players who do not buy anything in it.
	]]
	function C.books(clients: { any }): any
		local Economy = S.lib("Config/EconomyConfig")
		local profiles = S.service("ProfileService")
		local director = S.service("DirectorService")
		-- Older trees have neither.
		local function maybe(name: string): any
			local ok, config = pcall(S.lib, name)
			return if ok then config else nil
		end
		local Hardness, Classic = maybe("Config/HardnessConfig"), maybe("Config/ClassicConfig")
		local work = Classic and Classic.Jobs
		local jobs = if work then (work.Pay or work.Dollars or 60) * #(work.After or { 1, 2, 3 }) else 0
		local rows = {}
		for _, c in clients do
			S.till(function()
				return c.gone or profiles:isReady(c.player)
			end, 40, c.name .. "'s profile is there")
			local row =
				{ dollars = profiles:getDollars(c.player), kills = 0, late = 0, cards = 0, card = nil :: any }
			rows[c.player] = row
			row.first = (profiles:getLifetime(c.player).rounds or 0) == 0
			c.on("RoundPayout", function(payload)
				row.cards += 1
				row.card = payload
				row.win = if Hardness then Hardness.current().win else nil
			end)
		end
		local open = true
		S.service("InfectedService").died:connect(function(_, kind, ctx)
			local row = ctx and rows[ctx.attacker]
			if not row or not open then
				return
			end
			local slide = S.service("SurvivorService"):isSlideKill(ctx)
			local worth = Economy.rewardForKill(kind, ctx.region == "Head", slide)
			worth = math.floor(if director:isAlone() then worth * Economy.AloneWorth else worth)
			-- What still burns after the end comes after the card was written, and pays nothing.
			local key = if S.attr(GA.RoundState) == "InProgress" then "kills" else "late"
			row[key] += worth
		end)
		local books = { rows = rows }
		--[[ `flat` is for a round whose end is not paid by the wave: Versus and EVERY MAN FOR THEMSELVES. ]]
		function books.check(won: boolean, flat: boolean?)
			S.wait(1)
			open = false
			for _, c in clients do
				local row = rows[c.player]
				if c.gone then
					continue
				end
				S.expect(row.cards == 1, "%s was paid %d times for the round", c.name, row.cards)
				local card = row.card
				if not card then
					continue
				end
				local gained = profiles:getDollars(c.player) - row.dollars
				S.expect(
					gained == card.total,
					"%s has $%d more, and the card says $%d (with $%d for what fell after it)",
					c.name,
					gained,
					card.total,
					row.late
				)
				if card.total >= Economy.MaxPerRound then
					continue
				end
				S.expect(
					card.kills == row.kills,
					"%s got $%d for kills worth $%d",
					c.name,
					card.kills,
					row.kills
				)
				if not flat then
					-- Since alpha 80a: the first match ever, how hard it was (for whoever lived through it), and the radio's jobs.
					local extra = if card.night then card.night.extra else 0
					if extra ~= 0 or (won and row.win and row.win < 1) then
						S.expect(
							won
								and extra
									== math.floor(Economy.VictoryBonus * (row.win or 1) + 0.5) - Economy.VictoryBonus,
							"%s got $%d for how hard it was; a win is worth %s times as much there",
							c.name,
							extra,
							tostring(row.win)
						)
					end
					local least = (if won then Economy.VictoryBonus else Economy.DefeatBonus)
						+ Economy.WaveBonus * card.waves
						+ extra
						+ (if row.first then Economy.FirstMatchPay or 0 else 0)
					local most = least
						+ Economy.RescuesPaid * Economy.RescueReward
						+ (if won then Economy.TeamBonus else 0)
						+ jobs
						-- The first tower's fuse, connected without a mistake.
						+ (if S.attr(GA.Mode) == "Campaign" then Economy.CleanFuseBonus else 0)
					S.expect(
						card.bonus >= least and card.bonus <= most,
						"%s got a bonus of $%d; it is from $%d to $%d",
						c.name,
						card.bonus,
						least,
						most
					)
				end
			end
		end
		return books
	end

	-- ── while it runs ───────────────────────────────────────────────────────

	--[[
		Looks at the round twice a second. Each thing is said once: a held survivor whose holder is dead or gone, an
		infected without health that is not dead, a round that goes on over a team that is down, a wave that is not over
		at its own end, a clock that stands still.
	]]
	function C.watch(clients: { any }): any
		local watch = { on = true, waves = 0 }
		local said, since = {}, {} :: { [any]: number }
		local survivors, infected = S.service("SurvivorService"), S.service("InfectedService")
		-- `bad` for longer than `seconds` in a row is a fault, and named once.
		local function hold(key: any, bad: boolean, seconds: number, format: string, ...)
			if not bad then
				since[key] = nil
				return
			end
			since[key] = since[key] or clock.now
			if clock.now - since[key] > seconds and not said[key] then
				said[key] = true
				S.expect(false, format, ...)
			end
		end
		clock.task.spawn(function()
			while watch.on do
				clock.sleep(0.5)
				if S.attr(GA.RoundState) ~= "InProgress" then
					table.clear(since)
					continue
				end
				local mode, phase = S.attr(GA.Mode), S.attr(GA.WavePhase)
				local up, inIt = 0, 0
				for _, c in clients do
					if c.gone then
						continue
					end
					local state = c.state()
					if state ~= "Spectating" and c.attr("FL_VersusRole") ~= "Infected" then
						inIt += 1
						-- Held is not lost: a friend can come, or they tear free.
						if UP[state] or state == "Pinned" then
							up += 1
						end
					end
					local by = state == "Pinned" and survivors:getPinnedBy(c.player) or nil
					hold(
						c.name,
						state == "Pinned"
							and (not by or not by.Parent or by:GetAttribute("FL_IsDead") == true),
						3,
						"%s is held by nobody who lives",
						c.name
					)
				end
				hold("down", up == 0 and inIt > 0, 20, "nobody is up and the round goes on")
				for _, model in infected:getAlive() do
					hold(
						model,
						(model:GetAttribute("FL_Health") or 1) <= 0,
						3,
						"a %s without health is not dead",
						tostring(model:GetAttribute("FL_Kind"))
					)
				end
				local ends = S.attr(GA.WaveEndsAt) or 0
				local late = S.world():GetServerTimeNow() - ends
				hold(
					"late",
					mode ~= "Campaign"
						and ends > 0
						and (phase == "Active" or phase == "Breather")
						and late > 0,
					15,
					"wave %s (%s) is not over at its end",
					tostring(S.attr(GA.WaveIndex)),
					tostring(phase)
				)
				watch.waves = math.max(watch.waves, S.attr(GA.WaveIndex) or 0)
			end
		end)
		function watch.stop()
			watch.on = false
		end
		return watch
	end

	--[[
		Somebody who keeps the team going: the server heals who is hurt, helps up who is down and brings back who is dead.
		For the scenarios that are about the way to the end and not about getting there. Returns the way to end it.
	]]
	function C.help(clients: { any }): () -> ()
		local on = true
		local survivors = S.service("SurvivorService")
		clock.task.spawn(function()
			while on do
				clock.sleep(0.5)
				if S.attr(GA.RoundState) ~= "InProgress" then
					continue
				end
				for _, c in clients do
					if c.gone then
						continue
					end
					local state = c.state()
					if state == "Incapacitated" or state == "LedgeHanging" then
						survivors:revive(c.player, nil)
					elseif UP[state] then
						survivors:heal(c.player, 25, false, nil)
					elseif state == "Dead" then
						survivors:spawnSurvivor(c.player)
					end
				end
			end
		end)
		return function()
			on = false
		end
	end

	-- ── the switches of a tester ────────────────────────────────────────────

	--[[
		Sets one of the two Workspace attributes a tester in Studio uses (Round/TestSwitches; the scenario needs
		`config = { studio = true }`), and gives back whether the game took it, and the line it answered with.
	]]
	local function ask(attribute: string, value: string, no: { string }): (boolean, string)
		local from = S.now()
		S.attr(attribute, value)
		local line
		for _ = 1, 40 do
			S.wait(0)
			line = S.printed(string.format("%s %q", attribute, value), from)
			if line then
				break
			end
		end
		line = line or "no answer"
		for _, word in no do
			if string.find(line, word, 1, true) then
				return false, line
			end
		end
		return line ~= "no answer", line
	end
	function C.switch(value: string): (boolean, string)
		return ask("FL_DebugTest", value, { "refused" })
	end
	function C.event(id: string): (boolean, string)
		return ask("FL_DebugEvent", id, { "not started", "declined", "missing", "threw", "refused" })
	end

	--[[ `c` shoots at `body` until it is dead, with ammunition that does not run out, and is put where it has it in
	     sight whenever it has not. Says how long it took, or nil. ]]
	function C.slay(c: any, body: any, seconds: number): number?
		local from = clock.now
		local inventory = S.service("InventoryService")
		c.fire("SwitchSlot", "Primary")
		local blind, turn = 0, 0
		while clock.now < from + seconds do
			if not body.Parent or body:GetAttribute("FL_IsDead") then
				return clock.now - from
			end
			if (c.get("Loadout", "PrimaryReserve") or 0) < 60 then
				inventory:restock(c.player, "Primary")
			end
			local spot = body:GetPivot().Position
			local root = c.root()
			if root and vector.magnitude(root.Position - spot) < 45 and S.K.sees(c, spot) then
				blind = 0
				c.shoot(body)
			else
				blind += 1
				if blind > 6 then
					turn += 1
					c.place(
						vector.create(spot.x + 12 * math.cos(turn), spot.y - 3, spot.z + 12 * math.sin(turn))
					)
				end
			end
			clock.sleep(0.05)
		end
		return nil
	end

	-- ── after it ────────────────────────────────────────────────────────────

	--[[
		The way back: everybody is in the main menu without a body, the server is a lobby with nothing alive in it, and
		stays one, because nobody has asked for another round. `leave`: they press LEAVE MATCH themselves, as after a
		won Classic round, which would go on to the next map; "left": they have pressed it already.
	]]
	local sentBefore: { [any]: number } = {} -- [client] = how often the server had sent it to the menu by the last C.menu
	function C.menu(clients: { any }, leave: (boolean | string)?)
		if leave == true then
			for _, c in clients do
				c.fire("LeaveMatch")
			end
		end
		S.till(function()
			for _, c in clients do
				if not c.gone and c.attr("FL_LeftMatch") ~= true then
					return false
				end
			end
			return true
		end, 60, "everybody is back in the menu")
		-- The flag alone is not enough: the poster only comes down, and the menu only opens, when the screen is told.
		for _, c in clients do
			local sent = c.count.ReturnToMenu or 0
			S.expect(
				leave or c.gone or sent > (sentBefore[c] or 0),
				"%s is out of the match and the screen was never told to open the menu",
				c.name
			)
			sentBefore[c] = sent
		end
		S.till(function()
			return S.attr(GA.RoundState) == "Lobby"
		end, 60, "the server is a lobby again")
		S.wait(25)
		S.expect(S.attr(GA.RoundState) == "Lobby", "a round started that nobody asked for")
		for _, c in clients do
			if not c.gone then
				S.expect(c.body() == nil, "%s stands in the empty lobby", c.name)
			end
		end
		local alive = S.service("InfectedService"):getCount()
		S.expect(alive == 0, "%d infected are left in the lobby", alive)
		S.expect(
			(S.attr(GA.EventId) or "") == "",
			"the event %s goes on in the lobby",
			tostring(S.attr(GA.EventId))
		)
		S.expect(S.attr(GA.Paused) ~= true, "the lobby is paused")
	end

	return C
end
