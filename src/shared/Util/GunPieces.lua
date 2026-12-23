--!strict
--[[
	GunPieces — what the moving pieces of a gun are called, and how far each of them turns.

	A gun modeled in Blender for this game comes in several meshes (Assets/ImportedModels). On
	each one that moves by itself the server puts what it is, as an attribute, and what it turns
	about, as an attachment whose X is the axle. Weapon/GunMotion turns them in first person.
	Both read the names here.

	The angles are about that X, in degrees, away from how the piece lies in the file: a plus
	takes the top of it back toward whoever holds the gun.
]]

local GunPieces = {}

-- On a mesh: one of the names below.
GunPieces.Attribute = "FL_Piece"
-- The attachment in it that it turns about.
GunPieces.Axle = "Axle"

GunPieces.Barrels = "Barrels"
GunPieces.HammerR = "HammerR"
GunPieces.HammerL = "HammerL"
GunPieces.Triggers = "Triggers"

GunPieces.Turn = table.freeze({
	-- The barrels of a gun that breaks open, all the way.
	Open = -32,
	-- A hammer that is back. As it lies in the file it has fallen.
	Cocked = 38,
	Pulled = -13,
})

return table.freeze(GunPieces)
