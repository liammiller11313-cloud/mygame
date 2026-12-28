--[[
	newguns_hands — the five guns that come with their own file (Shared/Util/NewGuns) in a player's own hands and in
	somebody else's, on the real client with the real server behind it (wire/live.luau). boot=0.

	In one's own: each has its pieces, shoots as the hand asks, and is loaded. The lever swings after every shot and takes
	the bolt with it, once for each; a reload goes round by round and a shot breaks it off; the crossbow stands there
	loose until it is drawn, with one string and one pair of limbs to be seen at any time. In somebody else's hands the
	lever swings too, and the crossbow is seen as it is.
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
local Menu, Splash = Registry.find("MainMenuController"), Registry.find("SplashController")
local server = live.server

local function till(f, seconds: number, what: string)
	for _ = 1, seconds * 10 do
		if f() then
			return true
		end
		run(0.1)
	end
	return expect(false, "after %d s still not: %s", seconds, what)
end
local w, h = ui.viewport()
run(4)
if Splash:isRunning() then
	input.down(w / 2, h / 2)
	run(0.07)
	input.up()
end
till(function()
	return Menu:page() == "Root"
end, 40, "the menu")

-- Somebody else as well, and the round.
local ben = live.behind(function()
	local other = server.join("Ben")
	return other
end)
run(2)
till(function()
	return #game:GetService("Players"):GetPlayers() == 2
end, 20, "Ben is here")
-- At the workbench: each of the five lies there and can be built on, or none of its parts would fit.
live.behind(function()
	local profiles = server.service("ProfileService")
	server.till(function()
		return profiles:isReady(live.ana.player)
	end, 30, "a profile")
	for _, id in lib.IDS do
		profiles:grant(live.ana.player, id)
	end
	return true
end)
run(1)
local Bench = Registry.find("GunsmithController")
for _, id in lib.IDS do
	Bench:open(id)
	run(2.5)
	local none, named = false, false
	for _, gui in playerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled then
			for _, word in words(gui, true) do
				none = none or string.find(word.text, "NO PARTS", 1, true) ~= nil
				named = named or string.upper(word.text) == string.upper(Weapons.Definitions[id].displayName)
			end
		end
	end
	expect(named, "%s lies on the bench", id)
	expect(not none, "%s takes parts", id)
	SHOT("bench_" .. id)
	Bench:close()
	run(1)
end

live.behind(function()
	for _, c in { live.ana, ben } do
		c.fire("RequestMode", "Classic")
	end
	server.till(function()
		for _, c in { live.ana, ben } do
			c.fire("CastMapVote", X.map or "Zombieville")
		end
		server.wait(0.5)
		return server.attr("FL_RoundState") ~= "Lobby"
	end, 90, "a round begins")
	server.till(function()
		return live.ana.root() ~= nil and ben.root() ~= nil
	end, 60, "everybody has a body")
	return true
end)
till(function()
	return me.Character ~= nil and workspace:GetAttribute("FL_RoundState") == "InProgress"
end, 60, "a round")
live.behind(function()
	server.till(function()
		for _, c in { live.ana, ben } do
			c.fire("SetReady", true)
		end
		server.wait(1)
		return server.attr("FL_WavePhase") == "Active"
	end, 90, "a wave")
	local checks = server.use("checks")
	checks.switch("God:on")
	checks.switch("Calm:on")
	for _, body in server.K.infected() do
		body.model:Destroy()
	end
	return true
end)
run(3)

local View = Registry.find("ViewmodelController")
local Gun = Registry.find("WeaponController")
local function give(id: string, ammo: number?, who: any?)
	live.behind(function()
		local c = who or live.ana
		server.service("InventoryService"):giveWeapon(c.player, id, ammo)
		if who then
			c.switch(Weapons.get(id).slot)
		end
		return true
	end)
	if not who then
		run(0.2)
		key(if Weapons.get(id).slot == "Primary" then Enum.KeyCode.One else Enum.KeyCode.Two)
	end
	run(1.6)
end
local function pieces(model: any): { [string]: any }
	local out = {}
	for _, part in model and model:GetDescendants() or {} do
		local name = part:GetAttribute(GunPieces.Attribute)
		if name then
			out[name] = part
		elseif part:IsA("MeshPart") and string.sub(part.Name, -5) == "_Body" then
			out.Body = part
		end
	end
	return out
end
-- Where a piece is on the gun: what the body is not moved by.
local function on(here, name: string): CFrame
	return here.Body.CFrame:ToObjectSpace(here[name].CFrame)
end
local function turned(a: CFrame, b: CFrame): number
	local _, angle = (a:Inverse() * b):ToAxisAngle()
	return math.deg(angle)
end
local function ammo(): number
	return me:GetAttribute(LA.PrimaryAmmo) or 0
end
local function pull(seconds: number)
	input.down(w / 2, h / 2)
	run(seconds)
	input.up()
end

-- ── each of them ────────────────────────────────────────────────────────────

for _, id in lib.IDS do
	give(id)
	local here = pieces(View:getModel())
	expect(here.Body ~= nil, "%s is in the hand", id)
	for name in lib.SIZES[id] do
		if
			table.find(
				{ "Mag", "Bolt", "Slide", "Lever", "Arrow", "String", "StringShot", "Limbs", "LimbsShot" },
				name
			)
		then
			expect(here[name] ~= nil, "%s has its %s", id, name)
		end
	end
	SHOT("own_" .. id)
end

-- ── what was fired ──────────────────────────────────────────────────────────

-- The one that was thrown last: how fast it goes down, and to the right of the gun.
local function thrown(id: string): (number, number)
	give(id)
	local folder = workspace:FindFirstChild("FL_Casings")
	local before = {}
	for _, part in folder and folder:GetDescendants() or {} do
		if part:IsA("BasePart") then
			before[part] = part.CFrame.Position
		end
	end
	pull(1 / 30)
	local right = View:getModel():GetPivot().RightVector
	folder = workspace:FindFirstChild("FL_Casings")
	for _, part in folder and folder:GetDescendants() or {} do
		if part:IsA("BasePart") and not part.Anchored and before[part] ~= part.CFrame.Position then
			local speed = part.AssemblyLinearVelocity
			if speed.Magnitude > 1 then
				return -speed.Y, speed:Dot(right)
			end
		end
	end
	return 0, 0
end
for _, id in { "P90", "MAC10" } do
	local falls, flies = thrown(id)
	if id == "P90" then
		expect(falls > 6 and math.abs(flies) < 3, "P90: a casing falls %.1f and flies %.1f", falls, flies)
	else
		expect(flies > 6, "%s: a casing falls %.1f and flies %.1f", id, falls, flies)
	end
end

-- ── the lever ───────────────────────────────────────────────────────────────

give("LeverAction")
local here = pieces(View:getModel())
if here.Lever then
	local rest, shut = on(here, "Lever"), on(here, "Bolt")
	local strokes, far, back, isDown = 0, 0, 0, false
	local cocked, late = if here.Hammer then on(here, "Hammer") else nil, 0
	local seen: { { number } } = {}
	local had = ammo()
	input.down(w / 2, h / 2)
	-- Held down it goes on by itself, as a pump gun does or does not: the count says how many it were.
	for frame = 1, 90 do
		if frame == 4 then
			input.up()
		end
		run(1 / 30)
		local angle = turned(rest, on(here, "Lever"))
		far = math.max(far, angle)
		local gone = (on(here, "Bolt").Position - shut.Position).Magnitude
		back = math.max(back, gone)
		if cocked then
			table.insert(seen, { gone, turned(cocked, on(here, "Hammer")) })
		end
		if angle > 20 and not isDown then
			isDown = true
			strokes += 1
		elseif angle < 5 then
			isDown = false
		end
	end
	expect(had - ammo() == 1, "one press is %d shots", had - ammo())
	expect(strokes == 1, "the lever is worked %d times for it", strokes)
	expect(far > 45, "it swings %.0f degrees", far)
	expect(back > 0.1, "the bolt runs back %.2f", back)
	-- How far it lies back, against how far it has to by then, or the bolt goes through it.
	for _, row in seen do
		local lies = 1 - row[2] / math.abs(here.Hammer:GetAttribute(GunPieces.Reach))
		late = math.max(late, math.min(row[1] / back * 2.2, 1) - lies)
	end
	expect(late < 0.05, "the hammer lies back before the bolt is over it (%.2f of its way is missing)", late)
	expect(turned(rest, on(here, "Lever")) < 1, "and it is shut again")
	expect((on(here, "Bolt").Position - shut.Position).Magnitude < 0.01, "with the bolt home")

	-- Round by round, and a shot in the middle.
	give("LeverAction", 2)
	here = pieces(View:getModel())
	rest = on(here, "Lever")
	key(Enum.KeyCode.R)
	local seen, counts = false, {}
	for _ = 1, 60 do
		run(1 / 30)
		seen = seen or (here.Shell ~= nil and here.Shell.Transparency == 0)
		counts[ammo()] = true
		if ammo() >= 4 then
			break
		end
	end
	expect(seen, "a round is seen on its way")
	expect(counts[3] and counts[4], "one after the other goes in")
	expect(me:GetAttribute(LA.IsReloading) == true, "and it goes on")
	SHOT("lever_loading")
	pull(0.1)
	run(0.5)
	expect(me:GetAttribute(LA.IsReloading) ~= true, "a shot breaks it off")
	expect(ammo() <= 4 and ammo() >= 3, "with %d in it", ammo())
	run(1)
	expect(here.Shell == nil or here.Shell.Transparency == 1, "no round hangs in the air")
	expect(turned(rest, on(here, "Lever")) < 1, "the lever is shut")
	-- To the end: worked once more, and shut.
	key(Enum.KeyCode.R)
	till(function()
		return ammo() == 8 and me:GetAttribute(LA.IsReloading) ~= true
	end, 8, "it is full")
	run(1)
	expect(turned(rest, on(here, "Lever")) < 1, "and shut after a whole reload")
end

-- ── the crossbow ────────────────────────────────────────────────────────────

give("Crossbow")
here = pieces(View:getModel())
local function bow(pieces: any): string
	local out = {}
	for _, name in { "Arrow", "String", "Limbs", "StringShot", "LimbsShot" } do
		if pieces[name] and pieces[name].Transparency < 0.5 then
			table.insert(out, name)
		end
	end
	return table.concat(out, " ")
end
local DRAWN, LOOSE = "Arrow String Limbs", "StringShot LimbsShot"
expect(bow(here) == DRAWN, "a crossbow that is loaded shows %s", bow(here))
pull(0.1)
run(0.1)
expect(bow(here) == LOOSE, "one that is shot shows %s", bow(here))
SHOT("bow_loose")
local mixed = nil
local from = os.clock()
till(function()
	if me:GetAttribute(LA.IsReloading) ~= true and ammo() == 0 then
		key(Enum.KeyCode.R)
	end
	local now = bow(here)
	local strings = (if string.find(now, "StringShot") then 1 else 0)
		+ (if here.String.Transparency < 0.5 then 1 else 0)
	if strings ~= 1 then
		mixed = now
	end
	return ammo() == 1
end, 6, "it is drawn again")
expect(mixed == nil, "there is one string at any time (%s)", tostring(mixed))
run(0.7)
expect(bow(here) == DRAWN, "drawn again it shows %s", bow(here))
print(string.format("drawn again after %.1f s", os.clock() - from))

-- ── in somebody else's hands ────────────────────────────────────────────────

live.behind(function()
	ben.place(live.ana.root().Position + vector.create(6, 0, -8))
	return true
end)
give("LeverAction", nil, ben)
local other
for _, each in game:GetService("Players"):GetPlayers() do
	other = if each ~= me then each else other
end
local function theirs(): any
	return other.Character and other.Character:FindFirstChild("FL_CarriedHands")
end
till(function()
	return theirs() ~= nil and pieces(theirs()).Lever ~= nil
end, 8, "Ben carries the rifle")
here = pieces(theirs())
local lever = here.Lever
live.behind(function()
	ben.shoot(ben.eye() + vector.create(0, 60, 0))
	return true
end)
local widest, first = 0, nil
for _ = 1, 45 do
	run(1 / 30)
	local weld = lever and lever:FindFirstChild("FL_Worked")
	if weld then
		first = first or weld.C0
		widest = math.max(widest, turned(first, weld.C0))
	end
end
expect(widest > 45, "Ben's lever swings %.0f degrees", widest)
local weld = lever and lever:FindFirstChild("FL_Worked")
expect(weld and turned(first, weld.C0) < 1, "and is shut again")

give("Crossbow", nil, ben)
till(function()
	return theirs() ~= nil and pieces(theirs()).Arrow ~= nil
end, 8, "Ben carries the crossbow")
run(0.3)
expect(bow(pieces(theirs())) == DRAWN, "Ben's crossbow shows %s", bow(pieces(theirs())))
live.behind(function()
	ben.shoot(ben.eye() + vector.create(0, 60, 0))
	return true
end)
run(0.5)
expect(bow(pieces(theirs())) == LOOSE, "Ben's crossbow, shot, shows %s", bow(pieces(theirs())))
live.behind(function()
	ben.nextReload = 0
	ben.reload()
	return true
end)
run(2.5)
expect(bow(pieces(theirs())) == DRAWN, "Ben's crossbow, drawn again, shows %s", bow(pieces(theirs())))

for _, line in live.errors() do
	expect(false, "the server: %s", line)
end
expect(Gun ~= nil, "there is a weapon controller")
