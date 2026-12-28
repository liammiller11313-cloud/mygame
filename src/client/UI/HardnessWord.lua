--!strict
--[[
	HardnessWord — how hard tonight is, in words, for every screen that says so.

	The vote's own page (UI/DifficultyPage) prints what each of the four pays. Around it the
	word stands small on the screens that were there before: the prepare minute of a round,
	the title of the Campaign's film, the pause sheet, the results and the menu's sheet for
	tonight. They all ask here, so that they cannot come to say it in five ways.

	Two rules are kept here for all of them. In VERSUS and EVERY MAN there is no such thing,
	and nothing is said. And MEDIUM is the game as it is: it is named where somebody asks
	(the pause sheet) and announced nowhere.

	Every number is HardnessConfig's, or the server's. Pure: no state and no Instances.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local HardnessConfig = require(Shared.Config.HardnessConfig)
local Registry = require(Shared.Util.Registry)

type Hardness = HardnessConfig.Hardness

-- Between two facts, as everywhere: a middle dot with room round it.
local DOT = " · "

local HardnessWord = {}

-- Whether a round of this mode has a difficulty at all.
function HardnessWord.asks(mode: any): boolean
	return HardnessConfig.Enabled and typeof(mode) == "string" and HardnessConfig.Modes[mode] == true
end

--[[ What the round that runs now is on, or nil in a mode that has none. Between rounds the
     attribute is still the last one's: whoever asks then has to know that. ]]
function HardnessWord.round(): Hardness?
	if not HardnessWord.asks(Attributes.get(Workspace, Attributes.Game.Mode, "")) then
		return nil
	end
	return HardnessConfig.current()
end

-- One difficulty's name if it is worth announcing, which MEDIUM is not, or "".
function HardnessWord.name(hardness: Hardness?): string
	return if hardness and hardness.id ~= HardnessConfig.Default then hardness.name else ""
end

--[[ `text` with the running round's difficulty after it: PREPARE · HARD. As it was on MEDIUM and
     in a mode that has none. ]]
function HardnessWord.after(text: string): string
	local name = HardnessWord.name(HardnessWord.round())
	return if name ~= "" then text .. DOT .. name else text
end

--[[ `text`, the lobby's mode, for the menu's sheet for tonight: with the running round's difficulty
     after it, or before one with what has just been decided (UI/DifficultyPage). `lobby` is the
     server's word on the lobby. ]]
function HardnessWord.tonight(text: string, lobby: any): string
	if typeof(lobby) ~= "table" or not HardnessWord.asks(lobby.mode) then
		return text
	end
	local name = ""
	if lobby.inProgress == true then
		name = HardnessWord.name(HardnessWord.round())
	elseif lobby.awaitingChoice ~= true then
		local page = Registry.find("DifficultyPage")
		name = HardnessWord.name(if page then HardnessConfig.get(page:getDecided()) else nil)
	end
	return if name ~= "" then text .. DOT .. name else text
end

--[[ What living through it pays beside MEDIUM, or "" where that is the same: SURVIVE: +50% DOLLARS
     AND XP, +15 SCRIP. One that pays less says so in as few words. ]]
function HardnessWord.pays(hardness: Hardness): string
	local medium = HardnessConfig.get(HardnessConfig.Default)
	local plain = if medium then medium.win else 1
	local parts = {}
	local share = math.floor((hardness.win / plain - 1) * 100 + 0.5)
	if share ~= 0 then
		table.insert(
			parts,
			string.format("%s%d%% DOLLARS AND XP", if share > 0 then "+" else "-", math.abs(share))
		)
	end
	local scrip = math.floor(hardness.scrip - (if medium then medium.scrip else 0) + 0.5)
	if scrip ~= 0 then
		table.insert(parts, string.format("%s%d SCRIP", if scrip > 0 then "+" else "-", math.abs(scrip)))
	end
	return if #parts > 0 then "SURVIVE: " .. table.concat(parts, ", ") else ""
end

--[[
	What the server says a round paid for its difficulty, out of RoundPayout or
	ProgressionAwarded: `night = { hardness = id, extra = Dollars or XP, scrip = n }` (Remotes.lua).
	Nil where it says nothing, and for an id this client does not know.
]]
export type Paid = { hardness: Hardness, extra: number, scrip: number }

function HardnessWord.paid(payload: any): Paid?
	local said = if typeof(payload) == "table" then payload.night else nil
	if typeof(said) ~= "table" then
		return nil
	end
	local hardness = HardnessConfig.get(said.hardness)
	if not hardness then
		return nil
	end
	local function number(value: any): number
		local whole = tonumber(value) or 0
		return if whole == whole and math.abs(whole) < 1e9 then math.floor(whole + 0.5) else 0
	end
	return { hardness = hardness, extra = number(said.extra), scrip = number(said.scrip) }
end

-- SURVIVED ON HARD, or ON HARD with nothing before it. As it was where the server said nothing, and on MEDIUM.
function HardnessWord.outcome(outcome: string, paid: Paid?): string
	local name = if paid then HardnessWord.name(paid.hardness) else ""
	if name == "" then
		return outcome
	end
	return (if outcome ~= "" then outcome .. " ON " else "ON ") .. name
end

--[[ And what that came to: HARD +$180, +15 SCRIP. "" where it paid nothing more and nothing less. ]]
function HardnessWord.earned(paid: Paid?): string
	local name = if paid then HardnessWord.name(paid.hardness) else ""
	if not paid or name == "" then
		return ""
	end
	local parts = {}
	if paid.extra ~= 0 then
		table.insert(
			parts,
			(if paid.extra > 0 then "+" else "-") .. EconomyConfig.format(math.abs(paid.extra))
		)
	end
	if paid.scrip > 0 then
		table.insert(parts, string.format("+%d SCRIP", paid.scrip))
	end
	return if #parts > 0 then name .. " " .. table.concat(parts, ", ") else ""
end

return table.freeze(HardnessWord)
