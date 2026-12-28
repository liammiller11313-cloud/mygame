--!strict
--[[
	GunMotion — the pieces of a gun that move by themselves, in the player's own hands.

	A gun modeled in pieces says of each what it is, where it moves and how far
	(Shared/Util/GunPieces). This looks the gun in hand over once and then moves them. What moves
	how is the kind of gun's own business, a file each in Guns/:

	  BreakOpen   its barrels tip open: the Sawn-Off
	  Magazine    a slide or a bolt that runs, and a magazine: pistols, submachine guns, rifles
	  Shells      one shell after the other: the pump guns, and one that needs no pumping
	  Levered     round by round as well, and a lever that is worked after every shot
	  Pair        two pistols, one in each hand
	  Staged      all that are loaded like no other, each as it is written down in Plays
	  TubeLoad    a launcher that is its owner's own model, made ready for that: what it is loaded with
	  Held        how large one with a stock is drawn, and how near
	  Lights      the glowing vials that say what is left
	  Charm       what hangs from it
	  Fitted      what was put on it at the workbench
	  Lantern     the Lamplighter's lantern: it swings, and burns as low as its bottle is empty
	  Porch       the Fourth of July's firecrackers, its smoke, and the spare rockets on its back

	Everything in first person is anchored and goes along with the model's pivot. So this runs
	once that has been set, each frame, and only puts the few pieces that have moved where they
	are now. It keeps no clock of a reload: how far one has got and what is left in the gun are
	WeaponController's to say, and a perk, a reload that is broken off and a slow frame are all
	the same to it.

	A gun without such pieces costs one comparison a frame.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunParts = require(Shared.Util.GunParts)
local GunPieces = require(Shared.Util.GunPieces)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local Guns = script.Parent.Guns
local BreakOpen = require(Guns.BreakOpen)
local Charm = require(Guns.Charm)
local Fitted = require(Guns.Fitted)
local Held = require(Guns.Held)
local Lantern = require(Guns.Lantern)
local Levered = require(Guns.Levered)
local Lights = require(Guns.Lights)
local TubeLoad = require(Guns.TubeLoad)
local Magazine = require(Guns.Magazine)
local Pair = require(Guns.Pair)
local Porch = require(Guns.Porch)
local Staged = require(Guns.Staged)
local Rig = require(Guns.Rig)
local Shells = require(Guns.Shells)

local GunMotion = {}

local rig: Rig.Rig? = nil
local kind: "BreakOpen" | "Levered" | "Magazine" | "Pair" | "Staged" | "Shells" | nil = nil
local full = 1
-- How far it is brought to the eye: what swings on it is calmer then.
local aimedNow = 0

function GunMotion.clear()
	BreakOpen.stop()
	Levered.stop()
	Magazine.stop()
	Pair.stop()
	Staged.stop()
	Shells.stop()
	Lights.clear()
	Charm.clear()
	Lantern.clear()
	Porch.clear()
	aimedNow = 0
	rig = nil
	kind = nil
end

-- ── what was put on it at the workbench ─────────────────────────────────────

-- What a gun with this build looks like, as one word: the same word is the same gun.
function GunMotion.lookOf(weaponId: string, text: string?): string
	return GunParts.key(weaponId, text)
end

--[[ Puts on a fresh copy what its build says, before anything else is done with it. Without a build it
     is let be. ]]
function GunMotion.dress(built: Model, weaponId: string, text: string?, tag: string?)
	Fitted.put(built, weaponId, text, tag)
end

-- How a gun is held that is aimed through a sight from there. Any other is held as `pose` says.
function GunMotion.toTheGlass(built: Model, weaponId: string, pose: Held.Pose, definition: any): Held.Pose
	local plain = WeaponConfig.get(weaponId)
	if
		not plain
		or not definition
		or not definition.optic
		or definition.scope
		or built:GetAttribute(GunPieces.Made) ~= true
	then
		return pose
	end
	return Held.toTheGlass(pose, plain.aimFov)
end

-- Another name on the same gun. False when it has to be made anew for that.
function GunMotion.rename(built: Model, tag: string): boolean
	return Fitted.rename(built, tag)
end

--[[ Its dot and its laser, each frame, once the gun is where it is: see Fitted. ]]
function GunMotion.glow(built: Model, definition: any, aimed: number, marked: boolean, busy: boolean)
	aimedNow = aimed
	Fitted.step(built, definition, aimed, marked, busy)
end

--[[ Sizes a gun of this game's own that goes to a shoulder, before anything is measured on it,
     and answers how it is held. Nil for every other one: those are as long as their class. ]]
function GunMotion.held(built: Model, pose: Held.Pose): Held.Pose?
	return Held.fit(built, pose)
end

--[[ Looks a finished viewmodel over, its arms included. Its pivot is the gun's own frame by now,
     barrel -Z and top +Y. `magazine` is what a full one holds, `one` whether it is held in one
     hand: then its left arm was built where palmOf says. `launcher` is which one it is, of those. ]]
function GunMotion.fit(built: Model, magazine: number, one: boolean, launcher: string?)
	GunMotion.clear()
	if launcher then
		TubeLoad.ready(built, launcher)
	end
	full = math.max(magazine, 1)
	Lights.fit(built)
	if Pair.fit(built) then
		kind = "Pair"
		local right = Pair.right()
		if right then
			Charm.fit(right)
		end
		return
	end
	local found = Rig.build(built)
	if not found then
		return
	end
	rig = found
	Charm.fit(found)
	Lantern.fit(found, full)
	Porch.fit(found)
	if Staged.fits(found) then
		kind = "Staged"
		Staged.start(found, full, one)
	elseif BreakOpen.fits(found) then
		kind = "BreakOpen"
		BreakOpen.start(found, full)
	elseif Levered.fits(found) then
		kind = "Levered"
		Levered.start(found)
	elseif Shells.fits(found) then
		kind = "Shells"
		Shells.start(found)
	elseif Magazine.fits(found) then
		kind = "Magazine"
		Magazine.start(found, full, one)
	end
end

--[[ Where the left hand of a gun that is held in one goes for its magazine, or for whatever else it
     brings, in the frame of the pivot. Nil for a gun that needs none. ]]
function GunMotion.palmOf(built: Model): Vector3?
	return Magazine.palmOf(built) or Staged.palmOf(built)
end

function GunMotion.isOn(): boolean
	return kind ~= nil or rig ~= nil or Lights.any()
end

--[[ Whether the reload is played by the gun's own pieces: nothing else drops a magazine then,
     shows a round in the hand or tips brass out. ]]
function GunMotion.reloads(): boolean
	return kind ~= nil
end

-- How the gun in hand is held for its reload, `held` of the way there: its turn and its place.
function GunMotion.lean(held: number): (CFrame, Vector3)
	if kind == "BreakOpen" then
		return BreakOpen.lean(held)
	elseif kind == "Pair" then
		return Pair.lean(held)
	elseif kind == "Staged" then
		return Staged.lean(held)
	elseif kind == "Levered" then
		return Levered.lean(held)
	end
	return (if kind == "Shells" then Shells.lean else Magazine.lean)(held)
end

-- Whether it has a fore-end that is seen to be worked, or a lever. Then what was fired comes out with that.
function GunMotion.pumps(): boolean
	return kind == "Levered" or kind == "Shells" and rig ~= nil and rig.pieces[GunPieces.Pump] ~= nil
end

--[[ Whether it leaves the picture for its reload, and so has to from the sights as well: two pistols,
     with no hand free to bring a magazine. ]]
function GunMotion.sinks(): boolean
	return kind == "Pair"
end

--[[ It was out of the picture for a while, behind a menu or a cutscene, and stood still meanwhile. What it
     was doing after a shot is over then: it is not to be seen or heard all that later. ]]
function GunMotion.settle()
	Levered.settle()
	Magazine.settle()
	Pair.settle()
	Staged.settle()
	Shells.settle()
	Lantern.settle()
	Porch.settle()
end

-- One of a pair was fired, the left one or the right.
function GunMotion.fired(left: boolean)
	Pair.fired(left)
end

--[[ Whether its bolt shuts by itself at the end of a reload, and says so. Nobody has to rack it then. ]]
function GunMotion.shuts(): boolean
	return kind == "Shells" and rig ~= nil and Shells.runs(rig)
end

-- Whether what was fired stays in it for now: it comes out with the fore-end, or the bolt, or at the reload.
function GunMotion.keeps(): boolean
	return GunMotion.pumps() or (kind == "Staged" and Staged.keeps())
end

-- The fore-end is worked, now, or the lever: a beat after a shot, and at the end of a reload.
function GunMotion.pump()
	if kind == "Levered" then
		Levered.pump()
	elseif GunMotion.pumps() then
		Shells.pump()
	end
end

-- For a chute in its underside. A casing is thrown to the right and a little up, and this makes that straight down.
local CHUTE = CFrame.Angles(0, 0, math.rad(-113))

--[[ Where a hull or a casing leaves it, in the world, and it flies to the right of that: where the
     gun says, or beside the bolt, or the slide. Nil for a gun nothing is known of. ]]
function GunMotion.port(built: Model): CFrame?
	if kind == "Pair" then
		return Pair.port()
	elseif rig and rig.eject then
		-- (Below the grip there is nothing to throw it: it falls out.)
		return built:GetPivot() * CFrame.new(rig.eject) * (if rig.eject.Y < 0 then CHUTE else CFrame.identity)
	end
	local bolt = rig and (rig.pieces[GunPieces.Bolt] or rig.pieces[GunPieces.Slide])
	if not bolt then
		return nil
	end
	local beside = Vector3.new(bolt.part.Size.X / 2 + 0.03, 0.01, 0)
	return built:GetPivot() * CFrame.new(bolt.rest.Position + beside)
end

--[[ Where a shot leaves a gun whose mouth is not where it was modeled: the flame of a lantern that swings.
     Nil for every other one. ]]
function GunMotion.mouth(built: Model): Vector3?
	return Lantern.mouth(built:GetPivot())
end

-- The mouth of the open chambers, in the world: its front is the way the barrels point.
function GunMotion.breech(built: Model): CFrame
	if not rig then
		return built:GetPivot()
	end
	return if kind == "Staged" then Staged.breech(rig) else BreakOpen.breech(rig)
end

--[[ One frame. `ammo` is what is in the gun, `progress` how far its reload has got, or -1, `tail` how
     far the end of one is that goes shell by shell, or -1, and `reserve` what there is left to load it
     with, or -1 where that never ends.
     Says what happened in it that somebody should hear and feel (WeaponController.onGunMoved),
     and when hulls fall out, how far to the side of the middle each of them lay. ]]
function GunMotion.step(
	built: Model,
	dt: number,
	ammo: number,
	progress: number,
	tail: number?,
	reserve: number?
): ({ string }?, { number }?)
	Lights.step(dt, ammo, full, progress)
	if kind == "Pair" then
		local said = Pair.step(dt, ammo, progress)
		local right = Pair.right()
		if right then
			Charm.step(right, right.built:GetPivot(), dt)
		end
		return said, nil
	end
	local now = rig
	if not now then
		return nil, nil
	end
	local pivot = built:GetPivot()
	local events: { string }?, fallen: { number }? = nil, nil
	if kind == "BreakOpen" then
		events, fallen = BreakOpen.step(now, pivot, dt, ammo, progress)
	elseif kind == "Staged" then
		events, fallen = Staged.step(now, pivot, dt, ammo, progress, tail or -1, reserve or -1)
	elseif kind == "Levered" then
		events = Levered.step(now, pivot, dt, ammo, progress, tail or -1)
	elseif kind == "Shells" then
		events = Shells.step(now, pivot, dt, ammo, progress, tail or -1)
	elseif kind == "Magazine" then
		events = Magazine.step(now, pivot, dt, ammo, progress)
	end
	Charm.step(now, pivot, dt)
	Lantern.step(now, pivot, dt, ammo, full, progress, aimedNow)
	Porch.step(now, pivot, dt, ammo, progress, reserve or -1, aimedNow)
	return events, fallen
end

return GunMotion
