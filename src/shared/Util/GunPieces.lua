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

-- On a whole gun that was made for this game and imported (Assets/ImportedModels). Its size and the
-- way it points are right as they are: what WeaponConfig says of either is about the owner's model.
GunPieces.Made = "FL_FromBlender"

-- On a mesh: one of the names below.
GunPieces.Attribute = "FL_Piece"
-- The attachment in it that it moves about or along.
GunPieces.Axle = "Axle"
-- On a mesh: how far. Degrees of one that turns, studs of one that slides, at the gun's full size.
GunPieces.Reach = "FL_Reach"
-- On a light: which one goes dark first, from 1 on.
GunPieces.Light = "FL_Light"
-- The piece it goes with. On a part with no motion of its own, a light on a slide, and on one that
-- moves on another: the cartridges in a cylinder that swings out.
GunPieces.On = "FL_On"
-- The attachment of a second motion, and how far that goes, in degrees: a cylinder turns with every
-- shot, and the handle of a bolt is lifted before the bolt can be drawn. It turns about this one's X.
GunPieces.Spin = "Spin"
GunPieces.Turned = "FL_Turned"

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
-- The attachment in a piece that says where a hand takes it. A bolt that has one has its handle on
-- it: it is drawn by that, and nothing holds it back when the magazine is empty.
GunPieces.Knob = "Knob"

-- Of a gun that is loaded shell by shell.
GunPieces.Pump = "Pump" -- the fore-end: the left hand is on it, and works it after a shot. The bolt goes with it
GunPieces.Shell = "Shell" -- one shell, lying in the mouth of the tube it is pushed into along its axis
-- The point under the gun where a hand brings it.
GunPieces.Port = "Port"

-- Of a revolver. It is cocked by the thumb after a shot, and the cylinder turns with that.
GunPieces.Cylinder = "Cylinder" -- swings out to the side about its axle; its second motion is one shot
GunPieces.Cartridges = "Cartridges" -- what is seen of those in it, fired or not
GunPieces.Rod = "Rod" -- throws them out, back along its axis
GunPieces.Loader = "Loader" -- a ring of new ones, lying where it has just been pushed in; its axis is the way out
-- Of a flare gun: the one in the chamber of its Barrels, and its axis is the way out.
GunPieces.Flare = "Flare"
-- Of a rifle worked by a lever: it swings down and forward about its pin, and takes the bolt back.
GunPieces.Lever = "Lever"
--[[ Of a crossbow: the bolt that lies on it, whose axis is the way out over the front. Its string and its
     limbs are there twice, drawn and shot, and one of each is seen (Weapon/Guns/Plays). ]]
GunPieces.Arrow = "Arrow"
GunPieces.String = "String"
GunPieces.StringShot = "StringShot"
GunPieces.Limbs = "Limbs"
GunPieces.LimbsShot = "LimbsShot"
-- Of a launcher: what it fires, lying in its muzzle. Its axis is the way out.
GunPieces.Rocket = "Rocket"
-- Of a gun with a belt: the lid over the tray, and the end of the belt, which comes with the box.
GunPieces.Cover = "Cover"
GunPieces.Belt = "Belt"
-- Of a flintlock: what its hammer strikes, and is thrown open by it.
GunPieces.Frizzen = "Frizzen"
--[[ Of the Lamplighter: a street lantern that hangs from its axle, the ring on the goose neck, and swings
     there (Weapon/Guns/Lantern). Its panes and the drop of fire in it go along with it, and the wheel
     of the valve is turned when the gas is let in. Its bottle is a Mag that is screwed in: the second
     motion of that is the turns it takes. ]]
GunPieces.Lantern = "Lantern"
GunPieces.Glass = "Glass"
GunPieces.Flame = "Flame"
GunPieces.Valve = "Valve"
--[[ Of the Fourth of July: a string of firecrackers that swings from its knot, and the spare rockets on
     its back, "Spare1" to "Spare3": the first is the last one that is left. What it fires is its Mag. ]]
GunPieces.Crackers = "Crackers"
GunPieces.Spare = "Spare"
GunPieces.Spares = 3
-- The points where what was fired leaves it: out of the side, and out of the open chambers.
GunPieces.Eject = "Eject"
GunPieces.Breech = "Breech"

--[[ The ones a hand brings and that are gone into the gun after that. Nobody sees them but in first
     person during a reload: on every other copy of the gun, in a hand, on the floor or in a shop
     window, a ring of six would stick out behind the cylinder. ]]
GunPieces.Brought = table.freeze({
	[GunPieces.Shell] = true,
	[GunPieces.Loader] = true,
	-- (On every other copy a crossbow is drawn, and what it looks like without is only in the way.)
	[GunPieces.StringShot] = true,
	[GunPieces.LimbsShot] = true,
})

return table.freeze(GunPieces)
