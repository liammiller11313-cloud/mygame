--[[
	special_four — four players with the Lamplighter and the Fourth of July at once, on the real client with the real
	server. boot=0.

	Three of them stand before Ana and beside her, and all shoot what they have for half a minute. What there is on
	the screen of it at the worst moment: flames, stars, rockets, lights, emitters and parts. A friend's lantern burns, swings, dims with what is left in it and is dark while the bottle is off, and is lit
	by at most 4 lights (1 on a weak device). Then somebody leaves, somebody dies and the round ends, and of all of it
	nothing is left.
]]

local round = loadchunk(readfile(CFG.rig .. "/wire/special.luau"), "=special")()(
	E,
	CFG,
	{ others = { "Ben", "Cleo", "Dan" } }
)
Registry = round.registry
local Attributes = require(moduleAt("shared/Net/Attributes"))
local Carriers = require(moduleAt("client/Effects/SpecialCarriers"))
local Players = game:GetService("Players")
local Flames, Fireworks = Registry.find("LampFlames"), Registry.find("Fireworks")
local LA = Attributes.Loadout
local ben, cleo, dan = table.unpack(round.others)
local slow = DEVICE.touch == true
local V = vector.create
local Frame = round.server.G.core.T.CFrame -- the server's, for its own bodies
local G

round.ground(function(g)
	G = g
	g.part("Wall", V(1, 30, 90), V(40.5, 15, 0))
	g.stand(round.live.ana, V(0, 0, 0))
	g.stand(ben, V(12, 0, -7))
	g.stand(cleo, V(12, 0, 7))
	g.stand(dan, V(6, 0, -12))
	g.hand(ben, "Lamplighter")
	g.hand(cleo, "FourthOfJuly")
	g.hand(dan, "Lamplighter")
end)
round.give("Lamplighter")
run(1.5)
local other = {}
for _, player in Players:GetPlayers() do
	other[player.Name] = player
end
local function reading(c): (boolean, number, number, number)
	return Carriers.reading(other[c.player.Name])
end

-- ── a friend's lantern ──────────────────────────────────────────────────────

local there, _, level = reading(ben)
expect(there and level > 0.9, "Ben's lantern burns (%s, %.2f)", tostring(there), level)
round.picture("four_stand", { ground = true })
SHOT("four_stand")
local lit = 0
for _, thing in workspace:GetDescendants() do
	if
		thing:IsA("PointLight")
		and thing.Enabled
		and string.find(thing:GetFullName(), "FL_Carried", 1, true)
	then
		lit += 1
	end
end
expect(lit <= (if slow then 1 else 4), "friends have %d lights in their hands", lit)
local swing = 0
for i = 1, 20 do
	round.behind(function()
		ben.body():PivotTo(ben.body():GetPivot() * Frame.Angles(0, math.rad(if i < 10 then 8 else -8), 0))
		return true
	end)
	run(1 / 30)
	swing = math.max(swing, (select(2, reading(ben))))
end
expect(swing > 3, "and swings with a turn, by %.1f degrees", swing)
expect(swing < 60, "but not through the pole (%.1f)", swing)
round.ground(function(g)
	ben.body():PivotTo(Frame.lookAt(ben.root().Position, ben.root().Position + V(1, 0, 0)))
	for _ = 1, 12 do
		g.shoot(ben, V(40, 5, -9))
		round.server.wait(0.35)
	end
end)
run(0.5)
local _, _, low, blue = reading(ben)
expect(low < 0.6 and blue > 0.5, "empty it is a blue bead (%.2f, blue %.2f)", low, blue)
round.picture("four_blue", { ground = true })
round.ground(function()
	ben.reload()
end)
local dark = 1
local ends = 0
round.watch(4.5, function()
	local _, _, now = reading(ben)
	dark = math.min(dark, now)
	ends = now
end)
expect(dark < 0.1, "with the bottle off it is dark (%.2f)", dark)
expect(ends > 0.9, "and with the new one it burns (%.2f)", ends)

-- Another weapon in the middle of it: the lantern on their back is out of their hands, and no fire stays behind.
local function fires(): number
	local count = 0
	for _, part in workspace:GetDescendants() do
		if part.Name == "FL_CarriedFire" then
			count += 1
		end
	end
	return count
end
-- (Ana's own is one of them: it is on the body others see, and out of sight for as long as Ana looks out of it.)
expect(fires() == 3, "Ana, Ben and Dan have a fire each (%d)", fires())
round.ground(function(g)
	g.shoot(ben, V(40, 5, -9))
	round.server.wait(0.4)
	ben.reload()
	round.server.wait(0.9)
	ben.switch("Secondary")
end)
run(1.5)
expect(fires() == 2, "with another weapon in Ben's hands there is one less (%d)", fires())
round.ground(function()
	ben.switch("Primary")
end)
run(2)
_, _, low = reading(ben)
expect(fires() == 3 and low > 0.5, "and back in them it burns (%d, %.2f)", fires(), low)

-- ── all of them ─────────────────────────────────────────────────────────────

local most: { [string]: number } = {}
local function high(name: string, value: number)
	most[name] = math.max(most[name] or 0, value)
end
local frames = 0
local flashes, was = {}, 0
local emitted = E.emitted
local turn = 0
local function look()
	local a, b = Flames:getCounts(), Fireworks:getCounts()
	high("flames", a.flames)
	high("marks", a.scorches)
	high("stars", b.stars)
	high("rockets", b.rockets)
	high("bursts", b.bursts)
	high("lights of flames", a.lights)
	high("lights of bursts", b.lights)
	high("lights", a.lights + b.lights)
	high("emitters", a.emitters + (b.emitters or 0))
	high("parts", a.parts + b.parts)
	if b.bursts > was then
		table.insert(flashes, frames / 30)
	end
	was = b.bursts
end
-- (Whoever has none left gets more: it is about how much there can be.)
local lastFill = 0
for i = 1, 26 * 30 do
	if i % 11 == 0 then
		turn += 1
		round.behind(function()
			local c = ({ ben, cleo, dan })[turn % 3 + 1]
			local slot = c.weapon().slot
			if c.get("Loadout", slot .. "Ammo") == 0 then
				round.server.service("InventoryService"):giveWeapon(c.player, "M4A1")
				round.server.service("InventoryService"):giveWeapon(c.player, "M1911A1")
				round.server.service("InventoryService"):giveWeapon(c.player, "Lamplighter")
				round.server.service("InventoryService"):giveWeapon(c.player, "FourthOfJuly")
				c.switch(if turn % 2 == 0 then "Secondary" else "Primary")
			else
				local id = c.weapon().id
				local at = G.base + V(40, 3 + (turn * 5) % 17, (turn * 11) % 44 - 22)
				G.send(c, id, vector.normalize(at - c.eye()))
			end
			return true
		end)
	end
	if i % 24 == 0 then
		input.down(round.trigger())
	elseif i % 24 == 3 then
		input.up()
	end
	run(1 / 30)
	frames += 1
	look()
	if i == 200 or i == 430 then
		round.picture("four_shoot" .. i, { ground = true })
		SHOT("four_shoot" .. i)
	end
end
input.up()
local names = {}
for name in most do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	print(string.format("at the most: %d %s", most[name], name))
end
print(
	string.format(
		"%d particles thrown at once in %d s, %d bursts seen",
		E.emitted - emitted,
		frames / 30,
		#flashes
	)
)
expect(most.flames >= 10, "many burn (%d)", most.flames)
expect(most.flames <= 30, "but not more than 30 (%d)", most.flames)
expect(#flashes >= 3, "and %d bursts", #flashes)
expect(most["lights of flames"] <= (if slow then 4 else 8), "flames have %d lights", most["lights of flames"])
expect(most["lights of bursts"] <= 7, "rockets and bursts have %d lights", most["lights of bursts"])
expect(most.parts < 420, "all of it is %d parts", most.parts)
expect(most.emitters <= 40, "%d emitters", most.emitters)

-- ── and then nothing ────────────────────────────────────────────────────────

local function left(what: string)
	local a, b = Flames:getCounts(), Fireworks:getCounts()
	expect(
		a.flames == 0 and a.lights == 0 and a.emitters == 0,
		"%s: %d flames, %d lights, %d emitters are left",
		what,
		a.flames,
		a.lights,
		a.emitters
	)
	expect(
		b.stars == 0 and b.lights == 0 and b.rockets == 0 and b.bursts == 0,
		"%s: %d stars, %d lights, %d rockets are left",
		what,
		b.stars,
		b.lights,
		b.rockets
	)
end
-- Somebody goes with their lantern in the hand and their flames on the wall.
round.ground(function(g)
	g.hand(ben, "Lamplighter")
	g.shoot(ben, V(40, 6, 0))
	round.server.wait(0.4)
	round.server.G.leave(ben)
end)
run(1.5)
there = reading(ben)
expect(not there and fires() <= 2, "Ben's lantern has gone with them (%d fires)", fires())
-- Ana dies with the lantern in her hand and one in the air.
round.give("Lamplighter")
round.pull(0.1)
round.behind(function()
	round.server.use("checks").switch("God:off")
	round.live.ana.humanoid().Health = 0
	return true
end)
run(2.5)
local own = 0
for _, part in workspace:GetDescendants() do
	if part.Name == "FL_LanternFire" and part.Transparency < 1 then
		own += 1
	end
end
expect(own == 0, "whoever is dead has no lantern in the picture (%d)", own)
-- The round is over.
round.behind(function()
	for _, c in { round.live.ana, cleo, dan } do
		local body = c.humanoid()
		if body then
			body.Health = 0
		end
	end
	return true
end)
round.till(function()
	return workspace:GetAttribute(Attributes.Game.RoundState) ~= "InProgress"
end, 60, "the round is over")
run(3)
left("after the round")
expect(fires() == 0, "after the round %d fires are in hands", fires())
expect(Flames:getCounts().scorches == 0, "after the round %d marks are left", Flames:getCounts().scorches)
round.ended()
