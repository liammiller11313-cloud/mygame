--[[
	watch_lib — (no test itself) what the watch_ scenarios have in common: a list of what Security/MoveWatch has noticed,
	a body that is put where a cheat would have it, and a line between a player and the server that hangs, jerks and
	delivers everything at once.

	The engine's players walk with a body the server moves. So a bad line is put where MoveWatch asks for the place
	(`MoveWatch.placeOf`): what it is told is what a real server would have been told, late. While a line hangs nothing
	of that player comes in, so what they fire waits as well and comes with the first place after it.
]]

return function(S)
	local L = {}
	local clock = S.G.core.S
	local T = S.G.core.T
	local Vector3, CFrame = T.Vector3, T.CFrame
	local Watchbook = S.module("Security/Watchbook")
	local Rules = S.module("Security/WatchRules")
	local watch = S.service("MoveWatch")
	local survivors = S.service("SurvivorService")
	L.Rules, L.Watchbook, L.watch = Rules, Watchbook, watch

	-- ── what was noticed ────────────────────────────────────────────────────

	L.notes = {}
	Watchbook.noted:connect(function(player, kind, how)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local note = { who = player.Name, kind = kind, how = how, at = clock.now }
		table.insert(L.notes, note)
		S.log(
			"  noticed: %s %s, %.1f times, %s at %s",
			note.who,
			kind,
			how,
			survivors:getState(player),
			tostring(root and root.Position)
		)
	end)
	-- How many notes there are of a kind (or of any), about whom, since when.
	function L.count(kind: string?, client: any?, since: number?): number
		local n = 0
		for _, note in L.notes do
			if
				(kind == nil or note.kind == kind)
				and (client == nil or note.who == client.name)
				and note.at >= (since or 0)
			then
				n += 1
			end
		end
		return n
	end
	-- Nobody at all, or a fail that says who.
	function L.nobody(what: string)
		local words = {}
		for _, note in L.notes do
			table.insert(
				words,
				string.format("%s %s x%.1f at %.0f s", note.who, note.kind, note.how, note.at)
			)
		end
		S.expect(#L.notes == 0, "%s: %s", what, table.concat(words, ", "))
		table.clear(L.notes)
	end

	-- ── a body, put where one likes ─────────────────────────────────────────

	--[[ What a changed client does: every frame it says where it is. `where(t, from)` gives the middle of the body,
	     and how fast it says it is, if that matters. ]]
	function L.move(client: any, seconds: number, where: (number, any) -> any): number
		client.stand()
		local from = client.root().Position
		local began = clock.now
		while clock.now - began < seconds do
			local root = client.root()
			if not root then
				break
			end
			local at, going = where(clock.now - began, from)
			if at then
				client.body():PivotTo(CFrame.new(at))
				root.AssemblyLinearVelocity = going or Vector3.new(0, 0, 0)
			end
			S.wait(0)
		end
		if client.root() then
			client.stand()
		end
		return began
	end

	--[[ A body that does not move by a hair, which the engine's own never does in the air. `at` nil: its own again. ]]
	local held: { [any]: any } = {}
	function L.say(client: any, at: any)
		held[client.root()] = at
	end

	-- ── a line ──────────────────────────────────────────────────────────────

	--[[ line = { every = seconds between two places that arrive, hang = { least, most }, after = { least, most } seconds
	     between two hangs, glide = seconds a hang's walk is spread over when it ends, on = true: the server thinks the
	     body on in the way it went while nothing comes in } ]]
	local lines: { [any]: any } = {}
	local random = T.Random.new(99 + S.opt("seed", 1))
	function L.line(client: any, line: any)
		local mine = {
			line = line,
			client = client,
			at = nil,
			heard = clock.now,
			hangs = 0,
			till = 0,
			nextHang = clock.now
				+ (if line.after then random:NextNumber(line.after[1], line.after[2]) else math.huge),
			waiting = {},
			root = nil,
		}
		lines[client] = mine
		mine.fire = client.fire
		client.fire = function(...)
			if clock.now < mine.till then
				table.insert(mine.waiting, table.pack(...))
			else
				mine.fire(...)
			end
		end
		return mine
	end
	function L.goodLine(client: any)
		local mine = lines[client]
		if mine then
			client.fire = mine.fire
			lines[client] = nil
		end
	end
	function L.hang(client: any, seconds: number)
		lines[client].till = clock.now + seconds
		lines[client].hangs += 1
	end

	local plain = watch.placeOf
	watch.placeOf = function(root)
		if held[root] then
			return held[root]
		end
		for client, mine in lines do
			if client.root() ~= root then
				continue
			end
			local real, now = plain(root), clock.now
			local ok, owner = pcall(root.GetNetworkOwner, root)
			if not ok or owner ~= client.player or mine.root ~= root then
				-- The server has the body itself, or it is a new one: it knows where it is.
				mine.root, mine.at, mine.from, mine.heard = root, real, nil, now
				return real
			end
			if now >= mine.nextHang then
				mine.till = now + random:NextNumber(mine.line.hang[1], mine.line.hang[2])
				mine.nextHang = mine.till + random:NextNumber(mine.line.after[1], mine.line.after[2])
				mine.hangs += 1
			end
			if now < mine.till then
				if mine.line.on and mine.went then
					mine.at += mine.went * (now - mine.lastAsked)
				end
				mine.lastAsked, mine.hung = now, true
				return mine.at
			end
			if mine.hung then
				mine.hung = false
				mine.from, mine.back = mine.at, now
				for _, packed in mine.waiting do
					mine.fire(table.unpack(packed, 1, packed.n))
				end
				table.clear(mine.waiting)
			end
			local glide = mine.line.glide or 0
			if mine.from and now - mine.back < glide then
				mine.at = mine.from + (real - mine.from) * ((now - mine.back) / glide)
			elseif now - mine.heard >= (mine.line.every or 0) then
				mine.from = nil
				local before, since = mine.at, mine.heard
				mine.at, mine.heard = real, now
				-- (How it went last, up and down too: by two places right after each other, and not by the leap after a hang.)
				mine.went = if now > since and now - since < 0.3 then (real - before) / (now - since) else nil
			end
			mine.lastAsked = now
			return mine.at
		end
		return plain(root)
	end

	-- ── places ──────────────────────────────────────────────────────────────

	--[[ A frame of the server that takes so long. Every wait and every place that was due in it comes in the next one. ]]
	function L.stutter(seconds: number)
		local hz = clock.hz
		clock.hz = 1 / seconds
		S.wait(0)
		clock.hz = hz
	end

	--[[ Open ground of the map: a square of `size` studs with a floor and nothing on it, as near to `near` as there is. ]]
	function L.open(near: any, size: number): any
		local world = S.world()
		for ring = 0, 30 do
			for turn = 0, 15 do
				local angle = turn / 16 * 2 * math.pi
				local at = near + Vector3.new(math.cos(angle) * ring * 10, 0, math.sin(angle) * ring * 10)
				local floor = world:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -12, 0))
				local good = floor ~= nil
				if floor then
					for x = -size / 2, size / 2, 6 do
						for z = -size / 2, size / 2, 6 do
							good = good
								and world:Raycast(
										floor.Position + Vector3.new(x, 2, z),
										Vector3.new(0, -4, 0)
									)
									~= nil
						end
					end
					local box = CFrame.new(floor.Position + Vector3.new(0, 16, 0))
					good = good and #world:GetPartBoundsInBox(box, Vector3.new(size, 30, size)) == 0
				end
				if good then
					return floor.Position + Vector3.new(0, 3, 0)
				end
			end
		end
		return nil
	end

	return L
end
