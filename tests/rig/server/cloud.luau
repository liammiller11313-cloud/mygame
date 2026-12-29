--[[
	cloud — what lies outside a server: DataStores, MemoryStore, Messaging, Teleport, game passes, badges, the text
	filter, avatars and names.

	The stores live in `X.data` and `X.memory`, which outlast a server: S.restart() starts a new one on the same
	stores. Every call yields for a moment of virtual time. Each service has switches in `X`, so that a scenario can
	make it fail, make it slow or put something in it that "another server" wrote.
]]

return function(core: any)
	local T, A, S, I, V = core.T, core.A, core.S, core.I, core.V
	local X = {
		data = {} :: { [string]: { [string]: any } }, -- store name -> key -> { value, version }
		dataDown = false :: any, -- true, or a function (store, key, call) -> boolean
		dataDelay = 0.08,
		dataCalls = {} :: { any }, -- every call: { call, store, key }
		dataTwice = 5, -- UpdateAsync runs its function a second time on every so many calls, as on a conflict; 0 never
		memory = {} :: { [string]: { [string]: any } },
		memoryDown = false,
		memoryDelay = 0.05,
		messagingDown = false,
		messages = {} :: { any },
		teleport = "ok" :: string, -- "ok" | "refuse" (TeleportAsync throws) | "late" (taken, and fails afterwards)
		teleportTime = 3, -- seconds from the yes until they are gone
		teleportLate = 12, -- seconds until a "late" one fails
		teleports = {} :: { any }, -- { players, placeId, options, at }
		reserved = 0,
		passes = {} :: { [number]: { [number]: boolean } }, -- userId -> passId -> owned
		marketDown = false,
		passDelay = 0.15, -- seconds Roblox takes to say whether somebody owns a pass
		buys = true, -- what a player answers to a purchase prompt
		prompts = {} :: { any },
		badges = {} :: { [number]: { [number]: boolean } }, -- userId -> badgeId
		awarded = {} :: { any }, -- { userId, badgeId, at }
		badgesDown = false,
		filterDown = false,
		filter = function(text: string): string
			return text
		end,
		usersDown = false,
		names = {} :: { [number]: string },
		avatarsDown = false,
		avatarDelay = 0.4,
	}

	local function down(switch: any, ...): boolean
		if type(switch) == "function" then
			return switch(...) == true
		end
		return switch == true
	end

	-- ── DataStoreService ────────────────────────────────────────────────────

	--[[ What a store can hold, copied: strings, numbers, booleans and tables of them. ]]
	local function storable(value: any, path: string): any
		local kind = T.typeof(value)
		if kind == "string" then
			if not utf8.len(value) then
				error(
					"104: Cannot store string in data store. Data stores can only accept valid UTF-8 characters.",
					0
				)
			end
			return value
		elseif kind == "number" or kind == "boolean" then
			return value
		elseif kind == "table" then
			local out = {}
			local array = rawget(value, 1) ~= nil
			for key, v in next, value do
				if array and type(key) ~= "number" then
					error(
						"104: Cannot store Dictionary in data store. Data stores can only accept valid UTF-8 characters. (mixed keys at "
							.. path
							.. ")",
						0
					)
				end
				if not array and type(key) ~= "string" then
					-- A table with numbers for keys comes back with strings for keys, or not at all.
					error(
						"104: Cannot store Dictionary in data store. Data stores can only accept valid UTF-8 characters. (key "
							.. tostring(key)
							.. " at "
							.. path
							.. ")",
						0
					)
				end
				out[key] = storable(v, path .. "." .. tostring(key))
			end
			return out
		end
		error(
			string.format(
				"104: Cannot store %s in data store. Data stores can only accept valid UTF-8 characters. (%s)",
				kind,
				path
			),
			0
		)
	end
	local function plain(value: any): any
		if type(value) ~= "table" then
			return value
		end
		local out = {}
		for key, v in value do
			out[key] = plain(v)
		end
		return out
	end
	X.copy = plain

	local function shelf(name: string): { [string]: any }
		local s = X.data[name]
		if not s then
			s = {}
			X.data[name] = s
		end
		return s
	end
	--[[ For a scenario: what a store holds under a key, and how to put something there as another server would. ]]
	function X.peek(name: string, key: string): any
		local entry = shelf(name)[key]
		return entry and plain(entry.value)
	end
	function X.poke(name: string, key: string, value: any)
		shelf(name)[key] = if value == nil then nil else { value = plain(value), version = S.now }
	end

	local function begin(store: any, call: string, key: string?): string
		if key ~= nil then
			if type(key) ~= "string" and type(key) ~= "number" then
				error("Argument 1 missing or nil", 3)
			end
			if #tostring(key) == 0 or #tostring(key) > 50 then
				error("102: Key name exceeds the 50 character limit.", 3)
			end
		end
		table.insert(X.dataCalls, { call = call, store = store.Name, key = key, at = S.now })
		S.sleep(X.dataDelay)
		if down(X.dataDown, store.Name, key, call) then
			error("502: API Services rejected request with error. HTTP 500 (Internal Server Error)", 0)
		end
		return tostring(key)
	end
	local function keyInfo(entry: any)
		local info = I.make("DataStoreKeyInfo")
		I.put(info, "Version", tostring(entry and entry.version or 0))
		return info
	end
	local function check(value: any)
		local text = V.encode(value)
		if #text > 4194304 then
			error("105: Serialized value exceeds 4194304 character limit.", 0)
		end
	end

	A.define("GlobalDataStore", {
		GetAsync = function(self, key)
			key = begin(self, "GetAsync", key)
			local entry = shelf(self.Name)[key]
			return entry and plain(entry.value), if entry then keyInfo(entry) else nil
		end,
		SetAsync = function(self, key, value)
			local clean = storable(value, "value")
			check(clean)
			key = begin(self, "SetAsync", key)
			shelf(self.Name)[key] = { value = clean, version = S.now }
			return tostring(S.now)
		end,
		RemoveAsync = function(self, key)
			key = begin(self, "RemoveAsync", key)
			local entry = shelf(self.Name)[key]
			shelf(self.Name)[key] = nil
			return entry and plain(entry.value)
		end,
		IncrementAsync = function(self, key, delta)
			key = begin(self, "IncrementAsync", key)
			local entry = shelf(self.Name)[key]
			local value = (entry and entry.value or 0) + (delta or 1)
			shelf(self.Name)[key] = { value = value, version = S.now }
			return value
		end,
		UpdateAsync = function(self, key, transform)
			key = begin(self, "UpdateAsync", key)
			local entry = shelf(self.Name)[key]
			X.updates = (X.updates or 0) + 1
			if X.dataTwice > 0 and X.updates % X.dataTwice == 0 then
				-- Another server was quicker: the function is asked again.
				transform(entry and plain(entry.value), keyInfo(entry))
			end
			local yielded = true
			local value
			local thread = coroutine.create(function()
				value = transform(entry and plain(entry.value), keyInfo(entry))
				yielded = false
			end)
			local ok, message = coroutine.resume(thread)
			if not ok then
				error(message, 0)
			elseif yielded then
				error("Callbacks cannot yield", 0)
			end
			if value == nil then
				return nil
			end
			local clean = storable(value, "value")
			check(clean)
			entry = { value = clean, version = S.now }
			shelf(self.Name)[key] = entry
			return plain(clean), keyInfo(entry)
		end,
	})
	A.define("OrderedDataStore", {
		GetSortedAsync = function(self, ascending: boolean, size: number, low: number?, high: number?)
			begin(self, "GetSortedAsync", nil)
			local list = {}
			for key, entry in shelf(self.Name) do
				local v = entry.value
				if type(v) == "number" and (low == nil or v >= low) and (high == nil or v <= high) then
					table.insert(list, { key = key, value = v })
				end
			end
			table.sort(list, function(a, b)
				if a.value == b.value then
					return a.key < b.key
				end
				if ascending then
					return a.value < b.value
				end
				return a.value > b.value
			end)
			local pages = I.make("DataStorePages")
			pages._b = { list = list, size = size, at = 1 }
			I.put(pages, "IsFinished", #list <= size)
			return pages
		end,
	})
	A.define("Pages", {
		GetCurrentPage = function(self)
			local b = self._b
			local out = {}
			for i = b.at, math.min(#b.list, b.at + b.size - 1) do
				table.insert(out, plain(b.list[i]))
			end
			return out
		end,
		AdvanceToNextPageAsync = function(self)
			local b = self._b
			if self.IsFinished then
				error("No pages to advance to", 2)
			end
			S.sleep(X.dataDelay)
			b.at += b.size
			I.put(self, "IsFinished", b.at + b.size > #b.list)
		end,
	})
	local function store(class: string, name: string, scope: string?)
		if type(name) ~= "string" or name == "" or #name > 50 then
			error("101: DataStore name can't be empty or longer than 50 characters.", 3)
		end
		return I.make(class, nil, if scope and scope ~= "global" then name .. "/" .. scope else name)
	end
	X.dataStudioBlocked = false -- a Studio without access to API services
	A.define("DataStoreService", {
		GetDataStore = function(_, name, scope)
			if X.dataStudioBlocked then
				error(
					"502: API Services rejected request with error. Studio does not have access to API Services.",
					2
				)
			end
			return store("DataStore", name, scope)
		end,
		GetGlobalDataStore = function()
			return store("DataStore", "u")
		end,
		GetOrderedDataStore = function(_, name, scope)
			if X.dataStudioBlocked then
				error(
					"502: API Services rejected request with error. Studio does not have access to API Services.",
					2
				)
			end
			return store("OrderedDataStore", name, scope)
		end,
		GetRequestBudgetForRequestType = function()
			return 500
		end,
	})

	-- ── MemoryStoreService ──────────────────────────────────────────────────

	local function drawer(name: string): { [string]: any }
		local m = X.memory[name]
		if not m then
			m = {}
			X.memory[name] = m
		end
		for key, entry in m do
			if entry.ends <= S.epoch + S.now then
				m[key] = nil
			end
		end
		return m
	end
	local function reach()
		S.sleep(X.memoryDelay)
		if down(X.memoryDown) then
			error("Request failed with error: InternalError", 0)
		end
	end
	local function lasts(seconds: any): number
		if type(seconds) ~= "number" or seconds <= 0 or seconds > 3888000 then
			error("Invalid expiration: it has to be between 0 and 3888000 seconds", 3)
		end
		return S.epoch + S.now + seconds
	end
	local function memoryMembers(sorted: boolean)
		return {
			GetAsync = function(self, key)
				reach()
				local entry = drawer(self.Name)[key]
				if entry then
					return plain(entry.value), if sorted then entry.sortKey else nil
				end
				return nil
			end,
			SetAsync = function(self, key, value, expiration, sortKey)
				local ends = lasts(expiration)
				local clean = storable(value, "value")
				if #V.encode(clean) > 32768 then
					error("Value too large: more than 32 KB", 2)
				end
				reach()
				drawer(self.Name)[key] = { value = clean, ends = ends, sortKey = sortKey }
				return true
			end,
			UpdateAsync = function(self, key, transform, expiration)
				local ends = lasts(expiration)
				reach()
				local entry = drawer(self.Name)[key]
				local value, sortKey = transform(entry and plain(entry.value), entry and entry.sortKey)
				if value == nil then
					return nil
				end
				drawer(self.Name)[key] = { value = storable(value, "value"), ends = ends, sortKey = sortKey }
				return plain(value), sortKey
			end,
			RemoveAsync = function(self, key)
				reach()
				drawer(self.Name)[key] = nil
			end,
		}
	end
	A.define("MemoryStoreHashMap", memoryMembers(false))
	A.define("MemoryStoreSortedMap", memoryMembers(true))
	A.define("MemoryStoreHashMap", {
		ListItemsAsync = function(self, size)
			reach()
			local list = {}
			for key, entry in drawer(self.Name) do
				table.insert(list, { key = key, value = plain(entry.value) })
			end
			local pages = I.make("MemoryStoreHashMapPages")
			pages._b = { list = list, size = size, at = 1 }
			I.put(pages, "IsFinished", #list <= size)
			return pages
		end,
	})
	A.define("MemoryStoreSortedMap", {
		GetRangeAsync = function(self, direction, count, low, high)
			if count < 1 or count > 200 then
				error("Invalid count: it has to be between 1 and 200", 2)
			end
			reach()
			local list = {}
			for key, entry in drawer(self.Name) do
				table.insert(list, { key = key, value = plain(entry.value), sortKey = entry.sortKey })
			end
			local function before(a, b)
				if type(a.sortKey) == type(b.sortKey) and a.sortKey ~= nil and a.sortKey ~= b.sortKey then
					return a.sortKey < b.sortKey
				elseif (a.sortKey == nil) ~= (b.sortKey == nil) then
					return a.sortKey ~= nil
				end
				return a.key < b.key
			end
			table.sort(list, function(a, b)
				if direction.Name == "Descending" then
					return before(b, a)
				end
				return before(a, b)
			end)
			local out = {}
			for _, item in list do
				-- (A bound that has a sort key is a place in the order, as the items are.)
				local under = low and low.key and not (item.key > low.key)
				if low and low.sortKey ~= nil then
					under = not before(low, item)
				end
				local over = high and high.key and not (item.key < high.key)
				if high and high.sortKey ~= nil then
					over = not before(item, high)
				end
				if not under and not over and #out < count then
					table.insert(out, item)
				end
			end
			return out
		end,
		GetSizeAsync = function(self)
			reach()
			local n = 0
			for _ in drawer(self.Name) do
				n += 1
			end
			return n
		end,
	})
	local function memoryOf(class: string)
		return function(_, name)
			return I.make(class, nil, name)
		end
	end
	A.define("MemoryStoreService", {
		GetHashMap = memoryOf("MemoryStoreHashMap"),
		GetSortedMap = memoryOf("MemoryStoreSortedMap"),
		GetQueue = memoryOf("MemoryStoreQueue"),
	})

	-- ── MessagingService ────────────────────────────────────────────────────

	local topics = {}
	A.define("MessagingService", {
		SubscribeAsync = function(_, topic, callback)
			S.sleep(0.05)
			if X.messagingDown then
				error("MessagingService: request failed", 0)
			end
			local s = topics[topic] or S.signal(topic)
			topics[topic] = s
			return s:Connect(callback)
		end,
		PublishAsync = function(_, topic, message)
			S.sleep(0.05)
			if X.messagingDown then
				error("MessagingService: request failed", 0)
			end
			table.insert(X.messages, { topic = topic, message = plain(message) })
			if topics[topic] then
				S.fire(topics[topic], { Data = plain(message), Sent = S.epoch + S.now })
			end
		end,
	})
	--[[ A message as another server would send it. ]]
	function X.publish(topic: string, message: any)
		if topics[topic] then
			S.fire(topics[topic], { Data = plain(message), Sent = S.epoch + S.now })
		end
	end

	-- ── TeleportService ─────────────────────────────────────────────────────

	A.define("TeleportOptions", {
		SetTeleportData = function(self, value)
			I.rare(self).data = plain(value)
		end,
		GetTeleportData = function(self)
			return self._x and self._x.data
		end,
	})
	X.onGone = nil :: ((any) -> ())? -- the engine: this player has left by teleport
	local function reserve(): (string, string)
		S.sleep(0.3)
		if X.teleport == "refuse" then
			error("HTTP 500 (Internal Server Error)", 0)
		end
		X.reserved += 1
		return "code-" .. X.reserved, "private-" .. X.reserved
	end
	A.define("TeleportService", {
		TeleportAsync = function(service, placeId, players, options)
			if type(players) ~= "table" or #players == 0 then
				error("Must pass at least one player to TeleportAsync", 2)
			end
			if #players > 50 then
				error("Cannot teleport more than 50 players at once", 2)
			end
			for _, player in players do
				if not I.isInstance(player) or not player:IsA("Player") or player.Parent == nil then
					error("TeleportAsync: a player in the list is not in the game", 2)
				end
			end
			S.sleep(0.3)
			if X.teleport == "refuse" then
				error("HTTP 403 (Forbidden)", 0)
			end
			local result = I.make("TeleportAsyncResult")
			I.put(result, "ReservedServerAccessCode", options and options.ReservedServerAccessCode or "")
			local entry = {
				players = players,
				placeId = placeId,
				code = options and options.ReservedServerAccessCode or "",
				instance = options and options.ServerInstanceId or "",
				data = options and options._x and options._x.data,
				at = S.now,
				result = X.teleport,
			}
			table.insert(X.teleports, entry)
			if X.teleport == "late" then
				S.task.delay(X.teleportLate, function()
					for _, player in players do
						if player.Parent then
							I.raise(
								service,
								"TeleportInitFailed",
								player,
								A.enums.TeleportResult.Failure,
								"The teleport failed",
								placeId,
								options
							)
						end
					end
				end)
			else
				S.task.delay(X.teleportTime, function()
					for _, player in players do
						if player.Parent and X.onGone then
							X.onGone(player)
						end
					end
				end)
			end
			return result
		end,
		ReserveServer = reserve,
		ReserveServerAsync = reserve,
		GetLocalPlayerTeleportData = function()
			return nil
		end,
	})

	-- ── MarketplaceService ──────────────────────────────────────────────────

	--[[ (The answer is what it was when it was asked for, however long it is on its way.) Roblox remembers what it has
	     answered. Its page only says that it "might return false because of caching behavior" after a purchase in the
	     game, and creators have seen a no last until the player came back. So here it lasts as long as a visit does, the
	     worst there is; X.passMemory = false asks anew each time. ]]
	X.passMemory = true
	X.passSaid = {} :: { [number]: { [number]: boolean } }
	local function owns(_, userId, passId)
		local said = X.passSaid[userId] or {}
		X.passSaid[userId] = said
		if X.passMemory and said[passId] ~= nil then
			return said[passId]
		end
		local answer = X.passes[userId] ~= nil and X.passes[userId][passId] == true
		S.sleep(X.passDelay)
		if down(X.marketDown) then
			error("MarketplaceService: HTTP 429 (Too Many Requests)", 0)
		end
		said[passId] = answer
		return answer
	end
	function X.give(userId: number, passId: number)
		X.passes[userId] = X.passes[userId] or {}
		X.passes[userId][passId] = true
	end
	local function productInfo(_, id, kind)
		S.sleep(0.1)
		if down(X.marketDown) then
			error("HTTP 500 (Internal Server Error)", 0)
		end
		return {
			Name = "Product " .. tostring(id),
			Description = "",
			PriceInRobux = 100,
			IsForSale = true,
			AssetId = id,
			TargetId = id,
			ProductType = if kind then kind.Name else "Asset",
			Creator = { Id = 1, Name = "Studio", CreatorType = "User" },
			AssetTypeId = 3,
		}
	end
	A.define("MarketplaceService", {
		UserOwnsGamePassAsync = owns,
		PromptGamePassPurchase = function(service, player, passId)
			table.insert(X.prompts, { player = player, passId = passId, at = S.now })
			S.task.delay(2, function()
				if player.Parent then
					if X.buys then
						X.give(player.UserId, passId)
					end
					I.raise(service, "PromptGamePassPurchaseFinished", player, passId, X.buys)
				end
			end)
		end,
		PromptProductPurchase = function(_, player, productId)
			table.insert(X.prompts, { player = player, productId = productId, at = S.now })
		end,
		PromptPurchase = function() end,
		GetProductInfo = productInfo,
		GetProductInfoAsync = productInfo,
		PlayerOwnsAsset = function()
			S.sleep(0.1)
			return false
		end,
	})

	-- ── BadgeService ────────────────────────────────────────────────────────

	local function award(_, userId, badgeId)
		S.sleep(0.15)
		if down(X.badgesDown) then
			error("BadgeService: HTTP 500 (Internal Server Error)", 0)
		end
		X.badges[userId] = X.badges[userId] or {}
		if X.badges[userId][badgeId] then
			return false
		end
		X.badges[userId][badgeId] = true
		table.insert(X.awarded, { userId = userId, badgeId = badgeId, at = S.now })
		return true
	end
	local function badgeInfo(_, id)
		S.sleep(0.1)
		if down(X.badgesDown) then
			error("BadgeService: HTTP 500 (Internal Server Error)", 0)
		end
		return { Name = "Badge " .. tostring(id), Description = "", IconImageId = id, IsEnabled = true }
	end
	local badgeMembers = {
		UserHasBadgeAsync = function(_, userId, badgeId)
			S.sleep(0.1)
			if down(X.badgesDown) then
				error("BadgeService: HTTP 500 (Internal Server Error)", 0)
			end
			return X.badges[userId] ~= nil and X.badges[userId][badgeId] == true
		end,
		CheckUserBadgesAsync = function(_, userId, ids)
			S.sleep(0.1)
			if down(X.badgesDown) then
				error("BadgeService: HTTP 500 (Internal Server Error)", 0)
			end
			local out = {}
			for _, id in ids do
				if X.badges[userId] and X.badges[userId][id] then
					table.insert(out, id)
				end
			end
			return out
		end,
		AwardBadge = award,
		AwardBadgeAsync = award,
		GetBadgeInfoAsync = badgeInfo,
	}
	for name, f in badgeMembers do
		if table.find(A.raw.classes.BadgeService.m, name) then
			A.define("BadgeService", { [name] = f })
		end
	end

	-- ── TextService ─────────────────────────────────────────────────────────

	A.define("TextService", {
		FilterStringAsync = function(_, text, _userId)
			S.sleep(0.1)
			if down(X.filterDown) then
				error("An internal server error occurred", 0)
			end
			local result = I.make("TextFilterResult")
			I.rare(result).text = X.filter(text)
			return result
		end,
		GetTextSize = function(_, text, size, _font, _frame)
			return T.Vector2.new(#text * size * 0.5, size)
		end,
	})
	local filterMembers = {}
	for _, name in A.raw.classes.TextFilterResult.m do
		filterMembers[name] = function(self)
			return self._x.text
		end
	end
	A.define("TextFilterResult", filterMembers)

	-- ── users and avatars ───────────────────────────────────────────────────

	local function nameOf(userId: number): string
		return X.names[userId] or ("User" .. tostring(userId))
	end
	X.nameOf = nameOf
	A.define("UserService", {
		GetUserInfosByUserIdsAsync = function(_, ids)
			S.sleep(0.15)
			if down(X.usersDown) then
				error("HTTP 500 (Internal Server Error)", 0)
			end
			local out = {}
			for _, id in ids do
				table.insert(out, {
					Id = id,
					Username = nameOf(id),
					DisplayName = nameOf(id),
					HasVerifiedBadge = false,
				})
			end
			return out
		end,
	})
	A.define("PolicyService", {
		GetPolicyInfoForPlayerAsync = function()
			S.sleep(0.1)
			return {
				ArePaidRandomItemsRestricted = false,
				AllowedExternalLinkReferences = {},
				IsPaidItemTradingAllowed = true,
				IsSubjectToChinaPolicies = false,
				AreAdsAllowed = true,
			}
		end,
	})
	A.define("GroupService", {
		GetGroupInfoAsync = function(_, id)
			S.sleep(0.1)
			return { Name = "Group", Id = id, Owner = { Name = "Owner", Id = 1 }, Roles = {} }
		end,
		GetGroupsAsync = function()
			S.sleep(0.1)
			return {}
		end,
	})
	local nothing = {}
	for _, name in A.raw.classes.AnalyticsService.m do
		nothing[name] = function() end
	end
	--[[ What was sent to Roblox's own graphs, in order: { call, player, ... } (X.charts). What Roblox refuses is an error
	     here: a player who is none, a step that is no whole number, a name that is empty, more than three fields. ]]
	X.charts = {}
	local function fieldsOf(fields)
		local count = 0
		for key, value in fields or {} do
			assert(
				string.match(tostring(key), "^CustomField0[123]$"),
				"no such custom field: " .. tostring(key)
			)
			assert(type(value) == "string", "a custom field is a string")
			count += 1
		end
		return fields
	end
	local function chart(call: string, player: any, ...)
		assert(player ~= nil and player.ClassName == "Player", call .. ": Argument 1 is no Player")
		table.insert(X.charts, { call = call, name = player.Name, at = S.now, ... })
	end
	function nothing.LogOnboardingFunnelStepEvent(_, player, step, name, fields)
		assert(type(step) == "number" and step % 1 == 0 and step >= 1, "a step is a whole number from 1 on")
		assert(type(name) == "string" and name ~= "", "a step has a name")
		chart("Onboarding", player, step, name, fieldsOf(fields))
	end
	function nothing.LogCustomEvent(_, player, name, value, fields)
		assert(type(name) == "string" and name ~= "", "an event has a name")
		assert(type(value) == "number" and value == value, "the value of an event is a number")
		chart("Custom", player, name, value, fieldsOf(fields))
	end
	A.define("AnalyticsService", nothing)

	--[[ Each server has its own listeners; what is in the stores stays. ]]
	function X.newServer()
		topics = {}
	end

	return X
end
