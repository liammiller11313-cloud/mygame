--!nonstrict
--[[
	TowerPuzzleKeeper — the one of the horde who has the key to a light tower's box.

	A plain zombie, and one of the horde in everything: he counts for the wave, he goes
	for whoever comes near, he dies of whatever kills him and pays like any other. What
	is different is his health (KeyHealth, by level), that he keeps to his circle, and
	the key over his head (TowerPuzzleProps.keyMark), which is a thing of its own that
	rides on him: his model is the owner's and nothing in it is touched. The outline and
	the sign over him are each screen's own, by the tag FL_TowerKey.

	── WHERE HE COMES FROM ─────────────────────────────────────────────────────
	One who is already standing within KeyAdopt of the circle, so nobody appears out of
	nothing. With none there the Director is asked for one, who comes from where nobody
	is looking (sendFrom); and with none of those either he is put in the circle.

	── HE KEEPS TO HIS CIRCLE ──────────────────────────────────────────────────
	Out of it with nobody near him, or more than KeyLeash from it whoever he is after,
	he is called back to some place in it (InfectedBrain:lureTo). From the ladder's
	third level on KeyGuards of the horde nearest to him are called to his side the same
	way, and more are asked for where there are not that many, GUARD_TIMES as many at most.

	── HE CANNOT BE LOST ───────────────────────────────────────────────────────
	The horde's own tidying leaves him alone (InfectedService:keep). Gone all the same,
	out of the world or taken off the board, another has the key after KeyBackAfter
	seconds; not killed for KeyAway, he is fetched back into the circle, unless he is in
	it and has been hit; and after KeyReturns of the first, or as long again of the
	second, or with nobody to be had at all, the key lies in the circle to be picked up.
	`onOut` hears it, with where he fell, or nil for the circle.

	Every clock runs on the puzzle's tick, so a solo pause freezes them. A plain module
	Campaign/TowerPuzzles requires; nothing runs at require time.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)

local Deal = require(script.Parent.TowerPuzzleDeal)
local Kit = require(script.Parent.TowerPuzzleKit)
local TowerPuzzleProps = require(script.Parent.TowerPuzzleProps)
local Types = require(script.Parent.Types)

type Tower = Types.Tower
type TowerPuzzle = Types.TowerPuzzle

local PUZZLES = CampaignConfig.TowerPuzzles
local LADDER = PUZZLES.Ladder
local TA = Attributes.LightTower
local COMMON = Enums.Infected.Common

-- One of the horde further up or down than this is on another floor.
local LEVEL = 10
-- The Director's own is waited for this long, and one put in the circle by hand this long after it.
local ASKED_WAIT = 4
local GIVE_UP = 8
-- Those called for him come from within this of the circle (DirectorService:sendFrom).
local FROM = 30
-- How far from his side a guard may stray, how near to it they are called, and how often more are asked for.
local GUARD_REACH = 34
local GUARD_SIDE = 6
local GUARD_ASK = 14
--[[ And in one hunt no more than this many times as many as stay with him: whoever comes
     goes for the team when it is near, so without an end to it the horde would grow by
     that many every GUARD_ASK seconds, through the breathers too. ]]
local GUARD_TIMES = 2
-- A call lasts this long: long enough to walk across his circle.
local CALL_SECONDS = 6

local TowerPuzzleKeeper = {}

local random = Random.new()

local function horde(): any
	return Registry.find("InfectedService")
end

local function rootOfBody(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

-- Flat studs between them, or endless when a floor is between them.
local function apart(a: Vector3, b: Vector3): number
	return if math.abs(a.Y - b.Y) > LEVEL then math.huge else Kit.flat(a - b).Magnitude
end

-- How near the nearest survivor is.
local function nearestSurvivor(infected: any, position: Vector3): number
	local best = math.huge
	local snapshot = infected:getSurvivorSnapshot()
	for index = 1, snapshot.count do
		best = math.min(best, (snapshot.entries[index].position - position).Magnitude)
	end
	return best
end

--[[ The plain Commons of the horde within `reach` of `place`, nearest first: awake, and
     no riot body, who is told apart by what he wears. ]]
local function plainOnes(infected: any, place: Vector3, reach: number): { { model: Model, away: number } }
	local out = {}
	for _, model in infected:getAlive(COMMON) do
		local root = rootOfBody(model)
		if
			root
			and not infected:isDormant(model)
			and model:GetAttribute(Attributes.Infected.Tier) == nil
			and model:GetAttribute(Attributes.Infected.IsDead) ~= true
		then
			local away = apart(root.Position, place)
			if away <= reach then
				table.insert(out, { model = model, away = away })
			end
		end
	end
	table.sort(out, function(a, b)
		return a.away < b.away
	end)
	return out
end

local function askFor(place: Vector3, count: number)
	local director = Registry.find("DirectorService")
	if director and typeof(director.sendFrom) == "function" then
		pcall(director.sendFrom, director, place, COMMON, count, FROM)
	end
end

-- Some place in the circle round `place`, not on its rim.
local function somewhereIn(place: Vector3, radius: number): Vector3
	local angle, out = random:NextNumber(0, math.pi * 2), random:NextNumber(0, radius * 0.7)
	return place + Vector3.new(math.cos(angle) * out, 0, math.sin(angle) * out)
end

-- The key is his: his health, the mark over his head, and the tag every screen finds him by.
local function crown(tower: Tower, puzzle: TowerPuzzle, model: Model): boolean
	local keeper = puzzle.keeper
	local infected = horde()
	if not infected:keep(model, Deal.at(LADDER.KeyHealth, puzzle.level or 1)) then
		return false
	end
	keeper.model = model
	keeper.wait = 0
	keeper.asked = false
	model:SetAttribute(TA.Index, tower.index)
	CollectionService:AddTag(model, Attributes.TowerKeyTag)
	local mark =
		Kit.guarded("TowerPuzzleProps.keyMark", TowerPuzzleProps.keyMark, model, tower.index, puzzle.props)
	keeper.mark = if typeof(mark) == "Instance" then mark else nil
	return true
end

-- And his no longer: dead, gone, or the puzzle over. A living one stays what he is, without it.
local function uncrown(puzzle: TowerPuzzle)
	local keeper = puzzle.keeper
	local model = keeper.model
	keeper.model = nil
	local mark = keeper.mark
	keeper.mark = nil
	Kit.discard(puzzle, mark)
	if model then
		CollectionService:RemoveTag(model, Attributes.TowerKeyTag)
		model:SetAttribute(TA.Index, nil)
		local infected = horde()
		if infected and typeof(infected.release) == "function" then
			infected:release(model)
		end
	end
end

-- The key is out: where he fell, or nil for the middle of the circle. Once.
local function keyOut(puzzle: TowerPuzzle, position: Vector3?, killer: Player?)
	local keeper = puzzle.keeper
	if keeper.over then
		return
	end
	keeper.over = true
	uncrown(puzzle)
	keeper.onOut(position, killer)
end

--[[ `puzzle`'s key goes to one of the horde, who is to walk about round `place`. `onOut`
     is called once, with where the key fell and who killed him: (position?, killer?). ]]
function TowerPuzzleKeeper.start(
	tower: Tower,
	puzzle: TowerPuzzle,
	place: Vector3,
	onOut: (position: Vector3?, killer: Player?) -> ()
)
	puzzle.keeper = {
		place = place,
		onOut = onOut,
		model = nil :: Model?,
		mark = nil :: Instance?,
		over = false,
		wait = 0, -- seconds with nobody who has it
		asked = false, -- the Director has been asked for one
		lost = 0, -- how many went without being killed
		age = 0, -- seconds this one has had it
		fetched = false, -- and he has been fetched back once
		callIn = 0,
		guardIn = 0,
		guards = 0, -- how many were asked for to stay with him
	}
	local infected = horde()
	if infected and infected.died then
		puzzle.props:add(infected.died:connect(function(model: Model, _kind: string, context: any)
			local keeper = puzzle.keeper
			if not keeper or keeper.model ~= model then
				return
			end
			local root = rootOfBody(model)
			local killer = if typeof(context) == "table" then context.attacker else nil
			keyOut(
				puzzle,
				if root then root.Position else nil,
				if typeof(killer) == "Instance" and killer:IsA("Player") then killer else nil
			)
			Kit.publishPuzzle(tower, puzzle)
		end))
	end
end

-- Nobody has it: the nearest of the horde, else one is asked for, else one is made, else it is laid down.
local function find(tower: Tower, puzzle: TowerPuzzle, infected: any, dt: number)
	local keeper = puzzle.keeper
	keeper.wait += dt
	if keeper.lost > 0 and keeper.wait < PUZZLES.KeyBackAfter then
		return
	end
	for _, one in plainOnes(infected, keeper.place, PUZZLES.KeyAdopt) do
		if crown(tower, puzzle, one.model) then
			return
		end
	end
	if not keeper.asked then
		keeper.asked = true
		askFor(keeper.place, 1 + Deal.at(LADDER.KeyGuards, puzzle.level or 1))
	elseif keeper.wait >= ASKED_WAIT then
		local model = infected:spawn(COMMON, keeper.place)
		if model then
			-- A riot body has several times the health already: gone again, and another one on the next tick.
			if model:GetAttribute(Attributes.Infected.Tier) == nil and crown(tower, puzzle, model) then
				return
			end
			infected:despawn(model)
		end
		if keeper.wait >= GIVE_UP then
			keyOut(puzzle, nil, nil)
		end
	end
end

-- He and those with him, kept to the circle: see the header.
local function herd(puzzle: TowerPuzzle, infected: any, root: BasePart, dt: number)
	local keeper = puzzle.keeper
	local here = root.Position
	keeper.callIn -= dt
	if keeper.callIn <= 0 then
		local strayed = Kit.flat(here - keeper.place).Magnitude
		if
			strayed > PUZZLES.KeyLeash
			or (strayed > PUZZLES.KeyRadius and nearestSurvivor(infected, here) > PUZZLES.KeyNear)
		then
			keeper.callIn = PUZZLES.KeyCallEvery
			local brain = infected:getBrain(keeper.model)
			if brain then
				brain:lureTo(somewhereIn(keeper.place, PUZZLES.KeyRadius), CALL_SECONDS)
			end
		end
	end

	local wanted = Deal.at(LADDER.KeyGuards, puzzle.level or 1)
	keeper.guardIn -= dt
	if wanted <= 0 or keeper.guardIn > 0 then
		return
	end
	keeper.guardIn = PUZZLES.KeyCallEvery
	local with = 0
	for _, one in plainOnes(infected, here, GUARD_REACH) do
		if one.model ~= keeper.model then
			with += 1
			local body = rootOfBody(one.model)
			local brain = infected:getBrain(one.model)
			if
				brain
				and body
				and one.away > GUARD_SIDE * 2
				and nearestSurvivor(infected, body.Position) > PUZZLES.KeyNear
			then
				brain:lureTo(somewhereIn(here, GUARD_SIDE), CALL_SECONDS)
			end
			if with >= wanted then
				break
			end
		end
	end
	local more = math.min(wanted - with, wanted * GUARD_TIMES - keeper.guards)
	if more > 0 and puzzle.clock >= (keeper.askAt or 0) then
		keeper.askAt = puzzle.clock + GUARD_ASK
		keeper.guards += more
		askFor(keeper.place, more)
	end
end

-- One tick while somebody has it: see HE CANNOT BE LOST.
function TowerPuzzleKeeper.step(tower: Tower, puzzle: TowerPuzzle, dt: number)
	local keeper = puzzle.keeper
	if not keeper or keeper.over then
		return
	end
	local infected = horde()
	if not infected or typeof(infected.keep) ~= "function" then
		keyOut(puzzle, nil, nil)
		return
	end
	local model = keeper.model
	if not model then
		find(tower, puzzle, infected, dt)
		return
	end
	local root = rootOfBody(model)
	if not infected:isTracked(model) or not root or not model.Parent then
		uncrown(puzzle)
		keeper.lost += 1
		if keeper.lost > PUZZLES.KeyReturns then
			keyOut(puzzle, nil, nil)
		end
		return
	end
	keeper.age += dt
	if keeper.age >= PUZZLES.KeyAway then
		if keeper.fetched then
			keyOut(puzzle, nil, nil)
			return
		end
		keeper.fetched = true
		keeper.age = 0
		--[[ Out of his circle, or in it without a scratch in all that time: under the
		     floor, on a roof, behind a door nobody can open. ]]
		local body = model:FindFirstChildOfClass("Humanoid")
		if
			apart(root.Position, keeper.place) > PUZZLES.KeyRadius
			or not body
			or body.Health >= body.MaxHealth
		then
			uncrown(puzzle)
			infected:despawn(model)
			-- And `find` puts another in the circle, on the next tick.
			keeper.asked = true
			keeper.wait = math.max(ASKED_WAIT, PUZZLES.KeyBackAfter)
			return
		end
	end
	herd(puzzle, infected, root, dt)
end

-- The puzzle is over: whoever still has it is one of the horde again.
function TowerPuzzleKeeper.stop(puzzle: TowerPuzzle)
	local keeper = puzzle.keeper
	if keeper then
		keeper.over = true
		uncrown(puzzle)
	end
end

return TowerPuzzleKeeper
