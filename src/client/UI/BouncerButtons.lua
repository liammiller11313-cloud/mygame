--!nonstrict
--[[
	BouncerButtons — REMOVE and BAN under a name, in WHO IS HERE (UI/PlayerListController) and on REMOVED AND BANNED
	(UI/BouncerPage). One strip of buttons for one person; only an owner's screen ever makes one, and the server listens
	to nobody else (Security/BouncerService).

	── EACH ASKS TWICE, IN ITS OWN PLACE ───────────────────────────────────────
	REMOVE becomes SURE? with the name in it and a NO beside it. BAN asks for how long first and then SURE?. LET BACK IN
	asks once. The strip never changes its height for it, so nothing on the page moves while a question is up.

	── A PRESS NEVER LANDS ON THE WRONG THING ──────────────────────────────────
	Whom a question is about is written down as it is asked, and that is who is sent, whatever the page has done
	meanwhile. What has just appeared under a finger takes no press for BouncerConfig.Settle, and is drawn dim until
	it does: a thumb that taps twice would answer a question nobody has read. Without an answer the buttons are back
	after a few seconds. NO is always the last one at the right, and it is where a controller stands when a question
	comes up.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local BouncerConfig = require(Shared.Config.BouncerConfig)
local Remotes = require(Shared.Net.Remotes)
local UITheme = require(Shared.Config.UITheme)

local GamepadFocus = require(script.Parent.GamepadFocus)
local TouchLayout = require(script.Parent.TouchLayout)
local UiSound = require(script.Parent.UiSound)
local Widgets = require(script.Parent.Widgets)

local COLOR = UITheme.Color
local FONT = UITheme.Font
local PANEL = UITheme.Panel
local SHAPE = UITheme.Shape
local TEXT = UITheme.TextSize

local GAP = UITheme.Layout.ElementGap
-- The most there are at once: three spans and NO.
local MOST = 4
-- How see-through a word is that takes no press yet.
local DIM = 0.6
-- Longer than the server and Roblox need together. Then it is said that nothing came.
local NO_ANSWER = 20

export type Person = { id: number, name: string, display: string }
-- What can be done with them.
export type Can = { remove: boolean?, ban: boolean?, back: boolean? }

type Offer = {
	-- The longest that has room is what stands on it.
	words: { string },
	look: "plain" | "ban" | "sure" | "no",
	-- Its share of the strip.
	share: number,
	press: () -> (),
}

local BouncerButtons = {}
BouncerButtons.__index = BouncerButtons

-- Everything that waits for an answer, by whom it is about.
local waiting: { [number]: any } = {}
local listening = false

local LOOKS = {
	plain = {
		fill = COLOR.PanelRaised,
		clear = PANEL.ActionFill,
		edge = COLOR.BorderBright,
		word = COLOR.TextPrimary,
	},
	ban = { fill = COLOR.Blood, clear = 0.1, edge = COLOR.Danger, word = COLOR.TextPrimary },
	sure = { fill = COLOR.Danger, clear = 0, edge = COLOR.Danger, word = COLOR.TextPrimary },
	no = {
		fill = COLOR.PanelRaised,
		clear = PANEL.ActionFill,
		edge = COLOR.Border,
		word = COLOR.TextSecondary,
	},
}

-- As somebody is called in a question: the name on their card, and the one that is theirs alone where it is another.
function BouncerButtons.called(person: Person): string
	local display = string.upper(person.display)
	return if string.lower(person.display) == string.lower(person.name)
		then display
		else string.format("%s (@%s)", display, string.upper(person.name))
end

local function listen()
	if listening then
		return
	end
	listening = true
	-- For as long as the game runs, as the module itself: there are two screens with these on them.
	Remotes.Event.BouncerNews.OnClientEvent:Connect(function(news: any)
		if typeof(news) ~= "table" or news.kind ~= "Done" then
			return
		end
		local strip = waiting[news.id]
		if strip then
			waiting[news.id] = nil
			strip:_answered(news.ok == true, tostring(news.line or ""), news.what)
		end
	end)
end

--[[ `onDone(ok, line, what)` is called when an answer has come, and `onAsk(asking)` as a question comes up or goes. ]]
function BouncerButtons.new(
	parent: Instance,
	onDone: (ok: boolean, line: string, what: string?) -> (),
	onAsk: ((asking: boolean) -> ())?
): any
	listen()
	local self = setmetatable({}, BouncerButtons)
	self.frame = Widgets.frame(parent, "Bouncer", COLOR.Panel, 1)
	self.onDone = onDone
	self.onAsk = onAsk
	self.person = nil :: Person?
	self.can = {} :: Can
	-- "Rest", "Remove", "Span", "Ban", "Back" or "Sent"; whom it is about; how long a ban; which question it is.
	self.step = "Rest"
	self.about = nil :: Person?
	self.span = nil :: any
	self.turn = 0
	self.readyAt = 0
	self.wide = 0
	self.tall = 0
	self.offers = {} :: { Offer }
	self.gone = false
	self.buttons = {}
	for index = 1, MOST do
		local button = Widgets.button(self.frame, "Bounce" .. index)
		local edge = Widgets.edge(button, SHAPE.Row)
		local word = Widgets.label(button, "Label", FONT.Heading, TEXT.Body, COLOR.TextPrimary)
		word.Position = UDim2.fromOffset(6, 0)
		word.Size = UDim2.new(1, -12, 1, 0)
		word.TextXAlignment = Enum.TextXAlignment.Center
		button.Visible = false
		button.Activated:Connect(function()
			local offer = self.offers[index]
			if offer and os.clock() >= self.readyAt then
				offer.press()
			end
		end)
		self.buttons[index] = { button = button, edge = edge, word = word }
	end
	-- What stands there while the server and Roblox are asked.
	self.saying = Widgets.label(self.frame, "Saying", FONT.Heading, TEXT.Body, COLOR.TextSecondary)
	self.saying.Size = UDim2.fromScale(1, 1)
	self.saying.TextXAlignment = Enum.TextXAlignment.Center
	self.saying.Text = "ONE MOMENT"
	self.saying.Visible = false
	return self
end

-- ── what there is to press ──────────────────────────────────────────────────

function BouncerButtons:_offers(): { Offer }
	local list: { Offer } = {}
	local about = self.about
	local function no()
		table.insert(list, {
			words = { "NO" },
			look = "no",
			share = if self.step == "Span" then 1 else 0.6,
			press = function()
				UiSound.play(AudioConfig.UI.MenuBack)
				self:_go("Rest")
			end,
		})
	end
	-- SURE? with the name in it: with both names, with the one on the card, and where not even that has room without.
	local function asked(what: string, bare: string?): { string }
		return {
			"SURE? " .. string.format(what, BouncerButtons.called(about)),
			"SURE? " .. string.format(what, string.upper(about.display)),
			if bare then "SURE? " .. bare else "SURE?",
			"SURE?",
		}
	end
	if self.step == "Rest" then
		if self.can.remove then
			table.insert(list, {
				words = { "REMOVE FROM THIS SERVER", "REMOVE" },
				look = "plain",
				share = 1,
				press = function()
					self:_ask("Remove")
				end,
			})
		end
		if self.can.back then
			table.insert(list, {
				words = { "LET BACK IN" },
				look = "plain",
				share = 1,
				press = function()
					self:_ask("Back")
				end,
			})
		end
		if self.can.ban then
			table.insert(list, {
				words = { "BAN" },
				look = "ban",
				share = 1,
				press = function()
					self:_ask("Span")
				end,
			})
		end
	elseif self.step == "Remove" then
		table.insert(list, {
			words = asked("REMOVE %s"),
			look = "sure",
			share = 2,
			press = function()
				self:_send({ what = "Remove", id = about.id })
			end,
		})
		no()
	elseif self.step == "Back" then
		table.insert(list, {
			words = asked("LET %s BACK IN"),
			look = "plain",
			share = 2,
			press = function()
				self:_send({ what = "Back", id = about.id })
			end,
		})
		no()
	elseif self.step == "Span" then
		for _, span in BouncerConfig.Spans do
			table.insert(list, {
				words = { span.word },
				look = "ban",
				share = 1,
				press = function()
					self.span = span
					self:_ask("Ban")
				end,
			})
		end
		no()
	elseif self.step == "Ban" then
		table.insert(list, {
			words = asked("BAN %s " .. self.span.long, "BAN " .. self.span.long),
			look = "sure",
			share = 2,
			press = function()
				self:_send({ what = "Ban", id = about.id, span = self.span.id })
			end,
		})
		no()
	end
	return list
end

function BouncerButtons:_draw()
	self.offers = if self.person then self:_offers() else {}
	local ready = os.clock() >= self.readyAt
	local whole = 0
	for _, offer in self.offers do
		whole += offer.share
	end
	local room = self.wide - GAP * math.max(#self.offers - 1, 0)
	local x = 0
	for index, piece in self.buttons do
		local offer = self.offers[index]
		piece.button.Visible = offer ~= nil
		if offer then
			local wide = room * offer.share / whole
			local look = LOOKS[offer.look]
			piece.button.Position = UDim2.fromOffset(math.floor(x + 0.5), 0)
			piece.button.Size = UDim2.fromOffset(math.floor(wide + 0.5), self.tall)
			piece.button.BackgroundColor3 = look.fill
			piece.button.BackgroundTransparency = if ready then look.clear else math.max(look.clear, DIM)
			piece.edge.Color = look.edge
			-- One line: smaller first, and before it cannot be read the shorter words.
			local text = offer.words[#offer.words]
			for _, each in offer.words do
				if TouchLayout.textWidth(each, TEXT.Small, FONT.Heading) <= wide - 14 then
					text = each
					break
				end
			end
			piece.word.Text = text
			piece.word.TextSize = TouchLayout.fitText(text, FONT.Heading, wide - 14, TEXT.Body, TEXT.Tiny)
			piece.word.TextColor3 = look.word
			piece.word.TextTransparency = if ready then 0 else DIM
			x += wide + GAP
		end
	end
	self.saying.Visible = self.step == "Sent"
end

-- To another question, or back to none. It goes back by itself after `BouncerConfig.SureFor`.
function BouncerButtons:_go(step: string)
	local before = self.step
	self.step = step
	self.turn += 1
	local turn = self.turn
	if step == "Rest" then
		self.about, self.span = nil, nil
	end
	self.readyAt = os.clock() + BouncerConfig.Settle
	local on = GuiService.SelectedObject
	-- (Nothing is there to stand on while an answer is on its way, and the ring may be gone with it.)
	local stood = if on ~= nil then on:IsDescendantOf(self.frame) else self.stood == true
	self.stood = stood and step == "Sent"
	self:_draw()
	if stood then
		-- NO for a question, so that the same button pressed twice answers it with no.
		local count = #self.offers
		if count > 0 then
			GamepadFocus.capture(self.buttons[if step == "Rest" then 1 else count].button)
		end
	end
	task.delay(BouncerConfig.Settle, function()
		if self.turn == turn and not self.gone then
			self.readyAt = 0
			self:_draw()
		end
	end)
	if step ~= "Rest" and step ~= "Sent" then
		task.delay(if step == "Span" then BouncerConfig.SpanFor else BouncerConfig.SureFor, function()
			if self.turn == turn and not self.gone then
				self:_go("Rest")
			end
		end)
	end
	if self.onAsk and (before == "Rest") ~= (step == "Rest") then
		self.onAsk(step ~= "Rest")
	end
end

function BouncerButtons:_ask(step: string)
	-- Whom it is about is settled with the first press and stays, until the buttons are back.
	self.about = self.about or self.person
	UiSound.play(AudioConfig.UI.MenuConfirm)
	self:_go(step)
end

function BouncerButtons:_send(act: any)
	UiSound.play(AudioConfig.UI.MenuConfirm)
	waiting[act.id] = self
	Remotes.Event.BouncerAct:FireServer(act)
	self:_go("Sent")
	local turn = self.turn
	task.delay(NO_ANSWER, function()
		if waiting[act.id] == self and self.turn == turn then
			waiting[act.id] = nil
			self:_answered(false, "NO ANSWER CAME. TRY AGAIN.", act.what)
		end
	end)
end

function BouncerButtons:_answered(ok: boolean, line: string, what: string?)
	-- (The page may be gone meanwhile, and the strip with it: the line is still worth reading where there is one.)
	if not self.gone then
		self:_go("Rest")
	end
	UiSound.play(if ok then AudioConfig.UI.MenuConfirm else AudioConfig.UI.MenuBack)
	self.onDone(ok, line, what)
end

-- ── for the page it stands on ───────────────────────────────────────────────

--[[ Whose strip it is and what can be done with them. While a question is up nothing changes under it. ]]
function BouncerButtons:set(person: Person?, can: Can)
	self.person, self.can = person, can
	if self.step == "Rest" then
		self:_draw()
	end
end

function BouncerButtons:resize(wide: number, tall: number)
	if self.wide ~= wide or self.tall ~= tall then
		self.wide, self.tall = wide, tall
		self.frame.Size = UDim2.fromOffset(wide, tall)
		self:_draw()
	end
end

-- Whether a question is up, or an answer on its way: then the page holds still.
function BouncerButtons:asking(): boolean
	return self.step ~= "Rest"
end

--[[ As a row opens under a finger: nothing on it takes a press for a moment, or two quick taps on a name would ask
     about them. ]]
function BouncerButtons:rest()
	if self.step ~= "Sent" then
		self:_go("Rest")
	end
end

-- The first one, for a controller; nil when there is nothing to press.
function BouncerButtons:first(): TextButton?
	return if #self.offers > 0 then self.buttons[1].button else nil
end

function BouncerButtons:destroy()
	self.gone = true
	self.turn += 1
	self.frame:Destroy()
end

return BouncerButtons
