--[[
	replay — a tape of the server (server.py … tape=<file> of=<player>) played to the client: what the real server said to
	the real screen, at its times. Needs boot=0: the client starts in the middle of what is going on, as it does in Roblox.

		python3 -I tests/rig/screens.py . replay iphone14 boot=0 tape=/tmp/ana.tape draw=1 out=/tmp/p

		from= to=         seconds of the tape (what is before `from` is played as well, without a picture)
		every=30          a picture every so many seconds between them
		at=RoundEnded,JobTold      and one just after each of these remotes, wait=0.8 seconds later
		most=60           no more pictures than that
		season=3          THE LONG NIGHT began so many days ago, on the screen as on the server
		words=1           and says with each picture what is written on every screen, and what was in the remote
		hz=10             frames a second: fewer are faster
		do=<file.luau>    a scene's own hands: a function (wire) that is called once a second

	Fails on an error of the client, on a warning of the client's own code, on a remote that the client does not have and
	on one that came and nobody listens to.
]]

local X = CFG.extra
local play = loadchunk(readfile(CFG.rig .. "/wire/play.luau"), "=tests/rig/wire/play.luau")()
local wire = play(E, assert(readfile(X.tape or ""), "tape=<file> is missing"))
local hands = X["do"] and loadchunk(readfile(X["do"]), "=" .. X["do"])()
if X.season then
	-- The season as the scenario began it: so many days before that server started.
	require(E.moduleAt("shared/Config/SeasonConfig")).StartsAt = math.floor(wire.epoch)
		- tonumber(X.season) * 86400
end
wire.start()
loadchunk(readfile(CFG.rig .. "/wire/eyes.luau"), "=tests/rig/wire/eyes.luau")()()
if not game:GetService("ReplicatedStorage"):FindFirstChild("Assets") then
	guns()
end

local from, to = tonumber(X.from) or 0, tonumber(X.to) or math.huge
local every, wait_, most = tonumber(X.every), tonumber(X.wait) or 0.8, tonumber(X.most) or 60
local on = {}
for _, name in string.split(X.at or "", ",") do
	on[name] = true
end
local due: { { at: number, name: string } } = {}
local function said(value: any, deep: number?): string
	if type(value) ~= "table" or typeof(value) ~= "table" then
		return tostring(value)
	end
	local list = {}
	for key, each in value do
		table.insert(
			list,
			tostring(key) .. "=" .. (if (deep or 0) > 5 then "..." else said(each, (deep or 0) + 1))
		)
	end
	table.sort(list)
	return "{" .. table.concat(list, " ") .. "}"
end
wire.onRemote = function(name, args)
	if on[name] and wire.now() >= from then
		if X.words then
			local list = {}
			for i = 1, args.n do
				list[i] = said(args[i])
			end
			print(string.format("  %.1f %s %s", wire.now(), name, table.concat(list, ", ")))
		end
		table.insert(due, { at = wire.now() + wait_, name = name })
	end
end

expect(E.boot() ~= nil, "the client came up within 20 seconds")
Registry = require(moduleAt("shared/Util/Registry"))
PA = require(moduleAt("shared/Net/Attributes")).Player

local shots, last, nextLook = 0, -math.huge, 0
local nextShot = if every then math.max(from, wire.now()) else math.huge
while not wire.done() and wire.now() < to do
	step()
	local now = wire.now()
	if hands and now >= nextLook then
		nextLook = now + 1
		hands(wire)
	end
	local name
	if now >= from then
		if #due > 0 and now >= due[1].at then
			name = table.remove(due, 1).name
		elseif now >= nextShot then
			nextShot += every
			name = "at"
		end
	end
	if name and shots < most and now - last > 0.2 then
		shots += 1
		last = now
		SHOT(string.format("%04d_%02d_%s", math.floor(now), shots, name))
		for _, gui in if X.words then playerGui:GetChildren() else {} do
			local list = {}
			for _, word in if gui:IsA("ScreenGui") and gui.Enabled then words(gui) else {} do
				table.insert(list, (string.gsub(word.text, "%s+", " ")))
			end
			if #list > 0 then
				print("    " .. gui.Name .. ": " .. table.concat(list, " | "))
			end
		end
	end
end
run(1)

for name, count in wire.unheard do
	expect(false, "%s came %d times and nobody listens to it", name, count)
end
for what, count in wire.troubles do
	expect(false, "%s (%d times)", what, count)
end
for _, each in E.env.warnings do
	if string.find(each.message, "src/client", 1, true) or string.find(each.message, "[Fading", 1, true) then
		expect(false, "the client warned %d times: %s", each.count, each.message)
	end
end
local names = {}
for name, count in wire.heard do
	table.insert(names, name .. " " .. count)
end
table.sort(names)
print("HEARD " .. table.concat(names, ", "))
