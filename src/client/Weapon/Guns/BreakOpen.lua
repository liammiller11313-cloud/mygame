--!strict
--[[
	BreakOpen — a gun whose barrels tip open: the Sawn-Off.

	Its hammers stand back while their barrel is loaded, and fall one after the other with the
	shots. To reload it the barrels tip open and what was fired falls out, the left hand fetches
	new shells and pushes them in, and the barrels snap shut before the hammers are drawn back.
	The mesh has two empty chambers: what lies in them is put there from here, so a shell that was
	not fired stays in its own.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local Rig = require(script.Parent.Rig)

type Rig = Rig.Rig

local BreakOpen = {}

local TURN = GunPieces.Turn
local share, smooth, toward = Rig.share, Rig.smooth, Rig.toward

--[[ When each thing happens, as shares of the reload. Two numbers are from and to. ]]
local OPEN = { 0.03, 0.15 }
local HULLS = 0.13
local HAND_DOWN = { 0.17, 0.29 }
local HAND_UP = { 0.37, 0.53 }
local PUSH = { 0.55, 0.63 }
local HAND_BACK = { 0.64, 0.74 }
local SHUT = { 0.76, 0.82 }
local COCK_RIGHT = { 0.86, 0.92 }
local COCK_LEFT = { 0.92, 0.98 }
-- How long after its moment a thing may still happen: nobody is looking while a menu lies over the gun.
local LATE = 0.27

--[[ Where the left hand goes, from where it holds the gun, in studs of a gun at its full size:
     out of the picture for the shells, round the left side of the gun with them (it bends that
     way and never gets there), beside the open breech, and on as it pushes. ]]
local DOWN = Vector3.new(-0.35, -1.75, 0.7)
local ROUND = Vector3.new(-1.5, 0.55, 0.95)
local BREECH = Vector3.new(-0.45, 0.5, 0.97)
local PUSHED = Vector3.new(-0.41, 0.25, 0.57)

--[[ How a gun that breaks open is held for it. The others lie over and drop a little, and this
     one had its breech behind the hand then: it comes up and in, with the muzzle a little to the
     left, and still clear of the middle of the picture. ]]
local LEAN = Vector3.new(-0.22, 0.16, 0.32)
local LEAN_PITCH, LEAN_YAW, LEAN_ROLL = math.rad(14), math.rad(10), math.rad(14)

-- The two shells: how far apart, how high, where the chambers begin, and how big, in the same studs.
local SHELL_X, SHELL_Y, CHAMBER_Z = 0.1225, 0.41, -0.777
local SHELL_LONG, SHELL_WIDE = 0.46, 0.165
--[[ What a shell is made of: a cylinder each, by its name, how long and how wide it is and how
     far behind the middle of the shell its own middle lies, as shares of the shell. The size and
     the colors are those of the hull that falls out of it (AmmoFactory.buildShell). ]]
local BRASS = Color3.fromRGB(196, 156, 74)
local SHELL_PARTS = {
	{ name = "FL_Shell", long = 0.74, wide = 0.97, along = -0.13, color = Color3.fromRGB(146, 32, 28) },
	{ name = "FL_ShellHead", long = 0.21, wide = 1, along = 0.345, color = BRASS },
	{ name = "FL_ShellRim", long = 0.05, wide = 1.06, along = 0.475, color = BRASS },
	{
		name = "FL_ShellCap",
		long = 0.012,
		wide = 0.32,
		along = 0.4965,
		color = Color3.fromRGB(196, 198, 202),
	},
}
-- The right barrel is fired first: it is loaded while there are two, and the left one while there is one.
local SIDES = { 1, -1 }

-- How fast a hammer falls, and how fast anything goes back when a reload is broken off, in degrees a second.
local FALL = 1500
local HOME = 420
local PULL_SECONDS = 0.09

local shells: { { part: BasePart, along: number, side: number } } = {}
--[[ The chambers in which a fired hull still lies, by their side. And those that were empty when
     the gun was last open: that is not forgotten when it is put away. ]]
local hulls: { [number]: boolean } = {}
local emptied: { [number]: boolean } = {}

local state = {
	ammo = -1,
	progress = -1,
	pull = 0,
}

-- Past the end and back, as something heavy does on a hinge.
local function thrown(a: number): number
	local b = a - 1
	return 1 + 2.2 * b * b * b + 1.2 * b * b
end

local function loaded(side: number, ammo: number): boolean
	return ammo >= (if side > 0 then 2 else 1)
end

local function dropShells()
	for _, shell in shells do
		shell.part:Destroy()
	end
	table.clear(shells)
end

function BreakOpen.fits(rig: Rig): boolean
	return rig.pieces[GunPieces.Barrels] ~= nil
end

function BreakOpen.start(_rig: Rig, _magazine: number)
	BreakOpen.stop()
end

function BreakOpen.stop()
	dropShells()
	table.clear(hulls)
	state.ammo = -1
	state.progress = -1
	state.pull = 0
end

-- How the gun is held while it is open, `held` of the way there: its turn and its place.
function BreakOpen.lean(held: number): (CFrame, Vector3)
	return CFrame.Angles(LEAN_PITCH * held, LEAN_YAW * held, LEAN_ROLL * held), LEAN * held
end

-- The mouth of the open chambers, in the world: its front is the way the barrels point.
function BreakOpen.breech(rig: Rig): CFrame
	local barrels = rig.pieces[GunPieces.Barrels]
	local at = CFrame.new(Vector3.new(0, SHELL_Y, CHAMBER_Z) * rig.scale)
	return rig.built:GetPivot() * (if barrels then Rig.moved(barrels) else CFrame.identity) * at
end

local function makeShells(rig: Rig)
	local k = rig.scale
	for _, side in SIDES do
		for _, spec in SHELL_PARTS do
			local wide = SHELL_WIDE * spec.wide * k
			local part = Instance.new("Part")
			part.Name = spec.name
			part.Shape = Enum.PartType.Cylinder
			part.Size = Vector3.new(SHELL_LONG * spec.long * k, wide, wide)
			part.Color = spec.color
			part.Material = if spec.name == "FL_Shell"
				then Enum.Material.SmoothPlastic
				else Enum.Material.Metal
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Parent = rig.built
			table.insert(shells, { part = part, along = SHELL_LONG * spec.along, side = side })
		end
	end
end

--[[ One frame. `ammo` is what is in the gun, `progress` how far its reload has got, or -1.
     Says what happened in it that somebody should hear and feel: "Shells" as they go in, "Shut"
     as the barrels snap to, "Cocked" for each hammer that is caught. And when the gun is open far
     enough for the hulls to fall out, how far to the side of the middle each of them lay. ]]
function BreakOpen.step(
	rig: Rig,
	pivot: CFrame,
	dt: number,
	ammo: number,
	progress: number
): ({ string }?, { number }?)
	local pieces = rig.pieces
	local before = state.progress
	local events: { string }?, fallen: { number }? = nil, nil
	local loading = progress >= 0
	state.progress = progress
	-- Whether the reload has just come past this moment of it.
	local function past(moment: number): boolean
		return before < moment and progress >= moment and progress < moment + LATE
	end
	local function say(event: string)
		local list = events or {}
		table.insert(list, event)
		events = list
	end
	for _, side in SIDES do
		if loaded(side, ammo) then
			hulls[side], emptied[side] = nil, nil
		elseif loaded(side, state.ammo) or state.ammo < 0 and not emptied[side] then
			-- Just fired. Or it was empty as the gun came up, and has not been open since.
			hulls[side] = true
		end
	end
	if state.ammo >= 0 and ammo < state.ammo and not loading then
		state.pull = PULL_SECONDS
	end
	state.ammo = ammo
	state.pull = math.max(state.pull - dt, 0)

	-- ── the hammers and the triggers ────────────────────────────────────────
	for name, side in { [GunPieces.HammerR] = 1, [GunPieces.HammerL] = -1 } do
		local piece = pieces[name]
		if piece then
			local back = if loaded(side, ammo) then 1 else 0
			if loading and not loaded(side, ammo) then
				local span = if side > 0 then COCK_RIGHT else COCK_LEFT
				back = smooth(share(progress, span))
				if past(span[2]) then
					say("Cocked")
				end
			end
			local want = TURN.Cocked * back
			-- It falls at once. Drawn back it is by hand, or it stands there already as the gun is drawn.
			piece.at = if loading or want > piece.at then want else toward(piece.at, want, FALL * dt)
		end
	end
	local triggers = pieces[GunPieces.Triggers]
	if triggers then
		triggers.at = TURN.Pulled * (state.pull / PULL_SECONDS)
	end

	-- ── the barrels ─────────────────────────────────────────────────────────
	local barrels = pieces[GunPieces.Barrels]
	local hand = Vector3.zero
	if barrels then
		if loading then
			local shut = share(progress, SHUT)
			barrels.at = TURN.Open * thrown(share(progress, OPEN)) * (1 - shut * shut)
			if before < HULLS and progress >= HULLS then
				local seen = past(HULLS)
				for _, side in SIDES do
					if hulls[side] and seen then
						local list = fallen or {}
						table.insert(list, side * SHELL_X * rig.scale)
						fallen = list
					end
					hulls[side] = nil
					emptied[side] = not loaded(side, ammo)
				end
			end
			if past(PUSH[1]) then
				say("Shells")
			end
			if past(SHUT[2]) then
				say("Shut")
			end
		else
			barrels.at = toward(barrels.at, 0, HOME * dt)
		end

		if loading and progress >= HAND_DOWN[1] and progress < HAND_BACK[2] then
			hand = DOWN * smooth(share(progress, HAND_DOWN))
			local up = smooth(share(progress, HAND_UP))
			hand = hand:Lerp(ROUND, up):Lerp(ROUND:Lerp(BREECH, up), up)
			hand = hand:Lerp(PUSHED, smooth(share(progress, PUSH)))
			hand = hand:Lerp(Vector3.zero, smooth(share(progress, HAND_BACK)))
		end
		hand *= rig.scale
	end

	Rig.place(rig, pivot)
	if not barrels then
		return events, fallen
	end

	--[[ The left hand holds the barrels, so it goes down with them, as far as the place it
	     holds. ]]
	local held = Rig.moved(barrels) * rig.hold - rig.hold
	local at = hand + held * (1 - math.clamp(hand.Magnitude / (0.5 * rig.scale), 0, 1))
	if not loading then
		at = rig.hand:Lerp(at, math.min(dt * 14, 1))
		at = if at.Magnitude < 1e-3 then Vector3.zero else at
	end
	Rig.reach(rig, pivot, at)

	-- ── the shells ──────────────────────────────────────────────────────────
	if not loading or progress >= SHUT[2] then
		if #shells > 0 then
			dropShells()
		end
		return events, fallen
	end
	if #shells == 0 then
		makeShells(rig)
	end
	local k = rig.scale
	local open = pivot * Rig.moved(barrels)
	-- The new ones come in the hand as far as the breech, and then it pushes them in.
	local with = if progress < HAND_UP[2] then hand - BREECH * k else Vector3.zero
	local carried = CFrame.new(pivot:VectorToWorldSpace(with)) * open
	local out = SHELL_LONG * 1.12 * (1 - smooth(share(progress, PUSH)))
	for _, shell in shells do
		local lies = loaded(shell.side, ammo) or hulls[shell.side] == true
		local comes = not lies and progress >= HAND_UP[1]
		shell.part.Transparency = if lies or comes then 0 else 1
		local z = CHAMBER_Z - SHELL_LONG / 2 + shell.along + (if comes then out else 0)
		-- A Cylinder lies along its own X.
		shell.part.CFrame = (if comes then carried else open)
			* CFrame.new(Vector3.new(SHELL_X * shell.side, SHELL_Y, z) * k)
			* CFrame.Angles(0, math.rad(90), 0)
	end
	return events, fallen
end

return BreakOpen
