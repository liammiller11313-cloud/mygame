--!nonstrict
--[[
	Cutscene — the server side of the escape.

	The client half is built: CutsceneController flies the helicopter, the
	camera and the boarding from what this module publishes — the start time
	(Attributes.Game.CampaignCutsceneAt), where it lands (CampaignLZ,
	CampaignHover, CampaignBoard, CampaignLZFacing) and who boards
	(Attributes.Player.CampaignSeat) — fitting the flight to them itself with
	its preview's previewFrame. This module only feeds it: everybody on their
	feet first, the dead brought back, the seats, then the start time, and
	the round ended on time.

	── THIS IS THE STUB ────────────────────────────────────────────────────────
	Every function the orchestrator calls is here with the signature it keeps,
	and none of them does anything. start returns false, which the
	orchestrator reads as "could not run" and ends the round itself, so a
	Campaign finale won with the stub goes straight to the results. The real
	module replaces this file.

	A plain module its owner requires, not a registered service. Nothing runs
	at require time.
]]

local Types = require(script.Parent.Types)

type Ctx = Types.Ctx
type Landing = Types.Landing

local Cutscene = {}

--[[ Prep: a Helicopter supplied only under ServerStorage > Assets > Objectives
     is copied to ReplicatedStorage > Assets > Objectives, where every client
     builds its own copy from. ]]
function Cutscene.prepare(_ctx: Ctx) end

--[[ The finale survived: everybody standing, the dead brought back first, the
     seats, board and facing, then CampaignCutsceneAt. False when it cannot
     run; the orchestrator then ends the round. ]]
function Cutscene.start(_ctx: Ctx, _landing: Landing): boolean
	return false
end

function Cutscene.isRunning(_ctx: Ctx): boolean
	return false
end

-- True once it is time to end the round: the start, plus Duration and ServerGrace.
function Cutscene.step(_ctx: Ctx, _now: number): boolean
	return false
end

-- Round over: the start time cleared, every seat back to 0, every anchored root let go.
function Cutscene.reset(_ctx: Ctx) end

return Cutscene
