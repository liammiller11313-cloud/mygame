--!nonstrict
--[[
	IntroController — THE LAST QUIET NIGHT, the film a Campaign round opens with, on this screen.
	What is in it and when is IntroConfig's; this runs it.

	── WHEN ────────────────────────────────────────────────────────────────────
	The server says who is to see it (FL_Intro on the Player, Round/Campaign/Intro), before it
	says that the round is starting. So this goes black in the frame the menu gives way, and
	nobody sees the map first. Behind that black the house is built, over as many frames as it
	takes, and the voices are asked for; it opens as soon as they are there, or after
	VOICE_WAIT without them. A film without voices is the same film, read.

	── ONE CLOCK ───────────────────────────────────────────────────────────────
	`t` is film time and the only thing any part of it goes by. It stands still at PressAt, on
	the couch with the remote in your hand, until you turn the TV on, or do not. A frame that
	took long moves it on by STEP at the most, or a tablet that is thinking would jump over the
	slam it was thinking about.

	── TAKING THE SCREEN, AND GIVING IT BACK ───────────────────────────────────
	As ExitController does it, and through the same doors: OverlayController's cinematic
	switch, CutsceneController's two screen helpers, and CutsceneController:isRunning, which
	answers for this film too. One function gives everything back (`out`), once, however the
	film ends: over, skipped, an error in any part of it, the round gone, this player gone to
	the menu, the server done waiting, or LONGEST after it began. Each step of it stands alone.
	The first thing it does is tell the server, because the others are waiting for that.

	A part of the film that throws ends the film, and the round is there. The one exception is
	the voices, whose end nobody would notice.

	── THE MESHES, BEFORE IT ───────────────────────────────────────────────────
	The house and the street are meshes where the place has them, with pictures, and a tablet on a
	slow line needs longer for those than a black screen can last. So they are asked for while the
	lobby counts down to a Campaign round (`foresee`), by whoever will see its film: that is the
	first this screen hears of it. The film takes them over as it is built, and waits for the rest
	from there as long as it always did. When there is no film after all they are let go. And a
	house that cannot be built with them is built again without.

	── AFTER IT ────────────────────────────────────────────────────────────────
	Whatever opens by itself at the ready gate (the loadout picker, TONIGHT'S JOB,
	REQUISITIONS) asks `holds` first, and hears `ended` when it is their turn. And what the
	round said in the moment it began (the radio, what is different about tonight) is said once
	more: the captions are emptied as a film takes the screen (SubtitleController).

	The round's own end comes before a film that only the test switch asked for.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local IntroConfig = require(Shared.Config.IntroConfig)
local MapConfig = require(Shared.Config.MapConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Parent.UI.Covering)
local FreeCursor = require(script.Parent.Parent.UI.FreeCursor)
local UiMotion = require(script.Parent.Parent.UI.UiMotion)

-- What the film is made of.
local PARTS = script.Parent.Intro

local GA = Attributes.Game
local PA = Attributes.Player
local ROUND = Enums.RoundState

local RENDER_NAME = "FL_Intro"
-- After Roblox's camera and CameraController's offsets, as the other two films are.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 2

-- How long the voices, and the others' bodies, are waited for under the black.
local VOICE_WAIT = 2.5
local BODY_WAIT = 1.6
-- And the house and the street, where the place has them as meshes: from the first black on, however long ago they
-- were asked for, and what is not there by then is built out of parts (Intro/RoomImported).
local MESH_WAIT = 3
-- What the building may take of one frame, in seconds.
local BUDGET = 0.007
-- The most one frame can move the film on.
local STEP = 0.12
local FADE_BACK = 0.8
local SKIP_FADE = 0.45
-- From the first black to the end, whatever happens: past the server's own patience.
local LONGEST = IntroConfig.Server.Longest + 4
-- How far off the server's word may be and still be about now: a tablet that was asleep.
local STALE = 45

local PRESS = IntroConfig.PressAt
local DARK = 53.7
for _, shot in IntroConfig.Shots do
	if shot.name == "Black" then
		DARK = shot.from
	end
end

-- What skips, held: one on the keyboard and one on a controller, and what stands on them is Intro/Titles'.
local SKIP_KEYS = { [Enum.KeyCode.Space] = true, [Enum.KeyCode.ButtonB] = true }
-- Keys that are for something else, or for nothing: not a press on the remote.
local NOT_A_PRESS = {
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.Unknown] = true,
	[Enum.KeyCode.Print] = true,
	[Enum.KeyCode.LeftSuper] = true,
	[Enum.KeyCode.RightSuper] = true,
	[Enum.KeyCode.LeftAlt] = true,
	[Enum.KeyCode.RightAlt] = true,
	[Enum.KeyCode.Tab] = true,
	[Enum.KeyCode.ButtonStart] = true,
	[Enum.KeyCode.ButtonSelect] = true,
	[Enum.KeyCode.F11] = true,
	[Enum.KeyCode.F12] = true,
}
local PRESSES = {
	[Enum.UserInputType.Keyboard] = true,
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.Touch] = true,
}

local player = Players.LocalPlayer

local IntroController = {}
-- The film is off this screen, or there was none: whatever waited for it may come.
IntroController.ended = Signal.new()

local trove = Trove.new()
local film: any = nil
-- The word of the server that was answered already: one film for each.
local answered: any = nil
-- Somebody was told to wait (holds), and has to hear when it is over.
local owed = false
-- What the round has said since the server's word came, as it was sent.
local heard: { any } = {}
local MOST_HEARD = 3

-- The meshes, asked for ahead of a film that is coming (`foresee`). A film takes them, and then they are its own.
local ahead: any = nil
-- Whether the server has shown this player a round's film: it does that once.
local had = false
-- What it said last of the round to come: true while that is a Campaign round.
local coming = false
local foresee: () -> ()

local warned: { [string]: boolean } = {}

local function guarded(what: string, step: () -> ()): boolean
	local ok, why = pcall(step)
	if not ok and not warned[what] then
		warned[what] = true
		warn(string.format("[IntroController] %s: %s", what, tostring(why)))
	end
	return ok
end

local function callController(name: string, method: string, ...): any
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller, ...)
		if ok then
			return answer
		elseif not warned[name .. method] then
			warned[name .. method] = true
			warn(string.format("[IntroController] %s:%s failed: %s", name, method, tostring(answer)))
		end
	end
	return nil
end

-- "Round", "Test", "Voices" (or "Voices:Dana"), or nil: whether this player is to see it, and why.
local function word(): string?
	local said = player:GetAttribute(PA.Intro)
	return if typeof(said) == "string" and said ~= "" then said else nil
end

local function running(): boolean
	local round = Attributes.get(Workspace, GA.RoundState, ROUND.Lobby)
	return round == ROUND.Starting or round == ROUND.InProgress
end

--[[ Which of the server's words this is: the time it began. By this it is told from the last
     one, and not by its being taken back in between, which a screen can miss. ]]
local function turn(): number
	return tonumber(Workspace:GetAttribute(GA.IntroAt)) or 0
end

-- The menu is still up, over a round this player is in: it goes in a moment, and the film with it.
local function menuOpen(): boolean
	return callController("MainMenuController", "isOpen") == true
end

local function scheme(): string
	return callController("InputController", "getScheme") or "Desktop"
end

-- ── giving everything back ──────────────────────────────────────────────────

--[[ What is on the glass lifts off the round, by itself: the film is over by then. ]]
local function liftOff(run: any, seconds: number)
	local titles = run.titles
	-- Booked before the tweens, so nothing can leave it up.
	task.delay(seconds + 0.05, function()
		titles:destroy()
	end)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	for _, each in titles:fades() do
		TweenService:Create(each[1], info, { [each[2]] = 1 }):Play()
	end
end

--[[ The one way out of a film, however it ended. Each step stands alone: one that fails costs none of the others. ]]
local function out(run: any, why: string)
	if run.done then
		return
	end
	run.done = true
	run.why = why
	if film == run then
		film = nil
	end
	-- First of all, for everybody who is waiting.
	guarded("word", function()
		if run.said == "Round" then
			Remotes.Event.IntroDone:FireServer()
		end
	end)
	guarded("render", function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
	guarded("glass", function()
		run.titles:close(why == "over")
	end)
	guarded("screens' watch", function()
		run.trove:destroy()
	end)
	-- The film itself, the last thing made first.
	for _, name in { "voice", "sounds", "cast", "tv", "room", "furniture", "night" } do
		local part = run[name]
		run[name] = nil
		local gone = part ~= nil and guarded(name, function()
			part:destroy()
		end)
		if name == "sounds" and not gone then
			-- Some of them never end by themselves, and some are there before all of them are made.
			guarded("sounds left", function()
				for _, sound in SoundService:GetChildren() do
					if sound:IsA("Sound") and string.sub(sound.Name, 1, 8) == "FL_Intro" then
						sound:Destroy()
					end
				end
			end)
		end
	end
	guarded("set", function()
		if run.set then
			run.set:Destroy()
		end
	end)
	guarded("camera", function()
		local camera = Workspace.CurrentCamera
		if not run.shooting or not camera then
			return
		end
		camera.CFrame = run.cframe
		camera.CameraType = Enum.CameraType.Custom
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.FieldOfView = run.fieldOfView
		camera.Focus = camera.CFrame
	end)
	guarded("thumbstick", function()
		if run.touchControls ~= nil then
			GuiService.TouchControlsEnabled = run.touchControls
		end
	end)
	guarded("legs", function()
		if run.controls then
			run.controls:Enable()
		end
	end)
	guarded("cursor", function()
		FreeCursor.giveBack(run.cursor)
	end)
	guarded("screens", function()
		local flight = Registry.find("CutsceneController")
		if flight and flight.returnScreens then
			flight.returnScreens(run)
		end
	end)
	local lifted = guarded("black", function()
		liftOff(run, if why == "over" then FADE_BACK else SKIP_FADE)
	end)
	if not lifted then
		guarded("glass gone", function()
			run.titles.gui:Destroy()
		end)
	end
	callController("OverlayController", "setCutscene", false)
	callController("ViewmodelController", "setCinematic", false)
	callController("SpectateController", "setCinematic", false)
	if running() then
		for _, line in run.captions do
			callController("SubtitleController", "say", line.speaker, line.text, line.duration)
		end
	end
	-- Input only to a round with nothing over it: a panel holds it itself, and hands it back as it closes.
	guarded("input", function()
		if running() and not Covering.anyOpen(true) then
			callController("InputController", "setEnabled", true)
		end
	end)
	callController("IdleController", "again")
	callController("Buses", "setFilm", false)
	-- (It may have ended before it was built, or another may be coming.)
	foresee()
	owed = false
	IntroController.ended:fire()
end

-- ── building it, under the black ────────────────────────────────────────────

-- What the news and the title call the place this round is in.
local function placeOf(): (any, string, string)
	local id = Attributes.get(Workspace, GA.CurrentMap, "")
	local places: any = IntroConfig.Places
	local map = MapConfig.get(id)
	local name = if map then map.displayName else "THE CITY"
	local place = places[id] or { said = if map then map.displayName else "the city", ticker = {} }
	local line = if CampaignConfig.wayOut()
		then IntroConfig.Words.WayOutLine
		else CampaignConfig.Copy.ModeLine
	return place, name, line
end

--[[ Who is on the couch: everybody of the round. In a test, everybody in the server. ]]
local function roster(run: any): { Player }
	local list = {}
	for _, other in Players:GetPlayers() do
		local there = Attributes.get(other, PA.State, "Spectating") ~= Enums.SurvivorState.Spectating
		if other == player or run.said == "Test" or (there and other:GetAttribute(PA.LeftMatch) ~= true) then
			table.insert(list, other)
		end
	end
	return list
end

--[[ The whole of it, on a thread of its own that gives the frame back whenever it has had its
     share. An error in here is an error in the film. ]]
local function build(run: any)
	local began = os.clock()
	local function breathe()
		if run.done then
			-- Nobody is waiting for the rest of it.
			error("the film is over", 0)
		end
		if os.clock() - began > BUDGET then
			task.wait()
			began = os.clock()
		end
		if run.done then
			error("the film is over", 0)
		end
	end
	local camera = Workspace.CurrentCamera
	local place, name, mode = placeOf()
	run.lines = require(PARTS.Lines).of(place, CampaignConfig.wayOut())
	run.titles:build(name, mode, function()
		if film == run then
			out(run, "skipped")
		end
	end)
	-- First what takes longest to come: the voices are made somewhere else.
	guarded("voices", function()
		run.voice = require(PARTS.Voice).prepare(run.lines)
	end)
	run.voiceSince = os.clock()
	local furnitureSince = os.clock()
	run.furniture, ahead = ahead, nil
	guarded("meshes", function()
		if run.furniture then
			run.furniture:ask()
		else
			run.furniture = require(PARTS.RoomImported).load()
		end
	end)
	breathe()

	local set = Instance.new("Folder")
	set.Name = "FL_IntroSet"
	set.Parent = camera
	run.set = set
	local team = roster(run)
	local options = {
		phone = run.phone,
		reduced = UiMotion.isReduced(),
		wayOut = CampaignConfig.wayOut(),
		players = math.clamp(#team, 1, 8),
		place = place,
	}
	run.options = options
	run.sounds = require(PARTS.Sounds).new(set, breathe, options.wayOut)
	breathe()
	if run.furniture then
		options.pieces = run.furniture:ready(MESH_WAIT, breathe, furnitureSince)
		-- (For whoever is testing: one that did not come looks like one that was never imported.)
		local total, short = run.furniture:short()
		if total > 0 then
			print(
				string.format(
					"[Intro] %d of %d meshes of the house and its street are here",
					total - #short,
					total
				)
					.. (
						if #short > 0
							then ", and these are built out of parts: " .. table.concat(short, ", ")
							else ""
					)
			)
		end
	end
	local Room = require(PARTS.Room)
	local ok, why = pcall(function()
		run.room = Room.build(options, breathe)
	end)
	breathe()
	if not ok then
		guarded("the house out of meshes", function()
			error(why, 0)
		end)
		-- A mesh that is not as it should be costs nobody the film: all of it out of parts, and what fails then fails.
		options.pieces = nil
		run.room = Room.build(options, breathe)
		breathe()
	end
	local Cast = require(PARTS.Cast)
	options.zombie = Cast.zombie
	run.tv = require(PARTS.Television).build(run.room.glass, options, breathe)
	breathe()
	run.cast = Cast.new(run.room, team, options, set)
	run.bodySince = os.clock()
	run.cast:fill(breathe)
	run.cast:street()
	breathe()
	run.room.model.Parent = set
	run.Shots = require(PARTS.Shots)
	run.night = require(PARTS.Night).new(camera, run.phone)
	run.built = true
end

-- ── the film ────────────────────────────────────────────────────────────────

local function isDown(run: any): boolean
	for key in SKIP_KEYS do
		if run.keys[key] then
			return true
		end
	end
	return false
end

local function lineAt(run: any): any
	for _, line in run.lines do
		if run.t >= line.at and run.t < line.to then
			return line
		end
	end
	return nil
end

--[[ Each line is said once, and one the film has jumped into the middle of is only read. When a voice stops, by itself
     or in the middle of a word, is Intro/Voice's to know. `run.saying` is for the mouths on the TV. ]]
local function speak(run: any, dt: number)
	local voice = run.voice
	run.saying = nil
	local ok = guarded("voices", function()
		for _, line in run.lines do
			if run.t >= line.at and not run.spoken[line.id] then
				run.spoken[line.id] = true
				if run.t < line.at + 0.4 then
					voice:say(line.id)
				end
			end
		end
		voice:step(run.t, dt)
		run.saying = voice:where()
	end)
	if not ok then
		run.voice, run.saying = nil, nil
		pcall(voice.destroy, voice)
	end
end

local function openUp(run: any): boolean
	if not run.built then
		return false
	end
	local now = os.clock()
	local voice = run.voice
	local ready = true
	if voice and now - run.voiceSince < VOICE_WAIT then
		guarded("voices", function()
			ready = voice:ready()
		end)
	end
	-- And for the bodies that are still on their way: somebody who appears on a couch is a trick.
	if now - run.bodySince < BODY_WAIT and not run.cast:full() then
		run.cast:fill()
		ready = false
	end
	if not ready then
		return false
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	run.cframe, run.fieldOfView = camera.CFrame, camera.FieldOfView
	run.shooting = true
	run.eyes = run.cast:eye()
	return true
end

local function step(run: any, dt: number)
	-- Every frame: a panel that was closing as this began hands input back as it goes.
	callController("InputController", "setEnabled", false)
	if os.clock() - run.began > LONGEST then
		out(run, "too long")
		return
	end
	-- SKIP, from the first second on, built or not.
	run.held = if isDown(run) then run.held + dt else 0
	if run.held >= IntroConfig.SkipHold then
		out(run, "skipped")
		return
	end
	if not run.shooting and not openUp(run) then
		if run.titles.built then
			run.titles:waiting(dt, scheme(), run.held / IntroConfig.SkipHold)
		end
		return
	end

	dt = math.min(dt, STEP)
	local t = run.t
	local waiting = t >= PRESS and not run.pressed
	if waiting then
		run.waited += dt
		if run.waited >= IntroConfig.PressWait then
			run.pressed = true
		end
	elseif run.pressed then
		t += dt
	else
		t = math.min(t + dt, PRESS)
	end
	run.t = t
	if t >= IntroConfig.Length then
		out(run, "over")
		return
	end

	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	-- The Backrooms' door opens by itself: nothing comes through it, and nothing shakes.
	local quiet = run.options.wayOut and t >= IntroConfig.Events.Burst
	local shake = UiMotion.shakeAllowed() and not quiet
	local view, fieldOfView, index = run.Shots.at(t, run.eyes, run.options.reduced, shake)
	local row = IntroConfig.Shots[index]
	local world = if view then run.room.at * view else run.last or camera.CFrame
	run.last = world
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = fieldOfView
	camera.CFrame = world
	-- What the engine draws finely, and lights with care, is what is near this.
	camera.Focus = CFrame.new(world.Position + world.LookVector * 8)

	if run.voice then
		speak(run, dt)
	end
	run.sounds:step(t, dt)
	if t < DARK + 0.2 then
		run.night:step(t)
		run.tv:step(t, dt, run.saying)
		run.room:step(t, dt, run.tv)
		run.cast:step(t, index, run.waited, if row.you then world else nil)
	else
		run.night:step(t)
	end
	run.titles:step(t, dt, {
		line = lineAt(run),
		scheme = scheme(),
		waiting = waiting and not run.pressed,
		waited = run.waited,
		held = run.held / IntroConfig.SkipHold,
	})
end

-- Whether they are writing to somebody. Roblox's own chat bar is asked as well: GetFocusedTextBox does not see it.
local function writing(): boolean
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	local ok, focused = pcall(function()
		return TextChatService.ChatInputBarConfiguration.IsFocused
	end)
	return ok and focused == true
end

--[[ A key, a button, a click or a finger. The one that skips is not one that turns the TV on,
     and neither is the finger on SKIP, nor a letter of a message. ]]
local function touched(run: any, input: InputObject)
	local kind, key = input.UserInputType, input.KeyCode
	if kind == Enum.UserInputType.Keyboard and writing() then
		return
	end
	if SKIP_KEYS[key] then
		run.keys[key] = true
		return
	end
	if run.t < PRESS or run.pressed or not run.shooting then
		return
	end
	local pad = string.sub(kind.Name, 1, 7) == "Gamepad"
	if not PRESSES[kind] and not pad then
		return
	end
	-- (A click and a finger have no key: Unknown is right for them.)
	if (pad or kind == Enum.UserInputType.Keyboard) and NOT_A_PRESS[key] then
		return
	end
	if run.titles:isOnSkip(input) then
		return
	end
	run.pressed = true
end

-- Throws when it cannot, and what it had until then is for `hear` to give back.
local function begin(why: string)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		error("there is no PlayerGui", 0)
	end
	-- The flight's preview (Studio) gives the screen up first.
	callController("CutsceneController", "stop")

	local Titles = require(PARTS.Titles)
	local titles = Titles.new(playerGui, UITheme.DisplayOrder.Fade)
	local run = {
		said = why,
		captions = table.clone(heard),
		titles = titles,
		began = os.clock(),
		done = false,
		shooting = false,
		built = false,
		pressed = false,
		t = 0,
		waited = 0,
		held = 0,
		keys = {},
		spoken = {},
		lines = {},
		cursor = {},
		phone = scheme() == "Touch",
		-- What CutsceneController's hideScreens reads.
		screen = { gui = titles.gui },
		trove = Trove.new(),
	}
	film = run

	-- The end is booked before anything is taken.
	task.delay(LONGEST + 1, function()
		out(run, "too long")
	end)
	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, function(dt: number)
		local ok, why = pcall(step, run, dt)
		if not ok then
			guarded("film", function()
				error(why, 0)
			end)
			out(run, "error")
		end
	end)
	run.trove:connect(RunService.PreSimulation, function()
		if run.cast and run.shooting and not guarded("bodies", function()
			run.cast:write()
		end) then
			out(run, "error")
		end
	end)
	run.trove:connect(UserInputService.InputBegan, function(input: InputObject)
		guarded("press", function()
			touched(run, input)
		end)
	end)
	run.trove:connect(UserInputService.InputEnded, function(input: InputObject)
		run.keys[input.KeyCode] = nil
	end)
	run.trove:connect(UserInputService.WindowFocusReleased, function()
		-- A key let go in another window is never heard to go up.
		table.clear(run.keys)
	end)
	run.trove:connect(UserInputService.GamepadDisconnected, function()
		-- Nor is a button on a controller that is gone.
		table.clear(run.keys)
	end)

	-- A panel over the round would stay modal under the film: each gives back what it holds as it closes.
	for _, name in Covering.Screens do
		if callController(name, "isOpen") == true then
			callController(name, "close")
		end
	end
	callController("OverlayController", "setCutscene", true)
	callController("ViewmodelController", "setCinematic", true)
	callController("SpectateController", "setCinematic", true)
	callController("InputController", "setEnabled", false)
	callController("Buses", "setFilm", true)
	guarded("legs", function()
		-- Roblox's own walking and jumping, which InputController has no say in: SPACE is held to skip.
		local scripts = player:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module then
			run.controls = require(module):GetControls()
			run.controls:Disable()
		end
	end)
	guarded("cursor", function()
		-- SKIP is there to be clicked, and in first person the mouse is not.
		FreeCursor.take(run.cursor)
	end)
	guarded("thumbstick", function()
		run.touchControls = GuiService.TouchControlsEnabled
		GuiService.TouchControlsEnabled = false
	end)
	guarded("screens", function()
		local flight = Registry.find("CutsceneController")
		if flight and flight.hideScreens then
			flight.hideScreens(run)
		end
	end)

	task.spawn(function()
		local ok, why = pcall(build, run)
		if not ok and not run.done then
			guarded("building", function()
				error(why, 0)
			end)
			out(run, "error")
		end
	end)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

-- The team is getting away, which has a film of its own (CutsceneController, ExitController).
local function escaping(): boolean
	return Workspace:GetAttribute(GA.CampaignState) == "Cutscene"
		and Attributes.get(Workspace, GA.RoundState, ROUND.Lobby) == ROUND.InProgress
end

--[[ The server's word, whenever anything it hangs on has changed. It is answered once: with
     the film, or with IntroDone at once when there is to be none here. ]]
local function hear()
	local why = word()
	local run = film
	if run then
		if why ~= run.said then
			out(run, "called off")
		elseif escaping() then
			out(run, "the escape")
		elseif why == "Round" and (not running() or player:GetAttribute(PA.LeftMatch) == true) then
			out(run, "the round is gone")
		end
		return
	end
	if not why or turn() == 0 or answered == turn() then
		return
	end
	if why == "Round" then
		if player:GetAttribute(PA.LeftMatch) == true then
			return -- the server has seen that for itself
		end
		if not running() then
			return -- the round says that it starts in a moment
		end
		local late = Workspace:GetServerTimeNow() - turn() > STALE
		local wanted = callController("SettingsController", "get", "campaignIntro") ~= false
		if late or not wanted or not IntroConfig.Enabled then
			answered = turn()
			Remotes.Event.IntroDone:FireServer()
			return
		end
		if menuOpen() then
			return -- it goes in this same frame, and this is asked again before that is drawn (start)
		end
	end
	answered = turn()
	-- No film: the voices of its TV one after another, to be chosen from (Studio, FL_DebugTest "Voices").
	local row = string.match(why, "^Voices:?(%a*)$")
	if row then
		guarded("tryout", function()
			require(PARTS.VoiceTryout).run(row)
		end)
		return
	end
	if escaping() then
		return
	end
	if not guarded("beginning", function()
		begin(why)
	end) then
		if film then
			out(film, "error")
			return
		end
		-- It broke before there was anything to end: the others wait for the word all the same.
		if why == "Round" then
			Remotes.Event.IntroDone:FireServer()
		end
		local playerGui = player:FindFirstChildOfClass("PlayerGui")
		local black = playerGui and playerGui:FindFirstChild("FL_Intro")
		if black then
			black:Destroy()
		end
	end
end

-- ── before a film ───────────────────────────────────────────────────────────

--[[ Whether this player is about to see one: the lobby counts down to a Campaign round, or that is being set up, they are
     in it and not only in the server, have not had it, and have not switched it off. What they switched is only known once
     the server has said what they kept (SettingsController), and until then nothing is asked for.
     Once the word is there it is the word that counts. ]]
local function awaits(): boolean
	if not IntroConfig.Enabled or player:GetAttribute(PA.LeftMatch) == true then
		return false
	end
	if callController("SettingsController", "get", "campaignIntro") == false then
		return false
	end
	if word() == "Round" then
		return answered ~= turn()
	end
	return coming and not had and not running() and callController("SettingsController", "isKept") ~= false
end

--[[ Asks for the meshes as soon as a film is coming, once, and lets go of them when it is not coming any more. Nothing of
     this can cost anybody the film: without it the film asks by itself. ]]
function foresee()
	if film then
		return -- it takes them itself, in its own time, and `out` looks after the rest
	end
	guarded("meshes ahead", function()
		local wanted = awaits()
		if wanted and not ahead then
			ahead = require(PARTS.RoomImported).load()
		elseif ahead and not wanted then
			local gone = ahead
			ahead = nil
			gone:destroy()
		end
	end)
end

--[[ Whether something that opens by itself at the start of a round is to wait: the film is on,
     or is about to be. `ended` says when. ]]
function IntroController:holds(): boolean
	local waits = film ~= nil or (word() == "Round" and answered ~= turn() and turn() ~= 0)
	owed = owed or waits
	return waits
end

local function look()
	hear()
	had = had or word() == "Round"
	foresee()
	if film or word() ~= "Round" or answered == turn() then
		-- They are the film's by now, or nobody took them down.
		table.clear(heard)
	end
	-- No film after all, for somebody who has been waiting for one to be over.
	if owed and not IntroController:holds() then
		owed = false
		IntroController.ended:fire()
	end
end

function IntroController:isRunning(): boolean
	return film ~= nil
end

-- For the code that puts something else on this screen.
function IntroController:stop()
	if film then
		out(film, "stopped")
	end
end

function IntroController:init() end

function IntroController:start()
	trove:connect(player:GetAttributeChangedSignal(PA.Intro), look)
	trove:connect(player:GetAttributeChangedSignal(PA.LeftMatch), look)
	for _, name in { GA.IntroAt, GA.RoundState, GA.CampaignState } do
		trove:connect(Workspace:GetAttributeChangedSignal(name), look)
	end
	-- (Said again with every second of the countdown, so whoever comes late has it too, and a changed setting counts.)
	trove:connect(Remotes.Event.LobbyStateChanged.OnClientEvent, function(payload: any)
		if typeof(payload) == "table" then
			coming = payload.mode == CampaignConfig.Mode and payload.awaitingChoice ~= true
			foresee()
		end
	end)
	trove:connect(Remotes.Event.Subtitle.OnClientEvent, function(payload: any)
		if
			typeof(payload) == "table"
			and word() == "Round"
			and answered ~= turn()
			and #heard < MOST_HEARD
		then
			table.insert(heard, payload)
		end
	end)
	--[[ The menu goes on whichever of the round's messages comes last, and asks nobody. So
	     while there is a word that has not been answered it is looked for in every frame, just
	     before the picture is made: the first one without a menu is black. ]]
	trove:connect(RunService.PreRender, function()
		if not film and word() ~= nil and answered ~= turn() then
			look()
		end
	end)
	look()
end

function IntroController:destroy()
	if film then
		out(film, "destroyed")
	end
	if ahead then
		ahead:destroy()
		ahead = nil
	end
	trove:destroy()
end

Registry.register("IntroController", IntroController)

return IntroController
