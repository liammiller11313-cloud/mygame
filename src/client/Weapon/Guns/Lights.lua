--!strict
--[[
	Lights — the small glowing vials in the metal of a gun, which say what is left in it.

	With a full magazine all of them glow. They go dark one after the other with the shots, and a
	new magazine lights them again, one after the other as well. The mesh has a socket for each,
	with a dead vial in it: what glows is a small part the server set over that
	(Assets/ImportedModels), and here it is only shown or not.

	In first person alone. On the floor and in a teammate's hands a gun has all of them lit.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local Lights = {}

type Light = { part: BasePart, order: number, glow: number, shown: number }

-- How fast one dies and how fast one comes, and when in a reload they do.
local DIES, COMES = 1 / 0.14, 1 / 0.07
local BACK_FROM, BACK_TO = 0.63, 0.86

local lights: { Light } = {}

function Lights.clear()
	table.clear(lights)
end

function Lights.fit(built: Model)
	Lights.clear()
	for _, part in built:GetDescendants() do
		local order = if part:IsA("BasePart") then part:GetAttribute(GunPieces.Light) else nil
		if typeof(order) == "number" then
			table.insert(lights, { part = part :: BasePart, order = order, glow = -1, shown = 0 })
		end
	end
	table.sort(lights, function(a: Light, b: Light): boolean
		return a.order < b.order
	end)
end

function Lights.any(): boolean
	return #lights > 0
end

--[[ How many of them glow: with one round left the last one still does. While a reload runs, the
     new magazine lights them as soon as it is home. ]]
function Lights.count(total: number, ammo: number, magazine: number, progress: number): number
	local lit = math.clamp(math.ceil(total * ammo / math.max(magazine, 1) - 1e-3), 0, total)
	if progress >= BACK_FROM then
		local share = math.clamp((progress - BACK_FROM) / (BACK_TO - BACK_FROM), 0, 1)
		lit = math.max(lit, math.floor(total * share + 1e-3))
	end
	return lit
end

function Lights.step(dt: number, ammo: number, magazine: number, progress: number)
	local total = #lights
	if total == 0 then
		return
	end
	local lit = Lights.count(total, ammo, magazine, progress)
	for index, light in lights do
		-- The first in the order goes dark first, so the last ones are lit the longest.
		local want = if index > total - lit then 1 else 0
		if light.glow < 0 then
			light.glow = want
		elseif light.glow ~= want then
			local step = dt * (if want > light.glow then COMES else DIES)
			light.glow = if math.abs(want - light.glow) <= step
				then want
				else light.glow + math.sign(want - light.glow) * step
		end
		if light.shown ~= light.glow then
			light.shown = light.glow
			light.part.Transparency = 1 - light.glow
		end
	end
end

return Lights
