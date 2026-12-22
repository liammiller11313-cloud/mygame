--!strict
--[[
	SurvivorColours — which colour each player is.

	One number per player, in FL_Colour on the Player: the panel, the outline
	through a wall, the name tag, the beacon and the caption all read it, so
	everybody in a round has the same answer to "who is the orange one". Each
	screen used to work it out for itself, from the order it met people in and
	who was still on its list. Two people playing together could each see the
	other in a different colour, and whoever was under somebody who left turned
	into the next colour along in the middle of the round.

	── WHO GETS ONE ────────────────────────────────────────────────────────────
	  * It is kept for as long as the player is on the server: through deaths,
	    respawns, a trip to the menu, and every round after this one.
	  * Somebody whose connection drops during a round keeps it until that round
	    is over, so they come back as who they were.
	  * There are four, and Classic and Campaign take everybody on the server, up
	    to eight. Whoever is in the round comes first. They take one that nobody
	    has; if there is none, one from somebody who is only watching; and then
	    one kept for somebody who has gone. Nobody in the round ever loses theirs
	    to anybody, nor does somebody who dropped out of it and is back on the
	    server, waiting to come in.
	  * From the fifth in the round on there are none left. Those are 5 to 8, which
	    are the four colours again (UITheme.getSurvivorColor): the fifth is orange
	    like the first, and with PLAYER COLORS on COLORBLIND the number in
	    front of the name says which. Only somebody in the round has one of these,
	    and they give it up for one of the four as soon as one comes free.
	  * Everybody else is 0, which is no colour, until one comes free.

	SurvivorService knows who is in the round, and asks for a deal() whenever
	that changes. This only remembers who has what. Nothing here yields.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)

local COLOUR = Attributes.Player.Colour
local COUNT = GameConfig.MaxSurvivors
-- And the numbers there are, one for everybody a round takes.
local NUMBERS = math.max(GameModeConfig.Classic.MaxPlayers, GameModeConfig.Campaign.MaxPlayers, COUNT)

local SurvivorColours = {}

-- Each number's owner, by UserId, because a player who comes back is a new Player.
local owners: { [number]: number } = {}
-- Whose is being kept while they are off the server, by UserId.
local kept: { [number]: boolean } = {}
-- Who is on their way out: a Player is still listed while PlayerRemoving runs.
local leaving: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function colourOf(userId: number): number
	for colour = 1, NUMBERS do
		if owners[colour] == userId then
			return colour
		end
	end
	return 0
end

-- The lowest from `first` to `last` whose owner `free` says yes to. Nobody owning it is a nil.
local function lowest(first: number, last: number, free: (number?) -> boolean): number?
	for colour = first, last do
		if free(owners[colour]) then
			return colour
		end
	end
	return nil
end

--[[
	Gives everybody the number the rules above say, and publishes what changed.
	`isPlaying` is whether a player is in the round right now.

	Safe to call as often as anybody likes: with nothing to hand out it writes
	nothing.
]]
function SurvivorColours.deal(isPlaying: (Player) -> boolean)
	local here: { [number]: boolean } = {} -- UserId -> in the round
	local playing: { Player } = {}
	local watching: { Player } = {}
	for _, player in Players:GetPlayers() do
		if leaving[player] then
			continue
		end
		local inRound = isPlaying(player)
		here[player.UserId] = inRound
		-- Back in the round, and not only on the server: nothing needs keeping for them.
		if inRound then
			kept[player.UserId] = nil
		end
		table.insert(if inRound then playing else watching, player)
	end

	for colour, userId in owners do
		if not here[userId] and not kept[userId] and (here[userId] == nil or colour > COUNT) then
			owners[colour] = nil
		end
	end

	local function nobodys(owner: number?): boolean
		return owner == nil
	end
	local function watchers(owner: number?): boolean
		return owner ~= nil and here[owner] == false and not kept[owner]
	end
	local function gone(owner: number?): boolean
		return owner ~= nil and here[owner] == nil
	end

	local function take(player: Player, inRound: boolean)
		local has = colourOf(player.UserId)
		if has ~= 0 and has <= COUNT then
			return
		end
		local colour = lowest(1, COUNT, nobodys)
		if not colour and inRound then
			colour = lowest(1, COUNT, watchers)
		end
		if not colour and inRound and has == 0 then
			colour = lowest(1, COUNT, gone)
				or lowest(COUNT + 1, NUMBERS, nobodys)
				or lowest(COUNT + 1, NUMBERS, gone)
		end
		if colour then
			if has ~= 0 then
				owners[has] = nil
			end
			owners[colour] = player.UserId
		end
	end
	for _, player in playing do
		take(player, true)
	end
	for _, player in watching do
		take(player, false)
	end

	for _, list in { playing, watching } do
		for _, player in list do
			local colour = colourOf(player.UserId)
			if player:GetAttribute(COLOUR) ~= colour then
				player:SetAttribute(COLOUR, colour)
			end
		end
	end
end

--[[ A player is leaving the server. Their colour is kept for them if the round
     they are leaving is `running`, and is anybody's otherwise. ]]
function SurvivorColours.left(player: Player, running: boolean)
	leaving[player] = true
	kept[player.UserId] = if running then true else nil
end

-- The round is over, and so is keeping a colour for whoever dropped out of it.
function SurvivorColours.roundOver()
	table.clear(kept)
end

return SurvivorColours
