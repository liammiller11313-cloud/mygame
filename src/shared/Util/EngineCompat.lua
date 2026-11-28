--!strict
--[[
	EngineCompat — calling an engine API by its newest name when this engine has it.

	Roblox renames and moves APIs and keeps the old names working behind a
	deprecation warning: in 2026, Player:LoadCharacter became LoadCharacterAsync,
	MarketplaceService:GetProductInfo became GetProductInfoAsync, and the
	collision-group methods moved from PhysicsService to Workspace. Using the new
	name clears the warning, but an engine that predates the rename (an old
	Studio, or the oldest mobile clients for client code) does not have it, and
	reading a member an Instance does not have THROWS rather than returning nil.
	So the new name is probed through pcall, and the old one is the fallback.

	One copy of that probe, rather than one per call site that can drift.
]]

local EngineCompat = {}

--[[ Whether `instance` has a member called `name`. ]]
function EngineCompat.has(instance: Instance, name: string): boolean
	local ok, value = pcall(function()
		return (instance :: any)[name]
	end)
	return ok and value ~= nil
end

--[[ The method `preferred` on `instance` when the engine has it, else
     `fallback`. Call the result with the instance as its first argument:
         EngineCompat.method(player, "LoadCharacterAsync", "LoadCharacter")(player) ]]
function EngineCompat.method(instance: Instance, preferred: string, fallback: string): (...any) -> ...any
	local ok, value = pcall(function()
		return (instance :: any)[preferred]
	end)
	if ok and typeof(value) == "function" then
		return value
	end
	return (instance :: any)[fallback]
end

return EngineCompat
