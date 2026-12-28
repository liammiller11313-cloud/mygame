--[[
	specials — every special infected and every boss, one at a time, put down 35 studs (the Tongue 90) from a survivor who does nothing:
	each has to reach them and do them harm within half a minute, and those that hold somebody have to hold.
]]

local HOLDS = { Jockey = true, Charger = true, Tongue = true }
local FROM = { Tongue = 90 } -- nearer than 22 studs it only claws

return {
	seconds = 1200,
	run = function(S)
		local clients = S.round({ map = S.opt("map", "Clinton"), players = 2, difficulty = "Easy" })
		S.ready(clients)
		local infected, survivors = S.service("InfectedService"), S.service("SurvivorService")
		local victim, friend = clients[1], clients[2]
		local at = vector.create
		for _, kind in
			{
				"Hunter",
				"Jockey",
				"Charger",
				"Tongue",
				"Boomer",
				"Spitter",
				"Tank",
				"Witch",
				"Metallic",
				"BacteriaMonster",
			}
		do
			infected:despawnAll()
			-- A new body for each, with all its health.
			for _, c in clients do
				survivors:clearPinned(c.player)
				survivors:spawnSurvivor(c.player)
			end
			S.wait(2)
			victim.place(at(-200, 0.2, 0))
			friend.place(at(-60, 0.2, 0))
			S.wait(1)
			local body = infected:spawn(kind, at(-200 + (FROM[kind] or 35), 0.5, 0), nil, nil)
			S.expect(body ~= nil, "%s was not spawned", kind)
			if kind == "Witch" and body then
				S.service("DamageService"):applyDamage(body, 1, {
					attacker = victim.player,
					damageType = "Bullet",
					region = "Torso",
					hitPosition = body:GetPivot().Position,
					hitNormal = at(0, 1, 0),
					direction = at(1, 0, 0),
					distance = 35,
					piercedCount = 0,
					isFriendlyFire = false,
				})
			end
			local from, held, hurt = S.now(), false, nil
			local start = victim.get("Player", "Health")
			local low = start
			while S.now() < from + 30 do
				S.wait(0.1)
				local state = victim.state()
				held = held or state == "Pinned"
				low = math.min(low, victim.get("Player", "Health"))
				if low < start - 0.5 and not hurt then
					hurt = S.now() - from
				end
				if state == "Dead" or state == "Incapacitated" then
					break
				end
			end
			S.log(
				"%s: first harm after %s s, health down to %.0f%s",
				kind,
				if hurt then string.format("%.1f", hurt) else "-",
				low,
				if held then ", held" else ""
			)
			S.expect(hurt ~= nil, "%s did no harm in 30 s", kind)
			if HOLDS[kind] then
				S.expect(held, "%s never had hold of the survivor", kind)
			end
		end
	end,
}
