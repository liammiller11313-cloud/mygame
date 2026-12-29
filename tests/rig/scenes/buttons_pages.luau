--[[
	buttons_pages — the list of pages that buttons_every opens, one after the other. A new page is a line in `pages`:

	    { name = "Street", of = { "SeasonController" }, open = function() menu() ; find("SeasonController"):open() end }

	of     the names in the Registry it stands for (what is on no line is opened by buttons_every by itself)
	open   gets it up from anywhere. It is asked again after every press that led away
	wait   seconds until it stands, 1.5 otherwise
	leave  a pattern of what is not to be pressed on it, and why in a comment
	after  puts back what it changed for the others
	kinds  how many of a kind are pressed on it, where the rows of a list are not all the same
	none   it may have nothing to press

They come in this order: what is opened from the main menu, what stands over it, a round, its end.
]]

local book = { no = {}, pages = {} }
local Attributes = require(moduleAt("shared/Net/Attributes"))
local GA, TA = Attributes.Game, Attributes.LightTower
local CollectionService = game:GetService("CollectionService")

local find = Registry.find
local function add(name: string, of: { string }, open: () -> (), more: any?)
	local page = more or {}
	page.name, page.of, page.open = name, of, open
	table.insert(book.pages, page)
end

local Menu = nil

function book.begin()
	guns()
	Menu = menu()
end

-- Back in the main menu, on its first page.
function book.menu()
	if not Menu:isOpen() then
		Menu:open()
		run(1.5)
	end
	if Menu:page() == "Modes" then
		Menu:showRoot()
		run(1)
	end
end
local M = book.menu

add("Menu", { "MainMenuController" }, M)
add("Modes", {}, function()
	M()
	Menu:showModes()
	run(1)
end)
for _, each in
	{
		{ "Shop", "ShopController" },
		{ "Loadouts", "LoadoutController" },
		{ "Abilities", "AbilityPanelController" },
		{ "Career", "CareerController" },
		{ "Ranks", "LeaderboardController" },
		{ "Codes", "CodesController" },
		{ "Settings", "SettingsController", { kinds = 99 } },
		{ "Gunsmith", "GunsmithController", { wait = 3 } },
		{ "Play", "PlayController" },
	}
do
	add(each[1], { each[2] }, function()
		M()
		find(each[2]):open()
	end, each[3])
end

-- ── THE STREET, and a word to the owner ─────────────────────────────────────

--[[ A few lamps lit and one gift taken, so that there is one to take, one that is theirs and one that is dark. Where
     no season is set there is no page and nothing to press. Where one is, it began three days ago by this clock. ]]
local function season()
	local Season = require(moduleAt("shared/Config/SeasonConfig"))
	if Season.StartsAt <= 0 then
		return
	end
	Season.StartsAt = os.time() - 3 * 86400
	me:SetAttribute(PA.Scrip, 385)
	hear("ProgressionSynced", {
		xp = 48210,
		level = 24,
		into = 900,
		cost = 1750,
		scrip = 385,
		passTier = 7,
		degraded = false,
		quests = {},
		weekly = {},
		login = { day = 3, streak = 3, pending = false, dollars = 300, scrip = 15 },
		day = 20000,
		week = 2850,
		lifetime = { rounds = 12, kills = 2568, victories = 3 },
		season = {
			id = Season.Id,
			watts = 400,
			taken = Season.with(0, 1),
			bought = 0,
			endsAt = Season.endsAt(),
		},
		sheets = {},
	})
	run(0.5)
end
add("Street", { "SeasonController" }, function()
	M()
	season()
	find("SeasonController"):open()
end, { wait = 2.5, none = true })
add("Missions", {}, function()
	M()
	season()
	find("SeasonController"):openSheets()
end, { wait = 2.5, none = true })
add("Tell", { "FeedbackController" }, function()
	M()
	find("FeedbackController"):tell()
end)
-- The owner's: nobody else has the row that leads there.
add("What players say", { "FeedbackPage" }, function()
	M()
	find("FeedbackPage"):open()
end, { none = true })

-- ── the workbench, place by place ───────────────────────────────────────────

--[[ The plain models of the kit have none of the places a part goes to, and are told here that they are the game's
     own, so that the drawer opens. ]]
local GunPieces = require(moduleAt("shared/Util/GunPieces"))
for _, place in { "Paint", "Charm", "Name", "Sight" } do
	add("Gunsmith " .. place, {}, function()
		book.menu()
		local rifle = game:GetService("ReplicatedStorage").Assets.Weapons:FindFirstChild("M4A1")
		if rifle then
			rifle:SetAttribute(GunPieces.Made, true)
		end
		find("GunsmithController"):open("M4A1")
		run(3)
		local front = playerGui.FL_Gunsmith:FindFirstChild("Front", true)
		local tape = front and front:FindFirstChild(place)
		if tape and shown(tape) then
			tap(tape)
		end
	end, { wait = 2, none = true })
end

-- ── INVENTORY and the list of people ────────────────────────────────────────

add("Inventory", { "InventoryController" }, function()
	M()
	find("InventoryController"):open()
end, { wait = 2.5 })
for _, id in { "Weapons", "Cosmetics", "Cards", "Badges", "Records" } do
	add("Inventory " .. id, {}, function()
		M()
		find("InventoryController"):open(id)
	end, { wait = 2.5, none = true })
end

local function company()
	if not book.people then
		book.people = {}
		for index, name in { "NightOwl_77", "BrickLayer", "Moth" } do
			local other = E.addPlayer(name, 2000 + index, name)
			other:SetAttribute(PA.LeftMatch, false)
			book.people[index] = other
		end
		run(0.5)
	end
end
add("People", { "PlayerListController" }, function()
	M()
	company()
	find("PlayerListController"):open()
end)
-- (Built on an owner's machine only: with owner=1 it is one, and boot=0 has to go with it.)
add("Removed and banned", { "BouncerPage" }, function()
	M()
	company()
	find("BouncerPage"):open()
	hear("BouncerNews", {
		kind = "Page",
		left = { { id = 2901, name = "Gone_1", display = "Gone_1", ago = 30 } },
		bans = { { id = 2902, name = "Ban_1", display = "Ban_1", ends = -1 } },
	})
end, { none = true })

-- ── what stands over the menu ───────────────────────────────────────────────

add("Invitation", {}, function()
	M()
	company()
	hear(
		"PartyState",
		{ inParty = false, host = "", members = {}, ready = {}, invited = {}, mode = "", code = "" }
	)
	run(0.2)
	hear("PartyState", {
		inParty = false,
		host = "",
		members = {},
		ready = {},
		invited = {},
		mode = "",
		code = "",
		invitedBy = "NightOwl_77",
	})
end, {
	-- (A controller answers it with X and Y, wherever it stands.)
	none = DEVICE.pad,
	after = function()
		hear(
			"PartyState",
			{ inParty = false, host = "", members = {}, ready = {}, invited = {}, mode = "", code = "" }
		)
	end,
})
add("Party", {}, function()
	M()
	company()
	hear("PartyState", {
		inParty = true,
		host = me.Name,
		members = { me.Name, "NightOwl_77" },
		ready = {},
		invited = {},
		mode = "Classic",
		code = "WALLY7",
	})
	find("PlayController"):openAt("Create")
end, {
	after = function()
		hear(
			"PartyState",
			{ inParty = false, host = "", members = {}, ready = {}, invited = {}, mode = "", code = "" }
		)
	end,
})
add("Servers", {}, function()
	M()
	find("PlayController"):openAt("Find")
	run(0.5)
	local list = {}
	for index = 1, 4 do
		list[index] = {
			jobId = "job" .. index,
			mode = "Classic",
			state = "InProgress",
			players = index,
			waveIndex = index * 2,
		}
	end
	hear("ServerListUpdated", { mode = "", servers = list })
end)
add("Quick match", { "QuickMatchController" }, function()
	M()
	hear(
		"QuickMatchState",
		{ state = "Looking", since = workspace:GetServerTimeNow(), players = 1, text = "Nobody yet." }
	)
end, {
	after = function()
		hear("QuickMatchState", { state = "Off", since = 0, players = 1, text = "" })
	end,
})
add("How to play", { "BriefController" }, function()
	M()
	find("BriefController"):openHowTo()
end)

add("Difficulty", { "DifficultyPage" }, function()
	M()
	hear("DifficultyVoteState", {
		open = true,
		endsAt = workspace:GetServerTimeNow() + 60,
		votes = {},
		voters = 4,
		alone = false,
	})
end, {
	wait = 3,
	after = function()
		hear(
			"DifficultyVoteState",
			{ open = false, endsAt = 0, votes = {}, voters = 4, alone = false, winner = "Medium" }
		)
		run(8)
	end,
})
add("Map vote", { "MapVoteController" }, function()
	M()
	votes(60)
end, {
	wait = 3,
	after = function()
		hear("MapVoteResult", { winner = "Zombieville", tally = {} })
		run(10)
	end,
})

add("Tour", { "TourController" }, function()
	M()
	company()
	who({ rounds = 0, tourPaid = false })
	find("TourController"):again()
end, { wait = 3 })

-- ── in a round ──────────────────────────────────────────────────────────────

local function R(mode: string?)
	return function()
		if Menu:isOpen() then
			Menu:close()
		end
		if not book.round or workspace:GetAttribute(GA.Mode) ~= (mode or "Classic") then
			book.round = true
			round({ mode = mode })
		end
		me:SetAttribute(PA.State, "Healthy")
		run(0.3)
	end
end
local classic = R()

add("Round", {}, classic, { none = true })
add("Pause", { "PauseController" }, function()
	classic()
	find("PauseController"):open()
end)
add("Loadout picker", {}, function()
	classic()
	workspace:SetAttribute(GA.RoundState, "Lobby")
	run(0.3)
	workspace:SetAttribute(GA.RoundState, "Starting")
end, {
	after = function()
		workspace:SetAttribute(GA.RoundState, "InProgress")
	end,
})
add("Placing", {}, function()
	classic()
	workspace:SetAttribute(GA.RoundState, "InProgress")
	me:SetAttribute(PA.Ability1Id, "Airstrike")
	run(0.5)
	find("AbilityController"):press(1)
end, {
	none = DEVICE.pad,
	after = function()
		me:SetAttribute(PA.Ability1Id, "")
	end,
})
add("Requisition", { "RequisitionController" }, function()
	classic()
	find("RequisitionController"):open()
end)
add("Backpack", { "BackpackController" }, function()
	classic()
	find("BackpackController"):open()
end, { none = true })
add("Notes", { "NotesController", "VaultController" }, function()
	classic()
	local notes = {}
	for index = 1, 3 do
		notes[index] = {
			key = "note" .. index,
			headline = "NOTE " .. index,
			text = "The code is on the wall behind the freezer.",
			font = "",
			by = me.UserId,
			name = me.Name,
		}
	end
	hear("NotesKept", { notes = notes })
	run(0.5)
	find("NotesController"):open()
end, {
	after = function()
		hear("NotesKept", { notes = {} })
	end,
})
add("Notes tile", {}, function()
	classic()
	hear("NotesKept", {
		notes = {
			{ key = "a", headline = "A NOTE", text = "Seven.", font = "", by = me.UserId, name = me.Name },
		},
	})
end, {
	none = DEVICE.pad, -- it has a button of the controller
	after = function()
		hear("NotesKept", { notes = {} })
	end,
})
add("Keypad", {}, function()
	classic()
	find("VaultController"):openKeypad(book.box())
end)

-- A box to stand at.
function book.box()
	if not book.plate then
		local plate = P.part("Plate", V(2, 2, 0.5), V(0, 3, -4), workspace)
		plate:SetAttribute(TA.Index, 1)
		CollectionService:AddTag(plate, Attributes.TowerPanelTag)
		book.plate = plate
	end
	return book.plate
end

--[[ The boards at a tower and at a generator, dealt by the server's own modules, which only read what both sides
     have. `script` and `require` are given to them here, because no server runs beside this client. ]]
local dealt = {}
local function server(path: string): any
	if dealt[path] == nil then
		local source = assert(readfile(CFG.tree .. "/src/server/" .. path .. ".lua"), path)
		local function node(at: string): any
			return setmetatable({ at = at }, {
				__index = function(_, key: string)
					if key == "Parent" then
						return node(string.match(at, "^(.*)/[^/]+$") or "")
					elseif key == "WaitForChild" or key == "FindFirstChild" then
						return function(_, name: string)
							return node(at .. "/" .. name)
						end
					end
					return node(at .. "/" .. key)
				end,
			})
		end
		local chunk = assert(loadchunk("local script, require = ...\n" .. source, "=" .. path))
		dealt[path] = chunk(node(path), function(what: any)
			local at = if type(what) == "table" then rawget(what, "at") else nil
			return if at then server(at) else require(what)
		end)
	end
	return dealt[path]
end

local function board(name: string, kind: string, deal: any)
	add("Board " .. name, { "GeneratorController" }, function()
		classic()
		find("GeneratorController"):openFor(
			book.box(),
			kind,
			if kind == "TowerFuse" then deal else deal.challenge,
			{
				title = "TOWER 1",
				instruction = "",
				hint = "",
				bonus = "",
				fuse = "FUSE",
				lamp = "LAMP",
				done = "DONE",
				submit = function() end,
				leave = function() end,
			}
		)
	end, { wait = 2.5, kinds = 2 })
end
do
	local ok, message = pcall(function()
		local Pack = server("Level/Generators/Pack")
		local kinds = {}
		for _, kind in require(moduleAt("shared/Config/GeneratorConfig")).Kind do
			table.insert(kinds, kind)
		end
		table.sort(kinds)
		for _, kind in kinds do
			local deal = Pack.deal(kind, Random.new(7), 2)
			if deal then
				board(kind, kind, deal)
			end
		end
		local wires = server("Level/Puzzles/TowerFuse").deal(Random.new(7), {}, 2)
		board("TowerFuse", "TowerFuse", {
			columns = wires.columns,
			rows = wires.rows,
			entry = wires.entry,
			exit = wires.exit,
			tiles = wires.tiles,
			turns = table.create(#wires.tiles, 0),
			used = 0,
			budget = wires.budget,
		})
	end)
	if not ok then
		print("THE BOARDS ARE NOT OPENED: " .. tostring(message))
	end
end

add("Zombie picker", { "InfectedController" }, function()
	classic()
	hear("InfectedSpawnOptions", {
		kinds = { "Hunter", "Jockey", "Charger" },
		respawnAt = workspace:GetServerTimeNow() + 90,
	})
end, {
	after = function()
		hear("VersusTeamChanged", { player = me, team = "Survivor" })
	end,
})
add("Late", { "SpectateController" }, function()
	classic()
	-- Whoever comes in the middle of a round has no body yet.
	book.body = book.body or me.Character
	me.Character = nil
	me:SetAttribute(PA.State, "Spectating")
	hear("RoundInProgress", { wave = 4, mode = "Classic" })
end, {
	after = function()
		me.Character = book.body
		me:SetAttribute(PA.State, "Healthy")
		run(1)
	end,
})
add("Every man, out", {}, function()
	R("EveryMan")()
	me:SetAttribute(PA.Place, 5)
	me:SetAttribute(PA.Beaten, 2)
	me:SetAttribute(PA.State, "Dead")
end, {
	wait = 6,
	after = function()
		me:SetAttribute(PA.Place, 0)
		me:SetAttribute(PA.State, "Healthy")
		run(1)
	end,
})

-- ── its end ─────────────────────────────────────────────────────────────────

add("Results", {}, function()
	-- From the start each time: the poster goes by itself, some seconds after it is whole.
	book.round = nil
	classic()
	workspace:SetAttribute(GA.WavePhase, "Over")
	workspace:SetAttribute(GA.RoundState, "Defeat")
	local mine =
		{ state = "Dead", alive = false, incaps = 1, kills = 43, headshots = 11, revives = 2, damage = 900 }
	hear("RoundPayout", { kills = 640, bonus = 0, waves = 3, victory = false, total = 640, balance = 13040 })
	hear("RoundEnded", { outcome = "Defeat", waveReached = 3, elapsed = 212, scores = { [me.Name] = mine } })
end, { wait = 3.2 })

return book
