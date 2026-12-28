--!strict
--[[
	TeamForm — how hard this team hits, so that a boss can be made to match.

	One health for everybody was the wrong one for nearly everybody. The Tank that most teams needed a
	minute for fell in 25 seconds to three who can shoot, and in nine to one of them alone. What was
	right for those was two minutes of him for the others, and lost. So he is given what THIS team takes
	off him in about the same time (GameModeConfig.bossScale, which is who asks).

	Somebody's form is how many of their shots have hit this round, times what the gun in their hands does
	in a second with the reload counted in, against what a usual player does with the gun everybody has.
	The team's is the middle of theirs. It is read when a boss gets up and never again, so nothing changes
	in the middle of a fight. The numbers are GameModeConfig.Form.

	The special infected ask as well: how soon the next one comes, how many may be there at once
	(DirectorService), and how much each stands (InfectedService). For somebody who hits with one shot in
	five, one of them is a whole wave's work, and for four who hit with two in three it is a moment's.
	GameModeConfig.SpecialForm.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local GunBuild = require(Shared.Util.GunBuild)
local Registry = require(Shared.Util.Registry)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local TeamForm = {}

local FORM = GameModeConfig.Form
local STARTER = GunBuild.sustained(WeaponConfig.get(FORM.Gun) :: any)

-- What the better of their two guns does in a second. No gun counts for less than the one everybody has.
local function gunOf(player: Player): number
	local inventory: any, enchants: any = Registry.find("InventoryService"), Registry.find("EnchantService")
	local most = STARTER
	for _, slot in { Enums.Slot.Primary, Enums.Slot.Secondary } do
		local gun = inventory and inventory:getDefinition(player, slot)
		if gun and gun.class ~= "Melee" and gun.class ~= "Launcher" then
			local does = GunBuild.sustained(gun) * (if gun.pellets > 1 then FORM.Blast else 1)
			local book = enchants and enchants:forWeapon(player, gun.id)
			most = math.max(most, does * (if book then book.damageScale else 1))
		end
	end
	return most
end

-- One for a usual team, more for a better one. Always within Least and Most, or the two given here.
function TeamForm.now(least: number?, most: number?): number
	local survivors: any, stats: any = Registry.find("SurvivorService"), Registry.find("StatsService")
	if not FORM.Enabled or not survivors or not stats then
		return 1
	end
	local sum, count = 0, 0
	for _, player in survivors:getAliveSurvivors() do
		local row = stats:get(player)
		-- A handful of shots says nothing about anybody.
		local hits = if row.shots >= FORM.Shots then row.hits / row.shots else FORM.Hits
		sum += hits * gunOf(player)
		count += 1
	end
	if count == 0 then
		return 1
	end
	return math.clamp(sum / (count * FORM.Hits * STARTER), least or FORM.Least, most or FORM.Most)
end

-- The same for the special infected, by which of GameModeConfig.SpecialForm. One where nobody is matched.
function TeamForm.special(which: string): number
	local mode = Workspace:GetAttribute(Attributes.Game.Mode)
	if mode ~= GameModeConfig.Modes.Classic and mode ~= GameModeConfig.Modes.Campaign then
		return 1
	end
	local range = GameModeConfig.SpecialForm[which]
	return TeamForm.now(range[1], range[2])
end

return table.freeze(TeamForm)
