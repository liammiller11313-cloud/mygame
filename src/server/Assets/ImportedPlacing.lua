--!strict
--[[
	ImportedPlacing — how a file out of Blender was put down by Studio's importer.

	The importer has settings of its own for how big a unit is, which way is forward and where the
	pivot sits, so no number can be taken off a model as it stands. But a file of ours is several
	meshes, each with a name of its own, and it is known where the middle of each one lies in the
	file. Three of those middles say how the whole was put down: how big, turned which way, and where.

	Used for the guns (ImportedModels) and for the living room of the Campaign's film (ImportedRoom).
]]

local ImportedPlacing = {}

type Points = { [string]: Vector3 }

--[[ How far a mesh may lie from where the others say it should, as a share of the whole's
     length. A model that is further out was changed by somebody. ]]
local SLACK = 0.02

-- A name without capitals, spaces and punctuation, which is what is left of one after an import.
function ImportedPlacing.fold(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

-- How far `point` is from the line through `a` and `b`.
local function off(point: Vector3, a: Vector3, b: Vector3): number
	local line = (b - a).Unit
	local to = point - a
	return (to - line * to:Dot(line)).Magnitude
end

--[[ The three middles that say best how it lies: the two that are farthest from each other, and the
     one farthest from the line between them. ]]
local function corners(meant: Points): (string?, string?, string?)
	local first, second, third = nil :: string?, nil :: string?, nil :: string?
	local far = 1e-3
	for name, point in meant do
		for other, there in meant do
			local apart = (there - point).Magnitude
			-- (The same two come round twice: by their names, so that it is the same one first every time.)
			if name < other and apart > far then
				first, second, far = name, other, apart
			end
		end
	end
	if not first or not second then
		return nil, nil, nil
	end
	local wide = 1e-3
	for name, point in meant do
		local away = off(point, meant[first], meant[second])
		if away > wide then
			third, wide = name, away
		end
	end
	return first, second, third
end

-- The frame three points stand for: at the first, its X toward the second, the third above it.
local function frameOf(a: Vector3, b: Vector3, c: Vector3): CFrame?
	if (b - a).Magnitude < 1e-4 or off(c, a, b) < 1e-4 then
		return nil
	end
	local x = (b - a).Unit
	local up = c - a
	local y = (up - x * up:Dot(x)).Unit
	return CFrame.fromMatrix(a, x, y, x:Cross(y))
end

--[[ How the whole was put down: the frame takes a point of the file, once that is multiplied by the
     scale, to where it is in the place. `meant` is where each middle lies in the file and `stands`
     where that mesh is now: every name of `meant` has to be in it. Nil when they are too few, or
     when one of them does not lie as it does in the file. ]]
function ImportedPlacing.of(stands: Points, meant: Points): (CFrame?, number)
	local first, second, third = corners(meant)
	if not first or not second or not third then
		return nil, 1
	end
	local said = frameOf(meant[first], meant[second], meant[third])
	local found = frameOf(stands[first], stands[second], stands[third])
	if not said or not found then
		return nil, 1
	end
	local reach = (meant[second] - meant[first]).Magnitude
	local scale = (stands[second] - stands[first]).Magnitude / reach
	local turn = found.Rotation * said.Rotation:Inverse()
	local frame = CFrame.new(found.Position - turn * (said.Position * scale)) * turn
	for name, point in meant do
		if (frame * (point * scale) - stands[name]).Magnitude > SLACK * scale * reach * 2 then
			return nil, 1
		end
	end
	return frame, scale
end

return ImportedPlacing
