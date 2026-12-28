--!nonstrict
--[[
	PassController — the client's copy of which Robux passes this player owns.

	Deliberately the thinnest controller in the game. It holds three facts per
	pass and asks the server for a prompt; it decides nothing.

	── AND WHAT ONE COSTS ───────────────────────────────────────────────────────
	Roblox owns the price, and a pass can be off sale: neither is ours to write
	down. Roblox is asked for both as the game starts, once, and the answer is
	kept. Nothing waits for it: until it comes, and when it never does, the
	price is PassConfig's and the pass is for sale. A pass that is off sale is
	not offered, except to whoever owns it, who still finds it as theirs.

	One that is sold `onWord` has no price in PassConfig: it is offered from the
	moment Roblox has said that it is for sale and for how much, and not before.
	Roblox is asked about those for as long as it takes.

	── WHY "KNOWN" IS A SEPARATE FLAG ───────────────────────────────────────────
	The obvious mirror is `owned[id] = true/false`, which collapses two very
	different states into one. PassService's ownership check is a web call that
	can throw, and until it has succeeded the honest answer is not "no", it is
	"we have not managed to ask". Drawn as a price, "we have not asked" invites a
	player to buy a pass they already own; drawn as CHECKING…, it costs them a
	second and tells the truth.

	So `known` rides alongside `owns` all the way from PassService to the shop
	row, and the shop branches on it. See ShopController.passStatus.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PassConfig = require(Shared.Config.PassConfig)
local EngineCompat = require(Shared.Util.EngineCompat)
local NewGuns = require(Shared.Util.NewGuns)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

local PassController = {}

-- false: the prices are PassConfig's and every pass is for sale, as it was.
PassController.AskRoblox = true
-- A call that fails is made again after so many seconds, and after the last of them no more.
local ASK_AGAIN = table.freeze({ 5, 30 })
-- And after that only for a pass nobody sees until there is an answer, this often.
local ASK_ON = 120

local trove = Trove.new()

-- passes[id] = { owns: boolean, known: boolean }
local passes: { [string]: { owns: boolean, known: boolean } } = {}

-- What Roblox said: sales[id] = { robux: number?, offSale: boolean, onSale: boolean }
local sales: { [string]: { robux: number?, offSale: boolean, onSale: boolean } } = {}
-- Which it has been asked about: a pass can come into the game after this has started (Util/NewGuns).
local asked: { [string]: boolean } = {}

--[[ Fired whenever the server's answer changes, or Roblox has said what a pass
     costs, so the shop can redraw without polling. The only reason this file has a signal at all. ]]
PassController.changed = Signal.new()

function PassController:owns(passId: string): boolean
	local entry = passes[passId]
	return entry ~= nil and entry.owns == true
end

--[[ Whether the answer above is real. False means the check has not succeeded
     yet — not that the player does not own it. ]]
function PassController:isKnown(passId: string): boolean
	local entry = passes[passId]
	return entry ~= nil and entry.known == true
end

-- What it costs, as it is written on the tag.
function PassController:priceText(passId: string): string
	local pass, sale = PassConfig.get(passId), sales[passId]
	local robux = if sale and sale.robux then sale.robux elseif pass then pass.robux else nil
	return if robux then PassConfig.format(robux) else "ROBUX"
end

-- Whether it is shown at all: it is for sale, or it is theirs.
function PassController:isOffered(passId: string): boolean
	local pass, sale = PassConfig.get(passId), sales[passId]
	if not pass then
		return false
	elseif self:owns(passId) then
		return true
	elseif pass.onWord then
		return sale ~= nil and sale.onSale and sale.robux ~= nil
	end
	return not (sale and sale.offSale)
end

-- Yields for as long as Roblox takes.
local function askPrice(pass: PassConfig.Pass)
	local getInfo = EngineCompat.method(MarketplaceService, "GetProductInfoAsync", "GetProductInfo")
	local try = 0
	while try <= #ASK_AGAIN or pass.onWord do
		if try > 0 then
			task.wait(ASK_AGAIN[try] or ASK_ON)
		end
		try += 1
		local ok, info = pcall(getInfo, MarketplaceService, pass.gamePassId, Enum.InfoType.GamePass)
		if ok and typeof(info) == "table" then
			sales[pass.id] = {
				robux = if typeof(info.PriceInRobux) == "number" then info.PriceInRobux else nil,
				offSale = info.IsForSale == false,
				onSale = info.IsForSale == true,
			}
			PassController.changed:fire()
			return
		end
	end
end

local function askPrices()
	for _, pass in PassConfig.all() do
		if not asked[pass.id] then
			asked[pass.id] = true
			task.spawn(askPrice, pass)
		end
	end
end

--[[ Asks the server to put Roblox's purchase prompt on screen. Refused locally
     for a pass that is not in the catalogue or one already owned, so the common
     mistakes never reach the wire; everything else is the server's call. ]]
function PassController:promptPurchase(passId: string): boolean
	if not PassConfig.get(passId) or self:owns(passId) or not self:isOffered(passId) then
		return false
	end
	Remotes.Event.RequestPassPurchase:FireServer(passId)
	return true
end

function PassController:init()
	for _, pass in PassConfig.Passes do
		passes[pass.id] = { owns = false, known = false }
	end
end

function PassController:start()
	trove:connect(Remotes.Event.PassesSynced.OnClientEvent, function(payload: any)
		if typeof(payload) ~= "table" then
			return
		end
		for id, entry in payload do
			if typeof(id) == "string" and typeof(entry) == "table" then
				passes[id] = {
					owns = entry.owns == true,
					known = entry.known == true,
				}
			end
		end
		PassController.changed:fire()
	end)
	if PassController.AskRoblox then
		askPrices()
	end
	-- A client can be quicker than the server's word about which weapons are in, and their passes with them.
	trove:add(NewGuns.changed:connect(function()
		if PassController.AskRoblox then
			askPrices()
		end
		PassController.changed:fire()
	end))
end

function PassController:destroy()
	trove:destroy()
end

Registry.register("PassController", PassController)

return PassController
