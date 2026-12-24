--!strict
--[[
	CastPoses — how everybody in THE LAST QUIET NIGHT sits, starts, and stares, as numbers for
	Shared/Util/PoseRig, which turns them into the joints of an R6 or an R15 avatar alike.

	In degrees, in SurvivorPoseConfig's terms: +x swings a limb forward and tilts the back or
	the head backward, +y turns left, +z swings a right limb out and a left one in; an elbow or
	a knee is how far it is bent, and `r6_` in front of a name is that body's own.

	Two more than a survivor pose has. `handR` and `handL` are where a hand goes, from the hips:
	studs to the right, up, and back (so a knee is about -1 of the last), on a body of ordinary
	size. And `pelvis` is how far the hips are from where they rest. `floorR` and `floorL` say
	that a foot is on the floor, whatever that takes: Intro/Cast finds the leg for it, because
	no two avatars have the same ones.

	A MANNER is how somebody has sat down for the evening. What happens to them is laid over it:
	`tense`, `flinch`, `stare`, `thrown`, `brace` and `duck` each say only what they change, so somebody hugging
	their knees on the rug is still that when the glass bangs, half up and thrown back.
]]

export type Raw = { [string]: any }

local CastPoses = {}

-- ── the evening ─────────────────────────────────────────────────────────────

local BACK: Raw = {
	trunk = { 20, 0, 0 },
	waist = { -8, 0, 0 },
	neck = { -8, 0, 0 },
	hipR = { 66, 0, 6 },
	hipL = { 66, 0, -6 },
	kneeR = 82,
	kneeL = 82,
	r6_hipR = { 66, 0, 4 },
	r6_hipL = { 66, 0, -4 },
	r6_kneeR = 0,
	r6_kneeL = 0,
	shoulderR = { 22, 0, 10 },
	shoulderL = { 22, 0, -10 },
	elbowR = 50,
	elbowL = 50,
	floorR = 1,
	floorL = 1,
}

local function over(base: Raw, change: Raw): Raw
	local out = table.clone(base)
	for key, value in change do
		out[key] = value
	end
	return out
end

local FORWARD = over(BACK, {
	trunk = { -14, 0, 0 },
	waist = { -24, 0, 0 },
	neck = { 26, 0, 0 },
	hipR = { 100, 0, 12 },
	hipL = { 100, 0, -12 },
	kneeR = 88,
	kneeL = 88,
	r6_hipR = { 100, 0, 8 },
	r6_hipL = { 100, 0, -8 },
	handR = { 0.24, 0.5, -1.75 },
	handL = { -0.24, 0.5, -1.7 },
})

CastPoses.Manners = table.freeze({
	-- You, with the remote on your leg.
	Remote = over(BACK, {
		trunk = { 17, 0, 0 },
		hipL = { 70, 0, -14 },
		kneeL = 74,
		handL = { -1.0, 0.42, -0.7 },
		handR = { 0.85, 0.52, -1.0 },
	}),
	-- The bowl in their lap, and one hand going to it.
	Popcorn = over(BACK, {
		trunk = { 13, 0, 0 },
		waist = { -12, 0, 0 },
		hipR = { 74, 0, 12 },
		hipL = { 74, 0, -12 },
		handL = { -0.62, 0.52, -0.95 },
		handR = { 0.5, 0.85, -0.95 },
		bowl = 1,
	}),
	-- One arm along the back of the couch, one ankle on the other knee.
	Along = over(BACK, {
		trunk = { 24, 8, 3 },
		shoulderL = { 0, 30, -84 },
		elbowL = 6,
		floorR = 0,
		hipR = { 74, 0, 44 },
		kneeR = 104,
		ankleR = { 10, 0, 0 },
		r6_hipR = { 68, 0, 12 },
		handR = { 0.95, 0.75, -0.85 },
	}),
	Elbows = FORWARD,
	-- In the armchair, down in one corner of it with a cheek on a fist.
	Slouch = over(BACK, {
		trunk = { 24, -10, -8 },
		waist = { -4, 0, -6 },
		neck = { -10, 6, 8 },
		hipL = { 62, 0, -20 },
		kneeL = 58,
		handR = { 0.55, 1.85, -0.75 },
		handL = { -0.75, 0.45, -1.0 },
	}),
	-- On the rug: knees up and arms round them, or legs out and leaning on both hands.
	Knees = over(BACK, {
		trunk = { -4, 0, 0 },
		waist = { -22, 0, 0 },
		neck = { 20, 0, 0 },
		hipR = { 122, 0, 5 },
		hipL = { 122, 0, -5 },
		kneeR = 112,
		kneeL = 112,
		ankleR = { -6, 0, 0 },
		ankleL = { -6, 0, 0 },
		r6_hipR = { 96, 0, 6 },
		r6_hipL = { 96, 0, -6 },
		handR = { -0.12, 0.95, -1.35 },
		handL = { 0.12, 1.02, -1.3 },
		r6_handR = { 0.35, 0.6, -1.5 },
		r6_handL = { -0.35, 0.6, -1.5 },
	}),
	LegsOut = over(BACK, {
		trunk = { 24, 0, 0 },
		waist = { -6, 0, 0 },
		neck = { -14, 0, 0 },
		hipR = { 64, 0, 8 },
		hipL = { 80, 0, -8 },
		kneeR = 10,
		kneeL = 60,
		r6_hipR = { 64, 0, 8 },
		r6_hipL = { 70, 0, -8 },
		handR = { 0.95, -0.42, 1.0 },
		handL = { -0.95, -0.42, 1.0 },
	}),
	-- Behind the couch, leaning on the back of it: on both forearms, or on one hand.
	Lean = {
		trunk = { -24, 0, 0 },
		waist = { -14, 0, 0 },
		neck = { 26, 0, 0 },
		hipR = { 24, 0, 5 },
		hipL = { 20, 0, -8 },
		kneeR = 6,
		kneeL = 14,
		r6_hipR = { 24, 0, 5 },
		r6_hipL = { 14, 0, -5 },
		r6_kneeR = 0,
		r6_kneeL = 0,
		handR = { 0.4, 1.35, -1.5 },
		handL = { -0.5, 1.35, -1.45 },
	},
	LeanOne = {
		trunk = { -12, -6, 6 },
		waist = { -8, 0, 0 },
		neck = { 12, 4, 0 },
		hipR = { 14, 0, 4 },
		hipL = { 10, 0, -10 },
		kneeR = 4,
		kneeL = 16,
		r6_hipR = { 12, 0, 4 },
		r6_hipL = { 8, 0, -6 },
		r6_kneeR = 0,
		r6_kneeL = 0,
		handR = { 0.7, 1.35, -1.4 },
		shoulderL = { -14, 0, -12 },
		elbowL = 74,
	},
}) :: { [string]: Raw }

-- The same, the other way round: for whoever has everybody else on their right.
local PAIRS = { "shoulder", "elbow", "wrist", "hip", "knee", "ankle", "hand", "floor" }
local function turned(value: any): any
	return if type(value) == "table" then { value[1], -value[2], -value[3] } else value
end
function CastPoses.mirrored(raw: Raw): Raw
	local out: Raw = {}
	for key, value in raw do
		local prefix, name = "", key
		if string.sub(key, 1, 3) == "r6_" then
			prefix, name = "r6_", string.sub(key, 4)
		end
		local joint, side = string.sub(name, 1, -2), string.sub(name, -1)
		if table.find(PAIRS, joint) and (side == "R" or side == "L") then
			name = joint .. (if side == "R" then "L" else "R")
			-- A place is mirrored in the middle of the body, and a turn about it.
			value = if joint == "hand" and type(value) == "table"
				then { -value[1], value[2], value[3] }
				else turned(value)
		elseif name ~= "bowl" then
			value = if name == "pelvis" and type(value) == "table"
				then { -value[1], value[2], value[3] }
				else turned(value)
		end
		out[prefix .. name] = value
	end
	return out
end

-- Who sits how, by the kind of place, first come first.
CastPoses.ByKind = table.freeze({
	Couch = { "Popcorn", "Along", "Elbows" },
	Chair = { "Slouch", "Elbows" },
	Rug = { "Knees", "LegsOut" },
	Stand = { "Lean", "LeanOne" },
}) :: { [string]: { string } }

-- ── and what comes of it ────────────────────────────────────────────────────

local NO_HANDS: Raw = { handR = false, handL = false, r6_handR = false, r6_handL = false }

--[[ Laid over a manner, by whether its owner sits or stands. The hands let go of whatever they
     had: `false` is a hand that goes where its arm does. ]]
local SITS: { [string]: Raw } = {
	-- It is not only on TV.
	tense = over(NO_HANDS, {
		trunk = { 2, 0, 0 },
		waist = { -16, 0, 0 },
		neck = { 8, 0, 0 },
		shoulderR = { 34, 0, 6 },
		shoulderL = { 34, 0, -6 },
		elbowR = 58,
		elbowL = 58,
	}),
	flinch = over(NO_HANDS, {
		pelvis = { 0, 0.1, 0.05 },
		trunk = { 22, 0, 0 },
		waist = { -26, 0, 0 },
		neck = { -14, 0, 0 },
		shoulderR = { 66, 0, 22 },
		shoulderL = { 66, 0, -22 },
		elbowR = 104,
		elbowL = 104,
	}),
	-- Turned to the window, and not breathing.
	stare = over(NO_HANDS, {
		trunk = { 0, 10, 0 },
		waist = { -12, 14, 0 },
		neck = { 6, 0, 0 },
		shoulderR = { 30, 0, 4 },
		shoulderL = { 18, 0, -16 },
		elbowR = 46,
		elbowL = 26,
	}),
	-- The slam: into the back of the couch and half way up it.
	thrown = over(NO_HANDS, {
		floorR = 0,
		floorL = 1,
		pelvis = { 0.18, 0.55, 0.42 },
		trunk = { 34, -10, -6 },
		waist = { -4, -8, 0 },
		neck = { -26, 0, 0 },
		-- Hands up in front of the chest and out to the sides: over that, everybody's face is what is to be seen.
		shoulderR = { 40, 0, 40 },
		shoulderL = { 48, 0, -44 },
		elbowR = 78,
		elbowL = 84,
		r6_shoulderR = { 34, 0, 34 },
		r6_shoulderL = { 40, 0, -38 },
		hipR = { 62, 0, 14 },
		hipL = { 74, 0, -10 },
		kneeR = 70,
		kneeL = 96,
		r6_hipR = { 50, 0, 10 },
		r6_hipL = { 64, 0, -8 },
	}),
	-- As far from the window as it goes, and on the way to their feet.
	brace = over(NO_HANDS, {
		floorR = 1,
		floorL = 1,
		pelvis = { 0.22, 0.32, 0.1 },
		trunk = { -4, -12, -8 },
		waist = { -14, -6, -4 },
		neck = { 6, 0, 0 },
		shoulderR = { 24, 0, 18 },
		shoulderL = { 32, 0, -16 },
		elbowR = 66,
		elbowL = 84,
		hipR = { 78, 0, 10 },
		hipL = { 84, 0, -6 },
		kneeR = 92,
		kneeL = 84,
		r6_hipR = { 70, 0, 8 },
		r6_hipL = { 76, 0, -6 },
	}),
	-- With the light gone: as small as they can get, and one eye on the door.
	duck = over(NO_HANDS, {
		floorR = 1,
		floorL = 1,
		pelvis = { 0, 0, -0.1 },
		trunk = { -30, 0, 0 },
		waist = { -34, 6, 0 },
		neck = { 20, 0, 0 },
		shoulderR = { 128, 0, 22 },
		shoulderL = { 120, 0, -26 },
		elbowR = 118,
		elbowL = 124,
		hipR = { 112, 0, 8 },
		hipL = { 116, 0, -6 },
		kneeR = 96,
		kneeL = 96,
		r6_hipR = { 108, 0, 6 },
		r6_hipL = { 112, 0, -6 },
	}),
}
local STANDS: { [string]: Raw } = {
	tense = { trunk = { -10, 0, 0 }, waist = { -10, 0, 0 }, neck = { 10, 0, 0 } },
	flinch = over(NO_HANDS, {
		pelvis = { 0, -0.12, 0.2 },
		trunk = { 2, 0, 0 },
		waist = { -20, 0, 0 },
		shoulderR = { 62, 0, 20 },
		shoulderL = { 62, 0, -20 },
		elbowR = 100,
		elbowL = 100,
		hipR = { 10, 0, 5 },
		hipL = { -2, 0, -8 },
	}),
	stare = over(NO_HANDS, {
		pelvis = { 0, 0, 0.2 },
		trunk = { -4, 16, 0 },
		waist = { -6, 14, 0 },
		shoulderR = { 24, 0, 6 },
		shoulderL = { 12, 0, -10 },
		elbowR = 48,
		elbowL = 30,
		hipR = { 6, 0, 5 },
		hipL = { 0, 0, -8 },
	}),
	thrown = over(NO_HANDS, {
		pelvis = { 0.25, -0.12, 0.85 },
		trunk = { 14, -8, -4 },
		waist = { -10, -6, 0 },
		neck = { -10, 0, 0 },
		shoulderR = { 84, 0, 26 },
		shoulderL = { 94, 0, -30 },
		elbowR = 72,
		elbowL = 84,
		hipR = { -18, 0, 6 },
		hipL = { 16, 0, -10 },
		kneeR = 18,
		kneeL = 24,
		r6_hipR = { -22, 0, 6 },
		r6_hipL = { 8, 0, -8 },
	}),
	brace = over(NO_HANDS, {
		pelvis = { 0.3, -0.18, 0.75 },
		trunk = { -8, -10, -4 },
		waist = { -14, -4, 0 },
		neck = { 8, 0, 0 },
		shoulderR = { 44, 0, 14 },
		shoulderL = { 56, 0, -10 },
		elbowR = 74,
		elbowL = 92,
		hipR = { 4, 0, 8 },
		hipL = { 22, 0, -8 },
		kneeR = 18,
		kneeL = 30,
		r6_hipR = { -4, 0, 8 },
		r6_hipL = { 12, 0, -8 },
	}),
	-- Down behind the back of the couch.
	duck = over(NO_HANDS, {
		pelvis = { 0, -0.75, 0.3 },
		trunk = { -34, 0, 0 },
		waist = { -26, 0, 0 },
		neck = { 30, 0, 0 },
		shoulderR = { 80, 0, 14 },
		shoulderL = { 84, 0, -14 },
		elbowR = 90,
		elbowL = 92,
		hipR = { 100, 0, 6 },
		hipL = { 70, 0, -6 },
		kneeR = 104,
		kneeL = 100,
		r6_hipR = { 70, 0, 6 },
		r6_hipL = { 34, 0, -6 },
	}),
}

-- `what` happening to somebody whose manner is `name`.
function CastPoses.laid(name: string, kind: string, what: string?): Raw
	local manner = CastPoses.Manners[name]
	if not what then
		return manner
	end
	local how = (if kind == "Stand" then STANDS else SITS)[what]
	local out = over(manner, how)
	-- A change of a plain joint counts for both kinds of body, unless it says one for R6 itself.
	for key in how do
		if string.sub(key, 1, 3) ~= "r6_" and how["r6_" .. key] == nil then
			out["r6_" .. key] = nil
		end
	end
	if kind == "Rug" and (what == "thrown" or what == "brace") then
		-- There is only floor behind them.
		out.pelvis = { 0.2, 0.08, 0.35 }
		out.handR = { 0.95, -0.4, 0.95 }
	end
	return out
end

-- ── the one in the street ───────────────────────────────────────────────────

--[[ Nobody stands like this. The weight is on the wrong leg, the head has fallen over to one
     side and nothing holds the arms up. `Glass` has both hands flat on the window, and `Behind`
     fills a doorway. `sway` is how much he moves: next to nothing, which is the point. ]]
CastPoses.Walker = table.freeze({
	Under = {
		trunk = { -4, 0, 7 },
		waist = { -12, 0, 6 },
		neck = { 4, 0, -34 },
		shoulderR = { 16, 0, -4 },
		elbowR = 10,
		wristR = { 20, 0, 0 },
		shoulderL = { 4, 0, 6 },
		elbowL = 4,
		hipR = { 10, 0, -3 },
		kneeR = 16,
		hipL = { -4, 0, -4 },
		kneeL = 2,
		r6_shoulderR = { 20, 0, -2 },
		r6_hipR = { 6, 0, 0 },
		r6_kneeR = 0,
	},
	Lawn = {
		trunk = { -8, 0, -6 },
		waist = { -16, 0, -4 },
		neck = { 12, 0, 30 },
		shoulderR = { 6, 0, 4 },
		elbowR = 6,
		shoulderL = { 34, 0, 4 },
		elbowL = 34,
		wristL = { 30, 0, 0 },
		hipR = { -10, 0, 2 },
		kneeR = 6,
		hipL = { 20, 0, 0 },
		kneeL = 22,
		r6_hipL = { 14, 0, 0 },
		r6_kneeL = 0,
	},
	Glass = {
		trunk = { -9, 0, 3 },
		waist = { -6, 0, 4 },
		neck = { 6, 0, -22 },
		shoulderR = { 90, 0, 0 },
		shoulderL = { 90, 0, 0 },
		hipR = { 12, 0, 2 },
		kneeR = 6,
		hipL = { 2, 0, -4 },
		kneeL = 2,
	},
	Behind = {
		trunk = { -14, 0, -4 },
		waist = { -12, 0, 0 },
		neck = { 16, 0, 20 },
		shoulderR = { 78, 0, 26 },
		elbowR = 30,
		wristR = { 30, 0, 0 },
		shoulderL = { 58, 0, -30 },
		elbowL = 46,
		wristL = { 30, 0, 0 },
		hipR = { -14, 0, 4 },
		kneeR = 10,
		hipL = { 34, 0, -4 },
		kneeL = 34,
		r6_hipL = { 26, 0, 0 },
		r6_kneeL = 0,
	},
}) :: { [string]: Raw }

-- Some of them on the news, walking. As the ones above, and stood still in the middle of a step.
CastPoses.Walking = table.freeze({
	{
		trunk = { -10, 0, 4 },
		waist = { -12, 0, 0 },
		neck = { 14, 0, 16 },
		shoulderR = { 62, 0, 4 },
		elbowR = 26,
		shoulderL = { 40, 0, -6 },
		elbowL = 40,
		hipR = { 24, 0, 2 },
		kneeR = 20,
		hipL = { -14, 0, -2 },
		kneeL = 16,
	},
	{
		trunk = { -6, 0, -8 },
		waist = { -16, 0, -6 },
		neck = { 6, 0, -26 },
		shoulderR = { 8, 0, 6 },
		elbowR = 8,
		shoulderL = { 74, 0, 6 },
		elbowL = 20,
		hipR = { -16, 0, 2 },
		kneeR = 14,
		hipL = { 22, 0, -4 },
		kneeL = 26,
	},
	{
		trunk = { -16, 0, 0 },
		waist = { -20, 0, 6 },
		neck = { 30, 0, 10 },
		shoulderR = { 30, 0, 10 },
		elbowR = 16,
		shoulderL = { 24, 0, -10 },
		elbowL = 22,
		hipR = { 30, 0, 4 },
		kneeR = 34,
		hipL = { -8, 0, -4 },
		kneeL = 10,
	},
}) :: { Raw }

return table.freeze(CastPoses)
