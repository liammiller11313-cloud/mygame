--!strict
--[[
	ImportedCutscenes — what was modeled in Blender for the Campaign's two films besides the living room, once
	models/Cutscenes-2.glb is in the place: the house's front and the street of THE LAST QUIET NIGHT, and the
	helicopter of the escape. Two sets of pieces that lie side by side in one file, so that one import brings both.

	How each is found and what is done with it: ImportedSet. Its pieces lie ready in a folder of its own in
	ReplicatedStorage (Shared/Util/FilmPieces), where the films on each screen find them.
	The street is as the living room is: a piece that is not there, or did not come in well, is built out of parts
	by itself. The helicopter is all of it or none: its hull has no inside without the cabin's walls, so while one
	piece is missing the one out of parts flies (Effects/CutsceneHelicopter).

	The file before this one, Cutscenes-1.glb, is the same but for two pictures: its helicopter has a red cross on
	each side, and a red box with a white one in its cabin. The red cross is a protected emblem, and white on red is
	the Swiss arms: no game may show them. Where only the old file is in the place its helicopter still flies, with
	all three covered; where both are, the new one does.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local FilmPieces = require(Shared.Util.FilmPieces)

local ImportedCutscenePieces = require(script.Parent.ImportedCutscenePieces)
local ImportedSet = require(script.Parent.ImportedSet)

local ImportedCutscenes = {}

local SETS = {
	{
		pieces = ImportedCutscenePieces.Street,
		set = FilmPieces.Street,
		called = "the street of the Campaign's first film",
		short = "the street",
		without = "the Campaign's film builds its own",
		others = "The film builds the others itself",
	},
	{
		pieces = ImportedCutscenePieces.Helicopter,
		set = FilmPieces.Helicopter,
		called = "the helicopter of the escape",
		short = "the helicopter",
		without = "the one out of parts flies the escape",
		others = "The one out of parts flies until these are there too",
	},
}

function ImportedCutscenes.settle(): { string }
	local lines = {}
	local crossed = false
	for _, one in SETS do
		local said = ImportedSet.settle({
			pieces = one.pieces,
			file = ImportedCutscenePieces.File,
			starts = { one.set.Prefix },
			folder = one.set.Folder,
			dress = function(part, piece, now)
				part:SetAttribute(FilmPieces.Rest, piece.rest)
				if piece.called then
					part:SetAttribute(FilmPieces.Repainted, now)
					crossed = crossed or not now
				end
			end,
			called = one.called,
			short = one.short,
			without = one.without,
			others = one.others,
			doc = "docs/CAMPAIGN.md",
		})
		table.move(said, 1, #said, #lines + 1, lines)
	end
	if crossed then
		table.insert(
			lines,
			"the imported helicopter is an older one with a red cross painted on it, which the game covers with a "
				.. "life ring. models/Cutscenes-2.glb is the one without: import that, and then Cutscenes-1 can be "
				.. "deleted from Assets."
		)
	end
	-- The owner's own wins over both, and whoever has just imported this one would look for it in vain.
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local objectives = assets and assets:FindFirstChild(CampaignConfig.Models.Category)
	local own = objectives and objectives:FindFirstChild(CampaignConfig.Models.Helicopter)
	if own and own:IsA("Model") and own:FindFirstChildWhichIsA("BasePart", true) then
		table.insert(
			lines,
			string.format(
				"a model of your own flies the escape: Assets > %s > %s. Give it another name to see the game's.",
				CampaignConfig.Models.Category,
				CampaignConfig.Models.Helicopter
			)
		)
	end
	return lines
end

return ImportedCutscenes
