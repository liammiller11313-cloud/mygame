--[[
	cheater_watch — ways past Security/MoveWatch for somebody who has read it, and ways to have it write somebody else down.

	`part=self`: hovering an arm's length over the heads of the horde, where no claw reaches; flying on the shots of a Tool that
	throws its owner; standing on something loose of one's own that is never still. Each is noticed.
	`part=others`: a loose thing one's game owns, thrown at a friend, again and again, and one that pushes them along; a
	friend who walks out from under a press. Nobody else stands in the book for it, and with Act on nobody else is moved.
	`part=honest`: what looks like the first ones and is not: hopping for half a minute, on the ground, under a low ceiling and
	in a crowd, on edges and beams, a chain of a Tool's own shots that never touches the ground. Nobody is noticed.
	`part=lines`: the honest ones once more over lines the dice make up, `sets=` of them, `seed=`; the whole time in the air or
	on something narrow, which the walks of watch_lines hardly are.
	Without `part` the first three.
]]

return {
	seconds = 3000,
	config = { studio = true },
	run = function(S)
		local L = S.use("watch_lib")
		local checks = S.use("checks")
		local T, I = S.G.core.T, S.G.core.I
		local V, CF = T.Vector3, T.CFrame
		local spawn = S.G.core.S.task.spawn
		local clients = S.round({ map = S.opt("map", "Clinton"), players = 3 })
		S.ready(clients)
		local eve, ben = clients[1], clients[2]
		local world = S.world()
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(8)
		local open = L.open(eve.root().Position, 60)
		S.expect(open ~= nil, "no open ground")
		local floor = open.Y - 3
		local part = S.opt("part", "")
		local made = {}
		local function make(size, at, loose)
			local p = I.Instance.new("Part")
			p.Size, p.CFrame, p.Anchored = size, CF.new(at), not loose
			p.Parent = world
			table.insert(made, p)
			return p
		end
		local function fresh(client, at)
			L.say(client, nil)
			client.body():PivotTo(CF.new(at or open))
			client.stand()
			client.root().AssemblyLinearVelocity = V.new(0, 0, 0)
			L.watch:excuse(client.player, 0.1, "put there by the test")
			S.wait(1.8)
			table.clear(L.notes)
		end
		-- (Where the middle of the body is to be. What PivotTo moves is the middle of all of it, bag and gun too.)
		local function move(client, seconds, where)
			return L.move(client, seconds, function(t, from)
				local at, going = where(t, from)
				return at + (client.body():GetPivot().Position - client.root().Position), going
			end)
		end
		local function noticed(what, kind, began, within)
			local first = nil
			for _, note in L.notes do
				first = first or (note.who == eve.name and note.kind == kind and note)
			end
			S.expect(first, "%s was not noticed", what)
			if first then
				S.log("%s: %s after %.1f s", what, kind, first.at - began)
				S.expect(first.at - began <= within, "%s took %.1f s", what, first.at - began)
			end
			S.expect(L.count(nil, ben) == 0, "%s: somebody else was accused", what)
			table.clear(L.notes)
		end
		local function good(what)
			S.wait(1)
			L.nobody(what)
			S.log("%s", what)
		end

		-- The Tool of the Brickbattler's Pack whose scripts throw their owner by themselves, in somebody's hand.
		local function sling(client)
			local Weapons = S.lib("Config/WeaponConfig")
			local shelf = S.G.services.ReplicatedStorage
			for _, name in { "Assets", "Weapons" } do
				local folder = shelf:FindFirstChild(name)
				if not folder then
					folder = I.Instance.new("Folder")
					folder.Name, folder.Parent = name, shelf
				end
				shelf = folder
			end
			local name = Weapons.get("ClassicSlingshot").modelName
			local box = shelf:FindFirstChild(name)
			if not box or not box:IsA("Tool") then
				if box then
					box:Destroy()
				end
				local tool = I.Instance.new("Tool")
				tool.Name = name
				local handle = I.Instance.new("Part")
				handle.Name, handle.Parent = "Handle", tool
				tool.Parent = shelf
			end
			local loadout = S.service("InventoryService"):getLoadout(client.player)
			loadout.Secondary.itemId = "ClassicSlingshot"
			client.fire("SwitchSlot", "Primary")
			S.wait(0.5)
			client.fire("SwitchSlot", "Secondary")
			S.wait(0.5)
			local own = client.body():FindFirstChildOfClass("Tool")
			S.expect(own ~= nil, "the Tool is in their hand")
			return own
		end

		if part == "" or part == "self" then
			for _, high in { 5.2, 6, 7.6 } do
				fresh(eve)
				local began = move(eve, 8, function(t)
					return V.new(
						open.X + math.cos(t) * 12,
						floor + high + math.sin(t * 5) * 0.2,
						open.Z + math.sin(t) * 12
					)
				end)
				noticed(string.format("hovering %.1f studs over the ground", high), "Air", began, 5)
			end

			-- Over a crowd: bodies are under them all the while, that stand, and that run.
			for _, runs in { false, true } do
				fresh(eve)
				local crowd = {}
				for x = -4, 4 do
					for z = -4, 4 do
						local body = make(V.new(3, 5, 3), open + V.new(x * 4, -0.5, z * 4), not runs)
						body.AssemblyLinearVelocity = V.new(0, 0, if runs then 14 else 0)
						table.insert(crowd, body)
					end
				end
				local began = move(eve, 8, function(t)
					return V.new(
						open.X + math.cos(t) * 8,
						floor + 11.5 + math.sin(t * 5) * 0.2,
						open.Z + math.sin(t) * 8
					)
				end)
				noticed("hovering over a crowd that " .. (if runs then "runs" else "stands"), "Air", began, 5)
				for _, body in crowd do
					body:Destroy()
				end
			end

			-- One shot every two seconds, and flying on it for as long as they like.
			fresh(eve)
			local tool = sling(eve)
			local flying = true
			spawn(function()
				while flying do
					I.raise(tool, "Activated")
					S.wait(2)
				end
			end)
			local began = move(eve, 20, function(t)
				return V.new(
					open.X + math.cos(t) * 20,
					floor + 30 + math.sin(t * 2),
					open.Z + math.sin(t) * 20
				)
			end)
			flying = false
			S.wait(0.1)
			noticed("flying on a Tool's shots", "Air", began, 6)
			eve.fire("SwitchSlot", "Primary")

			-- Quite still in the air with a Tool in hand, which sends nothing but its own shots.
			S.wait(4)
			fresh(eve)
			local gun = sling(eve)
			S.wait(3)
			L.say(eve, open + V.new(0, 20, 0))
			S.wait(0.4)
			L.say(eve, open + V.new(0, 26, 0))
			began = S.now()
			for _ = 1, 30 do
				I.raise(gun, "Activated")
				S.wait(0.4)
			end
			noticed("nailed to the air with a Tool in hand", "Air", began, 12)
			L.say(eve, nil)
			eve.fire("SwitchSlot", "Primary")
			S.wait(4)

			-- So fast that it leaps from one look to the next, round and round over the map.
			for _, fast in { 60, 110, 210 } do
				fresh(eve)
				local wide = math.max(fast / 3, 20)
				began = move(eve, 8, function(t)
					local angle = t * fast / wide
					return V.new(open.X + math.cos(angle) * wide, floor + 40, open.Z + math.sin(angle) * wide),
						V.new(-math.sin(angle) * fast, 0, math.cos(angle) * fast)
				end)
				noticed(string.format("flying round at %d a second", fast), "Air", began, 6)
			end

			-- A pellet of their own under their feet that says it is on its way.
			fresh(eve)
			local ball = make(V.new(9, 1, 9), open, true)
			ball:SetNetworkOwner(eve.player)
			began = move(eve, 9, function(t)
				local at = V.new(open.X + math.cos(t * 3) * 22, floor + 30, open.Z + math.sin(t * 3) * 22)
				ball.CFrame = CF.new(at - V.new(0, 3.5, 0))
				ball.AssemblyLinearVelocity = V.new(30, 0, 0)
				return at
			end)
			noticed("riding something loose of their own", "Fast", began, 8)
			ball:Destroy()
		end

		if part == "" or part == "others" then
			local PA = S.lib("Net/Attributes").Player
			for _, act in { false, true } do
				L.Rules.Act = act
				local left = 0
				-- Thrown across the street eight times in a minute by something Eve's game owns.
				for turn = 1, 8 do
					if ben.root() then
						fresh(ben)
					end
					local ball = make(V.new(2, 2, 2), ben.root().Position + V.new(-3, 0, 0), true)
					ball:SetNetworkOwner(eve.player)
					ball.AssemblyLinearVelocity = V.new(9000, 0, 0)
					local x = if open.X > 0 then -1 else 1
					move(ben, 0.6, function(t, from)
						return from + V.new(260 * t * x, 90 * t - 98 * t * t + 6, 0), V.new(260 * x, 90, 0)
					end)
					S.wait(1.5)
					ball:Destroy()
					left += if ben.player:GetAttribute(PA.LeftMatch) == true then 1 else 0
				end
				S.expect(left == 0, "Ben was put out of the round for being thrown")
				-- What is written says that they were thrown, and nothing that a person can be banned for.
				S.expect(#L.notes == L.count("Flung"), "a friend thrown about is called a cheat")
				S.expect(#L.notes > 0, "nobody hears that somebody is thrown about")
				table.clear(L.notes)
				S.log("a friend thrown about%s", if act then ", with Act on" else "")
				-- And pushed along in front of it, faster than anybody runs.
				fresh(ben, open - V.new(28, 0, 0))
				local ram = make(V.new(4, 4, 4), open, true)
				ram:SetNetworkOwner(eve.player)
				move(ben, 6, function(t, from)
					local gone = 60 * t % 112
					local way = if gone < 56 then gone else 112 - gone
					ram.CFrame = CF.new(from + V.new(way - (if gone < 56 then 4 else -4), 0, 0))
					return from + V.new(way, 0, 0)
				end)
				ram:Destroy()
				good("a friend pushed along" .. (if act then ", with Act on" else ""))
			end
			L.Rules.Act = false

			-- Eve is down, and is somewhere else as soon as Ben's hand is on its way to her.
			fresh(ben)
			fresh(eve, open + V.new(4, 0, 0))
			S.service("SurvivorService"):incapacitate(eve.player, { kind = "Test" })
			for _ = 1, 8 do
				eve.place(open + V.new(60, -3, 0))
				ben.fire("BeginInteract", eve.body())
				S.wait(0.1)
				ben.fire("CancelInteract")
				eve.place(open + V.new(4, -3, 0))
				S.wait(1.4)
			end
			local against = 0
			for _, note in L.notes do
				against += if note.who == ben.name then 1 else 0
			end
			S.expect(against == 0, "Ben stands in the book for a friend who stepped out from under the press")
			table.clear(L.notes)
			S.service("SurvivorService"):revive(eve.player, ben.player)
		end

		if part == "" or part == "honest" then
			local function hop(client, seconds, up, speed, ceiling)
				-- Off again in the very moment they land.
				local long = up * 2 / 196.2
				L.move(client, seconds, function(t)
					local into = t % long
					local y = up * into - 98.1 * into * into
					return V.new(
						open.X + math.cos(t * speed / 14) * 14,
						floor + 3 + math.min(y, ceiling or 99),
						open.Z + math.sin(t * speed / 14) * 14
					)
				end)
			end
			for _, up in { 50, 40, 30 } do
				fresh(ben)
				hop(ben, 40, up, 18)
				good(string.format("hopping for forty seconds, %d", up))
			end
			fresh(ben)
			hop(ben, 40, 50, 18, 2.4)
			good("hopping under a low ceiling")
			-- On a beam as thin as a hand, and with half a foot over the edge of something seven studs high.
			local beam = make(V.new(0.4, 7, 40), open + V.new(0, 0.5, 0))
			fresh(ben, beam.Position + V.new(0.5, 6.5, 0))
			move(ben, 12, function(t, from)
				return from + V.new(math.sin(t * 7) * 0.4, math.sin(t * 9) * 0.1, math.sin(t) * 15)
			end)
			good("on a beam")
			beam:Destroy()
			local block = make(V.new(20, 7, 20), open + V.new(0, 0.5, 0))
			fresh(ben, block.Position + V.new(11.5, 6.5, 0))
			move(ben, 12, function(t, from)
				return from + V.new(math.sin(t * 7) * 0.3, math.sin(t * 9) * 0.1, math.sin(t) * 8)
			end)
			good("on an edge")
			block:Destroy()
			-- Pushed up by a crowd and standing on it, over the gaps too.
			local crowd = {}
			for x = -4, 4 do
				for z = -4, 4 do
					table.insert(crowd, make(V.new(2, 5, 1.2), open + V.new(x * 3.4, -0.5, z * 3.4), true))
				end
			end
			fresh(ben, open + V.new(0, 5, 0))
			move(ben, 14, function(t, from)
				return from + V.new(math.sin(t * 1.1) * 9, math.sin(t * 6) * 0.2, math.cos(t * 0.7) * 9 - 9)
			end)
			good("on the heads of a crowd")
			for _, body in crowd do
				body:Destroy()
			end
			-- Up again each time before they are down, twelve times, and nothing under them all that while.
			fresh(ben)
			local tool = sling(ben)
			local from, y, rise = ben.root().Position, 20, 0
			for _ = 1, 12 do
				I.raise(tool, "Activated")
				rise = math.min(math.max(rise, 0) + 90, 130)
				local began = y
				move(ben, 0.85, function(t)
					y = began + rise * t - 98.1 * t * t
					return V.new(from.X, floor + 12 + math.max(y, 0), from.Z)
				end)
				rise -= 196.2 * 0.85
			end
			S.wait(3)
			good("a chain of a Tool's own shots")
		end
		if part == "lines" then
			local random = T.Random.new(70 + S.opt("seed", 1))
			local tool = sling(ben)
			local high = open + V.new(0, 140, 0)
			make(V.new(40, 1, 40), high - V.new(0, 3.5, 0))
			local beam = make(V.new(0.4, 7, 40), open + V.new(0, 0.5, 60))
			for set = 1, S.opt("sets", 6) do
				local least, soon = random:NextNumber(0.2, 3), random:NextNumber(0.2, 4)
				local line = {
					every = ({ 0, 0, 0.1, 0.25, 0.5, 1 })[random:NextInteger(1, 6)],
					hang = { least, least + random:NextNumber(0, 3) },
					after = { soon, soon + random:NextNumber(0, 5) },
					glide = ({ 0, 0, 0.3, 0.8, 1.2 })[random:NextInteger(1, 5)],
					on = random:NextNumber() < 0.5,
				}
				S.log(
					"line %d: a place every %.2f s, hangs %.1f to %.1f after %.1f to %.1f, glides %.1f%s",
					set,
					line.every,
					line.hang[1],
					line.hang[2],
					line.after[1],
					line.after[2],
					line.glide,
					if line.on then ", thought on" else ""
				)
				local mine
				-- What the Tool says waits on the line like everything else.
				local function sling_()
					local till = mine.till
					spawn(function()
						S.wait(math.max(till - S.now(), 0) + 0.02)
						if tool.Parent then
							-- (Loaded again each time, as whoever plays by it does in between.)
							S.service("InventoryService"):getLoadout(ben.player).Secondary.ammo = 12
							I.raise(tool, "Activated")
						end
					end)
				end
				local function shooting(on)
					spawn(function()
						while on[1] do
							ben.fire("SetAimState", random:NextNumber() < 0.5)
							S.wait(0.25)
						end
					end)
				end
				local ways = {
					{
						"hopping",
						open,
						30,
						function()
							local long = 100 / 196.2
							return function(t)
								local into = t % long
								return V.new(
									open.X + math.cos(t * 1.2) * 15,
									floor + 3 + 50 * into - 98.1 * into * into,
									open.Z + math.sin(t * 1.2) * 15
								)
							end
						end,
					},
					{
						"a chain of shots",
						open,
						24,
						function()
							local y, rise, last, nextShot = 0, 0, 0, 0
							return function(t)
								if t >= nextShot then
									nextShot = t + 0.85 + random:NextNumber(0, 0.5)
									rise = math.min(math.max(rise, 0) + 90, 120)
									sling_()
								end
								y = math.max(y + rise * (t - last), 0)
								rise = if y > 0 then rise - 196.2 * (t - last) else 0
								last = t
								return V.new(
									open.X + math.cos(t * 0.5) * 12,
									floor + 3 + y,
									open.Z + math.sin(t * 0.5) * 12
								)
							end
						end,
					},
					{
						"off a height of 140 studs",
						high + V.new(17, 0, 0),
						4,
						function()
							return function(t)
								local down = math.max(t - 0.3, 0)
								return V.new(
									high.X + 17 + 18 * math.min(t, 1.4),
									math.max(high.Y - 98.1 * down * down, floor + 3),
									high.Z + math.sin(t * 6)
								)
							end
						end,
					},
					{
						"on a beam",
						beam.Position + V.new(0.5, 6.5, 0),
						20,
						function()
							return function(t)
								return beam.Position
									+ V.new(0.5 + math.sin(t * 7) * 0.4, 6.5, math.sin(t * 0.9) * 17)
							end
						end,
					},
				}
				for _, way in ways do
					fresh(ben, way[2])
					mine = L.line(ben, line)
					local on = { true }
					shooting(on)
					move(ben, way[3], way[4]())
					on[1] = false
					S.wait(math.max(mine.till - S.now(), 0) + 2)
					L.nobody(string.format("%s, over line %d", way[1], set))
					L.goodLine(ben)
				end
			end
		end

		for _, p in made do
			p:Destroy()
		end
	end,
}
