--!nonstrict
--[[
	Hold — what the workbench takes from the rest of the client, and the one way it gives all of it back.

	The bench is a real place seen by the game's own camera, as the Campaign's film is, so whatever draws over
	a picture has to go while somebody sits there: the menu that covers the whole screen, the HUD, the name
	tags, Roblox's player list, the gun in the hands. And whoever else writes the camera or moves the body
	has to keep off it. The order is the film's (Effects/IntroController), and so is the rule: everything is
	written down here as it is taken, and `give` puts it back in reverse, each step by itself, so that one
	that fails costs none of the others. It can be called from anywhere and as often as one likes.

	── ONLY WHAT LIES UNDER IT ─────────────────────────────────────────────────
	Every ScreenGui below the panels' layer is lifted off (CutsceneController.hideScreens, `below`). The
	lobby's clock, PAUSED and the fade are above it and stay: somebody at the bench still sees how long
	there is, and P still pauses.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local FreeCursor = require(script.Parent.Parent.FreeCursor)

local player = Players.LocalPlayer

local Hold = {}
Hold.__index = Hold

local warned: { [string]: boolean } = {}

local function guarded(what: string, step: () -> ()): (boolean, any)
	local ok, why = pcall(step)
	if not ok and not warned[what] then
		warned[what] = true
		warn(string.format("[Gunsmith] %s: %s", what, tostring(why)))
	end
	return ok, why
end
Hold.guarded = guarded

local function callController(name: string, method: string, ...): any
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local arguments = table.pack(...)
		local answer = nil
		guarded(name .. ":" .. method, function()
			answer = controller[method](controller, table.unpack(arguments, 1, arguments.n))
		end)
		return answer
	end
	return nil
end

local function menuIsOpen(): boolean
	return callController("MainMenuController", "isOpen") == true
end

--[[ Takes it all. `gui` is the bench's own screen, and `round` says that a round runs on behind it with this
     player's body in it. ]]
function Hold.take(gui: ScreenGui, round: boolean)
	local self = setmetatable({
		given = false,
		round = round,
		cursor = {},
		-- What CutsceneController's hideScreens reads: whose the screen is, up to where it lifts, and its watches.
		run = {
			screen = { gui = gui },
			below = UITheme.DisplayOrder.Settings,
			trove = Trove.new(),
			done = false,
		},
		controls = nil,
		touchControls = nil,
		cframe = nil,
		fieldOfView = nil,
		listener = false,
	}, Hold)
	local camera = Workspace.CurrentCamera
	if camera then
		self.cframe, self.fieldOfView = camera.CFrame, camera.FieldOfView
	end
	callController("MainMenuController", "setCovered", true)
	callController("OverlayController", "setCutscene", true)
	callController("ViewmodelController", "setCinematic", true)
	callController("SpectateController", "setCinematic", true)
	guarded("screens", function()
		local flight = Registry.find("CutsceneController")
		if flight and flight.hideScreens then
			flight.hideScreens(self.run)
		end
	end)
	callController("InputController", "setEnabled", false)
	callController("CrosshairController", "setVisible", false)
	callController("PromptController", "setEnabled", false)
	callController("TouchController", "setVisible", false)
	guarded("cursor", function()
		FreeCursor.take(self.cursor)
	end)
	guarded("legs", function()
		-- Roblox's own walking: the arrow keys choose here, and must not walk a body away from the bench.
		local scripts = player:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module and round then
			local controls = require(module):GetControls()
			controls:Disable()
			self.controls = controls
		end
	end)
	guarded("thumbstick", function()
		if round then
			local was = GuiService.TouchControlsEnabled
			GuiService.TouchControlsEnabled = false
			self.touchControls = was
		end
	end)
	guarded("ears", function()
		-- The camera is far over the map. Whoever sits at a bench in a round hears what comes all the same.
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if round and root then
			SoundService:SetListener(Enum.ListenerType.ObjectPosition, root)
			self.listener = true
		end
	end)
	return self
end

-- Every frame: a panel that closes under the bench hands input back as it goes.
function Hold.keep(self)
	if not self.given then
		callController("InputController", "setEnabled", false)
	end
end

--[[ Gives it all back, the last thing taken first. ]]
function Hold.give(self)
	if self.given then
		return
	end
	self.given = true
	self.run.done = true
	guarded("camera", function()
		local camera = Workspace.CurrentCamera
		if not camera or not self.cframe then
			return
		end
		camera.CFrame = self.cframe
		camera.CameraType = Enum.CameraType.Custom
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.FieldOfView = self.fieldOfView
		camera.Focus = camera.CFrame
	end)
	guarded("ears", function()
		if self.listener then
			SoundService:SetListener(Enum.ListenerType.Camera)
		end
	end)
	guarded("thumbstick", function()
		if self.touchControls ~= nil then
			GuiService.TouchControlsEnabled = self.touchControls
		end
	end)
	guarded("legs", function()
		if self.controls then
			self.controls:Enable()
		end
	end)
	guarded("cursor", function()
		FreeCursor.giveBack(self.cursor)
	end)
	callController("TouchController", "setVisible", true)
	callController("PromptController", "setEnabled", true)
	callController("CrosshairController", "setVisible", true)
	callController("InputController", "setEnabled", true)
	-- PAUSED can be up over a bench that is shut from outside: then it takes them again until it goes.
	callController("PauseController", "setButtonVisible", true)
	guarded("screens' watch", function()
		self.run.trove:destroy()
	end)
	guarded("screens", function()
		local flight = Registry.find("CutsceneController")
		if flight and flight.returnScreens then
			flight.returnScreens(self.run)
		end
	end)
	callController("SpectateController", "setCinematic", false)
	callController("ViewmodelController", "setCinematic", false)
	callController("OverlayController", "setCutscene", false)
	callController("MainMenuController", "setCovered", false)
	if menuIsOpen() then
		-- What was just handed back goes away again: the menu is up and holds it itself.
		callController("MainMenuController", "reassertSuppression")
	end
end

return Hold
