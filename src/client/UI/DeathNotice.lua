--!strict
--[[
	DeathNotice — what a dead survivor is told about coming back.

	Two places say it: the death card (OverlayController) for the first seconds,
	and the watch card (SpectateController) for the rest of the wait, which with
	two players is most of a wave. They have to say the same thing, and it has to
	be true, so the words are worked out here.

	The usual way back is the next breather: RoundService gets the dead up when a
	wave ends (GameModeConfig's BreatherRespawnsDead), in Classic and in Campaign.
	It used to say WAITING FOR RESCUE, which is about the closets of a map that has
	them, and no map in the game does.

	In EVERY MAN FOR THEMSELVES nobody waits for a breather or for anybody: six seconds, by
	the server's own stamp, for as long as there is a life left.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Rivals = require(Shared.Util.Rivals)

local RivalsKit = require(script.Parent.RivalsKit)

local GA = Attributes.Game
local PA = Attributes.Player
local STATE = Enums.SurvivorState

local DeathNotice = {}

--[[ Whether anybody but this player can still take the round to its next breather:
     on their feet, or held by something that a teammate on the floor can shoot
     off them. The server asks the same (SurvivorService's canTeamRecover), and
     three seconds after the answer is no the round is lost. So nobody who is
     waiting for that breather is promised it then, dead or late. ]]
function DeathNotice.othersStand(player: Player): boolean
	for _, other in Players:GetPlayers() do
		local state = Attributes.get(other, PA.State, STATE.Spectating)
		if other ~= player and (state == STATE.Healthy or state == STATE.Hurt or state == STATE.Pinned) then
			return true
		end
	end
	return false
end

--[[ How they get back up, in capitals, or "" when there is nothing true to say:
     out of lives, nobody left standing, or in Versus, where a dead survivor's
     next body is the other team's. ]]
function DeathNotice.wayBack(player: Player): string
	if Rivals.isOn() then
		return if RivalsKit.isWaiting(player)
			then string.format("BACK IN %d", RivalsKit.backIn(player))
			else ""
	end
	if Attributes.get(player, PA.Eliminated, false) == true or not DeathNotice.othersStand(player) then
		return ""
	end
	local mode = Attributes.get(Workspace, GA.Mode, "")
	if mode == GameModeConfig.Modes.Versus then
		return ""
	end
	-- No breather is left once Campaign's finale runs, or in the last wave of the
	-- ladder. (In Campaign the index is the stage, which says nothing about that.)
	local last = if mode == GameModeConfig.Modes.Campaign
		then Attributes.get(Workspace, GA.CampaignPowered, false) == true
		else Attributes.get(Workspace, GA.WaveIndex, 0) >= GameModeConfig.getWaveCount()
	return if last then "ONLY A DEFIBRILLATOR BRINGS YOU BACK NOW" else "YOU ARE BACK AT THE NEXT BREATHER"
end

--[[ The lives that are left, or "" when none are, or when the round they would be
     spent in is lost. Three deaths end a survivor's round (GameConfig's
     DeathsPerRound), so the last one is said in as many words, while the player
     still has a say in the matter. ]]
function DeathNotice.lives(player: Player): string
	if Rivals.isOn() then
		local count = RivalsKit.livesOf(player)
		return if count <= 0
			then ""
			elseif count == 1 then "LAST LIFE"
			else string.format("%d LIVES LEFT", count)
	end
	if Attributes.get(player, PA.Eliminated, false) == true or not DeathNotice.othersStand(player) then
		return ""
	end
	local left = math.max(GameConfig.Survivor.DeathsPerRound - Attributes.get(player, PA.Deaths, 0), 0)
	return if left == 1 then "LAST LIFE" else string.format("%d LIVES LEFT", left)
end

return DeathNotice
