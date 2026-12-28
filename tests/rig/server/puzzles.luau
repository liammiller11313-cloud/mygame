--[[
	puzzles — how a client in a scenario does what a player does with his head: the light towers of Campaign and the
	loot room's objective of each map. It knows the answers from the server's own records (the deal, the code, the
	order), and says them through the remotes the panels use, from where a player would have to stand.
]]

return function(core: any, G: any)
	local S = core.S
	local Z = {}
	local magnitude, create = vector.magnitude, vector.create

	--[[ What the panel sends for a board that was dealt, for every kind of Level/Generators. ]]
	function Z.answer(deal: any): { number }?
		local solution = deal.solution
		if deal.kind == "VoltageMatch" then
			-- The one set of cells that adds up.
			local cells, pick, target = deal.challenge.cells, solution.pick, solution.target
			local function go(from: number, left: number, sum: number, chosen: { number }): { number }?
				if left == 0 then
					return if sum == target then table.clone(chosen) else nil
				end
				for i = from, #cells do
					table.insert(chosen, i)
					local found = go(i + 1, left - 1, sum + cells[i], chosen)
					if found then
						return found
					end
					table.remove(chosen)
				end
				return nil
			end
			return go(1, pick, 0, {})
		elseif deal.kind == "PhaseAlign" then
			-- Pressing a dial turns some others too: tried breadth first, asked of the game's own check.
			local check = G.module("Level/Generators/Pack").check
			local queue: { any } = { {} }
			local head = 1
			while head <= #queue and head < 20000 do
				local way = queue[head]
				head += 1
				for i = 1, #deal.challenge.dials do
					local next_ = table.clone(way)
					table.insert(next_, i)
					if check(deal, next_) then
						return next_
					end
					if #next_ < 7 then
						table.insert(queue, next_)
					end
				end
			end
			return nil
		elseif deal.kind == "PressureValve" then
			local out = {}
			for i, band in solution do
				out[i] = math.floor((band.low + band.high) / 2 + 0.5)
			end
			return out
		elseif deal.kind == "Dial" then
			local out = {}
			for i, station in solution do
				out[i] = math.floor(station.at + 0.5)
			end
			table.insert(out, 0)
			return out
		elseif deal.kind == "Crank" then
			local out = {}
			for i, pull in solution do
				out[i] = math.floor((pull.easyLow + pull.easyHigh) / 2 + 0.5)
			end
			table.insert(out, 0)
			return out
		elseif deal.kind == "Echo" then
			local out = table.clone(solution)
			table.insert(out, 0)
			return out
		end
		return table.clone(solution)
	end

	--[[ The turns that lead the fuse's wire from its gate to the other, and how many clicks they are. ]]
	function Z.wire(board: any): { number }?
		local Flow = G.lib("Util/WireFlow")
		local sides, opposite = { 1, 2, 4, 8 }, { [1] = 4, [2] = 8, [4] = 1, [8] = 2 }
		local first, last = Flow.gates(board)
		local turns = table.create(board.columns * board.rows, 0)
		local used = { [first] = true }
		local best: { number }?, bestSpent = nil, math.huge
		local function go(tile: number, from: number, spent: number)
			if spent >= bestSpent then
				return
			end
			for _, side in sides do
				if side == from then
					continue
				end
				for t = 0, 3 do
					local open = Flow.turned(board.tiles[tile], t)
					if Flow.has(open, from + side) then
						turns[tile] = t
						if tile == last and side == 2 then
							if spent + t < bestSpent then
								best, bestSpent = table.clone(turns), spent + t
							end
						else
							local next_ = Flow.beside(board, tile, side)
							if next_ > 0 and not used[next_] then
								used[next_] = true
								go(next_, opposite[side], spent + t)
								used[next_] = nil
							end
						end
						turns[tile] = 0
						break
					end
				end
			end
		end
		go(first, 8, 0)
		if best then
			table.insert(best, bestSpent)
		end
		return best
	end

	local function rows(index: number): { any }
		local list = {}
		for target, row in G.module("Round/Campaign/TowerPuzzleKit").lookup do
			if row.tower.index == index and target.Parent then
				table.insert(list, { target = target, row = row })
			end
		end
		return list
	end
	local function spot(target: any): vector
		return if target:IsA("Model") then target:GetPivot().Position else target.Position
	end

	Z.rows = rows -- what a tower's puzzle has put into the world: {target, row}

	--[[ The towers as models, by their number. ]]
	function Z.towers(): { any }
		local tag = G.lib("Net/Attributes").LightTowerTag
		local list = {}
		for _, model in core.I.tagEntry(tag).order do
			list[model:GetAttribute("FL_TowerIndex")] = model
		end
		return list
	end

	--[[ Goes to a thing and stands where USE reaches it: the nearest place a body gets to. ]]
	local function reach(c: any, target: any, seconds: number): boolean
		if c.walkTo(spot(target), seconds, 3.5) then
			return true
		end
		local root = c.root()
		return root ~= nil and magnitude(root.Position - spot(target)) < 8
	end

	--[[
		One client does the puzzle of a light tower, whichever it is, on foot and through the remotes. Says whether
		the tower is no longer sealed within `seconds`.
	]]
	function Z.solveTower(c: any, index: number, seconds: number, log: ((string, ...any) -> ())?): boolean
		local tower = Z.towers()[index]
		if not tower then
			return false
		end
		local ends = S.now + seconds
		local TA = "FL_TowerState"
		while S.now < ends and tower:GetAttribute(TA) == "Sealed" and not c.gone do
			local load_, paper, plate
			for _, entry in rows(index) do
				local row = entry.row
				if row.role == "plate" then
					plate = entry
				elseif row.live and row.role == "load" then
					load_ = load_ or entry
				elseif
					row.role == "paper"
					and row.live
					and not entry.target:GetAttribute("FL_TowerNoteRead")
				then
					paper = paper or entry
				end
			end
			if not plate then
				S.sleep(0.5)
				continue
			end
			local puzzle = plate.row.puzzle
			local kind, step = puzzle.kind, puzzle.step
			if log then
				log("tower %d: %s, %s", index, kind, tostring(step))
			end
			local carrying = c.get("Player", "CarryingFuse") or c.get("Player", "CarryingWhat")
			carrying = carrying ~= nil and carrying ~= false and carrying ~= 0 and carrying ~= ""
			if (kind == "Fuse" and step ~= "Connect") or kind == "Fuel" or kind == "Key" then
				if not carrying then
					if load_ then
						if reach(c, load_.target, 60) then
							c.press(load_.target, { act = "take" })
							S.sleep(0.6)
						end
					else
						S.sleep(0.5) -- a key that somebody dead still has on him
					end
				elseif reach(c, plate.target, 60) then
					if kind == "Fuel" then
						c.fire("BeginInteract", plate.target)
						S.sleep(G.lib("Config/CampaignConfig").TowerPuzzles.PourSeconds + 0.8)
					else
						c.press(plate.target, { act = "fit" })
						S.sleep(0.6)
					end
				end
			elseif kind == "Fuse" then
				if reach(c, plate.target, 40) then
					c.press(plate.target, { act = "open" })
					S.sleep(2)
					c.press(plate.target, { act = "connect", answer = Z.wire(puzzle.deal) })
					S.sleep(2.2)
				end
			elseif (kind == "Code" or kind == "Switches") and paper then
				if reach(c, paper.target, 60) then
					c.press(paper.target, { act = "read" })
					S.sleep(0.6)
				end
			elseif reach(c, plate.target, 60) then
				if kind == "Code" then
					c.press(plate.target, { act = "code", code = puzzle.answer })
				elseif kind == "Switches" then
					c.press(plate.target, { act = "open" })
					S.sleep(1.5)
					c.press(plate.target, { act = "switches", answer = table.clone(puzzle.order) })
				else
					c.press(plate.target, { act = "open" })
					S.sleep(1.5)
					c.press(plate.target, { act = "panel", answer = Z.answer(puzzle.deal) })
				end
				S.sleep(3.2)
			end
			S.sleep(0.1)
		end
		return tower:GetAttribute(TA) ~= "Sealed"
	end

	-- ── the loot rooms ──────────────────────────────────────────────────────

	--[[ Every board that is dealt from now on is remembered, so that its answer is known when a panel shows it. Called
	     before the round, on the module the server uses itself. ]]
	local dealt: { any } = {}
	function Z.watchDeals()
		local Pack = G.module("Level/Generators/Pack")
		if Pack.rigWatched then
			return
		end
		Pack.rigWatched = true
		local deal = Pack.deal
		Pack.deal = function(...)
			local made = deal(...)
			if made then
				table.insert(dealt, made)
			end
			return made
		end
	end
	local function solutionOf(kind: string, challenge: any): { number }?
		local text = core.V.encode(challenge)
		for i = #dealt, 1, -1 do
			if dealt[i].kind == kind and core.V.encode(dealt[i].challenge) == text then
				return Z.answer(dealt[i])
			end
		end
		return nil
	end

	--[[
		One client opens the loot room of the map, step by step as the guide on the screen says it (FL_ClueStep: a
		clue, the code, a generator, a fuse box, the beacons), on foot and through the remotes. Says whether the
		server calls it open.
	]]
	function Z.openLootRoom(c: any, seconds: number, log: ((string, ...any) -> ())?): boolean
		local P = G.lib("Config/PuzzleConfig")
		local world = G.services.Workspace
		local ends = S.now + seconds
		local function tagged(tag: string, attribute: string, order: number): any
			for _, item in core.I.tagEntry(tag).order do
				if item:GetAttribute(attribute) == order then
					return item
				end
			end
			-- Not every prop says its number; its name does.
			for _, item in core.I.tagEntry(tag).order do
				if tonumber(string.match(item.Name, "(%d+)%s*$")) == order then
					return item
				end
			end
			return nil
		end
		local last
		while S.now < ends and not c.gone and world:GetAttribute("FL_VaultSolved") ~= true do
			local step = world:GetAttribute("FL_ClueStep")
			local order = world:GetAttribute("FL_ClueStepOrder") or 0
			local word = world:GetAttribute("FL_ClueStepWord") or ""
			local line = string.format("%s %s %s", tostring(step), tostring(order), tostring(word))
			if log and line ~= last then
				last = line
				log("%s", line)
			end
			if step == P.Step.Clue then
				local clue = tagged(P.ClueTag, "FL_ClueOrder", order)
				if clue and reach(c, clue, 90) then
					c.press(clue)
				end
			elseif step == P.Step.Code then
				local pad = core.I.tagEntry(P.KeypadTag).order[1]
				if pad and reach(c, pad, 90) then
					c.fire("SubmitVaultCode", { code = word })
				end
			elseif step == P.Step.Machine then
				local machine = tagged(P.GeneratorTag, "FL_GeneratorOrder", order)
				if machine and reach(c, machine, 120) then
					c.last.GeneratorPanel = nil
					c.press(machine)
					S.sleep(1.5)
					local panel = c.last.GeneratorPanel and c.last.GeneratorPanel[1]
					if panel and panel.ok then
						c.fire("SubmitGenerator", {
							generator = machine,
							answer = solutionOf(panel.kind, panel.challenge),
						})
					end
				end
			elseif step == P.Step.Box then
				local boxes = string.split(word, ",")
				local box = tagged(P.FuseTag, "FL_FuseOrder", tonumber(boxes[math.max(order, 1)]) or 1)
				if box and reach(c, box, 120) then
					c.press(box)
				end
			elseif step == P.Step.Fire then
				for _, beacon in table.clone(core.I.tagEntry(P.BeaconTag).order) do
					if not beacon:GetAttribute("FL_BeaconLit") and reach(c, beacon, 120) then
						c.press(beacon)
						break
					end
				end
			end
			S.sleep(1.4)
		end
		return world:GetAttribute("FL_VaultSolved") == true
	end

	return Z
end
