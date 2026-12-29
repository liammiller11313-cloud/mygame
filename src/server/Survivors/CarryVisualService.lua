--!nonstrict
--[[
	CarryVisualService — what a survivor is carrying, on the survivor.

	In Left 4 Dead the single most useful thing you know about a teammate is what
	they are holding, and you learn it by LOOKING at them. There is no menu, no
	roster panel, no callout — the kit is on their back and the shotgun is in
	their hands, and a glance down a corridor tells you whether the person in
	front of you can save you and what they can do about the horde behind you.
	That read is worth more than any HUD element could be, because it comes for
	free while you are already looking where you were going to look.

	So this service mirrors two slots onto the character:

	  BACK    the Health slot. Take a kit, it appears between your shoulder
	          blades. Spend it, drop it, or go down and lose it, and it is gone.
	  HANDS   whichever weapon is selected. Swap to your pistol and the rifle is
	          replaced by it, which is the only honest way to show a swap without
	          inventing a sling. Nothing while they hang from a ledge: both hands
	          are on the lip (see wantedKeys).

	Both live on the SERVER'S copy of the character, so they replicate like any
	other part of it: everybody sees the same thing at the same moment, including
	a dead player watching from the spectate camera.

	── WHY THE HANDS MOUNT IS WORTH THE PARTS ───────────────────────────────────
	It is not only decoration. ImpactController resolves another player's muzzle
	flash by searching their character for an attachment named "Muzzle" and falls
	back to guessing a point in front of their face when it finds none. Every
	world weapon model carries one, so the moment a gun is in somebody's hands
	their muzzle flash moves to its barrel with no change on the client at all.

	── WHY THE MODEL IS WELDED, NOT PARENTED ────────────────────────────────────
	A prop parented into a character and left alone falls off it: the parts are
	simulated, the character moves, and physics resolves the disagreement by
	putting the kit on the floor twenty studs back. Every part is welded to one
	root, that root is welded to the limb, and everything is made massless so a
	kit cannot change how a survivor moves. Massless matters more than it sounds:
	a supplied prop built at map scale can weigh more than the person wearing it.

	The weld to the limb is the one with its offset written down, which is how
	Roblox wears its own accessories. See holdAt.

	── WHY IT IS SIZED FROM THE MODEL ───────────────────────────────────────────
	The medkits are props built to be read from three studs away on the floor, not
	to be worn. Scaling by a fixed factor works for a kit that happens to be about
	the right size and turns a large one into a wardrobe, so anything over
	MapConfig.Medkits.CarryMaxSize is scaled to fit that instead. Weapons need
	none of this: PlaceholderFactory has already sized and welded them.

	── THE GRIP ─────────────────────────────────────────────────────────────────
	A weapon model is held by lining its "Grip" attachment up with the hand rather
	than by a table of per-weapon offsets. PlaceholderFactory stamps that
	attachment — at the model origin for a shape it authored, guessed from the
	handle's own box for one it was given — so this file never has to know what a
	particular gun looks like. See `ensureGrip` there.

	── AND WITH WHAT IS ON IT ──────────────────────────────────────────────────
	A gun somebody has worked on at the bench is seen the way they made it: its parts, its
	paint, its charm and the name on it, all put on by the same function as in their own
	hands (Util/GunParts). What is on it is in the attributes InventoryService writes, so a
	mount is known by its gun AND by that, and one of the two changing builds it again.

	── THE ARM IS POSED ─────────────────────────────────────────────────────────
	This file used to carry a KNOWN GAP saying it was not. It is now: a looped
	idle at Action priority holds the shoulder against the walk cycle, per weapon
	class, with a shot and a reload layering over it. See setHoldPose and
	weaponTrack below, and AnimationConfig.Weapon for what plays.

	The gun is still welded a little forward of the hand so that at rest it reads
	as low-ready rather than as pointing at the floor.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationCache = require(Shared.Util.AnimationCache)
local AnimationConfig = require(Shared.Config.AnimationConfig)
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GunBuild = require(Shared.Util.GunBuild)
local GunParts = require(Shared.Util.GunParts)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)
local SmithPieces = require(Shared.Util.SmithPieces)
local TorchColor = require(Shared.Util.TorchColor)
local Trove = require(Shared.Util.Trove)
local WallyConfig = require(Shared.Config.WallyConfig)
local Warhead = require(Shared.Util.Warhead)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local KIT = MapConfig.Medkits
local LA = Attributes.Loadout
local TORCH = GameConfig.Flashlight
-- How far any light goes in Roblox, in studs, whatever its Range says.
local LIGHT_ENDS = 120

local CarryVisualService = {}

local serviceTrove = Trove.new()

--[[ The two places something can hang. Named rather than indexed because both
     the model's name and the bookkeeping key are built from this, and a mount
     appearing twice on one rig is the failure this prevents. ]]
local MOUNT = table.freeze({
	Back = "Back",
	Hands = "Hands",
})

--[[ How strong each light on a gun is without a color: what a gun light makes of it is known only where it is
     built, and a color put on later has to be worked out from that and not from the last color's. ]]
local beams: { [Light]: number } = setmetatable({}, { __mode = "k" }) :: any

local CARRY_NAME = "FL_Carried"

--[[
	Where a weapon sits relative to the hand.

	Forward of it and turned very slightly outward, so a rifle at rest reads as
	low-ready rather than as buried in the leg it would otherwise intersect.
	Rotation is deliberately near-identity: the limb already faces the way the
	survivor does, and every world model is authored barrel-down-Z, so a gripped
	weapon points where its owner is looking without any correction at all.

	These are art numbers, not balance numbers, which is why they are here rather
	than in a Config — the same split ViewmodelController's pose table makes.
]]
local HAND_OFFSET = CFrame.new(0, 0, -0.25) * CFrame.Angles(0, math.rad(-4), 0)

--[[ Fallback grip height when a limb carries no RightGripAttachment, as a
     fraction of its own length. R6 arms and R15 hands both put the hand at the
     far end of the part, so "most of the way down it" is right for both. ]]
local HAND_DROP = 0.5

--[[
	The slots whose contents are shown in the hands, and how.

	This table is the ONLY thing that decides whether a slot is visible, and it
	has now been the cause of the same bug twice. Melee was missed when it got a
	slot of its own. The throwables were missed too, and worse: buildKitModel
	below carries a whole branch for putting a molotov in somebody's fist, with a
	comment explaining why it matters — and nothing could ever reach it, because
	an unlisted slot resolves to "" and reads as empty hands.

	Both are listed now, along with the pills. "a bottle in a fist is not a read
	anybody needs at twenty studs" is what this used to say about those, and it
	was wrong in the way that only shows up in play: somebody standing still
	holding pills is about to be a second slower to react than you expect, and
	that is exactly the kind of thing the whole file exists to make visible.
]]
local HAND_SLOTS: { [string]: string } = {
	[Enums.Slot.Primary] = "Weapon",
	[Enums.Slot.Secondary] = "Weapon",
	--[[ Melee, which needs saying because this table is the ONLY thing that
	     decides whether a slot is visible. It was missed when melee got a slot of
	     its own, and the symptom was the worst kind: drawing a machete emptied
	     the survivor's hands and stopped the hold pose, because `wantedKeys`
	     resolves an unlisted slot to "" and `refresh` reads that as "holding
	     nothing". ]]
	[Enums.Slot.Melee] = "Weapon",
	--[[ A selected kit comes OFF the back and INTO the hands. That swap is the
	     single clearest tell in Left 4 Dead that somebody is about to heal, and
	     it costs nothing here: it is the same model, mounted somewhere else.

	     Its own kind rather than sharing "Held" below, and that is load-bearing:
	     wantedKeys decides whether the BACK is occupied by asking whether the
	     hands are showing a "Medkit". Give the pills that kind and selecting them
	     takes the kit off your back. ]]
	[Enums.Slot.Health] = "Medkit",
	--[[ Everything else you hold rather than wield. Same mount, same weld, same
	     sizing ceiling; they differ from a weapon only in having no torch and no
	     muzzle to hang one off. ]]
	[Enums.Slot.Pills] = "Held",
	[Enums.Slot.Throwable] = "Held",
}

--[[ What is on each survivor right now, per mount. The `key` is what is being
     shown rather than the model itself, so a refresh that would rebuild the same
     thing can be skipped — and `refresh` is called for every slot change. ]]
type Worn = { model: Model, key: string }
local worn: { [Player]: { [string]: Worn } } = {}

--[[ The hold pose, per character rather than per player: the track belongs to
     an Animator that dies with the rig, and keeping it keyed by the model is
     what stops a respawn playing into a corpse. ]]
--[[
	The fire / reload / equip tracks, per player.

	Declared up here with the other per-player tables rather than beside the
	functions that fill it, because `removeAll` and `setHoldPose` — both several
	hundred lines above where it used to sit — clear it on death and on respawn.
	A Lua local is only in scope BELOW its declaration, so those two were reading
	a nil global and throwing on every death. selene caught it; the audit's own
	checks could not, because they only know Shared module names and Roblox
	service names.
]]
local weaponTracks: { [Player]: { character: Model, tracks: { [string]: AnimationTrack } } } = {}
--[[ The shot each player's pending pump belongs to. See playShot. ]]
local pumpTokens: { [Player]: number } = {}

--[[ `id` is what is CURRENTLY playing, so a weapon swap can tell "already the
     right pose" from "needs a different one" without reloading a track to find
     out. `tracks` is every hold pose this body has loaded, by id: swapping
     between a rifle and a pistol plays the track loaded the last time, rather
     than loading a new one per swap. Each track counts against Roblox's
     per-Animator limit (64 now, down from 256), and past it new animations
     silently stop playing, so a long life of weapon swaps used to end with a
     survivor whose reloads and shots no longer animated. ]]
local holding: {
	[Player]: {
		character: Model,
		track: AnimationTrack?,
		id: number?,
		tracks: { [number]: AnimationTrack },
	},
} =
	{}

--[[ Anything that would make the prop behave like a scripted object rather than
     like a decal you can see from across a room. Mirrors PlaceholderFactory's
     own list: a supplied model routinely arrives with a ProximityPrompt still on
     it, and a prompt on somebody's back is an interact target the player can
     never reach and the prompt system has to keep evaluating. ]]
local STRIPPED = { "LuaSourceContainer", "BodyMover", "ProximityPrompt", "ClickDetector", "Sound" }

--[[ How long after a hold pose starts before its Length is believed. An
     AnimationTrack does not report one the instant it is created, and a clip
     whose asset is still arriving reads zero exactly like an empty upload — so
     the measurement waits long enough that a fetch which is going to resolve
     has, and AnimationCache refuses to call it empty until the fetch is known to
     have succeeded anyway. See setHoldPose. ]]
local HOLD_MEASURE_DELAY = 2

--[[ One line per distinct problem, per server. These name an ASSET rather than
     a player, so a broken clip must not print once per survivor per pickup for
     the rest of the round. ]]
local warned: { [string]: boolean } = {}
local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[CarryVisualService] " .. message)
end

--[[ The part to hang things off. R15 keeps the chest in UpperTorso and R6 calls
     the whole thing Torso; falling back to the root means an unusual rig gets a
     kit in roughly the right place rather than no kit at all. ]]
local function carryAnchor(character: Model): BasePart?
	return character:FindFirstChild("UpperTorso") :: BasePart?
		or character:FindFirstChild("Torso") :: BasePart?
		or RigUtil.getRoot(character)
end

--[[ The limb a weapon is held in. R15 ends the arm in RightHand and R6 has the
     whole thing as "Right Arm"; a rig with neither cannot hold anything, and
     returning nil is how that stays a missing gun rather than a gun welded to
     somebody's head. ]]
local function handAnchor(character: Model): BasePart?
	return character:FindFirstChild("RightHand") :: BasePart?
		or character:FindFirstChild("Right Arm") :: BasePart?
end

--[[ The other hand, for a pair. Nil is not fatal here the way it is for the
     right: a rig with no left hand holds the pair one-handed rather than not at
     all, which is a worse-looking gun and still a gun. ]]
local function offHandAnchor(character: Model): BasePart?
	return character:FindFirstChild("LeftHand") :: BasePart?
		or character:FindFirstChild("Left Arm") :: BasePart?
end

--[[
	Where the hand actually is, in the limb's OWN space, so nothing worked out
	from it depends on where the arm happens to be swinging at the time.

	Roblox rigs carry a RightGripAttachment on the limb for exactly this and it
	is the authored answer, so it wins. Without one the hand is assumed to be at
	the far end of the part, which is true of both rig types.
]]
local function handGrip(limb: BasePart): CFrame
	--[[ Either hand's authored grip point. A left limb carries
	     LeftGripAttachment and a right one RightGripAttachment; asking for the
	     right on a left hand finds nothing and silently falls through to the
	     geometric guess, which is a pistol held slightly wrong in one hand only
	     — the kind of asymmetry that reads as the model being broken. ]]
	local attachment = limb:FindFirstChild("LeftGripAttachment") or limb:FindFirstChild("RightGripAttachment")
	if attachment and attachment:IsA("Attachment") then
		return attachment.CFrame * HAND_OFFSET
	end
	return CFrame.new(0, -limb.Size.Y * HAND_DROP, 0) * HAND_OFFSET
end

local function strip(model: Model)
	for _, descendant in model:GetDescendants() do
		for _, className in STRIPPED do
			if descendant:IsA(className) then
				descendant:Destroy()
				break
			end
		end
	end
end

--[[ The longest side of a model's bounding box. What decides whether a supplied
     prop needs scaling down to something a person could wear. ]]
local function longestSide(model: Model): number
	local _, size = model:GetBoundingBox()
	return math.max(size.X, size.Y, size.Z)
end

--[[ Uniform scale about the model's own pivot, done by hand: every part's size and
     its offset from the pivot move together, and so do the attachments in it. A
     Grip left where it was stood off the handle it was put on, and the hand closed
     on the air above it. ]]
local function scaleModel(model: Model, factor: number)
	if math.abs(factor - 1) < 0.01 then
		return
	end
	local origin = model:GetPivot()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local offset = origin:ToObjectSpace(part.CFrame)
			part.Size *= factor
			part.CFrame = origin * CFrame.new(offset.Position * factor) * (offset - offset.Position)
		elseif part:IsA("Attachment") then
			part.Position *= factor
		end
	end
end

--[[ Welds every part to one root and returns it, so the whole prop moves as a
     single rigid body. Done before the prop touches the character: welding
     across a reparent is what leaves one screw floating in the air. ]]
local function consolidate(model: Model): BasePart?
	local root = model.PrimaryPart
	if not root then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				root = part
				break
			end
		end
	end
	if not root then
		return nil
	end
	model.PrimaryPart = root

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			--[[ Belt and braces, and one line. Every caller does reach here with
			     an unanchored model today -- AmmoFactory builds its own parts and
			     CarryVisualService tames before it places -- but that is a
			     contract held three functions away and written down nowhere. An
			     anchored part silently ignores the weld below, so the invariant
			     belongs where the weld is made. audit.py check 39 agrees. ]]
			part.Anchored = false
			-- What the bench put on hangs on the gun already (GunParts), and every weld is sent to everybody.
			if
				part:GetAttribute(SmithPieces.Mark) ~= nil and part:FindFirstChildOfClass("WeldConstraint")
			then
				continue
			end
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = root
		end
	end
	return root
end

local function mountName(mount: string): string
	return CARRY_NAME .. mount
end

local function removeMount(player: Player, mount: string)
	local entry = worn[player]
	local current = entry and entry[mount]
	if current then
		if current.model then
			current.model:Destroy()
		end
		entry[mount] = nil
	end

	--[[ Also sweep the character itself. A respawn hands us a NEW character
	     model, so the table can be empty while an old prop is still parented to
	     a rig somewhere — and two kits on one back reads as a bug even though it
	     is only a leak. ]]
	local character = player.Character
	if character then
		for _, child in character:GetChildren() do
			if child.Name == mountName(mount) then
				child:Destroy()
			end
		end
	end
end

local function removeAll(player: Player)
	for _, mount in MOUNT do
		removeMount(player, mount)
	end
	worn[player] = nil
	--[[ Not stopped, dropped. removeAll runs on death, and the rig it would be
	     writing to is on its way to being a ragdoll or a corpse. The weapon
	     tracks go the same way and for the same reason — they belong to that
	     rig's Animator, and every other teardown path already clears all
	     three. ]]
	holding[player] = nil
	weaponTracks[player] = nil
	--[[ Cancels a pump this player's last shot had scheduled. The closure checks
	     this token before it plays, so clearing it is the cancel — and a pump on
	     a body that is already a ragdoll is exactly what it should stop. ]]
	pumpTokens[player] = nil
end

--[[ Makes a prop safe to wear: no collisions, no ray hits, no weight, and no
     scripts. Called on everything that goes onto a survivor whatever built it. ]]
local function tame(model: Model)
	strip(model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
		end
	end
end

--[[ Refuses to put something enormous in a hand, and does nothing otherwise. A
     supplied prop is already the size its author meant it to be — this is only
     the ceiling, so a model built at map scale by mistake does not become a
     wardrobe on somebody's arm. Wally's is lower: he is as broad as he is long, and
     under the usual ceiling he filled half of his carrier's own view. ]]
local function fitToHand(model: Model, itemId: string)
	local longest = longestSide(model)
	local most = if itemId == Enums.Throwable.Wally then WallyConfig.HandSize else KIT.CarryMaxSize
	if longest > most then
		scaleModel(model, most / math.max(longest, 0.01))
	end
end

--[[ The size a kit is worn at, and held at: it must not grow on its way from the
     back to the hands. The map's medkits and the defibrillator are built to be
     read across a room from the floor, so they are shrunk by CarryScale before
     the ceiling is even considered. ]]
local function fitToBack(model: Model)
	local longest = longestSide(model)
	local factor = KIT.CarryScale
	if longest * factor > KIT.CarryMaxSize then
		factor = KIT.CarryMaxSize / math.max(longest, 0.01)
	end
	scaleModel(model, factor)
end

--[[
	The prop for anything a survivor carries that is not a weapon, looked for in
	this order:

	  1. The map's own model. MapItemService has it for a medkit or pills; for a
	     throwable buildThrowableModel asks there and then in Assets.Throwables.
	  2. PlaceholderFactory.buildLoosePickup: an Assets.Pickups entry, or the
	     built-in shape the item has on its pad.

	The second is where a defibrillator always comes from, because no map places
	one, and a throwable or a pill bottle nobody supplied. All of those used to have
	nothing to show. A survivor holding a molotov held out an empty fist, and one
	carrying the thing that brings the dead back looked like one carrying nothing,
	when a teammate counts on exactly that read to decide whether to push.

	Nil is still a normal answer, for a medkit on a map with none and none in
	Assets.Pickups: there is no built-in medkit on purpose (see PICKUP_BUILDERS in
	PlaceholderFactory), and no prop beats a wrong one.
]]
local function buildKitModel(itemId: string): Model?
	local factory: any = Registry.find("PlaceholderFactory")
	local family = MapConfig.mapItemFor(itemId)
	local slot = if Enums.Throwable[itemId]
		then Enums.Slot.Throwable
		elseif family then family.slot
		elseif itemId == Enums.HealthItem.Defibrillator then Enums.Slot.Health
		else nil
	if not slot then
		return nil
	end

	local model: Model? = nil
	if slot == Enums.Slot.Throwable then
		model = factory
			and typeof(factory.buildThrowableModel) == "function"
			and factory:buildThrowableModel(itemId)
	elseif family then
		local mapItems: any = Registry.find("MapItemService")
		local template = mapItems
			and typeof(mapItems.getTemplate) == "function"
			and mapItems:getTemplate(itemId)
		model = template and template:Clone()
	end
	if not model then
		model = factory
			and typeof(factory.buildLoosePickup) == "function"
			and factory:buildLoosePickup(slot, itemId)
	end
	if not model then
		return nil
	end

	--[[ Which item it is, in so many words: a medkit and a defibrillator are worn
	     on the same mount under the same name, and the hotbar draws its medkit
	     from the one on your back (UI/ItemIcon). The id alone does not make it a
	     pickup; that takes a slot and the tag. ]]
	model:SetAttribute(Attributes.Pickup.ItemId, itemId)
	tame(model)
	if slot == Enums.Slot.Health then
		fitToBack(model)
	else
		fitToHand(model, itemId)
	end
	return model
end

--[[ The world weapon model. PlaceholderFactory answers with the user's model or
     a grey-box and never with nothing for a real weapon id, so a nil here means
     the id was not a weapon — which is what happens the frame a slot is cleared.

     `text` and `tag` are what is on it from the workbench, and go on before anything
     else is done with it: the hand, the torch and the welds take it as it is then. ]]
local function buildWeaponModel(itemId: string, text: string?, tag: string?): Model?
	local definition = WeaponConfig.get(itemId)
	if not definition then
		return nil
	end
	local factory = Registry.find("PlaceholderFactory")
	if not factory then
		return nil
	end
	local model = factory:buildWeaponModel(itemId)
	if not model then
		return nil
	end
	if GunParts.key(itemId, text, tag) ~= "" then
		local ok, why = pcall(GunParts.fit, model, itemId, text, tag)
		if not ok then
			-- The gun without its parts is still the gun, and nobody's hands are empty for it.
			warnOnce(
				"parts:" .. itemId,
				string.format("the %s is held without all of its parts: %s", itemId, tostring(why))
			)
		end
	end
	tame(model)
	if definition.class == "Launcher" and not definition.nativeTool then
		Warhead.dress(model, itemId)
	end
	return model
end

--[[
	The flashlight, on the weapon, for everybody else to see.

	Its own attachment rather than the Muzzle, so the artist's stays as they left
	it. It borrows the Muzzle's place, because the beam should start at the barrel
	and not inside the receiver, and shines out of the front of the weapon's
	PrimaryPart.

	`NormalId.Front` is -Z, and PlaceholderFactory sees to it that on every weapon
	that is down the barrel, whatever rotation the artist's own Handle has. See
	`ensureRoot` there.

	In the color its owner has put on, and as bright on a wall as the plain one (Util/TorchColor).

	A gun light from the workbench shines from its own lens instead, brighter, and as far
	as a light goes in Roblox.
]]
local function addBeam(player: Player, model: Model, torch: number?)
	if not TORCH.Enabled then
		return
	end
	local handle = model.PrimaryPart
	if not handle then
		return
	end

	local muzzlePosition = Vector3.zero
	local from = if torch and SmithPieces.point(model, SmithPieces.Lens) then SmithPieces.Lens else "Muzzle"
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Attachment") and descendant.Name == from then
			local host = descendant.Parent
			if host and host:IsA("BasePart") then
				muzzlePosition = handle.CFrame:ToObjectSpace(host.CFrame * descendant.CFrame).Position
			end
			break
		end
	end

	local beam = Instance.new("Attachment")
	beam.Name = "FL_Beam"
	beam.CFrame = CFrame.new(muzzlePosition)
	beam.Parent = handle

	local light = Instance.new("SpotLight")
	light.Name = "FL_Torch"
	light.Angle = TORCH.Angle
	local plain = TORCH.Brightness * (torch or 1)
	local color, times = TorchColor.of(Attributes.get(player, Attributes.Player.WornLight, ""))
	beams[light] = plain
	light.Brightness = plain * times
	light.Range = if torch then math.min(TORCH.Range * torch, LIGHT_ENDS) else TORCH.Range
	light.Color = color
	light.Face = Enum.NormalId.Front
	--[[ Four shadow-casting spotlights in a horde is the most expensive thing
	     this game could ask a phone to draw, and against fog this thick the
	     shadows are invisible anyway. ]]
	light.Shadows = false
	light.Parent = beam
end

--[[
	Where something has to be moved to for the hand to be holding it: the model's
	pivot, in whatever space `target` is given in, which is the limb's own.

	Expressed as the rigid transform from the hold point's CURRENT world CFrame
	to the one we want, applied to the model's pivot — rather than as "put the
	primary part here". The grip does not have to live on the primary part: a
	supplied model that shipped its own RightGripAttachment has it wherever the
	artist put it, and pivoting to the primary part would then hold that gun by
	the wrong end of itself.

	Two hold points, and the fallback is not a safety net — it is the only one a
	medkit has:

	  1. A "Grip" attachment. PlaceholderFactory stamps one on every weapon it
	     hands out, so this is the path every gun takes. The built-in
	     defibrillator has one on its carry handle.
	  2. The centre of the model's own bounding box. A medkit comes off the map
	     as a prop, not out of the weapon pipeline, and has no attachments at all
	     — refusing to mount it (which is what this did at first) meant a
	     survivor who selected their kit was left holding nothing.
]]
local function holdPose(model: Model, target: CFrame): CFrame
	local grip: Attachment? = nil
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Attachment") and descendant.Name == "Grip" then
			grip = descendant
			break
		end
	end

	local host = grip and grip.Parent
	local hold: CFrame
	if grip and host and host:IsA("BasePart") then
		hold = host.CFrame * grip.CFrame
	else
		--[[ The box CENTRE, not the pivot: a prop's pivot is wherever the artist
		     left it and is routinely outside the object, while the middle of the
		     thing is always somewhere a hand could plausibly be. ]]
		hold = model:GetBoundingBox()
	end

	return (target * hold:Inverse()) * model:GetPivot()
end

--[[
	Stands `model` at `pose` and holds it there. `pose` is where the model's pivot
	goes in the LIMB'S own space, and the weld says so in numbers.

	── WHY A WELD AND NOT A WELDCONSTRAINT ─────────────────────────────────────
	NOT because a WeldConstraint held a real survivor's gun wrong. It never did:
	the alpha61 test measured a standing survivor's gun in the same place on the
	server and on a client, and a downed teammate's pistol where it belongs on the
	other player's screen. There is no fault here for a client to correct.

	But a WeldConstraint has no offset you can set. It takes one from wherever its
	two parts stand when it wakes, so it is right only while nothing moves the
	hand between lining the gun up and that moment. On a body already in the world
	nothing does. PoseLineup dresses its bodies before they are, and there
	something did: its pistols hung one and two studs from the hand, on the server
	and so on every screen. A Weld is told instead: C0 is the grip in the hand's
	own space, worked out from the grip and the model alone
	(`Part1.CFrame * C1 == Part0.CFrame * C0`), so there is no wrong moment to make
	one. It copies with its offset, comes out of the world and goes back in with it
	(the lineup does both to a survivor's own gun), and PoseWeldProbe can hold what
	is on the screen to the number written in it.
]]
local function holdAt(limb: BasePart, model: Model, root: BasePart, pose: CFrame)
	local offset = pose * model:GetPivot():ToObjectSpace(root.CFrame)
	model:PivotTo(limb.CFrame * pose)

	local weld = Instance.new("Weld")
	weld.C0 = offset
	weld.Part0 = limb
	weld.Part1 = root
	weld.Parent = root
end

--[[
	Puts `model` on the character and welds it there. `target` is in the anchor's
	own space: where a hand holds it, by its grip, or where a back wears it, by
	its pivot.

	The pose is applied BEFORE parenting, so the prop never exists for a frame at
	the world origin with a physics step in between — which is visible as a flash
	of gun at the middle of the map every time somebody swaps weapons.
]]
local function place(character: Model, anchor: BasePart, model: Model, target: CFrame, mount: string): boolean
	local root = consolidate(model)
	if not root then
		model:Destroy()
		return false
	end

	model.Name = mountName(mount)

	--[[ After consolidate, never before: that names a PrimaryPart for a prop that
	     came without one (a kit straight off the map), which moves the model's
	     pivot to it, and a hold worked out against the old pivot then held the
	     kit beside the hand by the distance between the two. ]]
	local pose = if mount == MOUNT.Hands then holdPose(model, target) else target

	--[[ Welded BEFORE parenting, so the prop is never a loose unanchored body in
	     the workspace for even one physics step. Posing it first and parenting it
	     last means the frame it appears is the frame it is already in place and
	     already attached. ]]
	holdAt(anchor, model, root, pose)

	model.Parent = character
	return true
end

--[[ What PlaceholderFactory names the two halves of a pair, and the attribute
     it marks the pair with. Read rather than re-derived: which gun is the left
     one is a geometry question that was already answered once, at boot, against
     the template — asking it again per equip could get a different answer for
     the same model. ]]
local DUAL_ATTRIBUTE = "FL_DualWield"
local DUAL_LEFT = "FL_Left"
local DUAL_RIGHT = "FL_Right"

--[[
	Mounts a pair: one gun in each hand.

	Not `place`, and the difference is the whole feature. `place` consolidates
	the model into ONE rigid body and welds it to ONE limb, which for a pair
	welds both pistols to the right hand and leaves the left one hanging in the
	air beside it. Each half is already its own assembly with its own Handle and
	its own Grip — see PlaceholderFactory.adoptDualWeapon — so each is posed and
	welded independently and the model itself is only a container.

	Falls back to the ordinary one-handed mount when anything is missing: a rig
	with no left hand, or a model that reached here without both halves. A pair
	held wrong is a bug worth seeing; a pair that does not appear is a player
	with no gun.
]]
local function placeDual(character: Model, right: BasePart, model: Model, mount: string): boolean
	local leftLimb = offHandAnchor(character)
	local leftHalf = model:FindFirstChild(DUAL_LEFT)
	local rightHalf = model:FindFirstChild(DUAL_RIGHT)
	if
		not leftLimb
		or not (leftHalf and leftHalf:IsA("Model") and leftHalf.PrimaryPart)
		or not (rightHalf and rightHalf:IsA("Model") and rightHalf.PrimaryPart)
	then
		return false
	end

	model.Name = mountName(mount)

	for limb, half in { [right] = rightHalf :: Model, [leftLimb] = leftHalf :: Model } do
		--[[ Each half against its OWN grip and its own hand. holdPose returns
		     where this model's pivot has to go for its Grip to land on the
		     target, so running it per half is what puts two guns in two places
		     rather than one gun twice. ]]
		holdAt(limb, half, half.PrimaryPart :: BasePart, holdPose(half, handGrip(limb)))
	end

	--[[ Parented last, like `place`, so neither half is ever a loose unanchored
	     body in the workspace for a physics step. ]]
	model.Parent = character
	return true
end

--[[ Builds and mounts one thing. `kind` is what HAND_SLOTS names, or "Medkit"
     for the back. Returns false when there is nothing sensible to show, which is
     not an error — see buildKitModel. ]]
local function attach(
	player: Player,
	mount: string,
	kind: string,
	itemId: string,
	text: string?,
	tag: string?
): Model?
	local character = player.Character
	if not character or not character.Parent then
		return nil
	end

	if mount == MOUNT.Hands then
		local limb = handAnchor(character)
		if not limb then
			return nil
		end
		local model = if kind == "Weapon" then buildWeaponModel(itemId, text, tag) else buildKitModel(itemId)
		if not model then
			return nil
		end
		--[[ Weapons only. The torch is on the GUN, so a survivor who has pulled
		     their medkit out has no beam for the length of the heal — which is
		     the correct read rather than a gap: they are not covering anybody
		     while they are patching themselves up, and their own view light is
		     unaffected, so nobody is ever left in the dark by it. ]]
		if kind == "Weapon" then
			local definition = GunBuild.definition(itemId, text)
			addBeam(player, model, if definition then definition.torch else nil)
		end
		--[[ A pair goes to two hands. Tried first and falling through on any
		     reason it cannot — no left hand on the rig, a model that reached
		     here without both halves — because a pair mounted one-handed is a
		     gun that looks wrong, and no mount at all is a player holding
		     nothing. ]]
		if model:GetAttribute(DUAL_ATTRIBUTE) == true and placeDual(character, limb, model, mount) then
			return model
		end
		return if place(character, limb, model, handGrip(limb), mount) then model else nil
	end

	local anchor = carryAnchor(character)
	if not anchor then
		return nil
	end
	local model = buildKitModel(itemId)
	if not model then
		return nil
	end
	return if place(character, anchor, model, KIT.CarryOffset, mount) then model else nil
end

--[[
	The Animator for a character, created if the rig arrived without one.

	Roblox normally puts one under a player's Humanoid when the character loads,
	but "normally" is not "always" — a rig assembled by something other than the
	default character pipeline may arrive bare, and the answer used to be to
	silently not pose the arm. That is indistinguishable from the animation
	failing to load, which is the bug this whole path was chased for.
]]
local function animatorFor(character: Model?): Animator?
	if not character or not character.Parent then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	return animator
end

--[[
	Which idle pose a survivor should be in, given what is in their hands.

	A gun class that declares an `idle` gets it — a two-handed low-ready authored
	for this game. Everything else falls back to SurvivorHold, Roblox's generic
	ToolNone, which is the right answer for a machete and would look wrong on a
	rifle.

	Returns nil for empty hands, which is how the caller knows to stop.
]]
local function holdIdleId(player: Player, character: Model?): number?
	if not character then
		return nil
	end

	local inventory = Registry.find("InventoryService")
	if inventory and typeof(inventory.getActiveWeapon) == "function" then
		local ok, weaponId = pcall(inventory.getActiveWeapon, inventory, player)
		if ok and typeof(weaponId) == "string" then
			local definition = WeaponConfig.get(weaponId)
			local set = definition and AnimationConfig.forWeaponClass(definition.class)
			--[[
				A hold Roblox has REFUSED is worse than no hold at all: the caller
				stops on a failed id, so the arm keeps swinging as if nothing were
				in it. Roblox's own ToolNone below always loads, so a refused class
				pose falls back to the generic one rather than to nothing.

				── AND AN EMPTY ONE IS THE SAME FAILURE ─────────────────────────
				A clip published before any keyframes were saved fetches perfectly
				well and is zero seconds long. It loads, sits at Action priority
				over the walk cycle, and poses nothing — so it beats the generic
				ToolNone below by being present, and the arm swings anyway. That is
				not hypothetical here: the Shotgun idle was exactly this until it
				was published again (the alpha61 probe read a shotgun holder's
				arms in a hold of its own).

				Gated on isLoaded, not on length alone. Length is also zero for a
				clip whose asset has not landed yet, and dropping one of those would
				take the hold away from every survivor in the first seconds of a
				round — so it only counts as empty once the fetch is known to have
				succeeded.
			]]
			local usable = set
				and set.idle
				and not AnimationCache.hasFailed(set.idle)
				and not AnimationCache.isEmpty(set.idle)
			if usable then
				return set.idle
			end
		end
	end

	return AnimationConfig.SurvivorHold[AnimationConfig.rigOf(character)]
end

--[[
	The arm pose for a survivor holding something.

	Loaded on the server so it replicates to every client, which is the whole
	point: the swing this fixes is the one OTHER players see.

	The pose is now per weapon class rather than one clip for everything, so
	swapping a rifle for a machete swaps the pose with it. That is what `id` on
	the entry is for: a pose that is already the right one is left alone, and a
	pose that is not is crossfaded rather than stacked — two looped clips on one
	arm at the same priority reads as neither of them.

	Everything here is best-effort. A rig with no Animator, an id that will not
	load, a clip authored for the other build: all of them end with no pose and a
	gun that swings, which is exactly where this started. None of them is worth
	failing a mount over.
]]
local function setHoldPose(player: Player, wanted: boolean)
	local character = player.Character
	local entry = holding[player]

	--[[ A new character invalidates the old track outright. Stopping it would be
	     writing to an Animator inside a rig that is being destroyed. ]]
	if entry and entry.character ~= character then
		entry = nil
		holding[player] = nil
		weaponTracks[player] = nil
	end

	--[[ Stopped, not dropped. The entry stays so that picking the same weapon back
	     up replays the track it already has: LoadAnimation returns a NEW track on
	     every call, and clearing here would allocate one per empty-handed moment
	     for the rest of the round. ]]
	if not wanted then
		if entry and entry.track then
			entry.track:Stop(0.15)
		end
		return
	end

	local id = holdIdleId(player, character)
	if not id then
		return
	end

	if entry and entry.track then
		if entry.id == id then
			if not entry.track.IsPlaying then
				entry.track:Play(0.15)
			end
			return
		end
		--[[ The weapon changed to something that poses differently. The old clip
		     goes first: crossfading two loops that both key the right arm leaves
		     the arm somewhere between them for as long as both are playing. ]]
		entry.track:Stop(0.1)
	end

	local animator = animatorFor(character)
	if not animator then
		return
	end

	local tracks: { [number]: AnimationTrack } = if entry then entry.tracks else {}
	local track = tracks[id]
	if track and not track.Parent then
		track = nil
	end
	if not track then
		--[[ From the cache, which keeps the Animation instance alive for the life
		     of the server. Building one here and destroying it after LoadAnimation
		     — as this did — leaves the track unable to resolve its own asset
		     fetch, so it plays only when the id happened to be cached already.
		     See Shared/Util/AnimationCache. ]]
		local loaded = AnimationCache.load(animator, id)
		if not loaded then
			return
		end
		--[[ Stated rather than inherited. Roblox's ToolNone ships at Action
		     priority and that is what makes it win the shoulder against the walk
		     cycle, but an idle authored in Studio defaults to Idle priority and
		     would silently do nothing under it. ]]
		loaded.Priority = Enum.AnimationPriority.Action
		loaded.Looped = true
		tracks[id] = loaded
		track = loaded
	end
	if AnimationCache.hasFailed(id) then
		--[[ A track for an unfetchable id is an ordinary track that never plays.
		     Not worth a warning here — the cache already named the id once — but
		     it is worth not pretending the pose is on. Kept in `tracks` all the
		     same, so asking again does not load another; nothing is playing, so
		     there is no current track or id. ]]
		holding[player] = { character = character, tracks = tracks }
		return
	end
	track:Play(0.15)

	holding[player] = { character = character, track = track, id = id, tracks = tracks }

	--[[
		MEASURE IT ONCE, and if it turns out to be an empty upload, fall back.

		A clip published before any keyframes were saved fetches successfully and
		is zero seconds long. It loads, wins the shoulder at Action priority, and
		poses nothing — so it beats Roblox's generic ToolNone below by being
		present, and the arm swings as if the hands were empty. The Shotgun idle
		was once exactly that (see holdIdleId).

		Deferred, because Length is not populated the instant a track is created —
		and read through AnimationCache, which only believes a zero once the fetch
		has actually succeeded. So a clip that is merely still arriving is left
		alone; one that arrived empty is recorded server-wide, and holdIdleId then
		routes every survivor to SurvivorHold instead. That recursion terminates:
		the second pass cannot choose the same id.
	]]
	task.delay(HOLD_MEASURE_DELAY, function()
		local current = holding[player]
		if not current or current.track ~= track or not track.Parent then
			return
		end
		if AnimationCache.isEmpty(id) then
			return
		end
		AnimationCache.noteLength(id, track.Length)
		if not AnimationCache.isEmpty(id) then
			return
		end
		warnOnce(
			"emptyhold:" .. tostring(id),
			string.format(
				"animation %d is a hold pose with no keyframes in it — it fetched, but it is zero "
					.. "seconds long, so it posed nothing while outranking the generic hold. Falling "
					.. "back to SurvivorHold. Open it in the Animation Editor, check the timeline "
					.. "actually has poses on it, and publish again.",
				id
			)
		)
		--[[ Destroyed rather than kept: holdIdleId will never choose this id
		     again, so the track would only sit against the Animator's limit. ]]
		track:Stop(0)
		current.tracks[id] = nil
		track:Destroy()
		holding[player] = { character = current.character, tracks = current.tracks }
		setHoldPose(player, true)
	end)
end

--[[
	The two clips that play OVER the hold pose: a shot and a reload.

	Same reasoning as the pose itself — loaded on the server so they replicate,
	because what these are for is the survivor twenty studs ahead of you visibly
	working a bolt. The player doing it is in first person and will never see
	their own; ViewmodelController's procedural kick is their half of it.

	── ONE ANIMATOR, TWO CACHES ────────────────────────────────────────────────
	Tracks are cached per character rather than per play. A rifle at 700rpm fires
	twelve times a second, and LoadAnimation on every one of those would be twelve
	AnimationTracks a second per shooter — the exact allocation pattern
	AnimationCache exists to stop, one level up.

	The cache is dropped when the character is, which is the only lifetime that
	matters: a track belongs to an Animator, and an Animator belongs to a rig.
	The table itself is declared up with the other per-player state — see there
	for why it cannot live down here.
]]

--[[
	Priorities, and all four of them are used.

	The hold pose loops at Action, so everything one-shot sits above it or would
	be blended against a clip that never stops. Above that the order is what
	should win when two land together:

	    equip   Action2   the draw
	    fire    Action3   a shot the frame after a draw shows the shot
	    reload  Action4   a shot the frame a reload ends does not cut the reload

	Roblox blends equal priorities BY WEIGHT, which for two clips both keying the
	right arm reads as neither of them playing — so "they are different clips" is
	not enough on its own, they have to be different priorities.
]]
--[[ Used only by a gun that declares a pump but no rpm, which is a config
     mistake rather than a state — a beat, so the clip still reads as following
     the shot rather than sharing it. ]]
local PUMP_FALLBACK_DELAY = 0.2

local WEAPON_PRIORITY: { [string]: Enum.AnimationPriority } = {
	equip = Enum.AnimationPriority.Action2,
	fire = Enum.AnimationPriority.Action3,
	--[[ The same tier as the shot, because that is what it is: the second half of
	     one event. They never overlap — the pump is scheduled for a point PAST the
	     shot — and giving it its own tier would only let it outrank a reload the
	     player started in between, which is a player who has decided they would
	     rather reload than admire the action. ]]
	pump = Enum.AnimationPriority.Action3,
	reload = Enum.AnimationPriority.Action4,
}

--[[ The track for one role on one player, built once and kept.

	Returns nil for everything that is legitimately absent — no character, no
	Animator, a class with no clips (melee), an id that will not fetch — because
	every one of those ends the same way: no animation, and a hold pose that still
	holds. None of them is worth a warning per shot. ]]
--[[ The definition of what this player is actually holding, or nil. Two callers
     need it now — which clip to play, and how long to wait before the pump — and
     asking InventoryService twice for one shot is one lookup too many. ]]
local function activeDefinition(player: Player): any
	local inventory = Registry.find("InventoryService")
	if not inventory or typeof(inventory.getActiveWeapon) ~= "function" then
		return nil
	end
	local ok, weaponId = pcall(inventory.getActiveWeapon, inventory, player)
	if not ok or typeof(weaponId) ~= "string" then
		return nil
	end
	return WeaponConfig.get(weaponId)
end

local function weaponTrack(player: Player, role: string): AnimationTrack?
	local character = player.Character
	if not character or not character.Parent then
		return nil
	end

	local entry = weaponTracks[player]
	if entry and entry.character ~= character then
		entry = nil
		weaponTracks[player] = nil
	end

	local definition = activeDefinition(player)
	local set = definition and AnimationConfig.forWeaponClass(definition.class)
	local id = set and set[role]
	if not id then
		return nil
	end

	--[[ A clip Roblox has REFUSED — an id uploaded under a personal account in a
	     group-owned place — borrows the spare rather than playing nothing, so a
	     shotgun still moves when it fires. Only ever engages for an id preloading
	     has actually reported as failed, so the day those ids are re-uploaded this
	     goes quiet on its own. See AnimationConfig.WeaponFallback. ]]
	if AnimationCache.hasFailed(id) then
		local spare = AnimationConfig.WeaponFallback[role]
		if spare and spare ~= id and not AnimationCache.hasFailed(spare) then
			id = spare
		end
	end

	--[[ Keyed by ROLE AND ID, so switching from a rifle to a shotgun mid-fight
	     gets the shotgun's clip rather than the rifle's cached one. The two share
	     a reload id today and this costs nothing; it is what stops the sharing
	     from becoming an assumption.

	     It is the RESOLVED id, which matters: preloading answers asynchronously,
	     so the first track built for a broken id can be built before anything
	     knows it is broken. Once the failure lands the key changes and the next
	     ask builds the spare instead of returning the dead one forever. ]]
	local key = role .. ":" .. tostring(id)
	if entry and entry.tracks[key] then
		return entry.tracks[key]
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local track = AnimationCache.load(animator, id)
	if not track or AnimationCache.hasFailed(id) then
		return nil
	end
	track.Priority = WEAPON_PRIORITY[role] or Enum.AnimationPriority.Action2
	track.Looped = false

	if not entry then
		entry = { character = character, tracks = {} }
		weaponTracks[player] = entry
	end
	entry.tracks[key] = track
	return track
end

--[[
	A shot, and — for a gun with an action to work — the pump that follows it.

	The shot itself is restarted from zero rather than left to finish, because at
	any automatic rate of fire the previous one has not: a clip allowed to run its
	course would play once per burst instead of once per round.

	The pump is a SEPARATE clip at a LATER moment, which is the whole reason it is
	not part of `fire`. It lands at WeaponConfig.PumpPoint through the shot's
	cycle — the same instant the shooter's own viewmodel kicks and the pump sound
	plays, so what a teammate sees twenty studs away is in time with what the
	shooter feels.

	`pumpToken` is what makes a second shot cancel the first shot's pump. Without
	it, a player who fires again before the beat gets both pumps queued, and the
	hands work the action twice for one shell — worse than not animating it.
]]
local function playShot(player: Player)
	local track = weaponTrack(player, "fire")
	if track then
		track:Stop(0)
		track:Play(0.05)
	end

	--[[ Only a pump-action works one. The clip is declared on the whole Shotgun
	     class, and the semi-auto, drum and sawn-off shotguns racked a pump on
	     every teammate's screen that the shooter's own view never showed. ]]
	local firing = activeDefinition(player)
	local pump = if firing and firing.fireMode == "Pump" then weaponTrack(player, "pump") else nil
	if not pump then
		pumpTokens[player] = nil
		return
	end

	local token = (pumpTokens[player] or 0) + 1
	pumpTokens[player] = token
	pump:Stop(0)

	local definition = activeDefinition(player)
	local rpm = if definition and typeof(definition.rpm) == "number" then definition.rpm else 0
	local delay = if rpm > 0 then (60 / rpm) * WeaponConfig.PumpPoint else PUMP_FALLBACK_DELAY

	task.delay(delay, function()
		if pumpTokens[player] ~= token then
			return -- fired again, or switched to something with no action to work
		end
		--[[ Re-resolved rather than captured. Between the shot and the beat the
		     player can respawn or swap weapons, and the track from the character
		     they had is attached to an Animator that no longer exists. Asking
		     again returns nil in exactly those cases. ]]
		local fresh = weaponTrack(player, "pump")
		if fresh then
			fresh:Play(0.05)
		end
	end)
end

--[[
	The draw, when the weapon in hand changes.

	Fired from applyMount rather than from a slot-change signal, because what this
	animates is the model APPEARING in the hand — and a slot change that failed to
	build a model should not produce an arm bringing nothing up. Same rule the
	hold pose follows.

	Not played on the first mount of a life, which is a survivor spawning already
	holding their loadout rather than drawing it. Doing so is a draw animation
	every player watches at the start of every round, which is a cost with no
	information in it.
]]
local function playEquip(player: Player)
	local track = weaponTrack(player, "equip")
	if not track then
		return
	end
	track:Stop(0)
	track:Play(0.08)
end

--[[ A reload, driven by the attribute InventoryService already publishes rather
     than by a second signal. It is set for the whole sequence — including the
     shotgun's shell-by-shell one, which is one attribute over several seconds —
     so the clip runs while it is true and is cut when it goes false, whether that
     was a finished reload or one the player interrupted by firing. ]]
--[[ The reload clip that is actually playing, per player. The stop used to look
     the track up again from whatever weapon was active by then, and every path
     that interrupts a reload changes the weapon first, so the old clip kept
     playing after a swap, a drop or going down. ]]
local reloadPlaying: { [Player]: AnimationTrack } = setmetatable({}, { __mode = "k" }) :: any

local function setReloading(player: Player, reloading: boolean)
	local previous = reloadPlaying[player]
	reloadPlaying[player] = nil
	if previous then
		previous:Stop(if reloading then 0 else 0.15)
	end
	if not reloading then
		return
	end
	local track = weaponTrack(player, "reload")
	if track then
		track:Stop(0)
		track:Play(0.1)
		reloadPlaying[player] = track
	end
end

--[[ One mount, brought in line with what it should be showing. Split out of
     refresh so the two mounts cannot drift apart in the handling of a rebuild. ]]
local function applyMount(
	player: Player,
	entry: { [string]: Worn },
	mount: string,
	key: string,
	text: string?,
	tag: string?
)
	local current = entry[mount]
	if current and current.key == key then
		return
	end
	removeMount(player, mount)
	if key == "" then
		return
	end
	local kind, itemId = string.match(key, "^(%w+):([^\n]+)")
	if not kind then
		return
	end
	local model = attach(player, mount, kind, itemId, text, tag)
	if model then
		entry[mount] = { model = model, key = key }
	end
end

-- The name on a gun somebody carries, out of the slot it is in.
local function tagOf(player: Player, weaponId: string): string
	local first = GunBuild.names(weaponId, player:GetAttribute(LA.PrimaryBuild))
	local tag = player:GetAttribute(if first then LA.PrimaryTag else LA.SecondaryTag)
	return if typeof(tag) == "string" then tag else ""
end

--[[
	What each mount should be showing, as a key.

	One string per mount, built from the kind and the item, because that is
	exactly what has to change for a rebuild to be worth doing — and `refresh` is
	called on every slot change of every kind. An empty string means bare. A gun's
	key has a second line, what is on it from the workbench (GunParts.key), and that
	comes back beside it: the line of its build and the name on it.
]]
local function wantedKeys(player: Player): (string, string, string?, string?)
	--[[ Nothing on a walrus. The survivor inside is hidden, and a weapon or
	     medkit mounted on them (and the gun's torch) stuck out of the walrus
	     for everyone to see. The mounts come back when it ends. ]]
	if player:GetAttribute(Attributes.Player.IsWalrus) == true then
		return "", ""
	end
	local inventory = Registry.find("InventoryService")
	if not inventory then
		return "", ""
	end
	local loadout = inventory:getLoadout(player)
	if not loadout then
		return "", ""
	end

	local health = loadout[Enums.Slot.Health]
	local healthId = health and health.itemId or ""

	--[[ Nobody hangs from a ledge holding a gun. Both hands are on the lip, so
	     whatever was in them is put away for as long as they hang (a kit goes to
	     the back, as it does for any other slot) and comes back when they are
	     pulled up or fall. It costs them nothing: BallisticsService refuses a
	     hanging survivor's shot, InventoryService refuses their swap, and their
	     own viewmodel is hidden for the same reason. Left where it was, a gun
	     stood straight up out of the hand that was meant to be holding on. ]]
	local hanging = player:GetAttribute(Attributes.Player.State) == Enums.SurvivorState.LedgeHanging

	local active = player:GetAttribute(LA.ActiveSlot)
	local activeSlot = if typeof(active) == "string" then active else Enums.Slot.Secondary
	local kind = if hanging then nil else HAND_SLOTS[activeSlot]
	local entry = loadout[activeSlot]
	local handsId = entry and entry.itemId or ""

	--[[ A native tool puts nothing in the hands, because it has already put
	     something there. The four Brickbattle weapons are real Roblox Tools; the
	     engine welds a Tool's Handle to the right hand the moment it is equipped,
	     which is the same hand this service mounts to. Both doing it is two
	     models in one fist. See NativeToolService. ]]
	local native = Registry.find("NativeToolService")
	if native and typeof(native.isNative) == "function" and native:isNative(handsId) then
		handsId = ""
	end

	local hands = if kind and handsId ~= "" then kind .. ":" .. handsId else ""
	local text: string?, tag: string? = nil, nil
	if kind == "Weapon" and hands ~= "" then
		text, tag = GunBuild.of(player, handsId), tagOf(player, handsId)
		local look = GunParts.key(handsId, text, tag)
		if look ~= "" then
			hands ..= "\n" .. look
		end
	end
	--[[ The kit is on the back UNLESS it is in the hands. Two mounts showing the
	     same object at once is the one arrangement that reads as broken. ]]
	local back = if healthId ~= "" and kind ~= "Medkit" then "Medkit:" .. healthId else ""
	return back, hands, text, tag
end

-- Which item a mount shows, whatever is on it.
local function itemOf(key: string): string
	return string.match(key, "^[^\n]*") or ""
end

--[[ A launcher in the hands shows what it fires while there is something in it, and nothing while there
     is not (Util/Warhead). Any other gun is not asked. ]]
local function showLoad(player: Player)
	local entry = worn[player]
	local held = entry and entry[MOUNT.Hands]
	local itemId = held and string.match(held.key, "^Weapon:([^\n]+)")
	local definition = itemId and WeaponConfig.get(itemId)
	if not held or not definition or definition.class ~= "Launcher" then
		return
	end
	local inventory = Registry.find("InventoryService")
	local loadout = inventory and inventory:getLoadout(player)
	local slot = loadout and loadout[definition.slot]
	if slot and slot.itemId == itemId then
		Warhead.show(held.model, (slot.ammo or 0) > 0)
	end
end

--[[ Somebody has put on another flashlight, or taken it off. The lamp that is there gets the color: the gun is not
     built again for it. LookService lets the attribute change four times a second and no more. ]]
local function tint(player: Player)
	local entry = worn[player]
	local held = entry and entry[MOUNT.Hands]
	if not held or not held.model then
		return
	end
	local color, times = TorchColor.of(Attributes.get(player, Attributes.Player.WornLight, ""))
	for _, light in held.model:GetDescendants() do
		local plain = if light:IsA("Light") then beams[light] else nil
		if plain then
			light.Color = color
			light.Brightness = plain * times
		end
	end
end

--[[ Brings both mounts in line with the loadout. Cheap to call repeatedly:
     showing the same thing twice does nothing, which matters because `changed`
     fires for every slot and most of them move neither mount. ]]
function CarryVisualService:refresh(player: Player)
	local backKey, handsKey, text, tag = wantedKeys(player)
	local entry = worn[player]
	if not entry then
		entry = {}
		worn[player] = entry
	end

	local heldBefore = entry[MOUNT.Hands]

	applyMount(player, entry, MOUNT.Back, backKey)
	applyMount(player, entry, MOUNT.Hands, handsKey, text, tag)
	showLoad(player)

	--[[ Keyed off what was actually MOUNTED rather than off what was wanted: a
	     weapon whose model failed to build leaves the hands empty, and posing an
	     empty arm as though it were holding a rifle is worse than not posing it. ]]
	local heldAfter = entry[MOUNT.Hands]
	setHoldPose(player, heldAfter ~= nil)

	--[[ A draw, but only for a SWAP — something was in the hands and now something
	     else is. Not for the first mount of a life: that is a survivor spawning
	     already holding their loadout, and animating it is a draw every player
	     watches at the start of every round for no information.

	     The pose is set first so the draw layers over the right idle rather than
	     over the one being replaced. Nor for a gun that has another part on it than a
	     moment ago: it never left the hands. ]]
	if heldBefore and heldAfter and itemOf(heldBefore.key) ~= itemOf(heldAfter.key) then
		playEquip(player)
	end
end

function CarryVisualService:init() end

function CarryVisualService:start()
	local inventory = Registry.find("InventoryService")
	if inventory and inventory.changed then
		--[[ Every slot, not just Health: the hands mount follows whichever slot is
		     selected, and a swap fires `changed` for the slot that gained focus.
		     refresh does the filtering, by key. ]]
		serviceTrove:add(inventory.changed:connect(function(player: Player)
			self:refresh(player)
		end))
	else
		warn("[CarryVisualService] no InventoryService; nothing will appear on anybody")
	end

	--[[
		The shot animation, off the server's own fire signal rather than off the
		WeaponFired remote beside it.

		The remote is addressed to everyone EXCEPT the shooter, which is right for
		a muzzle flash and wrong for this: the animation has to run on the shooter's
		character, and it is the server that owns that character. Listening to a
		remote the server sends would also mean this fired for the one client that
		does not need it and not for the eleven that do.
	]]
	local ballistics = Registry.find("BallisticsService")
	if ballistics and ballistics.fired then
		serviceTrove:add(ballistics.fired:connect(function(shooter: Player)
			playShot(shooter)
		end))
	else
		warn("[CarryVisualService] no BallisticsService.fired; nobody will animate a shot")
	end

	-- What listens to each player, cut as they go: a server that runs all day would keep everybody who was ever on it.
	local wires: { [Player]: any } = {}

	--[[
		A respawn replaces the character, and the new one arrives bare even though
		the slots never changed. CharacterAdded rather than a SurvivorService
		signal on purpose: the thing that invalidates a prop is the character model
		being swapped, which is exactly what this event means and nothing else does.

		The table entry is cleared first because the props it names belong to a rig
		that is on its way to being destroyed — leaving it would make refresh
		believe the right things are already on the right survivor.
	]]
	local function watch(player: Player)
		local mine = serviceTrove:add(Trove.new())
		wires[player] = mine
		mine:connect(player.CharacterAdded, function()
			worn[player] = nil
			--[[ The loadout is restored a moment after the character exists, so
			     reading it on this frame gets the slots as they were mid-respawn.
			     One deferred pass, not a poll. ]]
			task.defer(function()
				if player.Parent then
					self:refresh(player)
				end
			end)
		end)

		--[[ The selected slot is an attribute rather than a signal — it moves far
		     too often for a remote — so the hands mount follows it directly. This
		     is the event that fires when somebody presses 1 or 2. ]]
		--[[ The reload clip follows the attribute InventoryService already
		     publishes. No new signal for it: the attribute is set for exactly the
		     span the reload occupies, including an interrupted one, which is
		     precisely the window the animation should cover. ]]
		mine:connect(player:GetAttributeChangedSignal(LA.IsReloading), function()
			setReloading(player, Attributes.get(player, LA.IsReloading, false) == true)
		end)

		mine:connect(player:GetAttributeChangedSignal(LA.ActiveSlot), function()
			self:refresh(player)
		end)
		--[[ What is on a gun can change while it is in the hands, at the bench of a round, and the
		     name on it when the filter has answered. A new gun writes its line, its name and its id
		     one after the other, so this waits until all of them are there: it would build the
		     gun three times. ]]
		local waiting = false
		for _, name in { LA.PrimaryBuild, LA.SecondaryBuild, LA.PrimaryTag, LA.SecondaryTag } do
			mine:connect(player:GetAttributeChangedSignal(name), function()
				if waiting then
					return
				end
				waiting = true
				task.defer(function()
					waiting = false
					if player.Parent then
						self:refresh(player)
					end
				end)
			end)
		end
		for _, ammo in { LA.PrimaryAmmo, LA.SecondaryAmmo } do
			mine:connect(player:GetAttributeChangedSignal(ammo), function()
				showLoad(player)
			end)
		end
		mine:connect(player:GetAttributeChangedSignal(Attributes.Player.IsWalrus), function()
			self:refresh(player)
		end)
		mine:connect(player:GetAttributeChangedSignal(Attributes.Player.WornLight), function()
			tint(player)
		end)
		--[[ And their state, because a ledge empties the hands (see wantedKeys).
		     Every other change of state asks for what is already worn, which
		     costs two string compares. ]]
		mine:connect(player:GetAttributeChangedSignal(Attributes.Player.State), function()
			self:refresh(player)
		end)
	end

	for _, player in Players:GetPlayers() do
		watch(player)
	end
	serviceTrove:connect(Players.PlayerAdded, watch)
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		serviceTrove:remove(wires[player])
		wires[player] = nil
		worn[player] = nil
		holding[player] = nil
		weaponTracks[player] = nil
		pumpTokens[player] = nil
	end)

	local survivors = Registry.find("SurvivorService")
	if survivors and survivors.died then
		serviceTrove:add(survivors.died:connect(function(player: Player)
			removeAll(player)
		end))
	end
end

function CarryVisualService:destroy()
	for player in worn do
		removeAll(player)
	end
	serviceTrove:destroy()
end

Registry.register("CarryVisualService", CarryVisualService)

return CarryVisualService
