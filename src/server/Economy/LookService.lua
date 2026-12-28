--!nonstrict
--[[
	LookService — name cards, the color of a name, and the badges pinned to a card: what is bought, what is put
	on, and what everybody else sees of it.

	What there is and what it costs is Config/LookConfig, and which badges there are Config/BadgeConfig. What
	somebody has is in their profile, and ProfileService alone writes it and alone decides whether they may have
	it. This listens, says why not in words, and keeps what others see in step.

	── TWO THINGS ARE ASKED FOR ────────────────────────────────────────────────
	BuyLook carries an id and nothing else: no price and no level ever comes from a client. A purchase is refused
	with the reason, because somebody pressed a button and waits. WearLook puts something on or takes it off, and
	has no answer of its own: the profile that is sent afterwards is the answer, also when it was refused, so a
	screen that has drawn it already is put right.

	── WHAT OTHERS SEE ─────────────────────────────────────────────────────────
	Four attributes on the player. WornCard, WornColor and WornBadges are read by every screen with a name on it,
	and WornLight is the color of their flashlight (FlashlightController, CarryVisualService).
	They are written from the profile and from nowhere else, whenever it changes: a card somebody does not have
	any more is off everybody's screens by itself.

	── EACH HAS ITS SWITCH ─────────────────────────────────────────────────────
	LookConfig.Enabled is for cards and colors, BadgeConfig.Enabled for the badges on them. With both off nothing
	in here listens, and no attribute is ever written.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BadgeConfig = require(Shared.Config.BadgeConfig)
local LookConfig = require(Shared.Config.LookConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local LookService = {}

local serviceTrove = Trove.new()

local WORN = table.freeze({
	Card = Attributes.Player.WornCard,
	Color = Attributes.Player.WornColor,
	Light = Attributes.Player.WornLight,
	Badges = Attributes.Player.WornBadges,
}) :: { [string]: string }

-- The least time between two purchases of one player, as at the other counters, in seconds.
local BUY_EVERY = 0.25
--[[ And between two times that what somebody wears goes out. All of it is taken into the profile the moment it is
     asked for, so the last press always counts, and it is told to everybody so often and no more. ]]
local TELL_EVERY = 0.25
--[[ How long after the last purchase the profile is written, as at the workbench: people buy a card and the color
     for it, and a write each would run into Roblox's limit for one key. The price and what was bought are in one
     write, so a server that dies in between has lost both or neither. Leaving the game writes in any case. ]]
local SAVE_AFTER = 5
-- Longer than anything there is to ask for. What is longer is not looked at.
local LONGEST_ID = 48
local LONGEST_WORN = 200

--[[ Refusals, as the button says them. Each says what to do about it where there is something to do. The two that
     carry a number are put together in `reasonFor`. ]]
local REASON = table.freeze({
	notready = "YOUR PROFILE IS STILL LOADING",
	unknown = "THAT IS NOT FOR SALE",
	owned = "THIS IS YOURS ALREADY",
	season = "THIS COMES FROM THE STREET",
	fast = "ONE AT A TIME",
	failed = "THAT DID NOT WORK. NOTHING WAS PAID.",
}) :: { [string]: string }

type Desk = {
	-- When the last purchase, and the last refusal for being too quick, went out.
	boughtAt: number,
	toldAt: number,
	-- Which purchase is waited after for the write.
	bought: number,
	-- When what they wear last went out, whether it is about to, and whether their own screen asked for it.
	wornAt: number,
	waiting: boolean,
	asked: boolean,
}

local desks: { [Player]: Desk } = setmetatable({}, { __mode = "k" }) :: any

local function deskOf(player: Player): Desk
	local desk = desks[player]
	if not desk then
		desk = {
			boughtAt = -math.huge,
			toldAt = -math.huge,
			bought = 0,
			wornAt = -math.huge,
			waiting = false,
			asked = false,
		}
		desks[player] = desk
	end
	return desk
end

-- ── what everybody sees ─────────────────────────────────────────────────────

--[[ Whether the attributes say something else than the profile. Asked at every change of a profile, which every kill
     is one of, so it makes nothing and sends nothing while they agree. ]]
local function differs(player: Player, worn: any): boolean
	for kind, name in WORN do
		if (player:GetAttribute(name) or "") ~= (worn[kind] or "") then
			return true
		end
	end
	return false
end

local function tell(player: Player)
	local desk = deskOf(player)
	desk.waiting = false
	desk.wornAt = os.clock()
	local profiles = Registry.find("ProfileService")
	if not profiles or not player.Parent or not profiles:isReady(player) then
		return
	end
	local worn = profiles:getWorn(player)
	for kind, name in WORN do
		local value = worn[kind] or ""
		if player:GetAttribute(name) ~= value then
			player:SetAttribute(name, value)
		end
	end
	if desk.asked then
		desk.asked = false
		profiles:sync(player)
	end
end

-- Now, or as soon as the last time is long enough ago.
local function tellSoon(player: Player)
	local desk = deskOf(player)
	if desk.waiting then
		return
	end
	local wait = desk.wornAt + TELL_EVERY - os.clock()
	if wait <= 0 then
		tell(player)
		return
	end
	desk.waiting = true
	task.delay(wait, tell, player)
end

local function onProfileChanged(player: Player)
	local profiles = Registry.find("ProfileService")
	if profiles and player.Parent and differs(player, profiles:getWorn(player)) then
		tellSoon(player)
	end
end

-- ── putting it on ───────────────────────────────────────────────────────────

local function onWear(player: Player, kind: any, id: any)
	if typeof(kind) ~= "string" or typeof(id) ~= "string" or not WORN[kind] then
		return
	end
	if #id > (if kind == "Badges" then LONGEST_WORN else LONGEST_ID) then
		return
	end
	local profiles = Registry.find("ProfileService")
	if not profiles or not profiles:isReady(player) then
		return
	end
	--[[ Not written out: what one wears is a preference and rides the autosave, for the reason
	     ProgressionService.onSetWorn gives. Refused or not, their screen is sent what is so now. ]]
	profiles:wearLook(player, kind, id)
	deskOf(player).asked = true
	tellSoon(player)
end

-- ── buying ──────────────────────────────────────────────────────────────────

local function answer(player: Player, id: string, ok: boolean, reason: string?, price: number?)
	if player.Parent then
		Remotes.Event.PurchaseResult:FireClient(player, {
			itemId = id,
			ok = ok,
			reason = reason or "",
			price = price,
		})
	end
end

local function reasonFor(player: Player, profiles: any, id: string, why: string?): string
	local look = LookConfig.get(id)
	if look and why == "level" then
		return string.format("OPENS AT LEVEL %d", look.level)
	elseif look and why == "scrip" then
		local missing = math.max(look.price - profiles:getScrip(player), 1)
		return string.format("%d MORE %s", missing, ProgressionConfig.CurrencySymbol)
	elseif look and why == "earned" then
		-- Never sold: the way to it is the sentence on the card itself.
		return look.how or REASON.unknown
	end
	return REASON[why or ""] or REASON.failed
end

local function saveSoon(player: Player, desk: Desk)
	desk.bought += 1
	local mine = desk.bought
	task.delay(SAVE_AFTER, function()
		local profiles = Registry.find("ProfileService")
		if desk.bought == mine and profiles then
			profiles:flush(player)
		end
	end)
end

local function onBuy(player: Player, id: any)
	if typeof(id) ~= "string" or #id > LONGEST_ID then
		return
	end
	local desk = deskOf(player)
	local now = os.clock()
	if now - desk.boughtAt < BUY_EVERY then
		--[[ Told all the same, because their button waits for an answer. Not every time, though, or somebody who
		     sends a thousand of these is sent a thousand back. ]]
		if now - desk.toldAt >= BUY_EVERY * 0.5 then
			desk.toldAt = now
			answer(player, id, false, REASON.fast)
		end
		return
	end
	desk.boughtAt = now

	local profiles = Registry.find("ProfileService")
	if not profiles then
		answer(player, id, false, REASON.notready)
		return
	end
	local ok, why = profiles:buyLook(player, id)
	if not ok then
		answer(player, id, false, reasonFor(player, profiles, id, why))
		return
	end
	local look = LookConfig.get(id) :: LookConfig.Look
	answer(player, id, true, nil, look.price)
	saveSoon(player, desk)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function LookService:init() end

function LookService:start()
	if not LookConfig.Enabled and not BadgeConfig.Enabled then
		return
	end
	if LookConfig.Enabled then
		serviceTrove:connect(Remotes.Event.BuyLook.OnServerEvent, onBuy)
	end
	serviceTrove:connect(Remotes.Event.WearLook.OnServerEvent, onWear)

	local profiles = Registry.find("ProfileService")
	if profiles then
		serviceTrove:add(profiles.loaded:connect(tell))
		serviceTrove:add(profiles.changed:connect(onProfileChanged))
		-- Whoever was here before this was: in Studio the player joins while the server is still starting.
		for _, player in Players:GetPlayers() do
			if profiles:isReady(player) then
				tell(player)
			end
		end
	else
		warn("[LookService] no ProfileService; nobody wears anything")
	end
end

function LookService:destroy()
	table.clear(desks)
	serviceTrove:destroy()
end

Registry.register("LookService", LookService)

return LookService
