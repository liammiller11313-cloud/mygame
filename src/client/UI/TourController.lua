--!nonstrict
--[[
	TourController: WALLY SHOWS YOU AROUND: a new player and everything outside of a round.

	What to do in a round is taught there (UI/LessonController, UI/BriefController). This is the rest: that
	rounds pay, what the money is for, that a bought gun has to go into the loadout, where the daily
	orders are, how a friend comes in and which mode to press first. By doing: the screen stays the real
	one, all of it goes dark but the one thing that is meant, and that thing can really be pressed. It
	presses nothing for the player and never spends their money. The words and their order are
	Shared/Config/TourConfig, the drawing is UI/TourSpot.

	── WHEN ────────────────────────────────────────────────────────────────────
	By itself only for somebody who has never finished a round and was never offered it, and only once
	that is known (LessonController:knows). Everybody else has TAKE THE TOUR in SETTINGS, and SHOW TIPS AGAIN
	brings it back too. And once more, for one card, back in the menu after a first finished round: what
	that round paid.

	── IT FOLLOWS THE PLAYER ───────────────────────────────────────────────────
	Every frame it asks where the player is: which page of the menu, whether the shop is open, whether
	anything else is. Never where it thinks they ought to be. So whoever presses ahead, closes the shop
	half way or goes back a page is met there, and with anything over the menu that is not part of it
	(a vote, an invitation, SETTINGS, PAUSE, HOLD ON) it is gone at once and back when that is.

	A round that takes the player out of the middle ends it. What was left is offered on the card after that
	round, for the money it was to pay.

	── IT CANNOT LOCK ANYBODY IN ───────────────────────────────────────────────
	It takes nothing away: the input, the cursor and the controller stay with the menu, and all that stands
	in the way of a press is the dark, on one ScreenGui. `letGo` switches that off before anything else it
	does. Every frame of this runs inside a pcall that ends in `letGo`, and a step whose thing is not
	on the screen is passed over after a second.

	── A CONTROLLER ────────────────────────────────────────────────────────────
	The highlight goes to the lit thing where it is to be pressed, and to the card's button where it is only to
	be looked at. It walks between those and nowhere else: a step of the stick that lands in the dark is
	taken to the other of the two. B goes back, as everywhere: out of the shop, off the mode page, and
	along the row one thing back.

	── THE MONEY ───────────────────────────────────────────────────────────────
	EconomyConfig.TourPay, for whoever comes to the end. This says that they have (TourDone); whether that
	is worth anything is the server's to know (ProfileService:payTour), and what it answers is what the last
	card says.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Enums = require(Shared.Enums)
local LessonConfig = require(Shared.Config.LessonConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local TourConfig = require(Shared.Config.TourConfig)
local Trove = require(Shared.Util.Trove)

local Covering = require(script.Parent.Covering)
local GamepadFocus = require(script.Parent.GamepadFocus)
local TouchLayout = require(script.Parent.TouchLayout)
local TourSpot = require(script.Parent.TourSpot)
local UiSound = require(script.Parent.UiSound)
local WayBack = require(script.Parent.WayBack)

local TAUGHT = "taught" -- SettingsConfig's row of marks
local STEPS = TourConfig.Steps
local ROUND = Enums.RoundState
local GA = Attributes.Game

-- Seconds between two looks while there is nothing on the screen.
local EVERY = 0.25
-- The menu has been free this long before anything comes up by itself.
local CALM = 0.8
-- Up this long, it has been seen, whatever the player did about it.
local SEEN = 4
-- How long a step waits for its thing to be on the screen, and the last card for the server.
local MISSING = 1
local ANSWER = 2.5
--[[ A card takes no press for this long after it has come: the second half of a double click is not
     about the next step, nor a press that was on its way to the menu when the first one came up. ]]
local SETTLE = 0.25
-- The last card goes by itself.
local END_STAYS = 7

local TourController = {}
local trove = Trove.new()

local spot: any = nil

--[[ What is going on, or nil. `kind` is "Offer", "Tour", "End", "Paid" or "Ready", and `step` which of
     TourConfig.Steps, by number. `test` is FL_DebugTest's, which writes and pays nothing. ]]
local run: any = nil

local state = {
	frame = nil :: any, -- the one RenderStepped, there only while `run` is
	freeSince = nil :: number?,
	-- Asked for by hand or by the test switch: { kind, test }.
	wanted = nil :: any,
	offered = false, -- by itself, in this session
	pay = nil :: number?, -- what a first round paid, until its card has been seen
	first = nil :: number?, -- and how much of that was for being the first
	owed = false, -- that first round paid nothing: the next one that does is the first
	rest = nil :: any, -- where a round took somebody out of it
	rounds = nil :: number?, -- finished rounds, as it was before this one
	answer = nil :: number?, -- the server's, to TourDone
	broken = false,
	pad = false,
}

-- Calls a method on another controller, or answers nothing where that is missing or fails.
local function ask(name: string, method: string, ...: any): (any, any)
	local controller = Registry.find(name)
	if not controller or typeof(controller[method]) ~= "function" then
		return nil, nil
	end
	local ok, first, second = pcall(controller[method], controller, ...)
	if not ok then
		return nil, nil
	end
	return first, second
end

local function indexOf(id: string): number
	for index, step in STEPS do
		if step.id == id then
			return index
		end
	end
	return 1
end

-- ── where the player is ─────────────────────────────────────────────────────

--[[ The page they can press things on: "Root", "Modes" or "Shop". Nil while anything else has the
     screen. The second answer is whether they have picked a mode and are waiting for it. ]]
local function where(): (string?, boolean)
	local page, picked = ask("MainMenuController", "page")
	if not page or ask("SplashController", "isRunning") == true or ask("MenuParty", "isAsking") == true then
		return nil, false
	end
	for _, name in Covering.Screens do
		if name ~= "ShopController" and ask(name, "isOpen") == true then
			return nil, false
		end
	end
	if ask("CodesController", "isOpen") == true or ask("QuickMatchController", "isSearching") == true then
		return nil, false
	end
	return if ask("ShopController", "isOpen") == true then "Shop" else page, picked == true
end

-- ── what has been told already ──────────────────────────────────────────────

local function marks(): { [string]: boolean }
	return ask("SettingsController", "getMarks", TAUGHT) or {}
end

local function mark(id: string)
	if run and run.test then
		return
	end
	if run then
		run.marked = true
	end
	ask("SettingsController", "addMark", TAUGHT, id)
end

-- How many rounds they have finished, or nil while that is not known for certain.
local function rounds(): number?
	local progress = Registry.find("ProgressionController")
	if not progress or not progress:isReady() or progress:isDegraded() then
		return nil
	end
	return progress:getLifetime().rounds
end

local function isNew(): boolean
	return not state.offered
		and ask("LessonController", "knows") == true
		and rounds() == 0
		and ask("ProfileController", "isReady") == true
		and not marks()[LessonConfig.TourMark]
end

-- Whether the end of it is worth money to this player, as far as this client has been told.
local function pays(): boolean
	return ask("ProfileController", "isReady") == true
		and ask("ProfileController", "isDegraded") ~= true
		and ask("ProfileController", "isTourPaid") ~= true
end

-- ── giving everything back ──────────────────────────────────────────────────

--[[ The dark away, and the controller back to whatever screen is there now. Switched off before
     anything that could fail. ]]
local function aside()
	if not spot or not spot.gui.Enabled then
		return
	end
	local selected = GuiService.SelectedObject
	local mine = selected ~= nil and selected:IsDescendantOf(spot.gui)
	spot.gui.Enabled = false
	pcall(function()
		spot:hide()
		if mine then
			spot:release()
		end
		if ask("ShopController", "isOpen") == true then
			if mine then
				local _, button = ask("ShopController", "spot", "Rack")
				GamepadFocus.capture(button)
			end
		elseif ask("MainMenuController", "isOpen") == true then
			-- Which puts a controller on the button of whatever page is up.
			ask("MainMenuController", "reassertSuppression")
		else
			--[[ The menu went while this was still over it, and leaves a controller alone then: its
			     highlight would stay on a button nobody sees, and eat the D-pad for the whole round. ]]
			local _, button = ask("MainMenuController", "spot", "Play")
			GamepadFocus.release(button)
		end
	end)
end

-- The one way out of all of it, from anywhere and in any state.
local function letGo()
	local was = run
	run = nil
	state.freeSince = nil
	aside()
	if state.frame then
		state.frame:Disconnect()
		state.frame = nil
	end
	if was and was.hears then
		pcall(was.hears.clean, was.hears)
	end
end

local function fail(err: any)
	state.broken = true
	letGo()
	warn("[TourController] the tour is over, the menu is as it was: " .. tostring(err))
end

-- Everything that is done to `run` from outside a frame goes through here as well.
local function safely(what: (...any) -> (), ...: any)
	local ok, err = xpcall(what, debug.traceback, ...)
	if not ok then
		fail(err)
	end
end

-- ── the cards ───────────────────────────────────────────────────────────────

local function hint(): string
	local input = Registry.find("InputController")
	local scheme = if input then input:getScheme() else "Desktop"
	local words = TourConfig.Press[scheme] or TourConfig.Press.Desktop
	return if scheme == "Gamepad" then string.format(words, "A") else words
end

-- One of the shop's own answers, or an empty one.
local function lying(): any
	return ask("ShopController", "lying") or {}
end

--[[ Writes the card for what is going on now and points the light. Called again when the screen or
     the way of playing changes. `run.button` is what a controller presses on the lit thing. ]]
local function draw()
	local dollars = EconomyConfig.format
	run.button = nil
	if run.kind == "Offer" then
		local offer = TourConfig.Offer
		-- Loud is the round, and the way round the quiet one (UI/PlayNow). Not for who asked for the way round.
		run.now = run.own == true and ask("MainMenuController", "playsNow") ~= nil
		spot:aim(nil, nil, true)
		spot:dress({
			say = if run.asked then offer.asked else offer.say,
			why = if run.now
				then TourConfig.Now.why
				elseif pays() then string.format(offer.pays, dollars(EconomyConfig.TourPay))
				else offer.why,
			ring = offer.ring,
			again = offer.again,
			go = if run.now then TourConfig.Now.word else offer.go,
			no = if run.now then TourConfig.Now.tour else offer.no,
		})
	elseif run.kind == "Tour" then
		local step = STEPS[run.step]
		local lit, button = ask(step.of, "spot", step.spot)
		local first = nil
		local why = step.why
		if step.id == "Shells" and not lying().against then
			why = step.other
		elseif step.id == "Buy" and run.pointed then
			why = if run.dear then step.dear else step.other
		end
		local say = step.say
		if step.first then
			local there, meant = ask(step.of, "spot", step.first)
			if meant then
				first, button = there, meant
			else
				say, why = step.otherSay, step.other
			end
		end
		run.button = button
		spot:aim(lit, if step.way then (ask(step.of, "spot", step.way)) else nil, true, first)
		spot:dress({
			say = say,
			why = why,
			list = step.list,
			go = step.go,
			soft = step.press,
			no = TourConfig.Skip,
			hint = if step.press then hint() else nil,
			share = run.step / #STEPS,
		})
	elseif run.kind == "End" then
		local last = TourConfig.End
		local paid = state.answer or 0
		-- Off the modes, which somebody who pressed DONE has still to pick from.
		spot:aim((ask("MenuNameplate", "spot")), (ask("MainMenuController", "spot", "Modes")), false)
		spot:dress({
			say = if paid > 0 then string.format(last.paid, dollars(paid)) else last.unpaid,
			why = last.why,
			-- A controller is with the modes by now, and this goes by itself.
			go = if state.pad then nil else last.go,
		})
	elseif run.kind == "Paid" then
		local words = TourConfig.Paid
		spot:aim((ask("MenuNameplate", "spot")), nil, true)
		spot:dress({
			say = string.format(words.say, dollars(run.pay)),
			why = if run.first then string.format(words.first, dollars(run.first)) else words.why,
			go = if run.rest == STEPS[1].id then words.whole elseif run.rest then words.rest else words.go,
			no = if run.rest then words.no else nil,
		})
	elseif run.kind == "Ready" then
		local words = TourConfig.Paid
		local lit, button = ask("MainMenuController", "spot", "Career")
		run.button = button
		spot:aim(lit, nil, true)
		spot:dress({ say = words.ready, why = words.readyWhy, go = words.go })
	end
	run.focus = true
end

local function become(kind: string, step: number?)
	run.kind, run.step = kind, step or 0
	run.at, run.missing, run.up = 0, 0, 0
	run.hears:clean()
	run.picked, run.heard = false, false
	draw()
end

-- ── the steps ───────────────────────────────────────────────────────────────

local function enter(id: string)
	become("Tour", indexOf(id))
	UiSound.play(AudioConfig.UI.MenuPage)
end

-- The cheapest gun, blade or club that is for sale and not theirs; with `rich`, that they can pay for.
local function cheapest(rich: boolean): any
	local best = nil
	for _, entry in EconomyConfig.Catalogue do
		if
			ask("ProfileController", "canPin", entry.id) == true
			and (not rich or ask("ProfileController", "canAfford", entry.id) == true)
			and (best == nil or entry.price < best.price)
		then
			best = entry
		end
	end
	return best
end

--[[ What the step at the counter is about: the gun they picked, if it can be bought. If not, the
     cheapest they can pay for is laid there, and with none of those they may save up for the one
     they picked. With everything bought there is nothing to say here. ]]
local function toCounter()
	local here = lying()
	local forSale = ask("ProfileController", "canPin", here.id) == true
	run.pointed, run.dear = false, false
	if not (forSale and here.affordable) then
		local entry = cheapest(true) or (not forSale and cheapest(false))
		if entry then
			ask("ShopController", "open", entry.category, entry.id)
			run.pointed, run.dear = true, forSale
			here = lying()
		elseif not forSale then
			enter("Close")
			return
		end
	end
	run.item = here.id
	if here.affordable then
		enter("Buy")
	elseif here.wanted then
		enter("Close")
	else
		enter("Save")
	end
end

-- What a press in the shop has come to, asked rather than heard: the sale is the server's.
local function inShop(id: string)
	local here = lying()
	if id == "Rack" then
		-- What costs Robux is not what this is about.
		if here.pass and not run.picked then
			ask("ShopController", "open", EconomyConfig.Categories[1])
			draw()
		elseif run.picked then
			enter(if here.pass then "Buy" else "Shells")
			if here.pass then
				toCounter()
			end
		end
	elseif id == "Shells" and here.pass then
		toCounter()
	elseif id == "Buy" or id == "Save" or id == "Carry" then
		if here.id ~= run.item then
			-- Another shelf, with the keys for that. Whatever lies there now is what it is about.
			if here.pass or here.yours then
				enter("Close")
			else
				toCounter()
			end
		elseif id == "Carry" then
			if here.carried then
				enter("Close")
			end
		elseif here.yours then
			enter(if here.carried then "Close" else "Carry")
		elseif here.buying then
			return
		elseif id == "Save" and (here.wanted or here.affordable) then
			enter(if here.wanted then "Close" else "Buy")
		elseif id == "Buy" and not here.affordable then
			enter("Save")
		end
	end
end

-- The way was walked to its end. Said once, and at once: the mode just picked may be on another server.
local function complete()
	if run.kind ~= "Tour" then
		return
	end
	mark(LessonConfig.TourMark)
	state.rest = nil
	state.answer = nil
	if run.test then
		state.answer = EconomyConfig.TourPay
	else
		Remotes.Event.TourDone:FireServer()
	end
	run.hears:clean()
	run.kind, run.step, run.at, run.waiting = "End", 0, 0, true
	aside()
end

-- Listens to the presses a step cannot see the outcome of.
local function hear(id: string)
	local function press(button: Instance, what: () -> ())
		if button:IsA("GuiButton") then
			run.hears:connect(button.Activated, what)
		end
	end
	if id == "Rack" then
		local rack = ask("ShopController", "spot", "Rack")
		local function picked()
			if run then
				run.picked = true
			end
		end
		for _, one in rack or {} do
			for _, inside in one:GetDescendants() do
				press(inside, picked)
			end
			run.hears:connect(one.DescendantAdded, function(inside: Instance)
				press(inside, picked)
			end)
		end
	elseif id == "Modes" then
		for _, card in ask("MainMenuController", "spot", "Modes") or {} do
			press(card, function()
				if run then
					safely(complete)
				end
			end)
		end
	end
end

local AFTER = table.freeze({ Shells = "Counter", Buy = "Close", Save = "Close", Carry = "Close" })

-- The step after this one, for a press on the card and for a thing that is not there.
local function onward()
	local step = STEPS[run.step]
	if step.id == "Modes" then
		complete()
	elseif AFTER[step.id] == "Counter" then
		toCounter()
	else
		enter(AFTER[step.id] or STEPS[math.min(run.step + 1, #STEPS)].id)
	end
end

--[[ Goes to the step that is for the place the player is in. False with none: they are looking at
     something of their own, and it waits. ]]
local function follow(place: string): boolean
	if run.kind == "End" then
		return place ~= "Shop"
	elseif run.kind ~= "Tour" then
		return place == "Root"
	end
	local step = STEPS[run.step]
	if place == "Shop" then
		if step.at ~= "Shop" then
			if run.shopped then
				return false
			end
			run.shopped = true
			enter("Rack")
		end
		return true
	end
	if step.at == "Shop" then
		enter(TourConfig.AfterShop)
		step = STEPS[run.step]
	end
	if place == "Modes" and step.at == "Root" then
		enter("Modes")
	elseif place == "Root" and step.at == "Modes" then
		enter("Play")
	end
	return true
end

-- ── a controller's highlight ────────────────────────────────────────────────

local function keepFocus()
	if not state.pad or run.kind == "End" then
		return
	end
	local step = STEPS[run.step]
	local pressed = run.kind == "Tour" and step.press == true
	local onCard = spot:button()
	local selected = GuiService.SelectedObject
	local inLit = false
	if selected then
		for _, one in spot.lit or {} do
			inLit = inLit or selected == one or selected:IsDescendantOf(one)
		end
	end
	if run.focus then
		run.focus = false
		run.onLit = pressed and not step.costs and run.button ~= nil
		GamepadFocus.capture(if run.onLit then run.button else onCard)
	elseif inLit then
		run.onLit = true
	elseif selected and selected:IsDescendantOf(spot.gui) then
		run.onLit = false
	else
		-- Into the dark: to the other of the two. With nothing selected, back to where it was.
		run.onLit = (selected == nil) == (run.onLit == true) and run.button ~= nil
		GamepadFocus.capture(if run.onLit then run.button else onCard)
	end
end

-- ── the frame ───────────────────────────────────────────────────────────────

-- The last card, with what the server has said by now. Said again if that was late.
local function thank()
	run.at = 0
	draw()
	if (state.answer or 0) > 0 then
		UiSound.play(AudioConfig.UI.Purchase)
		spot.wally:hop()
	end
end

local function drawFrame(dt: number)
	local place = where()
	if not place then
		aside()
		if ask("MainMenuController", "isOpen") ~= true then
			-- Gone to play, or taken along by the others.
			if run.kind == "Tour" or run.kind == "Offer" then
				state.rest =
					{ step = if run.step > 0 then STEPS[run.step].id else STEPS[1].id, test = run.test }
				if run.kind == "Tour" then
					mark(LessonConfig.TourMark)
				end
			end
			letGo()
		end
		return
	end
	if run.kind == "End" and run.waiting then
		run.at += dt
		if state.answer == nil and run.at < ANSWER then
			return
		end
		run.waiting = false
		thank()
	end
	if not follow(place) then
		aside()
		return
	end
	if run.kind == "Offer" and run.own and run.now ~= (ask("MainMenuController", "playsNow") ~= nil) then
		-- A friend has picked, or asked them along: PLAY has other words now, and so has the card.
		draw()
	end
	if run.kind == "Tour" and place == "Shop" then
		inShop(STEPS[run.step].id)
	end
	if not run.heard then
		run.heard = true
		if run.kind == "Tour" then
			hear(STEPS[run.step].id)
		end
	end
	if not spot.gui.Enabled then
		spot:show()
		draw()
		run.up = 0
	end

	run.at += dt
	run.up += dt
	if spot:step(dt) then
		run.missing = 0
	else
		run.missing += dt
		if run.missing > MISSING then
			if run.kind == "Tour" then
				onward()
			else
				letGo()
			end
			return
		end
	end
	keepFocus()

	if run.kind == "End" and run.at > END_STAYS then
		letGo()
	elseif run.kind == "Offer" and run.at > SEEN and not run.marked then
		-- Not before the list has come: a mark of its own on it would hide that there was one already.
		if ask("SettingsController", "isKept") == true then
			mark(LessonConfig.TourMark)
		end
	elseif run.kind == "Paid" and run.at > SEEN and not run.marked then
		mark(LessonConfig.TourPaidMark)
		state.pay = nil
	end
end

local function begin(kind: string, about: any)
	run = about
	run.hears = Trove.new()
	run.kind, run.step = kind, 0
	run.at, run.missing, run.up = 0, 0, 0
	state.frame = RunService.RenderStepped:Connect(function(dt: number)
		if run then
			safely(drawFrame, dt)
		end
	end)
	spot:show()
	draw()
	UiSound.play(AudioConfig.UI.Callout)
end

-- ── the presses on the card ─────────────────────────────────────────────────

local function skip()
	mark(LessonConfig.TourMark)
	-- A no is one to all of it, to what a round once took them out of as well.
	state.rest = nil
	UiSound.play(AudioConfig.UI.MenuBack)
	letGo()
end

-- The card after a first round has been read: on to a reward that waits, or that was all.
local function afterPaid()
	mark(LessonConfig.TourPaidMark)
	state.pay = nil
	state.rest = nil
	local ready = ask("ProgressionController", "marker")
	if ready == "DAILY" or ready == "TIER" or run.test then
		become("Ready")
		UiSound.play(AudioConfig.UI.MenuPage)
	else
		UiSound.play(AudioConfig.UI.MenuConfirm)
		letGo()
	end
end

local function setOut()
	mark(LessonConfig.TourMark)
	enter(STEPS[1].id)
	UiSound.play(AudioConfig.UI.MenuConfirm)
	spot.wally:hop()
end

local function onGo()
	if run.kind == "Offer" and run.now then
		if ask("MainMenuController", "playNow") == true then
			mark(LessonConfig.TourMark)
			-- The way round is for after it, on the card that says what that round paid.
			state.rest = { step = STEPS[1].id, test = run.test }
			UiSound.play(AudioConfig.UI.MenuConfirm)
			letGo()
		else
			draw()
		end
	elseif run.kind == "Offer" then
		setOut()
	elseif run.kind == "Tour" then
		onward()
	elseif run.kind == "Paid" and run.rest then
		mark(LessonConfig.TourPaidMark)
		local id = run.rest
		state.pay, state.rest, run.rest = nil, nil, nil
		-- The shop's half is taken up at its door.
		local at = STEPS[indexOf(id)].at
		enter(if at == "Shop" then "Shop" elseif at == "Modes" then "Play" else id)
	elseif run.kind == "Paid" then
		afterPaid()
	else
		UiSound.play(AudioConfig.UI.MenuConfirm)
		letGo()
	end
end

local function onNo()
	if run.kind == "Paid" then
		afterPaid()
	elseif run.kind == "Offer" and run.now then
		setOut()
	else
		skip()
	end
end

--[[ B and BACKSPACE, where this is the screen on top. In the shop it is not, and they shut the shop. ]]
local function onBack()
	if run.kind == "Offer" and run.now then
		-- B is neither of the two on that card.
		skip()
		return
	elseif run.kind ~= "Tour" then
		(if run.kind == "Ready" then onGo else onNo)()
		return
	end
	local now = STEPS[run.step]
	local before = STEPS[run.step - 1]
	if now.at == "Modes" then
		ask("MainMenuController", "showRoot")
	elseif before and before.at == "Root" and now.at == "Root" then
		enter(before.id)
	end
end

-- ── when ────────────────────────────────────────────────────────────────────

-- Whether there is anything to bring up now, a few times a second and only with nothing up.
local function look()
	if run or state.broken then
		return
	end
	local round = Workspace:GetAttribute(GA.RoundState)
	if round == ROUND.Lobby or round == ROUND.Starting then
		state.rounds = rounds() or state.rounds
	end
	local wanted = state.wanted
	if not wanted and not state.pay and not isNew() then
		state.freeSince = nil
		return
	end
	local place, picked = where()
	if place == "Shop" and wanted then
		-- Asked for from in there: the way begins outside.
		ask("ShopController", "close")
		place, picked = where()
	end
	if place == "Modes" and wanted then
		ask("MainMenuController", "showRoot")
		place = "Root"
	end
	-- By itself it never comes up over somebody who is on their way into a round.
	-- Nor over IN YOUR INVENTORY, which lies where the card about a round's pay comes.
	if place ~= "Root" or (picked and not wanted) or ask("InventoryController", "isTelling") == true then
		state.freeSince = nil
		return
	end
	local since = state.freeSince or os.clock()
	state.freeSince = since
	if os.clock() - since < (if wanted then EVERY else CALM) then
		return
	end
	if wanted then
		state.wanted = nil
		if wanted.kind == "Paid" then
			begin("Paid", { test = true, pay = 1012, first = 750 })
		else
			begin("Offer", { test = wanted.test, asked = not wanted.test })
		end
	elseif state.pay then
		if marks()[LessonConfig.TourPaidMark] then
			state.pay = nil
			return
		end
		local rest = state.rest
		begin("Paid", {
			pay = state.pay,
			first = state.first,
			rest = if rest and not rest.test and pays() then rest.step else nil,
		})
	else
		state.offered = true
		begin("Offer", { own = true })
	end
end

-- ── public API ──────────────────────────────────────────────────────────────

--[[ From the start, the next time the menu is free: TAKE THE TOUR, and SHOW TIPS AGAIN. ]]
function TourController:again()
	letGo()
	state.broken = false
	state.wanted = { kind = "Start", test = false }
end

--[[ Whether it has the screen dim, which the lobby's clock and the menu ask (UI/LobbyClock): the clock
     comes out in front, and the menu leaves a controller's highlight where it is. ]]
function TourController:isOpen(): boolean
	return run ~= nil and run.kind ~= "End" and spot ~= nil and spot.gui.Enabled
end

-- Whether the card about a round's pay is still to come, by itself, as soon as the menu is free.
function TourController:isDue(): boolean
	return run == nil and state.pay ~= nil and not state.broken
end

-- Whether the way round is being walked. PLAY is a part of it then, and says what it always says.
function TourController:isWalking(): boolean
	return run ~= nil and run.kind == "Tour"
end

-- Which step is up, for a test: its id, or the kind of card.
function TourController:showing(): string?
	if not run or not spot.gui.Enabled then
		return nil
	end
	return if run.kind == "Tour" then STEPS[run.step].id else run.kind
end

function TourController:init()
	spot = TourSpot.new()
	trove:add(function()
		spot:destroy()
	end)
	local function pressed(button: GuiButton, what: () -> ())
		trove:connect(button.Activated, function()
			if run and spot.gui.Enabled and run.up >= SETTLE then
				safely(what)
			end
		end)
	end
	pressed(spot.go.press, onGo)
	pressed(spot.no.press, onNo)
end

function TourController:start()
	trove:add(WayBack.on(spot.gui, function()
		if run then
			safely(onBack)
		end
	end, function(): boolean
		return self:isOpen() and not (run.kind == "Tour" and STEPS[run.step].at == "Shop")
	end))

	trove:connect(Remotes.Event.TourPaid.OnClientEvent, function(payload: any)
		local paid = if typeof(payload) == "table" then tonumber(payload.paid) else nil
		state.answer = paid or 0
		if run and run.kind == "End" and not run.waiting and spot.gui.Enabled and state.answer > 0 then
			safely(thank)
		end
	end)
	trove:connect(Remotes.Event.ShowTour.OnClientEvent, function(which: any)
		letGo()
		state.broken = false
		state.wanted = { kind = which, test = true }
	end)

	local store = Registry.find("ProfileController")
	if store and store.paid then
		trove:add(store.paid:connect(function(payload: any)
			local total = if typeof(payload) == "table" then tonumber(payload.total) else nil
			local any = total ~= nil and total > 0
			state.first = if any then tonumber(payload.first) else state.first
			if state.pay then
				-- Straight from one round into the next: the card is about the last of them.
				state.pay = if any then total else state.pay
				return
			end
			-- The count may have come in before this or be on its way. What it was before the round says it best.
			local before = state.rounds
			local first = state.owed or (if before then before == 0 else (rounds() or math.huge) <= 1)
			state.owed = first and not any
			if first and any and not marks()[LessonConfig.TourPaidMark] then
				state.pay = total
			end
		end))
	end

	--[[ The list of what they were told has come late, and this was on it: they are not asked twice. Not
	     for the mark this has just written itself. ]]
	local settings = Registry.find("SettingsController")
	if settings and settings.changed then
		trove:add(settings.changed:connect(function(key: string)
			local offer = run and run.kind == "Offer" and run.own and not run.marked
			if key == TAUGHT and offer and marks()[LessonConfig.TourMark] then
				letGo()
			end
		end))
	end

	local function scheme()
		local input = Registry.find("InputController")
		state.pad = input ~= nil and input:getScheme() == "Gamepad"
		if run and spot.gui.Enabled then
			safely(draw)
		end
	end
	trove:add(TouchLayout.onChanged(scheme))
	scheme()

	trove:add(task.spawn(function()
		while true do
			task.wait(EVERY)
			safely(look)
		end
	end))
end

function TourController:destroy()
	letGo()
	trove:destroy()
end

Registry.register("TourController", TourController)

return TourController
