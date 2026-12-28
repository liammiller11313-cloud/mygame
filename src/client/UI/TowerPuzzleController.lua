--!nonstrict
--[[
	TowerPuzzleController — a press on a Campaign light tower's puzzle, and the
	server's answer, each sent where it goes.

	It draws nothing of its own. A tower's fuse, note and junction box are
	tagged by the server while their puzzle is live (Attributes: TowerFuseTag,
	TowerNoteTag, TowerPanelTag), and PromptController hands a press on any of
	them here rather than to SurvivorService or PuzzleService:

	  the fuse         TAKE   act "take", and so for a can of fuel and the key
	  the note or tag  READ   the page opens here at once (VaultController's
	                          reader, the world left sharp), and act "read"
	  the junction box, by its FL_TowerPuzzle:
	    Fuse           FIT    act "fit" (offered only to the fuse's carrier);
	                          its answer opens the wires behind the fuse, the
	                          same board as CONNECT below
	    Fuse, fitted   CONNECT  act "open", for anybody; the board says "connect"
	                          when its lamp is lit, and "leave" when it closes
	                          before that, with how its tiles stand
	    Key            FIT    act "fit", for whoever carries it
	    Fuel           POUR   nothing here: it is held, and PromptController asks
	                          the server for the hold as for a revive
	    Code           UNLOCK VaultController's keypad on the tower route; its
	                          ENTER sends act "code" with what was typed
	    Switches/Panel        act "open": the server deals the board, and its
	                          answer opens GeneratorController on the tower
	                          route; the board's answer goes as "switches" or
	                          "panel"

	── IT KNOWS NOTHING ────────────────────────────────────────────────────────
	Like the keypad and the generator panel it borrows, this decides nothing.
	The code, the switch order and a panel's solution never reach this side
	(Remotes.lua, TowerPuzzleAct): every act goes up as a press, and the server
	answers (TowerPuzzleResult) with ok, the words, and for "open" and "fit"
	the board.
	A refused TAKE, FIT or OPEN (out of reach) also comes as a Notice, so here
	it is only a sound.

	── CLOSING WHAT IT OPENED ──────────────────────────────────────────────────
	A tower's pad or board closes when its junction box loses its tag, which is
	the server saying somebody solved it: at once, unless this client's own
	answer is still in flight, when it says the success first (the tag and the
	reply arrive in either order). The pad also closes once its player is past
	the server's reach (twice the interaction range); the board already closes
	there itself (GeneratorController's REACH), and both close on going down
	and on the round ending, as they always have. A page closes itself: on the
	key that opened it, on about 12 studs' walk, and on going down
	(VaultController's leftBehind).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local CampaignGuide = require(script.Parent.CampaignGuide)
local UiSound = require(script.Parent.UiSound)

local COPY = CampaignConfig.Copy
local PUZZLE = Attributes.Puzzle
local TA = Attributes.LightTower
local CUE = AudioConfig.UI

local FUSE_TAG = Attributes.TowerFuseTag
local NOTE_TAG = Attributes.TowerNoteTag
local PANEL_TAG = Attributes.TowerPanelTag

--[[ The server refuses everything but a take from further than this from the
     box (TowerPuzzles' reach, as PuzzleService's: twice the interaction
     range), so an open pad closes past it rather than send a code nobody will
     answer. ]]
local REACH = GameConfig.Interaction.Range * 2

local TowerPuzzleController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local state = {
	pad = nil :: Instance?, -- the junction box whose keypad this opened, until it closes
	board = nil :: Instance?, -- the junction box whose switch bank, panel or wires this opened last
	asked = nil :: Instance?, -- the junction box an "open" or a "fit" is waiting on
}

-- ── helpers ─────────────────────────────────────────────────────────────────

--[[ Asks another controller to do something, if it is there: the keypad and
     the panel are optional, so a lookup that can come back empty. ]]
local function callController(name: string, method: string, ...: any)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		pcall(controller[method], controller, ...)
	end
end

-- The same, for a question: the answer, or nil when nobody could give one.
local function askController(name: string, method: string, ...: any): any
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller, ...)
		if ok then
			return answer
		end
	end
	return nil
end

-- The light tower a junction box belongs to (FL_TowerIndex), or 0.
local function towerOf(target: Instance): number
	return math.floor(tonumber(target:GetAttribute(TA.Index)) or 0)
end

-- What a board says as the server calls it right, by its kind; any other has fixed the wires.
local DONE = table.freeze({
	TowerSwitches = "ReplySwitchesSet",
	Echo = "ReplyEcho",
	Dial = "ReplyDial",
	Crank = "ReplyCrank",
})

--[[ One act, up to the server: the prop, the verb, and a code or an answer
     when there is one. Nothing else: the server works out the rest. ]]
local function act(target: Instance, verb: string, code: string?, answer: { number }?)
	Remotes.Event.TowerPuzzleAct:FireServer({ target = target, act = verb, code = code, answer = answer })
end

--[[ The wires behind a fitted fuse: how a tile is turned, in the words of what the
     player is holding, and what the board says to the box. A board the server
     dealt that cannot come up (its player went down while it was on its way) is
     handed straight back, or its player would be connecting it to everybody. ]]
local function openFuse(target: Instance, payload: any)
	local scheme = askController("InputController", "getScheme")
	local touch, pad = scheme == "Touch", scheme == "Gamepad"
	local up = askController("GeneratorController", "openFor", target, "TowerFuse", payload.challenge, {
		title = payload.title,
		instruction = if touch then COPY.FuseTouch elseif pad then COPY.FusePad else COPY.FuseMouse,
		hint = if touch then "" elseif pad then COPY.FusePadBack else COPY.FuseMouseBack,
		bonus = string.format(COPY.FuseBonus, "$" .. EconomyConfig.CleanFuseBonus),
		fuse = COPY.FuseLabel,
		lamp = COPY.LampLabel,
		done = COPY.ReplyConnected,
		submit = function(answer: { number })
			act(target, "connect", nil, answer)
		end,
		leave = function(answer: { number })
			act(target, "leave", nil, answer)
		end,
	})
	if up ~= true then
		act(target, "leave")
	end
end

--[[ The board the server dealt for `target` (its answer to "open", or to "fit"):
     the switch bank, one generator panel, or the wires behind the fuse. Not for
     a box whose tag came down meanwhile: somebody solved it, and the server
     will not take an answer. ]]
local function openBoard(target: Instance, payload: any)
	if typeof(payload.challenge) ~= "table" or not CollectionService:HasTag(target, PANEL_TAG) then
		return
	end
	local kind = tostring(payload.kind or "")
	if kind == "TowerFuse" then
		state.board = target
		openFuse(target, payload)
		return
	end
	local switches = kind == "TowerSwitches"
	local title = payload.title
	if typeof(title) ~= "string" or title == "" then
		title = if switches
			then string.format(COPY.SwitchTitle, towerOf(target))
			else string.format(COPY.ArrowTower, towerOf(target))
	end
	state.board = target
	callController("GeneratorController", "openFor", target, kind, payload.challenge, {
		title = title,
		-- The order itself once anybody has read the tag: on a phone the board is over the card that says it.
		instruction = if switches then CampaignGuide.atBox("Switches", towerOf(target)) else nil,
		done = (COPY :: any)[(DONE :: any)[kind] or "ReplyFixed"],
		submit = function(answer: { number })
			act(target, if switches then "switches" else "panel", nil, answer)
		end,
	})
end

--[[ TowerPuzzleResult: the server's answer to this client's last act, sent to
     whatever that act opened. A pad's and a board's words go on the pad or
     the board; everything else is a sound, the words of a refused TAKE, FIT
     or OPEN (out of reach) arriving as a Notice. A READ answered yes is
     silent: the page opening was its sound. ]]
local function onResult(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local verb = payload.act
	local ok = payload.ok == true
	if verb == "code" then
		callController("VaultController", "padResult", state.pad, payload)
	elseif verb == "switches" or verb == "panel" or verb == "connect" then
		callController("GeneratorController", "panelResult", state.board, payload)
	elseif verb == "open" or verb == "fit" then
		local target = state.asked
		state.asked = nil
		local index = math.floor(tonumber(payload.index) or 0)
		if ok and target and payload.kind ~= nil and towerOf(target) == index then
			openBoard(target, payload)
		else
			UiSound.play(if ok then CUE.MenuConfirm else CUE.MenuBack)
		end
	elseif verb == "read" then
		if not ok then
			UiSound.play(CUE.MenuBack)
		end
	else
		UiSound.play(if ok then CUE.MenuConfirm else CUE.MenuBack)
	end
end

--[[ The pad, every frame one is up: forgotten once it has closed, and closed
     once its player has walked past the server's reach. Until then it says the
     code as soon as a teammate has found the note, however long it has been
     open, and an open switch bank its order. ]]
local function step()
	local board = state.board
	if board and board:GetAttribute(TA.Puzzle) == "Switches" then
		callController(
			"GeneratorController",
			"boardSays",
			board,
			CampaignGuide.atBox("Switches", towerOf(board))
		)
	end
	local pad = state.pad
	if not pad then
		return
	end
	if askController("VaultController", "isOpenFor", pad) ~= true then
		state.pad = nil
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and (root.Position - pad:GetPivot().Position).Magnitude > REACH then
		callController("VaultController", "closeFor", pad, false)
		state.pad = nil
		return
	end
	callController("VaultController", "padSays", pad, CampaignGuide.atBox("Code", towerOf(pad)))
end

-- ── public ──────────────────────────────────────────────────────────────────

--[[
	A press on a tower's prop, from PromptController, which tests the three tags
	itself before it calls this. A prop that has lost its tag since (the scan
	runs ten times a second) does nothing.
]]
function TowerPuzzleController:press(target: Instance?)
	if typeof(target) ~= "Instance" then
		return
	end
	if CollectionService:HasTag(target, FUSE_TAG) then
		act(target, "take")
	elseif CollectionService:HasTag(target, NOTE_TAG) then
		callController("VaultController", "openDocument", target, { blur = false })
		act(target, "read")
	elseif CollectionService:HasTag(target, PANEL_TAG) then
		local kind = target:GetAttribute(TA.Puzzle)
		if kind == "Fuse" and target:GetAttribute(TA.PuzzleStep) ~= "Connect" then
			state.asked = target
			act(target, "fit")
		elseif kind == "Key" then
			state.asked = target
			act(target, "fit")
		elseif kind == "Code" then
			state.pad = target
			callController("VaultController", "openPad", target, {
				digits = tonumber(target:GetAttribute(PUZZLE.Digits))
					or CampaignConfig.TowerPuzzles.CodeDigits,
				heading = string.format(COPY.PadHeading, towerOf(target)),
				status = CampaignGuide.atBox("Code", towerOf(target)),
				done = COPY.ReplyUnlocked,
				denied = COPY.ReplyWrongCode,
				blur = false,
				submit = function(code: string)
					act(target, "code", code)
				end,
			})
		elseif kind == "Fuse" or kind == "Switches" or kind == "Panel" then
			state.asked = target
			act(target, "open")
		end
	end
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function TowerPuzzleController:start()
	trove:connect(Remotes.Event.TowerPuzzleResult.OnClientEvent, onResult)

	--[[ A junction box losing its tag is its puzzle solved (or the round
	     tearing it down): whatever this opened on it closes, saying the
	     success first if this client's own answer is the one in flight. ]]
	trove:connect(CollectionService:GetInstanceRemovedSignal(PANEL_TAG), function(instance: Instance)
		if instance == state.pad then
			callController("VaultController", "closeFor", instance, true)
		end
		if instance == state.board then
			callController("GeneratorController", "closeFor", instance, true)
		end
		if instance == state.asked then
			state.asked = nil
		end
	end)

	trove:connect(RunService.Heartbeat, step)
end

function TowerPuzzleController:destroy()
	trove:destroy()
end

Registry.register("TowerPuzzleController", TowerPuzzleController)

return TowerPuzzleController
