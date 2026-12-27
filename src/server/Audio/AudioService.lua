--!strict
--[[
	AudioService — the server's voice mixer.

	Three facts shape everything in this file.

	1. The bank is PARTIALLY filled. Most ids are real now, a few entries are
	   still "". So this service is routinely asked to play a sound that does not
	   exist yet, and that has to be silent, free, and reported exactly ONCE per
	   distinct sound — a warn per gunshot would bury every other message in the
	   output window inside ten seconds, and a playtest with a broken warn stream
	   is a playtest nobody finishes.

	2. A horde death-pile asks for two hundred sounds in a single frame. Roblox
	   will cheerfully start all of them, and the result carries no information:
	   forty identical squelches at slightly different times is noise, not
	   feedback. AudioConfig.Mix is the answer — a hard voice cap, a per-category
	   cap so gunfire cannot starve the special-infected tells that keep players
	   alive, and a retrigger interval so one sound cannot machine-gun itself.

	3. VARIATION IS THE POINT of AudioConfig's `ids` lists, and it only exists if
	   the play path uses it. Every sample is chosen through AudioConfig.pickId,
	   never off `definition.id` — reading the field takes the first entry every
	   time, which turns Impact.Flesh's three samples into one sound that fires
	   on every connecting shot, which is exactly what the feature was added to
	   prevent.

	── LEAVING ONE LISTENER OUT ────────────────────────────────────────────────
	`playAt` and `playOn` take an optional `exclude` player. The shooter's own
	client already played a 2D copy of their gunshot the instant they clicked, so
	a world emitter they can also hear arrives ~100ms later as an echo of their
	own gun. An instance in Workspace reaches everybody, so excluding a listener
	means no instance at all: each REMAINING listener is sent one WorldSound, and
	their own client plays it where it happened (Audio/WorldSoundController). That
	is worth doing for the handful of sounds that have an owner and wrong for
	everything else, which is why it is opt-in per call.

	Six call sites pass one, covering the three sounds in this game that a
	player makes and hears themselves: the gunshot (BallisticsService), the
	melee swing (MeleeService), and the four reload cues (InventoryService).
	Everything
	else is deliberately not excluded — an impact, a body falling, a teammate's
	pills — because nobody has already heard those.

	Bullet impacts look like they qualify and do not: the client never plays
	them, on purpose. See the note at the top of ImpactController.

	Positional sounds live on a temporary anchored emitter part. That part is
	CanQuery = false and CanTouch = false, which is not cosmetic: an emitter that
	answers raycasts would stop the next bullet fired through the space where the
	last one landed.

	── WHICH VOLUME TURNS IT DOWN ──────────────────────────────────────────────
	Every Sound made here goes into one of two SoundGroups, FL_World or
	FL_WorldAmbience, by `bus` on its row. They are the whole of what a player's
	volumes can do to a sound the server plays: each client turns its own copy of
	the two (client/Audio/Buses). `adopt` puts in them the Sounds this service did
	not make, which are the ones a builder left on the map and a Classic Tool's.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local SoundStandIn = require(Shared.Util.SoundStandIn)
local SoundStart = require(Shared.Util.SoundStart)
local Trove = require(Shared.Util.Trove)

type SoundDefinition = AudioConfig.SoundDefinition

--[[ One playing sound plus the bookkeeping needed to bill and reclaim it.

     `sound` is nil for one sent to the other players instead of played here
     (_playExcluding). It is one VOICE however many of them were sent it: it is
     one event in the world and it costs one slot in the budget. ]]
type Voice = {
	sound: Sound?,
	holder: BasePart?, -- the temporary emitter, when we made one
	category: string,
	definition: SoundDefinition,
	priority: number,
	startedAt: number,
	expiresAt: number,
	looped: boolean,
	repeated: boolean, -- the same sound has been started again since
}

local MIX = AudioConfig.Mix
local GROUPS = AudioConfig.Groups

-- The definition banks that share the SoundDefinition shape. Music is
-- deliberately absent: it is a different shape (fade times, no pitch spread)
-- and it is cross-faded on the client by MusicController, not fired as a voice.
--[[ Every bank, so each is billed against its own per-category budget. Seven
     of sixteen were listed, and the other nine (a walrus breathing fire, every
     barricade hit, generators, events, melee) shared one "Other" pool that one
     of them could fill alone. WeaponVoice is nested one level (weapon -> cue),
     which init walks. ]]
local CATEGORIES = {
	"WeaponFire",
	"WeaponLoop",
	"WeaponVoice",
	"WeaponReload",
	"WeaponLunge",
	"Impact",
	"MeleeImpact",
	"Explosion",
	"Gore",
	"Infected",
	"Survivor",
	"UI",
	"Generator",
	"Event",
	"Footstep",
	"Barricade",
	"Destruction",
	"Walrus",
	"Wally",
	"Campaign",
}

local UNKNOWN_CATEGORY = "Other"

-- Sound.TimeLength is 0 until the asset streams in, so a fresh voice has no
-- knowable end time. It gets this long to prove it can load; a sound whose id is
-- broken or unreachable must still give its slot back rather than hold it for
-- the rest of the round.
local UNKNOWN_LIFETIME = 12
local TAIL_GRACE = 0.15 -- slack past TimeLength so nothing is clipped by a rounding error

--[[ A voice this old whose length is still unknown gives way to any newcomer
     once the same sound has been started again: what is left of it is under the
     newer copy. Fourteen headshots or footfalls used to be able to keep a whole
     category silent for UNKNOWN_LIFETIME. One that has not been started again
     keeps its slot, because it may well be a long one, and those are what people
     steer by: a Tank's roar, the Witch, the siren of a wave. ]]
local STALE_AFTER = 1.5

--[[ How long a sound sent to the other players holds its slot. The server has no
     Sound to time then, so this stands in for the loud part of a shot: long
     enough that a swarm of them still meets the budget, short enough that the
     fastest gun in the game, at 18 rounds a second, never does by itself. ]]
local RELAYED_LIFETIME = 0.5

-- Debris is the belt to the sweep's braces: if this service is ever torn down
-- or errors mid-round, no emitter part outlives it.
local DEBRIS_LIFETIME = UNKNOWN_LIFETIME + 4

-- Reclaiming a voice up to this late is inaudible, and sweeping at ~16Hz instead
-- of every frame is a quarter of the work for nothing given up.
local SWEEP_INTERVAL = 0.06

local EMITTER_SIZE = Vector3.new(0.2, 0.2, 0.2)

-- Slack past a definition's own rollOffMax when deciding who is sent a sound.
-- The listener is the camera, not the root part this is measured from, and a
-- survivor who runs toward the sound during its tail should still hear it.
local AUDIBLE_SLACK = 40

-- Retrigger timing is scoped, so a UI sound played for four players in the same
-- frame is four legitimate plays rather than one play and three suppressions.
-- A sound with an owner is scoped to its owner (_playExcluding); everything
-- else positional shares this one scope.
local WORLD_SCOPE = table.freeze({})

-- A stand-in key for "someone passed nil", which cannot itself be a table key.
local NIL_DEFINITION = table.freeze({})

local random = Random.new()

local AudioService = {}

AudioService._trove = Trove.new()
AudioService._voices = {} :: { Voice }
AudioService._categoryCounts = {} :: { [string]: number }
AudioService._catalog = {} :: { [any]: string } -- definition -> category
AudioService._names = {} :: { [any]: string } -- definition -> "AudioConfig.Gore.Gib"
AudioService._retrigger = {} :: { [any]: { [any]: number } } -- scope -> definition -> os.clock()
AudioService._warned = {} :: { [any]: boolean }
AudioService._sweepAccumulator = 0
AudioService._world = nil :: SoundGroup?
AudioService._ambience = nil :: SoundGroup?

--[[
	One of the two groups, made or found.

	The volume is written because a new SoundGroup starts at half, which would play
	every zombie in the game at half. And only here, before the group has a parent,
	so that it arrives with the group: a later write would reach every client, and
	put back to full whatever each of them had turned it down to.
]]
local function buildGroup(name: string): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	local group = if existing and existing:IsA("SoundGroup") then existing else Instance.new("SoundGroup")
	group.Name = name
	group.Volume = 1
	group.Parent = SoundService
	return group
end

function AudioService:init()
	self._world = buildGroup(GROUPS.World)
	self._ambience = buildGroup(GROUPS.WorldAmbience)

	-- Identity-map every definition to its category once, here, so the hot path
	-- can bill a sound without a search or a string build.
	for _, category in CATEGORIES do
		local bank = (AudioConfig :: any)[category]
		if typeof(bank) == "table" then
			for key, entry in bank do
				if typeof(entry) ~= "table" then
					continue
				end
				if entry.volume ~= nil then
					self._catalog[entry] = category
					self._names[entry] = string.format("AudioConfig.%s.%s", category, tostring(key))
				else
					-- A nested bank: one more level of definitions.
					for innerKey, definition in entry do
						if typeof(definition) == "table" and definition.volume ~= nil then
							self._catalog[definition] = category
							self._names[definition] = string.format(
								"AudioConfig.%s.%s.%s",
								category,
								tostring(key),
								tostring(innerKey)
							)
						end
					end
				end
			end
		end
	end
end

function AudioService:start()
	-- One connection for every sound in the game. Per-sound Ended handlers would
	-- be dozens of connections during a horde, and they never fire at all for an
	-- id that failed to load — which, right now, is all of them.
	self._trove:add(RunService.Heartbeat:Connect(function(deltaTime: number)
		self._sweepAccumulator += deltaTime
		if self._sweepAccumulator >= SWEEP_INTERVAL then
			self._sweepAccumulator = 0
			self:_sweep()
		end
	end))

	self._trove:add(Players.PlayerRemoving:Connect(function(player: Player)
		self._retrigger[player] = nil
	end))

	-- What was saved in the place itself. A map's own come in with it, later.
	self:adopt(Workspace, "Ambience")

	-- A new recording this place is not allowed to play: its cues have the old one again.
	SoundStandIn.ask(function(id: string, cues: { string })
		warn(
			string.format(
				"[AudioService] %s is refused here: %s play their old sound.",
				id,
				table.concat(cues, ", ")
			)
		)
	end)
end

--[[
	Puts every Sound under `root` that has no group into one of ours: the ambience
	one for `bus` "Ambience", the effects one for anything else.

	For Sounds this service did not make, which no volume on the settings screen
	would reach otherwise. One that already has a group was put there by whoever
	built it and is left alone.
]]
function AudioService:adopt(root: Instance, bus: string?)
	local group = if bus == "Ambience" then self._ambience else self._world
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Sound") and descendant.SoundGroup == nil then
			descendant.SoundGroup = group
		end
	end
end

--[[
	Plays a sound at a world position from a temporary emitter.

	`parent` defaults to Workspace. Pass something else only to scope the
	emitter's lifetime to an object that may be destroyed early — a corpse being
	recycled should take its own body-fall sound with it.

	`exclude` leaves one player out of the audience. Pass the shooter for
	anything they already heard locally; see the header. When it is set, `parent`
	is ignored and nothing is returned: the other clients play it, not this one.
]]
function AudioService:playAt(
	definition: SoundDefinition,
	position: Vector3,
	parent: Instance?,
	exclude: Player?
): Sound?
	if exclude ~= nil and typeof(exclude) == "Instance" and exclude:IsA("Player") then
		return self:_playExcluding(definition, position, exclude)
	end

	local category = self:_admit(definition, WORLD_SCOPE)
	if not category then
		return nil
	end

	local holder = self:_buildEmitter(position)
	local sound = self:_buildSound(definition)
	sound.Parent = holder
	holder.Parent = parent or Workspace
	sound:Play()
	self:_scheduleCut(sound, definition)

	if not sound.Looped then
		Debris:AddItem(holder, DEBRIS_LIFETIME)
	end

	self:_track(sound, holder, category, definition)
	return sound
end

--[[ Plays a sound from an existing part, so it tracks that part as it moves.
     Use this for anything attached to a body: footsteps, vocalisations, a
     Tank's footfalls.

     `exclude` costs the tracking: what the other clients are sent is a place,
     so an excluded-listener sound is fixed at the part's position when it
     started. Every caller that wants one is a reload cue, and nearly all of
     those are over in a fraction of a second. The Tesla Rifle's is its whole
     3.6-second recharge, and stays behind when its owner runs on. ]]
function AudioService:playOn(definition: SoundDefinition, part: BasePart, exclude: Player?): Sound?
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then
		return nil
	end

	if exclude ~= nil and typeof(exclude) == "Instance" and exclude:IsA("Player") then
		return self:_playExcluding(definition, part.Position, exclude)
	end

	local category = self:_admit(definition, WORLD_SCOPE)
	if not category then
		return nil
	end

	local sound = self:_buildSound(definition)
	sound.Parent = part
	sound:Play()
	self:_scheduleCut(sound, definition)

	if not sound.Looped then
		Debris:AddItem(sound, DEBRIS_LIFETIME)
	end

	self:_track(sound, nil, category, definition)
	return sound
end

--[[
	One WorldSound to every other player in earshot; their clients play it from a
	part of their own in Workspace. There is no way to make a single server-made
	emitter inaudible to one client, and the way round that this used to take, a
	part inside each listener's PlayerGui, is not certain to be a place in the
	world at all: Roblox's own reference says both that a Sound is positional
	under any part and that the part has to be in Workspace. Only a second player
	could have heard a teammate's rifle at full volume from across the map.

	The sample and the pitch are chosen ONCE and shared: this is one event in the
	world, and two survivors standing together hearing two different waveforms of
	the same gunshot would read as two guns.

	Costs nothing at all when nobody is left to hear it, which is the whole of
	solo play. `_admit` is deliberately called after that check so an unheard
	sound never spends a voice. The out-of-earshot skip is what keeps this
	affordable at 22 rounds a second.
]]
function AudioService:_playExcluding(definition: SoundDefinition, position: Vector3, exclude: Player): Sound?
	if definition == nil then
		self:_warnOnce(
			NIL_DEFINITION,
			"[AudioService] asked to play a nil definition — check the AudioConfig key at the call site"
		)
		return nil
	end
	-- Checked here as well as in _admit, because the audience is gathered first
	-- and an unconfigured id must not cost that walk.
	if not AudioConfig.isConfigured(definition) then
		self:_warnOnce(definition, nil)
		return nil
	end

	local reach = (definition.rollOffMax or 200) + AUDIBLE_SLACK
	local reachSquared = reach * reach

	local listeners: { Player } = {}
	for _, player in Players:GetPlayers() do
		if player == exclude then
			continue
		end
		--[[ Somebody watching hears from the teammate their camera is on, not
		     from where their own body fell. Measured from the body, a dead
		     player lost every reload and swing of the friend they were
		     following. They are sent it all, as the tracers are (Remotes), and
		     their own client's roll-off decides. ]]
		if not Remotes.isWatching(player) then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then
				continue
			end
			local offset = root.Position - position
			if offset:Dot(offset) > reachSquared then
				-- Out of the definition's own rolloff.
				continue
			end
		end
		table.insert(listeners, player)
	end

	if #listeners == 0 then
		return nil
	end

	--[[ Billed to the player who made it. On the one clock everything else in
	     the world shares, two players holding the same gun silenced half of
	     each other's shots: the second inside MinRetriggerInterval is dropped,
	     and each of the two is heard by somebody different. ]]
	local category = self:_admit(definition, exclude)
	if not category then
		return nil
	end

	local payload = {
		id = AudioConfig.pickId(definition),
		position = position,
		volume = definition.volume or 1,
		pitch = random:NextNumber(definition.pitchMin or 1, definition.pitchMax or 1),
		near = definition.rollOffMin or 12,
		far = definition.rollOffMax or 200,
		length = definition.length,
		fadeOut = definition.fadeOut,
		from = definition.from,
		-- A shot through a suppressor (Util/ShotSound). Nothing is sent for any other.
		dull = if (definition :: any).dull then true else nil,
		-- Whose reload it is a piece of: the next one like it ends it (client WorldSoundController).
		hands = if self._catalog[definition] == "WeaponReload" then exclude.UserId else nil,
	}
	for _, player in listeners do
		Remotes.Event.WorldSound:FireClient(player, payload)
	end

	self:_track(nil, nil, category, definition)
	return nil
end

--[[ The anchored, unqueryable, untouchable part a positional sound rides on. ]]
function AudioService:_buildEmitter(position: Vector3): BasePart
	local holder = Instance.new("Part")
	holder.Name = "FL_SoundEmitter"
	holder.Size = EMITTER_SIZE
	holder.CFrame = CFrame.new(position)
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Locked = true
	return holder
end

--[[
	Plays a non-positional sound for exactly one player.

	A Sound with no BasePart ancestor plays 2D, and PlayerGui replicates to a
	single client — so parenting there is the whole trick. Used for hitmarkers,
	pickups and anything else that is feedback to one player rather than an event
	in the world.
]]
function AudioService:playForPlayer(player: Player, definition: SoundDefinition): Sound?
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return nil
	end

	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		-- Joined this instant, or already leaving. Not an error worth reporting.
		return nil
	end

	local category = self:_admit(definition, player)
	if not category then
		return nil
	end

	local sound = self:_buildSound(definition)
	sound.Parent = playerGui
	sound:Play()
	self:_scheduleCut(sound, definition)

	if not sound.Looped then
		Debris:AddItem(sound, DEBRIS_LIFETIME)
	end

	self:_track(sound, nil, category, definition)
	return sound
end

--[[
	Plays a sound by category and key, so callers never touch AudioConfig or the
	voice budget themselves:

		Audio:play("Gore", "Gib", position)
		Audio:play("Infected", "TankRoar", tankRoot)
		Audio:play("UI", "Pickup", player)

	`where` may be a Vector3 (emitter), a BasePart (attached), or a Player (2D,
	that client only). `exclude` is forwarded to the positional paths.
]]
function AudioService:play(
	category: string,
	key: string,
	where: any,
	parent: Instance?,
	exclude: Player?
): Sound?
	local definition = self:getDefinition(category, key)
	if not definition then
		-- Keyed on the joined pair so a mistyped call site reports once, by name.
		local label = tostring(category) .. "." .. tostring(key)
		self:_warnOnce(label, "[AudioService] no sound definition at AudioConfig." .. label)
		return nil
	end

	local kind = typeof(where)
	if kind == "Vector3" then
		return self:playAt(definition, where, parent, exclude)
	elseif kind == "Instance" then
		if where:IsA("BasePart") then
			return self:playOn(definition, where, exclude)
		elseif where:IsA("Player") then
			return self:playForPlayer(where, definition)
		end
	end
	return nil
end

--[[ Looks up a definition without playing it. ]]
function AudioService:getDefinition(category: string, key: string): SoundDefinition?
	local bank = (AudioConfig :: any)[category]
	if typeof(bank) ~= "table" then
		return nil
	end
	return bank[key]
end

--[[ Stops and reclaims every voice. Round reset and teardown only — this is not
     a mixer duck. ]]
function AudioService:stopAll()
	local voices = self._voices
	for index = #voices, 1, -1 do
		local voice = voices[index]
		voices[index] = nil
		-- Stop before destroy: a looped sound can otherwise tick over one more
		-- buffer on its way out.
		if voice.sound then
			voice.sound:Stop()
		end
		self:_destroyVoice(voice)
	end
	table.clear(self._categoryCounts)
end

--[[ Live voice count, for the debug overlay and for tuning the Mix numbers. ]]
function AudioService:getActiveCount(category: string?): number
	if category then
		return self._categoryCounts[category] or 0
	end
	return #self._voices
end

--[[
	The gate every play path passes through: is it configured, is it retriggering
	faster than the mix allows, and is there a voice for it. Returns the category
	to bill it to, or nil when the play should be dropped — silently, because the
	whole point of the budget is that exceeding it is normal and expected.
]]
function AudioService:_admit(definition: any, scope: any): string?
	if definition == nil then
		self:_warnOnce(
			NIL_DEFINITION,
			"[AudioService] asked to play a nil definition — check the AudioConfig key at the call site"
		)
		return nil
	end

	if not AudioConfig.isConfigured(definition) then
		self:_warnOnce(definition, nil)
		return nil
	end

	local now = os.clock()
	local scopeTimes = self._retrigger[scope]
	if not scopeTimes then
		scopeTimes = {}
		self._retrigger[scope] = scopeTimes
	end

	local last = scopeTimes[definition]
	if last and now - last < MIX.MinRetriggerInterval then
		return nil
	end

	-- (A row that was made out of one of the bank's says itself where it belongs: Util/ShotSound.)
	local category = self._catalog[definition] or definition.category or UNKNOWN_CATEGORY
	--[[ A sound in one player's PlayerGui is heard by that client alone, so
	     it is billed to that listener's own copy of its category rather than
	     the server-wide one. Billed together, one wave start asked a single
	     14-voice UI bucket for a roar and a siren per player (priority 6,
	     and a tie never evicts) and then an objective tick per player: from
	     five players up some lost the tick, and at eight two never heard the
	     siren and nobody heard the tick. A sound with an owner is billed to
	     its owner for the same reason. MaxConcurrent still caps the total. ]]
	if typeof(scope) == "Instance" and scope:IsA("Player") then
		category = category .. "@" .. tostring(scope.UserId)
	end
	if not self:_reserveVoice(category, definition.priority or 1) then
		return nil
	end

	scopeTimes[definition] = now
	return category
end

--[[
	Claims a voice slot, evicting a quieter sound if the budget is full.

	Eviction rather than refusal is deliberate: when a Tank roars into a room
	already full of footstep loops, the roar is the sound that matters. Ties go to
	the incumbent — a sound already playing is one the player is already hearing,
	and restarting its twin adds nothing.
]]
function AudioService:_reserveVoice(category: string, priority: number): boolean
	local used = self._categoryCounts[category] or 0
	if used >= MIX.MaxConcurrentPerCategory and not self:_evictWeakest(category, priority) then
		return false
	end

	if #self._voices >= MIX.MaxConcurrent and not self:_evictWeakest(nil, priority) then
		return false
	end

	self._categoryCounts[category] = (self._categoryCounts[category] or 0) + 1
	return true
end

--[[ Drops the lowest-priority voice (oldest breaks the tie) when the newcomer
     outranks it. Returns false when everything playing matters more. ]]
function AudioService:_evictWeakest(category: string?, priority: number): boolean
	local voices = self._voices
	local now = os.clock()
	local weakestIndex: number? = nil
	local weakestPriority = math.huge
	local weakestStart = math.huge

	for index, voice in voices do
		local inScope = category == nil or voice.category == category
		--[[ Never a loop. A generator's hum and a hurt survivor's breathing are
		     started once by their owners and never again, so evicting one in a
		     busy fight silenced it for the rest of the round. ]]
		if inScope and not voice.looped then
			local sound = voice.sound
			local stale = voice.repeated
				and sound ~= nil
				and sound.TimeLength <= 0
				and now - voice.startedAt > STALE_AFTER
			local rank = if stale then -1 else voice.priority
			if rank < priority then
				local quieter = rank < weakestPriority
				local sameButOlder = rank == weakestPriority and voice.startedAt < weakestStart
				if weakestIndex == nil or quieter or sameButOlder then
					weakestIndex = index
					weakestPriority = rank
					weakestStart = voice.startedAt
				end
			end
		end
	end

	if not weakestIndex then
		return false
	end

	local voice = table.remove(voices, weakestIndex) :: Voice
	self:_release(voice.category)
	self:_destroyVoice(voice)
	return true
end

--[[ Gives a voice's slot back to its category. A listener's own bucket (see
     _admit) goes when it empties, so a long-lived server does not keep one
     for every player who ever joined. ]]
function AudioService:_release(category: string)
	local left = math.max((self._categoryCounts[category] or 1) - 1, 0)
	if left == 0 and string.find(category, "@", 1, true) then
		self._categoryCounts[category] = nil
	else
		self._categoryCounts[category] = left
	end
end

function AudioService:_buildSound(definition: SoundDefinition): Sound
	local sound = Instance.new("Sound")
	-- pickId, never definition.id: reading the field takes the first sample of a
	-- varied entry every single time, and Impact.Flesh fires on every hit.
	sound.SoundId = AudioConfig.pickId(definition)
	sound.SoundGroup = if definition.bus == "Ambience" then self._ambience else self._world
	sound.Volume = (definition.volume or 1) * MIX.MasterVolume
	-- A fixed pitch is what turns a 900rpm SMG into a buzzsaw; the per-shot
	-- spread in the config is the single cheapest thing that stops it.
	sound.PlaybackSpeed = random:NextNumber(definition.pitchMin or 1, definition.pitchMax or 1)
	sound.Looped = definition.looped == true
	-- InverseTapered holds a sound at full volume close in and then falls off
	-- fast, which is what makes a distant horde audible as a direction without
	-- drowning out the teammate beside you.
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = definition.rollOffMin or 12
	sound.RollOffMaxDistance = definition.rollOffMax or 200
	sound.PlayOnRemove = false
	-- Before it has a parent, so that it arrives at every client with the Sound.
	SoundStart.set(sound, definition.from)
	return sound
end

--[[
	A trimmed definition (AudioConfig's `trimmed`): the sound plays `length`
	seconds of its sample, fades over the last `fadeOut` of them, and is then
	stopped and destroyed. Counted in the sample's own seconds, so the wait is
	divided by the pitch it was given. Untrimmed sounds are not touched.

	The fade is a Volume tween here on the server, replicated like every other
	property of these instances. A sound already gone by then (stopAll, or a
	holder destroyed with its part) is left alone.
]]
function AudioService:_scheduleCut(sound: Sound, definition: SoundDefinition)
	local length = definition.length
	if typeof(length) ~= "number" or length <= 0 then
		return
	end
	local fade = math.clamp(definition.fadeOut or 0, 0, length)
	local speed = math.max(sound.PlaybackSpeed, 0.01)
	task.delay((length - fade) / speed, function()
		if not sound.Parent then
			return
		end
		if fade > 0 then
			--[[ Quad Out: most of the drop comes first and the tail is long,
			     which is how a fade sounds even rather than holding and then
			     falling off a cliff at the end. ]]
			local tween = TweenService:Create(
				sound,
				TweenInfo.new(fade / speed, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Volume = 0 }
			)
			tween:Play()
			tween.Completed:Wait()
		end
		if sound.Parent then
			sound:Stop()
			sound:Destroy()
		end
	end)
end

function AudioService:_track(sound: Sound?, holder: BasePart?, category: string, definition: SoundDefinition)
	local now = os.clock()
	for _, voice in self._voices do
		if voice.definition == definition and voice.category == category then
			voice.repeated = true -- see STALE_AFTER
		end
	end
	table.insert(
		self._voices,
		{
			sound = sound,
			holder = holder,
			category = category,
			definition = definition,
			priority = definition.priority or 1,
			startedAt = now,
			expiresAt = now + (if sound then UNKNOWN_LIFETIME else RELAYED_LIFETIME),
			looped = sound ~= nil and sound.Looped,
			repeated = false,
		} :: Voice
	)
end

--[[ Reclaims finished voices. Compacts in place rather than swap-removing so the
     array stays in start order, which is what makes the oldest-first tie-break
     in eviction meaningful. ]]
function AudioService:_sweep()
	local voices = self._voices
	local count = #voices
	if count == 0 then
		return
	end

	local now = os.clock()
	local write = 1

	for read = 1, count do
		local voice = voices[read]
		local sound = voice.sound
		-- Parented nowhere means something already took it: Debris beat us to
		-- it, or a caller destroyed the Sound it was handed. Either way the slot
		-- is free, and a looped voice has no other way to end.
		local finished = sound ~= nil and sound.Parent == nil

		if not finished and not voice.looped then
			local length = if sound then sound.TimeLength else 0
			if sound and length > 0 then
				-- Only knowable once the asset has streamed in, so it is
				-- recomputed every sweep rather than fixed at play time.
				local left = math.max(length - (voice.definition.from or 0), 0)
				voice.expiresAt = voice.startedAt + left / math.max(sound.PlaybackSpeed, 0.05) + TAIL_GRACE
			end
			finished = now >= voice.expiresAt
		end

		if finished then
			self:_release(voice.category)
			self:_destroyVoice(voice)
		else
			voices[write] = voice
			write += 1
		end
	end

	for index = count, write, -1 do
		voices[index] = nil
	end
end

function AudioService:_destroyVoice(voice: Voice)
	-- Destroying an emitter takes its Sound with it; one Destroy, not two.
	if voice.holder then
		voice.holder:Destroy()
	elseif voice.sound then
		voice.sound:Destroy()
	end
end

--[[ One warn per distinct sound, ever. The empty bank is the expected state of
     this game for a while, and it must stay diagnosable rather than deafening. ]]
function AudioService:_warnOnce(key: any, message: string?)
	if self._warned[key] then
		return
	end
	self._warned[key] = true

	if message then
		warn(message)
		return
	end

	local label = self._names[key] or "<sound definition not listed in AudioConfig>"
	warn(
		string.format(
			"[AudioService] %s has no sound id, so it stays silent. Paste one in from Studio; see AudioConfig's header.",
			label
		)
	)
end

Registry.register("AudioService", AudioService)

return AudioService
