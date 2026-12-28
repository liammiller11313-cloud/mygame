--[[
	bots — people who play, for the scenarios of whole rounds and for bench.py. A library, no scenario:

	    local bots = S.use("bots")
	    local team = bots.team(clients, { skill = 0.5 })      -- from now on they play, whatever the mode is

	A bot plays like somebody who is not very good at this. `skill` runs from 0 (a first evening) over 0.5 (the *usual*
	player of docs/WEAPON_BALANCE.md: 45 shots in 100 meet something, one in eight of those a head, 5.5 clicks a second)
	to 1 (its *good* one: 65 in 100, one in three a head, 7 clicks).

	What it knows is what a person would: what stands in front of it in the open, what is close enough to be heard, where
	its friends are, and what the game's own arrow points at. What it does goes through the remotes the real client sends
	(server/client.luau). Two things are not played but waited for: it takes the answer of a tower's puzzle from the
	server's own record, after the time a person needs for it, and it walks along the engine's paths.

	Each bot has two threads: the hands (whom it looks at, the trigger, the shove, twenty times a second) and the feet
	(what it is about, step by step). Whatever the feet do, they go through `go`, and `go` steps back from what comes near.
]]

return function(S: any)
	local G, K = S.G, S.K
	local core = G.core
	local T, clock, I = core.T, core.S, core.I
	local create, magnitude, normalize, dot = vector.create, vector.magnitude, vector.normalize, vector.dot
	local FLAT = create(1, 0, 1)
	local seed = tonumber(S.config.seed) or 1
	local rng = T.Random.new(90001 + seed * 17)

	local B = { list = {} }

	local function roll(from: number, to: number): number
		return from + (to - from) * rng:NextNumber()
	end
	local function mix(a: number, b: number, t: number): number
		return a + (b - a) * t
	end
	local function attr(name: string): any
		return G.services.Workspace:GetAttribute(name)
	end
	local function flat(a: vector, b: vector): number
		return magnitude((a - b) * FLAT)
	end
	-- Things of the engine answer in vectors, whatever they are.
	local function spotOf(thing: any): vector
		if type(thing) == "vector" then
			return thing
		end
		return if thing:IsA("BasePart") then thing.Position else thing:GetPivot().Position
	end

	local function upright(c: any): boolean
		local state = c.state()
		return state == "Healthy" or state == "Hurt"
	end

	-- ── what a bot sees ─────────────────────────────────────────────────────

	local BOSS = { Tank = true, Metallic = true, BacteriaMonster = true }
	local SPECIAL = {
		Hunter = true,
		Jockey = true,
		Charger = true,
		Tongue = true,
		Boomer = true,
		Spitter = true,
	}
	local HEARD = 16 -- nearer than this it is noticed behind one's back
	local SIGHT = 150

	local function dormant(model: any): boolean
		local service = S.service("InfectedService")
		return service:isDormant(model) == true
	end
	-- A Witch who sits there is left alone; so is a nest that sleeps, unless it lies in the way.
	local function leftAlone(entry: any, far: number): boolean
		if entry.kind == "Witch" then
			return (entry.model:GetAttribute("FL_Target") or "") == "" and dormant(entry.model)
		end
		return far > 30 and dormant(entry.model)
	end

	--[[ Whoever holds `c`, as a model, or nil. ]]
	local function holderOf(c: any): any
		if c.state() ~= "Pinned" then
			return nil
		end
		return S.service("SurvivorService"):getPinnedBy(c.player)
	end

	local function look(bot: any, eye: vector)
		local now = clock.now
		local c = bot.c
		local seen, near = {}, {}
		local ray = 0
		local list = {}
		for _, entry in K.infected() do
			if entry.model.Parent and entry.root.Parent then
				local far = magnitude(entry.root.Position - eye)
				if far < SIGHT then
					entry.kind = entry.kind or entry.model:GetAttribute("FL_Kind") or "Common"
					table.insert(list, { entry = entry, far = far })
				end
			end
		end
		table.sort(list, function(a, b)
			return a.far < b.far
		end)
		for _, item in list do
			local entry, far = item.entry, item.far
			if leftAlone(entry, far) then
				continue
			end
			local to = (entry.root.Position - eye) / math.max(far, 0.1)
			local ahead = dot(bot.facing, to) > 0.45
			-- One out of the corner of the eye now and then: people look round.
			if ahead or far < HEARD or bot.known[entry.model] or rng:NextNumber() < 0.12 then
				if ray >= 12 then
					break
				end
				ray += 1
				if K.sees(c, entry.root.Position) then
					bot.known[entry.model] = now
					table.insert(seen, item)
					if far < 13 then
						table.insert(near, item)
					end
				end
			end
		end
		for model, at in bot.known do
			if now - at > 2.5 then
				bot.known[model] = nil
			end
		end
		bot.seen, bot.near = seen, near

		-- Whom to shoot: who holds a friend, who carries the key the team is after, a special, the nearest.
		local best, bestWorth = nil, -math.huge
		for _, item in seen do
			local entry, far = item.entry, item.far
			local worth = -far
			if bot.holder == entry.model then
				worth += 400
			elseif bot.team.prey == entry.model then
				worth += 60
			elseif SPECIAL[entry.kind] then
				worth += 25
			elseif BOSS[entry.kind] and far > 25 then
				worth -= 20
			end
			if bot.target and bot.target.model == entry.model then
				worth += 8
			end
			if worth > bestWorth then
				best, bestWorth = entry, worth
			end
		end
		-- Other players, where they are the enemy.
		bot.rival = nil
		if attr("FL_RivalsOpen") == true and not c.get("Player", "Safe") then
			local reach = 120
			for _, other in G.clients do
				local root = other ~= c and not other.gone and other.root()
				if root and not other.get("Player", "Safe") and upright(other) then
					local far = magnitude(root.Position - eye)
					local to = (root.Position - eye) / math.max(far, 0.1)
					if
						far < reach
						and (far < HEARD or dot(bot.facing, to) > 0.3)
						and K.sees(c, root.Position)
					then
						reach, bot.rival = far, { model = other.body(), root = root, kind = "Rival" }
					end
				end
			end
			if bot.rival and (not best or reach < magnitude(best.root.Position - eye) + 25) then
				best = bot.rival
			end
		end
		if best and (not bot.target or bot.target.model ~= best.model) then
			-- Somebody else: seen, understood, and only then shot at.
			bot.readyAt = now + mix(0.75, 0.25, bot.skill) * roll(0.8, 1.4)
			bot.burst = 0
		end
		bot.target = best
	end

	-- ── the hands ───────────────────────────────────────────────────────────

	-- How far out half of what hits up close still hits, by the class of the gun.
	local REACH = {
		Pistol = 75,
		SMG = 85,
		Rifle = 135,
		LMG = 110,
		Marksman = 210,
		Shotgun = 38,
		Special = 80,
		Launcher = 70,
	}

	--[[ The share of shots that meet what they are meant for: the number `skill` stands for. ]]
	function B.hitShare(skill: number, class: string, far: number, big: boolean?): number
		local close = if skill < 0.5 then mix(0.24, 0.39, skill * 2) else mix(0.39, 0.6, skill * 2 - 1)
		local reach = (REACH[class] or 80) * mix(0.7, 1.3, skill)
		local d = if big then far * 0.45 else far
		return close / (1 + (d / reach) ^ 2)
	end

	local function partOf(model: any, names: { string }): any
		for _, name in names do
			local part = model:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				return part
			end
		end
		return nil
	end
	local HEAD = { "Head", "UpperTorso", "Torso", "HumanoidRootPart" }
	local CHEST = { "UpperTorso", "Torso", "LowerTorso", "HumanoidRootPart" }
	local LIMBS = {
		{ "RightUpperLeg", "Right Leg", "HumanoidRootPart" },
		{ "LeftUpperArm", "Left Arm", "HumanoidRootPart" },
		{ "LeftUpperLeg", "Left Leg", "HumanoidRootPart" },
		{ "RightUpperArm", "Right Arm", "HumanoidRootPart" },
	}

	-- Where this shot goes: on the body, or past it.
	local function pointOfAim(bot: any, target: any, eye: vector, definition: any): vector
		local model = target.model
		local far = magnitude(target.root.Position - eye)
		local share = B.hitShare(bot.skill, definition.class, far, BOSS[target.kind])
		if bot.running then
			share *= 0.6
		end
		if (bot.c.get("Player", "BiledUntil") or 0) > G.services.Workspace:GetServerTimeNow() then
			share *= 0.5
		end
		local kind = rng:NextNumber()
		local heads = mix(0.02, 0.33, bot.skill ^ 1.4)
		local part = if kind < heads
			then partOf(model, HEAD)
			elseif kind < heads + 0.2 then partOf(model, LIMBS[rng:NextInteger(1, 4)])
			else partOf(model, CHEST)
		local at = (part or target.root).Position
		if rng:NextNumber() < share then
			return at
		end
		-- Past it: to one side mostly, and never by so much that it is nobody's miss.
		local to = normalize(at - eye)
		local side = normalize(vector.cross(to, create(0, 1, 0)))
		local wide = 1.7 + far * math.tan(math.rad(roll(0.4, 3)))
		local up = roll(-0.6, 0.9) * wide
		return at + side * (wide * (if rng:NextNumber() < 0.5 then 1 else -1)) + create(0, up, 0)
	end

	local function setAim(bot: any, on: boolean)
		if bot.aiming ~= on then
			bot.aiming = on
			bot.c.fire("SetAimState", on)
		end
	end

	local function changeTo(bot: any, slot: string): boolean
		local c = bot.c
		if clock.now < (bot.switchAt or 0) or c.get("Loadout", "ActiveSlot") == slot then
			return false
		end
		if (c.get("Loadout", slot .. "Id") or "") == "" then
			return false
		end
		bot.switchAt = clock.now + 0.9
		bot.readyAt = math.max(bot.readyAt, clock.now + 0.5)
		c.switch(slot)
		return true
	end
	local function rounds(c: any, slot: string): number
		local held = c.get("Loadout", slot .. "Ammo") or 0
		local more = c.get("Loadout", slot .. "Reserve") or 0
		return if more < 0 then math.huge else held + more
	end

	local function shootAt(bot: any, eye: vector)
		local c, target = bot.c, bot.target
		local now = clock.now
		local far = magnitude(target.root.Position - eye)
		local definition = c.weapon()
		if not definition then
			changeTo(bot, if rounds(c, "Primary") > 0 then "Primary" else "Secondary")
			return
		end
		if definition.fireMode == "Melee" then
			if far < 9 then
				c.shoot(target.root.Position)
			end
			if rounds(c, "Primary") > 0 then
				changeTo(bot, "Primary")
			elseif rounds(c, "Secondary") > 0 then
				changeTo(bot, "Secondary")
			end
			return
		end
		if c.ammo() <= 0 then
			local slot = c.get("Loadout", "ActiveSlot")
			if c.get("Loadout", "IsReloading") then
				return
			end
			if
				slot == "Primary"
				and (rounds(c, "Primary") <= 0 or far < 14)
				and rounds(c, "Secondary") > 0
			then
				-- Empty, and it is nearly here: the pistol is quicker than a magazine.
				changeTo(bot, "Secondary")
			elseif rounds(c, slot) > 0 then
				c.reload()
			else
				changeTo(bot, if slot == "Secondary" then "Primary" else "Secondary")
			end
			return
		end
		if far > definition.maxRange or (definition.class == "Shotgun" and far > 60) then
			return
		end
		setAim(bot, far > 24 and #bot.near == 0)
		if now < (bot.nextPull or 0) then
			return
		end
		if c.shoot(pointOfAim(bot, target, eye, definition)) then
			bot.shots += 1
			if definition.fireMode == "Auto" then
				if bot.burst <= 0 then
					-- Up close the trigger stays down; further off people let go to look.
					bot.burst = if far < 15 then rng:NextInteger(8, 16) else rng:NextInteger(3, 7)
				end
				bot.burst -= 1
				if bot.burst <= 0 then
					bot.nextPull = now + (if far < 15 then roll(0.1, 0.25) else roll(0.3, 0.6))
				end
			else
				bot.nextPull = now + 1 / mix(4, 7, bot.skill) * roll(0.85, 1.25)
			end
		end
	end

	local SHOVE_FROM = 7.5

	local function hands(bot: any)
		local c = bot.c
		local eye, root = c.eye(), c.root()
		local state = c.state()
		if not eye or not root or state == "Dead" or state == "Spectating" or bot.ghost then
			bot.target, bot.seen, bot.near = nil, {}, {}
			return
		end
		local now = clock.now
		if now >= bot.lookAt then
			bot.lookAt = now + 0.2
			look(bot, eye)
		end
		if state == "Pinned" then
			-- Nobody left to come: tapping SHOVE tears one free.
			if (c.get("Player", "TearFree") or 0) > 0 and now >= (bot.tapAt or 0) then
				bot.tapAt = now + mix(0.45, 0.2, bot.skill)
				c.fire("Shove", { origin = eye, direction = root.CFrame.LookVector })
			end
			return
		end
		if state == "LedgeHanging" then
			return
		end
		local target = bot.target
		if target and not (target.model.Parent and target.root.Parent) then
			target, bot.target = nil, nil
		end
		if bot.busy then
			return -- both hands are on something else
		end
		-- Whoever is at arm's length is shoved, when there is more than one of them or it hurts already.
		if upright(c) and now >= bot.shoveAt then
			local close = 0
			local first
			for _, item in bot.near do
				if item.entry.model.Parent and flat(item.entry.root.Position, root.Position) < SHOVE_FROM then
					close += 1
					first = first or item.entry
				end
			end
			local hold = bot.holder
			if hold and hold.Parent and flat(spotOf(hold), root.Position) < 10 then
				bot.shoveAt = now + 0.6
				c.shove(spotOf(hold) + create(0, 1, 0))
			elseif
				close >= 2 or (close == 1 and (c.ammo() <= 0 or rng:NextNumber() < 0.03 + 0.05 * bot.skill))
			then
				bot.shoveAt = now + roll(0.6, 1)
				c.shove(first.root.Position)
			end
		end
		if not target then
			setAim(bot, false)
			-- Looks where it goes, or about.
			if bot.goal then
				local way = (bot.goal - root.Position) * FLAT
				if magnitude(way) > 2 then
					bot.facing = normalize(way)
				end
			elseif now >= (bot.glanceAt or 0) then
				bot.glanceAt = now + roll(1.2, 3)
				local turn = roll(-2.4, 2.4)
				local f = bot.facing
				bot.facing = create(
					f.x * math.cos(turn) - f.z * math.sin(turn),
					0,
					f.x * math.sin(turn) + f.z * math.cos(turn)
				)
			end
			-- A quiet moment: the long gun back in the hands, and a full magazine.
			local slot = c.get("Loadout", "ActiveSlot")
			if slot ~= "Primary" and rounds(c, "Primary") > 0 then
				changeTo(bot, "Primary")
			end
			local definition = c.weapon()
			local held, more = c.ammo()
			if
				definition
				and definition.magSize > 0
				and held < definition.magSize * 0.7
				and more ~= 0
				and not c.get("Loadout", "IsReloading")
				and now >= (bot.quietAt or 0)
			then
				bot.quietAt = now + 1.5
				c.reload()
			end
			return
		end
		-- Turning there takes its time.
		local to = normalize(target.root.Position - eye)
		local cos = math.clamp(dot(bot.facing, to), -1, 1)
		local angle = math.deg(math.acos(cos))
		local most = mix(200, 420, bot.skill) * 0.05
		if angle > most then
			local step = bot.facing + (to - bot.facing) * (most / angle)
			bot.facing = if magnitude(step) > 0.05 then normalize(step) else to
			return
		end
		bot.facing = to
		if now >= bot.readyAt then
			shootAt(bot, eye)
		end
	end

	-- ── the feet ────────────────────────────────────────────────────────────

	local wall = T.RaycastParams.new()
	wall.RespectCanCollide = true

	local function able(bot: any): boolean
		return bot.c.root() ~= nil and upright(bot.c)
	end
	local function sprint(bot: any, on: boolean)
		if bot.running ~= on then
			bot.running = on
			bot.c.run(on)
		end
	end

	--[[ Acid and fire on the floor, as anybody sees them: where they are, and how wide. Looked up once for all bots. ]]
	local HAZARD = G.lib("Config/InfectedConfig").HazardTag
	local pools, pooledAt = {}, -1
	local function onFloor(): { any }
		if pooledAt ~= clock.now then
			pooledAt, pools = clock.now, {}
			for _, part in I.tagEntry(HAZARD).order do
				if part._w and part.Parent then
					table.insert(pools, { at = part.Position, wide = math.max(part.Size.Y, part.Size.Z) / 2 })
				end
			end
			for _, fire in S.service("ProjectileService")._fires or {} do
				table.insert(pools, { at = fire.origin, wide = fire.radius })
			end
		end
		return pools
	end
	-- The one that `at` is in, with so much room round it.
	local function poolAt(at: vector, room: number): any
		for _, pool in onFloor() do
			if flat(pool.at, at) < pool.wide + room and math.abs(pool.at.y - at.y) < 8 then
				return pool
			end
		end
		return nil
	end
	--[[ Whether this one stands in it and has understood that: a moment after it began, and the better the sooner. ]]
	local function burning(bot: any): boolean
		local root = bot.c.root()
		if not root or not poolAt(root.Position, 0.5) then
			bot.burnsFrom = nil
			return false
		end
		bot.burnsFrom = bot.burnsFrom or clock.now + mix(0.8, 0.3, bot.skill) * roll(0.8, 1.3)
		return clock.now >= bot.burnsFrom
	end

	--[[ Whether what is near is reason enough to give way. Somebody on the way to a friend, or into a tower's ring,
	     takes more. ]]
	local function pressed(bot: any, bold: boolean?): boolean
		local root = bot.c.root()
		if not root then
			return false
		end
		local count = 0
		for _, item in bot.seen do
			if item.entry.model.Parent and item.entry.root.Parent then
				local far = flat(item.entry.root.Position, root.Position)
				if BOSS[item.entry.kind] or item.entry.kind == "Witch" then
					if far < (if bold then 16 else 34) then
						return true
					end
				elseif far < 10 then
					count += 1
				end
			end
		end
		return count >= (if bold then 3 else 1)
	end

	--[[ One step away from all that is near, along the way that is clear, and towards where the bot belongs. ]]
	local function giveWay(bot: any)
		local c, root = bot.c, bot.c.root()
		local humanoid = c.humanoid()
		if not root or not humanoid then
			return
		end
		local from = root.Position
		local best, bestWorth
		local boss, hot = false, false
		for i = 0, 11 do
			local angle = i * math.pi / 6
			local way = create(math.cos(angle), 0, math.sin(angle))
			local worth = 0
			for _, item in bot.seen do
				local entry = item.entry
				if entry.root.Parent then
					local to = (entry.root.Position - from) * FLAT
					local far = math.max(magnitude(to), 1)
					if far < 45 then
						local heavy = BOSS[entry.kind]
						boss = boss or (heavy ~= nil and far < 34)
						worth -= dot(way, to / far) * (if heavy then 40 else 10) / far
					end
				end
			end
			for _, pool in onFloor() do
				local to = (pool.at - from) * FLAT
				local far = math.max(magnitude(to), 0.5)
				if math.abs(pool.at.y - from.y) < 8 then
					if far < pool.wide + 0.5 then
						worth -= dot(way, to / far) * 6 -- out of it by the shortest way
						hot = true
					elseif flat(from + way * 9, pool.at) < pool.wide + 1 then
						worth -= 4
					end
				end
			end
			if bot.anchor then
				local to = (bot.anchor - from) * FLAT
				local far = magnitude(to)
				if far > (bot.leash or 18) then
					worth += dot(way, to / far) * math.min(far / 40, 1.5)
				end
			end
			if bot.lastWay then
				worth += dot(way, bot.lastWay) * 0.35 -- no dithering
			end
			if worth > (bestWorth or -math.huge) then
				-- The dear question is only asked of what could win.
				local hit = G.W.ray(from - create(0, 1.5, 0), way * 11, wall, true)
				if hit ~= nil then
					worth -= 2.5
				end
				if worth > (bestWorth or -math.huge) then
					best, bestWorth = way, worth
				end
			end
		end
		c.order += 1 -- whatever way it was on is off
		c.going = false
		bot.lastWay = best
		sprint(bot, boss or hot)
		humanoid:MoveTo(from + best * 12)
	end

	--[[
		Goes there, stepping back from what comes too near on the way, and says whether it got there. `stop` is asked
		all the time: true ends it.
	]]
	local function go(
		bot: any,
		target: any,
		within: number,
		seconds: number,
		bold: boolean?,
		stop: (() -> boolean)?
	): boolean
		local c = bot.c
		local ends = clock.now + seconds
		local headed: vector? = nil
		while clock.now < ends and not c.gone and bot.on do
			if not able(bot) or (stop and stop()) then
				break
			end
			if type(target) ~= "vector" and not target.Parent then
				break
			end
			local at = spotOf(target)
			local root = c.root()
			local far = flat(root.Position, at)
			if far <= within and math.abs(root.Position.y - at.y) < 9 then
				bot.goal = nil
				sprint(bot, false)
				c.stand()
				return true
			end
			local step = (at - root.Position) * FLAT
			local ahead = root.Position + step * math.min(5 / math.max(magnitude(step), 0.1), 1)
			if burning(bot) or pressed(bot, bold) then
				giveWay(bot)
				headed = nil
				clock.sleep(0.25)
			elseif poolAt(ahead, 0.5) and not poolAt(root.Position, 0.5) then
				-- It lies between here and there: nobody walks into it, it is gone in a few seconds.
				bot.goal = at
				headed = nil
				c.stand()
				clock.sleep(0.25)
			else
				bot.goal = at
				if not headed or not c.going or flat(headed, at) > 6 then
					headed = at
					c.head(at, math.max(within - 0.5, 1.5))
				end
				sprint(bot, far > 30 or bot.hurry == true)
				clock.sleep(0.15)
			end
		end
		bot.goal = nil
		sprint(bot, false)
		if not c.gone and c.root() then
			c.stand()
		end
		return false
	end

	--[[ Work broken off because somebody is at one's throat: the gun comes first, a few steps back, until it is quiet
	     again. Without it a bot alone went straight back to the box, five times a second, and never fired a shot. ]]
	local function fendOff(bot: any, seconds: number)
		local ends = clock.now + seconds
		while clock.now < ends and able(bot) and bot.on and (burning(bot) or pressed(bot, false)) do
			giveWay(bot)
			clock.sleep(0.25)
		end
	end

	--[[ Holds USE on something for its time. Lets go when it gets too hot; says whether it was held to the end. ]]
	local function hold(bot: any, target: any, seconds: number, done: (() -> boolean)?): boolean
		local c = bot.c
		bot.busy = "hold"
		c.stand()
		c.fire("BeginInteract", target)
		local ends = clock.now + seconds + 0.4
		local ok = true
		while clock.now < ends do
			clock.sleep(0.1)
			if done and done() then
				break
			end
			if not able(bot) then
				ok = false
				break
			end
			if ends - clock.now > 1.2 and (burning(bot) or #bot.near >= 2 and pressed(bot, false)) then
				c.release()
				ok = false
				break
			end
		end
		bot.busy = nil
		if not ok then
			fendOff(bot, 6)
		end
		return ok
	end

	--[[ Stands at something with both hands on it for a while. Broken off when somebody comes; what was done stays
	     done (in `book[key]`), as a person keeps in mind how far they were. ]]
	local function workOn(bot: any, book: any, key: string, seconds: number): boolean
		local c = bot.c
		c.stand()
		bot.busy = "work"
		local ok = true
		while (book[key] or 0) < seconds do
			clock.sleep(0.2)
			if not able(bot) or not bot.on then
				ok = false
				break
			end
			if burning(bot) or #bot.near > 0 and pressed(bot, false) then
				ok = false
				break
			end
			book[key] = (book[key] or 0) + 0.2
		end
		bot.busy = nil
		if not ok then
			fendOff(bot, 8)
		end
		return ok
	end

	-- ── what a bot is about ─────────────────────────────────────────────────

	local function healthOf(c: any): number
		return (c.get("Player", "Health") or 0) + (c.get("Player", "TempHealth") or 0)
	end
	local function calm(bot: any, reach: number): boolean
		local root = bot.c.root()
		for _, item in bot.seen do
			if root and item.entry.root.Parent and flat(item.entry.root.Position, root.Position) < reach then
				return false
			end
		end
		return true
	end

	-- A friend in somebody's hands, or on the floor with nobody at them, whom this one is nearest to.
	local function friendInNeed(bot: any): (any, any)
		if bot.alone then
			return nil, nil
		end
		local root = bot.c.root()
		local best, bestFar, holder = nil, 130, nil
		for _, other in bot.team.clients do
			local there = other ~= bot.c and not other.gone and other.root()
			if there then
				local state = other.state()
				local far = magnitude(there.Position - root.Position)
				if state == "Pinned" then
					local by = holderOf(other)
					if by and far < 90 and far < bestFar + 40 then
						best, bestFar, holder = other, far - 40, by
					end
				elseif state == "Incapacitated" or state == "LedgeHanging" then
					local helper = other.get("Player", "HelpedBy") or 0
					local taken = helper ~= 0 and helper ~= bot.c.userId
					for _, mate in bot.team.bots do
						if mate ~= bot and mate.helping == other and able(mate) and mate.helpFar < far then
							taken = true
						end
					end
					if not taken and far < bestFar then
						best, bestFar, holder = other, far, nil
					end
				end
			end
		end
		return best, holder
	end

	local function help(bot: any, friend: any, holder: any)
		local c = bot.c
		if holder then
			bot.holder = holder
			go(bot, holder, 7, 8, true, function()
				return friend.state() ~= "Pinned" or not holder.Parent
			end)
			-- Close enough to throw it off; the hands do it.
			local ends = clock.now + 1.5
			while clock.now < ends and friend.state() == "Pinned" and able(bot) do
				clock.sleep(0.1)
			end
			bot.holder = nil
			return
		end
		bot.helping = friend
		local function over(): boolean
			local root, there = c.root(), friend.root()
			bot.helpFar = if root and there then magnitude(root.Position - there.Position) else 0
			local state = friend.state()
			return friend.gone or (state ~= "Incapacitated" and state ~= "LedgeHanging")
		end
		bot.hurry = true
		over()
		local body = friend.body()
		if body and go(bot, body, 5, 20, true, over) then
			-- What still stands round them goes first.
			local ends = clock.now + 4
			while clock.now < ends and able(bot) and #bot.near >= 2 do
				clock.sleep(0.2)
			end
			if able(bot) and not over() then
				local seconds = if friend.state() == "LedgeHanging" then 1 else 5
				hold(bot, friend.body(), seconds, over)
			end
		end
		bot.hurry = false
		bot.helping = nil
	end

	local function healSelf(bot: any): boolean
		local c = bot.c
		local health = c.get("Player", "Health") or 100
		local all = healthOf(c)
		if clock.now < (bot.healAt or 0) then
			return false
		end
		if
			health < mix(35, 55, bot.skill)
			and calm(bot, 24)
			and (c.get("Loadout", "HealthItemId") or "") == "Medkit"
		then
			bot.healAt = clock.now + 3
			c.use("Health")
			bot.busy = "heal"
			c.stand()
			local ends = clock.now + 6.2
			while clock.now < ends and able(bot) do
				clock.sleep(0.1)
				if #bot.near > 0 or burning(bot) then
					c.fire("UseItem", "Health", true)
					break
				end
				if (c.get("Loadout", "HealthItemId") or "") ~= "Medkit" then
					break
				end
			end
			bot.busy = nil
			return true
		end
		if all < 45 and #bot.near == 0 and (c.get("Loadout", "PillItemId") or "") ~= "" then
			bot.healAt = clock.now + 4
			c.use("Pills")
			clock.sleep(1.2)
			return true
		end
		return false
	end

	-- The nearest thing lying about that this one has use for.
	local function wanted(bot: any): (any, number)
		local c, root = bot.c, bot.c.root()
		local breather = attr("FL_WavePhase") ~= "Active"
		local hurt = healthOf(c) < 60
		local kit = (c.get("Loadout", "HealthItemId") or "") == ""
		local pills = (c.get("Loadout", "PillItemId") or "") == ""
		local bomb = (c.get("Loadout", "ThrowableId") or "") == ""
		local reach = if hurt then 130 elseif breather then 70 else 28
		if not (kit or pills or bomb) then
			return nil, 0
		end
		local best, far = nil, reach
		for _, item in I.tagEntry("FL_Pickup").order do
			if item._w and item.Parent and not bot.shunned[item] then
				local slot = item:GetAttribute("FL_Slot")
				local id = item:GetAttribute("FL_ItemId")
				if
					(slot == "Health" and kit and id == "Medkit")
					or (slot == "Pills" and pills)
					or (slot == "Throwable" and bomb and not hurt)
				then
					local d = flat(spotOf(item), root.Position)
					-- A medkit is worth a longer way than a bottle.
					if slot ~= "Health" then
						d *= 1.6
					end
					if d < far then
						best, far = item, d
					end
				end
			end
		end
		return best, far
	end

	local function fetch(bot: any): boolean
		local c = bot.c
		if
			clock.now < (bot.fetchAt or 0)
			or attr("FL_RoundState") ~= "InProgress" and attr("FL_RoundState") ~= "Starting"
		then
			return false
		end
		bot.fetchAt = clock.now + 1.5
		-- Rounds first: a gun with nothing in it is the end of all plans.
		local definition = S.K.game().Weapons.get(c.get("Loadout", "PrimaryId") or "")
		if definition and definition.magSize > 0 and definition.reserveMax > 0 then
			local share = rounds(c, "Primary") / (definition.magSize + definition.reserveMax)
			local breather = attr("FL_WavePhase") ~= "Active"
			if share < (if breather then 0.6 else 0.2) and calm(bot, 22) then
				local crate = K.nearest(
					c.root().Position,
					"FL_AmmoCrate",
					if breather then 260 else 170,
					function(item)
						return not item:GetAttribute("FL_CrateSpent") and not bot.shunned[item]
					end
				)
				if crate then
					local before = rounds(c, "Primary")
					if
						go(bot, crate, 6, 35, false, function()
							return crate:GetAttribute("FL_CrateSpent") == true
						end)
					then
						hold(bot, crate, 2.2, function()
							return rounds(c, "Primary") > before
						end)
					else
						bot.shunned[crate] = clock.now
					end
					return true
				end
			end
		end
		if not calm(bot, 20) then
			return false
		end
		local item = wanted(bot)
		if item then
			if go(bot, item, 6, 20, false) then
				c.press(item)
				clock.sleep(0.5)
			end
			if item.Parent then
				bot.shunned[item] = clock.now
			end
			return true
		end
		return false
	end

	-- A bomb where many stand, or on something that will not fall.
	local function throwOne(bot: any): boolean
		local c = bot.c
		if clock.now < (bot.throwAt or 0) or (c.get("Loadout", "ThrowableId") or "") == "" then
			return false
		end
		local root = c.root()
		local best, most = nil, 0
		for _, item in bot.seen do
			if item.far > 18 and item.far < 60 and item.entry.root.Parent then
				local at = item.entry.root.Position
				local count = if BOSS[item.entry.kind] then 5 else 0
				for _, other in bot.seen do
					if other.entry.root.Parent and flat(other.entry.root.Position, at) < 12 then
						count += 1
					end
				end
				for _, mate in bot.team.clients do
					local there = mate.root()
					if there and flat(there.Position, at) < 14 then
						count = 0
					end
				end
				if count > most then
					best, most = at, count
				end
			end
		end
		if best and most >= 5 then
			bot.throwAt = clock.now + 6
			bot.busy = "throw"
			c.use("Throwable", best + create(0, magnitude(best - root.Position) * 0.12, 0))
			clock.sleep(1)
			bot.busy = nil
			changeTo(bot, "Primary")
			return true
		end
		return false
	end

	--[[ Stays about a place: walks back when it has got too far from it, otherwise a few steps now and then. ]]
	local function stay(bot: any, place: vector, within: number)
		bot.anchor, bot.leash = place, within
		local root = bot.c.root()
		if flat(root.Position, place) > within then
			go(bot, place, math.max(within * 0.6, 3), 12, false, function()
				return bot.team.alarm == true
			end)
		elseif burning(bot) or pressed(bot, false) then
			giveWay(bot)
			clock.sleep(0.25)
		else
			clock.sleep(0.3)
		end
	end

	-- ── Campaign ────────────────────────────────────────────────────────────

	--[[ How long somebody of skill 0.5 stands at the box, at the ladder's first level (docs/CAMPAIGN.md: 10 to 25
	     seconds there, 25 to 45 at the fifth). ]]
	local BOARD = {
		Connect = 17,
		Code = 5,
		Switches = 7,
		WireMatch = 11,
		VoltageMatch = 16,
		PhaseAlign = 20,
		Echo = 13,
		Dial = 13,
		Crank = 13,
	}
	local function secondsFor(bot: any, name: string, level: number?): number
		return (BOARD[name] or 14) * (1 + 0.23 * ((level or 1) - 1)) * mix(1.4, 0.6, bot.skill)
	end
	-- Whether the first try is a wrong one.
	local function slips(bot: any, book: any, key: string): boolean
		if book["tried" .. key] then
			return false
		end
		book["tried" .. key] = true
		return rng:NextNumber() < mix(0.5, 0.1, bot.skill)
	end

	--[[ One step of a sealed tower's puzzle, by the one of the team who has taken it on. ]]
	local function puzzleStep(bot: any, index: number, tower: any)
		local c = bot.c
		local loads, paper, plate = {}, nil, nil
		for _, entry in S.puzzles.rows(index) do
			local row = entry.row
			if row.role == "plate" then
				plate = entry
			elseif row.live and row.role == "load" then
				table.insert(loads, entry)
			elseif row.live and row.role == "paper" and not entry.target:GetAttribute("FL_TowerNoteRead") then
				paper = paper or entry
			end
		end
		if not plate then
			clock.sleep(0.5)
			return
		end
		local puzzle = plate.row.puzzle
		local kind, step = puzzle.kind, puzzle.step
		local book = bot.team.books[index] or {}
		bot.team.books[index] = book
		-- What is to be done now has to be read, understood and shouted about first.
		local now_ = index .. kind .. tostring(step)
		if book.at ~= now_ then
			book.at = now_
			local ends = clock.now + roll(1.5, 5) * mix(1.4, 0.6, bot.skill)
			while clock.now < ends and able(bot) do
				if pressed(bot, false) then
					giveWay(bot)
				end
				clock.sleep(0.25)
			end
			return
		end
		local function moved(): boolean
			return tower:GetAttribute("FL_TowerState") ~= "Sealed"
				or puzzle.step ~= step
				or puzzle.solved == true
		end
		local carrying = (c.get("Player", "CarryingWhat") or "") ~= ""
			or c.get("Player", "CarryingFuse") ~= nil

		if (kind == "Fuse" and step ~= "Connect") or kind == "Fuel" or kind == "Key" then
			if carrying then
				if go(bot, plate.target, 7, 40, true, moved) then
					if kind == "Fuel" then
						hold(bot, plate.target, G.lib("Config/CampaignConfig").TowerPuzzles.PourSeconds)
					else
						c.press(plate.target, { act = "fit" })
						clock.sleep(0.6)
					end
				end
				return
			end
			table.sort(loads, function(a, b)
				local from = c.root().Position
				return flat(spotOf(a.target), from) < flat(spotOf(b.target), from)
			end)
			local load_ = loads[1]
			if load_ then
				if go(bot, load_.target, 6, 40, true, moved) then
					c.press(load_.target, { act = "take" })
					clock.sleep(0.6)
				end
				return
			end
			-- One of the horde has it.
			for _, item in I.tagEntry("FL_TowerKey").order do
				if item:IsA("Model") and item:FindFirstChildOfClass("Humanoid") and item._w then
					bot.team.prey = item
					go(bot, item, 24, 10, false, function()
						return moved() or not item.Parent or bot.target ~= nil and bot.target.model == item
					end)
					clock.sleep(0.4)
					return
				end
			end
			clock.sleep(0.5) -- a friend is on the way with it
		elseif kind == "Fuse" then
			if go(bot, plate.target, 6, 40, true, moved) then
				c.press(plate.target, { act = "open" })
				if workOn(bot, book, "Connect", secondsFor(bot, "Connect", puzzle.level)) and not moved() then
					local answer = S.puzzles.wire(puzzle.deal)
					if answer and slips(bot, book, "Connect") then
						answer[#answer] += 8 -- two tiles turned round once more than they had to be: no clean job
					end
					c.press(plate.target, { act = "connect", answer = answer })
					clock.sleep(1)
				end
			end
		elseif paper and (kind == "Code" or kind == "Switches") then
			if go(bot, paper.target, 6, 40, true, moved) then
				c.press(paper.target, { act = "read" })
				bot.busy = "read"
				clock.sleep(mix(3.5, 1.8, bot.skill))
				bot.busy = nil
			end
		elseif go(bot, plate.target, 6, 40, true, moved) then
			if kind == "Code" then
				if workOn(bot, book, "Code", secondsFor(bot, "Code", puzzle.level)) and not moved() then
					local code = puzzle.answer
					if slips(bot, book, "Code") then
						code = string.reverse(code)
						book.Code = 0
					end
					c.press(plate.target, { act = "code", code = code })
				end
			elseif kind == "Switches" then
				c.press(plate.target, { act = "open" })
				if
					workOn(bot, book, "Switches", secondsFor(bot, "Switches", puzzle.level)) and not moved()
				then
					local order = table.clone(puzzle.order)
					if slips(bot, book, "Switches") then
						order[1], order[2] = order[2], order[1]
						book.Switches = secondsFor(bot, "Switches", puzzle.level) * 0.5
					end
					c.press(plate.target, { act = "switches", answer = order })
				end
			else
				local board = puzzle.panelKind
				c.press(plate.target, { act = "open" })
				if workOn(bot, book, "Panel", secondsFor(bot, board, puzzle.level)) and not moved() then
					local answer = S.puzzles.answer(puzzle.deal)
					if answer and slips(bot, book, "Panel") then
						answer[1], answer[2] = answer[2] or 0, answer[1]
						book.Panel = secondsFor(bot, board, puzzle.level) * 0.6
					end
					c.press(plate.target, { act = "panel", answer = answer })
				end
			end
			clock.sleep(1.8)
		end
	end

	-- A place of its own for each round one middle.
	local function placeRound(bot: any, middle: vector, out: number): vector
		local angle = bot.index * math.pi * 2 / math.max(#bot.team.bots, 1) + 0.4
		return middle + create(math.cos(angle) * out, 0, math.sin(angle) * out)
	end

	local function campaign(bot: any)
		local c, team = bot.c, bot.team
		local state = attr("FL_CampaignState")
		if state == "Cutscene" or state == "Ended" then
			clock.sleep(0.5)
			return
		end
		-- The one who does things is the first who is on their feet.
		local worker
		for _, mate in team.bots do
			if not mate.c.gone and able(mate) then
				worker = mate
				break
			end
		end
		-- Whoever has it in their hands keeps at it.
		for _, mate in team.bots do
			if not mate.c.gone and able(mate) and (mate.c.get("Player", "CarryingWhat") or "") ~= "" then
				worker = mate
			end
		end
		local mast = attr("FL_CampaignMast")
		if attr("FL_CampaignPowered") == true then
			if attr("FL_CampaignDoorOpen") == true then
				local exit = attr("FL_CampaignExit")
				local at = attr("FL_WaypointPosition") or (exit and exit.Position) or mast
				if at then
					bot.hurry = true
					bot.anchor, bot.leash = at, 4
					if not go(bot, at, 4, 20, true) then
						clock.sleep(0.2)
					end
					bot.hurry = false
					return
				end
			end
			stay(bot, placeRound(bot, mast or bot.home, 7), 16)
			return
		end
		local target = attr("FL_CampaignTarget") or 0
		local tower = target > 0 and S.puzzles.towers()[target]
		if tower then
			local middle = spotOf(tower)
			local doing = tower:GetAttribute("FL_TowerState")
			if doing == "Sealed" then
				if worker == bot then
					bot.anchor, bot.leash = middle, 45
					puzzleStep(bot, target, tower)
				else
					-- The others go along and keep them off.
					local there = worker and worker.c.root()
					stay(bot, placeRound(bot, if there then there.Position else middle, 8), 14)
				end
			else
				team.prey = nil
				stay(bot, placeRound(bot, middle, 6), 6)
			end
			return
		end
		if mast and state == "Unlocked" then
			if worker == bot then
				local switch
				for _, item in I.tagEntry("FL_CampaignPower").order do
					switch = if item._w then item else switch
				end
				local at = if switch then spotOf(switch) else mast
				bot.anchor, bot.leash = at, 20
				if go(bot, at, 5, 40, true) and switch then
					hold(bot, switch, 4.2, function()
						return attr("FL_CampaignPowered") == true
					end)
				end
			else
				stay(bot, placeRound(bot, mast, 8), 14)
			end
			return
		end
		-- Between two towers, or in the prep: along the arrow, with the others.
		local arrow = attr("FL_WaypointPosition")
		stay(
			bot,
			placeRound(bot, if arrow and attr("FL_WavePhase") ~= "Prep" then arrow else bot.home, 8),
			16
		)
	end

	-- ── the other modes ─────────────────────────────────────────────────────

	local function classic(bot: any)
		-- Last Light: whoever stands in the circle at the bell is taken out.
		if attr("FL_WaypointLabel") == "EVAC" and attr("FL_WaypointPosition") then
			local at = attr("FL_WaypointPosition")
			bot.hurry = true
			stay(bot, placeRound(bot, at, 4), 7)
			bot.hurry = false
			return
		end
		stay(bot, bot.home, 24)
	end

	local function everyMan(bot: any)
		local middle = attr("FL_LightCentre")
		local at = attr("FL_LightAt") or 0
		local root = bot.c.root()
		if middle and at > 0 and G.services.Workspace:GetServerTimeNow() > at - 25 then
			local width = math.max((attr("FL_LightTo") or 40) * 0.6, 3)
			stay(bot, placeRound(bot, middle, width * 0.5), width)
			return
		end
		-- People keep to themselves and look for things at first; then they go after the nearest of the others.
		bot.huntAt = bot.huntAt or clock.now + roll(60, 200)
		if clock.now < bot.huntAt then
			stay(bot, bot.home, 40)
			return
		end
		local best, far = nil, math.huge
		for _, other in G.clients do
			local there = other ~= bot.c and not other.gone and other.root()
			if there and upright(other) and flat(there.Position, root.Position) < far then
				best, far = there.Position, flat(there.Position, root.Position)
			end
		end
		stay(bot, best or bot.home, 30)
	end

	-- A player on the infected side: picks a class whenever it may, runs at the nearest survivor, jumps for its ability.
	local CLASSES = { "Hunter", "Charger", "Jockey", "Boomer", "Tongue", "Spitter", "Tank" }
	local function infectedSide(bot: any)
		local c = bot.c
		bot.ghost = true
		local options = c.last.InfectedSpawnOptions and c.last.InfectedSpawnOptions[1]
		local versus = S.service("VersusService")
		if not versus:getControlledModel(c.player) then
			local kinds = options and options.kinds or CLASSES
			if #kinds > 0 and clock.now >= (bot.classAt or 0) then
				bot.classAt = clock.now + 2.5
				c.fire("RequestInfectedSpawn", kinds[rng:NextInteger(1, #kinds)])
			end
			-- Not in sight of them, and not far.
		end
		local root = c.root()
		if not root then
			clock.sleep(0.4)
			return
		end
		local best, far = nil, math.huge
		for _, other in G.clients do
			local there = other ~= c and not other.gone and other.root()
			if there and other.get("Player", "VersusRole") == "Survivor" and other.state() ~= "Dead" then
				local d = flat(there.Position, root.Position)
				if d < far then
					best, far = there.Position, d
				end
			end
		end
		if best then
			local body = versus:getControlledModel(c.player)
			if body then
				if far > 4 and (not c.going or clock.now >= (bot.headAt or 0)) then
					bot.headAt = clock.now + 2
					c.head(best, 3)
				end
				if far < 45 and clock.now >= (bot.jumpAt or 0) then
					bot.jumpAt = clock.now + 1.5
					local humanoid = c.humanoid()
					if humanoid then
						humanoid.Jump = false
						humanoid.Jump = true
					end
				end
			elseif far > 60 or far < 35 then
				local away = (root.Position - best) * FLAT
				local way = if magnitude(away) > 1 then normalize(away) else create(1, 0, 0)
				c.head(best + way * 48, 6)
				clock.sleep(1)
			end
		end
		clock.sleep(0.25)
	end

	local function feet(bot: any)
		local c = bot.c
		local phase = attr("FL_WavePhase")
		-- READY, when they have looked round.
		if phase == "Prep" and attr("FL_ReadyHold") == true and not c.get("Player", "Ready") then
			bot.readyIn = bot.readyIn or clock.now + roll(3, 14)
			if clock.now >= bot.readyIn then
				c.fire("SetReady", true)
				bot.readyIn = clock.now + 3
			end
		elseif phase ~= "Prep" then
			bot.readyIn = nil
		end
		local mode = attr("FL_Mode")
		bot.alone = mode == "EveryMan"
		if mode == "Versus" and c.get("Player", "VersusRole") == "Infected" then
			infectedSide(bot)
			return
		end
		bot.ghost = false
		if not c.root() or not able(bot) then
			bot.goal = nil
			clock.sleep(0.3)
			return
		end
		bot.home = bot.home or c.root().Position
		if burning(bot) then
			giveWay(bot)
			clock.sleep(0.25)
			return
		end
		for item, at in bot.shunned do
			if clock.now - at > 45 then
				bot.shunned[item] = nil
			end
		end
		local friend, holder = friendInNeed(bot)
		if friend then
			help(bot, friend, holder)
			clock.sleep(0.1)
			return
		end
		if throwOne(bot) or healSelf(bot) then
			return
		end
		if fetch(bot) then
			return
		end
		if mode == "Campaign" then
			campaign(bot)
		elseif mode == "EveryMan" then
			everyMan(bot)
		else
			classic(bot)
		end
	end

	-- ── a team ──────────────────────────────────────────────────────────────

	local function counted(bot: any)
		local last = "Healthy"
		clock.task.spawn(function()
			while not bot.c.gone do
				clock.sleep(0.1)
				local state = bot.c.state()
				if state ~= last then
					if state == "Incapacitated" then
						bot.downs += 1
					elseif state == "Dead" then
						bot.deaths += 1
					elseif state == "Pinned" then
						bot.held += 1
					end
					last = state
				end
			end
		end)
		bot.c.on("HitConfirmed", function(hit)
			-- One bullet may go through three of them: it has hit once.
			if type(hit) == "table" and hit.shot and hit.shot ~= bot.lastHit then
				bot.lastHit = hit.shot
				bot.hits += 1
				if hit.isHeadshot then
					bot.heads += 1
				end
			end
		end)
	end

	--[[ These clients play from now on. `options`: skill (one number, or one for each). Gives the team: `bots`, and
	     each of them with shots, hits, heads, downs, deaths, held. ]]
	function B.team(clients: { any }, options: any?): any
		options = options or {}
		local team = { clients = clients, bots = {}, books = {}, prey = nil }
		for i, c in clients do
			local skill = if type(options.skill) == "table" then options.skill[i] else options.skill
			B.add(team, c, skill)
		end
		return team
	end

	--[[ One more in a team: who came later, or came back. ]]
	function B.add(team: any, c: any, skill: number?): any
		local bot = {
			c = c,
			team = team,
			index = #team.bots + 1,
			skill = math.clamp(skill or 0.5, 0, 1),
			on = true,
			facing = create(1, 0, 0),
			known = {},
			seen = {},
			near = {},
			shunned = {},
			lookAt = clock.now + rng:NextNumber() * 0.2,
			readyAt = 0,
			shoveAt = 0,
			burst = 0,
			shots = 0,
			hits = 0,
			heads = 0,
			downs = 0,
			deaths = 0,
			held = 0,
		}
		table.insert(team.bots, bot)
		table.insert(B.list, bot)
		if not table.find(team.clients, c) then
			table.insert(team.clients, c)
		end
		counted(bot)
		clock.task.spawn(function()
			while not c.gone and bot.on do
				hands(bot)
				clock.sleep(0.05)
			end
		end)
		clock.task.spawn(function()
			while not c.gone and bot.on do
				local at = clock.now
				feet(bot)
				if clock.now == at then
					clock.sleep(0.1)
				end
			end
		end)
		return bot
	end

	--[[ They let go of the controls. ]]
	function B.stop(team: any)
		for _, bot in team.bots do
			bot.on = false
			bot.c.order += 1
		end
	end

	-- ── a whole round ───────────────────────────────────────────────────────

	--[[
		A round from the menu to its end, played by bots, and what came of it. `options`: those of S.round, `skill`, and
		`every` (called twice a second with the clients), `limit` (seconds of play; 3000). The one table that comes back is
		what bench.py writes down: won, outcome, wave, towers, minutes, and `players` with a row for each.
	]]
	function B.playRound(options: any): any
		local clients = S.round(options)
		local profiles = S.service("ProfileService")
		local before, ended = {}, nil
		for _, c in clients do
			S.till(function()
				return c.gone or profiles:isReady(c.player)
			end, 40, c.name .. "'s profile is there")
			before[c] = { dollars = profiles:getDollars(c.player), xp = profiles:getXp(c.player) }
			c.on("RoundEnded", function(payload)
				ended = ended or payload
			end)
		end
		local team = B.team(clients, { skill = options.skill })
		if options.started then
			options.started(team)
		end
		local limit = clock.now + (options.limit or 3000)
		local wave, most, lit, total, powered = 0, 0, 0, 0, false
		local places = {}
		while not ended and clock.now < limit do
			clock.sleep(0.5)
			-- Campaign's finale is wave 13 to 15 of the table whenever it comes: there the true count is another one.
			wave = math.max(
				wave,
				attr(if options.mode == "Campaign" then "FL_CampaignWave" else "FL_WaveIndex") or 0
			)
			powered = powered or attr("FL_CampaignPowered") == true
			most = math.max(most, attr("FL_InfectedAlive") or 0)
			local ever = attr("FL_CampaignTowersEver") or 0
			if ever > lit then
				lit = ever
				places[lit] = math.floor(clock.now)
			end
			total = math.max(total, attr("FL_CampaignTowersTotal") or 0)
			if options.every then
				options.every(clients, team)
			end
		end
		clock.sleep(2) -- the pay comes with the poster
		local out = {
			won = ended ~= nil and ended.outcome == "Victory",
			outcome = if ended then ended.outcome else "never ended",
			wave = wave,
			towers = lit,
			towersTotal = total,
			powered = powered,
			minutes = if ended then (ended.elapsed or 0) / 60 else -1,
			most = most,
			players = {},
			payload = ended,
			clients = clients,
			team = team,
		}
		for i, c in clients do
			local bot = team.bots[i]
			local row: any = {
				name = c.name,
				kills = c.get("Player", "RoundKills") or 0,
				downs = bot.downs,
				deaths = bot.deaths,
				held = bot.held,
				shots = bot.shots,
				hits = bot.hits,
				heads = bot.heads,
			}
			if not c.gone then
				row.dollars = profiles:getDollars(c.player) - before[c].dollars
				row.xp = profiles:getXp(c.player) - before[c].xp
			end
			table.insert(out.players, row)
		end
		return out
	end

	return B
end
