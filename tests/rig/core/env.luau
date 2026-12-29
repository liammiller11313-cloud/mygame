--!native
--[[
	env — what a script of the game finds around it: the globals, `script`, and require() of a ModuleScript.

	The globals are one table for all scripts; each script has a small one of its own in front of it, with
	`script` in it. The game's files are loaded unchanged, under their own path, so that a traceback names them.
]]

return function(T: any, A: any, S: any, I: any)
	local E = {}
	local typeof = T.typeof

	E.root = "" -- the project that is being run
	E.prints = {} :: { string } -- the last lines printed
	E.warnings = {} :: { { message: string, count: number, first: number } }
	E.onPrint = nil :: ((string) -> ())?
	E.onWarn = nil :: ((string) -> ())?
	E.onCaught = nil :: ((string, string) -> ())? -- set before E.globals: hears of every error a pcall of the game swallows
	local warningByKey = {}

	local function join(...): string
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring((select(i, ...)))
		end
		return table.concat(parts, " ")
	end
	local function printed(...)
		local text = join(...)
		table.insert(E.prints, text)
		if #E.prints > 2000 then
			table.remove(E.prints, 1)
		end
		if E.onPrint then
			E.onPrint(text)
		end
	end
	local function warned(...)
		local text = join(...)
		local key = string.gsub(text, "%d+%.?%d*", "#")
		local known = warningByKey[key]
		if known then
			known.count += 1
		else
			known = { message = text, count = 1, first = S.now }
			warningByKey[key] = known
			table.insert(E.warnings, known)
		end
		if E.onWarn then
			E.onWarn(text)
		end
	end
	S.warn = warned
	E.warn = warned

	--[[ The globals, made anew for every server so that _G and shared are empty again. `game` and `workspace` are
	     put in here; `extra` is what one engine alone has. ]]
	function E.globals(game: any, workspace: any, extra: { [string]: any }?)
		local lib = table.clone(math) :: any
		lib.random = function(low: number?, high: number?)
			local random = T.globalRandom
			if low == nil then
				return random:NextNumber()
			end
			local a, b = if high == nil then 1 else low, high or low
			if a > b then
				error(
					"invalid argument #" .. (if high then "2" else "1") .. " to 'random' (interval is empty)",
					2
				)
			end
			return random:NextInteger(a, b)
		end
		lib.randomseed = function(seed: number)
			T.globalRandom = T.Random.new(seed)
		end
		table.freeze(lib)
		local globals: any = {
			game = game,
			Game = game,
			workspace = workspace,
			Workspace = workspace,
			Enum = A.enums,
			Instance = I.Instance,
			task = table.freeze(table.clone(S.task)),
			os = S.os,
			math = lib,
			typeof = T.typeof,
			type = T.type,
			print = printed,
			warn = warned,
			_G = {},
			shared = {},
			_VERSION = "Luau",
			getmetatable = function(value: any)
				if type(value) == "table" then
					local meta = getmetatable(value)
					if meta and rawget(meta, "__type") then
						return "The metatable is locked"
					end
					return meta
				elseif type(value) == "vector" then
					return "The metatable is locked"
				end
				return getmetatable(value)
			end,
			settings = function()
				return { Rendering = {}, Network = {} }
			end,
			require = function(module: any)
				return E.require(module)
			end,
		}
		for _, name in
			{
				"Vector3",
				"Vector2",
				"CFrame",
				"Color3",
				"BrickColor",
				"UDim",
				"UDim2",
				"Rect",
				"NumberRange",
				"NumberSequence",
				"NumberSequenceKeypoint",
				"ColorSequence",
				"ColorSequenceKeypoint",
				"Ray",
				"Region3",
				"Region3int16",
				"Vector3int16",
				"Vector2int16",
				"Random",
				"DateTime",
				"RaycastParams",
				"OverlapParams",
				"TweenInfo",
				"PathWaypoint",
				"PhysicalProperties",
				"Font",
				"Faces",
				"Axes",
				"Content",
				"Path2DControlPoint",
			}
		do
			assert(T[name], name)
			globals[name] = if name == "Vector3" then table.freeze(table.clone(T[name])) else T[name]
		end
		-- One by one: getfenv() would switch off the quick way to every global.
		globals.assert, globals.error, globals.ipairs, globals.pairs, globals.next =
			assert, error, ipairs, pairs, next
		globals.pcall, globals.xpcall, globals.select, globals.setmetatable =
			pcall, xpcall, select, setmetatable
		globals.rawequal, globals.rawget, globals.rawset, globals.rawlen = rawequal, rawget, rawset, rawlen
		globals.tonumber, globals.tostring, globals.unpack = tonumber, tostring, table.unpack
		globals.newproxy, globals.gcinfo = newproxy, gcinfo
		globals.string, globals.table, globals.bit32, globals.buffer = string, table, bit32, buffer
		globals.utf8, globals.coroutine, globals.vector = utf8, coroutine, vector
		globals.debug = table.freeze({
			traceback = debug.traceback,
			info = debug.info,
			profilebegin = function() end,
			profileend = function() end,
			setmemorycategory = function() end,
			resetmemorycategory = function() end,
			getmemorycategory = function()
				return ""
			end,
		})
		for name, value in S.globals do
			globals[name] = value
		end
		if E.onCaught then
			local function note(ok, ...)
				if not ok then
					E.onCaught(tostring((...)), debug.traceback())
				end
				return ok, ...
			end
			globals.pcall = function(f, ...)
				return note(pcall(f, ...))
			end
			globals.xpcall = function(f, handler, ...)
				return note(xpcall(f, handler, ...))
			end
		end
		for name, value in extra or {} do
			globals[name] = value
		end
		E.shared = globals
		E.modules = {}
		return globals
	end

	--[[ The compiled function of a script, with its own `script`. ]]
	function E.load(script: any): ((...any) -> ...any, string)
		local path = script._path
		local source, name
		if script._x and script._x.source then
			source, name = script._x.source, "=" .. (path or I.fullName(script))
		elseif path then
			source, name = readfile(E.root .. "/" .. path), "=" .. path
			assert(source, "cannot read " .. path)
			-- A scenario's own word in a config that is frozen: `E.patch = function(path, source) ... end`, before a boot.
			if E.patch then
				source = E.patch(path, source) or source
			end
			if string.find(path, "%.json$") then
				local value = jsondecode(source)
				return function()
					return value
				end, name
			end
		else
			return function() end, "=empty"
		end
		local f, message =
			loadgame(source, name, setmetatable({ script = script }, { __index = E.shared }), E.shared)
		if not f then
			error(message, 0)
		end
		return f, name
	end

	--[[ Runs a Script or a LocalScript in a thread of its own. ]]
	function E.run(script: any): thread
		local f = E.load(script)
		return S.task.spawn(f)
	end

	function E.require(module: any)
		if typeof(module) ~= "Instance" then
			error("Attempted to call require with invalid argument(s).", 3)
		end
		if module._c.name ~= "ModuleScript" then
			error("Attempted to call require with invalid argument(s).", 3)
		end
		local entry = E.modules[module]
		if entry then
			if entry.state == "done" then
				return entry.value
			elseif entry.state == "failed" then
				error("Requested module experienced an error while loading", 3)
			elseif entry.running then
				error("Requested module was required recursively", 3)
			end
			table.insert(entry.waiting, coroutine.running())
			S.park()
			return E.require(module)
		end
		entry = { state = "loading", waiting = {}, running = true }
		E.modules[module] = entry
		local ok, f = pcall(E.load, module)
		if not ok then
			entry.state = "failed"
			S.report(f, "")
			error("Requested module experienced an error while loading", 3)
		end
		-- In a thread of its own, as Roblox does it: its error is its own, with its own traceback.
		local thread = coroutine.create(function()
			local results = table.pack(f())
			if results.n ~= 1 then
				error("Module code did not return exactly one value", 0)
			end
			entry.value = results[1]
			entry.state = "done"
		end)
		if not S.resume(thread) then
			entry.state = "failed"
		end
		entry.running = false
		if entry.state == "loading" then
			-- It waits for something; so does whoever asked for it.
			table.insert(entry.waiting, coroutine.running())
			S.task.spawn(function()
				while coroutine.status(thread) ~= "dead" do
					S.task.wait()
				end
				if entry.state == "loading" then
					entry.state = "failed"
				end
				for _, waiter in entry.waiting do
					S.wake(waiter)
				end
			end)
			S.park()
		end
		if entry.state == "failed" then
			error("Requested module experienced an error while loading", 3)
		end
		return entry.value
	end

	--[[ What was warned and printed so far is forgotten. ]]
	function E.clear()
		table.clear(E.prints)
		table.clear(E.warnings)
		table.clear(warningByKey)
	end

	return E
end
