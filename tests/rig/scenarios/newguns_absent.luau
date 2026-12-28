--[[
	newguns_absent — a whole evening of a place without the file of the five new guns (Shared/Util/NewGuns), with somebody
	who has everything and asks for them, and a friend. Whatever a screen is sent, every attribute, every text and every
	name in the place is searched for them, from the menu to the results.

	  mode=     Classic, Campaign or EveryMan
	  own=1     the owner of the place keeps models of their own that are called the same
	  also=     one more word to look for, to see that the search finds something: also=UMP45
]]

local IDS = { "MAC10", "P90", "DesertEagle", "LeverAction", "Crossbow" }
local NAMES = {
	"MAC-10",
	"Desert Eagle",
	"Lever-Action",
	"DESERT EAGLE",
	"LEVER-ACTION",
	"CROSSBOW",
	"Guns-6",
	"Paint-4",
}

return {
	seconds = 9000,
	config = { studio = true },
	before = function(S)
		if not S.opt("own") then
			return
		end
		local before = S.G.beforeBoot
		S.G.beforeBoot = function(...)
			if before then
				before(...)
			end
			local I = S.G.core.I
			local storage = S.G.services.ServerStorage
			local assets = storage:FindFirstChild("Assets") or I.make("Folder", storage, "Assets")
			local weapons = assets:FindFirstChild("Weapons") or I.make("Folder", assets, "Weapons")
			for _, name in
				{ "MAC-10", "P90", "Desert Eagle", "Lever-Action", "Crossbow", "MAC10", "DesertEagle" }
			do
				local model = I.make("Model", nil, name)
				for _, part in { "Body", "Handle", "Barrel" } do
					local made = I.make("Part", nil, part)
					made.Size = vector.create(0.3, 0.5, 2)
					made.Parent = model
				end
				model.Parent = weapons
			end
		end
	end,
	run = function(S)
		local bots = S.use("bots")
		local profiles = S.service("ProfileService")
		local names = table.clone(NAMES)
		table.insert(names, S.opt("also"))

		-- ── the search ──────────────────────────────────────────────────────

		local known: { [string]: string | boolean } = {}
		local function named(text: string): string | boolean
			local answer: string | boolean = known[text]
			if answer == nil then
				answer = false
				for _, id in IDS do
					-- As a word: P90 is short.
					if string.find(text, "%f[%w]" .. id .. "%f[%W]") then
						answer = id
					end
				end
				for _, name in names do
					if string.find(text, name, 1, true) then
						answer = name
					end
				end
				known[text] = answer
			end
			return answer
		end
		local seen, said = 0, {}
		local function look(where: string, value: any, been: { [any]: boolean }?)
			seen += 1
			if type(value) == "string" then
				local id = named(value)
				if id and not said[where .. value] then
					said[where .. value] = true
					S.expect(false, "%s: %s in %s", where, id, string.sub(value, 1, 80))
				end
			elseif type(value) == "table" then
				local inside = been or {}
				-- (Not into a thing of the place: those have their turn at the end.)
				local ok, class = pcall(function()
					return value.ClassName
				end)
				if inside[value] or (ok and class) then
					return
				end
				inside[value] = true
				for key, inner in value do
					look(where, key, inside)
					look(where, inner, inside)
				end
			end
		end

		-- ── the evening ─────────────────────────────────────────────────────

		local refused = 0
		local owner = S.join("Owner", { userId = S.lib("Config/GameConfig").Owners[1] })
		local ben = S.join("Ben")
		for _, client in { owner, ben } do
			for name in S.lib("Net/Remotes").Event do
				client.on(name, function(...)
					local answer: any = ...
					if name == "PurchaseResult" and table.find(IDS, answer.itemId) then
						-- What they asked for themselves, told back to them with a no.
						S.expect(answer.ok == false, "the %s is sold", answer.itemId)
						refused += 1
						return
					end
					for _, value in { ... } do
						look("sent " .. name, value)
					end
				end)
			end
		end
		S.till(function()
			return owner.loaded and ben.loaded
		end, 30, "both are there")
		look("the first profile", owner.initial)
		look("the first profile", ben.initial)
		S.expect(S.lib("Config/GameConfig").isOwner(owner.player), "the owner is somebody else")
		for _, id in IDS do
			S.expect(not profiles:holds(owner.player, id), "the owner holds the %s", id)
			owner.fire("PurchaseItem", id)
			owner.fire("SetPurchaseGoal", id)
			owner.fire("SetLoadout", { index = 1, slots = { Primary = id, Secondary = id, Melee = "Knife" } })
			S.wait(0.4)
			owner.fire("SmithFit", { weaponId = id, build = { parts = {}, paint = "Rust" } })
			owner.fire("SmithName", { weaponId = id, text = "HA" })
			owner.fire("ReloadWeapon", id)
			S.wait(0.6)
		end
		S.expect(refused == #IDS, "%d of them were refused", refused)
		local kit = profiles:activeLoadout(owner.player)
		S.expect(
			kit.Primary == "UMP45" and kit.Secondary == "M1911A1",
			"they carry %s and %s",
			kit.Primary,
			kit.Secondary
		)
		local out = bots.playRound({
			mode = S.opt("mode", "Classic"),
			map = S.opt("map", "Zombieville"),
			clients = { owner, ben },
			skill = 1,
		})

		-- ── what is left in the place ───────────────────────────────────────

		for _, service in { "ReplicatedStorage", "ServerStorage", "Workspace", "Players", "Lighting" } do
			for key, value in S.G.services[service]:GetAttributes() do
				look(service .. " " .. key, value)
			end
			for _, thing in S.G.services[service]:GetDescendants() do
				if not S.opt("own") then
					look("a name in " .. service, thing.Name)
				end
				for key, value in thing:GetAttributes() do
					look("attribute " .. key, value)
				end
				local ok, text = pcall(function()
					return thing.Text
				end)
				if ok then
					look("a text", text)
				end
			end
		end
		S.log("won %s, wave %s; %d things looked at", tostring(out.won), tostring(out.wave), seen)
		S.expect(seen > 100000, "only %d things were looked at", seen)
	end,
}
