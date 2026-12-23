--!strict
--[[
	CutsceneSpotted — where the escape's Spotted camera stands, so that the
	survivors are in its picture with the helicopter that finds them, whatever
	they stand beside and whatever they wear.

	── WHY ─────────────────────────────────────────────────────────────────────
	Spotted is the moment the searchlight finds the team, and what it is for is
	seeing yourself found. CutsceneTimeline stands its camera six studs behind
	the team, looking up past their heads at the hover, and steps it round the
	radio mast's axis; that is all it can know, being arithmetic on a frame. But
	a team fights the finale from cover: beside a lattice several studs wide, in
	the lee of the mast's own hut, against a wall, in the two or three studs
	between any two of those. From there the shot looked through the lattice at
	half a helmet, with the helicopter behind the hut's roof; backed against a
	wall it was pulled in front of the team, and showed nobody at all. And in
	the open, from straight behind somebody in a big round helmet, that helmet
	stood in front of the helicopter.

	── WHAT IT DOES ────────────────────────────────────────────────────────────
	Once, just before the shot, it weighs the places a camera could stand
	round the team against what is really there, and takes the best (STAGES):

	  * the authored one (CutsceneTimeline's) first, and at once if nothing is
	    missing from it: every head whole, with room round it, and most of the
	    helicopter in the open;
	  * then round behind them, out to 80 degrees round, straight behind and
	    six studs off first;
	  * then all round them, lower, higher and further off: over a shoulder,
	    over what stands in the way, from where a wider lens (WIDER) has
	    everybody and the helicopter in together;
	  * and last from close to you, all round: a passage or a niche two studs
	    wide shows you only to a lens on its own line.

	The best is (`worth`):

	  1. one that shows you, most of your face;
	  2. of those, the one that shows most: the faces of the others (every
	     survivor within GROUP studs of you: one to four, or as many as board),
	     the rest of yours, which counts double, and the helicopter, which
	     counts for nearly one whole face. So part of a teammate goes sooner than
	     the helicopter does, and the helicopter sooner than a teammate;
	  3. with no more of the helicopter to be had than its searchlight, that;
	     and with not even that the survivors alone, close, from the side the
	     light that found them falls on;
	  4. and of places that show as much, the nearest to you and to the
	     authored one, with room round it (ROOMY, or it loses TIGHT_COST).

	The helicopter used to come after everybody's whole face, and between a
	mast and its hut it was then left out on every screen. What finds them is
	what the shot is about, and a shoulder in front of a chin costs it less.

	None of the places stands in a wall, in the mast or over a teammate,
	crosses the line the shots either side of it keep (the helicopter faces the
	same way on screen across both cuts, Reduce Motion on or off, or neither
	way), or cuts as a jump. With no place that shows anybody (a gap a body
	hardly fits in, walled on both sides) the shot plays from the authored one
	as it always did (placeCamera pulls it in front of what is behind it), and
	the output says so.

	What it settles goes on the frame (frame.spotted): CutsceneTimeline.camera
	films from it, its look held low enough to keep those heads whole above the
	bottom bar and turned enough to bring them well in from the side, its lens
	closing in only as far as leaves the helicopter in with them, or opened as
	wide as that takes; and the searchlight comes to rest among those it shows.
	It touches nothing else, so there is nothing to give back.

	── HOW IT SEES ─────────────────────────────────────────────────────────────
	As the camera does, all through the shot and not at one instant: the
	helicopter swings round to face the team, and the lens closes in. In the
	way of a line from the lens to a head or to the helicopter are:
	  * the survivors' own bodies, as they are dressed: a helmet, hair, a hat,
	    what is on their back; and yours above all, as the camera stands nearest
	    to you. Their own shoulders too, in front of their own face, for a lens
	    low down and close by (`closely`);
	  * what rays meet of everything the cutscene's rays see (the map, the
	    mast's walls and legs), looking through what nobody can see (INVISIBLE);
	  * and the radio mast's own parts, however thin: a ray slips between a
	    lattice's struts, and a camera does not. Anything of the mast within a
	    berth's `pad` of a line to a face is in the way of it, and so it is of
	    the helicopter in the last look at a picture.
	First with a few lines to each, so that a place which could not be better
	than the best so far is let go for a ray or two (`weigh`); and a picture
	about to be taken once more, closely, with a dozen over every head and all
	of the helicopter's outline (`closely`). What the output says of a picture
	is what that found.

	── HOW IT IS CALLED ────────────────────────────────────────────────────────
	CutsceneController.play() asks `watch` for a step and calls it every frame
	before it places the camera; it does nothing until LEAD before the shot,
	and from then on each frame weighs its share of the places that could be
	left: as many as come to the same for every frame until the shot, and no
	more than there is time for (BUDGET, HURRY). So it is settled in time at any
	frame rate, and no frame stands still for it. Only a screen that starts the
	film with the shot already on weighs what it can at once (LATE), under its
	own opening black.

	`pick` is the choice on its own, given what is round the team as a World:
	scripts/cutscene_previz.py ports it with a world of boxes, reading its
	numbers from here, and fails if it leaves out, or lets anything stand in
	front of, any of one to four survivors, bare-headed or in helmets, beside a
	mast, its hut, a building, a wall, between two of them, and the rest of its
	SPOTTED_SCENES, or the helicopter where a place shows it with them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)

local CutsceneTimeline = require(script.Parent.CutsceneTimeline)

local CUT = CampaignConfig.Cutscene
local UP = Vector3.yAxis

local SHOT: { [string]: any } = {}
for _, shot in CUT.Shots do
	SHOT[shot.name] = shot
end

type Frame = CutsceneTimeline.Frame
type Spotted = CutsceneTimeline.Spotted

--[[ Something that can stand in the way: as an upright egg, its middle, half
     how wide it is and half how tall; or as a box, turned any way. ]]
type Egg = { at: Vector3, wide: number, tall: number }
type Box = { cf: CFrame, half: Vector3 }

--[[ A survivor as the shot weighs them: their root; the middle, the bottom and
     the top of their head with what it is inside (a helmet, hair), and half
     how wide that is; their chest; and all of them that can stand in the way
     of something else: their trunk with its arms, and that head, a hat and
     what is on their back (`bulk`). ]]
export type Body = {
	root: Vector3,
	head: Vector3,
	chin: Vector3,
	crown: Vector3,
	wide: number,
	chest: Vector3,
	trunk: Box,
	bulk: { Egg },
}

--[[ How much room there is at a place (ROOMY, or TIGHT): how far the mast is
     kept off every line to a face, and how far the mast, and anything else, off
     the lens. ]]
export type Berth = { pad: number, mast: number, lens: number }

--[[ What is round the team, asked a line at a time:
       sees    whether nothing at all stands between a camera at `eye` and
               `point`, up to `short` studs short of it;
       masted  whether any of the radio mast comes within `pad` of that line;
       lift    `spot` clear of the ground, nil where that is no place for it;
       room    whether a lens at `eye` has a berth's air round it. ]]
export type World = {
	sees: (eye: Vector3, point: Vector3, short: number) -> boolean,
	masted: (eye: Vector3, point: Vector3, short: number, pad: number) -> boolean,
	lift: (spot: Vector3) -> Vector3?,
	room: (eye: Vector3, berth: Berth) -> boolean,
}

--[[ What came of it, for the output: how many it shows of how many
     survivors, how many of those with some of their head out of sight (`half`:
     behind a teammate, cover or their own shoulders, or over the picture's
     edge), you (2 all of your head, 1 some of it, 0 not at all), the helicopter
     (2 in the shot, 1 no more of it than its searchlight, 0 not), from where, and
     how many places were weighed. ]]
export type Report = {
	shown: number,
	half: number,
	of: number,
	you: number,
	heli: number,
	place: string,
	tried: number,
}

-- Called before every place, with how many there could still be, that one among them, for a caller spreading the work: true is enough of it.
type Pause = (left: number) -> boolean?

-- ── the numbers ─────────────────────────────────────────────────────────────

--[[ Seconds before the shot that it starts to be settled: long after the
     server has the whole team held where they will be found, and long enough
     that a search through every place there is comes to about twenty of them a
     frame at 20 frames a second. SLICE is the fewest a frame weighs (watch):
     more than its share on a quick screen, where the search is over the sooner
     for it. ]]
local LEAD = 3
local SLICE = 8
--[[ And no more in one frame than BUDGET seconds of it while there are RUSH
     seconds left or more, and HURRY after that: a place where everybody is seen
     costs many times one where nobody is, and eight of those together would
     drop a frame. What a frame leaves, the ones after it take (their share
     grows with it). A machine too slow to have weighed them all by the shot
     films from the best it has found: a place as good as most, where all that
     was left at once would stop the film dead. A screen that only starts with
     the shot already on has LATE for all of it, under its own opening black. ]]
local BUDGET = 0.004
local RUSH = 0.75
local HURRY = 0.012
local LATE = 0.2

local GROUP = 30 -- studs from you within which a teammate is somebody the shot should show
--[[ No body's root nearer the lens than this: nearer, it fills the picture.
     Nor the lens within FADED studs of anybody's head: the lens fades out what
     it is that near (CutsceneController's LENS_FADE_FAR). ]]
local NEAREST = 2.5
local FADED = 1.5
--[[ And not much further from you than FAR_FROM, by when you are getting small
     in it: every stud past that costs a place FAR_COST of the points `worth`
     gives it. A wider lens than Fov makes you as small as standing further
     back does, and is counted as that. ]]
local FAR_FROM = 9
local FAR_COST = 6
local FAR_COST_WITH = 3 -- with the helicopter in it, which is worth standing back for
local WIDE_COST = 2
--[[ A body between the lens and another hides them if the line to the middle
     of their head passes within BODY studs of it (or within its own head, where
     that is wider) and under the top of its head, anywhere across it (DEEP
     studs before and past its middle). Their whole face, as far out as it
     goes and down to the chin, is clear of it only past its arms too: ARMS
     studs out, or over its shoulders (SHOULDERS over its root). ]]
local BODY = 1.1
local DEEP = 1
local FACE = 0.6 -- half how wide a bare head is
local ARMS = 2.2
local SHOULDERS = 1
--[[ And somebody's own shoulders hide their face from a lens low down and close
     by: a picture of somebody's arm, with them said to be in it. They are taken
     for NECK lower than they are, or every chin would be half gone from behind. ]]
local NECK = 0.25
--[[ A survivor is shown when the line to the middle of their head is clear,
     and by how many of those to their chin, their crown and CHEEK studs to
     either side of its middle (more on a wider head) are: cover no higher than
     a chin, or a post beside its middle, hides near half a head from a lens
     that looked no further. And there is room round them where the lines
     SHOULDER studs to either side are clear too, up to BESIDE studs short of
     them, so a wall they lean on is beside them and not in front. ]]
local SHOULDER = 1.1
local BESIDE = 1.5
local CHEEK = 0.5
--[[ What a face is worth in a picture, by how many of those five points of it
     are in sight: three, four, or all of it (`graded`), which is hopeful, since
     a chin behind a shoulder is little of a head. A picture about to be taken
     is judged by twelve points all over each head (`closely`): FACE_LOST less
     for each of them out of sight but the first, or twice that for every one of
     yours; nothing for a face with more than MOST_LOST of them gone; and with
     more than HALF_LOST of yours, it does not show you as it should. Somebody
     with more than NONE_LOST gone is not in it, for the output. With a
     teammate right beside the line to a face it is worth CROWDED less, and
     yours PRESSED. ]]
local FACES = { 70, 90, 100 }
local CROWDED = 10
local PRESSED = 35
local FACE_LOST = 15
local HALF_LOST = 3
local MOST_LOST = 6
local NONE_LOST = 9
--[[ And the mast crowds the picture where it comes within MAST_PAD of a line
     AROUND studs to either side: of places as good, the one without it wins. ]]
local AROUND = 3

--[[ The mast's parts, as wide as MAST_PAD round each of them, stand in the way
     (half the gap between a lattice's struts); but the last REACHED studs to
     a survivor are left to the ray, or a strut beside their ear would count.
     No lens nearer than MAST_ROOM to one of them, nor LENS_ROOM to anything. ]]
local MAST_PAD = 0.5
local REACHED = 1
local MAST_ROOM = 1.5
local LENS_ROOM = 1
local ROOMY: Berth = { pad = MAST_PAD, mast = MAST_ROOM, lens = LENS_ROOM }
--[[ The least there may be of the same: the mast only just off the lines, and
     the lens nearer to things (further than its near plane still, so it never
     sees into them). All of the above asks for over three studs clear round a
     head, and between the mast and its hut there are often two. A place with no
     more room than that loses TIGHT_COST, so that one with room round it,
     showing as much, keeps the shot. ]]
local TIGHT_PAD = 0.2
local TIGHT_MAST = 1
local TIGHT_LENS = 0.6
local TIGHT_COST = 10
local TIGHT: Berth = { pad = TIGHT_PAD, mast = TIGHT_MAST, lens = TIGHT_LENS }
--[[ The ways the mast is looked for round a lens: eight level, and eight up
     and eight down between those, so that no leg or bar stands near it unseen
     between two of them. ]]
local ROUND: { Vector3 } = {}
for turn = 0, 315, 45 do
	local level = CFrame.Angles(0, math.rad(turn), 0) * Vector3.xAxis
	local between = CFrame.Angles(0, math.rad(turn + 22.5), 0) * Vector3.xAxis
	table.insert(ROUND, level)
	table.insert(ROUND, (between + UP * 0.8).Unit)
	table.insert(ROUND, (between - UP * 0.8).Unit)
end
--[[ Which of the mast's parts there are to weigh: those within MAST_REACH of
     the team over the ground, and under MAST_TALL over their feet, where the
     lines up to the hover have long left it. ]]
local MAST_REACH = 60
local MAST_TALL = 45
local LIFT_MOST = 3 -- a place the ground lifts further than this is a roof or a bank, not a place to stand
local INVISIBLE = 0.95 -- as CutsceneController's: nobody can see it, so it hides nobody

--[[ What the helicopter is looked for by, over its pivot (the built-in's; one
     of your own is taken for its size): its searchlight, either side of its
     cabin, its rotor's mast and its middle; and for a picture about to be taken
     by SHAPE, which stands for its whole outline. It is in the shot when
     HELI_SHARE of them are, in the open and in the picture, on average over
     WATCHED moments from the shot's start to its end and in Reduce Motion's one
     framing: it swings round to face the team as the light comes onto them,
     and the lens closes in. With HELI_WHOLE of them no other lens is asked for
     more; and the search is over at once with HELI_CLEAR of them, all but a
     corner of it, and nothing else missing. HULL_REACH is how far any of them
     is from its middle. ]]
local HULL = {
	Vector3.new(0, 2.2, -10.5),
	Vector3.new(-3.5, 9.3, -5),
	Vector3.new(3.5, 9.3, -5),
	Vector3.new(0, 7.3, 3.55),
	Vector3.new(0, 3, 0),
}
local SHAPE = {
	HULL[1],
	Vector3.new(0, 6, -13),
	Vector3.new(0, 9.3, -5),
	HULL[2],
	HULL[3],
	Vector3.new(-3.5, 9.3, 3),
	Vector3.new(3.5, 9.3, 3),
	Vector3.new(-3.5, 3, -5),
	Vector3.new(3.5, 3, -5),
	HULL[5],
	Vector3.new(0, 3, 4),
}
local HULL_REACH = 15
-- And nobody's head comes nearer than this much of its own size to a line to it, or the helicopter would sit on it like a hat.
local AIR = 1.25
local HELI_SHARE = 0.5
local HELI_WHOLE = 0.8
local HELI_CLEAR = 0.95
local WATCHED = 4
--[[ The lens at its longest, each of these tried in turn, the authored end of
     its creep first; and wider than the shot's own (WIDER, no wider than the
     previz lets a lens be) where that holds somebody more, or the helicopter. ]]
local LENSES = { CUT.SpottedFovEnd, (CUT.SpottedFovEnd + CUT.Fov) / 2, CUT.Fov }
local WIDER = { 68, 75 }

--[[ What a picture of the survivors alone is worth of what one with the
     helicopter is (`viewOf`), and how much less from behind them than from the
     side its light falls on. ]]
local ALONE = 15
local SHADE = 12
-- And no place is looked into that could not beat the best so far by LEAST: nobody would see the difference.
local LEAST = 4

--[[ The cuts either side, as scripts/cutscene_previz.py holds every one: the
     helicopter never facing one way on screen before and the other after
     (less than NEUTRAL of side-on is neither), and the camera moved JUMP_MOVE
     studs or turned JUMP_ANGLE degrees at least. ]]
local NEUTRAL = 0.2
local JUMP_MOVE = 15
local JUMP_ANGLE = 25

--[[ The places, each stage's nearest the authored one first: degrees round from
     straight behind them, studs off, studs up, and what being there costs of
     what it shows. Every pair of `outs` and `ups`, and the pairs in `rings`,
     either way round to `to`. The last stage is weighed round you alone; the
     others round the team's middle, past the rearmost of them, and round you.
     The high ones well back are for two of you close together in a gap: over
     what walls you in, down at both and up at the helicopter.
     (scripts/cutscene_previz.py reads these tables: no comments inside them.) ]]
type Place = { turn: number, out: number, up: number, cost: number }
local STAGES: { { Place } } = {}
for _, stage in
	{
		{ every = 20, to = 80, outs = { 6, 4.5, 8, 10, 12 }, ups = { 0, 1.5, 2.5 }, rings = {} },
		{
			every = 10,
			to = 180,
			outs = {},
			ups = {},
			rings = {
				{ 4.5, -1 },
				{ 3.5, 7 },
				{ 3.5, 9 },
				{ 10, 2.5 },
				{ 13, 5.5 },
				{ 17, 0.5 },
				{ 20, 2.5 },
				{ 10, 7 },
				{ 16, 8 },
			},
		},
		{ every = 10, to = 180, outs = {}, ups = {}, rings = { { 3.5, 0 }, { 5, 4 } } },
	}
do
	local rings = table.clone(stage.rings)
	for _, out in stage.outs do
		for _, up in stage.ups do
			table.insert(rings, { out, up })
		end
	end
	local places: { Place } = {}
	for turn = 0, stage.to, stage.every do
		for _, ring in rings do
			for sign = 1, -1, -2 do
				if sign == 1 or turn % 180 ~= 0 then
					local out, up = ring[1], ring[2]
					local cost = turn / 20
						+ math.abs(out - 6) / 2.5
						+ math.abs(up) / 2
						+ (if sign < 0 then 0.1 else 0)
					table.insert(places, { turn = turn * sign, out = out, up = up, cost = cost })
				end
			end
		end
	end
	table.sort(places, function(a: Place, b: Place): boolean
		if math.abs(a.cost - b.cost) > 1e-6 then
			return a.cost < b.cost
		elseif math.abs(a.turn) ~= math.abs(b.turn) then
			return math.abs(a.turn) < math.abs(b.turn)
		end
		return a.up < b.up
	end)
	table.insert(STAGES, places)
end

local CutsceneSpotted = {}

local function flat(v: Vector3): Vector3
	local h = Vector3.new(v.X, 0, v.Z)
	return if h.Magnitude > 1e-4 then h.Unit else -Vector3.zAxis
end

local function meanOf(points: { Vector3 }): Vector3
	local sum = Vector3.zero
	for _, point in points do
		sum += point
	end
	return sum / math.max(#points, 1)
end

--[[ Whether the line from `a` to `b` passes within `pad` of a box. ]]
local function crosses(box: Box, a: Vector3, b: Vector3, pad: number): boolean
	local from = box.cf:PointToObjectSpace(a)
	local way = box.cf:PointToObjectSpace(b) - from
	way = Vector3.new( -- never quite level with a side, or there would be nothing to divide by
		if math.abs(way.X) < 1e-9 then 1e-9 else way.X,
		if math.abs(way.Y) < 1e-9 then 1e-9 else way.Y,
		if math.abs(way.Z) < 1e-9 then 1e-9 else way.Z
	)
	local reach = box.half + Vector3.one * pad
	local one, two = (-reach - from) / way, (reach - from) / way
	local low, high = one:Min(two), one:Max(two)
	return math.max(low.X, low.Y, low.Z, 0) <= math.min(high.X, high.Y, high.Z, 1)
end

--[[ Whether any of `eggs` stands on the line from `eye` to `point`: each
     squashed to a ball, and the line with it. ]]
local function covered(eggs: { Egg }, eye: Vector3, point: Vector3): boolean
	for _, egg in eggs do
		local squash = egg.wide / egg.tall
		local from, way = eye - egg.at, point - eye
		from = Vector3.new(from.X, from.Y * squash, from.Z)
		way = Vector3.new(way.X, way.Y * squash, way.Z)
		local s = math.clamp(-from:Dot(way) / math.max(way:Dot(way), 1e-6), 0, 1)
		if (from + way * s).Magnitude < egg.wide then
			return true
		end
	end
	return false
end

-- ── the choice ──────────────────────────────────────────────────────────────

--[[
	Where Spotted's camera stands for `bodies` (`mine` is which of them is the
	player whose screen this is, if any), in the `world` round them, and what
	it shows; nil with no place that shows anybody. `centre` is the airframe's
	middle over its pivot, which the shot follows; `pause` is called before
	every place, for a caller spreading the work.
]]
function CutsceneSpotted.pick(
	frame: Frame,
	centre: Vector3,
	bodies: { Body },
	mine: number?,
	world: World,
	pause: Pause?
): (Spotted?, Report)
	local shot = SHOT.Spotted
	local bare = table.clone(frame)
	bare.spotted = nil
	local trial = table.clone(frame)

	local function middleAt(t: number): Vector3
		return CutsceneTimeline.helicopter(t, frame):PointToWorldSpace(centre)
	end
	--[[ The shot, moment by moment from its start to its end, and last under
	     Reduce Motion throughout: what it looks at, through what lens, and
	     where HULL and SHAPE are by then. ]]
	local moments: { { subject: Vector3, fov: number, hull: { Vector3 }, shape: { Vector3 } } } = {}
	local halfway, ending = (shot.from + shot.to) / 2, shot.to - 0.01
	for k = 1, WATCHED + 1 do
		local reduced = k > WATCHED
		local t = if reduced then halfway else shot.from + (ending - shot.from) * (k - 1) / (WATCHED - 1)
		local cf = CutsceneTimeline.helicopter(t, frame)
		local _, subject, fov = CutsceneTimeline.camera(t, bare, reduced, cf:PointToWorldSpace(centre))
		local hull: { Vector3 }, shape: { Vector3 } = {}, {}
		for _, point in HULL do
			table.insert(hull, cf:PointToWorldSpace(point))
		end
		for _, point in SHAPE do
			table.insert(shape, cf:PointToWorldSpace(point))
		end
		table.insert(moments, { subject = subject, fov = fov, hull = hull, shape = shape })
	end
	local last = moments[WATCHED]

	-- The views it is cut with: Inbound's last and Touchdown's first, Reduce Motion off and on (a dip between).
	local cuts = {}
	for _, reduced in { false, true } do
		local gap = if reduced then CUT.ReduceMotionCut / 2 else 0.001
		for _, edge in { { at = shot.from, other = -gap }, { at = shot.to, other = gap } } do
			local there = CutsceneTimeline.helicopter(edge.at + edge.other, frame)
			local position, look, fov =
				CutsceneTimeline.camera(edge.at + edge.other, bare, reduced, there:PointToWorldSpace(centre))
			local t = edge.at - edge.other
			local cf = CutsceneTimeline.helicopter(t, frame)
			table.insert(cuts, {
				t = t,
				reduced = reduced,
				cf = cf,
				middle = cf:PointToWorldSpace(centre),
				position = position,
				direction = (look - position).Unit,
				facing = CutsceneTimeline.facingOnScreen(there, position, look, fov, centre),
			})
		end
	end

	--[[ What of the helicopter nobody stands in front of from `eye`, moment by
	     moment, and how much of it all that is: of HULL, or (`fine`) of SHAPE. ]]
	local function uncovered(eye: Vector3, fine: boolean): ({ { boolean } }, number)
		local to = last.subject - eye
		local far = to.Magnitude
		local function near(at: Vector3, reach: number): boolean
			local gap = at - eye
			local along = gap:Dot(to) / far
			return along > 0 and (gap - to * (along / far)).Magnitude - reach < HULL_REACH * along / far
		end
		local eggs: { Egg }, trunks: { Box } = {}, {}
		for _, body in bodies do
			for _, egg in body.bulk do
				local wide, tall = egg.wide * AIR, egg.tall * AIR
				if near(egg.at, math.max(wide, tall)) then
					table.insert(eggs, { at = egg.at, wide = wide, tall = tall })
				end
			end
			if near(body.trunk.cf.Position, body.trunk.half.Magnitude) then
				table.insert(trunks, body.trunk)
			end
		end
		local rows: { { boolean } }, open = {}, 0
		for _, moment in moments do
			local row: { boolean } = {}
			for _, point in if fine then moment.shape else moment.hull do
				local clear = eggs[1] == nil or not covered(eggs, eye, point)
				for _, trunk in trunks do
					clear = clear and not crosses(trunk, eye, point, 0)
				end
				table.insert(row, clear)
				open += if clear then 1 else 0
			end
			table.insert(rows, row)
		end
		return rows, open / (#moments * #rows[1])
	end
	--[[ And of that (`open`), what the map and the mast leave. A point is cast
	     for again once it has moved two studs; but of HULL only the searchlight
	     is, as the rest turns about the rotor, near enough where it was. ]]
	local function unwalled(eye: Vector3, open: { { boolean } }, fine: boolean): number
		local count = 0
		for i, there in if fine then last.shape else last.hull do
			local clears, was = false, nil :: Vector3?
			for k, moment in moments do
				local point = if fine then moment.shape[i] elseif i == 1 then moment.hull[1] else there
				if not was or (point - was).Magnitude > 2 then
					was = point
					clears = world.sees(eye, point, 0)
						and not (fine and world.masted(eye, point, 0, TIGHT_PAD))
				end
				open[k][i] = open[k][i] and clears
				count += if open[k][i] then 1 else 0
			end
		end
		return count / (#moments * #open[1])
	end

	-- Whether body `other` is somebody else than `index`, and not in one spot with them: whose face it is nobody could tell.
	local function apartFrom(index: number, other: number): boolean
		return other ~= index and (bodies[other].head - bodies[index].head).Magnitude >= bodies[index].wide
	end
	-- Whether one of the others stands in front of a point on the head of body `index`; and anywhere in front of their face.
	local function mateHides(eye: Vector3, index: number, point: Vector3): boolean
		for k, other in bodies do
			if
				apartFrom(index, k)
				and (crosses(other.trunk, eye, point, 0) or covered(other.bulk, eye, point))
			then
				return true
			end
		end
		return false
	end
	local function behindAnother(eye: Vector3, index: number): boolean
		local body = bodies[index]
		for _, face in { body.head, body.chin } do
			local to = face - eye
			local run = to.X * to.X + to.Z * to.Z
			for k, other in bodies do
				if run > 1e-6 and apartFrom(index, k) then
					local offset = other.root - eye
					local s = (offset.X * to.X + offset.Z * to.Z) / run
					if s > 0 and s < 0.95 then
						local miss = Vector3.new(offset.X - to.X * s, 0, offset.Z - to.Z * s).Magnitude
							- body.wide * s
						local across = DEEP / math.sqrt(run)
						local height = eye.Y + math.min(to.Y * (s - across), to.Y * (s + across))
						if
							(miss < math.max(BODY, other.wide) and height < other.crown.Y)
							or (miss < ARMS and height < other.root.Y + SHOULDERS)
						then
							return true
						end
					end
				end
			end
		end
		return false
	end

	-- The whole heads of all of `shown`, chins and crowns, and the middle of their chins.
	local function headsOf(shown: { number }): ({ Vector3 }, Vector3)
		local points: { Vector3 } = {}
		for _, index in shown do
			table.insert(points, bodies[index].chin)
		end
		local middle = meanOf(points)
		for _, index in shown do
			table.insert(points, bodies[index].crown)
		end
		return points, middle
	end
	--[[ Whether a look from `eye` holds the heads of all of `shown` (`heads`,
	     headsOf) all through the shot, its lens closing to `lens` at the
	     longest: a look at the helicopter, or at `at` instead of it; and how
	     much of the helicopter it has of what is `open`, on average, and for how
	     much of the shot its searchlight. Those points are down the middle of
	     each head, so the sides of yours are asked for as well, and the edges of
	     its top toward the lens and away from it (up to the bar), or the
	     picture's own edge could cut into it from close by. ]]
	local function holds(
		eye: Vector3,
		shown: { number },
		heads: { Vector3 },
		at: Vector3?,
		lens: number,
		open: { { boolean } }?
	): (boolean, number, number)
		local sides: { Vector3 }, tops: { Vector3 } = {}, {}
		if mine and table.find(shown, mine) then
			local body = bodies[mine]
			local along = flat(body.head - eye)
			local across = along:Cross(UP) * body.wide
			sides = { body.head + across, body.head - across }
			tops = { body.crown + along * FACE, body.crown - along * FACE }
		end
		local before: Vector3?, through, look = nil, 0, Vector3.zero
		local seen, light = 0, 0
		for k, moment in moments do
			local subject, fov = at or moment.subject, math.max(moment.fov, lens)
			-- The look before does again where the helicopter has hardly moved since, or it is the survivors who are looked at.
			if not before or fov ~= through or (subject - before).Magnitude > 1 then
				before, through = subject, fov
				local fits
				look, fits = CutsceneTimeline.heldLook(eye, subject, fov, heads)
				for _, side in sides do
					fits = fits and CutsceneTimeline.inFrame(eye, look, fov, side)
				end
				for _, top in tops do
					fits = fits and CutsceneTimeline.inFrame(eye, look, fov, top, 1)
				end
				if not fits then
					return false, 0, 0
				end
			end
			for i, point in if open then moment.hull else {} do
				if open and open[k][i] and CutsceneTimeline.inFrame(eye, look, fov, point, 1) then
					seen += 1
					light += if i == 1 then 1 else 0
				end
			end
		end
		return true, seen / (#moments * #HULL), light / #moments
	end

	--[[ A picture that `holds` found as it really is, before it is taken: how much
	     of the helicopter's whole outline it has, for how much of the shot its
	     searchlight, and of twelve points all over the head of each of `shown` how
	     many something stands in front of or the picture's edge cuts off. ]]
	local function closely(
		eye: Vector3,
		shown: { number },
		heads: { Vector3 },
		at: Vector3?,
		lens: number
	): (number, number, { number })
		local views: { { look: Vector3, fov: number } } = {}
		for _, moment in moments do
			local fov = math.max(moment.fov, lens)
			local look = CutsceneTimeline.heldLook(eye, at or moment.subject, fov, heads)
			table.insert(views, { look = look, fov = fov })
		end
		local seen, light = 0, 0
		if not at then
			local open = uncovered(eye, true)
			unwalled(eye, open, true)
			for k, moment in moments do
				for i, point in moment.shape do
					if
						open[k][i] and CutsceneTimeline.inFrame(eye, views[k].look, views[k].fov, point, 1)
					then
						seen += 1
						light += if i == 1 then 1 else 0
					end
				end
			end
		end
		local hidden: { number } = {}
		for n, index in shown do
			local body = bodies[index]
			local out = flat(body.head - eye):Cross(UP) * body.wide
			local up = (body.crown - body.chin) / 2
			hidden[n] = 0
			for turn = 30, 360, 30 do
				local round, far = math.rad(turn), if turn % 60 == 0 then 0.85 else 0.45
				local point = body.head + (out * math.cos(round) + up * math.sin(round)) * far
				local cut = false
				for _, view in { views[1], views[WATCHED] } do
					cut = cut or not CutsceneTimeline.inFrame(eye, view.look, view.fov, point, 1)
				end
				if
					cut
					or crosses(body.trunk, eye + UP * NECK, point + UP * NECK, 0)
					or mateHides(eye, index, point)
					or not world.sees(eye, point, 0)
				then
					hidden[n] += 1
				end
			end
		end
		return seen / (#moments * #SHAPE), light / #moments, hidden
	end

	-- Whether the cuts into and out of a shot from there keep the line, and are no jumps.
	local function cutsWell(chosen: Spotted): boolean
		trial.spotted = chosen
		for _, cut in cuts do
			local position, look, fov = CutsceneTimeline.camera(cut.t, trial, cut.reduced, cut.middle)
			local a, b = cut.facing, CutsceneTimeline.facingOnScreen(cut.cf, position, look, fov, centre)
			if a and b and math.min(math.abs(a), math.abs(b)) >= NEUTRAL and (a > 0) ~= (b > 0) then
				return false
			end
			if not cut.reduced and (position - cut.position).Magnitude < JUMP_MOVE then
				local cosine = math.clamp((look - position).Unit:Dot(cut.direction), -1, 1)
				if math.deg(math.acos(cosine)) < JUMP_ANGLE then
					return false
				end
			end
		end
		return true
	end

	--[[ How good a picture is by what it shows: you, the faces in it
	     (FACES, each by how much of it there is), what is in it with them
	     (`view`), chests as well, and the mast kept off to either side (`airy`,
	     of 2). Being in it (2: as you should be; 1: half) outweighs all the rest
	     together. ]]
	local function worth(you: number, faces: number, view: number, chests: number, airy: number): number
		return 2000 * you + faces + view + 2 * chests / #bodies + airy / 2
	end
	--[[ With the helicopter in it, the more of it the better, and with its
	     searchlight, which is what finds them; with little more of it than that,
	     coming down onto them; or none. ]]
	local function viewOf(seen: number, light: number): number
		if seen >= HELI_SHARE - 1e-6 then
			return 50 + 30 * seen + 20 * light
		elseif light >= HELI_SHARE - 1e-6 then
			return 20 + 30 * seen + 20 * light
		end
		return -math.huge
	end

	local everybody: { Vector3 } = {}
	for _, body in bodies do
		table.insert(everybody, body.root)
	end
	local team = meanOf(everybody)
	local taken: Spotted?, takenScore: number, takenReport: Report? = nil, -math.huge, nil
	local tried = 0

	-- Whether from there, `cost` of how good it is lost by where it is, any picture could be better than the best so far.
	local function hopeful(cost: number): boolean
		return worth(2, FACES[3] * #bodies, viewOf(1, 1), #bodies, 2) - cost > takenScore + LEAST
	end
	--[[ A camera at `eye`, looking past them at the helicopter, or at them alone:
	     taken if it is better than what has been so far. A place that cannot be
	     is let go as soon as that shows, so the cheap questions come first.
	     `high`: not yet put on the ground (try). ]]
	local weigh: (eye: Vector3, place: string, cost: number, high: boolean) -> ()
	function weigh(eye: Vector3, place: string, cost: number, high: boolean)
		local authored = tried == 1 -- which keeps the shot's own lens, and looks at the helicopter
		for _, body in bodies do
			if (body.root - eye).Magnitude < NEAREST or (body.head - eye).Magnitude < body.wide + FADED then
				return
			end
		end
		local you = if mine then bodies[mine].root else team
		local distance = (you - eye).Magnitude
		--[[ What a picture has besides them, less what it loses by how small you are in
		     it, through a lens of `lens` or closing in from Fov: with the helicopter,
		     or (`solo`) of them alone, from the side its light falls on sooner than
		     from behind. ]]
		local shade = SHADE * (1 - flat(eye - you):Dot(flat(frame.lz - you))) / 2
		local function viewed(solo: boolean, seen: number, light: number, lens: number): number
			local wide = math.max(math.tan(math.rad(lens) / 2) / math.tan(math.rad(CUT.Fov) / 2), 1)
			return (if solo then ALONE - shade else viewOf(seen, light))
				- (if solo then FAR_COST else FAR_COST_WITH) * math.max(distance * wide - FAR_FROM, 0)
				- (if lens > CUT.Fov then WIDE_COST else 0)
		end
		local open, most = uncovered(eye, false)
		local apart = 0 -- what leaving somebody out would lose, where no lens holds all of them with the helicopter
		local function beaten(level: number, faces: number): boolean
			local view = math.max(
				viewed(false, most, if most > 0 then 1 else 0, CUT.Fov) - apart,
				viewed(true, 0, 0, CUT.Fov)
			)
			return worth(level, faces, view, #bodies, 2) - cost <= takenScore + LEAST
		end
		if beaten(2, FACES[3] * #bodies) then
			return -- not even with everybody whole in it
		end
		--[[ How much of somebody's face is seen from there, its middle in sight: 3 for
		     all five points of it, 2 or 1 for all but one or two (past a teammate's
		     shoulder, over cover, beside a strut), 0 for less. And whether all that is
		     with room to spare (`roomy`). ]]
		local roomy, crowded = true, {} :: { boolean }
		local function graded(index: number, behind: boolean): number
			local body = bodies[index]
			local way = flat(body.head - eye):Cross(UP)
			local out = way * (CHEEK * body.wide / FACE)
			local seen: { Vector3 }, hidden = {}, 0
			for k, point in { body.head, body.crown, body.chin, body.head + out, body.head - out } do
				if behind and mateHides(eye, index, point) or k > 1 and not world.sees(eye, point, 0) then
					hidden += 1
					if hidden > 2 then
						return 0
					end
				else
					table.insert(seen, point)
				end
			end
			-- The mast kept off all of them at once; or, where it is not, off each.
			local high = math.max((body.crown - body.chin).Magnitude / 2, out.Magnitude)
			if world.masted(eye, body.head, REACHED, high + TIGHT.pad) then
				roomy = false
				for _, point in seen do
					if world.masted(eye, point, REACHED, TIGHT.pad) then
						hidden += 1
						if hidden > 2 then
							return 0
						end
					end
				end
			end
			if roomy then
				roomy = not world.masted(eye, body.head, SHOULDER + ROOMY.pad, SHOULDER + ROOMY.pad)
				for side = -1, 1, 2 do
					roomy = roomy and world.sees(eye, body.head + way * (side * SHOULDER), BESIDE)
				end
			end
			return 3 - hidden
		end
		local sight: { number } = {}
		-- What somebody loses by a teammate right beside the line to them.
		local function pressed(index: number): number
			return if not crowded[index] then 0 elseif index == mine then PRESSED else CROWDED
		end
		-- What there is of somebody's face, in points.
		local function faceOf(index: number): number
			return if sight[index] > 0 then FACES[sight[index]] - pressed(index) else 0
		end
		-- Before a single ray.
		local faces = 0
		for index in bodies do
			sight[index], crowded[index] = 3, behindAnother(eye, index)
			faces += faceOf(index)
		end
		if beaten(2, faces) then
			return
		end
		-- You (`worth`), as far as is known; a screen whose player does not board asks for nobody in particular.
		local function level(index: number?): number
			return if index and sight[index] == 0 then 0 else 2
		end

		--[[ You first, then the middle of everybody else's face, then the helicopter,
		     then the rest of theirs. Nobody is seen the middle of whose face is not;
		     and it is looked for from there: a ray does not see what it starts in,
		     and that could be the lens. ]]
		local function looked(index: number, whole: boolean): boolean
			faces -= faceOf(index)
			if whole then
				sight[index] = graded(index, crowded[index])
			elseif not world.sees(bodies[index].head, eye, 0) then
				sight[index] = 0
			end
			faces += faceOf(index)
			return not beaten(level(mine), faces)
		end
		if mine and not looked(mine, false) then
			return
		end
		local inSight: { number } = {}
		for index in bodies do
			if index ~= mine and not looked(index, false) then
				return
			elseif sight[index] > 0 then
				table.insert(inSight, index)
			end
		end
		if most > 0 and inSight[1] then
			local _, fits = CutsceneTimeline.heldLook(eye, last.subject, WIDER[#WIDER], (headsOf(inSight)))
			if not fits then
				apart = math.huge
				for _, index in inSight do
					apart = if index == mine then apart else math.min(apart, faceOf(index))
				end
				if beaten(level(mine), faces) then
					return
				end
			end
		end
		if mine and sight[mine] > 0 and not looked(mine, true) then
			return
		end
		if high then
			-- As near the ground as it may stand, and weighed again if that is not here.
			local lifted = world.lift(eye)
			if not lifted or (lifted - eye).Magnitude > 0.01 then
				if lifted then
					weigh(lifted, place, cost, false)
				end
				return
			end
		end
		if most > 0 then
			most = unwalled(eye, open, false)
			if beaten(level(mine), faces) then
				return
			end
		end
		local order: { number } = {}
		for index in bodies do
			if index ~= mine and sight[index] > 0 and not looked(index, true) then
				return
			end
			if sight[index] > 0 then
				table.insert(order, index)
			end
		end
		if #order == 0 then
			return
		end
		table.sort(order, function(a: number, b: number): boolean
			if a == mine or b == mine then
				return a == mine and b ~= mine
			end
			local from, to = (bodies[a].head - eye).Magnitude, (bodies[b].head - eye).Magnitude
			return if from ~= to then from < to else a < b
		end)

		--[[ The best picture of each kind from there: of those, whose heads it
		     holds together, through the shot's own lens or a wider one where that
		     holds more. ]]
		local pictures = {}
		for _, solo in if most == 0 then { true } elseif authored then { false } else { false, true } do
			if
				solo
				and pictures[1]
				and worth(level(mine), faces, viewed(true, 0, 0, CUT.Fov), 0, 0) <= pictures[1].value
			then
				break
			end
			local best
			-- Whether a lens of `lens` holds all of `held`; and that picture kept if it is the best.
			local function kept(held: { number }, lens: number): boolean
				local heads, middle = headsOf(held)
				local fits, share, lit =
					holds(eye, held, heads, if solo then middle else nil, lens, if solo then nil else open)
				if not fits then
					return false
				end
				local sum = 0
				for _, index in held do
					sum += faceOf(index)
				end
				local first = if table.find(held, mine or held[1]) then level(mine) else 0
				local value = worth(first, sum, viewed(solo, share, lit, lens), 0, 0)
				if value > (if best then best.value else -math.huge) then
					best = {
						value = value,
						solo = solo,
						held = table.clone(held),
						faces = sum,
						seen = share,
						light = lit,
						lens = lens,
					}
				end
				return true
			end
			-- All of them, as narrow as holds them and most of the helicopter; or else as many as the widest does, the nearest first.
			local lenses = if authored then { CUT.Fov } else { CUT.Fov, WIDER[1], WIDER[2] }
			local function through(held: { number }): boolean
				local fits = false
				for _, lens in lenses do
					fits = kept(held, lens) or fits
					if fits and (solo or best and best.seen >= HELI_WHOLE - 1e-6) then
						break
					end
				end
				return fits
			end
			if (apart > 0 and not solo or not through(order)) and order[2] then
				local held: { number } = {}
				for _, index in order do
					table.insert(held, index)
					if not kept(held, lenses[#lenses]) then
						table.remove(held)
					end
				end
				if held[1] and lenses[2] then
					through(held)
				end
			end
			if best then
				table.insert(pictures, best)
			end
		end
		if pictures[2] and pictures[2].value > pictures[1].value then
			pictures[1], pictures[2] = pictures[2], pictures[1]
		end
		if not pictures[1] or pictures[1].value + 3 - cost <= takenScore + LEAST then
			return
		end
		if not world.room(eye, ROOMY) then
			roomy = false
			if not world.room(eye, TIGHT) then
				return
			end
		end
		cost += if roomy then 0 else TIGHT_COST
		for _, picture in pictures do
			local solo, held, seen, light, lens =
				picture.solo, picture.held, picture.seen, picture.light, picture.lens
			local heads, middle = headsOf(held)
			local at = if solo then middle else nil
			-- Closing no further than has them all in, and as much of the helicopter in with them.
			for _, longest in if lens == CUT.Fov and picture.value + 3 - cost > takenScore then LENSES else {} do
				local fits, share, lit = holds(eye, held, heads, at, longest, if solo then nil else open)
				if fits and (solo or share >= math.min(HELI_WHOLE, seen) - 1e-6) then
					lens, seen, light = longest, share, lit
					break
				end
			end
			local roots: { Vector3 }, chests = {}, 0
			for _, index in held do
				table.insert(roots, bodies[index].root)
				chests += if world.sees(eye, bodies[index].chest, 0) then 1 else 0
			end
			local first = bodies[held[1]].head
			local beside = flat(first - eye):Cross(UP) * AROUND
			local airy = 0
			for _, point in { first + beside, first - beside } do
				airy += if world.masted(eye, point, BESIDE, MAST_PAD) then 0 else 1
			end
			local faces, whole = picture.faces, if table.find(held, mine or held[1]) then level(mine) else 0
			local function scored(): number
				return worth(whole, faces, viewed(solo, seen, light, lens), chests, airy) - cost
			end
			local score = scored()
			local report: Report = {
				shown = 0,
				half = 0,
				of = #bodies,
				you = if mine then 0 else 2,
				heli = 0,
				place = place
					.. (if lens > CUT.Fov then string.format(", a %d-degree lens", lens) else "")
					.. (if solo then ", without the helicopter" else ""),
				tried = 0,
			}
			if score > takenScore then
				local hidden: { number }
				seen, light, hidden = closely(eye, held, heads, at, lens)
				faces, report.heli = 0, if solo then 0 elseif seen >= HELI_SHARE - 1e-6 then 2 else 1
				for n, index in held do
					local lost, own = hidden[n], index == (mine or held[1])
					if lost <= MOST_LOST then
						faces += FACES[3] - pressed(index)
						faces -= FACE_LOST * (if own then 2 * lost else math.max(lost - 1, 0))
					end
					report.shown += if lost <= NONE_LOST then 1 else 0
					report.half += if lost > 1 and lost <= NONE_LOST then 1 else 0
					if own then
						whole = if lost > MOST_LOST then 0 elseif lost > HALF_LOST then 1 else 2
					end
					if index == mine then
						report.you = if lost > NONE_LOST then 0 elseif lost > 1 then 1 else 2
					end
				end
				score = scored()
			end
			local chosen: Spotted =
				{ eye = eye, heads = heads, at = at, lens = lens, light = meanOf(roots) - UP }
			if score > takenScore and cutsWell(chosen) then
				taken, takenScore, takenReport = chosen, score, report
				if
					roomy
					and faces == FACES[3] * #bodies
					and chests == #bodies
					and airy == 2
					and seen >= HELI_CLEAR
					and distance <= FAR_FROM
				then
					takenScore = math.huge -- the nearest there is to where it belongs with nothing missing
				end
				return
			end
		end
	end

	local anchors = { team }
	if mine and #bodies > 1 then
		table.insert(anchors, bodies[mine].root)
	end
	-- The team's middle and you, but the last of STAGES round you alone.
	local function lists(number: number): number
		return if number < #STAGES then #anchors else 1
	end
	local left = 1 -- places still to come, at the most
	for number, places in STAGES do
		left += #places * lists(number)
	end
	local function try(spot: Vector3, place: string, cost: number)
		if pause and pause(left) then
			takenScore = math.huge -- what there is has to do
			return
		end
		left -= 1
		tried += 1
		--[[ Clear of the ground first where a slope could come up to it; higher than
		     that, only once it sees you (weigh): most places do not. ]]
		local high = spot.Y - (if mine then bodies[mine].root else team).Y >= 1.5
		local eye = if high then spot else world.lift(spot)
		if eye then
			weigh(eye, place, cost, high)
		end
	end
	if bodies[1] then
		-- The authored place, then each of STAGES, for as long as anything there could be better.
		try((CutsceneTimeline.camera(halfway, bare, false, middleAt(halfway))), "the authored place", 0)
		for number, places in STAGES do
			for index = #anchors - lists(number) + 1, #anchors do
				local anchor = anchors[index]
				local back = flat(anchor - frame.lz)
				for k, place in places do
					local cost = place.cost + (index - 1) / 2
					if not hopeful(cost) then
						left -= #places - k + 1 -- nor are the rest: they cost more
						break
					end
					local out = CFrame.Angles(0, math.rad(place.turn), 0) * back
					-- From the team's middle, back past the rearmost of them.
					local behind = 0
					for _, root in if index == 1 and lists(number) == #anchors then everybody else {} do
						behind = math.max(behind, (root - anchor):Dot(out))
					end
					try(
						anchor + out * (place.out + behind) + UP * place.up,
						string.format(
							"%d degrees round, %.1f studs off, %g up",
							place.turn,
							place.out + behind,
							place.up
						),
						cost
					)
				end
			end
		end
	end
	local report: Report = takenReport
		or {
			shown = 0,
			half = 0,
			of = #bodies,
			you = 0,
			heli = 0,
			place = "the authored place",
			tried = 0,
		}
	report.tried = tried
	return taken, report
end

-- ── the live map ────────────────────────────────────────────────────────────

--[[ What play() hands over: its frame, which the choice is written on; the
     airframe's middle over its pivot; the radio mast's instances as
     resolveBeacon found them; its boarders and which of their bodies is
     yours; a fresh RaycastParams that sees the map and nothing that moves
     through it (rayParams); and its own lift clear of the ground
     (aboveGround). ]]
export type Spec = {
	frame: Frame,
	centre: Vector3,
	mast: { Instance },
	boarders: { any },
	mine: Model?,
	rays: () -> RaycastParams,
	lift: (position: Vector3, params: RaycastParams) -> Vector3,
}

--[[ What the lines are weighed against of the mast, near enough to `middle`
     to come between a camera there and the team or the hover: what the
     engine's casts look at (the mast itself, or only the parts anybody can
     see where it has others that nobody can), and the boxes of the parts no
     cast finds (CanQuery off, as every part of the preview's stand-in mast
     is). ]]
local function mastParts(mast: { Instance }, middle: Vector3): ({ Instance }, { Box })
	local cast: { Instance }, blind: { Box }, unseen = {}, {}, false
	local function weigh(part: Instance)
		if not part:IsA("BasePart") then
			return
		end
		local half = part.Size / 2
		local gap = part.Position - middle
		local reach = half.Magnitude
		if
			Vector3.new(gap.X, 0, gap.Z).Magnitude - reach > MAST_REACH
			or gap.Y - reach > MAST_TALL
			or gap.Y + reach < -MAST_TALL
		then
			return
		end
		if part.Transparency >= INVISIBLE then
			unseen = unseen or part.CanQuery
		elseif part.CanQuery then
			table.insert(cast, part)
		else
			table.insert(blind, { cf = part.CFrame, half = half })
		end
	end
	for _, root in mast do
		weigh(root)
		for _, descendant in root:GetDescendants() do
			weigh(descendant)
		end
	end
	return if cast[1] and not unseen then mast else cast, blind
end

--[[ The World as it is round `bodies`: rays for the map and everything solid
     of the mast, and casts as wide as a berth's `pad` for all of the mast's
     parts. ]]
local function liveWorld(spec: Spec, cast: { Instance }, blind: { Box }, bodies: { Body }): World
	--[[ A box is not always the shape of what is in it: that of a guy wire made
	     as one mesh, from the top of the mast to its anchor, takes in half the
	     site, and counted as solid it would leave no place to stand at all.
	     Nobody stands inside a part, so a box with a survivor in it is one of
	     those, and is let go. ]]
	local boxes: { Box } = {}
	for _, box in blind do
		local hollow = false
		for _, body in bodies do
			hollow = hollow or crosses(box, body.root, body.head, 0)
		end
		if not hollow then
			table.insert(boxes, box)
		end
	end
	local solid = spec.rays()
	local onMast = RaycastParams.new()
	onMast.FilterType = Enum.RaycastFilterType.Include
	onMast.FilterDescendantsInstances = cast
	local roundMast = OverlapParams.new()
	roundMast.FilterType = Enum.RaycastFilterType.Include
	roundMast.FilterDescendantsInstances = cast
	roundMast.MaxParts = 1

	--[[ Whether anything anybody can see stands between two points: looked for
	     from `from`, since a ray does not see what it starts in. What nobody
	     can see is looked past, now and from then on. ]]
	local function blocked(from: Vector3, to: Vector3): boolean
		for _ = 1, 12 do
			local hit = Workspace:Raycast(from, to - from, solid)
			if not hit then
				return false
			end
			local part = hit.Instance
			if not part:IsA("BasePart") or part:IsA("Terrain") or part.Transparency < INVISIBLE then
				return true
			end
			solid:AddToFilter(part)
		end
		return true
	end

	local function masted(eye: Vector3, point: Vector3, short: number, pad: number): boolean
		local gap = point - eye
		local far = gap.Magnitude
		if far <= short then
			return false
		end
		local way = gap * ((far - short) / far)
		if cast[1] and pad > 0 and Workspace:Spherecast(eye, pad, way, onMast) then
			return true
		end
		for _, box in boxes do
			if crosses(box, eye, eye + way, pad) then
				return true
			end
		end
		return false
	end

	return {
		masted = masted,
		sees = function(eye: Vector3, point: Vector3, short: number): boolean
			local gap = point - eye
			local far = gap.Magnitude
			if far <= short then
				return true
			end
			return not blocked(eye, eye + gap * ((far - short) / far)) and not masted(eye, point, short, 0)
		end,
		lift = function(spot: Vector3): Vector3?
			--[[ aboveGround looks down from eight studs over the camera and stands
			     it two over what it finds, and what nobody can see (a trigger's
			     box, a safe zone) is no ground: met here first, it is looked past
			     from now on. ]]
			blocked(spot + UP * 8, spot - UP * 2)
			local lifted = spec.lift(spot, solid)
			return if lifted.Y - spot.Y <= LIFT_MOST then lifted else nil
		end,
		room = function(eye: Vector3, berth: Berth): boolean
			if blocked(eye, eye + UP * berth.lens) then
				return false
			end
			for turn = 0, 315, 45 do
				local way = Vector3.new(math.cos(math.rad(turn)), 0, math.sin(math.rad(turn)))
				if blocked(eye, eye + way * berth.lens) then
					return false
				end
			end
			--[[ The engine's bounds query goes by the box round each part, not by
			     its shape, and that guy wire's has every lens round the team in
			     it. So it is asked only for the quick answer, that nothing of the
			     mast is near; what it does find is looked for with short rays,
			     which meet the shapes themselves. ]]
			if cast[1] and #Workspace:GetPartBoundsInRadius(eye, berth.mast, roundMast) > 0 then
				for _, way in ROUND do
					if Workspace:Raycast(eye, way * berth.mast, onMast) then
						return false
					end
				end
			end
			for _, box in boxes do
				if crosses(box, eye, eye, berth.mast) then
					return false
				end
			end
			return true
		end,
	}
end

--[[ The box round a part at `cf`, as its lowest and its highest corner. The
     longest of its sides counts for no more than the middle one, at the end
     nearest `by`: one mesh of a helmet and its antenna is the helmet, and a
     sword on somebody's back is as wide as its blade. But (`tall`) as high as
     it is: a rocket on their back stands in the way from end to end. ]]
local function boxOf(cf: CFrame, size: Vector3, by: Vector3, tall: boolean): (Vector3, Vector3)
	local half = size / 2
	local thin, long = math.min(half.X, half.Y, half.Z), math.max(half.X, half.Y, half.Z)
	local middle = half.X + half.Y + half.Z - thin - long
	local at, reach = cf.Position, Vector3.zero
	for axis, side in { half.X, half.Y, half.Z } do
		local way = if axis == 1 then cf.RightVector elseif axis == 2 then cf.UpVector else cf.LookVector
		local over = math.max(side - middle, 0)
		local shift = way * math.clamp((by - cf.Position):Dot(way), -over, over)
		at += if tall then Vector3.new(shift.X, 0, shift.Z) else shift
		local short = side - over
		reach += Vector3.new(
			math.abs(way.X) * short,
			math.abs(way.Y) * (if tall then side else short),
			math.abs(way.Z) * short
		)
	end
	return at - reach, at + reach
end

--[[ A body as the shot weighs it. What it wears with its head inside it (a
     helmet, hair) is its head, on screen; anything else it wears over its
     neck, and anything under it, is one thing each that can stand in the way.
     None of them counts for more than HUGE either way, or somebody inside a
     balloon could be shown from nowhere. ]]
local HUGE = 1.6
local DRUM = 1.2
local TRUNK = Vector3.new(2, 1, 0.5) -- half of a body with its arms down, round its root
local function bodyOf(model: Model, root: BasePart): Body
	-- Measured the way they face, or a helmet turned to the map's axes would come out half as wide again.
	local own = CFrame.lookAt(root.Position, root.Position + flat(root.CFrame.LookVector))
	local head = model:FindFirstChild("Head")
	local at, half, wide = UP * 1.5, 0.6, FACE
	if head and head:IsA("BasePart") then
		at, half = own:PointToObjectSpace(head.Position), head.Size.Y / 2
		-- As wide as its own mesh, which may be a helmet; any other head is a mesh inside a part of another size.
		wide = if head:IsA("MeshPart") then math.max(FACE, head.Size.X / 2, head.Size.Z / 2) else FACE
	end
	local neck = at.Y - half
	local low, high = at - Vector3.new(wide, half, wide), at + Vector3.new(wide, half, wide)
	local hat: { Vector3 }, pack: { Vector3 }, bare = {}, {}, true
	for _, part in model:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.Transparency < INVISIBLE
			and part:FindFirstAncestorWhichIsA("Accoutrement")
		then
			local there = own:ToObjectSpace(part.CFrame)
			local from, to = boxOf(there, part.Size, at, false)
			if at:Max(from) == at and at:Min(to) == at then
				low, high, bare = low:Min(from), high:Max(to), false
			else
				from, to = boxOf(there, part.Size, at, true)
				local other = if (from.Y + to.Y) / 2 > neck then hat else pack
				other[1] = if other[1] then other[1]:Min(from) else from
				other[2] = if other[2] then other[2]:Max(to) else to
			end
		end
	end
	local function eggOf(from: Vector3, to: Vector3): Egg
		local size = (to - from) / 2
		return {
			at = own:PointToWorldSpace((from + to) / 2),
			wide = math.clamp(math.max(size.X, size.Z), 0.1, HUGE),
			tall = math.clamp(size.Y, 0.1, HUGE),
		}
	end
	local whole = eggOf(Vector3.new(low.X, math.max(low.Y, neck), low.Z), high)
	-- A head with nothing on it is nearer a drum than an egg, and hides as much as one DRUM as large.
	local bulk: { Egg } = { whole }
	if bare then
		bulk[1] = { at = whole.at, wide = whole.wide * DRUM, tall = whole.tall * DRUM }
	end
	for _, box in { hat, pack } do
		if box[1] then
			table.insert(bulk, eggOf(box[1], box[2]))
		end
	end
	return {
		root = root.Position,
		head = whole.at,
		chin = whole.at - UP * whole.tall,
		crown = whole.at + UP * whole.tall,
		wide = whole.wide,
		chest = root.Position + UP * 0.3,
		trunk = { cf = own, half = TRUNK },
		bulk = bulk,
	}
end

--[[ The boarders as the shot weighs them: those within GROUP of you, or of
     where the team boards from on a screen whose player does not. ]]
local function bodiesOf(spec: Spec): ({ Body }, number?)
	local all: { Body }, mine: Body? = {}, nil
	for _, boarder in spec.boarders do
		local model: Model? = boarder.model
		local root = model and model.Parent and model:FindFirstChild("HumanoidRootPart")
		if model and root and root:IsA("BasePart") then
			local body = bodyOf(model, root)
			table.insert(all, body)
			if model == spec.mine then
				mine = body
			end
		end
	end
	local round = if mine then mine.root else spec.frame.board + UP * 2.5
	local bodies: { Body }, index: number? = {}, nil
	for _, body in all do
		if (body.root - round).Magnitude <= GROUP then
			table.insert(bodies, body)
			if body == mine then
				index = #bodies
			end
		end
	end
	return bodies, index
end

--[[
	The step CutsceneController calls every frame, with the cutscene's time,
	before it places the camera: true once Spotted is settled (or past), and it
	need not be called again. The mast's parts are gathered at once, under the
	opening's black; everything else waits for LEAD before the shot, by when
	everybody stands where they will be found, and is spread over the frames
	from there to the shot.
]]
function CutsceneSpotted.watch(spec: Spec): (t: number) -> boolean
	local shot = SHOT.Spotted
	local frame = spec.frame
	local cast, blind = mastParts(spec.mast, frame.board)

	local settling = coroutine.create(function()
		local bodies, mine = bodiesOf(spec)
		local world = liveWorld(spec, cast, blind, bodies)
		local chosen, report = CutsceneSpotted.pick(frame, spec.centre, bodies, mine, world, coroutine.yield)
		frame.spotted = chosen
		-- For whoever is testing: what the shot is about to show, and from where.
		if RunService:IsStudio() and not chosen then
			print(
				string.format(
					"[CutsceneSpotted] found no place round you that shows anybody, so Spotted keeps its old place (places weighed: %d)",
					report.tried
				)
			)
		elseif RunService:IsStudio() then
			print(
				string.format(
					"[CutsceneSpotted] Spotted films from %s: %d of %d survivors in it%s%s, the helicopter %s (places weighed: %d)",
					report.place,
					report.shown,
					report.of,
					if report.half > 0 then string.format(" (%d half hidden)", report.half) else "",
					if not mine
						then ""
						elseif report.you == 2 then ", you among them"
						elseif report.you == 1 then ", you half hidden"
						else ", you not",
					if report.heli == 2
						then "in the shot"
						elseif report.heli == 1 then "only by its searchlight"
						else "not in the shot",
					report.tried
				)
			)
		end
	end)
	local left = 0 -- places there could still be to weigh
	local last: number? = nil -- the time of the frame before
	return function(t: number): boolean
		if t >= shot.to or coroutine.status(settling) == "dead" then
			return true
		elseif t < shot.from - LEAD then
			return false
		end
		--[[ This frame's share: of what could be left, as much as this frame is
		     of the time there is until the shot, so a slow screen weighs more a
		     frame and is done as soon. With the shot on, all there is time for:
		     the camera is placed once, and in this frame. ]]
		local passed = t - (last or t)
		local share, most = SLICE, if t < shot.from - RUSH then BUDGET else HURRY
		if t >= shot.from then
			share, most = math.huge, if last then HURRY else LATE
		elseif passed > 0 then
			share = math.max(share, math.ceil(left * passed / (shot.from - t)))
		end
		last = t
		local began, spent = os.clock(), false
		repeat
			local resumed, result = coroutine.resume(settling, spent)
			if not resumed then
				error(result, 0)
			elseif coroutine.status(settling) == "dead" then
				return true
			end
			left = result
			share -= 1
			spent = os.clock() - began > most
		until share <= 0 or spent and t < shot.from
		return false
	end
end

return CutsceneSpotted
