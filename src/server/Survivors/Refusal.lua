--!strict
--[[
	Refusal — the server's word for a press that did nothing.

	Every "no" that answers something a player pressed goes through here, so that it is said the same way each time:
	one line in red (UI/HudController's notice) and one short sound with it. And no more than twice a second to one
	player, however often they ask: a game that sends the same request a hundred times gets no hundred answers.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Net.Remotes)

local EVERY = 0.5

local Refusal = {}

local saidAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

--[[ `always` is for a refusal that is part of a rule of its own and has to be told even where the words for the
     others are switched off (GameConfig.Interaction.SayWhy). ]]
function Refusal.say(player: Player, text: string, always: boolean?)
	if not GameConfig.Interaction.SayWhy and not always then
		return
	end
	local now = os.clock()
	if now - (saidAt[player] or -math.huge) < EVERY then
		return
	end
	saidAt[player] = now
	Remotes.Event.Notice:FireClient(player, { text = text, tone = "Warn", no = true })
end

return table.freeze(Refusal)
