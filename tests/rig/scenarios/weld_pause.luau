--[[
	weld_pause — the pause beside what the others have built. The owner plays alone, has a turret up and a bomb out and pauses;
	somebody who was removed knocks at the door meanwhile, for longer than Roblox's slowest tablet loads: the pause holds, the
	round says nothing, and what was running has the time it had. A friend whose game is up ends the pause, is removed, and
	the pause can be had again. Then the round ends inside a pause, and the next one has nothing of it: no pause, no turret, a
	horde that walks, a watch that looks. And nobody stands in the book for any of it.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local checks, B = S.use("checks"), S.use("bouncer_lib")
		local owner = B.owner()
		local ana = S.join("Ana")
		S.wait(4)
		S.expect(B.act(owner, { what = "Remove", id = ana.userId }, "Done").ok, "Ana is removed")
		S.round({ clients = { owner }, mode = "Classic", map = "Zombieville" })
		S.ready({ owner }, 100)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 120, "the first wave")
		S.expect(checks.switch("Calm:on"))
		local profiles, infected = S.service("ProfileService"), S.service("InfectedService")
		local survivors, watch = S.service("SurvivorService"), S.service("MoveWatch")
		local tuning = S.lib("Config/AbilityConfig").get("Turret").tuning
		local tag = S.lib("Config/AbilityConfig").TurretTag
		local function paused(): boolean
			return S.attr("FL_Paused") == true
		end
		local function turrets(): number
			return #S.G.services.CollectionService:GetTagged(tag)
		end
		local function turret()
			profiles:grantAbility(owner.player, "Turret")
			S.service("AbilityService"):holdCooldown(owner.player, 1, 0)
			S.wait(0.3)
			profiles:setAbilitySlot(owner.player, 1, "Turret")
			S.wait(0.5)
			local at = owner.root().Position
			for turn = 1, 12 do
				local off = vector.create(8 * math.cos(turn), -3, 8 * math.sin(turn))
				owner.fire("RequestAbility", { slot = 1, target = at + off })
				S.wait(0.4)
				if turrets() > 0 then
					break
				end
			end
			S.expect(turrets() == 1, "no turret")
		end
		local said = 0
		owner.on("Subtitle", function(line)
			said += if string.find(tostring(line and line.text), "Ana") then 1 else 0
		end)

		turret()
		S.wait(5)
		owner.fire("SetPause", true)
		S.till(paused, 3, "alone, the pause is given")
		for _ = 1, 12 do
			local again = S.join("Ana")
			S.wait(10)
			S.expect(again.gone, "Ana is in")
			S.expect(paused(), "somebody who may not come in has ended the pause")
		end
		S.expect(said == 0, "%d lines about Ana", said)
		owner.fire("SetPause", false)
		S.wait(2)
		S.expect(turrets() == 1, "the turret ran out in %d s of a pause", 120)

		-- A friend comes in, is removed, and the pause can be had again.
		owner.fire("SetPause", true)
		S.till(paused, 3, "the second pause")
		local ben = S.join("Ben")
		S.till(function()
			return not paused()
		end, 60, "a friend whose game is up ends it")
		S.expect(B.act(owner, { what = "Remove", id = ben.userId }, "Done").ok, "Ben is removed")
		S.wait(1)
		owner.fire("SetPause", true)
		S.till(paused, 3, "alone again, the pause is given")
		S.wait(20)
		S.expect(paused(), "the third pause")
		S.expect(turrets() == 1, "the turret after three pauses")

		-- The round ends inside it.
		S.service("RoundService"):endRound("TeamWipe")
		S.wait(1)
		S.expect(not paused() and not infected:isPaused(), "the pause outlives the round")
		S.till(function()
			return S.attr("FL_RoundState") == "Lobby"
		end, 120, "the lobby")
		S.round({ clients = { owner }, mode = "Classic", map = "Zombieville" })
		S.ready({ owner }, 100)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 120, "the first wave of the next round")
		S.expect(turrets() == 0, "a turret of the last round")
		checks.switch("Calm:off")
		checks.switch("God:on")
		S.till(function()
			return #infected:getAlive() > 0
		end, 60, "a horde comes")
		turret()
		local began = S.now()
		S.till(function()
			return turrets() == 0
		end, tuning.Lifetime + 5, "the new turret goes")
		S.expect(math.abs(S.now() - began - tuning.Lifetime) < 3, "it had %.0f s", S.now() - began)
		local _, lines = watch:test("Watch", nil)
		S.expect(string.find(lines, "looked at") ~= nil, "nobody is looked at: %s", lines)
		S.expect(S.module("Security/Watchbook").of(owner.player) == nil, "in the book: %s", lines)
		S.expect(survivors:getState(owner.player) ~= nil, "a body")
		S.expect(S.errors() == 0, "%d errors", S.errors())
	end,
}
