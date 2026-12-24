--!strict
--[[
	PinCard: what the screen of somebody who is held by a special says.

	A pin took the controls away and said nothing: the pad went dark, and the one
	word about it was HUNTER, small and red, on your own panel in the corner. What
	somebody wants to know then is what has them, and whether anybody is coming:

	    HUNTER HAS YOU
	    NICK IS 14 M AWAY          the nearest friend on their feet, counting down
	                               as he runs
	    WAITING FOR HELP           with nobody within NEAR
	    HOLD ON                    with nobody left standing at all
	    TAP SHOVE (F) · 6          when the server says that six taps would do it
	                               (Attributes.Player.TearFree), with a bar that
	                               fills as they land

	OverlayController has the card, the one that says YOU ARE DOWN, and asks for the
	words every frame there is somebody held. This file draws nothing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)

local Glyph = require(script.Parent.Glyph)
local Identity = require(script.Parent.Identity)

local PA = Attributes.Player
local STATE = Enums.SurvivorState

-- Studs. A friend further off than this is not on his way in any time that matters.
local NEAR = 120

export type Words = {
	title: string,
	-- The second line as it is drawn, his name in his colour, and as plain words.
	line: string,
	plain: string,
	warning: string,
	-- How much of tearing free is done, 0 to 1.
	share: number,
}

local PinCard = {}

local player = Players.LocalPlayer

local function rootOf(who: Player): BasePart?
	local found = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	return if found and found:IsA("BasePart") then found else nil
end

--[[ The nearest friend on their feet, and how far off. LifelineController says who is one. ]]
local function nearest(): (Player?, number)
	local lifeline = Registry.find("LifelineController")
	local mine = rootOf(player)
	local best: Player?, least = nil, math.huge
	for _, other in if lifeline and mine then Players:GetPlayers() else {} do
		local state = other:GetAttribute(PA.State)
		local root = if state == STATE.Healthy or state == STATE.Hurt then rootOf(other) else nil
		if root and mine and lifeline:isTeammate(other) then
			local gap = (root.Position - mine.Position).Magnitude
			if gap < least then
				best, least = other, gap
			end
		end
	end
	return best, least
end

--[[ SHOVE with the key it is on. A phone has a button that says so, and it is lit. ]]
local function shove(left: number): string
	local input = Registry.find("InputController")
	local scheme = if input then input:getScheme() else "Touch"
	local key = if scheme == "Touch" then "" else Glyph.spelled(Glyph.forAction("Shove", scheme, input))
	return string.format("TAP SHOVE%s · %d", if key ~= "" then " (" .. key .. ")" else "", left)
end

-- Whether two answers would look the same.
function PinCard.same(a: Words?, b: Words?): boolean
	if not a or not b then
		return a == b
	end
	return a.title == b.title and a.line == b.line and a.warning == b.warning and a.share == b.share
end

--[[ What to say, or nil while nothing has hold of this player. ]]
function PinCard.read(): Words?
	if player:GetAttribute(PA.State) ~= STATE.Pinned then
		return nil
	end
	local kind = Attributes.get(player, PA.PinnedBy, "")
	local definition = InfectedConfig.get(kind)
	local friend, gap = nearest()
	local line, plain = "WAITING FOR HELP", "WAITING FOR HELP"
	if friend and gap <= NEAR then
		local rest = string.format(" IS %d M AWAY", math.floor(gap + 0.5))
		line, plain = Identity.rich(friend) .. rest, Identity.name(friend) .. rest
	elseif not friend then
		line, plain = "HOLD ON", "HOLD ON"
	end
	local left = Attributes.get(player, PA.TearFree, 0)
	local taps = GameConfig.Survivor.TearFreeTaps
	return {
		title = if definition
			then string.upper(definition.displayName) .. " HAS YOU"
			else "SOMETHING HAS YOU",
		line = line,
		plain = plain,
		warning = if left > 0 then shove(left) else "",
		share = if left > 0 then math.clamp(1 - left / taps, 0, 1) else 0,
	}
end

return PinCard
