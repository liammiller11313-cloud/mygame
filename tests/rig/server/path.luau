--!native
--[[
	path — PathfindingService: a way round boxes.

	The ground is looked at in squares of three studs, only where a search comes by, and what was found is kept for
	a few seconds. The way is searched for with A* over those squares and then pulled straight, so that a horde
	that asks a few times a second costs little.
]]

return function(core: any, W: any)
	local T, A, S, I = core.T, core.A, core.S, core.I
	local N = { searches = 0, failed = 0 }
	local create, magnitude = vector.create, vector.magnitude
	local floor, abs, max, min = math.floor, math.abs, math.max, math.min
	local E = A.enums

	local SQUARE = 3
	local KEEP = 8 -- seconds what is known of a square is believed
	local MOST = 5000 -- squares a search may open
	local ray = T.RaycastParams.new()
	ray.RespectCanCollide = true
	local DOWN = create(0, -1, 0)
	local solid = T.OverlapParams.new()
	solid.RespectCanCollide = true
	solid.MaxParts = 1
	local WAIST = create(0.6, 2, 0.6)

	local ground: { [number]: any } = {} -- square -> floors by height
	local edges: { [number]: any } = {}
	local function floorAt(x: number, z: number, y: number): number?
		local key = floor(x / SQUARE) * 1048576 + floor(z / SQUARE)
		local list = ground[key]
		if not list then
			list = {}
			ground[key] = list
		end
		for _, entry in list do
			if abs(entry.from - y) < 1.5 and S.now - entry.at < KEEP then
				return entry.y
			end
		end
		local from = create(x, y + 3.5, z)
		local b, t, normal = W.ray(from, DOWN * 9, ray, true)
		local found = if b and (normal :: vector).Y > 0.5 then from.Y - 9 * t else nil
		if found and #W.overlapBox(T.CFrame.new(x, found + 2.6, z), WAIST, solid) > 0 then
			-- In the middle of a wall: no ray that starts in there would ever see it.
			found = nil
		end
		if #list > 6 then
			table.clear(list)
		end
		table.insert(list, { from = y, at = S.now, y = found })
		return found
	end
	--[[ Whether a body gets from one place on the floor to another in a straight line. ]]
	local function open(a: vector, b: vector, wide: number?): boolean
		local d = b - a
		local length = magnitude(d)
		if length < 0.01 then
			return true
		end
		local way = d / length
		local side = create(-way.Z, 0, way.X) * (wide or 0.9)
		for _, lift in { 2.4, 4 } do
			local up = create(0, lift, 0)
			-- A ray does not see what it starts in: first out to the shoulders, then along.
			if
				wide
				and wide > 0.9
				and (W.ray(a + up, side, ray, true) or W.ray(a + up, -side, ray, true))
			then
				return false
			end
			if W.ray(a + up + side, d, ray, true) or W.ray(a + up - side, d, ray, true) then
				return false
			end
		end
		return true
	end
	--[[ The same for a long way, with the floor looked at every few studs. ]]
	local function straight(a: vector, b: vector): boolean
		if not open(a, b, 1.2) then
			return false
		end
		local d = b - a
		local flat = magnitude(create(d.X, 0, d.Z))
		local n = max(1, floor(flat / 4))
		local y = a.Y
		for i = 1, n do
			local at = a + d * (i / n)
			local f = floorAt(at.X, at.Z, y)
			if not f or abs(f - y) > 2.6 then
				return false
			end
			y = f
		end
		return abs(y - b.Y) < 3
	end

	local cleaned = 0
	--[[ With `near` it is enough to get that close to the goal: what a client walks up to is often solid itself. ]]
	local function search(from: vector, to: vector, near: number?): { vector }?
		N.searches += 1
		if S.now - cleaned > 60 then
			-- What is older than it is believed only takes room.
			cleaned = S.now
			table.clear(ground)
			table.clear(edges)
		end
		if straight(from, to) then
			return { from, to }
		end
		local sx, sz = floor(from.X / SQUARE), floor(from.Z / SQUARE)
		local gx, gz = floor(to.X / SQUARE), floor(to.Z / SQUARE)
		local function id(x: number, z: number): number
			return x * 1048576 + z
		end
		local open_: { any } = {}
		local best: { [number]: any } = {}
		local function push(node)
			local i = #open_ + 1
			open_[i] = node
			while i > 1 do
				local p = i // 2
				if open_[p].f <= node.f then
					break
				end
				open_[i], open_[p] = open_[p], node
				i = p
			end
		end
		local function pop()
			local top = open_[1]
			local last = table.remove(open_)
			local n = #open_
			if n > 0 then
				open_[1] = last
				local i = 1
				while true do
					local c = i * 2
					if c > n then
						break
					end
					if c < n and open_[c + 1].f < open_[c].f then
						c += 1
					end
					if open_[c].f >= last.f then
						break
					end
					open_[i], open_[c] = open_[c], last
					i = c
				end
			end
			return top
		end
		local function guess(x: number, z: number): number
			local dx, dz = abs(x - gx), abs(z - gz)
			return (max(dx, dz) + 0.41 * min(dx, dz)) * SQUARE * 1.25 -- a little greedy: quicker, and nearly as short
		end
		local first = { x = sx, z = sz, at = from, g = 0, f = guess(sx, sz), from = nil }
		best[id(sx, sz)] = first
		push(first)
		local opened = 0
		while #open_ > 0 and opened < MOST do
			local node = pop()
			if node.done then
				continue
			end
			node.done = true
			opened += 1
			if
				near
				and node ~= first
				and magnitude(create(to.X - node.at.X, 0, to.Z - node.at.Z)) <= near
			then
				to = node.at
				gx, gz = node.x, node.z
			end
			if
				abs(node.x - gx) <= 1
				and abs(node.z - gz) <= 1
				and abs(node.at.Y - to.Y) < 5
				and open(node.at, create(to.X, node.at.Y, to.Z), 0.3)
			then
				local way = { to }
				local back = node
				while back do
					table.insert(way, 1, back.at)
					back = back.from
				end
				-- Pulled straight: a corner that can be cut is cut.
				local out = { way[1] }
				local i = 1
				while i < #way do
					local j = min(#way, i + 12)
					while j > i + 1 and not straight(way[i], way[j]) do
						j -= 1
					end
					table.insert(out, way[j])
					i = j
				end
				return out
			end
			for dx = -1, 1 do
				for dz = -1, 1 do
					if dx ~= 0 or dz ~= 0 then
						local x, z = node.x + dx, node.z + dz
						local key = id(x, z)
						local known = best[key]
						local cost = node.g + (if dx ~= 0 and dz ~= 0 then 1.41 else 1) * SQUARE
						if not (known and (known.done or known.g <= cost)) then
							local px, pz = (x + 0.5) * SQUARE, (z + 0.5) * SQUARE
							local y = floorAt(px, pz, node.at.Y)
							if y and abs(y - node.at.Y) < 2.6 then
								local at = create(px, y, pz)
								local free
								if node == first then
									-- It may stand with its shoulder in a wall: out of there it goes all the same.
									free = open(from, at, 0.3)
								else
									local name = (id(node.x, node.z) * 9 + dx * 3 + dz + 4) * 64
										+ floor(node.at.Y / 4) % 64
									local edge = edges[name]
									if not edge or S.now - edge.at > KEEP then
										edge = { at = S.now, open = open(node.at, at) }
										edges[name] = edge
									end
									free = edge.open
								end
								if free then
									local new = {
										x = x,
										z = z,
										at = at,
										g = cost,
										f = cost + guess(x, z),
										from = node,
									}
									best[key] = new
									push(new)
								end
							end
						end
					end
				end
			end
		end
		N.failed += 1
		N.opened = opened
		return nil
	end
	N.search = search

	local function footing(position: vector): vector?
		local b, t, normal = W.ray(position + create(0, 1, 0), DOWN * 16, ray, true)
		if not b or (normal :: vector).Y < 0.3 then
			return nil
		end
		return position + create(0, 1 - 16 * t, 0)
	end

	A.define("Path", {
		ComputeAsync = function(self, from, to)
			if type(from) ~= "vector" or type(to) ~= "vector" then
				error("Argument 1 missing or nil", 2)
			end
			S.sleep(0.03)
			local b = self._b
			b.points = nil
			local a, g = footing(from), footing(to)
			if not a or not g then
				I.put(self, "Status", if a then E.PathStatus.ClosestNoPath else E.PathStatus.ClosestNoPath)
				I.put(self, "Status", E.PathStatus.NoPath)
				return
			end
			ray.CollisionGroup = "Default"
			local way = search(a, g)
			if not way then
				I.put(self, "Status", E.PathStatus.NoPath)
				return
			end
			local spacing = b.parameters.WaypointSpacing or 4
			local points = { T.PathWaypoint.new(way[1], E.PathWaypointAction.Walk) }
			for i = 2, #way do
				local d = way[i] - way[i - 1]
				local n = if spacing == math.huge then 1 else max(1, math.ceil(magnitude(d) / spacing))
				for k = 1, n do
					table.insert(
						points,
						T.PathWaypoint.new(way[i - 1] + d * (k / n), E.PathWaypointAction.Walk)
					)
				end
			end
			b.points = points
			I.put(self, "Status", E.PathStatus.Success)
		end,
		GetWaypoints = function(self)
			return if self._b.points then table.clone(self._b.points) else {}
		end,
		CheckOcclusionAsync = function()
			S.sleep(0.03)
			return -1
		end,
	})
	A.define("PathfindingService", {
		CreatePath = function(_, parameters)
			local path = I.make("Path")
			path._b = { parameters = parameters or {} }
			I.put(path, "Status", E.PathStatus.NoPath)
			return path
		end,
	})

	function N.reset()
		table.clear(ground)
		table.clear(edges)
		cleaned = 0
	end
	return N
end
