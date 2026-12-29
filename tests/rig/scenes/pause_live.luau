--[[
	pause_live — somebody alone pauses in the middle of everything there is to do in a round, on the real client with the
	real server behind it (wire/live.luau): a finger on FIRE, the sights up, on the run, in a slide, a reload, a medkit, a
	placement, a turret's seat, the wheel, a keypad, REQUISITIONS, the bench. The key or finger that did it stays down.
	The pause holds for as long as nobody ends it, the client asks for nothing in the round meanwhile, and RESUME gives
	the next shot, the reload and the hold back. boot=0. pc1080, pcpad, iphone14, ipad9.

		python3 -I tests/rig/screens.py . pause_live pc1080,pcpad,iphone14 boot=0
		only=turret         one of them
		hold=20             for how many seconds each pause is looked at
		ping=0.3            a slow line
]]

local X = CFG.extra
local live = loadchunk(readfile(CFG.rig .. "/wire/live.luau"), "=tests/rig/wire/live.luau")()(
	E,
	CFG,
	{ studio = true, ping = tonumber(X.ping), seed = tonumber(X.seed) }
)
loadchunk(readfile(CFG.rig .. "/wire/eyes.luau"), "=tests/rig/wire/eyes.luau")()()
live.start()
live.join()
expect(E.boot() ~= nil, "the client came up")
Registry = require(moduleAt("shared/Util/Registry"))
PA = require(moduleAt("shared/Net/Attributes")).Player
local LA = require(moduleAt("shared/Net/Attributes")).Loadout
local server = live.server
local w, h = ui.viewport()
local KEY = Enum.KeyCode
local HOLD = tonumber(X.hold) or 9
local LAG = (tonumber(X.ping) or 0.05) * 2 + 0.5
local find = Registry.find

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
if find("SplashController"):isRunning() then
	input.down(w / 2, h / 2)
	run(0.07)
	input.up()
end
till(function()
	return find("MainMenuController"):page() == "Root"
end, 40, "the menu")
local mode = X.mode or "Classic"
live.behind(function()
	server.wait(1)
	live.ana.fire("RequestMode", mode)
	server.till(function()
		live.ana.fire("CastMapVote", X.map or "Zombieville")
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
		live.ana.fire("SetReady", true)
		server.wait(1)
		return server.attr("FL_WavePhase") == "Active"
	end, 120, "a wave")
	local checks = server.use("checks")
	checks.switch("God:on")
	checks.switch("Calm:on")
	return true
end)
run(3)

-- What the client asks for, and what the server did not do for it because the round stood still.
local asked, refused = {}, 0
live.onSend = function(name, payload)
	if X.v and name == "FireWeapon" then
		print("SHOT", payload.weaponId, payload.origin, payload.direction, "head", live.ana.eye())
	end
	table.insert(asked, name)
end
local pauses = server.service("PauseService")
local refuses = pauses.refuses
pauses.refuses = function(self, player)
	local no = refuses(self, player)
	refused += if no then 1 else 0
	return no
end
local function paused(): boolean
	return workspace:GetAttribute("FL_Paused") == true
end
local pause = find("PauseController")
local touch, onPad = DEVICE.touch, DEVICE.pad
local function pressPause()
	if onPad then
		pad(KEY.ButtonSelect)
	elseif touch and not input.held then
		tap(playerGui.FL_PauseButton:FindFirstChild("Pause", true))
	elseif touch then
		pause:open() -- the other thumb: the engine has one finger
	else
		key(KEY.P)
	end
end
local function onServer(f)
	return live.behind(function()
		local ok, said = pcall(f)
		expect(ok, "%s", tostring(said))
		return true
	end)
end
-- Everything in reach, full, and somebody who stands.
local function ready()
	onServer(function()
		local inventory = server.service("InventoryService")
		inventory:giveItem(live.ana.player, "Health", "Medkit")
		inventory:giveItem(live.ana.player, "Throwable", "PipeBomb")
		live.ana.fire("SwitchSlot", "Primary")
		server.wait(0.3)
		inventory:giveWeapon(live.ana.player, "M4")
		inventory:refillReserve(live.ana.player, 1, true)
		server.wait(0.3)
	end)
	run(LAG)
end

--[[ `down` begins it and `up` lets go of whatever it held, as the hand would after RESUME. `after` looks at what came
     back. ]]
local function case(name: string, down: () -> (), up: (() -> ())?, after: (() -> ())?)
	if X.only and X.only ~= name then
		return
	end
	ready()
	down()
	local spare = #asked
	pressPause()
	run(LAG)
	if
		not expect(
			pause:isOpen() and paused(),
			"%s: paused (list %s, round %s)",
			name,
			tostring(pause:isOpen()),
			tostring(paused())
		)
	then
		if pause:isOpen() then
			pause:close()
		end
		if up then
			up()
		end
		run(1)
		return
	end
	local from = #asked
	refused = 0
	local slipped = 0
	for _ = 1, HOLD * 10 do
		run(0.1)
		slipped += if paused() then 0 else 1
	end
	local said = {}
	for index = from + 1, #asked do
		said[asked[index]] = (said[asked[index]] or 0) + 1
	end
	local list = {}
	for each, count in said do
		table.insert(list, each .. " x" .. count)
	end
	print(
		string.format(
			"%-14s paused %d s, asked: %s, refused %d (before it: %s)",
			name,
			HOLD,
			if #list > 0 then table.concat(list, ", ") else "nothing",
			refused,
			table.concat(asked, " ", spare + 1, math.min(from, spare + 12))
		)
	)
	expect(slipped == 0, "%s: the round went on for %.1f s behind the list", name, slipped / 10)
	expect(refused == 0, "%s: %d things were asked for behind the list", name, refused)
	expect(pause:isOpen(), "%s: the list went away", name)
	if up and not X.later then
		up()
	end
	if onPad or touch then
		tap(playerGui.FL_Pause:FindFirstChild("Resume", true))
	else
		key(KEY.P)
	end
	if up and X.later then
		up()
	end
	run(LAG)
	expect(not paused() and not pause:isOpen(), "%s: RESUME", name)
	if after then
		after()
	end
	-- And whatever it was, the gun fires and can be loaded again.
	onServer(function()
		live.ana.fire("SwitchSlot", "Primary")
		server.wait(0.3)
	end)
	run(LAG)
	till(function()
		return me:GetAttribute(LA.IsReloading) ~= true
	end, 8, name .. ": the reload ends")
	local before = me:GetAttribute(LA.PrimaryAmmo)
	local Input = find("InputController")
	expect(Input:isEnabled(), "%s: the controls are back", name)
	local shots = #asked
	Input:raise(Input.Action.Fire, true)
	run(0.1)
	Input:raise(Input.Action.Fire, false)
	run(LAG + 0.3)
	expect(
		me:GetAttribute(LA.PrimaryAmmo) < before,
		"%s: the gun does not fire after it (%s; %s of %s, %s, %s)",
		name,
		table.concat(asked, " ", shots + 1),
		tostring(me:GetAttribute(LA.PrimaryAmmo)),
		tostring(before),
		tostring(me:GetAttribute(PA.State)),
		tostring(me:GetAttribute(LA.ActiveSlot))
	)
end

local Input = find("InputController")
local Action = Input.Action
local function holds(action: string)
	return function()
		Input:raise(action, true)
		run(0.4)
	end, function()
		Input:raise(action, false)
	end
end

if not touch and not onPad then
	local function mouseDown()
		input.down(w / 2, h / 2 + 40)
		run(0.4)
	end
	case("fire", mouseDown, function()
		input.up()
	end)
	case("aim", function()
		input.down(w / 2, h / 2 + 40, "mouse", Enum.UserInputType.MouseButton2)
		run(0.4)
	end, function()
		input.up()
	end)
	case("sprint", function()
		input.keyDown(KEY.LeftShift)
		run(0.4)
	end, function()
		input.keyUp(KEY.LeftShift)
	end)
	case("slide", function()
		input.keyDown(KEY.LeftShift)
		run(0.3)
		input.keyDown(KEY.C)
		run(0.1)
	end, function()
		input.keyUp(KEY.C)
		input.keyUp(KEY.LeftShift)
	end)
	case("wheel", function()
		input.keyDown(KEY.Q)
		run(0.4)
	end, function()
		input.keyUp(KEY.Q)
	end)
elseif touch then
	-- A finger on the pad's own button, which stays on the glass through all of it.
	for _, name in { "Fire", "Reload", "Aim", "Crouch", "Throw" } do
		local button = playerGui.FL_Touch:FindFirstChild(name, true)
		if button and button:IsA("GuiObject") and ui.shown(button) then
			case("thumb " .. name, function()
				local x, y, wide, high = absolute(button)
				input.down(ui.real(x + wide / 2, y + high / 2))
				run(0.5)
			end, function()
				if input.held then
					input.up()
				end
			end)
		end
	end
elseif onPad then
	case("fire", function()
		input.keyDown(KEY.ButtonR2)
		run(0.4)
	end, function()
		input.keyUp(KEY.ButtonR2)
	end)
	case("aim", function()
		input.keyDown(KEY.ButtonL2)
		run(0.4)
	end, function()
		input.keyUp(KEY.ButtonL2)
	end)
	case("stick", function()
		input.stick(KEY.Thumbstick1, 0.2, 0.15)
		input.stick(KEY.Thumbstick2, 0.12, -0.2)
		run(0.4)
	end, function()
		input.stick(KEY.Thumbstick1, 0, 0)
		input.stick(KEY.Thumbstick2, 0, 0)
	end)
end
do
	local down, up = holds(Action.Fire)
	case("fire held", down, up)
	down, up = holds(Action.Interact)
	case("use held", down, up)
	down, up = holds(Action.Crouch)
	case("crouch held", down, up)
	case("reload", function()
		onServer(function()
			for _ = 1, 4 do
				live.ana.shoot(live.ana.eye() + vector.create(0, 20, 5))
				server.wait(0.3)
			end
		end)
		run(0.5)
		find("WeaponController"):beginReload()
		run(0.4)
	end)
	case("throw", function()
		Input:raise(Action.Throw, true)
		run(0.1)
		Input:raise(Action.Throw, false)
	end)
	case("heal", function()
		onServer(function()
			server.use("checks").switch("God:off")
			local survivors = server.service("SurvivorService")
			survivors:damage(live.ana.player, 50, { damageType = "Test" })
			server.use("checks").switch("God:on")
		end)
		run(LAG)
		find("ItemUse"):ask("Health")
		run(0.8)
	end)
end
-- ── what an ability puts up ─────────────────────────────────────────────────
local function own(id: string)
	onServer(function()
		local profiles = server.service("ProfileService")
		profiles:grantAbility(live.ana.player, id)
		server.service("AbilityService"):holdCooldown(live.ana.player, 1, 0)
		profiles:setAbilitySlot(live.ana.player, 1, id)
		server.wait(0.5)
	end)
	run(LAG)
end
local result
live.ana.on("AbilityResult", function(said)
	result = said
end)
local Abilities = find("AbilityController")
local placed = false
case(
	"a spot",
	function()
		own("Turret")
		result = nil
		Abilities:press(1)
		run(0.4)
		expect(Abilities:isAiming(), "a spot: it is being picked")
	end,
	nil,
	function()
		-- Still to be picked, or given up: what may not be is a turret that was asked for and is nowhere.
		expect(
			result == nil,
			"a spot: an answer came out of the pause (%s)",
			tostring(result and result.reason)
		)
		if Abilities:isAiming() then
			Abilities:setCinematic(true)
			Abilities:setCinematic(false)
		end
	end
)
case("a seat", function()
	own("Turret")
	onServer(function()
		local home = live.ana.root().Position
		for turn = 1, 12 do
			live.ana.fire("RequestAbility", {
				slot = 1,
				target = home + vector.create(9 * math.cos(turn), -3, 9 * math.sin(turn)),
			})
			server.wait(0.5)
			if result and result.ok then
				placed = true
				break
			end
		end
		expect(placed, "a seat: no turret (%s)", tostring(result and result.reason))
		local tag = server.lib("Config/AbilityConfig").TurretTag
		local turret = server.G.services.CollectionService:GetTagged(tag)[1]
		local seat = turret and turret:FindFirstChildWhichIsA("Seat", true)
		if seat then
			live.ana.place(seat.Position)
			server.wait(0.3)
			seat:Sit(live.ana.humanoid())
			server.wait(1)
		end
	end)
	run(LAG)
	expect(me:GetAttribute(PA.ManningTurret) == true, "a seat: nobody is in it")
	Input:raise(Action.Fire, true)
	run(0.5)
end, function()
	Input:raise(Action.Fire, false)
end, function()
	expect(me:GetAttribute(PA.ManningTurret) == true, "a seat: out of it after the pause")
	onServer(function()
		live.ana.humanoid().Sit = false
		local home = live.ana.root().Position
		live.ana.place(home + vector.create(25, 0, 0))
		server.wait(1)
	end)
	run(LAG)
	expect(me:GetAttribute(PA.ManningTurret) ~= true, "a seat: and out of it")
end)

-- ── pages ───────────────────────────────────────────────────────────────────
local Pad = find("VaultController")
local codes = 0
if not touch and not onPad then
	case("a keypad", function()
		local box = P.part("Box", Vector3.new(1, 1, 1), me.Character:GetPivot().Position, workspace)
		Pad:openPad(box, {
			digits = 4,
			heading = "BOX",
			status = "CODE",
			submit = function()
				codes += 1
			end,
		})
		run(0.4)
		expect(Pad:isOpen(), "a keypad: it is up")
	end, function()
		for _, each in { KEY.One, KEY.Two, KEY.Three, KEY.Four, KEY.Return } do
			key(each)
		end
		expect(codes == 0, "a keypad: a code was typed behind the list")
	end, function()
		expect(Pad:isOpen() and gui("FL_Vault").Enabled, "a keypad: it is back")
		Pad:close()
		run(0.3)
	end)
end
local function visit(name: string, controller: string)
	case(name, function() end, nil, nil)
	if X.only and X.only ~= name then
		return
	end
	ready()
	pressPause()
	run(LAG)
	tap(playerGui.FL_Pause:FindFirstChild(name, true))
	run(1)
	expect(find(controller):isOpen(), "%s: it is up", name)
	local from, slipped = #asked, 0
	refused = 0
	for _ = 1, HOLD * 10 do
		run(0.1)
		slipped += if paused() then 0 else 1
	end
	expect(slipped == 0 and refused == 0, "%s: the round went on under it (%.1f s)", name, slipped / 10)
	print(string.format("%-14s %s", name, table.concat(asked, " ", from + 1)))
	find(controller):close()
	run(1)
	expect(pause:isOpen() and paused(), "%s: the list is back, and the round stands still", name)
	pause:close()
	run(LAG)
	expect(not paused() and Input:isEnabled(), "%s: RESUME", name)
end
visit("HowTo", "BriefController")
visit("Settings", "SettingsController")
visit("Requisitions", "RequisitionController")
visit("Backpack", "BackpackController")

--[[ Roblox's own menu over it, and another window: neither ends it. ]]
case("another window", function()
	Input:raise(Action.Fire, true)
	run(0.3)
end, function()
	Input:raise(Action.Fire, false)
end)

for _, each in live.errors() do
	expect(false, "the server: %s", each)
end
