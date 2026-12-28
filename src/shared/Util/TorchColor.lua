--!strict
--[[
	TorchColor — the color of a flashlight, and how much stronger that color has to shine.

	A flashlight in another color is had in THE LONG NIGHT and nothing may be won with it: what a colored beam falls on
	is as bright as under the plain one, never brighter. A color takes light away, a reddish one half of it, so every
	color comes with the number its lamp is turned up by. The number comes out of the color itself, by what the eye makes
	of the light that a gray wall gives back; nobody has to try out one by hand when there is a new color.

	Two places ask, so that they cannot come to say it in two ways: Effects/FlashlightController for one's own light, and
	CarryVisualService for the one on a gun in somebody else's hands.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local LookConfig = require(Shared.Config.LookConfig)

local PLAIN: Color3 = GameConfig.Flashlight.Color

--[[ The most a lamp is turned up. A color so deep that it needed more would be a lamp in one's own face: it stays
     darker than the plain one then, which is allowed. ]]
local MOST = 2

local TorchColor = {}

-- One of the three parts of a color as light, and not as a number on a screen.
local function light(value: number): number
	return if value <= 0.04045 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4
end

-- How bright a gray wall is to the eye under a lamp of this color.
function TorchColor.seen(color: Color3): number
	return 0.2126 * light(color.R) + 0.7152 * light(color.G) + 0.0722 * light(color.B)
end

-- What a lamp of this color is turned up by, so that a gray wall is as bright under it as under the plain one.
function TorchColor.times(color: Color3): number
	return math.min(TorchColor.seen(PLAIN) / math.max(TorchColor.seen(color), 0.01), MOST)
end

local known: { [string]: { color: Color3, times: number } } = {}
for _, look in LookConfig.byKind("Light") do
	if look.color then
		known[look.id] = table.freeze({ color = look.color, times = TorchColor.times(look.color) })
	end
end

--[[ The color of what somebody wears (Attributes.Player.WornLight) and what the lamp's strength is multiplied by. For
     nothing worn, and for an id this build does not know, it is the plain light as it always was. ]]
function TorchColor.of(id: any): (Color3, number)
	local entry = if LookConfig.Enabled and typeof(id) == "string" then known[id] else nil
	if entry then
		return entry.color, entry.times
	end
	return PLAIN, 1
end

return table.freeze(TorchColor)
