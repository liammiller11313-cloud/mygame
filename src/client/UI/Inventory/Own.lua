--!nonstrict
--[[
	Own — what somebody has, for INVENTORY, and what of it is new.

	The one file here that asks. The mirrors know (ProfileController, SmithStore, ProgressionController,
	PassController), and the attributes on the player say what is worn; the pages get plain lists out of here and
	draw them. A part that is not there, or is switched off, counts as "none of those".

	── WHAT A THING IS CALLED IN HERE ──────────────────────────────────────────
	By a key, which is its id: but for COSMETICS, where five kinds of things with ids of their own share a page
	("Paint:Rust", "Accent:rust"). `arrived`, the pages and the NEW marks all speak of keys.

	── NEW ─────────────────────────────────────────────────────────────────────
	What is there at the first word from the server was there before, and is not news. Whatever comes after that is,
	until its page has been looked at. Kept for the evening and nowhere else: whoever comes back tomorrow has not
	forgotten what they bought.

	The guns of a game pass go by the pass and never by the list of guns. Roblox answers late whether somebody has
	one, and a pack bought last year is not new because the answer took a minute: only a pass that was known not to
	be theirs, and then is, has been bought (UI/ShopController has the same rule).

	── DRAWN BEFORE THE SERVER HAS SAID SO ─────────────────────────────────────
	What is put on and what goes into a kit: that is a wish and not a purchase, and a button that waits for a round
	trip feels broken. It stands for a moment, and then what the server says is drawn again whatever it is. The
	server drops what comes too quickly, so these go out one after the other. A purchase is never drawn early.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BadgeConfig = require(Shared.Config.BadgeConfig)
local BetaConfig = require(Shared.Config.BetaConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local GunBuild = require(Shared.Util.GunBuild)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local InventoryConfig = require(Shared.Config.InventoryConfig)
local LoadoutConfig = require(Shared.Config.LoadoutConfig)
local LookConfig = require(Shared.Config.LookConfig)
local PassConfig = require(Shared.Config.PassConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local RecordConfig = require(Shared.Config.RecordConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local SeasonWord = require(script.Parent.Parent.SeasonWord)
local SmithStore = require(script.Parent.Parent.SmithStore)

local PA = Attributes.Player
local player = Players.LocalPlayer

-- How long a purchase may stay unanswered.
local ANSWER_WITHIN = 6
-- How long something that was put on stands without the server saying the same.
local STANDS = 2
-- Between two of those: a little over what the server lets through (LoadoutService, LookService).
local APART = 0.4

local Own = {}

-- () after anything of this has changed.
Own.changed = Signal.new()
-- (page, keys, pack?) something is theirs that was not. `pack` is the game pass it all came with.
Own.arrived = Signal.new()
-- (id, reason) a purchase that came to nothing.
Own.refused = Signal.new()

local trove = Trove.new()

local state = {
	-- What was there at the last look, by where it comes from. Nil until that has said anything.
	had = {} :: { [string]: { [string]: boolean }? },
	-- Each pass as it was at the last look: { owns, known }.
	passes = {} :: { [string]: { owns: boolean, known: boolean } },
	-- What the lists were made from the last time, to see at a glance that nothing has changed.
	from = {} :: { [string]: any },
	-- What is new, by page and key.
	news = {} :: { [string]: { [string]: boolean } },
	-- What was put on here and is not on the player yet, by kind.
	put = {} :: { [string]: { id: string, at: number } },
	-- And what was put into a kit.
	kits = {} :: { [number]: { slots: any, at: number } },
	-- The purchase that is under way.
	pending = "",
	asked = 0,
	-- What waits to be sent, by what it is about, in this order.
	queue = {} :: { { about: string, send: () -> () } },
	sending = false,
	sentAt = -math.huge,
}

-- ── asking ──────────────────────────────────────────────────────────────────

-- Another controller's answer, or nothing where it is missing or fails.
function Own.ask(name: string, method: string, ...: any): (any, any, any)
	local controller = Registry.find(name)
	if not controller or typeof(controller[method]) ~= "function" then
		return nil, nil, nil
	end
	local ok, first, second, third = pcall(controller[method], controller, ...)
	if not ok then
		return nil, nil, nil
	end
	return first, second, third
end
local ask = Own.ask

local function tableOf(value: any): any
	return if typeof(value) == "table" then value else {}
end

-- ── which parts are on ──────────────────────────────────────────────────────

function Own.badgeConfig(): any
	return if BadgeConfig.Enabled then BadgeConfig else nil
end

function Own.lookConfig(): any
	return if LookConfig.Enabled then LookConfig else nil
end

-- The pages there are: one whose part is switched off is not among them.
function Own.pages(): { InventoryConfig.Page }
	local out = {}
	for _, page in InventoryConfig.Pages do
		local off = (page.id == "Cards" and not LookConfig.Enabled)
			or (page.id == "Badges" and not BadgeConfig.Enabled)
		if not off then
			table.insert(out, page)
		end
	end
	return out
end

-- ── weapons ─────────────────────────────────────────────────────────────────

function Own.nameOf(id: string): string
	local definition = WeaponConfig.get(id)
	return if definition then string.upper(definition.displayName) else string.upper(id)
end

local function hasPass(pass: PassConfig.Pass): boolean
	return ask("PassController", "owns", pass.id) == true
end

-- Every gun that is theirs. A pass's are in it as soon as the pass is known, whichever of the two comes first.
local function ownedWeapons(): { [string]: boolean }
	local owned = table.clone(tableOf(ask("ProfileController", "getOwned")))
	for _, pass in PassConfig.all() do
		if hasPass(pass) then
			for _, id in pass.grantsWeapons do
				owned[id] = true
			end
		end
	end
	return owned
end

function Own.kit(index: number): any
	local put = state.kits[index]
	if put and os.clock() - put.at < STANDS then
		return put.slots
	end
	return ask("ProfileController", "getLoadout", index) or LoadoutConfig.sanitise(nil, nil)
end

local function kitsWith(slot: string, id: string): { number }
	local out = {}
	for index = 1, LoadoutConfig.MaxLoadouts do
		if Own.kit(index)[slot] == id then
			table.insert(out, index)
		end
	end
	return out
end

local SLOTS = table.freeze({
	table.freeze({ slot = Enums.Slot.Primary, title = "PRIMARY" }),
	table.freeze({ slot = Enums.Slot.Secondary, title = "SIDEARM" }),
	table.freeze({ slot = Enums.Slot.Melee, title = "MELEE" }),
})

--[[ What hangs on the page, how many of them are theirs, and how many there are to be had. What came with a pass
     is a group of its own at the top: it was paid for, and must be found at once. ]]
function Own.weapons(): ({ any }, number, number)
	local owned = ownedWeapons()
	local groups, have, total = {}, 0, 0
	local packs: { [string]: any } = {}
	local passStore = Registry.find("PassController")
	-- (A pass for one weapon has that weapon's name, which stands on it: all of those are one group.)
	local alone = { id = "Passes", title = "GAME PASSES", pack = true, turning = true, things = {} }
	for _, pass in PassConfig.all() do
		if pass.weapon then
			packs[pass.id] = alone
			continue
		end
		local group = { id = pass.id, title = pass.displayName, pack = true, things = {} }
		packs[pass.id] = group
		table.insert(groups, group)
	end
	table.insert(groups, 1, alone)
	for _, each in SLOTS do
		local group = { id = each.slot, title = each.title, things = {} }
		table.insert(groups, group)
		for _, id in LoadoutConfig.candidates(each.slot, owned) do
			local pass = PassConfig.forWeapon(id)
			if not owned[id] then
				-- The rest is in the SHOP, and what came with a pass that is off sale is not.
				if not (pass and passStore) or passStore:isOffered(pass.id) then
					total += 1
				end
				continue
			end
			total += 1
			have += 1
			local definition: any = WeaponConfig.get(id)
			local gun = SmithStore:gun(id)
			table.insert(if pass then packs[pass.id].things else group.things, {
				key = id,
				id = id,
				slot = each.slot,
				name = Own.nameOf(id),
				class = if definition then string.upper(definition.class) else "",
				-- The workbench's: none of it for what does not lie on it.
				level = if GunsmithConfig.takes(id) then gun.level else nil,
				tag = gun.tag,
				text = gun.text,
				paint = GunsmithConfig.Paints[(gun.build :: any).paint or ""],
				kits = kitsWith(each.slot, id),
				pack = pass ~= nil,
				-- What it does, where no numbers say it: a gun out of a pass of its own.
				does = if pass and pass.weapon then pass.grants else nil,
				have = true,
			})
		end
	end
	for index = #groups, 1, -1 do
		if #groups[index].things == 0 then
			table.remove(groups, index)
		end
	end
	return groups, have, total
end

-- Whether all somebody has is what everybody starts with.
function Own.isStarter(): boolean
	local free = EconomyConfig.defaultOwned()
	for id in ownedWeapons() do
		if not free[id] and WeaponConfig.get(id) then
			return false
		end
	end
	return true
end

-- ── what one looks like ─────────────────────────────────────────────────────

function Own.level(): number
	return ask("ProgressionController", "getLevel") or 1
end

function Own.scrip(): number
	return ask("ProgressionController", "getScrip") or 0
end

function Own.lifetime(): { [string]: number }
	return tableOf(ask("ProgressionController", "getLifetime"))
end

local function looksOwned(): { [string]: boolean }
	return tableOf(tableOf(ask("ProfileController", "getLooks")).owned)
end

-- What is worn, by kind: "Card", "Color", "Light", "Callsign", "Accent" or "Badges". "" is nothing.
local WORN_AT = table.freeze({
	Card = PA.WornCard,
	Color = PA.WornColor,
	Light = PA.WornLight,
	Badges = PA.WornBadges,
	Callsign = PA.Callsign,
	Accent = PA.Accent,
})

function Own.worn(kind: string): string
	local put = state.put[kind]
	if put and os.clock() - put.at < STANDS then
		return put.id
	end
	local at = WORN_AT[kind]
	local value = if at then player:GetAttribute(at) else nil
	return if typeof(value) == "string" then value else ""
end

function Own.wornBadges(): { string }
	return if BadgeConfig.Enabled then BadgeConfig.split(Own.worn("Badges")) else {}
end

function Own.badges(): { [string]: boolean }
	return tableOf(ask("ProfileController", "getBadges"))
end

--[[ The badges there are, in their order. Once Beta is out nobody can get ALPHA SURVIVOR any more (BetaConfig.Out):
     for whoever has not got it there is none, rather than one that is STILL TO GET for ever. ]]
function Own.badgeList(): { BadgeConfig.Badge }
	local has, out = Own.badges(), {}
	for _, badge in BadgeConfig.List do
		if has[badge.id] == true or not BetaConfig.Out or badge.id ~= "AlphaSurvivor" then
			table.insert(out, badge)
		end
	end
	return out
end

-- The last rounds, newest first.
function Own.history(): { any }
	return tableOf(ask("ProfileController", "getHistory"))
end

local function look(entry: LookConfig.Look, owned: { [string]: boolean }, lifetime: any): any
	local earn = entry.earn
	return {
		key = if entry.kind == "Card" then entry.id else entry.kind .. ":" .. entry.id,
		id = entry.id,
		kind = entry.kind,
		name = entry.name,
		have = owned[entry.id] == true,
		level = entry.level,
		price = entry.price,
		color = entry.color,
		how = entry.how,
		-- How far one has come with one that is earned and not sold.
		done = if earn then math.min(tonumber(lifetime[earn.stat]) or 0, earn.count) else nil,
		of = if earn then earn.count else nil,
		-- Where it lies on the street, for one that comes from THE LONG NIGHT.
		place = if entry.season then SeasonWord.placeOf("Look", entry.id) else nil,
		season = entry.season,
	}
end

-- Every name card, the plain one first. That has no id, and everybody has it.
function Own.cards(): { any }
	local out: { any } =
		{ { key = "", id = "", kind = "Card", name = "PLAIN", have = true, level = 0, price = 0 } }
	local owned, lifetime = looksOwned(), Own.lifetime()
	for _, entry in LookConfig.byKind("Card") do
		-- And ALPHA goes with its badge: see badgeList.
		local over = BetaConfig.Out
			and entry.earn ~= nil
			and entry.earn.stat == "Alpha"
			and owned[entry.id] ~= true
		if SeasonWord.shown(entry, owned[entry.id] == true) and not over then
			table.insert(out, look(entry, owned, lifetime))
		end
	end
	return out
end

-- ── cosmetics ───────────────────────────────────────────────────────────────

local function shelfOf(kind: string, title: string, things: { any }): any
	return { id = kind, title = title, things = things }
end

local function benchThings(kind: string, order: { string }, all: any): { any }
	local out = {}
	for _, id in order do
		local entry = all[id]
		local have = SmithStore:owns(id)
		if not SeasonWord.shown(entry, have) then
			continue
		end
		table.insert(out, {
			key = kind .. ":" .. id,
			id = id,
			kind = kind,
			name = entry.name,
			have = have,
			place = if entry.season then SeasonWord.placeOf(kind, id) else nil,
			season = entry.season,
			level = entry.level,
			price = entry.price,
			entry = entry,
		})
	end
	return out
end

--[[ The shelves of COSMETICS, each with everything there is of its kind: what is theirs has `have`. ]]
function Own.shelves(): { any }
	local shelves = {
		shelfOf("Paint", "PAINT", benchThings("Paint", GunsmithConfig.PaintOrder, GunsmithConfig.Paints)),
		shelfOf("Charm", "CHARMS", benchThings("Charm", GunsmithConfig.CharmOrder, GunsmithConfig.Charms)),
	}
	local lifetime = Own.lifetime()
	local names: { any } = {}
	if LookConfig.Enabled then
		local owned = looksOwned()
		local function looks(kind: string): { any }
			local out = {}
			for _, entry in LookConfig.byKind(kind) do
				if SeasonWord.shown(entry, owned[entry.id] == true) then
					table.insert(out, look(entry, owned, lifetime))
				end
			end
			return out
		end
		table.insert(shelves, shelfOf("Color", "NAME COLORS", looks("Color")))
		-- Every color of a flashlight is THE LONG NIGHT's: without one, only who has some has this shelf.
		local lights = looks("Light")
		if #lights > 0 and GameConfig.Flashlight.Enabled then
			table.insert(shelves, shelfOf("Light", "FLASHLIGHT", lights))
		end
		names = looks("Callsign")
	end
	local tier = ask("ProgressionController", "getPassTier") or 0
	-- (Whose game it is has all of these without earning them, as the server has it.)
	local all = GameConfig.isOwner(player)
	local callsigns, accents = {}, {}
	for index, reward in ProgressionConfig.PassTrack do
		table.insert(if reward.kind == "Accent" then accents else callsigns, {
			key = reward.kind .. ":" .. reward.id,
			id = reward.id,
			kind = reward.kind,
			name = reward.label,
			color = reward.color,
			have = all or index <= tier,
			tier = index,
		})
	end
	for _, title in RecordConfig.Titles do
		table.insert(callsigns, {
			key = "Callsign:" .. title.id,
			id = title.id,
			kind = "Callsign",
			name = RecordConfig.EarnedMark .. title.label,
			have = all or RecordConfig.titleEarned(title.id, lifetime),
			title = title,
			done = math.min(tonumber(lifetime[title.stat]) or 0, title.at),
			of = title.at,
		})
	end
	-- The street's names last: they are worn in the same place as the others.
	table.move(names, 1, #names, #callsigns + 1, callsigns)
	table.insert(shelves, shelfOf("Callsign", "CALLSIGNS", callsigns))
	table.insert(shelves, shelfOf("Accent", "ACCENTS", accents))
	return shelves
end

-- What a thing is called, by its page and key: for the line that says it has come.
function Own.called(page: string, key: string): string
	if page == "Weapons" then
		return Own.nameOf(key)
	elseif page == "Badges" then
		local badge = BadgeConfig.get(key)
		return if badge then badge.name else "A BADGE"
	end
	local kind, id = string.match(key, "^(%a+):(.+)$")
	local entry: any = LookConfig.get(id or key)
	if not entry and (kind == "Callsign" or kind == "Accent") then
		local reward = ProgressionConfig.getReward(kind, id)
		return if reward then reward.label else "SOMETHING NEW"
	end
	entry = entry or GunsmithConfig.item(id)
	return if entry then entry.name else "SOMETHING NEW"
end

-- ── sending ─────────────────────────────────────────────────────────────────

local function pump()
	if state.sending then
		return
	end
	state.sending = true
	task.spawn(function()
		while #state.queue > 0 do
			local wait = state.sentAt + APART - os.clock()
			if wait > 0 then
				task.wait(wait)
			end
			local first = table.remove(state.queue, 1)
			if first then
				state.sentAt = os.clock()
				pcall(first.send)
			end
		end
		state.sending = false
	end)
end

--[[ Sends it, after what was sent just before. A newer wish about the same thing takes the place of one that
     has not gone out yet, so whatever somebody pressed last is what the server hears last. ]]
local function send(about: string, what: () -> ())
	for _, each in state.queue do
		if each.about == about then
			each.send = what
			return
		end
	end
	table.insert(state.queue, { about = about, send = what })
	pump()
end

--[[ Puts one on, or takes it off with "". See the header for when that is drawn. ]]
function Own.wear(kind: string, id: string)
	if Own.worn(kind) == id then
		return
	end
	local put = { id = id, at = os.clock() }
	state.put[kind] = put
	send("Wear" .. kind, function()
		put.at = os.clock()
		if kind == "Callsign" or kind == "Accent" then
			ask("ProgressionController", "setWorn", kind, id)
		else
			Remotes.Event.WearLook:FireServer(kind, id)
		end
		task.delay(STANDS + 0.1, function()
			if state.put[kind] == put then
				state.put[kind] = nil
				Own.changed:fire()
			end
		end)
	end)
	Own.changed:fire()
end

--[[ This gun into kit `index`. Answers false when it is in it already. All of the kit is sent, as everywhere:
     its abilities are in the same table (LoadoutController.chooseWeapon). ]]
function Own.putInKit(index: number, slot: string, id: string): boolean
	if ask("ProfileController", "isReady") ~= true or Own.kit(index)[slot] == id then
		return false
	end
	local slots = table.clone(Own.kit(index))
	slots[slot] = id
	local put = { slots = slots, at = os.clock() }
	state.kits[index] = put
	send("Kit" .. index, function()
		put.at = os.clock()
		ask("ProfileController", "setLoadout", index, slots)
		task.delay(STANDS + 0.1, function()
			if state.kits[index] == put then
				state.kits[index] = nil
				Own.changed:fire()
			end
		end)
	end)
	Own.changed:fire()
	return true
end

function Own.isPending(id: string?): boolean
	return if id == nil then state.pending ~= "" else state.pending == id
end

-- Asks for a card or a color. The price and the level are the server's to look up.
function Own.buy(id: string): boolean
	if state.pending ~= "" or ask("ProfileController", "isReady") ~= true or not LookConfig.get(id) then
		return false
	end
	state.pending = id
	state.asked += 1
	local mine = state.asked
	Remotes.Event.BuyLook:FireServer(id)
	Own.changed:fire()
	task.delay(ANSWER_WITHIN, function()
		if state.pending == id and state.asked == mine then
			state.pending = ""
			Own.refused:fire(id, "THAT TAKES LONG. LOOK AGAIN IN A MOMENT.")
			Own.changed:fire()
		end
	end)
	return true
end

-- ── what is new ─────────────────────────────────────────────────────────────

function Own.isNew(page: string, key: string): boolean
	local news = state.news[page]
	return news ~= nil and news[key] == true
end

-- Whether something on that page, or on any, has not been looked at yet.
function Own.hasNews(page: string?): boolean
	for _, each in Own.pages() do
		if (page == nil or page == each.id) and next(state.news[each.id] or {}) ~= nil then
			return true
		end
	end
	return false
end

function Own.seen(page: string)
	if next(state.news[page] or {}) ~= nil then
		state.news[page] = nil
		Own.changed:fire()
	end
end

local function come(page: string, keys: { string }, pack: string?)
	if #keys == 0 then
		return
	end
	local news = state.news[page] or {}
	state.news[page] = news
	for _, key in keys do
		news[key] = true
	end
	Own.arrived:fire(page, keys, pack)
end

--[[ Compares what one source says is theirs with what it said last. `list` is in the order of the page, so that
     of several the first is named. ]]
local function compare(source: string, page: string, list: { string })
	local had = state.had[source]
	local now = {}
	for _, key in list do
		now[key] = true
	end
	state.had[source] = now
	if not had then
		return
	end
	local fresh = {}
	for _, key in list do
		if not had[key] then
			table.insert(fresh, key)
		end
	end
	come(page, fresh)
end

local function keysOf(things: { any }): { string }
	local out = {}
	for _, thing in things do
		if thing.have then
			table.insert(out, thing.key)
		end
	end
	return out
end

--[[ Whether one of these is another than at the last look. The mirrors replace what they hand out and never write
     into it, and say "changed" for every Dollar of every kill as well. ]]
local function moved(source: string, ...: any): boolean
	local key = false
	for index, value in { ... } do
		local name = source .. index
		if state.from[name] ~= value then
			state.from[name] = value
			key = true
		end
	end
	return key
end

local function onProfile()
	local get = "ProfileController"
	if
		ask(get, "isReady") == true
		and moved("Profile", ask(get, "getOwned") or 0, ask(get, "getLooks") or 0, ask(get, "getBadges") or 0)
	then
		local list = {}
		for _, group in (Own.weapons()) do
			for _, thing in group.things do
				-- (What comes with a pass is the pass's to announce.)
				if not thing.pack then
					table.insert(list, thing.key)
				end
			end
		end
		compare("Weapons", "Weapons", list)
		if LookConfig.Enabled then
			compare("Cards", "Cards", keysOf(Own.cards()))
			local owned, colors = looksOwned(), {}
			for _, kind in { "Color", "Light", "Callsign" } do
				for _, entry in LookConfig.byKind(kind) do
					if owned[entry.id] then
						table.insert(colors, kind .. ":" .. entry.id)
					end
				end
			end
			compare("Colors", "Cosmetics", colors)
		end
		if BadgeConfig.Enabled then
			local badges, list_ = Own.badges(), {}
			for _, id in BadgeConfig.Order do
				if badges[id] == true then
					table.insert(list_, id)
				end
			end
			compare("Badges", "Badges", list_)
		end
	end
	Own.changed:fire()
end

local function onBench()
	if SmithStore:isReady() then
		local list = {}
		for kind, order in { Paint = GunsmithConfig.PaintOrder, Charm = GunsmithConfig.CharmOrder } do
			for _, id in order do
				if SmithStore:owns(id) then
					table.insert(list, kind .. ":" .. id)
				end
			end
		end
		compare("Bench", "Cosmetics", list)
	end
	Own.changed:fire()
end

local function onProgress()
	if
		ask("ProgressionController", "isReady") == true
		and moved("Progress", Own.lifetime(), ask("ProgressionController", "getPassTier") or 0)
	then
		local list = {}
		for _, shelf in Own.shelves() do
			if shelf.id == "Callsign" or shelf.id == "Accent" then
				for _, thing in shelf.things do
					-- (A name from the street comes with the looks: told here as well, it would be news twice.)
					if thing.have and not thing.season then
						table.insert(list, thing.key)
					end
				end
			end
		end
		compare("Progress", "Cosmetics", list)
	end
	Own.changed:fire()
end

local function onPasses()
	for _, pass in PassConfig.all() do
		local was = state.passes[pass.id]
		local now = { owns = hasPass(pass), known = ask("PassController", "isKnown", pass.id) == true }
		state.passes[pass.id] = now
		if now.owns and was and was.known and not was.owns then
			come("Weapons", table.clone(pass.grantsWeapons), pass.displayName)
		end
	end
	Own.changed:fire()
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function Own.start()
	local function follow(name: string, hear: () -> ())
		local controller = Registry.find(name)
		if controller and controller.changed then
			trove:add(controller.changed:connect(hear))
		end
	end
	follow("ProfileController", onProfile)
	follow("ProgressionController", onProgress)
	follow("PassController", onPasses)
	trove:add(SmithStore.changed:connect(onBench))
	local store = Registry.find("ProfileController")
	if store and store.purchaseAnswered then
		trove:add(store.purchaseAnswered:connect(function(id: string, ok: boolean, reason: string?)
			if state.pending ~= id then
				return
			end
			state.pending = ""
			if not ok then
				Own.refused:fire(
					id,
					if reason and reason ~= "" then string.upper(reason) else "THAT DID NOT WORK. TRY AGAIN."
				)
			end
			Own.changed:fire()
		end))
	end
	for kind, attribute in WORN_AT do
		trove:connect(player:GetAttributeChangedSignal(attribute), function()
			local put = state.put[kind]
			if put and player:GetAttribute(attribute) == put.id then
				state.put[kind] = nil
			end
			Own.changed:fire()
		end)
	end
	-- Whatever has come before this was listening.
	onPasses()
	onProfile()
	onBench()
	onProgress()
end

function Own.destroy()
	trove:destroy()
end

-- What a gun has on it, in words: "RED DOT, SUPPRESSOR". Empty for one as it was made.
function Own.partsOf(id: string): string
	local gun = SmithStore:gun(id)
	local names = {}
	for _, slot in GunsmithConfig.Slots do
		local part = GunBuild.partAt(gun.build, slot)
		local definition = part and GunsmithConfig.Parts[part]
		if definition then
			table.insert(names, definition.name)
		end
	end
	return table.concat(names, ", ")
end

return Own
