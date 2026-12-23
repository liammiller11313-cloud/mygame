--!strict
--[[
	RivalsKit — what more than one screen of EVERY MAN FOR THEMSELVES asks: how many lives
	somebody has, the dots that say so, and what the clock at the top is counting to.

	A life is a round dot: full while there is one, an empty ring where one was, so that it
	reads without its colour. The same dots stand in the card before the fight, beside every
	name in the list and in your own health panel.

	Nothing is counted here. Lives are SurvivorService's ledger (FL_Deaths, FL_Eliminated), and
	the light's hours are the server's stamp and EveryManConfig's own steps.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EveryManConfig = require(Shared.Config.EveryManConfig)
local GameConfig = require(Shared.Config.GameConfig)
local Rivals = require(Shared.Util.Rivals)
local UITheme = require(Shared.Config.UITheme)

local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local GA = Attributes.Game
local PA = Attributes.Player

local RivalsKit = {}

RivalsKit.Lives = GameConfig.Survivor.DeathsPerRound

-- The card before the fight, in reference px: WaveController keeps the strip under it.
RivalsKit.CardWidth = 440
RivalsKit.CardHeight = 76

local DOT = 9
local DOT_GAP = 5
RivalsKit.DotsWidth = RivalsKit.Lives * DOT + (RivalsKit.Lives - 1) * DOT_GAP

-- HOW TO PLAY's three cards in this mode (BriefController): LessonConfig.Waves is about a team.
RivalsKit.HowTo = table.freeze({
	{
		picture = "Shoot",
		say = "LAST ONE STANDING WINS",
		why = "ZOMBIES AND PLAYERS ARE AFTER YOU",
	},
	{
		picture = "Heal",
		say = string.format("YOU HAVE %d LIVES", RivalsKit.Lives),
		why = "WITH NONE LEFT, YOU ARE OUT",
	},
	{
		picture = "LightTower",
		say = "STAY IN THE LIGHT",
		why = "IT CLOSES IN, AND THE DARK HURTS",
	},
})

-- ── who and how many ────────────────────────────────────────────────────────

--[[ The lives somebody has left. From the last stage on a death is final, whatever is in the
     ledger: then it is one for everybody who is still in. ]]
function RivalsKit.livesOf(target: Player): number
	if (tonumber(target:GetAttribute(PA.Place)) or 0) > 0 or target:GetAttribute(PA.Eliminated) == true then
		return 0
	end
	local left = math.max(RivalsKit.Lives - (tonumber(target:GetAttribute(PA.Deaths)) or 0), 0)
	return if Workspace:GetAttribute(GA.LightLast) == true then math.min(left, 1) else left
end

-- Dead, with a life left, and on the way back.
function RivalsKit.isWaiting(target: Player): boolean
	return Rivals.isOn() and (tonumber(target:GetAttribute(PA.BackAt)) or 0) > 0
end

-- The seconds until they are back, never under 1 while they are not.
function RivalsKit.backIn(target: Player): number
	local at = tonumber(target:GetAttribute(PA.BackAt)) or 0
	return math.max(math.ceil(at - Workspace:GetServerTimeNow()), 1)
end

-- ── the dots ────────────────────────────────────────────────────────────────

export type Dots = {
	frame: Frame,
	set: (lit: number, color: Color3) -> (),
	fade: (transparency: number) -> (),
}

function RivalsKit.dots(parent: Instance, name: string): Dots
	local holder = Widgets.frame(parent, name, COLOR.Panel, 1)
	holder.Size = UDim2.fromOffset(RivalsKit.DotsWidth, DOT)
	local fills: { Frame } = {}
	local rims: { UIStroke } = {}
	for index = 1, RivalsKit.Lives do
		local dot = Widgets.frame(holder, "Dot", COLOR.Accent, 0)
		-- The ring is outside a frame's edge: this much smaller, a dot and a ring are one size.
		dot.Size = UDim2.fromOffset(DOT - 3, DOT - 3)
		dot.Position = UDim2.fromOffset((index - 1) * (DOT + DOT_GAP) + 1.5, 1.5)
		Widgets.round(dot)
		local rim = Widgets.stroke(dot, COLOR.Accent, 1.5)
		fills[index], rims[index] = dot, rim
	end
	local shown, tone, clear = -1, COLOR.Accent, 0
	local function paint()
		for index, dot in fills do
			local lit = index <= shown
			local color = if lit then tone else COLOR.TextDim
			dot.BackgroundColor3 = color
			dot.BackgroundTransparency = if lit then clear else 1
			rims[index].Color = color
			rims[index].Transparency = clear
		end
	end
	return {
		frame = holder,
		set = function(lit: number, color: Color3)
			if lit ~= shown or color ~= tone then
				shown, tone = lit, color
				paint()
			end
		end,
		fade = function(transparency: number)
			if transparency ~= clear then
				clear = transparency
				paint()
			end
		end,
	}
end

-- ── the clock ───────────────────────────────────────────────────────────────

--[[ What the clock at the top counts to, and its seconds: the light, which is what everybody
     has to plan by. While it stands still, when it moves next; while it moves, when it stops. The
     steps are EveryManConfig's, from the moment the server says the first one starts (FL_LightAt). ]]
function RivalsKit.clock(now: number, roundEndsAt: number): (string, number, Color3)
	local at = tonumber(Workspace:GetAttribute(GA.LightAt)) or 0
	if at <= 0 then
		return "LAST ONE STANDING", math.max(roundEndsAt - now, 0), COLOR.TextSecondary
	end
	for _, step in EveryManConfig.Light.Steps do
		if now < at + step.at then
			return "LIGHT CLOSES IN", at + step.at - now, COLOR.TextSecondary
		elseif now < at + step.at + step.over then
			return "LIGHT IS CLOSING", at + step.at + step.over - now, COLOR.Accent
		end
	end
	return "NO LIGHT LEFT", math.max(roundEndsAt - now, 0), COLOR.Danger
end

-- Under the clock. "" before the server has counted.
function RivalsKit.stillIn(): string
	local left = tonumber(Workspace:GetAttribute(GA.RivalsLeft)) or 0
	return if left > 0 then string.format("%d STILL IN", left) else ""
end

return RivalsKit
