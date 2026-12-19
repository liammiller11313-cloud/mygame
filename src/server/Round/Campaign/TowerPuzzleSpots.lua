--!nonstrict
--[[
	TowerPuzzleSpots — where each light tower's puzzle goes: the fuse, the
	note or the tag SpotMin to SpotMax studs out on the side the team comes
	from, and the junction box on the tower itself (CampaignConfig.
	TowerPuzzles). Chosen at prep, inside CampaignService:onPrep after
	Finale.arm and before the item restock, so the pads under the spots are
	reserved before anything restocks onto them. Nothing is built here: the
	props go up only when the tower unlocks.

	── THIS IS THE STUB ────────────────────────────────────────────────────────
	Every function Campaign/TowerPuzzles calls is here with the signature it
	keeps, and none of them looks at the world: every plan is the junction box
	tier with nothing reserved, a spot never passes its recheck, and nothing
	is hidden or drawn. The real module, from the tower puzzles' placement
	lane (Lane 2), replaces this file wholesale.

	A plain module its owner requires, not a registered service. Nothing runs
	at require time.
]]

local Types = require(script.Parent.Types)

type Ctx = Types.Ctx
type Tower = Types.Tower
type PuzzlePlan = Types.PuzzlePlan

local TowerPuzzleSpots = {}

-- The kind of puzzle light tower `index` gets: TowerPuzzles.Kinds, wrapping past the end.
function TowerPuzzleSpots.kindFor(_index: number): string
	return ""
end

--[[ `count` generator panel kinds (GeneratorConfig.Kind) for this round's
     Panel towers, in tower order: TowerPuzzles.PanelKinds shuffled with
     `random`, handed out without repeats while they last. ]]
function TowerPuzzleSpots.dealPanels(_count: number, _random: Random): { string }
	return {}
end

--[[ Tower `tower`'s plan, at prep: its spot, the spares, the junction box's
     mount, and the pads it reserved itself (plan.pads, released at
     teardown). `taken` holds the spots already chosen for other towers. ]]
function TowerPuzzleSpots.plan(
	_ctx: Ctx,
	_tower: Tower,
	kind: string,
	_taken: { Vector3 },
	_random: Random
): PuzzlePlan
	return {
		kind = kind,
		tier = "Junction",
		spot = nil,
		spares = {},
		rejected = {},
		front = Vector3.zAxis,
		axis = Vector3.xAxis,
		junction = CFrame.identity,
		mount = "Plate",
		pads = {},
		rays = 0,
	}
end

-- At the unlock: is the floor point `position` still a spot (the floor where it was, the room clear)?
function TowerPuzzleSpots.recheck(_position: Vector3): boolean
	return false
end

--[[ The centre of the amber circle round `thing`, a floor point: SearchOffset
     from it on a random bearing with floor about as high as its own, or
     `thing` itself when no bearing has. ]]
function TowerPuzzleSpots.searchCentre(thing: Vector3, _random: Random): Vector3
	return thing
end

-- Prep: hides every Light Tower Puzzle Spot marker for the round, through ctx.journal.
function TowerPuzzleSpots.hideMarkers(_ctx: Ctx) end

--[[ Debug.DrawSites: a cube for every spot measured, into `folder`. Orange
     for the chosen spot, yellow for the spares, grey for the refused (the
     reason in its name), cyan for the junction box. ]]
function TowerPuzzleSpots.draw(_plans: { PuzzlePlan }, _folder: Instance): { BasePart }
	return {}
end

return TowerPuzzleSpots
