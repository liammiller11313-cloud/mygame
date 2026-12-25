--!strict
--[[
	ImportedRoom — the living room modeled in Blender for the film a Campaign round opens with
	(THE LAST QUIET NIGHT, Shared/Config/IntroConfig), once models/LivingRoom-1.glb is in the place.

	How it is found and what is done with it: ImportedSet. The pieces lie ready in a folder in
	ReplicatedStorage (Shared/Util/RoomPieces), where the film on each screen finds them. Until the file is
	there, and for any piece that did not come in well, the film builds its own out of parts.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RoomPieces = require(ReplicatedStorage:WaitForChild("Shared").Util.RoomPieces)

local ImportedRoomPieces = require(script.Parent.ImportedRoomPieces)
local ImportedSet = require(script.Parent.ImportedSet)

local ImportedRoom = {}

function ImportedRoom.settle(): { string }
	local lines = ImportedSet.settle({
		pieces = ImportedRoomPieces.Pieces,
		file = ImportedRoomPieces.File,
		starts = { RoomPieces.Prefix },
		folder = RoomPieces.Folder,
		dress = function(part, piece)
			part:SetAttribute(RoomPieces.Rest, piece.rest)
			part:SetAttribute(RoomPieces.Hinge, piece.hinge)
			part:SetAttribute(RoomPieces.Axis, piece.axis)
			part:SetAttribute(RoomPieces.Grip, piece.grip)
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
