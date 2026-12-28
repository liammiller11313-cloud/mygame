--[[
	last_hands_friend — a lever-action rifle and a crossbow in a friend's hands (Effects/WorkedGuns) when things do not
	come in order: the gun is there before its pieces and its welds are, as Roblox sends it on a slow line, they put it
	away in the middle of a stroke, die or leave in it, and wrap a medkit with a crossbow that has been shot.
	boot=0.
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
local ben = live.behind(function()
	return server.join("Ben")
end)
live.behind(function()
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

local other: any
for _, each in game:GetService("Players"):GetPlayers() do
	other = if each ~= me then each else other
end
local function theirs(): any
	return other.Character and other.Character:FindFirstChild("FL_CarriedHands")
end
local function pieces(model: any): { [string]: any }
	local out = {}
	for _, part in model and model:GetDescendants() or {} do
		local name = part:GetAttribute(GunPieces.Attribute)
		if name then
			out[name] = part
		end
	end
	return out
end
local function give(id: string, piece: string)
	live.behind(function()
		server.service("InventoryService"):giveWeapon(ben.player, id)
		ben.switch("Primary")
		return true
	end)
	till(function()
		return pieces(theirs())[piece] ~= nil
	end, 8, "Ben has the " .. id)
end
local function shoot()
	live.behind(function()
		ben.place(live.ana.root().Position + vector.create(6, 0, -8))
		ben.shoot(ben.eye() + vector.create(0, 60, 0))
		return true
	end)
end
-- How far the lever goes in the next `seconds`, and where it is after them, in degrees.
local function swing(seconds: number): (number, number)
	local most, last, from = 0, 0, nil
	for _ = 1, seconds * 30 do
		run(1 / 30)
		local lever = pieces(theirs()).Lever
		local weld = lever and lever:FindFirstChild("FL_Worked")
		if weld then
			from = from or weld.C0
			local _, angle = (from:Inverse() * weld.C0):ToAxisAngle()
			last = math.deg(angle)
			most = math.max(most, last)
		end
	end
	return most, last
end
-- How many of the server's welds hold a piece that is worked: in Roblox one of them is enough for it to stand still.
local function held(): number
	local here, count = pieces(theirs()), 0
	expect(here.Lever:FindFirstChild("FL_Worked") ~= nil, "the lever hangs on a weld of its own")
	for _, joint in theirs():GetDescendants() do
		if
			joint:IsA("WeldConstraint")
			and joint.Enabled
			and (joint.Part1 == here.Lever or joint.Part1 == here.Bolt)
		then
			count += 1
		end
	end
	return count
end
local function bow(): string
	local here, out = pieces(theirs()), {}
	for _, name in { "Arrow", "String", "Limbs", "StringShot", "LimbsShot" } do
		if here[name] and here[name].Transparency < 0.5 then
			table.insert(out, name)
		end
	end
	return table.concat(out, " ")
end
--[[ The gun in their hands comes again, and what `late` names of it comes `seconds` after the rest. ]]
local function again(seconds: number, late: (Instance) -> boolean)
	local old = theirs()
	local new = old:Clone()
	local kept: { { any } } = {}
	-- (As the server has it: nothing of this screen's own on it.)
	for _, item in new:GetDescendants() do
		if item.Name == "FL_Worked" then
			item:Destroy()
		elseif item:IsA("WeldConstraint") then
			item.Enabled = true
		end
	end
	for _, item in new:GetDescendants() do
		if late(item) then
			table.insert(kept, { item, item.Parent })
		end
	end
	expect(#kept > 0, "something comes late (%d)", #kept)
	for _, pair in kept do
		pair[1].Parent = nil
	end
	old:Destroy()
	new.Parent = other.Character
	run(seconds)
	for _, pair in kept do
		pair[1].Parent = pair[2]
	end
	run(0.6)
end
-- And the real one again: the server never heard of any of that.
local function real()
	theirs():Destroy()
	for _, slot in { "Secondary", "Primary" } do
		live.behind(function()
			ben.switch(slot)
			return true
		end)
		run(1)
	end
	expect(theirs() ~= nil, "Ben has it in their hands again")
end

give("LeverAction", "Lever")
run(1)
shoot()
local most, last = swing(1.2)
expect(most > 45 and last < 1, "the lever swings %.0f degrees and rests at %.0f", most, last)
expect(held() == 0, "%d welds still hold the lever and the bolt", held())
again(0.2, function(item)
	return item:IsA("BasePart") and item:GetAttribute(GunPieces.Attribute) ~= nil
end)
shoot()
most, last = swing(1.2)
expect(
	most > 45 and last < 1,
	"its pieces came late: the lever swings %.0f degrees and rests at %.0f",
	most,
	last
)
real()
-- A weld that comes when the piece has long been taken off it holds it all the same: the lever stood still.
again(0.2, function(item)
	return item:IsA("WeldConstraint")
end)
expect(held() == 0, "its welds came late: %d still hold what moves", held())

real()

-- Put away in the middle of a stroke, and had again.
shoot()
run(0.35)
live.behind(function()
	ben.switch("Secondary")
	return true
end)
run(1)
live.behind(function()
	ben.switch("Primary")
	return true
end)
run(1.5)
shoot()
most, last = swing(1.2)
expect(most > 45 and last < 1, "had again, the lever swings %.0f degrees and rests at %.0f", most, last)

give("Crossbow", "Arrow")
run(1)
expect(bow() == "Arrow String Limbs", "a crossbow that is loaded shows %s", bow())
again(0.2, function(item)
	return item:IsA("BasePart") and item:GetAttribute(GunPieces.Attribute) ~= nil
end)
shoot()
run(0.6)
expect(bow() == "StringShot LimbsShot", "its pieces came late: a shot one shows %s", bow())

real()

-- A medkit wrapped with it in the hands: nothing of the gun is seen, and then it is the shot one again.
other:SetAttribute(Attributes.Player.HealSeconds, 2)
other:SetAttribute(Attributes.Player.Healing, "Self")
run(1)
expect(bow() == "", "in the middle of wrapping, the crossbow shows %s", bow())
other:SetAttribute(Attributes.Player.Healing, "")
run(0.5)
expect(bow() == "StringShot LimbsShot", "and after it %s", bow())

-- Watched by somebody who is dead.
give("LeverAction", "Lever")
live.behind(function()
	server.service("SurvivorService"):kill(live.ana.player, {})
	return true
end)
run(8)
live.behind(function()
	ben.shoot(ben.eye() + vector.create(0, 60, 0))
	return true
end)
most, last = swing(1.2)
expect(most > 45 and last < 1, "watched, the lever swings %.0f degrees and rests at %.0f", most, last)
live.behind(function()
	server.service("SurvivorService"):spawnSurvivor(live.ana.player)
	return true
end)
run(1)

-- Shot and gone, on their way through a stroke.
shoot()
run(0.3)
live.behind(function()
	server.service("SurvivorService"):kill(ben.player, {})
	return true
end)
run(1.5)
expect(theirs() == nil, "the dead carry nothing")
live.behind(function()
	server.service("SurvivorService"):spawnSurvivor(ben.player)
	return true
end)
run(1)
give("LeverAction", "Lever")
run(1)
shoot()
run(0.3)
live.behind(function()
	server.G.leave(ben)
	return true
end)
run(2)

for _, line in live.errors() do
	expect(false, "the server: %s", line)
end
