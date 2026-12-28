--[[
	fix_near_worst — a special that is going back to have room for its leap (InfectedConfig.Near, Support.makeRoom), and
	what can happen to it in the middle of that: a shove, a pipe bomb, CRYO BLAST that comes, or that wears off, just
	then, somebody who steps behind a wall, somebody who dies, closes the game or goes to the menu, and its own death.
	Whatever it is, the body is the brain's again, at the speed the brain wants, and it goes for them again.

	only=<case> kind=<kind> for one of them.
]]

local ORDER = { "Charger", "Hunter", "Jockey", "Tongue" }
local TELL = { Charger = "windup", Hunter = "crouch", Jockey = "gather", Tongue = "aim" }

return {
	seconds = 3000,
	config = { studio = true, maps = "bare" },
	run = function(S)
		local checks = S.use("checks")
		local core = S.G.core
		local T, new = core.T, core.I.Instance.new
		local V3, CF, at = T.Vector3, T.CFrame, vector.create
		local clients = S.round({ map = "Clinton", players = 4, difficulty = "Easy" })
		S.ready(clients)
		local infected, survivors = S.service("InfectedService"), S.service("SurvivorService")
		S.expect(checks.switch("God:on"))
		local spawn = infected.spawn
		infected.spawn = function()
			return nil
		end
		infected:despawnAll()
		local root = S.service("MapService"):getCurrentRoot()
		local X, Z = -90, -90
		local wall
		local function box(size, position)
			local p = new("Part")
			p.Name, p.Size, p.Position, p.Anchored, p.Material = "TestWall", size, position, true, "Concrete"
			p.Parent = root
			return p
		end
		box(V3.new(1600, 2, 1600), V3.new(X, -0.99, Z))

		local function near(a, b)
			return math.abs(a - b) < 0.1
		end

		-- One of them five studs from Ana, up to the moment it goes back. The others are far off and on their own.
		local function begin(kind, victim, before)
			infected:despawnAll()
			if wall then
				wall:Destroy()
				wall = nil
			end
			for i, c in clients do
				if not c.gone and c ~= victim and c.state() ~= "Spectating" then
					c.place(at(X + 500, 0.2, Z + i * 12))
				end
			end
			survivors:clearPinned(victim.player)
			if victim.state() ~= "Healthy" then
				survivors:spawnSurvivor(victim.player)
				S.wait(0.5)
			end
			victim.place(at(X, 0.2, Z))
			S.wait(0.4)
			local from = V3.new(X, 3, Z + 5)
			local body = spawn(infected, kind, from, CF.lookAt(from, V3.new(X, 3, Z)))
			local brain = infected:getBrain(body)
			if before then
				S.wait(0.3)
				before(brain)
			end
			local ok = S.till(function()
				return brain.acting == "back"
			end, 9, "a " .. kind .. " that goes back")
			S.wait(0.1)
			return if ok then body else nil, brain, body:FindFirstChildOfClass("Humanoid")
		end

		-- The body is the brain's, and as fast as the brain thinks it is.
		local function free(case, kind, brain, humanoid, within: number)
			local ok = S.till(function()
				return not brain.paused and brain.acting ~= "back"
			end, within, string.format("%s: the %s is let go", case, kind))
			if ok then
				S.wait(0.15)
				if not brain.paused then
					S.expect(
						near(humanoid.WalkSpeed, brain.speed),
						"%s: a %s runs at %.1f, and its brain wants %.1f",
						case,
						kind,
						humanoid.WalkSpeed,
						brain.speed
					)
				end
			end
		end
		local function again(case, kind, brain, within: number)
			S.till(function()
				return brain.acting == TELL[kind]
			end, within, string.format("%s: the %s goes for somebody", case, kind))
		end

		local cases = {}
		function cases.shove(kind)
			local body, brain, humanoid = begin(kind, clients[1])
			if body then
				infected:stagger(body, V3.new(0, 0, 1), 1.2)
				S.wait(0.1)
				S.expect(humanoid.WalkSpeed == 0, "a shoved %s walks on at %.1f", kind, humanoid.WalkSpeed)
				S.wait(1.6)
				free("shove", kind, brain, humanoid, 3)
				again("shove", kind, brain, 9)
			end
		end
		function cases.bomb(kind)
			local body, brain, humanoid = begin(kind, clients[1])
			if body then
				brain:lureTo(V3.new(X + 40, 3, Z + 40), 4)
				S.wait(0.2)
				S.expect(not brain.paused, "a pipe bomb has no hold of a %s that goes back", kind)
				free("bomb", kind, brain, humanoid, 1)
			end
		end
		function cases.thaws(kind)
			local body, brain, humanoid = begin(kind, clients[1], function(brain)
				brain:chill(0.4, 60)
			end)
			if body then
				brain.chillUntil = 0 -- it wears off now
				S.wait(0.2)
				wall = box(V3.new(60, 14, 1), V3.new(X, 7, Z + 2))
				free("thaws", kind, brain, humanoid, 2)
			end
		end
		function cases.freezes(kind)
			local body, brain, humanoid = begin(kind, clients[1])
			if body then
				brain:chill(0.4, 6)
				S.wait(0.2)
				S.expect(
					humanoid.WalkSpeed < 12,
					"a %s that goes back through CRYO BLAST is at %.1f",
					kind,
					humanoid.WalkSpeed
				)
				wall = box(V3.new(60, 14, 1), V3.new(X, 7, Z + 2))
				free("freezes", kind, brain, humanoid, 2)
			end
		end
		function cases.hides(kind)
			local body, brain, humanoid = begin(kind, clients[1])
			if body then
				wall = box(V3.new(60, 14, 1), V3.new(X, 7, Z + 2))
				free("hides", kind, brain, humanoid, 2)
			end
		end
		function cases.killed(kind)
			local body, brain = begin(kind, clients[1])
			if body then
				infected:damage(
					body,
					100000,
					S.lib("Types").newDamageContext({
						attacker = clients[1].player,
						damageType = "Bullet",
						region = "Torso",
					})
				)
				S.wait(0.5)
				S.expect(infected:getBrain(body) == nil or brain.destroyed, "a dead %s still thinks", kind)
			end
		end
		function cases.dies(kind)
			local body, brain, humanoid = begin(kind, clients[1])
			if body then
				survivors:kill(clients[1].player, { damageType = "Environment" })
				free("dies", kind, brain, humanoid, 2.5)
			end
		end

		for _, case in { "shove", "bomb", "thaws", "freezes", "hides", "killed", "dies" } do
			for _, kind in ORDER do
				if S.opt("only", case) == case and S.opt("kind", kind) == kind then
					cases[case](kind)
				end
			end
		end
		-- And those who are gone for good, one for each of two kinds.
		if S.opt("only", "gone") == "gone" then
			local body, brain, humanoid = begin("Hunter", clients[2])
			if body then
				S.leave(clients[2])
				free("closes the game", "Hunter", brain, humanoid, 2.5)
			end
			body, brain, humanoid = begin("Tongue", clients[3])
			if body then
				clients[3].fire("LeaveMatch")
				free("goes to the menu", "Tongue", brain, humanoid, 2.5)
			end
			body = begin("Charger", clients[4])
			S.expect(body ~= nil)
			checks.switch("EndRound:wipe") -- the round is over in the middle of it
			S.wait(3)
		end
		infected.spawn = spawn
	end,
}
