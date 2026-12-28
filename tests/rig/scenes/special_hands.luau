--[[
	special_hands — the Lamplighter and the Fourth of July in a player's own hands (Weapon/Guns/Lantern, Porch, Swing and
	Plays), on the real client with the real server behind it. boot=0.

	The lantern hangs still when nothing happens and swings when somebody turns, walks, jumps and shoots, never into the
	goose neck behind it, and is calm while it is aimed. It burns lower with every flame, blue when the bottle is empty,
	and again after a reload, in which the bottle is turned, let go of, and brought. The firecrackers swing too, one of
	the spare rockets goes with every reload once there are fewer than four, and a rocket goes in from the front. Neither
	of the two stands before what is being shot at. look=<folder> writes down how it stands, for a picture.
]]

local round =
	loadchunk(readfile(CFG.rig .. "/wire/special.luau"), "=tests/rig/wire/special.luau")()(E, CFG, {})
Registry = round.registry
local Attributes = require(moduleAt("shared/Net/Attributes"))
local GunPieces = require(moduleAt("shared/Util/GunPieces"))
local Lantern = require(moduleAt("client/Weapon/Guns/Lantern"))
local Porch = require(moduleAt("client/Weapon/Guns/Porch"))
local LA = Attributes.Loadout
local View, Flames = Registry.find("ViewmodelController"), Registry.find("LampFlames")
local w, h = ui.viewport()
local pieces, watch, live = round.pieces, round.watch, round.live

-- Where a piece is on the gun, in the gun's own frame.
local function on(name: string): CFrame
	return View:getModel():GetPivot():ToObjectSpace(pieces(View:getModel())[name].CFrame)
end
-- The lantern's lean in that frame, in degrees: away from the hand, and to the right.
local function lean(): (number, number)
	local down = on("Lantern").UpVector * -1
	return math.deg(math.atan2(-down.Z, -down.Y)), math.deg(math.atan2(down.X, -down.Y))
end
local function turnTo(yaw: number, pitch: number?)
	live.behind(function()
		return true
	end)
	local root = me.Character.HumanoidRootPart
	root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, math.rad(yaw), 0)
end

--[[ How much of the glass a gun covers, and how near the middle of it that comes: each part's box as it is seen, on a
     grid of a hundredth of the height. The middle of the screen and what is right under it have to be free. ]]
local function covers(): (number, boolean)
	local camera = workspace.CurrentCamera
	local tall = math.tan(math.rad(camera.FieldOfView) / 2)
	local eye = round.eye()
	local cells, full, blocked = {}, 0, false
	for _, part in View:getModel():GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.9 then
			local low, high = Vector2.new(9, 9), Vector2.new(-9, -9)
			local behind = false
			for i = 0, 7 do
				local corner = part.CFrame
					* Vector3.new(
						part.Size.X * ((i % 2) - 0.5),
						part.Size.Y * ((i // 2 % 2) - 0.5),
						part.Size.Z * ((i // 4) - 0.5)
					)
				local at = eye:PointToObjectSpace(corner)
				behind = behind or at.Z > -0.1
				local depth = math.max(-at.Z, 0.1)
				local x, y = at.X / depth / tall, at.Y / depth / tall
				low = Vector2.new(math.min(low.X, x), math.min(low.Y, y))
				high = Vector2.new(math.max(high.X, x), math.max(high.Y, y))
			end
			local wide = w / h
			for column = math.floor(math.max(low.X, -wide) * 50), math.floor(math.min(high.X, wide) * 50) do
				for row = math.floor(math.max(low.Y, -1) * 50), math.floor(math.min(high.Y, 1) * 50) do
					local cell = column * 1000 + row
					if not cells[cell] then
						cells[cell] = true
						full += 1
					end
				end
			end
			-- A box round the cross, 4 % of the height to each side and as much under it.
			blocked = blocked
				or (not behind and low.X < 0.04 and high.X > -0.04 and low.Y < 0.04 and high.Y > -0.04)
		end
	end
	return full / (w / h * 2 * 50 * 2 * 50), blocked
end

-- ── the lantern ─────────────────────────────────────────────────────────────

round.give("Lamplighter")
local here = pieces(View:getModel())
for _, name in { "Body", "Barrel", "Lantern", "Glass", "Flame", "Mag", "Valve", "Trigger" } do
	expect(name == "Barrel" or here[name] ~= nil, "the Lamplighter has its %s", name)
end
Registry.find("WeaponController"):setAiming(true)
run(1.5)
round.level()
Registry.find("WeaponController"):setAiming(false)
run(4)
local ahead, side = lean()
expect(
	math.abs(ahead) < 6 and math.abs(side) < 5,
	"it hangs still: %.1f ahead, %.1f to the side",
	ahead,
	side
)
local share, blocked = covers()
print(string.format("Lamplighter at the hip covers %.0f %% of the glass", share * 100))
expect(not blocked, "at the hip nothing of it stands before the cross")
round.picture("lamp_hip")
SHOT("lamp_hip")

-- As far as it goes while `f` is done: back into the neck, away from it, and to the sides.
local function swings(what: string, seconds: number, f): number
	local back, away, sides = 0, 0, 0
	local pulled = nil
	watch(seconds, function()
		f()
		local a, s = lean()
		back, away, sides = math.min(back, a), math.max(away, a), math.max(sides, math.abs(s))
		pulled = Lantern.reading()
	end)
	print(string.format("%s: %.0f away, %.1f back, %.0f to a side", what, away, -back, sides))
	expect(back > -5.6, "%s: it goes %.1f degrees back into the neck", what, -back)
	expect(away < 36 and sides < 30, "%s: it goes %.0f away and %.0f to a side", what, away, sides)
	return math.max(away, sides)
end
local yaw, frame = 0, 0
local turned = swings("turning", 1.5, function()
	frame += 1
	yaw += if frame < 12 then 9 else 0
	turnTo(yaw)
	if frame == 9 then
		round.picture("lamp_turned")
	end
end)
expect(turned > 6, "a quick turn swings it %.0f degrees", turned)
run(3)
frame = 0
local shot = swings("shooting", 1.2, function()
	frame += 1
	if frame == 1 then
		input.down(w / 2, h / 2)
	elseif frame == 24 then
		input.up()
	end
end)
expect(shot > 1, "shots move it (%.1f degrees)", shot)
run(3)
for pitch = -80, 80, 40 do
	-- (Straight up and straight down: where a weight that hung as it liked would hang through the pole.)
	local camera = workspace.CurrentCamera
	local bound = "SpecialPitch"
	game:GetService("RunService"):BindToRenderStep(bound, Enum.RenderPriority.Camera.Value + 1, function()
		camera.CFrame *= CFrame.Angles(math.rad(pitch), 0, 0)
	end)
	swings("looking " .. pitch, 0.7, function() end)
	game:GetService("RunService"):UnbindFromRenderStep(bound)
end
run(1.5)

-- Aimed it is calm.
Registry.find("WeaponController"):setAiming(true)
run(1.2)
share, blocked = covers()
print(string.format("Lamplighter aimed covers %.0f %% of the glass", share * 100))
round.picture("lamp_aim")
SHOT("lamp_aim")
frame = 0
local calm = swings("turning while aiming", 1.5, function()
	frame += 1
	yaw += if frame < 12 then 9 else 0
	turnTo(yaw)
end)
expect(calm < turned * 0.75, "aimed it swings %.1f degrees and not %.1f", calm, turned)
Registry.find("WeaponController"):setAiming(false)
run(0.6)

-- ── its flame ───────────────────────────────────────────────────────────────

local function ammo(): number
	return me:GetAttribute(LA.PrimaryAmmo) or 0
end
local function own(name: string): any
	return View:getModel():FindFirstChild(name)
end
round.give("Lamplighter", 12)
run(1)
local fullest = Lantern.reading()
expect(own("FL_LanternFire") ~= nil and own("FL_LanternFire").Transparency < 0.6, "a flame burns in it")
local before = own("FL_LanternFire").Size.Y
round.till(function()
	if ammo() > 3 then
		round.pull(0.1)
	end
	return ammo() <= 3
end, 12, "three are left")
run(0.6)
local low, blue = Lantern.reading()
expect(low < fullest * 0.8 and blue < 0.05, "with three left it burns at %.2f, full at %.2f", low, fullest)
round.till(function()
	if ammo() > 0 then
		round.pull(0.1)
	end
	return ammo() == 0
end, 6, "it is empty")
-- (An empty one is reloaded by itself: the bead is seen before that.)
local bluest = 0
watch(0.3, function()
	local _, b = Lantern.reading()
	bluest = math.max(bluest, b)
end)
expect(bluest > 0.6, "empty it is a blue bead (%.2f)", bluest)
round.picture("lamp_empty")
if me:GetAttribute(LA.IsReloading) ~= true then
	key(Enum.KeyCode.R)
end

-- ── the bottle ──────────────────────────────────────────────────────────────

--[[ How far under the lower edge of the glass the far end of the left arm is, in halves of its height. The arm is cut off
     there, and that is never to be seen: less than nothing is on the glass. ]]
local function armEnds(): number
	local arm = View:getModel():FindFirstChild("LeftUpperArm", true)
	local eye = round.eye()
	local tall = math.tan(math.rad(workspace.CurrentCamera.FieldOfView) / 2)
	local least = 9
	for i = 0, 3 do
		local corner = arm.CFrame
			* Vector3.new(arm.Size.X * (i % 2 - 0.5), arm.Size.Y / 2, arm.Size.Z * (i // 2 - 0.5))
		local at = eye:PointToObjectSpace(corner)
		if at.Z < -0.05 and math.abs(at.X / at.Z) < tall * w / h then
			least = math.min(least, at.Y / at.Z / tall - 1)
		end
	end
	return least
end
local function reloading(): boolean
	return me:GetAttribute(LA.IsReloading) == true
end
round.till(reloading, 3, "it is being loaded")
local lowest, spun, valve, dark, brightest = 0, 0, 0, false, 0
local bottle, wheel = pieces(View:getModel()).Mag, on("Valve")
local home = nil
local shots = {
	[6] = "lamp_unscrew",
	[14] = "lamp_drop",
	[32] = "lamp_brings",
	[50] = "lamp_screws",
	[64] = "lamp_gas",
	[70] = "lamp_lit",
}
local under = 9
frame = 0
round.during(reloading, 5, "the reload", function()
	frame += 1
	under = math.min(under, armEnds())
	if shots[frame] then
		round.picture(shots[frame])
		SHOT(shots[frame])
	end
	local at = on("Mag")
	home = home or at
	lowest = math.min(lowest, (at.Position - home.Position).Y)
	axis, spun =
		nil, math.max(spun, math.deg(select(2, (home.Rotation:Inverse() * at.Rotation):ToAxisAngle())))
	valve =
		math.max(valve, math.deg(select(2, (wheel.Rotation:Inverse() * on("Valve").Rotation):ToAxisAngle())))
	local level = Lantern.reading()
	dark = dark or level < 0.1
	brightest = math.max(brightest, own("FL_LanternFire").Size.Y)
end)
print(string.format("bottle: %.2f down, turned %.0f, wheel %.0f", -lowest, spun, valve))
print(string.format("the arm ends %.2f under the glass", under))
expect(under > 0.03, "the end of the arm is on the glass (%.2f)", under)
expect(lowest < -0.3, "the bottle comes off downward (%.2f)", lowest)
expect(spun > 150, "it is unscrewed (%.0f degrees seen at once)", spun)
expect(lowest < -1.2, "and falls out of the picture before the new one comes (%.2f)", lowest)
expect(valve > 100, "the wheel is turned (%.0f)", valve)
expect(dark, "the lantern goes out with the bottle")
expect(brightest > before * 1.12, "and flares up when it lights (%.2f against %.2f)", brightest, before)
run(1)
expect(ammo() == 12, "it holds %d", ammo())
expect((on("Mag").Position - home.Position).Magnitude < 0.01, "the bottle is where it belongs")
expect(bottle.Transparency < 0.1, "and to be seen")
local lit = Lantern.reading()
expect(lit > 0.95, "it burns again (%.2f)", lit)

-- Another weapon in the middle of it, and back.
round.pull(0.1)
run(0.3)
key(Enum.KeyCode.R)
run(1.1)
key(Enum.KeyCode.Three)
run(0.8)
key(Enum.KeyCode.One)
run(1.6)
expect(
	(on("Mag").Position - home.Position).Magnitude < 0.02,
	"after another weapon in the middle of it the bottle is on"
)
expect(pieces(View:getModel()).Mag.Transparency < 0.1, "and to be seen")
expect(select(1, Lantern.reading()) > 0.5, "and the lantern burns")
local fires = 0
for _, part in workspace:GetDescendants() do
	if part.Name == "FL_LanternFire" then
		fires += 1
	end
end
expect(fires <= 1, "one flame is in one lantern, and there are %d", fires)

-- ── the tube ────────────────────────────────────────────────────────────────

round.give("FourthOfJuly")
here = pieces(View:getModel())
for _, name in { "Body", "Mag", "Crackers", "Spare1", "Spare2", "Spare3", "Trigger" } do
	expect(here[name] ~= nil, "the Fourth of July has its %s", name)
end
run(1.5)
share, blocked = covers()
print(string.format("Fourth of July at the hip covers %.0f %% of the glass", share * 100))
expect(not blocked, "at the hip nothing of the tube stands before the cross")
round.picture("july_hip")
SHOT("july_hip")
Registry.find("WeaponController"):setAiming(true)
run(1.2)
round.picture("july_aim")
SHOT("july_aim")
Registry.find("WeaponController"):setAiming(false)
run(0.6)
local far = 0
frame = 0
watch(1.2, function()
	frame += 1
	yaw += if frame < 10 then 9 else 0
	turnTo(yaw)
	far = math.max(far, Porch.reading())
end)
expect(far > 8, "a turn swings the firecrackers %.0f degrees", far)
run(1)

local function rockets(): number
	return me:GetAttribute(LA.SecondaryAmmo) or 0
end
local function reserve(): number
	return me:GetAttribute(LA.SecondaryReserve) or 0
end
local function straps(): number
	local now = pieces(View:getModel())
	local count = 0
	for i = 1, GunPieces.Spares do
		count += if now[GunPieces.Spare .. i].Transparency < 0.5 then 1 else 0
	end
	return count
end
expect(straps() == 3, "with %d left there are %d on its back", reserve(), straps())
live.behind(function()
	return true
end)
local function shoot(name: string?): (number, number)
	round.pull(0.1)
	run(0.12)
	expect(pieces(View:getModel()).Mag.Transparency > 0.9, "the rocket is gone out of the tube")
	round.till(function()
		if not reloading() then
			key(Enum.KeyCode.R)
		end
		return reloading()
	end, 3, "the tube is being loaded")
	local out, under = 0, 9
	local stay = on("Mag")
	frame = 0
	round.during(reloading, 5, "the tube is loaded", function()
		frame += 1
		under = math.min(under, armEnds())
		local part = pieces(View:getModel()).Mag
		if part.Transparency < 0.5 then
			-- How far before its place it is, along the barrel.
			local before = stay.Position.Z - on("Mag").Position.Z
			out = math.max(out, before)
		end
		if name and (frame == 14 or frame == 28 or frame == 36 or frame == 43 or frame == 52) then
			round.picture(name .. frame)
			SHOT(name .. frame)
		end
	end)
	run(0.9)
	return out, under
end
local out
out, under = shoot("july_load")
print(string.format("the arm ends %.2f under the glass", under))
expect(under > 0.03, "the end of the arm is on the glass (%.2f)", under)
expect(out > 0.5, "the rocket is pushed in from the front (%.2f)", out)
-- Shoots until so many are left. The breather between two waves fills everybody up, and when it comes depends on how fast
-- the wave dies on this device: then it is shot down once more.
local function downTo(left: number)
	local shots = 0
	while reserve() > left and shots < 45 do
		shoot(nil)
		shots += 1
	end
end
downTo(4)
expect(straps() == 3, "with %d left there are %d on its back", reserve(), straps())
for want = 3, 0, -1 do
	downTo(want)
	expect(
		reserve() == want and straps() == want,
		"with %d left there are %d on its back",
		reserve(),
		straps()
	)
end
round.picture("july_last")
for _ = 1, 3 do
	round.pull(0.1)
	run(0.3)
	if rockets() + reserve() == 0 then
		break
	end
	downTo(0)
end
expect(rockets() == 0 and reserve() == 0 and Flames ~= nil, "and it is empty")
local filled
watch(1.7, function()
	if workspace:GetAttribute("FL_WavePhase") == "Active" and rockets() + reserve() > 0 then
		filled = true
	end
end)
expect(not filled, "and nothing fills it while the wave goes on")
round.ended()
