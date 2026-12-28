--!nonstrict
--[[
	ProfileController — this client's copy of what the player owns.

	Dollars, unlocks, and the three loadouts, mirrored from the server and handed
	to whatever wants to draw them. The shop and the loadout screen both read it;
	neither keeps a copy, because two copies is how a shop shows a balance the
	loadout screen disagrees with.

	── IT IS A MIRROR, NOT A STORE ──────────────────────────────────────────────
	Nothing here decides anything. Buying sends a request and waits; the balance
	does not move until the server says it moved. That is slower than predicting
	it locally and it is the right trade for money: a predicted purchase that the
	server then refuses leaves the player looking at a balance that is wrong and
	an item they do not have, and there is no good way to explain it to them.

	The one exception is nothing at all — there is no exception. Every number on
	every screen came from the server.

	── TWO CHANNELS, ON PURPOSE ─────────────────────────────────────────────────
	  * `ProfileSynced` carries the whole profile — the unlock set and all three
	    loadouts — and fires on load and after a STRUCTURAL change: something
	    bought, a loadout edited, the active one switched.
	  * `Attributes.Player.Dollars` carries the balance alone and moves on every
	    kill, three hundred times a round.

	The split is load-bearing rather than tidy. Syncing on every change meant
	firing the entire profile at a client twice a second during a horde to say a
	number that was already on its way as an attribute — see ProfileService's
	`markChanged`.

	The delta between two attribute values IS the earning, which is what feeds
	the "+$4" that appears when something dies. No remote carries it, because the
	subtraction already knows.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local GameConfig = require(Shared.Config.GameConfig)
local AbilityConfig = require(Shared.Config.AbilityConfig)
local LoadoutConfig = require(Shared.Config.LoadoutConfig)
local NewGuns = require(Shared.Util.NewGuns)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

local PA = Attributes.Player

--[[ How long a purchase may sit unanswered before the button comes back. See
     `buy` — without it a dropped remote locks the shop for the session. ]]
local PURCHASE_TIMEOUT = 6
--[[ A hair over EconomyService's 0.35 s SetPurchaseGoal throttle. Sends are
     trailing, so the LAST pin a player taps is the one the server hears even
     when they tap faster than this. ]]
local GOAL_SEND_GAP = 0.4
local GOAL_MAX_LENGTH = 32

local ProfileController = {}

--[[ () — after anything in the profile changed. Screens redraw off this rather
     than polling; it fires for a balance change too, which is what keeps a shop
     that is open while a round is running honest. ]]
ProfileController.changed = Signal.new()

--[[ (amount: number, balance: number) — money arrived. Derived from the balance
     moving UP, so it covers kills, round bonuses and anything else the server
     ever pays, without any of them needing to say so. ]]
ProfileController.earned = Signal.new()

--[[ (payload) — the itemised end-of-round total. The one thing the client
     cannot derive, because it cannot see the bonus arithmetic. ]]
ProfileController.paid = Signal.new()

--[[ (itemId: string, ok: boolean, reason: string?) — the answer to a purchase.
     The shop draws the reason verbatim; they are written for a player to read. ]]
ProfileController.purchaseAnswered = Signal.new()

local player = Players.LocalPlayer
local trove = Trove.new()

-- As ProfileService sends them. Nil in `worn` is the plain card, the card's own color, and no badge.
export type Looks = {
	owned: { [string]: boolean },
	worn: { Card: string?, Color: string?, Badges: string? },
}
export type HistoryRow = {
	mode: string,
	map: string,
	difficulty: string?,
	wave: number,
	won: boolean,
	kills: number,
	revives: number,
	when: number,
}

local state = {
	ready = false,
	degraded = false,
	dollars = 0,
	owned = {} :: { [string]: boolean },
	loadouts = LoadoutConfig.sanitiseAll(nil, nil),
	loadoutNames = LoadoutConfig.sanitiseNames(nil),
	active = 1,
	--[[ The ability half of the same profile. It rides the same sync for the
	     same reason the loadouts do: one payload, one arrival order, and no
	     screen that has to reconcile two halves that showed up separately. ]]
	abilities = {} :: { [string]: boolean },
	abilitySlots = AbilityConfig.sanitiseSlots(nil, nil),
	--[[ The id currently waiting on the server, so the shop can grey its own BUY
	     button rather than letting somebody press it four times while a
	     DataStore write is in flight. ]]
	pending = "",
	--[[ The one Dollar item this player is saving for, or "". Predicted locally
	     like `active`; the server's copy arrives on every sync. ]]
	goal = "",
	-- Whether the way round the menu has been paid for: once in a profile's life.
	tourPaid = false,
	-- Name cards and colors: what may be put on, bought or earned, and what is.
	looks = { owned = {}, worn = {} } :: Looks,
	badges = {} :: { [string]: boolean },
	-- The last rounds, newest first.
	history = {} :: { HistoryRow },
}

--[[ What the server was last told, or last said, the goal is; and whether a
     trailing send is waiting out GOAL_SEND_GAP. ]]
local goalSent = ""
local goalSentAt = -math.huge
local goalSendQueued = false

-- ── reading ─────────────────────────────────────────────────────────────────

--[[ Whether the server has sent a profile yet. Every screen checks it: a shop
     drawn against an empty profile shows everything as unaffordable and reads
     as a bug rather than as a wait. ]]
function ProfileController:isReady(): boolean
	return state.ready
end

--[[ True when the server could not reach a DataStore. The shop says so out loud
     rather than letting somebody spend an evening's Dollars on something that
     will not be there tomorrow. ]]
function ProfileController:isDegraded(): boolean
	return state.degraded
end

function ProfileController:isTourPaid(): boolean
	return state.tourPaid
end

function ProfileController:getDollars(): number
	return state.dollars
end

function ProfileController:owns(itemId: string): boolean
	return state.owned[itemId] == true
end

--[[ The whole unlock set, by reference. Read by the loadout screen, which needs
     to ask about a weapon it has not drawn a row for yet — see
     LoadoutConfig.candidates and the one weapon that is listed only to the
     account holding it. Nothing mutates it; the sync replaces it wholesale. ]]
function ProfileController:getOwned(): { [string]: boolean }
	return state.owned
end

--[[ The cards and colors this player may put on, and what they wear: { owned = { [id] = true }, worn = { Card,
     Color, Badges } }. `owned` is everything, bought and earned. By reference, as getOwned. ]]
function ProfileController:getLooks(): Looks
	return state.looks
end

-- The badges they have earned, by id.
function ProfileController:getBadges(): { [string]: boolean }
	return state.badges
end

-- The last rounds they have played, newest first. Empty for somebody who has played none since there is one.
function ProfileController:getHistory(): { HistoryRow }
	return state.history
end

function ProfileController:canAfford(itemId: string): boolean
	local price = EconomyConfig.priceOf(itemId)
	return price ~= nil and state.dollars >= price
end

function ProfileController:ownsAbility(id: string): boolean
	return state.abilities[id] == true
end

function ProfileController:getAbilities(): { [string]: boolean }
	return state.abilities
end

function ProfileController:getAbilitySlots(): { string }
	return state.abilitySlots
end

--[[ Which slot this ability is in, or 0. The question the panel asks about
     every row, so it is answered here rather than by five copies of a loop. ]]
function ProfileController:abilitySlotOf(id: string): number
	if id == "" then
		return 0
	end
	for index, equipped in state.abilitySlots do
		if equipped == id then
			return index
		end
	end
	return 0
end

--[[ The three, as stored. Returned by reference on purpose: the loadout screen
     edits a COPY it makes itself and sends the result, so nothing here is ever
     half-edited by a screen that was closed midway. ]]
function ProfileController:getLoadouts(): { LoadoutConfig.Loadout }
	return state.loadouts
end

function ProfileController:getActiveIndex(): number
	return state.active
end

function ProfileController:getLoadout(index: number): LoadoutConfig.Loadout
	return state.loadouts[LoadoutConfig.clampIndex(index)] or LoadoutConfig.sanitise(nil, nil)
end

--[[ What this loadout is called. Never empty: sanitiseNames answers a default
     for every index it does not find, so a screen can draw this without a
     fallback of its own and a profile saved before naming existed reads as
     LOADOUT 1, 2, 3 rather than as three blank rows. ]]
function ProfileController:getLoadoutName(index: number): string
	local slot = LoadoutConfig.clampIndex(index)
	return state.loadoutNames[slot] or LoadoutConfig.defaultName(slot)
end

--[[ Renames one. Drawn immediately, like setActive and for the same reason: the
     player typed it, they are looking at the field, and a name that snapped back
     to the old one for a round trip would read as the edit being rejected. The
     server sanitises and the next sync is what settles it. ]]
function ProfileController:setLoadoutName(index: number, name: string)
	if not state.ready then
		return
	end
	local slot = LoadoutConfig.clampIndex(index)
	local cleaned = LoadoutConfig.sanitiseName(name, slot)
	if state.loadoutNames[slot] == cleaned then
		return
	end
	state.loadoutNames[slot] = cleaned
	Remotes.Event.SetLoadoutName:FireServer({ index = slot, name = cleaned })
	ProfileController.changed:fire()
end

--[[ Whether a purchase for this id is in flight. One at a time: the shop has one
     BUY button and a second press while the first is unanswered is a player
     wondering whether it worked, not a player asking to buy two. ]]
function ProfileController:isPending(itemId: string?): boolean
	if itemId == nil then
		return state.pending ~= ""
	end
	return state.pending == itemId
end

-- ── asking ──────────────────────────────────────────────────────────────────

-- Counts purchase requests, so a timeout can tell its own from a newer one.
local purchaseGeneration = 0

--[[
	Asks the server to sell this player something.

	Refused locally only for the things the client can be certain about without
	guessing — not ready, already pending — because every other answer belongs to
	the server and duplicating its rules here is how the two end up disagreeing
	about what something costs.
]]
function ProfileController:buy(itemId: string): boolean
	if not state.ready or state.pending ~= "" or typeof(itemId) ~= "string" then
		return false
	end
	state.pending = itemId
	purchaseGeneration += 1
	local mine = purchaseGeneration
	Remotes.Event.PurchaseItem:FireServer(itemId)
	ProfileController.changed:fire()

	--[[
		A deadline on the answer.

		`pending` greys the BUY button so nobody presses it four times while a
		DataStore write is in flight. Without this it is also a permanent lock:
		a dropped remote, a server-side error, or a request the server throttled
		away leaves it set for the rest of the session and the player can never
		buy anything again. PURCHASE_TIMEOUT is far longer than the round trip —
		it has to survive a DataStore write — and far shorter than the session it
		would otherwise cost.
	]]
	--[[ Tied to THIS request. A refused buy of X and a second press of X inside
	     the timeout had the first timer cancel the second purchase while it
	     was still in flight. ]]
	task.delay(PURCHASE_TIMEOUT, function()
		if state.pending == itemId and purchaseGeneration == mine then
			state.pending = ""
			ProfileController.purchaseAnswered:fire(itemId, false, "NO ANSWER FROM THE SERVER")
			ProfileController.changed:fire()
		end
	end)
	return true
end

--[[ Saves one of the three. The server sanitises it against what this player
     actually owns, so a slot naming something unowned comes back as the default
     rather than as a refusal. ]]
function ProfileController:setLoadout(index: number, slots: LoadoutConfig.Loadout)
	if not state.ready then
		return
	end
	Remotes.Event.SetLoadout:FireServer({ index = LoadoutConfig.clampIndex(index), slots = slots })
end

function ProfileController:setActive(index: number)
	if not state.ready then
		return
	end
	local wanted = LoadoutConfig.clampIndex(index)
	if wanted == state.active then
		return
	end
	--[[ Drawn immediately rather than waiting for the round trip. The exception
	     to the rule at the top of this file, and a deliberate one: this is a
	     preference rather than a balance, the server cannot refuse it, and a
	     radio button that takes a hundred milliseconds to move reads as broken.
	     The next sync overwrites it either way. ]]
	state.active = wanted
	Remotes.Event.SetActiveLoadout:FireServer(wanted)
	ProfileController.changed:fire()
end

-- ── the purchase goal ───────────────────────────────────────────────────────

function ProfileController:getGoal(): string
	return state.goal
end

--[[ Whether `id` may be pinned: the client copy of ProfileService's goalAllowed,
     a priced, for-sale Dollar item this player does not own yet. Checked before
     anything is drawn, so a pin the server would refuse never appears. Reads
     the merged owned sets, so an owner, who holds everything, can pin nothing. ]]
function ProfileController:canPin(id: string): boolean
	if not state.ready or typeof(id) ~= "string" or id == "" or #id > GOAL_MAX_LENGTH then
		return false
	end
	if GameConfig.isOwner(player) then
		return false
	end
	local entry = EconomyConfig.get(id)
	if entry then
		return entry.price > 0
			and not entry.soon
			and entry.category ~= EconomyConfig.PassCategory
			and state.owned[id] ~= true
	end
	local ability = AbilityConfig.get(id)
	return ability ~= nil and not ability.codeOnly and ability.price > 0 and state.abilities[id] ~= true
end

local function sendGoal()
	goalSendQueued = false
	if state.goal == goalSent then
		return
	end
	goalSent = state.goal
	goalSentAt = os.clock()
	Remotes.Event.SetPurchaseGoal:FireServer(state.goal)
end

--[[ Pins one item as what this player is saving for, or unpins with "". Drawn
     immediately, for setActive's reason: a preference rather than a balance.
     The send waits out GOAL_SEND_GAP when the last one was recent, and then
     carries whatever is pinned BY THEN, so a quick pin-unpin-pin can never leave
     the server holding a different answer from the screen. ]]
function ProfileController:setGoal(id: string): boolean
	if not state.ready or typeof(id) ~= "string" or #id > GOAL_MAX_LENGTH then
		return false
	end
	if id ~= "" and not ProfileController:canPin(id) then
		return false
	end
	if state.goal == id then
		return false
	end
	state.goal = id
	local wait = goalSentAt + GOAL_SEND_GAP - os.clock()
	if wait <= 0 then
		sendGoal()
	elseif not goalSendQueued then
		goalSendQueued = true
		task.delay(wait, sendGoal)
	end
	ProfileController.changed:fire()
	return true
end

-- ── receiving ───────────────────────────────────────────────────────────────

--[[ The loadouts as they came last. A gun that needs its file (Util/NewGuns) is none this screen knows
     until it is told that the file is there, and one that was read before that has another in its place. ]]
local sentLoadouts: any = nil

local function onSynced(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	sentLoadouts = payload.loadouts

	--[[ The attribute's balance when there is one: it is written on every change, and
	     this payload can be older. CLAIM TODAY sends the profile a moment before it
	     pays, so a sync that landed after the money took it off the screen again,
	     and out of the shop, until the next kill. ]]
	local balance = Attributes.get(player, PA.Dollars, payload.dollars)
	state.dollars = if typeof(balance) == "number" then math.max(balance, 0) else 0
	state.owned = if typeof(payload.owned) == "table" then payload.owned else {}
	state.degraded = payload.degraded == true
	state.tourPaid = payload.tourPaid == true
	state.active = LoadoutConfig.clampIndex(payload.active)
	--[[ Sanitised again on arrival. Not distrust of the server — it sanitised
	     these on the way out — but the SHAPE has to be right for the screens
	     that index it, and a payload that arrived malformed for any reason
	     should produce a drawable loadout rather than a nil index. ]]
	state.loadouts = LoadoutConfig.sanitiseAll(payload.loadouts, nil)
	state.loadoutNames = LoadoutConfig.sanitiseNames(payload.loadoutNames)
	state.abilities = if typeof(payload.abilities) == "table" then payload.abilities else {}
	-- Same reasoning as the loadouts above: the shape has to be right to index.
	state.abilitySlots = AbilityConfig.sanitiseSlots(payload.abilitySlots, nil)
	-- Never nil and always tables, whatever came: three screens index them.
	local looks = if typeof(payload.looks) == "table" then payload.looks else {}
	state.looks = {
		owned = if typeof(looks.owned) == "table" then looks.owned else {},
		worn = if typeof(looks.worn) == "table" then looks.worn else {},
	}
	state.badges = if typeof(payload.badges) == "table" then payload.badges else {}
	state.history = if typeof(payload.history) == "table" then payload.history else {}
	--[[ The server's pin, unless a send is still waiting: then the player's
	     newer choice stands and goes out when the wait ends. ]]
	local goal = if typeof(payload.goal) == "string" then payload.goal else ""
	goalSent = goal
	if not goalSendQueued then
		state.goal = goal
	end
	state.ready = true
	--[[ `pending` is deliberately NOT cleared here. A sync fires for any
	     structural change — a loadout edited on another screen — and clearing it
	     on one of those would re-enable BUY while a purchase was still in flight,
	     which is a second purchase waiting to happen. PurchaseResult owns it, and
	     the timeout in `buy` covers a result that never arrives. ]]

	ProfileController.changed:fire()
end

--[[
	The balance, off the attribute rather than the sync.

	It moves on every kill and the sync does not fire for those — see the header.
	A rise is money arriving, which is all the "+$4" popup needs to know; a fall
	is a purchase, and the sync that follows it says what was bought.
]]
local function onBalanceChanged()
	local value = Attributes.get(player, PA.Dollars, state.dollars)
	if typeof(value) ~= "number" then
		return
	end
	local delta = value - state.dollars
	state.dollars = value
	if delta > 0 and state.ready then
		ProfileController.earned:fire(delta, value)
	end
	ProfileController.changed:fire()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function ProfileController:init()
	trove:connect(Remotes.Event.ProfileSynced.OnClientEvent, onSynced)
	trove:connect(player:GetAttributeChangedSignal(PA.Dollars), onBalanceChanged)
	trove:connect(NewGuns.changed, function()
		if state.ready then
			state.loadouts = LoadoutConfig.sanitiseAll(sentLoadouts, nil)
			ProfileController.changed:fire()
		end
	end)

	trove:connect(Remotes.Event.PurchaseResult.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		local itemId = tostring(payload.itemId or "")
		if state.pending == itemId then
			state.pending = ""
		end
		ProfileController.purchaseAnswered:fire(itemId, payload.ok == true, tostring(payload.reason or ""))
		ProfileController.changed:fire()
	end)

	trove:connect(Remotes.Event.RoundPayout.OnClientEvent, function(payload: any)
		if typeof(payload) == "table" then
			ProfileController.paid:fire(payload)
		end
	end)
end

function ProfileController:start()
	--[[ A profile can finish loading before this client finished booting, in
	     which case the server's sync fired into a listener that did not exist
	     yet. Asking is cheap and removes the race entirely. ]]
	Remotes.Event.RequestProfile:FireServer()

	--[[ The attribute may already be set from before the connection above
	     existed, for the same reason. Reading it once here is what stops a
	     player's balance showing zero until their first kill. ]]
	local existing = Attributes.get(player, PA.Dollars, nil)
	if typeof(existing) == "number" then
		state.dollars = existing
	end
end

function ProfileController:destroy()
	trove:destroy()
end

Registry.register("ProfileController", ProfileController)

return ProfileController
