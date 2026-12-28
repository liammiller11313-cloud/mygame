--!nonstrict
--[[
	Refusal — how a press that did nothing looks and sounds on this screen.

		Refusal.sound()                 one short low tick, at most twice a second
		Refusal.jolt(piece, stroke?)    the piece shakes its head once, and its edge is red for that long

	The words are the server's, or whoever draws the piece has them. A piece is turned and not moved, because all
	that uses this stands in a list or is placed by somebody else's arithmetic, and a turn is in nobody's way. With
	Reduce Motion on nothing turns and only the edge goes red.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local GameConfig = require(Shared.Config.GameConfig)
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)
local UiSound = require(script.Parent.UiSound)

local EVERY = 0.5
local TURN, SWING, SWINGS = 3, 0.05, 3

local Refusal = {}

local playedAt = -math.huge
local running: { [GuiObject]: number } = setmetatable({}, { __mode = "k" }) :: any

function Refusal.sound()
	if not GameConfig.Interaction.SayWhy then
		return
	end
	local now = os.clock()
	if now - playedAt < EVERY then
		return
	end
	playedAt = now
	UiSound.play(AudioConfig.UI.Refused)
end

--[[ `after` is called when it is over, for a piece whose edge has a color of its own that somebody has to put
     back. A second jolt while one runs begins it anew. ]]
function Refusal.jolt(piece: GuiObject, stroke: UIStroke?, after: (() -> ())?)
	if not GameConfig.Interaction.SayWhy then
		return
	end
	local run = (running[piece] or 0) + 1
	running[piece] = run
	if stroke then
		stroke.Color = UITheme.Color.Danger
		stroke.Transparency = 0
	end
	task.spawn(function()
		for step = 1, SWINGS * 2 do
			local turn = if UiMotion.isReduced() or step == SWINGS * 2
				then 0
				else TURN * (if step % 2 == 1 then 1 else -1) * (1 - step / (SWINGS * 2))
			TweenService:Create(piece, TweenInfo.new(SWING, Enum.EasingStyle.Sine), { Rotation = turn })
				:Play()
			task.wait(SWING)
			if running[piece] ~= run or not piece.Parent then
				return
			end
		end
		piece.Rotation = 0
		running[piece] = nil
		if after then
			after()
		end
	end)
end

return table.freeze(Refusal)
