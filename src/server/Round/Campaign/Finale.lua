--!nonstrict
--[[
	Finale — the radio mast: finding the Finale Beacon, its Red Beacon Lights
	and Power Switch at prep, the standby look and the power target when the
	last light tower lights, POWER ON, the lures through the finale and the
	chopper's callouts.

	── THIS IS THE STUB ────────────────────────────────────────────────────────
	Every function the orchestrator calls is here with the signature it keeps.
	All of them do nothing and powerOn refuses, except the two reads the
	cutscene's server side needs before the real mast exists: the finale's
	site is the last light tower's ring centre, and the helicopter lands
	LandingFromMast studs from it, skids down, its door turned toward the
	team. The real module replaces this file.

	A plain module its owner requires, not a registered service. Nothing runs
	at require time.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)

local Types = require(script.Parent.Types)

type Ctx = Types.Ctx
type Landing = Types.Landing

-- How far from the finale's site the stub sets the helicopter down: the least
-- the real landing ever keeps from a radio mast's foot.
local LANDING_DISTANCE = CampaignConfig.Cutscene.LandingFromMast

local Finale = {}

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Prep: find the Finale Beacon, its Red Beacon Lights and Power Switch; journal; tag them.
function Finale.arm(_ctx: Ctx) end

-- Every light tower lit: the standby look, the power target and its tag, the landing.
function Finale.unlock(_ctx: Ctx) end

function Finale.canPowerOn(_ctx: Ctx, _target: Instance): boolean
	return false
end

-- POWER ON: the red lights blaze, the breaker and the hum, the lures and the panic.
function Finale.powerOn(_ctx: Ctx, _player: Player): boolean
	return false
end

-- Through the finale: the lure every LureEvery seconds, and the chopper's callouts.
function Finale.step(_ctx: Ctx, _dt: number) end

-- Where the finale is fought. The stub's: the last light tower's ring centre.
function Finale.getSite(ctx: Ctx): Vector3?
	local towers = ctx and ctx.towers
	local last = towers and towers[#towers]
	return if last then last.site.position else nil
end

--[[ Where the helicopter sets down. The stub's: LANDING_DISTANCE out from the
     site along the last tower's heading, skids down, boarding at the site,
     and the nose worked out the one way every client expects —
     flat(board - lz):Cross(Vector3.yAxis).Unit, which turns the open LEFT
     door toward the team. ]]
function Finale.getLanding(ctx: Ctx): Landing?
	local site = Finale.getSite(ctx)
	if not site then
		return nil
	end
	local last = ctx.towers[#ctx.towers]
	local heading = flat(last.site.heading)
	local out = if heading.Magnitude > 1e-3 then heading.Unit else Vector3.xAxis
	local position = site + out * LANDING_DISTANCE
	return {
		position = position,
		facing = flat(site - position):Cross(Vector3.yAxis).Unit,
		hover = 0,
		board = site,
		source = "Ring",
	}
end

-- Round over: put everything back. The orchestrator restores ctx.journal after this.
function Finale.reset(_ctx: Ctx) end

return Finale
