--!strict
--[[
	ImportedPuzzle — the things the light towers' puzzles ask for, modeled in Blender (the gas can, the key,
	the fuse, its case, the junction box), once models/Puzzle-1.glb is in the place.

	How it is found and what is done with it: ImportedSet. The pieces lie ready in a folder in
	ReplicatedStorage, each in its thing's own frame, and Round/Campaign/TowerPuzzleMeshes takes copies of
	them. Until the file is there every thing is laid out of parts (Round/Campaign/TowerPuzzleThings and
	TowerPuzzleModels), and so is one of which a piece is missing.
]]

local ImportedPuzzlePieces = require(script.Parent.ImportedPuzzlePieces)
local ImportedSet = require(script.Parent.ImportedSet)

local ImportedPuzzle = {
	-- Where the pieces lie, in ReplicatedStorage: whoever sees a copy of one has its shape and pictures from there.
	Folder = "FL_TowerPuzzles",
	Prefix = "PZ_",
}

function ImportedPuzzle.settle(): { string }
	local lines = ImportedSet.settle({
		pieces = ImportedPuzzlePieces.Pieces,
		file = ImportedPuzzlePieces.File,
		starts = { ImportedPuzzle.Prefix },
		folder = ImportedPuzzle.Folder,
		called = "what the light towers' puzzles ask for",
		short = "the set of things for the light towers' puzzles",
		without = "the game builds its own",
		others = "What these belong to is built out of parts",
		doc = "docs/CAMPAIGN.md",
	})
	return lines
end

return ImportedPuzzle
