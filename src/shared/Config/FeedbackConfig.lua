--!strict
--[[
	FeedbackConfig — HOW WAS THAT ROUND?: three faces after some of a player's first rounds, a line of text for whoever
	wants to write one, and TELL SPACECASE201 for everybody at any time.

	What is kept is a face, a line and where they were (mode, map, difficulty, wave). No name, no UserId and no time
	finer than the day, so that there is nothing of anybody's in it. Only the owners of the game can read it, inside the
	game (GameConfig.isOwner), and nobody is ever answered: it is no chat.
]]

local FeedbackConfig = {}

FeedbackConfig.Enabled = true

-- Asked after their first, their fourth and their twelfth finished round, and then never again.
FeedbackConfig.AskAfter = table.freeze({ 1, 4, 12 })
-- The marks in SettingsController's memory that it was asked. SHOW TIPS AGAIN leaves them alone.
FeedbackConfig.Mark = "felt"

FeedbackConfig.Faces = table.freeze({ "GOOD", "OK", "BAD" })

FeedbackConfig.Letters = 160
FeedbackConfig.Bytes = 640
-- One text a minute is Roblox's own rule for what a player writes; it is shared with a gun's name.
FeedbackConfig.TextEvery = 60
FeedbackConfig.TextsADay = 3
-- More than this share of it filtered away, and nothing of it is kept.
FeedbackConfig.MostFiltered = 0.5

FeedbackConfig.Store = "FL_Feedback_v1"
-- So many servers can write into the same day at once.
FeedbackConfig.Shards = 8
FeedbackConfig.WriteEvery = 60
FeedbackConfig.NotesKept = 100
FeedbackConfig.DaysBack = 60

return table.freeze(FeedbackConfig)
