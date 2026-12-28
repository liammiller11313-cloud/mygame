--[[
	values — what goes over the wire, as plain tables that JSON can keep: numbers, words, tables, and Roblox's own
	kinds as { ["$"] = kind, ... }. An instance is its number on the tape: { ["$"] = "I", number }.

		local W = values(T, Enum)
		W.pack(value, numberOf)    -- nil when it is of a kind that nobody needs on the other side
		W.unpack(value, byNumber)
]]

return function(T: any, Enum: any)
	local W = {}
	local typeof = T.typeof

	local function put(kind: string, ...)
		return { ["$"] = kind, v = { ... } }
	end
	local PACK = {
		Vector3 = function(v)
			return put("Vector3", v.x, v.y, v.z)
		end,
		Vector2 = function(v)
			return put("Vector2", v.X, v.Y)
		end,
		CFrame = function(v)
			return put("CFrame", v:GetComponents())
		end,
		Color3 = function(v)
			return put("Color3", v.R, v.G, v.B)
		end,
		UDim = function(v)
			return put("UDim", v.Scale, v.Offset)
		end,
		UDim2 = function(v)
			return put("UDim2", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset)
		end,
		NumberRange = function(v)
			return put("NumberRange", v.Min, v.Max)
		end,
		BrickColor = function(v)
			return put("BrickColor", v.Name)
		end,
		EnumItem = function(v)
			return put("EnumItem", v.EnumType.name, v.Name)
		end,
	}
	--[[ `numberOf(instance)` answers the instance's number, or nil when the other side does not have it. ]]
	function W.pack(value: any, numberOf: (any) -> number?): any
		local kind = typeof(value)
		if kind == "string" or kind == "boolean" then
			return value
		elseif kind == "number" then
			if value ~= value or value == math.huge or value == -math.huge then
				return put("number", tostring(value))
			end
			return value
		elseif kind == "nil" then
			return put("nil")
		elseif kind == "Instance" then
			local number = numberOf(value)
			return if number then put("I", number) else put("nil", value._p.Name)
		elseif kind == "table" then
			local out = {}
			for key, each in value do
				out[key] = W.pack(each, numberOf)
			end
			return out
		end
		local f = (PACK :: any)[kind]
		return if f then f(value) else nil
	end
	function W.unpack(value: any, byNumber: { [number]: any }): any
		if type(value) ~= "table" then
			return value
		end
		local kind = value["$"]
		if not kind then
			local out = {}
			for key, each in value do
				out[key] = W.unpack(each, byNumber)
			end
			return out
		end
		local v = value.v
		if kind == "nil" then
			return nil
		elseif kind == "I" then
			return byNumber[v[1]]
		elseif kind == "number" then
			return if v[1] == "inf" then math.huge elseif v[1] == "-inf" then -math.huge else 0 / 0
		elseif kind == "EnumItem" then
			return Enum[v[1]][v[2]]
		end
		return T[kind].new(table.unpack(v))
	end
	return W
end
