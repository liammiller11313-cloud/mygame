--!nonstrict
--[[
	Zombie Surge — silence, and then a crowd.

	── SIX SECONDS OF NOTHING, FIRST ───────────────────────────────────────────
	It used to be a banner at any moment, and six in ten of them fell into a break
	or just before one: the only calm a team had was the one it ate. Now it waits
	for the quiet at the top of a wave that has WAVE_LEFT seconds and no boss in it
	(Moment). Then the groaning and the music stop and nobody new comes for HUSH
	seconds, which is time to reload and to find a corner. One howl, far off, on the
	side they will mostly come from, and with it the banner. LEAD seconds later they
	set out. The howl is the warning, so there is no siren over it.

	── IT DOES NOT SPAWN ANYTHING ──────────────────────────────────────────────
	Which is the entire design of this module. DirectorService already owns a
	"drop a horde on this position" behaviour — the panic event, three waves over
	forty-five seconds, placed at the level's own spawn nodes and counted against
	the same population cap as everything else. That is exactly this event, and
	it was already written, tested and balanced.

	So this calls it. There is no second spawner, no second population count, no
	second idea about where a body may appear, and nothing here to drift out of
	step with the Director the day its spawning changes.

	── AND IT CHANGES NOTHING PERMANENTLY ──────────────────────────────────────
	No wave budget is touched, no difficulty is raised, no config is written. The
	surge is a one-shot request; when it is over the Director is doing exactly
	what it was doing before, because it never stopped.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EventConfig = require(Shared.Config.EventConfig)
local Registry = require(Shared.Util.Registry)

local Moment = require(script.Parent.Parent.Moment)
local Support = require(script.Parent.Parent.Support)

--[[ How many of the panic event's waves this is worth. The full panic is three
     and belongs to the vault — a side objective the team chose to complete, with
     a reward at the end of it. A random event nobody asked for is two: enough
     to be the thing happening for the next minute, not enough to be the round. ]]
local SURGE_WAVES = 2

local HUSH = 6
local LEAD = 3.5 -- the wave's own howl gives as much (DirectorConfig.WaveShape)
local HOWL = "HordeHowl" -- its row in AudioConfig.Infected
local HOWL_FROM = 130 -- studs off, where it is heard from
--[[ How far to that side the middle of the crowd is. A panic comes from a ring round
     its place, and with that ring round the team the howl would point nowhere. ]]
local TO_THE_SIDE = 70

-- Past the wave's own siren, which is seven seconds long, and with time to fight them in.
local MOMENT: Moment.Needs = { step = "Stalk", into = 6, left = 25, noBoss = true }

local random = Random.new()

local ZombieSurge = {}

ZombieSurge.claims = { EventConfig.Id.ZombieSurge }

--[[ Needs a Director and a team to send it at, and nothing from the map. The
     spawn nodes it ends up using are the level's own, which every playable map
     already has — a map without them cannot run a normal wave either. ]]
function ZombieSurge.supported(): boolean
	local director = Registry.find("DirectorService")
	return director ~= nil and typeof(director.triggerPanicEvent) == "function"
end

local function howl(context: any)
	local centre = Support.teamCentre()
	local director = Registry.find("DirectorService")
	if not centre or not director then
		return -- nobody is up, and a horde on the origin helps no one
	end
	local angle = random:NextNumber() * math.pi * 2
	local side = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local at = centre + side * HOWL_FROM
	Moment.sound(HOWL, at)
	context.tell()
	-- For whoever says something at a howl, and for the pulse before the drums.
	director:warnOfSurge(at, side, LEAD, false)
	director:triggerPanicEvent(centre + side * TO_THE_SIDE, SURGE_WAVES, LEAD)
	director:huntWithPanic()
end

ZombieSurge.soon = Moment.isSoon

function ZombieSurge.start(context: any)
	context.tellLater = true
	context.siren = false
	Moment.await(context, MOMENT, function()
		local director = Registry.find("DirectorService")
		if not director or not Support.teamCentre() then
			return false
		end
		director:hush(HUSH)
		Moment.play(context, {
			{
				at = HUSH,
				act = function()
					howl(context)
				end,
			},
		})
		return true
	end)
end

function ZombieSurge.update(context: any, now: number)
	Moment.waiting(context, now)
end

--[[ Nothing to undo but the howl that has not been. The panic event runs itself out on the Director's own
     clock and the bodies it made are ordinary infected that die like any other
     — an event that "ended" by deleting them would be taking the fight away
     halfway through. The duration in EventConfig is how long the BANNER and the
     event state last, not a leash on the horde. ]]
function ZombieSurge.stop(context: any)
	Moment.stop(context)
end

return ZombieSurge
