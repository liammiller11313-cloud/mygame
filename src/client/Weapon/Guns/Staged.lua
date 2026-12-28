--!strict
--[[
	Staged — the guns that are loaded like no other: the revolver, the flare gun, the launchers, the
	machine guns with a belt, the rifle with a bolt, the crossbow, and the two out of a game pass.

	What each of them does is written down in Guns/Plays, as scenes: when which piece moves and how
	far, where either hand is, what it carries, how the gun is held and what is heard. A scene is
	played by the clock of the reload, or in seconds after a shot, and this is what plays it. It
	knows no gun. Where a hand goes is always the name of a piece, or home, or out of the picture, so
	the same scene fits two machine guns that are built quite differently.

	A reload that is broken off, by a shot or by putting the gun away, goes back from wherever it had
	come to: the pieces to their places, the hands to theirs, and what a hand was bringing is gone.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)
local Warhead = require(Shared.Util.Warhead)

local Plays = require(script.Parent.Plays)
local Rig = require(script.Parent.Rig)

type Rig = Rig.Rig
type Scene = Plays.Scene
type Play = Plays.Play

local Staged = {}

local share, smooth, bump = Rig.share, Rig.smooth, Rig.bump
local IDENTITY = CFrame.identity

-- How long after its moment a thing may still happen: nobody is looking while a menu lies over the gun.
local LATE = 0.27
--[[ Where a hand goes when it leaves the picture, from where it holds the gun, seen from the hip:
     down and to its own side, far enough for what it takes along to be out as well. ]]
local AWAY = Vector3.new(-0.45, -1.35, 0.45)
-- Where a gun with spare rockets on its back has them, at its full size, when they are no pieces of their own.
local BACK = Vector3.new(-0.1, 0.2, 1)
-- The share of a scene in which a piece and a hand come into it from wherever they were.
local INTO = 0.05
-- How fast a piece goes home when a reload is broken off, in its whole reaches a second, and a hand.
-- And how near to where it goes a hand is as good as there.
local HOMEWARD, LETS_GO = 7, 14
local NEARLY = 0.15
-- One that is let go: studs a second faster every second, turns a second, and gone.
local FALLS, TUMBLES, GONE = 24, 5, 0.5
-- How long the finger is on the trigger. When the thumb has the hammer back after a shot, from and to.
local PULL = 0.09
local THUMB = { 0.09, 0.24 }
-- When what a hammer struck is shut again.
local SHUTS = { 0.3, 0.42 }

local state = {
	play = nil :: Play?,
	one = false,
	ammo = -1,
	full = 1,
	-- The clock of the reload, or -1, and seconds since the last shot.
	u = -1,
	since = 9,
	-- What the reload began with: nothing in it, how many it lacked, and how many of those there are to bring.
	empty = false,
	lacks = 1,
	brings = 1,
	-- What was fired last is still in the chamber, for the bolt to throw out.
	holds = false,
	-- Which of the spare rockets a hand takes this time: the last of those that are left.
	spare = GunPieces.Spare .. GunPieces.Spares,
	-- How many shots its cylinder has turned by.
	turned = 0,
	-- Where the hands are, from where they hold the gun, and where they were as the scene began.
	left = Vector3.zero,
	right = Vector3.zero,
	leftFrom = Vector3.zero,
	rightFrom = Vector3.zero,
	seenArm = true,
	-- How far each piece was as the scene began, in its first motion and in its second.
	from = {} :: { [string]: number },
	fromSpun = {} :: { [string]: number },
	-- What was let go: how long ago, and from where.
	fell = {} :: { [string]: { age: number, from: CFrame } },
	pose = { 0, 0, 0, 0, 0, 0 },
	turn = IDENTITY,
	place = Vector3.zero,
}
-- What can be seen just now of the pieces that cannot always be.
local seen: { [string]: boolean } = {}
local often: { [string]: boolean } = {}
-- And of those, what is only there while nothing is loaded.
local spent: { [string]: boolean } = {}

local function rest()
	state.ammo = -1
	state.u = -1
	state.since = 9
	state.empty = false
	state.lacks = 1
	state.brings = 1
	state.holds = false
	state.spare = GunPieces.Spare .. GunPieces.Spares
	state.turned = 0
	state.left = Vector3.zero
	state.right = Vector3.zero
	state.leftFrom = Vector3.zero
	state.rightFrom = Vector3.zero
	state.seenArm = true
	table.clear(state.from)
	table.clear(state.fromSpun)
	table.clear(state.fell)
	table.clear(seen)
	table.clear(often)
	table.clear(spent)
	state.pose = { 0, 0, 0, 0, 0, 0 }
	state.turn = IDENTITY
	state.place = Vector3.zero
end

-- Which play a gun is loaded by, from the pieces it has.
local function playOf(rig: Rig): Play?
	local has: { [string]: boolean } = {}
	for name, piece in rig.pieces do
		has[name] = true
		has[name .. "~"] = piece.spin ~= nil
	end
	return Plays.of(has)
end

function Staged.fits(rig: Rig): boolean
	return playOf(rig) ~= nil
end

--[[ Where the left hand of a gun that is held in one is when it comes for the reload: at what it
     brings. The arm is built there, before the pieces are looked over. ]]
function Staged.palmOf(built: Model): Vector3?
	local pivot = built:GetPivot()
	local has: { [string]: BasePart } = {}
	for _, part in built:GetDescendants() do
		local name = if part:IsA("BasePart") then part:GetAttribute(GunPieces.Attribute) else nil
		if typeof(name) == "string" then
			has[name] = part :: BasePart
		end
	end
	local play = Plays.of(has)
	local brought = if play and play.brings then has[play.brings] else nil
	local knob = brought and brought:FindFirstChild(GunPieces.Knob)
	return if knob and knob:IsA("Attachment") then pivot:PointToObjectSpace(knob.WorldPosition) else nil
end

-- The arm that only comes for the reload is taken out of the picture, and not only moved.
local function showArm(rig: Rig, visible: boolean)
	if state.seenArm == visible then
		return
	end
	state.seenArm = visible
	for _, limb in rig.arm do
		limb.part.Transparency = if visible then 0 else 1
		for _, child in limb.part:GetChildren() do
			if child:IsA("Decal") then
				child.Transparency = if visible then 0 else 1
			end
		end
	end
end

function Staged.start(rig: Rig, magazine: number, one: boolean)
	rest()
	local play = playOf(rig)
	state.play = play
	state.full = math.max(magazine, 1)
	state.one = one
	if not play then
		return
	end
	local brought = if play.brings then rig.pieces[play.brings] else nil
	if one then
		rig.hold = if brought then brought.knob or brought.rest.Position else rig.hold
		if #rig.arm > 0 then
			showArm(rig, false)
		end
	end
	-- The ones that are not always there: they are put right every frame, and the others are let be.
	for _, name in play.hidden or {} do
		often[name] = false
	end
	for name in play.loaded or {} do
		often[name] = true
	end
	for _, scene in { play.reload or {}, play.empty or {}, play.shot or {} } :: { Scene } do
		for name in scene.seen or {} do
			often[name] = if often[name] == nil then true else often[name]
		end
		if scene.each then
			often[scene.each.piece] = false
		end
	end
	-- A gun that has a thing only once has that one always, however it looks.
	for name, other in play.spent or {} do
		local twice = rig.pieces[name] ~= nil and rig.pieces[other] ~= nil
		often[name] = if twice then true else nil
		often[other] = if twice then true else nil
		spent[name] = if twice then true else nil
	end
end

function Staged.stop()
	rest()
	state.play = nil
end

-- It was out of the picture for a while. What it was doing after a shot is over, and nobody saw it.
function Staged.settle()
	state.since = 9
	state.holds = false
	table.clear(state.fell)
end

-- Whether what it fires leaves its case in it: nothing flies out of it with the shot.
function Staged.keeps(): boolean
	return state.play ~= nil and state.play.keeps == true
end

-- ── how it is held ──────────────────────────────────────────────────────────

local function reloadOf(play: Play): Scene
	return (if state.empty then play.empty or play.reload else play.reload) or {}
end

--[[ How the gun is held, `held` of the way there. It is asked before the step of the same frame, so
     it stands where the reload was a frame ago. When one is broken off, what it had come to goes
     back with `held`. ]]
function Staged.lean(held: number): (CFrame, Vector3)
	local play = state.play
	if play and state.u >= 0 then
		local scene = reloadOf(play)
		local pose = if scene.pose then Rig.along(scene.pose, state.u) else { 0, 0, 0, 0, 0, 0 }
		for _, push in scene.pushes or {} do
			local how = bump(state.u, push[1], push[2])
			for i in pose do
				pose[i] += push[2 + i] * how
			end
		end
		state.pose = pose
	end
	local pose = state.pose
	state.turn = CFrame.Angles(math.rad(pose[4]) * held, math.rad(pose[5]) * held, math.rad(pose[6]) * held)
	state.place = Vector3.new(pose[1], pose[2], pose[3]) * held
	return state.turn, state.place
end

-- ── where a hand goes ───────────────────────────────────────────────────────

--[[ A place (Guns/Plays), from where the hand holds the gun, in the frame of the pivot. Of a piece it
     is where that belongs just now, whatever a hand is doing with it. ]]
local function placeOf(rig: Rig, name: string, hold: Vector3): Vector3
	if name == "home" then
		return Vector3.zero
	elseif name == "away" then
		return state.turn:Inverse() * (hold + AWAY - state.place) - hold
	elseif name == "port" then
		return (rig.port or hold) - hold
	elseif name == "back" then
		-- Where the spare rockets are, whether they are pieces of their own or not.
		local spare = rig.pieces[state.spare]
		return if spare then (spare.knob or spare.rest.Position) - hold else BACK * rig.scale - hold
	end
	local out = string.sub(name, -1) == "+"
	local called = if out then string.sub(name, 1, -2) else name
	local piece = rig.pieces[called]
	if not piece then
		return Vector3.zero
	end
	-- (A bottle that is screwed out turns in the hand, and the hand does not go round it.)
	local screwed = called == GunPieces.Magazine
	local by = Rig.under(rig, called) * Rig.moved(piece, if out then piece.reach else nil, screwed)
	local point = piece.knob or piece.rest.Position
	if called == GunPieces.String or called == GunPieces.StringShot then
		-- (Its middle, where it is caught. It lies in the file as it lies on the gun.)
		point = piece.knob or point + Vector3.new(0, 0, piece.part.Size.Z / 2)
	end
	return by * point - hold
end

-- Where a hand is at `u`, and whether it is anywhere in the picture.
local function handAt(rig: Rig, track: { { any } }, u: number, hold: Vector3): (Vector3, boolean)
	local last = track[1]
	for _, key in track do
		if u <= key[1] then
			local span = key[1] - last[1]
			local a = if span > 0 then smooth(math.clamp((u - last[1]) / span, 0, 1)) else 1
			local from = placeOf(rig, last[2], hold) + (last[3] or Vector3.zero)
			local to = placeOf(rig, key[2], hold) + (key[3] or Vector3.zero)
			return from:Lerp(to, a), last[2] ~= "away" or key[2] ~= "away"
		end
		last = key
	end
	return placeOf(rig, last[2], hold) + (last[3] or Vector3.zero), last[2] ~= "away"
end

--[[ What takes a piece from its place to where a hand has it that is at `hand`, in the frame of what
     the piece goes along with. It is turned out of true by `lean` of `tilt`. ]]
local function inHand(rig: Rig, name: string, hand: Vector3, tilt: Vector3?, lean: number): CFrame
	local piece = rig.pieces[name]
	-- (Where that is by now, of one that has been moved a little before a hand takes it away.)
	local point = Rig.moved(piece, nil, true) * (piece.knob or piece.rest.Position)
	local at = Rig.under(rig, name):Inverse() * (rig.hold + hand)
	local by = CFrame.new(at - point)
	if tilt and lean > 0 then
		local way = tilt * math.rad(lean)
		by *= CFrame.new(point) * CFrame.Angles(way.X, way.Y, way.Z) * CFrame.new(-point)
	end
	return by
end

-- Where one is that was let go: it falls the way everything falls, turning over as it does.
local function falling(rig: Rig, name: string, pivot: CFrame, from: CFrame, age: number): CFrame
	local down = (pivot * Rig.under(rig, name)):VectorToObjectSpace(-Vector3.yAxis)
	local middle = CFrame.new(from * rig.pieces[name].rest.Position)
	return CFrame.new(down * (0.5 * FALLS * age * age))
		* middle
		* CFrame.Angles(-TUMBLES * age, 0, TUMBLES * 0.4 * age)
		* middle:Inverse()
		* from
end

-- ── one frame ───────────────────────────────────────────────────────────────

--[[ Of the ones a hand presses in one after the other: which one it is at, and how far it is with
     that. Nil outside of that part of the scene. ]]
local function pressed(each: Plays.Each, u: number): (number?, number)
	if u < each.from or u >= each.to then
		return nil, 0
	end
	local gone = (u - each.from) / (each.to - each.from) * math.clamp(state.brings, 1, each.most)
	return math.floor(gone), gone % 1
end

local function movePieces(rig: Rig, play: Play, scene: Scene?, clock: number, dt: number, loading: boolean)
	local pieces = rig.pieces
	local tracks: { [string]: { { number } } } = if scene then scene.pieces or {} else {}
	local spins: { [string]: { { number } } } = if scene then scene.spins or {} else {}
	for name, piece in pieces do
		if tracks[name] then
			local at = piece.reach * Rig.along(tracks[name], clock)[1]
			local from = state.from[name] or 0
			piece.at = if clock < INTO then from + (at - from) * smooth(clock / INTO) else at
		elseif piece.at ~= 0 then
			piece.at = Rig.toward(piece.at, 0, math.abs(piece.reach) * HOMEWARD * dt)
		end
		if spins[name] then
			local spun = piece.turned * Rig.along(spins[name], clock)[1]
			local from = state.fromSpun[name] or 0
			piece.spun = if clock < INTO then from + (spun - from) * smooth(clock / INTO) else spun
		elseif piece.spun ~= 0 and name ~= GunPieces.Cylinder then
			piece.spun = Rig.toward(piece.spun, 0, math.abs(piece.turned) * HOMEWARD * dt)
		end
	end
	local trigger = pieces[GunPieces.Trigger]
	if trigger then
		trigger.at = trigger.reach * math.clamp(1 - state.since / PULL, 0, 1)
	end
	-- It is cocked while there is something to fire, and the cylinder comes round as the thumb draws it.
	local thumb = smooth(share(state.since, play.thumb or THUMB))
	local hammer = pieces[GunPieces.Hammer]
	if hammer and not tracks[GunPieces.Hammer] then
		hammer.at = hammer.reach * (if state.ammo > 0 then thumb else 0)
	end
	local frizzen = pieces[GunPieces.Frizzen]
	if frizzen then
		frizzen.at = frizzen.reach * (1 - smooth(share(state.since, SHUTS)))
	end
	local cylinder = pieces[GunPieces.Cylinder]
	if cylinder and loading then
		-- It finishes the step it is on, and there it looks as it did before the first one.
		local whole = cylinder.turned * state.turned
		cylinder.spun = Rig.toward(cylinder.spun, whole, math.abs(cylinder.turned) * HOMEWARD * dt)
		if cylinder.spun == whole then
			cylinder.spun, state.turned = 0, 0
		end
	elseif cylinder then
		cylinder.spun = if state.turned > 0 then cylinder.turned * (state.turned - 1 + thumb) else 0
	end
end

--[[ One frame. `ammo` is what is in the gun, `progress` how far its reload has got, or -1, `tail` how
     far the end of one is that comes after the last shell, or -1, and `reserve` what there is to load
     it with, or -1 where that never ends. Says what happened in it that somebody should hear, and
     when what was fired falls out of open chambers, how far to the side of their middle each lay. ]]
function Staged.step(
	rig: Rig,
	pivot: CFrame,
	dt: number,
	ammo: number,
	progress: number,
	tail: number,
	reserve: number
): ({ string }?, { number }?)
	local play = state.play
	if not play then
		return nil, nil
	end
	local pieces = rig.pieces
	local events: { string }?, fallen: { number }? = nil, nil
	local function say(event: string)
		local list = events or {}
		table.insert(list, event)
		events = list
	end

	-- ── what is going on ────────────────────────────────────────────────────
	local before = state.u
	local ends = play.tail or 0
	local loading = progress >= 0
	local u = if not loading then -1 elseif tail >= 0 then 1 - ends + ends * tail else progress * (1 - ends)
	state.since += dt
	local shot = state.ammo >= 0 and ammo < state.ammo and not loading
	if shot then
		state.since = 0
		state.turned += 1
		state.holds = true
	end
	if loading and before < 0 then
		state.empty = ammo <= 0
		state.lacks = state.full - ammo
		state.brings = if reserve >= 0 then math.min(state.lacks, reserve) else state.lacks
		local left = if reserve >= 0 then math.clamp(reserve, 1, GunPieces.Spares) else GunPieces.Spares
		state.spare = GunPieces.Spare .. left
	end
	if shot or (loading and before < 0) then
		state.leftFrom, state.rightFrom = state.left, state.right
		table.clear(state.fell)
		for name, piece in pieces do
			state.from[name], state.fromSpun[name] = piece.at, piece.spun
		end
	end
	state.ammo = ammo
	state.u = u

	local scene: Scene? = nil
	local clock, was = u, before
	if loading then
		scene = reloadOf(play)
	elseif play.shot and state.since < (play.shot.long or 1) then
		local long = play.shot.long or 1
		scene = play.shot
		clock, was = state.since / long, if shot then -1 else (state.since - dt) / long
	end

	movePieces(rig, play, scene, clock, dt, loading)
	for name, usually in often do
		if spent[name] then
			seen[name] = not loading and ammo <= 0
		else
			seen[name] = usually and (loading or not (play.loaded and play.loaded[name]) or ammo > 0)
		end
	end
	for name, spans in if scene then scene.seen or {} else {} do
		if often[name] == nil then
			continue
		end
		seen[name] = false
		for _, span in spans do
			seen[name] = seen[name] or clock >= span[1] and clock < span[2]
		end
	end

	-- ── the hands, and what they carry ──────────────────────────────────────
	table.clear(rig.carried)
	local home = if state.one then placeOf(rig, "away", rig.hold) else Vector3.zero
	local left, visible = home, not state.one
	if scene and scene.left then
		left, visible = handAt(rig, scene.left, clock, rig.hold)
		if clock < INTO then
			left = state.leftFrom:Lerp(left, smooth(clock / INTO))
		end
	end
	local each = if scene then scene.each else nil
	local which, way = nil :: number?, 0
	if each and pieces[each.piece] then
		which, way = pressed(each, clock)
	end
	if each and which then
		local name = each.piece
		left = handAt(rig, if which == 0 then each.first or each.left else each.left, way, rig.hold)
		seen[name] = way >= each.has and way < each.gone
		if way < each.lets then
			local lean = 1 - smooth(share(way, { each.has, each.lets }))
			rig.carried[name] = if way >= each.has then inHand(rig, name, left, each.tilt, lean) else nil
		end
		pieces[name].at = pieces[name].reach * smooth(share(way, { each.lets, each.gone }))
		local last, earlier = pressed(each, was)
		if way >= each.lets and (last ~= which or earlier < each.lets) then
			say("Shells")
		end
	end
	for _, carry in if scene then scene.carries or {} else {} do
		local name = if carry.piece == GunPieces.Spare then state.spare else carry.piece
		if pieces[name] and clock >= carry.from and clock < carry.to then
			local lean = smooth(share(clock, carry.leans or { carry.from, carry.to }))
			local by = inHand(rig, name, left, carry.tilt, if carry.leaves then lean else 1 - lean)
			rig.carried[name] = by
			if carry.with and pieces[carry.with] then
				rig.carried[carry.with] = by
			end
			state.fell[name] = if carry.drops then { age = 0, from = by } else nil
		end
	end
	for name, fell in state.fell do
		if not rig.carried[name] then
			fell.age += dt
			if fell.age > GONE or not loading then
				state.fell[name] = nil
			else
				seen[name] = true
				rig.carried[name] = falling(rig, name, pivot, fell.from, fell.age)
			end
		end
	end
	for name, visibly in seen do
		local piece = pieces[name]
		local through = if visibly then 0 else 1
		if piece and piece.part.Transparency ~= through then
			piece.part.Transparency = through
			-- And whatever it is made of besides: a rocket of an owner's own model, or a tiny Wally, is many parts.
			for _, rider in rig.riders do
				if rider.on == name then
					Warhead.showPart(rider.part, visibly, rider.clear)
				end
			end
		end
	end

	-- ── what is heard ───────────────────────────────────────────────────────
	local late = if loading then LATE else math.huge
	for _, word in if scene then scene.says or {} else {} do
		local moment = word[1]
		if was < moment and clock >= moment and clock < moment + late then
			local chambers = if word[2] == "Hulls" and play.chambers then pieces[play.chambers] else nil
			if chambers then
				-- As many as it has fired, each from where its chamber is.
				local wide = chambers.part.Size.X / 2 * (play.ring or 0)
				local list: { number } = {}
				for i = 1, math.clamp(state.lacks, 1, state.full) do
					table.insert(list, math.sin((i - 1) / state.full * 2 * math.pi) * wide)
				end
				fallen = list
			elseif word[2] ~= "Hull" then
				say(word[2])
			elseif state.holds then
				state.holds = false
				say("Hull")
			end
		end
	end
	Rig.place(rig, pivot)

	-- ── the arms ────────────────────────────────────────────────────────────
	if not (scene and scene.left) then
		-- From wherever it was left.
		left = state.left:Lerp(home, math.min(dt * LETS_GO, 1))
		left = if (left - home).Magnitude < 1e-3 then home else left
		-- One that is only there for a reload is seen to go.
		visible = visible or state.seenArm and (left - home).Magnitude > NEARLY
	end
	local right = Vector3.zero
	if scene and scene.right then
		right = handAt(rig, scene.right, clock, rig.rightHold)
		if clock < INTO then
			right = state.rightFrom:Lerp(right, smooth(clock / INTO))
		end
	elseif state.right ~= right then
		right = state.right:Lerp(right, math.min(dt * LETS_GO, 1))
		right = if right.Magnitude < 1e-3 then Vector3.zero else right
	end
	state.left, state.right = left, right
	if state.one and #rig.arm > 0 then
		showArm(rig, visible)
	end
	Rig.reach(rig, pivot, left, state.turn, state.place)
	Rig.reachRight(rig, pivot, right, state.turn, state.place)
	return events, fallen
end

--[[ The mouth of the open chambers, in the world: its front is the way the barrel points out of them
     just now. ]]
function Staged.breech(rig: Rig): CFrame
	local play = state.play
	local name = if play then play.chambers else nil
	local piece = if name then rig.pieces[name] else nil
	if not name or not piece then
		return rig.built:GetPivot()
	end
	-- (The turn of a cylinder about its own middle does not turn what falls out of it.)
	local by = Rig.under(rig, name) * Rig.moved(piece, nil, true)
	local mouth = piece.part:FindFirstChild(GunPieces.Breech)
	local at = if mouth and mouth:IsA("Attachment")
		then piece.rest * mouth.Position
		else piece.rest.Position + Vector3.new(0, 0, piece.part.Size.Z / 2)
	return rig.built:GetPivot() * by * CFrame.new(at)
end

return Staged
