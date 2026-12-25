--!strict
--[[
	ImportedRoom — the living room modeled in Blender for the film a Campaign round opens with
	(THE LAST QUIET NIGHT, Shared/Config/IntroConfig), once models/LivingRoom-1.glb is in the place.

	How it is found and what is done with it: ImportedSet. The pieces lie ready in a folder in
	ReplicatedStorage (Shared/Util/FilmPieces), where the film on each screen finds them. Until the file is
	there, and for any piece that did not come in well, the film builds its own out of parts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FilmPieces = require(ReplicatedStorage:WaitForChild("Shared").Util.FilmPieces)

local ImportedRoomPieces = require(script.Parent.ImportedRoomPieces)
local ImportedSet = require(script.Parent.ImportedSet)

local ImportedRoom = {}

function ImportedRoom.settle(): { string }
	local lines = ImportedSet.settle({
		pieces = ImportedRoomPieces.Pieces,
		file = ImportedRoomPieces.File,
		starts = { FilmPieces.Room.Prefix },
		folder = FilmPieces.Room.Folder,
		dress = function(part, piece)
			part:SetAttribute(FilmPieces.Rest, piece.rest)
			part:SetAttribute(FilmPieces.Hinge, piece.hinge)
			part:SetAttribute(FilmPieces.Axis, piece.axis)
			part:SetAttribute(FilmPieces.Grip, piece.grip)
		end,
		called = "the living room of the Campaign's film",
		short = "the living room",
		without = "the Campaign's film builds its own",
		others = "The film builds the others itself",
		doc = "docs/CAMPAIGN.md",
	})
	return lines
end

return ImportedRoom
