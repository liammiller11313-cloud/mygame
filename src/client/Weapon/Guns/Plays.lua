--!strict
--[[
	Plays — the guns that are loaded like no other, as scenes. Guns/Staged plays them.

	Every moment is a share: of the reload, or of `long` seconds after a shot. A track of a piece says
	how far it is, as a share of how far it goes. A hand goes from one place to the next, and stays
	where two keys in a row name the same one: with a piece that moves it goes along. The places are:

	  home      where it holds the gun
	  away      out of the picture
	  <piece>   where a hand takes that piece, wherever that is just now
	  <piece>+  the same with the piece all the way out
	  port      where a shell goes in
	  back      where the spare rockets are strapped on

	A string is taken in its middle, which is its hindmost point.

	A third thing in a key is so far beside the place, in the gun's own frame and in studs as it is
	drawn. How the gun is held is as in Guns/Magazine: how far from the hip (right, up, toward the eye),
	then its muzzle up, its muzzle to the left and its top to the left, in degrees.

	THE LEFT HAND DOES NEARLY ALL OF IT, on whichever side the thing is, because the right one is on the
	grip. The bolt of a rifle is the one thing it leaves that for.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GunPieces = require(ReplicatedStorage:WaitForChild("Shared").Util.GunPieces)

local LampFire = require(script.Parent.Parent.Parent.Effects.LampFire)

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local Plays = {}

export type Carry = {
	piece: string,
	from: number,
	to: number,
	-- What comes along with it, in the same way.
	with: string?,
	-- How it is turned in the hand (degrees), and when that comes to an end; or begins, for one that is taken away.
	tilt: Vector3?,
	leans: { number }?,
	leaves: boolean?,
	-- It is let go at the end of it, and falls.
	drops: boolean?,
}

-- One after the other, as many as were missing: the shares are those of the time each of them takes.
export type Each = {
	piece: string,
	from: number,
	to: number,
	most: number,
	left: { { any } },
	first: { { any } }?,
	-- When the hand has it, when it lets go of it and pushes, and when it is in.
	has: number,
	lets: number,
	gone: number,
	tilt: Vector3?,
}

export type Scene = {
	long: number?,
	pose: { { number } }?,
	-- A push the gun takes: its moment, how long it lasts, and how far it goes, as in a pose.
	pushes: { { number } }?,
	pieces: { [string]: { { number } } }?,
	spins: { [string]: { { number } } }?,
	left: { { any } }?,
	right: { { any } }?,
	carries: { Carry }?,
	each: Each?,
	-- When a piece can be seen. One that is not named here can.
	seen: { [string]: { { number } } }?,
	says: { { any } }?,
}

export type Play = {
	reload: Scene?,
	-- Another one for a gun nothing is left in, and what is done after a shot.
	empty: Scene?,
	shot: Scene?,
	-- The share of the reload that is its end, on a gun loaded in steps.
	tail: number?,
	-- What the left hand brings, on a gun that is held in one: its arm is built round that.
	brings: string?,
	-- The piece with the chambers what was fired falls out of, and how far from their middle, as a share of it.
	chambers: string?,
	ring: number?,
	-- What only a reload shows, and what is only there while something is loaded.
	hidden: { string }?,
	loaded: { [string]: boolean }?,
	-- And what is only there while nothing is, each in the place of another that then is not.
	spent: { [string]: string }?,
	-- When the thumb has the hammer back after a shot, in seconds, if that is not the usual.
	thumb: { number }?,
	-- What it fires leaves a case in it: nothing flies out with the shot.
	keeps: boolean?,
}

local FOREVER = 9
local P = GunPieces

--[[ The cylinder comes out to the side, the muzzle goes up and the rod throws out what was fired. It
     stays up while a ring of six is pushed in at once, from below: with the muzzle down both hands are
     before the gun. The cylinder is shut by turning the gun back over. ]]
local REVOLVER: Play = {
	brings = P.Loader,
	chambers = P.Cylinder,
	ring = 0.6,
	keeps = true,
	hidden = { P.Loader },
	reload = {
		pose = {
			{ 0, 0, 0, 0, 0, 0, 0 },
			{ 0.1, -0.24, 0.24, 0.02, 22, 10, -38 },
			{ 0.17, -0.25, 0.25, 0.02, 30, 10, -34 },
			{ 0.25, -0.24, 0.13, 0.05, 52, 4, -24 },
			{ 0.31, -0.24, 0.13, 0.05, 52, 4, -24 },
			{ 0.42, -0.26, 0.2, 0.06, 32, 4, -28 },
			{ 0.65, -0.26, 0.19, 0.06, 30, 4, -28 },
			{ 0.74, -0.18, 0.2, 0.04, 20, 6, -18 },
			{ 0.8, -0.14, 0.15, 0.01, 10, 5, 12 },
			{ 0.9, -0.05, 0.05, 0, 5, 2, 0 },
			{ 1, 0, 0, 0, 0, 0, 0 },
		},
		pushes = {
			{ 0.265, 0.07, 0, 0, 0.02, 5, 0, 0 },
			{ 0.605, 0.08, 0, -0.03, -0.01, -4, 0, 2 },
			{ 0.76, 0.1, 0.02, 0.01, 0, 3, 0, 6 },
		},
		pieces = {
			[P.Cylinder] = { { 0, 0 }, { 0.09, 0 }, { 0.16, 1 }, { 0.705, 1 }, { 0.765, 0 } },
			[P.Rod] = { { 0, 0 }, { 0.245, 0 }, { 0.275, 1 }, { 0.32, 0 } },
			[P.Hammer] = { { 0, 0 }, { 0.83, 0 }, { 0.89, 1 } },
		},
		left = {
			{ 0, "away" },
			{ 0.03, "away" },
			{ 0.12, P.Cylinder },
			{ 0.19, P.Cylinder },
			{ 0.24, P.Rod },
			{ 0.31, P.Rod },
			{ 0.41, "away" },
			{ 0.43, "away" },
			{ 0.55, P.Loader .. "+" },
			{ 0.61, P.Loader },
			{ 0.645, P.Loader },
			{ 0.7, P.Cylinder },
			{ 0.77, P.Cylinder },
			{ 0.86, "away" },
		},
		carries = {
			{
				piece = P.Loader,
				with = P.Cartridges,
				from = 0.43,
				to = 0.61,
				tilt = V(24, -28, 10),
				leans = { 0.43, 0.55 },
			},
			{ piece = P.Loader, from = 0.61, to = 0.65, drops = true },
		},
		seen = {
			[P.Loader] = { { 0.43, 0.65 } },
			[P.Cartridges] = { { 0, 0.268 }, { 0.43, FOREVER } },
		},
		says = {
			{ 0.265, "Hulls" },
			{ 0.605, "Shells" },
			{ 0.76, "Shut" },
			{ 0.89, "Cocked" },
		},
	},
}

--[[ The barrel tips down, the case drops out of it, one new one goes in by hand, and it is snapped shut.
     For the new one the gun looks to the right: straight ahead the arm that brings it lies over all of it. ]]
local FLARE: Play = {
	tail = 0.1,
	brings = P.Flare,
	chambers = P.Barrels,
	ring = 0,
	keeps = true,
	reload = {
		pose = {
			{ 0, 0, 0, 0, 0, 0, 0 },
			{ 0.07, -0.2, 0.2, 0.04, 14, 12, -16 },
			{ 0.14, -0.23, 0.26, 0.05, 44, 12, -18 },
			{ 0.2, -0.23, 0.26, 0.05, 44, 12, -18 },
			{ 0.32, -0.12, 0.3, 0.1, 22, -30, 8 },
			{ 0.62, -0.12, 0.29, 0.1, 20, -30, 8 },
			{ 0.71, -0.14, 0.18, 0.04, 14, 0, 0 },
			{ 0.8, -0.09, 0.09, 0.02, 7, 5, -4 },
			{ 1, 0, 0, 0, 0, 0, 0 },
		},
		pushes = {
			{ 0.115, 0.06, 0, -0.02, 0.01, -4, 0, 0 },
			{ 0.545, 0.06, 0, -0.01, 0.02, 3, 0, 0 },
			{ 0.715, 0.07, 0, 0.03, 0, 6, 0, 2 },
		},
		pieces = {
			[P.Barrels] = { { 0, 0 }, { 0.05, 0 }, { 0.12, 1 }, { 0.67, 1 }, { 0.72, 0 } },
			[P.Hammer] = { { 0, 0 }, { 0.84, 0 }, { 0.9, 1 } },
		},
		left = {
			{ 0, "away" },
			{ 0.28, "away" },
			{ 0.46, P.Flare .. "+" },
			{ 0.55, P.Flare },
			{ 0.58, P.Flare },
			{ 0.65, P.Barrels },
			{ 0.73, P.Barrels },
			{ 0.83, "away" },
		},
		carries = {
			{ piece = P.Flare, from = 0.28, to = 0.55, tilt = V(34, -20, 0), leans = { 0.28, 0.46 } },
		},
		seen = { [P.Flare] = { { 0, 0.152 }, { 0.28, FOREVER } } },
		says = { { 0.15, "Hulls" }, { 0.55, "Shells" }, { 0.72, "Shut" }, { 0.9, "Cocked" } },
	},
}

-- The tube comes back and its muzzle in, and what it fires is pushed into that from the front.
local LAUNCHER: Play = {
	keeps = true,
	loaded = { [P.Rocket] = true },
	reload = {
		pose = {
			{ 0, 0, 0, 0, 0, 0, 0 },
			{ 0.12, -0.12, -0.06, 0.34, 12, 20, -12 },
			{ 0.28, -0.16, -0.1, 0.46, 8, 26, -16 },
			{ 0.62, -0.16, -0.12, 0.44, 7, 26, -16 },
			{ 0.76, -0.08, -0.04, 0.2, 5, 12, -8 },
			{ 0.9, -0.02, 0, 0.04, 3, 2, -2 },
			{ 1, 0, 0, 0, 0, 0, 0 },
		},
		pushes = {
			{ 0.585, 0.09, 0, 0, 0.09, -2, 0, 0 },
			{ 0.65, 0.08, 0, 0, 0.03, 0, 0, -5 },
			{ 0.88, 0.07, 0, -0.01, 0, 1.5, 0, 0 },
		},
		pieces = { [P.Hammer] = { { 0, 0 }, { 0.84, 0 }, { 0.89, 1 } } },
		left = {
			{ 0, "home" },
			{ 0.04, "home" },
			{ 0.16, "away" },
			{ 0.24, "away" },
			{ 0.46, P.Rocket .. "+" },
			{ 0.595, P.Rocket },
			{ 0.68, P.Rocket },
			{ 0.82, "home" },
		},
		carries = {
			{ piece = P.Rocket, from = 0.24, to = 0.595, tilt = V(26, 24, 0), leans = { 0.24, 0.45 } },
		},
		seen = { [P.Rocket] = { { 0.24, FOREVER } } },
		says = { { 0.59, "MagIn" }, { 0.89, "Cocked" } },
	},
}

--[[ The lid is thrown open, the box goes and another one comes with the end of its belt hanging out,
     that is laid over the tray, the lid is slammed on it, and the handle is drawn. ]]
local function belt(taken: { { number } }): Scene
	return {
		pose = {
			{ 0, 0, 0, 0, 0, 0, 0 },
			{ 0.07, -0.14, 0.06, 0.1, 6, 8, 14 },
			{ 0.17, -0.16, 0.08, 0.12, 8, 9, 12 },
			{ 0.24, -0.16, 0.16, 0.12, 9, 12, -14 },
			{ 0.55, -0.17, 0.15, 0.12, 8, 12, -15 },
			{ 0.62, -0.16, 0.09, 0.12, 7, 9, 10 },
			{ 0.74, -0.15, 0.07, 0.11, 6, 8, 12 },
			{ 0.84, -0.07, 0.03, 0.05, 5, 4, 2 },
			{ 0.92, -0.05, 0.02, 0.05, 4, 3, 0 },
			{ 1, 0, 0, 0, 0, 0, 0 },
		},
		pushes = {
			{ 0.255, 0.04, 0, -0.02, 0, -1.5, 0, -2 },
			{ 0.535, 0.05, 0, 0.05, 0.01, 3, 0, 3 },
			{ 0.725, 0.05, 0, -0.06, 0, -3, 0, -3 },
			{ 0.88, 0.05, 0, 0, 0.05, 2, 0, 0 },
			{ 0.92, 0.05, 0, 0, -0.04, -2, 0, 0 },
		},
		pieces = {
			[P.Cover] = { { 0, 0 }, { 0.1, 0 }, { 0.16, 1 }, { 0.695, 1 }, { 0.73, 0 } },
			[P.Belt] = { { 0, 0 }, { 0.17, 0 }, { 0.21, 1 }, { 0.61, 1 }, { 0.665, 0 } },
			[P.Charge] = { { 0, 0 }, { 0.84, 0 }, { 0.9, 1 }, { 0.92, 0 } },
		},
		left = {
			{ 0, "home" },
			{ 0.09, P.Cover },
			{ 0.17, P.Cover },
			{ 0.23, P.Magazine },
			{ 0.25, P.Magazine },
			{ 0.285, P.Magazine .. "+" },
			{ 0.36, "away" },
			{ 0.4, "away" },
			{ 0.5, P.Magazine .. "+" },
			{ 0.54, P.Magazine },
			{ 0.565, P.Magazine },
			{ 0.61, P.Belt },
			{ 0.67, P.Belt },
			{ 0.7, P.Cover },
			{ 0.745, P.Cover },
			{ 0.83, P.Charge },
			{ 0.91, P.Charge },
			{ 0.99, "home" },
		},
		carries = {
			{
				piece = P.Magazine,
				from = 0.25,
				to = 0.36,
				tilt = V(-8, 0, 24),
				leans = { 0.28, 0.36 },
				leaves = true,
			},
			{ piece = P.Magazine, from = 0.4, to = 0.54, tilt = V(-10, 0, 26), leans = { 0.4, 0.51 } },
		},
		seen = { [P.Magazine] = { { 0, 0.36 }, { 0.4, FOREVER } }, [P.Belt] = taken },
		says = { { 0.16, "Open" }, { 0.54, "MagIn" }, { 0.73, "Shut" }, { 0.92, "Rack" } },
	}
end
local BELT: Play = {
	loaded = { [P.Belt] = true },
	reload = belt({ { 0, 0.36 }, { 0.4, FOREVER } }),
	empty = belt({ { 0.4, FOREVER } }),
}

--[[ The right hand lifts the handle, draws the bolt back, what was fired flies out, and all of it the
     other way. For a reload the bolt stands open while the left one presses the rounds in, and the
     right one is back on the grip meanwhile: held there it was right before the eye. ]]
local BOLT: Play = {
	keeps = true,
	hidden = { P.Shell },
	shot = {
		long = 1.02,
		spins = { [P.Bolt] = { { 0, 0 }, { 0.3, 0 }, { 0.39, 1 }, { 0.69, 1 }, { 0.78, 0 } } },
		pieces = { [P.Bolt] = { { 0, 0 }, { 0.38, 0 }, { 0.5, 1 }, { 0.55, 1 }, { 0.69, 0 } } },
		right = { { 0, "home" }, { 0.14, "home" }, { 0.29, P.Bolt }, { 0.79, P.Bolt }, { 0.96, "home" } },
		says = { { 0.33, "Rack" }, { 0.48, "Hull" } },
	},
	reload = {
		pose = {
			{ 0, 0, 0, 0, 0, 0, 0 },
			{ 0.1, -0.12, 0.08, 0.1, 4, 6, 14 },
			{ 0.2, -0.16, 0.12, 0.13, 6, 9, 20 },
			{ 0.74, -0.16, 0.11, 0.13, 6, 9, 20 },
			{ 0.88, -0.06, 0.04, 0.06, 3, 3, 6 },
			{ 1, 0, 0, 0, 0, 0, 0 },
		},
		pushes = {
			{ 0.15, 0.06, 0, 0, 0.04, 1, 0, 0 },
			{ 0.82, 0.06, 0, 0, -0.04, -1.5, 0, 0 },
		},
		spins = { [P.Bolt] = { { 0, 0 }, { 0.07, 0 }, { 0.1, 1 }, { 0.84, 1 }, { 0.88, 0 } } },
		pieces = { [P.Bolt] = { { 0, 0 }, { 0.1, 0 }, { 0.16, 1 }, { 0.77, 1 }, { 0.84, 0 } } },
		right = {
			{ 0, "home" },
			{ 0.02, "home" },
			{ 0.07, P.Bolt },
			{ 0.17, P.Bolt },
			{ 0.25, "home" },
			{ 0.68, "home" },
			{ 0.76, P.Bolt },
			{ 0.89, P.Bolt },
			{ 0.98, "home" },
		},
		left = {
			{ 0, "home" },
			{ 0.08, "home" },
			{ 0.22, "port", V(-0.12, 0.1, 0.12) },
			{ 0.74, "port", V(-0.12, 0.1, 0.12) },
			{ 0.88, "home" },
		},
		each = {
			piece = P.Shell,
			from = 0.22,
			to = 0.74,
			most = 5,
			has = 0.08,
			lets = 0.6,
			gone = 0.84,
			tilt = V(18, 0, 24),
			left = {
				{ 0, "port", V(-0.12, 0.1, 0.12) },
				{ 0.08, "port", V(-0.12, 0.12, 0.12) },
				{ 0.6, P.Shell },
				{ 0.84, P.Shell },
				{ 1, "port", V(-0.12, 0.1, 0.12) },
			},
		},
		-- (What was fired last flies out here if nobody has worked the bolt since.)
		says = { { 0.1, "Rack" }, { 0.16, "Hull" }, { 0.84, "Shut" } },
	},
}

-- It is not loaded in this game: eight balls and no more. The lock is what there is to see.
local FLINTLOCK: Play = { keeps = true, thumb = { 0.5, 0.72 } }

--[[ What it fires is gone, its string hangs before it and its limbs are open. The muzzle goes down, the left hand
     takes the string back until it is caught, and then brings a bolt and draws that back along the
     rail until it lies against it. The right one never leaves the grip. ]]
local CROSSBOW: Play = {
	keeps = true,
	loaded = { [P.Arrow] = true, [P.String] = true, [P.Limbs] = true },
	spent = { [P.StringShot] = P.String, [P.LimbsShot] = P.Limbs },
	reload = {
		pose = {
			{ 0, 0, 0, 0, 0, 0, 0 },
			{ 0.12, -0.16, 0.1, 0.1, -12, 10, 6 },
			{ 0.38, -0.18, 0.12, 0.16, -14, 10, 8 },
			{ 0.52, -0.18, 0.1, 0.12, 4, 14, -8 },
			{ 0.82, -0.18, 0.1, 0.12, 5, 14, -8 },
			{ 0.92, -0.05, 0.03, 0.03, 3, 4, -2 },
			{ 1, 0, 0, 0, 0, 0, 0 },
		},
		pushes = {
			{ 0.17, 0.12, 0, -0.03, -0.03, -2, 0, 0 },
			{ 0.35, 0.08, 0, 0.02, 0.05, 3, 0, 0 },
			{ 0.79, 0.07, 0, 0, 0.04, 1, 0, -2 },
		},
		left = {
			{ 0, "home" },
			{ 0.03, "home" },
			{ 0.16, P.StringShot },
			{ 0.19, P.StringShot },
			{ 0.35, P.String },
			{ 0.38, P.String },
			{ 0.5, "away" },
			{ 0.54, "away" },
			{ 0.68, P.Arrow .. "+" },
			{ 0.8, P.Arrow },
			{ 0.83, P.Arrow },
			{ 0.95, "home" },
		},
		carries = {
			{ piece = P.Arrow, from = 0.54, to = 0.8, tilt = V(22, 20, 0), leans = { 0.54, 0.68 } },
		},
		seen = {
			-- (They change places halfway, under the hand that draws them.)
			[P.StringShot] = { { 0, 0.27 } },
			[P.LimbsShot] = { { 0, 0.27 } },
			[P.String] = { { 0.27, FOREVER } },
			[P.Limbs] = { { 0.27, FOREVER } },
			[P.Arrow] = { { 0.54, FOREVER } },
		},
		says = { { 0.35, "Cocked" }, { 0.8, "MagIn" } },
	},
}

--[[ The copper bottle is turned out of the block and let go of, and the lantern dies with it; another one is
     brought and turned in, the wheel on top opens the gas, and the lantern lights with a pop. The left hand
     does all of it, and the gun is laid over so that its underside looks at whoever holds it. ]]
local LAMP: Play = {
	keeps = true,
	reload = {
		pose = {
			{ 0, 0, 0, 0, 0, 0, 0 },
			{ 0.08, -0.12, 0.12, 0.08, 6, 6, -14 },
			{ 0.17, -0.16, 0.22, 0.12, 12, 8, -26 },
			{ 0.32, -0.16, 0.23, 0.12, 13, 8, -26 },
			{ 0.52, -0.16, 0.24, 0.12, 13, 8, -27 },
			{ 0.75, -0.16, 0.22, 0.12, 11, 8, -24 },
			{ 0.84, -0.12, 0.06, 0.08, 2, 6, 6 },
			{ 0.92, -0.08, 0.03, 0.05, 2, 4, 4 },
			{ 1, 0, 0, 0, 0, 0, 0 },
		},
		pushes = {
			{ 0.075, 0.05, 0, 0, 0, 0, 0, -3 },
			{ 0.125, 0.05, 0, 0, 0, 0, 0, -3 },
			{ 0.2, 0.08, 0, 0.03, 0, 1.5, 0, 0 },
			{ 0.55, 0.06, 0, 0.03, 0, 2, 0, 0 },
			{ 0.62, 0.05, 0, 0, 0, 0, 0, 3 },
			{ 0.69, 0.05, 0, 0, 0, 0, 0, 3 },
			{ LampFire.LIT, 0.07, 0, 0.01, 0.05, 2, 0, 0 },
		},
		pieces = {
			-- (Out as far as its thread is, and that much is gone again with the one that is let go.)
			[P.Magazine] = {
				{ 0, 0 },
				{ 0.06, 0 },
				{ 0.18, 0.16 },
				{ 0.3, 0.16 },
				{ 0.36, 0 },
				{ 0.42, 0.16 },
				{ 0.56, 0.16 },
				{ 0.74, 0 },
			},
			-- Shut before the bottle goes, and opened again once the other one is in.
			[P.Valve] = { { 0, 0 }, { 0.8, 0 }, { 0.89, 1 }, { 0.99, 1 }, { 1, 0 } },
		},
		spins = {
			[P.Magazine] = {
				{ 0, 0 },
				{ 0.055, 0 },
				{ 0.18, 1 },
				{ 0.32, 1 },
				{ 0.36, 0 },
				{ 0.42, 1 },
				{ 0.565, 1 },
				{ 0.75, 0 },
			},
		},
		left = {
			{ 0, "home" },
			{ 0.05, P.Magazine },
			{ 0.09, P.Magazine, V(0.03, 0, 0) },
			{ 0.11, P.Magazine, V(-0.03, 0, 0.02) },
			{ 0.17, P.Magazine },
			{ 0.19, P.Magazine },
			{ 0.25, P.Magazine .. "+" },
			{ 0.33, "away" },
			{ 0.4, "away" },
			{ 0.5, P.Magazine .. "+" },
			{ 0.555, P.Magazine },
			{ 0.61, P.Magazine, V(-0.03, 0, 0) },
			{ 0.64, P.Magazine, V(0.03, 0, 0.02) },
			{ 0.7, P.Magazine, V(-0.03, 0, 0) },
			{ 0.745, P.Magazine },
			-- (From the side: over the wheel the arm would hide all of it.)
			{ 0.81, P.Valve, V(-0.14, -0.05, 0.03) },
			{ 0.89, P.Valve, V(-0.12, -0.03, -0.05) },
			{ 0.98, "home" },
		},
		carries = {
			{
				piece = P.Magazine,
				from = 0.19,
				to = 0.255,
				tilt = V(-6, 0, 12),
				leans = { 0.2, 0.25 },
				leaves = true,
				drops = true,
			},
			{ piece = P.Magazine, from = 0.41, to = 0.555, tilt = V(-12, 0, 24), leans = { 0.42, 0.52 } },
		},
		seen = { [P.Magazine] = { { 0, 0.255 }, { 0.41, FOREVER } } },
		says = {
			{ 0.15, "Unscrewed" },
			{ 0.56, "MagIn" },
			{ 0.83, "Gas" },
			{ LampFire.LIT, "Lit" },
		},
	},
}

--[[ One of the small rockets is pulled off the back, down out of the picture, and comes up again before the
     mouth of the tube, where it is pushed in until only its red cone looks out. First the back of the tube
     comes round to the hand, and then the mouth. ]]
local PORCH: Play = {
	keeps = true,
	loaded = { [P.Magazine] = true },
	reload = {
		pose = {
			{ 0, 0, 0, 0, 0, 0, 0 },
			{ 0.11, -0.3, 0.1, -0.24, 3, -36, 8 },
			{ 0.2, -0.32, 0.11, -0.24, 3, -38, 8 },
			{ 0.4, -0.12, -0.32, 0.76, 2, 23, -14 },
			{ 0.54, -0.14, -0.29, 0.72, 3, 23, -14 },
			{ 0.64, -0.16, -0.18, 0.52, 5, 24, -14 },
			{ 0.77, -0.08, -0.04, 0.2, 5, 12, -8 },
			{ 0.9, -0.02, 0, 0.04, 3, 2, -2 },
			{ 1, 0, 0, 0, 0, 0, 0 },
		},
		pushes = {
			{ 0.19, 0.07, 0.02, -0.02, 0, 0, -3, 3 },
			{ 0.58, 0.1, 0, 0, 0.1, -2, 0, 0 },
			{ 0.66, 0.08, 0, 0, 0.03, 0, 0, -4 },
		},
		left = {
			{ 0, "home" },
			{ 0.02, "home" },
			{ 0.13, "back" },
			{ 0.19, "back" },
			{ 0.31, "away" },
			{ 0.36, "away" },
			{ 0.49, P.Magazine .. "+" },
			{ 0.59, P.Magazine },
			{ 0.68, P.Magazine },
			{ 0.82, "home" },
		},
		carries = {
			{
				piece = P.Spare,
				from = 0.19,
				to = 0.32,
				tilt = V(-30, 20, 0),
				leans = { 0.19, 0.3 },
				leaves = true,
			},
			{ piece = P.Magazine, from = 0.36, to = 0.59, tilt = V(30, 26, 0), leans = { 0.36, 0.48 } },
		},
		seen = { [P.Magazine] = { { 0.36, FOREVER } } },
		says = { { 0.19, "Taken" }, { 0.585, "MagIn" } },
	},
}

--[[ Which of them a gun is, by the pieces it has: `has` names those, and with a tilde behind it those
     with a second motion. Nil for a gun that is loaded like others. ]]
function Plays.of(has: { [string]: any }): Play?
	if has[P.Lantern] then
		return LAMP
	elseif has[P.Crackers] then
		return PORCH
	elseif has[P.Cylinder] then
		return REVOLVER
	elseif has[P.Flare] then
		return FLARE
	elseif has[P.Rocket] then
		return LAUNCHER
	elseif has[P.Arrow] then
		return CROSSBOW
	elseif has[P.Cover] or has[P.Belt] then
		return BELT
	elseif has[P.Bolt .. "~"] then
		return BOLT
	elseif has[P.Frizzen] then
		return FLINTLOCK
	end
	return nil
end

-- For the checks.
Plays.All = table.freeze({
	Revolver = REVOLVER,
	Flare = FLARE,
	Launcher = LAUNCHER,
	Crossbow = CROSSBOW,
	Lamplighter = LAMP,
	FourthOfJuly = PORCH,
	Belt = BELT,
	Bolt = BOLT,
	Flintlock = FLINTLOCK,
})

return Plays
