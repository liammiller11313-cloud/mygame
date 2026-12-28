--[[
	special_burning — the Lamplighter's flames on the real client (Effects/LampFlames), tossed by the real server: in the
	air, on a wall, on a body that runs, on one that falls, the flare gun's, thirty at once. boot=0.

	Every flame of the server's is seen as one flame where it is, it goes along with what it hangs on, it goes out with
	it, it leaves a mark on a wall and none on a body; there are never more than 8 lights (4 on a weak device), however
	many burn; and when the round's flames are gone there is nothing left. look=<folder> writes the moments down.
]]

local round =
	loadchunk(readfile(CFG.rig .. "/wire/special.luau"), "=special")()(E, CFG, { others = { "Ben" } })
Registry = round.registry
local Attributes = require(moduleAt("shared/Net/Attributes"))
local Tags = game:GetService("CollectionService")
local Flames = Registry.find("LampFlames")
local ben = round.others[1]
local mostLights = if not DEVICE.touch then 8 else 4
local V = vector.create
local G

local function real(): { any }
	return Tags:GetTagged(Attributes.FlameTag)
end
-- How far the drawn flames are from the server's, the farthest of them, and how many are drawn.
local function apart(): (number, number)
	local drawn = {}
	for _, part in workspace.FL_LampFlames:GetChildren() do
		if part.Name == "FL_LampFire" and part.Transparency < 0.98 then
			table.insert(drawn, part.Position)
		end
	end
	local worst = 0
	for _, part in real() do
		local best = math.huge
		for _, at in drawn do
			best = math.min(best, (at - part.Position).Magnitude)
		end
		worst = math.max(worst, best)
	end
	return worst, #drawn
end
local function gone(what: string)
	round.ground(function(g)
		g.out()
		g.clear()
	end)
	run(1.2)
	local counts = Flames:getCounts()
	expect(
		counts.flames == 0 and counts.lights == 0 and counts.emitters == 0,
		"%s: %d flames, %d lights and %d emitters are left",
		what,
		counts.flames,
		counts.lights,
		counts.emitters
	)
end

round.ground(function(g)
	G = g
	g.wall = g.part("Wall", V(1, 24, 80), V(24.5, 12, 0))
	g.stand(round.live.ana, V(0, 0, 0))
	g.stand(ben, V(0, 0, 9))
end)
run(0.5)
round.give("Lamplighter")
Registry.find("WeaponController"):setAiming(true)
run(1.5)
round.level()
Registry.find("WeaponController"):setAiming(false)
run(0.5)
round.ground(function(g)
	g.hand(ben, "Lamplighter")
end)

-- ── in the air, and on a wall ───────────────────────────────────────────────

round.ground(function(g)
	g.send(ben, "Lamplighter", vector.normalize(V(1, 0.45, -1)))
end)
local air, off, highest, lit = 0, 0, 0, 0
local frame = 0
round.watch(1.2, function()
	frame += 1
	for _, part in real() do
		if part:GetAttribute(Attributes.Flame.On) == nil then
			air += 1
			local far = apart()
			off = math.max(off, far)
			highest = math.max(highest, Flames:getCounts().flames)
			lit = math.max(lit, Flames:getCounts().lights)
		end
	end
	if air == 7 then
		round.picture("flame_air", { ground = true })
	end
end)
expect(air >= 3, "it is seen in the air (%d frames)", air)
-- (A frame at 110 studs a second is 3.7 of them, and it may be one and a half.)
expect(off < 5.6, "never further than %.2f studs from where it is", off)
expect(highest == 1 and lit == 1, "one flame with one light, and there are %d and %d", highest, lit)
expect(#real() == 1 and Flames:getCounts().flames == 1, "it sticks")
local far = apart()
expect(far < 1, "at its place on the wall (%.2f)", far)
expect(Flames:getCounts().scorches == 1, "%d marks on the wall", Flames:getCounts().scorches)
-- A mark lies on the wall and not before it.
local function marks(what: string)
	local worst = 0
	for _, part in workspace.FL_LampFlames:GetChildren() do
		if part.Name == "FL_LampScorch" and part.Transparency < 1 then
			worst = math.max(
				worst,
				math.min(math.abs(part.Position.X - (G.base.X + 24)), math.abs(part.Position.Y - G.base.Y))
			)
		end
	end
	expect(worst < 0.1, "%s: a mark is %.2f off the wall and the floor", what, worst)
end
marks("the first")
-- It licks: it is never the same twice, and no two do the same.
round.ground(function(g)
	g.shoot(ben, V(24, 5, -5))
	g.shoot(ben, V(24, 8, 4))
end)
run(0.8)
local tall, low = 0, math.huge
round.watch(1.5, function()
	for _, part in workspace.FL_LampFlames:GetChildren() do
		if part.Name == "FL_LampFire" and part.Transparency < 0.98 then
			tall, low = math.max(tall, part.Size.Y), math.min(low, part.Size.Y)
		end
	end
end)
expect(tall > low * 1.12, "it licks, from %.2f to %.2f studs", low, tall)
round.picture("flame_wall", { ground = true })
round.till(function()
	return #real() == 0
end, 12, "they burn down")
run(1.5)
expect(Flames:getCounts().flames == 0, "with them the picture of them is gone")
expect(Flames:getCounts().scorches >= 2, "and %d marks stay for a while", Flames:getCounts().scorches)
round.picture("flame_marks", { ground = true })
gone("the wall")

-- ── on a body ───────────────────────────────────────────────────────────────

local body
round.ground(function(g)
	round.server.use("checks").switch("Calm:off")
	body = g.body("Common", V(14, 0, 3))
	round.server.wait(0.4)
	g.shoot(ben, V(14, 3.6, 3))
end)
run(0.5)
local on = real()[1]
expect(on and on:GetAttribute(Attributes.Flame.On) == "body", "it hangs on whom it met")
local worst, runs = 0, 0
for i = 1, 24 do
	round.behind(function()
		body:PivotTo(body:GetPivot() + V(-0.12, 0, -0.45))
		return true
	end)
	run(1 / 30)
	if #real() > 0 then
		runs += 1
		worst = math.max(worst, (apart()))
	end
	if i == 12 then
		round.picture("flame_runs", { ground = true })
	end
end
expect(runs > 10 and worst < 1.4, "it goes along with one that runs (%.2f behind, %d frames)", worst, runs)
expect(Flames:getCounts().scorches <= 3, "and leaves no mark on it")
round.behind(function()
	body.HumanoidRootPart.Anchored = false
	body:FindFirstChildOfClass("Humanoid").Health = 0
	return true
end)
local after = 0
round.watch(1, function()
	after += 1
	if after == 10 then
		round.picture("flame_falls", { ground = true })
	end
	if #real() > 0 then
		worst = math.max(worst, (apart()))
	end
end)
expect(worst < 1.6, "and with one that falls (%.2f behind)", worst)
round.till(function()
	return #real() == 0
end, 12, "it goes out with the body")
round.ground(function()
	round.server.use("checks").switch("Calm:on")
end)
gone("the body")

-- ── what it hangs on breaks: it falls on ────────────────────────────────────

round.ground(function(g)
	g.pane = g.part("Pane", V(0.4, 10, 10), V(16, 9, 14))
	g.stand(ben, V(0, 0, 14))
	g.shoot(ben, V(16, 9, 14))
	round.server.wait(0.4)
	g.pane:Destroy()
end)
local drops = 0
local start = real()[1] and real()[1].Position.Y
round.watch(1.4, function()
	local part = real()[1]
	if part and start then
		drops = math.max(drops, start - part.Position.Y)
		worst = math.max(worst, (apart()))
	end
end)
expect(drops > 3, "what loses its wall falls (%.1f studs)", drops)
expect(worst < 4.6, "and is seen where it is (%.2f)", worst)
gone("the pane")

-- ── the flare ───────────────────────────────────────────────────────────────

round.ground(function(g)
	g.stand(ben, V(0, 0, 9))
	g.hand(ben, "FlareGun")
	g.shoot(ben, V(24, 6, 4))
end)
run(1)
local red = 0
for _, part in workspace.FL_LampFlames:GetDescendants() do
	if part:IsA("PointLight") and part.Enabled then
		red = math.max(red, part.Color.R / math.max(part.Color.G, 0.05))
	end
end
expect(#real() >= 1 and red > 2, "the flare gun's burns red (%.1f)", red)
round.picture("flame_flare", { ground = true })
gone("the flare")

-- ── many ────────────────────────────────────────────────────────────────────

round.ground(function(g)
	g.hand(ben, "Lamplighter")
	for i = 1, 12 do
		g.shoot(ben, V(24, 2 + (i % 4) * 3, -10 + i * 1.8))
		round.server.wait(0.3)
	end
end)
Registry.find("LampFlames")
for _ = 1, 9 do
	round.pull(0.1)
	run(0.35)
end
run(0.4)
local counts = Flames:getCounts()
print(
	string.format(
		"many: %d flames of %d, %d lights (%.1f in all), %d emitters, %d parts, %d marks",
		counts.flames,
		#real(),
		counts.lights,
		counts.bright,
		counts.emitters,
		counts.parts,
		counts.scorches
	)
)
expect(#real() >= (if DEVICE.touch then 11 else 17), "%d burn at once", #real())
expect(counts.flames == #real(), "all %d are seen and not %d", #real(), counts.flames)
expect(counts.lights <= mostLights and counts.lights > 0, "with %d lights", counts.lights)
expect(counts.bright < 16, "and they do not make it white (%.1f)", counts.bright)
expect(counts.scorches <= 24, "%d marks", counts.scorches)
marks("many")
round.picture("flame_many", { ground = true })
SHOT("flame_many")
-- And one of the infected before the wall, with a flame on it, and a few more behind it.
round.ground(function(g)
	g.hand(ben, "Lamplighter")
	for i = 1, 8 do
		g.shoot(ben, V(24, 2 + (i * 2 % 3) * 3.2, -13 + i * 2.6))
		round.server.wait(0.3)
	end
	local Frame = round.server.G.core.T.CFrame -- the server's, for its own bodies
	round.server.use("checks").switch("Calm:off")
	body = g.body("Common", V(15, 0, -4.6))
	body:PivotTo(Frame.lookAt(body:GetPivot().Position, G.base + V(-10, 3, 5)))
	g.hand(ben, "Lamplighter") -- (a full one)
	round.server.wait(0.3)
	g.shoot(ben, V(15, 3.7, -4.6))
end)
run(0.6)
local hangs = 0
for _, flame in real() do
	hangs += if flame:GetAttribute(Attributes.Flame.On) == "body" then 1 else 0
end
expect(hangs == 1, "one of them hangs on a body (%d)", hangs)
round.picture("flame_both", { ground = true })
gone("many")
round.ended()
