--!strict
--[[
	KilledBy: who or what got this player, in the words the death card opens with.

	The server tells everybody of every death (KillFeed), and until now only the corner of
	the screen read it. The death card said YOU ARE DEAD, which the player knew. A CHARGER GOT
	YOU is the half of it that helps the next time, and the first tip of the wait is about the
	same thing (UI/LessonController).

	── WHAT IS NOT SAID ────────────────────────────────────────────────────────
	A teammate is never named: a rocket that went wrong is bad enough without the whole wait
	under their name. Nor is a death with nobody behind it, which is what bleeding out and a
	long fall are. Both stay YOU ARE DEAD. In EVERY MAN FOR THEMSELVES the others are not
	teammates, and there it is their name.

	── THE TWO MESSAGES ────────────────────────────────────────────────────────
	The death is an attribute and the killer a remote, and either can come first. So what the
	remote says is kept with the time it came, and belongs to a death within
	UITheme.Death.Within seconds of it on either side.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local DEATH = UITheme.Death

local KilledBy = {}

-- What `kind` answers for a player who did it themselves. TipConfig has a tip about it.
KilledBy.Own = "Own"

local player = Players.LocalPlayer
local last = { killer = "", weapon = "", at = -math.huge }

--[[ The zombie it was, or nil when it was somebody. A player can be called Tank, and then the
     weapon tells them apart: no zombie has one. ]]
local function zombie(): InfectedConfig.InfectedDefinition?
	return if last.weapon == "" then InfectedConfig.get(last.killer) else nil
end

local function fits(diedAt: number): boolean
	return DEATH.NameKiller and last.killer ~= "" and math.abs(last.at - diedAt) <= DEATH.Within
end

--[[ What got them: one of Enums.Infected, or Own. Nil when it is not known or was another player. ]]
function KilledBy.kind(diedAt: number): string?
	if not fits(diedAt) then
		return nil
	elseif last.killer == player.Name then
		return KilledBy.Own
	end
	return if zombie() then last.killer else nil
end

-- The card's first line, or nil where it says what it always did.
function KilledBy.title(diedAt: number): string?
	if not fits(diedAt) then
		return nil
	elseif last.killer == player.Name then
		return if last.weapon == Enums.Throwable.Molotov
			then "YOUR OWN FIRE GOT YOU"
			else "YOUR OWN BLAST GOT YOU"
	end
	local definition = zombie()
	if not definition then
		local other = if Rivals.isOn() then Players:FindFirstChild(last.killer) else nil
		return if other and other:IsA("Player") then string.upper(other.DisplayName) .. " GOT YOU" else nil
	end
	if last.killer == Enums.Infected.Common then
		return "A ZOMBIE GOT YOU"
	end
	local name = string.upper(definition.displayName)
	return (if string.find(name, "^[AEIOU]") then "AN " else "A ") .. name .. " GOT YOU"
end

-- `heard` is called when a death of this player's has been explained, which may be after the card is up.
function KilledBy.listen(trove: Trove.Trove, heard: () -> ())
	trove:connect(Remotes.Event.KillFeed.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" or payload.victim ~= player.Name then
			return
		end
		last.killer = if typeof(payload.killer) == "string" then payload.killer else ""
		last.weapon = if typeof(payload.weaponId) == "string" then payload.weaponId else ""
		last.at = os.clock()
		heard()
	end)
end

return KilledBy
