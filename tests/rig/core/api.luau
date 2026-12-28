--!native
--[[
	api — api.json made into what the engine works with: the enums, and for every class one table of members.

	`members[name]` is a function for a method, and otherwise a record: a property (its type check, its default,
	whether it may be written, and what an engine puts in as `get` and `set`), an event or a callback. A method
	that nobody has written yet is there too, and says so when it is called, so that a missing piece of the engine
	never looks like a fault of the game.
]]

return function(T: any, path: string)
	local raw = jsondecode(readfile(path) :: string)
	local A = { classes = {}, raw = raw }
	local freeze = table.freeze
	local typeof = T.typeof

	-- ── enums ───────────────────────────────────────────────────────────────

	local itemMeta = { __type = "EnumItem" }
	local enumMeta = { __type = "Enum" }
	local itemMethods = {
		IsA = function(self, name: string)
			return self.EnumType.name == name
		end,
	}
	itemMeta.__index = function(_, key)
		local method = (itemMethods :: any)[key]
		if method then
			return method
		end
		error(string.format("%s is not a valid member of EnumItem", tostring(key)), 2)
	end
	itemMeta.__tostring = function(self)
		return "Enum." .. self.EnumType.name .. "." .. self.Name
	end
	itemMeta.__newindex = function(_, key)
		error(string.format("%s is not a valid member of EnumItem", tostring(key)), 2)
	end
	enumMeta.__tostring = function(self)
		return self.name
	end

	local Enum = {}
	A.enums = Enum
	local enumMethods = {}
	function enumMethods.GetEnumItems(self)
		return table.clone(self.list)
	end
	function enumMethods.FromName(self, name: string)
		return self.items[name]
	end
	function enumMethods.FromValue(self, value: number)
		return self.byValue[value]
	end
	enumMeta.__index = function(self, key)
		local item = self.items[key]
		if item then
			return item
		end
		local method = (enumMethods :: any)[key]
		if method then
			return method
		end
		error(string.format('%s is not a valid member of "Enum.%s"', tostring(key), self.name), 2)
	end
	for name, items in raw.enums do
		local enum = setmetatable({ name = name, items = {}, byValue = {}, list = {} }, enumMeta)
		for itemName, value in items do
			local item = freeze(setmetatable({ Name = itemName, Value = value, EnumType = enum }, itemMeta))
			enum.items[itemName] = item
			enum.byValue[value] = item
			table.insert(enum.list, item)
		end
		table.sort(enum.list, function(a, b)
			return a.Value < b.Value
		end)
		Enum[name] = enum
	end
	setmetatable(Enum, {
		__type = "Enums",
		__index = function(_, key)
			if key == "GetEnums" then
				return function()
					local list = {}
					for _, enum in Enum do
						table.insert(list, enum)
					end
					return list
				end
			end
			error(string.format('%s is not a valid member of "Enum"', tostring(key)), 2)
		end,
	})
	T.finish(Enum)

	-- ── what may be put into a property ─────────────────────────────────────
	-- A check gives back the value as the property will hold it, or nil and what was expected.

	local create = vector.create
	local checks: { [string]: (any) -> (any, string?) } = {}
	A.checks = checks
	checks.Float32 = function(value)
		local n = if type(value) == "number" then value else tonumber(value)
		if n == nil or type(value) == "boolean" then
			return nil, "number"
		end
		return create(n, 0, 0).X
	end
	checks.Float64 = function(value)
		local n = tonumber(value)
		if n == nil then
			return nil, "number"
		end
		return n
	end
	checks.Int32 = function(value)
		local n = tonumber(value)
		if n == nil then
			return nil, "number"
		end
		if n ~= n then
			return -2147483648
		end
		return if n >= 0 then math.floor(math.min(n, 2147483647)) else math.ceil(math.max(n, -2147483648))
	end
	checks.Int64 = function(value)
		local n = tonumber(value)
		if n == nil then
			return nil, "number"
		end
		return if n >= 0 then math.floor(n) else math.ceil(n)
	end
	checks.Bool = function(value)
		if type(value) ~= "boolean" then
			return nil, "boolean"
		end
		return value
	end
	checks.String = function(value)
		if type(value) == "string" then
			return value
		elseif type(value) == "number" then
			return tostring(value)
		end
		return nil, "string"
	end
	checks.ContentId = function(value)
		if type(value) == "string" then
			return value
		elseif type(value) == "number" then
			return tostring(value)
		elseif typeof(value) == "Content" then
			return rawget(value, "Uri") or ""
		end
		return nil, "string"
	end
	checks.Callback = function(value)
		if value ~= nil and type(value) ~= "function" then
			return nil, "function"
		end
		return value
	end
	checks.any = function(value)
		return value
	end
	checks.PhysicalProperties = function(value)
		if value ~= nil and typeof(value) ~= "PhysicalProperties" then
			return nil, "PhysicalProperties"
		end
		return value
	end
	checks.OptionalCFrame = checks.any
	for _, name in
		{
			"Vector3",
			"Vector2",
			"CFrame",
			"Color3",
			"BrickColor",
			"UDim",
			"UDim2",
			"Rect",
			"NumberRange",
			"NumberSequence",
			"ColorSequence",
			"Font",
			"Faces",
			"Axes",
			"Ray",
			"Content",
			"DateTime",
			"TweenInfo",
			"Region3int16",
		}
	do
		checks[name] = function(value)
			if typeof(value) ~= name then
				return nil, name
			end
			return value
		end
	end

	local function enumCheck(name: string)
		local enum = rawget(Enum, name)
		return function(value)
			local item
			if type(value) == "table" and getmetatable(value) == itemMeta then
				if value.EnumType == enum then
					return value
				end
			elseif type(value) == "string" then
				item = enum.items[value]
			elseif type(value) == "number" then
				item = enum.byValue[value]
			end
			if item then
				return item
			end
			return nil, "Enum." .. name
		end
	end
	local function refCheck(name: string)
		return function(value)
			if value == nil then
				return nil
			end
			if typeof(value) ~= "Instance" then
				return nil, name
			end
			local class = rawget(value, "_c")
			if not class.isa[name] then
				return nil, name
			end
			return value
		end
	end
	local function checkFor(kind: string)
		local check = checks[kind]
		if check == nil then
			if string.sub(kind, 1, 5) == "Enum:" and rawget(Enum, string.sub(kind, 6)) then
				check = enumCheck(string.sub(kind, 6))
			elseif string.sub(kind, 1, 4) == "Ref:" then
				check = refCheck(string.sub(kind, 5))
			else
				check = checks.any
			end
			checks[kind] = check
		end
		return check
	end
	A.checkFor = checkFor -- by the name of a type as api.json has it: "Enum:Material", "Ref:BasePart", "Float32"

	-- ── defaults out of the file ────────────────────────────────────────────

	local ZERO: { [string]: any } = {
		Float32 = 0,
		Float64 = 0,
		Int32 = 0,
		Int64 = 0,
		Bool = false,
		String = "",
		ContentId = "",
		Vector3 = create(0, 0, 0),
		CFrame = T.CFrame.identity,
		Vector2 = T.Vector2.zero,
		Color3 = T.Color3.new(),
		UDim2 = T.UDim2.new(),
		UDim = T.UDim.new(),
		BrickColor = T.BrickColor.new("Medium stone grey"),
		Rect = T.Rect.new(0, 0, 0, 0),
		NumberRange = T.NumberRange.new(0),
		NumberSequence = T.NumberSequence.new(0),
		ColorSequence = T.ColorSequence.new(T.Color3.new(1, 1, 1)),
		Content = T.Content.none,
		Faces = T.Faces.new(),
		Axes = T.Axes.new(),
		Ray = T.Ray.new(),
		Font = T.Font.new("rbxasset://fonts/families/LegacyArial.json"),
	}
	local function number(value: any): number
		return if value == "inf" then math.huge elseif value == "-inf" then -math.huge else value
	end
	local function decode(kind: string, value: any): any
		if value == nil then
			local zero = ZERO[kind]
			if zero == nil and string.sub(kind, 1, 5) == "Enum:" then
				local enum = rawget(Enum, string.sub(kind, 6))
				return enum and enum.list[1]
			end
			return zero
		end
		if string.sub(kind, 1, 5) == "Enum:" then
			local enum = rawget(Enum, string.sub(kind, 6))
			return enum and (enum.byValue[value] or enum.list[1])
		elseif kind == "Float32" or kind == "Float64" or kind == "Int32" or kind == "Int64" then
			return number(value)
		elseif kind == "Bool" or kind == "String" then
			return value
		elseif kind == "ContentId" then
			return if type(value) == "string" then value else ""
		elseif kind == "Vector3" then
			return create(value[1], value[2], value[3])
		elseif kind == "Vector2" then
			return T.Vector2.new(number(value[1]), number(value[2]))
		elseif kind == "Color3" then
			if value[1] > 1 or value[2] > 1 or value[3] > 1 then
				return T.Color3.fromRGB(value[1], value[2], value[3])
			end
			return T.Color3.new(value[1], value[2], value[3])
		elseif kind == "UDim2" then
			return T.UDim2.new(value[1][1], value[1][2], value[2][1], value[2][2])
		elseif kind == "UDim" then
			return T.UDim.new(value[1], value[2])
		elseif kind == "Rect" then
			return T.Rect.new(value[1][1], value[1][2], value[2][1], value[2][2])
		elseif kind == "NumberRange" then
			return T.NumberRange.new(number(value[1]), number(value[2]))
		elseif kind == "BrickColor" then
			return T.BrickColor.new(value)
		elseif kind == "NumberSequence" then
			local points = {}
			for i, p in value[1] do
				points[i] = T.NumberSequenceKeypoint.new(p[1], p[2], p[3])
			end
			return T.NumberSequence.new(points)
		elseif kind == "ColorSequence" then
			local points = {}
			for i, p in value[1] do
				points[i] = T.ColorSequenceKeypoint.new(p[1], T.Color3.new(p[2][1], p[2][2], p[2][3]))
			end
			return T.ColorSequence.new(points)
		elseif kind == "Font" then
			return T.Font.new(value[1], Enum.FontWeight[value[2]], Enum.FontStyle[value[3]])
		elseif kind == "Faces" then
			return if value == 63
				then T.Faces.new(
					Enum.NormalId.Top,
					Enum.NormalId.Bottom,
					Enum.NormalId.Left,
					Enum.NormalId.Right,
					Enum.NormalId.Back,
					Enum.NormalId.Front
				)
				else ZERO.Faces
		end
		return ZERO[kind]
	end

	-- ── classes ─────────────────────────────────────────────────────────────

	A.methods = {} :: { [string]: { [string]: any } } -- what the engine has written: methods[class][name]
	A.properties = {} :: { [string]: { [string]: any } } -- properties[class][name] = { get =, set =, default = }
	A.missing = {} :: { [string]: number } -- methods that were called and are not there

	--[[ Puts methods (functions) and properties (tables with get, set or default) on a class. An engine calls it
	     before the first instance of that class is made. A name the class does not have in Roblox is refused, so
	     that the engine cannot offer the game something that is not there. ]]
	function A.define(className: string, members: { [string]: any })
		local entry = raw.classes[className]
		assert(entry, "no such class: " .. className)
		local methods = A.methods[className] or {}
		local properties = A.properties[className] or {}
		A.methods[className], A.properties[className] = methods, properties
		for name, value in members do
			if type(value) == "function" then
				assert(entry.m and table.find(entry.m, name), className .. " has no method " .. name)
				methods[name] = value
			else
				assert(entry.p and entry.p[name], className .. " has no property " .. name)
				properties[name] = value
			end
		end
	end

	--[[ The class by its name, built on first use, or nil. ]]
	function A.class(name: string): any
		local class = A.classes[name]
		if class then
			return class
		end
		local entry = raw.classes[name]
		if not entry then
			return nil
		end
		local super = entry.s and A.class(entry.s)
		local members = if super then table.clone(super.members) else {}
		class = {
			name = name,
			super = super,
			creatable = entry.n == nil,
			service = entry.v == 1,
			isa = if super then table.clone(super.isa) else {},
			members = members,
		}
		class.isa[name] = true
		for prop, info in entry.p or {} do
			local kind = info[1]
			if kind == "Callback" then
				members[prop] = { callback = true, name = prop, check = checks.Callback }
			else
				members[prop] = {
					prop = true,
					name = prop,
					kind = kind,
					check = checkFor(kind),
					readOnly = info[2] == 1,
					default = decode(kind, nil),
				}
			end
		end
		for prop, value in entry.d or {} do
			local member = members[prop]
			if member and member.prop then
				member = table.clone(member)
				member.default = decode(member.kind, value)
				members[prop] = member
			end
		end
		for _, method in entry.m or {} do
			if type(members[method]) == "function" then
				continue -- told again by the class below (DataStore and GlobalDataStore): the one it has will do
			end
			members[method] = function()
				A.missing[name .. ":" .. method] = (A.missing[name .. ":" .. method] or 0) + 1
				error(string.format("THE TEST ENGINE has no %s:%s yet", name, method), 2)
			end
		end
		for _, event in entry.e or {} do
			members[event] = { event = true, name = event }
		end
		for old, new in entry.a or {} do
			if members[new] then
				members[old] = members[new]
			end
		end
		for method, f in A.methods[name] or {} do
			members[method] = f
		end
		for prop, extra in A.properties[name] or {} do
			local member = table.clone(members[prop])
			for key, value in extra do
				member[key] = value
			end
			members[prop] = member
		end
		A.classes[name] = class
		return class
	end

	return A
end
