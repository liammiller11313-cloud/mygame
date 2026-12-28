--!nonstrict
--[[
	FindService — what is found in a Classic round, and who found it.

	Two things, and both are words more than anything else (Config/ClassicConfig.Finds has the numbers):

	  THE LOOT ROOM'S GUN   There is one, and it took the whole team to get to it. Whoever takes it is named to
	                        everybody, once a round. A second pair of hands it is dropped for is no news.

	  THE GOLDEN GUN        In one round out of four somebody has left a gun in gold on one of the map's item pads.
	                        It is laid out in the break after wave 6 (after 9, when no pad was free the first time),
	                        far enough from the team to be a walk, and the radio says so. First to press has it, full,
	                        with one of the enchantments a boss drops on it, and everybody reads who that was.

	── WHAT THE GOLDEN GUN IS ──────────────────────────────────────────────────
	A look. It shoots as any other gun of its kind, and what is on it the next boss would have dropped as well. The
	gold is the workbench's own (Shared/Util/GunPaint): a picture where the owner has imported Gold-1.glb, polished
	metal where not, and it needs a gun with pieces that paint goes on, so one that has none is only laid out when
	there is no other. It is the round's: an ordinary pickup with a line of a build on it, which goes with whoever
	carries it, lies there in gold when it is dropped, and never comes near a profile. Whoever dies with it or leaves
	leaves it where they were, with what is in it and without the enchantment, which a death always spends; and where
	nobody could get at it there, it is back where it was found.

	── WHERE IT LIES ───────────────────────────────────────────────────────────
	On a pad of the map's own, where a restock would lay a medkit, and nowhere else: whoever built the map chose
	that spot, so it is in no wall and under no floor, and nothing has to be looked for with rays. The pad is
	claimed for as long as it lies there. Where all of them hold something, pills or a bomb a restock left give
	way, and a medkit never does. With no pad at the right distance there is no golden gun, and nobody is told that
	there was going to be one.

	Classic only. In EVERY MAN FOR THEMSELVES and in Versus a gun counts against players, and in Campaign the
	road has its own things to find.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CalloutConfig = require(Shared.Config.CalloutConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local GunBuild = require(Shared.Util.GunBuild)
local GunPaint = require(Shared.Util.GunPaint)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local Support = require(script.Parent.Parent.Events.Support)

local GA = Attributes.Game

local PAD_TAG = "FL_ItemSpawn"
local PAINT = "Gold"

--[[ What the radio says once the break has gone quiet, by how far the walk is. It names no place: the pads
     have no names a player would know. ]]
local SAY = "Somebody left something gold out there. %s"
local CLOSE, CLOSE_WORDS, FAR_WORDS = 90, "Not far from here.", "It's a bit of a walk."
local SAY_SECONDS = 3.2
-- It waits for the captions of the break to be read, and no longer than this, in looks of so many seconds.
local LOOK, LOOKS = 0.5, 16

--[[ The gleam: warmer and wider than what every pickup has under it, and a few sparks that rise, so that it is
     seen from across a street and still has to be looked for. ]]
local GOLD = Color3.fromRGB(255, 204, 92)
local GLEAM_RANGE, GLEAM_BRIGHT = 16, 2.2
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SPARKS = 5

-- For Gold:here, the test switch: so far in front of the survivor.
local AHEAD = 8

-- The guns of the loot rooms. There is one of each, and it lies nowhere else.
local PRIZES: { [string]: boolean } = {}
for _, puzzle in PuzzleConfig.Puzzles do
	local weapon = puzzle.loot and puzzle.loot.weapon
	if weapon then
		PRIZES[weapon.itemId] = true
	end
end

type Gold = { model: Model, pad: BasePart?, itemId: string, enchantId: string }

local FindService = {}

local serviceTrove = Trove.new()
-- Its own stream, as EnchantService has: nothing else that rolls may change who finds what.
local random = Random.new()

-- The one that lies there now, whether this round has one at all (nil: not asked yet), and the loot room's news.
local gold: Gold? = nil
local wanted: boolean? = nil
local prizeTold = false
-- Where it was found, and the pad it has been put back on.
local home: { at: CFrame, pad: BasePart? }? = nil
local lent: { model: Model, pad: BasePart }? = nil
-- Counted up with every one that is laid out or cleared away, for the line that waits its turn.
local turn = 0

-- ── telling it ──────────────────────────────────────────────────────────────

-- `mine` to whoever has it and `theirs` to everybody else, on the line for what just happened.
local function tell(player: Player, mine: string?, theirs: string)
	for _, other in Players:GetPlayers() do
		local text = if other == player then mine else theirs
		if text then
			Remotes.Event.Notice:FireClient(other, { text = text, tone = "Good" })
		end
	end
end

local function chime()
	local audio = Registry.find("AudioService")
	if audio and typeof(audio.playForPlayer) == "function" then
		for _, player in Players:GetPlayers() do
			audio:playForPlayer(player, AudioConfig.UI.Found)
		end
	end
end

--[[ The radio, when the break's own lines have been read: "Wave 6 down" and what else there is come first. It
     is not said at all when the gun is gone by then. ]]
local function sayWhere(distance: number)
	local mine = turn
	task.spawn(function()
		local looks = 0
		while looks < LOOKS do
			task.wait(LOOK)
			if mine ~= turn or not gold then
				return
			end
			if Workspace:GetAttribute(GA.Paused) ~= true then
				looks += 1
				local round = Registry.find("RoundService")
				if not round or typeof(round.captionLeft) ~= "function" or round:captionLeft() <= 0 then
					break
				end
			end
		end
		local centre = Support.teamCentre()
		if centre then
			Support.play("Radio", centre)
		end
		Support.say(
			"RADIO",
			string.format(SAY, if distance < CLOSE then CLOSE_WORDS else FAR_WORDS),
			SAY_SECONDS
		)
	end)
end

-- ── the golden gun ──────────────────────────────────────────────────────────

--[[ Whether gold would be seen on this gun: it needs a piece that paint goes on. A copy of it is looked at,
     and thrown away again. ]]
local function takesGold(factory: any, itemId: string): boolean
	local ok, model = pcall(factory.buildWeaponModel, factory, itemId)
	if not ok or typeof(model) ~= "Instance" then
		return false
	end
	local found = false
	for _, part in model:GetDescendants() do
		if part:IsA("MeshPart") and GunPaint.takes(itemId, part.Name, PAINT) then
			found = true
			break
		end
	end
	model:Destroy()
	return found
end

-- One of ClassicConfig.Finds.Guns, by lot, and one that shows the gold before one that does not.
local function drawGun(): string?
	local factory = Registry.find("PlaceholderFactory")
	local left = {}
	for _, id in ClassicConfig.Finds.Guns do
		if WeaponConfig.get(id) then
			table.insert(left, id)
		end
	end
	local spare: string? = nil
	while #left > 0 do
		local id = table.remove(left, random:NextInteger(1, #left)) :: string
		if factory and takesGold(factory, id) then
			return id
		end
		spare = spare or id
	end
	return spare
end

local function gleam(model: Model)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local light = root:FindFirstChildWhichIsA("PointLight")
	if light then
		light.Color = GOLD
		light.Range = GLEAM_RANGE
		light.Brightness = GLEAM_BRIGHT
	end
	local marker = model:FindFirstChild("Marker")
	if marker and marker:IsA("BasePart") then
		marker.Color = GOLD
	end
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Gleam"
	sparks.Texture = SPARK_TEXTURE
	sparks.Color = ColorSequence.new(GOLD)
	sparks.LightEmission = 0.8
	sparks.Size = NumberSequence.new(0.35, 0)
	sparks.Transparency = NumberSequence.new(0.2, 1)
	sparks.Lifetime = NumberRange.new(1.2, 2.2)
	sparks.Speed = NumberRange.new(0.8, 1.8)
	sparks.SpreadAngle = Vector2.new(50, 50)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Rate = SPARKS
	sparks.Parent = root
end

-- Whatever of it still lies there, gone, and its pad given back.
local function clearGold()
	turn += 1
	local old = gold
	gold = nil
	if not old then
		return
	end
	local placer = Registry.find("ItemPlacer")
	if old.pad and placer then
		placer:releasePad(old.pad)
	end
	if old.model.Parent then
		old.model:Destroy()
	end
end

-- Puts one down on `at`, a point on the ground or the top of `pad`.
local function lay(at: Vector3, pad: BasePart?): Gold?
	local placer = Registry.find("ItemPlacer")
	local itemId = drawGun()
	local weapon = itemId and WeaponConfig.get(itemId)
	if not placer or not itemId or not weapon then
		return nil
	end
	local model = placer:spawnPickup(weapon.slot, itemId, at, GunBuild.encode(itemId, { paint = PAINT }))
	if not model then
		return nil
	end
	clearGold()
	model:SetAttribute(Attributes.Pickup.Gold, true)
	gleam(model)
	if pad then
		placer:canGiveWay(pad, true)
		placer:reservePad(pad)
	end
	local fresh: Gold = {
		model = model,
		pad = pad,
		itemId = itemId,
		enchantId = EnchantConfig.All[random:NextInteger(1, #EnchantConfig.All)],
	}
	gold = fresh
	return fresh
end

--[[ A pad of the map's own that is `Near` to `Far` from whoever of the team is nearest to it, and how far that
     is. A free one, or one whose pills or bomb can give way: after six waves nearly every pad holds something
     that nobody came for. Nil when there is none at all. ]]
local function choosePad(): (BasePart?, number)
	local maps = Registry.find("MapService")
	local placer = Registry.find("ItemPlacer")
	local survivors = Registry.find("SurvivorService")
	local root = maps and typeof(maps.getCurrentRoot) == "function" and maps:getCurrentRoot()
	if not root or not placer or not survivors then
		return nil, 0
	end
	local team: { Vector3 } = {}
	for _, character in survivors:getSurvivorCharacters() do
		local body = RigUtil.getRoot(character)
		if body then
			table.insert(team, body.Position)
		end
	end
	local free: { { pad: BasePart, away: number } } = {}
	local held: { { pad: BasePart, away: number } } = {}
	for _, pad in CollectionService:GetTagged(PAD_TAG) do
		if not pad:IsA("BasePart") or not pad:IsDescendantOf(root) then
			continue
		end
		local list = if placer:isPadFree(pad) then free elseif placer:canGiveWay(pad) then held else nil
		if not list then
			continue
		end
		local away = math.huge
		for _, at in team do
			away = math.min(away, (at - pad.Position).Magnitude)
		end
		if away >= ClassicConfig.Finds.Near and away <= ClassicConfig.Finds.Far then
			table.insert(list, { pad = pad, away = away })
		end
	end
	local pads = if #free > 0 then free else held
	if #pads == 0 then
		return nil, 0
	end
	local one = pads[random:NextInteger(1, #pads)]
	return one.pad, one.away
end

local function layOnPad(): (Gold?, number)
	local pad, away = choosePad()
	if not pad then
		return nil, 0
	end
	-- The pad's top, so that a gun on a table is on the table.
	local one = lay(pad.Position + Vector3.new(0, pad.Size.Y * 0.5, 0), pad)
	if one then
		sayWhere(away)
	end
	return one, away
end

-- The break after a wave. The lot is drawn once a round; a second break is only for want of a place in the first.
local function onBreak(wave: number)
	if not ClassicConfig.isOn("Finds") or not table.find(ClassicConfig.Finds.GoldAfter, wave) then
		return
	end
	if wanted == nil then
		wanted = random:NextNumber() < ClassicConfig.Finds.GoldChance
	end
	if wanted and layOnPad() then
		wanted = false
	end
end

-- ── nobody has it any more ──────────────────────────────────────────────────

function FindService:stays(): boolean
	-- Not once the round is over: whoever goes to the menu from the results leaves nobody anything.
	local round = Registry.find("RoundService")
	return ClassicConfig.isOn("Finds")
		and ClassicConfig.Finds.Stays == true
		and round ~= nil
		and round:isRunning()
end

local function giveBack()
	local placer = Registry.find("ItemPlacer")
	if lent and placer then
		placer:releasePad(lent.pad)
	end
	lent = nil
end

--[[ InventoryService's word that it lies there again, because `player` had it and has died or gone. It gleams as it
     did, so that it is found again, and whoever is still up is told; `lost` is where nobody could get at it. ]]
function FindService:left(player: Player, model: Model, lost: boolean)
	if lost and home then
		model:PivotTo(home.at)
		local pad, placer = home.pad, Registry.find("ItemPlacer")
		if pad and placer and (placer:isPadFree(pad) or placer:canGiveWay(pad, true)) then
			placer:reservePad(pad)
			giveBack()
			lent = { model = model, pad = pad }
		end
	end
	model:SetAttribute(Attributes.Pickup.Gold, true)
	gleam(model)
	-- (Not of the last one up: then the round is over, and nobody goes looking for it.)
	local survivors = Registry.find("SurvivorService")
	for _, other in survivors and survivors:getAliveSurvivors() or {} do
		if other ~= player then
			local name = CalloutConfig.pickupName(model)
			tell(
				player,
				nil,
				if lost and home
					then string.format("THE %s IS BACK WHERE IT WAS FOUND", name)
					else string.format("%s LEFT THE %s BEHIND", player.DisplayName, name)
			)
			return
		end
	end
end

-- ── somebody has it ─────────────────────────────────────────────────────────

local function onPickedUp(player: Player, slot: string, itemId: string, model: Instance)
	local one = gold
	if lent and model == lent.model then
		giveBack()
	end
	if one and model == one.model then
		home = { at = one.model:GetPivot(), pad = one.pad }
		-- (The model is InventoryService's to destroy, and is gone after this.)
		local enchant = EnchantConfig.get(one.enchantId)
		clearGold()
		local enchants = Registry.find("EnchantService")
		-- It says no when it cannot. Then the gun is gold, and that is all.
		local on = enchants ~= nil and enchants:apply(player, slot, one.enchantId) == true
		local name = CalloutConfig.itemName(itemId)
		tell(
			player,
			"YOU FOUND THE GOLD " .. name .. (if on and enchant then "  ·  " .. enchant.displayName else ""),
			string.format("%s FOUND THE GOLD %s", player.DisplayName, name)
		)
		chime()
		return
	end
	if prizeTold or not PRIZES[itemId] or not ClassicConfig.isOn("Finds") then
		return
	end
	prizeTold = true
	local name = CalloutConfig.itemName(itemId)
	tell(
		player,
		string.format("THE %s IS YOURS", name),
		string.format("%s HAS THE %s", player.DisplayName, name)
	)
end

local function forgetRound()
	clearGold()
	giveBack()
	home = nil
	wanted = nil
	prizeTold = false
end

-- ── Studio's way to see it ──────────────────────────────────────────────────

--[[ TestSwitches: Gold lays one out now, on a pad and with the radio, as a break would, whatever the lot says;
     Gold:here puts it in front of the first survivor instead, for a picture. ]]
function FindService:test(_key: string, argument: string?): (string, string)
	if
		not ClassicConfig.isOn("Finds")
		or Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress
	then
		return "refused", "the golden gun is Classic's, in a round that is running"
	end
	if gold then
		return "refused", string.format("the %s lies there already", CalloutConfig.pickupName(gold.model))
	end
	local one: Gold?, where: string = nil, ""
	if string.lower(argument or "") == "here" then
		local survivors = Registry.find("SurvivorService")
		local first = survivors and survivors:getAliveSurvivors()[1]
		local root = first and first.Character and RigUtil.getRoot(first.Character)
		local at = root
			and RaycastUtil.groundAt(root.Position + root.CFrame.LookVector * AHEAD, 12, { first.Character })
		if not at then
			return "refused", "nobody is up, or there is no floor in front of them"
		end
		one, where = lay(at), "in front of " .. first.Name
	else
		local fresh, away = layOnPad()
		one, where = fresh, string.format("on an item pad %d studs from the nearest survivor", away)
	end
	if not one then
		return "refused",
			string.format(
				"no free item pad between %d and %d studs from the team (Gold:here needs none)",
				ClassicConfig.Finds.Near,
				ClassicConfig.Finds.Far
			)
	end
	-- And no second one from the lot in the same round.
	wanted = false
	return "done",
		string.format(
			"a %s lies %s, with %s on it",
			CalloutConfig.pickupName(one.model),
			where,
			one.enchantId
		)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function FindService:start()
	local inventory = Registry.find("InventoryService")
	if inventory and inventory.pickedUp then
		serviceTrove:add(inventory.pickedUp:connect(onPickedUp))
	end
	local round = Registry.find("RoundService")
	if round then
		serviceTrove:add(round.phaseChanged:connect(function(isBreather: boolean, wave: number)
			if isBreather then
				onBreak(wave)
			end
		end))
		serviceTrove:add(round.roundEnded:connect(forgetRound))
	end
	-- The pads go with their map, and what lies on them stands in Workspace.
	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(forgetRound))
	end
end

function FindService:destroy()
	forgetRound()
	serviceTrove:destroy()
end

Registry.register("FindService", FindService)

return FindService
