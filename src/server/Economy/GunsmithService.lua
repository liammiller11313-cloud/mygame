--!nonstrict
--[[
	GunsmithService — the workbench's half on this side: what is bought there, what is on each gun, what
	the guns are called and how far they have come.

	What there is and what it costs is Config/GunsmithConfig. What a build makes of a gun is GunBuild. What
	somebody has is in their profile, and ProfileService alone writes it. This listens and decides.

	── WHAT IS ASKED FOR IS AN ID ──────────────────────────────────────────────
	Three things come from a client: buy this, this is what is on that gun, call it so. None of them says a
	price, a level or a number of a gun. A build is read place by place against what there is and what this
	player may put on, and what is left is what goes on it: like a loadout, it is kept to what is allowed
	and never refused. A purchase is refused, with the reason in words, because there a player pressed a
	button and waits.

	── WHERE A CHANGE GOES ─────────────────────────────────────────────────────
	Into the profile, always. Into the hands only when that cannot be a way to swap guns in a fight: outside
	a running round, by handing out the whole kit once more (LoadoutService.rearm), and inside one while
	they stand at the bench, which is only open while it is quiet (GunBench.isAt). There it is put on the gun
	they hold with the rounds it has. Everybody else has it on the next body they come back in.

	── HOW A GUN GETS ON ───────────────────────────────────────────────────────
	By what is done with it, at once and not at the end of a round, so that a level is reached in the fight
	it was earned in. Whatever InfectedService says somebody has killed, by the id of the gun that did it; a
	rival, in EVERY MAN FOR THEMSELVES; a wave lived through, for the gun that did most in it; and somebody
	got out of trouble, for the gun on the back of whoever did it. A gun off the floor learns like one's own.

	The Scrip of a level is paid in the same breath. There is nothing to keep about that: a gun's level comes
	out of its xp, which only ever goes up, so no level is ever reached twice. None of it for a profile that
	could not be read. Nothing would be left of it, and it says so at the bench.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local GunBuild = require(Shared.Util.GunBuild)
local GunName = require(Shared.Util.GunName)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)

local XP = GunsmithConfig.Xp
local GUN_SLOTS = { Enums.Slot.Primary, Enums.Slot.Secondary }

local GunsmithService = {}

local serviceTrove = Trove.new()

-- The least time between two purchases, two builds and two answers about a name of one player, in seconds.
local BUY_EVERY = 0.25
local FIT_EVERY = 0.25
local ANSWER_EVERY = 0.5
--[[ And between two names that go out to others. Roblox's rule for whatever a player can write and others can
     read, and not ours to shorten: with less, two people can talk with their guns, past the chat and its
     rules for children, and Roblox takes the text out of the whole game for that. ]]
local NAME_EVERY = 60
-- Longer than any id there is. What is longer is not looked up.
local LONGEST_ID = 24

--[[ How long after the last purchase the profile is written. People buy at the bench one thing after the
     other, and a write each would run into Roblox's limit for one key. Leaving the game writes in any
     case, and so does getting up from the bench in a round. ]]
local SAVE_AFTER = 5

-- A name is asked for so often, with so long in between, before it is given up.
local FILTER_WAITS = { 1, 2 }
-- And after a load, one gun of theirs after the other.
local FILTER_APART = 0.2
-- What could not be asked then is asked again so much later, and so many times.
local FILTER_AGAIN = 60
local FILTER_ROUNDS = 10
--[[ What the filter gives back instead of a text while Roblox lets a game have one a minute from each player: a
     clock for every letter. No answer to whether the name will do. ]]
local CLOCK = "⏱"

--[[ The same friend, got up by the same player, is worth something to a gun once in so many seconds.
     Somebody who lets go of a ledge again and again for a friend is not in trouble. ]]
local SAVE_APART = 45

-- What the bench is tried out with, in Studio (TestSwitches, "Smith").
local TEST_DOLLARS = 60_000
local TEST_SCRIP = 5_000

--[[ Refusals, as they are printed at the bench. Each says what to do about it where there is something
     to do. ]]
local REASON = table.freeze({
	Loading = "YOUR TOOLS ARE ON THE WAY",
	Degraded = "NOTHING CAN BE SAVED RIGHT NOW",
	Fast = "ONE AT A TIME",
	Unknown = "THAT IS NOT ON THE BENCH",
	Owned = "THIS IS YOURS ALREADY",
	NoGun = "NONE OF YOUR GUNS TAKES THIS",
	NotYours = "THIS GUN IS NOT YOURS",
	Failed = "THAT DID NOT WORK. NOTHING WAS PAID.",
	Letters = "USE LETTERS AND NUMBERS",
	BadName = "THAT NAME WILL NOT DO",
	Later = "TRY AGAIN IN A MOMENT",
	Named = "A NEW NAME IN %d SECONDS",
})

local testing = false

type Desk = {
	-- When the last purchase, and the last refusal for being too quick, went out.
	boughtAt: number,
	toldAt: number,
	-- Which purchase is waited after for the write, 0 when there is none to write.
	unsaved: number,
	-- The guns whose build has changed and that nobody has been told of yet.
	changed: { [string]: boolean },
	settling: boolean,
	settledAt: number,
	-- The name asked for last and not worked off yet, and when the one before was.
	name: { weaponId: string, text: string }?,
	naming: boolean,
	answeredAt: number,
	-- Kills by gun since the last wave was over, and whom they last got up, and when.
	tally: { [string]: number },
	got: { [Player]: number },
	-- Whether a gun of theirs has done something since their screens were last sent all of it.
	moved: boolean,
}

local desks: { [Player]: Desk } = setmetatable({}, { __mode = "k" }) :: any
-- When somebody last had a name sent out, by account: leaving and coming back is no way round the minute.
local namedAt: { [number]: number } = {}

local function deskOf(player: Player): Desk
	local desk = desks[player]
	if not desk then
		desk = {
			boughtAt = -math.huge,
			toldAt = -math.huge,
			unsaved = 0,
			changed = {},
			settling = false,
			settledAt = -math.huge,
			name = nil,
			naming = false,
			answeredAt = -math.huge,
			tally = {},
			got = setmetatable({}, { __mode = "k" }) :: any,
			moved = false,
		}
		desks[player] = desk
	end
	return desk
end

local function answer(player: Player, payload: any)
	if player.Parent then
		Remotes.Event.SmithAnswer:FireClient(player, payload)
	end
end

-- ── what is in the hands ────────────────────────────────────────────────────

local function isFighting(): boolean
	local round = Registry.find("RoundService")
	return round ~= nil and round:getState() == Enums.RoundState.InProgress
end

-- Whether they stand at the bench of this round, and it is open. There may be none.
local function isAtBench(player: Player): boolean
	local bench = Registry.find("GunBench")
	if not bench or typeof(bench.isAt) ~= "function" then
		return false
	end
	local ok, at = pcall(bench.isAt, bench, player)
	return ok and at == true
end

--[[ What is on this player's gun and what it is called: the one question InventoryService asks here, for every
     new body. Plain and nameless for a gun nobody has touched, and while the profile is on its way. ]]
function GunsmithService:getBuild(player: Player, weaponId: string): (string, string)
	local profiles = Registry.find("ProfileService")
	if not profiles or not GunsmithConfig.takes(weaponId) then
		return "", ""
	end
	local text, tag = profiles:getGun(player, weaponId)
	return GunBuild.line(weaponId, text), tag
end

--[[ Puts what is in the profile onto the guns they carry: `guns` are those that have changed. See the
     header for where and when. ]]
local function refit(player: Player, guns: { [string]: boolean })
	local inventory = Registry.find("InventoryService")
	if not inventory then
		return
	end
	if isAtBench(player) then
		-- In prep as well: the kit handed out anew would take the gun away they have just found.
		for _, slot in GUN_SLOTS do
			local weaponId = inventory:getItem(player, slot)
			if weaponId and guns[weaponId] then
				local text, tag = GunsmithService:getBuild(player, weaponId)
				inventory:setBuild(player, slot, text, tag)
			end
		end
		return
	end
	if isFighting() then
		return
	end
	local profiles = Registry.find("ProfileService")
	local loadouts = Registry.find("LoadoutService")
	if not profiles or not loadouts or typeof(loadouts.rearm) ~= "function" then
		return
	end
	local kit = profiles:activeLoadout(player)
	for _, slot in GUN_SLOTS do
		if guns[kit[slot]] then
			loadouts:rearm(player)
			return
		end
	end
end

--[[ A name alone, onto the gun they hold: nothing about how it shoots, so it needs no kit handed out anew.
     Only onto their own, as far as that can be told: the one their kit has in that slot, with on it what
     they have put on it. ]]
local function retag(player: Player, weaponId: string)
	local inventory = Registry.find("InventoryService")
	local profiles = Registry.find("ProfileService")
	if not inventory or not profiles then
		return
	end
	local kit = profiles:activeLoadout(player)
	local slots = inventory:getLoadout(player)
	local text, tag = GunsmithService:getBuild(player, weaponId)
	for _, slot in GUN_SLOTS do
		local entry = slots[slot]
		if entry and entry.itemId == weaponId and kit[slot] == weaponId and entry.build == text then
			inventory:setBuild(player, slot, text, tag)
		end
	end
end

-- ── buying ──────────────────────────────────────────────────────────────────

local function saveSoon(player: Player, desk: Desk)
	desk.unsaved += 1
	local mine = desk.unsaved
	task.delay(SAVE_AFTER, function()
		if desk.unsaved == mine then
			desk.unsaved = 0
			local profiles = Registry.find("ProfileService")
			if profiles then
				profiles:flush(player)
			end
		end
	end)
end

--[[ Whether any gun they hold takes it, and whether one of those has come far enough. All the ways a gun
     can be held count (ProfileService.holds): a gun out of a pass is worked on like any other. ]]
local function gunFor(profiles: any, player: Player, id: string, level: number): (boolean, boolean)
	local takes = false
	for weaponId in GunsmithConfig.Guns do
		if GunsmithConfig.fits(weaponId, id) and profiles:holds(player, weaponId) then
			takes = true
			if profiles:getGunLevel(player, weaponId) >= level then
				return true, true
			end
		end
	end
	return takes, false
end

-- What is still missing, as the button at the bench says it.
local function short(currency: string, missing: number): string
	if currency == "Dollars" then
		return EconomyConfig.format(missing) .. " MORE"
	end
	return string.format("%d MORE %s", missing, ProgressionConfig.CurrencySymbol)
end

--[[ The purchase, from the first check to the thing being theirs, with nothing in between that yields: two
     presses that land together are two whole purchases, and the second finds it owned. Returns the
     reason it was refused for, or nil. ]]
local function buy(player: Player, id: string): string?
	local profiles = Registry.find("ProfileService")
	if not profiles or not profiles:isReady(player) then
		return REASON.Loading
	end
	-- Somebody trying the bench out in Studio, where there is often no store at all.
	if profiles:isDegraded(player) and not profiles:isLent(player) then
		return REASON.Degraded
	end
	local definition = GunsmithConfig.item(id)
	if not definition then
		return REASON.Unknown
	end
	--[[ What has no price is not to be had for it. It would be a thing bought for nothing, and the gold
	     says that somebody did something. ]]
	if definition.price <= 0 then
		return string.format("EVERY GUN HAS THIS FROM LEVEL %d", definition.level)
	end
	if profiles:hasOnBench(player, id) then
		return REASON.Owned
	end
	local takes, ready = gunFor(profiles, player, id, definition.level)
	if not takes then
		return REASON.NoGun
	elseif not ready then
		return string.format("PLAY WITH A GUN TO REACH LEVEL %d", definition.level)
	end

	local currency = GunsmithConfig.currencyOf(id) :: string
	local paid, has
	if currency == "Dollars" then
		has = profiles:getDollars(player)
		paid = profiles:trySpend(player, definition.price)
	else
		has = profiles:getScrip(player)
		paid = profiles:spendScrip(player, definition.price)
	end
	if not paid then
		return short(currency, math.max(definition.price - has, 1))
	end
	if not profiles:grantOnBench(player, id) then
		-- Nothing between the check and here yields, so this is for whoever changes that one day.
		if currency == "Dollars" then
			profiles:addDollars(player, definition.price)
		else
			profiles:addScrip(player, definition.price)
		end
		return REASON.Failed
	end
	return nil
end

local function onBuy(player: Player, id: any)
	if typeof(id) ~= "string" or #id > LONGEST_ID then
		return
	end
	local desk = deskOf(player)
	local now = os.clock()
	if now - desk.boughtAt < BUY_EVERY then
		--[[ Told all the same: their button waits for an answer. Not every time, though, or somebody who
		     sends a thousand of these is sent a thousand back. ]]
		if now - desk.toldAt >= BUY_EVERY * 0.5 then
			desk.toldAt = now
			answer(player, { id = id, ok = false, reason = REASON.Fast })
		end
		return
	end
	desk.boughtAt = now
	local refused = buy(player, id)
	if refused then
		answer(player, { id = id, ok = false, reason = refused })
		return
	end
	local definition = GunsmithConfig.item(id) :: any
	answer(player, { id = id, ok = true, price = definition.price })
	saveSoon(player, desk)
end

-- ── putting it on ───────────────────────────────────────────────────────────

local function settle(player: Player, desk: Desk)
	desk.settling = false
	desk.settledAt = os.clock()
	local changed = desk.changed
	desk.changed = {}
	local profiles = Registry.find("ProfileService")
	if not profiles or not player.Parent then
		return
	end
	profiles:sync(player)
	refit(player, changed)
end

--[[ Into the profile the moment it is here, however fast they come, so that the last one always counts. Told
     to their screens and put on their guns so often and no more, everything that has changed at once. ]]
local function onFit(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.build) ~= "table" then
		return
	end
	local weaponId = payload.weaponId
	if typeof(weaponId) ~= "string" or #weaponId > LONGEST_ID or not GunsmithConfig.takes(weaponId) then
		return
	end
	local profiles = Registry.find("ProfileService")
	if not profiles or not profiles:isReady(player) or not profiles:holds(player, weaponId) then
		return
	end
	if not profiles:setBuild(player, weaponId, payload.build) then
		return
	end
	local desk = deskOf(player)
	desk.changed[weaponId] = true
	if desk.settling then
		return
	end
	local wait = desk.settledAt + FIT_EVERY - os.clock()
	if wait <= 0 then
		settle(player, desk)
		return
	end
	desk.settling = true
	task.delay(wait, settle, player, desk)
end

-- ── what it is called ───────────────────────────────────────────────────────

--[[
	What Roblox lets other people read of `text`, by the account of whoever wrote it. Nil when it could not
	be asked, when Roblox wants to be asked later (CLOCK), or when they have left while it was, which makes
	the call throw.

	Yields. For a name other players see over a gun and not for a chat, so it is the strictest reading, the
	one anybody at all may see.
]]
local function filtered(player: Player, text: string): string?
	for try = 1, #FILTER_WAITS + 1 do
		if not player.Parent then
			return nil
		end
		local ok, shown = pcall(function()
			return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
		end)
		if ok and typeof(shown) == "string" then
			return if string.find(shown, CLOCK, 1, true) then nil else shown
		end
		if FILTER_WAITS[try] then
			task.wait(FILTER_WAITS[try])
		end
	end
	return nil
end

local function nameGun(player: Player, weaponId: string, raw: string)
	local function say(ok: boolean, reason: string?, text: string?)
		answer(player, { id = "Name", weaponId = weaponId, ok = ok, reason = reason, text = text })
	end
	local profiles = Registry.find("ProfileService")
	local profile = profiles and profiles:get(player)
	if not profile then
		return say(false, REASON.Loading)
	end
	if not profiles:holds(player, weaponId) then
		return say(false, REASON.NotYours)
	end
	if profiles:getGunLevel(player, weaponId) < GunsmithConfig.NameLevel then
		return say(false, string.format("PLAY WITH THIS GUN TO REACH LEVEL %d", GunsmithConfig.NameLevel))
	end

	local text = GunName.clean(raw)
	local shown = ""
	if text == "" then
		-- An empty box takes the name off. One full of signs there are no letters for does not.
		if string.find(raw, "%S") then
			return say(false, REASON.Letters)
		end
	else
		local before = namedAt[player.UserId]
		local left = (before or -math.huge) + NAME_EVERY - os.clock()
		if left > 0 then
			return say(false, string.format(REASON.Named, math.ceil(left)))
		end
		namedAt[player.UserId] = os.clock()
		local passed = filtered(player, text)
		if not passed then
			-- Nobody has read it, and it was not their fault: that was no name.
			namedAt[player.UserId] = before
		end
		-- They have left, or have come back as somebody else's Player, while Roblox was asked.
		if not player.Parent or profiles:get(player) ~= profile then
			return
		end
		if not passed then
			return say(false, REASON.Later)
		elseif passed ~= text then
			return say(false, REASON.BadName)
		end
		shown = passed
	end
	profiles:setGunName(player, weaponId, text, shown)
	if not isFighting() or isAtBench(player) then
		retag(player, weaponId)
	end
	say(true, nil, shown)
end

--[[ One name at a time, and an answer at once, also to whoever has to wait for the next one: their button is
     waiting. What is asked meanwhile waits, and of several only the last. ]]
local function onName(player: Player, payload: any)
	if typeof(payload) ~= "table" or typeof(payload.text) ~= "string" then
		return
	end
	local weaponId = payload.weaponId
	if typeof(weaponId) ~= "string" or #weaponId > LONGEST_ID or not GunsmithConfig.takes(weaponId) then
		return
	end
	local desk = deskOf(player)
	desk.name = { weaponId = weaponId, text = string.sub(payload.text, 1, 200) }
	if desk.naming then
		return
	end
	desk.naming = true
	task.spawn(function()
		while desk.name do
			local wait = desk.answeredAt + ANSWER_EVERY - os.clock()
			if wait > 0 then
				task.wait(wait)
			end
			local asked = desk.name
			desk.name = nil
			desk.answeredAt = os.clock()
			local ok, err = pcall(nameGun, player, asked.weaponId, asked.text)
			if not ok then
				warn("[GunsmithService] a name was not given: " .. tostring(err))
				answer(player, { id = "Name", weaponId = asked.weaponId, ok = false, reason = REASON.Later })
			end
		end
		desk.naming = false
	end)
end

--[[ The names a profile was saved with, asked about anew: what Roblox let through last month it may not
     today. The guns of the kit they carry first, then the rest, one after the other, and one sync when all
     of them are here. Until then a gun has none.

     One that Roblox had no answer for is asked about again a minute later. Without that a filter that
     hiccups while somebody joins takes the names off their guns for the evening, and it looks as if they
     were deleted. ]]
local function nameAll(player: Player, profile: any)
	local profiles = Registry.find("ProfileService")
	local names = if profiles then profiles:getGunNames(player) else {}
	if not next(names) then
		return
	end
	local order = {}
	local kit = profiles:activeLoadout(player)
	for _, slot in GUN_SLOTS do
		if names[kit[slot]] then
			table.insert(order, kit[slot])
		end
	end
	for weaponId in names do
		if not table.find(order, weaponId) then
			table.insert(order, weaponId)
		end
	end
	for _ = 1, FILTER_ROUNDS do
		local again = {}
		local any = false
		for _, weaponId in order do
			-- Renamed meanwhile: that one has been asked about already.
			if profiles:getGunNames(player)[weaponId] ~= names[weaponId] then
				continue
			end
			local shown = filtered(player, names[weaponId])
			if not player.Parent or profiles:get(player) ~= profile then
				return
			end
			if shown == nil then
				table.insert(again, weaponId)
			elseif shown == names[weaponId] and profiles:getGunNames(player)[weaponId] == shown then
				profiles:setGunTag(player, weaponId, shown)
				retag(player, weaponId)
				any = true
			end
			task.wait(FILTER_APART)
		end
		if profiles:get(player) ~= profile then
			return
		end
		if any then
			profiles:sync(player)
		end
		if #again == 0 then
			return
		end
		order = again
		task.wait(FILTER_AGAIN)
		if not player.Parent or profiles:get(player) ~= profile then
			return
		end
	end
end

-- ── how far a gun has come ──────────────────────────────────────────────────

--[[ Adds to a gun, pays what it reached and tells its owner. One message for however many levels it was: a
     boss killed with a gun out of its box is two of them at once. ]]
local function add(player: Player, weaponId: any, amount: number)
	if amount <= 0 or not GunsmithConfig.takes(weaponId) then
		return
	end
	local profiles = Registry.find("ProfileService")
	if not profiles or profiles:isDegraded(player) then
		return
	end
	local xp, before, after = profiles:addGunXp(player, weaponId, amount)
	deskOf(player).moved = true
	if after <= before then
		return
	end
	local scrip = 0
	local opened = {}
	for level = before + 1, after do
		scrip += GunsmithConfig.scripFor(level)
		for _, id in GunsmithConfig.openedAt(weaponId, level) do
			table.insert(opened, id)
		end
	end
	profiles:addScrip(player, scrip)
	if player.Parent then
		Remotes.Event.SmithLevel:FireClient(player, {
			weaponId = weaponId,
			level = after,
			xp = xp,
			opened = opened,
			scrip = scrip,
		})
	end
end

local function isPlayer(who: any): boolean
	return typeof(who) == "Instance" and who:IsA("Player") and who.Parent ~= nil
end

local function onKill(ctx: any, worth: number)
	local killer = ctx.attacker
	-- The gun, or the one whose fire did it: by the server's own word for it, off what was fired.
	local weaponId = ctx.weaponId or ctx.burnWeapon
	if not isPlayer(killer) or not GunsmithConfig.takes(weaponId) then
		return
	end
	local tally = deskOf(killer).tally
	tally[weaponId] = (tally[weaponId] or 0) + 1
	add(killer, weaponId, worth + (if ctx.region == Enums.HitRegion.Head then XP.Head else 0))
end

local function onInfectedDied(_model: Model, kind: string, ctx: any)
	if typeof(ctx) ~= "table" then
		return
	end
	local definition = InfectedConfig.get(kind)
	onKill(
		ctx,
		if definition and definition.isBoss
			then XP.Boss
			elseif definition and definition.isSpecial then XP.Special
			else XP.Common
	)
end

-- In EVERY MAN FOR THEMSELVES somebody beaten dies as a survivor does, and by the hand of one.
local function onSurvivorDied(player: Player, ctx: any)
	if typeof(ctx) == "table" and Rivals.isOn() and ctx.attacker ~= player then
		onKill(ctx, XP.Rival)
	end
end

local function onSaved(rescuer: Player, rescued: Player)
	if not isPlayer(rescuer) or not isPlayer(rescued) or rescuer == rescued then
		return
	end
	local got = deskOf(rescuer).got
	local now = os.clock()
	if now - (got[rescued] or -math.huge) < SAVE_APART then
		return
	end
	got[rescued] = now
	local inventory = Registry.find("InventoryService")
	add(rescuer, if inventory then inventory:getItem(rescuer, Enums.Slot.Primary) else nil, XP.Saved)
end

--[[ A wave is over: for whoever lived through it, to the gun they killed most with since the last one. With
     none there is nothing to give it to. `may` can say no to somebody. ]]
local function payWave(may: ((Player) -> boolean)?)
	local survivors = Registry.find("SurvivorService")
	for _, player in Players:GetPlayers() do
		local desk = deskOf(player)
		local best, most = nil, 0
		for weaponId, kills in desk.tally do
			if kills > most or (kills == most and best and weaponId < best) then
				best, most = weaponId, kills
			end
		end
		table.clear(desk.tally)
		if best and survivors and survivors:isAlive(player) and (not may or may(player)) then
			add(player, best, XP.Wave)
		end
	end
end

local function forgetTallies()
	for _, desk in desks do
		table.clear(desk.tally)
	end
end

local function onRoundEnded(outcome: string)
	if outcome == Enums.RoundState.Victory then
		payWave(function(player)
			-- Everybody but one has lost that one, standing or not.
			local rivals = if Rivals.isOn() then Registry.find("EveryManService") else nil
			return not Rivals.isOn() or (rivals ~= nil and rivals:wonLastRound(player) == true)
		end)
	end
	forgetTallies()
	--[[ A kill sends no profile: the bench would be a level behind after a round, and the menu's mark beside
	     it. Once now, for whoever a gun of has moved. ]]
	local profiles = Registry.find("ProfileService")
	for player, desk in desks do
		if desk.moved and profiles and player.Parent then
			desk.moved = false
			profiles:sync(player)
		end
	end
end

-- ── the bench inside a round ────────────────────────────────────────────────

--[[ Somebody sits down at it: what they have, as it is now, and then the word to open it. For Round/GunBench,
     which decides who may and when.

     Their screen draws the gun as their profile has it. The one in their hands can be another: a plain one
     off the floor, or a last choice that came after a hit had got them up. So it becomes what lies on the
     mat, or they would see a sight that is not there and could not even choose it, for it is on already. ]]
function GunsmithService:sitDown(player: Player)
	local profiles = Registry.find("ProfileService")
	if profiles then
		profiles:sync(player)
		deskOf(player).moved = false
		if isAtBench(player) then
			local theirs: { [string]: boolean } = {}
			for weaponId in GunsmithConfig.Guns do
				theirs[weaponId] = profiles:holds(player, weaponId)
			end
			refit(player, theirs)
		end
	end
	if player.Parent then
		Remotes.Event.SmithBench:FireClient(player, { open = true })
	end
end

function GunsmithService:standUp(player: Player, reason: string?)
	if player.Parent then
		Remotes.Event.SmithBench:FireClient(player, { open = false, reason = reason })
	end
	local desk = desks[player]
	if desk and desk.unsaved > 0 then
		desk.unsaved = 0
		local profiles = Registry.find("ProfileService")
		if profiles then
			task.spawn(function()
				profiles:flush(player)
			end)
		end
	end
end

-- ── trying it out ───────────────────────────────────────────────────────────

--[[ Every gun of everybody here at its last level, and money to buy the bench empty, until it is switched off
     or the server ends. In Studio only, and nothing of it is saved (ProfileService.lendBench). Says for
     how many players something has changed. ]]
function GunsmithService:setTest(on: boolean): number
	testing = on
	local profiles = Registry.find("ProfileService")
	local count = 0
	for _, player in Players:GetPlayers() do
		if profiles and profiles:lendBench(player, on, TEST_DOLLARS, TEST_SCRIP) then
			count += 1
			refit(player, GunsmithConfig.Guns :: any)
		end
	end
	return count
end

function GunsmithService:isTest(): boolean
	return testing
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function GunsmithService:init() end

function GunsmithService:start()
	serviceTrove:connect(Remotes.Event.SmithBuy.OnServerEvent, onBuy)
	serviceTrove:connect(Remotes.Event.SmithFit.OnServerEvent, onFit)
	serviceTrove:connect(Remotes.Event.SmithName.OnServerEvent, onName)

	local profiles = Registry.find("ProfileService")
	if profiles and profiles.loaded then
		serviceTrove:add(profiles.loaded:connect(function(player: Player, profile: any)
			if testing then
				profiles:lendBench(player, true, TEST_DOLLARS, TEST_SCRIP)
			end
			nameAll(player, profile)
		end))
	end

	local infected = Registry.find("InfectedService")
	if infected and infected.died then
		serviceTrove:add(infected.died:connect(onInfectedDied))
	end
	local survivors = Registry.find("SurvivorService")
	if survivors then
		serviceTrove:add(survivors.died:connect(onSurvivorDied))
		if survivors.saved then
			serviceTrove:add(survivors.saved:connect(onSaved))
		end
	end
	local round = Registry.find("RoundService")
	if round then
		-- The start of a breather is the end of a wave. The last one has none, and ends the round instead.
		serviceTrove:add(round.phaseChanged:connect(function(breather: boolean)
			if breather then
				payWave()
			end
		end))
		serviceTrove:add(round.roundEnded:connect(onRoundEnded))
	end
	-- What was killed before the round is no wave of it.
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		if Workspace:GetAttribute(Attributes.Game.RoundState) == Enums.RoundState.Starting then
			forgetTallies()
		end
	end)

	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		desks[player] = nil
	end)
end

function GunsmithService:destroy()
	serviceTrove:destroy()
end

Registry.register("GunsmithService", GunsmithService)

return GunsmithService
