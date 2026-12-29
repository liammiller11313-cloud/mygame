--[[
	watch_honest — nobody honest is noticed (Security/MoveWatch).

	`part=moves` (what it does without a word): everything that moves a body in this game, one after the other, with the
	game's own code behind it: a run, a slide after a slide, a jump out of a slide, adrenaline, the walrus, a pogo chain,
	a rocket jump, a Tool of the Brickbattler's Pack that throws its owner by itself, a Tank's blow, a Charger who runs
	somebody over and one who carries them off, a Tongue, a Hunter, a Jockey, a Metallic, a ledge and the way back onto
	it, a defibrillator, a closet, a new body, a fall off a tower, a climb up a truss and a rest on it, an edge, the roof
	of something that drives, a turret's seat, the doorway of the loot room, being set down in front of a shut room, a
	body flung by the engine, a pause, a friend who drops out and comes back.

	`part=evening`: whole rounds by bots, `mode=` on `map=`, `players=`, `skill=`; what the horde does to them comes by
	itself. `help=true` keeps the team alive.
]]

return {
	seconds = 60000,
	config = { studio = true },
	run = function(S)
		local L = S.use("watch_lib")
		local checks, bots = S.use("checks"), S.use("bots")
		local T = S.G.core.T
		local V, CF = T.Vector3, T.CFrame
		local spawn = S.G.core.S.task.spawn

		if S.opt("part", "moves") == "evening" then
			local mode, map = S.opt("mode", "Classic"), S.opt("map", "Clinton")
			local out = bots.playRound({
				mode = mode,
				map = map,
				players = S.opt("players", 4),
				skill = S.opt("skill", 0.5),
				difficulty = S.opt("difficulty", nil),
				every = if S.opt("help", false) then checks.help else nil,
				limit = S.opt("limit", 1500),
			})
			S.log("%s on %s: %s, wave %d, %.0f minutes", mode, map, out.outcome, out.wave, out.minutes)
			S.wait(10)
			L.nobody(string.format("%s on %s", mode, map))
			S.expect(L.Watchbook.takePlayed() > 0, "nobody was looked at")
			return
		end

		local clients = S.round({ map = S.opt("map", "Clinton"), players = 3 })
		S.ready(clients)
		local ana, ben = clients[1], clients[2]
		local world = S.world()
		local survivors, infected = S.service("SurvivorService"), S.service("InfectedService")
		local PA = S.lib("Net/Attributes").Player
		local GameConfig = S.lib("Config/GameConfig")
		S.expect(checks.switch("Calm:on"))
		S.wait(8)
		table.clear(L.notes)
		local open = L.open(ana.root().Position, 60)
		S.expect(open ~= nil, "no open ground on this map")
		-- Which way the map lies from here, so that nobody is thrown over its edge.
		local x, z = if open.X > 0 then -1 else 1, if open.Z > 0 then -1 else 1
		-- A floor of the scenario's own high over the map, with a drop on every side.
		local high = open + V.new(0, 120, 0)
		local made = {}
		local function make(size, at, class)
			local p = S.G.core.I.Instance.new(class or "Part")
			p.Size, p.CFrame, p.Anchored = size, CF.new(at), true
			p.Parent = world
			table.insert(made, p)
			return p
		end
		make(V.new(60, 1, 60), high - V.new(0, 3.5, 0))

		local function fresh(client, at)
			if client.state() ~= "Healthy" or not client.root() then
				survivors:clearPinned(client.player)
				survivors:spawnSurvivor(client.player)
				S.wait(1)
			end
			client.body():PivotTo(CF.new(at or open))
			client.stand()
			client.root().AssemblyLinearVelocity = V.new(0, 0, 0)
			L.watch:excuse(client.player, 0.1, "put there by the test")
			S.wait(1.5)
			table.clear(L.notes)
		end
		local function good(what)
			S.wait(1.2)
			L.nobody(what)
			S.log("%s", what)
		end
		-- As fast as the server lets them, there and back; `share` of what they may.
		local function run(client, seconds, share)
			L.move(client, seconds, function(t, from)
				local gone = client.humanoid().WalkSpeed * (share or 1) * t % 48
				return from + V.new(if gone < 24 then gone else 48 - gone, 0, 0)
			end)
		end

		-- ── their own legs ──────────────────────────────────────────────────
		fresh(ana)
		run(ana, 9)
		good("a run")
		fresh(ana)
		survivors:applyPills(ana.player, "Adrenaline")
		run(ana, 8, 1.03)
		good("adrenaline")

		fresh(ana)
		local SLIDE = GameConfig.Slide
		for _ = 1, 4 do
			-- Out of a run, as fast as one can begin, and every second one ends in a jump.
			local way = 0
			L.move(ana, 0.6, function(t, from)
				ana.root().AssemblyLinearVelocity = V.new(26, 0, 0)
				return from + V.new(26 * t, 0, 0)
			end)
			ana.fire("SetCrouchState", true)
			ana.fire("SetSlideState", true)
			local pace, last = SLIDE.StartSpeedMax, 0
			L.move(ana, 0.9, function(t, from)
				way += pace * (t - last)
				pace = math.max(pace - (SLIDE.Friction + SLIDE.FrictionRise * t) * (t - last), 10)
				last = t
				return from
					+ V.new(way, if t > 0.4 then math.max(50 * (t - 0.4) - 98 * (t - 0.4) ^ 2, 0) else 0, 0)
			end)
			ana.fire("SetSlideState", false)
			ana.fire("SetCrouchState", false)
			L.move(ana, 0.7, function(t, from)
				return from + V.new(18 * t, 0, 0)
			end)
			ana.player:SetAttribute(PA.IsSliding, false)
		end
		good("slides and jumps out of them")

		fresh(ana)
		ana.player:SetAttribute(PA.IsWalrus, true)
		S.wait(0.3)
		S.expect(ana.humanoid().WalkSpeed == 22, "a walrus goes at %s", tostring(ana.humanoid().WalkSpeed))
		run(ana, 7)
		ana.player:SetAttribute(PA.IsWalrus, false)
		good("a walrus")

		-- WalkSpeed falls, and their machine hears of it a second later.
		fresh(ana)
		L.move(ana, 6, function(t, from)
			if t > 2 then
				ana.player:SetAttribute(PA.SpeedDrag, 0.4)
			end
			local gone = (if t < 3 then 26 * t else 78 + 10 * (t - 3)) % 48
			return from + V.new(if gone < 24 then gone else 48 - gone, 0, 0)
		end)
		ana.player:SetAttribute(PA.SpeedDrag, nil)
		good("slowed down, and heard of it late")

		-- ── what throws them ────────────────────────────────────────────────
		local Support = S.module("Infected/Specials/Support")
		for _, throw in { V.new(95 * x, 60, 0), V.new(0, 90, 70 * z), V.new(60 * x, 20, 60 * z) } do
			fresh(ana)
			Support.launch(ana.root(), throw)
			S.wait(4)
			good("thrown by a boss")
		end
		local Weapons = S.lib("Config/WeaponConfig")
		local pogo = S.service("PogoService")
		fresh(ana)
		local sling = Weapons.get("ClassicSlingshot").pogo
		for _ = 1, 6 do
			S.expect(pogo:launch(ana.player, sling, ana.root().Position - V.new(1, 2.9, 0), true), "a pogo")
			S.wait(0.8)
		end
		S.wait(4)
		good("a pogo chain")
		fresh(ana)
		local rocket = Weapons.get("ClassicRocketLauncher") or Weapons.get("RocketLauncher")
		if rocket and rocket.pogo then
			for _, off in { V.new(-3 * x, -2, 0), V.new(0, -2.8, -2 * z) } do
				S.expect(
					pogo:launch(ana.player, rocket.pogo, ana.root().Position + off, true),
					"a rocket jump"
				)
				S.wait(4)
			end
			good("rocket jumps")
		end

		-- Whatever else takes a body to move it, without a word to the watch: as fast and as far as it likes.
		fresh(ana)
		ana.root():SetNetworkOwner(nil)
		L.move(ana, 10, function(t, from)
			return from + V.new(math.sin(t * 3) * 25 * x, 6 + math.sin(t * 2), t * 20 * z)
		end)
		ana.body():PivotTo(CF.new(open + V.new(20 * x, 0, 0)))
		S.wait(0.3)
		ana.root():SetNetworkOwnershipAuto()
		S.wait(2)
		good("carried about by the server")

		-- A Tool whose scripts throw its owner on their own machine: all the server hears is that it was used.
		fresh(ana, high)
		local shelf = S.G.services.ReplicatedStorage
		for _, name in { "Assets", "Weapons" } do
			local folder = shelf:FindFirstChild(name)
			if not folder then
				folder = S.G.core.I.Instance.new("Folder")
				folder.Name, folder.Parent = name, shelf
			end
			shelf = folder
		end
		local tool = S.G.core.I.Instance.new("Tool")
		tool.Name = Weapons.get("ClassicSlingshot").modelName
		local handle = S.G.core.I.Instance.new("Part")
		handle.Name, handle.Parent = "Handle", tool
		local box = shelf:FindFirstChild(tool.Name)
		if box then
			box:Destroy() -- the gray one that stands in for it
		end
		tool.Parent = shelf
		local inventory = S.service("InventoryService")
		local loadout = inventory:getLoadout(ana.player)
		loadout.Secondary.itemId = "ClassicSlingshot"
		ana.fire("SwitchSlot", "Primary")
		S.wait(0.5)
		ana.fire("SwitchSlot", "Secondary")
		S.wait(0.5)
		local own = ana.body():FindFirstChildOfClass("Tool")
		S.expect(own ~= nil, "the Tool is in their hand")
		if own then
			for _ = 1, 4 do
				-- Fired again on the way up, so that they are in the air for far longer than any jump.
				S.G.core.I.raise(own, "Activated")
				L.move(ana, 0.8, function(t, from)
					return from + V.new(9 * x * t, 145 * t - 98 * t * t, 0)
				end)
			end
			S.wait(4)
			good("a pogo of a Tool's own")
		end

		-- The specials that hold, carry and throw, each with somebody in front of it who runs.
		for _, kind in { "Charger", "Tongue", "Hunter", "Jockey", "Tank", "Metallic" } do
			fresh(ana)
			fresh(ben, open + V.new(0, 0, 50))
			local took, line = checks.switch("Special:" .. kind)
			S.expect(took, "%s was not put down: %s", kind, tostring(line))
			local held = false
			for turn = 1, 26 do
				if ana.root() and ana.state() ~= "Incapacitated" then
					ana.head(open + V.new(math.cos(turn) * 24, -3, math.sin(turn) * 24), 3)
				end
				S.wait(1)
				held = held or ana.get("Player", "PinnedBy") ~= ""
				if ana.state() == "Incapacitated" then
					survivors:revive(ana.player, ben.player)
				end
				if held and turn > 12 then
					break
				end
			end
			infected:despawnAll()
			S.wait(2)
			good(kind .. (if held then ", who had her" else ""))
		end

		-- ── what puts them somewhere ────────────────────────────────────────
		fresh(ana)
		local lip = CF.new(open + V.new(40, 12, 0))
		survivors:ledgeHang(ana.player, lip, open + V.new(48, 14, 0))
		S.wait(4)
		survivors:revive(ana.player, ben.player)
		S.wait(2)
		good("off a ledge, and up")
		fresh(ana)
		survivors:ledgeHang(ana.player, lip, open + V.new(48, 14, 0))
		S.till(function()
			return ana.state() ~= "LedgeHanging"
		end, 90, "the hang is over")
		S.wait(2)
		good("off a ledge, and nobody came")
		fresh(ana)
		survivors:kill(ana.player, nil)
		S.wait(2)
		S.expect(survivors:defibrillate(ana.player, ben.player), "a defibrillator")
		S.wait(3)
		run(ana, 3)
		good("got up by a defibrillator")
		survivors:spawnSurvivor(ana.player)
		S.wait(0.3)
		run(ana, 4)
		good("a new body, and off at once")
		checks.switch("God:on")
		ana.body():PivotTo(CF.new(open - V.new(0, 700, 0)))
		S.wait(6)
		checks.switch("God:off")
		good("into the void, and back by the tester's switch")

		-- ── high up ─────────────────────────────────────────────────────────
		fresh(ana, high)
		ana.head(high + V.new(45, -3, 0), 1)
		S.wait(6)
		good("off a tower of 120 studs")
		fresh(ana, high + V.new(29.6, 0, 0))
		for _ = 1, 20 do
			ana.shoot(open)
			S.wait(0.3)
		end
		good("on an edge, shooting down")
		-- Up a truss that stands by itself, a rest on it with a gun in hand, round it, and off.
		local truss = make(V.new(2, 60, 2), open + V.new(-20, 27, 0), "TrussPart")
		fresh(ana, truss.Position + V.new(2.2, -27, 0))
		local up = 0
		L.move(ana, 3, function(t, from)
			up = 18 * t
			return from + V.new(0, up, 0)
		end)
		local there = ana.root().Position
		L.say(ana, there)
		for _ = 1, 20 do
			ana.shoot(open)
			S.wait(0.3)
		end
		L.say(ana, nil)
		L.move(ana, 4, function(t)
			return truss.Position
				+ V.new(
					math.cos(t) * 2.6,
					there.Y - truss.Position.Y + math.sin(t * 3) * 2,
					math.sin(t) * 2.6
				)
		end)
		good("on a truss")
		-- On the roof of something that drives: as fast as it, for as long as it likes.
		local cart = make(V.new(12, 1, 12), high + V.new(0, 20, 0))
		fresh(ana, cart.Position + V.new(0, 3.5, 0))
		cart.AssemblyLinearVelocity = V.new(60, 0, 0)
		spawn(function()
			for step = 1, 160 do
				local gone = step * 0.05 * 60 % 240
				cart.CFrame = CF.new(high + V.new(if gone < 120 then gone else 240 - gone, 20, 0))
				S.wait(0)
			end
		end)
		L.move(ana, 7.5, function()
			return cart.Position + V.new(0, 3.5, 0)
		end)
		good("carried")

		-- ── a seat ──────────────────────────────────────────────────────────
		fresh(ana)
		local seat = make(V.new(2, 1, 2), open + V.new(30, 2, 0), "Seat")
		seat:Sit(ana.humanoid())
		S.wait(3)
		ana.humanoid().Sit = false
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		S.wait(2)
		good("a seat, and out of it")

		-- ── the engine's own doing ──────────────────────────────────────────
		fresh(ana)
		L.move(ana, 0.8, function(t, from)
			return from + V.new(260 * t, 90 * t - 98 * t * t + 6, 0), V.new(260, 90, 0)
		end)
		S.wait(3)
		good("flung by the engine")

		-- ── away and back ───────────────────────────────────────────────────
		S.leave(clients[3])
		S.wait(3)
		clients[3] = S.join("Cat")
		S.till(function()
			return clients[3].loaded
		end, 30, "Cat is back")
		S.wait(20)
		good("a friend who dropped out and came back")
		for _, p in made do
			p:Destroy()
		end
	end,
}
