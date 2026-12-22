--!strict
--[[
	CutsceneSpotted — where the escape's Spotted camera stands, so that the
	survivors are in its picture whatever they stand beside.

	── WHY ─────────────────────────────────────────────────────────────────────
	Spotted is the moment the searchlight finds the team, and what it is for is
	seeing yourself found. CutsceneTimeline stands its camera six studs behind
	the team, looking up past their heads at the hover, and steps it round the
	radio mast's axis; that is all it can know, being arithmetic on a frame. But
	a team fights the finale from cover: beside a lattice several studs wide, in
	the lee of the mast's own hut, against a wall, in the two or three studs
	between any two of those. From there the shot looked through the lattice at
	half a helmet, with the helicopter behind the hut's roof; backed against a
	wall it was pulled in front of the team, and showed nobody at all.

	── WHAT IT DOES ────────────────────────────────────────────────────────────
	Once, just before the shot, it weighs the places a camera could stand
	round the team against what is really there, and takes the best (STAGES):

	  * the authored one (CutsceneTimeline's) first, and at once if it shows
	    everybody: nothing of the map or the mast between the lens and any of
	    them, each whole head in the picture, the helicopter in it and in the
	    open too;
	  * else round behind them, as low: straight behind and six studs off
	    first, further back for a team spread out, a little higher to see over
	    a shoulder, out to 80 degrees round, where the lens still holds them
	    and the helicopter together;
	  * and where no place behind them shows everybody with the helicopter
	    from near enough to you (FAR_FROM), from beside and in front of them
	    as well: the survivors alone, close, lit by the light that found them,
	    with the helicopter out of the picture;
	  * and where none of those will do, from over your head, all round you.

	Best is the one that shows you, your whole face; then the most of the
	others (every survivor within GROUP studs of you: one to four, or as many
	as board), one of them half hidden sooner than none of the helicopter;
	then with that in the shot, or else the survivors alone; then the nearest
	to you and to the authored one. None of them stands in a wall, in the mast
	or over a teammate, crosses the line the shots either side of it keep (the
	helicopter faces the same way on screen across both cuts, Reduce Motion on
	or off, or neither way), or cuts as a jump.

	All of that is asked for with room to spare: your shoulders clear of what
	you stand beside, the mast half a stud off every line of sight (ROOMY). A
	gap of two or three studs between the mast and its hut has none to spare.
	So where that search ends without the whole of your face, or with somebody
	left out, the same places are weighed once more with the room a head needs
	and no more (TIGHT); and while none of those has the whole of your face,
	some from close in, all round you: a passage or a niche two studs wide
	shows you only to a lens on its own line.

	With no place even then (a gap a body hardly fits in, walled on both
	sides) the shot plays from the authored one as it always did (placeCamera
	pulls it in front of what is behind it), and the output says so.

	What it settles goes on the frame (frame.spotted): CutsceneTimeline.camera
	films from it, its look held low enough to keep those heads whole above the
	bottom bar and turned enough to bring them well in from the side, its lens
	closing in only as far as leaves the helicopter in with them; and the
	searchlight comes to rest among those it shows. It touches nothing else, so
	there is nothing to give back.

	── HOW IT SEES ─────────────────────────────────────────────────────────────
	Along the lines from the lens to a survivor's head and to either side of it,
	and, for the whole of their face, to their chin, their crown and both
	cheeks, two ways:
	  * rays against everything the cutscene's rays see (the map, the mast's
	    walls and legs), looking through what nobody can see (INVISIBLE);
	  * and the radio mast's own parts by their shapes, however thin: a ray
	    slips between a lattice's struts, and a camera does not. Anything of
	    the mast within MAST_PAD of a line is in the way of it.

	── HOW IT IS CALLED ────────────────────────────────────────────────────────
	CutsceneController.play() asks `watch` for a step and calls it every frame
	before it places the camera; it does nothing until LEAD before the shot,
	and from then on each frame weighs its share of the places that could be
	left: as many as come to the same for every frame until the shot. So it is
	settled in time at any frame rate, and no frame carries the rest of it. Only
	a screen that starts the film with the shot already on weighs them all at
	once, under its own opening black.

	`pick` is the choice on its own, given what is round the team as a World:
	scripts/cutscene_previz.py ports it with a world of boxes, reading its
	numbers from here, and fails if it leaves out, or lets anything stand in
	front of, any of one to four survivors beside a mast, its hut, a building,
	a wall, between two of them, and the rest of its SPOTTED_SCENES.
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

--[[ A survivor as the shot weighs them: their root, the middle, the bottom
     and the top of their head, and their chest. ]]
export type Body = { root: Vector3, head: Vector3, chin: Vector3, crown: Vector3, chest: Vector3 }

--[[ How much room a place has to have (ROOMY, or TIGHT): how far out to
     either side of a head its two side lines pass, how far the mast is kept
     off every line, and how far the mast, and anything else, off the lens. ]]
export type Berth = { shoulder: number, pad: number, mast: number, lens: number }

--[[ What is round the team, asked a line at a time, with the room it is to have:
       sees    whether nothing at all stands between a camera at `eye` and
               `point`, up to `short` studs short of it;
       masted  whether any of the radio mast does;
       lift    `spot` clear of the ground, nil where that is no place for it;
       room    whether a lens at `eye` has air round it. ]]
export type World = {
	sees: (eye: Vector3, point: Vector3, short: number, berth: Berth) -> boolean,
	masted: (eye: Vector3, point: Vector3, short: number, berth: Berth) -> boolean,
	lift: (spot: Vector3) -> Vector3?,
	room: (eye: Vector3, berth: Berth) -> boolean,
}

--[[ What came of it, for the output: how many it shows of how many
     survivors, how many of those with some of their face hidden (`half`: past
     a teammate's shoulder, or over low cover), you (2 all of your face, 1 some
     of it, 0 not at all), the helicopter, from where, and how many places were
     weighed. ]]
export type Report = {
	shown: number,
	half: number,
	of: number,
	you: number,
	heli: boolean,
	place: string,
	tried: number,
}

-- Called before every place, with how many there could still be, that one among them, for a caller spreading the work.
type Pause = (left: number) -> ()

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
     seconds left or more: a place where everybody is seen costs many times one
     where nobody is, and eight of those together would drop a frame. What a
     frame leaves, the ones after it take (their share grows with it). ]]
local BUDGET = 0.004
local RUSH = 0.75

local GROUP = 30 -- studs from you within which a teammate is somebody the shot should show
--[[ No body's root nearer the lens than this: nearer, it fills the picture,
     and inside about a stud and a half of any of it the lens fades it out
     (CutsceneController's LENS_FADE_FAR). ]]
local NEAREST = 2.5
--[[ And not much further from you than FAR_FROM, by when you are getting small
     in it: every stud past that costs a place FAR_COST of the points `worth`
     gives it (with the helicopter in the shot 50, one survivor more 100). ]]
local FAR_FROM = 9
local FAR_COST = 6
--[[ A body between the lens and another hides them if the line to the middle
     of their head passes within BODY studs of it and under the top of its
     head, anywhere across it (DEEP studs before and past its middle). Their
     whole face, FACE studs either side of that and down to the chin, is clear
     of it only past its arms too: ARMS studs out, or over its shoulders
     (SHOULDERS over its root). ]]
local BODY = 1.1
local DEEP = 1
local FACE = 0.6
local ARMS = 2.2
local SHOULDERS = 1

--[[ A survivor is shown when the lines to the middle of their head and
     SHOULDER studs to either side of it are clear: the side ones up to BESIDE
     studs short of them, so a wall they lean on is beside them, not in front.
     And all of their face is when those to their chin, their crown and CHEEK
     studs to either side of its middle are too: cover no higher than a chin,
     or a post between two of those lines, hides near half a head from a lens
     that looked no further. ]]
local SHOULDER = 1.1
local BESIDE = 1.5
local CHEEK = 0.5
--[[ And the mast crowds the picture where it comes within MAST_PAD of a line
     AROUND studs to either side: of places as good, the one without it wins. ]]
local AROUND = 3

--[[ The mast's parts, as wide as this round each of them, stand in the way
     (half the gap between a lattice's struts); but the last REACHED studs to
     a survivor are left to the ray, or a strut beside their ear would count.
     No lens nearer than MAST_ROOM to one of them, nor LENS_ROOM to anything. ]]
local MAST_PAD = 0.5
local REACHED = 1
local MAST_ROOM = 1.5
local LENS_ROOM = 1
local ROOMY: Berth = { shoulder = SHOULDER, pad = MAST_PAD, mast = MAST_ROOM, lens = LENS_ROOM }
--[[ The same four for the second search: the side lines at the edges of the
     head itself, the mast only just off them, and the lens nearer to things
     (further than its near plane still, so it never sees into them). All of
     the above asks for over three studs clear round a head, and between the
     mast and its hut there are often two. What it finds loses TIGHT_COST, so
     that a place with room round it, showing as much, keeps the shot. ]]
local TIGHT_SHOULDER = 0.6
local TIGHT_PAD = 0.2
local TIGHT_MAST = 1
local TIGHT_LENS = 0.6
local TIGHT_COST = 10
local TIGHT: Berth = { shoulder = TIGHT_SHOULDER, pad = TIGHT_PAD, mast = TIGHT_MAST, lens = TIGHT_LENS }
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

--[[ The helicopter is in the shot when HELI_SHARE of these are, in the open
     and in the picture as the shot ends, its lens at its longest (each of
     LENSES tried for that in turn, the authored end of its creep first): its
     searchlight, either side of its cabin, its rotor's mast and its middle,
     over its pivot (the built-in's; one of your own is taken for its size). A
     place other than the authored one is only taken at once with HELI_WHOLE of
     them. ]]
local HULL = {
	Vector3.new(0, 2.2, -10.5),
	Vector3.new(-3.5, 6, 0),
	Vector3.new(3.5, 6, 0),
	Vector3.new(0, 12, 0),
	Vector3.new(0, 7.3, 3.55),
}
local HELI_SHARE = 0.6
local HELI_WHOLE = 0.8
local LENSES = { CUT.SpottedFovEnd, (CUT.SpottedFovEnd + CUT.Fov) / 2, CUT.Fov }

--[[ The cuts either side, as scripts/cutscene_previz.py holds every one: the
     helicopter never facing one way on screen before and the other after
     (less than NEUTRAL of side-on is neither), and the camera moved JUMP_MOVE
     studs or turned JUMP_ANGLE degrees at least. ]]
local NEUTRAL = 0.2
local JUMP_MOVE = 15
local JUMP_ANGLE = 25

--[[ The places tried after the authored one, a stage at a time and in each
     the nearest it first (`cost`): how many degrees round the team from
     straight behind them (away from the landing zone), how many studs back
     from the rearmost of them, and how many up from the authored height.
       1  behind them, out to 80 degrees round, the furthest the lens holds
          them and the helicopter together;
       2  `alone`, from beside them round to in front, while the best of those
          leaves out somebody or the helicopter, or is far from you;
       3  `alone`, from over your head, all round you, while you are left out
          (a team packed into an alcove with you at the back of it), or the
          best so far looks up at a helicopter that something hides; and in
          the second search (TIGHT) while anybody is;
       4  `alone`, close in, from beside you round to in front of you, in
          steps small enough that one of them looks down whatever passage you
          stand in, on a level with you or over the head of somebody in it
          with you, and
       5  the same from behind you: both in the second search only, and only
          while none of the others has the whole of your face. ]]
type Place = { turn: number, out: number, up: number, cost: number }
local STAGES: { { alone: boolean, places: { Place } } } = {}
for _, stage in
	{
		{ alone = false, turns = { 0, 20, 40, 60, 80 }, outs = { 6, 4.5, 8, 10, 12 }, ups = { 0, 1.5, 2.5 } },
		{ alone = true, turns = { 90, 105, 130, 155, 180 }, outs = { 6, 8, 4.5, 3.5 }, ups = { 0, 2, 3.5 } },
		{ alone = true, turns = { 180, 150, 120, 90, 60, 30, 0 }, outs = { 6, 4.5, 8 }, ups = { 3.5, 5, 7 } },
		{
			alone = true,
			turns = { 90, 100, 110, 120, 130, 140, 150, 160, 170, 180 },
			outs = { 3.5 },
			ups = { 0, 4 },
		},
		{ alone = true, turns = { 0, 10, 20, 30, 40, 50, 60, 70, 80 }, outs = { 3.5 }, ups = { 0, 4 } },
	}
do
	local places: { Place } = {}
	for _, turn in stage.turns do
		for _, out in stage.outs do
			for _, up in stage.ups do
				for sign = 1, -1, -2 do
					if sign == 1 or turn % 180 ~= 0 then
						local cost = turn / 20
							+ math.abs(out - 6) / 2.5
							+ up / 2
							+ (if sign < 0 then 0.1 else 0)
						table.insert(places, { turn = turn * sign, out = out, up = up, cost = cost })
					end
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
	table.insert(STAGES, { alone = stage.alone, places = places })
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
	--[[ What the shot looks at, and through what lens, from its start to its
	     end, and under Reduce Motion throughout. ]]
	local moments: { { subject: Vector3, fov: number } } = {}
	local halfway, ending = (shot.from + shot.to) / 2, shot.to - 0.01
	for k = 0, 6 do
		local t = shot.from + (ending - shot.from) * k / 6
		local _, subject, fov = CutsceneTimeline.camera(t, bare, false, middleAt(t))
		table.insert(moments, { subject = subject, fov = fov })
	end
	local last = moments[#moments]
	local _, hover, stillFov = CutsceneTimeline.camera(halfway, bare, true, middleAt(halfway))
	table.insert(moments, { subject = hover, fov = stillFov })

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
	local hull: { Vector3 } = {}
	local hovering = CutsceneTimeline.helicopter(ending, frame)
	for _, point in HULL do
		table.insert(hull, hovering:PointToWorldSpace(point))
	end

	-- Whether one of the others stands in front of body `index`, seen from `eye`: of the middle of its head, or of any of its `face`.
	local function behindAnother(eye: Vector3, index: number, face: boolean): boolean
		local to = (if face then bodies[index].chin else bodies[index].head) - eye
		local run = to.X * to.X + to.Z * to.Z
		for k, other in bodies do
			if k ~= index and run > 1e-6 then
				local offset = other.root - eye
				local s = (offset.X * to.X + offset.Z * to.Z) / run
				if s > 0 and s < 0.95 then
					local miss = Vector3.new(offset.X - to.X * s, 0, offset.Z - to.Z * s).Magnitude
						- (if face then FACE * s else 0)
					local across = DEEP / math.sqrt(run)
					local height = eye.Y + math.min(to.Y * (s - across), to.Y * (s + across))
					if
						(miss < BODY and height < other.crown.Y)
						or (face and miss < ARMS and height < other.root.Y + SHOULDERS)
					then
						return true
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
	     longest: a look at the helicopter, or at `at` instead of it. Those
	     points are down the middle of each head, so the sides of yours are
	     asked for as well, and the edges of its top toward the lens and away
	     from it (up to the bar), or the picture's own edge could cut into it
	     from close by. ]]
	local function holds(
		eye: Vector3,
		shown: { number },
		heads: { Vector3 },
		at: Vector3?,
		lens: number
	): boolean
		local sides: { Vector3 }, tops: { Vector3 } = {}, {}
		if mine and table.find(shown, mine) then
			local head, crown = bodies[mine].head, bodies[mine].crown
			local along = flat(head - eye) * FACE
			local across = along:Cross(UP)
			sides = { head + across, head - across }
			tops = { crown + along, crown - along }
		end
		local before: Vector3?, through = nil, 0
		for _, moment in moments do
			local subject, fov = at or moment.subject, math.max(moment.fov, lens)
			if subject ~= before or fov ~= through then -- most are the same again, looking at the survivors alone
				before, through = subject, fov
				local look, fits = CutsceneTimeline.heldLook(eye, subject, fov, heads)
				for _, side in sides do
					fits = fits and CutsceneTimeline.inFrame(eye, look, fov, side)
				end
				for _, top in tops do
					fits = fits and CutsceneTimeline.inFrame(eye, look, fov, top, 1)
				end
				if not fits then
					return false
				end
			end
		end
		return true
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

	--[[ How good a place is by what it shows: you (Report's), how many whole
	     faces and how many half hidden, what is in it with them (`view`),
	     chests as well, and the mast kept off to either side (`airy`, of 2).
	     You outweigh all the rest together. One survivor more, seen at all,
	     outweighs having the helicopter in it, and having that outweighs one
	     of them whole sooner than half hidden; the rest settles between places
	     as good, with how far each is from the authored one, and from you (its
	     `cost`). ]]
	local function worth(
		you: number,
		whole: number,
		half: number,
		view: number,
		chests: number,
		airy: number
	): number
		return 2000 * you + 100 * whole + 60 * half + view + 2 * chests / #bodies + airy / 2
	end
	--[[ The helicopter in the shot, and the more of it the better; else the
	     survivors alone; and least, by more than the furthest of those places
	     costs, a look past them up at a helicopter with too little of it in
	     sight (`seen`) to count, which is a picture of the wall in front of it
	     with somebody in a corner. ]]
	local function viewOf(alone: boolean, seen: number): number
		if alone then
			return 15
		end
		return 10 * seen + (if seen >= HELI_SHARE - 1e-6 then 50 else -15)
	end

	local everybody: { Vector3 } = {}
	for _, body in bodies do
		table.insert(everybody, body.root)
	end
	local team = meanOf(everybody)
	local taken: Spotted?, takenScore: number, takenReport: Report? = nil, -math.huge, nil
	local takenNear = false -- no further from you than FAR_FROM
	local tried = 0

	--[[ A camera at `eye`, `cost` of how good it is lost by where it is: taken
	     if it is better than what has been so far (a place that cannot be is
	     let go as soon as that shows, before the dearer questions). Returns
	     whether nothing could be better. ]]
	local function weigh(eye: Vector3, place: string, alone: boolean, cost: number, berth: Berth): boolean
		local authored = cost == 0
		if berth == TIGHT then
			cost += TIGHT_COST
		end
		for _, body in bodies do
			if (body.root - eye).Magnitude < NEAREST then
				return false
			end
		end
		local distance = ((if mine then bodies[mine].root else team) - eye).Magnitude
		cost += FAR_COST * math.max(distance - FAR_FROM, 0)
		local function beaten(you: number, whole: number, half: number): boolean
			return worth(you, whole, half, viewOf(alone, 1), whole + half, 2) - cost <= takenScore
		end
		if beaten(2, #bodies, 0) then
			return false -- not even with everybody whole in it
		end
		-- Whether somebody is seen from there at all, and whether all of their face is.
		local function inSight(index: number): boolean
			local head = bodies[index].head
			local across = flat(head - eye):Cross(UP) * berth.shoulder
			return not behindAnother(eye, index, false)
				and world.sees(eye, head, 0, berth)
				and world.sees(eye, head + across, BESIDE, berth)
				and world.sees(eye, head - across, BESIDE, berth)
		end
		local function faceInSight(index: number): boolean
			local body = bodies[index]
			local cheek = flat(body.head - eye):Cross(UP) * CHEEK
			return not behindAnother(eye, index, true)
				and world.sees(eye, body.chin, 0, berth)
				and world.sees(eye, body.crown, 0, berth)
				and world.sees(eye, body.head + cheek, 0, berth)
				and world.sees(eye, body.head - cheek, 0, berth)
		end

		-- How well each is, as Report has you. You first, then the others.
		local sight: { number } = {}
		if mine then
			sight[mine] = if not inSight(mine) then 0 elseif faceInSight(mine) then 2 else 1
			if beaten(sight[mine], #bodies, 0) then
				return false
			end
		end
		local order: { number } = {}
		for index in bodies do
			if index ~= mine then
				sight[index] = if inSight(index) then 2 else 0
			end
			if sight[index] > 0 then
				table.insert(order, index)
			end
		end
		local function counted(list: { number }): (number, number, number)
			local you, whole, half = if mine then 0 else 2, 0, 0
			for _, index in list do
				if index == mine then
					you = sight[index]
				end
				if sight[index] == 2 then
					whole += 1
				else
					half += 1
				end
			end
			return you, whole, half
		end
		if #order == 0 or beaten(counted(order)) then
			return false
		end
		for _, index in order do
			if index ~= mine and not faceInSight(index) then
				sight[index] = 1
			end
		end
		if beaten(counted(order)) then
			return false
		end
		table.sort(order, function(a: number, b: number): boolean
			if a == mine or b == mine then
				return a == mine and b ~= mine
			end
			local from, to = (bodies[a].head - eye).Magnitude, (bodies[b].head - eye).Magnitude
			return if from ~= to then from < to else a < b
		end)
		-- And of those, whose heads the picture holds together.
		local shown: { number } = {}
		for _, index in order do
			table.insert(shown, index)
			local heads, middle = headsOf(shown)
			if not holds(eye, shown, heads, if alone then middle else nil, CUT.Fov) then
				table.remove(shown)
			end
		end
		local you, whole, half = counted(shown)
		if #shown == 0 or beaten(you, whole, half) or not world.room(eye, berth) then
			return false
		end
		local roots: { Vector3 } = {}
		for _, index in shown do
			table.insert(roots, bodies[index].root)
		end
		local heads, middle = headsOf(shown)
		local at = if alone then middle else nil
		--[[ Its lens closing no further than has them all in, and the most of the
		     helicopter in with them. ]]
		local open: { Vector3 } = {}
		for _, point in if alone then {} else hull do
			if world.sees(eye, point, 0, berth) then
				table.insert(open, point)
			end
		end
		local seen, lens = -1, CUT.Fov
		for _, longest in LENSES do
			if seen < HELI_WHOLE - 1e-6 and holds(eye, shown, heads, at, longest) then
				local look = CutsceneTimeline.heldLook(eye, last.subject, longest, heads)
				local held = if alone then 1 else 0
				for _, point in open do
					if CutsceneTimeline.inFrame(eye, look, longest, point, 1) then
						held += 1 / #hull
					end
				end
				if held > seen + 1e-6 then
					seen, lens = held, longest
				end
			end
		end
		seen = if alone then 0 else math.max(seen, 0)
		local chosen: Spotted = { eye = eye, heads = heads, at = at, lens = lens, light = meanOf(roots) - UP }
		if not cutsWell(chosen) then
			return false
		end

		local chests = 0
		for _, index in shown do
			if world.sees(eye, bodies[index].chest, 0, berth) then
				chests += 1
			end
		end
		local first = bodies[shown[1]].head
		local beside = flat(first - eye):Cross(UP) * AROUND
		local airy = 0
		for _, point in { first + beside, first - beside } do
			if not world.masted(eye, point, BESIDE, berth) then
				airy += 1
			end
		end
		local score = worth(you, whole, half, viewOf(alone, seen), chests, airy) - cost
		if score > takenScore then
			taken, takenScore, takenNear = chosen, score, distance <= FAR_FROM
			takenReport = {
				shown = #shown,
				half = half,
				of = #bodies,
				you = you,
				heli = seen >= HELI_SHARE - 1e-6,
				place = place,
				tried = 0,
			}
		end
		local enough = alone or seen >= (if authored then HELI_SHARE else HELI_WHOLE) - 1e-6
		return whole == #bodies and chests == #bodies and airy == 2 and enough and distance <= FAR_FROM
	end

	local anchors = { team }
	if mine and #bodies > 1 then
		table.insert(anchors, bodies[mine].root)
	end
	local all = 1 -- places a search goes through, at the most
	for number, stage in STAGES do
		all += #stage.places * (if number < 3 then #anchors else 1)
	end
	local left = 0 -- and that are still to come
	-- Whether the best so far has the helicopter in it, or is of them alone: not a look up at what hides it.
	local function framed(): boolean
		return takenReport ~= nil and taken ~= nil and (takenReport.heli or taken.at ~= nil)
	end

	-- The authored place, then each of STAGES as far as it has to go.
	local function search(berth: Berth)
		local function try(spot: Vector3?, place: string, alone: boolean, cost: number): boolean
			if pause then
				pause(left)
			end
			left -= 1
			tried += 1
			return spot ~= nil and weigh(spot, place, alone, cost, berth)
		end
		local home = CutsceneTimeline.camera(halfway, bare, false, middleAt(halfway))
		if try(world.lift(home), "the authored place", false, 0) then
			return
		end
		for number, stage in STAGES do
			local best = takenReport
			if number >= 4 and berth == ROOMY then
				return -- those are the second search's
			elseif best and best.you == 2 then
				local whole = best.shown - best.half == #bodies
				if
					number == 2 and whole and best.heli and takenNear
					or number == 3 and framed() and (berth == ROOMY or best.shown == #bodies)
					or number >= 4
				then
					return
				end
			end
			for index, anchor in anchors do
				local back = flat(anchor - frame.lz)
				for _, place in if number < 3 or index == #anchors then stage.places else {} do
					local out = CFrame.Angles(0, math.rad(place.turn), 0) * back
					-- From the team's middle, back past the rearmost of them.
					local behind = 0
					for _, root in if index == 1 and number < 3 then everybody else {} do
						behind = math.max(behind, (root - anchor):Dot(out))
					end
					local spot = anchor + out * (place.out + behind) + UP * place.up
					local where = string.format(
						"%d degrees round, %.1f studs off, %g up%s",
						place.turn,
						place.out + behind,
						place.up,
						if stage.alone then ", without the helicopter" else ""
					)
					local cost = place.cost + (index - 1) / 2
					if try(world.lift(spot), where, stage.alone, cost) then
						return
					end
				end
			end
		end
	end
	if bodies[1] then
		left = 2 * all
		search(ROOMY)
		if not takenReport or takenReport.you < 2 or takenReport.shown < #bodies or not framed() then
			-- Nothing there with room to spare: whatever a head alone has the room for.
			left = all
			search(TIGHT)
		end
	end
	local report: Report = takenReport
		or {
			shown = 0,
			half = 0,
			of = #bodies,
			you = 0,
			heli = false,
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

type Box = { cf: CFrame, half: Vector3 }

--[[ Whether the line from `a` to `b` passes within `pad` of a box. ]]
local function crosses(box: Box, a: Vector3, b: Vector3, pad: number): boolean
	local from = box.cf:PointToObjectSpace(a)
	local way = box.cf:PointToObjectSpace(b) - from
	local low, high = 0, 1
	for _, axis in
		{ { from.X, way.X, box.half.X }, { from.Y, way.Y, box.half.Y }, { from.Z, way.Z, box.half.Z } }
	do
		local start, step, reach = axis[1], axis[2], axis[3] + pad
		if math.abs(step) < 1e-9 then
			if math.abs(start) > reach then
				return false
			end
		else
			local t0, t1 = (-reach - start) / step, (reach - start) / step
			low, high = math.max(low, math.min(t0, t1)), math.min(high, math.max(t0, t1))
			if low > high then
				return false
			end
		end
	end
	return true
end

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

	local function masted(eye: Vector3, point: Vector3, short: number, berth: Berth): boolean
		local gap = point - eye
		local far = gap.Magnitude
		if far <= short then
			return false
		end
		local way = gap * ((far - short) / far)
		if cast[1] and Workspace:Spherecast(eye, berth.pad, way, onMast) then
			return true
		end
		for _, box in boxes do
			if crosses(box, eye, eye + way, berth.pad) then
				return true
			end
		end
		return false
	end

	return {
		masted = masted,
		sees = function(eye: Vector3, point: Vector3, short: number, berth: Berth): boolean
			local gap = point - eye
			local far = gap.Magnitude
			if far <= short then
				return true
			end
			return not blocked(eye + gap * ((far - short) / far), eye)
				and not masted(eye, point, math.max(short, REACHED), berth)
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

--[[ The boarders as the shot weighs them: those within GROUP of you, or of
     where the team boards from on a screen whose player does not. ]]
local function bodiesOf(spec: Spec): ({ Body }, number?)
	local all: { Body }, mine: Body? = {}, nil
	for _, boarder in spec.boarders do
		local model: Model? = boarder.model
		local root = model and model.Parent and model:FindFirstChild("HumanoidRootPart")
		if model and root and root:IsA("BasePart") then
			local head = model:FindFirstChild("Head")
			local at, half = root.Position + UP * 1.5, 0.6
			if head and head:IsA("BasePart") then
				at, half = head.Position, head.Size.Y / 2
			end
			local body: Body = {
				root = root.Position,
				head = at,
				chin = at - UP * half,
				crown = at + UP * half,
				chest = root.Position + UP * 0.3,
			}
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
					"[CutsceneSpotted] no place round you shows anybody, so Spotted keeps its old place (places weighed: %d)",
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
					if report.heli then "in the shot" else "not in the shot",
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
		     frame and is done as soon. With the shot on, all of it: the camera
		     is placed once, and in this frame. ]]
		local passed = t - (last or t)
		last = t
		local share = SLICE
		if t >= shot.from then
			share = math.huge
		elseif passed > 0 then
			share = math.max(share, math.ceil(left * passed / (shot.from - t)))
		end
		local began = os.clock()
		repeat
			local resumed, result = coroutine.resume(settling)
			if not resumed then
				error(result, 0)
			elseif coroutine.status(settling) == "dead" then
				return true
			end
			left = result
			share -= 1
		until share <= 0 or t < shot.from - RUSH and os.clock() - began > BUDGET
		return false
	end
end

return CutsceneSpotted
