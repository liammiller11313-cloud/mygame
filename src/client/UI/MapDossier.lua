--!strict
--[[
	MapDossier — what the menu and the map vote say about a map or a mode,
	every word of it read from config.

		MapDossier.map("Backrooms")  --> { name = "BACKROOMS", strip = "FINALE · BACTERIA MONSTER", ... }
		MapDossier.map("Crossroads", "Campaign")  --> the same, without a loot room that stays shut there
		MapDossier.mode("Versus")    --> { title = "VERSUS", meta = "4–8 · TWO HALVES · SIDES SWAP" }

	── WHY NOTHING HERE IS TYPED ───────────────────────────────────────────────
	The vote's case files, the NOW SHOWING sheet and the mode cards each want a
	line of facts: what a map's loot room asks for and what it gives, what the
	map ends on, how many players a mode takes and how long it runs. Every one
	of those facts already has an owner (PuzzleConfig, WeaponConfig,
	InfectedConfig, GameModeConfig, CampaignConfig), and a line typed into a
	screen is a line that goes on saying "5 GENERATORS" the day the map gets a
	sixth. So the words are built here from their owners and from nothing else,
	and a change to any of them reaches every screen that shows it.

	A mode's line has only what its card does not say in words over it (the menu's
	MODE_ENTRIES): who can play and how long it takes. The waves, the light towers
	and the loot rooms are said up there.

	The pictures come through here too, for the same reason: `image` is the
	map's card picture and `backdrop` its wide picture behind the vote, both
	exactly as MapConfig has them. No screen types an asset id.

	── PURE, AND NIL-SAFE ──────────────────────────────────────────────────────
	It requires config modules and nothing else, builds no instance and keeps
	no state. Every lookup is guarded: a missing table, field or definition
	drops that one line (it comes back nil), never the screen asking for it.
	Each call returns a fresh table, so ask when a screen is filled, not once
	a frame.

	The loot room's lines come only from a map's PuzzleConfig definition, and
	only while PuzzleConfig.Enabled: with puzzles off there is no loot room to
	describe. Nor is there one for a mode the room stays shut in: Campaign lights
	towers of its own, so the server leaves Crossroads' beacons out of it, and
	every map's room while CampaignConfig.SidePuzzles is off
	(PuzzleService.arm). An id MapConfig does not know gets its own name in
	capitals and nothing else.

	── THE HOUSE PUNCTUATION ───────────────────────────────────────────────────
	Everything in capitals. A middle dot between two facts, a single right
	angle quote between what a loot room asks for and what it gives, an en dash
	in a player range:

		LOOT ROOM · 5 GENERATORS › TESLA RIFLE
		1–8 · SOLO OK · 15 MIN
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EveryManConfig = require(Shared.Config.EveryManConfig)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local MapConfig = require(Shared.Config.MapConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local KIND = PuzzleConfig.Kind
local MODES = GameModeConfig.Modes

-- Between two facts on one line: a middle dot (U+00B7), spaced.
local JOIN = " · "
-- Between what a loot room asks for and what it gives (U+203A), spaced.
local GIVES = " › "
-- In a player range: an en dash (U+2013), unspaced.
local RANGE = "–"

--[[ Versus's halves as a word, because everything else on its line is words.
     Past four, the digits. ]]
local HALF_WORDS = table.freeze({ "ONE", "TWO", "THREE", "FOUR" })

export type MapLines = {
	id: string,
	-- MapConfig's displayName, else the id in capitals.
	name: string,
	-- MapConfig's blurb, else "".
	blurb: string,
	-- The map's card picture (MapConfig image), else nil.
	image: string?,
	-- The map's wide picture behind the vote (MapConfig backdrop), else nil.
	backdrop: string?,
	-- "5 GENERATORS" | "VAULT CODE" | "4 FUSES" | "4 BEACONS"
	objective: string?,
	-- "TESLA RIFLE"
	weapon: string?,
	-- "5 GENERATORS › TESLA RIFLE"; the objective alone when there is no weapon.
	loot: string?,
	-- "LOOT ROOM · 5 GENERATORS › TESLA RIFLE"
	lootLine: string?,
	-- "BACTERIA MONSTER"
	finale: string?,
	-- "FINALE · BACTERIA MONSTER"
	finaleLine: string?,
	-- The vote strip's one line: the finale line where there is one, else the loot.
	strip: string?,
}

export type ModeLines = {
	id: string,
	title: string,
	meta: string,
}

local MapDossier = {}

-- ── small helpers ───────────────────────────────────────────────────────────

--[[ A whole number out of config, or nil for anything that is not a number
     (NaN included). ]]
local function whole(value: any): number?
	if typeof(value) ~= "number" or value ~= value then
		return nil
	end
	return math.floor(value)
end

-- A string out of config that has something in it, or nil.
local function text(value: any): string?
	if typeof(value) == "string" and value ~= "" then
		return value
	end
	return nil
end

-- Appends `part` when there is one, so a missing fact drops out of its line.
local function add(parts: { string }, part: string?)
	if part then
		table.insert(parts, part)
	end
end

--[[ "1–8": the fewest a mode starts with and the most it takes, from its own
     block in GameModeConfig. ]]
local function players(rules: any): string?
	if typeof(rules) ~= "table" then
		return nil
	end
	local fewest, most = whole(rules.MinPlayersToStart), whole(rules.MaxPlayers)
	if not fewest or not most then
		return nil
	end
	return string.format("%d%s%d", fewest, RANGE, most)
end

--[[ "SOLO OK" for a mode that starts with one: the Director scales a round down
     for one survivor, and that is worth saying. ]]
local function solo(rules: any): string?
	return if typeof(rules) == "table" and whole(rules.MinPlayersToStart) == 1 then "SOLO OK" else nil
end

-- "15 MIN", to the next whole minute.
local function minutes(seconds: any): string?
	local count = whole(seconds)
	return if count then string.format("%d MIN", math.ceil(count / 60)) else nil
end

-- "5 GENERATORS": a puzzle's numbered set, by its count.
local function counted(set: any, noun: string): string?
	local count = if typeof(set) == "table" then whole(set.count) else nil
	return if count then string.format("%d %s", count, noun) else nil
end

--[[ What a loot room asks of the team, by the kind of its puzzle. Nil for a
     kind this does not know. A definition with no kind is Investigation
     (PuzzleConfig.kindOf), which is Clinton's keypad. ]]
local function objectiveOf(definition: any): string?
	local kind = PuzzleConfig.kindOf(definition)
	if kind == KIND.Investigation then
		return "VAULT CODE"
	elseif kind == KIND.Generators then
		return counted(definition.generators, "GENERATORS")
	elseif kind == KIND.Fuses then
		return counted(definition.fuses, "FUSES")
	elseif kind == KIND.Beacons then
		return counted(definition.beacons, "BEACONS")
	end
	return nil
end

-- What a loot room gives: its weapon's name, as WeaponConfig spells it.
local function weaponOf(definition: any): string?
	local loot = definition.loot
	local weapon = if typeof(loot) == "table" then loot.weapon else nil
	local itemId = if typeof(weapon) == "table" then text(weapon.itemId) else nil
	local found = if itemId then WeaponConfig.get(itemId) else nil
	local name = if found then text(found.displayName) else nil
	return if name then string.upper(name) else nil
end

-- What a map ends on, when it has a boss of its own; nil on every other map.
local function finaleOf(mapId: string): string?
	local kind = MapConfig.finaleBossFor(mapId)
	local found = if kind then InfectedConfig.get(kind) else nil
	local name = if found then text(found.displayName) else nil
	return if name then string.upper(name) else nil
end

-- ── the API ─────────────────────────────────────────────────────────────────

--[[ Everything the screens say about one map, for the mode it will be played
     in where the screen knows it. Nil for no map (nil or ""). ]]
function MapDossier.map(mapId: string?, modeId: string?): MapLines?
	if typeof(mapId) ~= "string" or mapId == "" then
		return nil
	end
	local map = MapConfig.get(mapId)
	if not map then
		return { id = mapId, name = string.upper(mapId), blurb = "" }
	end

	local definition = if PuzzleConfig.Enabled then PuzzleConfig.forMap(mapId) else nil
	if
		definition
		and modeId == MODES.Campaign
		and (not CampaignConfig.SidePuzzles or map.wayOut or PuzzleConfig.kindOf(definition) == KIND.Beacons)
	then
		definition = nil
	end
	local objective = if definition then objectiveOf(definition) else nil
	local weapon = if definition then weaponOf(definition) else nil
	local loot = if objective and weapon then objective .. GIVES .. weapon else objective or weapon
	local finale = finaleOf(mapId)
	local finaleLine = if finale then "FINALE" .. JOIN .. finale else nil

	return {
		id = mapId,
		name = text(map.displayName) or string.upper(mapId),
		blurb = text(map.blurb) or "",
		image = text(map.image),
		backdrop = text(map.backdrop),
		objective = objective,
		weapon = weapon,
		loot = loot,
		lootLine = if loot then "LOOT ROOM" .. JOIN .. loot else nil,
		finale = finale,
		finaleLine = finaleLine,
		strip = finaleLine or loot,
	}
end

--[[ A mode's title and its one line of facts. Nil for a mode this does not
     know. ]]
function MapDossier.mode(modeId: string?): ModeLines?
	if typeof(modeId) ~= "string" then
		return nil
	end
	local parts: { string } = {}

	if modeId == MODES.Classic then
		local classic = GameModeConfig.Classic
		add(parts, players(classic))
		add(parts, solo(classic))
		add(parts, minutes(classic.TotalDuration))
		return { id = modeId, title = "CLASSIC", meta = table.concat(parts, JOIN) }
	elseif modeId == MODES.Versus then
		local versus = GameModeConfig.Versus
		add(parts, players(versus))
		local halves = whole(versus.Halves)
		if halves then
			local word = HALF_WORDS[halves] or tostring(halves)
			add(parts, word .. (if halves == 1 then " HALF" else " HALVES"))
		end
		if versus.SwapBetweenHalves == true then
			add(parts, "SIDES SWAP")
		end
		return { id = modeId, title = "VERSUS", meta = table.concat(parts, JOIN) }
	elseif modeId == MODES.Campaign then
		add(parts, players(GameModeConfig.Campaign))
		add(parts, solo(GameModeConfig.Campaign))
		add(parts, if CampaignConfig.TowerPuzzles.Enabled then "PUZZLES" else nil)
		local title = text(CampaignConfig.Copy.ModeTitle) or string.upper(modeId)
		return { id = modeId, title = title, meta = table.concat(parts, JOIN) }
	elseif modeId == MODES.EveryMan then
		add(parts, players(GameModeConfig.EveryMan))
		add(parts, string.format("%d LIVES", GameConfig.Survivor.DeathsPerRound))
		-- The longest it can be: a small field leaves some of the stages out.
		local seconds = EveryManConfig.CalmSeconds
		for _, stage in EveryManConfig.Stages do
			seconds += stage.duration
		end
		local most = minutes(seconds)
		add(parts, if most then "UP TO " .. most else nil)
		return {
			id = modeId,
			title = GameModeConfig.modeTitle(modeId, true),
			meta = table.concat(parts, JOIN),
		}
	end
	return nil
end

return MapDossier
