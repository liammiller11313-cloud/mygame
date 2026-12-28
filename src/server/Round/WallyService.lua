--!nonstrict
--[[
	WallyService — Wally the Night-Light.

	A palm-sized walrus night-light is hidden on every map at prep. Carry him
	through the round while the horde tries to smash him, and if he is still in
	one piece at Victory the whole team gets LIGHTS ON, WALLY MADE IT on the
	results and ProgressionConfig.Xp.Wally. The numbers are in WallyConfig.

	── WHERE HE LIVES ──────────────────────────────────────────────────────────
	One of three places, and `state.phase` says which:

	  Ground   a model on the floor (tagged Attributes.WallyTag), playing his
	           music box, glowing, and — once somebody has found him — attackable
	           by Commons (InfectedBrain asks `nearest` and lands swings through
	           `damage`, the turret contract).
	  Carried  in a survivor's THROWABLE slot as Enums.Throwable.Wally. The
	           music box and the glow move onto the carrier.
	  Broken   smashed. Gone for the round.

	`None` is between rounds, in Versus, and on a map with nowhere to put him.

	── HOW HE CHANGES HANDS ────────────────────────────────────────────────────
	Taken with the interact key (SurvivorService routes the tag here, `claim`).
	Whatever was in the throwable slot goes on the floor first, as any pickup
	does, and the prompt says so.

	Every way OUT of the slot goes through InventoryService:dropWeapon, which
	hands Wally to `releaseFromSlot` here: THROW sets him down a few studs ahead
	(`setDown`, from ProjectileService), a pipe bomb picked up off the floor
	swaps him out, and a carrier going down, pinned, dying or leaving the match
	drops him where they were (stateChanged). The two exits that never reach the
	inventory — leaving the server, and a slot wiped by a respawn — put him down
	at the carrier's last known position instead.

	A drop that finds no floor under it (a carrier who fell off the map) sends
	him back to his home pad rather than into the void. THROW at the edge of
	something high puts him at the carrier's feet instead of over it, and when
	what he stands on is broken away he comes down with it.

	── SOMEBODY ALONE ──────────────────────────────────────────────────────────
	Whoever is alone and goes down is got up by him: WallyConfig.Alone, which has the
	reasons. SurvivorService keeps the time, because it is a revive like any other, and
	asks here whether he comes (`mayHelp`), tells him to (`beginHelp`, `stepHelp`), and
	says how it ended (`endHelp`, `gotUp`).

	── WHY HIS OWN MODEL AND NOT A GENERIC PICKUP ──────────────────────────────
	A generic pickup (FL_Slot) is swept at round start, refilled by map families
	and taken by the generic inventory path. Wally has to stay the one tracked
	object the horde can find and the round can count, so his floor model is
	built here, carries no FL_Slot, and is destroyed here.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local WallyConfig = require(Shared.Config.WallyConfig)
local ShutRoom = require(script.Parent.Parent.Level.ShutRoom)
local WallyHands = require(script.Parent.WallyHands)
local Refusal = require(script.Parent.Parent.Survivors.Refusal)

local GA = Attributes.Game
local WA = Attributes.Wally
local STATE = Enums.SurvivorState
local SLOT = Enums.Slot.Throwable
local WALLY = Enums.Throwable.Wally

local PAD_TAG = "FL_ItemSpawn"
local GLOW_NAME = "WallyGlow"
-- 10 Hz is plenty for a fading light, a chime and a carrier's position.
local STEP_INTERVAL = 0.1
-- How long a body's claim on him lasts without being renewed by a look.
local CLAIM_TTL = 0.6
-- Interact reach, with the same slack the client's ray-vs-pivot difference needs.
local CLAIM_RANGE = GameConfig.Interaction.PickupRange + 2
-- How far down a drop looks for a floor before giving up and going home.
local GROUND_PROBE = 60
-- THROW never sets him down further than this below the carrier's middle.
local MAX_STEP_DOWN = 12
-- How often what he stands on is looked at, and how far it has to be gone.
local SETTLE_INTERVAL = 1
local SETTLE_DROP = 0.75
-- A carrier who went down, was pinned or died drops him where they are.
--[[ Not LedgeHanging: the root then hangs out over the drop, so he fell to the
     bottom (or went home) while the carrier was pulled up safe a moment later.
     A hang that times out becomes Incapacitated at the lip, and drops him there. ]]
local DROP_STATES = {
	[STATE.Incapacitated] = true,
	[STATE.Pinned] = true,
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
}

local WallyService = {}

local serviceTrove = Trove.new()
-- The music box loop and the carrier's glow: whatever is attached right now.
local effects = Trove.new()

local state = {
	phase = "None",
	model = nil :: Model?,
	part = nil :: BasePart?,
	health = 0,
	-- When he last landed; nothing can claw him for WallyConfig.GraceSeconds.
	landedAt = 0,
	carrier = nil :: Player?,
	-- Where the carrier was last seen, for the exits that leave no body.
	lastCarrierPosition = nil :: Vector3?,
	-- Where the next release puts him, when setDown chose the spot.
	pendingDrop = nil :: Vector3?,
	homePad = nil :: BasePart?,
	-- Where he goes back to: his pad's top, or the fallback spot on a map
	-- with no free pads.
	homePosition = nil :: Vector3?,
	-- When the next hurt knock may play, and whether this landing has already
	-- said he is under attack.
	hurtSoundAt = 0,
	warnedThisLanding = false,
	-- Bodies clawing at him, for the attacker cap. Model -> last look.
	claims = {} :: { [Model]: number },
	chimeAt = 0,
	stepAt = 0,
	-- When what he stands on is next looked at, and where his underside is (nil
	-- on his own pad, which may be drawn and not solid: he stays where it is).
	settleAt = 0,
	restY = nil :: number?,
	-- His light right now, on the floor model or on the carrier.
	glow = nil :: PointLight?,
	-- The music box loop that is playing, if its start was let through.
	music = nil :: Sound?,
	-- Frozen by `resolve` at Victory and read by the payout after it.
	madeIt = false,
	--[[ Whether anybody has picked him up yet this round. Until then he is
	     hidden, not defended: a wanderer passing his pad in wave 1 smashing him
	     before the team has even heard him would make the feature a coin flip
	     the players never got to play. ]]
	found = false,

	-- How often he has got somebody up this round who was alone, and what is to be seen of it just now.
	helped = 0,
	hands = nil :: WallyHands.Hands?,
}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[WallyService] " .. message)
end

local function rootOf(player: Player?): BasePart?
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function roundRunning(): boolean
	local roundState = Workspace:GetAttribute(GA.RoundState)
	return roundState == Enums.RoundState.Starting or roundState == Enums.RoundState.InProgress
end

local function say(speaker: string, text: string, duration: number?)
	Remotes.Event.Subtitle:FireAllClients({ speaker = speaker, text = text, duration = duration or 3.5 })
end

local function play(definition: any, part: BasePart?): Sound?
	local audio = Registry.find("AudioService")
	if not audio or not part then
		return nil
	end
	local ok, sound = pcall(audio.playOn, audio, definition, part)
	return if ok and typeof(sound) == "Instance" then sound else nil
end

--[[ The music box, looped on `part`, owned by `effects`. While the loop has no
     id the chime stands in from the step instead; see AudioConfig.Wally. ]]
local function startMusic(part: BasePart)
	if not AudioConfig.isConfigured(AudioConfig.Wally.MusicBox) then
		return
	end
	local sound = play(AudioConfig.Wally.MusicBox, part)
	state.music = sound
	if sound then
		effects:add(sound)
	end
end

--[[ The music box again, when its start was refused. AudioService turns a
     voice down when its budget is full of louder sounds, and the box used to
     be started once per landing or pickup, so one that missed its start in a
     busy fight stayed silent until he moved again: the team lost the sound
     they find him by. Tried at the chime's interval, and only while the box
     has an id; with none, the chime itself is the retry. ]]
local function keepMusic(now: number, part: BasePart?)
	if not part or now < state.chimeAt or not AudioConfig.isConfigured(AudioConfig.Wally.MusicBox) then
		return
	end
	local music = state.music
	if music and music.Parent then
		return
	end
	state.chimeAt = now + WallyConfig.ChimeInterval
	startMusic(part)
end

local function glowFraction(): number
	local atmosphere = Registry.find("AtmosphereService")
	if atmosphere and typeof(atmosphere.getProgress) == "function" then
		local ok, progress = pcall(atmosphere.getProgress, atmosphere)
		if ok and typeof(progress) == "number" and progress == progress then
			return math.clamp(progress, 0, 1)
		end
	end
	return 0
end

local function applyGlow(light: PointLight)
	local fraction = glowFraction()
	local range = WallyConfig.GlowRangeStart
		+ (WallyConfig.GlowRangeEnd - WallyConfig.GlowRangeStart) * fraction
	local brightness = WallyConfig.GlowBrightnessStart
		+ (WallyConfig.GlowBrightnessEnd - WallyConfig.GlowBrightnessStart) * fraction
	if math.abs(light.Range - range) > 0.05 then
		light.Range = range
	end
	if math.abs(light.Brightness - brightness) > 0.01 then
		light.Brightness = brightness
	end
end

local function makeGlow(parent: Instance): PointLight
	local light = Instance.new("PointLight")
	light.Name = GLOW_NAME
	light.Color = WallyConfig.GlowColor
	light.Shadows = false
	applyGlow(light)
	light.Parent = parent
	state.glow = light
	return light
end

--[[ Whatever is solid under `point`, looking through bodies (survivors,
     infected, corpses) so a drop in a crowd lands on the floor and not on a
     head. Nil when there is no floor within GROUND_PROBE — the void.
     `lift` is how far over the point the look begins. ]]
local function groundBelow(point: Vector3, lift: number?): Vector3?
	local ignore: { Instance } = {}
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = false
	local from = point + Vector3.new(0, lift or 3, 0)
	for _ = 1, 6 do
		params.FilterDescendantsInstances = ignore
		local result = Workspace:Raycast(from, Vector3.new(0, -GROUND_PROBE, 0), params)
		if not result then
			return nil
		end
		local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
		if hitModel and hitModel:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, hitModel)
			continue
		end
		return result.Position
	end
	return nil
end

local function padTop(pad: BasePart): Vector3
	return pad.Position + Vector3.new(0, pad.Size.Y * 0.5, 0)
end

-- ── the floor model ─────────────────────────────────────────────────────────

local function destroyFloorModel()
	effects:clean()
	local model = state.model
	state.model = nil
	state.part = nil
	table.clear(state.claims)
	if model then
		model:Destroy()
	end
end

--[[ Builds him on the floor, resting on `ground`. The grey-box is
     PlaceholderFactory's (or Assets.Pickups/Throwables.Wally when supplied),
     minus the generic pickup glow: his own light is the one that fades. ]]
local function placeOnFloor(ground: Vector3): boolean
	destroyFloorModel()

	local factory = Registry.find("PlaceholderFactory")
	local ok, model = pcall(function()
		return factory and factory:buildPickup(SLOT, WALLY)
	end)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		warnOnce("model", "could not build Wally's model; he is not placed this round")
		state.phase = "None"
		return false
	end

	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Light") then
			descendant:Destroy()
		end
	end
	model.Name = "Wally"
	local handle = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not handle then
		model:Destroy()
		state.phase = "None"
		return false
	end

	CollectionService:AddTag(model, Attributes.WallyTag)
	-- The pickup tag too, for the outline through walls and paint immunity.
	CollectionService:AddTag(model, Attributes.PickupTag)
	model:SetAttribute(WA.Health, state.health)
	model:SetAttribute(WA.MaxHealth, WallyConfig.MaxHealth)

	local _, size = model:GetBoundingBox()
	local facing = CFrame.Angles(0, math.rad(math.random(0, 359)), 0)
	model:PivotTo(CFrame.new(ground + Vector3.new(0, size.Y * 0.5, 0)) * facing)
	model.Parent = Workspace

	state.phase = "Ground"
	state.model = model
	state.part = handle
	state.landedAt = os.clock()
	state.settleAt = state.landedAt + SETTLE_INTERVAL
	state.restY = if ground == state.homePosition then nil else ground.Y
	state.chimeAt = 0
	state.warnedThisLanding = false
	table.clear(state.claims)

	effects:add(makeGlow(handle))
	startMusic(handle)
	return true
end

--[[ Back to the pad he started on, for a drop with no floor under it. If even
     that is gone (the map changed under him), he is gone with it. ]]
local function returnHome(): boolean
	local home = state.homePosition
	if home then
		return placeOnFloor(home)
	end
	destroyFloorModel()
	state.phase = "None"
	return false
end

--[[ The floor under a body. From just over its middle first: three studs up is
     through the ceiling of a low room, and he used to land on the roof of it. ]]
local function floorUnder(position: Vector3): Vector3?
	return groundBelow(position, 0.5) or groundBelow(position)
end

local function putDownAt(position: Vector3?): Model?
	local ground = if position then floorUnder(position) else nil
	local placed = if ground then placeOnFloor(ground) else returnHome()
	return if placed then state.model else nil
end

--[[ A crate he was set down on gets smashed like any other, and he was left
     hanging in the air over it. Down to whatever is there now; with nothing
     under him at all he stays, where the team can still take him. ]]
local function settle(model: Model)
	local restY = state.restY
	if not restY then
		return
	end
	local at = model:GetPivot()
	local ground = floorUnder(Vector3.new(at.X, restY, at.Z))
	if ground and ground.Y < restY - SETTLE_DROP then
		model:PivotTo(at + Vector3.new(0, ground.Y - restY, 0))
		state.restY = ground.Y
	end
end

-- ── carrying ────────────────────────────────────────────────────────────────

local function attachToCarrier(player: Player)
	effects:clean()
	local root = rootOf(player)
	if not root then
		return
	end
	state.lastCarrierPosition = root.Position
	effects:add(makeGlow(root))
	startMusic(root)
end

--[[ The carrier is gone without the inventory being asked (left the server,
     slot wiped by a respawn): down where they were last seen. ]]
local function dropFromLostCarrier()
	if state.phase ~= "Carried" then
		return
	end
	state.carrier = nil
	effects:clean()
	putDownAt(state.lastCarrierPosition)
end

-- ── choosing his pad ────────────────────────────────────────────────────────

local chooseFallbackSpot: () -> Vector3?

local function choosePad(): BasePart?
	local maps = Registry.find("MapService")
	local level = Registry.find("LevelService")
	local placer = Registry.find("ItemPlacer")
	local root = maps and typeof(maps.getCurrentRoot) == "function" and maps:getCurrentRoot()
	if not root or not level or not placer then
		return nil
	end

	local okSpawn, spawn = pcall(level.getSurvivorSpawnCFrame, level, 1)
	local start = if okSpawn and typeof(spawn) == "CFrame" then spawn.Position else nil
	if not start then
		return nil
	end
	local okLength, length = pcall(level.getFlowLength, level)
	local hasFlow = okLength and typeof(length) == "number" and length > 0
	local startFlow = if hasFlow then level:getFlowDistance(start) else 0

	local band: { BasePart } = {}
	local best: BasePart? = nil
	local bestError = math.huge
	for _, pad in CollectionService:GetTagged(PAD_TAG) do
		if not pad:IsA("BasePart") or not pad:IsDescendantOf(root) then
			continue
		end
		if typeof(placer.isPadFree) == "function" and not placer:isPadFree(pad) then
			continue
		end
		--[[ Along the route where there is one; as the crow flies where the map
		     has no flow, which is the honest fallback rather than a band every
		     pad sits at zero in. ]]
		local along = if hasFlow
			then level:getFlowDistance(pad.Position) - startFlow
			else (pad.Position - start).Magnitude
		if along >= WallyConfig.BandMin and along <= WallyConfig.BandMax then
			table.insert(band, pad)
		end
		local miss = math.abs(along - WallyConfig.BandTarget)
		if miss < bestError then
			best = pad
			bestError = miss
		end
	end

	if #band > 0 then
		return band[math.random(1, #band)]
	end
	return best
end

--[[ For a map with no free FL_ItemSpawn pad: the infected spawn node nearest
     BandTarget along the route (or as the crow flies), else a spot ahead of the
     survivors' spawn. Always dropped to the floor, and never at the workbench;
     nil only when nothing in the map has a floor under it. ]]
function chooseFallbackSpot(): Vector3?
	local level = Registry.find("LevelService")
	if not level then
		return nil
	end
	local okSpawn, spawn = pcall(level.getSurvivorSpawnCFrame, level, 1)
	if not okSpawn or typeof(spawn) ~= "CFrame" then
		return nil
	end
	local okLength, length = pcall(level.getFlowLength, level)
	local hasFlow = okLength and typeof(length) == "number" and length > 0
	local startFlow = if hasFlow then level:getFlowDistance(spawn.Position) else 0
	-- He would stand on its top, among the tools.
	local bench = Registry.find("GunBench")
	local function atBench(ground: Vector3): boolean
		return bench ~= nil and bench:isNear(ground, 3)
	end

	local best: Vector3? = nil
	local bestError = math.huge
	local okNodes, nodes = pcall(level.getSpawnNodes, level)
	if okNodes and typeof(nodes) == "table" then
		for _, node in nodes do
			if typeof(node) ~= "Instance" or not node:IsA("BasePart") then
				continue
			end
			local along = if hasFlow
				then level:getFlowDistance(node.Position) - startFlow
				else (node.Position - spawn.Position).Magnitude
			local miss = math.abs(along - WallyConfig.BandTarget)
			if miss < bestError then
				local ground = groundBelow(node.Position)
				if ground and not atBench(ground) and not ShutRoom.holds(ground + Vector3.yAxis) then
					best = ground
					bestError = miss
				end
			end
		end
	end
	if best then
		return best
	end
	for _, ahead in { 30, 20, 40 } do
		local ground = groundBelow(spawn.Position + spawn.LookVector * ahead)
		if ground and not atBench(ground) then
			return ground
		end
	end
	return groundBelow(spawn.Position)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

local function endHands()
	local hands = state.hands
	state.hands = nil
	if hands then
		hands.stop()
	end
end

--[[ Takes him out of the world entirely, out of a carrier's slot included.
     `keepResult` holds the Victory verdict for the payout that reads it after
     roundEnded; everything else starts the next round clean. ]]
local function reset(keepResult: boolean?)
	local carrier = state.carrier
	if carrier and state.phase == "Carried" then
		local inventory = Registry.find("InventoryService")
		if inventory and typeof(inventory.removeItem) == "function" then
			pcall(inventory.removeItem, inventory, carrier, SLOT, WALLY)
		end
	end
	destroyFloorModel()
	effects:clean()
	endHands()
	state.music = nil
	local placer = Registry.find("ItemPlacer")
	if state.homePad and placer and typeof(placer.releasePad) == "function" then
		placer:releasePad(state.homePad)
	end
	state.phase = "None"
	state.carrier = nil
	state.lastCarrierPosition = nil
	state.pendingDrop = nil
	state.homePad = nil
	state.homePosition = nil
	state.health = 0
	state.found = false
	if not keepResult then
		state.madeIt = false
	end
end

--[[ Whether he would get somebody up who is alone, but for being in pieces: this kind of
     round, this hard, and not as often yet as he can. ]]
local function hasTurn(): boolean
	local alone = WallyConfig.Alone
	if not WallyConfig.Enabled or not alone.Enabled or not roundRunning() then
		return false
	end
	local round = Registry.find("RoundService")
	local mode = if round then round:getMode() else nil
	if mode ~= GameModeConfig.Modes.Classic and mode ~= GameModeConfig.Modes.Campaign then
		return false
	end
	return state.helped < (alone.Times[HardnessConfig.current().id] or 0)
end

local function smash()
	local part = state.part
	local position = if part then part.Position else nil
	destroyFloorModel()
	state.phase = "Broken"
	local audio = Registry.find("AudioService")
	if audio and position then
		pcall(audio.playAt, audio, AudioConfig.Wally.Smashed, position)
	end
	local survivors = Registry.find("SurvivorService")
	if survivors and survivors:getRosterCount() == 1 and hasTurn() then
		say("", "Wally is gone. Nobody gets you up now.", 4.5)
	else
		say("", "Wally's been smashed.")
	end
end

local function step()
	local now = os.clock()
	if now < state.stepAt then
		return
	end
	state.stepAt = now + STEP_INTERVAL

	if state.phase == "Carried" then
		local carrier = state.carrier
		local root = rootOf(carrier)
		if root then
			state.lastCarrierPosition = root.Position
		end
		--[[ The slot is the truth. A path that emptied it without telling
		     anybody (a future one, most likely) must not leave him carried by
		     nobody for the rest of the round. ]]
		local inventory = Registry.find("InventoryService")
		if carrier and inventory and typeof(inventory.hasItem) == "function" then
			if not inventory:hasItem(carrier, SLOT, WALLY) then
				dropFromLostCarrier()
				return
			end
		end
		keepMusic(now, root)
	elseif state.phase == "Ground" then
		local model = state.model
		if not model or not model.Parent then
			-- Removed by something that is not this service: put him back.
			returnHome()
			return
		end
		for claimant, at in state.claims do
			if now - at > CLAIM_TTL or not claimant.Parent then
				state.claims[claimant] = nil
			end
		end
		if now >= state.settleAt then
			state.settleAt = now + SETTLE_INTERVAL
			settle(model)
		end
		keepMusic(now, state.part)
		if now >= state.chimeAt and not AudioConfig.isConfigured(AudioConfig.Wally.MusicBox) then
			state.chimeAt = now + WallyConfig.ChimeInterval
			play(AudioConfig.Wally.Chime, state.part)
		end
	else
		return
	end

	-- The glow, wherever it is right now, fading with the sky.
	local glow = state.glow
	if glow and glow.Parent then
		applyGlow(glow)
	end
end

-- ── public: the round ───────────────────────────────────────────────────────

--[[ Prep. Called by RoundService between ItemPlacer:clearPlaced and the prep
     restock, so his pad is reserved before anything else is put down. ]]
function WallyService:onPrep()
	reset()
	state.helped = 0
	if not WallyConfig.Enabled then
		return
	end
	local round = Registry.find("RoundService")
	local mode = if round and typeof(round.getMode) == "function" then round:getMode() else nil
	-- And nobody carries a night-light home for everybody in EVERY MAN FOR THEMSELVES.
	if mode == GameModeConfig.Modes.Versus or mode == GameModeConfig.Modes.EveryMan then
		return
	end

	local home: Vector3? = nil
	local pad = choosePad()
	if pad then
		state.homePad = pad
		local placer = Registry.find("ItemPlacer")
		if placer and typeof(placer.reservePad) == "function" then
			placer:reservePad(pad)
		end
		home = padTop(pad)
	else
		--[[ A map that stocks its items from named folders has no pads at all
		     (Crossroads shipped that way). He still goes out: the fallback is a
		     spot along the route, on the floor. ]]
		home = chooseFallbackSpot()
		if not home then
			warnOnce("nospot", "no pad and no fallback spot on this map; Wally is not placed")
			return
		end
	end
	state.homePosition = home
	state.health = WallyConfig.MaxHealth
	if placeOnFloor(home) then
		say("", "Wally the night-light is out there somewhere. Listen for his tune.")
	end
end

--[[ The loot room's shutters are only known once its puzzle is set up, and with deferred signals that is after
     `onPrep`. Whoever sets it up asks here: if he was put behind them, he is put out once more, somewhere else. ]]
function WallyService:keepOut()
	if
		state.phase == "Ground"
		and not state.found
		and state.homePosition
		and ShutRoom.holds(state.homePosition + Vector3.yAxis)
	then
		self:onPrep()
	end
end

--[[ Victory: whether he is in one piece, frozen for the poster and the payout. ]]
function WallyService:resolve(): boolean
	--[[ Found, too. Nothing can smash a Wally nobody has picked up, so one left
	     on his pad all round would otherwise pay out for a feature nobody
	     played — and make ignoring him the safest way to the bonus. ]]
	state.madeIt = state.found and (state.phase == "Ground" or state.phase == "Carried")
	return state.madeIt
end

function WallyService:madeIt(): boolean
	return state.madeIt
end

-- ── public: somebody alone ──────────────────────────────────────────────────

function WallyService:isBroken(): boolean
	return state.phase == "Broken"
end

-- Whether he gets up whoever goes down now. That they are alone is for SurvivorService to know.
function WallyService:mayHelp(): boolean
	return state.phase ~= "Broken" and hasTurn()
end

--[[ He is with them. Nothing claws at him while he is: he would be smashed at the feet of
     somebody who can do nothing about it, and take them with him. ]]
function WallyService:beginHelp(at: Vector3, aside: Vector3)
	endHands()
	local real = if state.phase == "Ground" and state.part then state.part.Position else nil
	local ok, hands = pcall(WallyHands.begin, at, aside, floorUnder, real)
	if ok then
		state.hands = hands
	else
		-- They get up without the picture, then.
		warnOnce("hands", "could not show Wally helping: " .. tostring(hands))
	end
end

function WallyService:stepHelp(share: number)
	if state.hands then
		state.hands.step(share)
	end
end

function WallyService:endHelp()
	endHands()
end

--[[ He has done it, once more this round, and whoever he got up stands. What crowded round
     them is off its feet for as long as a shove takes it off them. ]]
function WallyService:gotUp(at: Vector3?)
	state.helped += 1
	local infected = Registry.find("InfectedService")
	if infected and at then
		local shove = GameConfig.Shove
		for _, model in infected:getAlive() do
			local kind = model:GetAttribute(Attributes.Infected.Kind)
			local definition = if typeof(kind) == "string" then InfectedConfig.get(kind) else nil
			local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
			local scale = if definition and not definition.isBoss
				then 1 - math.clamp(definition.stumbleResistance, 0, 1)
				else 0
			if not root or scale <= 0 or (root.Position - at).Magnitude > WallyConfig.Alone.Clear then
				continue
			end
			local away = Vector3.new(root.Position.X - at.X, 0, root.Position.Z - at.Z)
			away = if away.Magnitude > 0.05 then away.Unit else Vector3.zAxis
			infected:stagger(model, away, shove.StumbleDuration * scale)
			root:ApplyImpulse(away * (shove.Force * scale * root.AssemblyMass))
		end
	end

	say("WALLY", "Up you get.", 2.4)
	local last = not hasTurn()
	task.delay(2.6, function()
		-- Not over the end of the round, nor over the line that he is gone.
		if state.phase ~= "Broken" and state.helped > 0 and roundRunning() then
			say("WALLY", if last then "That was all I had." else "I can do that once more.", 3)
		end
	end)
end

-- ── public: hands ───────────────────────────────────────────────────────────

--[[ The interact key on his floor model. Range is checked here and only here,
     and the state flips before anything is granted, so two players pressing in
     the same frame cannot both take him. ]]
function WallyService:claim(player: Player, target: Instance)
	if state.phase ~= "Ground" or not roundRunning() then
		return
	end
	local model = state.model
	if not model or (target ~= model and not target:IsDescendantOf(model)) then
		return
	end
	local root = rootOf(player)
	local part = state.part
	if not root or not part or (root.Position - part.Position).Magnitude > CLAIM_RANGE then
		if root and part then
			Refusal.say(player, "STEP UP TO IT")
		end
		return
	end
	local inventory = Registry.find("InventoryService")
	if not inventory then
		return
	end

	-- What they were holding goes on the floor first, as any pickup does.
	if inventory:getItem(player, SLOT) ~= nil and not inventory:dropWeapon(player, SLOT) then
		Refusal.say(player, "NO ROOM TO PUT DOWN WHAT YOU HOLD")
		return
	end

	local landed = part.Position
	destroyFloorModel()
	state.phase = "Carried"
	state.carrier = player
	if not inventory:giveItem(player, SLOT, WALLY) then
		-- Refused after all: he goes back where he was.
		state.phase = "None"
		state.carrier = nil
		putDownAt(landed)
		return
	end
	--[[ Said once, when he is FOUND. Every pickup used to broadcast it, and a
	     kid setting him down and picking him up again flooded every player's
	     caption queue and pushed the wave callouts out of it. ]]
	local firstFind = not state.found
	state.found = true
	attachToCarrier(player)
	play(AudioConfig.UI.Pickup, root)
	local badges = Registry.find("BadgeService")
	if badges then
		badges:earn(player, "FoundWally")
	end
	if firstFind then
		-- What he is for, too: it is the one moment the whole team is told.
		say(string.upper(player.DisplayName), "Got Wally. Keep him safe and we all get a bonus.", 4.5)
	end
end

--[[ THROW with him in hand: down a few studs ahead, never through a wall and
     never over an edge. Off a roof he fell to the street, and off the map he
     went back to his pad, from one press meant to put him down here.
     ProjectileService has already refused everybody who cannot throw. ]]
function WallyService:setDown(player: Player, aim: Vector3): boolean
	if state.phase ~= "Carried" or state.carrier ~= player then
		return false
	end
	local root = rootOf(player)
	local inventory = Registry.find("InventoryService")
	if not root or not inventory then
		return false
	end
	local flat = Vector3.new(aim.X, 0, aim.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	if flat.Magnitude < 1e-3 then
		return false
	end
	flat = flat.Unit

	local from = root.Position
	local want = from + flat * WallyConfig.SetDownDistance
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(from, want - from, params)
	if hit then
		want = hit.Position - flat * 1.2
	end
	local ground = floorUnder(want)
	if not ground or from.Y - ground.Y > MAX_STEP_DOWN then
		want = from
	end

	state.pendingDrop = want
	local model = inventory:dropWeapon(player, SLOT)
	state.pendingDrop = nil
	return model ~= nil
end

--[[ InventoryService:dropWeapon, for a slot holding him. Builds his floor
     model where he should land and returns it; nil when he is not this
     carrier's to drop (the inventory clears the stale slot regardless). ]]
function WallyService:releaseFromSlot(player: Player): Model?
	if state.phase ~= "Carried" or state.carrier ~= player then
		return nil
	end
	local root = rootOf(player)
	local position = state.pendingDrop or (if root then root.Position else state.lastCarrierPosition)
	state.carrier = nil
	effects:clean()
	return putDownAt(position)
end

-- ── public: the horde (the turret contract; see InfectedBrain) ───────────────

--[[ Him, if he is on the floor, past his landing grace, within `range` of
     `origin`, and not already surrounded. `claimant` is checked against the
     MaxAttackers cap and books a slot unless `book` is false (a peek that still
     respects the cap, so a full Wally does not shadow a turret). O(1). ]]
function WallyService:nearest(
	origin: Vector3,
	range: number,
	claimant: Model?,
	book: boolean?
): (Model?, BasePart?, number)
	if state.phase ~= "Ground" or not state.found or state.hands then
		return nil, nil, math.huge
	end
	local model, part = state.model, state.part
	if not model or not part or not model.Parent then
		return nil, nil, math.huge
	end
	local now = os.clock()
	if now < state.landedAt + WallyConfig.GraceSeconds then
		return nil, nil, math.huge
	end
	local distance = (part.Position - origin).Magnitude
	if distance > range then
		return nil, nil, math.huge
	end
	if claimant then
		local held = state.claims[claimant]
		if not held or now - held > CLAIM_TTL then
			local count = 0
			for other, at in state.claims do
				if other ~= claimant and now - at <= CLAIM_TTL then
					count += 1
				end
			end
			if count >= WallyConfig.MaxAttackers then
				return nil, nil, math.huge
			end
		end
		if book ~= false then
			state.claims[claimant] = now
		end
	end
	return model, part, distance
end

--[[ A landed claw. Only the live floor model takes damage; anything else
     (a stale swing at a Wally who has since been picked up) answers nil. ]]
function WallyService:damage(model: Instance, amount: number): number?
	if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return nil
	end
	if state.phase ~= "Ground" or model ~= state.model or state.hands then
		return nil
	end
	state.health = math.max(state.health - amount, 0)
	if state.model then
		state.model:SetAttribute(WA.Health, state.health)
	end
	if state.health <= 0 then
		smash()
		return 0
	end
	--[[ Heard and told. A knock at most every 0.6 s, and once per landing a
	     line for everybody: a team busy reviving the carrier used to learn he
	     was being clawed only when he broke. ]]
	local now = os.clock()
	if now >= state.hurtSoundAt then
		state.hurtSoundAt = now + 0.6
		play(AudioConfig.Wally.Hurt, state.part)
	end
	if not state.warnedThisLanding then
		state.warnedThisLanding = true
		say("", "Wally's under attack!")
	end
	return state.health
end

-- ── boot ────────────────────────────────────────────────────────────────────

function WallyService:init() end

function WallyService:start()
	local survivors = Registry.find("SurvivorService")
	if survivors and survivors.stateChanged then
		serviceTrove:add(survivors.stateChanged:connect(function(player: Player, newState: string)
			if state.phase ~= "Carried" or player ~= state.carrier or not DROP_STATES[newState] then
				return
			end
			local root = rootOf(player)
			if root then
				state.lastCarrierPosition = root.Position
			end
			--[[ Through the inventory, so the slot is emptied by the one path that
			     empties it. A slot already gone (this fires before a death's
			     clearAll, but belt and braces) falls back to the last position. ]]
			local inventory = Registry.find("InventoryService")
			local holding = inventory and inventory:hasItem(player, SLOT, WALLY)
			local dropped = holding and inventory:dropWeapon(player, SLOT)
			if not dropped and state.phase == "Carried" then
				dropFromLostCarrier()
			end
		end))
	end

	local inventory = Registry.find("InventoryService")
	if inventory and inventory.wiped then
		serviceTrove:add(inventory.wiped:connect(function(player: Player)
			if state.phase == "Carried" and player == state.carrier then
				dropFromLostCarrier()
			end
		end))
	end

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		if state.phase == "Carried" and player == state.carrier then
			dropFromLostCarrier()
		end
	end)

	--[[ The round is over either way: he comes out of the world, and the verdict
	     stays until the next prep for the payout that reads it after this. ]]
	local round = Registry.find("RoundService")
	if round and round.roundEnded then
		serviceTrove:add(round.roundEnded:connect(function()
			reset(true)
		end))
	end

	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(function()
			reset()
		end))
	end

	-- An emptied server goes back to the lobby without a roundEnded.
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if Workspace:GetAttribute(GA.RoundState) == Enums.RoundState.Lobby then
			reset()
		end
	end)

	serviceTrove:connect(RunService.Heartbeat, step)
end

function WallyService:destroy()
	serviceTrove:destroy()
	reset()
end

Registry.register("WallyService", WallyService)

return WallyService
