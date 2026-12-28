--!native
--[[
	instance — the tree: Instance.new, parents and children, attributes, tags, Clone, Destroy, and every property
	read and written through the class's own table of members (api.luau).

	How an instance is built, because everything else leans on it: the instance is a table with its hidden fields
	(all of them in `create` below). Its metatable is its own, and `__index` is the table of its properties, so that reading a
	property that has been read before calls no function at all. What is not there yet falls through to one
	function per class, which knows defaults, methods, events and children.
]]

return function(T: any, A: any, S: any)
	local I = {}
	local typeof = T.typeof
	local fire, signal = S.fire, S.signal

	local SELF = "\0self"
	I.count = 0

	-- Called by an engine to hear of things: each is a list of functions.
	I.onEnterWorkspace = {} :: { (any) -> () } -- (instance) for each one that came under Workspace
	I.onLeaveWorkspace = {} :: { (any) -> () }

	local function isInstance(value: any): boolean
		return type(value) == "table" and typeof(value) == "Instance"
	end
	I.isInstance = isInstance

	local function nameOf(self): string
		return self._p.Name
	end

	local function fullName(self): string
		local parts = { nameOf(self) }
		local parent = self._p.Parent
		while parent and parent ~= I.game do
			table.insert(parts, 1, nameOf(parent))
			parent = parent._p.Parent
		end
		return table.concat(parts, ".")
	end
	I.fullName = fullName

	--[[ The table of an instance for things few of them have: a callback, a lock, a source. ]]
	local function rare(self): any
		local x = self._x
		if not x then
			x = {}
			self._x = x
		end
		return x
	end
	I.rare = rare

	-- ── reading ─────────────────────────────────────────────────────────────

	local function findChild(self, name: string)
		for _, child in self._k do
			if child._p.Name == name then
				return child
			end
		end
		return nil
	end
	I.findChild = findChild

	--[[ The event of an instance, made the first time somebody asks for it. ]]
	local function eventOf(self, name: string)
		local props = self._p
		local known = rawget(props, name)
		if known then
			return known
		end
		known = signal(name)
		rawset(props, name, known)
		local list = self._e
		if list then
			table.insert(list, known)
		else
			self._e = { known }
		end
		return known
	end
	I.event = eventOf
	--[[ Raises an event of an instance, if anybody ever asked for it. ]]
	function I.raise(self, name: string, ...)
		local known = rawget(self._p, name)
		if known then
			fire(known, ...)
		end
	end
	local raise = I.raise

	local function fallThrough(class: any)
		local members = class.members
		local className = class.name
		return function(props, key)
			local member = members[key]
			if type(member) == "function" then
				-- Kept too: the next call finds it without coming through here.
				rawset(props, key, member)
				return member
			end
			local self = rawget(props, SELF)
			if member then
				if member.prop then
					local get = member.get
					if get then
						return get(self)
					end
					if member.name ~= key then
						return self[member.name]
					end
					local value = member.default
					-- Kept, so that the next read finds it at once.
					if value ~= nil then
						rawset(props, key, value)
					end
					return value
				elseif member.event then
					return eventOf(self, key)
				end
				error(
					string.format(
						"%s is a callback member of %s; you can only set the callback value, get is not available",
						key,
						className
					),
					2
				)
			end
			local child = findChild(self, key)
			if child then
				return child
			end
			error(
				string.format('%s is not a valid member of %s "%s"', tostring(key), className, fullName(self)),
				2
			)
		end
	end

	-- ── writing ─────────────────────────────────────────────────────────────

	--[[ Tells whoever listens that a property has another value now. ]]
	local function notify(self, key: string)
		if I.heard then -- the wire (wire/tape.luau) listens
			I.heard(self, key)
		end
		local watchers = self._pcs
		if watchers then
			local s = watchers[key]
			if s then
				fire(s)
			end
		end
		local changed = rawget(self._p, "Changed")
		if changed then
			if self._c.isa.ValueBase then
				if key == "Value" then
					fire(changed, self._p.Value)
				end
			else
				fire(changed, key)
			end
		end
	end
	I.notify = notify

	local setParent

	local function assign(self, key: any, value: any)
		local member = self._c.members[key]
		if type(member) ~= "table" then
			if member then
				error(
					string.format(
						'%s is not a valid member of %s "%s" (it is a method)',
						tostring(key),
						self._c.name,
						fullName(self)
					),
					3
				)
			end
			error(
				string.format(
					'%s is not a valid member of %s "%s"',
					tostring(key),
					self._c.name,
					fullName(self)
				),
				3
			)
		end
		if member.event then
			error(string.format("%s cannot be assigned to", key), 3)
		elseif member.callback then
			local got, wanted = member.check(value)
			if wanted then
				error(
					string.format(
						"Unable to assign property %s. %s expected, got %s",
						key,
						wanted,
						typeof(value)
					),
					3
				)
			end
			rare(self)[key] = got
			if member.after then
				member.after(self, got)
			end
			return
		end
		if member.readOnly then
			error(string.format("Unable to assign property %s. Property is read only", key), 3)
		end
		key = member.name
		if key == "Parent" then
			setParent(self, value, 4)
			return
		end
		local got, wanted = member.check(value)
		if wanted then
			error(
				string.format("Unable to assign property %s. %s expected, got %s", key, wanted, typeof(value)),
				3
			)
		end
		local set = member.set
		if set then
			set(self, got, member)
			return
		end
		local props = self._p
		local old = rawget(props, key)
		if old == nil then
			old = member.default
		end
		if old == got then
			return
		end
		if got == nil then
			rawset(props, key, nil)
		else
			props[key] = got
		end
		if member.after then
			member.after(self, got, old)
		end
		notify(self, key)
	end
	-- A place, a turn or a speed that is not a number (0/0): once a body has one, nothing gets it back.
	local function noNumber(value: any): boolean
		local kind = typeof(value)
		if kind == "Vector3" then
			return value ~= value or value.X ~= value.X or value.Y ~= value.Y or value.Z ~= value.Z
		elseif kind == "CFrame" then
			local p, look, up = value.Position, value.LookVector, value.UpVector
			return p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z or look.X ~= look.X or up.Y ~= up.Y
		end
		return kind == "number" and value ~= value
	end
	I.noNumber = noNumber
	function I.sayNoNumber(value: any, what: string)
		if noNumber(value) then
			S.report(what .. " was given something that is not a number (0/0)", debug.traceback())
		end
	end
	local function newIndex(self, key, value)
		if noNumber(value) then
			S.report(
				string.format(
					"%s.%s was given something that is not a number (0/0)",
					self._p.ClassName,
					tostring(key)
				),
				debug.traceback()
			)
		end
		assign(self, key, value)
	end

	--[[ Sets a property from the engine's side: no check, read-only ones too, and the change is told. ]]
	function I.put(self, key: string, value: any)
		local props = self._p
		local old = rawget(props, key)
		if old == value then
			return
		end
		rawset(props, key, value)
		notify(self, key)
	end

	-- ── making one ──────────────────────────────────────────────────────────

	local propsMeta = {} -- by class name
	local function tostringOf(self)
		return self._p.Name
	end
	local function noIteration(self)
		error("attempt to iterate over a Instance value", 2)
	end

	local function create(class: any)
		local meta = propsMeta[class.name]
		if not meta then
			meta = { __index = fallThrough(class) }
			propsMeta[class.name] = meta
		end
		local props: any = { Name = class.name, ClassName = class.name }
		-- Every hidden field is there from the start: one that was not would be looked for among the properties.
		local self: any = {
			_c = class,
			_p = props,
			_k = {}, -- children
			_w = false, -- under Workspace
			_g = false, -- under the game
			_a = false, -- attributes
			_t = false, -- tags
			_e = false, -- the events somebody asked for
			_pcs = false, -- signals of GetPropertyChangedSignal
			_as = false, -- and of GetAttributeChangedSignal
			_wait = false, -- who waits for a child
			_dead = false,
			_path = false, -- a script's file
			_b = false, -- the engine's own: a part's body, a Humanoid's state, a player's client
			_x = false, -- what is rare: I.rare(instance) gives the table
		}
		props[SELF] = self
		setmetatable(props, meta)
		I.count += 1
		return setmetatable(self, {
			__index = props,
			__newindex = newIndex,
			__type = "Instance",
			__tostring = tostringOf,
			__iter = noIteration,
		})
	end

	--[[ An instance of any class, also one that Instance.new would refuse (Player, a service). ]]
	function I.make(className: string, parent: any?, name: string?)
		local class = A.class(className)
		assert(class, "no such class: " .. className)
		local self = create(class)
		if name then
			self._p.Name = name
		end
		if class.made then
			class.made(self)
		end
		if parent then
			setParent(self, parent, 2)
		end
		return self
	end

	I.Instance = {
		new = function(className: string, parent: any?)
			if type(className) ~= "string" then
				error(
					string.format("invalid argument #1 to 'new' (string expected, got %s)", typeof(className)),
					2
				)
			end
			local class = A.class(className)
			if not class or not class.creatable then
				error(string.format('Unable to create an Instance of type "%s"', className), 2)
			end
			local self = create(class)
			if class.made then
				class.made(self)
			end
			if parent ~= nil then
				if not isInstance(parent) then
					error(
						string.format(
							"invalid argument #2 to 'new' (Instance expected, got %s)",
							typeof(parent)
						),
						2
					)
				end
				setParent(self, parent, 3)
			end
			return self
		end,
		fromExisting = function(existing: any)
			local copy = existing:Clone()
			for _, child in copy._k do
				child:Destroy()
			end
			return copy
		end,
	}

	-- ── the tree ────────────────────────────────────────────────────────────

	local tagged: { [string]: any } = {} -- tag -> { set, list?, added, removed }
	I.tagged = tagged
	local function tagEntry(tag: string)
		local entry = tagged[tag]
		if not entry then
			entry =
				{ set = {}, order = {}, added = signal("InstanceAdded"), removed = signal("InstanceRemoved") }
			tagged[tag] = entry
		end
		return entry
	end
	I.tagEntry = tagEntry
	local function tagIn(self, tag: string)
		local entry = tagEntry(tag)
		if not entry.set[self] then
			entry.set[self] = true
			table.insert(entry.order, self)
			fire(entry.added, self)
		end
	end
	local function tagOut(self, tag: string)
		local entry = tagEntry(tag)
		if entry.set[self] then
			entry.set[self] = nil
			local at = table.find(entry.order, self)
			if at then
				table.remove(entry.order, at)
			end
			fire(entry.removed, self)
		end
	end

	local function eachBelow(self, f: (any) -> ())
		for _, child in table.clone(self._k) do
			f(child)
			if #child._k > 0 then
				eachBelow(child, f)
			end
		end
	end

	--[[ Whether something is under Workspace or under the game, written on it and everything in it. ]]
	local function settle(self, world: boolean, inGame: boolean)
		if self._c.name == "Workspace" then
			self._w, self._g = true, inGame
			for _, child in table.clone(self._k) do
				settle(child, true, inGame)
			end
			return
		end
		if self._w == world and self._g == inGame then
			return
		end
		local wasWorld, wasGame = self._w, self._g
		self._w, self._g = world, inGame
		if world ~= wasWorld then
			for _, f in if world then I.onEnterWorkspace else I.onLeaveWorkspace do
				f(self)
			end
		end
		if inGame ~= wasGame then
			if self._t then
				for tag in table.clone(self._t) do
					if inGame then
						tagIn(self, tag)
					else
						tagOut(self, tag)
					end
				end
			end
			local onGame = self._c.onGame
			if onGame then
				onGame(self, inGame)
			end
		end
		for _, child in table.clone(self._k) do
			settle(child, world, inGame)
		end
	end

	--[[ The ancestors of `from` (itself too) that somebody listens to for an event about descendants. ]]
	local function listening(from: any, event: string): { any }?
		local found
		while from do
			local s = rawget(from._p, event)
			if s and #s._list > 0 then
				found = found or {}
				table.insert(found, s)
			end
			from = from._p.Parent
		end
		return found
	end

	local function wakeWaiters(parent: any, child: any)
		local waiters = parent._wait
		if not waiters then
			return
		end
		local name = child._p.Name
		local list = waiters[name]
		if list then
			waiters[name] = nil
			for _, thread in list do
				S.wake(thread, child)
			end
		end
	end

	setParent = function(self, parent: any, level: number)
		local props = self._p
		local old = rawget(props, "Parent")
		if parent ~= nil and not isInstance(parent) then
			error(string.format("invalid argument #3 (Instance expected, got %s)", typeof(parent)), level)
		end
		if self._dead then
			if parent == nil then
				return
			end
			error(
				string.format(
					"The Parent property of %s is locked, current parent: NULL, new parent %s",
					nameOf(self),
					if parent then nameOf(parent) else "NULL"
				),
				level
			)
		end
		if self._x and self._x.locked then
			error(
				string.format(
					"The Parent property of %s is locked, current parent: %s",
					nameOf(self),
					if old then nameOf(old) else "NULL"
				),
				level
			)
		end
		if parent == old then
			return
		end
		if parent == self then
			error(string.format("Attempt to set %s as its own parent", fullName(self)), level)
		end
		local up = parent
		while up do
			if up == self then
				error(
					string.format(
						"Attempt to set parent of %s to %s would result in circular reference",
						fullName(self),
						fullName(parent)
					),
					level
				)
			end
			up = up._p.Parent
		end

		if old then
			local leaving = listening(old, "DescendantRemoving")
			if leaving then
				for _, s in leaving do
					fire(s, self)
				end
				eachBelow(self, function(child)
					for _, s in leaving do
						fire(s, child)
					end
				end)
			end
			local at = table.find(old._k, self)
			if at then
				table.remove(old._k, at)
			end
		end
		rawset(props, "Parent", parent)
		if parent then
			table.insert(parent._k, self)
		end
		settle(self, parent ~= nil and (parent._w == true), parent ~= nil and (parent._g == true))

		if old then
			raise(old, "ChildRemoved", self)
			local hook = old._c.childRemoved
			if hook then
				hook(old, self)
			end
		end
		if parent and rawget(props, "Parent") == parent then
			local hook = parent._c.childAdded
			if hook then
				hook(parent, self)
			end
			raise(parent, "ChildAdded", self)
			wakeWaiters(parent, self)
			local arriving = listening(parent, "DescendantAdded")
			if arriving then
				for _, s in arriving do
					fire(s, self)
				end
				eachBelow(self, function(child)
					for _, s in arriving do
						fire(s, child)
					end
				end)
			end
		end
		raise(self, "AncestryChanged", self, parent)
		if #self._k > 0 then
			eachBelow(self, function(child)
				raise(child, "AncestryChanged", self, parent)
			end)
		end
		notify(self, "Parent")
	end
	I.setParent = function(self, parent)
		setParent(self, parent, 2)
	end

	-- ── what every instance can do ──────────────────────────────────────────

	local M = {}

	local function wantString(value: any, argument: number, method: string)
		if type(value) ~= "string" then
			if value == nil then
				error(string.format("Argument %d missing or nil", argument), 3)
			elseif type(value) ~= "number" then
				error(
					string.format(
						"invalid argument #%d to '%s' (string expected, got %s)",
						argument,
						method,
						typeof(value)
					),
					3
				)
			end
		end
	end

	function M.IsA(self, name: string)
		wantString(name, 1, "IsA")
		return self._c.isa[name] == true
	end
	M.isA = M.IsA
	function M.GetPropertyChangedSignal(self, name: string)
		local member = self._c.members[name]
		if type(member) ~= "table" or not member.prop then
			error(string.format("%s is not a valid property name.", tostring(name)), 2)
		end
		name = member.name
		local watchers = self._pcs
		if not watchers then
			watchers = {}
			self._pcs = watchers
		end
		local s = watchers[name]
		if not s then
			s = signal(name .. "Changed")
			watchers[name] = s
		end
		return s
	end
	A.define("Object", M)

	local N = {}
	function N.GetChildren(self)
		return table.clone(self._k)
	end
	local function gather(self, list: { any })
		for _, child in self._k do
			table.insert(list, child)
			if #child._k > 0 then
				gather(child, list)
			end
		end
	end
	I.gather = gather
	function N.GetDescendants(self)
		local list = {}
		gather(self, list)
		return list
	end
	local function findDeep(self, name: string)
		for _, child in self._k do
			if child._p.Name == name then
				return child
			end
			local found = findDeep(child, name)
			if found then
				return found
			end
		end
		return nil
	end
	function N.FindFirstChild(self, name: string, recursive: boolean?)
		wantString(name, 1, "FindFirstChild")
		if recursive then
			return findDeep(self, name)
		end
		return findChild(self, name)
	end
	function N.FindFirstDescendant(self, name: string)
		return findDeep(self, name)
	end
	function N.FindFirstChildOfClass(self, name: string)
		wantString(name, 1, "FindFirstChildOfClass")
		for _, child in self._k do
			if child._c.name == name then
				return child
			end
		end
		return nil
	end
	local function findIsA(self, name: string, recursive: boolean?)
		for _, child in self._k do
			if child._c.isa[name] then
				return child
			end
			if recursive then
				local found = findIsA(child, name, true)
				if found then
					return found
				end
			end
		end
		return nil
	end
	function N.FindFirstChildWhichIsA(self, name: string, recursive: boolean?)
		wantString(name, 1, "FindFirstChildWhichIsA")
		return findIsA(self, name, recursive)
	end
	function N.FindFirstAncestor(self, name: string)
		wantString(name, 1, "FindFirstAncestor")
		local up = self._p.Parent
		while up do
			if up._p.Name == name then
				return up
			end
			up = up._p.Parent
		end
		return nil
	end
	function N.FindFirstAncestorOfClass(self, name: string)
		wantString(name, 1, "FindFirstAncestorOfClass")
		local up = self._p.Parent
		while up do
			if up._c.name == name then
				return up
			end
			up = up._p.Parent
		end
		return nil
	end
	function N.FindFirstAncestorWhichIsA(self, name: string)
		wantString(name, 1, "FindFirstAncestorWhichIsA")
		local up = self._p.Parent
		while up do
			if up._c.isa[name] then
				return up
			end
			up = up._p.Parent
		end
		return nil
	end
	function N.WaitForChild(self, name: string, timeout: number?)
		wantString(name, 1, "WaitForChild")
		local child = findChild(self, name)
		if child then
			return child
		end
		local thread = coroutine.running()
		local waiters = self._wait
		if not waiters then
			waiters = {}
			self._wait = waiters
		end
		local list = waiters[name]
		if not list then
			list = {}
			waiters[name] = list
		end
		table.insert(list, thread)
		local done = false
		if timeout then
			S.task.delay(timeout, function()
				if not done then
					local at = table.find(list, thread)
					if at then
						table.remove(list, at)
					end
					S.wake(thread, nil)
				end
			end)
		else
			local where = debug.traceback()
			S.task.delay(5, function()
				if not done and S.warn then
					S.warn(
						string.format(
							"Infinite yield possible on '%s:WaitForChild(\"%s\")'\n%s",
							fullName(self),
							name,
							where
						)
					)
				end
			end)
		end
		local found = S.park()
		done = true
		return found
	end
	function N.IsDescendantOf(self, other: any)
		if other ~= nil and not isInstance(other) then
			error(
				string.format(
					"invalid argument #1 to 'IsDescendantOf' (Instance expected, got %s)",
					typeof(other)
				),
				2
			)
		end
		local up = self._p.Parent
		while up do
			if up == other then
				return true
			end
			up = up._p.Parent
		end
		return other == nil
	end
	function N.IsAncestorOf(self, other: any)
		if not isInstance(other) then
			error(
				string.format(
					"invalid argument #1 to 'IsAncestorOf' (Instance expected, got %s)",
					typeof(other)
				),
				2
			)
		end
		local up = other._p.Parent
		while up do
			if up == self then
				return true
			end
			up = up._p.Parent
		end
		return false
	end
	N.GetFullName = fullName

	-- attributes

	local ATTRIBUTE_TYPES = {
		string = true,
		boolean = true,
		number = true,
		Vector3 = true,
		Vector2 = true,
		CFrame = true,
		Color3 = true,
		UDim = true,
		UDim2 = true,
		BrickColor = true,
		NumberRange = true,
		NumberSequence = true,
		ColorSequence = true,
		Rect = true,
		Font = true,
		EnumItem = true,
	}
	function N.SetAttribute(self, name: string, value: any)
		wantString(name, 1, "SetAttribute")
		if
			#name > 100
			or string.find(name, "[^%w_%-%./]")
			or string.sub(name, 1, 3) == "RBX"
			or name == ""
		then
			error(string.format("Attribute name '%s' is not allowed", name), 2)
		end
		if value ~= nil then
			local kind = typeof(value)
			if not ATTRIBUTE_TYPES[kind] then
				error(string.format("%s is not a supported attribute type", kind), 2)
			end
		end
		local attributes = self._a
		if not attributes then
			if value == nil then
				return
			end
			attributes = {}
			self._a = attributes
		end
		if attributes[name] == value then
			return
		end
		attributes[name] = value
		if I.heardAttribute then -- the wire
			I.heardAttribute(self, name, value)
		end
		local watchers = self._as
		if watchers and watchers[name] then
			fire(watchers[name])
		end
		raise(self, "AttributeChanged", name)
	end
	function N.GetAttribute(self, name: string)
		wantString(name, 1, "GetAttribute")
		local attributes = self._a
		return if attributes then attributes[name] else nil
	end
	function N.GetAttributes(self)
		return if self._a then table.clone(self._a) else {}
	end
	function N.GetAttributeChangedSignal(self, name: string)
		wantString(name, 1, "GetAttributeChangedSignal")
		local watchers = self._as
		if not watchers then
			watchers = {}
			self._as = watchers
		end
		local s = watchers[name]
		if not s then
			s = signal(name .. "AttributeChanged")
			watchers[name] = s
		end
		return s
	end

	-- tags

	function N.AddTag(self, tag: string)
		wantString(tag, 1, "AddTag")
		local tags = self._t
		if not tags then
			tags = {}
			self._t = tags
		end
		if not tags[tag] then
			tags[tag] = true
			if I.heardTag then -- the wire
				I.heardTag(self, tag, true)
			end
			if self._g then
				tagIn(self, tag)
			end
		end
	end
	function N.RemoveTag(self, tag: string)
		wantString(tag, 1, "RemoveTag")
		local tags = self._t
		if tags and tags[tag] then
			tags[tag] = nil
			if I.heardTag then -- the wire
				I.heardTag(self, tag, false)
			end
			if self._g then
				tagOut(self, tag)
			end
		end
	end
	function N.HasTag(self, tag: string)
		wantString(tag, 1, "HasTag")
		local tags = self._t
		return tags ~= false and tags[tag] == true
	end
	function N.GetTags(self)
		local list = {}
		for tag in self._t or {} do
			table.insert(list, tag)
		end
		table.sort(list)
		return list
	end

	-- the end of one

	local function silence(self)
		for _, s in self._e or {} do
			S.disconnectAll(s)
		end
		for _, s in self._pcs or {} do
			S.disconnectAll(s)
		end
		for _, s in self._as or {} do
			S.disconnectAll(s)
		end
	end
	local function destroy(self)
		if self._dead then
			return
		end
		raise(self, "Destroying")
		if not self._dead then
			setParent(self, nil, 3)
			self._dead = true
			for _, child in table.clone(self._k) do
				destroy(child)
			end
			silence(self)
			local gone = self._c.destroyed
			if gone then
				gone(self)
			end
		end
	end
	function N.Destroy(self)
		if self._x and self._x.locked then
			error(string.format("The Parent property of %s is locked", nameOf(self)), 2)
		end
		destroy(self)
	end
	function N.ClearAllChildren(self)
		for _, child in table.clone(self._k) do
			destroy(child)
		end
	end

	-- copies

	local function copyTree(self, map: { [any]: any })
		if self._p.Archivable == false then
			return nil
		end
		local class = self._c
		local copy = create(class)
		map[self] = copy
		local props = copy._p
		for key, value in self._p do
			local member = class.members[key]
			-- Events, the way back to itself and the parent are its own.
			if type(member) == "table" and member.prop and key ~= "Parent" then
				rawset(props, key, value)
			end
		end
		if self._a then
			copy._a = table.clone(self._a)
		end
		if self._t then
			copy._t = table.clone(self._t)
		end
		copy._path = self._path
		if self._x and self._x.source then
			rare(copy).source = self._x.source
		end
		if class.copied then
			class.copied(self, copy)
		end
		if class.made then
			class.made(copy)
		end
		for _, child in self._k do
			local childCopy = copyTree(child, map)
			if childCopy then
				setParent(childCopy, copy, 2)
			end
		end
		return copy
	end
	function N.Clone(self)
		local map = {}
		local copy = copyTree(self, map)
		-- What pointed at something inside the tree points at its copy now.
		for original, twin in map do
			for key, value in original._p do
				if type(value) == "table" and map[value] and key ~= "Parent" and key ~= SELF then
					rawset(twin._p, key, map[value])
				end
			end
		end
		return copy
	end

	function N.IsPropertyModified(self, name: string)
		local member = self._c.members[name]
		return self[name] ~= (member and member.default)
	end
	function N.ResetPropertyToDefault(self, name: string)
		self[name] = self._c.members[name].default
	end
	function N.GetActor()
		return nil
	end
	A.define("Instance", N)
	A.define("Instance", {
		-- A waiter is there for a name too: something may get it later.
		Name = {
			after = function(self)
				local parent = self._p.Parent
				if parent then
					wakeWaiters(parent, self)
				end
			end,
		},
	})

	A.define("BaseScript", {
		Enabled = { default = true },
		Disabled = {
			get = function(self)
				return not self.Enabled
			end,
			set = function(self, value)
				self.Enabled = not value
			end,
		},
	})

	-- ── a new game ──────────────────────────────────────────────────────────

	--[[ An empty DataModel. `root` marks it as what `_g` is about. ]]
	function I.newGame()
		table.clear(tagged)
		local game = create(A.class("DataModel"))
		game._p.Name = "Game"
		game._g = true
		rare(game).locked = true
		I.game = game
		return game
	end

	return I
end
