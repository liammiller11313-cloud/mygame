--[[
	special_burst — the rocket of the Fourth of July in the air and its five bursts (Effects/Fireworks, FireworkShapes) on
	the real client, one of them shot by the real server. boot=0.

	Each of the five goes off on a wall, on the ground and in the air: it shows its stars, none of them goes through what
	it hit, it lights the place once and lets go, and nothing of it is left. Six in one second are three flashes. A
	weak device and EFFECT QUALITY get fewer stars, Reduce Motion less light. look=<folder> writes down how each stands
	at four moments, with its trails, for a picture.
]]

local round =
	loadchunk(readfile(CFG.rig .. "/wire/special.luau"), "=tests/rig/wire/special.luau")()(E, CFG, {})
Registry = round.registry
local Shapes = require(moduleAt("client/Effects/FireworkShapes"))
local Reduced = require(moduleAt("client/UI/UiMotion"))
local Fireworks = Registry.find("Fireworks")
local X = CFG.extra

round.ground(function(G)
	G.wall = G.part("Wall", vector.create(2, 60, 120), vector.create(41, 30, 0))
	G.stand(round.live.ana, vector.create(0, 0, 0))
end)
run(0.5)
local root = me.Character.HumanoidRootPart
local feet = root.Position - Vector3.new(0, 3.2, 0)
local eye = root.Position + Vector3.new(0, 1.5, 0)

-- ── one that is shot ────────────────────────────────────────────────────────

round.give("FourthOfJuly")
run(0.5)
local flown, rocketLight, seen = 0, false, {}
round.live.behind(function()
	return true
end)
expect(
	Fireworks:getCounts().parts == 0,
	"before the first rocket nothing is made (%d)",
	Fireworks:getCounts().parts
)
local before = E.emitted
round.pull(0.1)
round.watch(1.2, function()
	local counts = Fireworks:getCounts()
	if counts.rockets > 0 then
		flown += 1
		rocketLight = rocketLight or counts.lights > 0
		if flown == 2 or flown == 5 then
			round.picture("rocket" .. flown)
		end
	end
	seen.stars = math.max(seen.stars or 0, counts.stars)
	seen.lights = math.max(seen.lights or 0, counts.lights)
end)
expect(flown >= 2, "the rocket is seen on its way (%d frames)", flown)
expect(rocketLight, "with a light of its own")
expect(seen.stars > 15, "and it bursts on the wall (%d stars)", seen.stars)
expect(E.emitted - before <= 110, "with %d particles at once", E.emitted - before)
run(3)
local after = Fireworks:getCounts()
expect(after.stars == 0 and after.lights == 0 and after.bursts == 0, "nothing of it is left")

-- ── each of the five ────────────────────────────────────────────────────────

local PLACES = {
	{ "wall", feet + Vector3.new(40, 12, 0), Vector3.new(-1, 0, 0) },
	{ "ground", feet + Vector3.new(32, 0, 0), Vector3.new(0, 1, 0) },
	{ "air", feet + Vector3.new(60, 44, 0), nil },
}
local made = Fireworks:getCounts().parts
local folder = workspace.FL_Fireworks
-- Where every star of the burst that is on was, frame by frame.
local function balls(): { any }
	local out = {}
	for _, part in folder:GetChildren() do
		if part.Name == "Star" and part.Transparency < 1 then
			table.insert(out, part)
		end
	end
	return out
end
for number, look in Shapes.Looks do
	for _, place in PLACES do
		local name, at, out = place[1], place[2], place[3]
		local ways: { [any]: { any } } = {}
		local most, through, bright, dark, first = 0, 0, 0, 0, E.emitted
		local wide = 0
		Fireworks:burst(at, out, number)
		local frames = { [5] = 1, [12] = 2, [24] = 3, [46] = 4 }
		local frame = 0
		local took = 0
		round.watch(4.8, function()
			frame += 1
			local now = balls()
			most = math.max(most, #now)
			for _, ball in now do
				ways[ball] = ways[ball] or {}
				table.insert(ways[ball], 1, ball.Position)
				wide = math.max(wide, (ball.Position - at).Magnitude)
				if out then
					through = math.min(through, (ball.Position - at):Dot(out))
				end
			end
			for _, part in folder:GetChildren() do
				local light = part:FindFirstChildOfClass("PointLight")
				if light and part.Name == "FL_FireworkBurst" and light.Enabled then
					bright = math.max(bright, light.Brightness)
				end
			end
			if #now > 0 then
				took = frame / 30
			end
			if frames[frame] and X.look then
				local trails = {}
				for _, ball in now do
					local trail = ball:FindFirstChildOfClass("Trail")
					local color = trail.Color.Keypoints
					local points = {}
					for i, was in ways[ball] do
						if (i - 1) / 30 <= trail.Lifetime then
							table.insert(points, { was.X, was.Y, was.Z })
						end
					end
					local tones = {}
					for _, key in color do
						table.insert(tones, { key.Time, key.Value.R, key.Value.G, key.Value.B })
					end
					table.insert(trails, {
						points = points,
						life = trail.Lifetime * 30,
						tones = tones,
						wide = trail.Attachment0.Position.Y * 2,
						head = 1 - ball.Transparency,
					})
				end
				round.picture(
					string.format("burst%d_%s_%d", number, name, frames[frame]),
					{ trails = trails, at = { at.X, at.Y, at.Z } }
				)
			end
		end)
		local counts = Fireworks:getCounts()
		local fewest = if not DEVICE.touch then look.most * 0.85 else look.least * 0.85
		expect(most >= fewest, "%s on the %s: %d stars", look.name, name, most)
		expect(through > -0.01, "%s on the %s: a star goes %.2f into it", look.name, name, -through)
		expect(wide > 9 and wide < 42, "%s on the %s: %.0f studs wide", look.name, name, wide)
		expect(bright > 0.5 and bright <= 5, "%s on the %s: light %.1f", look.name, name, bright)
		expect(E.emitted - first <= 110, "%s on the %s: %d particles", look.name, name, E.emitted - first)
		expect(
			counts.stars == 0 and counts.lights == 0 and counts.bursts == 0,
			"%s on the %s: something is left",
			look.name,
			name
		)
		print(
			string.format(
				"%s, %s: %d stars, %d particles, %.1f s, %.0f studs from its middle, light %.1f",
				look.name,
				name,
				most,
				E.emitted - first,
				took,
				wide,
				bright
			)
		)
	end
end
expect(
	Fireworks:getCounts().parts == made,
	"all of it was made once: %d parts, and now %d",
	made,
	Fireworks:getCounts().parts
)

-- ── too many at once ────────────────────────────────────────────────────────

run(1.5)
local lights, stars = 0, 0
for i = 1, 6 do
	Fireworks:burst(feet + Vector3.new(38, 6, i * 9 - 30), Vector3.new(-1, 0, 0), i)
	round.watch(0.12, function()
		lights = math.max(lights, Fireworks:getCounts().lights)
		stars = math.max(stars, Fireworks:getCounts().stars)
	end)
end
expect(lights <= 3, "six in a second are %d flashes at once", lights)
print(string.format("six in 0.7 s: %d stars at the most, %d lights", stars, lights))
run(5)
local function brightest(): number
	local best = 0
	Fireworks:burst(feet + Vector3.new(38, 6, 0), Vector3.new(-1, 0, 0), 1)
	round.watch(1, function()
		for _, part in folder:GetChildren() do
			local light = part:FindFirstChildOfClass("PointLight")
			if light and light.Enabled then
				best = math.max(best, light.Brightness)
			end
		end
	end)
	run(3)
	return best
end
local plain = brightest()
Reduced.setReduced(true)
local calm = brightest()
Reduced.setReduced(false)
expect(calm < plain * 0.6, "with Reduce Motion its light is %.1f and not %.1f", calm, plain)
Fireworks:setQuality(0.35)
Fireworks:burst(feet + Vector3.new(38, 6, 0), Vector3.new(-1, 0, 0), 1)
run(0.4)
expect(
	Fireworks:getCounts().stars <= Shapes.Looks[1].least,
	"on LOW it has %d stars",
	Fireworks:getCounts().stars
)
Fireworks:setQuality(1)
run(3)
expect(Fireworks:getCounts().stars == 0, "and nothing is left")
round.ended()
