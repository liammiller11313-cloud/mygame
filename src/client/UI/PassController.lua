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
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Signal = require(Shared.Util.Signal)
local Trove = require(Shared.Util.Trove)

local PassController = {}

-- false: the prices are PassConfig's and every pass is for sale, as it was.
PassController.AskRoblox = true
-- A call that fails is made again after so many seconds, and after the last of them no more.
local ASK_AGAIN = table.freeze({ 5, 30 })

local trove = Trove.new()

-- passes[id] = { owns: boolean, known: boolean }
local passes: { [string]: { owns: boolean, known: boolean } } = {}

-- What Roblox said: sales[id] = { robux: number?, offSale: boolean }
local sales: { [string]: { robux: number?, offSale: boolean } } = {}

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
	return PassConfig.format(if sale and sale.robux then sale.robux elseif pass then pass.robux else 0)
end

-- Whether it is shown at all: it is for sale, or it is theirs.
function PassController:isOffered(passId: string): boolean
	local sale = sales[passId]
	return self:owns(passId) or not (sale and sale.offSale)
end

-- Yields for as long as Roblox takes.
local function askPrice(pass: PassConfig.Pass)
	local getInfo = EngineCompat.method(MarketplaceService, "GetProductInfoAsync", "GetProductInfo")
	for try = 0, #ASK_AGAIN do
		if try > 0 then
			task.wait(ASK_AGAIN[try])
		end
		local ok, info = pcall(getInfo, MarketplaceService, pass.gamePassId, Enum.InfoType.GamePass)
		if ok and typeof(info) == "table" then
			sales[pass.id] = {
				robux = if typeof(info.PriceInRobux) == "number" then info.PriceInRobux else nil,
				offSale = info.IsForSale == false,
			}
			PassController.changed:fire()
			return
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
		for _, pass in PassConfig.Passes do
			task.spawn(askPrice, pass)
		end
	end
end

function PassController:destroy()
	trove:destroy()
end

Registry.register("PassController", PassController)

return PassController
