--!strict
--[[
	StairsConfig: the first steps of somebody new, counted, so that it can be seen on which of them people turn back.

	The numbers go to Roblox and nowhere else: Creator Hub, Analytics, Funnel, the tab Onboarding. Roblox draws there how
	many of the people who came in got to each step. How each round ended for everybody is an event of its own, RoundEnd,
	under Custom events. Nothing of it is kept by the game (server/Economy/StairsService).

	── WHAT A STEP IS CALLED ───────────────────────────────────────────────────
	Is what stands under its bar on that page. A step whose name or place is changed starts a new line there, and the days
	before and after cannot be compared any more, so change nothing here without a reason.
]]

local StairsConfig = {}

-- Off, nothing is counted and nothing is sent.
StairsConfig.Enabled = true

StairsConfig.Steps = table.freeze({
	"Came in", -- their profile was read, and it has no finished round
	"Sees the menu", -- the loading screen is gone
	"Pressed PLAY", -- a mode, PLAY NOW, QUICK MATCH or a party's START
	"In the round", -- they have a body (the film may be over it)
	"First wave",
	"First kill",
	"First round over", -- won or lost, and they were still in it
	"Pressed PLAY again",
	"Second round over",
})

-- The event for each player at the end of each round. Its value is the wave it got to.
StairsConfig.RoundEvent = "RoundEnd"

--[[ Somebody who came on another day and finished their first round then has the last two steps still to go. They are
     known by that round being in their history, and by its being finished since this is counted: seconds of universal
     time, 29 December 2026, 15:00. Of a round from before nobody knows the first seven steps. ]]
StairsConfig.Since = 1798556400

return table.freeze(StairsConfig)
