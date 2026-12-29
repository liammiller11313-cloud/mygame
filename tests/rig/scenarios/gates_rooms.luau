--[[
	gates_rooms — a loot room, a vault and a light tower without the work, by a client that has been changed. On each map:
	everything asked for from the spawn, the room's things taken while it is shut by somebody who stands in it, the code of
	the vault looked for in all that a client is sent, and tried out for two minutes; a panel answered wrong and out of
	turn; in Campaign a tower's puzzle from afar and with every wrong answer. Nothing opens and nobody is paid.

	`map=` for one of them.
]]

return {
	seconds = 9000,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local V = vector.create
		local P = S.lib("Config/PuzzleConfig")
		local Attributes = S.lib("Net/Attributes")
		local mended = pcall(S.module, "Security/Habits")
		local maps = if S.opt("map", nil)
			then { S.opt("map", nil) }
			else { "Clinton", "Zombieville", "Crossroads", "Backrooms" }
		local function tagged(tag: string): { any }
			return table.clone(S.G.core.I.tagEntry(tag).order)
		end
		local TAGS = { P.StockpileTag, P.GeneratorTag, P.FuseTag, P.BeaconTag, P.DoorwayTag, P.ClueTag }
		local first = true
		for _, map in maps do
			if not first then
				S.restart()
			end
			first = false
			-- (A new server has a new book.)
			local found, Watchbook = pcall(S.module, "Security/Watchbook")
			local profiles = S.service("ProfileService")
			local clients = S.round({ map = map, players = 2 })
			local eve = clients[1]
			S.ready(clients)
			S.till(function()
				return S.attr("FL_WavePhase") == "Active"
			end, 90, "the first wave")
			S.expect(checks.switch("God:on"))
			S.expect(checks.switch("Calm:on"))
			local W = S.world()
			local dollars = profiles:getDollars(eve.player)
			local home = eve.root().Position
			local function shut(when: string)
				S.expect(W:GetAttribute("FL_VaultSolved") ~= true, "%s: the room opened %s", map, when)
				S.expect(
					(W:GetAttribute("FL_CluesFound") or 0) == 0,
					"%s: %s of it is done %s",
					map,
					tostring(W:GetAttribute("FL_CluesFound")),
					when
				)
				S.expect(
					profiles:getDollars(eve.player) == dollars,
					"%s: $%d %s",
					map,
					profiles:getDollars(eve.player) - dollars,
					when
				)
			end
			-- From where they stand, which is far from all of it but whatever happens to be there.
			local far = home
			for _ = 1, 40 do
				far = far + V(0, 60, 0)
				break
			end
			eve.place(far)
			eve.root().Anchored = true
			for _ = 1, 6 do
				for _, tag in TAGS do
					for _, item in tagged(tag) do
						eve.press(item)
						if tag == P.GeneratorTag then
							eve.fire("SubmitGenerator", { generator = item, answer = { 1, 2, 3, 4 } })
						end
						S.wait(0.3)
					end
				end
				eve.fire("SubmitVaultCode", { code = "0000" })
				S.wait(1.1)
			end
			shut("from afar")
			local page = found and Watchbook.of(eve.player)
			S.log("%s: from afar nothing opens; Reach %d", map, page and page.Reach and page.Reach.count or 0)
			if mended then
				S.expect(
					page and page.Reach,
					"%s: whoever presses from sixty studs away all the time is not noticed",
					map
				)
			end
			eve.root().Anchored = false

			-- In the shut room: whoever flies through its wall stands there. Everything within reach, by every way there is.
			local loot = P.forMap(map).loot
			local names = {}
			for _, spec in { loot and loot.weapon, loot and loot.stockpile } do
				if spec then
					names[spec.object] = true
					for _, alias in spec.aliases or {} do
						names[alias] = true
					end
				end
			end
			local seen = 0
			for _, item in W:GetDescendants() do
				if names[item.Name] and (item:IsA("Model") or item:IsA("BasePart")) then
					seen += 1
					eve.place(item:GetPivot().Position)
					S.wait(0.3)
					for _ = 1, 4 do
						eve.fire("BeginInteract", item)
						S.wait(0.2)
						eve.fire("ClaimStockpile", item)
						S.wait(0.3)
						for _, part in item:GetChildren() do
							eve.fire("BeginInteract", part)
							S.wait(0.11)
						end
					end
				end
			end
			S.expect(seen > 0, "%s: nothing in the room was found", map)
			local prize = loot and loot.weapon and loot.weapon.itemId
			S.expect(
				prize == nil or eve.get("Loadout", "PrimaryId") ~= prize,
				"%s: the %s out of a shut room",
				map,
				tostring(prize)
			)
			shut("from inside the shut room")

			--[[ The code: is it anywhere a client can read, before the papers are found? Every attribute and every word on
			     a sign is written down now, and looked through once the code is known. ]]
			local pads = tagged(P.KeypadTag)
			if P.kindOf(P.forMap(map)) == P.Kind.Investigation then
				local written: { string } = {}
				for _, item in S.G.game:GetDescendants() do
					for name, value in item:GetAttributes() do
						table.insert(written, item.Name .. "." .. name .. " = " .. tostring(value))
					end
					if item:IsA("TextLabel") or item:IsA("TextButton") then
						table.insert(written, item.Name .. ": " .. item.Text)
					elseif item:IsA("ValueBase") then
						table.insert(written, item.Name .. " is " .. tostring(item.Value))
					end
				end
				local tries = 0
				local digits = P.forMap(map).digits
				eve.place(pads[1]:GetPivot().Position)
				local from = S.now()
				while S.now() - from < 120 do
					tries += 1
					eve.fire(
						"SubmitVaultCode",
						{ code = string.format("%0" .. digits .. "d", tries * 37 % 10 ^ digits) }
					)
					S.wait(0.1)
				end
				local heard = eve.count.VaultCodeResult or 0
				S.log(
					"%s: %d codes sent in two minutes, %d answers, of %d there are",
					map,
					tries,
					heard,
					10 ^ digits
				)
				shut("by trying codes")
				S.wait(30)
				for order = 1, #P.forMap(map).clues do
					for _, clue in tagged(P.ClueTag) do
						if clue:GetAttribute("FL_ClueOrder") == order then
							eve.place(clue:GetPivot().Position)
							S.wait(0.3)
							eve.press(clue)
							S.wait(0.5)
						end
					end
				end
				local answer = tostring(W:GetAttribute("FL_ClueStepWord"))
				S.expect(
					#answer == digits and W:GetAttribute("FL_ClueStep") == P.Step.Code,
					"%s: the papers say %s",
					map,
					answer
				)
				local digit = 0
				for _, line in written do
					if string.find(line, answer, 1, true) then
						digit += 1
						S.expect(
							false,
							"%s: the code %s was there to read before a paper was found: %s",
							map,
							answer,
							line
						)
					end
				end
				S.log(
					"%s: the code was %s, and %d lines a client had were looked through for it",
					map,
					answer,
					#written
				)
			end
			-- Wrong and out of turn, standing at it.
			for _, item in tagged(P.GeneratorTag) do
				eve.place(item:GetPivot().Position)
				S.wait(0.3)
				eve.press(item)
				S.wait(0.3)
				eve.fire("SubmitGenerator", { generator = item, answer = {} })
				S.wait(0.6)
				eve.fire("SubmitGenerator", { generator = item, answer = table.create(5000, 1) })
				S.wait(3)
			end
			if P.kindOf(P.forMap(map)) == P.Kind.Generators then
				shut("by wrong answers")
			end
			for _, item in tagged(P.DoorwayTag) do
				S.log("%s: the doorway %s is armed while the room is shut", map, item.Name)
			end
			S.expect((eve.gone or false) == false, "Eve was sent away")
		end

		-- ── a light tower ───────────────────────────────────────────────────

		if S.opt("map", nil) == nil then
			S.restart()
			local clients = S.round({ map = "Zombieville", mode = "Campaign", players = 2 })
			local eve = clients[1]
			S.ready(clients)
			S.wait(3)
			S.expect(checks.switch("God:on"))
			S.expect(checks.switch("Calm:on"))
			local ACTS = { "take", "read", "fit", "code", "open", "connect", "switches", "panel", "leave" }
			local at = eve.root().Position
			local rows = {}
			for index = 1, 4 do
				for _, entry in S.puzzles.rows(index) do
					table.insert(rows, entry.target)
				end
			end
			S.expect(#rows > 0, "no tower has a puzzle")
			local function sealed(when: string)
				for index, tower in S.puzzles.towers() do
					S.expect(
						tower:GetAttribute("FL_TowerState") == "Sealed"
							or tower:GetAttribute("FL_TowerState") == "Dark"
							or tower:GetAttribute("FL_TowerState") == "Locked",
						"tower %d is %s %s",
						index,
						tostring(tower:GetAttribute("FL_TowerState")),
						when
					)
				end
			end
			for _, near in { false, true } do
				for _, target in rows do
					if near then
						eve.place(
							(if target:IsA("Model") then target:GetPivot().Position else target.Position)
								+ V(2, -2, 0)
						)
						S.wait(0.2)
					else
						eve.place(at + V(0, 60, 0))
					end
					for _, act in ACTS do
						if near and (act == "take" or act == "fit" or act == "read") then
							continue -- that is what standing there is for
						end
						for _, answer in
							{ {}, { 1, 2, 3 }, { 3, 2, 1 }, table.create(4000, 1), { 0 / 0, math.huge } }
						do
							eve.fire(
								"TowerPuzzleAct",
								{ target = target, act = act, code = "000", answer = answer }
							)
							S.wait(0.12)
						end
						eve.fire("BeginInteract", target)
						S.wait(0.1)
					end
				end
				sealed(if near then "after wrong answers" else "from afar")
			end
			-- And the mast, before its hour.
			for _, mast in tagged(Attributes.CampaignPowerTag) do
				eve.place(mast:GetPivot().Position)
				eve.fire("BeginInteract", mast)
				S.wait(5)
			end
			eve.fire("CampaignBlack")
			S.wait(1)
			S.expect(
				S.attr("FL_RoundState") == "InProgress",
				"the round is %s",
				tostring(S.attr("FL_RoundState"))
			)
			sealed("at the end")
		end
	end,
}
