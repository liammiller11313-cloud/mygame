--!nonstrict
--[[
	ExtractionService — Last Light, the extraction at the end of the final wave.

	Forty seconds before the round ends a red flare goes up over one of the
	map's supply-drop pads, far enough from the team that getting there is a
	decision, and the arrow every survivor already follows reads EVAC. At fifteen
	seconds the horde turns toward the light. At ten a searchlight drops onto the
	pad out of the dark. When the clock hits zero, everybody inside the circle,
	on their feet or downed, is EXTRACTED. Everybody else who held out HELD THE
	LINE and wins exactly as they always did: this is a bonus, never a second way
	to lose.

	── WHERE IT HOOKS IN ─────────────────────────────────────────────────────
	RoundService calls resolve() inside endRound, on a Victory, BEFORE the
	RoundEnded remote goes out, so the results poster can say which of the two a
	player got; ProgressionService asks wasExtracted() for the XP. The pads are
	the map's own Events/SupplyDrops parts (Support.dropPoints), so no map work
	is needed. There is no helicopter: only light and sound, which is cheaper on
	a phone and scarier in the dark.

	The arrow is shared with the puzzle rooms (PuzzleService), so this only ever
	clears an arrow it put up itself.

	── WHO IS IN THE LIGHT, BEFORE THE BELL ────────────────────────────────────
	The circle used to be asked about exactly once, at zero, and the answer was
	a line on the results poster: a team ran at a flare for forty seconds with
	no way to know whether where they stood would count. So from the flare on,
	the same test resolve() uses is asked five times a second for every
	survivor still in the fight, and the answer is published on each of them as
	Attributes.Player.InLight — written only when it flips. The HUD draws IN
	THE LIGHT from it (LastLightController) and the countdown's caption reads
	it; neither measures anything itself, so the box can never light for
	somebody the bell is about to call HELD THE LINE. It goes back to false the
	moment the round ends, the map changes or the server returns to the lobby.

	Numbers in GameModeConfig.Extraction. Off in Versus.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local RigUtil = require(Shared.Util.RigUtil)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local Support = require(script.Parent.Parent.Events.Support)

local CONFIG = GameModeConfig.Extraction
local GA = Attributes.Game
local PA = Attributes.Player

--[[ How often the circle is asked about once the flare is down: five times a
     second, so a survivor who steps over the line sees the box answer inside a
     fifth of a second plus the trip to their screen. A handful of distance
     checks and one survivor list per tick — the list is the only allocation,
     and it is the same call resolve() makes once. ]]
local LIGHT_INTERVAL = 0.2

local FLARE_COLOR = Color3.fromRGB(255, 70, 50)
local SEARCHLIGHT_COLOR = Color3.fromRGB(235, 242, 255)
local PILLAR_HEIGHT = 140
--[[ Low enough to reach the pad: Roblox clamps every Light's Range to 60
     studs and the light is gone at its range, so a head 60 up lit nothing. ]]
local SEARCHLIGHT_HEIGHT = 36

local ExtractionService = {}

local serviceTrove = Trove.new()
local random = Random.new()

--[[ The final wave's extraction, from the flare to the result. Reset per round. ]]
local state = {
	armed = false, -- in the final wave of a co-op round
	pad = nil :: Vector3?,
	flared = false,
	lured = false,
	lit = false,
	effects = nil :: any, -- a Trove of the flare and the searchlight
	extracted = {} :: { [Player]: boolean },
	happened = false, -- a flare went up this round
	lightAt = 0, -- os.clock() of the next InLight pass
}

--[[ The survivors this service has published InLight = true on, and the pass
     each one was last seen alive in. A survivor who dies in the circle drops
     out of getAliveSurvivors, so they are never asked about again — `seen`
     going stale is how their light is put out rather than left burning on a
     body. Both keyed by Player and emptied when they leave. ]]
local lit: { [Player]: boolean } = {}
local seen: { [Player]: number } = {}
local pass = 0

local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[ExtractionService] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function say(text: string, duration: number?)
	local round = Registry.find("RoundService")
	if round and typeof(round.announce) == "function" then
		round:announce("RADIO", text, duration)
	end
end

local function setWaypoint(position: Vector3?)
	if position then
		Workspace:SetAttribute(GA.WaypointPosition, position)
		Workspace:SetAttribute(GA.WaypointLabel, CONFIG.Label)
	elseif Workspace:GetAttribute(GA.WaypointLabel) == CONFIG.Label then
		-- Only our own arrow comes down; a puzzle room's is the puzzle's.
		Workspace:SetAttribute(GA.WaypointPosition, nil)
		Workspace:SetAttribute(GA.WaypointLabel, "")
	end
end

local function clearEffects()
	if state.effects then
		state.effects:destroy()
		state.effects = nil
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  The circle
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Whether `player` is standing in the light over `pad`: within Radius of its
	centre across the ground and RadiusHeight of it up or down. On their feet or
	on the floor, it is the same question — carrying a friend into the beam is
	what this exists for, and a downed body's root is where the body is.

	The ONE test. resolve() asks it at the bell and the InLight pass asks it
	five times a second before that, so what the box says and what the poster
	says cannot disagree. No character, no root: not in the light.
]]
local function inLight(player: Player, pad: Vector3): boolean
	local character = player.Character
	local root = character and RigUtil.getRoot(character)
	if not root then
		return false
	end
	local offset = root.Position - pad
	-- Across the ground only; the height has its own, looser limit.
	local flat = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
	return flat <= CONFIG.Radius and math.abs(offset.Y) <= CONFIG.RadiusHeight
end

--[[ Publishes one survivor's answer, only when it is not already the answer
     published. True is remembered in `lit` so it can be put out later. ]]
local function setInLight(player: Player, value: boolean)
	if (lit[player] == true) == value then
		return
	end
	lit[player] = if value then true else nil
	player:SetAttribute(PA.InLight, value)
end

--[[ One pass: every survivor still in the fight is asked, and anybody lit on an
     earlier pass who is no longer in the fight — dead in the circle, or gone to
     spectating — goes dark. ]]
local function refreshLight(pad: Vector3)
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return
	end
	pass += 1
	for _, player in survivors:getAliveSurvivors() do
		seen[player] = pass
		setInLight(player, inLight(player, pad))
	end
	-- Clearing a key while walking the table is the one write Lua allows mid-walk.
	for player in lit do
		if seen[player] ~= pass then
			setInLight(player, false)
		end
	end
end

--[[ Every light out. Walks the whole server rather than only `lit`, so a player
     somehow left showing true — whatever wrote it — is put back as well: false
     for everybody is what the round ending, a map change and the lobby all
     promise. A handful of reads, a few times a round. ]]
local function clearLight()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(PA.InLight) == true then
			player:SetAttribute(PA.InLight, false)
		end
	end
	table.clear(lit)
	table.clear(seen)
	state.lightAt = 0
end

local function reset()
	clearEffects()
	clearLight()
	if state.flared then
		setWaypoint(nil)
	end
	state.armed = false
	state.pad = nil
	state.flared = false
	state.lured = false
	state.lit = false
	state.happened = false
	table.clear(state.extracted)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The pad, the flare and the searchlight
-- ════════════════════════════════════════════════════════════════════════════

--[[ A supply-drop pad in the distance band, at random so the same map does not
     always send the team the same way. With none in the band, the farthest pad
     there is: a long run is still a run. Nil on a map with no pads at all. ]]
local function pickPad(): Vector3?
	local pads = Support.dropPoints()
	if #pads == 0 then
		warnOnce("nopads", "this map has no Events/SupplyDrops parts; no extraction this round")
		return nil
	end
	local centre = Support.teamCentre()
	if not centre then
		return nil
	end
	local inBand: { Vector3 } = {}
	local nearest, nearestMiss = nil, math.huge
	for _, part in pads do
		local distance = (part.Position - centre).Magnitude
		if distance >= CONFIG.MinDistance and distance <= CONFIG.MaxDistance then
			table.insert(inBand, part.Position)
		end
		local miss = math.abs(distance - math.clamp(distance, CONFIG.MinDistance, CONFIG.MaxDistance))
		if miss < nearestMiss then
			nearest, nearestMiss = part.Position, miss
		end
	end
	if #inBand > 0 then
		return inBand[random:NextInteger(1, #inBand)]
	end
	--[[ None in the band: the pad that misses it by least, but not one so far
	     off it that the run is either impossible in forty seconds or free. ]]
	if nearest and nearestMiss <= CONFIG.MinDistance * 0.5 then
		return nearest
	end
	warnOnce(
		"band",
		"no supply-drop pad on this map is a fair run from where the team stood; no extraction this round"
	)
	return nil
end

--[[ An invisible anchored holder for lights and effects. Never collides, never
     answers a raycast or a touch, so it can sit in the middle of a fight. ]]
local function holder(name: string, position: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = CFrame.new(position)
	part.Parent = parent
	return part
end

local function beam(from: Attachment, to: Attachment, color: Color3, width0: number, width1: number): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = from
	b.Attachment1 = to
	b.Color = ColorSequence.new(color)
	b.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Width0 = width0
	b.Width1 = width1
	b.FaceCamera = true
	b.Segments = 1
	b.Parent = from.Parent
	return b
end

--[[ A red light on the ground, smoke, and a pillar into the sky that reads
     through fog from across the map. Shadows off: one light, about forty
     seconds, on every phone in the server. ]]
local function lightFlare(pad: Vector3)
	clearEffects()
	local trove = Trove.new()
	state.effects = trove

	local folder = Instance.new("Folder")
	folder.Name = "FL_Extraction"
	folder.Parent = Workspace
	trove:add(folder)

	local base = holder("Flare", pad + Vector3.new(0, 0.6, 0), folder)
	local light = Instance.new("PointLight")
	light.Color = FLARE_COLOR
	light.Range = 26
	light.Brightness = 3
	light.Shadows = false
	light.Parent = base

	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(Color3.fromRGB(255, 120, 100), Color3.fromRGB(90, 40, 40))
	smoke.LightEmission = 0.4
	smoke.Size = NumberSequence.new(1.5, 6)
	smoke.Transparency = NumberSequence.new(0.3, 1)
	smoke.Lifetime = NumberRange.new(3, 5)
	smoke.Rate = 10
	smoke.Speed = NumberRange.new(3, 5)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = base

	local bottom = Instance.new("Attachment")
	bottom.Parent = base
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, PILLAR_HEIGHT, 0)
	top.Parent = base
	beam(bottom, top, FLARE_COLOR, 2.5, 0.5)
end

--[[ A cone of white light onto the pad from above, as if from something
     hovering in the dark that nobody ever sees. ]]
local function dropSearchlight(pad: Vector3)
	local trove = state.effects
	local folder = Workspace:FindFirstChild("FL_Extraction")
	if not trove or not folder then
		return
	end
	local head = holder("Searchlight", pad + Vector3.new(0, SEARCHLIGHT_HEIGHT, 0), folder)
	-- Straight down, with an up vector that is not parallel to it.
	head.CFrame = CFrame.lookAt(head.Position, pad, Vector3.zAxis)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Color = SEARCHLIGHT_COLOR
	-- Wide enough that the lit circle covers the extraction radius: a half
	-- angle of atan(14 / 36) is about 21 degrees.
	spot.Angle = 45
	spot.Range = 60
	spot.Brightness = 6
	spot.Shadows = false
	spot.Parent = head

	local from = Instance.new("Attachment")
	from.Parent = head
	--[[ Parented BEFORE the world position is set. An attachment with no parent
	     stores a world position as its local one, and the beam then ended the
	     pad's coordinates away in the head's rotated space, hundreds of studs
	     underground. ]]
	local to = Instance.new("Attachment")
	to.Parent = head
	to.WorldPosition = pad + Vector3.new(0, 0.5, 0)
	beam(from, to, SEARCHLIGHT_COLOR, 3, CONFIG.Radius * 2)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The final wave's clock
-- ════════════════════════════════════════════════════════════════════════════

local function step()
	if not state.armed then
		return
	end
	local endsAt = Attributes.get(Workspace, GA.RoundEndsAt, 0)
	if typeof(endsAt) ~= "number" or endsAt <= 0 then
		return
	end
	local remaining = endsAt - serverNow()

	if not state.flared and remaining <= CONFIG.FlareAt then
		state.flared = true
		local pad = pickPad()
		if not pad then
			state.armed = false
			return
		end
		state.pad = pad
		state.happened = true
		lightFlare(pad)
		setWaypoint(pad)
		local audio = Registry.find("AudioService")
		if audio then
			audio:play("WeaponFire", Enums.Weapon.FlareGun, pad)
		end
		Support.play("Radio", pad)
		say(
			string.format(
				"We see your light. Get to the flare: %d seconds, then we're gone.",
				math.floor(math.max(remaining, 0))
			),
			4
		)
	end

	local pad = state.pad
	if not pad then
		return
	end

	-- Who is in the light, five times a second from the flare to the bell.
	local clock = os.clock()
	if clock >= state.lightAt then
		state.lightAt = clock + LIGHT_INTERVAL
		refreshLight(pad)
	end

	if not state.lured and remaining <= CONFIG.LureAt then
		state.lured = true
		local infected = Registry.find("InfectedService")
		if infected and typeof(infected.lure) == "function" then
			infected:lure(pad, CONFIG.LureRadius, CONFIG.LureAt)
		end
	end

	if not state.lit and remaining <= CONFIG.SearchlightAt then
		state.lit = true
		dropSearchlight(pad)
		Support.play("Siren", pad)
		say("Ten seconds! Get in the light!", 3)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  API
-- ════════════════════════════════════════════════════════════════════════════

--[[
	Who made it into the light. Called by RoundService inside endRound, on a
	Victory, before the result goes out; anything later is too late for the
	poster. Upright and downed both count: carrying a friend into the beam is
	the moment this exists for. Returns the extracted players' names, and
	whether an extraction happened at all this round.
]]
function ExtractionService:resolve(): ({ string }, boolean)
	local names: { string } = {}
	local pad = state.pad
	if not state.armed or not pad then
		return names, false
	end
	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getAliveSurvivors) == "function" then
		for _, player in survivors:getAliveSurvivors() do
			if inLight(player, pad) then
				state.extracted[player] = true
				table.insert(names, player.Name)
			end
		end
	end
	return names, state.happened
end

function ExtractionService:wasExtracted(player: Player): boolean
	return state.extracted[player] == true
end

function ExtractionService:init()
	reset()
end

function ExtractionService:start()
	local round = Registry.find("RoundService")
	if not round then
		warnOnce("noround", "RoundService is not registered; no extraction")
		return
	end

	if round.waveChanged then
		serviceTrove:add(round.waveChanged:connect(function(index: number)
			if index == 1 then
				reset()
			end
			if not CONFIG.Enabled or index ~= GameModeConfig.getWaveCount() then
				return
			end
			--[[ Off in Versus, and off in Campaign, whose finale's last wave
			     publishes this same index as its stage but ends in the
			     helicopter rather than on the clock. ]]
			local current = if typeof(round.getMode) == "function" then round:getMode() else ""
			if current == GameModeConfig.Modes.Versus or current == GameModeConfig.Modes.Campaign then
				return
			end
			state.armed = true
		end))
	end

	--[[ The round is over either way. The light and the arrow come down, and so
	     does everybody's InLight — resolve() has already asked its question by
	     the time this runs (endRound calls it before firing roundEnded). Who
	     got out is kept until the next round starts, because the payout reads
	     it after this handler has run. ]]
	if round.roundEnded then
		serviceTrove:add(round.roundEnded:connect(function()
			state.armed = false
			clearEffects()
			clearLight()
			if state.flared then
				setWaypoint(nil)
			end
		end))
	end

	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(reset))
	end

	--[[ And whenever the server goes back to the lobby. A server that emptied
	     during the final forty seconds returns there without a roundEnded, and
	     the flare's pillar stood in the lobby and through the next prep. The
	     payout has long since read who got out by the time this fires. ]]
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if Workspace:GetAttribute(GA.RoundState) == Enums.RoundState.Lobby then
			reset()
		end
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		state.extracted[player] = nil
		lit[player] = nil
		seen[player] = nil
	end)

	serviceTrove:connect(RunService.Heartbeat, step)
end

function ExtractionService:destroy()
	serviceTrove:destroy()
	reset()
end

Registry.register("ExtractionService", ExtractionService)

return ExtractionService
