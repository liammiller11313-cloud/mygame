--!nonstrict
--[[
	Buses — the six groups every sound plays through, and what turns each one.

	SETTINGS has four volumes and SoundService has six groups. This is where the
	one becomes the other:

	  FL_Master         MASTER x SOUND EFFECTS. This client's own sounds: the
	                    interface, your gun, the title's chime, the helicopter.
	                    MainMenuController makes it and holds it, and puts in it
	                    any Sound that turns up under SoundService without a group.
	  FL_MusicBus       MASTER. The round's cues, and a map's own track. MUSIC is
	                    not here: MusicController multiplies it into each of them.
	  FL_AmbienceBus    MASTER x AMBIENCE. The quiet bed between waves, rain, and
	                    what is heard outside the main menu.
	  FL_BenchBus       MASTER. The music of the gunsmith's bench, with MUSIC multiplied
	                    in as above. It has a group to itself because most people sit
	                    there from the menu: see BEHIND THE MENU.
	  FL_World          MASTER x SOUND EFFECTS. Everything the server plays, and the
	                    two things out in the world that this client plays for
	                    itself: a teammate's gun, and everybody's footsteps.
	  FL_WorldAmbience  MASTER x AMBIENCE. What the server plays to make a place,
	                    and the sounds a builder left on a map's parts.

	Which sound counts as which is AudioConfig's to say, by `bus` on its row.

	── TWO OF THEM ARE THE SERVER'S ────────────────────────────────────────────
	A Sound the server makes can only name a group the server can see, so
	AudioService makes those two. It writes their Volume once, as it makes them,
	and never again, and that is what lets each client write its own over it:
	what is set here stays on this device.

	── AT THE DEFAULTS NOTHING MOVES ───────────────────────────────────────────
	No slider reached the server's sounds before these groups, so they were mixed
	without MASTER on them, and this client's own were mixed with it. Each half
	starts from where it was mixed (AudioConfig.Mix.MasterDefault says how), so
	the default settings are the balance the game was made at, and from there
	MASTER moves both halves together.

	── BEHIND THE MENU ─────────────────────────────────────────────────────────
	Somebody who leaves a round, or arrives in the middle of one, sits in the main
	menu while their camera follows a teammate behind it, and a sound is heard
	from the camera. So they had the whole of somebody else's fight at full volume
	over a screen they were trying to read. The world's two groups are turned down
	to BEHIND_MENU for as long as that is so, and the round's music with them: its
	drums and its boss theme are the same fight. Not to nothing: a fight going on
	outside is worth hearing about from the screen that has the way into it. The
	bench's music is theirs and nobody's fight, and stays as loud as it is.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local GROUPS = AudioConfig.Groups
local TRIM = AudioConfig.Mix.MasterVolume
local MASTER_DEFAULT = AudioConfig.Mix.MasterDefault

local BEHIND_MENU = 0.1

local player = Players.LocalPlayer

local Buses = {}

local trove = Trove.new()

--[[ The player's own volumes, each 0-1. SettingsController pushes them in its
     start(), and until it has, these are its defaults. ]]
local level = { master = MASTER_DEFAULT, effects = 1, ambience = 1 }
local menuOpen = false
-- The film before a Campaign round is on (Effects/IntroController): the round is not to be heard under it.
local filmOn = false
--[[ Whether the round's music is turned down as well. It goes with the rest while the
     round runs, and how the round ends is then heard the way the round was: faintly
     by somebody who had left it, and in full by somebody who was in it, for whom the
     menu comes up while the cue that ended their round is still playing. ]]
local musicQuiet = false

local function find(name: string): SoundGroup?
	local group = SoundService:FindFirstChild(name)
	return if group and group:IsA("SoundGroup") then group else nil
end

--[[ Whether this player is in the menu with somebody else's round going on
     behind it. The body is asked about rather than the survivor state, for the
     reason SpectateController gives: in Versus a dead survivor comes back in
     another body, and is playing whatever the state still says. ]]
local function behindMenu(round: string): boolean
	if not menuOpen or round == Enums.RoundState.Lobby then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid == nil or humanoid.Health <= 0
end

local function turn(name: string, volume: number)
	local group = find(name)
	if group then
		group.Volume = volume
	end
end

local function apply()
	local round = Attributes.get(Workspace, Attributes.Game.RoundState, Enums.RoundState.Lobby)
	local behind = behindMenu(round)
	if not behind then
		musicQuiet = false
	elseif round == Enums.RoundState.Starting or round == Enums.RoundState.InProgress then
		musicQuiet = true
	end

	local own = level.master * TRIM
	turn(GROUPS.Music, own * (if filmOn then 0 elseif musicQuiet then BEHIND_MENU else 1))
	turn(GROUPS.Ambience, own * level.ambience)
	turn(GROUPS.Bench, own)

	local world = level.master / MASTER_DEFAULT * (if filmOn then 0 elseif behind then BEHIND_MENU else 1)
	turn(GROUPS.World, world * level.effects)
	turn(GROUPS.WorldAmbience, world * level.ambience)
end

local function fraction(value: any): number
	return if typeof(value) == "number" and value == value then math.clamp(value, 0, 1) else 1
end

-- A group of our own, rather than one the author of a map made for their sounds.
local function isOurs(group: SoundGroup): boolean
	for _, name in GROUPS do
		if group.Name == name then
			return true
		end
	end
	return false
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ MASTER, SOUND EFFECTS and AMBIENCE, each 0-1. SettingsController tells
     FL_Master at the same moment, through the menu that holds it. ]]
function Buses:setLevels(master: number, effects: number, ambience: number)
	level.master = fraction(master)
	level.effects = fraction(effects)
	level.ambience = fraction(ambience)
	apply()
end

--[[ Whether the main menu is on screen, from MainMenuController each time that
     changes. BEHIND THE MENU above is what it is for. ]]
function Buses:setMenuOpen(open: boolean)
	menuOpen = open == true
	apply()
end

--[[ Whether THE LAST QUIET NIGHT has this screen: a living room four thousand studs up, with
     sounds of its own in the two groups that are left. ]]
function Buses:setFilm(on: boolean)
	filmOn = on == true
	apply()
end

--[[
	Puts a Sound this client made in a group, and answers what its Volume has to be
	multiplied by there. `bus` is a key of AudioConfig.Groups.

	Before the Sound has a parent, when it is going under SoundService: the menu
	takes anything that turns up there without a group into FL_Master.

	The answer is the mix's trim for the world's groups, which do not carry it:
	AudioService puts it on every Sound it makes, and one made here to stand
	beside those takes it the same way. It is 1 for the rest, which do. When the
	group is not there, which for FL_Master means the menu could not be built, the
	Sound goes without one and takes the trim by hand.

	A Sound that came with a group of its own keeps it, at its own volume: that is
	the mix of whoever built the map.
]]
function Buses:join(sound: Sound, bus: string): number
	if sound.SoundGroup and not isOurs(sound.SoundGroup) then
		return 1
	end
	local group = find((GROUPS :: any)[bus])
	if not group then
		return TRIM
	end
	sound.SoundGroup = group
	return if bus == "World" or bus == "WorldAmbience" then TRIM else 1
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function Buses:init()
	for _, name in { GROUPS.Music, GROUPS.Ambience, GROUPS.Bench } do
		local group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = SoundService
		trove:add(group)
	end
	-- Straight away, because a new SoundGroup starts at half volume.
	apply()

	-- The server's two are made before anybody can join, so this is for a client
	-- that got here before they did.
	trove:connect(SoundService.ChildAdded, function(child: Instance)
		if child.Name == GROUPS.World or child.Name == GROUPS.WorldAmbience then
			apply()
		end
	end)
end

function Buses:start()
	-- What behindMenu reads, besides the menu itself.
	trove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), apply)
	trove:connect(player:GetAttributeChangedSignal(Attributes.Player.State), apply)
	trove:connect(player.CharacterAdded, function(character: Model)
		-- The event comes before the rig has finished arriving.
		task.spawn(function()
			character:WaitForChild("Humanoid", 10)
			apply()
		end)
	end)
	--[[ LEAVE MATCH writes the state first and takes the body a moment later, so the
	     state was asked about with the body still standing, and the fight stayed at
	     full volume behind the menu. An infected in Versus has the same state before
	     and after. This event comes just before the body goes, so the asking waits
	     until it has. ]]
	trove:connect(player.CharacterRemoving, function()
		task.defer(apply)
	end)
end

function Buses:destroy()
	trove:destroy()
end

Registry.register("Buses", Buses)

return Buses
