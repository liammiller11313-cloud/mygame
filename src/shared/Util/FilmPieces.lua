--!strict
--[[
	FilmPieces — where what was modeled in Blender for the Campaign's two films lies ready, and what is written
	on its pieces.

	The living room, the street in front of it and the helicopter of the escape are imported once
	(Assets/ImportedRoom and Assets/ImportedCutscenes, on the server). What the server found of a set lies in a
	folder in ReplicatedStorage: every mesh under its own name (LR_Couch), at its size, in its own frame, and with
	these attributes. The films on each screen take their copies from there (Effects/ImportedPieces). Both read
	the names here.

	A mesh the importer cut in several is several parts of the same name.
]]

export type Set = { Folder: string, Prefix: string }

local FilmPieces = {
	-- The house from the inside: everything stands in the room's frame (Shared/Config/IntroConfig, Room).
	Room = table.freeze({ Folder = "FL_LivingRoom", Prefix = "LR_" }) :: Set,
	-- Its front and the street, in the room's frame too. What can stand anywhere has a frame of its own.
	Street = table.freeze({ Folder = "FL_IntroStreet", Prefix = "ST_" }) :: Set,
	-- The helicopter, in the frame of Shared/Models/HelicopterModel.
	Helicopter = table.freeze({ Folder = "FL_EscapeHelicopter", Prefix = "HC_" }) :: Set,

	-- A CFrame, only on what is held or can stand anywhere: the mesh lies in that thing's own frame then, and this
	-- is where the frame belongs while nobody has it or moves it.
	Rest = "FL_Rest",
	-- What it turns about: a point on that line, and which way it runs.
	Hinge = "FL_Hinge",
	Axis = "FL_Axis",
	-- Where the middle of the hand is that holds it, in its own frame.
	Grip = "FL_Grip",
	-- True on what has the picture it is to have, where an older import may be in the place that shows something else:
	-- the helicopter's hull and its slid door, which had a red cross on them, and the red first-aid box in its cabin.
	-- Without it those are taken to be there, and are covered (Effects/CutsceneHelicopter).
	Repainted = "FL_Repainted",
}

return table.freeze(FilmPieces)
