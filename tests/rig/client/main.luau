--[[
	main — runs one scene on one device: boots the game's client, gives the scene its names, reports.

		luaurun tests/rig/client/main.luau <tree> <scene.luau> <device> <out folder> [key=value ...]

	screens.py calls it. Everything a scene can use is made here; README.md, "How to write a scene", lists it.
]]

local tree, scenePath, deviceName, out = ARGS[1], ARGS[2], ARGS[3], ARGS[4]
local rig = string.match(debug.info(1, "s"), "^=?(.*)/client/main%.luau$") or (tree .. "/tests/rig")
if not readfile(rig .. "/client/engine.luau") then
	rig = tree .. "/tests/rig"
end
local extra = {}
for i = 5, #ARGS do
	local key, value = string.match(ARGS[i], "^([%w_%.]+)=(.*)$")
	if key then
		extra[key] = value
	end
end

local function part(path: string)
	local f, message = loadchunk(assert(readfile(path), "cannot read " .. path), "=" .. path)
	assert(f, message)
	return f()
end
local devices = part(rig .. "/client/devices.luau")
local device = assert(devices[deviceName], "no device named " .. tostring(deviceName))

local started = clock()
local E = part(rig .. "/client/engine.luau")({ rig = rig, tree = tree, device = device, options = extra })
local S, I, T, Enum, ui = E.S, E.I, E.T, E.Enum, E.ui
local input = E.input
local KEY = Enum.KeyCode

-- ── what is told ────────────────────────────────────────────────────────────

local ERRORS = {}
local fails, checks = 0, 0
local loud = extra.v ~= nil
S.onError = function(known)
	table.insert(ERRORS, known.message .. "\n" .. known.trace)
end
E.env.onPrint = function(line)
	if loud then
		print("  | " .. line)
	end
end
E.env.onWarn = function(line)
	-- The client's own bootstrap catches what a controller throws, and says so in a warning.
	if string.find(line, "[Fading Light client]", 1, true) and string.find(line, "FAILED", 1, true) then
		table.insert(ERRORS, (string.gsub(line, "=====+", "")))
	elseif string.find(line, "tests/rig/", 1, true) or string.find(line, "THE TEST ENGINE", 1, true) then
		-- What the game caught and only warned about, but the engine caused.
		table.insert(ERRORS, "THE ENGINE, caught by the game: " .. line)
	elseif loud then
		print("  ! " .. line)
	end
end

local function path(object): string
	if not object then
		return "nothing"
	end
	local names = {}
	local at = object
	while at and at ~= E.playerGui do
		table.insert(names, 1, at._p.Name)
		at = at._p.Parent
	end
	return table.concat(names, ".")
end

--[[ What a scene knows is wrong in the game already: a list of { pattern, least }. A failure that matches is said as
     KNOWN and does not fail the run, so that a new one is seen. `least`: the smaller of two numbers the pattern
     catches must not be under it, or it has become worse and fails. strict=1 fails them all. ]]
local KNOWN: { any } = {}
local known = 0
local function isKnown(text: string): boolean
	if extra.strict and extra.strict ~= "0" then
		return false
	end
	for _, each in KNOWN do
		local a, b = string.match(text, each[1])
		if a and (not each[2] or math.min(tonumber(a) or 0, tonumber(b) or 0) >= each[2]) then
			return true
		end
	end
	return false
end

local function fail(text: string, ...)
	if select("#", ...) > 0 then
		text = string.format(text, ...)
	end
	if isKnown(text) then
		known += 1
		if loud then
			print("KNOWN " .. text)
		end
		return false
	end
	fails += 1
	print("FAIL  " .. text)
	return false
end
local function expect(ok: any, text: string, ...): any
	checks += 1
	if not ok then
		fail(text, ...)
	elseif extra.all then
		print("ok    " .. (if select("#", ...) > 0 then string.format(text, ...) else text))
	end
	return ok
end

-- ── hands ───────────────────────────────────────────────────────────────────

local run = E.run
local function step(frames: number?)
	for _ = 1, frames or 1 do
		S.step()
	end
end

--[[ The middle of what can be seen of a piece, in Roblox's coordinates, or nil and why not. ]]
local function middle(object): (number?, any, string?)
	if not E.alive(object) then
		return nil, nil, "it is not in the game any more"
	end
	if not ui.shown(object) then
		return nil, nil, "it is not shown (Visible or Enabled is off)"
	end
	local item = ui.item(object)
	if not item then
		return nil, nil, "it is on no screen"
	end
	local box = item.box
	if box.w <= 0 or box.h <= 0 then
		return nil, nil, "it has no size"
	end
	local x, y = box.x + box.w / 2, box.y + box.h / 2
	if item.turn then
		local m = item.turn
		x, y = m[1] * x + m[3] * y + m[5], m[2] * x + m[4] * y + m[6]
	else
		local cut = E.layout.meet(item.clip, { box.x, box.y, box.w, box.h })
		if cut[3] <= 1 or cut[4] <= 1 then
			return nil, nil, "it is outside what its list or the glass shows"
		end
		x, y = cut[1] + cut[3] / 2, cut[2] + cut[4] / 2
	end
	return x, y, nil
end

--[[ Scrolls the lists round a piece until its middle is in their windows, as a hand would. ]]
local function bring(object)
	ui.settle()
	local at = object._p.Parent
	while at do
		if at._c.name == "ScrollingFrame" then
			local box, list = E.layout.of[object], E.layout.of[at]
			if box and list and list.canvas then
				local up, down = box.y - list.y, (box.y + box.h) - (list.y + list.h)
				local left, right = box.x - list.x, (box.x + box.w) - (list.x + list.w)
				if up < -1 or down > 1 or left < -1 or right > 1 then
					input.scroll(
						at,
						if left < -1 then left elseif right > 1 then right else 0,
						if up < -1 then up elseif down > 1 then down else 0
					)
					step(2)
				end
			end
		end
		at = at._p.Parent
	end
end

-- Whether a press at the middle of a piece reaches it. Counts a failure when it does not.
local function reaches(object, what: string): (boolean, number?, number?)
	checks += 1
	bring(object)
	ui.settle()
	local x, y, why = middle(object)
	if not x then
		return fail("%s(%s): %s", what, path(object), why)
	end
	local taker, topmost, _, tops = input.owner(x, y :: any, if E.device.touch then "touch" else "mouse")
	if taker ~= object then
		local wx, wy = ui.glass(x, y :: any)
		return fail(
			"%s(%s): the press at %.0f, %.0f goes to %s; on top there is %s",
			what,
			path(object),
			wx,
			wy,
			path(taker),
			-- What stands in the way on the piece's own screen, when nobody took it.
			path(if taker then topmost else tops[ui.screenOf(object)] or topmost)
		)
	end
	return true, x, y :: any
end

local hands = {}
--[[ A press on the middle of a piece, by the rules of the device. On a controller: selected and A. ]]
function hands.tap(object, seconds: number?)
	if object == nil then
		return fail("tap(nil)")
	end
	if E.device.pad then
		checks += 1
		ui.settle()
		if not object._p.Selectable then
			return fail("tap(%s): a controller cannot stand on it (Selectable is off)", path(object))
		elseif not ui.shown(object) then
			return fail("tap(%s): it is not shown", path(object))
		end
		E.service("GuiService").SelectedObject = object
		step()
		input.keyDown(KEY.ButtonA)
		run(seconds or 0.07)
		input.keyUp(KEY.ButtonA)
		step()
		return true
	end
	local ok, x, y = reaches(object, "tap")
	if not ok then
		return false
	end
	if not E.device.touch then
		input.move(x :: number, y :: number)
		step()
	end
	input.down(x, y)
	run(seconds or 0.07)
	input.up()
	step()
	return true
end
-- The left mouse button on a piece, whatever the device is otherwise.
function hands.click(object)
	local ok, x, y = reaches(object, "click")
	if ok then
		input.move(x, y)
		input.down(x, y, "mouse")
		step(2)
		input.up()
		step()
	end
	return ok
end
function hands.hold(object, seconds: number)
	return hands.tap(object, seconds)
end
--[[ A finger or the mouse put on a piece (or on x, y of the glass) and moved by dx, dy points. ]]
function hands.drag(object, dx: number, dy: number, seconds: number?)
	local x, y
	if type(object) == "table" and object._p then
		ui.settle()
		local why
		x, y, why = middle(object)
		if not x then
			return fail("drag(%s): %s", path(object), why)
		end
	else
		x, y = ui.real(object[1], object[2])
	end
	local count = math.max(math.round((seconds or 0.3) * S.hz), 2)
	input.down(x, y)
	step()
	for i = 1, count do
		input.move(x + dx * i / count, y + dy * i / count)
		step()
	end
	input.up()
	step()
	return true
end
function hands.wheel(object, steps: number)
	ui.settle()
	local x, y, why = middle(object)
	if not x then
		return fail("wheel(%s): %s", path(object), why)
	end
	input.wheel(x, y, steps)
	step()
	return true
end
function hands.key(code, seconds: number?)
	input.keyDown(code)
	run(seconds or 0.07)
	input.keyUp(code)
	step()
end
hands.pad = hands.key

--[[ Walks a controller's selection to a piece with the D-pad alone and answers how many presses it took, or nil
     when it cannot be reached that way. ]]
function hands.walk(object): number?
	local gui = E.service("GuiService")
	ui.settle()
	local from = gui._p.SelectedObject
	if not from then
		return nil
	end
	local seen, queue = { [from] = true }, { { from, 0 } }
	local head = 1
	while queue[head] do
		local at, count = queue[head][1], queue[head][2]
		head += 1
		if at == object then
			return count
		end
		for _, way in { KEY.DPadUp, KEY.DPadDown, KEY.DPadLeft, KEY.DPadRight } do
			local to = input.next(at, way)
			if to and not seen[to] then
				seen[to] = true
				table.insert(queue, { to, count + 1 })
			end
		end
	end
	return nil
end

-- ── the names a scene has ───────────────────────────────────────────────────

local env
local function setDevice(new, _turned: boolean?)
	env.DEVICE = new
	E.setDevice(new)
end

local shots = 0
local function SHOT(name: string): string
	local file = string.format(
		"%s/%s_%s__%s.json",
		out,
		string.match(scenePath, "([^/]+)%.luau$") or "scene",
		deviceName,
		string.gsub(name, "[^%w_%-]", "_")
	)
	writefile(file, jsonencode(E.dump()))
	shots += 1
	print("SHOT " .. file)
	return file
end

local P = {}
function P.part(name: string, size, at, parent)
	local made = I.make("Part", nil, name)
	made.Size = size
	made.CFrame = if T.typeof(at) == "CFrame" then at else T.CFrame.new(at)
	made.Anchored = true
	I.setParent(made, parent or E.workspace)
	return made
end
P.press = hands.key
E.onSend = function(...)
	if P.onSend then
		P.onSend(...)
	end
end

local globals = E.env.shared
env = {
	CFG = {
		here = string.match(scenePath, "^(.*)/[^/]+$") or ".",
		rig = rig,
		tree = tree,
		out = out,
		extra = extra,
		device = deviceName,
	},
	DEVICE = device,
	setDevice = setDevice,
	playerGui = E.playerGui,
	me = E.me,
	P = P,
	E = E,
	part = part, -- a file of the engine's as the engine loads it (wire/live.luau)
	keepVectors = function() -- a second core brings a metatable of its own for vectors: this puts ours back
		local meta = getmetatable(T.Vector3.zero :: any)
		return function()
			setvectormeta(meta)
		end
	end,
	ui = ui,
	input = input,
	moduleAt = E.moduleAt,
	loadchunk = function(source: string, name: string?)
		return loadchunk(source, name, setmetatable({}, { __index = env }))
	end,
	readfile = readfile,
	writefile = writefile,
	jsonencode = jsonencode,
	jsondecode = jsondecode,
	clock = clock,
	-- For scenes that measure (scenes/cost_phone.luau).
	stacks = profile,
	collectgarbage = collectgarbage,
	gcinfo = gcinfo,
	newInstance = function(class: string, name: string?, parent)
		return I.make(class, parent, name)
	end,
	V = T.Vector3.new,
	run = run,
	step = step,
	hear = E.hear,
	sent = E.sent,
	absolute = function(object)
		ui.settle()
		return ui.absolute(object)
	end,
	shown = ui.shown,
	pathOf = path,
	SHOT = SHOT,
	ERRORS = ERRORS,
	expect = expect,
	fail = fail,
	KNOWN = KNOWN,
	type_ = input.type,
	reaches = reaches,
	print = function(...)
		local words = {}
		for i = 1, select("#", ...) do
			words[i] = tostring((select(i, ...)))
		end
		print(table.concat(words, " "))
	end,
}
for name, f in hands do
	env[name] = f
end
setmetatable(env, { __index = globals })
-- Older scenes reach into an instance under this name.
rawset(E.me, "_props", E.me._p)

-- ── running it ──────────────────────────────────────────────────────────────

--[[ The scene is a thread of its own, so that what it calls of the game may wait. While it waits, time runs. ]]
local function thread(f, limit: number)
	local co = coroutine.create(f)
	local ok, message = coroutine.resume(co)
	local till = S.now + limit
	while ok and coroutine.status(co) ~= "dead" and S.now < till do
		S.step()
	end
	if not ok then
		table.insert(ERRORS, "THE SCENE: " .. tostring(message) .. "\n" .. debug.traceback(co))
	elseif coroutine.status(co) ~= "dead" then
		table.insert(
			ERRORS,
			"THE SCENE never ended: it waits for something that does not come\n" .. debug.traceback(co)
		)
	end
end
env.boot = E.boot

if extra.boot ~= "0" then
	thread(function()
		expect(E.boot() ~= nil, "the client came up within 20 seconds")
	end, 60)
	env.Registry = E.env.require(E.moduleAt("shared/Util/Registry"))
	env.PA = E.env.require(E.moduleAt("shared/Net/Attributes")).Player
end
local kit = loadchunk(
	assert(readfile(rig .. "/client/kit.luau")),
	"=tests/rig/client/kit.luau",
	setmetatable({}, { __index = env })
)
assert(kit, "kit.luau")
for name, f in kit() do
	env[name] = f
end

if extra.profile then
	profile(true)
end
local source = assert(readfile(scenePath), "cannot read " .. scenePath)
local scene, message =
	loadchunk(source, "=" .. scenePath, setmetatable({}, { __index = env, __newindex = env }))
if scene then
	thread(scene, tonumber(extra.limit) or 600)
else
	table.insert(ERRORS, "THE SCENE does not compile: " .. tostring(message))
end

if extra.profile then
	local book, looks = profile()
	for _, by in { 1, 2 } do
		local rows = {}
		for name, n in book do
			table.insert(rows, { name, n[by] })
		end
		table.sort(rows, function(a, b)
			return a[2] > b[2]
		end)
		print("-- by", by)
		for i = 1, 28 do
			if rows[i] then
				print(string.format("%5.1f%% %s", rows[i][2] / looks * 100, rows[i][1]))
			end
		end
	end
end

-- ── the report ──────────────────────────────────────────────────────────────

-- An error the scheduler kept is listed once with how often it came.
local count = 0
for _, each in ERRORS do
	count += 1
	local lines = {}
	for line in string.gmatch(each, "[^\n]+") do
		-- The engine's own lines say nothing about the game.
		if #lines == 0 or (not string.find(line, "tests/rig/c%l+/") and not string.find(line, "%[C%]")) then
			table.insert(lines, line)
		end
	end
	print("ERROR " .. table.concat(lines, "\n      ", 1, math.min(#lines, 14)))
end
for _, known in S.errors do
	if known.count > 1 then
		print(string.format("      (%d times: %s)", known.count, string.sub(known.message, 1, 120)))
	end
end
-- What the game warned about on its own account, each once, the first twenty.
local warned = 0
for _, each in E.env.warnings do
	if
		not string.find(each.message, "FAILED", 1, true)
		and not string.find(each.message, "tests/rig/", 1, true)
	then
		warned += 1
		if warned <= 20 or loud then
			local line = string.gsub(each.message, "%s*\n%s*", " / ")
			print(
				string.format(
					"WARN %s%s",
					if each.count > 1 then each.count .. " times: " else "",
					string.sub(line, 1, 300)
				)
			)
		end
	end
end
if warned > 20 and not loud then
	print(string.format("WARN and %d more (v=1 says them all)", warned - 20))
end
for name, times in E.A.missing do
	print(string.format("ENGINE has no %s, asked %d times", name, times))
end
for family in E.text.unknown do
	print("ENGINE has no font " .. family .. ", measured and drawn as Roboto")
end
if known > 0 then
	print(
		string.format(
			"KNOWN %d faults of the game that this scene lists already (v=1 says them, strict=1 fails them)",
			known
		)
	)
end
print(
	string.format(
		"SUMMARY scene=%s device=%s checks=%d fails=%d errors=%d cpu=%.1fs",
		string.match(scenePath, "([^/]+)%.luau$") or scenePath,
		deviceName,
		checks,
		fails,
		count,
		clock() - started
	)
)
exit(if fails + count > 0 then 1 else 0)
