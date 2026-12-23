--!strict
--[[
	MeleeKills — what a melee weapon does to the body it kills.

	A bullet's kill is a roll (GoreService.evaluate). This one is not: the weapon, the way
	the swing went and where it met the body decide it, so that a player who does the same
	thing again gets the same thing again.

	  A LONG BLADE cuts along its swing, at the height it passes through the body: the head,
	  the arm on the side it came from, the body in two at the waist, a leg at the knee. An
	  arm or a leg that was hit itself is the one that goes, a forearm at the elbow.

	  A KNIFE opens a throat from in front, and goes in at the back from behind. Nothing
	  comes off.

	  A BLUNT ONE breaks. The head snaps round, or bursts under the heavier ones, and a body
	  hit lower folds over it and goes the way the swing went.

	── A FINISHER ──────────────────────────────────────────────────────────────
	A killing blow from behind, or on somebody who was staggering, is always the big version
	of the weapon's own kill, and says so in a word on the screen of whoever made it.

	It decides, and touches nothing: GoreService lets the joints go and throws the pieces.
	Who dies, and how much a blow does, was settled before anybody asked here.

	── WHERE BODIES STAY WHOLE ─────────────────────────────────────────────────
	GoreConfig.staysWhole: nothing is cut and nothing breaks. `whole` says which of three a
	kill is, and the throw (GoreConfig.Throw) and the light on every screen do the rest: a
	"Slash" spins the body the way the blade went, a "Jab" is the knife's, and a "Smash"
	takes it off its feet along the swing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)
local GoreConfig = require(Shared.Config.GoreConfig)
local RigUtil = require(Shared.Util.RigUtil)

local MELEE = GoreConfig.Melee
local REGION = Enums.HitRegion

local MeleeKills = {}

export type Plan = {
	kind: string, -- "Cut", "Throat", "Stab", "Snap", "Burst" or "Fold"; see `whole` too
	cuts: { string }, -- what comes off, the first the one that says what kind of cut it was
	halves: boolean, -- in two: `cuts` is only how this rig comes nearest to it
	across: Vector3, -- the way the weapon was going, level
	finisher: boolean,
	word: string?, -- a finisher's
}

--[[ What MeleeService knows of a swing and a body cannot tell. `side` is the way it went on
     the swinger's screen, 1 to the right and -1 to the left. ]]
export type Swing = { from: Vector3, unit: Vector3, side: number, staggered: boolean }

-- For a weapon whose own script swings it (the Classic Sword), and says nothing.
local turn = 0

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function partNamed(model: Model, name: string): BasePart?
	local part = model:FindFirstChild(name, true)
	return if part and part:IsA("BasePart") then part else nil
end

--[[ The top, the waist and the bottom of the trunk, as heights in the world: whatever it was
     doing when it died, it was on its feet. ]]
local function heightsOf(model: Model): (number, number, number)
	local upper = partNamed(model, "UpperTorso")
	local lower = partNamed(model, "LowerTorso")
	if upper and lower then
		return upper.Position.Y + upper.Size.Y / 2,
			lower.Position.Y + lower.Size.Y / 2,
			lower.Position.Y - lower.Size.Y / 2
	end
	local torso = partNamed(model, "Torso") or upper or RigUtil.getRoot(model)
	if not torso then
		return 1, 0.5, 0
	end
	local half = torso.Size.Y / 2
	return torso.Position.Y + half, torso.Position.Y, torso.Position.Y - half
end

-- Whether whoever did it stood behind the body.
local function fromBehind(root: BasePart?, from: Vector3?): boolean
	if not root or not from then
		return false
	end
	local way = flat(root.Position - from)
	local ahead = flat(root.CFrame.LookVector)
	return way.Magnitude > 0.1 and ahead.Magnitude > 0.1 and way.Unit:Dot(ahead.Unit) > MELEE.BehindCosine
end

local function styleOf(weapon: any): string
	return MELEE.Styles[weapon.id] or (if weapon.dismemberPower >= 0.5 then "Blade" else "Blunt")
end

-- Where the blow came from, the way the weapon was going, and whether it is a finisher.
local function readSwing(model: Model, ctx: any, way: Vector3): (Vector3?, Vector3, boolean, boolean)
	local swing = ctx.swing :: Swing?
	local by = ctx.attacker and ctx.attacker.Character
	local byRoot = if by then RigUtil.getRoot(by) else nil
	local from = if swing then swing.from elseif byRoot then byRoot.Position else nil

	turn += 1
	local side = if swing then swing.side elseif turn % 2 == 0 then 1 else -1
	local ahead = flat(way)
	ahead = if ahead.Magnitude > 1e-3 then ahead.Unit else Vector3.zAxis
	local behind = fromBehind(RigUtil.getRoot(model), from)
	return from, ahead:Cross(Vector3.yAxis) * side, behind, behind or (swing ~= nil and swing.staggered)
end

-- The same kill where no body comes apart: `cuts` is empty and stays it.
function MeleeKills.whole(model: Model, ctx: any, weapon: any, way: Vector3): Plan
	local style = styleOf(weapon)
	local _, across, behind, finisher = readSwing(model, ctx, way)
	local words = MELEE.WholeWords
	return {
		kind = if style == "Blunt" then "Smash" elseif style == "Stab" then "Jab" else "Slash",
		cuts = {},
		halves = false,
		across = across,
		finisher = finisher,
		word = if not finisher
			then nil
			elseif behind then words.Behind
			elseif style == "Blunt" then words.Blunt
			else words.Blade,
	}
end

--[[
	`weapon` is its WeaponConfig entry, `way` the direction of the blow, and `motors` the
	rig's joints by the name of the part each one holds: a cut is only planned where there is
	something to cut.
]]
function MeleeKills.plan(model: Model, ctx: any, weapon: any, way: Vector3, motors: { [string]: any }): Plan
	local style = styleOf(weapon)
	local swing = ctx.swing :: Swing?
	local root = RigUtil.getRoot(model)
	local _, across, behind, finisher = readSwing(model, ctx, way)
	local plan: Plan = {
		kind = "Cut",
		cuts = {},
		halves = false,
		across = across,
		finisher = finisher,
		word = nil,
	}

	-- ── where it met the body ───────────────────────────────────────────────
	local top, waist, bottom = heightsOf(model)
	local height = (top + waist) / 2
	if swing and root then
		-- A swing is a sweep: at any body it is as high as the look was at that distance.
		local level = math.max(flat(swing.unit).Magnitude, 0.2)
		height = swing.from.Y + swing.unit.Y / level * flat(root.Position - swing.from).Magnitude
	elseif ctx.hitPosition ~= Vector3.zero then
		height = ctx.hitPosition.Y
	elseif not swing then
		-- Nothing to go by: its kills go round, a head, an arm and a body in two.
		height = if turn % 3 == 0 then top + 1 elseif turn % 3 == 1 then height else (waist + bottom) / 2
	end
	local headHit = ctx.region == REGION.Head or height >= top

	if style == "Stab" then
		plan.kind = if behind then "Stab" elseif headHit or height >= waist then "Throat" else "Stab"
		plan.word = if finisher then MELEE.Words.Sliced else nil
		return plan
	elseif style == "Blunt" then
		if headHit then
			plan.kind = if finisher or MELEE.BurstsHeads[weapon.id] then "Burst" else "Snap"
		else
			plan.kind = "Fold"
		end
		plan.word = if finisher then MELEE.Words.Crushed else nil
		return plan
	end

	-- ── a long blade ────────────────────────────────────────────────────────
	local function add(...: string)
		for _, name in { ... } do
			if motors[name] then
				table.insert(plan.cuts, name)
				return
			end
		end
	end
	-- The arm or the leg on the side the blade came from.
	local function near(left: string, right: string): string
		local one, other = partNamed(model, left), partNamed(model, right)
		if not one or not other then
			return if one then left else right
		end
		return if (one.Position - other.Position):Dot(-across) >= 0 then left else right
	end
	local function arm()
		add(near("LeftUpperArm", "RightUpperArm"))
		if #plan.cuts == 0 or plan.cuts[1] == "Head" then
			add(near("Left Arm", "Right Arm"))
		end
	end
	local function inTwo()
		plan.halves = true
		if motors.UpperTorso and motors.LowerTorso then
			add("UpperTorso")
		else
			-- A body of six boxes has no waist: through the hips is the nearest it has.
			add("Left Leg", "LeftUpperLeg")
			add("Right Leg", "RightUpperLeg")
		end
	end

	local struck = if ctx.hitPart then ctx.hitPart.Name else ""
	if headHit and motors.Head then
		add("Head")
		if finisher then
			arm()
		end
	elseif ctx.region == REGION.Leg or height < bottom then
		if finisher then
			add("LeftLowerLeg", "Left Leg")
			add("RightLowerLeg", "Right Leg")
		else
			-- The leg that was hit, or the one the blade came to first.
			local which = if ctx.region == REGION.Leg then string.match(struck, "^%a-t") else nil
			if which ~= "Left" and which ~= "Right" then
				which = if partNamed(model, "LeftUpperLeg")
					then string.match(near("LeftUpperLeg", "RightUpperLeg"), "^%a-t")
					else string.match(near("Left Leg", "Right Leg"), "^%a-t")
			end
			if which == "Left" then
				add("LeftLowerLeg", "Left Leg")
			else
				add("RightLowerLeg", "Right Leg")
			end
		end
	elseif finisher or (ctx.region ~= REGION.Arm and height < waist) then
		inTwo()
	elseif ctx.region == REGION.Arm and string.find(struck, "Lower") and motors[struck] then
		add(struck)
	elseif ctx.region == REGION.Arm and string.find(struck, "Hand") then
		add((string.gsub(struck, "Hand", "LowerArm")))
	elseif ctx.region == REGION.Arm and motors[struck] then
		add(struck)
	else
		arm()
	end

	if finisher then
		plan.word = if plan.cuts[1] == "Head"
			then MELEE.Words.Head
			elseif plan.halves then MELEE.Words.Halves
			else MELEE.Words.Sliced
	end
	return plan
end

return MeleeKills
