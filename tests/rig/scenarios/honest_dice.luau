--[[
	honest_dice — somebody honest on a line made up by the dice, and nobody noticed (Security/MoveWatch). Unlike
	watch_lines, where the engine's body walks and is only reported late, the player's own machine is worked out here by
	itself: it runs, stands, slides, jumps, takes adrenaline and is stopped by walls at the speed it last heard of, while
	the server throws them, carries them off or slows them, and hears of each other only when the line is there. For a
	moment after a dead line the server is told where a machine is that has not heard yet that it was moved.

	`sets=` lines of a minute each, `seed=`; what is on a line: dead for up to ten seconds, there at once or gliding, the
	body thought on or standing meanwhile, one to twenty places a second.
]]

return {
	seconds = 60000,
	config = { studio = true },
	run = function(S)
		local L = S.use("watch_lib")
		local checks = S.use("checks")
		local T = S.G.core.T
		local V, CF = T.Vector3, T.CFrame
		local dice = T.Random.new(1000 + S.opt("seed", 1))
		local clients = S.round({ map = S.opt("map", "Clinton"), players = 2 })
		S.ready(clients)
		local ana = clients[1]
		local survivors = S.service("SurvivorService")
		local PA = S.lib("Net/Attributes").Player
		local Slide = S.lib("Config/GameConfig").Slide
		local world = S.world()
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(6)
		-- A floor of its own over the map, with walls on it that belong to the map.
		local map = S.service("MapService"):getCurrentRoot()
		local high = V.new(0, 400, 0)
		local function make(size, frame)
			local p = S.G.core.I.Instance.new("Part")
			p.Size, p.CFrame, p.Anchored = size, frame, true
			p.Parent = map
			return p
		end
		make(V.new(1600, 1, 1600), CF.new(high - V.new(0, 3.5, 0)))
		for _ = 1, 260 do
			make(
				V.new(dice:NextNumber(6, 50), 12, dice:NextNumber(0.6, 3)),
				CF.new(high + V.new(dice:NextNumber(-380, 380), 3, dice:NextNumber(-380, 380)))
					* CF.Angles(0, dice:NextNumber(0, 3.1), 0)
			)
		end
		local params = T.RaycastParams.new()
		params.FilterType = S.G.core.A.enums.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map }
		local function free(from, way)
			local long = way.Magnitude
			return long < 1e-3 or world:Raycast(from, way + way.Unit * 1.6, params) == nil
		end

		local minutes, throws, hangs = 0, 0, 0
		for index = 1, S.opt("sets", 6) do
			local line = {
				every = ({ 0, 0, 0.1, 0.25, 0.5, 1 })[dice:NextInteger(1, 6)],
				dead = dice:NextNumber(0.3, 10),
				alive = dice:NextNumber(0.4, 8),
				glide = ({ 0, 0, 0.3, 0.8, 1.4 })[dice:NextInteger(1, 5)],
				on = dice:NextNumber() < 0.35,
				talks = dice:NextNumber() < 0.6,
			}
			if not ana.root() then
				survivors:spawnSurvivor(ana.player)
				S.wait(2)
			end
			-- Their machine: where it has them, how fast they may go as far as it knows.
			local mine = high + V.new(dice:NextNumber(-250, 250), 0, dice:NextNumber(-250, 250))
			local heading, pace, hop, slid, busy = V.new(1, 0, 0), 26, 0, 0, 0
			local told, went, toldAt = mine, V.new(0, 0, 0), 0
			ana.body():PivotTo(CF.new(mine))
			L.say(ana, mine)
			L.watch:excuse(ana.player, 0.1, "a test")
			S.wait(2)
			table.clear(L.notes)

			local queue = {} -- what they have sent and what has not come in
			local ends, last = S.now() + 60, S.now()
			local isDead, turnAt = false, S.now() + line.alive
			local back, from = -99, mine
			local thrown = nil :: any
			local unheard = nil :: any -- the server has moved them, and their machine does not know
			local nextThrow, nextWord = S.now() + dice:NextNumber(4, 18), 0
			while S.now() < ends and ana.root() do
				S.wait(0)
				local now = S.now()
				local dt = now - last
				last = now
				local root = ana.root()
				if not root then
					break
				end
				-- the line
				if now >= turnAt then
					isDead = not isDead
					turnAt = now + (if isDead then line.dead else line.alive) * dice:NextNumber(0.5, 1.3)
					if isDead then
						hangs += 1
					else
						back, from = now, told
						for _, word in queue do
							word()
						end
						table.clear(queue)
						if unheard then
							unheard.till = now + 0.15
						end
					end
				end
				local function say(word)
					if isDead then
						table.insert(queue, word)
					else
						word()
					end
				end
				if not isDead then
					pace = ana.humanoid().WalkSpeed
				end
				-- their legs
				if now >= busy then
					busy = now + dice:NextNumber(0.4, 3)
					local angle = dice:NextNumber(0, 6.28)
					heading = V.new(math.cos(angle), 0, math.sin(angle))
					local what = dice:NextInteger(1, 10)
					if what <= 2 then
						heading = V.new(0, 0, 0)
					elseif what == 3 and slid <= now - 1.6 then
						slid = now
						busy = now + 0.9
						say(function()
							ana.player:SetAttribute(PA.IsSliding, true)
						end)
						S.G.core.S.task.delay(0.9, function()
							say(function()
								ana.player:SetAttribute(PA.IsSliding, false)
							end)
						end)
					elseif what == 4 then
						hop = now
					elseif what == 5 and dice:NextNumber() < 0.3 then
						say(function()
							survivors:applyPills(ana.player, "Adrenaline")
						end)
					elseif what == 6 then
						ana.player:SetAttribute(PA.SpeedDrag, if dice:NextNumber() < 0.5 then 0.45 else nil)
					end
				end
				if line.talks and now >= nextWord then
					nextWord = now + dice:NextNumber(0.1, 0.4)
					local on = dice:NextNumber() < 0.5
					say(function()
						ana.fire("SetAimState", on)
					end)
				end
				if thrown == nil or unheard then
					local fast = if now - slid < 0.9
						then math.max(Slide.SpeedMax - 30 * (now - slid), 14)
						else pace
					local step = heading * fast * dt
					if free(mine, step) then
						mine += step
					else
						heading = -heading
					end
				end
				local up = math.max(50 * (now - hop) - 98 * (now - hop) ^ 2, 0)
				-- what the server does to them
				if thrown then
					if now < thrown.till then
						local step = thrown.way * dt
						if free(thrown.at, step) then
							thrown.at += step
						end
						told = thrown.at
						root.CFrame = CF.new(told)
						L.say(ana, told)
						continue
					end
					root:SetNetworkOwnershipAuto()
					unheard = { at = thrown.at, till = if isDead then nil else now + 0.15 }
					thrown = nil
					back, from = -99, told
				elseif now >= nextThrow and not unheard then
					nextThrow = now + dice:NextNumber(6, 25)
					throws += 1
					local angle = dice:NextNumber(0, 6.28)
					thrown = {
						at = V.new(told.X, high.Y, told.Z),
						till = now + dice:NextNumber(0.5, 2.2),
						way = V.new(math.cos(angle), 0, math.sin(angle)) * dice:NextNumber(20, 80),
					}
					root:SetNetworkOwner(nil)
				end
				if unheard and unheard.till and now >= unheard.till then
					mine = unheard.at
					unheard = nil
				end
				-- what the server is told
				if isDead then
					if line.on and not unheard then
						told += went * dt
					end
				elseif now - back < line.glide and not unheard then
					told = from + (mine + V.new(0, up, 0) - from) * ((now - back) / line.glide)
				elseif now - toldAt >= line.every or now == back then
					local was, since = told, now - toldAt
					told, toldAt = mine + V.new(0, up, 0), now
					went = if since < 0.3 and since > 0 then (told - was) / since else V.new(0, 0, 0)
					if went.Magnitude > 45 then
						went = V.new(0, 0, 0) -- (a leap is no speed, and no machine says that it goes so fast)
					end
				end
				root.CFrame = CF.new(told)
				root.AssemblyLinearVelocity = V.new(0, 0, 0)
				L.say(ana, told)
			end
			ana.player:SetAttribute(PA.SpeedDrag, nil)
			ana.player:SetAttribute(PA.IsSliding, false)
			if ana.root() then
				ana.root():SetNetworkOwnershipAuto()
			end
			minutes += 1
			L.nobody(
				string.format(
					"line %d: %.2f s between places, dead %.1f, alive %.1f, glides %.1f%s%s",
					index,
					line.every,
					line.dead,
					line.alive,
					line.glide,
					if line.on then ", thought on" else "",
					if line.talks then ", talks" else ""
				)
			)
		end
		S.log("%d minutes, %d hangs, moved by the server %d times", minutes, hangs, throws)
	end,
}
