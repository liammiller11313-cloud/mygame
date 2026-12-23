--!nonstrict
--[[
	ExitController — the last few seconds of a FIND THE WAY OUT round, on every
	screen: black, the open door, into its white, and the results.

	What CutsceneController's flight is on the other maps. The server says when:
	  FL_CampaignState "Cutscene"  the finale is over: this screen goes black at
	                               once and says so (CampaignBlack), and the server
	                               clears the horde under it
	  FL_CampaignExit, -ExitAt     where the shot starts, and since when it runs by
	                               the server's clock, so a late screen comes in at
	                               the right moment
	  the round's end              everything is given back under the white, which
	                               lifts off the results

	The server moves nobody and holds nobody for this: it is a camera and two
	Frames. So there is little to give back, and one function does it (`out`), once
	for each film however it ended: the round over, the shot called off, this player
	gone to the menu, an error, or LONGEST after it went black. The last is what makes
	sure that no screen can ever stay black.

	Whoever sits in the main menu gets no film, and neither does another map.
	CutsceneController:isRunning answers for this one too, which is how the camera, the
	gun, the pause menu and the panels stand down for it.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local Covering = require(script.Parent.Parent.UI.Covering)
local SafeArea = require(script.Parent.Parent.UI.SafeArea)
local UiMotion = require(script.Parent.Parent.UI.UiMotion)

local GA = Attributes.Game
local PA = Attributes.Player
local ROUND = Enums.RoundState

local RENDER_NAME = "FL_WayOut"
-- After Roblox's camera and CameraController's offsets, as the flight's is.
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 2

local BLACK_IN = 0.2
local BLACK_OUT = 0.35
-- The shot, in seconds of its own: so far in, over so long, and the white from first to whole.
local TRAVEL = 6
local TRAVEL_SECONDS = 3.4
local WHITE_FROM = 1.8
local WHITE_BY = 3.4
local FIELD_OF_VIEW = 60
-- How near a wall behind the door the camera may come.
local STOP_SHORT = 1.5
local FADE_BACK = 0.6
-- From the first black to the end, whatever the server does.
local LONGEST = 9

local player = Players.LocalPlayer

local ExitController = {}

local trove = Trove.new()
local film: any = nil -- the one on this screen, or nil
local played = false -- one for each time the round comes to its end, even when that one broke off

local warned: { [string]: boolean } = {}

local function guarded(what: string, step: () -> ())
	local ok, why = pcall(step)
	if not ok and not warned[what] then
		warned[what] = true
		warn(string.format("[ExitController] %s: %s", what, tostring(why)))
	end
end

local function callController(name: string, method: string, ...)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, why = pcall(controller[method], controller, ...)
		if not ok and not warned[name .. method] then
			warned[name .. method] = true
			warn(string.format("[ExitController] %s:%s failed: %s", name, method, tostring(why)))
		end
	end
end

local function roundState(): string
	return Attributes.get(Workspace, GA.RoundState, ROUND.Lobby)
end

local function inRound(): boolean
	return roundState() == ROUND.InProgress
end

local function menuOpen(): boolean
	local menu = Registry.find("MainMenuController")
	if not menu or typeof(menu.isOpen) ~= "function" then
		return false
	end
	local ok, open = pcall(menu.isOpen, menu)
	return ok and open == true
end

local function frame(name: string, color: Color3, layer: number, parent: Instance): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.BorderSizePixel = 0
	made.BackgroundColor3 = color
	made.BackgroundTransparency = 1
	made.Size = UDim2.fromScale(1, 1)
	made.ZIndex = layer
	made.Parent = parent
	return made
end

-- ── giving everything back ──────────────────────────────────────────────────

--[[ What is on the screen now lifts off what is under it, on its own: the film is over by then. Kept whole first while the
     round's result card comes in underneath. ]]
local function liftOff(run: any)
	local ended = roundState()
	local held = if ended == ROUND.Victory or ended == ROUND.TeamWipe then UITheme.Motion.Cinematic else 0
	-- Booked before the tweens, so nothing can leave it up.
	task.delay(held + FADE_BACK, function()
		run.gui:Destroy()
	end)
	local info = TweenInfo.new(FADE_BACK, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, held)
	for _, each in { run.black, run.white } do
		TweenService:Create(each, info, { BackgroundTransparency = 1 }):Play()
	end
end

--[[ The one way out of a film, however it ended. Each step stands alone: one that fails costs none of the others. ]]
local function out(run: any)
	if run.done then
		return
	end
	run.done = true
	if film == run then
		film = nil
	end
	guarded("render", function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
	guarded("screens' watch", function()
		run.trove:destroy()
	end)
	guarded("camera", function()
		local camera = Workspace.CurrentCamera
		if not run.shooting or not camera then
			return
		end
		-- Facing as it did before the shot, which a first person body would otherwise turn to.
		camera.CFrame = run.cframe
		camera.CameraType = Enum.CameraType.Custom
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.FieldOfView = run.fieldOfView
	end)
	guarded("thumbstick", function()
		if run.touchControls ~= nil then
			GuiService.TouchControlsEnabled = run.touchControls
		end
	end)
	guarded("screens", function()
		local flight = Registry.find("CutsceneController")
		if flight and flight.returnScreens then
			flight.returnScreens(run)
		end
	end)
	guarded("white", function()
		liftOff(run)
	end)
	callController("OverlayController", "setCutscene", false)
	callController("ViewmodelController", "setCinematic", false)
	callController("SpectateController", "setCinematic", false)
	-- Input only to a round with nothing over it: a panel holds it itself, and hands it back as it closes.
	guarded("input", function()
		if inRound() and not Covering.anyOpen(true) then
			callController("InputController", "setEnabled", true)
		end
	end)
end

-- ── the film ────────────────────────────────────────────────────────────────

-- How far in it may go: short of the wall behind the door, and past anybody standing before it.
local function travelFor(from: CFrame): number
	local ignore: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local params = RaycastUtil.excluding(ignore)
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(from.Position, from.LookVector * (TRAVEL + STOP_SHORT), params)
	return if hit then math.clamp(hit.Distance - STOP_SHORT, 0, TRAVEL) else TRAVEL
end

local function shoot(run: any, from: CFrame)
	local camera = Workspace.CurrentCamera
	run.cframe, run.fieldOfView = camera.CFrame, camera.FieldOfView
	run.shooting = true
	run.from = from
	run.travel = if UiMotion.isReduced() then 0 else travelFor(from)
	run.liftAt = os.clock()
end

local function step(run: any)
	-- Every frame: a panel that was closing as this began hands input back as it goes.
	callController("InputController", "setEnabled", false)
	local since = os.clock() - run.began
	if since > LONGEST then
		out(run)
		return
	end
	if not run.shooting then
		run.black.BackgroundTransparency = 1 - math.clamp(since / BLACK_IN, 0, 1)
		if since < BLACK_IN then
			return
		end
		if not run.told then
			run.told = true
			Remotes.Event.CampaignBlack:FireServer()
		end
		-- The place first, then the time: the server writes them in that order.
		local from = Workspace:GetAttribute(GA.CampaignExit)
		local at = tonumber(Workspace:GetAttribute(GA.CampaignExitAt)) or 0
		if at <= 0 or typeof(from) ~= "CFrame" or not Workspace.CurrentCamera then
			return
		end
		run.at = at
		shoot(run, from)
	end
	local t = math.max(Workspace:GetServerTimeNow() - run.at, 0)
	local along = math.clamp(t / TRAVEL_SECONDS, 0, 1)
	local eased = (1 - math.cos(math.pi * along)) / 2
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = FIELD_OF_VIEW
		camera.CFrame = run.from + run.from.LookVector * (run.travel * eased)
	end
	run.black.BackgroundTransparency = math.clamp((os.clock() - run.liftAt) / BLACK_OUT, 0, 1)
	run.white.BackgroundTransparency = 1 - math.clamp((t - WHITE_FROM) / (WHITE_BY - WHITE_FROM), 0, 1)
end

local function begin()
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if film or played or not playerGui then
		return
	end
	if Workspace:GetAttribute(GA.CampaignState) ~= "Cutscene" or not CampaignConfig.wayOut() then
		return
	end
	if Attributes.get(Workspace, GA.Mode, "") ~= GameModeConfig.Modes.Campaign or not inRound() then
		return
	end
	if player:GetAttribute(PA.LeftMatch) == true or menuOpen() then
		return
	end
	-- The flight's preview (Studio) gives the screen up first.
	callController("CutsceneController", "stop")

	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_WayOut"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = UITheme.DisplayOrder.Overlay + 2
	SafeArea.bleed(gui)
	local run = {
		gui = gui,
		black = frame("Black", Color3.new(0, 0, 0), 1, gui),
		white = frame("White", Color3.new(1, 1, 1), 2, gui),
		began = os.clock(),
		done = false,
		shooting = false,
		told = false,
		at = 0,
		-- What CutsceneController's hideScreens reads.
		screen = { gui = gui },
		trove = Trove.new(),
	}
	gui.Parent = playerGui
	film = run
	played = true

	-- The end is booked before anything is taken.
	task.delay(LONGEST + 1, function()
		out(run)
	end)
	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, function()
		local ok, why = pcall(step, run)
		if not ok then
			guarded("film", function()
				error(why, 0)
			end)
			out(run)
		end
	end)
	-- A panel over the round would stay modal under the film: each gives back what it holds as it closes.
	for _, name in Covering.Screens do
		local panel = Registry.find(name)
		if panel and typeof(panel.isOpen) == "function" and typeof(panel.close) == "function" then
			local asked, open = pcall(panel.isOpen, panel)
			if asked and open == true then
				callController(name, "close")
			end
		end
	end
	callController("OverlayController", "setCutscene", true)
	callController("ViewmodelController", "setCinematic", true)
	callController("SpectateController", "setCinematic", true)
	callController("InputController", "setEnabled", false)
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
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function ExitController:isRunning(): boolean
	return film ~= nil
end

function ExitController:init() end

function ExitController:start()
	-- Deferred: the state, the shot's time and the round's end can all come in one go, and the round's end says how to leave.
	local function look()
		task.defer(function()
			local run = film
			if Workspace:GetAttribute(GA.CampaignState) ~= "Cutscene" then
				played = false
			end
			if not run then
				begin()
			elseif
				not inRound()
				or player:GetAttribute(PA.LeftMatch) == true
				or Workspace:GetAttribute(GA.CampaignState) ~= "Cutscene"
				or (run.at > 0 and (tonumber(Workspace:GetAttribute(GA.CampaignExitAt)) or 0) <= 0)
			then
				out(run)
			end
		end)
	end
	for _, name in { GA.CampaignState, GA.CampaignExitAt, GA.RoundState } do
		trove:connect(Workspace:GetAttributeChangedSignal(name), look)
	end
	trove:connect(player:GetAttributeChangedSignal(PA.LeftMatch), look)
	-- Somebody back after a dropped connection: their menu closes on this message, and the film may be running.
	trove:connect(Remotes.Event.RoundInProgress.OnClientEvent, look)
	look()
end

function ExitController:destroy()
	if film then
		out(film)
	end
	trove:destroy()
end

Registry.register("ExitController", ExitController)

return ExitController
