--!native
--[[
	scheduler — time that is only counted, threads, signals and the order of a frame.

	Nothing waits for real. `step()` moves the clock on by one frame and runs what is due, in the order Roblox
	does: PreSimulation and Stepped, the physics, PostSimulation and Heartbeat, what was deferred, what was
	waiting. Every error in a thread or a handler is kept with its traceback and a count in `errors`; it stops
	that thread and nothing else.

	Signals can be immediate (a handler runs inside the line that fired it) or deferred (it runs at the end of the
	running phase), as Workspace.SignalBehavior has it.
]]

return function(T: any)
	local S = {}
	local resume, yield, running, createThread, status =
		coroutine.resume, coroutine.yield, coroutine.running, coroutine.create, coroutine.status
	local traceback = debug.traceback

	S.deferred = false -- signal behaviour
	S.epoch = 1767225600 -- 1 January 2026, what os.time says at the start
	S.maxStall = 20 -- seconds of processor time a single phase may take before it is stopped as an endless loop

	-- ── errors ──────────────────────────────────────────────────────────────

	S.errors = {} :: { { message: string, trace: string, count: number, first: number } }
	local errorByKey = {}
	S.onError = nil :: ((any) -> ())?

	--[[ Keeps one error. The same message from the same place is counted, not listed again. ]]
	function S.report(message: any, trace: string?)
		local text = tostring(message)
		local where = trace or ""
		-- The engine's own lines say nothing about the game.
		local lines = {}
		for line in string.gmatch(where, "[^\n]+") do
			if not string.find(line, "^tests/rig/") and not string.find(line, "^%[C%]") then
				table.insert(lines, line)
			end
		end
		if #lines > 0 then
			where = table.concat(lines, "\n")
		else
			where = (string.gsub(where, "\n+$", "")) -- it is the engine's own fault: all of it, then
		end
		local key = string.gsub(text, "%d+%.?%d*", "#") .. "\0" .. (lines[1] or "")
		local known = errorByKey[key]
		if known then
			known.count += 1
			return
		end
		known = { message = text, trace = where, count = 1, first = S.now }
		errorByKey[key] = known
		table.insert(S.errors, known)
		if S.onError then
			S.onError(known)
		end
	end

	-- ── threads ─────────────────────────────────────────────────────────────

	S.now = 0 -- virtual seconds since the start
	S.frame = 0

	-- What is waiting for a time: a heap by time, then by order.
	local heap: { any } = {}
	local order = 0
	local waiting = {} -- thread -> its entry
	local function less(a, b): boolean
		if a.at == b.at then
			return a.order < b.order
		end
		return a.at < b.at
	end
	local function push(entry)
		order += 1
		entry.order = order
		local i = #heap + 1
		heap[i] = entry
		while i > 1 do
			local parent = i // 2
			if less(entry, heap[parent]) then
				heap[i] = heap[parent]
				heap[parent] = entry
				i = parent
			else
				break
			end
		end
	end
	local function pop()
		local top = heap[1]
		local last = table.remove(heap)
		local n = #heap
		if n > 0 then
			heap[1] = last
			local i = 1
			while true do
				local child = i * 2
				if child > n then
					break
				end
				if child < n and less(heap[child + 1], heap[child]) then
					child += 1
				end
				if less(heap[child], last) then
					heap[i] = heap[child]
					heap[child] = last
					i = child
				else
					break
				end
			end
		end
		return top
	end

	--[[ Runs a thread on, and keeps the error if it dies of one. ]]
	local function run(thread: thread, ...)
		local ok, message = resume(thread, ...)
		if not ok then
			S.report(message, traceback(thread))
		end
		return ok
	end
	S.resume = run

	-- Threads for handlers are used again when one is through: a horde fires thousands of signals a second.
	local free: thread? = nil
	local function callInFree(f, ...)
		local thread = free
		free = nil
		f(...)
		free = thread
	end
	local function handlerThread(f, ...)
		callInFree(f, ...)
		while true do
			callInFree(yield())
		end
	end
	local function call(f, ...)
		if not free then
			free = createThread(handlerThread)
		end
		run(free :: thread, f, ...)
	end
	S.call = call

	-- What was deferred, in order, for the end of the running phase.
	local queue: { any } = {}
	local queueHead, queueTail = 1, 0
	local function deferCall(entry)
		queueTail += 1
		queue[queueTail] = entry
	end
	function S.drain()
		local done = 0
		while queueHead <= queueTail do
			local entry = queue[queueHead]
			queue[queueHead] = nil
			queueHead += 1
			done += 1
			if done > 200000 then
				S.report("the deferred queue never gets empty: something defers itself again and again", "")
				table.clear(queue)
				queueHead, queueTail = 1, 0
				break
			end
			if entry.connection then
				if not entry.connection._off then
					call(entry.connection._f, table.unpack(entry, 1, entry.n))
				end
			elseif not entry.cancelled then
				waiting[entry.thread] = nil
				run(entry.thread, table.unpack(entry, 1, entry.n))
			end
		end
		queueHead, queueTail = 1, 0
	end

	local task = {}
	S.task = task
	local function threadOf(f: any, who: string): thread
		if type(f) == "function" then
			return createThread(f)
		elseif type(f) == "thread" then
			return f
		end
		error(
			string.format(
				"invalid argument #1 to '%s' (function or thread expected, got %s)",
				who,
				T.typeof(f)
			),
			3
		)
	end
	function task.spawn(f: any, ...)
		local thread = threadOf(f, "spawn")
		run(thread, ...)
		return thread
	end
	function task.defer(f: any, ...)
		local thread = threadOf(f, "defer")
		local entry = { thread = thread, n = select("#", ...), ... }
		waiting[thread] = entry
		deferCall(entry)
		return thread
	end
	--[[ A wait of "not a number" seconds. In the heap below it would be neither before nor after anything else, and
	     everything behind it would wait for good. What Roblox makes of one is not written down anywhere. ]]
	local function isNumber(seconds: any, who: string): any
		if seconds ~= seconds then
			S.report(
				string.format("task.%s was given a time that is not a number (0/0)", who),
				debug.traceback()
			)
			return 0
		end
		return seconds
	end
	function task.delay(seconds: number?, f: any, ...)
		seconds = isNumber(seconds, "delay")
		if f == nil then
			error("invalid argument #2 to 'delay' (function or thread expected)", 2)
		end
		local thread = threadOf(f, "delay")
		local entry =
			{ thread = thread, at = S.now + math.max(tonumber(seconds) or 0, 0), n = select("#", ...), ... }
		waiting[thread] = entry
		push(entry)
		return thread
	end
	function task.wait(seconds: number?): number
		seconds = isNumber(seconds, "wait")
		local thread = running()
		local from = S.now
		local entry = { thread = thread, at = from + math.max(tonumber(seconds) or 0, 0), n = 0 }
		waiting[thread] = entry
		push(entry)
		yield()
		return S.now - from
	end
	function task.cancel(thread: thread)
		if type(thread) ~= "thread" then
			error("invalid argument #1 to 'cancel' (thread expected, got " .. T.typeof(thread) .. ")", 2)
		end
		local entry = waiting[thread]
		if entry then
			entry.cancelled = true
			waiting[thread] = nil
		end
		local state = status(thread)
		if state == "suspended" then
			coroutine.close(thread)
		elseif state ~= "dead" then
			error("cannot cancel thread", 2)
		end
	end
	function task.synchronize() end
	function task.desynchronize() end

	--[[ For the engine's own calls that take time: the running thread stands still until `resumeAt`. ]]
	S.sleep = task.wait
	--[[ A thread that waits for something else than time gives itself to `S.park`, and is woken with S.wake. ]]
	function S.park()
		return yield()
	end
	function S.wake(thread: thread, ...)
		if status(thread) == "suspended" then
			run(thread, ...)
		end
	end

	S.globals = {
		wait = function(seconds: number?)
			return task.wait(math.max(seconds or 0, 0.03)), S.now
		end,
		delay = function(seconds: number?, f)
			task.delay(seconds, f)
		end,
		spawn = function(f)
			task.delay(0, f)
		end,
	}

	-- ── signals ─────────────────────────────────────────────────────────────

	local connectionMethods = {}
	local connectionMeta = { __type = "RBXScriptConnection" }
	connectionMeta.__index = function(self, key)
		if key == "Connected" then
			return self._on
		end
		local method = (connectionMethods :: any)[key]
		if method then
			return method
		end
		error(string.format("%s is not a valid member of RBXScriptConnection", tostring(key)), 2)
	end
	function connectionMethods.Disconnect(self)
		if not self._on then
			self._off = true
			return
		end
		self._on = false
		self._off = true
		local signal = self._signal
		local at = table.find(signal._list, self)
		if at then
			-- A new list, because the old one may be being walked right now.
			local list = table.clone(signal._list)
			table.remove(list, at)
			signal._list = list
		end
	end
	connectionMethods.disconnect = connectionMethods.Disconnect

	local signalMethods = {}
	local signalMeta = { __type = "RBXScriptSignal" }
	signalMeta.__index = function(_, key)
		local method = (signalMethods :: any)[key]
		if method then
			return method
		end
		error(string.format("%s is not a valid member of RBXScriptSignal", tostring(key)), 2)
	end
	signalMeta.__tostring = function(self)
		return "Signal " .. self._name
	end
	S.signalMeta = signalMeta
	local NONE = table.freeze({})

	function S.signal(name: string)
		return setmetatable({ _name = name, _list = NONE }, signalMeta)
	end

	local function connect(self, f, once: boolean?)
		if type(f) ~= "function" then
			error("Attempt to connect failed: Passed value is not a function", 3)
		end
		local connection = setmetatable({ _on = true, _off = false, _signal = self, _f = f }, connectionMeta)
		if once then
			connection._f = function(...)
				if connection._on then
					connection._on = false
					local at = table.find(self._list, connection)
					if at then
						local list = table.clone(self._list)
						table.remove(list, at)
						self._list = list
					end
					f(...)
				end
			end
		end
		local list = table.clone(self._list)
		table.insert(list, connection)
		self._list = list
		return connection
	end
	function signalMethods.Connect(self, f)
		return connect(self, f)
	end
	signalMethods.connect = signalMethods.Connect
	signalMethods.ConnectParallel = signalMethods.Connect
	function signalMethods.Once(self, f)
		return connect(self, f, true)
	end
	function signalMethods.Wait(self)
		local thread = running()
		connect(self, function(...)
			if status(thread) == "suspended" then
				run(thread, ...)
			end
		end, true)
		return yield()
	end
	signalMethods.wait = signalMethods.Wait

	--[[ Fires a signal: the engine's own way to raise an event. ]]
	local function fire(signal, ...)
		local list = signal._list
		if #list == 0 then
			return
		end
		if S.deferred then
			for _, connection in list do
				deferCall({ connection = connection, n = select("#", ...), ... })
			end
		else
			for _, connection in list do
				if connection._on then
					call(connection._f, ...)
				end
			end
		end
	end
	S.fire = fire
	--[[ Lets go of everybody who listens; what was already deferred still runs, as in Roblox. ]]
	function S.disconnectAll(signal)
		for _, connection in signal._list do
			connection._on = false
		end
		signal._list = NONE
	end

	-- ── the frame ───────────────────────────────────────────────────────────

	S.hz = 20
	-- Phases an engine hangs its work on; each is a function (dt) or nil.
	S.phases = {} :: { [string]: ((number) -> ())? }

	local function phase(name: string, dt: number)
		local f = S.phases[name]
		if f then
			setlimit(S.maxStall)
			f(dt)
			S.drain()
		end
	end
	local function resumeDue()
		-- What a woken thread asks for now is for the next frame, even with a wait of nothing.
		local last = order
		local kept
		while heap[1] and heap[1].at <= S.now + 1e-9 do
			local entry = pop()
			if entry.cancelled then
				continue
			end
			if entry.order > last then
				kept = kept or {}
				table.insert(kept, entry)
				continue
			end
			if waiting[entry.thread] == entry then
				waiting[entry.thread] = nil
			end
			setlimit(S.maxStall)
			if status(entry.thread) == "suspended" then
				run(entry.thread, table.unpack(entry, 1, entry.n))
			end
			S.drain()
		end
		if kept then
			for _, entry in kept do
				local before = entry.order
				push(entry)
				entry.order = before
			end
		end
	end
	-- The garbage is collected a little in every frame, by how much was made: see gcstop in luaurun/README.md.
	local used = 0
	local function tidy()
		local now = gcinfo()
		gcstep(math.max(256, math.ceil((now - used) * 3)))
		used = gcinfo()
	end

	--[[ One frame. ]]
	function S.step()
		local dt = 1 / S.hz
		S.frame += 1
		S.now += dt
		phase("input", dt)
		phase("preRender", dt)
		phase("preSimulation", dt)
		phase("physics", dt)
		phase("postSimulation", dt)
		phase("heartbeat", dt)
		S.drain()
		resumeDue()
		phase("late", dt)
		tidy()
	end

	--[[ Everything that is still waiting is thrown away: a server that has gone. ]]
	function S.reset()
		table.clear(heap)
		table.clear(waiting)
		table.clear(queue)
		queueHead, queueTail = 1, 0
		free = nil
	end

	-- ── the clock as scripts see it ─────────────────────────────────────────

	T.now = function()
		return S.epoch + S.now
	end
	S.os = table.freeze({
		clock = function()
			return S.now + 1000
		end,
		time = function(t: any?)
			if t then
				return os.time(t)
			end
			return math.floor(S.epoch + S.now)
		end,
		date = function(format: string?, t: number?)
			return os.date(format or "%c", t or math.floor(S.epoch + S.now))
		end,
		difftime = os.difftime,
	})
	S.globals.tick = function()
		return S.epoch + S.now
	end
	S.globals.time = function()
		return S.now
	end
	S.globals.elapsedTime = S.globals.time

	return S
end
