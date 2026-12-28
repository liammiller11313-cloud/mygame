--!strict
--[[
	TipLine: one of TipConfig's sentences as whoever is reading would read it.

	Three places show them: the loading screen (UI/SplashFoot), the card a dead player reads
	while they wait (UI/LessonController), and HOLD ON, between two servers (MainMenuController).
	Each names the key a thing is on at this moment, and none knows what any verb ships on.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Registry = require(Shared.Util.Registry)
local TipConfig = require(Shared.Config.TipConfig)
local UITheme = require(Shared.Config.UITheme)

local KeyCap = require(script.Parent.KeyCap)

local INK = UITheme.Color.AccentBright

local TipLine = {}

-- TIP, in the orange of the loading screen's, for a label with RichText.
TipLine.Word = string.format(
	'<font color="rgb(%d,%d,%d)">%s</font>',
	math.round(INK.R * 255),
	math.round(INK.G * 255),
	math.round(INK.B * 255),
	TipConfig.Label
)

-- For a label with RichText, or nil when the tip is not for somebody playing with `scheme`.
function TipLine.read(tip: TipConfig.Tip, scheme: string): string?
	local key = if tip.action and scheme ~= "Touch" then KeyCap.words(tip.action, scheme) else ""
	--[[ What is pushed in is called PRESS WHEEL on a cap. In a sentence that says press already it is
	     the MOUSE WHEEL: there is nothing round the word to say which wheel. ]]
	key = string.gsub(string.gsub(key, "^PRESS WHEEL$", "the MOUSE WHEEL"), "^PRESS ", "the ")
	local said = TipConfig.read(tip, scheme, key)
	if not said then
		return nil
	end
	-- A key may be one of the three signs RichText reads as its own.
	return (string.gsub(string.gsub(string.gsub(said, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

--[[ One for the wait between two servers, or "" when there is to be none. Said in full at once: the
     screen is up for as long as Roblox takes, and nothing on it moves. ]]
function TipLine.forTheWay(): string
	if not TipConfig.Enabled or not TipConfig.Waiting.HoldOn then
		return ""
	end
	local input = Registry.find("InputController")
	local scheme = if input and typeof(input.getScheme) == "function" then input:getScheme() else "Desktop"
	for _, tip in TipConfig.order(Random.new(), #TipConfig.First, nil) do
		local said = TipLine.read(tip, scheme)
		if said then
			return TipLine.Word .. "   " .. said
		end
	end
	return ""
end

return TipLine
