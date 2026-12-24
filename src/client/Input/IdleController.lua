--!strict
--[[
	IdleController — whether anybody is at the controls.

	Somebody who has put the tablet down leaves a survivor standing in the middle
	of a round, looking like a player. After IDLE_AFTER seconds with no sign of
	them this says so to the server, and the others read AFK on their panel
	(TeamPanel) and their name tag. The first sign takes it back at once.

	That is all it does, but for one thing: a round that is waiting for everybody's
	READY does not wait for theirs (RoundService, readyTally). Nobody is kicked,
	moved to watching or paid less for it, and nothing in the fight is any
	different. The server takes the client's word, because a word is all there is
	to be had (SurvivorService, SetIdle).

	── WHAT IS A SIGN ──────────────────────────────────────────────────────────
	  * a key, a mouse button, the wheel, or the mouse moving;
	  * a finger landing or moving, or only resting: a thumb held still on the
	    stick is somebody walking;
	  * a controller's button, or a stick or a trigger pushed past STICK_LIVE.
	    Under that it is drift, which a worn stick does by itself all evening;
	  * the survivor walking, whatever is making them;
	  * writing, which is a message to somebody. In Roblox's own chat too: on a
	    tablet that is a keyboard on the glass, and nothing says its keys come
	    here as touches or as anything else.
	A tablet's motion sensors are left out: they move when the sofa does.

	── WHEN DOING NOTHING IS NOT BEING AWAY ────────────────────────────────────
	Down, dead, watching or between rounds there is nothing to press. On a screen
	with things to click, or in a cutscene, there is something to read. The minute
	starts again after any of them. The pause menu is not one of those screens:
	pausing and putting it down is how people step away.

	Once somebody IS away, none of that brings them back, only a sign does.

	The film before a Campaign round (Effects/IntroController) is a minute long, asks for
	nothing, and plays while the round waits for READY. Somebody watching it is there, whoever
	is waiting, and the clock begins anew as it ends.

	── WHILE THE OTHERS WAIT FOR THEIR READY ───────────────────────────────────
	It is IDLE_AT_READY then, and not the minute. A round stands still for this
	player's READY for 45 seconds (GameModeConfig.ReadyCap), and somebody who put
	the tablet down between rounds used to cost the others all of them. A screen
	does not start the clock again then either: the requisition cards come up by
	themselves, for a player who is not there as well.

	Somebody who IS there, reading the cards and touching nothing, loses the wait
	and only that. If the round goes on without them their cards stay up until
	wave 1 (RequisitionController). If it has not yet, one touch and it is waiting
	for them again.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local FreeCursor = require(script.Parent.Parent.UI.FreeCursor)

local GA = Attributes.Game
local PA = Attributes.Player
local ROUND = Enums.RoundState
local STATE = Enums.SurvivorState

-- Nobody who is playing goes this long without a touch of anything, not even holding a corner.
local IDLE_AFTER = 60
-- And with the team waiting on their READY: long enough to look at the cards, short of the whole wait.
local IDLE_AT_READY = 25
local CHECK_EVERY = 1
-- Of a stick's or a trigger's whole travel, and of a walk.
local STICK_LIVE = 0.2

local IdleController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local state = {
	-- os.clock() at the last sign of anybody, or at the last moment there was nothing to press.
	seenAt = 0,
	away = false,
	-- What the server was last told.
	told = false,
	checkAt = 0,
}

-- Every finger on the glass. One held still sends nothing, so it has to be remembered.
local fingers: { [InputObject]: boolean } = {}

--[[ Somebody is here. A mouse calls this hundreds of times a second, so it is a
     clock and nothing else, but for the first one after a silence: that one the
     server hears about now, not at the next check. ]]
local function sign()
	state.seenAt = os.clock()
	state.away = false
	if state.told then
		state.told = false
		Remotes.Event.SetIdle:FireServer(false)
	end
end

local function isPad(input: InputObject): boolean
	return string.sub(input.UserInputType.Name, 1, 7) == "Gamepad"
end

-- A stick reports itself in X and Y, a trigger in Z.
local function pushed(input: InputObject): boolean
	return input.Position.Magnitude > STICK_LIVE
end

local function onBegan(input: InputObject)
	if input.UserInputType == Enum.UserInputType.Touch then
		fingers[input] = true
	end
	sign()
end

local function onChanged(input: InputObject)
	local kind = input.UserInputType
	if kind == Enum.UserInputType.Accelerometer or kind == Enum.UserInputType.Gyro then
		return
	end
	if not isPad(input) or pushed(input) then
		sign()
	end
end

--[[ Whether something is being held right now, which sends nothing while it is:
     a finger, a key, a mouse button, a stick, a trigger. And whether the
     survivor is walking, for whatever this does not know about. ]]
local function holding(): boolean
	for finger in fingers do
		local phase = finger.UserInputState
		if phase ~= Enum.UserInputState.End and phase ~= Enum.UserInputState.Cancel then
			return true
		end
		-- One that ended without saying so: a finger lifted off a button that had gone.
		fingers[finger] = nil
	end
	if
		#UserInputService:GetKeysPressed() > 0
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	then
		return true
	end
	for _, pad in UserInputService:GetConnectedGamepads() do
		for _, input in UserInputService:GetGamepadState(pad) do
			if pushed(input) or input.UserInputState == Enum.UserInputState.Begin then
				return true
			end
		end
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.MoveDirection.Magnitude > STICK_LIVE
end

local function ask(controllerName: string, method: string): boolean
	local controller = Registry.find(controllerName)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller)
		return ok and answer == true
	end
	return false
end

--[[ Whether they are writing. The default chat bar is asked as well: it is CoreGui,
     and GetFocusedTextBox does not see it. ]]
local function writing(): boolean
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	local ok, focused = pcall(function()
		return TextChatService.ChatInputBarConfiguration.IsFocused
	end)
	return ok and focused == true
end

-- Standing in a round, its prep included: the only time the others are counting on somebody.
local function playing(): boolean
	local mine = player:GetAttribute(PA.State)
	local round = Workspace:GetAttribute(GA.RoundState)
	return (mine == STATE.Healthy or mine == STATE.Hurt)
		and (round == ROUND.Starting or round == ROUND.InProgress)
end

local function reading(): boolean
	return (FreeCursor.isHeld() and not ask("PauseController", "isOpen"))
		or ask("OverlayController", "isCinematic")
end

--[[ Whether others are standing there for this player: the round is waiting for
     READY, they have not pressed it, and it is not waiting for them alone. ]]
local function waitedFor(): boolean
	return Workspace:GetAttribute(GA.ReadyHold) == true
		and player:GetAttribute(PA.Ready) ~= true
		and (tonumber(Workspace:GetAttribute(GA.ReadyNeeded)) or 0) > 1
end

local function watching(): boolean
	return ask("IntroController", "isRunning")
end

local function check()
	local now = os.clock()
	local inPlay = playing()
	local awaited = waitedFor()
	if holding() or writing() then
		sign()
	elseif not state.away and (not inPlay or watching() or (reading() and not awaited)) then
		state.seenAt = now
	end
	if now - state.seenAt >= (if awaited then IDLE_AT_READY else IDLE_AFTER) then
		state.away = true
	end

	--[[ Said again for as long as the server has it otherwise: it takes the word
	     off somebody who goes down, and a teammate can have them on their feet
	     again with still nobody there. ]]
	local wanted = state.away and inPlay
	if (player:GetAttribute(PA.Idle) == true) ~= wanted then
		state.told = wanted
		Remotes.Event.SetIdle:FireServer(wanted)
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

-- The clock from the beginning, for somebody who has had nothing to press until now.
function IdleController:again()
	if not state.away then
		state.seenAt = os.clock()
	end
end

function IdleController:start()
	state.seenAt = os.clock()

	trove:connect(UserInputService.InputBegan, onBegan)
	trove:connect(UserInputService.InputChanged, onChanged)
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		fingers[input] = nil
	end)

	trove:connect(RunService.Heartbeat, function()
		local now = os.clock()
		if now >= state.checkAt then
			state.checkAt = now + CHECK_EVERY
			check()
		end
	end)
end

function IdleController:destroy()
	trove:destroy()
end

Registry.register("IdleController", IdleController)

return IdleController
