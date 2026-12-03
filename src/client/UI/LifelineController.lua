--!strict
--[[
	LifelineController — beacons for a teammate who needs you. A STUB, on purpose.

	── WHAT THIS WILL BE ───────────────────────────────────────────────────────
	A teammate who is down, hanging from a ledge or pinned somewhere you cannot
	see gets a beacon on a ring around the crosshair: their colour says who,
	the glyph says what, and a caption says how far. It only ever draws for
	somebody off-screen — a teammate in view already has an outline. And when a
	rescue lands, one SAVED stamp credits it, to the rescuer and to the rescued,
	from the server's own record of who did it. The moments lane fills this file
	in; UITheme.Lifeline holds its numbers and docs/UI_MOTION.md says where it is
	allowed to draw.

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

local LifelineController = {}

function LifelineController:init() end

function LifelineController:start() end

--[[ False while the main menu is up (MainMenuController's pushSuppression). The
     beacons will hide with the HUD. ]]
function LifelineController:setVisible(_value: boolean) end

--[[ True while OverlayController shows a full-frame card. The beacons and any
     stamp will go with it at once. ]]
function LifelineController:setCinematic(_value: boolean) end

Registry.register("LifelineController", LifelineController)

return LifelineController
