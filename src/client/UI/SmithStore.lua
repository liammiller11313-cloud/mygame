--!nonstrict
--[[
	SmithStore — this client's copy of what the workbench knows: the parts, paints and charms somebody
	owns, how far each of their guns has come, and what is on it.

	A mirror, as ProfileController is, and it arrives with the same sync, under `smith`. Two things are
	drawn before the server has said so. What is on a gun: a part is put on at the bench with a click and
	a turn of the key, and a round trip in the middle of that is a hand that has let go of it. And it is
	sent a moment after the last change, all of it at once: the server listens four times a second, and a
	player with a drawer open is faster. A purchase is never drawn early, for the reason ProfileController
	gives.

	Everything it hands out is its own copy or is not to be written to. A build is changed with
	GunBuild.with, which makes a new one.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunBuild = require(Shared.Util.GunBuild)
local GunsmithConfig = require(Shared.Config.GunsmithConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)
local WeaponConfig = require(Shared.Config.WeaponConfig)

export type Gun = {
	xp: number,
	level: number,
	into: number, -- past that level
	need: number, -- from that level to the next one, 0 on the last
	build: GunBuild.Build,
	text: string, -- the same as one line
	tag: string, -- the name it was given, filtered, or ""
}

local SmithStore = {}

-- () after anything of it changed: owned, a level, a build, a name.
SmithStore.changed = Signal.new()
-- (answer: {id, ok, reason?, price?, weaponId?, text?}) what came of a purchase or of a name.
SmithStore.answered = Signal.new()
-- (weaponId, level, opened: {id}, scrip) a gun has reached a level, and what that opened and paid.
SmithStore.levelled = Signal.new()

-- How long a purchase may stay unanswered, and how long after the last change a build goes out.
local ANSWER_WITHIN = 6
local SEND_AFTER = 0.3
--[[ And how long what was sent stands against a sync that says something else. The profile is sent whole,
     so one that was packed a moment before the server heard of a part would take that part off again. ]]
local STANDS = 2

local trove = Trove.new()

local state = {
	ready = false,
	degraded = false,
	owned = {} :: { [string]: boolean },
	guns = {} :: { [string]: Gun },
	pending = "",
	asked = 0,
	-- What was put on here and is not sent yet, by gun; and what was sent and not heard of since.
	waiting = {} :: { [string]: GunBuild.Build },
	sent = {} :: { [string]: { build: GunBuild.Build, text: string, at: number } },
	turn = 0,
	-- The gun whose name is being asked for, and which asking that is.
	naming = "",
	named = 0,
	-- What has opened for a gun since somebody last looked at it on the bench, this evening.
	news = {} :: { [string]: { string } },
}

local PLAIN: Gun = table.freeze({
	xp = 0,
	level = 1,
	into = 0,
	need = GunsmithConfig.needFor(2),
	build = table.freeze({}),
	text = "",
	tag = "",
}) :: any

local function gunOf(weaponId: string, raw: any): Gun
	local xp = if typeof(raw.xp) == "number" then raw.xp else 0
	local level, into, need = GunsmithConfig.levelFor(xp)
	local build = GunBuild.sanitise(weaponId, raw)
	return {
		xp = xp,
		level = level,
		into = into,
		need = need,
		build = build,
		text = GunBuild.encode(weaponId, build),
		tag = if typeof(raw.name) == "string" then raw.name else "",
	}
end

-- ── reading ─────────────────────────────────────────────────────────────────

function SmithStore:isReady(): boolean
	return state.ready
end

function SmithStore:isDegraded(): boolean
	return state.degraded
end

-- Whether it is on this player's shelf. What costs nothing would be on everybody's.
function SmithStore:owns(id: string): boolean
	if state.owned[id] == true then
		return true
	end
	local definition = GunsmithConfig.item(id)
	return definition ~= nil and definition.price == 0
end

function SmithStore:gun(weaponId: string): Gun
	return state.guns[weaponId] or PLAIN
end

--[[ Whether this can go on that gun now, and if not, what is in the way: "fit" it does not go on this
     gun, "level" the gun has not come far enough, "buy" it is not owned. ]]
function SmithStore:may(weaponId: string, id: string): (boolean, string?)
	local definition = GunsmithConfig.item(id)
	if not definition or not GunsmithConfig.fits(weaponId, id) then
		return false, "fit"
	end
	if SmithStore:gun(weaponId).level < definition.level then
		return false, "level"
	end
	if not SmithStore:owns(id) then
		return false, "buy"
	end
	return true, nil
end

--[[ A gun's new level in words, for whoever announces it (`levelled`): which gun and which level, what that
     paid, and what can be bought for it from now on: what a gun is known by (GunsmithConfig.Marks) by
     itself and with its price, for a level alone gets nobody anything, and then the rest. One to three
     short lines, the best news first, because the place for them is as wide as a corner of a phone. ]]
function SmithStore:levelWords(weaponId: string, level: number, opened: { string }, scrip: number): { string }
	local gun = WeaponConfig.get(weaponId)
	local lines = {
		string.format(
			"%s · LEVEL %d · +%d %s",
			string.upper(if gun then gun.displayName else weaponId),
			level,
			scrip,
			ProgressionConfig.CurrencySymbol
		),
	}
	local open = {}
	for _, id in opened do
		local definition = GunsmithConfig.item(id)
		if not definition then
			continue
		elseif not table.find(GunsmithConfig.Marks, id) then
			table.insert(open, definition.name)
		elseif SmithStore:owns(id) then
			-- Bought once is bought for every gun.
			table.insert(lines, 2, definition.name .. " FITS IT NOW")
		else
			table.insert(
				lines,
				2,
				string.format(
					"%s OPENS · %s %d",
					definition.name,
					ProgressionConfig.CurrencySymbol,
					definition.price
				)
			)
		end
	end
	if #open == 1 then
		table.insert(lines, open[1] .. " OPENS")
	elseif #open > 1 then
		table.insert(lines, string.format("%s AND %d MORE OPEN", open[1], #open - 1))
	end
	return lines
end

--[[ What has opened for this gun since it last lay on the bench, in this sitting: the bench puts a
     paper flag on those. Without a gun: whether there is anything new on any of them. ]]
function SmithStore:news(weaponId: string): { string }
	return state.news[weaponId] or {}
end

function SmithStore:hasNews(): boolean
	for _, ids in state.news do
		if #ids > 0 then
			return true
		end
	end
	return false
end

function SmithStore:seen(weaponId: string)
	if state.news[weaponId] then
		state.news[weaponId] = nil
		SmithStore.changed:fire()
	end
end

function SmithStore:isPending(id: string?): boolean
	if id == nil then
		return state.pending ~= ""
	end
	return state.pending == id
end

-- ── asking ──────────────────────────────────────────────────────────────────

function SmithStore:buy(id: string): boolean
	if not state.ready or state.pending ~= "" or not GunsmithConfig.item(id) or SmithStore:owns(id) then
		return false
	end
	state.pending = id
	state.asked += 1
	local mine = state.asked
	Remotes.Event.SmithBuy:FireServer(id)
	SmithStore.changed:fire()
	-- An answer that never comes must not leave the button gray for the rest of the evening.
	task.delay(ANSWER_WITHIN, function()
		if state.pending == id and state.asked == mine then
			state.pending = ""
			SmithStore.answered:fire({
				id = id,
				ok = false,
				reason = "THAT TAKES LONG. LOOK AGAIN IN A MOMENT.",
			})
			SmithStore.changed:fire()
		end
	end)
	return true
end

-- Sends what is waiting now: on the way out of the bench, and when a round is about to begin.
function SmithStore:flush()
	state.turn += 1
	local waiting = state.waiting
	state.waiting = {}
	for weaponId, build in waiting do
		state.sent[weaponId] = { build = build, text = GunBuild.encode(weaponId, build), at = os.clock() }
		Remotes.Event.SmithFit:FireServer({ weaponId = weaponId, build = build })
	end
end

--[[ What this gun has on it from now on. Drawn at once, and sent when nothing has changed for a moment.
     What may not be on it is left out here as it is on the server. ]]
function SmithStore:fit(weaponId: string, build: GunBuild.Build)
	if not state.ready then
		return
	end
	local clean = GunBuild.sanitise(weaponId, build, function(id)
		return (SmithStore:may(weaponId, id))
	end)
	local gun = SmithStore:gun(weaponId)
	local text = GunBuild.encode(weaponId, clean)
	if text == gun.text then
		return
	end
	local mine = table.clone(gun)
	mine.build = clean
	mine.text = text
	state.guns[weaponId] = mine
	state.waiting[weaponId] = clean
	state.turn += 1
	local turn = state.turn
	task.delay(SEND_AFTER, function()
		if state.turn == turn then
			SmithStore:flush()
		end
	end)
	SmithStore.changed:fire()
end

--[[ Asks for a name. Not drawn before the answer: what other people may read of it is Roblox's to say,
     and the words somebody typed are not shown back to them as if they had passed. ]]
function SmithStore:name(weaponId: string, text: string): boolean
	if not state.ready or typeof(text) ~= "string" or state.naming ~= "" then
		return false
	end
	state.naming = weaponId
	state.named += 1
	local mine = state.named
	Remotes.Event.SmithName:FireServer({ weaponId = weaponId, text = text })
	SmithStore.changed:fire()
	task.delay(ANSWER_WITHIN, function()
		if state.naming == weaponId and state.named == mine then
			state.naming = ""
			SmithStore.answered:fire({
				id = "Name",
				weaponId = weaponId,
				ok = false,
				reason = "TRY AGAIN IN A MOMENT",
			})
			SmithStore.changed:fire()
		end
	end)
	return true
end

function SmithStore:isNaming(): boolean
	return state.naming ~= ""
end

-- ── receiving ───────────────────────────────────────────────────────────────

local function onSynced(payload: any)
	local smith = if typeof(payload) == "table" then payload.smith else nil
	if typeof(smith) ~= "table" then
		return
	end
	state.degraded = payload.degraded == true
	state.owned = {}
	for id in if typeof(smith.owned) == "table" then smith.owned else {} do
		if GunsmithConfig.item(id) then
			state.owned[id] = true
		end
	end
	local guns = {}
	for weaponId, raw in if typeof(smith.guns) == "table" then smith.guns else {} do
		if GunsmithConfig.takes(weaponId) and typeof(raw) == "table" then
			guns[weaponId] = gunOf(weaponId, raw)
		end
	end
	--[[ A sync that was on its way before the last change here says what was on the gun then. What waits to
	     be sent is newer, and so is what was sent a moment ago, until a sync says the same. ]]
	local function stand(weaponId: string, build: GunBuild.Build)
		local gun = guns[weaponId] or table.clone(PLAIN)
		gun.build = build
		gun.text = GunBuild.encode(weaponId, build)
		guns[weaponId] = gun
	end
	for weaponId, sent in state.sent do
		local said = guns[weaponId]
		if os.clock() - sent.at > STANDS or (if said then said.text else "") == sent.text then
			state.sent[weaponId] = nil
		else
			stand(weaponId, sent.build)
		end
	end
	for weaponId, newer in state.waiting do
		stand(weaponId, newer)
	end
	state.guns = guns
	state.ready = true
	SmithStore.changed:fire()
end

local function onAnswer(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local id = tostring(payload.id or "")
	if state.pending == id then
		state.pending = ""
	end
	if id == "Name" then
		local weaponId = tostring(payload.weaponId or "")
		if state.naming == weaponId then
			state.naming = ""
		end
		if payload.ok == true and GunsmithConfig.takes(weaponId) then
			local gun = table.clone(SmithStore:gun(weaponId))
			gun.tag = if typeof(payload.text) == "string" then payload.text else ""
			state.guns[weaponId] = gun
		end
	end
	SmithStore.answered:fire(payload)
	SmithStore.changed:fire()
end

local function onLevel(payload: any)
	if typeof(payload) ~= "table" or not GunsmithConfig.takes(payload.weaponId) then
		return
	end
	-- A sync is not sent for every kill, so the level a player has just reached comes with the news of it.
	if typeof(payload.xp) == "number" then
		local gun = table.clone(SmithStore:gun(payload.weaponId))
		gun.xp = payload.xp
		gun.level, gun.into, gun.need = GunsmithConfig.levelFor(payload.xp)
		state.guns[payload.weaponId] = gun
		SmithStore.changed:fire()
	end
	local opened = {}
	for _, id in if typeof(payload.opened) == "table" then payload.opened else {} do
		if GunsmithConfig.item(id) then
			table.insert(opened, id)
		end
	end
	local news = state.news[payload.weaponId] or {}
	table.move(opened, 1, #opened, #news + 1, news)
	state.news[payload.weaponId] = news
	SmithStore.levelled:fire(
		payload.weaponId,
		if typeof(payload.level) == "number" then payload.level else 1,
		opened,
		if typeof(payload.scrip) == "number" then payload.scrip else 0
	)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function SmithStore:init()
	-- Before ProfileController asks for the profile (its start), so the first sync finds both listening.
	trove:connect(Remotes.Event.ProfileSynced.OnClientEvent, onSynced)
	trove:connect(Remotes.Event.SmithAnswer.OnClientEvent, onAnswer)
	trove:connect(Remotes.Event.SmithLevel.OnClientEvent, onLevel)
end

function SmithStore:start() end

function SmithStore:destroy()
	SmithStore:flush()
	trove:destroy()
end

Registry.register("SmithStore", SmithStore)

return SmithStore
