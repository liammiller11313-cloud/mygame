--[[
	specials — every special infected and every boss, one at a time, put down by the tester's switch (Special:<kind>) in
	front of a survivor who does nothing. Each has to do somebody harm within half a minute, those that hold somebody
	have to hold; then a friend shoots it, it has to die of that, and whoever it held has to be free. At the end the
	common infected, shot in one part of the body only.
]]

local HOLDS = { Jockey = true, Charger = true, Tongue = true, Hunter = true }

return {
	seconds = 3000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local clients = S.round({ map = S.opt("map", "Clinton"), players = 2, difficulty = "Easy" })
		S.ready(clients)
		local infected, survivors = S.service("InfectedService"), S.service("SurvivorService")
		local victim, friend = clients[1], clients[2]
		local at = vector.create
		S.expect(checks.switch("Calm:on"))
		-- The bosses have a minute of life by plan. How long they last is the bench's business, not this one's.
		S.expect(checks.switch("TankHealth:30"))
		local kinds = {}
		for id, definition in S.lib("Config/InfectedConfig").all() do
			if definition.isSpecial then
				table.insert(kinds, id)
			end
		end
		table.sort(kinds)
		S.expect(#kinds >= 8, "there are only %d kinds of specials", #kinds)
		for _, kind in kinds do
			if S.opt("kind", kind) ~= kind then
				continue
			end
			checks.switch("God:off")
			infected:despawnAll()
			for _, c in clients do
				survivors:clearPinned(c.player)
				survivors:spawnSurvivor(c.player)
			end
			S.wait(2)
			-- Out on the open street, the friend to the side, out of reach at first.
			victim.place(at(-200, 0.2, 0))
			friend.place(at(-200, 0.2, 70))
			S.wait(1)
			local took, line = checks.switch("Special:" .. kind)
			S.expect(took, "%s was not put down: %s", kind, line)
			local body = infected:getAlive(kind)[1]
			if not body then
				S.expect(false, "there is no %s", kind)
				continue
			end
			if kind == "Witch" then
				-- She sits until somebody disturbs her.
				S.wait(1)
				friend.fire("SwitchSlot", "Primary")
				for _ = 1, 100 do
					if not infected:isDormant(body) or body:GetAttribute("FL_IsDead") then
						break
					end
					victim.shoot(body)
					S.wait(0.05)
				end
				S.expect(not infected:isDormant(body), "a Witch who is shot at sits on")
			else
				-- They come from farther off than the switch puts them, and need a moment before their first leap.
				victim.place(at(-200, 0.2, 24))
			end
			local from, held, hurt = S.now(), false, nil
			local start, low = {}, 100
			for _, c in clients do
				start[c] = c.get("Player", "Health")
			end
			local steps = 0
			while S.now() < from + 30 do
				S.wait(0.1)
				-- Nobody lets himself be clawed standing still: those that leap need room to do it.
				if HOLDS[kind] and not held and S.now() > from + 7 * (steps + 1) then
					steps += 1
					victim.place(at(-200, 0.2, if steps % 2 == 1 then -24 else 24))
				end
				for _, c in clients do
					local state = c.state()
					held = held or state == "Pinned"
					local health = c.get("Player", "Health")
					low = math.min(low, health)
					if
						(health < start[c] - 0.5 or state == "Incapacitated" or state == "Dead") and not hurt
					then
						hurt = S.now() - from
					end
				end
				if hurt and (held or not HOLDS[kind]) then
					break
				end
			end
			S.expect(hurt ~= nil, "%s did no harm in 30 s", kind)
			if HOLDS[kind] then
				S.expect(held, "%s never had hold of a survivor", kind)
			end
			-- And now it is shot, from a place where the friend sees it.
			checks.switch("God:on")
			local spot = body:GetPivot().Position
			friend.place(at(spot.x - 14, 0.2, spot.z + 14))
			S.wait(0.3)
			local wasHeld = victim.state() == "Pinned" or friend.state() == "Pinned"
			local lasted = checks.slay(friend, body, 150)
			S.log(
				"%s: first harm after %s s, health down to %.0f%s; shot dead in %s s",
				kind,
				if hurt then string.format("%.1f", hurt) else "-",
				low,
				if held then ", held" else "",
				if lasted then string.format("%.1f", lasted) else "-"
			)
			S.expect(lasted ~= nil, "%s cannot be shot dead in 150 s", kind)
			if lasted then
				S.wait(2)
				for _, c in clients do
					S.expect(c.state() ~= "Pinned", "%s is still held although the %s is dead", c.name, kind)
				end
				if HOLDS[kind] then
					S.expect(wasHeld or held, "the %s held nobody", kind)
				end
				S.till(function()
					for _, one in infected:getAlive(kind) do
						if one == body then
							return false
						end
					end
					return true
				end, 5, "the dead " .. kind .. " is off the list of the living")
			end
		end
		-- And the ones there are most of: each part of the body alone is enough to kill one.
		if S.opt("kind", "Common") == "Common" then
			checks.switch("God:on")
			for _, part in { "Head", "UpperTorso", "LeftUpperArm", "RightUpperLeg" } do
				infected:despawnAll()
				friend.place(at(-200, 0.2, 0))
				victim.place(at(-200, 0.2, 40))
				S.wait(0.5)
				-- The tester's quiet keeps them away too: it is off for as long as it takes to put one down.
				checks.switch("Calm:off")
				local one = infected:spawn("Common", at(-192, 0.5, 0), nil, nil)
				S.expect(one ~= nil, "no Common was put down")
				friend.aim, friend.sway = part, 0 -- a steady hand: a stray bullet in the chest would do the killing
				local lasted = one and checks.slay(friend, one, 20)
				S.log("Common, shot in the %s: %s s", part, tostring(lasted))
				S.expect(lasted ~= nil, "a Common shot in the %s does not die in 20 s", part)
				checks.switch("Calm:on")
			end
			friend.aim, friend.sway = nil, nil
		end
		checks.switch("God:off")
		checks.switch("Calm:off")
		checks.switch("EndRound:wipe")
		checks.menu(clients)
	end,
}
