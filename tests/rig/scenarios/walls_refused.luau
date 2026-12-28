--[[
	walls_refused — what the server says to a press that cannot be: through a wall (twice, and then it gives in), from
	too far off, with a defibrillator and nobody under it, for a hold that a hit or a few steps broke off. And what it
	must never say no to: a friend behind a car, a railing or up the stairs, one who hangs from a ledge, a thing in a
	shelf with a solid hull. In a copy of the tree with WallsServer or SayWhy off in GameConfig it asks for the game as it
	was before.
]]

return {
	seconds = 900,
	config = { maps = "bare", studio = true },
	run = function(S)
		local V3, CF, new = S.G.core.T.Vector3.new, S.G.core.T.CFrame.new, S.G.core.I.Instance.new
		local tags = S.G.game:GetService("CollectionService")
		local Attributes, rule = S.lib("Net/Attributes"), S.lib("Config/GameConfig").Interaction
		local survivors, inventory = S.service("SurvivorService"), S.service("InventoryService")
		local ReachClear = S.lib("Util/ReachClear")
		local PICKUP = Attributes.Pickup

		local clients = S.round({ map = "Zombieville", mode = "Classic", players = 3 })
		local ana, ben, cat = clients[1], clients[2], clients[3]
		S.ready(clients)
		S.attr("FL_DebugTest", "Calm:on")
		S.wait(1)

		local W = S.world()
		local at = ana.root().Position + V3(60, 0, 60)
		local ground = at.Y - 3
		cat.place(at + V3(-80, 0, 0))
		local function box(name: string, size, offset, solid: boolean?)
			local part = new("Part")
			part.Name = name
			part.Size = size
			part.Anchored = true
			part.CanCollide = solid ~= false
			part.Position = V3(at.X, ground, at.Z) + offset
			part.Parent = W
			return part
		end
		local built = {}
		local function clear()
			for _, each in built do
				each:Destroy()
			end
			table.clear(built)
		end
		local function build(...)
			local part = box(...)
			table.insert(built, part)
			return part
		end
		local function thing(slot: string, itemId: string, offset)
			local part = box(itemId, V3(1, 0.6, 1), offset, false)
			part:SetAttribute(PICKUP.Slot, slot)
			part:SetAttribute(PICKUP.ItemId, itemId)
			table.insert(built, part)
			return part
		end
		local said = {}
		for _, c in clients do
			said[c] = {}
			c.on("Notice", function(payload)
				table.insert(said[c], payload)
			end)
		end
		local function last(c): string
			local list = said[c]
			return if list[#list] then list[#list].text else ""
		end
		local function quiet()
			for _, c in clients do
				table.clear(said[c])
				inventory:clearAll(c.player)
			end
			S.wait(0.1)
		end
		local function stand(c, offset)
			c.place(V3(at.X, ground + 3, at.Z) + offset)
			S.wait(0.6)
		end
		local WALL = "THERE IS A WALL IN BETWEEN"
		local walls, words = rule.WallsServer, rule.SayWhy
		S.log("walls %s, words %s", if walls then "on" else "off", if words then "on" else "off")

		-- ── a medkit in the next room ──
		stand(ana, V3(0, 0, 0))
		stand(ben, V3(30, 0, 0))
		quiet()
		build("Wall", V3(1, 12, 30), V3(4, 6, 0))
		local kit = thing("Health", "Medkit", V3(6, 0.5, 0))
		local function has(c, slot: string)
			return inventory:getItem(c.player, slot)
		end
		ana.fire("BeginInteract", kit)
		S.wait(0.7)
		if walls then
			S.expect(has(ana, "Health") == nil, "it is not taken through the wall")
			S.expect(last(ana) == WALL and said[ana][1].no == true, "and that is said ('%s')", last(ana))
			ana.fire("BeginInteract", kit)
			S.wait(0.7)
			S.expect(
				has(ana, "Health") == nil and #said[ana] == 2,
				"nor the second time (%d said)",
				#said[ana]
			)
			ana.fire("BeginInteract", kit)
			S.wait(0.5)
			S.expect(has(ana, "Health") == "Medkit", "the third press takes it")
			S.expect(#said[ana] == 2, "with nothing said")
		else
			S.expect(has(ana, "Health") == "Medkit", "taken at once with the switch off")
		end

		if walls then
			-- Slow presses do not add up, and another thing begins at none.
			quiet()
			kit = thing("Health", "Medkit", V3(6, 0.5, 0))
			local pills = thing("Pills", "PainPills", V3(6, 0.5, 2))
			for _ = 1, 3 do
				ana.fire("BeginInteract", kit)
				S.wait(rule.WallPatience + 0.5)
			end
			S.expect(has(ana, "Health") == nil, "three presses with long waits between are three first ones")
			ana.fire("BeginInteract", kit)
			S.wait(0.3)
			ana.fire("BeginInteract", pills)
			S.wait(0.3)
			ana.fire("BeginInteract", kit)
			S.wait(0.3)
			ana.fire("BeginInteract", pills)
			S.wait(0.3)
			S.expect(
				has(ana, "Health") == nil and has(ana, "Pills") == nil,
				"two things by turns are not one thing"
			)

			-- A game that asks fifty times a second hears it twice a second, and no more.
			quiet()
			clear()
			build("Wall", V3(1, 12, 30), V3(4, 6, 0))
			local many = {}
			for i = 1, 6 do
				many[i] = thing("Health", "Medkit", V3(6, 0.5, i - 3))
			end
			local since = S.now()
			for i = 1, 100 do
				ana.fire("BeginInteract", many[i % 6 + 1])
				S.wait(0.02)
			end
			local seconds = S.now() - since
			S.expect(
				#said[ana] >= 1 and #said[ana] <= seconds * 2 + 1,
				"%d answers to a hundred requests in %.1f seconds",
				#said[ana],
				seconds
			)
		end

		-- ── what is no wall ──
		local function takes(what: string, slot: string, item)
			ana.fire("BeginInteract", item)
			S.wait(0.4)
			S.expect(has(ana, slot) ~= nil, "%s is taken at the first press ('%s')", what, last(ana))
			quiet()
			clear()
		end
		quiet()
		clear()
		build("Table", V3(4, 3, 4), V3(4, 1.5, 0))
		takes("what lies on a table", "Health", thing("Health", "Medkit", V3(4, 3.3, 0)))
		build("Hull", V3(3, 7, 4), V3(4, 3.5, 0))
		takes("what is in a shelf with a solid hull", "Health", thing("Health", "Medkit", V3(4, 2, 0)))
		build("Edge", V3(1, 1.5, 6), V3(4, 0.75, 0))
		takes("what lies behind a curb", "Health", thing("Health", "Medkit", V3(6, 0.3, 0)))
		build("Low", V3(12, 1, 12), V3(4, 6.2, 0))
		takes("what lies under a low ceiling", "Health", thing("Health", "Medkit", V3(5, 0.3, 0)))
		local unseen = build("Barrier", V3(1, 12, 30), V3(3, 6, 0))
		unseen.Transparency = 1
		takes("what is behind something nobody can see", "Health", thing("Health", "Medkit", V3(5, 0.3, 0)))
		takes("what has sunk into the ground", "Health", thing("Health", "Medkit", V3(4, -0.1, 0)))

		-- ── people ──
		local function lies(offset)
			-- A new life each time: the third fall in one is the last.
			survivors:spawnSurvivor(ben.player)
			S.wait(1)
			stand(ben, offset)
			survivors:incapacitate(ben.player, { kind = "Test" })
			S.wait(0.8)
		end
		local function revives(what: string, yes: boolean)
			table.clear(said[ana])
			ana.count.InteractPromptChanged = 0
			ana.fire("BeginInteract", ben.body())
			S.wait(0.4)
			local prompt = ana.last.InteractPromptChanged and ana.last.InteractPromptChanged[1]
			local began = ana.count.InteractPromptChanged > 0 and prompt ~= nil and prompt.visible == true
			S.expect(
				began == yes,
				"%s: a revive %s ('%s')",
				what,
				if yes then "begins" else "does not begin",
				last(ana)
			)
			ana.fire("CancelInteract")
			S.wait(0.3)
		end
		lies(V3(7, 0, 0))
		revives("in the open", true)
		build("Car", V3(4, 5, 12), V3(3.6, 2.5, 0))
		revives("behind a car", true)
		clear()
		build("Railing", V3(0.4, 4, 20), V3(3.5, 2, 0))
		revives("behind a railing", true)
		clear()
		build("Wall", V3(1, 14, 30), V3(3.5, 7, 0))
		revives("behind a wall", not walls)
		if walls then
			S.expect(last(ana) == WALL, "and it is said ('%s')", last(ana))
			ana.fire("BeginInteract", ben.body())
			S.wait(0.3)
			ana.fire("BeginInteract", ben.body())
			S.wait(0.3)
			local prompt = ana.last.InteractPromptChanged and ana.last.InteractPromptChanged[1]
			S.expect(prompt and prompt.visible == true, "the third press gets even there")
			ana.fire("CancelInteract")
			S.wait(0.2)
		end
		clear()

		-- Up a flight of stairs, eight steps of one stud each.
		for step = 1, 8 do
			build("Step" .. step, V3(1.2, step, 8), V3(1.5 + step * 1.2, step / 2, 0))
		end
		survivors:revive(ben.player, nil)
		S.wait(0.3)
		lies(V3(10, 8.2, 0))
		revives("up the stairs", true)
		clear()
		survivors:revive(ben.player, nil)
		S.wait(0.5)

		-- Hanging from a ledge: nobody asks about the ledge.
		stand(ben, V3(6, 0, 0))
		survivors:ledgeHang(ben.player)
		S.wait(0.4)
		build("Ledge", V3(1, 14, 30), V3(3, 7, 0))
		revives("over a ledge", true)
		clear()
		survivors:revive(ben.player, nil)
		S.wait(0.5)

		-- ── words ──
		quiet()
		ana.fire("BeginInteract", thing("Health", "Medkit", V3(11.5, 0.5, 0)))
		S.wait(0.3)
		S.expect(last(ana) == (if words then "STEP UP TO IT" else ""), "a step too far off ('%s')", last(ana))
		S.expect(has(ana, "Health") == nil, "and not taken")
		quiet()
		clear()
		ana.fire("BeginInteract", thing("Health", "Medkit", V3(40, 0.5, 0)))
		S.wait(0.3)
		S.expect(last(ana) == "", "from across the street there is no answer at all ('%s')", last(ana))
		clear()

		inventory:giveItem(ana.player, "Health", "Defibrillator")
		S.wait(0.6)
		ana.fire("UseItem", "Health")
		S.wait(0.3)
		S.expect(
			last(ana) == (if words then "STAND OVER A FALLEN FRIEND AND HOLD USE" else ""),
			"a defibrillator by itself ('%s')",
			last(ana)
		)
		S.expect(has(ana, "Health") == "Defibrillator", "and it is kept")

		-- What is held cannot be put down: the thing on the floor stays there.
		quiet()
		S.wait(0.6)
		inventory:giveItem(ana.player, "Health", "Medkit")
		local drop = inventory.dropWeapon
		inventory.dropWeapon = function()
			return nil
		end
		local pads = thing("Health", "Defibrillator", V3(4, 0.5, 0))
		ana.fire("BeginInteract", pads)
		S.wait(0.3)
		inventory.dropWeapon = drop
		S.expect(
			last(ana) == (if words then "NO ROOM TO PUT DOWN WHAT YOU HOLD" else "") and pads.Parent ~= nil,
			"nothing to put down ('%s')",
			last(ana)
		)
		quiet()
		clear()

		-- A hold: too far away, a hit, and let go of.
		local function ended()
			local prompt = ana.last.InteractPromptChanged and ana.last.InteractPromptChanged[1]
			return prompt and prompt.visible == false and (prompt.why or "none") or "running"
		end
		lies(V3(6, 0, 0))
		ana.fire("BeginInteract", ben.body())
		S.wait(0.5)
		S.expect(ended() == "running", "a revive runs")
		ana.fire("CancelInteract")
		S.wait(0.3)
		S.expect(ended() == "none", "let go of by hand it says nothing (%s)", ended())
		ana.fire("BeginInteract", ben.body())
		S.wait(0.4)
		ana.place(V3(at.X - 14, ground + 3, at.Z))
		S.wait(0.4)
		S.expect(ended() == (if words then "Far" else "none"), "walked away from (%s)", ended())
		stand(ana, V3(0, 0, 0))
		ana.fire("BeginInteract", ben.body())
		S.wait(0.4)
		survivors:damage(ana.player, 5, { damageType = "Melee" })
		S.wait(0.3)
		S.expect(ended() == "running", "a claw does not end a revive (%s)", ended())
		local infected = S.service("InfectedService")
		local tank = infected:spawn("Tank", V3(at.X - 60, ground + 3, at.Z))
		S.expect(tank ~= nil, "a boss to be hit by")
		survivors:damage(ana.player, 5, { damageType = "Melee", attackerModel = tank })
		S.wait(0.3)
		S.expect(ended() == (if words then "Hit" else "none"), "a boss's hit does (%s)", ended())
		infected:despawnAll()

		-- A crate in the next room, and a boss's book.
		stand(ana, V3(0, 0, 0))
		survivors:spawnSurvivor(ana.player)
		S.wait(1)
		stand(ana, V3(0, 0, 0))
		clear()
		build("Wall", V3(1, 12, 30), V3(4, 6, 0))
		local folder, crate = new("Folder"), new("Model")
		folder.Name, crate.Name = "Ammo Crate", "Ammo Crate 1"
		local body = build("Body", V3(3, 2, 2), V3(7, 1, 0))
		body.Parent = crate
		crate.PrimaryPart = body
		crate.Parent = folder
		folder.Parent = S.service("MapService"):getCurrentRoot()
		S.service("AmmoCrateService"):rebuild()
		local function holds(): boolean
			ana.last.InteractPromptChanged = nil
			ana.fire("BeginInteract", crate)
			S.wait(0.7)
			local prompt = ana.last.InteractPromptChanged and ana.last.InteractPromptChanged[1]
			return prompt ~= nil and prompt.visible == true
		end
		if walls then
			S.expect(not holds() and last(ana) == WALL, "no crate through the wall ('%s')", last(ana))
			S.expect(not holds(), "nor the second time")
		end
		S.expect(holds(), "and then there is")
		ana.fire("CancelInteract")
		folder:Destroy()
		quiet()

		-- The rule asked by itself: from the other room, and with a thing that leans in the wall.
		local wall = build("Wall", V3(1, 12, 30), V3(4, 6, 20))
		local lean = build("Crate", V3(3, 3, 3), V3(5.6, 1.5, 20), false)
		local from = V3(at.X, ground + 3, at.Z + 20)
		S.expect(
			ReachClear.wallTo(from, from + V3(0, 1.5, 0), lean, true) == wall,
			"a crate that leans in the wall is behind it"
		)
		S.expect(tags ~= nil and CF ~= nil, "the engine is there")
	end,
}
