--!nonstrict
--[[
	CutsceneHelicopter — the helicopter of the escape as it was modeled in Blender, over the one built out of
	parts, where the place has it.

	The model out of parts (Shared/Models/HelicopterModel) stays what flies: its middle, its seats, its door, its
	lamps and its pivots are what the film goes by, and it is built, measured and found its way about in as ever
	(CutsceneController: buildHelicopter, resolveParts). Only then does `dress` put the meshes in and take out the
	parts they are drawn over. What is left of those is what the film moves, lights or asks for by name (STAYS),
	and what no mesh has: the lamps, the lettering, the blur over the blades.

	── ALL OF IT OR NONE ───────────────────────────────────────────────────────
	The hull has no inside without the cabin's walls, and the walls no outside. So the meshes fly together or not
	at all (`pieces`): each of PIECES has to be there with its pictures, or the escape is what it is without an
	import. That list is this file's own because it has to say what becomes of each; the server's (ImportedSet)
	says which came in well, and lays nothing else ready.

	── NO RED CROSS ────────────────────────────────────────────────────────────
	The red cross is a protected emblem, and no game may show it. The first of the files that were imported has it in
	its pictures, on the hull and on the slid door, and a red box with a white cross in the cabin, which is no better;
	and no script can change what a SurfaceAppearance shows. So on a mesh that does not say it was painted anew (FilmPieces.Repainted) the parts that
	are there anyhow stay: a life ring on a plate and a green box, a little larger than what is painted and just in
	front of it (`coveredBy`). On one that was painted anew they go like every other part a mesh is drawn over.

	── WHEN THEY ARE ASKED FOR ─────────────────────────────────────────────────
	In the background, and never by the film itself: early in a Campaign round that ends with a helicopter, once
	it has settled, and once more as its last wave ends, under the black before the flight: what the engine has
	kept is there at once, and what it has thrown out of memory in the meantime comes again. That black is short,
	and an answer can take longer than it even for what is all there. So while the second one is out the first one
	counts, and only a no takes it back. What has never been there when the flight begins is not waited for. A
	preview in Studio, which nobody is waiting for, gives them a few seconds (`await`).
	Nothing is asked for where the owner's own helicopter flies.

	── AND ITS PAINT ───────────────────────────────────────────────────────────
	Asking brings the shapes and not the pictures: those come when a mesh is first drawn, and until then it is
	white (Effects/PaintAhead has the why). So the meshes are drawn in a corner nobody sees, twice as well: for a
	while as soon as they are here, early in the round, and again from the finale on until the flight begins, for
	what has been thrown out of memory in between. (The film takes that corner away with every other screen as it
	begins. The copies in it stay until the flight is well under way, so their pictures are still somebody's.)
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local FilmPieces = require(Shared.Util.FilmPieces)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)

local ImportedPieces = require(script.Parent.ImportedPieces)
local PaintAhead = require(script.Parent.PaintAhead)

local GA = Attributes.Game

-- So long after a round has begun they are asked for: by then the map, the guns and the first film are in.
local SETTLED = 20
-- And looked again this often while another film has the screen.
local FILM_AGAIN = 3
-- How long they are given to come before they are drawn, for the first time and in the finale.
local COME = 30
-- How long they are drawn the first time, how long a few of them at a time, and how far into the flight.
local FIRST, EACH, FLYING = 20, 0.5, 12
-- And for a preview: the least and the most that is waited for the pictures, the first time one is asked for.
local PREVIEW, PREVIEW_MOST, PREVIEW_EACH = 2, 4, 0.1

--[[ Every piece, by its name without the set's prefix, and where it goes:
       hull    fixed to the airframe, in its frame
       main    into the main rotor, and `tail` into the tail rotor, with which it turns
       glass   the panes, without a picture
       beam    follows the searchlight ]]
local PIECES = table.freeze({
	Hull = "hull",
	Cowling = "hull",
	Boom = "hull",
	DoorSlid = "hull",
	Skids = "hull",
	Cabin = "hull",
	Seats = "hull",
	Cockpit = "hull",
	Panel = "hull",
	Kit = "hull",
	Glass = "glass",
	MainRotor = "main",
	MainBlades = "main",
	TailRotor = "tail",
	TailBlades = "tail",
	Searchlight = "beam",
})

local ALL = 0
for _ in PIECES do
	ALL += 1
end

--[[ What throws no shadow: what stands inside the hull, which throws one for all of it, what is glass, what is too
     small (the parts there throw none either), and what is in front of the searchlight's own lamp. ]]
local NO_SHADOW = {
	Cabin = true,
	Seats = true,
	Cockpit = true,
	Panel = true,
	Kit = true,
	Glass = true,
	MainRotor = true,
	TailRotor = true,
	TailBlades = true,
	Searchlight = true,
}

--[[ What stays of the parts, by name; everything else is drawn by a mesh and goes. `false` is there and not to be seen:
     something turns with it. ]]
local STAYS = {
	-- What the film knows the helicopter by. (Not to be seen as they are.)
	["Base"] = true,
	["Door"] = true,
	["Cabin"] = true,
	["Nose"] = true,
	["Seat 1"] = true,
	["Seat 2"] = true,
	["Seat 3"] = true,
	["Seat 4"] = true,
	["Seat 5"] = true,
	["Seat 6"] = true,
	-- Its lamps, with the lights in them. The meshes have a bed or a ring for each.
	["Cabin Light"] = true,
	["Night Lamp"] = true,
	["Formation Light"] = true,
	["Step Strip"] = true,
	["Nav Light"] = true,
	["Tail Light"] = true,
	["Anti-Collision Light"] = true,
	["Door Light"] = true,
	["Door Light Lens"] = true,
	-- The lens of the searchlight sits in the mesh's ring, and its housing is what the film aims.
	["Searchlight"] = true,
	["Searchlight Housing"] = false,
	-- The words on its tail.
	["Lettering"] = true,
	-- The blur of the blades. A rotor's hub is its PrimaryPart, and its pivot.
	["Rotor Blur"] = true,
	["Tail Rotor Blur"] = true,
	["Main Rotor Hub"] = false,
	["Tail Rotor Hub"] = false,
}

--[[ Which mesh had a cross painted where this part is: the life rings lie on the hull's right side and on the slid door,
     which is on the left, and the first-aid box hangs in the cabin. `at` is the part's place in the airframe. ]]
local function coveredBy(name: string, at: Vector3): string?
	local begins = string.sub(name, 1, 9)
	if begins == "Life Ring" then
		return if at.X > 0 then "Hull" else "DoorSlid"
	elseif begins == "First Aid" then
		return "Kit"
	end
	return nil
end

-- The panes, as those of the parts are.
local PANE = Color3.fromRGB(30, 46, 52)
local PANE_CLEAR, PANE_SHINE = 0.6, 0.3

-- The green of a first-aid sign.
local FIRST_AID = Color3.fromRGB(0, 128, 76)

--[[ The screens and dials of the cockpit are one mesh with its own picture, and nothing with a picture glows by itself.
     Plates of Neon behind it, half clear, would wash the drawings out, and through the windscreen would be all there
     is: Roblox leaves out what is half clear behind Glass. So a lamp stands before them, over the dashboard's edge,
     strong enough that what is bright in the picture is bright, and too short to leave the cockpit. It stands under a
     stud from the screens, where Brightness 0.6 is white on white: with more the drawings burn out. Where it stands is
     told from the marker in the nose. ]]
local PANEL_LAMP =
	{ at = Vector3.new(0, 0.75, 1.1), color = Color3.fromRGB(196, 255, 224), range = 5, brightness = 0.6 }

local CutsceneHelicopter = {}

local asked = nil -- what ImportedPieces has under way, or has
local before: { [string]: any }? = nil -- what had come when they were last asked for, if that was all of it
local round = 0 -- which round they are being asked for: another ends the wait for the last one's
local drawing: (() -> ())? = nil -- what ends their being drawn ahead, while they are
local drawn = false -- whether they have been, for long enough, since the game began

--[[ Asks for the meshes, all of them, also for those that have come before. ]]
function CutsceneHelicopter.ask()
	before = CutsceneHelicopter.pieces()
	if asked then
		asked:destroy()
	end
	asked = ImportedPieces.load({ { set = FilmPieces.Helicopter, flat = NO_SHADOW, far = true } })
end

--[[ The meshes, by name, if every one of them is there now; else nil. One that has come before and whose second answer
     is still out is there. ]]
function CutsceneHelicopter.pieces(): { [string]: any }?
	local came = if asked then asked:ready(0, function() end) else {}
	for name in PIECES do
		if not came[name] then
			if not before or not asked:awaits(name) then
				return nil
			end
			came[name] = before[name]
		end
	end
	return came
end

--[[ Says in the Output which helicopter flies, and why: with `pieces`, or without them. ]]
function CutsceneHelicopter.say(pieces: { [string]: any }?)
	local total, short = 0, {}
	if asked then
		total, short = asked:short()
	end
	local what
	if pieces then
		what = string.format("out of Blender flies, all %d meshes of it", ALL)
	elseif total == 0 then
		what = "out of parts flies: the place has no meshes of it (docs/CAMPAIGN.md)"
	elseif total < ALL then
		what = string.format("out of parts flies: the place has %d of the %d meshes", total, ALL)
	else
		what = "out of parts flies, for these meshes did not come in time: " .. table.concat(short, ", ")
	end
	print("[Cutscene] the helicopter " .. what)
end

-- They are drawn ahead no longer.
local function rest()
	local stop = drawing
	drawing = nil
	if stop then
		stop()
	end
end

--[[ Draws them where nobody sees it, a few at a time and each lot for `each` seconds, until `rest`. False when they
     are not all here: then the helicopter out of parts flies, which has no pictures. ]]
local function paint(each: number): boolean
	local pieces = CutsceneHelicopter.pieces()
	rest()
	if not pieces then
		return false
	end
	local parts = {}
	for name, where in PIECES do
		-- (The panes go without theirs.)
		if where ~= "glass" then
			for _, row in pieces[name].parts do
				table.insert(parts, row.part)
			end
		end
	end
	drawing = PaintAhead.start(parts, each)
	return true
end

-- Whether the engine has nothing more to fetch, as far as it says: it counts whatever anybody has asked for.
local function quiet(): boolean
	local ok, left = pcall(function()
		return ContentProvider.RequestQueueSize
	end)
	return not ok or typeof(left) ~= "number" or left <= 0
end

--[[ For a preview: asks for them, and gives them `seconds`; and the first time their pictures a few more. ]]
function CutsceneHelicopter.await(seconds: number)
	CutsceneHelicopter.ask()
	asked:ready(seconds, function() end)
	if drawn or not paint(PREVIEW_EACH) then
		return
	end
	local mine = drawing
	local began = os.clock()
	repeat
		task.wait()
		local gone = os.clock() - began
	until gone >= PREVIEW_MOST or gone >= PREVIEW and quiet()
	drawn = true
	-- (And on for a while: by then the film has them itself. Not if a finale has begun meanwhile: then they are its own.)
	task.delay(FLYING, function()
		if drawing == mine then
			rest()
		end
	end)
end

--[[ Dresses `model`, one out of HelicopterModel at rest whose parts resolveParts has found, in `pieces`. Answers what
     has to be done in every frame once the searchlight is aimed. An error in here leaves a model nobody can fly any
     more: the caller builds a new one out of parts. ]]
function CutsceneHelicopter.dress(model: Model, parts: { [string]: any }, pieces: { [string]: any }): () -> ()
	local home = model:GetPivot()
	local into = { main = parts.mainRotor, tail = parts.tailRotor }
	local beam = {}
	for name, where in PIECES do
		local piece = pieces[name]
		local holder = into[where] or model
		local list = if where == "glass"
			then piece:plain(home, holder, Enum.Material.Glass, PANE)
			else piece:stand(home, holder)
		for _, each in list do
			-- Not by the piece's own name: the film knows some of the parts by the same.
			each.part.Name = FilmPieces.Helicopter.Prefix .. name
			if where == "glass" then
				each.part.Transparency = PANE_CLEAR
				each.part.Reflectance = PANE_SHINE
			elseif where == "beam" then
				table.insert(beam, each)
			end
		end
	end

	-- Whether every mesh of that piece has the picture it is to have.
	local function repainted(name: string): boolean
		for _, row in pieces[name].parts do
			if row.part:GetAttribute(FilmPieces.Repainted) ~= true then
				return false
			end
		end
		return true
	end
	local gone = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and string.sub(part.Name, 1, 3) ~= FilmPieces.Helicopter.Prefix then
			local stays = STAYS[part.Name]
			local covers = coveredBy(part.Name, home:PointToObjectSpace(part.Position))
			if covers and not repainted(covers) then
				stays = true
			end
			if stays == nil then
				table.insert(gone, part)
			elseif stays == false then
				part.Transparency = 1
				part.CastShadow = false
			end
		end
	end
	for _, part in gone do
		part:Destroy()
	end

	local nose = model:FindFirstChild("Nose")
	local stand = Instance.new("Attachment")
	stand.Name = "FL_PanelLamp"
	stand.Position = PANEL_LAMP.at
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = PANEL_LAMP.color, PANEL_LAMP.range, PANEL_LAMP.brightness
	lamp.Shadows = false
	lamp.Parent = stand
	stand.Parent = nose

	--[[ The searchlight's mesh looks along its own -Z, upright in the airframe however that is banked: its cable hangs
	     from the same place all the way. The part it follows has its beam along X. ]]
	local housing = parts.housing
	return function()
		local at = housing.Position
		local frame = CFrame.lookAt(at, at + housing.CFrame.RightVector, model:GetPivot().UpVector)
		for _, each in beam do
			each.part.CFrame = frame * each.offset
		end
	end
end

--[[ `model` is a copy of a helicopter somebody has put in Assets as theirs. If that is the game's own (studio-scripts/
     BuildHelicopter.lua makes one) and from before alpha 79, it has the red crosses, out of parts: those go, which leaves
     its white plates, and its first-aid box is green. Of any other model nothing is touched: what goes has the names of
     the game's own parts, and the plates beside it. ]]
function CutsceneHelicopter.uncross(model: Model)
	local crosses = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or not part.Parent then
			continue
		elseif part.Name == "Cross" and part.Parent:FindFirstChild("Cross Plate") then
			table.insert(crosses, part)
		elseif part.Name == "First Aid Kit" and part.Parent:FindFirstChild("First Aid Cross") then
			part.Color = FIRST_AID
		end
	end
	for _, part in crosses do
		part:Destroy()
	end
end

-- Whether a round is on that ends with a helicopter.
local function flightAhead(): boolean
	return CampaignConfig.Cutscene.Enabled
		and Attributes.get(Workspace, GA.RoundState, Enums.RoundState.Lobby) == Enums.RoundState.InProgress
		and Attributes.get(Workspace, GA.Mode, "") == GameModeConfig.Modes.Campaign
		and not CampaignConfig.wayOut()
end

--[[ Has the meshes ready for the end of every such round, for as long as `trove` lives. `own` says whether the owner's
     own helicopter flies instead. ]]
function CutsceneHelicopter.watch(trove: any, own: () -> boolean)
	local ahead = false
	local flight = 0 -- and which finale they are being drawn for
	local function look()
		if flightAhead() == ahead then
			return
		end
		ahead = not ahead
		round += 1
		local this = round
		if not ahead then
			flight += 1
			rest()
			return
		end
		task.delay(SETTLED, function()
			-- (Any of the films: the one a round opens with asks for a houseful of its own.)
			local films = Registry.find("CutsceneController")
			while round == this and films and films:isRunning() do
				task.wait(FILM_AGAIN)
			end
			if round ~= this or own() then
				return
			end
			CutsceneHelicopter.ask()
			asked:ready(COME, function() end)
			if round == this and not drawing and paint(EACH) then
				local mine = drawing
				task.wait(FIRST)
				drawn = true
				if drawing == mine then
					rest()
				end
			end
		end)
	end

	--[[ Again for the flight: from the finale on, which is a minute or more before it, and on into it. ]]
	local function finale()
		local state = Workspace:GetAttribute(GA.CampaignState)
		if state == "Finale" and flightAhead() and not own() then
			flight += 1
			local this = flight
			task.spawn(function()
				if not asked then
					CutsceneHelicopter.ask()
				end
				asked:ready(COME, function() end, os.clock())
				if flight == this then
					paint(EACH)
				end
			end)
		elseif state == "Cutscene" then
			local this = flight
			task.delay(FLYING, function()
				if flight == this then
					-- (Nor any more after this, for those that were still on their way.)
					flight += 1
					rest()
				end
			end)
		else
			-- Another round, or this one lost.
			flight += 1
			rest()
		end
	end
	for _, name in { GA.RoundState, GA.Mode, GA.CampaignState } do
		trove:connect(Workspace:GetAttributeChangedSignal(name), look)
	end
	trove:connect(Workspace:GetAttributeChangedSignal(GA.CampaignState), function()
		if Workspace:GetAttribute(GA.CampaignState) == "Cutscene" and flightAhead() and not own() then
			round += 1
			CutsceneHelicopter.ask()
		end
		finale()
	end)
	trove:add(function()
		round += 1
		flight += 1
		rest()
		if asked then
			asked:destroy()
		end
		asked, before = nil, nil
	end)
	look()
	-- (For somebody who comes in the middle of the finale.)
	finale()
end

return CutsceneHelicopter
