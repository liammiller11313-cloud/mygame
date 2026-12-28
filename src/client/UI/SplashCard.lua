--!nonstrict
--[[
	SplashCard: the studio's picture as a plain title card, without a torch, a bar or a tip.

	What the game started with until alpha 80, and what it starts with when
	UI/SplashController's LOADING_SCREEN is off. Four beats and nothing else:

	    1  black                      a held breath, so the logo arrives rather
	                                  than being already there when you look
	    2  the mark fades up          slow, from slightly too small
	    3  it BLOOMS on the chime     a fast overshoot and a white flare, on the
	                                  same frame as the sound
	    4  it falls away              and the menu is behind it

	A logo that fades in and fades out is a loading screen. A logo that swells a
	few percent and flares AT THE INSTANT the chime lands is a title card, and the
	difference is entirely that the eye and the ear get the same event.

	Under Reduce Motion the mark fades up at its own size and stays there: no slow
	grow, no swell and no flare. The chime and the beats are unchanged.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UITheme = require(Shared.Config.UITheme)

local UiMotion = require(script.Parent.UiMotion)

--[[ The beats, in seconds. HOLD_BLACK is short but not nothing: the eye needs a
     moment of nothing to register the logo as an arrival rather than as something
     that was already there. ]]
local HOLD_BLACK = 0.45
local FADE_IN = 1.25
local HOLD = 0.35
local BLOOM = 0.45

--[[ The mark starts a touch small and settles at 1, then overshoots on the
     bloom. Both numbers are small on purpose — a logo that zooms is an
     advertisement, one that breathes is a title. ]]
local START_SCALE = 0.86
local BLOOM_SCALE = 1.06

--[[ How wide the mark is drawn, as a fraction of the SHORTER screen edge, so it
     is the same size on a phone held sideways and on an ultrawide. ]]
local MARK_FRACTION = 0.42

local SplashCard = {}
SplashCard.__index = SplashCard

-- All of the beats but the last, one after the other.
SplashCard.Length = HOLD_BLACK + FADE_IN + HOLD + BLOOM

local function tween(instance: Instance, seconds: number, style: Enum.EasingStyle, goal: { [string]: any })
	TweenService:Create(instance, TweenInfo.new(seconds, style, Enum.EasingDirection.Out), goal):Play()
end

function SplashCard.new(parent: GuiObject, image: string)
	local mark = Instance.new("ImageLabel")
	mark.Name = "Mark"
	mark.BackgroundTransparency = 1
	mark.BorderSizePixel = 0
	mark.Image = image
	--[[ Invisible until the sequence raises it. Starting at 0 and tweening down
	     would show one frame of a full-brightness logo on a black screen, which
	     is the one frame the whole fade exists to avoid. ]]
	mark.ImageTransparency = 1
	mark.ScaleType = Enum.ScaleType.Fit
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.Size = UDim2.fromScale(MARK_FRACTION, MARK_FRACTION)
	mark.Parent = parent

	--[[ Square, against the SHORTER edge. Without this the mark is a different
	     size in portrait and landscape, and on a phone that is the difference
	     between filling the screen and being a stamp in the middle of it. ]]
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.DominantAxis = Enum.DominantAxis.Height
	ratio.Parent = mark

	local scale = Instance.new("UIScale")
	scale.Scale = START_SCALE
	scale.Parent = mark

	local flare = Instance.new("Frame")
	flare.Name = "Flare"
	flare.BackgroundColor3 = UITheme.Color.TextPrimary
	flare.BackgroundTransparency = 1
	flare.BorderSizePixel = 0
	flare.Size = UDim2.fromScale(1, 1)
	flare.Parent = parent

	return setmetatable({ mark = mark, scale = scale, flare = flare }, SplashCard)
end

--[[ What the owner of the screen is asked and told: whether the screen is over, that the mark has
     begun to come up, and that this is the frame of the chime. ]]
export type Owner = { over: () -> boolean, shown: () -> (), chime: () -> () }

-- Plays the beats, and returns when they are through or the screen is over.
function SplashCard:play(owner: Owner)
	task.wait(HOLD_BLACK)
	if owner.over() then
		return
	end
	tween(self.mark, FADE_IN, Enum.EasingStyle.Quad, { ImageTransparency = 0 })
	--[[ Under Reduce Motion the mark fades in at its own size rather than
	     growing into it. Set while it is still invisible, so nothing jumps. ]]
	if UiMotion.isReduced() then
		self.scale.Scale = 1
	else
		tween(self.scale, FADE_IN, Enum.EasingStyle.Quad, { Scale = 1 })
	end
	owner.shown()
	task.wait(FADE_IN + HOLD)
	if owner.over() then
		return
	end

	owner.chime()
	if not UiMotion.isReduced() then
		tween(self.scale, BLOOM, Enum.EasingStyle.Back, { Scale = BLOOM_SCALE })
		--[[ A pale sheet punched up and immediately faded. For a moment the mark is
		     the brightest thing that has been on this screen. ]]
		self.flare.BackgroundTransparency = 0.35
		tween(self.flare, BLOOM * 1.6, Enum.EasingStyle.Quad, { BackgroundTransparency = 1 })
	end
	task.wait(BLOOM)
end

function SplashCard:out(seconds: number)
	tween(self.mark, seconds, Enum.EasingStyle.Quad, { ImageTransparency = 1 })
end

function SplashCard:getSolid(): number
	return 1 - self.mark.ImageTransparency
end

return SplashCard
