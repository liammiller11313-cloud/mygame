--!strict
--[[
	LastLightController — IN THE LIGHT, during the finale. A STUB, on purpose.

	── WHAT THIS WILL BE ───────────────────────────────────────────────────────
	In the last wave, once the extraction flare is down, the server says which
	survivors are standing in its circle. This draws that: four brackets that
	snap round the countdown when you step in, a beam of light falling from the
	top of the screen onto them, and a row of pips — one per living survivor, in
	their own colours — that fills as the team gathers, until it reads ALL IN.
	The moments lane fills this file in; UITheme.LastLight holds its numbers and
	docs/UI_MOTION.md says where it is allowed to draw.

	── WHY IT EXISTS EMPTY ─────────────────────────────────────────────────────
	Three places name this controller before it does anything, and every one of
	them has to resolve today:

	  * the client bootstrap's CONTROLLERS list, which audit check 9h fails on a
	    path that is not there;
	  * OverlayController's cinematic broadcast, which hides it under a chapter
	    card;
	  * MainMenuController's pushSuppression, which hides it under the menu —
	    and audit check 36 fails a callController to a method nobody wrote.

	Every method below does nothing, so the game behaves exactly as it did
	before this file existed.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)

local LastLightController = {}

function LastLightController:init() end

function LastLightController:start() end

--[[ False while the main menu is up (MainMenuController's pushSuppression). The
     brackets and the beam will hide with the HUD. ]]
function LastLightController:setVisible(_value: boolean) end

--[[ True while OverlayController shows a full-frame card — and the round's
     result card is one, so it lands on the finale's last frame. Everything here
     will go with it at once. ]]
function LastLightController:setCinematic(_value: boolean) end

Registry.register("LastLightController", LastLightController)

return LastLightController
