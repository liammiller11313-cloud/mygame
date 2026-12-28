--!nonstrict
--[[
	InfectedPoses — how each special infected moves: one file of numbers a kind.

	A file here, named as in Enums.Infected and returning one table, is all it takes: the server and every screen pose
	that kind by it from then on (Util/InfectedPose, Infected/InfectedPoser,
	Effects/SpecialPoseController). A kind without one moves by its clips, as before. A file
	with a mistake in it is named in the Output with the place, and counts as none.

	── THE POSE ────────────────────────────────────────────────────────────────
	    { trunk = { -20, 0, 0 }, elbowR = 90, footL = { 0, 0, -0.8 } }

	Angles are degrees about x, y and z in the axes of the part the joint hangs from. About x a
	limb comes forward and the trunk or head goes BACK (a bow is minus), about y it turns left,
	about z a right limb goes out, a left one in, and the trunk tips to its left.
	Lengths are in units: half the height of the hips, one stud on a plain body. x is to its
	right, y up, z BACK.

	  hips                 the middle of the hips, from where they are at rest
	  trunk waist neck     the hips and all above them; the chest on them; the head
	  shoulderR elbowR wristR   an arm. The elbow is a bend, 0 is straight
	  reachR handR poleR   0 to 1, how far the arm goes to a point instead of by its shoulder;
	                       the point, for the middle of the fist, in STUDS from the floor under
	                       the root, because what it reaches for has its own size; and which way
	                       the elbow points
	  footR turnR          where the foot stands, from where it does at rest, and how it is
	                       turned (x: minus is on its toes). The legs follow by themselves
	  loose hipR kneeR     0 to 1, how far the legs hang by their hips instead: in the air
	  ... and the same with L. `r6_hips = ...` stands in for `hips` on a body of six parts.

	── THE FILE ────────────────────────────────────────────────────────────────
	  big = true           it is written for a big RIGHT arm, and mirrored for a body whose left
	                       one is bigger. mirror = "seed" mirrors every second body instead
	  stance = pose        how it stands, and what every key below starts from
	  layers = { { field, axis, amount, times a second, phase =, shakes =, walks = } }
	                       what never stops, on top: breathing. It fades as the body walks,
	                       unless it `walks`. `shakes`: not with Reduce Motion
	  look = { every, turn, nod, trunk }   looks about: seconds, degrees, degrees, and the
	                       share of the turn the chest takes
	  turning = { waist, neck, lean, most, steps, hands }   for each degree a second it turns, the
	                       degrees its chest and head go ahead and it leans in; steps for each
	                       radian on the spot; `hands`: a hand it stands on is lifted and put
	                       down as the feet are, turning on the spot and coming to a stop
	  lag = { trunk, most }   degrees the trunk hangs behind, for each stud a second gained
	  walk, run, gaits = { charge = ... }
	  acts = { windup = ..., ... }

	── A WALK ──────────────────────────────────────────────────────────────────
	  { stride = 7, speed = 22, least = 0.6, from =, full =, feet =, keys =, steps = }

	It goes round once for every `stride` units of ground, never by time, so a foot that stands
	stays where it is. Slower than `speed` studs a second the strides get shorter, down to the
	share `least`. A run comes in from the speed `from` and is all of it at `full`.
	  feet  { R = { down = 0.4, up = 0.8, lift =, out =, ahead =, heel =, toe = }, L = ... }
	        the shares of the stride at which the foot lands and leaves. Where it is in between
	        is worked out; do not write footR or footL into a walk's keys
	  keys  { { at = 0, pose = { ... } }, { at = 0.5, ... } }   the rest of the body, round and round
	  back = true   it goes backwards or to a side and looks ahead: the feet go the way the
	        body does. Its own keys are for that as well
	  steps { R = "ChargerStep" }   a sound of AudioConfig.Infected as that foot comes down

	── AN ACT ──────────────────────────────────────────────────────────────────
	  { keys = { { at = 0.2, ease = "out", pose = { ... } }, ... }, ... }

	`at` is seconds from its beginning. A key names only what changes; the rest stays as the
	key before had it (`fresh = true` starts from the stance again). The ease is the way INTO
	the key: linear, smooth, into, slam (a blow), out, snap (what follows one), over (past it
	and back), hold, through (does not stop there). When the last key is over so is the act.
	  hold = true      the last key stays until the brain says something else
	  loop = 1.1       it begins again after that many seconds, and whenever it is said again
	  lands = 0.3      when, by the file, the blow falls: the brain says how many seconds it has
	                   and everything before it is stretched to fit
	  fits = true      all of it is stretched to the seconds the brain says
	  part = "named"   only what its keys name; under it the body stands or walks on
	  gait = "charge"  the legs, and all its keys do not name, go by that walk
	  thrown = true    written as thrown straight back, and turned to the way it was pushed
	  adds = true      its poses are added to whatever is going on (Support.also)
	  into, out        seconds it takes to go over into it, and out of it
	  layers           as above, for as long as it lasts
	  still = true     the head does not look about and the trunk does not lead in a bend

	Every act is written by the brain or the kind's own module (brain:act, Support.act). Of
	itself a body plays jump, fall and land. The ones below are for every kind whose file has
	none of its own.
]]

local InfectedPose = require(script.Parent.Parent.Util.InfectedPose)

local InfectedPoses = {}

local SHARED: { [string]: any } = {}

-- A shove. brain:stagger says for how long and which way.
SHARED.shove = {
	fits = true,
	thrown = true,
	part = "named",
	into = 0.06,
	out = 0.18,
	keys = {
		{
			at = 0.09,
			ease = "snap",
			pose = {
				hips = { 0, -0.12, 0.3 },
				trunk = { 14, 0, 0 },
				waist = { 14, 0, 0 },
				neck = { 16, 0, 0 },
			},
		},
		{ at = 0.3, pose = { waist = { 6, 0, 0 }, neck = { -10, 0, 0 } } },
		{
			at = 0.55,
			pose = { hips = { 0, 0, 0 }, trunk = { 0, 0, 0 }, waist = { 0, 0, 0 }, neck = { 0, 0, 0 } },
		},
	},
}

SHARED.jump = {
	hold = true,
	into = 0.1,
	keys = {
		{
			at = 0.15,
			ease = "out",
			pose = {
				loose = 1,
				hipR = { 40, 0, 4 },
				kneeR = 60,
				hipL = { 5, 0, -4 },
				kneeL = 30,
				turnR = { -25, 0, 0 },
				turnL = { -30, 0, 0 },
			},
		},
	},
}

SHARED.fall = {
	hold = true,
	into = 0.18,
	keys = {
		{
			at = 0.25,
			pose = {
				loose = 1,
				hipR = { 24, 0, 8 },
				kneeR = 30,
				hipL = { -4, 0, -8 },
				kneeL = 26,
				turnR = { -20, 0, 0 },
				turnL = { -20, 0, 0 },
			},
		},
	},
}

SHARED.land = {
	part = "named",
	into = 0.07,
	out = 0.12,
	keys = {
		{
			at = 0.07,
			ease = "out",
			pose = { hips = { 0, -0.45, 0 }, waist = { -14, 0, 0 }, neck = { 8, 0, 0 } },
		},
		{ at = 0.34, pose = { hips = { 0, 0, 0 }, waist = { 0, 0, 0 }, neck = { 0, 0, 0 } } },
	},
}

local read: { [string]: any } = {}

--[[ How this kind moves, read and checked, or nil when it has no file (or a broken one, which
     is said once). ]]
function InfectedPoses.get(kind: any): any?
	if type(kind) ~= "string" then
		return nil
	end
	local cached = read[kind]
	if cached ~= nil then
		return cached or nil
	end
	local file = script:FindFirstChild(kind)
	if not file then
		read[kind] = false
		return nil
	end
	local ok, result = pcall(function()
		return InfectedPose.compile(kind, (require :: any)(file), SHARED)
	end)
	if not ok then
		warn(
			string.format(
				"[InfectedPoses] %s moves by its clips, its file is wrong: %s",
				kind,
				tostring(result)
			)
		)
	end
	read[kind] = if ok then result else false
	return read[kind] or nil
end

return InfectedPoses
