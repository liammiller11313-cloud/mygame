--!nonstrict
--[[
	ItemUse — what of the player's own things is being used right now, how far it is,
	and what HEAL would use.

		local kind, elapsed, seconds = itemUse:getUse()   -- "Self", "Friend" or nil
		itemUse:press()                                   -- HEAL: use it, or put it away
		itemUse:stop()                                    -- put a medkit away again
		itemUse:getOffer()                                -- "Health", "Pills" or nil

	The server runs the clock of a medkit (InventoryService, SurvivorService) and says
	twice what it is doing: how long this one takes, and that it is over. Three things
	draw it (the prompt's bar, the ring round the pad's button and the hands with the
	bandage), and the last two ask here, so that none of them can be a second ahead of
	another. It decides nothing: whether a kit may be used, and when it is spent, is
	the server's.

	── WHEN HEAL IS THERE ──────────────────────────────────────────────────────
	HEAL is one tap that spends a medkit, so it must not be a button that is simply
	always up, and it must not blink in a fight either. So:

	  * never for something the server would refuse. A medkit is offered by the same
	    three things SurvivorService:wantsMedkit goes by (health missing for good, a
	    fall on the ledger, black and white), pills by there being room for them;
	  * not for a scratch. A kit gives back a share of what is missing, so on 90 health
	    it is all but thrown away. Under OFFER of what the item goes by it is offered,
	    and once up it stays until KEEP more than that, so that one point up and down
	    is not a button coming and going;
	  * and only after the reason has stood for a moment (SETTLE), and it goes only
	    after the reason has been gone for one (LINGER).

	── WHICH ───────────────────────────────────────────────────────────────────
	The medkit before the pills, and the pills before the adrenaline. The same order as
	H on a keyboard (InputController), so that the two never spend a different thing.
	A medkit is the one that heals for good; pills and adrenaline drain away again.
	Adrenaline is kept back until things are bad, because what it is really carried for
	is the running. The button's picture is the item, so which one is never a guess.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

local PA = Attributes.Player
local LA = Attributes.Loadout
local SLOT = Enums.Slot
local STATE = Enums.SurvivorState
local FULL = GameConfig.Survivor.MaxHealth

--[[ At or under this much health an item is offered. A medkit goes by the health that is
     there for good, the other two by all of it, which is what each of them fills. ]]
local OFFER: { [string]: number } = {
	[Enums.HealthItem.Medkit] = 75,
	[Enums.PillItem.PainPills] = 60,
	[Enums.PillItem.Adrenaline] = 45,
}
local KEEP = 10
local SETTLE = 0.35
local LINGER = 0.8

--[[ How near the end of its time a use has to have been to count as done: the server says
     only that it is over, and the two messages do not travel equally fast. ]]
local NEARLY = 0.25
--[[ And how long past its end one is believed in when no word comes at all, a dropped
     connection. The hands must not wind a bandage for ever. ]]
local OVERDUE = 1.5
-- A second tap this soon after the one that began it is the same thumb, not a change of mind.
local SAME_TAP = 0.5
-- How long after asking for pills an empty slot still means they were taken, not dropped.
local ANSWER = 1.5

local UPRIGHT: { [string]: boolean } = {
	[STATE.Healthy] = true,
	[STATE.Hurt] = true,
}

local player = Players.LocalPlayer
local trove = Trove.new()

local ItemUse = {
	began = Signal.new(), -- (kind: string, seconds: number)
	ended = Signal.new(), -- (kind: string, done: boolean)
	taken = Signal.new(), -- (itemId: string), pills or adrenaline, which take no time
}

type Use = { kind: string, since: number, seconds: number }

--[[ A medkit on oneself and one on a friend are two clocks on the server, and somebody can
     have both going: the first runs by itself, the second is held. ]]
local uses: { [string]: Use } = {}

local offer = {
	-- What HEAL would use, as shown, and since when something else has been the answer.
	slot = nil :: string?,
	itemId = "",
	wanted = nil :: string?,
	since = 0,
}
local asked = { slot = "", itemId = "", at = -math.huge }

local function read(name: string, default: any): any
	return Attributes.get(player, name, default)
end

local function upright(): boolean
	return UPRIGHT[read(PA.State, "")] == true
end

local function finish(kind: string, done: boolean?)
	local use = uses[kind]
	if not use then
		return
	end
	uses[kind] = nil
	ItemUse.ended:fire(kind, if done == nil then os.clock() - use.since >= use.seconds - NEARLY else done)
end

local function begin(kind: string, seconds: number)
	finish(kind, false)
	uses[kind] = { kind = kind, since = os.clock(), seconds = math.max(seconds, 0.05) }
	ItemUse.began:fire(kind, seconds)
end

--[[ What is being used, how long it has been and how long it takes, or nil. The friend
     first: that is the one a thumb is on. ]]
function ItemUse:getUse(): (string?, number, number)
	local use = uses.Friend or uses.Self
	if not use then
		return nil, 0, 0
	end
	return use.kind, math.min(os.clock() - use.since, use.seconds), use.seconds
end

--[[ Puts a medkit that is being used on oneself away again, and answers whether there was
     one. The kit is kept: the server spends it at the end. One on a friend is stopped by
     letting go of the button it is held with. ]]
function ItemUse:stop(): boolean
	local use = uses.Self
	if not use then
		return false
	end
	if os.clock() - use.since >= SAME_TAP then
		Remotes.Event.UseItem:FireServer(SLOT.Health, true)
	end
	return true
end

-- Every use this client asks for goes through here, so that the hands know what was in the slot.
function ItemUse:ask(slot: string)
	asked.slot, asked.at = slot, os.clock()
	asked.itemId = if slot == SLOT.Pills then read(LA.PillItemId, "") else ""
	Remotes.Event.UseItem:FireServer(slot)
end

--[[ The slot whose item would do something for this player now, with `slack` more health
     than it takes to be offered. Only what the server would say yes to. ]]
local function choose(slack: number): string?
	if
		not upright()
		or read(PA.IsWalrus, false) == true
		or read(PA.ManningTurret, false) == true
		or uses.Friend
	then
		return nil
	end
	local health = read(PA.Health, FULL)
	if read(LA.HealthItemId, "") == Enums.HealthItem.Medkit then
		local fallen = read(PA.IncapCount, 0) > 0 or read(PA.IsBlackAndWhite, false) == true
		if fallen or (health < FULL and health <= OFFER.Medkit + slack) then
			return SLOT.Health
		end
	end
	local pill = read(LA.PillItemId, "")
	local at = OFFER[pill]
	if at and health + read(PA.TempHealth, 0) <= at + slack then
		return SLOT.Pills
	end
	return nil
end

--[[ Whether using what is in `slot` would do anything for this player, by the server's own
     rule: a medkit gives back what is gone for good, pills need room, and adrenaline is
     for the running and always does. ]]
function ItemUse:would(slot: string): boolean
	local health = read(PA.Health, FULL)
	if slot == SLOT.Health then
		return health < FULL or read(PA.IncapCount, 0) > 0 or read(PA.IsBlackAndWhite, false) == true
	elseif slot == SLOT.Pills and read(LA.PillItemId, "") == Enums.PillItem.PainPills then
		return health + read(PA.TempHealth, 0) < FULL
	end
	return true
end

--[[ What HEAL would use, and the item, or nil for no button. Asked over and over by whoever
     draws it; see the header for how it keeps still. ]]
function ItemUse:getOffer(): (string?, string)
	local now = os.clock()
	local wanted = choose(if offer.slot then KEEP else 0)
	if wanted ~= offer.wanted then
		offer.wanted, offer.since = wanted, now
	end
	--[[ An offer that has nothing behind it any more goes at once: the item is spent, or
	     its owner is on the floor. Only getting better lingers. ]]
	local empty = offer.slot ~= nil
		and (
			not upright()
			or read(if offer.slot == SLOT.Health then LA.HealthItemId else LA.PillItemId, "") == ""
		)
	if wanted ~= offer.slot and (empty or now - offer.since >= (if wanted then SETTLE else LINGER)) then
		offer.slot = if empty and now - offer.since < SETTLE then nil else wanted
	end
	if offer.slot then
		offer.itemId = read(if offer.slot == SLOT.Health then LA.HealthItemId else LA.PillItemId, "")
	end
	return offer.slot, offer.itemId
end

--[[ HEAL: uses what it shows, or puts the medkit away that is running. What it SHOWS, and
     not what would be chosen now, because that is what the thumb was going for. ]]
function ItemUse:press()
	if self:stop() then
		return
	end
	local slot = offer.slot
	if slot then
		-- AIM stays on under a thumb until it is tapped again, and the hands never come over a gun that is aimed.
		local weapon = Registry.find("WeaponController")
		if slot == SLOT.Health and weapon then
			weapon:setAiming(false)
		end
		self:ask(slot)
	end
end

function ItemUse:init() end

function ItemUse:start()
	trove:connect(Remotes.Event.InteractPromptChanged.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local verb = payload.verb
		if payload.visible then
			local seconds = if typeof(payload.duration) == "number" then payload.duration else 0
			if verb == "Healing" then
				begin("Self", seconds)
			elseif verb == "Heal" then
				begin("Friend", seconds)
			else
				finish("Friend", false) -- another hold has taken its place
			end
		elseif verb == "Healing" then
			finish("Self")
		else
			finish("Friend")
		end
	end)

	trove:connect(player:GetAttributeChangedSignal(LA.PillItemId), function()
		if
			read(LA.PillItemId, "") == ""
			and asked.itemId ~= ""
			and os.clock() - asked.at < ANSWER
			and upright()
		then
			local itemId = asked.itemId
			asked.itemId = ""
			ItemUse.taken:fire(itemId)
		end
	end)

	--[[ Whatever ends a life or takes both hands ends this on the spot. The server says so as
	     well, a moment later; the hands must not go on for that moment on a body that has
	     fallen. ]]
	local function drop()
		if not upright() then
			finish("Self", false)
			finish("Friend", false)
		end
	end
	trove:connect(player:GetAttributeChangedSignal(PA.State), drop)
	trove:connect(player.CharacterRemoving, function()
		finish("Self", false)
		finish("Friend", false)
	end)

	trove:connect(RunService.Heartbeat, function()
		if next(uses) == nil then
			return
		end
		local now = os.clock()
		for kind, use in uses do
			if now - use.since > use.seconds + OVERDUE then
				finish(kind, false)
			end
		end
	end)
end

function ItemUse:destroy()
	trove:destroy()
	table.clear(uses)
end

Registry.register("ItemUse", ItemUse)

return ItemUse
