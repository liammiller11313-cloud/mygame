--!strict
--[[
	ImportedPuzzlePieces — the things of the light towers' puzzles modeled in Blender, as numbers.

	models/pack_puzzle.py writes this file out of the .glb files it packs into one. Do not write in it by hand.
	Everything is in studs, as it lies in the file.

	`center`   the middle of the piece's box
	`size`     how big that is
	`origin`   where the 0, 0, 0 of its thing lies in the file: the middle the same thing has when it is laid out of
	           parts (Round/Campaign/TowerPuzzleThings, TowerPuzzleModels)
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

export type Piece = { center: Vector3, size: Vector3, origin: Vector3? }

local PIECES: { [string]: Piece } = {
	-- CAN
	PZ_Can = {
		center = V(-0.0197, 0.8525, 0),
		size = V(1.1926, 1.705, 0.534),
		origin = V(0, 0.8, 0),
	},
	PZ_CanBand = {
		center = V(0, 1.16, 0),
		size = V(1.15, 0.1, 0.53),
		origin = V(0, 0.8, 0),
	},
	PZ_CanCap = {
		center = V(0.374, 1.5801, -0.0766),
		size = V(0.576, 0.4491, 0.4889),
		origin = V(0, 0.8, 0),
	},
	-- KEY
	PZ_Key = {
		center = V(2.58, 0.09, -0.0016),
		size = V(1.32, 0.17, 0.5209),
		origin = V(2.6, 0.09, 0),
	},
	PZ_KeyPrint = {
		center = V(1.6456, 0.068, 0.1862),
		size = V(0.4849, 0.1069, 0.4351),
		origin = V(2.6, 0.09, 0),
	},
	PZ_KeyRing = {
		center = V(1.9208, 0.09, 0.0506),
		size = V(0.2924, 0.1415, 0.2737),
		origin = V(2.6, 0.09, 0),
	},
	PZ_KeyTag = {
		center = V(1.6457, 0.0675, 0.1861),
		size = V(0.4758, 0.0969, 0.4263),
		origin = V(2.6, 0.09, 0),
	},
	-- FUSE
	PZ_Fuse = {
		center = V(4.8, 0.24, 0),
		size = V(1.28, 0.48, 0.4751),
		origin = V(4.8, 0.24, 0),
	},
	PZ_FuseGlass = {
		center = V(4.8, 0.24, 0),
		size = V(0.704, 0.3959, 0.4),
		origin = V(4.8, 0.24, 0),
	},
	PZ_FuseWire = {
		center = V(4.8003, 0.2353, 0),
		size = V(0.5511, 0.1716, 0.1691),
		origin = V(4.8, 0.24, 0),
	},
	-- CASE
	PZ_Case = {
		center = V(7.4, 0.5113, -0.0245),
		size = V(2.1189, 1.0227, 2.0637),
		origin = V(7.4, 0, 0),
	},
	PZ_CaseLid = {
		center = V(7.4, 1.4113, 1.1212),
		size = V(1.7, 1.6783, 0.5376),
		origin = V(7.4, 0, 0),
	},
	-- BOX
	PZ_Box = {
		center = V(13.4, 4.1792, -0.186),
		size = V(2.12, 3.0585, 1.252),
		origin = V(13.4, 3.85, 0),
	},
	PZ_BoxDoorL = {
		center = V(11.4037, 3.85, -0.8156),
		size = V(2, 2.34, 0.5367),
		origin = V(13.4, 3.85, 0),
	},
	PZ_BoxDoorR = {
		center = V(15.3963, 3.85, -0.8156),
		size = V(2, 2.34, 0.5367),
		origin = V(13.4, 3.85, 0),
	},
	PZ_BoxPapersL = {
		center = V(11.3622, 3.9, -0.857),
		size = V(1.196, 1.76, 0.4552),
		origin = V(13.4, 3.85, 0),
	},
	PZ_BoxPapersR = {
		center = V(15.4082, 3.9, -0.8507),
		size = V(1.1775, 1.76, 0.4677),
		origin = V(13.4, 3.85, 0),
	},
	PZ_BoxPipeL = {
		center = V(12.2017, 3.825, 0.1732),
		size = V(0.5466, 2.11, 0.6117),
		origin = V(13.4, 3.85, 0),
	},
	PZ_BoxPipeR = {
		center = V(14.5983, 3.825, 0.1732),
		size = V(0.5466, 2.11, 0.6117),
		origin = V(13.4, 3.85, 0),
	},
	PZ_BoxSigns = {
		center = V(13.4, 2.98, -0.5965),
		size = V(1.74, 0.32, 0.021),
		origin = V(13.4, 3.85, 0),
	},
	PZ_BoxStand = {
		center = V(13.4, 2.275, 0.2824),
		size = V(1.84, 4.55, 0.8953),
		origin = V(13.4, 3.85, 0),
	},
}

return table.freeze({ File = "Puzzle-1.glb", Pieces = PIECES })
