--[[
	first_kit — what somebody in their first rounds spawns with: a medkit and pills in the first, pills in the next two,
	nothing after that; once a round, whoever dies or drops out in it; made up for when the profile comes late; nothing
	in VERSUS and in EVERY MAN FOR THEMSELVES. And one notice about it, once the wait for READY is over.
]]

local STORE = "FL_Profiles_v1"

return {
	seconds = 4000,
	run = function(S)
		local GA = S.lib("Net/Attributes").Game
		local Boards = S.lib("Config/LeaderboardConfig")
		local names = {
			[S.lib("Enums").HealthItem.Medkit] = "medkit",
			[S.lib("Enums").PillItem.PainPills] = "pills",
		}
		local said = {}
		local function has(c: any): string
			local bag = S.service("InventoryService")
			local out = {}
			for _, slot in { "Health", "Pills" } do
				local item = bag:getItem(c.player, slot)
				if item then
					table.insert(out, names[item] or item)
				end
			end
			return table.concat(out, " ")
		end
		local function comes(name: string, id: number, rounds: number?, lock: any): any
			if rounds then
				local life = Boards.blankLifetime()
				life.rounds = rounds
				S.E.poke(
					STORE,
					"player_" .. id,
					{ version = 1, dollars = 3000, lifetime = life, lock = lock }
				)
			end
			local c = S.join(name, { userId = id })
			said[name] = {}
			c.on("Notice", function(payload)
				if payload.text and string.find(payload.text, "TO START WITH", 1, true) then
					table.insert(
						said[name],
						{ text = payload.text, state = S.attr(GA.RoundState), hold = S.attr(GA.ReadyHold) }
					)
				end
			end)
			if not lock then
				S.till(function()
					return S.service("ProfileService"):isReady(c.player)
				end, 30, name .. " has a profile")
			end
			return c
		end
		local function running()
			S.till(function()
				return S.attr(GA.RoundState) == "InProgress"
			end, 200, "the round begins")
		end
		-- A round, and everybody in it with the body they play it in.
		local function begin(options: any): { any }
			local old = {}
			for _, c in options.clients do
				old[c] = c.player.Character
			end
			local clients = S.round(options)
			S.till(function()
				for _, c in clients do
					if c.player.Character == nil or c.player.Character == old[c] then
						return false
					end
				end
				return S.attr(GA.RoundState) == "Starting"
			end, 60, "everybody has a body")
			S.wait(1)
			return clients
		end
		local function over()
			S.service("RoundService"):endRound("TeamWipe")
			S.wait(3)
		end

		-- ── a team of four, by how many rounds they have ──
		local ana, ben = comes("Ana", 8000), comes("Ben", 8001, 1)
		local cat, dan = comes("Cat", 8002, 2), comes("Dan", 8003, 3)
		local clients = begin({ map = "Clinton", clients = { ana, ben, cat, dan } })
		S.expect(has(ana) == "medkit pills", "a first round has %q", has(ana))
		S.expect(
			has(ben) == "pills" and has(cat) == "pills",
			"the second has %q and the third %q",
			has(ben),
			has(cat)
		)
		S.expect(has(dan) == "", "the fourth has %q", has(dan))
		S.expect(#said.Ana == 0, "it is said before anybody is READY")
		S.ready(clients)
		running()
		S.wait(1)
		S.expect(
			#said.Ana == 1 and said.Ana[1].text == "A MEDKIT AND PILLS TO START WITH",
			"Ana was told %d times",
			#said.Ana
		)
		S.expect(
			#said.Ben == 1 and said.Ben[1].text == "PILLS TO START WITH" and #said.Cat == 1,
			"Ben was told %d times",
			#said.Ben
		)
		S.expect(#said.Dan == 0, "Dan was told")
		S.expect(said.Ana[1] and said.Ana[1].hold ~= true, "it was said during the wait")

		-- Dying and coming back gives nothing, and so does dropping out and back in.
		local survivors = S.service("SurvivorService")
		survivors:kill(ana.player, {})
		S.wait(4)
		survivors:spawnSurvivor(ana.player)
		S.till(function()
			return survivors:isAlive(ana.player)
		end, 20, "Ana is back")
		S.wait(1)
		S.expect(has(ana) == "", "after a death Ana has %q", has(ana))
		S.leave(ben)
		S.wait(5)
		ben = comes("Ben", 8001)
		S.wait(3)
		survivors:spawnSurvivor(ben.player)
		S.wait(4)
		S.expect(
			not string.find(has(ben), "medkit") and #said.Ben == 0,
			"Ben dropped out and has %q, told %d times",
			has(ben),
			#said.Ben
		)

		-- Somebody new in the middle of a round has theirs with the first body, and is told at once.
		local eve = comes("Eve", 8004)
		S.wait(2)
		survivors:spawnSurvivor(eve.player)
		S.wait(4)
		S.expect(
			has(eve) == "medkit pills" and #said.Eve == 1,
			"Eve comes late and has %q, told %d times",
			has(eve),
			#said.Eve
		)

		-- ── the next round is the next row ──
		over()
		S.expect(
			S.service("ProfileService"):getLifetime(ana.player).rounds == 1,
			"the first round is not counted"
		)
		clients = begin({ clients = { ana, ben, dan, eve } })
		S.expect(
			has(ana) == "pills" and has(dan) == "",
			"the round after has %q for Ana and %q for Dan",
			has(ana),
			has(dan)
		)
		S.ready(clients)
		running()
		over()

		-- ── EVERY MAN FOR THEMSELVES: nobody ──
		clients = begin({ mode = "EveryMan", clients = { ana, ben, eve } })
		S.expect(has(ana) == "" and has(eve) == "", "EVERY MAN gives %q and %q", has(ana), has(eve))
		S.ready(clients)
		running()
		over()
		for _, c in { ana, ben, cat, dan, eve } do
			S.leave(c)
		end
		S.restart()

		-- ── a profile that another server still has when the round begins, and one that never comes ──
		local held = { jobId = "another-server", session = "other", at = S.G.core.T.now() }
		local fox, gus = comes("Fox", 8005, 0, held), comes("Gus", 8006, 0, held)
		clients = begin({ map = "Clinton", clients = { fox, gus }, mode = "Campaign" })
		S.expect(has(fox) == "", "Fox has %q before anything is known of them", has(fox))
		local saved = S.E.peek(STORE, "player_8005")
		saved.lock = nil
		S.E.poke(STORE, "player_8005", saved)
		S.till(function()
			return S.service("ProfileService"):isReady(fox.player) or S.attr(GA.RoundState) == "InProgress"
		end, 60, "Fox's profile comes")
		S.log("it came while the round was %s", tostring(S.attr(GA.RoundState)))
		S.expect(S.attr(GA.RoundState) == "Starting", "it came too late to look at")
		S.expect(has(fox) == "medkit pills", "and Fox has %q", has(fox))
		S.expect(has(gus) == "", "Gus has %q", has(gus))
		S.ready(clients)
		running()
		saved = S.E.peek(STORE, "player_8006")
		saved.lock = nil
		S.E.poke(STORE, "player_8006", saved)
		S.till(function()
			return S.service("ProfileService"):isReady(gus.player)
		end, 60, "Gus's profile comes")
		S.wait(1)
		S.expect(has(gus) == "" and #said.Gus == 0, "in the middle of the fight Gus gets %q", has(gus))
		S.expect(#said.Fox == 1, "Fox was told %d times", #said.Fox)
	end,
}
