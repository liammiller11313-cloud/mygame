--[[
	bouncer_round — somebody is removed at the worst moment, and it is the same as if they had closed the game: in a
	party, in the vote for the map, in the middle of a wave, with the golden gun in their hands, and as the last one of
	the team who is alive. Everything is done twice, first by somebody who leaves and then by REMOVE, on a new server
	each time, and what is left behind has to be the same.
]]

return {
	seconds = 2500,
	config = { studio = true },
	run = function(S)
		local function evening(how: string): { [string]: any }
			local seen: { [string]: any } = {}
			local checks, B = S.use("checks"), S.use("bouncer_lib")
			local Attributes = S.lib("Net/Attributes")
			local GA, PICKUP = Attributes.Game, Attributes.Pickup
			local tags = S.G.services.CollectionService
			local owner = B.owner()
			local ana, ben, cat, dan = S.join("Ana"), S.join("Ben"), S.join("Cat"), S.join("Dan")
			local eve = S.join("Eve")
			S.wait(3)
			local function goes(c)
				if how == "leaves" then
					S.leave(c)
				else
					local done = B.act(owner, { what = "Remove", id = c.userId }, "Done")
					S.expect(done and done.ok, "%s was not removed", c.name)
				end
				S.wait(1)
				S.expect(c.gone and c.player.Parent == nil, "%s is still here", c.name)
			end

			-- ── in a party ──
			eve.fire("PartyInvite", ana.userId, "Classic")
			S.wait(0.5)
			ana.fire("PartyRespond", true)
			S.wait(1)
			S.expect(ana.last.PartyState and ana.last.PartyState[1].inParty, "Ana is in Eve's party")
			goes(eve)
			seen.party = ana.last.PartyState[1].inParty
			seen.partyOf = #ana.last.PartyState[1].members

			-- ── in the vote ──
			local five = { owner, ana, ben, cat, dan }
			for _, c in five do
				c.fire("RequestMode", "Classic")
			end
			S.till(function()
				return (owner.count.MapVoteStarted or 0) > 0 and (cat.count.MapVoteStarted or 0) > 0
			end, 60, "the vote")
			local id = owner.last.MapVoteStarted[1].options[1].id
			local other = owner.last.MapVoteStarted[1].options[2].id
			dan.fire("CastMapVote", other)
			S.wait(0.5)
			goes(dan)
			owner.fire("CastMapVote", id)
			S.wait(0.5)
			local tally = owner.last.MapVoteUpdated[1]
			seen.votes = string.format(
				"%s for one, %s for the other, of %d",
				tostring(tally.tally[id]),
				tostring(tally.tally[other]),
				tally.voters
			)
			local four = { owner, ana, ben, cat }
			for _, c in { ana, ben, cat } do
				c.fire("CastMapVote", id)
			end
			S.till(function()
				return S.attr(GA.RoundState) ~= "Lobby"
			end, 120, "the round")
			S.till(function()
				return owner.root() and ana.root() and ben.root() and cat.root()
			end, 60, "their bodies")
			seen.map = S.attr(GA.CurrentMap) == id
			S.ready(four)
			S.till(function()
				return S.attr(GA.WavePhase) == "Active"
			end, 120, "the first wave")

			-- ── with the golden gun, in the middle of a wave ──
			S.expect(checks.switch("God:on"))
			S.expect(checks.switch("Gold:here"))
			local function golden(text: any): boolean
				return typeof(text) == "string" and string.find(text, "Paint=Gold", 1, true) ~= nil
			end
			local function lying()
				for _, pickup in tags:GetTagged(Attributes.PickupTag) do
					if pickup:IsDescendantOf(S.world()) and golden(pickup:GetAttribute(PICKUP.Build)) then
						return pickup
					end
				end
				return nil
			end
			local gun = lying()
			ana.place(gun:GetPivot().Position + vector.create(2, 1, 0))
			S.wait(0.3)
			ana.fire("BeginInteract", gun)
			S.wait(0.5)
			S.expect(golden(ana.get("Loadout", "PrimaryBuild")), "Ana has the golden gun")
			local at = ana.root().Position
			goes(ana)
			gun = lying()
			seen.gold = gun ~= nil and vector.magnitude(gun:GetPivot().Position - at) < 8
			seen.body = S.world():FindFirstChild("Ana") == nil
			seen.running = S.attr(GA.RoundState)

			-- ── the last one who is up ──
			S.expect(checks.switch("God:off"))
			S.expect(checks.switch("Calm:on"))
			local survivors = S.service("SurvivorService")
			for _, c in { owner, ben } do
				for _ = 1, 4 do
					survivors:damage(c.player, 1000, { damageType = "Test" })
					S.wait(0.4)
				end
				if c.state() ~= "Dead" then
					survivors:kill(c.player, { damageType = "Environment" })
				end
			end
			S.wait(1)
			seen.before = S.attr(GA.RoundState)
			goes(cat)
			local start = S.now()
			S.till(function()
				return S.attr(GA.RoundState) ~= "InProgress"
			end, 60, "the round is over with nobody alive")
			seen.ended = math.floor((S.now() - start) / 3)
			S.till(function()
				return S.attr(GA.RoundState) == "Lobby"
			end, 90, "and the menu comes")
			seen.here = #S.G.services.Players:GetPlayers()
			-- Whoever left may come back, whoever was removed may not.
			local back = S.join("Cat")
			S.wait(2)
			S.expect(
				back.gone == (how == "is removed"),
				"%s: Cat comes back: %s",
				how,
				tostring(not back.gone)
			)
			if how == "is removed" then
				S.leave(ben)
				S.leave(owner)
				S.wait(1)
				S.expect(#S.G.services.Players:GetPlayers() == 0, "nobody is left on the server")
			end
			return seen
		end

		local left = evening("leaves")
		S.restart()
		local removed = evening("is removed")
		for name, value in left do
			S.log("%-8s %s / %s", name, tostring(value), tostring(removed[name]))
			S.expect(
				removed[name] == value,
				"%s: %s after leaving, %s after REMOVE",
				name,
				tostring(value),
				tostring(removed[name])
			)
		end
		S.expect(
			left.gold and left.body and left.running == "InProgress" and left.before == "InProgress",
			"the evening is not what it was meant to be"
		)
	end,
}
