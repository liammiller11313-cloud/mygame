--!nonstrict
--[[
	CutsceneController — the escape. The camera climbs the radio mast to its
	blazing red lights; far out, a helicopter sees the signal and banks toward
	it, its searchlight sweeping the ground, comes in low over the rooftops,
	finds the team with that light, sets down with its door toward them, takes
	the whole team aboard and flies off into the dark, the last shot riding out
	beside its open door with whoever sits in it.

	── ONE COPY PER CLIENT ──────────────────────────────────────────────────────
	Every client builds its own helicopter, parented under its own camera, and
	flies it from the same clock. Nothing about it replicates: thirty seconds
	of a hundred-part model moving every frame would be a stream
	of physics updates for an object nobody can touch, and a client's own copy
	is smooth at its own frame rate where a replicated one would step at the
	server's. The flight is CutsceneTimeline, pure arithmetic on a landing-zone
	frame and a time, so every client agrees on where it is without being told.

	The model is the player's own if they made one — ReplicatedStorage > Assets
	> Objectives > Helicopter, stripped of every script on the way in — and the
	built-in HelicopterModel otherwise, or when theirs has no parts in it.
	The built-in one flies as meshes where the place has them and they are here
	in time (CutsceneHelicopter), and as it is built, out of parts, otherwise.

	── TAKING THE SCREEN, AND GIVING IT BACK ───────────────────────────────────
	A cutscene borrows nearly everything the player sees: the HUD (through
	OverlayController's cinematic switch), the viewmodel, the spectate camera,
	the torch on the camera, the outlines drawn through walls, Roblox's player
	list and emote menu, every other screen this game draws (lifted out of
	PlayerGui, so their owners stay in charge of them), input and the camera
	itself; a preview also holds the solo pause. Each is handed back by
	restore(), and restore runs from FIVE independent places, because a
	scripted camera that never lets go is a broken game:
	  1. the clock: Duration after the start for a preview, which ends on its
	     own fade to black; Duration + ClientPad for the real finale, whose
	     round the server ends at about Duration, whatever else happened;
	  2. the round leaving InProgress (it ended, or the server went to the lobby);
	  3. stop(), for the code that started it;
	  4. any error in the frame function, which is caught, reported once and
	     ends the cutscene rather than repeating sixty times a second;
	  5. this controller's own destroy().
	However it ends, whatever black was on screen lifts over half a second
	rather than vanishing in one frame.
	The player list and the emote menu are Roblox's CoreGui, drawn over the
	letterbox, where lifting this game's screens never reaches. They go down
	through OverlayController's cinematic switch too, MainMenuController is
	the only writer of either, and they come back only once that half-second
	fade up has lifted (isFadingUp, and the fade says when it has gone), the
	emote menu only if it was on before.

	── BOARDING ────────────────────────────────────────────────────────────────
	Each person boarding gets a stand-in: a copy of their character with its
	scripts and effects stripped and its root anchored, borrowing the run
	and walk clips from their own Animate script (the sit is always the
	rig's default, which the seats are fitted to), and holding the gun in
	its hands up as the real character does (SurvivorHold). No more than
	PassengerCap board, and the cap leaves others out, never you (they fade
	out where they stand). Who takes which place goes by where each stands,
	so the runs cross as little as they can (CutsceneTimeline.boardOrder):
	inside first, then the door's two seats, so on your own screen the last
	one in, you, sits in the open door.
	Each run is one way along the real ground, planned again every frame
	until it starts (from RunLongest before its time on, whenever it could
	start that early or its body moves; worked out again only where what it
	goes by has moved), and once more from where the body stands as it
	starts (planRun, startRun, CutsceneTimeline.routeRun):
	round the airframe's footprint by its nose or tail, FootClear out, the
	radio mast's foot, MastRunClear out from the parts of it a running body
	would meet (planBoarding's mastFootprint, a wide tower's legs and all),
	and the map's own props on the way (a car, a crate stack, a low wall:
	each leg swept at a knee and a chest, anything it could not step onto
	kept ObstacleClear round); square to the door for its last ApproachRun,
	or as little as ApproachMin where a teammate or a prop is by it; bent
	round everybody still standing where they were, the Boarding camera's
	lens and the runs already under way, all weighed together, the one
	that passes nearest anybody weighed worst; and timed never to be
	quicker than RunSprint, a long way round starting up to RunLongest
	early, so it still arrives on time, even for one who walks off.
	It puts the gun away half a second before its run ends (StowAhead), or
	sooner where, held up, it would meet anybody, the airframe or a prop
	the runs go round within StowLook (CutsceneTimeline.gunMeets, weighed
	every StowStep of the run):
	the hold clip blends out and the gun fades out, its torch dimming with
	it, and is gone before it could meet the door (a real body's own gun is
	never touched). At the door it hops up in through it, across onto its
	way in inside as it rises, its arms down (no clip: the jump clip would
	throw them into the door's edges); where the door is high, from hanging
	by the hands off its floor, the arms swinging up at the sides through
	the jump there (a door seat's sitter, facing out, swings them up in
	front of it, where they cannot reach the other door seat), leaning
	ReachTilt toward the hull at the hang and coming back down the way they
	went up as the hop on rises (the copy's shoulders, R15 or R6, set by
	CutsceneTimeline.reachAt and turned by StandInJoints, on whichever kind
	of joint the avatar has); and there, where each hangs over the ground
	the next would stand on, one at the door at a time, each climb waiting
	until the one before is out of the door's way (boardingPlan), for a
	team of up to five at every height. It walks on to its seat ("Seat 1",
	"Seat 2" and on, from the model), turns round (the walk clip, slowed)
	and sits back onto it; or to its standing place in the aisle
	(STANDING), facing the way it walked there.
	A door seat's sitter turns round outside, a step further out, and hops
	back up onto it; in the built-in helicopter its outer arm, which would
	reach through the hull beside the door, folds in as it sits (an R15 arm
	turned in at the shoulder, its hand onto its thigh, as the previz
	weighs it from then; an R6 arm, which its sit holds out level, lowered
	to hang at its side), hidden while the hop carries it in past the
	door's post, and in the last shot beside the door (not under Reduce
	Motion) its legs swing over the side and its head tips down toward the
	ground, which the previz neither draws nor checks. Each step
	is timed and placed for the checks
	scripts/cutscene_previz.py makes of it: in full 3D, no gun held up into
	anybody or the airframe on the run (but one put away as the run starts,
	already in somebody or meeting somebody before it could fade, which is
	not weighed while it fades), no body into the airframe (a reaching
	hand onto the floor's edge only, as a grip), nor into anybody else
	inside the hull or anywhere near the door (but for a team of six or more
	at a door high enough to hang from, which has no time to come one at a
	time there, and whose queue overlaps: that is left to the two studs
	below); elsewhere outside it, nobody within two studs of anybody else;
	and everybody sat SitMargin before the dust-off at every door height up
	to DoorRiseMax.
	A body the camera comes within LENS_FADE_FAR of fades out (lensFade),
	waiting, as a stand-in, with no stand-in or as yourself, so the lens
	never looks out from inside anybody.
	The real character is never moved: it is hidden while its stand-in is
	out (its gun's torch with it; the stand-in carries the beam until it
	puts the gun away) and handed back as it was. One that cannot be copied
	gets a body built from its avatar instead, and failing that boards out
	of sight; your own boards as itself as a last resort.

	── THE RADIO MAST ──────────────────────────────────────────────────────────
	The opening climbs the mast whose red lights the helicopter comes for: the
	red lights Campaign tagged when it powered the mast (and the structure
	they stand on), else the map's own Finale Beacon and its Red Beacon
	Lights, else (a preview on a map with none yet) a stand-in mast near the
	landing zone, where the flight passes it clear and no later shot's camera
	stands within MastFromCamera of it (buildStandInMast). In a real Campaign
	round the lights are already blazing and pulsing; a preview lights and
	pulses their lenses itself and puts every property back after. Round the
	landing zone the camera sees through the mast's guy wires and cables,
	never its hut or legs; on the climb and the Sighting, beside the mast
	itself, it is never set down on any part of it.
	Nor is the helicopter filmed through the mast. The Inbound, Touchdown and
	DustOff cameras step round the landing zone from a mast in their way, or
	at their spot, and the Spotted camera steps round the team, who can be
	gathered at its foot (CutsceneTimeline); and just before that shot it is
	settled against what is really round them, a lattice wider than its axis,
	a hut, a wall, so that the survivors are in it (CutsceneSpotted). A
	landing zone straight past it is scored down (pickLanding), so one is
	taken only where every place off that line is clearly worse, as under
	something where it is open; and even one straight through the mast leaves
	Spotted a step clear of it, 12 studs behind the team and 40 degrees round.
	Beside a Finale Beacon the way in is one whose Sighting reads from up by
	its top light whenever one does: near enough to make out in the finale's fog,
	the lens never whipping round onto it, the light and then the helicopter
	in the frame through the swing, and the cut into Inbound on the same
	side of the line, and under Reduce Motion the dips into and out of the
	Sighting too (previewFrame); and the climb previewFrame weighs that
	with is the one resolveBeacon flies, turned round anything in the way of
	it (climbStandOff). A team left far from the mast needs all of that
	most, and that is the real finale's usual case: it plays wherever the
	team stands after the last horde. Out to 200 studs from masts up to 200
	tall, a way in reads: for the farthest, between two compass bearings or
	with the approach raised under the light, never higher than
	ApproachRaiseMax over the landing zone (a mast on a hill over the team
	would otherwise dive it in), and over a top higher still, about 320
	studs over the landing zone at most, the cruise before it coming down
	to it through the Sighting's turn from ApproachBelowTop under the light,
	no more than CruiseDropMax; where none does, the preview flies the most
	open and says so. Whatever builds the real finale's frame flies what it
	weighs only if it hands play() those two heights inside spec.frame
	(frame.approachHeight, frame.cruiseHeight), as previewFrame sets them.

	── THE PREVIEW ─────────────────────────────────────────────────────────────
	CampaignConfig.Debug.PreviewReplayKey plays it on demand, in any round, so
	the look can be judged in Studio without a whole Campaign round in front
	of it; only in Studio, so a published game never plays it. With
	Debug.PreviewCutscene on (off as committed) it also starts by itself
	shortly after a round begins. It holds the round still while it plays,
	through the solo pause the pause menu uses: the server grants that only
	to a player alone in the server, and then the horde, the Director and the
	round clock stand still. So it only starts by itself for a player who is
	alone; in company the round carries on around you while it plays. Never
	for the infected side of Versus, and never by itself in a Campaign round,
	which flies the real one at its end (previewWhenReady).

	On a map with a Finale Beacon you are first moved about ten studs from the
	mast's foot, where the team stands at the real finale. That move is your
	own character's, so everybody sees it, as they would see you walk there;
	on a map without one it plays where you are. The landing zone is picked
	near you from what the map actually has there (flat, open, sky overhead, on
	your far side from the mast and clear of it, and flown into and out of
	clear of it too), the whole team boards — you and everybody on
	your side, wherever they are — and at the end it fades back up on the round,
	which carries on from there. The helicopter, the stand-ins and the camera
	are this screen only.

	── WHAT THE REAL FINALE CALLS ──────────────────────────────────────────────
	play(spec) with the server's start time, the landing-zone frame and the
	people boarding; isRunning(); stop(). See play's comment.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationCache = require(Shared.Util.AnimationCache)
local AnimationConfig = require(Shared.Config.AnimationConfig)
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HelicopterModel = require(Shared.Models.HelicopterModel)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local CutsceneTimeline = require(script.Parent.CutsceneTimeline)
local Covering = require(script.Parent.Parent.UI.Covering)
local UiMotion = require(script.Parent.Parent.UI.UiMotion)

local CUT = CampaignConfig.Cutscene
local DEBUG = CampaignConfig.Debug
local MODELS = CampaignConfig.Models
local COLOR = UITheme.Color
local FONT = UITheme.Font
local GA = Attributes.Game
local PA = Attributes.Player
local ROUND = Enums.RoundState
local FINALE = CampaignConfig.Finale

local SHOT = {}
for _, shot in CUT.Shots do
	SHOT[shot.name] = shot
end

local player = Players.LocalPlayer
local UP = Vector3.yAxis

local RENDER_NAME = "FL_Cutscene"
-- After Roblox's camera (Camera) and CameraController's offsets (Camera + 1).
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 2

--[[ The stand-in rotor: the generator's loop pitched down to a thump, until
     AudioConfig.Campaign.RotorLoop exists and is used instead. ]]
local STAND_IN_ROTOR_PITCH = 0.48
local STAND_IN_ROTOR_VOLUME = 0.9

local PILOT_TYPE_RATE = 42 -- characters a second
local BEAM_COLOR = Color3.fromRGB(235, 242, 255)
local DUST_COLOR = Color3.fromRGB(150, 138, 120)

--[[ The shallow focus. DepthOfFieldEffect.FocusDistance is believed to stop
     at 200 studs (not confirmed), and past that a helicopter several hundred
     studs out would sit in the far blur however the focus was aimed. So the
     focus is held to DOF_FOCUS_LIMIT, and the far blur eases away to nothing
     as the subject goes from DOF_FADE_FROM out to it, which costs nothing if
     there is no such limit. Within a shot it follows over DOF_EASE seconds;
     a cut sets it outright. ]]
local DOF_FAR = 0.3
local DOF_FOCUS_LIMIT = 200
local DOF_FADE_FROM = 150
local DOF_EASE = 0.35

--[[ How long the screen takes to come back up from full black once the
     cutscene lets go: the end of a preview, which finishes on black. ]]
local FADE_UP_SECONDS = 0.5

local CutsceneController = {}

local trove = Trove.new()
local run = nil -- the live cutscene, or nil
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[CutsceneController] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function handheld(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function flat(v: Vector3): Vector3
	local h = Vector3.new(v.X, 0, v.Z)
	if h.Magnitude < 1e-4 then
		return -Vector3.zAxis
	end
	return h.Unit
end

local function foldName(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

--[[ A child (or, failing that, a descendant) whose name matches, forgivingly:
     a model made by hand calls things "main rotor", "MainRotor" or "Main_Rotor".

     With `loose`, one trailing "s" is forgiven as well, by the rule the
     server finds a map author's models by (MapConfig.folderMatches, which is
     ModelKit.matches, folding as ModelKit.fold folds: case, spaces,
     punctuation and one trailing "s", digits kept), so "Helicopters" and an
     "Objective" folder are found. But only once nothing under `root` matches
     without it, children and then descendants, so whatever matched before
     still wins: the Objectives folder Campaign/Cutscene makes to copy a
     ServerStorage helicopter into is never passed over for an "Objective"
     beside it, and a "Helicopter" model kept inside a "Helicopters" folder is
     still found ahead of the folder. Only for the models a map's author names
     and puts in place (suppliedHelicopter's folder and model). Never the
     helicopter's own parts (resolveParts): a part called "Doors" (a sliding
     panel) or "Anti-Collision Lights" (a bar of them) can be a different thing
     from the "Door" plate or the blinking lamp, and would be taken for it
     whenever the real one is missing. ]]
local function findNamed(root: Instance, name: string, loose: boolean?): Instance?
	local wanted = foldName(name)
	for _, child in root:GetChildren() do
		if foldName(child.Name) == wanted then
			return child
		end
	end
	local descendants = root:GetDescendants()
	for _, descendant in descendants do
		if foldName(descendant.Name) == wanted then
			return descendant
		end
	end
	if not loose then
		return nil
	end
	for _, child in root:GetChildren() do
		if MapConfig.folderMatches(child.Name, name) then
			return child
		end
	end
	for _, descendant in descendants do
		if MapConfig.folderMatches(descendant.Name, name) then
			return descendant
		end
	end
	return nil
end

local function callController(name: string, method: string, ...)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, err = pcall(controller[method], controller, ...)
		if not ok then
			warnOnce(name .. method, name .. ":" .. method .. " failed: " .. tostring(err))
		end
	end
end

-- ── the helicopter ──────────────────────────────────────────────────────────

--[[ The player's own helicopter: ReplicatedStorage > Assets > Objectives >
     Helicopter, the folder and the model each found by findNamed's forgiving
     names and, failing those, with one trailing "s" forgiven as well, as
     ModelKit forgives it in a supplied model's name: a "Helicopters", an
     "Objective" folder.

     A Model with no part anywhere inside it is not a helicopter: flown, it
     would be nothing at all, and the escape would play round an empty sky,
     no rotor, no searchlight, no door to climb in at. So it is refused, said
     once in the Output with the model's full name, and the built-in flies
     instead, as Campaign/Cutscene's prepare refuses to copy an empty one
     across from ServerStorage. Nothing looks past it for another: the server
     sees it as ReplicatedStorage's helicopter too, and copies nothing over
     it, so the builder's fix is the one the line asks for.

     Nor is anything of the name that is not a Model (a Folder of its parts,
     a single MeshPart): it has no pivot to fly by and no rotors to find, so
     the built-in flies, as Campaign/Cutscene's helicopterIn takes only a
     Model, and the line says what to do. ]]
local function suppliedHelicopter(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and findNamed(assets, MODELS.Category, true)
	local found = folder and findNamed(folder, MODELS.Helicopter, true)
	if not found then
		return nil
	end
	if not found:IsA("Model") then
		warnOnce(
			"notModelHelicopter",
			found:GetFullName()
				.. " is a "
				.. found.ClassName
				.. ", not a Model, so the escape flies the built-in helicopter instead: select your "
				.. "helicopter's parts, group them with Cmd+G and name that Model "
				.. MODELS.Helicopter
		)
		return nil
	end
	if not found:FindFirstChildWhichIsA("BasePart", true) then
		warnOnce(
			"emptyHelicopter",
			found:GetFullName()
				.. " has no parts in it, so the escape flies the built-in helicopter instead: put your "
				.. "helicopter's parts inside that model, or delete it"
		)
		return nil
	end
	return found
end

--[[ A copy to fly: the player's model if there is one with parts in it
     (suppliedHelicopter), else the built-in.
     Scripts are destroyed (a free model's Script, or a RunContext = Client
     one, would otherwise run on this machine), everything is anchored and
     made ghostly, and a model far off the built-in's size is scaled to it.

     A supplied model with no PrimaryPart is left without one. It is flown by
     its pivot, and giving it a PrimaryPart would move that pivot to the
     part's own centre and axes, throwing away wherever its author put it
     (at the skids, nose along -Z): it would land half sunk and fly sideways.

     Also whether it is the built-in, which the door sitters' folded arms
     and the last shot's life are fitted to (driveStandInNow), or a copy of
     it that still carries FL_BuiltInFit, which studio-scripts/
     BuildHelicopter.lua sets: a promise that its door and seats are the
     built-in's, for whoever moves either to remove. A phone builds the
     built-in lean, without the rows HelicopterModel marks as close-up
     detail; a copy, like any model of the player's, flies every part.

     And the meshes play() is to dress the built-in in, when the place has
     them and every one of them is here by now (CutsceneHelicopter); few
     parts are left of it then, so a phone builds all of it too. With
     `plain`, or a fault in asking, none: it flies as it is built. ]]
local function buildHelicopter(plain: boolean?): (Model, boolean, { [string]: any }?)
	local supplied = suppliedHelicopter()
	local model: Model
	local pieces = nil
	if supplied then
		model = supplied:Clone()
		print("[Cutscene] your own Helicopter in Assets > Objectives flies")
		if supplied:GetAttribute("FL_BuiltInFit") == true then
			--[[ A copy may be from before the rotors' pivots were where Roblox
			     looks for them (HelicopterModel.build), and lie on their
			     sides: the blades would turn head over heels. Stood up as
			     the rotor's blur disc lies. ]]
			for rotor, disc in { ["Main Rotor"] = "Rotor Blur", ["Tail Rotor"] = "Tail Rotor Blur" } do
				local instance = model:FindFirstChild(rotor)
				local hub = instance and instance:IsA("Model") and instance.PrimaryPart
				local flatDisc = instance and instance:FindFirstChild(disc)
				if hub and flatDisc and flatDisc:IsA("BasePart") then
					hub.PivotOffset = hub.CFrame:ToObjectSpace(flatDisc.CFrame.Rotation + hub.Position)
				end
			end
		end
		-- It may be a copy from before the red crosses went off the game's own.
		require(script.Parent.CutsceneHelicopter).uncross(model)
	else
		if not plain then
			local asked, found = pcall(function()
				local meshes = require(script.Parent.CutsceneHelicopter)
				local came = meshes.pieces()
				meshes.say(came)
				return came
			end)
			if asked then
				pieces = found
			else
				warnOnce("pieces", "the helicopter's meshes could not be asked for: " .. tostring(found))
			end
		end
		model = HelicopterModel.build(pieces == nil and handheld())
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		end
	end
	if supplied then
		local size = model:GetExtentsSize()
		local longest = math.max(size.X, size.Y, size.Z)
		if longest > 0 and (longest < 20 or longest > 90) then
			pcall(function()
				model:ScaleTo(46 / longest)
			end)
		end
	end
	model.Name = "FL_CutsceneHelicopter"
	return model, supplied == nil or supplied:GetAttribute("FL_BuiltInFit") == true, pieces
end

--[[ The named parts the cutscene drives, each optional: a model missing one
     simply goes without what it does. Offsets are taken relative to the
     model's pivot at rest, so every frame can place them absolutely. ]]
local function resolveParts(model: Model)
	local pivot = model:GetPivot()
	local parts = {}
	local function offset(instance: Instance?): CFrame?
		if not instance then
			return nil
		end
		if instance:IsA("Model") then
			return pivot:ToObjectSpace(instance:GetPivot())
		elseif instance:IsA("BasePart") then
			return pivot:ToObjectSpace(instance.CFrame)
		end
		return nil
	end
	parts.mainRotor = findNamed(model, "Main Rotor")
	parts.mainRest = offset(parts.mainRotor)
	parts.tailRotor = findNamed(model, "Tail Rotor")
	parts.tailRest = offset(parts.tailRotor)
	local lens = findNamed(model, "Searchlight")
	parts.lens = if lens and lens:IsA("BasePart") then lens else nil
	local housing = findNamed(model, "Searchlight Housing")
	parts.housing = if housing and housing:IsA("BasePart") then housing else nil
	if parts.lens then
		parts.lensRest = offset(parts.lens)
		parts.lensMaterial = parts.lens.Material
		if parts.housing then
			parts.housingRest = offset(parts.housing)
			parts.lensOnHousing = parts.housing.CFrame:ToObjectSpace(parts.lens.CFrame)
		end
		parts.spot = parts.lens:FindFirstChildWhichIsA("SpotLight")
	end
	local door = findNamed(model, "Door")
	parts.doorRest = if door and door:IsA("BasePart") then pivot:PointToObjectSpace(door.Position) else nil
	local cabin = findNamed(model, "Cabin")
	if cabin and cabin:IsA("BasePart") then
		parts.cabinRest = pivot:ToObjectSpace(cabin.CFrame)
		parts.cabinSize = cabin.Size
	end
	--[[ Where the people boarding sit: "Seat 1", "Seat 2" and on, each a part
	     whose top is the seat and whose front is the way the sitter faces; 1
	     and 2 are in the open door. A model with none marked gets two on the
	     floor of its Cabin's door side (-X), and one with no Cabin, none. ]]
	parts.seats = {}
	for number = 1, CUT.PassengerCap do
		local seat = findNamed(model, "Seat " .. number)
		if not (seat and seat:IsA("BasePart")) then
			break
		end
		parts.seats[number] = pivot:ToObjectSpace(seat.CFrame * CFrame.new(0, seat.Size.Y / 2, 0))
	end
	local doorSeats = #parts.seats >= 2
	if #parts.seats == 0 and parts.cabinRest then
		local size = parts.cabinSize
		local floor = parts.cabinRest * CFrame.new(0, -size.Y / 2, 0)
		local doorZ = 0
		if parts.doorRest then
			local limit = math.max(size.Z / 2 - 1.2, 0)
			doorZ = math.clamp(floor:PointToObjectSpace(parts.doorRest).Z, -limit, limit)
		end
		for _, offset in { -1.15, 1.15 } do
			table.insert(
				parts.seats,
				floor * CFrame.new(-size.X / 2 + 0.55, 0, doorZ + offset) * CFrame.Angles(0, math.rad(90), 0)
			)
		end
	end
	local blur = findNamed(model, "Rotor Blur")
	parts.blur = if blur and blur:IsA("BasePart") then blur else nil
	-- The tail rotor's own blur disc, where it has one: inside it, so it turns with it.
	local tailBlur = if parts.tailRotor then findNamed(parts.tailRotor, "Tail Rotor Blur") else nil
	parts.tailBlur = if tailBlur and tailBlur:IsA("BasePart") then tailBlur else nil
	--[[ Every part called Anti-Collision Light blinks (driveHelicopter), the
	     one the name finds first (parts.anti) and any others after it (a
	     second lamp under the belly). ]]
	local anti = findNamed(model, "Anti-Collision Light")
	parts.antis = {}
	if anti and anti:IsA("BasePart") then
		parts.anti = anti
		parts.antiLight = anti:FindFirstChildWhichIsA("Light")
		table.insert(parts.antis, { part = anti, light = parts.antiLight })
	end
	for _, descendant in model:GetDescendants() do
		if
			descendant ~= anti
			and descendant:IsA("BasePart")
			and foldName(descendant.Name) == "anticollisionlight"
		then
			table.insert(
				parts.antis,
				{ part = descendant, light = descendant:FindFirstChildWhichIsA("Light") }
			)
		end
	end
	--[[ The cabin's lamp, where there is one: its part and its light, with
	     the colours and brightness they were built with, which turn red over
	     the lift (driveHelicopter). ]]
	local cabinLamp = findNamed(model, "Cabin Light")
	if cabinLamp and cabinLamp:IsA("BasePart") then
		parts.cabinLamp = cabinLamp
		parts.cabinLampColor = cabinLamp.Color
		local glow = cabinLamp:FindFirstChildWhichIsA("Light")
		if glow then
			parts.cabinGlow = glow
			parts.cabinGlowColor = glow.Color
			parts.cabinGlowBrightness = glow.Brightness
		end
	end
	--[[ What the rotor sound plays from, and nothing else: the PrimaryPart,
	     else a part called Base, else the largest part. Only read here, so the
	     model's pivot is never touched by choosing it. ]]
	parts.base = model.PrimaryPart
	if not parts.base then
		local base = findNamed(model, "Base")
		if base and base:IsA("BasePart") then
			parts.base = base
		else
			local volume = -1
			for _, descendant in model:GetDescendants() do
				if descendant:IsA("BasePart") then
					local v = descendant.Size.X * descendant.Size.Y * descendant.Size.Z
					if v > volume then
						parts.base, volume = descendant, v
					end
				end
			end
		end
	end
	-- What the camera follows: the middle of the airframe, not its pivot on
	-- the ground under the skids.
	local box = model:GetBoundingBox()
	parts.centre = pivot:PointToObjectSpace(box.Position)
	--[[ The Away shot rides beside the door seats (CutsceneTimeline.rideView):
	     only for a model with a Door marker and its own Seat 1 and 2 by it
	     (seats made on a bare Cabin's floor are no door seats), and only where
	     that leaves the camera a stud clear of every part it can see (each
	     part's box) and a stud and a half clear of the disc each rotor sweeps
	     (out as far as a corner of its parts reaches round its own axis, as
	     deep as they go either side of it), under the main rotor's, so no
	     hull fills the lens and no blade crosses it; and then only where the
	     cut into it keeps the line, which play() weighs once the frame is
	     known (CutsceneTimeline.rideKeepsLine), measuring the ride's side
	     from rideMiddle, a point on the airframe's centreline for the riding
	     camera to see: the Cabin's middle, else the model's (the built-in's
	     sits beside that lens, out of its frame, and a model without a Cabin
	     whose middle does so never rides). Otherwise the dust-off's distant
	     shot holds to the end. ]]
	parts.rideMiddle = if parts.cabinRest then parts.cabinRest.Position else parts.centre
	if parts.doorRest and doorSeats then
		local eye, look = CutsceneTimeline.rideView(parts.doorRest, parts.seats[1], parts.seats[2])
		local clear = eye ~= nil
		for _, descendant in model:GetDescendants() do
			if clear and descendant:IsA("BasePart") and descendant.Transparency < 0.99 then
				local inside = pivot:ToObjectSpace(descendant.CFrame):PointToObjectSpace(eye)
				local half = descendant.Size / 2 + Vector3.one
				clear = math.abs(inside.X) > half.X
					or math.abs(inside.Y) > half.Y
					or math.abs(inside.Z) > half.Z
			end
		end
		for _, rotor in { { parts.mainRotor, parts.mainRest }, { parts.tailRotor, parts.tailRest } } do
			local instance, rest = rotor[1], rotor[2]
			if clear and instance and rest then
				local reach, low, high = 0, math.huge, -math.huge
				local pieces = if instance:IsA("BasePart") then { instance } else instance:GetDescendants()
				for _, piece in pieces do
					if piece:IsA("BasePart") then
						local onRotor = rest:Inverse() * pivot:ToObjectSpace(piece.CFrame)
						for corner = 0, 7 do
							local at = onRotor:PointToWorldSpace(
								piece.Size
									* Vector3.new(
										if corner % 2 == 0 then -0.5 else 0.5,
										if corner % 4 < 2 then -0.5 else 0.5,
										if corner < 4 then -0.5 else 0.5
									)
							)
							reach = math.max(reach, Vector3.new(at.X, 0, at.Z).Magnitude)
							low, high = math.min(low, at.Y), math.max(high, at.Y)
						end
					end
				end
				local inRotor = rest:PointToObjectSpace(eye)
				if instance == parts.mainRotor then
					-- Under the main rotor's disc, however far round: over a low one
					-- the shot would look down through its blades at the sitters.
					clear = inRotor.Y < low - 1.5
				else
					clear = Vector3.new(inRotor.X, 0, inRotor.Z).Magnitude > reach + 1.5
						or inRotor.Y < low - 1.5
						or inRotor.Y > high + 1.5
				end
			end
		end
		if clear then
			parts.rideEye, parts.rideLook = eye, look
		end
	end
	return parts
end

local function rotorSoundDefinition(): (any, number, number)
	local campaign = AudioConfig.Campaign
	local definition = campaign and campaign.RotorLoop
	if definition and AudioConfig.isConfigured(definition) then
		return definition, 1, 1
	end
	return AudioConfig.Generator.Run, STAND_IN_ROTOR_PITCH, STAND_IN_ROTOR_VOLUME
end

-- ── the landing zone, for the preview ───────────────────────────────────────

--[[ The cutscene's rays see the map and nothing that moves through it: every
     character, the camera and the props kept under it, the horde (a zombie is
     never a wall or a floor; the real finale clears it, and a preview plays
     among it), and whatever else is passed in. ]]
local function rayParams(extra: { Instance }?): RaycastParams
	local ignore = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local camera = Workspace.CurrentCamera
	if camera then
		table.insert(ignore, camera)
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	for _, instance in extra or {} do
		table.insert(ignore, instance)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	return params
end

local function groundAt(position: Vector3, params: RaycastParams): Vector3?
	local hit = Workspace:Raycast(position + UP * 60, -UP * 160, params)
	return hit and hit.Position or nil
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

--[[ How open the sky is along `direction` from `lz`, 0 (walled in) to 1
     (clear): three rays rising outward from over the landing zone. The far
     one reaches a second's cruise (CruiseSpeed) past where the approach
     starts (ApproachDistance): beyond the furthest out along the bearing that
     the Sighting's turn carries the helicopter (about 160 studs), at nine
     tenths of the height it flies there, so a building tall enough to stand
     in its way out there closes the bearing. The other two look lower and
     nearer in, under the turn and the descent. ]]
local function openness(lz: Vector3, direction: Vector3, params: RaycastParams): number
	local clear = 0
	local samples = {
		{ 30, CUT.ApproachDistance + CUT.CruiseSpeed, CUT.ApproachHeight * 0.9 },
		{ 20, 160, 60 },
		{ 12, 90, 30 },
	}
	for _, sample in samples do
		local from = lz + UP * sample[1]
		local to = lz + direction * sample[2] + UP * sample[3]
		if not Workspace:Raycast(from, to - from, params) then
			clear += 1
		end
	end
	return clear / #samples
end

--[[ ── The flight past the mast ──
     The flight is pure arithmetic on the frame (CutsceneTimeline), so whatever
     chooses where the stand-in mast stands, or which ways in and out to fly
     past a Finale Beacon, flies it first. flightPath is where the helicopter's
     pivot is and where its rotor hub is (`hub`, in the helicopter's own frame),
     every MAST_STEP seconds from `from` to `to`; mastClearance is how near,
     flat across, that hub passes the axis of a mast standing at `axis` while
     the helicopter is lower than the mast's top light (a stud of margin for
     the light), and math.huge when it never is. ]]
local MAST_STEP = 0.05
local ROTOR_HUB = Vector3.new(0, 13.6, 0.4) -- HelicopterModel's main rotor, over the pivot

local function flightPath(frame, hub: Vector3, from: number, to: number): { { y: number, hub: Vector3 } }
	local path = {}
	for k = 0, math.floor((to - from) / MAST_STEP + 0.5) do
		local cf = CutsceneTimeline.helicopter(from + k * MAST_STEP, frame)
		table.insert(path, { y = cf.Position.Y, hub = cf:PointToWorldSpace(hub) })
	end
	return path
end

local function mastClearance(path: { { y: number, hub: Vector3 } }, axis: Vector3, top: number): number
	local nearest = math.huge
	for _, sample in path do
		if sample.y < top + 1 then
			nearest = math.min(nearest, flatDistance(sample.hub, axis))
		end
	end
	return nearest
end

--[[ How far off the line from the team to the landing zone, in studs, the
     radio mast's foot keeps: nearer, Spotted (from just behind the team)
     watches the helicopter hover through the mast (pickLanding, previewFrame). ]]
local LANDING_WIDE = 12

--[[ A place near `origin` a helicopter could set down: flat, with room for the
     rotor and sky overhead, preferring in front of the player, and never
     within LandingFromMast of the radio mast's `foot` when that is known, or
     the rotor would turn through the mast from the hover to the dust-off.
     A place past the mast, whose line from `origin` passes within
     LANDING_WIDE of the foot before reaching it, is scored down by
     LandingPast rather than ruled out. Spotted, from just behind the team,
     looks along that line at the hover, but steps round the team when the
     mast is in its way (CutsceneTimeline's spottedPoint: from a place
     straight through the mast, 48 out, as far as 12 studs back and 40
     degrees round, where nothing nearer is clear of it), so the mark only
     settles places otherwise about as good: it is short of what sky
     overhead is worth by more than the whole lean toward the front, so a
     place hemmed in under something never wins over an open one past the
     mast, however the two lean, and more than that lean, so of two places
     alike but for it, the one off the mast's line wins.
     Never fails: the least bad candidate wins, and uneven ground is hovered
     over. ]]
local function pickLanding(origin: Vector3, forward: Vector3, foot: Vector3?)
	local params = rayParams()
	local function nearMast(point: Vector3): boolean
		return foot ~= nil and flatDistance(point, foot) < CUT.LandingFromMast
	end
	local function pastMast(point: Vector3): boolean
		if not foot then
			return false
		end
		local line = Vector3.new(point.X - origin.X, 0, point.Z - origin.Z)
		local toFoot = Vector3.new(foot.X - origin.X, 0, foot.Z - origin.Z)
		local run = line:Dot(line)
		if run < 1e-6 then
			return false
		end
		local s = toFoot:Dot(line) / run
		-- Beside the team (s about 0) is not on the way there, and a line
		-- previewFrame's turn leaves LANDING_WIDE off the foot is not too near.
		return s > 1e-3 and s < 1 and (toFoot - line * s).Magnitude < LANDING_WIDE - 1e-3
	end
	local best, bestScore, bestHover = nil, -math.huge, 0
	for _, distance in { 32, 40, 26, 48 } do
		for step = 0, 11 do
			local direction = (CFrame.Angles(0, math.rad(step * 30), 0) * forward).Unit
			local ground = groundAt(origin + direction * distance, params)
			if ground and math.abs(ground.Y - origin.Y) < 14 and not nearMast(ground) then
				local deviation = 0
				for k = 0, 5 do
					local around = ground + (CFrame.Angles(0, math.rad(k * 60), 0) * Vector3.xAxis) * 6
					local sample = groundAt(around, params)
					deviation = math.max(deviation, if sample then math.abs(sample.Y - ground.Y) else 8)
				end
				local overhead = Workspace:Raycast(ground + UP * 3, UP * 60, params) == nil
				local rotorClear = 0
				for k = 0, 7 do
					local out = (CFrame.Angles(0, math.rad(k * 45), 0) * Vector3.xAxis) * 21
					if not Workspace:Raycast(ground + UP * 14, out, params) then
						rotorClear += 1
					end
				end
				local front = math.cos(math.rad(step * 30))
				local score = rotorClear * 3 + (if overhead then 8 else 0) - deviation * 2 + front * 1.5
				if pastMast(ground) then
					score -= CUT.LandingPast
				end
				local hover = if deviation > 1.5 then math.min(deviation + 1.5, 6) else 0
				if score > bestScore then
					best, bestScore, bestHover = ground, score, hover
				end
			end
		end
	end
	if not best then
		best = origin + forward * 32
		if foot and nearMast(best) then
			-- Off the mast even then: straight on out from it past the origin.
			best = origin + flat(origin - foot) * 32
		end
		bestHover = 4
	end
	return best, bestHover
end

--[[ With the radio mast, below: the climb's stand-off from a mast, which
     resolveBeacon flies and previewFrame weighs each way in with, and the
     red light at a mast's top, which the climb's rays pass through. ]]
local climbStandOff: (frame: any, params: RaycastParams) -> number
local lightAt: (top: Vector3) -> Instance?

--[[ The whole frame for a preview: the landing zone, the door turned toward
     the player, the approach from the most open sky beyond the landing zone,
     and the way out along the next most open, never over the team's heads
     (CutsceneTimeline.camera's DustOff films from their side), leaning
     along the nose (OutboundNose): of the ways out with the most open sky,
     it favours one ahead over turning round (on open ground it leaves
     ahead, unless the mast stands in the way ahead or forces the way in
     from elsewhere; where the way in alone has the most open sky ahead, it
     may leave back along it), and the last shot can then cut to the camera
     beside the door (CutsceneTimeline.rideKeepsLine, play()).

     `mast` is the radio mast when it is known beforehand (a Finale Beacon: the
     ground at its foot and its top light). The landing zone keeps
     LandingFromMast from its foot, and is not looked for straight past it: a
     mast ahead of the team, nearer than the furthest landing zone pickLanding
     tries and within LANDING_WIDE of the line ahead, turns that line off it,
     just far enough (one dead ahead always the same way, not as rounding
     has it), or Spotted (from just behind the team) would watch the
     helicopter hover through it; and pickLanding scores down any place whose
     own line passes that near the mast (LandingPast), so one is taken only
     where every place off that line is clearly worse, as under something
     where it is open, and Spotted steps round the team from it. Only a team
     left where it stood can face its mast like that; one moved to it looks
     away from it, with the place straight through the mast behind it.
     A way in or out is not flown if it takes the rotor's hub within
     MastClearance of the mast's axis while the helicopter is lower than its
     top light. If every way in does, the one passing the mast furthest off
     is flown, and likewise every way out (of those not over the team); the
     output says so once. Of the ways in clear of it, one whose Sighting
     reads from beside the mast's top light (CutsceneTimeline.sightingReads)
     is flown before any that does not, however open: for a team left away
     from the mast, the far side of the landing zone is further out still,
     past the finale's fog from up there. Each is weighed from the very
     stand-off the climb will take (climbStandOff, which resolveBeacon
     flies), and one the Sighting reads for from the climb's own view before
     one it reads for only from a view turned or stood back for it. Where
     none of the compass's eight reads, the bearings halfway between them are
     weighed too, and then the approach raised to ApproachBelowTop under the
     light, at most ApproachRaiseMax over the landing zone, the cruise before
     it coming down through the Sighting from ApproachBelowTop under a light
     higher still, CruiseDropMax at most (weighIn, frame.cruiseHeight): a
     team far out from a very tall mast, or below one on a hill. The Sighting
     outranks openness on purpose. Openness is three rays that run below the
     flight path, a guess at what the helicopter flies past; a Sighting that
     does not read is a definite broken shot. A stand-in mast is put up
     afterwards, clear of whatever this picks (buildStandInMast).

     `fixed` is the real finale's (the wiring in start()): the landing zone,
     the hover, the boarding's centre and the nose the server published
     (FL_CampaignLZ, FL_CampaignHover, FL_CampaignBoard, FL_CampaignLZFacing).
     Given it, those four are taken as they are, with no forward, no turn off
     the mast and no pickLanding (the server's landing zone already keeps
     LandingFromMast from the mast's foot), and neither `root` nor `prefer` is
     read; the ways in and out are weighed for them below exactly as for a
     preview, so the real finale flies what a preview would. ]]
local function previewFrame(
	root: BasePart?,
	prefer: Vector3?,
	mast: { foot: Vector3, top: Vector3 }?,
	fixed: { lz: Vector3, hover: number, board: Vector3, facing: Vector3 }?
)
	local lz, hover, board
	if fixed then
		lz, hover, board = fixed.lz, fixed.hover, fixed.board
	else
		local camera = Workspace.CurrentCamera
		local forward = prefer or flat(if camera then camera.CFrame.LookVector else root.CFrame.LookVector)
		board = root.Position - UP * 2.5
		if mast then
			-- pickLanding looks no further out than 48 studs.
			local reach, wide = 48, LANDING_WIDE
			local toFoot = Vector3.new(mast.foot.X - board.X, 0, mast.foot.Z - board.Z)
			local along = toFoot:Dot(forward)
			local beside = toFoot:Dot(forward:Cross(UP))
			if along > 0 and along < reach and math.abs(beside) < wide then
				local turn = math.asin(math.min(1, wide / toFoot.Magnitude))
				-- A foot dead ahead (to a thousandth of a stud, well past any
				-- rounding) turns it the same way every time.
				forward = CFrame.Angles(0, if beside > -1e-3 then turn else -turn, 0) * toFoot.Unit
			end
		end
		lz, hover = pickLanding(board, forward, if mast then mast.foot else nil)
	end
	local toTeam = flat(board - lz)
	-- The door is on the left: a nose along toTeam x up puts it facing the team.
	local facing = if fixed then fixed.facing else toTeam:Cross(UP).Unit
	local frame = {
		lz = lz,
		facing = facing,
		hover = hover,
		board = board,
		door = lz, -- replaced once the model is known
	}

	-- Each compass bearing: how open its sky is, and how near the rotor passes
	-- the mast flying out along it (the dust-off).
	local params = rayParams()
	-- The climb's rays pass through the mast's top light, as resolveBeacon's do.
	local light = if mast then lightAt(mast.top) else nil
	local viewParams = if light then rayParams({ light }) else params
	local directions, open, outClear = {}, {}, {}
	for step = 0, 7 do
		local direction = (CFrame.Angles(0, math.rad(step * 45), 0) * Vector3.xAxis).Unit
		directions[step] = direction
		open[step] = openness(lz, direction, params)
		outClear[step] = math.huge
		if mast then
			local trial = table.clone(frame)
			trial.inbound, trial.outbound = direction, direction
			local outbound = flightPath(trial, ROTOR_HUB, SHOT.DustOff.from, CUT.Duration)
			outClear[step] = mastClearance(outbound, mast.foot, mast.top.Y)
		end
	end

	--[[ The way in, with the approach starting `height` over the landing zone
	     (nil: the config's ApproachHeight) and the cruise before it coming
	     down through the Sighting from `cruiseHeight` (nil: level with the
	     approach's start). Each bearing: how near the rotor
	     passes the mast flying in along it (the Sighting's turn and the
	     approach), and how the Sighting reads flying in along it, filmed from
	     where the climb will stand the camera off the mast's top light
	     (climbStandOff, the stand-off resolveBeacon flies). Clear of the
	     mast; of those, one the Sighting reads for from the climb's own view,
	     then one it reads for only from a view turned or stood back for it,
	     then one it does not read for; then the most open sky and the far
	     side. Where no compass bearing clear of the mast reads at all, the
	     eight halfway between them are weighed alike, and the best of those
	     that reads is taken: a team far out from a tall mast has a narrow
	     window of ways in, near enough to the light for the fog and far
	     enough for the lens to follow, that can fall between two compass
	     bearings. Returns the way in (nil when every way in passes the mast),
	     how it reads, and how near the rotor passes the mast along each
	     compass bearing. ]]
	local function weighIn(height: number?, cruiseHeight: number?): (Vector3?, number, { [number]: number })
		local function weigh(direction: Vector3): (number, number)
			if not mast then
				return math.huge, 2
			end
			local trial = table.clone(frame)
			trial.inbound, trial.outbound, trial.approachHeight = direction, direction, height
			trial.cruiseHeight = cruiseHeight
			local path = flightPath(trial, ROTOR_HUB, SHOT.Sighting.from, SHOT.Inbound.to)
			local clear = mastClearance(path, mast.foot, mast.top.Y)
			if clear < CUT.MastClearance then
				return clear, 0
			end
			trial.beacon, trial.beaconFoot = mast.top, mast.foot
			return clear, climbStandOff(trial, viewParams)
		end
		local inClear = {}
		local best, bestScore, bestReads = nil, -math.huge, -1
		for step = 0, 7 do
			local clear, reading = weigh(directions[step])
			inClear[step] = clear
			local score = open[step] * 4 + directions[step]:Dot(-toTeam) * 1.5
			if
				clear >= CUT.MastClearance
				and (reading > bestReads or (reading == bestReads and score > bestScore))
			then
				best, bestScore, bestReads = directions[step], score, reading
			end
		end
		if best and bestReads == 0 then
			for half = 0, 7 do
				local direction = (CFrame.Angles(0, math.rad(half * 45 + 22.5), 0) * Vector3.xAxis).Unit
				local clear, reading = weigh(direction)
				if clear >= CUT.MastClearance then
					local score = openness(lz, direction, params) * 4 + direction:Dot(-toTeam) * 1.5
					if
						reading > bestReads or (reading == bestReads and reading > 0 and score > bestScore)
					then
						best, bestScore, bestReads = direction, score, reading
					end
				end
			end
		end
		return best, bestReads, inClear
	end

	local inbound, reading, inClear = weighIn(nil)
	--[[ Still none reads: from a mast as tall as 200 studs a way in near
	     enough for the fog has the helicopter so far below the light that
	     the Sighting's swing loses one or the other from the frame. So the
	     approach, and the cruise before it, is raised to ApproachBelowTop
	     under the top light, and the ways in weighed again; the higher
	     approach is flown if one of them reads. Never higher than
	     ApproachRaiseMax over the landing zone, though: a mast on a hill
	     over the team would dive the helicopter in steeper than a helicopter
	     flies, and cross the line into Inbound under Reduce Motion. Over a
	     top higher than that leaves, the cruise alone stays at
	     ApproachBelowTop under the light, coming down through the Sighting's
	     turn onto the approach's start, CruiseDropMax at most (cruiseHeight):
	     the first half of the swing finds the helicopter not far below the
	     light, and the turn is no dive. ]]
	if mast and inbound and reading == 0 then
		local wanted = mast.top.Y - lz.Y - CUT.ApproachBelowTop
		local raised = math.min(wanted, CUT.ApproachRaiseMax)
		if raised > CUT.ApproachHeight then
			local cruiseHeight = if wanted > raised then math.min(wanted, raised + CUT.CruiseDropMax) else nil
			local higher, higherReading = weighIn(raised, cruiseHeight)
			if higher and higherReading > 0 then
				inbound, reading = higher, higherReading
				frame.approachHeight = raised
				frame.cruiseHeight = cruiseHeight
			end
		end
	end
	if inbound and reading == 0 then
		warnOnce(
			"inboundSighting",
			"no way in clear of the radio mast keeps the Sighting readable from its top light: the cutscene flies the most open of them"
		)
	end
	if not inbound then
		local bestIn = 0
		for step = 1, 7 do
			if inClear[step] > inClear[bestIn] then
				bestIn = step
			end
		end
		inbound = directions[bestIn]
		warnOnce(
			"inboundMast",
			"every way in passes the radio mast: the cutscene flies the one furthest off it"
		)
	end

	-- The most open sky of the ways out that may be flown: only those lean along the nose.
	local bestOpen = -math.huge
	for step = 0, 7 do
		if directions[step]:Dot(toTeam) <= 0.01 and outClear[step] >= CUT.MastClearance then
			bestOpen = math.max(bestOpen, open[step])
		end
	end
	local bestOut, bestOutScore, furthestOut = nil, -math.huge, nil
	for step = 0, 7 do
		local direction = directions[step]
		if direction:Dot(toTeam) <= 0.01 then
			if furthestOut == nil or outClear[step] > outClear[furthestOut] then
				furthestOut = step
			end
			-- Along the nose (OutboundNose), of the ways out with the most open sky:
			-- it favours leaving ahead over turning round, and never trades sky for it.
			local nose = if open[step] >= bestOpen then math.max(direction:Dot(facing), 0) else 0
			local outScore = open[step] * 4
				+ direction:Dot(-toTeam) * 0.8
				- math.max(direction:Dot(inbound), 0) * 3
				+ nose * CUT.OutboundNose
			if outClear[step] >= CUT.MastClearance and outScore > bestOutScore then
				bestOut, bestOutScore = step, outScore
			end
		end
	end
	if not bestOut then
		bestOut = furthestOut or 0
		warnOnce(
			"outboundMast",
			"every way out passes the radio mast: the cutscene flies the one furthest off it"
		)
	end

	frame.inbound = inbound
	frame.outbound = directions[bestOut]
	return frame
end

-- ── the radio mast ──────────────────────────────────────────────────────────

--[[ Campaign tags each red light it lights on the mast (or the procedural
     one it puts up where a map has none), so a real round's cutscene climbs
     exactly the light everybody has been defending. ]]
local RED_LIGHT_TAG = "FL_CampaignRedLight"

--[[ "Red Beacon Light", "red beacon lights", "Red Beacon Light 3", "Red
     Beacon Lights 3": the base name with one trailing "s", a number, or both,
     without case, spaces or punctuation, however the map's author typed it,
     as ModelKit.numbered takes them for the round. ]]
local function isRedLightName(name: string): boolean
	local folded = foldName(name)
	local base = "redbeaconlight"
	if string.sub(folded, 1, #base) ~= base then
		return false
	end
	local rest = string.sub(folded, #base + 1)
	return rest == "" or rest == "s" or string.match(rest, "^s?%d+$") ~= nil
end

--[[ The map's Finale Beacon. In a Campaign round, the one the server chose
     (Campaign/Finale.arm tags it FL_CampaignBeacon from prep to the round's
     end), whatever else in the map answers to the name: so every screen
     climbs the mast the server lit, and structureOf takes the one whose
     lights it tagged. Otherwise (a preview in Classic or Versus) the
     server's own search, so the preview climbs the mast a round would: the
     live map only (Workspace.CurrentMap, the server's ctx.root), in tree
     order, the exact name anywhere first, then forgivingly by the server's
     rule (MapConfig.folderMatches, which is ModelKit.matches, folding as
     ModelKit.fold folds: case, spaces, punctuation and one trailing "s",
     so "Finale Beacons" too; digits kept, so never "Finale Beacon 2"). A
     Part, or a Model or a Folder with a part somewhere inside it: one left
     empty is no mast (nothing to climb, light or stand a foot under: an
     empty Model's box is a point, and an empty Folder has none), so it is
     passed over and the search goes on, as the server's findBeacon passes
     it over. Never anything under the camera, where the cutscene keeps its
     own props. A name shorter than `shortest` is never folded, since
     folding only takes characters away (one less than the mast's folded
     name, for the trailing "s" the rule may take off that name itself):
     nearly every name in a map is that short, and this walks the whole of
     it. ]]
local function findFinaleBeacon(): Instance?
	local camera = Workspace.CurrentCamera
	local function usable(instance: Instance): boolean
		if camera ~= nil and instance:IsDescendantOf(camera) then
			return false
		end
		if instance:IsA("BasePart") then
			return true
		end
		return (instance:IsA("Model") or instance:IsA("Folder"))
			and instance:FindFirstChildWhichIsA("BasePart", true) ~= nil
	end
	for _, chosen in CollectionService:GetTagged(Attributes.CampaignBeaconTag) do
		if chosen:IsDescendantOf(Workspace) and usable(chosen) then
			return chosen
		end
	end
	local scope = Workspace:FindFirstChild(MapConfig.LiveFolder) or Workspace
	local shortest = #foldName(MODELS.FinaleBeacon) - 1
	local loose: Instance? = nil
	for _, descendant in scope:GetDescendants() do
		local name = descendant.Name
		if name == MODELS.FinaleBeacon then
			if usable(descendant) then
				return descendant
			end
		elseif
			not loose
			and #name >= shortest
			and MapConfig.folderMatches(name, MODELS.FinaleBeacon)
			and usable(descendant)
		then
			loose = descendant
		end
	end
	return loose
end

local function partsOf(instance: Instance): { BasePart }
	local parts = {}
	if instance:IsA("BasePart") then
		table.insert(parts, instance)
	end
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

local function centreOf(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	end
	if instance:IsA("Model") then
		local ok, box = pcall(instance.GetBoundingBox, instance)
		if ok then
			return box.Position
		end
	end
	local parts = partsOf(instance)
	if #parts == 0 then
		return nil
	end
	local sum = Vector3.zero
	for _, part in parts do
		sum += part.Position
	end
	return sum / #parts
end

--[[ The red lights inside the mast, outermost only: a light built as a model
     of parts that are also called "Red Beacon Light" is one light. Only a
     Model or a Part is a light, as ModelKit.findAll has it for the round, so
     the lights kept in a Folder called "Red Beacon Lights" are each a light,
     not hidden inside one. ]]
local function redLightsIn(root: Instance): { Instance }
	local lights = {}
	for _, descendant in root:GetDescendants() do
		if (descendant:IsA("Model") or descendant:IsA("BasePart")) and isRedLightName(descendant.Name) then
			local nested = false
			local parent = descendant.Parent
			while parent and parent ~= root do
				if (parent:IsA("Model") or parent:IsA("BasePart")) and isRedLightName(parent.Name) then
					nested = true
					break
				end
				parent = parent.Parent
			end
			if not nested then
				table.insert(lights, descendant)
			end
		end
	end
	return lights
end

--[[ The box round a mast: a model's bounding box, a part's own, and for a
     Folder of parts the world-aligned box round them all, as ModelKit.bounds
     gives the server. Campaign puts its red light over a Folder mast with
     none of its own by that box, so a preview's stand-in light and mastTop's
     top stand where the round's would; nothing for a folder with no parts
     (findFinaleBeacon never takes one). ]]
local function boundsOf(instance: Instance): (CFrame?, Vector3?)
	local ok, box, size = pcall(function()
		if instance:IsA("Model") then
			return instance:GetBoundingBox()
		elseif instance:IsA("BasePart") then
			return instance.CFrame, instance.Size
		end
		local low: Vector3? = nil
		local high: Vector3? = nil
		for _, part in partsOf(instance) do
			local frame, half = part.CFrame, part.Size / 2
			local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
			local reach = Vector3.new(
				math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
				math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
				math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
			)
			low = if low then low:Min(frame.Position - reach) else frame.Position - reach
			high = if high then high:Max(frame.Position + reach) else frame.Position + reach
		end
		if low and high then
			return CFrame.new((low + high) / 2), high - low
		end
		return nil, nil
	end)
	if ok and box and size then
		return box, size
	end
	return nil, nil
end

--[[ The top of a radio mast: its highest red light, else where a preview puts
     one on a mast with none named, ProceduralRedLift over its bounding box
     (resolveBeacon). ]]
local function mastTop(beacon: Instance): Vector3?
	local top, highest = nil, -math.huge
	for _, light in redLightsIn(beacon) do
		local centre = centreOf(light)
		if centre and centre.Y > highest then
			top, highest = centre, centre.Y
		end
	end
	if top then
		return top
	end
	local box, size = boundsOf(beacon)
	if box and size then
		return box.Position + UP * (size.Y / 2 + FINALE.ProceduralRedLift)
	end
	return centreOf(beacon)
end

--[[ The parts of a mast the camera's own rays pass through: a guy wire, a
     cable, a thin strut, anything under THIN studs across BOTH of its smaller
     sides, and anything nobody can see. A wire across a shot is no reason to
     move the camera onto it. A hut, a fence, a leg or a base pad stays solid
     however thin its walls are, since a wall is thin one way only, so a
     camera is stopped in front of it rather than put inside it. ]]
local THIN = 1
local INVISIBLE = 0.95

local function seenThrough(part: BasePart): boolean
	if part.Transparency >= INVISIBLE then
		return true
	end
	local size = part.Size
	local middle = size.X
		+ size.Y
		+ size.Z
		- math.min(size.X, size.Y, size.Z)
		- math.max(size.X, size.Y, size.Z)
	return middle < THIN
end

--[[ What a light Campaign tagged stands on, which the cutscene takes for the
     radio mast: the map's Finale Beacon when the light is inside it. A light
     Campaign put up itself (in Workspace.FL_Campaign) stands on something
     Campaign built there too, the light tower it crowns or the switch box's
     pole, so that whole folder; and, when the map has a Finale Beacon, the
     beacon as well, since then the light is the one Campaign puts over a
     beacon with no red light of its own. Otherwise the outermost model the
     light is part of, short of the live map itself (Workspace.CurrentMap's
     map), or the light alone when it is in no model. ]]
local function structureOf(light: Instance): { Instance }
	local finale = findFinaleBeacon()
	if finale and (light == finale or light:IsDescendantOf(finale)) then
		return { finale }
	end
	local world = Workspace:FindFirstChild(MODELS.WorldFolder)
	if world and light:IsDescendantOf(world) then
		return if finale then { world, finale } else { world }
	end
	local live = Workspace:FindFirstChild(MapConfig.LiveFolder)
	local outermost = nil
	local node = light.Parent
	while node and node ~= Workspace and node ~= live and not (live and node.Parent == live) do
		if node:IsA("Model") then
			outermost = node
		end
		node = node.Parent
	end
	return { outermost or light }
end

local function prop(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	ball: boolean?
)
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = if ball then Enum.PartType.Ball else Enum.PartType.Block
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

--[[ For a preview on a map with no Finale Beacon yet: a banded mast with red
     lights near the landing zone, so the opening still has something to
     climb. Local to this screen, and gone with the cutscene.

     It stands StandInMastDistance from the landing zone, on the first of
     STAND_IN_BEARINGS (straight on beyond the landing zone from the team, then
     turning out either way, 15 degrees at a time) with level ground and open
     sky where the whole flight, from the Sighting to the end, passes it
     clear: the rotor's hub never within MastClearance of it while the
     helicopter is lower than its top light; with the team MastFromTeam from
     it, and MastFromCamera from every place a later shot's camera stands
     still (Inbound to DustOff, with Reduce Motion on or off), the Inbound,
     Touchdown and DustOff cameras standing where they would with the mast
     there, since they step round a mast in their way or at their spot. If
     no bearing does, the level one the flight passes furthest off, those
     leaving the team and the cameras that room first; with no level ground
     at all, the bearing it passes furthest off. ]]
local STAND_IN_BEARINGS = { 0 } -- then 15, -15, 30, -30 and on to 165, -165, and 180
for step = 1, 11 do
	table.insert(STAND_IN_BEARINGS, step * 15)
	table.insert(STAND_IN_BEARINGS, -step * 15)
end
table.insert(STAND_IN_BEARINGS, 180)

local function buildStandInMast(state, frame): (Model, { Instance })
	local height = CUT.StandInMastHeight
	local topLight = height + 0.9 -- the crown's centre, over the ground
	local away = -flat(frame.board - frame.lz)
	local hub = if state.parts.mainRest then state.parts.mainRest.Position else ROTOR_HUB
	local path = flightPath(frame, hub, SHOT.Sighting.from, CUT.Duration)
	-- Whether a mast at `at` leaves the team and every fixed camera their room.
	local function roomAt(at: Vector3): boolean
		if flatDistance(at, frame.board) < CUT.MastFromTeam then
			return false
		end
		local trial = table.clone(frame)
		trial.beaconFoot = at
		trial.beacon = at + UP * topLight
		for _, name in { "Inbound", "Spotted", "Touchdown", "Boarding", "DustOff" } do
			local shot = SHOT[name]
			for _, reduced in { false, true } do
				local stand = CutsceneTimeline.camera((shot.from + shot.to) / 2, trial, reduced, trial.lz)
				if flatDistance(at, stand) < CUT.MastFromCamera then
					return false
				end
			end
		end
		return true
	end
	local base, fallback, fallbackScore = nil, nil, -math.huge
	local furthest, furthestClear = away, -math.huge
	for _, angle in STAND_IN_BEARINGS do
		local direction = CFrame.Angles(0, math.rad(angle), 0) * away
		local spot = frame.lz + direction * CUT.StandInMastDistance
		local ground = groundAt(spot, state.params)
		local stands = ground ~= nil
			and math.abs(ground.Y - frame.lz.Y) < 12
			and not Workspace:Raycast(ground + UP * 3, UP * (height + 4), state.params)
		local at = if stands and ground then ground else spot
		local clear = mastClearance(path, at, at.Y + topLight)
		if clear > furthestClear then
			furthest, furthestClear = direction, clear
		end
		if stands and ground then
			local roomy = roomAt(ground)
			if clear >= CUT.MastClearance and roomy then
				base = ground
				break
			end
			local score = clear + (if roomy then 1e6 else 0)
			if score > fallbackScore then
				fallback, fallbackScore = ground, score
			end
		end
	end
	base = base or fallback or (frame.lz + furthest * CUT.StandInMastDistance)
	-- Its hut toward the landing zone and its lights on the far side, as seen
	-- from there.
	local out = flat(base - frame.lz)

	local model = Instance.new("Model")
	model.Name = "FL_StandInMast"
	local white = Color3.fromRGB(226, 226, 222)
	local orange = Color3.fromRGB(214, 74, 40)
	local bands = math.max(math.floor(height / 10), 1)
	for band = 0, bands - 1 do
		local tall = height / bands
		prop(
			"Mast",
			Vector3.new(1.4, tall, 1.4),
			CFrame.new(base + UP * (tall * (band + 0.5))),
			if band % 2 == 0 then orange else white,
			Enum.Material.Metal
		).Parent =
			model
	end
	prop("Hut", Vector3.new(6, 5, 5), CFrame.new(base + UP * 2.5 - out * 4), white, Enum.Material.Concrete).Parent =
		model
	local lights = {}
	for _, fraction in { 0.5, 0.75 } do
		local light = prop(
			"Red Beacon Light",
			Vector3.new(1.4, 1.4, 1.4),
			CFrame.new(base + UP * (height * fraction) + out * 0.9),
			FINALE.RedColor,
			Enum.Material.Neon,
			true
		)
		light.Parent = model
		table.insert(lights, light)
	end
	local crown = prop(
		"Red Beacon Light",
		Vector3.new(1.8, 1.8, 1.8),
		CFrame.new(base + UP * (height + 0.9)),
		FINALE.RedColor,
		Enum.Material.Neon,
		true
	)
	crown.Parent = model
	table.insert(lights, crown)
	model.Parent = Workspace.CurrentCamera
	state.trove:add(model)
	return model, lights
end

--[[ The red lights blazing as they will once the mast is powered — red Neon,
     solid, one strong light each — for a preview, where nothing has powered
     them. Only each light's lens is lit and pulsed: its visible parts already
     Neon or Glass, or failing those its largest visible part. A housing or a
     cage round it stays as the map has it, and an invisible helper part
     (INVISIBLE or more) stays invisible. The light goes in the largest lens
     (in the largest part, unrestyled, of a light with nothing visible). Every
     part restyled is written down first, once however many lights share it,
     and put back by restore(). ]]
local function lightRedLights(state, lights: { Instance })
	state.redLights = {}
	local function volumeOf(part: BasePart): number
		return part.Size.X * part.Size.Y * part.Size.Z
	end
	local saved = {}
	for _, light in lights do
		local parts = partsOf(light)
		local lens, largest = {}, nil
		for _, part in parts do
			if part.Transparency < INVISIBLE then
				if part.Material == Enum.Material.Neon or part.Material == Enum.Material.Glass then
					table.insert(lens, part)
				end
				if not largest or volumeOf(part) > volumeOf(largest) then
					largest = part
				end
			end
		end
		if #lens == 0 and largest then
			lens = { largest }
		end
		local holder = nil
		for _, part in lens do
			if not saved[part] then
				saved[part] = true
				table.insert(state.redSaved, {
					part = part,
					material = part.Material,
					color = part.Color,
					transparency = part.Transparency,
				})
			end
			part.Material = Enum.Material.Neon
			part.Color = FINALE.RedColor
			part.Transparency = 0
			if not holder or volumeOf(part) > volumeOf(holder) then
				holder = part
			end
		end
		if not holder then
			for _, part in parts do
				if not holder or volumeOf(part) > volumeOf(holder) then
					holder = part
				end
			end
		end
		if holder then
			local glow = Instance.new("PointLight")
			glow.Name = "FL_CutsceneRedLight"
			glow.Color = FINALE.RedColor
			glow.Range = FINALE.RedRange
			glow.Brightness = FINALE.RedBrightness
			glow.Shadows = false
			glow.Parent = holder
			state.trove:add(glow)
			table.insert(state.redLights, { parts = lens, glow = glow })
		end
	end
end

--[[ The aviation pulse Campaign gives a powered mast: about forty flashes a
     minute, never fully off, in step on every screen. Steady under Reduce
     Motion. ]]
local function pulseRedLights(state)
	if not state.redLights then
		return
	end
	--[[ POWER ON landed during a preview of Campaign's own lights: from now on
	     they are the server's powered look and CampaignController's pulse.
	     They are let go as they are, with nothing put back by restore() and no
	     second light left in them. One more write of this preview's would be
	     taken by CampaignController for the server's own value, and put back
	     over the authored look once the round was over (a half-transparent
	     mast in the next round on this screen).
	     Let go at POWER ON's first sign, not its last. CampaignService writes
	     FL_CampaignState "Finale" before Finale.powerOn writes the lenses, and
	     FL_CampaignPowered after them, all in one server step. A step that
	     reaches this screen in two pieces would otherwise leave this preview
	     writing over the server's lens until FL_CampaignPowered came, and its
	     last write would be the one CampaignController took for the server's. ]]
	if
		state.campaignRed
		and (
			Workspace:GetAttribute(GA.CampaignPowered) == true
			or Workspace:GetAttribute(GA.CampaignState) == "Finale"
		)
	then
		for _, light in state.redLights do
			light.glow:Destroy()
		end
		state.redLights = nil
		table.clear(state.redSaved)
		return
	end
	local v = 1
	if not state.reduced then
		local phase = serverNow() % FINALE.PulsePeriod
		if phase >= FINALE.PulseOn then
			local fall = (phase - FINALE.PulseOn) / (FINALE.PulsePeriod - FINALE.PulseOn)
			v = FINALE.PulseFloor + (1 - FINALE.PulseFloor) * (1 - fall) ^ 2
		end
	end
	for _, light in state.redLights do
		light.glow.Brightness = FINALE.RedBrightness * v
		for _, part in light.parts do
			part.Transparency = (1 - v) * 0.6
		end
	end
end

--[[ Which way, and how far, to stand off the mast for the climb: away from
     where the helicopter will be (`ideal`), so its light and the helicopter
     line up, turned as little as it takes to keep the light in sight the whole
     way up — past guy wires, the hut and anything else — and stood further
     back only when no bearing is clear close in. Of the views clear like
     that, the first the Sighting reads from (`reads`), when one does: one
     turned or stood back for an obstacle can leave the helicopter out in the
     fog, whip the lens round onto it or cross the line into Inbound, where a
     view a little further round, or further back, reads. Only views turned
     READ_TURN or less are weighed for it: past that the light and the
     helicopter stand so far apart that the lens can seldom swing from one to
     the other as slowly as the Sighting must (SightingSwing; one turned 60
     degrees reads only stood back the furthest, for about one way in in
     fifty), which is not worth weighing every view for.
     `near`, `far` and `offset` are the distances the climb ends at, starts
     at, and sits to one side by; `params` lets the rays through the top
     light itself, never the rest of the mast. Returns the bearing, the
     scale on those distances, and how the Sighting reads from there: 2 from
     the first clear view, 1 only from a later one, 0 from none (the first
     clear view, or with none clear the ideal). Once the first clear view is
     found, a view turned past READ_TURN can no longer be returned, so its
     rays are not cast: for a far team previewFrame weighs this for up to 32
     ways in, and that skips over half the rays. ]]
local READ_TURN = 45

local function chooseBeaconView(
	top: Vector3,
	foot: Vector3,
	ideal: Vector3,
	near: number,
	far: number,
	offset: number,
	params: RaycastParams,
	reads: (view: Vector3, scale: number) -> boolean
): (Vector3, number, number)
	local height = top.Y - foot.Y
	local first: Vector3?, firstScale = nil, 1
	for _, scale in { 1, 1.5, 2.2 } do
		for _, angle in { 0, 15, -15, 30, -30, 45, -45, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
			if first and math.abs(angle) > READ_TURN then
				continue
			end
			local view = (CFrame.Angles(0, math.rad(angle), 0) * ideal).Unit
			local side = view:Cross(UP)
			local clear = true
			for _, k in { 0, 0.2, 0.4, 0.6, 0.8, 1 } do
				local out = (far + (near - far) * k) * scale
				local spot = foot + view * out + side * (offset * scale) + UP * (4 + (height + 0.5 - 4) * k)
				local toward = spot - top
				if toward.Magnitude > 1 then
					local start = top + toward.Unit * 1.5
					if Workspace:Raycast(start, spot - start, params) then
						clear = false
						break
					end
				end
			end
			if clear then
				if math.abs(angle) <= READ_TURN and reads(view, scale) then
					return view, scale, if first then 1 else 2
				end
				if not first then
					first, firstScale = view, scale
				end
			end
		end
	end
	if first then
		return first, firstScale, 0
	end
	return ideal, 1, if reads(ideal, 1) then 2 else 0
end

--[[ The climb's stand-off from the frame's radio mast (its beacon and
     beaconFoot set): CutsceneTimeline.standOff's bearing and distances,
     turned and scaled round whatever is in the way of the climb, and of the
     views clear of it the first the Sighting reads from
     (CutsceneTimeline.sightingReads; chooseBeaconView). Fills in beaconView,
     beaconIn, beaconOut and beaconOffset, and returns how the Sighting reads
     from there, as chooseBeaconView says. resolveBeacon flies it, and
     previewFrame weighs every way in with it first, so what is weighed is
     what is flown. ]]
function climbStandOff(frame, params: RaycastParams): number
	local ideal, near, far, offset = CutsceneTimeline.standOff(frame)
	local function weighView(view: Vector3, scale: number): boolean
		local trial = table.clone(frame)
		trial.beaconView = view
		trial.beaconIn = near * scale
		trial.beaconOut = far * scale
		trial.beaconOffset = offset * scale
		return CutsceneTimeline.sightingReads(trial)
	end
	local view, scale, readable =
		chooseBeaconView(frame.beacon, frame.beaconFoot, ideal, near, far, offset, params, weighView)
	frame.beaconView = view
	frame.beaconIn = near * scale
	frame.beaconOut = far * scale
	frame.beaconOffset = offset * scale
	return readable
end

--[[ The red light whose middle is `top`: one Campaign tagged, else one of the
     map's Finale Beacon's (where resolveBeacon and mastTop find a mast's top).
     Nil where no light stands there, as on a mast with none named. ]]
function lightAt(top: Vector3): Instance?
	local lights = CollectionService:GetTagged(RED_LIGHT_TAG)
	local beacon = findFinaleBeacon()
	if beacon then
		for _, light in redLightsIn(beacon) do
			table.insert(lights, light)
		end
	end
	for _, light in lights do
		local centre = centreOf(light)
		if centre and (centre - top).Magnitude < 0.01 then
			return light
		end
	end
	return nil
end

--[[ Whether red light centre `a` is the mast's top light rather than `b`: the
     higher, heights read to a tenth of a stud; of two that high, the one
     further toward -X, then toward -Z, to the same tenth. Campaign's tagged
     lights reach every screen, and the server, in whatever order
     CollectionService hands them over, so the first of two equally high ones
     could be one light here, another on the next screen and a third where the
     server kept the landing zone off the mast's foot. Every screen ranks them
     by this (resolveBeacon's tagged path, and the real finale's mast in
     start()), and the server by Campaign/Cutscene's ranksAbove, the same rule:
     the two are kept in step. A field on the controller rather than a local:
     this file is near Luau's limit on those (see the audit). ]]
function CutsceneController.ranksAbove(a: Vector3, b: Vector3): boolean
	local function tenth(value: number): number
		return math.floor(value * 10 + 0.5)
	end
	local ay, by = tenth(a.Y), tenth(b.Y)
	if ay ~= by then
		return ay > by
	end
	local ax, bx = tenth(a.X), tenth(b.X)
	if ax ~= bx then
		return ax < bx
	end
	return tenth(a.Z) < tenth(b.Z)
end

--[[ Fills in the frame's mast: where its top light is, the ground under it,
     and which way the camera stands off it. The mast is, first match wins:
       1. what the lights Campaign tagged stand on (structureOf), lit and
          pulsing already in a real round; a preview lights and pulses them
          itself, and puts them back after;
       2. the map's Finale Beacon, its Red Beacon Lights lit by a preview;
       3. in a preview, a stand-in mast (buildStandInMast).
     The foot is straight down from the top light through the whole mast. The
     climb's line of sight to the light is cleared here, with the mast solid
     but for the top light (chooseBeaconView); on the way up its ground check
     then sees through the whole mast (climbParams), so no platform or hut roof
     lifts the lens onto itself. Every other shot sees through the mast's thin
     parts only (seenThrough): a guy wire across a shot is no reason to drop
     the camera onto the wire, but a hut, a leg or a fence stops it in front. ]]
local function resolveBeacon(state, frame)
	local lights = {}
	local tagged = {}
	local everyTagged = CollectionService:GetTagged(RED_LIGHT_TAG)
	for _, each in everyTagged do
		if each:IsDescendantOf(Workspace) then
			tagged[each] = true
		end
	end
	for _, each in everyTagged do
		-- One light, however many of the parts inside it are tagged too.
		local outermost = tagged[each] == true
		local parent = each.Parent
		while outermost and parent and parent ~= Workspace do
			outermost = not tagged[parent]
			parent = parent.Parent
		end
		if outermost then
			table.insert(lights, each)
		end
	end
	local fromCampaign = #lights > 0
	local mast = {} -- what the mast is built of
	local light = false -- whether this cutscene lights them (a preview) or Campaign already has
	if fromCampaign then
		--[[ Not a powered mast's: Campaign has them blazing, one PointLight
		     each, and CampaignController pulses them, so a preview lighting
		     them too would add a second light and fight the pulse. ]]
		light = state.preview and Workspace:GetAttribute(GA.CampaignPowered) ~= true
		-- Lit by this preview, so let go if POWER ON lands during it (pulseRedLights).
		state.campaignRed = light
	else
		local beacon = findFinaleBeacon()
		if beacon then
			mast = { beacon }
			lights = redLightsIn(beacon)
			light = state.preview
			if #lights == 0 and state.preview then
				-- A mast with no red light named: one where Campaign would put
				-- its own (mastTop).
				local box, size = boundsOf(beacon)
				if box and size then
					local ball = prop(
						"Red Beacon Light",
						Vector3.one * FINALE.ProceduralRedSize,
						CFrame.new(box.Position + UP * (size.Y / 2 + FINALE.ProceduralRedLift)),
						FINALE.RedColor,
						Enum.Material.Neon,
						true
					)
					ball.Parent = Workspace.CurrentCamera
					state.trove:add(ball)
					lights = { ball }
				end
			end
		elseif state.preview then
			local standIn
			standIn, lights = buildStandInMast(state, frame)
			mast = { standIn }
			light = true
			state.standInMast = true
		end
	end

	local top, highest, topLight = nil, -math.huge, nil
	for _, each in lights do
		local centre = centreOf(each)
		-- Campaign's lights by ranksAbove, as every screen and the server rank them.
		local above = centre ~= nil
			and (
				if fromCampaign and top
					then CutsceneController.ranksAbove(centre, top)
					else centre.Y > highest
			)
		if above then
			top, highest, topLight = centre, centre.Y, each
		end
	end
	if fromCampaign and topLight then
		mast = structureOf(topLight)
	end
	if not top then
		-- Nothing at all to climb: a point high over the landing zone keeps
		-- every shot framed on something.
		top = frame.lz - flat(frame.board - frame.lz) * CUT.StandInMastDistance + UP * CUT.StandInMastHeight
	end
	local exclude = { state.model }
	for _, each in mast do
		table.insert(exclude, each)
	end
	local below = Workspace:Raycast(top - UP, -UP * 2000, rayParams(exclude))
	frame.beacon = top
	frame.beaconFoot =
		Vector3.new(top.X, if below then below.Position.Y else top.Y - CUT.StandInMastHeight, top.Z)
	--[[ The camera stands off a tall mast further than a short one, so a
	     lattice tower is framed whole and its climb is not a blur
	     (CutsceneTimeline.standOff), turned round whatever is in the way of
	     the climb, and from where the Sighting reads (climbStandOff): the
	     stand-off previewFrame weighed this way in with. ]]
	climbStandOff(frame, rayParams({ state.model, topLight }))
	-- The climb sees through the whole mast; every other shot, its thin parts.
	state.climbParams = rayParams(exclude)
	state.mast = mast -- what Spotted's camera keeps out from behind (CutsceneSpotted)
	local seeThrough = { state.model }
	for _, each in mast do
		for _, part in partsOf(each) do
			if seenThrough(part) then
				table.insert(seeThrough, part)
			end
		end
	end
	state.cameraParams = rayParams(seeThrough)
	if light then
		lightRedLights(state, lights)
	end
end

--[[ The radio mast's top (mastTop) and the ground straight under it, the
     mast's own parts letting the ray through. ]]
local function mastFoot(beacon: Instance): (Vector3?, Vector3?)
	local top = mastTop(beacon)
	if not top then
		return nil, nil
	end
	local below = Workspace:Raycast(top - UP, -UP * 2000, rayParams({ beacon }))
	local foot = if below then below.Position else nil
	return foot, top
end

--[[
	For the preview: puts you about ten studs from the radio mast's foot, on
	open level ground and facing it, as the team stands at the real finale, so
	the climb up the mast, the landing and the boarding all happen together.

	The spot has to be ground level with the foot (not the hut's roof), clear
	of everything for a body's height (not inside the hut, not in a guy wire),
	and is searched from the side you are already on outward, nearest first.
	Your own character is yours to move, so this replicates like walking
	there would. Returns false, and leaves you where you were, when there is
	no room near it at all; and either way the mast's foot and top, when it
	has them, for the landing zone and the flight to keep clear of.
]]
local function standNearMast(character: Model, beacon: Instance): (boolean, Vector3?, Vector3?)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) then
		return false, nil, nil
	end
	local foot, top = mastFoot(beacon)
	if not foot then
		return false, nil, nil
	end
	local rays = rayParams()
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = rays.FilterDescendantsInstances
	local rig = AnimationConfig.rigOf(character)
	local height = if rig == "R6" then 2 + root.Size.Y / 2 else humanoid.HipHeight + root.Size.Y / 2
	local from = flat(root.Position - foot)
	for _, level in { 2.5, 7 } do
		for _, distance in { 10, 13, 16, 20 } do
			for _, angle in { 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
				local spot = foot + (CFrame.Angles(0, math.rad(angle), 0) * from) * distance
				local hit = Workspace:Raycast(spot + UP * 14, -UP * 40, rays)
				if
					hit
					and hit.Normal.Y > 0.7
					and math.abs(hit.Position.Y - foot.Y) < level
					-- Ground, not the mast's own hut roof or guy-wire anchors.
					and hit.Instance ~= beacon
					and not hit.Instance:IsDescendantOf(beacon)
				then
					local stand = hit.Position
					local room = Workspace:GetPartBoundsInBox(
						CFrame.new(stand + UP * 3.3),
						Vector3.new(3, 5.2, 3),
						overlap
					)
					if #room == 0 then
						local at = stand + UP * height
						character:PivotTo(CFrame.lookAt(at, at + flat(foot - stand)))
						root.AssemblyLinearVelocity = Vector3.zero
						root.AssemblyAngularVelocity = Vector3.zero
						return true, foot, top
					end
				end
			end
		end
	end
	return false, foot, top
end

-- ── the screen ──────────────────────────────────────────────────────────────

local function buildScreen(preview: boolean, standInMast: boolean?)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_Cutscene"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = UITheme.DisplayOrder.Overlay + 2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	--[[ The bars and the black go to the edges of the glass on a phone with a
	     notch (SafeArea.cover); the lines on the bars stay inside it, where
	     the notch cannot take the end off one. ]]
	local cover = require(script.Parent.Parent.UI.SafeArea).cover

	local function bar(name: string, anchorY: number): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.AnchorPoint = Vector2.new(0, anchorY)
		frame.Position = UDim2.fromScale(0, anchorY)
		frame.Size = UDim2.fromScale(1, 0)
		frame.ZIndex = 2
		frame.Parent = gui
		--[[ The same bar again, under its line and on out past the safe area. A
		     child of the first, which is the one driveScreen sizes. ]]
		local reach = Instance.new("Frame")
		reach.Name = "Reach"
		reach.BorderSizePixel = 0
		reach.BackgroundColor3 = Color3.new(0, 0, 0)
		reach.Size = UDim2.fromScale(1, 1)
		reach.Parent = frame
		cover(reach, { left = true, right = true, top = anchorY == 0, bottom = anchorY == 1 })
		return frame
	end
	local top = bar("Top", 0)
	local bottom = bar("Bottom", 1)

	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.Size = UDim2.fromScale(0.86, 0.46)
	line.Font = FONT.Heading
	line.TextScaled = true
	line.RichText = true
	line.TextColor3 = COLOR.TextPrimary
	line.Text = ""
	line.ZIndex = 3
	line.Parent = bottom
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 30
	limit.MinTextSize = 12
	limit.Parent = line

	local caption = nil
	if preview then
		caption = Instance.new("TextLabel")
		caption.Name = "Preview"
		caption.BackgroundTransparency = 1
		caption.AnchorPoint = Vector2.new(0.5, 0.5)
		caption.Position = UDim2.fromScale(0.5, 0.5)
		caption.Size = UDim2.fromScale(0.9, 0.34)
		caption.Font = FONT.Body
		caption.TextScaled = true
		caption.TextColor3 = COLOR.TextDim
		caption.Text = string.format(
			"CUTSCENE PREVIEW  ·  %s REPLAYS  ·  STUDIO ONLY%s",
			DEBUG.PreviewReplayKey.Name,
			if standInMast then "  ·  NO FINALE BEACON IN THIS MAP: A STAND-IN MAST" else ""
		)
		caption.ZIndex = 3
		caption.Parent = top
		local small = Instance.new("UITextSizeConstraint")
		small.MaxTextSize = 15
		small.MinTextSize = 9
		small.Parent = caption
	end

	local black = Instance.new("Frame")
	black.Name = "Black"
	black.BorderSizePixel = 0
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 0
	black.Size = UDim2.fromScale(1, 1)
	black.ZIndex = 10
	black.Parent = gui
	cover(black)

	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, top = top, bottom = bottom, line = line, caption = caption, black = black }
end

--[[ Whether a screen can be lifted out of PlayerGui and put back safely: one of
     this game's own (every one is named FL_), whose owners hold it by reference
     and never look it up again. Not one with a script inside, which would stop
     when it left and start again from the top when it came back, nor one Roblox
     replaces on a respawn (ResetOnSpawn), which would come back as a second copy.
     Anybody else's screen is left exactly where it is: Roblox's own scripts find
     theirs by name and build a new one when it is missing (the prompts' screen
     does), and switching it off instead would take its Enabled from its owner. ]]
local function canLift(screen: ScreenGui): boolean
	local ok, safe = pcall(function()
		return string.sub(screen.Name, 1, 3) == "FL_"
			and not screen.ResetOnSpawn
			and screen:FindFirstChildWhichIsA("LuaSourceContainer", true) == nil
	end)
	return ok and safe == true
end

--[[
	Every other ScreenGui on this player's screen goes for the length of the
	cutscene: the orders card, the objective counters, the event banner, the
	hotbar and whatever is added later, not only the pieces that answer the
	overlay's cinematic switch.

	They are lifted out of PlayerGui into a folder on the player rather than
	switched off, so each screen's owner stays in charge of it. Whatever an
	owner does with Enabled in the meantime (the orders card going as the round
	ends, the vault's tracker emptying, the crosshair hiding for a downed
	player) is exactly what comes back. Switching them off and on again lost
	every off-switch an owner threw while its screen was already off, and
	forced the screen back on over whatever came next.

	For the whole flight, not only its first frame. A screen that is off as
	the cutscene starts, or is put into PlayerGui while it plays, is watched
	and lifted the moment its owner switches it on: the vault's clue tracker
	when the server gives it a line, say, or the orders card once a profile
	that was slow to load arrives. (The walrus clock and the spectate bar
	never come on in the flight: one follows the HUD and the other has a
	cinematic switch of its own.) Its owner goes on writing Enabled as ever;
	the screen just has nowhere to draw until the cutscene gives the screen
	back. (The panels that could open in the flight, which would take the
	cursor too, refuse to while a cutscene runs: the pause menu, settings, a
	generator's and the vault's.) The watches are on the run's trove, which
	restore() empties before anything is returned.

	None of this game's screens is found again by name, rebuilt by a respawn or
	measured while it is away: ScaleLayer works from the camera's viewport, and
	the AbsoluteSize readers (the HUD, the wave poster) answer the cinematic
	switch, which keeps them off for the whole flight, so they are never
	lifted. Roblox's own screens (the touch thumbstick's, say) stay where they
	are (see canLift), and so do this cutscene's own screen and the last one's
	fade back up.
]]
local function hideOtherScreens(state)
	state.heldScreens = {}
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local hold = Instance.new("Folder")
	hold.Name = "FL_CutsceneHeldScreens"
	hold.Parent = player
	state.screenHold = hold
	local own = state.screen and state.screen.gui
	--[[ Where each screen stood among PlayerGui's children as the cutscene
	     began, then the ones added during it in the order they came: the
	     order returnScreens puts them back in. ]]
	local rank: { [Instance]: number } = {}
	state.screenRank = rank
	local watched: { [Instance]: boolean } = {}

	local function liftable(screen: Instance): boolean
		return screen:IsA("ScreenGui")
			and screen ~= own
			-- fadeBackUp's screen, the last cutscene's way back from black.
			and screen.Name ~= "FL_CutsceneFade"
			-- Only what lies under `below`, for whoever sits at a bench and still wants the clock and PAUSED.
			and (state.below == nil or (screen :: ScreenGui).DisplayOrder < state.below)
			and canLift(screen)
	end
	local function lift(screen: Instance)
		if state.done or state.screenHold ~= hold or screen.Parent ~= playerGui then
			return
		end
		if not liftable(screen) or not (screen :: ScreenGui).Enabled then
			return
		end
		if pcall(function()
			screen.Parent = hold
		end) and not table.find(state.heldScreens, screen) then
			table.insert(state.heldScreens, screen)
		end
	end
	local function watch(screen: Instance)
		if watched[screen] then
			return
		end
		watched[screen] = true
		state.trove:connect(screen:GetPropertyChangedSignal("Enabled"), function()
			lift(screen)
		end)
	end

	local children = playerGui:GetChildren()
	for index, child in children do
		rank[child] = index
		if liftable(child) then
			if (child :: ScreenGui).Enabled then
				lift(child)
			else
				watch(child)
			end
		end
	end
	local arrivals = #children
	state.trove:connect(playerGui.ChildAdded, function(child: Instance)
		if state.done or not child:IsA("ScreenGui") or child == own then
			return
		end
		if not rank[child] then
			arrivals += 1
			rank[child] = arrivals
		end
		watch(child)
		--[[ Deferred: a parent is not changed again from inside the signal
		     that reported the last change, and an owner that parents its
		     screen and switches it on in one go has done both by then. ]]
		task.defer(lift, child)
	end)
end

--[[ Puts every lifted screen back into PlayerGui unless its owner has taken it
     somewhere else or destroyed it since: in the order the screens stood in
     PlayerGui as the cutscene began, however late in the flight each one was
     lifted, and the ones added during it after those, in the order they came.
     Two screens on one DisplayOrder draw in sibling order, so one switched on
     mid-flight must not come back over a screen it used to sit under. ]]
local function returnScreens(state)
	local hold = state.screenHold
	if not hold then
		return
	end
	state.screenHold = nil
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local rank = state.screenRank or {}
	table.sort(state.heldScreens, function(a, b)
		return (rank[a] or math.huge) < (rank[b] or math.huge)
	end)
	for _, screen in state.heldScreens do
		if playerGui and screen.Parent == hold then
			pcall(function()
				screen.Parent = playerGui
			end)
		end
	end
	if #hold:GetChildren() == 0 then
		hold:Destroy()
	end
end

-- ── boarding ────────────────────────────────────────────────────────────────

--[[ Roblox's own Animate clips, for a character whose Animate script has none
     to lend. A stand-in never runs Animate (every script is stripped from it),
     so it borrows the clips by id: the character's own where it has them,
     these where it does not. A copy takes no jump clip (its hops play none,
     and its arms reach up by its shoulders); your own avatar boarding as
     itself plays its jump as it reaches up from a high door's hang. ]]
local DEFAULT_CLIPS = table.freeze({
	R15 = table.freeze({ run = 913376220, walk = 913402848, jump = 507765000, sit = 2506281703 }),
	R6 = table.freeze({ run = 180426354, walk = 180426354, jump = 125750702, sit = 178130996 }),
})
--[[ The Animation each Animate role keeps its clip under. ]]
local CLIP_CHILD = table.freeze({ run = "RunAnim", walk = "WalkAnim", jump = "JumpAnim", sit = "SitAnim" })
--[[ CarryVisualService's hands mount. A stand-in carrying something holds it
     up the way the real character does, rather than swinging it at its side,
     and puts it away before its run ends (driveStandInNow, StowAhead). ]]
local HANDS_MOUNT = "FL_CarriedHands"
--[[ What every one of CarryVisualService's mounts is called by (the gun in
     the hands, the kit on the back), and the torch it hangs on a wielded gun. ]]
local CARRIED_PREFIX = "FL_Carried"
local GUN_TORCH = "FL_Torch"
--[[ The speed, studs a second, the run and walk clips are played at 1x for, so
     a stand-in's legs keep pace with how fast it is actually moving; and the
     share of the walk's pace a step round on the spot (a turn) plays at. ]]
local CLIP_PACE = 16
local TURN_PACE = 0.6

local function smoothstep(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function yawOf(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

local function turnToward(current: number, goal: number, dt: number, seconds: number): number
	local delta = (goal - current + math.pi) % (2 * math.pi) - math.pi
	return current + delta * (1 - math.exp(-dt / seconds))
end

--[[ The floor under a stand-in on the move: a short ray from just above where
     it is, so a roof or a walkway overhead is not taken for the ground. ]]
local function floorAt(position: Vector3, params: RaycastParams): number?
	local hit = Workspace:Raycast(position + UP * 2, -UP * 12, params)
	return if hit then hit.Position.Y else nil
end

--[[ What a copy keeps none of: anything that runs, sounds, glows, labels or
     pushes. Except the torch on a wielded gun: the real body's goes dark
     while it is hidden, so the beam runs to the door with the stand-in, as it
     does on every teammate's gun. ]]
local function strippedFromStandIn(instance: Instance): boolean
	return instance:IsA("LuaSourceContainer")
		or instance:IsA("Sound")
		or (instance:IsA("Light") and instance.Name ~= GUN_TORCH)
		or instance:IsA("ParticleEmitter")
		or instance:IsA("Trail")
		or instance:IsA("Beam")
		or instance:IsA("Fire")
		or instance:IsA("Smoke")
		or instance:IsA("Sparkles")
		or instance:IsA("Highlight")
		or instance:IsA("ForceField")
		or instance:IsA("BillboardGui")
		or instance:IsA("SurfaceGui")
		or instance:IsA("ProximityPrompt")
		or instance:IsA("ClickDetector")
		or instance:IsA("BodyMover")
end

local function fadeStandIn(standIn, alpha: number)
	for _, visual in standIn.visuals do
		if visual.Parent then
			visual.LocalTransparencyModifier = alpha
		end
	end
	-- A door sitter's outer arm, while its hop back hides it, stays hidden
	-- through whatever fades the rest of the body (driveStandInNow).
	if standIn.tuck then
		local hidden = math.max(alpha, standIn.tuck)
		for _, visual in standIn.tucked do
			if visual.Parent then
				visual.LocalTransparencyModifier = hidden
			end
		end
	end
	-- Its torch shines while any of it can be seen, and not from a body that cannot.
	for _, light in standIn.lights or {} do
		if light.Parent then
			light.Enabled = alpha < 1
		end
	end
end

--[[ The clips a stand-in borrows from `character`'s own Animate script, by
     role, with Roblox's defaults for `rig` (the build of the body that will
     play them) where it has none. The sit is always the rig's default: the
     previz's seated figure, the seats' spacing and the door sitters' legs
     hanging over the side are all fitted to it, and an animation pack's sit
     (floating, cross-legged) would fold the legs into the sill or the next
     seat. The run and the walk stay the player's own. ]]
local function clipsOf(character: Model, rig: string): { [string]: any }
	local defaults = DEFAULT_CLIPS[rig] or DEFAULT_CLIPS.R15
	local animate = character:FindFirstChild("Animate")
	local clips = {}
	for role, child in CLIP_CHILD do
		local holder = animate and animate:FindFirstChild(role)
		local animation = holder
			and (holder:FindFirstChild(child) or holder:FindFirstChildWhichIsA("Animation"))
		clips[role] = if animation
				and animation:IsA("Animation")
				and animation.AnimationId ~= ""
			then animation.AnimationId
			else defaults[role]
	end
	clips.sit = defaults.sit
	return clips
end

--[[ A straight copy of `character`. A player's character is built
     non-archivable, and Clone() silently leaves out whatever is — a missing
     root or Humanoid is a copy that cannot stand — so the model AND
     everything in it is made archivable for the moment of the copy, and put
     back straight after. ]]
local function copyCharacter(character: Model): (Model?, string?)
	local changed = {}
	local function allow(instance: Instance)
		-- Guarded one by one: an engine-owned object inside a character may
		-- refuse, and one refusal must not lose the whole copy.
		if not instance.Archivable and pcall(function()
			instance.Archivable = true
		end) then
			table.insert(changed, instance)
		end
	end
	allow(character)
	for _, descendant in character:GetDescendants() do
		allow(descendant)
	end
	local ok, copy = pcall(character.Clone, character)
	for _, instance in changed do
		pcall(function()
			instance.Archivable = false
		end)
	end
	if not ok then
		return nil, "Clone failed: " .. tostring(copy)
	end
	if not copy then
		return nil, "Clone returned nothing"
	end
	return copy, nil
end

--[[ A fresh body built from `character`'s avatar description: the second way,
     for a character that would not copy. Yields while the avatar loads. ]]
local function bodyFromDescription(character: Model): (Model?, string?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil, "no Humanoid to read an avatar from"
	end
	local okDescription, description = pcall(humanoid.GetAppliedDescription, humanoid)
	if not okDescription or not description then
		return nil, "GetAppliedDescription: " .. tostring(description)
	end
	local okBody, body = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, humanoid.RigType)
	end)
	if not okBody or not body then
		return nil, "CreateHumanoidModelFromDescription: " .. tostring(body)
	end
	return body, nil
end

--[[
	Turns a copy of a boarder's character into their stand-in: scripts and
	effects stripped, root anchored so it goes exactly where it is put and
	nothing about it reaches the server, parked out of sight under the camera
	with its own clips loaded, its shoulders found (for its arms to reach up
	at a high door, and a door sitter's outer arm to fold in) and its arms'
	parts (for that arm to hide through the hop back). It runs to
	the door, puts its gun away, hops in through the door, steps to a seat
	and sits; the real character is never moved, only hidden while its
	stand-in is out, and handed back as it was.

	Its joints are of whichever kind Roblox built the avatar on: an R15 one's
	are AnimationConstraints under the Avatar Joint Upgrade, an R6 one's
	Motor6Ds. StandInJoints finds, counts and turns either; nothing here may
	ask for a Motor6D, or write a C0, and miss everybody on the other.

	Nil and the reason when the copy is not a body that can stand (no root,
	no Humanoid, or in pieces), and the copy is destroyed.
]]
local function prepareStandIn(copy: Model, character: Model, camera: Camera)
	-- Required here, not at the top, whose locals are at their limit.
	local StandInJoints = require(script.Parent.StandInJoints)
	local root = copy:FindFirstChild("HumanoidRootPart")
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart")) then
		copy:Destroy()
		return nil, "the copy has no HumanoidRootPart"
	end
	if not humanoid then
		copy:Destroy()
		return nil, "the copy has no Humanoid"
	end
	--[[ Fewer than four joints is not a body that can stand. Said with every
	     joint that was found, and what the avatar it was made from has: a copy
	     that lost them, one whose joints are switched off and an avatar with
	     none (or with some newer kind) are three different faults. ]]
	local working = #StandInJoints.find(copy)
	if working < 4 then
		local reason = string.format(
			"the copy has only %d working joints of the 4 a body needs: found %s; the avatar itself %s",
			working,
			StandInJoints.describe(copy, true),
			-- (Somebody who left while a second body was built has none to count.)
			if character.Parent then "has " .. StandInJoints.describe(character) else "is gone"
		)
		copy:Destroy()
		return nil, reason
	end
	--[[ By the copy's own parts, never the avatar's: a second body is built
	     off the frame, and by then the avatar can be gone (somebody left) or
	     still without its limbs on this screen. One with none to tell by
	     reads R6, whose clips move nothing on an R15 copy. ]]
	local rig = AnimationConfig.rigOf(copy)
	local clips = clipsOf(character, rig)
	if copy:FindFirstChild(HANDS_MOUNT) then
		clips.hold = AnimationConfig.SurvivorHold[rig]
	end
	local realRoot = character:FindFirstChild("HumanoidRootPart")
	if realRoot and realRoot:IsA("BasePart") then
		pcall(copy.PivotTo, copy, realRoot.CFrame)
	end

	local visuals, lights = {}, {}
	for _, descendant in copy:GetDescendants() do
		if strippedFromStandIn(descendant) then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = descendant == root
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Massless = true
			descendant.LocalTransparencyModifier = 1
			table.insert(visuals, descendant)
		elseif descendant:IsA("Decal") then
			descendant.LocalTransparencyModifier = 1
			table.insert(visuals, descendant)
		elseif descendant:IsA("Light") then
			--[[ The gun's torch, off while the copy waits out of sight where the
			     real body stands, and lit with it when its run starts. Lit then
			     whatever the original's was: your own is switched off for you
			     alone in first person, and here you are seen from outside. ]]
			descendant.Enabled = false
			table.insert(lights, descendant)
		end
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	pcall(function()
		humanoid.EvaluateStateMachine = false
	end)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	copy.Name = "FL_StandIn"
	-- Out of sight until its run starts, but in the world so its clips load now.
	copy.Parent = camera

	local tracks = {}
	local function load(role: string, looped: boolean, priority: string)
		local id = clips[role]
		local track = if id then AnimationCache.load(animator, id) else nil
		if track then
			track.Looped = looped
			pcall(function()
				track.Priority = (Enum.AnimationPriority :: any)[priority]
			end)
			tracks[role] = track
		end
	end
	-- No jump clip: a hop plays none, its arms hanging (driveStandInNow).
	clips.jump = nil
	load("run", true, "Movement")
	load("walk", true, "Movement")
	load("sit", true, "Action")
	load("hold", true, "Action2")

	--[[ The shoulders, for the arms to reach up at a high door and for a
	     door sitter's outer arm to fold in (driveStandInNow): each arm's
	     joint to the torso (R15's upper arms, R6's arms), as it rests, the
	     top of the arm in the torso's frame, which a reach turns it about,
	     its side (1 right) and whether its sit holds it out level (R6's).
	     Turned by `joints`, which goes with the copy (adoptStandIn). ]]
	local joints = StandInJoints.new(copy)
	local shoulders = {}
	for _, joint in joints.list do
		local arm = joint.part1
		local side = if arm.Name == "RightUpperArm" or arm.Name == "Right Arm"
			then 1
			elseif arm.Name == "LeftUpperArm" or arm.Name == "Left Arm" then -1
			else nil
		if side then
			local rest = joint.c0 * joint.c1:Inverse()
			table.insert(shoulders, {
				joint = joint,
				pivot = rest:PointToWorldSpace(Vector3.new(0, arm.Size.Y / 2, 0)),
				side = side,
				level = arm.Name == "Right Arm" or arm.Name == "Left Arm",
			})
		end
	end

	--[[ Each arm's parts by side (1 right): R15's upper arm, lower arm and
	     hand, R6's arm, with any decal on them and every part of an
	     accessory or a tool welded to one (a watch, a glove, a sword in the
	     hand), each of them among `visuals`. A door sitter hides its outer
	     arm while its hop back carries it in through the hull
	     (driveStandInNow). ]]
	local armSides = {
		RightUpperArm = 1,
		RightLowerArm = 1,
		RightHand = 1,
		["Right Arm"] = 1,
		LeftUpperArm = -1,
		LeftLowerArm = -1,
		LeftHand = -1,
		["Left Arm"] = -1,
	}
	local arms, sideOf, worn = { [1] = {}, [-1] = {} }, {}, {}
	for _, part in copy:GetChildren() do
		local side = armSides[part.Name]
		if side and part:IsA("BasePart") then
			sideOf[part] = side
			table.insert(arms[side], part)
			for _, decal in part:GetDescendants() do
				if decal:IsA("Decal") then
					table.insert(arms[side], decal)
				end
			end
		end
	end
	local function wear(arm: Instance?, other: Instance?)
		local side = if arm then sideOf[arm] else nil
		local held = if side and other
			then other:FindFirstAncestorWhichIsA("Accoutrement") or other:FindFirstAncestorWhichIsA("Tool")
			else nil
		if held and not worn[held] then
			worn[held] = true
			for _, piece in held:GetDescendants() do
				if piece:IsA("BasePart") or piece:IsA("Decal") then
					table.insert(arms[side], piece)
				end
			end
		end
	end
	for _, joint in copy:GetDescendants() do
		if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
			wear(joint.Part0, joint.Part1)
			wear(joint.Part1, joint.Part0)
		elseif joint:IsA("RigidConstraint") or joint:IsA("AnimationConstraint") then
			local a = if joint.Attachment0 then joint.Attachment0.Parent else nil
			local b = if joint.Attachment1 then joint.Attachment1.Parent else nil
			wear(a, b)
			wear(b, a)
		end
	end

	--[[ The knees (R15's; an R6 leg bends only at the hip, so its hips) and
	     the neck, for a door sitter's last shot (driveStandInNow): each
	     joint, its side (1 right, -1 left, 0 the neck) and whether it only
	     lifts: an R6 leg, which sits straight out along the seat, resting on
	     the sill under it. ]]
	local limbs = {}
	for _, joint in joints.list do
		local part = joint.part1
		local side = if part.Name == "RightLowerLeg" or part.Name == "Right Leg"
			then 1
			elseif part.Name == "LeftLowerLeg" or part.Name == "Left Leg" then -1
			elseif part.Name == "Head" then 0
			else nil
		if side then
			table.insert(limbs, {
				joint = joint,
				side = side,
				lifts = part.Name == "Right Leg" or part.Name == "Left Leg",
			})
		end
	end

	return {
		model = copy,
		root = root,
		clips = clips,
		tracks = tracks,
		visuals = visuals,
		lights = lights,
		joints = joints,
		shoulders = shoulders,
		arms = arms,
		limbs = limbs,
		pose = nil,
		-- The root's height above the floor standing, and above a seat sitting.
		height = if rig == "R6" then 2 + root.Size.Y / 2 else humanoid.HipHeight + root.Size.Y / 2,
		seatHeight = root.Size.Y / 2 + 0.5,
	}
end

--[[ A stand-in for one boarder, the quick way: a copy of their character,
     made now. Nil and the reason when the character is not standing up (dead,
     or in pieces) or will not copy. ]]
local function makeStandIn(character: Model, camera: Camera)
	local realRoot = character:FindFirstChild("HumanoidRootPart")
	local realHumanoid = character:FindFirstChildOfClass("Humanoid")
	if not (realRoot and realRoot:IsA("BasePart") and realHumanoid) then
		return nil, "the character has no HumanoidRootPart or Humanoid"
	end
	if realHumanoid.Health <= 0 then
		return nil, "the character is dead"
	end
	local copy, reason = copyCharacter(character)
	if not copy then
		return nil, reason
	end
	return prepareStandIn(copy, character, camera)
end

--[[ Plays one clip, letting go of the last, the one fading into the other
     over 0.15 s (cutscene_previz weighs a sit's knees coming up over that:
     SIT_FADE); the hold pose, if any, stays until the stow before the door
     stops it (driveStandInNow). ]]
local function setPose(standIn, role: string, speed: number?)
	local tracks = standIn.tracks
	local key = if tracks[role] then role elseif role == "walk" then "run" else role
	local track = tracks[key]
	if standIn.pose ~= key then
		for name, other in tracks do
			if name ~= key and name ~= "hold" and other.IsPlaying then
				other:Stop(0.15)
			end
		end
		if track then
			track:Play(0.15, 1, speed or 1)
		end
		standIn.pose = key
	elseif track and speed then
		track:AdjustSpeed(speed)
	end
end

--[[ Whether `light` hangs off one of CarryVisualService's mounts on
     `character` (in practice the torch on the gun in its hands). ]]
local function onCarried(light: Instance, character: Model): boolean
	local parent = light.Parent
	while parent and parent ~= character do
		if string.sub(parent.Name, 1, #CARRIED_PREFIX) == CARRIED_PREFIX then
			return true
		end
		parent = parent.Parent
	end
	return false
end

--[[
	Shows or hides a real character on this screen alone, with its lights.

	Transparency leaves a light shining, so a hidden body takes its lights
	with it: every teammate's gun has a torch, and hidden for its stand-in's
	run it would leave a beam standing where the body is, aimed by nobody.
	Your own body, shown beside the camera, gets its gun's torch back for the
	same reason it gets its gun back: in first person both are switched off
	for you alone (ViewmodelController stands down for the length of the
	cutscene), and here you are seen from outside, as everybody else sees you.

	Every light touched is written down the first time and put back by
	restore().
]]
local function setCharacterFade(state, character: Model, alpha: number)
	local mine = character == player.Character
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") or descendant:IsA("Decal") then
			descendant.LocalTransparencyModifier = alpha
			state.touched[descendant] = true
		elseif descendant:IsA("Light") or descendant:IsA("SurfaceGui") then -- (the name on a gun)
			local wanted = nil
			if alpha >= 1 then
				wanted = false
			elseif mine and alpha <= 0 and onCarried(descendant, character) then
				wanted = true
			elseif not mine and state.lights[descendant] ~= nil then
				-- Somebody else's, seen again (out of the lens): as it was.
				wanted = state.lights[descendant]
			end
			if wanted ~= nil and descendant.Enabled ~= wanted then
				if state.lights[descendant] == nil then
					state.lights[descendant] = descendant.Enabled
				end
				descendant.Enabled = wanted
			end
		end
	end
end

--[[ The lens never looks out from inside anybody: a body whose nearest part
     comes within LENS_FADE_NEAR of the camera is wholly faded, and from
     LENS_FADE_FAR it fades out as it comes nearer. The runs keep LensClear
     from the Boarding camera, so this is for a teammate who stands where it
     stands, or a way that could not bend round it. ]]
local LENS_FADE_NEAR = 0.5
local LENS_FADE_FAR = 1.5
local LENS_REACH = 5 -- a body whose root is further from the camera is not looked at part by part

--[[ How far `model` is faded for the camera being at `eye` (see
     LENS_FADE_NEAR): by how near the nearest of its parts that can be seen
     comes to it. ]]
local function lensFade(model: Model?, root: BasePart?, eye: Vector3?): number
	if not (model and root and eye) or (root.Position - eye).Magnitude > LENS_REACH then
		return 0
	end
	local gap = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local here = part.CFrame:PointToObjectSpace(eye)
			local half = part.Size / 2
			local dx = math.max(math.abs(here.X) - half.X, 0)
			local dy = math.max(math.abs(here.Y) - half.Y, 0)
			local dz = math.max(math.abs(here.Z) - half.Z, 0)
			gap = math.min(gap, math.sqrt(dx * dx + dy * dy + dz * dz))
		end
	end
	return math.clamp((LENS_FADE_FAR - gap) / (LENS_FADE_FAR - LENS_FADE_NEAR), 0, 1)
end

--[[ Two standing places in the aisle for the seventh and eighth of a team
     (past the six seats), one behind the other on the two ways in
     (DoorLaneIn either side of the door's middle), each STANDING[1] in from
     where the hop lands, facing in the way they walk there, so they stand
     without a turn: the deeper first, on the door's aft side. Clear at rest
     of the walls, every sitter and each other (a turn in the aisle would
     swing an arm into someone). CutsceneTimeline.boardingPlan keeps only
     those clear of every seat's sitter, so a supplied helicopter with no
     room for them fades its extra boarders instead (the last resort). ]]
local STANDING = { { 1.65, 1 }, { 0.55, -1 } }

local function extraPlaces(parts): { CFrame }
	local places = {}
	if not (parts.cabinRest and parts.cabinSize) then
		return places
	end
	local door = parts.doorRest or Vector3.new(-4, 0, 0)
	for _, offset in STANDING do
		local spot =
			Vector3.new(door.X + CUT.HopLandIn + offset[1], door.Y + 0.1, door.Z + offset[2] * CUT.DoorLaneIn)
		table.insert(places, CFrame.new(spot) * CFrame.Angles(0, math.rad(-90), 0))
	end
	return places
end

--[[ The ground outside the open door, on the line the hops leave from
     (HopTakeOff out from the Door marker): a short ray down from over it,
     kept between half a stud under the cabin's floor and DoorRiseMax under
     it, the most the boarding is timed for (a climb could reach further,
     CutsceneTimeline.climbReach, but the last of a team of eight would
     still be climbing at the dust-off). Nil where there is no ground
     there: the landing zone's height stands in for it. ]]
local function doorFloorOf(state): number?
	local parked = CutsceneTimeline.parked(state.frame)
	local rest = state.parts.doorRest or Vector3.new(-4, 0, 0)
	local take = parked:PointToWorldSpace(rest - Vector3.new(CUT.HopTakeOff, 0, 0))
	local floorTop = parked:PointToWorldSpace(rest + Vector3.new(0, 0.1, 0)).Y
	local hit = Workspace:Raycast(take + UP * 2, -UP * 40, state.params)
	if not hit then
		return nil
	end
	local deepest = math.min(CUT.DoorRiseMax, CutsceneTimeline.climbReach())
	return math.clamp(hit.Position.Y, floorTop - deepest, floorTop - 0.5)
end

--[[ The airframe seen from above, in its own frame ({x0, x1, z0, z1}, about
     the pivot): every part of it that can be seen, the rotors and their blur
     left out. The runs to the door keep FootClear round it
     (CutsceneTimeline.routeRun). Nil for a model with no such part. ]]
local function footprintOf(state): { number }?
	local model, parts = state.model, state.parts
	if not model then
		return nil
	end
	local pivot = model:GetPivot()
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if
			part:IsA("BasePart")
			and part.Transparency < 0.99
			and part ~= parts.blur
			and not (parts.mainRotor and part:IsDescendantOf(parts.mainRotor))
			and not (parts.tailRotor and part:IsDescendantOf(parts.tailRotor))
		then
			local cf = pivot:ToObjectSpace(part.CFrame)
			local half = part.Size / 2
			local ex = math.abs(cf.XVector.X) * half.X
				+ math.abs(cf.YVector.X) * half.Y
				+ math.abs(cf.ZVector.X) * half.Z
			local ez = math.abs(cf.XVector.Z) * half.X
				+ math.abs(cf.YVector.Z) * half.Y
				+ math.abs(cf.ZVector.Z) * half.Z
			x0, x1 = math.min(x0, cf.X - ex), math.max(x1, cf.X + ex)
			z0, z1 = math.min(z0, cf.Z - ez), math.max(z1, cf.Z + ez)
		end
	end
	return if x0 <= x1 then { x0, x1, z0, z1 } else nil
end

--[[ Where everybody boarding goes, the way there and when
     (CutsceneTimeline.boardingPlan), for a team standing at `spots` (you
     last), from this helicopter's parts and the ground at its door; and who
     takes which place (CutsceneTimeline.boardOrder: for each place in turn,
     the index in `spots` of who takes it). And what the runs keep round
     (CutsceneTimeline.routeRun): the airframe's footprint (footprintOf), and
     the radio mast's foot (state.mastFootprint, from mastFootprint): every
     part of the mast resolveBeacon climbed (what its top light stands on,
     structureOf; else the map's Finale Beacon; else the stand-in mast
     buildStandInMast put up) that a running body would meet there, between
     a step and a head over the ground at its foot and within a reach of its
     axis (BAND: further for a part that stands on the ground, the leg of a
     wide lattice tower, a hut against it), seen from above as {cf, rect}: a
     box {x0, x1, z0, z1} in a frame at the foot turned as the mast is; nil
     where there are none, and the runs keep MastRunRadius round its axis
     instead. ]]
local function planBoarding(state, spots: { Vector3 }): ({ any }, { number })
	local parts = state.parts
	local frame = state.frame
	frame.doorFloor = doorFloorOf(state)
	-- (Of the parts, where it flies as meshes: play() has read it before it dressed them.)
	state.footprint = state.footprint or footprintOf(state)
	local function mastFootprint()
		-- Studs over the foot a body meets a part between, and how far out:
		-- that far for a part standing on the ground (its lowest corner no
		-- higher than the band's foot), the first far for any other.
		local BAND = { 1.5, 6, 8, 16 }
		local foot: Vector3? = frame.beaconFoot
		if not foot then
			return nil
		end
		local roots: { Instance } = {}
		local light = lightAt(frame.beacon)
		local finale = if light then nil else findFinaleBeacon()
		local camera = Workspace.CurrentCamera
		if light then
			roots = structureOf(light)
		elseif finale then
			roots = { finale }
		elseif state.standInMast and camera and camera:FindFirstChild("FL_StandInMast") then
			roots = { camera:FindFirstChild("FL_StandInMast") :: Instance }
		end
		local turn = CFrame.new()
		if roots[1] and roots[1]:IsA("PVInstance") then
			local look = (roots[1] :: any):GetPivot().LookVector
			if Vector3.new(look.X, 0, look.Z).Magnitude > 1e-3 then
				turn = CFrame.lookAt(Vector3.zero, Vector3.new(look.X, 0, look.Z))
			end
		end
		local cf = CFrame.new(foot) * turn
		local low, high = foot.Y + BAND[1], foot.Y + BAND[2]
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, root in roots do
			for _, part in partsOf(root) do
				if part.Transparency < INVISIBLE then
					-- Where the box is between low and high: its corners there, and
					-- where its edges cross them; from above, in the mast's frame.
					local half = part.Size / 2
					local corners = {}
					for _, sx in { -1, 1 } do
						for _, sy in { -1, 1 } do
							for _, sz in { -1, 1 } do
								table.insert(
									corners,
									part.CFrame:PointToWorldSpace(
										Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)
									)
								)
							end
						end
					end
					local points = {}
					local bottom = math.huge
					for i, a in corners do
						bottom = math.min(bottom, a.Y)
						if a.Y >= low and a.Y <= high then
							table.insert(points, a)
						end
						for _, bit in { 1, 2, 4 } do
							local b = corners[bit32.bxor(i - 1, bit) + 1]
							if bit32.band(i - 1, bit) == 0 then
								for _, y in { low, high } do
									if (a.Y - y) * (b.Y - y) < 0 then
										table.insert(points, a:Lerp(b, (y - a.Y) / (b.Y - a.Y)))
									end
								end
							end
						end
					end
					local px0, px1, pz0, pz1 = math.huge, -math.huge, math.huge, -math.huge
					for _, point in points do
						local at = cf:PointToObjectSpace(point)
						px0, px1 = math.min(px0, at.X), math.max(px1, at.X)
						pz0, pz1 = math.min(pz0, at.Z), math.max(pz1, at.Z)
					end
					local reach = if bottom <= low then BAND[4] else BAND[3]
					px0, px1 = math.max(px0, -reach), math.min(px1, reach)
					pz0, pz1 = math.max(pz0, -reach), math.min(pz1, reach)
					if px0 <= px1 and pz0 <= pz1 then
						x0, x1 = math.min(x0, px0), math.max(x1, px1)
						z0, z1 = math.min(z0, pz0), math.max(z1, pz1)
					end
				end
			end
		end
		return if x0 <= x1 then { cf = cf, rect = { x0, x1, z0, z1 } } else nil
	end
	local found, mast = pcall(mastFootprint)
	state.mastFootprint = if found then mast else nil
	if not found then
		warnOnce(
			"mastFootprint",
			"the radio mast's foot could not be read, the runs keep a radius round it: " .. tostring(mast)
		)
	end
	local spec = {
		doorRest = parts.doorRest or Vector3.new(-4, 0, 0),
		seats = parts.seats,
		extras = extraPlaces(parts),
		cabin = parts.cabinRest,
		cabinSize = parts.cabinSize,
		floor = CutsceneTimeline.doorGround(frame).Y - CutsceneTimeline.parked(frame).Y,
		count = #spots,
	}
	local order = CutsceneTimeline.boardOrder(spec, CutsceneTimeline.parked(frame), spots)
	return CutsceneTimeline.boardingPlan(spec), order
end

--[[ Where a boarder is now: their real character's root, or their
     stand-in's (your own body, boarding as itself, is both). ]]
local function livePosition(boarder): Vector3?
	local realRoot = boarder.model and boarder.model:FindFirstChild("HumanoidRootPart")
	if realRoot and realRoot:IsA("BasePart") then
		return realRoot.Position
	end
	return if boarder.standIn then boarder.standIn.root.Position else nil
end

--[[ Where everybody else still standing where they were at `t` is (their
     run not started, or no stand-in and not yet at the door): a run bends
     round them (PassClear). ]]
local function waitingSpots(state, boarder, t: number): { Vector3 }
	local spots = {}
	for _, other in state.boarders do
		local waiting = if other.standIn then not other.started and t < other.runFrom else t < other.at
		if other ~= boarder and waiting and other.model and other.model.Parent then
			local spot = livePosition(other)
			if spot then
				table.insert(spots, spot)
			end
		end
	end
	return spots
end

--[[ The runs under way at `t` but `boarder`'s own, {path, from, seconds}
     each, and whose they are: a run keeps clear of them
     (CutsceneTimeline.routeRun). ]]
local function runsUnderWay(state, boarder, t: number): ({ { any } }, { number })
	local runs, whose = {}, {}
	for _, other in state.boarders do
		if
			other ~= boarder
			and other.started
			and not other.failed
			and other.runTime
			and t >= other.runFrom
			and t < other.at
		then
			table.insert(runs, { other.path, other.runFrom, other.runTime })
			table.insert(whose, other.index)
		end
	end
	return runs, whose
end

-- Seconds before the soonest a run could start that it is planned again from.
local RUN_AHEAD = 0.1
-- Studs the ins of a run's plan are told apart to (planRun's key): a body
-- standing still but drifting a hair (physics, replication) is not planned
-- again every frame.
local RUN_KEY = 0.01

--[[ The run, planned again until it starts (each frame the boarding's
     Heartbeat asks): from where the boarder is now, no further than
     RunFromMax from where they hop in, the one way there along the ground
     (CutsceneTimeline.routeRun): round the airframe and the radio mast's
     foot (planBoarding's mastFootprint), bent round everybody still standing
     where they were at `t` (waitingSpots), the Boarding lens and the runs
     under way (runsUnderWay), in the time left from `t`; and when it has to
     start to get there at their time, the bends included, so no run is timed
     for a shorter way than it takes. Someone who moves while they wait still
     arrives on time: their run starts sooner, or later. The same ins (to
     RUN_KEY of a stud) give the same way, so it is worked out again only
     when they change from the last.
     And round the props on the way, the map's own: each leg but the square
     approach is swept for what a body would run into (sweep), and each part
     met that it could not step onto is kept ObstacleClear round, its box
     seen from above (routeRun's `props`), and the way found again: twice at
     most in a frame (anything the last way meets is gone round in the
     next), ObstacleMax at most for one run, each kept for the rest of its
     plans (boarder.props). A sweep that fails leaves the way as it is. ]]
local function planRun(state, boarder, t: number)
	local plan = boarder.plan
	local take = CutsceneTimeline.parked(state.frame):PointToWorldSpace(plan.takeOff)
	local live = livePosition(boarder)
	local from = live or take
	local away = Vector3.new(from.X - take.X, 0, from.Z - take.Z)
	if away.Magnitude > CUT.RunFromMax then
		local near = take + away.Unit * CUT.RunFromMax
		from = Vector3.new(near.X, from.Y, near.Z)
	end
	local spots = waitingSpots(state, boarder, t)
	local runs, whose = runsUnderWay(state, boarder, t)
	local function told(point: Vector3): string
		return string.format(
			"%d %d %d",
			math.floor(point.X / RUN_KEY + 0.5),
			math.floor(point.Y / RUN_KEY + 0.5),
			math.floor(point.Z / RUN_KEY + 0.5)
		)
	end
	local key = { told(from) }
	for _, spot in spots do
		table.insert(key, told(spot))
	end
	for _, index in whose do
		table.insert(key, "#" .. index)
	end
	local props = boarder.props or {}
	boarder.props = props
	-- Swept for props only from the soonest the run could start on (RunLongest
	-- before its time): what its way met long before then is no help.
	local sweeping = t >= boarder.at - CUT.RunLongest - RUN_AHEAD
	local signature = table.concat(key, "|") .. (if sweeping then "+" else "-")
	if boarder.runKey ~= signature .. #props then
		state.propBoxes = state.propBoxes or {}
		local boxes = state.propBoxes
		--[[ A part's box seen from above, {cf, rect}: turned about the
		     vertical as its most level side lies, round all its corners;
		     false for one wider than ObstacleSpan (the ground, a building:
		     never a prop). Worked out once a boarding. ]]
		local function boxOf(part: BasePart)
			if boxes[part] == nil then
				local cf, half = part.CFrame, part.Size / 2
				local side = if math.abs(cf.LookVector.Y) > 0.7 then cf.RightVector else cf.LookVector
				local turned = CFrame.new(cf.Position)
					* CFrame.lookAt(Vector3.zero, Vector3.new(side.X, 0, side.Z))
				local rel = turned:ToObjectSpace(cf)
				local ex = math.abs(rel.XVector.X) * half.X
					+ math.abs(rel.YVector.X) * half.Y
					+ math.abs(rel.ZVector.X) * half.Z
				local ez = math.abs(rel.XVector.Z) * half.X
					+ math.abs(rel.YVector.Z) * half.Y
					+ math.abs(rel.ZVector.Z) * half.Z
				boxes[part] = if 2 * math.max(ex, ez) > CUT.ObstacleSpan
					then false
					else { cf = turned, rect = { rel.X - ex, rel.X + ex, rel.Z - ez, rel.Z + ez } }
			end
			return boxes[part]
		end
		--[[ The parts each leg of `path` but the last (the square approach)
		     would run into and could not step onto, not yet among `props`:
		     a Blockcast ObstacleWidth across, 1.5 tall and 1 deep, along the
		     leg at ObstacleKnee and at ObstacleChest over the floor where the
		     run starts, and then a ray along its middle (a Blockcast sees
		     nothing it starts in, so a prop right beside where the run starts,
		     somebody's cover, is the ray's to see); the map seen as the
		     cutscene's rays see it but for what can be walked through
		     (CanCollide off); a part met counts
		     where the top of its box over that point stands more than
		     ObstacleStep over the floor just short of it (a crate or a car;
		     not a step of a stair, a kerb or a slope, which the run climbs as
		     it follows the floor). The casts look past what is kept round
		     already and past a step (three casts at most each way), so
		     neither hides a prop behind it; Terrain, or a part wider than
		     ObstacleSpan, is the ground or a building, and ends the look. ]]
		local function sweep(path: { Vector3 }): { BasePart }
			local past = table.clone(props) -- what the casts look past
			local params: RaycastParams? = nil
			local ground = floorAt(from, state.params) or (from.Y - (boarder.height or 3))
			local found = {}
			for index = 1, #path - 2 do
				local a, b = path[index], path[index + 1]
				local leg = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
				if leg.Magnitude > 0.05 then
					local along = leg.Unit
					for _, height in { CUT.ObstacleKnee, CUT.ObstacleChest } do
						-- From a stud short of the leg's start: a Blockcast sees nothing
						-- it starts in, and a corner of the way can sit right by a prop.
						local start = Vector3.new(a.X, ground + height, a.Z) - along
						for _, wide in { true, false } do -- the block, then the ray
							for _ = 1, 3 do
								if not params then
									params = RaycastParams.new()
									params.FilterType = Enum.RaycastFilterType.Exclude
									local skip = table.clone(state.params.FilterDescendantsInstances)
									for _, part in past do
										table.insert(skip, part)
									end
									params.FilterDescendantsInstances = skip
									params.IgnoreWater = true
									params.RespectCanCollide = true
								end
								local hit = if wide
									then Workspace:Blockcast(
										CFrame.lookAt(start, start + along),
										Vector3.new(CUT.ObstacleWidth, 1.5, 1),
										leg + along,
										params
									)
									else Workspace:Raycast(start, leg + along, params)
								local part = hit and hit.Instance
								if
									not part
									or not part:IsA("BasePart")
									or part:IsA("Terrain")
									or not boxOf(part)
								then
									break
								end
								-- The top of its box straight over where it was met, else its top.
								local cf, half = part.CFrame, part.Size / 2
								local o = cf:PointToObjectSpace(hit.Position + along * 0.05)
								local u = cf:VectorToObjectSpace(UP)
								local lo, hi = -math.huge, math.huge
								for _, axis in
									{ { o.X, u.X, half.X }, { o.Y, u.Y, half.Y }, { o.Z, u.Z, half.Z } }
								do
									if math.abs(axis[2]) < 1e-9 then
										if math.abs(axis[1]) > axis[3] then
											lo, hi = math.huge, -math.huge
										end
									else
										local y0, y1 =
											(-axis[3] - axis[1]) / axis[2], (axis[3] - axis[1]) / axis[2]
										lo, hi =
											math.max(lo, math.min(y0, y1)), math.min(hi, math.max(y0, y1))
									end
								end
								local top = if lo <= hi
									then hit.Position.Y + hi
									else cf.Position.Y + math.abs(cf.XVector.Y) * half.X + math.abs(
										cf.YVector.Y
									) * half.Y + math.abs(cf.ZVector.Y) * half.Z
								local short = hit.Position - along * 0.5
								local under = Workspace:Raycast(
									Vector3.new(short.X, ground + height, short.Z),
									-UP * (height + 4),
									state.params
								)
								local floor = if under then under.Position.Y else ground
								table.insert(past, part)
								params = nil
								if top - floor > CUT.ObstacleStep then
									table.insert(found, part)
									break
								end
							end
						end
					end
				end
			end
			return found
		end
		local function route(): { Vector3 }
			local kept = {}
			for _, part in props do
				table.insert(kept, boxOf(part))
			end
			return CutsceneTimeline.routeRun(
				state.frame,
				state.footprint,
				state.mastFootprint,
				from,
				take,
				spots,
				runs,
				boarder.at,
				t,
				kept
			)
		end
		local path = route()
		local settled = true
		for pass = 1, (if sweeping then 3 else 0) do
			local swept, found = pcall(sweep, path)
			if not swept then
				warnOnce(
					"boardingProps",
					"a run's way could not be swept for props, it may run through one: " .. tostring(found)
				)
				break
			end
			local added = false
			for _, part in found do
				if #props < CUT.ObstacleMax then
					table.insert(props, part)
					added = true
				end
			end
			if not added then
				break
			end
			if pass == 3 then
				settled = false -- met, not yet gone round: the next frame's plan does
				break
			end
			path = route()
		end
		boarder.runKey = if settled then signature .. #props else nil
		boarder.planLive = live -- where the body stood for it (the Heartbeat's watch)
		boarder.runFrom = CutsceneTimeline.runPlan(CutsceneTimeline.pathLength(path), boarder.at)
		boarder.path = path
		boarder.take = take
	end
end

--[[ Takes on a stand-in for a boarder whose way in is already planned
     (boarder.plan, from planBoarding): its own height standing and sitting,
     and when its run starts from where the boarder stands now. `_seat` is
     the place's CFrame, kept for the callers. ]]
local function planBoarder(state, boarder, standIn, _seat: CFrame?)
	boarder.height = standIn.height
	boarder.seatHeight = standIn.seatHeight
	planRun(state, boarder, serverNow() - state.startedAt)
end

--[[
	The last resort, for your own avatar only: when it would not copy either
	way, your real character boards. It is yours to move, so it is anchored,
	kept from turning by itself and walked the same path a stand-in is,
	playing its own clips at Action priority over the Animate script still
	running in it; restore() stops them, lets it go and puts it back exactly
	where it stood when its run began (startRun writes that down as it takes
	hold of it). Nothing is written down here: a body that turns out to be
	too late to board is never touched, and must not be put back anywhere.
]]
local function realStandIn(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not (root and root:IsA("BasePart") and humanoid and animator) then
		return nil
	end
	local rig = AnimationConfig.rigOf(character)
	local clips = clipsOf(character, rig)
	local tracks = {}
	for role, looped in { run = true, walk = true, jump = false, sit = true } do
		local id = clips[role]
		local track = if id then AnimationCache.load(animator, id) else nil
		if track then
			track.Looped = looped
			pcall(function()
				track.Priority = Enum.AnimationPriority.Action
			end)
			tracks[role] = track
		end
	end
	return {
		model = character,
		root = root,
		clips = clips,
		tracks = tracks,
		visuals = {},
		pose = nil,
		real = true,
		height = if rig == "R6" then 2 + root.Size.Y / 2 else humanoid.HipHeight + root.Size.Y / 2,
		seatHeight = root.Size.Y / 2 + 0.5,
	}
end

--[[ Takes a made stand-in on for a boarder: the cutscene's to clear up
     first, so it goes with it whatever happens next; a run that cannot be
     planned is said once and leaves that boarder to fade out where they
     stand, rather than stopping the cutscene. ]]
local function adoptStandIn(state, boarder, standIn, seat: CFrame?)
	state.trove:add(standIn.model)
	state.trove:add(standIn.joints) -- after it, so let go of first: a trove clears newest first
	local planned, failure = pcall(planBoarder, state, boarder, standIn, seat)
	if not planned then
		warnOnce("boardingRun", "a boarder's run could not be planned: " .. tostring(failure))
		standIn.model:Destroy()
		return
	end
	boarder.standIn = standIn
	local ids = {}
	for _, id in standIn.clips do
		table.insert(ids, id)
	end
	AnimationCache.preload(ids)
end

--[[ The second way, off the frame: a fresh body built from the boarder's
     avatar description, taken on if it is ready before their run starts.
     Whatever boards in the copy's place, the output says why there is no copy
     (`first`, and what was wrong with the body where that failed too), in
     their name: such a body, with no gun in its hands, and your own real one
     can both look right, and nothing else would show that copying is broken. ]]
local function standInLater(state, boarder, character: Model, camera: Camera, seat: CFrame?, first: string)
	-- Where they stand now, for the body to start from if they leave while it is built.
	local stood = livePosition(boarder)
	-- A dead body is never copied (makeStandIn), which is no fault to report.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local living = humanoid ~= nil and humanoid.Health > 0
	local body, reason = bodyFromDescription(character)
	if state.done then
		if body then
			body:Destroy()
		end
		return
	end
	local standIn = nil
	if body then
		if stood then
			pcall(body.PivotTo, body, CFrame.new(stood))
		end
		standIn, reason = prepareStandIn(body, character, camera)
	end
	local who = if boarder.player then boarder.player.Name else character.Name
	local why = if standIn then first else string.format("%s; then %s", first, tostring(reason))
	local function refused(instead: string)
		warnOnce(
			"standIn:" .. who,
			string.format("%s's avatar could not be copied for the cutscene (%s), so %s", who, why, instead)
		)
	end
	if not standIn and character == player.Character then
		-- Your own avatar is in the helicopter whatever happens: you board.
		standIn = realStandIn(character)
	end
	if not standIn then
		refused("they board out of sight")
		return
	end
	if not standIn.real then
		state.trove:add(standIn.model)
		state.trove:add(standIn.joints)
	end
	local planned, failure = pcall(planBoarder, state, boarder, standIn, seat)
	if not planned then
		if not standIn.real then
			standIn.model:Destroy()
		end
		warnOnce("boardingRun", "a boarder's run could not be planned: " .. tostring(failure))
		return
	end
	if serverNow() - state.startedAt >= boarder.runFrom - 0.1 then
		if not standIn.real then
			standIn.model:Destroy()
		end
		warnOnce(
			"standInLate:" .. who,
			string.format(
				"%s's avatar was ready too late for the cutscene (%s), so they board out of sight",
				who,
				why
			)
		)
		return
	end
	if standIn.real then
		-- Boarding for certain now, so restore() has a body to hand back.
		state.realBoarder = { character = character, root = standIn.root, tracks = standIn.tracks }
		refused("their real body boards instead")
	elseif living then
		refused("a body built from it boards instead")
	end
	boarder.standIn = standIn
	local ids = {}
	for _, id in standIn.clips do
		table.insert(ids, id)
	end
	AnimationCache.preload(ids)
end

--[[ The start of a stand-in's run: the way from where the boarder is now,
     bent round anybody still standing where they were (planRun), on the
     ground there (the floor under it, else the ground under that, else the
     door's), facing the way the real body faces. ]]
local function startRun(state, boarder, t: number)
	local standIn = boarder.standIn
	local root = standIn.root
	--[[ Planned once more, from where they stand now: of the ways round the
	     runs under way, one that can still be run in the time left
	     (CutsceneTimeline.routeRun), and from the body itself, so the
	     stand-in starts exactly where the body it replaces stands. ]]
	planRun(state, boarder, t)
	--[[ It starts now, so it takes the time left: no more than it needs,
	     since it is planned again every frame until now (planRun), its bend
	     round those still waiting included. ]]
	boarder.runFrom = t
	boarder.runTime = math.max(boarder.at - t, 1e-3)
	boarder.speed = CutsceneTimeline.pathLength(boarder.path) / boarder.runTime
	local from = boarder.path[1]
	local floor = floorAt(from, state.params)
	if not floor then
		local ground = groundAt(from, state.params)
		floor = if ground then ground.Y else CutsceneTimeline.doorGround(state.frame).Y
	end
	boarder.y = floor + standIn.height
	local realRoot = boarder.model:FindFirstChild("HumanoidRootPart")
	local look = if realRoot and realRoot:IsA("BasePart")
		then flat(realRoot.CFrame.LookVector)
		else flat(boarder.take - from)
	boarder.yaw = yawOf(look)
	fadeStandIn(standIn, 0)
	if standIn.real then
		--[[ Where it stands as the cutscene takes hold of it, which is where
		     restore() puts it back: anything that moved it before now (a
		     Smoker's drag, a fall) was real and stays. ]]
		local record = state.realBoarder
		if record and record.cframe == nil then
			record.cframe = root.CFrame
			record.anchored = root.Anchored
			--[[ Nor may it turn by itself until then. While Humanoid.AutoRotate is
			     on, Roblox turns a first-person body to face the way the camera
			     looks, and the Boarding camera looks in at the door: anchored
			     and all, it has been seen sitting there with its back to the
			     lens. ]]
			local humanoid = standIn.model:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.AutoRotate then
				humanoid.AutoRotate = false
				record.turns = humanoid
			end
		end
		root.Anchored = true
		root.AssemblyLinearVelocity = Vector3.zero
	end
	if standIn.tracks.hold then
		standIn.tracks.hold:Play(0.1)
	end
end

--[[ A stand-in faded by `fade` (its plan's), or more where it is in the lens
     (lensFade); set only as that changes. A real body standing in is faded
     by driveBoarding, with the rest of the character. ]]
local function showStandIn(state, boarder, fade: number)
	local standIn = boarder.standIn
	if standIn.real then
		return
	end
	local alpha = math.max(fade, lensFade(standIn.model, standIn.root, state.eye))
	if alpha ~= standIn.shown then
		standIn.shown = alpha
		fadeStandIn(standIn, alpha)
	end
end

--[[ One stand-in, one frame: the run to the door over the real ground, then
     from the door on (CutsceneTimeline.boarderRoot) relative to the
     helicopter, so whoever is sat down rides out with it. ]]
local function driveStandInNow(state, boarder, t: number, dt: number, cf: CFrame)
	local standIn = boarder.standIn
	local root = standIn.root
	if not boarder.started then
		boarder.started = true
		startRun(state, boarder, t)
	end
	--[[ The moment the joints below are turned for. A Motor6D's turn is on the
	     screen in this frame, so now. An AnimationConstraint's is on it in the
	     next (StandInJoints: `late`), so as the next frame will want it: on by
	     the shorter of the last two frames, so one long frame never throws an
	     arm out ahead of its body. Not allowed for, the arms at a high door,
	     over 1200 degrees a second at their quickest, would trail the climb by
	     some 25 degrees at 60 frames a second and 48 at 30, where the previz
	     checks them against the door's edges up to 10 out. ]]
	local turnsAt = t
	if standIn.joints and standIn.joints.late then
		turnsAt = t + math.min(dt, standIn.lastFrame or dt)
		standIn.lastFrame = dt
	end

	--[[ The arms at a high door (CutsceneTimeline.reachAt): up at the sides
	     through the jump to hang (a door sitter's, facing out, in front of it:
	     the plane turned round toward the front), leant toward the hull at the
	     hang, and back down the same way as the hop on rises; each turned about
	     the top of the arm in the torso's frame, so R15 and R6 move alike, and
	     set back to rest as they come down. Before the run and the climb below,
	     so a turn asked for ahead is asked for in the run's last frame, and so
	     a door sitter's fold, further down, has the last word on its arm. ]]
	local path, toward, plane = CutsceneTimeline.reachAt(boarder.plan, turnsAt)
	if standIn.shoulders and (path > 0 or standIn.reached) then
		local raise = math.rad(math.min(path, 180))
		local lean = math.rad(math.max(path - 180, 0)) * toward
		local front = math.rad(plane)
		for _, shoulder in standIn.shoulders do
			local turn = CFrame.Angles(-lean, 0, 0)
				* CFrame.Angles(0, shoulder.side * front, 0)
				* CFrame.Angles(0, 0, shoulder.side * raise)
				* CFrame.Angles(0, -shoulder.side * front, 0)
			standIn.joints:turn(shoulder.joint, shoulder.pivot, turn)
		end
		standIn.reached = path > 0
	end

	if t < boarder.at then
		--[[ The run, quickest in the middle, its height following the floor
		     under it (the door's ground where none is found), and all of it
		     onto the door's ground over the last fifth, so the climb starts
		     exactly where the run ends: no height changes in the hop. ]]
		local u = math.clamp((t - boarder.runFrom) / boarder.runTime, 0, 1)
		local spot, heading = CutsceneTimeline.alongPath(boarder.path, CutsceneTimeline.runEase(u))
		local door = CutsceneTimeline.doorGround(state.frame).Y + standIn.height
		local floor = floorAt(Vector3.new(spot.X, boarder.y, spot.Z), state.params)
		local goal = if floor then floor + standIn.height else door
		boarder.y += (goal - boarder.y) * (1 - math.exp(-dt / 0.06))
		local y = boarder.y + (door - boarder.y) * smoothstep((u - 0.8) / 0.2)
		if Vector3.new(heading.X, 0, heading.Z).Magnitude > 0.2 then
			boarder.yaw = turnToward(boarder.yaw, yawOf(heading), dt, 0.08)
		end
		--[[ Over the run's last RunFaceIn seconds its facing eases onto in at
		     the door (the climb's first yaw: the parked helicopter's +X), so
		     the hand-over to the climb never snaps round, however short the
		     square approach (ApproachMin) and however far turnToward lags. ]]
		local inward = yawOf(CutsceneTimeline.parked(state.frame).RightVector)
		local delta = (inward - boarder.yaw + math.pi) % (2 * math.pi) - math.pi
		local yaw = boarder.yaw + delta * smoothstep(1 - (boarder.at - t) / CUT.RunFaceIn)
		root.CFrame = CFrame.new(spot.X, y, spot.Z) * CFrame.Angles(0, yaw, 0)
		setPose(standIn, "run", math.clamp(boarder.speed / CLIP_PACE, 0.6, 1.6))
		showStandIn(state, boarder, 0)
	else
		local placed, pose, fade =
			CutsceneTimeline.boarderRoot(boarder.plan, t, standIn.height, standIn.seatHeight)
		root.CFrame = cf * placed
		-- As quick on its feet as the plan has it (boardingPlan's hurry).
		local pace = CUT.StepSpeed / CLIP_PACE * 1.4 / (boarder.plan.hurry or 1)
		if pose == "walk" then
			setPose(standIn, "walk", pace)
		elseif pose == "turn" then
			-- A step round on the spot: the walk, slowed.
			setPose(standIn, "walk", pace * TURN_PACE)
		elseif pose == "jump" or (pose == "reach" and not standIn.real) then
			--[[ A hop plays no clip, its arms hanging as the previz has them
			     (the jump clip throws them up into the door's edges); reaching
			     up from a high door's hang, the shoulders lift them (above). ]]
			setPose(standIn, "stand")
		else
			-- "stand" has no clip: it stops the others and stands, holding on.
			-- A real body reaching up (the last resort) plays its own jump.
			setPose(standIn, if pose == "reach" then "jump" else pose)
		end
		-- Nowhere to go (a supplied helicopter with no room left): out of sight.
		showStandIn(state, boarder, fade)
		--[[ A door sitter in the built-in helicopter (or a copy carrying
		     FL_BuiltInFit: buildHelicopter), from the moment it sits (halfway
		     up its hop back onto the seat). Its outer arm (on the side away
		     from the door's middle, as it faces out) would reach through the
		     hull beside the door, so it folds in: an R15 arm turns
		     FoldDegrees in about the forward axis through its shoulder joint,
		     the upper arm into the body, until its hand rests on its thigh,
		     eased in over FoldSeconds, before it gets there (the fold the
		     previz weighs; when it sat is found from its plan, so a frame
		     that comes late folds from then too); an R6 arm, which its sit
		     holds out level, is lowered FoldDownR6 as far as the sit clip has
		     come in, so it never rises from its side, where it hangs behind
		     the door's post once it has landed. Each is turned about the
		     joint's own origin on top of the sit clip, as the knees and the
		     neck are below: a pose, so under Reduce Motion as well. ]]
		local place = boarder.plan.place
		local sat = pose == "sit"
		if turnsAt > t then
			-- Whether it is by the time its turns show: or the fold would start a frame late.
			local _, soon =
				CutsceneTimeline.boarderRoot(boarder.plan, turnsAt, standIn.height, standIn.seatHeight)
			sat = soon == "sit"
		end
		if
			sat
			and state.builtIn
			and not standIn.real
			and place
			and place.kind == "door"
			and state.parts.doorRest
		then
			if not standIn.outer then
				local seat: CFrame = place.cframe
				local outer = (seat.Position - state.parts.doorRest):Dot(seat.RightVector)
				standIn.outer = if outer >= 0 then 1 else -1
				standIn.foldFrom = turnsAt
				for _, stage in boarder.plan.climb do
					if stage.kind == "sithop" then
						-- The first moment its hop back reads "sit" (boarderRoot).
						local early, late = stage.t0, math.clamp(turnsAt, stage.t0, stage.t1)
						for _ = 1, 12 do
							local mid = (early + late) / 2
							local _, posed = CutsceneTimeline.boarderRoot(
								boarder.plan,
								mid,
								standIn.height,
								standIn.seatHeight
							)
							if posed == "sit" then
								late = mid
							else
								early = mid
							end
						end
						standIn.foldFrom = late
						standIn.landAt = stage.t1
					end
				end
			end
			local fold = smoothstep((turnsAt - standIn.foldFrom) / math.max(CUT.FoldSeconds, 1e-3))
			local lowered = if standIn.tracks.sit then standIn.tracks.sit.WeightCurrent else 0
			if standIn.shoulders and (fold ~= standIn.fold or lowered ~= standIn.lowered) then
				standIn.fold, standIn.lowered = fold, lowered
				for _, shoulder in standIn.shoulders do
					if shoulder.side == standIn.outer then
						local turn = if shoulder.level
							then CFrame.Angles(-math.rad(CUT.FoldDownR6) * lowered, 0, 0)
							else CFrame.Angles(0, 0, -shoulder.side * math.rad(CUT.FoldDegrees) * fold)
						standIn.joints:turn(shoulder.joint, shoulder.joint.c0.Position, turn)
					end
				end
			end
			--[[ Hidden while its hop carries it in through the hull: what stays
			     beside the body (an R6 arm, hanging; an R15 shoulder, which the
			     fold swings out past the torso's side) would slide into the
			     door's post from outside. Out over FoldSeconds from the sit, and
			     back over FoldSeconds once it has landed, inside the post. ]]
			if standIn.arms and standIn.landAt then
				standIn.tucked = standIn.arms[standIn.outer]
				local ease = math.max(CUT.FoldSeconds, 1e-3)
				local tuck = smoothstep((t - standIn.foldFrom) / ease)
					* (1 - smoothstep((t - standIn.landAt) / ease))
				if tuck ~= standIn.tuck then
					standIn.tuck = tuck
					local hidden = math.max(standIn.shown or 0, tuck)
					for _, visual in standIn.tucked do
						if visual.Parent then
							visual.LocalTransparencyModifier = hidden
						end
					end
				end
			end
			--[[ And in the last shot, riding beside the door, it comes alive:
			     its legs swing over the side, SwingDegrees either way
			     SwingHz times a second, one leg against the other and each
			     sitter on its own beat (R15 at the knee; an R6 leg, straight
			     out on the sill, lifts at the hip up to SwingDegrees and back,
			     never down into the sill), and its head tips LookDown toward
			     the ground falling away and turns LookOut to its outer side,
			     all eased in over the shot's first 0.8 s, so the cut into it
			     shows them at rest. Each joint is turned about its own place
			     in the part it hangs from, on top of the sit clip. Never under
			     Reduce Motion. ]]
			if standIn.limbs and not state.reduced and CutsceneTimeline.rides(turnsAt, state.frame) then
				local ease = smoothstep((turnsAt - SHOT.Away.from) / 0.8)
				for _, limb in standIn.limbs do
					local turn
					if limb.side == 0 then
						turn = CFrame.Angles(0, -standIn.outer * math.rad(CUT.LookOut) * ease, 0)
							* CFrame.Angles(-math.rad(CUT.LookDown) * ease, 0, 0)
					else
						local phase = boarder.index * 1.9 + (if limb.side == 1 then 0 else math.pi)
						local swing = math.sin(2 * math.pi * CUT.SwingHz * turnsAt + phase)
						if limb.lifts then
							swing = (swing + 1) / 2 -- a positive turn lifts it
						end
						turn = CFrame.Angles(math.rad(CUT.SwingDegrees) * ease * swing, 0, 0)
					end
					standIn.joints:turn(limb.joint, limb.joint.c0.Position, turn)
				end
			end
		end
	end

	--[[ When the gun goes: every StowStep from the run's start, until
	     StowAhead before it ends, the first moment the held gun would meet
	     anybody, the airframe's footprint or a prop StowLook later
	     (CutsceneTimeline.gunMeets; as the run starts, any time up to that),
	     so it has faded before it gets there. Weighed against everybody
	     whose run will not have started by then where they stand, carried on
	     at the speed they move (the real body, its gun toward the door), the
	     runs under way by then along their ways (planned, if not yet
	     started; their guns up until their latest stow), everybody at the
	     door on, as their plans have them, and the props anybody's run has
	     met on its way (planRun's boxes); the previz weighs the same
	     moments (set_stows). ]]
	if t < boarder.at and boarder.stowAt == nil and boarder.path and not standIn.real then
		local latest = boarder.at - CUT.StowAhead
		local parked = CutsceneTimeline.parked(state.frame)
		local inward = yawOf(parked.RightVector)
		local props = {}
		for _, other in state.boarders do
			for _, part in other.props or {} do
				local box = state.propBoxes and state.propBoxes[part]
				if box then
					table.insert(props, box)
				end
			end
		end
		-- A body on its run at `when`: where its way has it, facing as the
		-- previz has it (its heading, eased onto in at the door at the last).
		local function running(who, when: number): CFrame
			local u = math.clamp((when - who.runFrom) / (who.runTime or who.at - who.runFrom), 0, 1)
			local spot, heading = CutsceneTimeline.alongPath(who.path, CutsceneTimeline.runEase(u))
			local yaw = yawOf(flat(heading))
			local delta = (inward - yaw + math.pi) % (2 * math.pi) - math.pi
			yaw += delta * smoothstep(1 - (who.at - when) / CUT.RunFaceIn)
			return CFrame.new(spot) * CFrame.Angles(0, yaw, 0)
		end
		local looks = math.floor(CUT.StowLook / CUT.StowStep + 1e-9)
		boarder.stowStep = boarder.stowStep or 0
		while boarder.stowAt == nil do
			local now = boarder.runFrom + boarder.stowStep * CUT.StowStep
			if now > t or now >= latest then
				break
			end
			for look = if boarder.stowStep == 0 then 0 else looks, looks do
				local ahead = now + look * CUT.StowStep
				local a, b = CutsceneTimeline.gunLine(running(boarder, ahead))
				local bodies = {}
				for _, other in state.boarders do
					if other ~= boarder and other.plan and other.plan.place then
						--[[ No stand-in (none yet, or one ready too late, whose
						     planned way is never run): the real body stands
						     where it is, fading out from its time (BoardFade). ]]
						if
							not other.standIn
							or other.runFrom == nil
							or ahead < other.runFrom
							or not other.path
						then
							local spot = livePosition(other)
							if spot and (other.standIn or ahead < other.at + CUT.BoardFade) then
								local realRoot = other.model
									and other.model:FindFirstChild("HumanoidRootPart")
								if realRoot and realRoot:IsA("BasePart") then
									local v = realRoot.AssemblyLinearVelocity
									spot += Vector3.new(v.X, 0, v.Z) * (ahead - now)
								end
								local take = parked:PointToWorldSpace(other.plan.takeOff)
								local cf = CFrame.new(spot) * CFrame.Angles(0, yawOf(flat(take - spot)), 0)
								table.insert(bodies, { cf = cf, pose = "stand", holds = true })
							end
						elseif ahead < other.at then
							local holds = ahead < other.at - CUT.StowAhead + CUT.StowFade
							table.insert(bodies, { cf = running(other, ahead), pose = "run", holds = holds })
						else
							local placed, pose, fade = CutsceneTimeline.boarderRoot(other.plan, ahead, 3, 1.5)
							if fade < 1 then
								table.insert(bodies, { cf = parked * placed, pose = pose, holds = false })
							end
						end
					end
				end
				if CutsceneTimeline.gunMeets(a, b, bodies, state.footprint, parked, props) then
					boarder.stowAt = now
					break
				end
			end
			boarder.stowStep += 1
		end
	end

	--[[ The gun, put away before the door: from StowAhead before the run
	     ends, or from when it would meet somebody (above), the hold clip
	     blends out and the gun in the hands fades out over StowFade, its
	     torch dimming with it, then it is gone; done here, after
	     showStandIn, so it wins over the stand-in's own fade. A copy's
	     only: a real body's gun is never touched. ]]
	local stowFrom = boarder.stowAt or boarder.at - CUT.StowAhead
	local stow = boarder.stow
	if stow == nil and not standIn.real and t >= stowFrom then
		stow = { mount = standIn.model:FindFirstChild(HANDS_MOUNT), parts = {}, lights = {} }
		boarder.stow = stow
		if standIn.tracks.hold then
			standIn.tracks.hold:Stop(CUT.StowFade)
		end
		if stow.mount then
			for _, descendant in stow.mount:GetDescendants() do
				if descendant:IsA("BasePart") or descendant:IsA("Decal") then
					table.insert(stow.parts, descendant)
				elseif descendant:IsA("Light") then
					table.insert(stow.lights, { light = descendant, brightness = descendant.Brightness })
				end
			end
		end
	end
	if stow and stow.mount and stow.mount.Parent then
		local gone = math.clamp((t - stowFrom) / CUT.StowFade, 0, 1)
		if gone >= 1 then
			stow.mount:Destroy()
		else
			local alpha = math.max(standIn.shown or 0, gone)
			for _, part in stow.parts do
				part.LocalTransparencyModifier = alpha
			end
			for _, torch in stow.lights do
				torch.light.Brightness = torch.brightness * (1 - gone)
				torch.light.Enabled = alpha < 1
			end
		end
	end
end

--[[ driveStandInNow, its errors kept to the one boarder: said once, and that
     stand-in gone from then on, rather than the cutscene stopping. ]]
local function driveStandIn(state, boarder, t: number, dt: number, cf: CFrame)
	if boarder.failed then
		return
	end
	local driven, failure = pcall(driveStandInNow, state, boarder, t, dt, cf)
	if not driven then
		boarder.failed = true
		warnOnce("standInDrive", "a boarder's stand-in stopped on an error: " .. tostring(failure))
		pcall(fadeStandIn, boarder.standIn, 1)
		if boarder.standIn.joints then
			boarder.standIn.joints:destroy()
		end
	end
end

-- ── one frame ───────────────────────────────────────────────────────────────

--[[ Part of the way from one direction to another, along the arc between. ]]
local function turnDirection(from: Vector3, to: Vector3, alpha: number): Vector3
	local cosine = math.clamp(from:Dot(to), -1, 1)
	local angle = math.acos(cosine)
	if angle < 1e-3 then
		return to
	end
	local sine = math.sin(angle)
	if sine < 1e-3 then
		local mixed = from:Lerp(to, alpha)
		return if mixed.Magnitude > 1e-3 then mixed.Unit else from
	end
	return (from * math.sin((1 - alpha) * angle) + to * math.sin(alpha * angle)) / sine
end

--[[ The camera at least 2 studs over the ground. The ground is the first
     thing under it looking down from 8 studs above it, unless something is
     over it within those 8 studs (a porch roof, an awning, a tree's canopy):
     then from just above the camera, so the cover is never taken for the
     floor and the camera never lifted onto it. ]]
local function aboveGround(position: Vector3, params: RaycastParams): Vector3
	local from = position + UP * 8
	if Workspace:Raycast(position, UP * 8, params) then
		from = position + UP * 0.5
	end
	local below = Workspace:Raycast(from, -UP * (from.Y - position.Y + 22), params)
	if below and position.Y < below.Position.Y + 2 then
		return Vector3.new(position.X, below.Position.Y + 2, position.Z)
	end
	return position
end

--[[ A fixed shot's camera stands no nearer than this to what it must see,
     and never past it. ]]
local MIN_STAND_OFF = 2.5

--[[ How far out along `offset` from `anchor` a fixed shot's camera can stand:
     all the way when nothing is in the way, else a stud short of what is, and
     nil when that is nearer than MIN_STAND_OFF. Also how far the way is
     clear. ]]
local function standOff(anchor: Vector3, offset: Vector3, params: RaycastParams): (number?, number)
	local hit = Workspace:Raycast(anchor, offset, params)
	if not hit then
		return offset.Magnitude, offset.Magnitude
	end
	local stand = hit.Distance - 1
	if stand < MIN_STAND_OFF then
		return nil, hit.Distance
	end
	return stand, hit.Distance
end

local function placeCamera(state, t: number, dt: number, heliPosition: Vector3)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local position, target, fov, tracks, moving =
		CutsceneTimeline.camera(t, state.frame, state.reduced, heliPosition)

	local shot = CutsceneTimeline.shotAt(t)
	local cut = shot ~= state.shot
	if cut and not moving and state.shotFrom and (position - state.shotFrom).Magnitude < 0.01 then
		--[[ The camera goes straight on through this change of shot, standing
		     where it stood (the dust-off into Away and the fade, for a frame
		     with no ride beside the door): no cut. It stays where it was put,
		     and its look goes on as before: the dust-off's put on its aim every
		     frame, unsmoothed, or held still under Reduce Motion. ]]
		state.shot = shot
		cut = false
	end
	state.shotFrom = if moving then nil else position
	if cut or not state.look or not tracks then
		state.look = target
	else
		local alpha = 1 - math.exp(-dt / math.max(CUT.LookSmoothing, 1e-3))
		state.look = state.look:Lerp(target, alpha)
	end
	if cut then
		state.shot = shot
		state.cameraPosition = nil
	end

	if moving then
		--[[ The climb up the mast moves every frame. Its path was checked for a
		     clear view of the light when the cutscene started (chooseBeaconView),
		     so only the ground is kept out of it here, and nothing of the mast
		     itself counts as ground (climbParams), or a platform or the hut's
		     roof would lift the lens onto it on the way up.
		     Riding with the helicopter (Away and the Fade), it goes exactly where
		     camera puts it, on the airframe, every frame, with no rays at all:
		     it rides clear of the airframe (resolveParts saw to that) and far
		     over the ground, and lifting it off anything under the flight would
		     shake it loose of its mount. ]]
		if not CutsceneTimeline.rides(t, state.frame) then
			local params = state.climbParams or state.params
			position = aboveGround(position, if state.clear then state.clear.past(params) else params)
		end
	else
		--[[ Put once per shot — the tracking shots turn to follow, they never
		     move — where the shot wants it, unless something stands between
		     there and what it must see (CutsceneTimeline.cameraAnchor): then a
		     stud in front of that. Never nearer it than MIN_STAND_OFF (inside
		     the team, say, backed against a wall): the same shot from the
		     open side instead. Never under the ground. ]]
		if not state.cameraPosition then
			local params = state.cameraParams or state.params
			local anchor = CutsceneTimeline.cameraAnchor(t, state.frame)
			local away = position - anchor
			-- Spotted, once settled, stands where it was weighed, clear of all that (CutsceneSpotted).
			local settled = shot == "Spotted" and state.frame.spotted ~= nil
			if state.clear then
				-- Through a tree that will not be drawn, not up against it (CutsceneClear).
				params = state.clear.placing(anchor, position, params)
			end
			if away.Magnitude > 0.1 and not settled then
				local stand, reach = standOff(anchor, away, params)
				if stand then
					position = anchor + away.Unit * stand
				else
					local mirrored = Vector3.new(-away.X, away.Y, -away.Z)
					local other, otherReach = standOff(anchor, mirrored, params)
					if other then
						position = anchor + mirrored.Unit * other
					elseif math.max(reach, otherReach) - 0.5 >= MIN_STAND_OFF then
						-- Tight both ways: as near as it may stand on the roomier
						-- side, still in front of what is there.
						local roomier = if otherReach > reach then mirrored else away
						position = anchor + roomier.Unit * MIN_STAND_OFF
					end
					-- Walled in closer than that both ways: where the shot has it.
				end
			end
			if not settled then
				position = aboveGround(position, params)
			end
			state.cameraPosition = position
		end
		position = state.cameraPosition
	end
	if state.clear then
		-- What of the map hides what this take is about is not drawn (CutsceneClear).
		state.clear.step(t, dt, shot, position)
	end

	local frame = CFrame.lookAt(position, state.look)
	-- The hand-held sway and the rotor wash's buffet (CutsceneTimeline.shake): only with SCREEN SHAKE
	-- on and Reduce Motion off, as every other shake in the game.
	if not state.reduced and UiMotion.shakeAllowed() then
		local pitch, yaw = CutsceneTimeline.shake(t)
		if pitch ~= 0 or yaw ~= 0 then
			frame *= CFrame.Angles(math.rad(pitch), math.rad(yaw), 0)
		end
	end
	--[[ Every shot is composed, and checked by scripts/cutscene_previz.py, on
	     a 16:9 screen. Roblox keeps the height of the view whatever the
	     screen's shape, so a narrower one (a tablet's 4:3, a laptop's 16:10)
	     would lose the sides of each shot: there the lens widens to keep
	     16:9's width, and driveScreen thickens the bars to match, so the
	     picture between them is the 16:9 one. A wider screen (a phone) keeps
	     the lens and sees a little more at either side. ]]
	local size = camera.ViewportSize
	if size.X > 1 and size.Y > 1 and size.X / size.Y < 16 / 9 then
		fov =
			math.min(math.deg(2 * math.atan(math.tan(math.rad(fov) / 2) * (16 / 9) / (size.X / size.Y))), 120)
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = frame
	camera.FieldOfView = fov

	if state.dof then
		-- See DOF_FOCUS_LIMIT: no far blur on a subject too far out to focus on.
		local focus = (state.look - position).Magnitude
		local far = DOF_FAR * (1 - smoothstep((focus - DOF_FADE_FROM) / (DOF_FOCUS_LIMIT - DOF_FADE_FROM)))
		if cut or not state.dofFar then
			state.dofFar = far
		else
			state.dofFar += (far - state.dofFar) * (1 - math.exp(-dt / DOF_EASE))
		end
		state.dof.FocusDistance = math.min(focus, DOF_FOCUS_LIMIT)
		state.dof.FarIntensity = state.dofFar
	end
end

local function driveHelicopter(state, t: number, dt: number): CFrame
	local model = state.model
	local parts = state.parts
	local cf = CutsceneTimeline.helicopter(t, state.frame)

	if t >= CUT.Dip and model.Parent == nil then
		model.Parent = Workspace.CurrentCamera
	end
	model:PivotTo(cf)

	-- The rotors, each about its own pivot, placed absolutely every frame.
	state.mainAngle = (state.mainAngle + math.rad(CUT.RotorDegreesPerSecond) * dt) % (2 * math.pi)
	state.tailAngle = (state.tailAngle + math.rad(CUT.TailDegreesPerSecond) * dt) % (2 * math.pi)
	local function spin(instance, rest, angle)
		if not instance or not rest then
			return
		end
		local goal = cf * rest * CFrame.Angles(0, angle, 0)
		if instance:IsA("Model") then
			instance:PivotTo(goal)
		elseif instance:IsA("BasePart") then
			instance.CFrame = goal
		end
	end
	spin(parts.mainRotor, parts.mainRest, state.mainAngle)
	spin(parts.tailRotor, parts.tailRest, state.tailAngle)

	--[[ The searchlight: hunting the ground ahead and to either side on the
	     way in, about the airframe's own up axis; turned off wherever that
	     has it onto the team, hunting either side of them until it holds; a
	     landing light, forward and down, on the way out. ]]
	local on, aim, sweep, huntYaw, huntDip = CutsceneTimeline.searchlight(t)
	if parts.lens then
		local restLens = cf * parts.lensRest
		local restHousing = if parts.housing then cf * parts.housingRest else nil
		if aim > 0.001 or huntYaw ~= 0 or huntDip ~= 0 then
			local mount = (restHousing or restLens).Position
			local rest = restLens.RightVector
			-- The hunt: tipped about the light's own level axis, then turned about the airframe's up.
			local level = rest:Cross(cf.UpVector)
			local hunt = if level.Magnitude > 1e-3
				then CFrame.fromAxisAngle(level.Unit, -math.rad(huntDip)) * rest
				else rest
			hunt = CFrame.fromAxisAngle(cf.UpVector, math.rad(huntYaw)) * hunt
			local direction = hunt
			if aim > 0.001 then
				-- At the team: at those Spotted shows, once it is settled.
				local found = state.frame.spotted
				local team = if found then found.light else state.frame.board + UP * 1.5
				local toTeam = CFrame.Angles(0, math.rad(sweep), 0) * (team - mount)
				if toTeam.Magnitude > 0.01 then
					direction = turnDirection(hunt, toTeam.Unit, aim)
				end
			end
			local aimed = CFrame.lookAt(mount, mount + direction) * CFrame.Angles(0, math.rad(90), 0)
			if parts.housing then
				parts.housing.CFrame = aimed
				parts.lens.CFrame = aimed * parts.lensOnHousing
			else
				parts.lens.CFrame = aimed
			end
			state.lightAimed = true
		elseif state.lightAimed then
			-- Back to where it was built.
			state.lightAimed = false
			if parts.housing and restHousing then
				parts.housing.CFrame = restHousing
			end
			parts.lens.CFrame = restLens
		end
		if state.follow and not pcall(state.follow) then
			-- (The housing's mesh, wherever that points now. A fault costs the film only its turning.)
			state.follow = nil
		end
		if on ~= state.lightOn then
			state.lightOn = on
			parts.lens.Material = if on then Enum.Material.Neon else parts.lensMaterial
			if parts.spot then
				parts.spot.Enabled = on
			end
			if state.beam then
				state.beam.Enabled = on
			end
		end
		if on and state.beam then
			-- Out to the ground, or fading out on its way there; longer and wider while it hunts.
			local reach, width = CutsceneTimeline.beam(t)
			local origin = parts.lens.Position
			local direction = parts.lens.CFrame.RightVector
			local params = if state.clear then state.clear.past(state.params) else state.params
			local hit = Workspace:Raycast(origin, direction * reach, params)
			state.beamEnd.Position = if hit then hit.Position else origin + direction * reach
			if width ~= state.beam.Width1 then
				state.beam.Width1 = width
			end
		end
		if state.beamInside then
			require(Shared.Util.SoftShaft).follow(state.beam, state.beamInside)
		end
	end

	--[[ The anti-collision lamps, every one together: a short flash once a
	     period, each lamp's light with it. Under Reduce Motion they hold
	     steady, lit and casting nothing, rather than flash. ]]
	if parts.antis[1] then
		local blink = state.reduced or CutsceneTimeline.antiCollision(t)
		if blink ~= state.antiOn then
			state.antiOn = blink
			for _, lamp in parts.antis do
				lamp.part.Material = if blink then Enum.Material.Neon else Enum.Material.SmoothPlastic
				if lamp.light then
					lamp.light.Enabled = blink and not state.reduced
				end
			end
		end
	end

	--[[ The cabin's lamp turns red over the lift, a dim flight light for the
	     night: from CabinRedFrom into the dust-off, over CabinRedFade (as
	     set, red by 25.2 s, before the cut to the door), its light ending
	     CabinRedBrightness times as bright as it was built. ]]
	if parts.cabinLamp then
		local red = smoothstep((t - SHOT.DustOff.from - CUT.CabinRedFrom) / math.max(CUT.CabinRedFade, 1e-3))
		if red ~= state.cabinRed then
			state.cabinRed = red
			parts.cabinLamp.Color = parts.cabinLampColor:Lerp(CUT.CabinRed, red)
			if parts.cabinGlow then
				parts.cabinGlow.Color = parts.cabinGlowColor:Lerp(CUT.CabinRed, red)
				parts.cabinGlow.Brightness = parts.cabinGlowBrightness
					* (1 + (CUT.CabinRedBrightness - 1) * red)
			end
		end
	end

	--[[ Dust off the ground while the blades are close to it, in puffs a
	     second by height and moment: a haze under the hover, thickening from
	     WashFrom studs up to WashPeak 13 studs lower; easing from what that
	     reached (less where it parks hovering high) to WashIdle over the
	     first second parked, so the runs to the door read through it; a
	     surge to WashSurge over the lift's first quarter second, falling back
	     to WashIdle as it climbs from 10 to 40 studs; and none with the skids
	     higher than WashGone, nor from a second and a half after the lift's
	     LiftSeconds. ]]
	if state.dust then
		local height = cf.Position.Y - state.frame.lz.Y
		local near = t >= SHOT.Spotted.from
			and t < SHOT.DustOff.from + CUT.LiftSeconds + 1.5
			and height <= CUT.WashGone
		state.dust.Enabled = near
		if near then
			local haze = 25 -- puffs a second under the hover
			local settling = haze + (CUT.WashPeak - haze) * smoothstep((CUT.WashFrom - height) / 13)
			local rate
			if t < SHOT.Touchdown.to then
				rate = settling
			elseif t < SHOT.DustOff.from then
				-- Parked, from the rate it came down to (no jump at the cut, whatever its hover).
				rate = CUT.WashIdle + (settling - CUT.WashIdle) * (1 - smoothstep(t - SHOT.Touchdown.to))
			else
				rate = CUT.WashIdle
					+ (CUT.WashSurge - CUT.WashIdle)
						* smoothstep((t - SHOT.DustOff.from) / 0.25)
						* (1 - smoothstep((height - 10) / 30))
			end
			state.dust.Rate = rate
		end
	end

	if state.sound then
		local fadeIn = math.clamp((t - CUT.Dip) / 1.6, 0, 1)
		local fadeOut = 1 - math.clamp((t - SHOT.Fade.from) / (SHOT.Fade.to - SHOT.Fade.from), 0, 1)
		state.sound.Volume = state.soundVolume * fadeIn * fadeOut
	end
	return cf
end

local function driveScreen(state, t: number)
	local screen = state.screen
	local black = CutsceneTimeline.black(t, state.reduced, state.frame)
	if state.openBlack > 0 and t < CUT.Dip then
		-- Started during the last one's fade back up: its black carries on into this opening rather than jumping.
		black = math.max(black, state.openBlack * (1 - t / CUT.Dip))
	end
	--[[ And every screen opens from its own black, whenever it starts: full
	     for OpenHold from its own first frame, then lifting over OpenLift. A
	     screen whose first frame comes within about 0.15 s of the start is
	     darker than that throughout anyway (the opening dip); one that
	     starts later, or takes a while to build the helicopter and the
	     stand-ins, no longer opens on a picture already half up, nor cuts
	     hard into a shot mid-flight. ]]
	local own = (os.clock() - state.openedAt - CUT.OpenHold) / math.max(CUT.OpenLift, 1e-3)
	black = math.max(black, 1 - smoothstep(own))
	screen.black.BackgroundTransparency = 1 - black
	--[[ The letterbox, whole from the first frame under that black, so the
	     picture comes up already framed; thicker on a screen narrower than
	     16:9, where placeCamera widens the lens, so that exactly the 16:9
	     picture shows between the bars. Written only as it changes. ]]
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.zero
	local bars = CUT.Letterbox
	if size.X > 1 and size.Y > 1 and size.X / size.Y < 16 / 9 then
		bars = (1 - (1 - 2 * CUT.Letterbox) * (size.X / size.Y) * 9 / 16) / 2
	end
	if bars ~= state.bars then
		state.bars = bars
		screen.top.Size = UDim2.fromScale(1, bars)
		screen.bottom.Size = UDim2.fromScale(1, bars)
	end

	--[[ The pilot's line, typed on behind the tag Copy.Pilot gives; once its
	     moment has passed it stays as it was and fades out over LineFade,
	     rather than going in a single frame. ]]
	local text, elapsed = CutsceneTimeline.line(t)
	if text ~= state.lineText then
		if text then
			screen.line.Text = string.format(
				'<font color="#%s">%s</font>   %s',
				COLOR.Accent:ToHex(),
				CampaignConfig.Copy.Pilot,
				text
			)
			screen.line.TextTransparency = 0
			state.lineGone = nil
		elseif state.lineText then
			state.lineGone = t
		end
		state.lineText = text
	end
	if text then
		UiMotion.typeOn(screen.line, elapsed, PILOT_TYPE_RATE)
	elseif state.lineGone then
		local gone = math.clamp((t - state.lineGone) / math.max(CUT.LineFade, 1e-3), 0, 1)
		if gone >= 1 then
			state.lineGone = nil
			screen.line.Text = ""
			screen.line.TextTransparency = 0
		else
			screen.line.TextTransparency = gone
		end
	end
end

local function driveBoarding(state, t: number, dt: number, cf: CFrame)
	local character = player.Character
	local camera = Workspace.CurrentCamera
	-- Where the lens is this frame (placeCamera has put it): see lensFade.
	state.eye = if camera then camera.CFrame.Position else nil
	for _, boarder in state.boarders do
		local real = boarder.model
		local present = real ~= nil and real.Parent ~= nil
		local realRoot = if present then real:FindFirstChild("HumanoidRootPart") else nil
		local lens = if realRoot and realRoot:IsA("BasePart") then lensFade(real, realRoot, state.eye) else 0
		--[[ A real body shown: yours every frame, since the first-person rule
		     would hide it from a camera now standing beside it; anybody
		     else's as its fade changes, and every frame while it is faded at
		     all, so whatever it gains meanwhile (a gun put back in its hands,
		     and that gun's torch) is hidden with the rest of it. ]]
		local function show(alpha: number)
			if real == character or alpha > 0 or alpha ~= boarder.shown then
				boarder.shown = alpha
				setCharacterFade(state, real, alpha)
			end
		end
		if boarder.standIn then
			if t < boarder.runFrom then
				-- Waiting, as themselves.
				if present then
					show(lens)
				end
			else
				if present then
					-- Hidden while its stand-in is out; shown when it IS the stand-in.
					show(if boarder.standIn.real then lens else 1)
				end
				driveStandIn(state, boarder, t, dt, cf)
			end
		elseif present then
			-- No stand-in at all: they fade out where they stand.
			if t >= boarder.at then
				show(math.max(math.clamp((t - boarder.at) / CUT.BoardFade, 0, 1), lens))
			else
				show(lens)
			end
		end
	end
end

-- ── the solo pause ──────────────────────────────────────────────────────────

local function inRound(): boolean
	return Attributes.get(Workspace, GA.RoundState, ROUND.Lobby) == ROUND.InProgress
end

local function alone(): boolean
	return #Players:GetPlayers() == 1
end

local function pauseMenuOpen(): boolean
	local menu = Registry.find("PauseController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

--[[
	A preview holds the round still while it plays, with the same solo pause
	the pause menu asks for: PauseService grants it only to a player alone in
	a running round, and then the horde, the Director and the round's clock
	all stand still until it is released. In company the server refuses and
	the round goes on around the preview.

	PauseService drops an ask FOR a pause that comes within 0.2 s of the same
	player's last ask for one. A release is never held to that and never
	counted against it: it is taken whenever it arrives, so a release from
	here is never lost. The asks are what need looking after. Everything this
	sends goes out at least PAUSE_SPACING apart, which keeps two of its asks
	further apart than the server's 0.2 s even with a release between them (a
	release waits its turn too, which can keep the round still up to
	PAUSE_SPACING longer and costs nothing else). An ask can still be dropped,
	when the pause menu asked just before (opening it asks) or the network
	bunched two asks together. So what was asked for is checked against the
	server's own answer (Attributes.Game.Paused) for as long as a preview
	wants the pause, and asked for again whenever the two disagree:
	PAUSE_RETRY after the last send, the round trip an answer takes, so a
	stale read (the menu's own release still on its way when a preview starts
	behind it) is waited out rather than answered; only where the server
	would say yes; and no more than PAUSE_TRIES times running without an
	answer. That also takes the pause back after a second player who came and
	went lifted it.

	A release is watched for PAUSE_WATCH after it is sent, and only because of
	the read. Nothing sent before it can undo it: one client's remotes reach
	the server in order, so no ask that went first can land after it. But for
	a round trip FL_Paused answers an earlier message, still showing the pause
	because the release has not come back yet, or not showing it yet because
	the grant had not come back before the release went. So the keeper does
	not stop on a read that agrees too early, and if the attribute still shows
	the pause once PAUSE_RETRY has passed it sends the release again, which
	the server takes as a no-op once the pause is gone.

	Released only by a run that asked, and not at all once the pause menu has
	opened over the end of one: the menu holds the pause from then on, and
	releases it as it closes.
]]
local PAUSE_SPACING = 0.35
local PAUSE_RETRY = 0.7 -- a round trip for the answer before asking again
local PAUSE_WATCH = 2
local PAUSE_TRIES = 4 -- unanswered asks in a row before giving up

local pause = {
	wanted = false,
	owed = false, -- `wanted` changed and has not been sent since
	tries = 0,
	sentAt = -math.huge,
	keeping = false,
}

local function keepPause()
	if pause.keeping then
		return
	end
	pause.keeping = true
	task.spawn(function()
		-- Caught, so a fault can never leave `keeping` set and every later release unsent.
		local ok, err = pcall(function()
			while true do
				local wanted = pause.wanted
				if not wanted and pauseMenuOpen() then
					pause.owed = false
					break
				end
				local agreed = (Workspace:GetAttribute(GA.Paused) == true) == wanted
				local now = os.clock()
				local since = now - pause.sentAt
				if agreed and not pause.owed and since >= PAUSE_RETRY then
					pause.tries = 0
				end
				local due = pause.owed
					or (
						not agreed
						and pause.tries < PAUSE_TRIES
						and since >= PAUSE_RETRY
						-- Asked again only where the server would say yes.
						and (not wanted or (alone() and inRound()))
					)
				if due then
					if since >= PAUSE_SPACING then
						pause.owed = false
						pause.tries += 1
						pause.sentAt = now
						Remotes.Event.SetPause:FireServer(wanted)
					end
				elseif not wanted and since >= PAUSE_WATCH and (agreed or pause.tries >= PAUSE_TRIES) then
					-- Released, and watched long enough to be sure (or past asking).
					break
				end
				task.wait(0.1)
			end
		end)
		pause.keeping = false
		if not ok then
			warnOnce("pause", "the preview's hold on the solo pause stopped on an error: " .. tostring(err))
		end
	end)
end

local function holdPause(value: boolean)
	if pause.wanted ~= value then
		pause.wanted = value
		pause.owed = true
		pause.tries = 0
	end
	keepPause()
end

-- ── the way back from black ─────────────────────────────────────────────────

local fadeUp: ScreenGui? = nil

--[[ Takes the fade back up off the screen, saying how black it still was.
     However it went (run out, cut short by a replay taking the screen in
     play(), or replaced by a newer fade), MainMenuController is told, since
     it keeps Roblox's player list and emote menu down while a fade is up
     (see isFadingUp). Told a beat later, on task.defer: a replay has taken
     the cinematic switch by then, so the list never comes up between runs. ]]
local function endFadeUp(): number
	local gui = fadeUp
	fadeUp = nil
	if not gui then
		return 0
	end
	local black = gui:FindFirstChild("Black")
	local level = if black and black:IsA("Frame") then 1 - black.BackgroundTransparency else 0
	gui:Destroy()
	task.defer(callController, "MainMenuController", "cutsceneFadeEnded")
	return level
end

--[[ Whether the fade back up is still on screen. MainMenuController, the one
     writer of Roblox's player list and emote menu, reads it: both are CoreGui,
     drawn over this black too, and stay down until it has gone. ]]
function CutsceneController:isFadingUp(): boolean
	return fadeUp ~= nil
end

--[[ Lifts whatever black was on screen as the cutscene let go (all of it at
     the end of a preview, which finishes on black; none mid-shot) over
     FADE_UP_SECONDS, on a screen of its own that outlives the cutscene's,
     rather than dropping it in a single frame. A cutscene that starts
     meanwhile (a replay pressed during the fade) takes over from it at once,
     opening from that same black: see play(). `hold` keeps the black that
     long before it starts to lift (restore: the round's result card coming
     in underneath). ]]
local function fadeBackUp(from: number, hold: number?)
	if from >= 0.99 then
		return
	end
	local held = math.max(tonumber(hold) or 0, 0)
	endFadeUp()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_CutsceneFade"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = UITheme.DisplayOrder.Overlay + 2
	require(script.Parent.Parent.UI.SafeArea).bleed(gui)
	local black = Instance.new("Frame")
	black.Name = "Black"
	black.BorderSizePixel = 0
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = from
	black.Size = UDim2.fromScale(1, 1)
	black.Parent = gui
	gui.Parent = playerGui
	fadeUp = gui
	local seconds = FADE_UP_SECONDS * (1 - from)
	--[[ Its end is booked before its tween starts, so nothing can leave it up:
	     Roblox's player list and emote menu wait for it (isFadingUp). ]]
	task.delay(held + seconds, function()
		if fadeUp == gui then
			endFadeUp()
		end
	end)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, held)
	TweenService:Create(black, info, { BackgroundTransparency = 1 }):Play()
end

-- ── giving everything back ──────────────────────────────────────────────────

local function restore(state)
	if state.done then
		return
	end
	state.done = true
	if run == state then
		run = nil
	end
	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
	-- How black the screen was as it let go, which the fade back up starts from.
	local black = state.screen and state.screen.black
	local from = if state.drawn and black then black.BackgroundTransparency else 1
	state.trove:destroy()

	for instance in state.touched do
		if instance.Parent then
			instance.LocalTransparencyModifier = 0
		end
	end
	-- The real characters' lights (their guns' torches), as they were.
	for light, enabled in state.lights or {} do
		if light.Parent then
			light.Enabled = enabled
		end
	end
	--[[ Your own character, if it boarded as itself: unanchored, free to turn
	     again if startRun stopped that (but not while pinned, when the server
	     keeps it from turning and gives that back itself), and back where it
	     stood as its run began. One that never got as far as its run was never
	     touched, and is left exactly where it is. ]]
	local boarded = state.realBoarder
	if boarded then
		for _, track in boarded.tracks do
			pcall(track.Stop, track, 0)
		end
		if boarded.cframe and boarded.root.Parent then
			boarded.root.Anchored = boarded.anchored
			if boarded.turns then
				boarded.turns.AutoRotate = Attributes.get(player, PA.State, "") ~= Enums.SurvivorState.Pinned
			end
			pcall(boarded.character.PivotTo, boarded.character, boarded.cframe)
			boarded.root.AssemblyLinearVelocity = Vector3.zero
		end
	end
	-- The mast's red lights, as the map had them (a preview lit them).
	for _, saved in state.redSaved do
		local part = saved.part
		if part.Parent then
			part.Material = saved.material
			part.Color = saved.color
			part.Transparency = saved.transparency
		end
	end

	local camera = Workspace.CurrentCamera
	if camera then
		--[[ Facing the way it faced before the cutscene took it. Roblox's camera
		     carries on from the look of whatever CFrame it is handed, and the
		     cutscene's last one is the sky behind a departing helicopter, which
		     a first-person character would then turn to face. ]]
		if state.savedCFrame then
			camera.CFrame = state.savedCFrame
		end
		camera.CameraType = Enum.CameraType.Custom
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.FieldOfView = state.savedFov or 70
	end

	pcall(returnScreens, state)
	--[[ Before the cinematic switch lets go (below): MainMenuController reads
	     isFadingUp as setCinematic(false) reaches it, so Roblox's player list
	     and emote menu stay down until this black has lifted.
	     The real finale lets go as its round ends, under the black its last
	     shot faded to, just as OverlayController's result card starts to come
	     in under this fade (DisplayOrder Overlay, this Overlay + 2) over its
	     own MOTION.Cinematic. Lifted at once, the black would open on the
	     round behind a card still arriving, so it is held until the card is
	     whole. (Where MainMenuController is up, its results poster, on the
	     Menu layer, covers card and fade alike from RoundEnded, which the
	     server sends in the same step as the round's end: the poster is what
	     shows, and this hold matters only on a screen without it.) ]]
	local ended = Attributes.get(Workspace, GA.RoundState, ROUND.Lobby)
	local cardComing = not state.preview and (ended == ROUND.Victory or ended == ROUND.TeamWipe)
	pcall(fadeBackUp, from, if cardComing then UITheme.Motion.Cinematic else 0)

	--[[ The torch and the outlines come back through this too (see play), and
	     only if no end-of-round card is still up. ]]
	callController("OverlayController", "setCutscene", false)
	callController("ViewmodelController", "setCinematic", false)
	callController("SpectateController", "setCinematic", false)
	--[[ Input back only to a round with nothing over it. A menu opened over the
	     cutscene holds input itself and hands it back as it closes; switching it
	     on here would have the gun live under the menu. ]]
	if (state.preview or inRound()) and not Covering.anyOpen(true) then
		callController("InputController", "setEnabled", true)
	end
	if state.controls then
		pcall(function()
			state.controls:Enable()
		end)
	end
	if state.askedPause then
		holdPause(false)
	end
	if state.onDone then
		task.spawn(state.onDone)
	end
end

-- ── starting one ────────────────────────────────────────────────────────────

--[[
	Plays the cutscene. Returns false if one is already running or cutscenes
	are switched off.

	spec = {
		startedAt: number,     -- Workspace:GetServerTimeNow() of t = 0, shared by every client
		frame: {               -- CutsceneTimeline.Frame, without `door` (worked out here)
			lz, facing, inbound, outbound: Vector3, hover: number, board: Vector3,
			approachHeight: number?, cruiseHeight: number?, -- where previewFrame raises them (above)
		},
		boarders: { { model: Model, player: Player? } }?,   -- in boarding order
		preview: boolean?,     -- the debug preview: ends at Duration, holds the solo pause while
		                       -- it plays (see holdPause) and frees the player's controls after
		onDone: (() -> ())?,   -- after restore, however it ended
	}
]]
function CutsceneController:play(spec): boolean
	if run or not CUT.Enabled then
		return false
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end

	local state = {
		trove = Trove.new(),
		touched = {},
		lights = {},
		redSaved = {},
		boarders = {},
		startedAt = spec.startedAt or serverNow(),
		preview = spec.preview == true,
		onDone = spec.onDone,
		reduced = UiMotion.isReduced(),
		handheld = handheld(),
		mainAngle = 0,
		tailAngle = 0,
		savedFov = camera.FieldOfView,
		savedCFrame = camera.CFrame,
		openBlack = 0,
	}
	run = state

	local ok, err = pcall(function()
		local model, builtIn, pieces = buildHelicopter()
		state.model = model
		state.builtIn = builtIn
		state.trove:add(model)
		state.parts = resolveParts(model)
		--[[ As meshes, where they are here (CutsceneHelicopter): put over the
		     parts now that those have said where everything is, the airframe's
		     footprint too, which the runs to the door go round, and its box,
		     by which the map is kept out of its way (CutsceneClear). A fault
		     in it costs the film only them: it flies one built anew out of
		     parts. ]]
		if pieces then
			local dressed, follow = pcall(function()
				state.footprint = footprintOf(state)
				state.airframe = { require(script.Parent.CutsceneClear).airframe(model, state.parts) }
				return require(script.Parent.CutsceneHelicopter).dress(model, state.parts, pieces)
			end)
			if dressed then
				state.follow = follow
			else
				warnOnce(
					"dress",
					"the helicopter's meshes could not be put on, so the one out of parts flies: "
						.. tostring(follow)
				)
				model:Destroy()
				model = buildHelicopter(true)
				state.model = model
				state.trove:add(model)
				state.parts = resolveParts(model)
				state.footprint, state.airframe = nil, nil
			end
		end
		state.params = rayParams({ model })

		local frame = table.clone(spec.frame)
		local parked = CutsceneTimeline.parked(frame)
		frame.door = if state.parts.doorRest
			then parked:PointToWorldSpace(state.parts.doorRest)
			else parked.Position - parked.RightVector * 4
		-- The Away shot's camera beside the door seats, where the model has them (resolveParts).
		frame.rideEye, frame.rideLook = state.parts.rideEye, state.parts.rideLook
		state.frame = frame
		resolveBeacon(state, frame)
		--[[ And only where the cut into it keeps the line, Reduce Motion on and
		     off alike (CutsceneTimeline.rideKeepsLine), weighed once, now that
		     the mast the dust-off's camera keeps out of its view is known: a
		     helicopter that turned round to leave can cut from one side of the
		     screen to the other. There the dust-off's shot holds to the end,
		     as for a model without door seats. ]]
		if frame.rideEye and not CutsceneTimeline.rideKeepsLine(frame, state.parts.rideMiddle) then
			frame.rideEye, frame.rideLook = nil, nil
		end

		if state.parts.blur then
			state.parts.blur.Transparency = CUT.BlurTransparency
		end
		if state.parts.tailBlur then
			state.parts.tailBlur.Transparency = CUT.BlurTransparency
		end
		--[[ Over its blur disc a spinning rotor's blades go BladeFade more
		     see-through and cast no shadow, so at a low frame rate they read
		     more as a blur than as a strobing cross (the last shot rides
		     just under the main rotor). The blades are every part of the
		     rotor Model, but its disc, reaching out round its own pivot's up
		     axis further than 35% of the furthest reach of any (the disc left
		     out of that too): not the hub, the grips or the pitch links. A
		     rotor with no disc keeps its blades as they were built. Done after
		     resolveParts, which measures the rotors as built. ]]
		for _, rotor in
			{ { state.parts.mainRotor, state.parts.blur }, { state.parts.tailRotor, state.parts.tailBlur } }
		do
			local instance, disc = rotor[1], rotor[2]
			if instance and disc and instance:IsA("Model") then
				local axis = instance:GetPivot()
				local pieces, reach = {}, 0
				for _, piece in instance:GetDescendants() do
					if piece:IsA("BasePart") and piece ~= disc then
						local onRotor = axis:ToObjectSpace(piece.CFrame)
						local out = 0
						for corner = 0, 7 do
							local at = onRotor:PointToWorldSpace(
								piece.Size
									* Vector3.new(
										if corner % 2 == 0 then -0.5 else 0.5,
										if corner % 4 < 2 then -0.5 else 0.5,
										if corner < 4 then -0.5 else 0.5
									)
							)
							out = math.max(out, Vector3.new(at.X, 0, at.Z).Magnitude)
						end
						table.insert(pieces, { part = piece, out = out })
						reach = math.max(reach, out)
					end
				end
				if reach >= 0.5 then
					for _, entry in pieces do
						if entry.out > 0.35 * reach then
							entry.part.Transparency = 1 - (1 - entry.part.Transparency) * (1 - CUT.BladeFade)
							entry.part.CastShadow = false
						end
					end
				end
			end
		end
		if state.parts.spot and state.handheld then
			state.parts.spot.Shadows = false
		end

		-- The searchlight's shaft through the dark: a camera-facing beam from
		-- the lens to wherever it lands, as long and as wide at its far end as
		-- CutsceneTimeline.beam has it (driveHelicopter).
		if state.parts.lens then
			local start = Instance.new("Attachment")
			start.Name = "FL_BeamStart"
			start.Parent = state.parts.lens
			local anchor = Instance.new("Part")
			anchor.Name = "FL_BeamEnd"
			anchor.Anchored = true
			anchor.CanCollide = false
			anchor.CanQuery = false
			anchor.CanTouch = false
			anchor.Transparency = 1
			anchor.Size = Vector3.new(0.2, 0.2, 0.2)
			anchor.Parent = model
			local finish = Instance.new("Attachment")
			finish.Parent = anchor
			local beam = Instance.new("Beam")
			beam.Attachment0 = start
			beam.Attachment1 = finish
			beam.Color = ColorSequence.new(BEAM_COLOR)
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(0.7, 0.85),
				NumberSequenceKeypoint.new(1, 1),
			})
			beam.Width0 = 0.9
			beam.Width1 = CUT.BeamWidth
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Enabled = false
			beam.Parent = model
			-- With no edge to it, as light in dust is (Shared/Util/SoftShaft).
			state.beamInside = require(Shared.Util.SoftShaft).mist(beam)
			state.beam = beam
			state.beamEnd = anchor
		end

		-- Rotor wash: dust kicked off the ground round the landing zone.
		if not state.handheld then
			local pad = Instance.new("Part")
			pad.Name = "FL_RotorWash"
			pad.Anchored = true
			pad.CanCollide = false
			pad.CanQuery = false
			pad.CanTouch = false
			pad.Transparency = 1
			-- A flat block: the emitter's Cylinder shape stands on the part's Y,
			-- so this is a disc on the ground throwing dust outward.
			pad.Size = Vector3.new(22, 1, 22)
			pad.CFrame = CFrame.new(frame.lz + UP * 0.6)
			pad.Parent = Workspace.CurrentCamera
			state.trove:add(pad)
			--[[ The dust is the ground's own: grey off paving, brown off grass
			     and earth, pale off sand, white spray off snow, ice and water,
			     by the name of the material under the landing zone (one ray,
			     now); and DUST_COLOR off anything else (a map's plastic). ]]
			local paved = Color3.fromRGB(118, 120, 124)
			local dirt = Color3.fromRGB(124, 106, 82)
			local sand = Color3.fromRGB(190, 172, 138)
			local snow = Color3.fromRGB(224, 228, 234)
			local dustOf = {
				Concrete = paved,
				Asphalt = paved,
				Pavement = paved,
				Brick = paved,
				Cobblestone = paved,
				Slate = paved,
				Rock = paved,
				Basalt = paved,
				Granite = paved,
				Limestone = paved,
				Marble = paved,
				Pebble = paved,
				Metal = paved,
				CorrodedMetal = paved,
				DiamondPlate = paved,
				Wood = paved,
				WoodPlanks = paved,
				Grass = dirt,
				LeafyGrass = dirt,
				Ground = dirt,
				Mud = dirt,
				Sand = sand,
				Sandstone = sand,
				Snow = snow,
				Ice = snow,
				Glacier = snow,
				Water = Color3.fromRGB(210, 220, 228),
			}
			-- Stopping at terrain water, which state.params passes through (as the
			-- landing's own rays do, standing the landing zone on the bed under it).
			local wet = RaycastParams.new()
			wet.FilterType = Enum.RaycastFilterType.Exclude
			wet.FilterDescendantsInstances = state.params.FilterDescendantsInstances
			wet.IgnoreWater = false
			local ground = Workspace:Raycast(frame.lz + UP * 4, -UP * 12, wet)
			local dust = Instance.new("ParticleEmitter")
			dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
			dust.Color = ColorSequence.new(ground and dustOf[ground.Material.Name] or DUST_COLOR)
			-- Lit by the scene, but not all the way: at night it still reads, without glowing.
			dust.LightInfluence = 0.65
			dust.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			})
			dust.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 3),
				NumberSequenceKeypoint.new(1, 13),
			})
			dust.Lifetime = NumberRange.new(1.2, 2.2)
			dust.Speed = NumberRange.new(16, 30)
			dust.Acceleration = UP * 4
			dust.Drag = 2
			dust.RotSpeed = NumberRange.new(-40, 40)
			dust.Rotation = NumberRange.new(0, 360)
			dust.Shape = Enum.ParticleEmitterShape.Cylinder
			dust.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
			dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			dust.Rate = 0
			dust.Enabled = false
			dust.Parent = pad
			state.dust = dust
		end

		-- The rotor, from the helicopter itself so it pans and fades with distance.
		local definition, pitch, volume = rotorSoundDefinition()
		local id = if definition then AudioConfig.pickId(definition) else ""
		if id ~= "" and state.parts.base then
			local sound = Instance.new("Sound")
			sound.Name = "FL_Rotor"
			sound.SoundId = id
			sound.Looped = true
			sound.PlaybackSpeed = pitch * ((definition.pitchMin or 1) + (definition.pitchMax or 1)) / 2
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 30
			sound.RollOffMaxDistance = 700
			sound.Volume = 0
			--[[ Into this client's own effects, by hand: MainMenuController only
			     adopts sounds under SoundService, and this one plays from the
			     helicopter, so it would otherwise ignore the volume settings
			     and the mix's trim. Required here, not at the top, whose locals
			     are at their limit. ]]
			local trim = require(script.Parent.Parent.Audio.Buses):join(sound, "Effects")
			sound.Parent = state.parts.base
			state.sound = sound
			state.soundVolume = (definition.volume or 0.5) * volume * trim
			sound:Play()
		end

		-- A touch of film: graded colour and, off handhelds, a shallow focus.
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "FL_CutsceneGrade"
		grade.Contrast = 0.1
		grade.Saturation = -0.12
		grade.TintColor = Color3.fromRGB(236, 240, 255)
		grade.Parent = camera
		state.trove:add(grade)
		--[[ At night, moonlight on the airframe and a lift on that grade, so
		     the helicopter reads against the dark (CutsceneNight): built into
		     the helicopter and onto this grade, so the trove takes it all
		     down with them. Required here, not at the top, whose locals are
		     at their limit; and a fault in it costs the film only its night
		     light, never the escape. ]]
		local lit, rig = pcall(function()
			local Night = require(script.Parent.CutsceneNight)
			Night.search(state.parts.spot, state.beam)
			return Night.build({
				model = model,
				parts = state.parts,
				grade = grade,
				beam = state.beam,
				reduced = state.reduced,
				painted = state.follow ~= nil,
				own = state.builtIn == true,
				trove = state.trove,
			})
		end)
		if lit then
			state.night = rig
		else
			warnOnce(
				"night",
				"the night light could not be built, so the film plays without it: " .. tostring(rig)
			)
		end
		if not state.handheld then
			local dof = Instance.new("DepthOfFieldEffect")
			dof.Name = "FL_CutsceneFocus"
			dof.FarIntensity = DOF_FAR
			dof.NearIntensity = 0.15
			dof.InFocusRadius = 22
			dof.FocusDistance = 40
			dof.Parent = camera
			state.trove:add(dof)
			state.dof = dof
		end

		state.screen = buildScreen(state.preview, state.standInMast)
		state.trove:add(state.screen.gui)

		--[[ The people boarding: everybody else first and you last, so on your
		     screen yours is the one that climbs into the open door; no more
		     than PassengerCap, and those the cap leaves out are always others,
		     never you (CutsceneTimeline.boardingTeam: they fade out where they
		     stand). Who takes which place goes by where each stands
		     (CutsceneTimeline.boardOrder), so the runs cross as little as they
		     can: inside first, then the door's two seats
		     (CutsceneTimeline.boardingPlan). A plan that cannot be made is said
		     once, and everybody fades out where they stand instead. ]]
		local others, mine = {}, nil
		for _, entry in spec.boarders or {} do
			if entry.model then
				if entry.model == player.Character then
					mine = entry
				else
					table.insert(others, entry)
				end
			end
		end
		local team, left = CutsceneTimeline.boardingTeam(others, mine, CUT.PassengerCap)
		local spots = {}
		for _, entry in team do
			local root = entry.model:FindFirstChild("HumanoidRootPart")
			table.insert(
				spots,
				if root and root:IsA("BasePart") then root.Position else entry.model:GetPivot().Position
			)
		end
		local planned, plans, places = pcall(planBoarding, state, spots)
		if not planned then
			warnOnce("boardingPlan", "the boarding could not be planned: " .. tostring(plans))
			plans, places = {}, nil
		end
		local order = {}
		for index = 1, #team do
			table.insert(order, team[if places then places[index] else index])
		end
		for _, entry in left do
			table.insert(order, entry)
		end
		local count = #order
		for index, entry in order do
			local plan = plans[index]
			local seat = if plan and plan.place then plan.place.cframe else nil
			local boarder = {
				model = entry.model,
				player = entry.player,
				index = index,
				plan = plan,
				at = if plan then plan.at else CutsceneTimeline.boardAt(index, count),
				seat = seat,
				seated = false,
			}
			if plan then
				local made, standIn, reason = pcall(makeStandIn, entry.model, camera)
				if made and standIn then
					adoptStandIn(state, boarder, standIn, seat)
				else
					-- The second way, a body from their avatar, built off the frame.
					local why = tostring(if made then reason else standIn)
					task.spawn(standInLater, state, boarder, entry.model, camera, seat, why)
				end
			end
			table.insert(state.boarders, boarder)
		end
		--[[ Where Spotted stands, settled just before it from what is really
		     round the survivors (CutsceneSpotted), once: written on the
		     frame, so nothing of it outlives the cutscene. A fault in it costs
		     that shot only its new place: it plays from the usual one. ]]
		local watched, watch = pcall(function()
			return require(script.Parent.CutsceneSpotted).watch({
				frame = frame,
				centre = state.parts.centre,
				mast = state.mast or {},
				boarders = state.boarders,
				mine = player.Character,
				rays = function()
					return rayParams({ model })
				end,
				lift = aboveGround,
			})
		end)
		if watched then
			state.settleSpotted = watch
		else
			warnOnce("spotted", "Spotted's camera keeps its usual place: " .. tostring(watch))
		end
		--[[ And what of the map would hide it all, a tree over the lens or in
		     front of the helicopter, is not drawn while it does
		     (CutsceneClear). In the trove, which puts it back however this
		     ends; a fault in it costs the film only that. ]]
		local cleared, clear = pcall(function()
			return require(script.Parent.CutsceneClear).build({
				frame = frame,
				model = model,
				parts = state.parts,
				airframe = state.airframe,
				mast = state.mast or {},
				boarders = state.boarders,
				reduced = state.reduced,
				rays = function()
					return rayParams({ model })
				end,
				warn = warnOnce,
			})
		end)
		if cleared then
			state.clear = clear
			state.trove:add(clear.stop)
		else
			warnOnce("clear", "the film goes on with whatever stands in its way: " .. tostring(clear))
		end
		--[[ Each run planned again every frame until it starts (planRun), from
		     wherever its boarder has moved to, so it still arrives on time:
		     from RUN_AHEAD before the soonest a run usually starts
		     (RunMaxSeconds before its time) on; and before that, from
		     RUN_AHEAD before the soonest it could start at all (RunLongest: a
		     long way round, which CutsceneTimeline.runPlan starts early so it
		     is never run faster than RunSprint), once, and on every frame
		     while that plan starts sooner than RunWatch after the usual window
		     or the body itself moves (planLive). So one who walks off while
		     they wait starts as soon as their longer way needs, never late and
		     quicker than a sprint. The same ins give the same way (planRun's
		     key), so a boarder standing still costs next to nothing. ]]
		state.trove:connect(RunService.Heartbeat, function()
			local now = serverNow() - state.startedAt
			for _, boarder in state.boarders do
				local usual = boarder.at - CUT.RunMaxSeconds - RUN_AHEAD
				local soon = now >= usual
				if not soon and now >= boarder.at - CUT.RunLongest - RUN_AHEAD then
					local live = livePosition(boarder)
					soon = not boarder.probed
						or (boarder.runFrom or math.huge) < usual + CUT.RunWatch
						or (
							live ~= nil
							and (boarder.planLive == nil or (live - boarder.planLive).Magnitude > RUN_KEY)
						)
				end
				if boarder.standIn and not boarder.started and not boarder.failed and soon then
					boarder.probed = true
					local replanned, failure = pcall(planRun, state, boarder, now)
					if not replanned then
						warnOnce(
							"boardingRun",
							"a boarder's run could not be planned again: " .. tostring(failure)
						)
					end
				end
			end
		end)
	end)
	if not ok then
		warnOnce("build", "the cutscene could not be built: " .. tostring(err))
		restore(state)
		return false
	end
	--[[ A replay pressed during the last one's fade back up takes the screen
	     from it here, once it is built (a build that fails leaves that fade to
	     finish), and opens from the black it had reached. ]]
	local faded, level = pcall(endFadeUp)
	state.openBlack = if faded then level else 0

	--[[ Take the screen. The torch and the outlines go too: the torch is posed
	     on whatever the camera is every frame, after this cutscene places it,
	     so it would light every shot from the lens; and the outlines are drawn
	     from the camera through walls, which here is a lens on a mast. Both
	     ride OverlayController's cinematic switch with the HUD and the ability
	     aim, pushed to all of them before setCutscene returns, so they are off
	     in this frame, before the first shot; and given back only once neither
	     this nor an end-of-round card still has the screen. ]]
	callController("OverlayController", "setCutscene", true)
	callController("ViewmodelController", "setCinematic", true)
	callController("SpectateController", "setCinematic", true)
	callController("InputController", "setEnabled", false)
	pcall(hideOtherScreens, state)
	if state.preview then
		pcall(function()
			local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5))
			state.controls = module:GetControls()
			state.controls:Disable()
		end)
		-- The round holds still while it plays, if the server agrees: see holdPause.
		state.askedPause = true
		holdPause(true)
	end
	camera.CameraType = Enum.CameraType.Scriptable

	-- Exit 2: the round ending, or the server going back to the lobby.
	state.trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if Attributes.get(Workspace, GA.RoundState, ROUND.Lobby) ~= ROUND.InProgress then
			restore(state)
		end
	end)

	local last = os.clock()
	-- This screen's own start, which its opening black is held from (driveScreen).
	state.openedAt = last
	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, function()
		local now = os.clock()
		local dt = math.min(now - last, 0.1)
		last = now
		local t = serverNow() - state.startedAt
		--[[ Exit 1: the clock, whatever else happened. A preview ends as its
		     fade reaches black, since nothing else will end it; the real finale
		     is ended by the server's round about then, and ClientPad is only the
		     watchdog for a round that never ends. ]]
		if t > CUT.Duration + (if state.preview then 0 else CUT.ClientPad) then
			restore(state)
			return
		end
		-- Exit 4: an error is reported once and ends the cutscene.
		local stepped, failure = pcall(function()
			-- Before anything is placed: where Spotted stands, and where its light falls, until that is settled.
			if state.settleSpotted then
				local settled, done = pcall(state.settleSpotted, math.max(t, 0))
				if not settled then
					warnOnce("spotted", "Spotted's camera keeps its usual place: " .. tostring(done))
				end
				if done or not settled then
					state.settleSpotted = nil
				end
			end
			if not state.drawn then
				-- Its opening black counts from here: a screen that comes in at Spotted has just weighed every place at once.
				state.openedAt = os.clock()
			end
			local cf = driveHelicopter(state, math.max(t, 0), dt)
			placeCamera(state, math.max(t, 0), dt, cf:PointToWorldSpace(state.parts.centre))
			-- After the camera, which the moonlight is placed round (CutsceneNight).
			if state.night then
				local glowed, why = pcall(state.night.step, math.max(t, 0), cf)
				if not glowed then
					state.night = nil
					warnOnce(
						"nightStep",
						"the night light stopped, and the film goes on without it: " .. tostring(why)
					)
				end
			end
			driveScreen(state, math.max(t, 0))
			state.drawn = true
			driveBoarding(state, t, dt, cf)
			pulseRedLights(state)
			--[[ Held off every frame, not only at the start: a menu opened over
			     the cutscene (settings, the backpack) hands input back as it
			     closes, which would have the gun live behind the camera. ]]
			callController("InputController", "setEnabled", false)
		end)
		if not stepped then
			warnOnce("frame", "the cutscene stopped on an error: " .. tostring(failure))
			restore(state)
		end
	end)
	return true
end

-- FIND THE WAY OUT's film (ExitController) puts the other screens away and gives them back by these same two.
CutsceneController.hideScreens = hideOtherScreens
CutsceneController.returnScreens = returnScreens
-- And the film a Campaign round opens with (IntroController) seats copies of the team made as these are.
CutsceneController.copyCharacter = copyCharacter
CutsceneController.bodyFromDescription = bodyFromDescription
CutsceneController.prepareStandIn = prepareStandIn

-- Any of the three films: whoever stands down for this one stands down for the other two as well.
function CutsceneController:isRunning(): boolean
	local exit, intro = Registry.find("ExitController"), Registry.find("IntroController")
	return run ~= nil or (exit ~= nil and exit:isRunning()) or (intro ~= nil and intro:isRunning())
end

-- Exit 3.
function CutsceneController:stop()
	if run then
		restore(run)
	end
end

-- ── the preview ─────────────────────────────────────────────────────────────

local previewPending = false

--[[ Somebody on your side: everybody outside Versus; in Versus, whoever
     shares your role, by the server's own word for it. ]]
local function onYourSide(other: Player): boolean
	if Attributes.get(Workspace, GA.Mode, "") ~= GameModeConfig.Modes.Versus then
		return true
	end
	local theirs = other:GetAttribute(PA.VersusRole)
	return theirs == nil or theirs == player:GetAttribute(PA.VersusRole)
end

--[[
	Waits for a body standing on its own feet and for any screen over the round
	(the round-start loadout picker, the pause menu) to close, then plays it on
	this screen, with the local player boarding and every other survivor in
	sight.

	Waiting out the pause menu matters twice over: a preview started under it
	would find the pause already taken, and the menu's close would then release
	it halfway through the flight (and it cannot open over a running cutscene:
	see PauseController.open). `automatic` is the round-start preview, which
	plays only for a player alone in the server, because only they can have the
	round held still for it; in company it stands down, and only the replay key
	plays one.
]]
local function previewWhenReady(automatic: boolean?)
	if previewPending or run then
		return
	end
	if automatic and not alone() then
		return
	end
	--[[ Never by itself in a Campaign round, which ends in the real escape.
	     Its first wave is what starts a round-start preview, and a lone
	     player would be carried to the radio mast, past every light tower
	     the round asks them to light, to watch the finale's own flight
	     before any of it. The replay key still plays one there, as it does
	     anywhere: that is somebody asking for it. ]]
	if automatic and Attributes.get(Workspace, GA.Mode, "") == GameModeConfig.Modes.Campaign then
		return
	end
	previewPending = true
	task.spawn(function()
		--[[ The flag clears however this ends. An error anywhere in here (the
		     wait, the move to the mast, the frame) is caught and reported
		     once, rather than killing this thread with the flag still set
		     and the replay key dead for the rest of the session. ]]
		local ok, failure = pcall(function()
			--[[ The helicopter's meshes have a moment to get here first
			     (CutsceneHelicopter): nobody is waiting for a preview. ]]
			if not suppliedHelicopter() then
				pcall(function()
					require(script.Parent.CutsceneHelicopter).await(3)
				end)
			end
			local deadline = os.clock() + 25
			while os.clock() < deadline do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if not inRound() then
					break
				end
				-- The real escape has begun while this waited: it has the screen, and holds the body.
				if Workspace:GetAttribute(GA.CampaignState) == "Cutscene" then
					break
				end
				--[[ Never for the infected side of Versus: its ghost is no survivor
				     to put in a helicopter, and the spawn picker the preview would
				     hold off the screen is how that side plays. The mode is asked
				     first because the role outlives a match: the sides are kept for
				     the next one, through any Classic round in between. ]]
				if
					Attributes.get(Workspace, GA.Mode, "") == GameModeConfig.Modes.Versus
					and player:GetAttribute(PA.VersusRole) == Enums.Team.Infected
				then
					break
				end
				-- Somebody joined: nothing can be held still for them now.
				if automatic and not alone() then
					break
				end
				--[[ Not from a seat (a turret's, say): the move to the mast would
				     drag the seat along with the body sat in it. ]]
				local seated = humanoid ~= nil and humanoid.SeatPart ~= nil
				if root and humanoid and not seated and not Covering.anyOpen(true) then
					--[[ The whole team boards, wherever they are on the map: a stand-in
					     starts no further than RunFromMax from the door, so a teammate
					     across the map runs in from the edge of the shot. ]]
					local boarders = { { model = character, player = player } }
					for _, other in Players:GetPlayers() do
						local body = other.Character
						local humanoid = body and body:FindFirstChildOfClass("Humanoid")
						if
							other ~= player
							and body
							and body:FindFirstChild("HumanoidRootPart")
							and humanoid
							and humanoid.Health > 0
							and onYourSide(other)
						then
							table.insert(boarders, { model = body, player = other })
						end
					end
					--[[ At the radio mast, as the team would be at the real finale: you
					     are moved about ten studs from its foot, and the landing zone
					     is picked on your far side from it, clear of its guy wires,
					     with the flight in and out kept off the mast (previewFrame). ]]
					local prefer, mast = nil, nil
					local beacon = findFinaleBeacon()
					if beacon then
						local moved, foot, top = standNearMast(character, beacon)
						if foot and top then
							mast = { foot = foot, top = top }
						end
						if moved and foot then
							prefer = flat(root.Position - foot)
							--[[ The camera turned the way the body was, toward the mast,
							     so that is the way the round resumes facing: play()
							     keeps the camera's look for after, and the one it had
							     before the move means nothing at the mast. ]]
							local camera = Workspace.CurrentCamera
							if camera then
								local eye = camera.CFrame.Position
								camera.CFrame = CFrame.lookAt(eye, eye - prefer)
							end
						else
							warnOnce(
								"mastRoom",
								"no standing room was found near the Finale Beacon, so the preview plays where you are"
							)
						end
					end
					CutsceneController:play({
						startedAt = serverNow(),
						frame = previewFrame(root, prefer, mast),
						boarders = boarders,
						preview = true,
					})
					break
				end
				task.wait(0.25)
			end
		end)
		previewPending = false
		if not ok then
			warnOnce("previewFailed", "the preview could not start: " .. tostring(failure))
		end
	end)
end

function CutsceneController:init() end

function CutsceneController:start()
	--[[
		THE REAL FINALE. Once the team has survived the finale's last wave,
		Campaign's server stands everybody up (the dead brought back first),
		gives each player who boards a seat (FL_CampaignSeat), writes where the
		helicopter lands and who it turns its door to (FL_CampaignLZ and
		FL_CampaignHover at unlock, FL_CampaignBoard and FL_CampaignLZFacing
		again now) and then the start time, FL_CampaignCutsceneAt. Every screen
		fits the flight to those four itself, with the preview's own
		previewFrame, and plays it from that shared clock; a screen that starts
		up mid-cutscene comes in at the current shot (read once, below). Not
		for a player sitting in the menu, whether they walked out to it
		(LeftMatch) or joined too late to drop in: the cutscene lifts every
		other screen out of PlayerGui, the menu's with it. The start time going
		back to 0 (the round's teardown, or a command bar) stops it.

		Ahead of the preview's early return, since the real finale plays outside
		Studio too. Everything it needs lives in here or on the controller
		table: this file is near Luau's limit on top-level locals.
	]]
	local GuiService = game:GetService("GuiService")

	--[[ The radio mast the climb will take, as resolveBeacon finds it: the
	     highest of the lights Campaign tagged (ranksAbove, as every screen and
	     the server rank them) and the ground straight under it, through what it
	     stands on; else the map's Finale Beacon, found as the preview's
	     standNearMast finds it (mastFoot) but with nobody moved; else none,
	     and previewFrame weighs openness alone. ]]
	local function finaleMast(): { foot: Vector3, top: Vector3 }?
		local every = CollectionService:GetTagged(RED_LIGHT_TAG)
		local tagged = {}
		for _, each in every do
			if each:IsDescendantOf(Workspace) then
				tagged[each] = true
			end
		end
		local top, topLight = nil, nil
		for _, each in every do
			-- One light, however many of the parts inside it are tagged too.
			local outermost = tagged[each] == true
			local parent = each.Parent
			while outermost and parent and parent ~= Workspace do
				outermost = not tagged[parent]
				parent = parent.Parent
			end
			local centre = if outermost then centreOf(each) else nil
			if centre and (not top or CutsceneController.ranksAbove(centre, top)) then
				top, topLight = centre, each
			end
		end
		if top and topLight then
			local below = Workspace:Raycast(top - UP, -UP * 2000, rayParams(structureOf(topLight)))
			local ground = if below then below.Position.Y else top.Y - CUT.StandInMastHeight
			return { foot = Vector3.new(top.X, ground, top.Z), top = top }
		end
		local beacon = findFinaleBeacon()
		if beacon then
			local foot, beaconTop = mastFoot(beacon)
			if foot and beaconTop then
				return { foot = foot, top = beaconTop }
			end
		end
		return nil
	end

	--[[ Plays the real finale on this screen when it should, from wherever its
	     clock has got to. Everything the server chose is read first, and the
	     flight fitted to it, before anything is taken: a piece missing or a
	     fit that fails is said once and plays nothing (the server's own clock
	     and RoundService's watchdog still end the round). ]]
	local function playFinale()
		local startedAt = tonumber(Workspace:GetAttribute(GA.CampaignCutsceneAt)) or 0
		if startedAt <= 0 or (run ~= nil and not run.preview) then
			return
		end
		if Attributes.get(Workspace, GA.Mode, "") ~= GameModeConfig.Modes.Campaign or not inRound() then
			return
		end
		if player:GetAttribute(PA.LeftMatch) == true then
			return
		end
		--[[ Nor for a player sitting in the main menu, which nobody in the
		     round has open (walking out to it is LeftMatch, above): one who
		     joined too late to drop in waits there for the next round, and the
		     escape is the team's. Played, it would lift their menu, and shut
		     whatever panel they had open in it, for a flight they had no part
		     in. The results poster keeps off their menu for the same reason. ]]
		local menu = Registry.find("MainMenuController")
		if menu and typeof(menu.isOpen) == "function" then
			local asked, open = pcall(menu.isOpen, menu)
			if asked and open == true then
				return
			end
		end
		-- A very late joiner: it is over, whatever the round is doing.
		if serverNow() - startedAt > CUT.Duration + CUT.ClientPad then
			return
		end
		local fixed = {
			lz = Workspace:GetAttribute(GA.CampaignLZ),
			hover = Workspace:GetAttribute(GA.CampaignHover),
			board = Workspace:GetAttribute(GA.CampaignBoard),
			facing = Workspace:GetAttribute(GA.CampaignLZFacing),
		}
		if
			typeof(fixed.lz) ~= "Vector3"
			or typeof(fixed.hover) ~= "number"
			or typeof(fixed.board) ~= "Vector3"
			or typeof(fixed.facing) ~= "Vector3"
		then
			warnOnce(
				"finaleLanding",
				"the escape's landing zone was not published (FL_CampaignLZ, FL_CampaignHover, FL_CampaignBoard, "
					.. "FL_CampaignLZFacing), so this screen plays no cutscene"
			)
			return
		end
		local framed, frame = pcall(function()
			return previewFrame(nil, nil, finaleMast(), fixed)
		end)
		if not framed or typeof(frame) ~= "table" then
			warnOnce(
				"finaleFrame",
				"the escape's flight could not be fitted, so this screen plays no cutscene: "
					.. tostring(frame)
			)
			return
		end

		-- A preview still playing gives the screen up to it.
		if run then
			CutsceneController:stop()
		end
		--[[ And every panel that covers the round, closed first. The real
		     finale does not wait for them as a preview does, and one lifted out
		     of PlayerGui with the rest would stay modal through the flight and
		     after it: the cursor and a gamepad's focus held, input suppressed,
		     the vault reader's blur left in Lighting. Each close() gives those
		     back itself. ]]
		for _, name in Covering.Screens do
			local panel = Registry.find(name)
			if panel and typeof(panel.isOpen) == "function" and typeof(panel.close) == "function" then
				local asked, open = pcall(panel.isOpen, panel)
				if asked and open == true then
					local closed, why = pcall(panel.close, panel)
					if not closed then
						warnOnce(
							"finaleClose" .. name,
							name .. ":close failed as the escape began: " .. tostring(why)
						)
					end
				end
			end
		end

		-- Who boards: every player with a seat and a living body, in seat order.
		local seated = {}
		for _, other in Players:GetPlayers() do
			local seat = tonumber(other:GetAttribute(PA.CampaignSeat)) or 0
			local body = other.Character
			local humanoid = body and body:FindFirstChildOfClass("Humanoid")
			if
				seat > 0
				and body
				and body:FindFirstChild("HumanoidRootPart")
				and humanoid
				and humanoid.Health > 0
			then
				table.insert(seated, { seat = seat, model = body, player = other })
			end
		end
		table.sort(seated, function(a, b)
			return a.seat < b.seat
		end)
		local boarders = {}
		for _, row in seated do
			table.insert(boarders, { model = row.model, player = row.player })
		end

		--[[ The touch thumbstick has nothing to steer in the flight (the
		     server holds every boarder still), so it goes for the length of it
		     and comes back as it was, however the cutscene ends. A preview
		     leaves it alone. ]]
		local touchControls = GuiService.TouchControlsEnabled
		local played = CutsceneController:play({
			startedAt = startedAt,
			frame = frame,
			boarders = boarders,
			onDone = function()
				pcall(function()
					GuiService.TouchControlsEnabled = touchControls
				end)
			end,
		})
		if played then
			pcall(function()
				GuiService.TouchControlsEnabled = false
			end)
		end
	end

	--[[ The escape's black, ahead of its start time. FL_CampaignState turns
	     "Cutscene" the moment the finale's last wave ends, before the server
	     clears the horde and brings the dead back: it waits for this screen's
	     word (CampaignBlack), BlackWait at most. So this screen goes black at
	     once (over HoldFade, and says so once it is whole), for the same
	     players playFinale plays for, on the fade-up screen, which play()
	     then opens from (endFadeUp's level): one unbroken black from the last
	     wave to the mast. The HUD, the prompts and the torch go with it, and
	     the gun with input, as they go for the flight. Its end is booked as it
	     goes up, so nothing leaves it there: BlackHold with no flight to take
	     it, the state or the round moving on without one, the player walking
	     out, or a flight this screen cannot play, lifts it over the usual
	     fade. The touch thumbstick is left alone here: playFinale reads it to
	     put back after the flight. ]]
	local heldBlack: ScreenGui? = nil
	local function liftBlack()
		local held = heldBlack
		heldBlack = nil
		if not held then
			return
		end
		if fadeUp == held then
			local ended = Attributes.get(Workspace, GA.RoundState, ROUND.Lobby)
			local cardComing = ended == ROUND.Victory or ended == ROUND.TeamWipe
			-- From however black it got: it may still be fading in.
			pcall(fadeBackUp, 1 - endFadeUp(), if cardComing then UITheme.Motion.Cinematic else 0)
		end
		-- No flight took it over: everything it put away comes back.
		if not run then
			callController("OverlayController", "setCutscene", false)
			if inRound() and not Covering.anyOpen(true) then
				callController("InputController", "setEnabled", true)
			end
		end
	end
	local function holdBlack()
		-- FIND THE WAY OUT has a black and a film of its own (ExitController), and no helicopter.
		if heldBlack or CampaignConfig.wayOut() or not CUT.Enabled or (run ~= nil and not run.preview) then
			return
		end
		if Attributes.get(Workspace, GA.Mode, "") ~= GameModeConfig.Modes.Campaign or not inRound() then
			return
		end
		if player:GetAttribute(PA.LeftMatch) == true then
			return
		end
		local menu = Registry.find("MainMenuController")
		if menu and typeof(menu.isOpen) == "function" then
			local asked, open = pcall(menu.isOpen, menu)
			if asked and open == true then
				return
			end
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		if not playerGui then
			return
		end
		-- A preview still playing gives the screen up first, as playFinale has it.
		if run then
			CutsceneController:stop()
		end
		endFadeUp()
		local gui = Instance.new("ScreenGui")
		gui.Name = "FL_CutsceneFade"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = UITheme.DisplayOrder.Overlay + 2
		require(script.Parent.Parent.UI.SafeArea).bleed(gui)
		local black = Instance.new("Frame")
		black.Name = "Black"
		black.BorderSizePixel = 0
		black.BackgroundColor3 = Color3.new(0, 0, 0)
		black.BackgroundTransparency = 1
		black.Size = UDim2.fromScale(1, 1)
		black.Parent = gui
		gui.Parent = playerGui
		fadeUp = gui
		heldBlack = gui
		local info = TweenInfo.new(CUT.HoldFade, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		TweenService:Create(black, info, { BackgroundTransparency = 0 }):Play()
		callController("OverlayController", "setCutscene", true)
		callController("InputController", "setEnabled", false)
		task.delay(CUT.BlackHold, function()
			if heldBlack == gui then
				liftBlack()
			end
		end)
		-- Said once it is whole, so the board is never cleared under a half-black screen.
		task.delay(CUT.HoldFade, function()
			if heldBlack == gui then
				Remotes.Event.CampaignBlack:FireServer()
			end
		end)
	end
	trove:connect(Workspace:GetAttributeChangedSignal(GA.CampaignState), function()
		if Workspace:GetAttribute(GA.CampaignState) == "Cutscene" then
			holdBlack()
		elseif heldBlack then
			liftBlack()
		end
	end)
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if heldBlack and not inRound() then
			liftBlack()
		end
	end)
	trove:connect(player:GetAttributeChangedSignal(PA.LeftMatch), function()
		if heldBlack and player:GetAttribute(PA.LeftMatch) == true then
			liftBlack()
		end
	end)
	trove:add(function()
		local gui = heldBlack
		heldBlack = nil
		if gui then
			gui:Destroy()
		end
	end)

	--[[ The helicopter's meshes, asked for while the round that ends with it is
	     still young, and never waited for (CutsceneHelicopter). ]]
	local watching, fault = pcall(function()
		require(script.Parent.CutsceneHelicopter).watch(trove, function(): boolean
			return suppliedHelicopter() ~= nil
		end)
	end)
	if not watching then
		warnOnce("pieces", "the helicopter's meshes could not be asked for: " .. tostring(fault))
	end

	trove:connect(Workspace:GetAttributeChangedSignal(GA.CampaignCutsceneAt), function()
		if (tonumber(Workspace:GetAttribute(GA.CampaignCutsceneAt)) or 0) > 0 then
			playFinale()
			--[[ The flight took the black over (play() ended its slot and opens
			     from it), or this screen plays nothing and gives it back now. ]]
			if run and not run.preview then
				heldBlack = nil
			elseif heldBlack then
				liftBlack()
			end
		elseif run and not run.preview then
			-- Exit 3: the start time gone (the round's teardown, or a command bar).
			CutsceneController:stop()
		end
	end)
	--[[ A screen starting up mid-cutscene never sees the start time change.
	     Read once the rest of the client has started (deferred), from the shot
	     the shared clock has reached. A player who has just joined is sitting
	     in the main menu by then, so it plays for them only if that menu is
	     not up. ]]
	task.defer(playFinale)
	--[[ And asked again as the server lets somebody in to watch. Whoever's
	     connection dropped out of this round has a place in it at any stage, so
	     their menu is taken down again as their game finishes loading, and by
	     then the escape may be running: they looked at a team standing still
	     until the poster came. Deferred, because the menu closes on this same
	     message. ]]
	trove:connect(Remotes.Event.RoundInProgress.OnClientEvent, function()
		task.defer(playFinale)
	end)

	-- Studio only: a published game never plays the preview, whatever CampaignConfig.Debug says.
	if not RunService:IsStudio() then
		return
	end
	--[[ By itself at round start only with Debug.PreviewCutscene on (off as
	     committed, now that the real escape is in the game). The replay key
	     plays one either way, but not through Campaign's own escape: from the
	     hold (FL_CampaignState "Cutscene") a preview would move the character
	     the server is about to hold, and the real flight would stop it at T0. ]]
	if DEBUG.PreviewCutscene then
		local wasInRound = false
		local function onRoundState()
			local now = inRound()
			if now and not wasInRound then
				-- On its own only for a player alone in the server: see previewWhenReady.
				task.delay(1.5, previewWhenReady, true)
			end
			wasInRound = now
		end
		trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), onRoundState)
		onRoundState()
	end
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if
			not processed
			and input.KeyCode == DEBUG.PreviewReplayKey
			and inRound()
			and Workspace:GetAttribute(GA.CampaignState) ~= "Cutscene"
		then
			previewWhenReady(false)
		end
	end)
end

-- Exit 5.
function CutsceneController:destroy()
	self:stop()
	trove:destroy()
end

Registry.register("CutsceneController", CutsceneController)

return CutsceneController
