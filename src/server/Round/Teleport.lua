--!strict
--[[
	Teleport — every teleport this game makes, through TeleportService:TeleportAsync.

	TeleportToPrivateServer and TeleportToPlaceInstance were deprecated in 2026
	(engine build 735) in favour of TeleportAsync, and Studio's teleport testing
	now runs TeleportAsync only. Each old call becomes TeleportAsync plus a
	TeleportOptions: a reserved server by its access code, a running server by
	its JobId. Teleport data travels the same way it did, arriving as
	player:GetJoinData().TeleportData on the other side.

	TeleportAsync YIELDS until Roblox accepts or refuses the request, and throws
	when it refuses, so every function here returns (ok, err) from a pcall and
	never throws. A teleport can still fail after it was accepted, and that is
	reported through TeleportService.TeleportInitFailed. MatchmakingService and
	LobbyService both listen to it, each for the players it sent itself.

	Not a service: required directly by LobbyService and MatchmakingService.
]]

local TeleportService = game:GetService("TeleportService")

local Teleport = {}

local function send(
	placeId: number,
	players: { Player },
	options: TeleportOptions,
	data: any?
): (boolean, any)
	if data ~= nil then
		options:SetTeleportData(data)
	end
	return pcall(TeleportService.TeleportAsync, TeleportService, placeId, players, options)
end

--[[ Into a reserved server, by the access code ReserveServer returned. An
     empty code is refused here: TeleportAsync would read it as "no server in
     particular" and drop the party into a public one. ]]
function Teleport.toReserved(
	placeId: number,
	accessCode: string,
	players: { Player },
	data: any?
): (boolean, any)
	if typeof(accessCode) ~= "string" or accessCode == "" then
		return false, "no access code"
	end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = accessCode
	return send(placeId, players, options, data)
end

--[[ Into one running server of a place, by its JobId. Empty is refused for
     the same reason as above. ]]
function Teleport.toInstance(placeId: number, jobId: string, players: { Player }, data: any?): (boolean, any)
	if typeof(jobId) ~= "string" or jobId == "" then
		return false, "no server id"
	end
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = jobId
	return send(placeId, players, options, data)
end

--[[ One player's failed move, made again. `options` is the one that
     TeleportInitFailed hands over with the failure: Roblox fills it in for
     exactly this, with the same server and the same teleport data. Without it
     there is nowhere in particular to go, which is refused for the reason
     above. ]]
function Teleport.again(placeId: number, player: Player, options: any): (boolean, any)
	if typeof(options) ~= "Instance" then
		return false, "no teleport options"
	end
	return pcall(TeleportService.TeleportAsync, TeleportService, placeId, { player }, options)
end

return Teleport
