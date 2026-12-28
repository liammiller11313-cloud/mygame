--!strict
--[[
	WorkedGuns — what moves on the guns in everybody else's hands, on this player's screen.

	Two kinds of gun are seen to be worked from outside: a rifle with a lever, which swings down and takes
	the bolt back a beat after every shot, and a crossbow, which stands there with its string loose and its
	limbs open until somebody has drawn it again. In the player's own hands the same is done by
	Weapon/GunMotion, much finer.

	Nothing is sent for it. That somebody has fired everybody hears anyway (WeaponFired), and what is in the
	gun is an attribute of theirs, so one who joins late sees a shot crossbow as it is.

	A piece hangs on the gun by a weld of the server's that has no offset to set. For the time it moves, a
	weld of this screen's own holds it, and that has one. Nobody else sees any of it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GunPieces = require(Shared.Util.GunPieces)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local WorkedGuns = {}

local LA = Attributes.Loadout

local HANDS = "FL_CarriedHands" -- CarryVisualService's
local EVERY = 1 / 10
local FAR = 90
--[[ A gun is there before all of its pieces and welds are: Roblox promises nothing about when they come. One that
     was looked over too early was never worked, for as long as it was held. Nobody shoots sooner than this either. ]]
local ARRIVES = 0.4
-- One stroke of a lever, in seconds, as in Weapon/Guns/Levered: down, held there, and home.
local DOWN, HELD, HOME = 0.12, 0.03, 0.13
-- The bolt pushes the hammer back before it, which goes so much faster: or one would be seen in the other.
local AHEAD = 2.2

type Moving = {
	weld: Weld,
	-- Where the piece is on the gun at rest, and what it moves about or along, both from the part it hangs on.
	rest: CFrame,
	axle: CFrame,
	reach: number,
	turns: boolean,
}

type Entry = {
	mount: Instance?,
	-- When it is to be looked over, or 0 once it has been.
	due: number,
	lever: Moving?,
	bolt: Moving?,
	hammer: Moving?,
	-- A crossbow's pieces by their names, and how it was shown last.
	bow: { [string]: BasePart }?,
	loose: boolean?,
	-- When the lever is to be worked, or 0.
	at: number,
}

local entries: { [Player]: Entry } = {}
local nextAt = 0

local function pieceOf(mount: Instance): { [string]: BasePart }
	local found: { [string]: BasePart } = {}
	for _, part in mount:GetDescendants() do
		local name = if part:IsA("BasePart") then part:GetAttribute(GunPieces.Attribute) else nil
		if typeof(name) == "string" then
			found[name] = part :: BasePart
		end
	end
	return found
end

--[[ Takes a piece off the server's welds and onto one that can be told where it is. Nil when it hangs on
     nothing, which is the part everything else hangs on. ]]
local function take(mount: Model, part: BasePart, turns: boolean): Moving?
	local root = mount.PrimaryPart
	local axle = part:FindFirstChild(GunPieces.Axle)
	if not root or part == root or not axle or not axle:IsA("Attachment") then
		return nil
	end
	-- Two of them hold it: one lies in the piece itself, from when the model was built, and one in the root, from
	-- when it was put in the hand. One that is left holds it as well as two.
	for _, joint in mount:GetDescendants() do
		if joint:IsA("WeldConstraint") and joint.Part0 == root and joint.Part1 == part then
			joint.Enabled = false
		end
	end
	local rest = root.CFrame:ToObjectSpace(part.CFrame)
	local weld = Instance.new("Weld")
	weld.Name = "FL_Worked"
	weld.C0 = rest
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
	local reach = tonumber(part:GetAttribute(GunPieces.Reach)) or 0
	return {
		weld = weld,
		rest = rest,
		axle = rest * axle.CFrame,
		reach = if turns then reach else reach * mount:GetScale(),
		turns = turns,
	}
end

local function put(moving: Moving?, share: number)
	if not moving then
		return
	end
	local far = moving.reach * share
	local by = moving.axle
		* (if moving.turns then CFrame.Angles(math.rad(far), 0, 0) else CFrame.new(far, 0, 0))
		* moving.axle:Inverse()
	moving.weld.C0 = by * moving.rest
end

-- How far down the lever is, from nothing to all the way.
local function down(seconds: number): number
	if seconds < DOWN then
		local a = math.max(seconds, 0) / DOWN
		return a * a * (3 - 2 * a)
	end
	local gone = math.clamp((seconds - DOWN - HELD) / HOME, 0, 1)
	return 1 - gone * gone
end

-- The gun in somebody's hands, looked over once for each one they take up. Nil for empty hands.
local function entryOf(other: Player): Entry?
	local character = other.Character
	local mount = character and character:FindFirstChild(HANDS)
	local entry = entries[other]
	if not mount or not mount:IsA("Model") then
		entries[other] = nil
		return nil
	end
	if not entry or entry.mount ~= mount then
		entry = {
			mount = mount,
			due = os.clock() + ARRIVES,
			lever = nil,
			bolt = nil,
			hammer = nil,
			bow = nil,
			loose = nil,
			at = 0,
		} :: Entry
		entries[other] = entry
	end
	if entry.due > 0 and os.clock() >= entry.due then
		entry.due = 0
		local pieces = pieceOf(mount)
		if pieces[GunPieces.Lever] then
			entry.lever = take(mount, pieces[GunPieces.Lever], true)
			entry.bolt = if pieces[GunPieces.Bolt] then take(mount, pieces[GunPieces.Bolt], false) else nil
			entry.hammer = if pieces[GunPieces.Hammer]
				then take(mount, pieces[GunPieces.Hammer], true)
				else nil
		elseif pieces[GunPieces.Arrow] then
			entry.bow = pieces
		end
	end
	return entry
end

local function show(pieces: { [string]: BasePart }, name: string, seen: boolean)
	local part = pieces[name]
	if part then
		part.Transparency = if seen then 0 else 1
	end
end

--[[ Drawn or shot. What a crossbow has only once stays as it is. ]]
local function draw(pieces: { [string]: BasePart }, loose: boolean)
	show(pieces, GunPieces.Arrow, not loose)
	for name, shot in { [GunPieces.String] = GunPieces.StringShot, [GunPieces.Limbs] = GunPieces.LimbsShot } do
		if pieces[name] and pieces[shot] then
			show(pieces, name, not loose)
			show(pieces, shot, loose)
		end
	end
end

-- Somebody else has fired. Their lever is worked at the moment their own screen has it.
function WorkedGuns.fired(shooter: any, weaponId: any)
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") or shooter == Players.LocalPlayer then
		return
	end
	local definition = if typeof(weaponId) == "string" then WeaponConfig.get(weaponId) else nil
	if not definition or definition.fireMode ~= "Pump" then
		return
	end
	local entry = entryOf(shooter)
	if entry then
		entry.at = os.clock() + 60 / math.max(definition.rpm, 1) * WeaponConfig.PumpPoint
	end
end

-- Once a frame, from Effects/ImpactController.
function WorkedGuns.step(now: number)
	if now >= nextAt then
		nextAt = now + EVERY
		local camera = Workspace.CurrentCamera
		for _, other in Players:GetPlayers() do
			if other == Players.LocalPlayer then
				continue
			end
			local entry = entryOf(other)
			local bow = entry and entry.bow
			local ammo = other:GetAttribute(LA.PrimaryAmmo)
			if not entry or not bow or typeof(ammo) ~= "number" then
				continue
			end
			local arrow = bow[GunPieces.Arrow]
			local loose = ammo <= 0
			if
				entry.loose ~= loose
				and (not camera or (arrow.Position - camera.CFrame.Position).Magnitude < FAR)
			then
				entry.loose = loose
				draw(bow, loose)
			end
		end
	end
	for _, entry in entries do
		if entry.at > 0 and now >= entry.at then
			local gone = now - entry.at
			local share = down(gone)
			if gone >= DOWN + HELD + HOME then
				entry.at, share = 0, 0
			end
			put(entry.lever, share)
			put(entry.bolt, share)
			put(entry.hammer, math.min(share * AHEAD, 1))
		end
	end
end

function WorkedGuns.leave(other: Player)
	entries[other] = nil
end

function WorkedGuns.clear()
	table.clear(entries)
end

return WorkedGuns
