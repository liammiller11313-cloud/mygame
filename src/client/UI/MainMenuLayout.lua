--!strict
--[[
	MainMenuLayout — the menu's own geometry, in one frozen table.

	Split out of MainMenuController, which was at 181 top-level locals against
	Luau's hard limit of 200 per scope. Twenty-eight of them were bare numbers:
	how tall a nav button is, how wide an entry bar, how long a message lives.

	They are here rather than in UITheme.Layout because they are not the game's
	visual language, they are one screen's measurements — nothing outside the
	main menu has an opinion about how wide its PLAY button should be, and
	putting them in the shared theme would invite something to grow one.

	Twenty-eight names became one.
]]

local MainMenuLayout = table.freeze({
	--[[ Not fully opaque: the blurred world stays faintly visible behind the black,
	which is the difference between a menu that sits in front of the game and a
	menu that replaced it. ]]
	MENU_SCRIM = 0.04,
	RESULTS_SCRIM = 0.02,
	BLUR_SIZE = 26,
	BLUR_EPSILON = 0.05,
	-- The left margin every headline, rule and mode card lines up against.
	COLUMN_X = 0.09,
	TITLE_RULE_WIDTH = 300,
	--[[ 128, so the strapline ends inside PLAY: it starts PanelPadding 10 down,
	     under the 84 kept for the word and a gap of 8, and is 17 + 4 tall, which
	     is 123. At 110 it hung 13 below the frame and the brackets. ]]
	PLAY_HEIGHT = 128,
	PLAY_HEIGHT_COMPACT = 64,
	--[[ The word itself. A TextSize is the height of a whole line and Oswald's
	     capitals stand 0.55 of it, so these draw letters 55 and 44 tall; 100 is
	     the most a TextSize can be. The middle of the line hangs PLAY_WORD_AT of
	     the button's height down it and PanelPadding more: 50 down the tall
	     button, over the strapline, and 30 down a phone's, which is its middle. ]]
	PLAY_TEXT = 100,
	PLAY_TEXT_COMPACT = 80,
	PLAY_WORD_AT = 0.3125,
	--[[ PLAY's width, as a share of the screen's: it ends at 0.43, and the
	     right-hand half of the poster is the picture's and the NOW SHOWING
	     sheet's, which starts at 0.60 or further right. ]]
	PLAY_WIDTH = 0.34,
	--[[ On a phone it has 0.44: PLAY is 64 tall there and the word needs the
	     width to stay one obvious target. ]]
	PLAY_WIDTH_COMPACT = 0.44,
	-- The bar down PLAY's left, and how far its type stands in from it.
	ENTRY_BAR_WIDTH = 3,
	ENTRY_TEXT_INSET = 20,

	--[[ THE HEADING ROW, over the mode cards: BACK, SELECT A MODE, and QUICK MATCH,
	     PARTY, JOIN CODE and SERVERS at the right. All of it in reference px. These were
	     a share of the screen while BACK was a line of text in the gap under the
	     title; it is a button now. On a phone the row is as tall as a thumb. ]]
	BACK_HEIGHT = 40,
	BACK_HEIGHT_COMPACT = 56,
	BACK_WIDTH = 96,
	-- Where the row has no room for the word, BACK is its arrow alone.
	BACK_WIDTH_TINY = 56,
	-- Between the row's pieces across, and between it and the cards under it.
	HEADING_GAP = 12,
	HEADING_LABEL_WIDTH = 210,
	--[[ The four buttons' widths, each for its word, and the gap between them;
	     then the same for a row too narrow for those, where JOIN CODE is CODE and
	     QUICK MATCH is QUICK.
	     Which of the two is used is worked out in layoutColumns, from the width
	     there is. ]]
	QUICK_WIDTH = 132,
	PARTY_WIDTH = 84,
	JOIN_WIDTH = 112,
	SERVERS_WIDTH = 100,
	HEADING_BUTTON_GAP = 8,
	QUICK_WIDTH_SHORT = 74,
	PARTY_WIDTH_SHORT = 72,
	JOIN_WIDTH_SHORT = 64,
	SERVERS_WIDTH_SHORT = 88,
	HEADING_BUTTON_GAP_SHORT = 6,

	--[[ THE MODE CARDS, side by side from COLUMN_X, ROW_WIDTH of the screen
	     wide: they end at 0.59 on every screen, short of the NOW SHOWING sheet,
	     which never starts left of 0.60. ROW_GAP is the space between two cards,
	     in reference px, and ROW_GAP_COMPACT the same on a phone, as a share of
	     the width. A card is never wider or taller than CARD_MAX_*: past that it
	     stops reading as a poster and starts reading as a wall. ]]
	ROW_WIDTH = 0.5,
	ROW_GAP = 20,
	ROW_GAP_COMPACT = 0.012,
	CARD_MAX_WIDTH = 320,
	-- Four cards that would each be narrower than this stand two over two instead.
	CARD_LEAST_WIDTH = 160,
	CARD_MAX_HEIGHT = 380,
	--[[ The least any card or heading button may be on its short side under a
	     finger: 56 reference pixels is the project's 42 real ones at the phone's
	     0.75 floor (UITheme.Panel.RowHeightTouch is the same number). A heading
	     button on a tablet is drawn BACK_HEIGHT tall and pressed this tall;
	     scripts/campaign_lobby.py holds every phone's cards and buttons to it. ]]
	ENTRY_TAP_MIN = 56,

	--[[ How often, in seconds, the menu asks whether a panel has opened over it,
	     which is when the lobby clock's chip comes back (UI/LobbyClock.follow).
	     Panels do not say so themselves; a tenth of a second is under the length
	     of one opening. ]]
	CHIP_POLL = 0.1,

	--[[ How long the menu waits for the server to answer a mode request before it
	stops saying SEARCHING. The only slow path is a MemoryStore browse plus a
	teleport attempt; past this something went wrong and silence is the worst
	possible answer. ]]
	PENDING_TIMEOUT = 14,
	MESSAGE_LIFETIME = 9,
	-- The countdown turns orange here. The last ten seconds are the only ones
	-- anybody actually counts, and that is when the number should start shouting.
	COUNTDOWN_URGENT = 10,
	RESULT_ROW_HEIGHT = 30,
	NAME_WIDTH = 0.30,
	STATUS_WIDTH = 0.14,
	--[[ 56, up from 46. These are tap targets and a phone draws the whole menu at
	ScaleLayer's 0.75 floor, so 46 reference pixels was 34.5 real ones against
	the project's 42-pixel standard — the five things a player has to press to
	get anywhere were all under it. Unconditional rather than input-dependent:
	ten pixels is invisible on a desktop and the row would otherwise have to be
	re-laid-out every time somebody picked up a controller. ]]
	NAV_HEIGHT = 56,
	NAV_GAP = 0.015,
	--[[ The hairlines between the nav cells, at rest: half as strong as the
	     row's own rule, so they divide the row into cells rather than boxing
	     each one. UI/MenuIntro brings them up from clear with the row. ]]
	NAV_SEPARATOR = 0.5,
	--[[ The dot on the CAREER cell, square: on a phone, where the sub-line
	     that says DAILY READY is hidden, it says something is waiting. ]]
	CAREER_PIP = 6,
	--[[ Under this many reference px of height the menu is a phone's: see COMPACT
	     LAYOUT in MainMenuController. ]]
	COMPACT_HEIGHT = 620,
})

return MainMenuLayout
