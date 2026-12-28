--!strict
--[[
	SpecialCarriers — the lantern and the firecrackers in everybody else's hands, and in one's own from outside.

	A teammate's lantern swings on its ring, burns as low as their bottle is empty, and lights what is near, like
	one's own (Weapon/Guns/Lantern) and with much less: the swing is the same weight on the same rod
	(Weapon/Guns/Swing), the flame the same drop (LampFire). What is in the bottle and whether they are at it
	are attributes of theirs that everybody has anyway, so nothing is sent for it.

	Further off than NEAR nothing is worked out: it hangs, and burns as it was modeled. Only the nearest few
	have a light. Effects/LampFlames steps this, and it stands still for nobody who carries neither.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Device = require(Shared.Util.Device)
local GunPieces = require(Shared.Util.GunPieces)
local Registry = require(Shared.Util.Registry)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local Client = script.Parent.Parent
local GunMotion = require(Client.Weapon.GunMotion)
local LampFire = require(script.Parent.LampFire)
local Swing = require(Client.Weapon.Guns.Swing)
local UiMotion = require(Client.UI.UiMotion)

local SpecialCarriers = {}

local LA = Attributes.Loadout

local HANDS = "FL_CarriedHands" -- CarryVisualService's
-- How far off it is worked out, how often it is looked who carries what, and how long a gun takes to be whole.
local NEAR = 70
local EVERY = 1 / 6
local ARRIVES = 0.4
-- Its light: a little less than one's own, because there may be three of them.
local RANGE, BRIGHT = 12, 0.8
local FOLLOWS = 9

type Hung = { weld: Weld, rest: CFrame, part: BasePart }
type Entry = {
	mount: Model,
	due: number,
	-- What hangs, and what is on it.
	hangs: { Hung },
	swing: Swing.Swing?,
	-- The gun's own frame, from the part everything hangs on.
	frame: CFrame,
	-- Of a lantern: its flame, where the foot of it is in that frame, and the mesh it is made of.
	fire: LampFire.Fire?,
	foot: Vector3,
	mesh: BasePart?,
	light: PointLight?,
	level: number,
	blue: number,
	dip: number,
	ammo: number,
	loading: number,
	full: number,
	long: number,
	away: number,
}

local entries: { [Player]: Entry } = {}
local nextAt = 0
local order: { Entry } = {}

local function drop(entry: Entry)
	if entry.fire then
		LampFire.destroy(entry.fire)
	end
	if entry.mesh and entry.mesh.Parent then
		entry.mesh.Transparency = 0
	end
end

--[[ Takes a part off the server's welds and onto one of this screen's own, that can be told where it is
     (as Effects/WorkedGuns does it). Nil for the part everything else hangs on. ]]
local function take(mount: Model, root: BasePart, part: BasePart): Hung?
	if part == root then
		return nil
	end
	for _, joint in mount:GetDescendants() do
		if joint:IsA("WeldConstraint") and joint.Part0 == root and joint.Part1 == part then
			joint.Enabled = false
		end
	end
	local rest = root.CFrame:ToObjectSpace(part.CFrame)
	local weld = Instance.new("Weld")
	weld.Name = "FL_Swung"
	weld.C0 = rest
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	return { weld = weld, rest = rest, part = part }
end

local function look(entry: Entry, folder: Instance)
	local mount = entry.mount
	local root = mount.PrimaryPart
	local main: BasePart? = nil
	local riders: { BasePart } = {}
	local flame: BasePart? = nil
	for _, part in mount:GetDescendants() do
		if part:IsA("BasePart") then
			local name = part:GetAttribute(GunPieces.Attribute)
			if name == GunPieces.Lantern or name == GunPieces.Crackers then
				main = part
			elseif
				name == GunPieces.Glass
				or name == GunPieces.Flame
				or part:GetAttribute(GunPieces.On) == GunPieces.Lantern
			then
				table.insert(riders, part)
				flame = if name == GunPieces.Flame then part else flame
			end
		end
	end
	local axle = main and main:FindFirstChild(GunPieces.Axle)
	if not root or not main or not axle or not axle:IsA("Attachment") then
		return
	end
	local lantern = main:GetAttribute(GunPieces.Attribute) == GunPieces.Lantern
	-- (A mesh lies in its gun without a turn of its own, so its own frame is the gun's.)
	entry.frame = root.CFrame:ToObjectSpace(main.CFrame).Rotation
	local hung = take(mount, root, main)
	if hung then
		table.insert(entry.hangs, hung)
	end
	for _, part in riders do
		local more = take(mount, root, part)
		if more then
			table.insert(entry.hangs, more)
		end
	end
	local back = entry.frame:Inverse()
	local ring = back * (root.CFrame:PointToObjectSpace(axle.WorldPosition))
	local middle = back * root.CFrame:PointToObjectSpace(main.Position)
	entry.swing =
		Swing.new(ring, (ring - middle).Magnitude, if lantern then Swing.LANTERN else Swing.CRACKERS)
	if lantern then
		local size = if flame then flame.Size else main.Size * Vector3.new(0.3, 0.36, 0.3)
		local at = if flame then back * root.CFrame:PointToObjectSpace(flame.Position) else middle
		entry.foot = at - Vector3.new(0, size.Y / 2, 0)
		local fire = LampFire.new(folder, "FL_CarriedFire", flame, size)
		local light = Instance.new("PointLight")
		light.Range = RANGE
		light.Shadows = false
		light.Enabled = false
		light.Parent = fire.inner
		entry.fire, entry.light, entry.mesh = fire, light, flame
	end
end

local function sweep(folder: Instance, now: number)
	local camera = Workspace.CurrentCamera
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local mount = character and character:FindFirstChild(HANDS)
		local entry = entries[other]
		if entry and entry.mount ~= mount then
			drop(entry)
			entries[other] = nil
			entry = nil :: any
		end
		if not mount or not mount:IsA("Model") then
			continue
		end
		if not entry then
			local definition = WeaponConfig.get(tostring(other:GetAttribute(LA.PrimaryId)))
			entry = {
				mount = mount,
				due = now + ARRIVES,
				hangs = {},
				swing = nil,
				frame = CFrame.identity,
				fire = nil,
				foot = Vector3.zero,
				mesh = nil,
				light = nil,
				level = 1,
				blue = 0,
				dip = 0,
				ammo = -1,
				loading = -1,
				full = if definition then definition.magSize else 12,
				long = if definition then math.max(definition.reloadTime, 0.1) else 2.6,
				away = 0,
			}
			entries[other] = entry
		elseif entry.due > 0 and now >= entry.due then
			entry.due = 0
			look(entry, folder)
		end
		local root = mount.PrimaryPart
		entry.away = if camera and root then (root.Position - camera.CFrame.Position).Magnitude else 0
	end
	for other, entry in entries do
		if not other.Parent then
			drop(entry)
			entries[other] = nil
		end
	end
	-- The nearest ones have a light.
	table.clear(order)
	for _, entry in entries do
		if entry.fire then
			table.insert(order, entry)
		end
	end
	table.sort(order, function(a, b)
		return a.away < b.away
	end)
	local most = Device.pick({ Mobile = 1, Tablet = 2 }, 4)
	for i, entry in order do
		if entry.light then
			entry.light.Enabled = i <= most and entry.away < NEAR
		end
	end
end

-- Whether this player sees their own hands from inside, where Weapon/Guns/Lantern has the lantern.
local function inside(): boolean
	local view: any = Registry.find("ViewmodelController")
	return view ~= nil and view:getMuzzle() ~= nil
end

--[[ Once a frame, from Effects/LampFlames. ]]
function SpecialCarriers.step(folder: Instance, now: number, dt: number)
	if now >= nextAt then
		nextAt = now + EVERY
		sweep(folder, now)
	end
	local me = Players.LocalPlayer
	for other, entry in entries do
		local swing = entry.swing
		local root = entry.mount.PrimaryPart
		if not swing or not root or not entry.mount.Parent then
			if entry.fire then
				LampFire.hide(entry.fire)
			end
			continue
		end
		local fire = entry.fire
		if entry.away > NEAR or (other == me and inside()) then
			if fire then
				LampFire.hide(fire)
				if entry.light then
					entry.light.Enabled = false
				end
				if entry.mesh then
					entry.mesh.Transparency = if other == me then 1 else 0
				end
			end
			Swing.rest(swing)
			continue
		end
		local frame = root.CFrame * entry.frame
		local by = Swing.step(swing, frame, dt, 0, UiMotion.isReduced())
		local inRoot = entry.frame * by * entry.frame:Inverse()
		for _, hung in entry.hangs do
			hung.weld.C0 = inRoot * hung.rest
		end
		if not fire then
			continue
		end

		local ammo = tonumber(other:GetAttribute(LA.PrimaryAmmo)) or entry.full
		local loading = other:GetAttribute(LA.IsReloading) == true
		entry.loading = if not loading then -1 elseif entry.loading < 0 then 0 else entry.loading + dt
		if ammo < entry.ammo and not loading then
			entry.dip = 1
		end
		entry.ammo = ammo
		local level, blue = LampFire.levelOf(ammo, entry.full)
		local share = entry.loading / entry.long
		if share >= LampFire.LIT then
			level, blue = 1.3, 0
			entry.level = math.max(entry.level, 0.9)
		elseif share >= LampFire.OUT then
			level, blue = 0, 0
		end
		local follows = math.min(dt * FOLLOWS, 1)
		entry.level += (level - entry.level) * follows
		entry.blue += (blue - entry.blue) * follows
		entry.dip *= math.exp(-7 * dt)
		local burns = entry.level * (1 - 0.4 * entry.dip)
		if entry.mesh then
			entry.mesh.Transparency = 1
		end
		LampFire.put(fire, CFrame.new(frame * (by * entry.foot)), burns, entry.blue, now)
		local light = entry.light
		if light and light.Enabled then
			light.Color = LampFire.color(entry.blue)
			light.Brightness = BRIGHT * LampFire.bright(fire, burns, entry.blue, now)
		end
	end
end

--[[ Where something `userId` sends leaves their gun, in the world: out of the lantern that swings, or the mouth of
     the tube. Nil for somebody whose gun is not to be seen. ]]
function SpecialCarriers.mouthOf(userId: number?): Vector3?
	local other = if userId then Players:GetPlayerByUserId(userId) else nil
	if not other then
		return nil
	end
	if other == Players.LocalPlayer then
		local view: any = Registry.find("ViewmodelController")
		local muzzle = if view then view:getMuzzle() else nil
		local model = if muzzle then view:getModel() else nil
		if muzzle and model then
			return GunMotion.mouth(model) or muzzle.WorldPosition
		end
	end
	local entry = entries[other]
	local root = entry and entry.mount.PrimaryPart
	if entry and root and entry.fire and entry.swing then
		return root.CFrame * entry.frame * (entry.swing.by * entry.foot)
	end
	local character = other.Character
	local mount = character and character:FindFirstChild(HANDS)
	local mouth = mount and mount:FindFirstChild("Muzzle", true)
	return if mouth and mouth:IsA("Attachment") then mouth.WorldPosition else nil
end

-- For a test: what hangs in somebody's hands, and how far it swings, in degrees, and how much it burns.
function SpecialCarriers.reading(other: Player): (boolean, number, number, number)
	local entry = entries[other]
	if not entry or not entry.swing then
		return false, 0, 0, 0
	end
	return true, Swing.off(entry.swing), entry.level, entry.blue
end

function SpecialCarriers.clear()
	for _, entry in entries do
		drop(entry)
	end
	table.clear(entries)
end

return SpecialCarriers
