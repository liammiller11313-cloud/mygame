--[[
	finds_gold — the golden gun of a Classic round and the loot room's (Round/FindService): the lot is forced, no pad is
	free in the first break and nothing is said; in the second it lies on a pad of the map's own, far enough away, the
	radio says so once and behind the wave's own line; two press in the same moment and one has it, full, in gold, in
	the hands and with an enchantment; everybody reads who; dropped and taken again it is no news; the pad is free
	again. The loot room's gun is told once. With the switch off and in every other mode there is nothing.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local ClassicConfig = S.lib("Config/ClassicConfig")
		local Attributes = S.lib("Net/Attributes")
		local WeaponConfig = S.lib("Config/WeaponConfig")
		local PICKUP = Attributes.Pickup
		local tags = S.G.services.CollectionService

		local function finds(changes)
			local out = {}
			for key, value in ClassicConfig.Finds do
				out[key] = value
			end
			for key, value in changes do
				out[key] = value
			end
			ClassicConfig.Finds = out
		end
		finds({ GoldChance = 1, GoldAfter = { 1, 2 } })

		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 3 })
		local ana, ben, eve = clients[1], clients[2], clients[3]
		local placer = S.service("ItemPlacer")
		local inventory = S.service("InventoryService")

		local radio, notices = {}, {}
		for _, c in clients do
			notices[c] = {}
			c.on("Notice", function(payload)
				table.insert(notices[c], payload.text)
			end)
		end
		ana.on("Subtitle", function(payload)
			table.insert(radio, { text = payload.text, speaker = payload.speaker, at = S.now() })
		end)
		local function said(words)
			local count, at = 0, nil
			for _, line in radio do
				if string.find(line.text, words, 1, true) then
					count += 1
					at = at or line.at
				end
			end
			return count, at
		end
		local function read(c, words)
			local count = 0
			for _, text in notices[c] do
				if string.find(text, words, 1, true) then
					count += 1
				end
			end
			return count
		end
		local function lying()
			for _, thing in tags:GetTagged(Attributes.PickupTag) do
				if thing:GetAttribute(PICKUP.Gold) == true and thing:IsDescendantOf(S.world()) then
					return thing
				end
			end
			return nil
		end
		local function phase(name, wave)
			S.till(function()
				return S.attr("FL_WavePhase") == name and S.attr("FL_WaveIndex") == wave
			end, 300, string.format("wave %d, %s", wave, name))
		end
		local function beside(c, thing)
			c.place(thing:GetPivot().Position + vector.create(2, 0, 0))
		end

		S.ready(clients)
		phase("Active", 1)
		S.expect(checks.switch("God:on"))
		S.expect(checks.switch("Calm:on"))
		S.expect(lying() == nil, "a golden gun lies there before its time")

		-- The first break: no pad is free.
		local isPadFree, canGiveWay = placer.isPadFree, placer.canGiveWay
		placer.isPadFree = function()
			return false
		end
		placer.canGiveWay = placer.isPadFree
		phase("Breather", 1)
		S.wait(7)
		placer.isPadFree, placer.canGiveWay = isPadFree, canGiveWay
		S.expect(lying() == nil, "there was no pad for it, and it lies there all the same")
		S.expect(said("gold") == 0, "the radio speaks of gold that is not there")

		-- The second: there is one.
		phase("Breather", 2)
		S.wait(0.5)
		local gun = lying()
		S.expect(gun ~= nil, "no golden gun after wave 2 with the lot forced")
		if not gun then
			return
		end
		local id = gun:GetAttribute(PICKUP.ItemId)
		local at = gun:GetPivot().Position
		local near, pad = math.huge, nil
		for _, c in clients do
			near = math.min(near, vector.magnitude(c.root().Position - at))
		end
		for _, each in tags:GetTagged("FL_ItemSpawn") do
			if each:IsDescendantOf(S.world()) and vector.magnitude(each.Position - at) < 3 then
				pad = each
			end
		end
		S.log("a %s lies %.0f studs away", id, near)
		S.expect(near > 38 and near < 162, "it is %.0f studs from the nearest of them", near)
		S.expect(pad ~= nil, "it does not lie on a pad")
		S.expect(pad and not placer:isPadFree(pad), "its pad is not claimed")
		S.expect(
			at.Y - (pad and pad.Position.Y or 0) < 1.5,
			"it hangs %.1f over its pad",
			at.Y - pad.Position.Y
		)
		S.expect(
			string.find(gun:GetAttribute(PICKUP.Build) or "", "Paint=Gold", 1, true) ~= nil,
			"its build is %s",
			tostring(gun:GetAttribute(PICKUP.Build))
		)
		S.expect(gun:FindFirstChild("Gleam", true) ~= nil, "it does not gleam")
		S.wait(8)
		local times, when = said("Somebody left something gold")
		local _, down = said("Wave 2 down")
		S.expect(times == 1, "the radio said it %d times", times)
		S.expect(
			when and down and when >= down + 3,
			"over the wave's own line (%.1f s behind it)",
			(when or 0) - (down or 0)
		)
		S.expect(checks.switch("Gold") == false, "a second one can be laid beside the first")

		-- Two of them, in the same moment.
		beside(ana, gun)
		beside(ben, gun)
		S.wait(0.3)
		ana.fire("BeginInteract", gun)
		ben.fire("BeginInteract", gun)
		S.wait(0.6)
		local function hasGold(c)
			return string.find(c.get("Loadout", "PrimaryBuild") or "", "Paint=Gold", 1, true) ~= nil
		end
		local finder = if hasGold(ana) then ana else ben
		local other = if finder == ana then ben else ana
		S.expect(hasGold(finder) and not hasGold(other), "%s has it and %s does not", finder.name, other.name)
		S.expect(gun.Parent == nil, "it still lies there")
		local weapon = WeaponConfig.get(id)
		S.expect(
			finder.get("Loadout", "PrimaryId") == id,
			"in the hands is a %s",
			tostring(finder.get("Loadout", "PrimaryId"))
		)
		S.expect(
			finder.get("Loadout", "PrimaryAmmo") == weapon.magSize
				and finder.get("Loadout", "PrimaryReserve") == weapon.reserveMax,
			"it holds %s and %s",
			tostring(finder.get("Loadout", "PrimaryAmmo")),
			tostring(finder.get("Loadout", "PrimaryReserve"))
		)
		S.expect(finder.get("Loadout", "ActiveSlot") == "Primary", "it is not in the hands")
		local magic = finder.get("Loadout", "PrimaryEnchant") or ""
		S.expect(magic ~= "", "nothing is on it")
		S.log("%s reads: %s", finder.name, notices[finder][#notices[finder]] or "")
		S.log("%s reads: %s", eve.name, notices[eve][#notices[eve]] or "")
		S.expect(read(finder, "YOU FOUND THE GOLD") == 1, "%s does not read it", finder.name)
		for _, c in { other, eve } do
			S.expect(
				read(c, " FOUND THE GOLD") == 1 and read(c, "YOU FOUND") == 0,
				"%s does not read who has it",
				c.name
			)
		end
		S.expect(pad and placer:isPadFree(pad), "its pad is still claimed")

		-- Put down for another, and taken up again: still gold, and nothing to tell.
		local dropped = inventory:dropWeapon(finder.player, "Primary")
		S.expect(dropped and dropped:GetAttribute(PICKUP.Gold) == nil, "a dropped one counts as a find")
		S.wait(0.3)
		beside(eve, dropped)
		S.wait(0.3)
		eve.fire("BeginInteract", dropped)
		S.wait(0.6)
		S.expect(hasGold(eve), "it lost its gold on the floor")
		S.expect((eve.get("Loadout", "PrimaryEnchant") or "") == "", "the enchantment went along with it")
		S.expect(read(ana, "THE GOLD") == 1 and read(ben, "THE GOLD") == 1, "it was told twice")

		-- The loot room's gun.
		local function prize(c)
			local thing =
				placer:spawnPickup("Primary", "TeslaRifle", c.root().Position + vector.create(2, -2, 0))
			S.wait(0.2)
			c.fire("BeginInteract", thing)
			S.wait(0.6)
		end
		prize(eve)
		S.expect(read(eve, "THE TESLA RIFLE IS YOURS") == 1, "%s does not read what she has", eve.name)
		S.expect(
			read(ana, "HAS THE TESLA RIFLE") == 1 and read(ben, "HAS THE TESLA RIFLE") == 1,
			"nobody reads who has it"
		)
		prize(ana)
		S.expect(read(ben, "HAS THE TESLA RIFLE") == 1, "it is told a second time")

		-- The tester's way, and the ways there is none.
		local ok, text = checks.switch("Gold:here")
		S.expect(ok, "Gold:here: %s", tostring(text))
		S.log("Gold:here: %s", tostring(text))
		local here = lying()
		S.expect(
			here ~= nil and vector.magnitude(here:GetPivot().Position - ana.root().Position) < 14,
			"not in front of anybody"
		)
		if here then
			here:Destroy()
		end
		for _, mode in { "EveryMan", "Versus", "Campaign" } do
			S.attr("FL_Mode", mode)
			S.expect(S.service("FindService"):test("gold") == "refused", "a golden gun in %s", mode)
		end
		S.attr("FL_Mode", "Classic")
		finds({ Enabled = false })
		S.expect(checks.switch("Gold") == false, "a golden gun with the switch off")
		finds({ Enabled = true })

		-- And what lies there when the round is over goes with it.
		S.service("FindService"):destroy()
		S.expect(lying() == nil, "it outlives its round")
	end,
}
