--!strict
--[[
	RoomPieces — where the living room of the Campaign's film lies ready, and what is written on its pieces.

	The room is modeled in Blender and imported once (Assets/ImportedRoom, on the server). What the server
	found lies in a folder in ReplicatedStorage: every mesh under its own name (LR_Couch), at the size and
	the place it has in the room's own frame, and with these attributes. The film on each screen takes its
	copies from there (Effects/Intro/RoomImported). Both read the names here.

	A mesh the importer cut in several is several parts of the same name.
]]

local RoomPieces = {
	Folder = "FL_LivingRoom",
	Prefix = "LR_",
	-- A CFrame, only on what is held: the mesh lies in that thing's own frame then, and this is where the
	-- frame is in the room while nobody has it.
	Rest = "FL_Rest",
	-- What it turns about: a point on that line, and which way it runs.
	Hinge = "FL_Hinge",
	Axis = "FL_Axis",
	-- Where the middle of the hand is that holds it, in its own frame.
	Grip = "FL_Grip",
}

return table.freeze(RoomPieces)
