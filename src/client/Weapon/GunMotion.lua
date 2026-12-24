--!strict
--[[
	GunMotion — the pieces of a gun that move by themselves, in the player's own hands.

	A gun modeled in pieces says of each what it is, where it moves and how far
	(Shared/Util/GunPieces). This looks the gun in hand over once and then moves them. What moves
	how is the kind of gun's own business, a file each in Guns/:

	  BreakOpen   its barrels tip open: the Sawn-Off
	  Magazine    a slide or a bolt that runs, and a magazine: pistols, submachine guns, rifles
	  Lights      the glowing vials that say what is left
	  Charm       what hangs from it

	Everything in first person is anchored and goes along with the model's pivot. So this runs
	once that has been set, each frame, and only puts the few pieces that have moved where they
	are now. It keeps no clock of a reload: how far one has got and what is left in the gun are
	WeaponController's to say, and a perk, a reload that is broken off and a slow frame are all
	the same to it.

	A gun without such pieces costs one comparison a frame.
]]

local Guns = script.Parent.Guns
local BreakOpen = require(Guns.BreakOpen)
local Charm = require(Guns.Charm)
local Lights = require(Guns.Lights)
local Magazine = require(Guns.Magazine)
local Rig = require(Guns.Rig)

local GunMotion = {}

local rig: Rig.Rig? = nil
local kind: "BreakOpen" | "Magazine" | nil = nil
local full = 1

function GunMotion.clear()
	BreakOpen.stop()
	Magazine.stop()
	Lights.clear()
	Charm.clear()
	rig = nil
	kind = nil
end

--[[ Looks a finished viewmodel over, its arms included. Its pivot is the gun's own frame by now,
     barrel -Z and top +Y. `magazine` is what a full one holds, `one` whether it is held in one
     hand: then its left arm was built where palmOf says. ]]
function GunMotion.fit(built: Model, magazine: number, one: boolean)
	GunMotion.clear()
	full = math.max(magazine, 1)
	Lights.fit(built)
	local found = Rig.build(built)
	if not found then
		return
	end
	rig = found
	Charm.fit(found)
	if BreakOpen.fits(found) then
		kind = "BreakOpen"
		BreakOpen.start(found, full)
	elseif Magazine.fits(found) then
		kind = "Magazine"
		Magazine.start(found, full, one)
	end
end

--[[ Where the left hand of a gun that is held in one goes for its magazine, in the frame of the
     pivot. Nil for a gun that needs none. ]]
function GunMotion.palmOf(built: Model): Vector3?
	return Magazine.palmOf(built)
end

function GunMotion.isOn(): boolean
	return rig ~= nil or Lights.any()
end

--[[ Whether the reload is played by the gun's own pieces: nothing else drops a magazine then,
     shows a round in the hand or tips brass out. ]]
function GunMotion.reloads(): boolean
	return kind ~= nil
end

-- How the gun in hand is held for its reload, `held` of the way there: its turn and its place.
function GunMotion.lean(held: number): (CFrame, Vector3)
	return (if kind == "BreakOpen" then BreakOpen.lean else Magazine.lean)(held)
end

-- The mouth of the open chambers, in the world: its front is the way the barrels point.
function GunMotion.breech(built: Model): CFrame
	return if rig then BreakOpen.breech(rig) else built:GetPivot()
end

--[[ One frame. `ammo` is what is in the gun, `progress` how far its reload has got, or -1.
     Says what happened in it that somebody should hear and feel (WeaponController.onGunMoved),
     and when hulls fall out, how far to the side of the middle each of them lay. ]]
function GunMotion.step(built: Model, dt: number, ammo: number, progress: number): ({ string }?, { number }?)
	Lights.step(dt, ammo, full, progress)
	local now = rig
	if not now then
		return nil, nil
	end
	local pivot = built:GetPivot()
	local events: { string }?, fallen: { number }? = nil, nil
	if kind == "BreakOpen" then
		events, fallen = BreakOpen.step(now, pivot, dt, ammo, progress)
	elseif kind == "Magazine" then
		events = Magazine.step(now, pivot, dt, ammo, progress)
	end
	Charm.step(now, pivot, dt)
	return events, fallen
end

return GunMotion
