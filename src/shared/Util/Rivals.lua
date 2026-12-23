--!strict
--[[
	Rivals — who may hurt whom in EVERY MAN FOR THEMSELVES, and where the light is.

	The same few questions on the server and on every client, answered from the attributes
	Round/EveryManService writes, so that a screen can never say one thing and a bullet
	another. No state of its own.

	GameConfig.Survivor.FriendlyFireEnabled is not touched by this mode. Whatever asks that
	flag asks `isOn` beside it, and in every other mode nothing here is ever true.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Attributes = require(Shared.Net.Attributes)

local GA = Attributes.Game
local PA = Attributes.Player
local MODE = GameModeConfig.Modes.EveryMan

local Rivals = {}

--[[ Whether the round is this mode. FL_Mode keeps its value until the next round starts, as
     for every mode: what must stop with the round asks the round's state as well. ]]
function Rivals.isOn(): boolean
	return Workspace:GetAttribute(GA.Mode) == MODE
end

-- And whether the fight is open: the calm at the start is over, and nobody has won yet.
function Rivals.isOpen(): boolean
	return Rivals.isOn() and Workspace:GetAttribute(GA.RivalsOpen) == true
end

--[[ Whether this player's hit counts on that one. Not on yourself (your own bomb goes by the
     rules every mode has), and not while either of you has only just come back. ]]
function Rivals.canHurt(attacker: Player?, victim: Player): boolean
	return attacker ~= nil
		and attacker ~= victim
		and Rivals.isOpen()
		and attacker:GetAttribute(PA.Safe) ~= true
		and victim:GetAttribute(PA.Safe) ~= true
end

local function numberOf(name: string): number
	local value = Workspace:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

--[[ How wide the light is at `now`, a server time, in studs from its middle. nil while there is
     none. It stands still until FL_LightMoveAt and is at FL_LightTo from FL_LightMoveEnds on,
     in a straight line between the two: six numbers for a whole step, and nothing sent per frame. ]]
function Rivals.radiusAt(now: number): number?
	if not Rivals.isOn() or typeof(Workspace:GetAttribute(GA.LightCentre)) ~= "Vector3" then
		return nil
	end
	local at = numberOf(GA.LightAt)
	if at <= 0 or now < at then
		return nil
	end
	local from, to = numberOf(GA.LightFrom), numberOf(GA.LightTo)
	local begins, ends = numberOf(GA.LightMoveAt), numberOf(GA.LightMoveEnds)
	if ends <= begins then
		return if now >= ends then to else from
	end
	return from + (to - from) * math.clamp((now - begins) / (ends - begins), 0, 1)
end

--[[ Whether a place is out in the dark at `now`. Across the floor only: the light is a column, and
     every floor inside it is inside. ]]
function Rivals.outside(position: Vector3, now: number): boolean
	local radius = Rivals.radiusAt(now)
	if radius == nil then
		return false
	end
	local centre = Workspace:GetAttribute(GA.LightCentre) :: Vector3
	return Vector3.new(position.X - centre.X, 0, position.Z - centre.Z).Magnitude > radius
end

return Rivals
