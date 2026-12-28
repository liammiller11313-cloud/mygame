--[[
	last_hands_busy — the five new guns (Shared/Util/NewGuns) in one's own hands while somebody does everything at once:
	shoots and reloads at once, breaks a reload off with another gun, aims in it, slides, is pinned, goes down and gets up,
	dies and comes back, and loses the gun. After each of them the gun is whole: every piece and both arms are where they
	were on a fresh one, and nothing is left of what was in the hand. For a computer (pc1080). boot=0.
]]

local X = CFG.extra
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
	E,
	CFG,
	{ map = X.map, studio = true }
)
local lib = loadchunk(readfile(CFG.here .. "/../scenarios/guns_lib.luau"), "=guns_lib")()(live.server)
lib.on = true
loadchunk(readfile(CFG.rig .. "/wire/eyes.luau"), "=tests/rig/wire/eyes.luau")()()
live.start()
live.join()
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
local Attributes = require(moduleAt("shared/Net/Attributes"))
local Weapons = require(moduleAt("shared/Config/WeaponConfig"))
local GunPieces = require(moduleAt("shared/Util/GunPieces"))
local LA = Attributes.Loadout
local server = live.server
local w, h = ui.viewport()

local function till(f, seconds: number, what: string)
	for _ = 1, seconds * 10 do
		if f() then
			return true
		end
		run(0.1)
	end
	return expect(false, "after %d s still not: %s", seconds, what)
end
run(4)
if Registry.find("SplashController"):isRunning() then
	input.down(w / 2, h / 2)
	run(0.07)
	input.up()
end
till(function()
	return Registry.find("MainMenuController"):page() == "Root"
end, 40, "the menu")
live.behind(function()
	local ben = server.join("Ben")
	server.wait(1)
	for _, c in { live.ana, ben } do
		c.fire("RequestMode", "Classic")
	end
	server.till(function()
		for _, c in { live.ana, ben } do
			c.fire("CastMapVote", "Zombieville")
		end
		server.wait(0.5)
		return live.ana.root() ~= nil
	end, 90, "a round begins")
	return true
end)
till(function()
	return me.Character ~= nil and workspace:GetAttribute("FL_RoundState") == "InProgress"
end, 60, "a round")
live.behind(function()
	server.till(function()
		for _, c in server.K.clients or { live.ana } do
			c.fire("SetReady", true)
		end
		server.wait(1)
		return server.attr("FL_WavePhase") == "Active"
	end, 120, "a wave")
	local checks = server.use("checks")
	checks.switch("God:on")
	checks.switch("Calm:on")
	for _, body in server.K.infected() do
		body.model:Destroy()
	end
	return true
end)
run(3)

local View, Gun = Registry.find("ViewmodelController"), Registry.find("WeaponController")
local slotKey = { Primary = Enum.KeyCode.One, Secondary = Enum.KeyCode.Two }
local function give(id: string, ammo: number?)
	live.behind(function()
		server.service("InventoryService"):giveWeapon(live.ana.player, id, ammo)
		return true
	end)
	run(0.2)
	key(slotKey[Weapons.get(id).slot])
	run(1.8)
end

type Look = { at: { [string]: CFrame }, seen: { [string]: number } }
local function looks(): Look?
	local model = View:getModel()
	local body
	for _, part in model and model:GetDescendants() or {} do
		if part:IsA("MeshPart") and string.sub(part.Name, -5) == "_Body" then
			body = part
		end
	end
	if not body then
		return nil
	end
	local out: Look = { at = {}, seen = {} }
	local names = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "FL_MuzzleFlash" then
			names[part.Name] = (names[part.Name] or 0) + 1
			local name = part.Name .. "#" .. names[part.Name]
			out.at[name] = body.CFrame:ToObjectSpace(part.CFrame)
			out.seen[name] = part.Transparency
		end
	end
	return out
end
local function same(fresh: Look, after: string)
	local now = looks()
	expect(now ~= nil, "%s: the gun is in the hand", after)
	if not now then
		return
	end
	local wrong = {}
	for name, at in fresh.at do
		local other = now.at[name]
		if not other then
			table.insert(wrong, name .. " is gone")
			continue
		end
		local off = (other.Position - at.Position).Magnitude
		local _, turn = (at:Inverse() * other):ToAxisAngle()
		if off > 0.02 or math.abs(turn) > 0.03 then
			table.insert(wrong, string.format("%s is %.2f and %.0f degrees off", name, off, math.deg(turn)))
		end
		if math.abs(now.seen[name] - fresh.seen[name]) > 0.01 then
			table.insert(
				wrong,
				string.format("%s is seen through %.1f, not %.1f", name, now.seen[name], fresh.seen[name])
			)
		end
	end
	expect(#wrong == 0, "%s: %s", after, table.concat(wrong, "; ", 1, math.min(#wrong, 4)))
end
local function shoot()
	input.down(w / 2, h / 2)
	run(0.07)
	input.up()
end
local function fill()
	till(function()
		local ammo = Gun:getAmmo()
		if ammo >= Gun:getDefinition().magSize then
			return not Gun:isReloading()
		end
		if not Gun:isReloading() then
			key(Enum.KeyCode.R)
		end
		return false
	end, 12, "it is loaded")
	run(1.2)
end
local function survivors(f)
	live.behind(function()
		f(server.service("SurvivorService"), live.ana.player)
		return true
	end)
end

local other = { Primary = "Secondary", Secondary = "Primary" }
for _, id in if X.only then { X.only } else lib.IDS do
	give(id)
	local definition = Weapons.get(id)
	local fresh = looks()
	expect(fresh ~= nil, "%s is in the hand", id)
	if not fresh then
		continue
	end
	local long = if definition.reloadPerShell > 0 then definition.reloadPerShell else definition.reloadTime
	local mine, away = slotKey[definition.slot], slotKey[other[definition.slot]]

	local full = Gun:getAmmo()
	shoot()
	expect(Gun:getAmmo() < full, "%s: it shoots (%d of %d)", id, Gun:getAmmo(), full)
	key(Enum.KeyCode.R)
	run(0.05)
	fill()
	same(fresh, id .. ", loaded the moment it was shot")

	for _, share in { 0.2, 0.5, 0.75, 0.95 } do
		shoot()
		run(definition.drawTime)
		key(Enum.KeyCode.R)
		run(long * share)
		key(away)
		run(0.4)
		key(mine)
		run(1)
		fill()
		same(fresh, string.format("%s, put away %d%% into a reload", id, share * 100))
	end

	-- Up to the eye in the middle of it, and down again.
	shoot()
	run(0.6)
	key(Enum.KeyCode.R)
	run(long * 0.4)
	Gun:setAiming(true)
	run(0.5)
	Gun:setAiming(false)
	fill()
	same(fresh, id .. ", aimed in a reload")

	-- Shoved (R3), sprinted and slid in it.
	shoot()
	run(0.6)
	key(Enum.KeyCode.R)
	run(long * 0.3)
	key(Enum.KeyCode.ButtonR3)
	run(0.2)
	key(Enum.KeyCode.R)
	run(0.2)
	input.keyDown(Enum.KeyCode.W)
	input.keyDown(Enum.KeyCode.LeftShift)
	run(0.6)
	key(Enum.KeyCode.C)
	run(0.3)
	shoot()
	run(0.8)
	input.keyUp(Enum.KeyCode.LeftShift)
	input.keyUp(Enum.KeyCode.W)
	run(1.5)
	fill()
	same(fresh, id .. ", shoved and slid in a reload")

	-- Pinned in it.
	shoot()
	run(0.6)
	key(Enum.KeyCode.R)
	run(long * 0.5)
	survivors(function(service, player)
		service:setPinned(player, nil, "Hunter")
	end)
	run(1)
	survivors(function(service, player)
		service:clearPinned(player)
	end)
	run(1.5)
	key(mine)
	fill()
	same(fresh, id .. ", pinned in a reload")

	-- Down, and up again.
	shoot()
	run(0.15)
	live.behind(function()
		server.use("checks").switch("God:off")
		return true
	end)
	survivors(function(service, player)
		service:incapacitate(player, {})
	end)
	run(1)
	expect(
		me:GetAttribute(Attributes.Player.State) == "Incapacitated",
		"%s: down (%s)",
		id,
		tostring(me:GetAttribute(Attributes.Player.State))
	)
	shoot()
	run(0.5)
	survivors(function(service, player)
		service:revive(player, nil)
		-- (A medkit, or the third time would be the last.)
		service:applyMedkitHeal(player)
	end)
	live.behind(function()
		server.use("checks").switch("God:on")
		return true
	end)
	run(2)
	key(mine)
	run(1)
	fill()
	same(fresh, id .. ", after they were down")

	-- Dead in the middle of a reload, and brought back: the gun they have then is one like it, and shoots.
	shoot()
	run(0.6)
	key(Enum.KeyCode.R)
	run(long * 0.5)
	survivors(function(service, player)
		service:kill(player, {})
	end)
	run(2)
	expect(View:getMuzzle() == nil, "%s: the dead hold nothing", id)
	survivors(function(service, player)
		-- (Not with a defibrillator, which Classic takes only as often as there are lives.)
		service:spawnSurvivor(player)
	end)
	run(2)
	give(id)
	fill()
	expect(View:getMuzzle() ~= nil, "%s: a gun is in the hands of somebody who came back", id)
	same(fresh, id .. ", after they were dead")

	-- Taken away in the middle of one.
	shoot()
	run(0.6)
	key(Enum.KeyCode.R)
	run(long * 0.5)
	live.behind(function()
		server.service("InventoryService"):dropWeapon(live.ana.player, definition.slot)
		return true
	end)
	run(1)
	expect(Gun:getWeaponId() ~= id and not Gun:isReloading(), "%s: gone, and with it the reload", id)
	give(id)
	fill()
	same(fresh, id .. ", taken away and had again")
	print("DONE " .. id)
end

-- Out of the round with a crossbow half drawn: nothing of it is left on the screen.
shoot()
run(0.6)
key(Enum.KeyCode.R)
run(0.8)
live.behind(function()
	live.ana.fire("LeaveMatch")
	return true
end)
till(function()
	return View:getMuzzle() == nil
end, 20, "the gun is gone with the round")

for _, line in live.errors() do
	expect(false, "the server: %s", line)
end
