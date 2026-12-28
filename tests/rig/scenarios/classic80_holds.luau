--[[
	classic80_holds — work one can hold USE at (Round/WorkHolds), with a thing of the scenario's own: held to its end,
	let go of, broken by a hit, walked away from, taken up again where it was left, shared by two, and nothing for
	whoever asks from across the street, fifty times a second, or for somebody else's body.
]]

return {
	seconds = 400,
	run = function(S)
		local WorkHolds = S.module("Round/WorkHolds")
		local Attributes = S.lib("Net/Attributes")
		local survivors = S.service("SurvivorService")
		local clients = S.round({ map = "Zombieville", players = 2 })
		local ana, ben = clients[1], clients[2]

		local W = S.world()
		local tag = "FL_TestWork"
		local at = ana.root().Position
		local Vector3, new = S.G.core.T.Vector3, S.G.core.I.Instance.new
		local thing = new("Part")
		thing.Name = "TestWork"
		thing.Size = Vector3.new(2, 2, 2)
		thing.Anchored = true
		thing.CanCollide = false
		thing.Position = at + Vector3.new(4, 0, 0)
		thing:SetAttribute(Attributes.Work.Verb, "TAKE")
		thing:SetAttribute(Attributes.Work.Subject, "PLANKS")
		thing.Parent = W
		S.G.game:GetService("CollectionService"):AddTag(thing, tag)

		local log = { done = 0, stopped = 0, share = 0, last = nil }
		local allowed, kept = true, nil
		WorkHolds.offer(tag, {
			verb = "TAKE",
			can = function(player, target)
				assert(target == thing, "it is asked about something else")
				return if allowed then 2 else nil
			end,
			share = function()
				return kept or 0
			end,
			done = function(player)
				log.done += 1
				log.last = player
			end,
			stopped = function(_, _, share)
				log.stopped += 1
				log.share = share
			end,
		})
		local function progress(c)
			return c.get("Player", "ReviveProgress") or 0
		end
		local function near(c)
			c.place(thing.Position + Vector3.new(-3, 0, 0))
			S.wait(0.3)
		end

		-- To its end.
		near(ana)
		ana.fire("BeginInteract", thing)
		S.wait(1)
		local prompt = ana.last.InteractPromptChanged and ana.last.InteractPromptChanged[1]
		S.expect(
			prompt and prompt.visible and prompt.verb == "TAKE" and prompt.subject == "PLANKS",
			"the prompt says %s %s",
			tostring(prompt and prompt.verb),
			tostring(prompt and prompt.subject)
		)
		S.expect(
			prompt and math.abs(prompt.duration - 2) < 0.01,
			"it takes %s seconds",
			tostring(prompt and prompt.duration)
		)
		S.expect(log.done == 0, "done after a second of two")
		S.wait(1.4)
		S.expect(
			log.done == 1 and log.last == ana.player and log.stopped == 0,
			"%d done, %d stopped after two seconds",
			log.done,
			log.stopped
		)

		-- Let go of.
		ana.fire("BeginInteract", thing)
		S.wait(1)
		ana.fire("CancelInteract")
		S.wait(0.3)
		S.expect(log.done == 1 and log.stopped == 1, "let go of: %d done, %d stopped", log.done, log.stopped)
		S.expect(log.share > 0.3 and log.share < 0.65, "it had %.2f when it was let go", log.share)

		-- And taken up from there.
		kept = 0.75
		ana.fire("BeginInteract", thing)
		S.wait(0.85)
		S.expect(log.done == 2, "from three quarters it is done in half a second (%d done)", log.done)
		kept = nil

		-- A hit.
		ana.fire("BeginInteract", thing)
		S.wait(0.6)
		survivors:damage(ana.player, 3, S.lib("Types").newDamageContext({ damageType = "Melee" }))
		S.wait(0.3)
		S.expect(
			log.stopped == 2 and log.done == 2,
			"a hit ends it: %d stopped, %d done",
			log.stopped,
			log.done
		)
		S.wait(2)
		S.expect(log.done == 2, "and it does not go on by itself")

		-- Walked away.
		near(ana)
		ana.fire("BeginInteract", thing)
		S.wait(0.4)
		ana.place(thing.Position + Vector3.new(-40, 0, 0))
		S.wait(0.4)
		S.expect(log.stopped == 3, "walked off: %d stopped", log.stopped)

		-- Not to be done any more in the middle of it.
		near(ana)
		ana.fire("BeginInteract", thing)
		S.wait(0.5)
		allowed = false
		S.wait(0.4)
		S.expect(log.stopped == 4 and log.done == 2, "no longer to be done: %d stopped", log.stopped)
		ana.fire("BeginInteract", thing)
		S.wait(2.6)
		S.expect(log.done == 2, "and nothing begins while it is not")
		allowed = true

		-- From across the street, and fifty times a second.
		ben.place(thing.Position + Vector3.new(-60, 0, 0))
		S.wait(0.3)
		ben.fire("BeginInteract", thing)
		S.wait(2.6)
		S.expect(log.done == 2, "from sixty studs away it is not done")
		near(ben)
		for _ = 1, 60 do
			ben.fire("BeginInteract", thing)
			S.wait(0.02)
		end
		S.wait(0.2)
		S.expect(log.done == 2, "asked for sixty times it is not done any sooner")
		S.wait(2.2)
		S.expect(log.done == 3 and log.last == ben.player, "and then once (%d)", log.done)

		-- Two at one thing, who share it.
		local whole = 0
		WorkHolds.offer(tag, {
			verb = "START",
			subject = "THE GENERATOR",
			can = function()
				return if whole < 1 then 8 else nil
			end,
			share = function()
				return whole
			end,
			step = function(_, _, dt)
				whole = math.min(whole + dt / 8, 1)
				return whole
			end,
			done = function()
				log.done += 1
			end,
		})
		near(ana)
		near(ben)
		log.done = 0
		ana.fire("BeginInteract", thing)
		ben.fire("BeginInteract", thing)
		S.wait(3)
		S.expect(whole > 0.6 and whole < 0.9, "two of them have %.2f of it in three seconds", whole)
		S.wait(1.6)
		S.expect(whole >= 1 and log.done >= 1, "it is done in four (%.2f, %d done)", whole, log.done)

		-- An error in it costs nobody their round.
		S.allow("a bad plank")
		WorkHolds.offer(tag, {
			verb = "TAKE",
			can = function()
				error("a bad plank")
			end,
			done = function() end,
		})
		ana.fire("BeginInteract", thing)
		S.wait(0.5)
		S.expect(ana.state() == "Healthy", "%s is %s after an error in the work", ana.name, ana.state())

		-- One's own body, and somebody else's.
		local own = 0
		WorkHolds.offerSelf({
			verb = "NAIL",
			subject = "BOARDS UP",
			can = function()
				return 2
			end,
			done = function()
				own += 1
			end,
		})
		ana.fire("BeginInteract", ana.body())
		S.wait(2.4)
		S.expect(own == 1, "work without a thing to point at: %d done", own)
		ana.fire("BeginInteract", ben.body())
		S.wait(2.4)
		S.expect(own == 1, "nothing at somebody else's body (%d)", own)
		S.expect(progress(ana) == 0, "nothing is left on the bar (%.2f)", progress(ana))
	end,
}
