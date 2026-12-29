--!nonstrict
--[[
	LessonController — a tip at the moment it matters, and never again after that.

	One card, one tip at a time. A tip comes up when its moment has come AND the player has
	not done the thing within a second or two, and goes when they do it, with a tick. What
	has been done once, told or not, is written down with the player's settings
	(SettingsController's marks) and never mentioned again on any device they have. So
	somebody who knows the game sees next to none of this.

	What each one says is Shared/Config/LessonConfig. When it is due, and what counts as
	having done it, is MOMENTS below, a row for each. Danger ranks over everything about
	hands and puzzles, and takes the card from them.

	Local from end to end: nobody else in the round sees or hears a tip, nothing waits for
	one, and the server is told nothing but the player's own list.

	── WHEN IT IS NOT KNOWN WHAT THEY HAVE BEEN TAUGHT ─────────────────────────
	The list comes out of a data store, which can be late, or never answer. A player who has
	been here for weeks would then be told to walk, in the middle of a fight. So until it
	has answered there are no tips at all, but for somebody who has never finished a round:
	there is nothing they can have been taught. See knows.

	── WHERE ───────────────────────────────────────────────────────────────────
	In the free room under the prompt and over the captions, where the loadout picker stands
	before a round. A phone has none there, and it goes up on the left, between the level bar
	and the health bars. Never over the strip, the crosshair, the prompt or a button. A
	panel, a wave's card, a boss's card, the message wheel or a film puts it away, and what
	is left of its time comes after.

	── WHILE YOU WAIT ──────────────────────────────────────────────────────────
	Dead, with a teammate to watch, there is nothing to teach and nothing to do. Then the same
	card says one of the loading screen's tips (TipConfig), the one about what got the player
	first and another every few seconds. None of them is written down as taught: see whileDead.

	On a touch screen the button it is about glows (TouchController:point), and a tap on the
	card puts it away for good.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CalloutConfig = require(Shared.Config.CalloutConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local LessonConfig = require(Shared.Config.LessonConfig)
local MapConfig = require(Shared.Config.MapConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local TipConfig = require(Shared.Config.TipConfig)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)
local WallyConfig = require(Shared.Config.WallyConfig)

local CalloutWheel = require(script.Parent.CalloutWheel)
local CampaignGuide = require(script.Parent.CampaignGuide)
local Covering = require(script.Parent.Covering)
local Identity = require(script.Parent.Identity)
local KeyCap = require(script.Parent.KeyCap)
local PadGlyph = require(script.Parent.PadGlyph)
local ScaleLayer = require(script.Parent.ScaleLayer)
local Stage = require(script.Parent.Stage)
local TipLine = require(script.Parent.TipLine)
local TopStack = require(script.Parent.TopStack)
local TouchLayout = require(script.Parent.TouchLayout)
local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local LAYOUT = UITheme.Layout
local SHAPE = UITheme.Shape
local GA = Attributes.Game
local IA = Attributes.Infected
local LA = Attributes.Loadout
local PA = Attributes.Player
local ROUND = Enums.RoundState
local SLOT = Enums.Slot
local STATE = Enums.SurvivorState

local TAUGHT = "taught" -- SettingsConfig's row of marks

-- Seconds between two looks at the world.
local EVERY = 0.2
-- How long the store has to answer before a first-timer's tips go ahead without it.
local LATE = 8
-- Further than any legs go between two looks: a spawn, or a door that moves you.
local STRIDE = 12
-- And more than a hand turns the view in one, in degrees: a camera put somewhere else.
local FLICK = 100

-- Studs. Somebody has their hands free with nothing nearer than CALM.
local CALM = 25
-- How far off a special is spoken of when it is seen, and when it is only near.
local SIGHT = 110
local NEAR = 40

local LessonController = {}
local trove = Trove.new()
local player = Players.LocalPlayer

local state = {
	on = true, -- TIPS, in SETTINGS
	cinematic = false,
	hidden = true, -- something else has the player's eyes
	startedAt = 0,
	recordRead = false, -- the service record has been asked what they know already
	sinceLook = 0,

	now = nil :: any, -- the lesson on the card
	who = nil :: any, -- the player or the name in its words
	press = nil :: string?, -- the verb, where the moment decides it
	clock = 0, -- how long it has been up with nothing over it
	lapsed = 0, -- and how long its moment has been over
	left = 0,
	done = false,
	leaving = false,
	shown = 0, -- 0 to 1
	leftAt = -math.huge, -- when the last one was gone, and how pressing it was
	lastRank = 0,
}

-- What they have been taught, and in which turn of SHOW TIPS AGAIN.
local marks: { [string]: boolean } = {}
local again = 0
-- This session's: how often each was up, when last, and how long its moment has been here.
local tried: { [string]: number } = {}
local shownAt: { [string]: number } = {}
local since: { [string]: number } = {}

-- What the player has done so far, for the lessons that count.
local function nothingDone()
	return {
		at = nil :: Vector3?,
		look = nil :: Vector3?,
		walked = 0, -- studs
		ran = 0,
		strolled = 0, -- seconds on the move and not running
		turned = 0, -- degrees
		shots = 0,
		downShots = 0,
		shoved = false, -- with something near enough to feel it
		swapped = false,
		leftTurret = false,
		healed = false,
		resupplied = false,
		pills = "", -- the last item seen in each of two slots
		throwable = "",
		pinned = nil :: Player?, -- the teammate the last tip's worth of trouble was about
	}
end
local deeds = nothingDone()
-- When each verb was last pressed.
local pressed: { [string]: number } = {}

-- ── the round, as this player has it ────────────────────────────────────────

local function attr(name: string, default: any): any
	return Attributes.get(player, name, default)
end

local function ask(controllerName: string, method: string, ...: any): any
	local controller = Registry.find(controllerName)
	if controller and typeof(controller[method]) == "function" then
		local ok, answer = pcall(controller[method], controller, ...)
		return if ok then answer else nil
	end
	return nil
end

local function scheme(): string
	return ask("InputController", "getScheme") or "Desktop"
end

local function rootOf(who: Player): BasePart?
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function justPressed(action: string, seconds: number): boolean
	return os.clock() - (pressed[action] or -math.huge) < seconds
end

local function isUpright(survivor: any): boolean
	return survivor == STATE.Healthy or survivor == STATE.Hurt
end

-- With an item in the hands the pad has USE or THROW and no HEAL (TouchController), so nothing to point at.
local ITEMS = { [SLOT.Health] = true, [SLOT.Pills] = true, [SLOT.Throwable] = true }
local function noHeal(): boolean
	return scheme() == "Touch" and ITEMS[attr(LA.ActiveSlot, "")] == true
end

-- On their feet, and with a survivor's own two hands: not a turret's, not a walrus's.
local function able(): boolean
	return isUpright(attr(PA.State, ""))
		and attr(PA.ManningTurret, false) ~= true
		and attr(PA.IsWalrus, false) ~= true
end

local function mate(test: (Player) -> boolean): Player?
	for _, other in Players:GetPlayers() do
		if other ~= player and ask("LifelineController", "isTeammate", other) ~= false and test(other) then
			return other
		end
	end
	return nil
end

local function isMateUp(other: Player): boolean
	return isUpright(other:GetAttribute(PA.State))
end

local function needsHands(other: Player): boolean
	local survivor = other:GetAttribute(PA.State)
	return survivor == STATE.Incapacitated or survivor == STATE.LedgeHanging
end

-- What is left of them, pills and all.
local function health(): number
	return attr(PA.Health, 100) + attr(PA.TempHealth, 0)
end

--[[ The gun in the player's hands: what it is, and how much is in it and beside it. The
     count is the one on the screen (WeaponController), and a reserve under zero never ends. ]]
local function gun(): (any, number, number)
	local weapon = Registry.find("WeaponController")
	local slot = attr(LA.ActiveSlot, "")
	if not weapon or (slot ~= SLOT.Primary and slot ~= SLOT.Secondary) then
		return nil, 0, 0
	end
	local definition = weapon:getDefinition()
	if not definition or definition.fireMode == "Melee" then
		return nil, 0, 0
	end
	local ammo, reserve = weapon:getAmmo()
	return definition, ammo, reserve
end

-- The key of the other gun, if there is one with anything in it.
local function otherGun(): string?
	if attr(LA.ActiveSlot, "") == SLOT.Primary then
		return if attr(LA.SecondaryId, "") ~= "" then "Slot2" else nil
	end
	local left = attr(LA.PrimaryAmmo, 0) + math.max(attr(LA.PrimaryReserve, 0), 0)
	return if attr(LA.PrimaryId, "") ~= "" and left > 0 then "Slot1" else nil
end

local function crateReady(): boolean
	for _, crate in CollectionService:GetTagged(MapConfig.AmmoCrates.Tag) do
		if crate:GetAttribute(Attributes.Crate.Spent) ~= true and crate:IsDescendantOf(Workspace) then
			return true
		end
	end
	return false
end

-- ── the infected round them ─────────────────────────────────────────────────

--[[ Of those that are after somebody: how near the nearest is and where, how many are close
     enough to shove, and how many a bomb would catch. And of each special not spoken about
     yet, the nearest. One asleep, or that has seen nobody, is no reason to say anything,
     but for the Witch, who is. ]]
local near = {
	awake = math.huge,
	at = nil :: Vector3?,
	close = 0,
	crowd = 0,
	specials = {} :: { [string]: { away: number, at: Vector3 } },
}

local function look(me: Vector3)
	near.awake, near.at, near.close, near.crowd = math.huge, nil, 0, 0
	table.clear(near.specials)
	local folder = Workspace:FindFirstChild("Infected")
	if not folder then
		return
	end
	for _, body in folder:GetChildren() do
		if not body:IsA("Model") or body:GetAttribute(IA.IsDead) == true then
			continue
		end
		local at = body:GetPivot().Position
		local away = (at - me).Magnitude
		local kind = tostring(body:GetAttribute(IA.Kind))
		local hunting = (body:GetAttribute(IA.Target) or "") ~= ""
		if hunting then
			if away < near.awake then
				near.awake, near.at = away, at
			end
			near.close += if away <= 9 then 1 else 0
			near.crowd += if away <= 50 then 1 else 0
		end
		if (hunting or kind == Enums.Infected.Witch) and away <= SIGHT and not marks[kind] then
			local lesson = LessonConfig.get(kind)
			local known = near.specials[kind]
			if lesson and lesson.threat and (not known or away < known.away) then
				near.specials[kind] = { away = away, at = at }
			end
		end
	end
end

-- Whether the player can see that far: on the screen, and nothing solid on the way.
local function sees(at: Vector3): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local _, onScreen = camera:WorldToViewportPoint(at)
	if not onScreen then
		return false
	end
	local bodies: { Instance } = { Workspace:FindFirstChild("Infected") }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(bodies, other.Character)
		end
	end
	return RaycastUtil.hasLineOfSight(camera.CFrame.Position, at, bodies)
end

-- ── the moments ─────────────────────────────────────────────────────────────

--[[
	`now` is whether the thing is what this player should do at this moment, with whoever or
	whatever goes into the words, and the verb where the moment decides it. `wait` is how
	long that goes on before anything is said: long enough for somebody who knows to have
	done it. `did` is whether they have, told or not; a lesson without one is only to be read.
	`lingers` is how long a tip outlasts its moment, where that can come and go in a blink: a
	zombie steps behind a car, and is back.
]]
type Moment = {
	wait: number,
	now: () -> (boolean, any, string?),
	did: (() -> boolean)?,
	lingers: number?,
}

local MOMENTS: { [string]: Moment } = {
	move = {
		wait = 4,
		now = function()
			return able()
		end,
		did = function()
			return deeds.walked >= 10
		end,
	},
	look = {
		wait = 4,
		now = function()
			return able() and deeds.walked >= 10
		end,
		did = function()
			return deeds.turned >= 45
		end,
	},
	sprint = {
		wait = 0,
		now = function()
			local toggles = ask("SettingsController", "get", "toggleSprint") == true
			return able() and deeds.strolled >= 8 and near.awake > NEAR, if toggles then "PRESS" else "HOLD"
		end,
		did = function()
			return attr(PA.IsSprinting, false) == true
		end,
	},
	--[[ Asked of the server's word and of the player's own game, whichever there is. It takes a
	     run-up, and somebody who has stopped to read it has none: so it stands its time. ]]
	slide = {
		wait = 1.5,
		lingers = LessonConfig.Hold,
		now = function()
			return able()
				and deeds.ran >= 150
				and near.awake <= NEAR
				and ask("SlideController", "canSlide") == true
		end,
		did = function()
			return player:GetAttribute((PA :: any)["IsSliding"] or "FL_IsSliding") == true
				or ask("SlideController", "isSliding") == true
		end,
	},
	shoot = {
		wait = 1.5,
		lingers = 2,
		now = function()
			local definition = gun()
			if not definition or not able() or near.awake > 45 or not sees(near.at :: Vector3) then
				return false
			end
			local tap = if scheme() == "Touch" then "TAP" else "PRESS"
			return true, if definition.fireMode == "Auto" then "HOLD" else tap
		end,
		did = function()
			return deeds.shots >= 3
		end,
	},
	shove = {
		wait = 0.8,
		lingers = 2,
		now = function()
			return able() and (near.close >= 2 or near.awake <= 5)
		end,
		did = function()
			return deeds.shoved
		end,
	},
	swap = {
		wait = 0.8,
		now = function()
			local definition, ammo, reserve = gun()
			local other = otherGun()
			return definition ~= nil and able() and ammo <= 0 and reserve == 0 and other ~= nil, nil, other
		end,
		did = function()
			return deeds.swapped
		end,
	},
	reload = {
		wait = 1.5,
		lingers = 1,
		now = function()
			local definition, ammo, reserve = gun()
			return definition ~= nil
				and able()
				and definition.magSize >= 5
				and ammo <= definition.magSize * 0.25
				and reserve ~= 0
				and near.awake > 12
				and ask("WeaponController", "isReloading") ~= true
		end,
		did = function()
			return justPressed("Reload", 1) and ask("WeaponController", "isReloading") == true
		end,
	},
	turret = {
		wait = 5,
		now = function()
			return attr(PA.ManningTurret, false) == true
		end,
		did = function()
			return deeds.leftTurret
		end,
	},
	heal = {
		wait = 1.5,
		lingers = 1,
		now = function()
			return able()
				and not noHeal()
				and health() < 50
				and attr(LA.HealthItemId, "") == Enums.HealthItem.Medkit
				and near.awake > CALM
		end,
		did = function()
			return deeds.healed
		end,
	},
	-- Not with a medkit as well, which is the better of the two, and what the use key takes first.
	pills = {
		wait = 1.5,
		lingers = 1,
		now = function()
			local item = attr(LA.PillItemId, "")
			return able()
				and not noHeal()
				and health() < 45
				and item ~= ""
				and attr(LA.HealthItemId, "") ~= Enums.HealthItem.Medkit
				and near.awake > 15,
				if item == Enums.PillItem.PainPills then "PILLS" else CalloutConfig.itemName(item)
		end,
		did = function()
			return deeds.pills ~= "" and attr(LA.PillItemId, "") == "" and isUpright(attr(PA.State, ""))
		end,
	},
	revive = {
		wait = 1,
		now = function()
			local down = if able()
				then mate(function(other)
					return needsHands(other) and (other:GetAttribute(PA.HelpedBy) or 0) == 0
				end)
				else nil
			return down ~= nil, down
		end,
		did = function()
			return mate(function(other)
				return needsHands(other) and other:GetAttribute(PA.HelpedBy) == player.UserId
			end) ~= nil
		end,
	},
	free = {
		wait = 0.5,
		now = function()
			local held = if able()
				then mate(function(other)
					return other:GetAttribute(PA.State) == STATE.Pinned
				end)
				else nil
			deeds.pinned = held or deeds.pinned
			return held ~= nil, held
		end,
		-- Up again, right behind a shove or a shot of this player's.
		did = function()
			local held = deeds.pinned
			if not held or held:GetAttribute(PA.State) == STATE.Pinned then
				return false
			end
			deeds.pinned = nil
			return isMateUp(held) and (justPressed("Shove", 1.5) or justPressed("Fire", 1.5))
		end,
	},
	down = {
		wait = 1.5,
		now = function()
			return attr(PA.State, "") == STATE.Incapacitated and mate(isMateUp) ~= nil
		end,
		did = function()
			return deeds.downShots >= 2
		end,
	},
	held = {
		wait = 0.3,
		now = function()
			return attr(PA.State, "") == STATE.Pinned and mate(isMateUp) ~= nil
		end,
	},
	ammo = {
		wait = 2,
		lingers = 1,
		now = function()
			local definition, ammo, reserve = gun()
			return definition ~= nil
				and able()
				and reserve >= 0
				and reserve <= definition.magSize
				and ammo + reserve > 0
				and near.awake > CALM
				and crateReady()
		end,
		did = function()
			return deeds.resupplied
		end,
	},
	throw = {
		wait = 1.5,
		lingers = 2,
		now = function()
			local item = attr(LA.ThrowableId, "")
			return able()
				and item ~= ""
				and item ~= Enums.Throwable.Wally
				and near.crowd >= 7
				and near.awake > 12,
				CalloutConfig.itemName(item)
		end,
		did = function()
			return deeds.throwable ~= ""
				and deeds.throwable ~= Enums.Throwable.Wally
				and attr(LA.ThrowableId, "") == ""
				and (justPressed("Throw", 2) or justPressed("Fire", 2) or justPressed("Slot3", 2))
		end,
	},
	wally = {
		wait = 2,
		now = function()
			return able() and attr(LA.ThrowableId, "") == Enums.Throwable.Wally and near.awake > NEAR
		end,
		did = function()
			return deeds.throwable == Enums.Throwable.Wally
				and attr(LA.ThrowableId, "") == ""
				and able()
				and (justPressed("Throw", 2) or justPressed("Fire", 2) or justPressed("Slot3", 2))
		end,
	},
	-- The first time there are any on their back, and nothing is near enough to hurry them.
	boards = {
		wait = 0.5,
		now = function()
			return able() and attr(PA.Boards, 0) > 0 and near.awake > CALM
		end,
	},
	wallyalone = {
		wait = 2,
		now = function()
			local alone, mode = WallyConfig.Alone, Workspace:GetAttribute(GA.Mode)
			return able()
				and WallyConfig.Enabled
				and alone.Enabled
				and attr(LA.ThrowableId, "") == Enums.Throwable.Wally
				and near.awake > NEAR
				and #Players:GetPlayers() == 1
				and (mode == GameModeConfig.Modes.Classic or mode == GameModeConfig.Modes.Campaign)
				and (alone.Times[HardnessConfig.current().id] or 0) > 0
		end,
	},
	ping = {
		wait = 20,
		now = function()
			return able() and deeds.walked >= 400 and near.awake > 80 and mate(isMateUp) ~= nil
		end,
		did = function()
			return justPressed("Ping", 1)
		end,
	},
}

-- The specials. Seen, or so near that it makes no odds.
for _, lesson in LessonConfig.Lessons do
	if lesson.threat and not MOMENTS[lesson.id] then
		MOMENTS[lesson.id] = {
			wait = 0.2,
			now = function()
				local special = near.specials[lesson.id]
				return special ~= nil and (special.away <= NEAR or sees(special.at))
			end,
		}
	end
end

--[[ And a light tower's puzzle, in pictures or in a line, the first time each kind is met: while its first
     step is the thing to do, near enough to have it in front of them, and with nothing in
     their face. The guide knows which step it is, and is asked once a look. ]]
local guide = { at = -math.huge, step = nil :: any }
local STEP = {
	Fuse = "fuse.find",
	Code = "code.find",
	Switches = "switch.find",
	Panel = "panel.fix",
	Fuel = "fuel.find",
	Key = "key.hunt",
	Echo = "echo.fix",
	Dial = "dial.fix",
	Crank = "crank.fix",
}
for kind, id in STEP do
	MOMENTS[kind] = {
		wait = 1,
		now = function()
			if near.awake <= 14 or not able() then
				return false
			end
			if os.clock() - guide.at >= EVERY / 2 then
				guide.at, guide.step = os.clock(), CampaignGuide.read()
			end
			local step = guide.step
			local goal = if step and step.id == id then step.goal else nil
			local root = rootOf(player)
			if goal == nil or not root then
				return false
			end
			local at = CampaignGuide.placeOf(goal)
			return at ~= nil and (at - root.Position).Magnitude <= 90
		end,
	}
end

--[[ What nobody has a record like this without: whoever has killed ten has walked, looked
     and shot, and is not to be shown how for having had a new version put on their tablet.
     Not the fuse's pictures, whose CONNECT is new to everybody, nor the Witch, whom one can
     play for weeks and not meet. ]]
local KNOWN = table.freeze({
	{ stat = "kills", least = 10, lessons = { "move", "look", "shoot" } },
	{ stat = "revives", least = 1, lessons = { "revive" } },
	{
		stat = "specialKills",
		least = 25,
		lessons = { "Hunter", "Jockey", "Charger", "Tongue", "Boomer", "Spitter" },
	},
	{ stat = "campaignWins", least = 1, lessons = { "Code", "Switches", "Panel" } },
})

-- ── what has been taught ────────────────────────────────────────────────────

local function mark(id: string)
	if marks[id] then
		return
	end
	marks[id] = true
	ask("SettingsController", "addMark", TAUGHT, id)
end

-- The service record, once: nothing while it is late, or a blank one stands in for it.
local function readRecord()
	local progress = Registry.find("ProgressionController")
	if state.recordRead or not progress or not progress:isReady() or progress:isDegraded() then
		return
	end
	local record = progress:getLifetime()
	if record.rounds == nil then
		return
	end
	state.recordRead = true
	-- They have asked to be told everything once more.
	if again > 0 then
		return
	end
	for _, known in KNOWN do
		if (record[known.stat] or 0) >= known.least then
			for _, id in known.lessons do
				mark(id)
			end
		end
	end
end

--[[ Whether what this player has been taught is known: the store has said so, or they have
     never finished a round, and there is nothing to know. In Studio there may be no store
     at all, and whoever is testing there wants to see the tips. ]]
function LessonController:knows(): boolean
	if ask("SettingsController", "isKept") == true then
		return true
	end
	if os.clock() - state.startedAt < LATE then
		return false
	end
	local progress = Registry.find("ProgressionController")
	return RunService:IsStudio()
		or (
			progress ~= nil
			and progress:isReady()
			and not progress:isDegraded()
			and progress:getLifetime().rounds == 0
		)
end

-- ── the card ────────────────────────────────────────────────────────────────

--[[ In reference px, for a computer and a tablet and for a phone, which draws everything at
     three quarters: there it is set larger, or the second line is ten points high. ]]
local FULL = table.freeze({ say = 22, why = 16, cap = 42, word = 16 })
local PHONE = table.freeze({ say = 24, why = 18, cap = 46, word = 18 })
local PAD = 12
local GAP = 12
-- A tip while you wait: its type, at most and at least, its rows, and the space over and under it.
local TIP = table.freeze({ most = 18, least = 16, rows = 2, pad = 9 })
-- A picture of a strip: its tile, the drawing in it, the arrow between two, the space over its word.
local STRIP = table.freeze({ tile = 58, picture = 40, arrow = 22, over = 5 })
-- How see-through the card is, how long it takes to come and go, and how far it comes from.
local REST = 0.1
local IN = 0.2
local OUT = 0.16
local FAR = 22
-- A tap is no longer than this, in seconds, and the finger moves no further, in real px.
local TAP_TIME = 0.4
local TAP_SLACK = 12

local gui: ScreenGui
local card: Frame
local ui: any = {}

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "FL_Lesson"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = UITheme.DisplayOrder.Hud + 1
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	trove:add(gui)
	local layer = ScaleLayer.new(gui, "Scaled")

	card = Widgets.frame(layer, "Tip", COLOR.Background, REST)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	ui.edge = Widgets.edge(card, SHAPE.Card, COLOR.AccentBright)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	ui.pop = UiMotion.Punch.new(scale)

	ui.say = Widgets.label(card, "Say", FONT.Heading, FULL.say, COLOR.TextPrimary)
	ui.say.RichText = true
	ui.why = Widgets.label(card, "Why", FONT.Body, FULL.why, COLOR.TextPrimary)
	ui.why.RichText = true
	ui.why.TextWrapped = true
	ui.strip = Widgets.frame(card, "Strip", COLOR.Background, 1)
	ui.strip.Size = UDim2.fromScale(1, 1)
end

-- What fades with the strip, which is made anew for each: { object, property, how it rests }.
local parts: { { any } } = {}

local function part(object: Instance, property: string, rest: number)
	table.insert(parts, { object, property, rest })
end

-- How far in it is, 0 to 1. Written only while that moves.
local function paint(shown: number)
	local clear = 1 - shown
	card.BackgroundTransparency = REST + (1 - REST) * clear
	ui.edge.Transparency = clear
	ui.say.TextTransparency = clear
	ui.why.TextTransparency = 0.12 + 0.88 * clear
	if ui.cap then
		ui.cap:setFade(clear)
	end
	for _, entry in parts do
		if entry[2] == "Glyph" then
			entry[1]:setFade(clear)
		else
			entry[1][entry[2]] = entry[3] + (1 - entry[3]) * clear
		end
	end
end

--[[ The room it has across: the prompt's, and clear of the thumbstick, which comes further in
     than the left column on a small tablet. A phone's ends at the crosshair at its widest,
     where the round-start picker stops as well. ]]
local function across(screen: TouchLayout.Screen): (number, number)
	if screen.short then
		local wide = TouchLayout.loadout(screen, 3, 0, screen.height).width
		return LAYOUT.ScreenMargin, LAYOUT.ScreenMargin + wide
	end
	local left, right = TouchLayout.promptRoom(screen)
	return math.max(left, screen.stickRight + LAYOUT.ElementGap), right
end

--[[ Where the card's middle goes. On a phone it is under whatever cards are down the left, or
     over the second of them where there is no room under it. ]]
local function place()
	local screen = TouchLayout.now()
	local wide, tall = ui.wide, ui.tall
	local left, right = across(screen)
	local top
	if screen.short then
		local foot = ask("OrdersController", "getBottom") or TouchLayout.cardTop(screen)
		top = foot + LAYOUT.ElementGap
		local clues = (player:FindFirstChild("PlayerGui") :: any):FindFirstChild("FL_ClueTracker")
		if clues and clues.Enabled then
			local under = top + (ask("VaultController", "getTrackerHeight") or 0) + LAYOUT.ElementGap
			top = if under + tall <= TouchLayout.columnFloor() - LAYOUT.ElementGap then under else top
		end
		-- A boss's bar ends a few px under its top: it stands lower then, as far as the health bars let it.
		local from = left - screen.width / 2
		if TopStack.covers(from, top - 4, from + wide, top + tall) then
			local lowest = TouchLayout.columnFloor() - LAYOUT.ElementGap - tall
			top = math.max(top, math.min(TopStack.bottom() + LAYOUT.ElementGap, lowest))
		end
	else
		left = math.max(math.min((screen.width - wide) / 2, right - wide), left)
		top = TouchLayout.loadout(screen, 3, 0, 0).top + LAYOUT.ElementGap
		-- With a thumb to keep off, YOU ARE DOWN is in the prompt's place, and taller than a prompt.
		if screen.touch and not isUpright(attr(PA.State, "")) and not state.now.tip then
			top += 46
		end
	end
	ui.x, ui.y = left + wide / 2, top + tall / 2
end

--[[ A light tower's puzzle in pictures, each on its own tile with its word under it, and an
     arrow to the next. The last is the one the others are for, and it is lit. ]]
local function dressStrip(steps: { { string } }, room: number, size: any)
	for _, child in ui.strip:GetChildren() do
		child:Destroy()
	end
	local arrow = STRIP.arrow
	local cell = STRIP.tile
	for _, piece in steps do
		cell = math.max(cell, TouchLayout.textWidth(piece[2], size.word, FONT.Heading) + 4)
	end
	-- On the narrowest phone there is less than that to the crosshair.
	cell = math.floor(math.min(cell, (room - PAD * 2 - arrow * (#steps - 1)) / #steps))
	local tile = math.min(STRIP.tile, cell)
	local x = PAD
	for index, piece in steps do
		local last = index == #steps
		if index > 1 then
			for _, turn in { { -4, 45 }, { 4, -45 } } do
				local bar = Widgets.frame(ui.strip, "Arrow", COLOR.AccentBright, 0)
				bar.AnchorPoint = Vector2.new(0.5, 0.5)
				bar.Position = UDim2.fromOffset(x + arrow / 2, PAD + tile / 2 + turn[1])
				bar.Size = UDim2.fromOffset(13, 4)
				bar.Rotation = turn[2]
				Widgets.round(bar)
				part(bar, "BackgroundTransparency", 0)
			end
			x += arrow
		end
		local box = Widgets.frame(ui.strip, "Step" .. index, COLOR.PanelRaised, 0.2)
		box.Position = UDim2.fromOffset(x + (cell - tile) / 2, PAD)
		box.Size = UDim2.fromOffset(tile, tile)
		local edge = Widgets.edge(box, SHAPE.Tile, if last then COLOR.AccentBright else COLOR.Border)
		part(box, "BackgroundTransparency", 0.2)
		part(edge, "Transparency", edge.Transparency)
		local picture = Widgets.frame(box, "Picture", COLOR.PanelRaised, 1)
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.5)
		picture.Size = UDim2.fromOffset(STRIP.picture, STRIP.picture)
		local glyph = PadGlyph.build(picture, piece[1], STRIP.picture)
		if glyph then
			glyph:setColor(if last then COLOR.AccentBright else COLOR.TextPrimary)
			glyph:setVisible(true)
			part(glyph, "Glyph", 0)
		end
		local word = Widgets.label(ui.strip, "Word" .. index, FONT.Heading, size.word, COLOR.TextPrimary)
		word.Position = UDim2.fromOffset(x, PAD + tile + STRIP.over)
		word.Size = UDim2.fromOffset(cell, size.word + 4)
		word.TextXAlignment = Enum.TextXAlignment.Center
		word.TextSize = TouchLayout.fitText(piece[2], FONT.Heading, cell + 8, size.word, 12)
		word.Text = piece[2]
		part(word, "TextTransparency", 0)
		x += cell
	end
	ui.wide, ui.tall = x + PAD, PAD * 2 + tile + STRIP.over + size.word + 4
end

--[[ A tip for somebody who is dead: one sentence and no key, for there is nothing to press. On a phone
     its place is what is left between the level bar and the health bars, beside the card that says
     whom they watch, so there it is set as small as it has to be to stand in two rows. ]]
local function dressTip(lesson: any)
	local screen = TouchLayout.now()
	local left, right = across(screen)
	local box = if screen.short then ask("SpectateController", "getCardBox") else nil
	if box then
		right = math.min(right, box.left - LAYOUT.ElementGap * 2)
	end
	local widest = right - left - PAD * 2

	table.clear(parts)
	ui.strip.Visible, ui.say.Visible, ui.why.Visible = false, false, true
	if ui.cap then
		ui.cap.frame.Visible = false
	end
	ui.edge.Color = COLOR.Border

	-- They may have put the controller down since.
	lesson.why = TipLine.read(lesson.tip, scheme()) or lesson.why
	local plain = TipConfig.Label .. "  " .. lesson.why
	local size, rows = TIP.most, 1
	while true do
		rows = TouchLayout.textRows(plain, size, FONT.Body, widest)
		if rows <= TIP.rows or size <= TIP.least then
			break
		end
		size -= 1
	end
	-- Between the health bars and the thumb of a phone held upright there is nothing left at all.
	ui.fits = widest > 0 and rows <= TIP.rows
	-- A line drawn at three quarters can come out a hair wider than it measured, and break once more.
	local words = if rows > 1
		then widest
		else math.min(math.ceil(TouchLayout.textWidth(plain, size, FONT.Body) * 1.04) + 2, widest)
	local tall = rows * (size + 3)
	ui.wide, ui.tall = words + PAD * 2, tall + TIP.pad * 2
	ui.why.Text, ui.why.TextSize = TipLine.Word .. "  " .. lesson.why, size
	ui.why.Position, ui.why.Size = UDim2.fromOffset(PAD, TIP.pad), UDim2.fromOffset(words, tall)
	card.Size = UDim2.fromOffset(ui.wide, ui.tall)
	place()
	paint(state.shown)
end

-- What is on the key: a warning's mark, the pad's picture, the verb's key, or words of the lesson's own.
local function signOf(lesson: any, way: any, mode: string): KeyCap.Sign?
	if lesson.threat then
		return { words = "", picture = "Danger", round = true }
	elseif lesson.cap and not way.picture then
		return { words = lesson.cap, picture = nil, round = false }
	end
	-- What the row says for this way of playing comes first: a controller has no button for a slot.
	local action = way.action or state.press or lesson.action
	local other = way.instead or lesson.instead
	return KeyCap.of(action, mode, way.picture or lesson.picture)
		or (if other then KeyCap.of(other, mode) else nil)
end

--[[ The card for the lesson it has, on this screen and with this way of playing: its words,
     its key and how big it comes out. Again whenever either changes under it. ]]
local function dress()
	local lesson = state.now
	if not lesson then
		return
	elseif lesson.tip then
		dressTip(lesson)
		return
	end
	local screen = TouchLayout.now()
	local mode = scheme()
	local size = if screen.short then PHONE else FULL
	local way = (lesson.on and lesson.on[mode]) or {}
	local left, right = across(screen)
	local room = right - left

	table.clear(parts)
	local strip = lesson.strip ~= nil
	ui.strip.Visible, ui.say.Visible, ui.why.Visible = strip, not strip, not strip
	if ui.cap and ui.cap.size ~= size.cap then
		ui.cap.frame:Destroy()
		ui.cap = nil
	end
	ui.cap = ui.cap or KeyCap.new(card, size.cap)
	local tone = if lesson.threat then COLOR.Danger else COLOR.AccentBright
	ui.edge.Color = tone

	if strip then
		ui.cap.frame.Visible = false
		dressStrip(lesson.strip, room, size)
	else
		local sign = signOf(lesson, way, mode)
		local x = PAD
		ui.cap.frame.Visible = sign ~= nil
		ui.cap.frame.Position = UDim2.new(0, PAD, 0.5, 0)
		if sign then
			x += ui.cap:show(sign) + GAP
			if lesson.threat then
				ui.cap:setEdge(COLOR.Danger)
			end
			ui.cap:setDone(state.done)
		end

		local who = state.who
		local person = typeof(who) == "Instance"
		local plain = if person then Identity.name(who) else tostring(who or "")
		local rich = if person then Identity.rich(who) else plain
		local say = way.say or lesson.say
		local why = way.why or lesson.why or ""
		if lesson.alone and not mate(isMateUp) then
			why = lesson.alone
		end
		local function filled(text: string, with: string): string
			return (string.gsub(text, "%%s", (string.gsub(with, "%%", "%%%%"))))
		end
		local plainSay, plainWhy = filled(say, plain), filled(why, plain)

		-- A long name is set smaller, and a long second line on a phone takes two rows.
		local widest = room - x - PAD
		local big = TouchLayout.fitText(plainSay, FONT.Heading, widest, size.say, size.why)
		local rows = if why == "" then 0 else TouchLayout.textRows(plainWhy, size.why, FONT.Body, widest)
		local over = TouchLayout.textWidth(plainSay, big, FONT.Heading)
		local under = if rows > 0 then TouchLayout.textWidth(plainWhy, size.why, FONT.Body) else 0
		-- A line drawn at three quarters can come out a hair wider than it measured.
		local words = math.min(math.ceil(math.max(over, under) * 1.04) + 2, widest)
		local first, second = size.say + 4, rows * (size.why + 3)
		ui.wide = x + words + PAD + 4
		ui.tall = math.max(size.cap, first + second) + PAD * 2
		local top = (ui.tall - first - second) / 2
		ui.say.Text, ui.say.TextSize = filled(say, rich), big
		ui.say.Position, ui.say.Size = UDim2.fromOffset(x, top), UDim2.fromOffset(words, first)
		ui.why.Text, ui.why.TextSize = filled(why, rich), size.why
		ui.why.Position, ui.why.Size = UDim2.fromOffset(x, top + first), UDim2.fromOffset(words, second)
	end
	card.Size = UDim2.fromOffset(ui.wide, ui.tall)
	place()
	paint(state.shown)
end

-- ── while you wait ──────────────────────────────────────────────────────────

--[[ The tips of this death: which, how far, and when the next is due. `diedAt` is nil while the
     player is not dead, and `enough` once they have tapped one away. ]]
local waiting = {
	diedAt = nil :: number?,
	tips = nil :: { TipConfig.Tip }?,
	index = 0,
	nextAt = 0,
	enough = false,
}

-- One of them as this card has it.
local function lessonOf(tip: TipConfig.Tip): any
	local said = TipLine.read(tip, scheme())
	return if said then { id = tip.id, rank = 0, tip = tip, why = said } else nil
end

--[[ Whether the card, where place has just put it, is clear of everything a dead player has on a phone:
     over the health bars and the clue card, and beside or under the card that says whom they
     watch. There is not always that much, and then there is no tip. A larger screen has a
     place for it that nothing else is in. ]]
local function isClear(): boolean
	if not (ui.fits and TouchLayout.now().short) then
		return ui.fits
	end
	local gap = LAYOUT.ElementGap
	local right, bottom = ui.x + ui.wide / 2, ui.y + ui.tall / 2
	if bottom > TouchLayout.columnFloor() - gap then
		return false
	end
	local clues = (player:FindFirstChild("PlayerGui") :: any):FindFirstChild("FL_ClueTracker")
	if clues and clues.Enabled then
		return false
	end
	local box = ask("SpectateController", "getCardBox")
	return box == nil or right + gap <= box.left or ui.y - ui.tall / 2 >= box.bottom + gap
end

-- ── one tip, from its coming to its going ───────────────────────────────────

-- On the pad, the button it is about, until it is pressed or the tip is gone.
local function glow(on: boolean)
	local lesson = state.now
	local way = if lesson and lesson.on then lesson.on.Touch else nil
	local action = if on
			and lesson
			and scheme() == "Touch"
		then (way and way.action) or lesson.action
		else nil
	ask("TouchController", "point", action)
end

local function put(lesson: any, who: any, press: string?)
	state.now, state.who, state.press = lesson, who, press
	state.clock, state.lapsed, state.done, state.leaving, state.shown = 0, 0, false, false, 0
	state.left = if lesson.read and not lesson.strip then LessonConfig.HoldRead else LessonConfig.Hold
	if lesson.tip then
		-- Nothing is being taught, so nothing is counted. It is gone a moment before the next is due.
		state.left = TipConfig.Waiting.Every - OUT - EVERY * 2
		ui.pop:settle()
		dress()
		return
	end
	tried[lesson.id] = (tried[lesson.id] or 0) + 1
	shownAt[lesson.id] = os.clock()
	ui.pop:settle()
	dress()
	glow(true)
	UiSound.play(AudioConfig.UI.PromptAppear)
end

--[[ Done, with a tick, or on its way out without one. Hardly seen, it does not count as
     having been shown; seen as often as it is ever going to be, it is written down as if it
     had been done, or the next evening would begin with the same three. ]]
local function finish(done: boolean)
	local lesson = state.now
	if not lesson or state.leaving or state.done then
		return
	end
	if lesson.tip then
		state.leaving = true
		return
	end
	glow(false)
	if done then
		mark(lesson.id)
		state.done, state.left = true, LessonConfig.DoneHold
		ui.cap:setDone(true)
		ui.pop:kick(1.06)
		UiSound.play(AudioConfig.UI.MenuConfirm)
		return
	end
	if state.clock < LessonConfig.Read then
		tried[lesson.id] -= 1
		shownAt[lesson.id] = nil
	elseif lesson.read or tried[lesson.id] >= LessonConfig.Tries then
		mark(lesson.id)
	end
	state.leaving = true
end

-- Whether anything else has the player's eyes.
local function isCovered(): boolean
	return state.cinematic
		or Covering.anyOpen(true)
		or GuiService.MenuIsOpen
		or UserInputService:GetFocusedTextBox() ~= nil
		or CalloutWheel.isUp()
		or ask("BadgeController", "isUp") == true
		or Stage.goingAt("Focus", 0)
		or Stage.goingAt("Top", 0)
		or ask("LoadoutController", "isPickerOpen") == true
		or ask("AbilityController", "isAiming") == true
		or ask("WaveController", "getCardBand") ~= nil
end

-- Somebody in a round, at their controls, and on the survivors' side of it.
local function isPlaying(): boolean
	local round = Workspace:GetAttribute(GA.RoundState)
	local survivor = attr(PA.State, STATE.Spectating)
	local infected = Workspace:GetAttribute(GA.Mode) == "Versus"
		and player:GetAttribute(PA.VersusRole) == Enums.Team.Infected
	return (round == ROUND.Starting or round == ROUND.InProgress)
		and survivor ~= STATE.Spectating
		and survivor ~= STATE.Dead
		and attr(PA.Idle, false) ~= true
		and not infected
end

--[[ A look at a player who is dead: whether they are to have a tip now, and which. True while the one
     that is up may stay.

     Never in EVERY MAN FOR THEMSELVES, whose dead have a card of their own and no team, and not
     while the death card is up: before it has gone, and again for somebody who is being
     brought back. Nobody has a tip who has nobody to watch: the round is over in a moment. ]]
local function whileDead(): boolean
	local config = TipConfig.Waiting
	local round = Workspace:GetAttribute(GA.RoundState)
	local now = os.clock()
	if attr(PA.State, "") ~= STATE.Dead or round ~= ROUND.InProgress then
		waiting.diedAt = nil
		return false
	elseif not waiting.diedAt then
		waiting.diedAt, waiting.tips, waiting.index, waiting.enough = now, nil, 0, false
		waiting.nextAt = now + config.After
	end
	if
		not (TipConfig.Enabled and config.Enabled and state.on)
		or waiting.enough
		or now < waiting.nextAt and waiting.index == 0
		or Rivals.isOn()
		or attr(PA.VersusRole, "") == Enums.Team.Infected
		or ask("SpectateController", "hasTarget") ~= true
		or ask("OverlayController", "getCardBox") ~= nil
	then
		return false
	end
	if state.now then
		-- What stands below or above it can grow under it.
		return state.now.tip ~= nil and (state.hidden or isClear())
	elseif state.hidden or now < waiting.nextAt then
		return true
	end

	local tips = waiting.tips
		or TipConfig.waiting(
			Random.new(),
			ask("OverlayController", "getKiller"),
			Workspace:GetAttribute(GA.Mode) or ""
		)
	waiting.tips = tips
	for _ = 1, #tips do
		waiting.index += 1
		local lesson = lessonOf(tips[(waiting.index - 1) % #tips + 1])
		if lesson then
			waiting.nextAt = now + config.Every
			put(lesson)
			if isClear() then
				-- Only the first of them is heard.
				if waiting.index == 1 then
					UiSound.play(AudioConfig.UI.PromptAppear)
				end
				break
			end
			state.now = nil
			if ui.fits then
				-- The place is taken for now: this one is the next to be asked for. One that is
				-- too long for the place never fits, and the one after it may.
				waiting.index -= 1
				break
			end
		end
	end
	return true
end

-- What the player has done since the last look, whether or not anything is being taught.
local function watch(root: BasePart?)
	local at = root and root.Position
	if at and deeds.at and able() then
		local gone = Vector3.new(at.X - deeds.at.X, 0, at.Z - deeds.at.Z).Magnitude
		if gone <= STRIDE then
			local running = attr(PA.IsSprinting, false) == true
			deeds.walked += gone
			deeds.ran += if running then gone else 0
			deeds.strolled += if not running and gone > 1 then EVERY else 0
		end
	end
	deeds.at = at
	local camera = Workspace.CurrentCamera
	local way = if camera and at then camera.CFrame.LookVector else nil
	if way and deeds.look and able() then
		local turned = math.deg(math.acos(math.clamp(way:Dot(deeds.look), -1, 1)))
		deeds.turned += if turned <= FLICK then turned else 0
	end
	deeds.look = way
end

local function think()
	local root = rootOf(player)
	watch(root)
	readRecord()
	state.hidden = isCovered()
	if not root or not isPlaying() then
		if not whileDead() then
			finish(false)
		end
		table.clear(since)
		return
	end
	look(root.Position)
	-- On their feet: what was for the wait goes, and the next death begins its own.
	waiting.diedAt = nil
	if state.now and state.now.tip then
		finish(false)
	end

	local mode = scheme()
	local now = os.clock()
	local best, bestWho, bestPress = nil, nil, nil
	for _, lesson in LessonConfig.Lessons :: any do
		local id = lesson.id
		local moment = MOMENTS[id]
		local fits = not lesson.schemes or table.find(lesson.schemes, mode) ~= nil
		if marks[id] or not fits then
			-- They have picked something else up, which this one has nothing to say about.
			if state.now == lesson and not fits then
				finish(false)
			elseif state.now == lesson and id == "held" and not moment.now() then
				-- HOLD ON is over with the hold: free again, it was untrue for seconds.
				finish(false)
			end
			continue
		end
		if moment.did and moment.did() then
			if state.now == lesson then
				finish(true)
			else
				mark(id)
			end
			continue
		end
		local here, who, press = moment.now()
		since[id] = if here and not state.hidden then (since[id] or 0) + EVERY else 0
		if state.now == lesson then
			-- The moment is over and nothing was done about it. What is only read stays to be read.
			state.lapsed = if here or (lesson.read and id ~= "held") then 0 else state.lapsed + EVERY
			if state.lapsed > (moment.lingers or 0) then
				finish(false)
			end
		elseif
			here
			and since[id] > moment.wait
			and (tried[id] or 0) < LessonConfig.Tries
			and now - (shownAt[id] or -math.huge) >= LessonConfig.Again
			and (not best or lesson.rank > best.rank)
		then
			best, bestWho, bestPress = lesson, who, press
		end
	end
	-- What this was the last look at, for the lessons that are done when something is gone.
	deeds.pills, deeds.throwable = attr(LA.PillItemId, ""), attr(LA.ThrowableId, "")

	if not best or state.hidden or not state.on or not LessonController:knows() then
		return
	end
	if not state.now then
		local gap = if best.rank > state.lastRank then LessonConfig.GapUrgent else LessonConfig.Gap
		if now - state.leftAt >= gap then
			put(best, bestWho, bestPress)
		end
	elseif best.rank > state.now.rank + LessonConfig.GivesWay then
		finish(false)
	end
end

local function step(dt: number)
	state.sinceLook += dt
	if state.sinceLook >= EVERY then
		state.sinceLook = 0
		think()
		if state.now then
			place()
		end
	end
	local lesson = state.now
	if not lesson then
		return
	end
	if not state.hidden and not state.leaving then
		state.clock += dt
		state.left -= dt
		if lesson.read and state.clock >= LessonConfig.Read then
			mark(lesson.id)
		end
		if state.left <= 0 then
			if state.done then
				state.leaving = true
			else
				finish(false)
			end
		end
	end

	local goal = if state.leaving or state.hidden then 0 else 1
	local before = state.shown
	state.shown = math.clamp(before + (if goal == 1 then dt / IN else -dt / OUT), 0, 1)
	if state.leaving and state.shown <= 0 then
		state.now, state.leaving = nil, false
		state.leftAt, state.lastRank = os.clock(), lesson.rank
		gui.Enabled = false
		return
	end
	gui.Enabled = state.shown > 0
	if state.shown ~= before then
		paint(state.shown)
	end
	ui.pop:step(dt)
	-- In from its own side, a short way, and out the same. Under Reduce Motion it only fades.
	local eased = 1 - (1 - state.shown) ^ 3
	local far = if UiMotion.isReduced() then 0 else (1 - eased) * FAR
	card.Position = if TouchLayout.now().short
		then UDim2.fromOffset(ui.x - far, ui.y)
		else UDim2.fromOffset(ui.x, ui.y + far)
end

-- ── what the player did, as it happens ──────────────────────────────────────

local HEARD = { "Fire", "Reload", "Shove", "Throw", "Ping", "Jump", "Slot3" }

local function listen()
	local input = Registry.find("InputController")
	if input then
		for _, action in HEARD do
			trove:add(input:onBegan(action):connect(function()
				pressed[action] = os.clock()
				-- Asked now: by the next look the zombie is on its back and the turret empty.
				if action == "Shove" and near.awake <= 14 then
					deeds.shoved = true
				elseif action == "Jump" and attr(PA.ManningTurret, false) == true then
					deeds.leftTurret = true
				end
			end))
		end
		-- From one gun to the other by hand. What the server hands back by itself is no press.
		trove:add(input.slotAsked:connect(function(slot: string)
			local from = attr(LA.ActiveSlot, "")
			local guns = (slot == SLOT.Primary or slot == SLOT.Secondary)
				and (from == SLOT.Primary or from == SLOT.Secondary)
			if guns and slot ~= from then
				deeds.swapped = true
			end
		end))
	end

	--[[ Shots by the count on the gun and not by the presses: a trigger held down is one press
	     and thirty of them. And a reserve that goes up has come out of a crate. ]]
	local weapon = Registry.find("WeaponController")
	if weapon then
		local id, ammo, reserve = weapon:getWeaponId(), weapon:getAmmo()
		trove:add(weapon.ammoChanged:connect(function(newAmmo: number, newReserve: number)
			local newId = weapon:getWeaponId()
			if newId == id then
				local spent = math.max(ammo - newAmmo, 0)
				deeds.shots += spent
				if attr(PA.State, "") == STATE.Incapacitated then
					deeds.downShots += spent
				end
				if newReserve > reserve and reserve >= 0 then
					deeds.resupplied = true
				end
			end
			id, ammo, reserve = newId, newAmmo, newReserve
		end))
	end

	-- Their own medkit, begun. The one hold that is said to somebody by itself.
	trove:connect(Remotes.Event.InteractPromptChanged.OnClientEvent, function(payload: any)
		if typeof(payload) == "table" and payload.visible and payload.verb == "Healing" then
			deeds.healed = true
		end
	end)
end

--[[ A tap on it says that it was read. The card does not keep the touch to itself: a thumb
     that comes down on it to walk or to look round does that, and is no tap. ]]
local function hearTaps()
	local touch: InputObject? = nil
	local lesson, from, at = nil :: any, Vector3.zero, 0
	trove:connect(card.InputBegan, function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			touch, lesson, from, at = input, state.now, input.Position, os.clock()
		end
	end)
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		if input ~= touch then
			return
		end
		touch = nil
		local still = (input.Position - from).Magnitude <= TAP_SLACK and os.clock() - at <= TAP_TIME
		if still and lesson and lesson == state.now and not state.done then
			if lesson.tip then
				waiting.enough = true
			else
				mark(lesson.id)
			end
			finish(false)
		end
	end)
end

-- ── public API ──────────────────────────────────────────────────────────────

-- TIPS, in SETTINGS. Off, what the player does is still written down.
function LessonController:setEnabled(value: boolean)
	state.on = value == true
	if not state.on then
		finish(false)
	end
end

function LessonController:setCinematic(value: boolean)
	state.cinematic = value == true
	state.hidden = state.hidden or state.cinematic
end

--[[ SHOW TIPS AGAIN: everything may be told once more, the page at the ready gate with it,
     and TIPS is on whatever it was. ]]
function LessonController:again()
	finish(false)
	table.clear(tried)
	table.clear(shownAt)
	table.clear(since)
	deeds = nothingDone()
	ask("SettingsController", "clearMarks", TAUGHT)
	ask("SettingsController", "set", "tips", true)
	-- And the way round the menu, the next time the menu is up.
	ask("TourController", "again")
end

-- Whether a tip is on the screen. The mark in the world keeps clear of it on a phone.
function LessonController:isUp(): boolean
	return gui ~= nil and gui.Enabled
end

--[[ Whether a badge's card has to wait for how to walk, to look round or to shoot, which somebody has never done and
     never been told. The first two count their seconds in the prep: a card that took the place now would have them
     begin again, and a first round's prep is eight seconds. The third is theirs once the wave is on. ]]
function LessonController:isHandsNext(): boolean
	if not state.on or state.now or not LessonController:knows() then
		return false
	end
	for _, id in { "move", "look" } do
		local so = since[id] or 0
		if so > 0 and so <= MOMENTS[id].wait + EVERY * 2 and not marks[id] and (tried[id] or 0) == 0 then
			return true
		end
	end
	return Workspace:GetAttribute(GA.RoundState) == ROUND.InProgress
		and not marks.shoot
		and (tried.shoot or 0) == 0
end

--[[ Where the card is while one is up (left, top, right, bottom), in reference pixels from
     the middle of the screen, or nothing. Its place at rest, from the moment it starts to
     come in until it starts to go. The objective's arrow keeps off it. ]]
function LessonController:getRect(): (number?, number?, number?, number?)
	if not state.now or state.hidden or state.leaving then
		return nil, nil, nil, nil
	end
	local screen = TouchLayout.now()
	local x, y = ui.x - screen.width / 2, ui.y - screen.height / 2
	return x - ui.wide / 2, y - ui.tall / 2, x + ui.wide / 2, y + ui.tall / 2
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function LessonController:init()
	build()
end

function LessonController:start()
	state.startedAt = os.clock()

	local settings = Registry.find("SettingsController")
	if settings then
		marks, again = settings:getMarks(TAUGHT)
		trove:add(settings.changed:connect(function(key: string)
			if key ~= TAUGHT then
				return
			end
			local before = marks
			marks, again = settings:getMarks(TAUGHT)
			-- The store has answered, and this one was taught long ago.
			local lesson = state.now
			if lesson and marks[lesson.id] and not before[lesson.id] then
				finish(false)
			end
		end))
	end

	listen()
	hearTaps()
	trove:add(TouchLayout.onChanged(function()
		glow(true)
		dress()
	end))
	trove:connect(RunService.RenderStepped, step)
end

function LessonController:destroy()
	trove:destroy()
end

Registry.register("LessonController", LessonController)

return LessonController
