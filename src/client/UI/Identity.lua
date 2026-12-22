--!strict
--[[
	Identity — who somebody is, said the same way on every screen: their name in
	capitals, in their colour, with their number in front when it is asked for.

	The colour and the number are HudController's to answer. It reads the number
	the server gave them (Attributes.Player.Colour) and knows which palette this
	player picked (PLAYER COLORS). This is the asking, once, for everything that
	prints a teammate's name.

	Pure lookups: nothing here is remembered, so a palette switched in the middle
	of a round is right the next time anybody asks.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Registry = require(Shared.Util.Registry)
local UITheme = require(Shared.Config.UITheme)

local Identity = {}

-- The colour that is theirs on the panels, the outlines, the tags and the captions.
function Identity.color(target: Player): Color3
	local hud = Registry.find("HudController")
	if hud and typeof(hud.getSurvivorColor) == "function" then
		local ok, color = pcall(hud.getSurvivorColor, hud, target)
		if ok and typeof(color) == "Color3" then
			return color
		end
	end
	-- No HUD to ask: the same number, in the palette everybody starts on.
	local number = tonumber(target:GetAttribute(Attributes.Player.Colour)) or 0
	return UITheme.getSurvivorColor(math.max(number, 1))
end

-- Their name as it is printed: "NICK", or "2 NICK" with PLAYER COLORS on COLORBLIND.
function Identity.name(target: Player): string
	local name = string.upper(target.DisplayName)
	local hud = Registry.find("HudController")
	if hud and typeof(hud.getSurvivorMark) == "function" then
		local ok, mark = pcall(hud.getSurvivorMark, hud, target)
		if ok and typeof(mark) == "string" then
			return mark .. name
		end
	end
	return name
end

-- Whatever RichText would read as its own, made safe to print.
local function safe(text: string): string
	return (string.gsub(text, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end

-- `text` in `color`, for a label with RichText on.
function Identity.tint(text: string, color: Color3): string
	return string.format(
		'<font color="#%02X%02X%02X">%s</font>',
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5),
		safe(text)
	)
end

-- Their name in their colour, for a label with RichText on.
function Identity.rich(target: Player): string
	return Identity.tint(Identity.name(target), Identity.color(target))
end

--[[ `text` with the `name` in it in `target`'s colour, for a line that has been
     fitted already and may only change colour. ]]
function Identity.within(text: string, name: string, target: Player): string
	local first, last = string.find(text, name, 1, true)
	if not first or not last then
		return safe(text)
	end
	return safe(string.sub(text, 1, first - 1))
		.. Identity.tint(name, Identity.color(target))
		.. safe(string.sub(text, last + 1))
end

--[[ The player a name belongs to, username or display name, whichever way it is
     capitalised: half the game's messages carry one and half the other. ]]
function Identity.named(name: string): Player?
	local wanted = string.upper(name)
	for _, other in Players:GetPlayers() do
		if string.upper(other.Name) == wanted or string.upper(other.DisplayName) == wanted then
			return other
		end
	end
	return nil
end

--[[ The player a line starts with, by display name: "Nick is dead." The longest
     name that fits, because a Nick and a Nick Two can be in the same round.
     `gone` is who has just left the server, for the line that says they have:
     it can arrive after they are out of the list. ]]
function Identity.subject(text: string, gone: { Player }): Player?
	local found: Player? = nil
	local everybody = Players:GetPlayers()
	table.move(gone, 1, #gone, #everybody + 1, everybody)
	for _, other in everybody do
		local name = other.DisplayName
		if string.sub(text, 1, #name + 1) == name .. " " and (found == nil or #name > #found.DisplayName) then
			found = other
		end
	end
	return found
end

return Identity
