--!strict
--[[
	GunPieces — what the moving pieces of a gun are called, and how far each of them goes.

	A gun modeled in Blender for this game comes in several meshes (Assets/ImportedModels). On
	each one that moves by itself the server puts what it is and how far it goes, as attributes,
	and where it moves, as an attachment: a piece that turns, turns about that attachment's X,
	and a piece that slides, slides along it. Weapon/GunMotion moves them in first person.
	Both read the names here.

	The lights of a gun are small glowing parts the server sets into the sockets the mesh has
	for them. They say what is left in the magazine: each has the place it goes dark at, the
	first one first. One without a place never goes dark: the bead of a front sight.
]]

local GunPieces = {}

-- On a mesh: one of the names below.
GunPieces.Attribute = "FL_Piece"
-- The attachment in it that it moves about or along.
GunPieces.Axle = "Axle"
-- On a mesh: how far. Degrees of one that turns, studs of one that slides, at the gun's full size.
GunPieces.Reach = "FL_Reach"
-- On a light: which one goes dark first, from 1 on.
GunPieces.Light = "FL_Light"
-- On a part that has no motion of its own: the piece it goes with. A light on a slide.
GunPieces.On = "FL_On"

--[[ Of a gun that breaks open. Its angles are the ones below: a plus takes the top of the piece
     back toward whoever holds the gun, away from how it lies in the file. ]]
GunPieces.Barrels = "Barrels"
GunPieces.HammerR = "HammerR"
GunPieces.HammerL = "HammerL"
GunPieces.Triggers = "Triggers"

GunPieces.Turn = table.freeze({
	-- The barrels, all the way open.
	Open = -32,
	-- A hammer that is back. As it lies in the file it has fallen.
	Cocked = 38,
	Pulled = -13,
})

-- Of a gun with a magazine. Each brings its own reach.
GunPieces.Slide = "Slide" -- runs back with every shot, and stays there on an empty magazine
GunPieces.Bolt = "Bolt" -- the same, inside a gun that has one
GunPieces.Charge = "Charge" -- the handle a bolt is drawn back by: with a full magazine in an empty gun
GunPieces.Hammer = "Hammer" -- lies in the file as it has fallen; its reach is how far back it is caught
GunPieces.Trigger = "Trigger"
GunPieces.Magazine = "Mag" -- slides out along its axis, and goes far
GunPieces.Rounds = "Rounds" -- what is seen in it: comes up as it empties
GunPieces.Charm = "Charm" -- hangs from its axle and swings

return table.freeze(GunPieces)
