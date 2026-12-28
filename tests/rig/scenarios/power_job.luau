--[[
	power_job — THE POWER (Events/Jobs/Power): the generator stands on the map from the prep on, dies when the radio asks
	for it and takes the lamps and the sky with it, is started by holding USE, by one, by two, in pieces and after a hit,
	and fills the guns of whoever is next to it. After every end, done, not done or cut off with the round, each light of
	the map is exactly what it was, but for the one that was shot out, and that one is whole again in the next round.
	(A round that is cut off in the middle of it, and who else may want the lamps: power_ends and power_others.)
	`map=` any of the four; `only=place` stops when it has looked at where the generator stands.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local jobs = S.service("JobService")
		if typeof(jobs.test) ~= "function" then
			S.log("no JobService in this tree: nothing to ask for the generator")
			return
		end
		local checks = S.use("checks")
		local Enum = S.G.core.A.enums
		local Attributes = S.lib("Net/Attributes")
		local POWER = S.lib("Config/ClassicConfig").Jobs.Power
		local Model = S.module("Assets/StationModel")
		local GA, WORK = Attributes.Game, Attributes.Work
		local W = S.world()
		local tags = S.G.game:GetService("CollectionService")
		local map = S.opt("map", "Clinton")
		local survivors, inventory = S.service("SurvivorService"), S.service("InventoryService")
		local atmosphere = S.service("AtmosphereService")
		local maps, destruction = S.service("MapService"), S.service("DestructionService")

		local clients = S.round({ map = map, players = 3 })
		local ana, ben, cleo = clients[1], clients[2], clients[3]

		-- Every light of the map, and what its part is made of.
		local function lights(): { [any]: any }
			local out = {}
			for _, thing in maps:getCurrentRoot():GetDescendants() do
				if thing:IsA("Light") then
					out[thing] = { on = thing.Enabled, of = thing.Parent.Material }
				end
			end
			return out
		end
		local function compare(before: any, what: string, but: any?)
			local n, wrong = 0, 0
			for light, was in before do
				n += 1
				if light ~= but and (light.Enabled ~= was.on or light.Parent.Material ~= was.of) then
					wrong += 1
				end
			end
			S.expect(wrong == 0, "%s: %d of %d lights are not what they were", what, wrong, n)
			return n
		end
		local before = lights()

		local function station(): any
			return tags:GetTagged(Attributes.JobStationTag)[1]
		end
		local function shines(): boolean
			local n = 0
			for _, thing in station():GetDescendants() do
				if thing:IsA("Light") and thing.Enabled then
					n += 1
				end
			end
			return n == 3
		end
		local function hums(): boolean
			for _, thing in station():GetDescendants() do
				if thing:IsA("Sound") and thing.Looped then
					return true
				end
			end
			return false
		end
		local function dark(): number
			local n = 0
			for light, was in before do
				if was.on and not light.Enabled then
					n += 1
				end
			end
			return n
		end

		-- ── it stands there from the prep on ────────────────────────────────
		S.till(station, 40, "the generator stands on the map")
		local gen = station()
		if not gen then
			return
		end
		local middle = ana.root().Position
		local foot = gen:GetPivot().Position - vector.create(0, Model.High / 2, 0)
		S.log("%s: it stands %d studs from the team", map, vector.magnitude(foot - middle))
		S.expect(
			vector.magnitude(foot - middle) > 45,
			"it is too near the start: %d",
			vector.magnitude(foot - middle)
		)
		S.expect(shines() and hums(), "it runs: light %s, hum %s", tostring(shines()), tostring(hums()))
		S.expect(gen:GetAttribute(WORK.Verb) == nil, "nothing to do at it while it runs")
		local parts = 0
		for _, thing in gen:GetDescendants() do
			parts += if thing:IsA("BasePart") then 1 else 0
		end
		S.expect(parts <= 62, "it is %d parts", parts)

		-- In nobody's way: nothing of the map in it, floor under it, and room before it.
		local root = maps:getCurrentRoot()
		local body = gen.PrimaryPart
		local inside = {}
		for _, part in W:GetPartsInPart(body) do
			if part:IsDescendantOf(root) and part.CanCollide then
				local top = part.Position.Y + part.Size.Y / 2
				if top > foot.Y + 0.5 then
					table.insert(inside, part.Name)
				end
			end
		end
		S.expect(#inside == 0, "it stands in %s", table.concat(inside, ", "))
		local params = S.G.core.T.RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { root }
		for _, x in { -2, 0, 2 } do
			local from = body.CFrame * S.G.core.T.CFrame.new(x, 0, 1.7)
			S.expect(W:Raycast(from.Position, from.UpVector * -3, params) ~= nil, "no floor under it")
			S.expect(
				W:Raycast(from.Position, from.LookVector * -5, params) == nil,
				"something is right in front of it"
			)
		end
		S.expect(ana.walkTo(body.CFrame * S.G.core.T.CFrame.new(0, 0, 4).Position, 90, 5), "ana walks there")

		if S.opt("only", "") == "place" then
			return
		end
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		local stopHelp = checks.help(clients)
		S.wait(1)

		local front = body.CFrame * S.G.core.T.CFrame.new(-0.5, 1, 4)
		local side = body.CFrame * S.G.core.T.CFrame.new(1.6, 1, 4)
		local function share(c): number
			return c.get("Player", "ReviveProgress") or 0
		end
		local function ask(): boolean
			local ok, said = checks.switch("Job:Power")
			S.expect(ok, "Job:Power: %s", tostring(said))
			return ok
		end
		local function goesDown()
			S.till(function()
				return gen:GetAttribute(WORK.Verb) ~= nil
			end, 5, "it dies")
			S.expect(not shines() and not hums(), "it is dead and still shines or hums")
		end

		-- ── it dies, and it is started ──────────────────────────────────────
		if not ask() then
			return
		end
		S.expect(S.attr(GA.JobId) == "Power" and S.attr(GA.JobName) == "POWER", "the counter names it")
		S.expect(S.attr(GA.JobTarget) == POWER.Seconds, "%s pulls", tostring(S.attr(GA.JobTarget)))
		ana.place(front.Position)
		ana.fire("BeginInteract", gen)
		S.wait(0.6)
		S.expect(share(ana) == 0, "it cannot be pulled while it still runs")
		goesDown()
		local out = dark()
		S.log("%d of the map's lamps went out with it", out)
		if S.opt("lamps", if map == "Clinton" or map == "Backrooms" then "yes" else "no") == "yes" then
			S.expect(out > 0, "the map has lamps and none went out")
		end
		S.wait(1.5)
		S.expect(atmosphere:getWeather() == "Blackout", "the sky is %s", tostring(atmosphere:getWeather()))

		ana.fire("BeginInteract", gen)
		S.wait(3)
		local prompt = ana.last.InteractPromptChanged and ana.last.InteractPromptChanged[1]
		S.expect(
			prompt and prompt.verb == "PULL" and prompt.subject == "THE GENERATOR CORD",
			"the prompt says %s %s",
			tostring(prompt and prompt.verb),
			tostring(prompt and prompt.subject)
		)
		S.expect(share(ana) > 0.3 and share(ana) < 0.45, "three seconds of eight are %.2f", share(ana))
		survivors:damage(ana.player, 3, S.lib("Types").newDamageContext({ damageType = "Melee" }))
		S.wait(0.4)
		S.expect(share(ana) == 0, "a hit takes the hands off it")
		local count = S.attr(GA.JobCount)
		S.expect(count == 3 or count == 2, "the counter kept %s pulls", tostring(count))
		-- From across the street, and at a dead run of requests.
		cleo.place(front.Position + vector.create(60, 0, 0))
		for _ = 1, 30 do
			cleo.fire("BeginInteract", gen)
			S.wait(0.02)
		end
		S.expect(share(cleo) == 0, "not from sixty studs away")

		-- Two at it. What is left goes at more than one and a half times the speed.
		for _, c in { ana, cleo } do
			c.fire("SwitchSlot", "Primary")
		end
		S.wait(1)
		for _, c in { ana, cleo } do
			inventory:consumeAmmo(c.player, (c.get("Loadout", "PrimaryAmmo") or 1) - 1)
			S.expect(
				c.get("Loadout", "PrimaryAmmo") == 1,
				"one round is left: %s",
				tostring(c.get("Loadout", "PrimaryAmmo"))
			)
		end
		ben.place(side.Position)
		local from = S.now()
		ana.fire("BeginInteract", gen)
		ben.fire("BeginInteract", gen)
		S.wait(0.4)
		S.expect(share(ben) > 0.3, "ben goes on where ana was: %.2f", share(ben))
		S.till(function()
			return gen:GetAttribute(WORK.Verb) == nil
		end, 12, "it catches")
		local took = S.now() - from
		S.expect(took > 2.4 and took < 4.4, "five eighths of it took two of them %.1f s", took)
		S.wait(0.3)
		S.expect(
			(ana.get("Loadout", "PrimaryAmmo") or 0) > 1,
			"ana's gun is full: %s",
			tostring(ana.get("Loadout", "PrimaryAmmo"))
		)
		S.expect(
			(cleo.get("Loadout", "PrimaryAmmo") or 0) <= 1,
			"and cleo's is not: %s",
			tostring(cleo.get("Loadout", "PrimaryAmmo"))
		)
		S.expect(
			S.attr(GA.JobCount) == POWER.Seconds,
			"the counter is full: %s",
			tostring(S.attr(GA.JobCount))
		)
		S.wait(4)
		S.expect(jobs:tally().done == 1 and S.attr(GA.JobId) == "", "it is done and off the counter")
		S.expect(gen:GetAttribute(WORK.Verb) == nil and hums(), "it runs again")
		compare(before, "after it was started")
		-- It eases out in nine seconds.
		S.wait(9)
		S.expect(atmosphere:getWeather() == nil, "the sky clears: %s", tostring(atmosphere:getWeather()))

		-- ── nobody comes, and a lamp is shot out in the dark ────────────────
		local shot: any = nil
		if ask() then
			goesDown()
			for light, was in before do
				if
					was.on
					and not light.Enabled
					and light.Parent:IsA("BasePart")
					and destruction:isBreakable(light.Parent)
				then
					shot = light
					break
				end
			end
			if shot then
				destruction:blast(shot.Parent.Position, 3, 9999)
				S.wait(0.2)
				S.expect(destruction:isBroken(shot.Parent), "a lamp is shot out")
				shot = if destruction:isBroken(shot.Parent) then shot else nil
			end
			-- Somebody pulls twice and has enough of it.
			ana.place(front.Position)
			ana.fire("BeginInteract", gen)
			S.wait(2)
			ana.fire("CancelInteract")
			S.till(function()
				return S.attr(GA.JobId) == ""
			end, 120, "its time runs out")
			S.till(function()
				return shines() and hums()
			end, 4, "it catches by itself")
			S.wait(2)
			S.expect(jobs:tally().done == 1, "nobody is paid for that")
			S.expect(hums() and gen:GetAttribute(WORK.Verb) == nil, "it runs, with nothing to do at it")
			compare(before, "after nobody came", shot)
			if shot then
				S.expect(not shot.Enabled or destruction:isBroken(shot.Parent), "the broken one is lit")
			end
		end

		-- ── the round goes with a lamp still broken ─────────────────────────
		stopHelp()
		S.expect(checks.switch("EndRound:wipe"))
		S.wait(0.5)
		S.expect(gen.Parent == nil and station() == nil, "it goes with the round")
		compare(before, "after the round ended", shot)
		if shot then
			S.till(function()
				return shot.Parent and not destruction:isBroken(shot.Parent)
			end, 120, "the lamp is put back for the next round")
			S.wait(0.5)
			S.expect(shot.Parent == nil or shot.Enabled, "and it is lit, as before the dark")
		end
	end,
}
