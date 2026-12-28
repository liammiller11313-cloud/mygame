--!strict
--[[
	SpecialSound — what is heard of the Lamplighter and the Fourth of July away from the gun itself: a flame that
	takes hold, a firework that goes off. The rows are AudioConfig.Special, by name.

	This screen plays them, at the moment and in the place they are seen, through the same emitters as whatever
	the server sends (Audio/WorldSoundController). One name is not begun twice in GAP seconds: ten flames that
	land together are one sound.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)

local SpecialSound = {}

local GAP = 0.09

local heard: { [string]: number } = {}

function SpecialSound.play(name: string, position: Vector3)
	local definition = AudioConfig.Special[name]
	local player: any = Registry.find("WorldSoundController")
	local now = os.clock()
	if not player or not AudioConfig.isConfigured(definition) or now - (heard[name] or -1) < GAP then
		return
	end
	heard[name] = now
	player:play({
		id = AudioConfig.pickId(definition),
		position = position,
		volume = definition.volume,
		pitch = definition.pitchMin + (definition.pitchMax - definition.pitchMin) * math.random(),
		near = definition.rollOffMin,
		far = definition.rollOffMax,
		length = definition.length,
		fadeOut = definition.fadeOut,
		from = definition.from,
	})
end

return SpecialSound
