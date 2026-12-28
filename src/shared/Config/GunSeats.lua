--!strict
--[[
	GunSeats — where each part of the workbench sits on each gun.

	A script measures it on the guns' own meshes and somebody has looked at every one of them since
	(gunsmith/seats/make_seats.py). A number that looks wrong on a gun is put right there, in the table
	of what the eye decided, and the script writes this file again.

	Everything is in a gun's own space at its full size: barrel -Z, top +Y, right +X, and 0, 0, 0 the
	middle of the hand that holds it, which is where its Grip attachment is. A frame says where the part's
	own frame goes (Util/SmithPieces): a sight's is the middle of its foot, a suppressor's the middle of the
	end that is screwed on.

	── THE PLACES ──────────────────────────────────────────────────────────────
	A part has the place of its own name if there is one, and that of its kind otherwise:
	Sight, Muzzle, Vertical and Angled (the two front grips), Side (the laser and the light, which would be
	in the left hand under the barrel), Mag, Shells, Butt and Comb (behind and on top of the stock), and for
	everybody Charm and Plate, the strip with the gun's name.

	    at      the part's frame
	    hide    the gun's own pieces that come off for it
	    on      the piece it moves with: a slide, a lid, a magazine
	    base    a piece of rail that goes under it, `long` studs long: there is none on this gun.
	            (A cheek rest that has to be shorter than it was modeled says how long as well)
	    clamp   a ring round the barrel or the fore-end, with this radius. `at` is then the middle of the
	            ring, whose down is where the part hangs
	    eye     how far forward the point is that is held to the eye
	    wide, deep, high   what a part is stretched to that has to fit an edge
	    size    of a part that would be too large for this gun
]]

export type Seat = {
	at: CFrame,
	hide: { string }?,
	on: string?,
	base: string?,
	long: number?,
	clamp: number?,
	eye: number?,
	wide: number?,
	deep: number?,
	high: number?,
	size: number?,
}

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

-- One that does not lie straight: the twelve numbers of its frame.
local turned = CFrame.new

local GunSeats: { [string]: { [string]: Seat } } = {

	M4A1 = {
		Sight = { at = at(0, 0.765, -0.6), hide = { "Sight" }, base = "RailBase", long = 0.8, eye = -0.35 },
		Muzzle = { at = at(0, 0.585, -3.41), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.585, -1.82), clamp = 0.216 },
		Angled = { at = at(0, 0.585, -1.82), clamp = 0.216 },
		Side = { at = turned(0, 0.585, -2.12, 0, 1, 0, -1, 0, 0, 0, 0, 1), clamp = 0.216 },
		Mag = {
			at = turned(0, -0.679, -1.0791, 1, 0, 0, 0, 0.9523, -0.3051, 0, 0.3051, 0.9523),
			on = "Mag",
			wide = 0.184,
			deep = 0.4301,
		},
		Butt = {
			at = turned(0, 0.291, 1.2387, 1, 0, 0, 0, 0.9995, -0.0324, 0, 0.0324, 0.9995),
			wide = 0.254,
			high = 0.8404,
		},
		Comb = { at = at(0, 0.671, 0.595), long = 0.55, wide = 0.2286, high = 0.09 },
		Charm = { at = at(-0.141, 0.75, -1.05), size = 1.3 },
		Plate = { at = turned(-0.116, 0.5619, -0.27, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	HK416D = {
		Sight = { at = at(0, 0.828, -0.75), hide = { "Sight" }, eye = -0.53 },
		Muzzle = { at = at(0, 0.59, -2.72), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.377, -1.945), hide = { "Foregrip" } },
		Angled = { at = at(0, 0.377, -1.95), hide = { "Foregrip" } },
		Side = { at = turned(-0.188, 0.6, -2.2, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Mag = {
			at = turned(0, -0.6294, -1.0256, 1, 0, 0, 0, 0.9438, -0.3307, 0, 0.3307, 0.9438),
			on = "Mag",
			wide = 0.184,
			deep = 0.4151,
		},
		Butt = {
			at = turned(0, 0.3, 1.4298, 1, 0, 0, 0, 0.9996, -0.0293, 0, 0.0293, 0.9996),
			wide = 0.236,
			high = 0.8504,
		},
		Comb = { at = at(0, 0.66, 0.575), long = 0.55, wide = 0.2156, high = 0.09 },
		Charm = { at = at(-0.124, 0.6, -1.05), size = 1.3 },
		Plate = { at = turned(-0.116, 0.5686, -0.25, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	HK416A5 = {
		Sight = { at = at(0, 0.792, -0.55), hide = { "SightRear", "SightFront" }, eye = -0.362 },
		Muzzle = { at = at(0, 0.59, -3.307), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.412, -1.8) },
		Angled = { at = at(0, 0.412, -1.8) },
		Side = { at = turned(-0.172, 0.59, -2.12, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Mag = {
			at = turned(0, -0.516, -0.9461, 1, 0, 0, 0, 0.9592, -0.2828, 0, 0.2828, 0.9592),
			on = "Mag",
			wide = 0.18,
			deep = 0.4,
		},
		Butt = {
			at = turned(0, 0.369, 1.3638, 1, 0, 0, 0, 0.9996, 0.0278, 0, -0.0278, 0.9996),
			wide = 0.236,
			high = 0.7203,
		},
		Comb = { at = at(0, 0.67, 0.575), long = 0.55, wide = 0.2141, high = 0.09 },
		Charm = { at = at(-0.0881, 0.73, -0.97), size = 1.3 },
		Plate = { at = turned(-0.116, 0.5939, -0.29, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	HK417 = {
		Sight = { at = at(0, 0.794, -0.6), hide = { "Sight" }, eye = -0.35 },
		Muzzle = { at = at(0, 0.59, -3.575), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.402, -1.9) },
		Angled = { at = at(0, 0.402, -1.9) },
		Side = { at = turned(-0.176, 0.59, -2.3, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Mag = {
			at = turned(0, -0.3974, -1.0055, 1, 0, 0, 0, 0.9914, -0.1305, 0, 0.1305, 0.9914),
			on = "Mag",
			wide = 0.21,
			deep = 0.544,
		},
		Butt = {
			at = turned(0, 0.31, 1.4145, 1, 0, 0, 0, 0.9988, -0.048, 0, 0.048, 0.9988),
			wide = 0.24,
			high = 0.7709,
		},
		Comb = { at = at(0, 0.65, 0.595), long = 0.55, wide = 0.2244, high = 0.09 },
		Charm = { at = at(-0.1103, 0.7, -1), size = 1.3 },
		Plate = { at = turned(-0.12, 0.5727, -0.19, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	Mk18CQBR = {
		Sight = { at = at(0, 0.745, -0.55), hide = { "SightRear", "SightFront" }, eye = -0.335 },
		Muzzle = { at = at(0, 0.585, -2.63), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.441, -1.8) },
		Angled = { at = at(0, 0.441, -1.8) },
		Side = { at = turned(-0.18, 0.585, -2.25, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Mag = {
			at = turned(0, -0.5584, -1.0009, 1, 0, 0, 0, 0.9597, -0.2811, 0, 0.2811, 0.9597),
			on = "Mag",
			wide = 0.204,
			deep = 0.4474,
		},
		Butt = {
			at = turned(0, 0.282, 1.5394, 1, 0, 0, 0, 1, -0.002, 0, 0.002, 1),
			wide = 0.326,
			high = 0.77,
		},
		Comb = { at = at(0, 0.632, 0.585), long = 0.55, wide = 0.1998, high = 0.09 },
		Charm = { at = at(-0.1173, 0.65, -0.75), size = 1.3 },
		Plate = { at = turned(-0.116, 0.566, -0.29, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	AK12 = {
		Sight = { at = at(0, 0.778, -0.75), hide = { "SightRear" }, eye = -0.425 },
		Muzzle = { at = at(0, 0.511, -3.14), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.332, -2.05) },
		Angled = { at = at(0, 0.332, -2.05) },
		Side = { at = turned(-0.144, 0.6, -2.3, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Mag = {
			at = turned(0, -0.7708, -1.3049, 1, 0, 0, 0, 0.8305, -0.557, 0, 0.557, 0.8305),
			on = "Mag",
			wide = 0.178,
			deep = 0.5292,
		},
		Butt = {
			at = turned(0, 0.14, 1.5045, 1, 0, 0, 0, 0.9985, -0.0553, 0, 0.0553, 0.9985),
			wide = 0.188,
			high = 0.7712,
		},
		Comb = {
			at = turned(0, 0.5149, 0.92, 1, 0, 0, 0, 1, -0.0037, 0, 0.0037, 1),
			wide = 0.1935,
			high = 0.12,
		},
		Charm = { at = at(-0.1075, 0.6, -1.05), size = 1.3 },
		Plate = { at = turned(-0.1057, 0.5678, -0.19, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	AKM = {
		Sight = {
			at = at(0, 0.7138, -0.55),
			hide = { "SightRear" },
			base = "RailBase",
			long = 0.8,
			eye = -0.55,
		},
		Muzzle = { at = at(0, 0.511, -3.442), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.3653, -1.85), base = "RailBase", long = 0.55 },
		Angled = { at = at(0, 0.3653, -1.88), base = "RailBase", long = 0.55 },
		Side = {
			at = turned(-0.1201, 0.45, -1.98, 0, 1, 0, -1, 0, 0, 0, 0, 1),
			base = "RailBase",
			long = 0.42,
		},
		Mag = {
			at = turned(0, -0.5166, -1.4058, 1, 0, 0, 0, 0.5321, -0.8467, 0, 0.8467, 0.5321),
			on = "Mag",
			wide = 0.17,
			deep = 0.3922,
		},
		Butt = {
			at = turned(-0.0087, 0.2315, 1.5502, 1, 0, 0, 0, 1, -0.0008, 0, 0.0008, 1),
			wide = 0.2425,
			high = 0.59,
		},
		Comb = {
			at = turned(0, 0.5155, 1.16, 1, 0, 0, 0, 1, 0.0026, 0, -0.0026, 1),
			wide = 0.2196,
			high = 0.12,
		},
		Charm = { at = at(-0.0819, 0.7, -1), size = 1.3 },
		Plate = { at = turned(-0.1015, 0.5449, -0.27, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	M16A4 = {
		Sight = { at = at(0, 0.749, -0.6), hide = { "Sight" }, eye = -0.35 },
		Muzzle = { at = at(0, 0.585, -3.88), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.58, -2), clamp = 0.182 },
		Angled = { at = at(0, 0.58, -2), clamp = 0.182 },
		Side = { at = turned(0, 0.58, -2.5, 0, 1, 0, -1, 0, 0, 0, 0, 1), clamp = 0.182 },
		Mag = {
			at = turned(0, -0.5402, -1.0483, 1, 0, 0, 0, 0.9542, -0.2991, 0, 0.2991, 0.9542),
			on = "Mag",
			wide = 0.209,
			deep = 0.4079,
		},
		Butt = {
			at = turned(0, 0.309, 1.6802, 1, 0, 0, 0, 0.997, -0.0775, 0, 0.0775, 0.997),
			wide = 0.236,
			high = 0.7121,
		},
		Comb = { at = at(0, 0.625, 0.575), long = 0.55, wide = 0.2004, high = 0.09 },
		Charm = { at = at(-0.0862, 0.7, -1.05), size = 1.3 },
		Plate = { at = turned(-0.116, 0.5759, -0.33, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	MK11 = {
		Sight = { at = at(0, 0.773, -0.6), hide = { "SightRear", "SightFront" }, eye = -0.245 },
		Muzzle = { at = at(0, 0.585, -4.26) },
		Vertical = { at = at(0, 0.417, -2.05), base = "RailBase", long = 0.7 },
		Angled = { at = at(0, 0.417, -2.05), base = "RailBase", long = 0.7 },
		Side = { at = turned(-0.164, 0.59, -2.8, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Mag = { at = at(0, -0.392, -0.884), on = "Mag", wide = 0.215, deep = 0.535 },
		Butt = {
			at = turned(0, 0.2898, 1.9448, 1, 0, 0, 0, 0.995, -0.1, 0, 0.1, 0.995),
			wide = 0.236,
			high = 0.8543,
		},
		Comb = { at = at(0, 0.682, 0.587), long = 0.55, wide = 0.1894, high = 0.09 },
		Charm = { at = at(-0.1011, 0.7, -1), size = 1.3 },
		Plate = { at = turned(-0.12, 0.573, -0.07, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	ScopedMk18 = {
		Sight = { at = at(0, 0.789, -0.6), hide = { "SightRear", "SightFront" }, eye = -0.344 },
		Muzzle = { at = at(0, 0.585, -4.13), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.467, -2.05), base = "RailBase", long = 0.7 },
		Angled = { at = at(0, 0.467, -2.05), base = "RailBase", long = 0.7 },
		Side = { at = turned(-0.108, 0.6, -2.9, 0, 1, 0, -1, 0, 0, 0, 0, 1), base = "RailBase", long = 0.42 },
		Mag = {
			at = turned(0, -0.0804, -0.8066, 1, 0, 0, 0, 0.9848, -0.1736, 0, 0.1736, 0.9848),
			on = "Mag",
			wide = 0.208,
			deep = 0.551,
		},
		Butt = {
			at = turned(0, 0.4155, 1.4372, 1, 0, 0, 0, 0.9875, -0.1578, 0, 0.1578, 0.9875),
			wide = 0.2153,
			high = 0.5468,
		},
		Comb = { at = at(0, 0.68, 0.965), long = 0.55, wide = 0.2115, high = 0.09 },
		Charm = { at = at(-0.1796, 0.75, -1), size = 1.3 },
		Plate = { at = turned(-0.118, 0.5802, -0.19, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	M1AEBR = {
		Sight = { at = at(0, 0.9127, -1.85), hide = { "SightRear" }, eye = -0.9577 },
		Muzzle = { at = at(0, 0.7684, -3.97), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.4479, -2.3) },
		Angled = { at = at(0, 0.4479, -2.3) },
		Side = { at = turned(-0.185, 0.7, -2.8, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Mag = {
			at = turned(0, -0.201, -1.1482, 1, 0, 0, 0, 0.9976, -0.069, 0, 0.069, 0.9976),
			on = "Mag",
			wide = 0.146,
			deep = 0.5076,
		},
		Butt = {
			at = turned(0, 0.2669, 1.6971, 1, 0, 0, 0, 0.9996, 0.0288, 0, -0.0288, 0.9996),
			wide = 0.184,
			high = 0.8103,
		},
		Comb = {
			at = turned(0, 0.829, 1.07, 1, 0, 0, 0, 1, -0.0062, 0, 0.0062, 1),
			wide = 0.187,
			high = 0.08,
		},
		Charm = { at = at(-0.116, 0.7, -1.05), size = 1.3 },
		Plate = { at = turned(-0.126, 0.4608, -0.39, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	M24 = {
		Muzzle = { at = at(0, 0.697, -4.948) },
		Butt = {
			at = turned(0, 0.216, 1.4498, 1, 0, 0, 0, 1, 0.0038, 0, -0.0038, 1),
			wide = 0.256,
			high = 0.8,
		},
		Comb = {
			at = turned(0, 0.6206, 0.69, 1, 0, 0, 0, 0.9999, 0.013, 0, -0.013, 0.9999),
			wide = 0.2664,
			high = 0.12,
		},
		Charm = { at = at(-0.1743, 0.6, -1.05), size = 1.3 },
		Plate = { at = turned(-0.1327, 0.256, 0.43, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	UMP45 = {
		Sight = { at = at(0, 0.607, -0.55), hide = { "Sight" }, base = "RailBase", long = 0.8, eye = -0.2 },
		Muzzle = { at = at(0, 0.475, -2.245) },
		Vertical = { at = at(0, 0.172, -1.45), base = "RailBase", long = 0.7 },
		Angled = { at = at(0, 0.172, -1.45), base = "RailBase", long = 0.7 },
		Side = { at = turned(0, 0.475, -2.03, 0, 1, 0, -1, 0, 0, 0, 0, 1), clamp = 0.085 },
		Mag = {
			at = turned(0, -0.9849, -0.8594, 1, 0, 0, 0, 0.9962, -0.0869, 0, 0.0869, 0.9962),
			on = "Mag",
			wide = 0.189,
			deep = 0.273,
		},
		Charm = { at = at(-0.09, 0.66, 0.2), size = 0.9 },
		Plate = { at = turned(-0.142, 0.5, -0.42, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	AKS74U = {
		Sight = {
			at = at(0, 0.7108, -0.55),
			hide = { "SightRear" },
			base = "RailBase",
			long = 0.8,
			eye = -0.55,
		},
		Muzzle = { at = at(0, 0.511, -2.228), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.3505, -1.72), base = "RailBase", long = 0.45 },
		Angled = { at = at(0, 0.3505, -1.72), base = "RailBase", long = 0.45 },
		Side = {
			at = turned(-0.1216, 0.45, -1.75, 0, 1, 0, -1, 0, 0, 0, 0, 1),
			base = "RailBase",
			long = 0.42,
		},
		Mag = {
			at = turned(0, -0.6355, -1.2383, 1, 0, 0, 0, 0.8047, -0.5937, 0, 0.5937, 0.8047),
			on = "Mag",
			wide = 0.164,
			deep = 0.4221,
		},
		Butt = {
			at = turned(0, 0.1682, 1.5901, 1, 0, 0, 0, 0.9972, -0.0753, 0, 0.0753, 0.9972),
			wide = 0.112,
			high = 0.6117,
		},
		Charm = { at = at(-0.0819, 0.7, -1.05), size = 1.3 },
		Plate = { at = turned(-0.1015, 0.5068, -0.13, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	KrissVector = {
		Sight = { at = at(0, 0.541, -0.6), hide = { "SightRear", "SightFront" }, eye = -0.35 },
		Muzzle = { at = at(0, 0.222, -2.004), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.0985, -1.62) },
		Angled = { at = at(0, 0.0985, -1.6), size = 0.72 },
		Side = { at = turned(-0.12, 0.35, -1.6, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Mag = {
			at = turned(0, -1.121, -0.6775, 1, 0, 0, 0, 0.9556, 0.2945, 0, -0.2945, 0.9556),
			on = "Mag",
			wide = 0.18,
			deep = 0.2668,
		},
		Butt = {
			at = turned(0, -0.0611, 1.4967, 1, 0, 0, 0, 1, -0.0066, 0, 0.0066, 1),
			wide = 0.163,
			high = 0.69,
		},
		Comb = { at = at(0, 0.468, 0.605), long = 0.55, wide = 0.1584, high = 0.09 },
		Charm = { at = at(-0.144, 0.5, -1.1), size = 1.3 },
		Plate = { at = turned(-0.126, -0.1938, -0.71, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	MP7A1 = {
		Sight = { at = at(0, 0.786, -0.35), hide = { "SightRear", "SightFront" }, eye = 0.11 },
		Muzzle = { at = at(0, 0.465, -1.5), hide = { "Muzzle" } },
		Side = { at = turned(-0.158, 0.5, -1, 0, 1, 0, -1, 0, 0, 0, 0, 1), base = "RailBase", long = 0.42 },
		Mag = {
			at = turned(0, -0.6358, -0.1214, 1, 0, 0, 0, 0.9948, -0.1019, 0, 0.1019, 0.9948),
			on = "Mag",
			wide = 0.156,
			deep = 0.334,
		},
		Butt = { at = at(0, 0.286, 1.9468), wide = 0.2665, high = 0.73 },
		Charm = { at = at(-0.1374, 0.6, -0.5), size = 1.3 },
		Plate = { at = turned(-0.1565, 0.5729, 0.23, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	PPSh41 = {
		Mag = {
			at = turned(0, -0.3023, -1.4429, 1, 0, 0, 0, 0.9989, 0.0461, 0, -0.0461, 0.9989),
			on = "Mag",
			wide = 0.16,
			deep = 0.2884,
		},
		Butt = {
			at = turned(0, 0.069, 1.5424, 1, 0, 0, 0, 0.9951, -0.0984, 0, 0.0984, 0.9951),
			wide = 0.236,
			high = 0.7135,
		},
		Comb = {
			at = turned(0, 0.4703, 0.82, 1, 0, 0, 0, 0.9967, -0.0811, 0, 0.0811, 0.9967),
			wide = 0.2088,
			high = 0.12,
		},
		Charm = { at = at(-0.1105, 0.72, -1.05), size = 1 },
		Plate = { at = turned(-0.127, 0.462, -0.63, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	M249 = {
		Sight = { at = at(0, 1.067, -0.68), on = "Cover", eye = -0.088 },
		Muzzle = { at = at(0, 0.728, -3.7), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.362, -2.05), hide = { "Bipod" }, base = "RailBase", long = 0.7 },
		Angled = { at = at(0, 0.362, -2.05), hide = { "Bipod" }, base = "RailBase", long = 0.7 },
		Side = { at = turned(-0.226, 0.55, -2.4, 0, 1, 0, -1, 0, 0, 0, 0, 1), base = "RailBase", long = 0.42 },
		Mag = { at = at(0.0308, -0.284, -0.981), on = "Mag", wide = 0.3, deep = 0.5 },
		Butt = {
			at = turned(0, 0.4809, 1.8632, 1, 0, 0, 0, 0.998, -0.0639, 0, 0.0639, 0.998),
			wide = 0.236,
			high = 0.9519,
		},
		Charm = { at = at(-0.166, 0.72, 0.55), size = 1 },
		Plate = { at = turned(-0.16, 0.486, -0.3, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	M60E4 = {
		Sight = { at = at(0, 1.245, -0.05), hide = { "SightRear" }, on = "Cover", eye = -0.05 },
		Muzzle = { at = at(0, 0.632, -4.3), hide = { "Muzzle" } },
		Vertical = { at = at(0, 0.3763, -2.05) },
		Angled = { at = at(0, 0.3763, -2.05) },
		Side = { at = turned(-0.1618, 0.6, -2.6, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Mag = { at = at(-0.703, -0.152, -0.4648), on = "Mag", wide = 0.3, deep = 0.5 },
		Butt = {
			at = turned(0, 0.662, 1.9881, 1, 0, 0, 0, 0.9941, -0.1085, 0, 0.1085, 0.9941),
			wide = 0.232,
			high = 0.9758,
		},
		Charm = { at = at(-0.172, 0.85, 0.5), size = 1 },
		Plate = { at = turned(-0.154, 0.9352, 0.11, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	Shotgun = {
		Sight = { at = at(0, 0.842, -0.95), base = "RailBase", long = 0.6, eye = -0.7 },
		Muzzle = { at = at(0, 0.732, -4.658) },
		Side = { at = turned(-0.0778, 0.55, -3, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Shells = { at = at(-0.104, 0.6, -0.95) },
		Butt = {
			at = turned(0, 0.1394, 1.2884, 1, 0, 0, 0, 0.9997, -0.0254, 0, 0.0254, 0.9997),
			wide = 0.1983,
			high = 0.6402,
		},
		Comb = {
			at = turned(0, 0.5511, 0.65, 1, 0, 0, 0, 0.9821, -0.1883, 0, 0.1883, 0.9821),
			wide = 0.1455,
			high = 0.12,
		},
		Charm = { at = at(-0.116, 0.53, -1.2), size = 1.3 },
		Plate = { at = turned(-0.0924, 0.2994, 0.55, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	TacticalShotty = {
		Sight = { at = at(0, 0.7402, -0.7), hide = { "SightRear" }, eye = -0.6032 },
		Muzzle = { at = at(0, 0.6347, -4.1778) },
		Side = { at = turned(-0.0716, 0.45, -3.2, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Shells = { at = at(-0.0915, 0.5, -1) },
		Butt = {
			at = turned(0, 0.1051, 1.4856, 1, 0, 0, 0, 0.9909, -0.1349, 0, 0.1349, 0.9909),
			wide = 0.2062,
			high = 0.6661,
		},
		Comb = {
			at = turned(0, 0.4932, 0.66, 1, 0, 0, 0, 0.9957, -0.0925, 0, 0.0925, 0.9957),
			wide = 0.1726,
			high = 0.12,
		},
		Charm = { at = at(-0.1035, 0.4, -1.25), size = 1.3 },
		Plate = { at = turned(-0.0938, 0.2951, 0.75, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	M1014 = {
		Sight = { at = at(0, 0.7315, -1.05), hide = { "SightRear" }, eye = -0.8 },
		Muzzle = { at = at(0, 0.5972, -4.1363) },
		Side = { at = turned(-0.082, 0.4, -3, 0, 1, 0, -1, 0, 0, 0, 0, 1) },
		Shells = { at = at(-0.105, 0.5, -0.85) },
		Butt = {
			at = turned(0, 0.0158, 1.8143, 1, 0, 0, 0, 0.9921, -0.1255, 0, 0.1255, 0.9921),
			wide = 0.221,
			high = 0.7257,
		},
		Comb = {
			at = turned(0, 0.474, 0.65, 1, 0, 0, 0, 0.9947, -0.103, 0, 0.103, 0.9947),
			wide = 0.1836,
			high = 0.12,
		},
		Charm = { at = at(-0.117, 0.45, -1.15), size = 1.3 },
		Plate = { at = turned(-0.0945, 0.3758, 0.61, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	DAO12 = {
		Sight = { at = at(0, 0.652, -0.82), hide = { "Sight" }, base = "RailBase", long = 0.7, eye = -0.57 },
		Muzzle = { at = at(0, 0.429, -2.545), hide = { "Muzzle" } },
		Side = { at = turned(0, 0.429, -2.4, 0, 1, 0, -1, 0, 0, 0, 0, 1), clamp = 0.105 },
		Butt = {
			at = turned(0, 0.0745, 1.696, 1, 0, 0, 0, 0.9994, -0.0353, 0, 0.0353, 0.9994),
			wide = 0.204,
			high = 0.7204,
		},
		Charm = { at = at(-0.2069, 0.64, -0.22), size = 1 },
		Plate = { at = turned(-0.1111, 0.2568, 0.65, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	SawnOff = {
		Charm = { at = at(-0.1908, 0.27, -0.5), size = 0.8 },
		Plate = { at = turned(-0.2149, 0.24, -0.82, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.46, high = 0.1 },
	},
	M1911A1 = {
		Muzzle = { at = at(0, 0.385, -1.046), size = 0.85 },
		Mag = {
			at = turned(0, -0.3986, 0.0863, 1, 0, 0, 0, 0.9983, -0.0591, 0, 0.0591, 0.9983),
			on = "Mag",
			wide = 0.094,
			deep = 0.2744,
			size = 0.6,
		},
		Charm = { at = at(-0.0825, 0.25, -0.68), size = 0.72 },
		Plate = {
			at = turned(-0.0797, 0.38, -0.306, 0, 0, 1, 0, 1, 0, -1, 0, 0),
			on = "Slide",
			wide = 0.4,
			high = 0.085,
		},
	},
	M9 = {
		Sight = { at = at(0, 0.4867, -0.03), hide = { "SightRear" }, on = "Slide", eye = -0.03, size = 0.6 },
		Muzzle = { at = at(0, 0.4468, -1.1474), size = 0.7 },
		Mag = {
			at = turned(0, -0.333, 0.0043, 1, 0, 0, 0, 0.9985, 0.0551, 0, -0.0551, 0.9985),
			on = "Mag",
			wide = 0.1114,
			deep = 0.2851,
			size = 0.6,
		},
		Charm = { at = at(-0.0865, 0.2, -0.6), size = 0.72 },
		Plate = {
			at = turned(-0.0902, 0.3018, -0.4474, 0, 0, 1, 0, 1, 0, -1, 0, 0),
			wide = 0.4,
			high = 0.085,
		},
	},
	Glock18 = {
		Sight = { at = at(0, 0.4179, 0.05), hide = { "SightRear" }, on = "Slide", eye = 0.0786, size = 0.6 },
		Muzzle = { at = at(0, 0.3638, -0.846), hide = { "Muzzle" }, size = 0.85 },
		Side = { at = at(0, 0.2204, -0.73), size = 0.6 },
		Mag = { at = at(0, -0.2925, 0.1143), on = "Mag", wide = 0.16, deep = 0.3149, size = 0.6 },
		Charm = { at = at(-0.0971, 0.2, -0.5), size = 0.72 },
		Plate = {
			at = turned(-0.0785, 0.37, -0.2925, 0, 0, 1, 0, 1, 0, -1, 0, 0),
			on = "Slide",
			wide = 0.4,
			high = 0.085,
		},
	},
	Magnum357 = {
		Sight = {
			at = at(0, 0.6093, -0.42),
			hide = { "SightRear" },
			base = "RailBase",
			long = 0.42,
			eye = -0.3021,
			size = 0.6,
		},
		Muzzle = { at = at(0, 0.5093, -1.6253) },
		Charm = { at = at(-0.0736, 0.3, -0.72), size = 0.72 },
		Plate = { at = turned(-0.0642, 0.5, -1.36, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.42, high = 0.085 },
	},
	DualBerettas = {
		Charm = { at = at(-0.092, 0.24, -0.7), size = 0.72 },
		Plate = {
			at = turned(-0.0739, 0.3474, -0.3114, 0, 0, 1, 0, 1, 0, -1, 0, 0),
			on = "Slide",
			wide = 0.4,
			high = 0.085,
		},
	},
	FlareGun = {
		Charm = { at = at(-0.08, 0.2, -0.62), size = 0.72 },
		Plate = { at = turned(-0.072, 0.3, -0.62, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.4, high = 0.085 },
	},
	RPG7 = {
		Charm = { at = at(-0.2282, 0.6, -1), size = 1.3 },
		Plate = { at = turned(-0.225, 0.6697, -0.07, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	MAC10 = {
		Muzzle = { at = at(0, 0.405, -1.086), size = 1.25 },
		Suppressor = { at = at(0, 0.405, -0.881), size = 1.25 },
		Mag = { at = at(0, -1.017, -0.016), on = "Mag", wide = 0.18, deep = 0.25, size = 0.8 },
		Charm = { at = at(-0.1605, 0.26, -0.66), size = 0.9 },
		Plate = { at = turned(-0.159, 0.3, 0.18, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.5, high = 0.1 },
	},
	P90 = {
		Muzzle = { at = at(0, 0.3717, -1.1906), size = 1.12 },
		Side = {
			at = turned(-0.137, 0.385, -0.96, 0, 1, 0, -1, 0, 0, 0, 0, 1),
			base = "RailBase",
			long = 0.36,
		},
		Mag = {
			at = turned(0, 0.52, -1.116, 1, 0, 0, 0, 0, -1, 0, 1, 0),
			on = "Mag",
			wide = 0.29,
			deep = 0.22,
			size = 0.8,
		},
		Charm = { at = at(-0.1685, 0.3, -0.99), size = 1 },
		Plate = { at = turned(-0.1625, 0.3765, 0.37, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
	DesertEagle = {
		Sight = { at = at(0, 0.6091, -0.66), hide = { "SightRear" }, eye = -0.2818, size = 0.7 },
		Muzzle = { at = at(0, 0.507, -1.4518), size = 1.1 },
		Mag = { at = at(0, -0.4381, 0.052), on = "Mag", wide = 0.1714, deep = 0.3952, size = 0.6 },
		Charm = { at = at(-0.0991, 0.22, -0.98), size = 0.72 },
		Plate = {
			at = turned(-0.108, 0.4244, -0.3518, 0, 0, 1, 0, 1, 0, -1, 0, 0),
			on = "Slide",
			wide = 0.4,
			high = 0.085,
		},
	},
	LeverAction = {
		Butt = {
			at = turned(0, 0.3573, 1.4746, 1, 0, 0, 0, 0.9989, -0.0467, 0, 0.0467, 0.9989),
			wide = 0.2069,
			high = 0.6607,
		},
		Comb = {
			at = turned(0, 0.7607, 0.77, 1, 0, 0, 0, 0.9951, -0.0986, 0, 0.0986, 0.9951),
			long = 0.6,
			wide = 0.1558,
			high = 0.09,
		},
		Charm = { at = at(-0.108, 0.66, -1.3), size = 1.2 },
		Plate = { at = turned(-0.1042, 0.825, -2.47, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.1 },
	},
	Crossbow = {
		Sight = {
			at = at(0, 0.823, -0.6),
			hide = { "Sight" },
			base = "RailBase",
			long = 0.5,
			eye = -0.35,
			size = 1.25,
		},
		Scope = {
			at = at(0, 0.823, -0.46),
			hide = { "Sight" },
			base = "RailBase",
			long = 0.98,
			eye = -0.21,
			size = 1.25,
		},
		Butt = { at = turned(0, 0.24, 1.482, 1, 0, 0, 0, 1, 0.0015, 0, -0.0015, 1), wide = 0.23, high = 0.73 },
		Comb = {
			at = turned(0, 0.6109, 1.04, 1, 0, 0, 0, 0.9989, -0.0464, 0, 0.0464, 0.9989),
			wide = 0.2722,
			high = 0.09,
		},
		Charm = { at = at(-0.1475, 0.42, -1), size = 1.2 },
		Plate = { at = turned(-0.1206, 0.057, 0.87, 0, 0, 1, 0, 1, 0, -1, 0, 0), wide = 0.62, high = 0.13 },
	},
}

for _, seats in GunSeats do
	for _, seat in seats do
		if seat.hide then
			table.freeze(seat.hide)
		end
		table.freeze(seat)
	end
	table.freeze(seats)
end

return table.freeze(GunSeats)
