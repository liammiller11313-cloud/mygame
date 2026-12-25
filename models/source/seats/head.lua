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
