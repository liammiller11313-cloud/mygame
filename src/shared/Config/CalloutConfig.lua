--!strict
--[[
	CalloutConfig — what a ping can point at, what it is called, and the lines
	on the message wheel.

	Two ways to talk to your team without typing. A tap on PING marks what you
	are looking at; holding it opens the wheel, and letting go says one of the
	lines below. SurvivorService checks and sends both, UI/CalloutController
	draws them, and this file is what the two of them agree on.

	── THE SERVER SAYS WHAT IT IS ──────────────────────────────────────────────
	A player's game sends the spot and the part it was looking at, and no words.
	`describe` turns that part into a kind and a name on the server, so a mark
	can only ever say what is really there. It walks up from the part the way
	the interact prompt does, asking the same tags and the same attributes, so a
	thing is called the same over the prompt and on the mark.

	It never falls back to the name an instance has in Studio. That name was
	never written for a player: it can be "MeshPart47", or a word the game keeps
	out of everything it says. Something with no name of its own is a place, and
	a place is OVER HERE.

	── THE LINES ARE A LIST ────────────────────────────────────────────────────
	The wheel sends a number and every screen looks the words up here. No text a
	player typed ever travels, and nobody can be made to say anything that is not
	below.

	── AND ROBLOX HAS RULES FOR SUCH A LIST ────────────────────────────────────
	"Preset system guidelines", in Roblox's documentation, for ready-made words that
	players send each other. Whoever adds or rewords a line keeps to all of it:
	  no end marks     no ! ? or . at the end, so that nobody takes one for chat
	  ten seconds      between two from one player (LineEvery)
	  twelve           at the most in the whole game; the wheel has eight
	  the filter       each goes through TextService:FilterStringAsync for whoever
	                   says it (SurvivorService), and is not said if that fails
	  about the game   what is needed or meant this moment. No question, no greeting,
	                   nothing about a person, nothing that wants an answer
	  not like chat    a dark plate with an edge in the speaker's color, in capitals
	What the game itself lets a survivor say (`Auto`) is sent by nobody, and is not
	under them.

	── AND THE ONES NOBODY PRESSES ─────────────────────────────────────────────
	`Auto` is what a survivor says without being asked: "Hunter's got me!",
	"Thanks, Nick!". Survivors/VoiceService says when, by the ranks and the waits
	beside the words, and what travels is again only a number.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local MapConfig = require(Shared.Config.MapConfig)
local PuzzleConfig = require(Shared.Config.PuzzleConfig)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local GA = Attributes.Game
local IA = Attributes.Infected
local PA = Attributes.Player
local PICKUP = Attributes.Pickup
local PUZZLE = Attributes.Puzzle
local COPY = CampaignConfig.Copy
local SLOT = Enums.Slot
local STATE = Enums.SurvivorState

local CalloutConfig = {}

--[[ Whether what players send each other keeps to Roblox's rules (above). They are
     binding, so this is for comparing and for nothing else: off, the lines and the
     pings have their exclamation marks back, nobody waits longer than the clocks of
     alpha 80c, and no line is asked about. ]]
CalloutConfig.ByTheRules = true
-- What stands behind a player's words, which is nothing by the rules.
local MARK = if CalloutConfig.ByTheRules then "" else "!"

-- ── what a ping can be ──────────────────────────────────────────────────────

local KIND = table.freeze({
	Enemy = "Enemy",
	Item = "Item",
	Ammo = "Ammo",
	Door = "Door",
	Objective = "Objective",
	Teammate = "Teammate",
	-- A teammate who is down, hanging or pinned. Their own beacon is already their mark.
	InTrouble = "InTrouble",
	Place = "Place",
})
CalloutConfig.Kind = KIND

--[[ Each kind's picture (a PadGlyph name) and the line it is said with. An
     item's picture is its slot's instead, below: a medkit is a cross and a
     pipe bomb is a throw, the same signs an empty hotbar tile wears. ]]
CalloutConfig.Kinds = table.freeze({
	[KIND.Enemy] = table.freeze({ glyph = "Aim", line = "%s" .. MARK }),
	[KIND.Item] = table.freeze({ glyph = "Use", line = "%s here" .. MARK }),
	[KIND.Ammo] = table.freeze({ glyph = "Shoot", line = "%s here" .. MARK }),
	[KIND.Door] = table.freeze({ glyph = "Door", line = "%s here" .. MARK }),
	[KIND.Objective] = table.freeze({ glyph = "Flag", line = "%s here" .. MARK }),
	[KIND.Teammate] = table.freeze({ glyph = "Person", line = "%s" .. MARK }),
	[KIND.InTrouble] = table.freeze({ glyph = "Heal", line = "Help %s" .. MARK }),
	[KIND.Place] = table.freeze({ glyph = "Ping", line = "Over here" .. MARK }),
})

local SLOT_GLYPH: { [string]: string } = table.freeze({
	[SLOT.Primary] = "Gun",
	[SLOT.Secondary] = "Gun",
	[SLOT.Melee] = "Melee",
	[SLOT.Throwable] = "Throw",
	[SLOT.Health] = "Heal",
	[SLOT.Pills] = "Pills",
})

-- What a mark with no name of its own says.
CalloutConfig.PlaceLabel = "OVER HERE"

export type Description = {
	kind: string,
	-- In capitals, or "" for a place.
	label: string,
	glyph: string,
	--[[ What the mark belongs to: the body it follows, or the pickup or crate
	     whose going takes it down. Nil for everything a mark simply stands at. ]]
	node: Instance?,
	--[[ Something that fills the view behind whatever stands before it: a light
	     tower, the mast, a door. A player with the crosshair on one of these may
	     well have meant the thing in front of it. ]]
	wide: boolean?,
}

-- ── the wheel ───────────────────────────────────────────────────────────────

--[[ The wheel's lines, clockwise from the top: what the plate and the chip say,
     and the caption's copy of it, which is somebody speaking. The number a
     player sends is the place in this list, so a line may be reworded, within the
     rules at the top, but a new one goes on the end only together with a wheel that
     has room for it. ]]
local PHRASES = table.freeze({
	table.freeze({ label = "HELP", line = "Help" }),
	table.freeze({ label = "LET'S GO", line = "Let's go" }),
	table.freeze({ label = "AMMO HERE", line = "Ammo here" }),
	table.freeze({ label = "THANKS", line = "Thanks" }),
	table.freeze({ label = "RELOADING", line = "Reloading" }),
	table.freeze({ label = "WAIT", line = "Wait" }),
	table.freeze({ label = "I NEED HEALING", line = "I need healing" }),
	table.freeze({ label = "YES", line = "Yes" }),
})

local function marked(): typeof(PHRASES)
	local list = {}
	for index, phrase in PHRASES do
		list[index] = table.freeze({ label = phrase.label .. MARK, line = phrase.line .. MARK })
	end
	return table.freeze(list) :: any
end
CalloutConfig.Phrases = marked()

-- ── what survivors say by themselves ────────────────────────────────────────

--[[ One moment and its words. In a line, %s is the special (`says` = "kind") or a
     friend's name (`says` = "about"); a line without one says neither. `only` keeps
     a line, by its place in the list, for the specials it is true of.

     rank    3 is a cry for help and goes over anything. The rest give way to every
             caption that is up, and the higher rank goes first
     self    seconds before the same player says it again
     team    and before anybody does
     stale   how long it may wait for its turn; then the moment has passed
     quiet   how long after the last of these it may come
     caption the caption's own rank (UI/SubtitleController): 2 goes in front
     alone   whether somebody with no team left to hear it says it all the same

     The waits are long because the moments are not rare: with short ones two lines
     in three were "Reloading!" and "They're all over me!", and the thanks were lost. ]]
export type Voice = {
	key: string,
	rank: number,
	self: number,
	team: number,
	stale: number,
	quiet: number,
	caption: number?,
	alone: boolean?,
	says: string?,
	only: { [number]: { [string]: boolean } }?,
	lines: { string },
}

--[[ The number that is sent is the place in this list, and a line's place in its own. ]]
CalloutConfig.Auto = table.freeze({
	table.freeze({
		key = "Pinned",
		rank = 3,
		self = 5,
		team = 0,
		stale = 1.5,
		quiet = 1,
		caption = 2,
		says = "kind",
		lines = { "%s's got me!", "Get it off me!", "%s's on me! Help!", "It's dragging me!" },
		only = { [4] = { [Enums.Infected.Tongue] = true, [Enums.Infected.Charger] = true } },
	}),
	table.freeze({
		key = "Fading",
		rank = 3,
		self = 0,
		team = 0,
		stale = 3,
		quiet = 1,
		caption = 2,
		lines = { "I can't hold on much longer!", "Hurry! I'm fading!", "Somebody! Please!" },
	}),
	table.freeze({
		key = "LastLife",
		rank = 2,
		self = 60,
		team = 20,
		stale = 5,
		quiet = 5,
		lines = { "One more hit and I'm done.", "If I go down again, that's it.", "I can't go down again." },
	}),
	-- After a revive, a pull off a ledge, a defibrillator, a closet, or a special got off them.
	table.freeze({
		key = "Thanks",
		rank = 2,
		self = 15,
		team = 6,
		stale = 7,
		quiet = 4,
		says = "about",
		lines = { "Thanks, %s!", "You saved me, %s!", "I owe you one, %s.", "%s! Good timing!" },
	}),
	-- After a medkit, or something put into their hands.
	table.freeze({
		key = "Gift",
		rank = 2,
		self = 15,
		team = 6,
		stale = 4,
		quiet = 4,
		says = "about",
		lines = { "Thank you, %s!", "Nice one, %s.", "I needed that, %s." },
	}),
	table.freeze({
		key = "Special",
		rank = 2,
		self = 30,
		team = 30,
		stale = 2,
		quiet = 5,
		alone = true,
		says = "kind",
		lines = { "%s!", "%s! Look out!", "There's a %s!", "Watch it! %s!" },
	}),
	-- The howl before a wall of them, and the wall.
	table.freeze({
		key = "Listen",
		rank = 2,
		self = 60,
		team = 40,
		stale = 2,
		quiet = 5,
		alone = true,
		lines = { "Quiet. Listen.", "You hear that?", "Something's coming." },
	}),
	table.freeze({
		key = "Coming",
		rank = 2,
		self = 60,
		team = 40,
		stale = 2,
		quiet = 5,
		alone = true,
		lines = { "Here they come!", "Get ready!", "They're coming!" },
	}),
	--[[ So many kills in a row (ClassicConfig.Runs, StatsService): the first of its numbers, and the second.
	     Two moments and not one, or the wait after 25 would swallow the 50 that comes half a minute behind
	     it. The words say how many, so they go with those numbers. ]]
	table.freeze({
		key = "Run",
		rank = 2,
		self = 60,
		team = 20,
		stale = 3,
		quiet = 4,
		alone = true,
		lines = { "Twenty-five! Who is counting?", "That's twenty-five!", "Twenty-five in a row!" },
	}),
	table.freeze({
		key = "LongRun",
		rank = 2,
		self = 60,
		team = 20,
		stale = 3,
		quiet = 4,
		alone = true,
		lines = { "Fifty! Somebody write that down!", "Fifty in a row!", "That's fifty. Keep them coming!" },
	}),
	-- Hurt, with somebody near who carries a medkit. `about` is who.
	table.freeze({
		key = "Medkit",
		rank = 1,
		self = 75,
		team = 45,
		stale = 3,
		quiet = 8,
		says = "about",
		lines = { "I need a medkit.", "%s, can you patch me up?", "Anybody got a medkit?" },
	}),
	table.freeze({
		key = "Hurt",
		rank = 1,
		self = 75,
		team = 45,
		stale = 3,
		quiet = 8,
		lines = { "I'm hurt bad.", "I'm not doing so good.", "I can't take much more." },
	}),
	table.freeze({
		key = "Alone",
		rank = 1,
		self = 60,
		team = 40,
		stale = 3,
		quiet = 8,
		lines = { "Where is everybody?", "Wait up!", "Guys? Where are you?" },
	}),
	table.freeze({
		key = "Dry",
		rank = 1,
		self = 60,
		team = 30,
		stale = 3,
		quiet = 8,
		lines = { "I'm out of ammo!", "I'm out! Anybody got ammo?", "No bullets left!" },
	}),
	table.freeze({
		key = "Swarm",
		rank = 0,
		self = 120,
		team = 90,
		stale = 0,
		quiet = 14,
		lines = { "They're all over me!", "There's too many of them!", "I'm surrounded!" },
	}),
	table.freeze({
		key = "Reload",
		rank = 0,
		self = 120,
		team = 75,
		stale = 0,
		quiet = 14,
		lines = { "Reloading!", "Cover me, I'm reloading!" },
	}),
}) :: { Voice }

--[[ The specials that are called out when somebody first sees one. Not the Witch: whoever
     finds her should be quiet, and who is crying is for the team to work out. Nor the one
     at the end of the Backrooms, who has an entrance of his own. ]]
CalloutConfig.AutoNames = table.freeze({
	[Enums.Infected.Hunter] = true,
	[Enums.Infected.Jockey] = true,
	[Enums.Infected.Charger] = true,
	[Enums.Infected.Tongue] = true,
	[Enums.Infected.Boomer] = true,
	[Enums.Infected.Spitter] = true,
	[Enums.Infected.Tank] = true,
	[Enums.Infected.Metallic] = true,
})

--[[ With this many said in the last minute, the cries for help among them, a line of that rank is
     not. Eight players have twice as many moments as four, and one pair of eyes each. ]]
CalloutConfig.AutoMost = table.freeze({ [0] = 2, [1] = 3, [2] = 4 }) :: { [number]: number }
-- A line off the wheel is what they really wanted to say: nothing by itself for this long after it.
CalloutConfig.AutoAfterWheel = 10
-- One wall in this many is spoken of. More, and the howl would always have a line on top of it.
CalloutConfig.AutoSurge = 3

-- When each moment is there: studs, health with what is on loan, and how many of the horde.
CalloutConfig.AutoSight = 70
CalloutConfig.AutoHurt = 30
CalloutConfig.AutoKitReach = 50
CalloutConfig.AutoCrowdReach = 22
CalloutConfig.AutoCrowd = 12
CalloutConfig.AutoReloadCrowd = 4

--[[ On the others' screens: a chip that is up a little shorter than one off the wheel, and
     its click only from this near. ]]
CalloutConfig.AutoChipTime = 2.2
CalloutConfig.AutoEarshot = 80

--[[ What `line` of `Auto[index]` comes to, or nil for numbers that are neither. The special
     goes by the name the boss bar and the captions have for it, the friend by their own. ]]
function CalloutConfig.autoText(index: any, line: any, about: Player?, kind: string?): string?
	local voice = CalloutConfig.Auto[index]
	local words = voice and voice.lines[line]
	if not words then
		return nil
	end
	if not string.find(words, "%s", 1, true) then
		return words
	end
	local name = if about then about.DisplayName else ""
	if voice.says == "kind" then
		local definition = InfectedConfig.get(tostring(kind))
		name = if definition then definition.displayName else "Something"
	end
	return string.format(words, name)
end

-- ── timing and reach ────────────────────────────────────────────────────────

-- PING held this long opens the wheel; let go before it and it was a ping.
CalloutConfig.HoldTime = 0.2
--[[ And let go of this soon after the wheel came up, it was a ping as well. Nobody
     has read eight plates in that time: it was a tap by a slow finger, which
     otherwise marks nothing, or says whichever line the hand was moving toward. The
     two together are 0.35 s; Roblox's own camera counts a click of up to 0.3 s as
     a tap. ]]
CalloutConfig.SlowTap = 0.15
--[[ Between two callouts from one player, pings and messages on one clock. The
     server's number; a player's own game waits it out rather than sending a
     press that would be thrown away. ]]
CalloutConfig.Cooldown = 1.6
--[[ Between two messages from one player, on top of that: Roblox's own number. A
     ping is a mark on the map and does not wait for it, nor a message for the last
     ping longer than the clock above. The wheel says how long it still is. ]]
CalloutConfig.LineEvery = if CalloutConfig.ByTheRules then 10 else 0
--[[ And no more messages than this many in this many seconds. A message makes a
     sound for everybody, so a wheel worked as fast as the first clock allows would
     be a siren. With ten seconds between two of them this is never reached. ]]
CalloutConfig.MessageLimit = 5
CalloutConfig.MessageWindow = 15

-- How far a player's game looks for what is under the crosshair, and marks empty air.
CalloutConfig.Range = 500
--[[ How far from the player the server accepts one: the same, and what a lagging
     body covers. For somebody dead and watching, how far from a friend. ]]
CalloutConfig.MaxRange = 700
--[[ How far the thing may stand from the spot it was pinged at. A Charger at
     full run covers about this much while the ping is on its way up. ]]
CalloutConfig.TargetSlack = 14

--[[ The filter is asked once for each line and player, and its answer kept. When it does
     not come it is asked again after this many seconds, once: a line said later than that
     is about a moment that has gone by. ]]
CalloutConfig.FilterAgain = table.freeze({ 0.5 })
-- And whatever Roblox takes for it, after this many seconds the line is not said any more, and the player reads why.
CalloutConfig.LineLate = 3
-- What the player reads whose line was not said: the filter did not answer, or it took words out.
CalloutConfig.NotSent = "NOT SENT. TRY AGAIN IN A MOMENT"
CalloutConfig.NotAllowed = "ROBLOX DOES NOT ALLOW THIS LINE"

-- Seconds on screen: a mark in the world, a chip over a head, a caption.
CalloutConfig.MarkTime = 6
CalloutConfig.ChipTime = 3
CalloutConfig.CaptionTime = 2.4

-- ── names ───────────────────────────────────────────────────────────────────

--[[ What an item is called, in capitals. A weapon goes by the name it is sold
     under, which its id is not: the id of the .357 MAGNUM is Magnum357, and a
     prompt that split the id's words offered an RPG7WALRUS SPEC. Everything
     else has no name but its id, and splitting that reads well: PAIN PILLS. ]]
function CalloutConfig.itemName(itemId: string): string
	local weapon = WeaponConfig.get(itemId)
	if weapon then
		return string.upper(weapon.displayName)
	end
	local spaced = string.gsub(itemId, "(%l)(%u)", "%1 %2")
	return string.upper(spaced)
end

-- And one that lies there: the same, or "GOLD M4A1" for the golden gun of a Classic round (Round/FindService).
function CalloutConfig.pickupName(node: Instance): string
	local name = CalloutConfig.itemName(tostring(node:GetAttribute(PICKUP.ItemId)))
	return if node:GetAttribute(PICKUP.Gold) == true then "GOLD " .. name else name
end

-- What a boss's book is called, "EMBER BOOK", or "BOOK" for one with nothing in it.
function CalloutConfig.bookName(enchantId: any): string
	local enchant = EnchantConfig.get(enchantId)
	return if enchant then enchant.displayName .. " BOOK" else "BOOK"
end

-- "TANK", or "APEX TANK" for the finale's: the boss bar's own name for it.
local function enemyName(body: Instance): string
	local id = tostring(body:GetAttribute(IA.Kind))
	local definition = InfectedConfig.get(id)
	local name = if definition then definition.displayName else "Infected"
	local elite = InfectedConfig.elite(body:GetAttribute(IA.Elite) :: any)
	return string.upper(if elite then elite.titlePrefix .. " " .. name else name)
end

-- The label a prop carries for its prompt, or `fallback` when it carries none.
local function promptLabel(node: Instance, fallback: string): string
	local label = node:GetAttribute(PUZZLE.CluePrompt)
	return if typeof(label) == "string" and label ~= "" then string.upper(label) else fallback
end

local function towerLabel(node: Instance): string
	local index = tonumber(node:GetAttribute(Attributes.LightTower.Index)) or 0
	return string.format(COPY.ArrowTower, math.floor(index))
end

--[[ The things an objective is made of, by tag, and what each is called: the
     same names their prompts use. The mast is here twice because its switch is
     tagged only while it can be pressed, and a team talks about where it is
     going long before that. `carried` is the one of them somebody can walk off
     with, so that its mark goes when it does. ]]
local OBJECTIVES: { { tag: string, name: (Instance) -> string, wide: boolean?, carried: boolean? } } = {
	{
		tag = Attributes.CampaignPowerTag,
		name = function(): string
			local label = Workspace:GetAttribute(GA.CampaignMastLabel)
			return if typeof(label) == "string" and label ~= "" then string.upper(label) else COPY.PromptMast
		end,
	},
	{
		tag = Attributes.CampaignBeaconTag,
		name = function(): string
			return COPY.PromptMast
		end,
		wide = true,
	},
	{
		tag = Attributes.TowerFuseTag,
		name = function(): string
			return COPY.PromptFuse
		end,
		carried = true,
	},
	{
		tag = Attributes.TowerNoteTag,
		name = function(node: Instance): string
			return promptLabel(node, "NOTE")
		end,
	},
	{
		tag = Attributes.TowerPanelTag,
		name = towerLabel,
	},
	{
		tag = Attributes.LightTowerTag,
		name = towerLabel,
		wide = true,
	},
	{
		tag = PuzzleConfig.GeneratorTag,
		name = function(node: Instance): string
			return promptLabel(node, "GENERATOR")
		end,
	},
	{
		tag = PuzzleConfig.FuseTag,
		name = function(node: Instance): string
			return promptLabel(node, "FUSE BOX")
		end,
	},
	{
		tag = PuzzleConfig.BeaconTag,
		name = function(node: Instance): string
			return promptLabel(node, "SIGNAL FIRE")
		end,
	},
	{
		tag = PuzzleConfig.ClueTag,
		name = function(node: Instance): string
			return promptLabel(node, "DOCUMENT")
		end,
	},
}

local function described(
	kind: string,
	label: string,
	node: Instance?,
	glyph: string?,
	wide: boolean?
): Description
	return {
		kind = kind,
		label = label,
		glyph = glyph or CalloutConfig.Kinds[kind].glyph,
		node = node,
		wide = wide,
	}
end

local function place(): Description
	return described(KIND.Place, "", nil)
end

--[[ A door nobody tagged, which is most of them: the word in the name of the
     part or of the model it belongs to. The one thing a Studio name is read
     for, and only to choose between two words of ours. No further up than
     that, or every wall of a building called Gate House would be a gate.

     A word at a time, however the name is written: GarageDoor, garage_door and
     Garage Door are one, while a tailgate, a corrugated roof and a doormat only
     have the letters in them. A door is often the end of a longer word, a
     trapdoor or a doorway, and an outdoor lamp is the exception to that. ]]
local function doorLabel(hit: Instance): string?
	local owner = hit.Parent
	for _, node in { hit, if owner and owner:IsA("Model") then owner else hit } do
		local spaced = string.gsub(node.Name, "(%l)(%u)", "%1 %2")
		for word in string.gmatch(string.lower(spaced), "%a+") do
			local door = string.find(word, "doors?$") or string.find(word, "doorways?$")
			if door and not string.find(word, "^outdoor") and not string.find(word, "^indoor") then
				return "DOOR"
			elseif word == "gate" or word == "gates" then
				return "GATE"
			end
		end
	end
	return nil
end

--[[ What `node` is, if it is anything: nil sends the walk on to its parent. ]]
local function identify(node: Instance, friendOf: (Instance) -> Player?): Description?
	if node:GetAttribute(IA.Kind) ~= nil then
		-- A body on the floor is not an enemy any more, and nothing else about it is worth a word.
		if node:GetAttribute(IA.IsDead) == true then
			return place()
		end
		return described(KIND.Enemy, enemyName(node), node)
	end

	--[[ Both, which is what makes a pick-up. A map's own item pad may name its slot,
	     and with nothing on it, it is a shelf. ]]
	local slot, itemId = node:GetAttribute(PICKUP.Slot), node:GetAttribute(PICKUP.ItemId)
	if slot ~= nil and itemId ~= nil then
		local name = CalloutConfig.pickupName(node)
		return described(KIND.Item, name, node, SLOT_GLYPH[tostring(slot)])
	end
	if CollectionService:HasTag(node, Attributes.WallyTag) then
		return described(KIND.Item, "WALLY", node)
	end
	if CollectionService:HasTag(node, Attributes.EnchantBookTag) then
		return described(
			KIND.Item,
			CalloutConfig.bookName(node:GetAttribute(Attributes.EnchantBook.Id)),
			node
		)
	end
	if CollectionService:HasTag(node, PuzzleConfig.StockpileTag) then
		return described(KIND.Item, promptLabel(node, "SUPPLIES"), nil)
	end
	-- The workbench. Ten studs of it, so a friend or a medkit before it is what somebody meant.
	if CollectionService:HasTag(node, Attributes.GunBenchTag) then
		return described(KIND.Item, "WORKBENCH", node, nil, true)
	end
	if CollectionService:HasTag(node, MapConfig.AmmoCrates.Tag) then
		-- An empty crate is still standing there, and calling it ammo would send somebody to it.
		if node:GetAttribute(Attributes.Crate.Spent) == true then
			return place()
		end
		return described(KIND.Ammo, "AMMO", node)
	end

	if CollectionService:HasTag(node, PuzzleConfig.KeypadTag) then
		return described(KIND.Door, "SECURITY VAULT", nil)
	end
	if CollectionService:HasTag(node, PuzzleConfig.DoorwayTag) then
		local label = string.upper(tostring(node:GetAttribute(PUZZLE.DoorwayPrompt) or "DOOR"))
		-- One doorway's prompt is a sentence, RETURN TO THE MAZE, and no name for a door.
		local name = if string.find(label, "DOOR", 1, true) then label else "DOOR"
		return described(KIND.Door, name, nil, nil, true)
	end
	for _, objective in OBJECTIVES do
		if CollectionService:HasTag(node, objective.tag) then
			return described(
				KIND.Objective,
				objective.name(node),
				if objective.carried then node else nil,
				nil,
				objective.wide
			)
		end
	end

	local friend = friendOf(node)
	if friend then
		local state = Attributes.get(friend, PA.State, STATE.Healthy)
		local inTrouble = state == STATE.Incapacitated or state == STATE.LedgeHanging or state == STATE.Pinned
		return described(
			if inTrouble then KIND.InTrouble else KIND.Teammate,
			string.upper(friend.DisplayName),
			node
		)
	end
	return nil
end

--[[
	What a ping on `hit` is.

	`friendOf` answers whose body an instance is, for a player on the pinger's
	own side, and nil for everything else. It is the caller's because only the
	server knows whose a dead survivor's body is, and because in Versus somebody
	on the other side must never be put a name to.

	A player's own game asks as well, to find something worth pinging beside the
	crosshair (CalloutController). It never sends what it was told.
]]
function CalloutConfig.describe(hit: Instance?, friendOf: (Instance) -> Player?): Description
	local node = hit
	while node and node ~= Workspace do
		local found = identify(node, friendOf)
		if found then
			return found
		end
		node = node.Parent
	end
	local door = if hit then doorLabel(hit) else nil
	return if door then described(KIND.Door, door, nil, nil, true) else place()
end

--[[ The caption for a ping: "MEDKIT here", "TANK", "Help NICK". ]]
function CalloutConfig.line(kind: string, label: string): string
	local row = CalloutConfig.Kinds[kind] or CalloutConfig.Kinds[KIND.Place]
	return if string.find(row.line, "%s", 1, true) then string.format(row.line, label) else row.line
end

return CalloutConfig
