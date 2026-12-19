--!nonstrict
--[[
	TowerPuzzleProps — what a light tower's puzzle puts in the world: the
	junction box beside the tower's Panel and its looks, the fuse's case, the
	fuse on the floor and at a carrier's hip, the note and the tag, and the
	amber marker (CampaignConfig.TowerPuzzles, names from CampaignConfig.
	Models). Every prop goes into the trove it is handed. None of them tags
	anything a player presses: Campaign/TowerPuzzles tags and untags those.

	── THIS IS THE STUB ────────────────────────────────────────────────────────
	Every function Campaign/TowerPuzzles calls is here with the signature it
	keeps, and none of them builds anything: the box is an empty handle and
	every prop is nil, so TowerPuzzles.arm has nothing to tag and fails, and
	the tower unlocks to its white ring, as it does whenever arm fails. The
	real module, from the tower puzzles' placement lane (Lane 2), replaces
	this file wholesale.

	A plain module its owner requires, not a registered service. Nothing runs
	at require time.
]]

local Types = require(script.Parent.Types)

type Tower = Types.Tower
type PuzzlePlan = Types.PuzzlePlan

local TowerPuzzleProps = {}

--[[ The junction box at plan.junction (as plan.mount says), with plan.kind's
     face: a fuse socket, a keypad, four switch handles or a wiring hatch.
     Returns its handle, {model: Model, plate: BasePart}: the plate, the
     screen on its front, is the one part a player can aim at. ]]
function TowerPuzzleProps.junction(_tower: Tower, _plan: PuzzlePlan, _trove: any): any
	return {}
end

-- The box's screen and lamp. `look`: "NoFuse" | "Locked" | "SwitchFault" | "WiringFault" | "Ready".
function TowerPuzzleProps.setBox(_box: any, _look: string) end

-- A wrong answer: the lamp flashes, with instant sets and no tween.
function TowerPuzzleProps.flash(_box: any) end

-- The fuse seated in the box's socket.
function TowerPuzzleProps.fitFuse(_box: any) end

-- The box's switch handles in the bank's `colours`, left to right, thrown down or up.
function TowerPuzzleProps.setSwitches(_box: any, _colours: { string }, _thrown: boolean) end

-- The fuse's case at `cframe`, for tower `index`: scenery, which stays until teardown.
function TowerPuzzleProps.case(_cframe: CFrame, _index: number, _trove: any): Model
	return nil :: any
end

-- The fuse on the floor at `position`; its PrimaryPart is the hit box a player aims at.
function TowerPuzzleProps.fuse(_position: Vector3, _index: number, _trove: any): Model
	return nil :: any
end

-- The fuse at the carrier's hip, welded inside `character`; nil when it has nothing to weld to.
function TowerPuzzleProps.carried(_character: Model, _trove: any): Model?
	return nil
end

--[[ The note (`kind` "Note") or the tag ("Tag") on its post at `cframe`:
     `print` drawn on the paper, and `page` set on the Model as FL_ClueText,
     with FL_CluePrompt and FL_ClueFont. Its PrimaryPart is the hit part a
     player aims at. ]]
function TowerPuzzleProps.paper(
	_kind: string,
	_cframe: CFrame,
	_index: number,
	_print: string,
	_page: string,
	_trove: any
): Model
	return nil :: any
end

-- The amber circle of `radius` round `centre`, and its column.
function TowerPuzzleProps.marker(_centre: Vector3, _radius: number, _trove: any): Instance
	return nil :: any
end

return TowerPuzzleProps
