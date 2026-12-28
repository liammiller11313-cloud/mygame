--[[
	fix_near_gold_more — the golden gun after it has been left behind once: put back where it was found twice over, with
	its pad kept for it and given back; swapped away for another gun and taken by somebody else, who then leaves with
	it; two who press for it in the same moment; whoever has it changes their own gun of that kind at the workbench, and
	it stays gold; whoever had it last wins the round with it, goes to the menu, and nothing of it lies there in the next
	one.
]]

return {
	seconds = 1200,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local GA, PICKUP = Attributes.Game, Attributes.Pickup
		local tags = S.G.services.CollectionService
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 4 })
		local ana, ben, eve, dan = clients[1], clients[2], clients[3], clients[4]
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.wait(1)
		local survivors, placer = S.service("SurvivorService"), S.service("ItemPlacer")
		local kept = {}
		local reserve, release = placer.reservePad, placer.releasePad
		placer.reservePad = function(self, pad)
			kept[pad] = true
			return reserve(self, pad)
		end
		placer.releasePad = function(self, pad)
			kept[pad] = nil
			return release(self, pad)
		end
		local function pads(): number
			local n = 0
			for _ in kept do
				n += 1
			end
			return n
		end

		local function golden(text: any): boolean
			return typeof(text) == "string" and string.find(text, "Paint=Gold", 1, true) ~= nil
		end
		local function lying()
			local out = {}
			for _, pickup in tags:GetTagged(Attributes.PickupTag) do
				if pickup:IsDescendantOf(S.world()) and golden(pickup:GetAttribute(PICKUP.Build)) then
					table.insert(out, pickup)
				end
			end
			return out
		end
		local function has(c): boolean
			return golden(c.get("Loadout", "PrimaryBuild"))
		end
		local function one(how: string)
			local all, hands = lying(), 0
			for _, c in clients do
				hands += if not c.gone and has(c) then 1 else 0
			end
			S.expect(#all + hands == 1, "%s: %d on the floor, %d in hands", how, #all, hands)
			return all[1]
		end
		local function take(c, gun)
			c.place(gun:GetPivot().Position + vector.create(2, 1, 0))
			S.wait(0.3)
			c.fire("BeginInteract", gun)
			S.wait(0.5)
			S.expect(has(c), "%s could not take it", c.name)
		end
		local function falls(c)
			c.place(vector.create(4000, 200, 4000))
			S.wait(0.05)
			survivors:kill(c.player, { damageType = "Environment" })
			S.wait(0.1)
		end

		S.expect(checks.switch("Gold"), "none was laid out on a pad")
		S.wait(0.5)
		local gun = one("laid out")
		if not gun then
			return
		end
		local home = gun:GetPivot().Position
		S.expect(pads() == 1, "%d pads are kept for it", pads())
		take(ana, gun)
		S.expect(pads() == 0, "its pad is still kept while Ana has it")

		-- Twice into a hole. Who is still up reads that it is back.
		local back = 0
		dan.on("Notice", function(payload)
			back += if string.find(payload.text, "IS BACK WHERE IT WAS FOUND", 1, true) then 1 else 0
		end)
		for turn, c in { ana, ben } do
			falls(c)
			S.expect(back == turn, "%s falls: Dan has read %d times that it is back", c.name, back)
			gun = one(c.name .. " falls")
			if not gun then
				return
			end
			S.expect(vector.magnitude(gun:GetPivot().Position - home) < 0.1, "it is not where it was found")
			S.expect(pads() <= 1, "%d pads are kept for it", pads())
			local next = if c == ana then ben else eve
			take(next, gun)
			S.expect(pads() == 0, "its pad is still kept while %s has it", next.name)
		end

		-- Eve puts it down for another, Dan and Eve press in the same moment, and one has it.
		local inventory = S.service("InventoryService")
		local model = inventory:dropWeapon(eve.player, "Primary")
		S.expect(model ~= nil and #lying() == 1, "Eve could not put it down")
		S.wait(0.3)
		local at = lying()[1]:GetPivot().Position
		dan.place(at + vector.create(2, 1, 0))
		eve.place(at + vector.create(-2, 1, 0))
		S.wait(0.3)
		gun = lying()[1]
		dan.fire("BeginInteract", gun)
		eve.fire("BeginInteract", gun)
		S.wait(0.5)
		one("two at once")
		local holder, other = dan, eve
		if has(eve) then
			holder, other = eve, dan
		end

		-- It was only swapped away, and is the round's all the same.
		survivors:kill(holder.player, { damageType = "Environment" })
		S.wait(0.5)
		gun = one("dies after a swap")
		if not gun then
			return
		end
		take(other, gun)

		-- They have one of these of their own, stand at the workbench and change it: this one is the round's.
		local profiles, bench = S.service("ProfileService"), S.service("GunBench")
		local holds, isAt = profiles.holds, bench.isAt
		profiles.holds = function()
			return true
		end
		bench.isAt = function()
			return true
		end
		local id, coat = other.get("Loadout", "PrimaryId"), other.get("Loadout", "PrimaryBuild")
		profiles:addGunXp(other.player, id, 1e9)
		profiles:grantOnBench(other.player, "Rust")
		other.fire("SmithFit", { weaponId = id, build = { paint = "Rust" } })
		S.wait(3)
		local own = S.service("GunsmithService"):getBuild(other.player, id)
		S.expect(string.find(own, "Paint=Rust", 1, true) ~= nil, "their own is not painted: %s", own)
		profiles.holds, bench.isAt = holds, isAt
		S.expect(
			other.get("Loadout", "PrimaryBuild") == coat,
			"their own %s went onto the golden one: %s, now %s",
			tostring(id),
			tostring(coat),
			tostring(other.get("Loadout", "PrimaryBuild"))
		)
		-- The round is won with it in somebody's hands, and they go to the menu.
		S.expect(checks.switch("EndRound:win"))
		S.wait(3)
		other.fire("LeaveMatch")
		S.wait(1)
		local left = lying()
		S.log("%d of it on the floor after the round, %d pads kept", #left, pads())
		S.expect(#left == 0, "the round is over, and %d of it gleams on the floor", #left)
		S.expect(pads() == 0, "a pad is kept for it after the round")
	end,
}
