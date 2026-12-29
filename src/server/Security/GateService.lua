--!strict
--[[
	GateService — how many messages a client sends altogether, and the clock for Security/Habits.

	Every handler has a limit of its own for what it does, and none of them sees the others. This one sees all of them:
	it listens to every remote there is beside whoever answers it, adds one, and lets it pass. Whoever is far beyond what
	hands can do for a whole stretch of time (GateRules.Flood) is noted, and nothing is refused: the scenario gates_flood
	sends two thousand a second to every remote, and none of them costs the server or the other players anything worth
	refusing for.

	It listens to the remotes the server only sends on as well. A client can fire those too, and with nobody listening
	Roblox keeps what comes, and fills the server's Output with a line for each one it throws away.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local GateRules = require(script.Parent.GateRules)
local Habits = require(script.Parent.Habits)
local Watchbook = require(script.Parent.Watchbook)

local GateService = {}

local serviceTrove = Trove.new()
local heard: { [Player]: number } = {}

--[[ One more message from `player`. Public for the one remote of ours that is a function and has room for one listener
     only (the bootstrap's RequestInitialState). ]]
function GateService:heard(player: Player)
	heard[player] = (heard[player] or 0) + 1
end

function GateService:init() end

function GateService:start()
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		heard[player] = nil
		Habits.forget(player)
	end)
	if not GateRules.Enabled then
		return
	end

	local function count(player: Player)
		heard[player] = (heard[player] or 0) + 1
	end
	for _, remote in Remotes.Event do
		serviceTrove:connect(remote.OnServerEvent, count)
	end

	local countedAt, lookedAt = os.clock(), 0
	serviceTrove:connect(RunService.Heartbeat, function()
		local now = os.clock()
		if now - lookedAt >= GateRules.Stray.Look then
			lookedAt = now
			Habits.look()
		end
		local since = now - countedAt
		if since < GateRules.Flood.Every then
			return
		end
		countedAt = now
		-- (A server that stood still for a while has heard all of that while in one go.)
		local most = GateRules.Flood.Most * since / GateRules.Flood.Every
		for player, many in heard do
			if many > most and GateRules.Enabled then
				Watchbook.note(player, "Flood", many / most)
			end
		end
		table.clear(heard)
	end)
end

function GateService:destroy()
	table.clear(heard)
	serviceTrove:destroy()
end

Registry.register("GateService", GateService)

return GateService
