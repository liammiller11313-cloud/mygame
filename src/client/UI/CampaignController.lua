--!nonstrict
--[[
	CampaignController — the Campaign card, and Campaign's world effects on
	this screen.

	The card sits in TopStack's "Campaign" slot, under the objective line it
	explains: the light towers as pips, the ring readout while you stand in
	one, the mast and the chopper's countdown through the finale, and the
	stamps the round's moments earn (Remotes.CampaignBeat). The world effects
	are the red lights' pulse up the radio mast, the towers' strobes and
	lamps, and the power line to the mast — all local, so none of it
	replicates.

	── THIS IS THE STUB ────────────────────────────────────────────────────────
	It draws nothing and touches nothing, and claims no slot, so TopStack's
	strip is exactly as it was. It is here so the cinematic broadcast and
	everything else that will reach for it by Registry name finds the methods
	it will keep, and so the beat has a listener while it is wired. The real
	controller replaces this file.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local CampaignController = {}

local trove = Trove.new()

-- A moment of the round, for the card's stamps. The stub has no card.
local function onBeat(_payload: any) end

-- ── public ──────────────────────────────────────────────────────────────────

--[[ The card hides under a cinematic, like the rest of the HUD. The world
     effects keep running: the cutscene films the pulse. ]]
function CampaignController:setCinematic(_value: boolean) end

-- Hidden while a menu has the screen.
function CampaignController:setVisible(_value: boolean) end

-- The light tower the card is pointing the team at, or nil.
function CampaignController:getTarget(): Model?
	return nil
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function CampaignController:init() end

function CampaignController:start()
	trove:connect(Remotes.Event.CampaignBeat.OnClientEvent, onBeat)
end

function CampaignController:destroy()
	trove:destroy()
end

Registry.register("CampaignController", CampaignController)

return CampaignController
