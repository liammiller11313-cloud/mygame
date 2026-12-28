--[[
	project — default.project.json and src/ as the tree of a place, the way Rojo makes it.

	The file names say what a thing is: `init.lua` turns its folder into a ModuleScript, `.server.lua` is a Script,
	`.client.lua` a LocalScript, everything else a ModuleScript. The source is read when it is first run.
]]

return function(T: any, A: any, S: any, I: any)
	local P = { unscripted = {} :: { [string]: any } }

	local function set(instance: any, name: string, value: any)
		local member = instance._c.members[name]
		if type(member) ~= "table" then
			-- Not for scripts (Lighting.Technology): kept, so that a test can look at it.
			P.unscripted[instance.ClassName .. "." .. name] = value
			return
		end
		if type(value) == "table" then
			if member.kind == "Color3" then
				value = T.Color3.new(value[1], value[2], value[3])
			elseif member.kind == "Vector3" then
				value = vector.create(value[1], value[2], value[3])
			elseif member.kind == "Vector2" then
				value = T.Vector2.new(value[1], value[2])
			end
		end
		if member.readOnly then
			I.put(instance, name, value)
		else
			instance[name] = value
		end
	end

	local function script(class: string, name: string, path: string)
		local made = I.make(class, nil, name)
		made._path = path
		return made
	end

	--[[ A folder or a file of the project as an instance, or nil when it is nothing Rojo knows. ]]
	local function read(root: string, path: string, name: string): any
		local list = listdir(root .. "/" .. path)
		if not list then
			local base = string.match(name, "^(.+)%.server%.luau?$")
			if base then
				return script("Script", base, path)
			end
			base = string.match(name, "^(.+)%.client%.luau?$")
			if base then
				return script("LocalScript", base, path)
			end
			if string.find(name, "%.spec%.luau?$") then
				return nil
			end
			base = string.match(name, "^(.+)%.luau?$")
			if base then
				return script("ModuleScript", base, path)
			end
			base = string.match(name, "^(.+)%.json$")
			if base and not string.find(base, "%.") then
				return script("ModuleScript", base, path)
			end
			return nil
		end
		local own
		for _, file in list do
			local kind = string.match(file, "^init%.?(%a*)%.luau?$")
			if kind then
				own = script(
					if kind == "server"
						then "Script"
						elseif kind == "client" then "LocalScript"
						else "ModuleScript",
					name,
					path .. "/" .. file
				)
			end
		end
		own = own or I.make("Folder", nil, name)
		for _, file in list do
			if not string.find(file, "^init%.?%a*%.luau?$") then
				local clean = string.gsub(file, "/$", "")
				local child = read(root, path .. "/" .. clean, clean)
				if child then
					I.setParent(child, own)
				end
			end
		end
		return own
	end
	P.read = read

	--[[
		Builds the tree of `root`/default.project.json into the game. `service(name)` gives the instance of a service.
		`only` says which services are wanted (nil for all): a server has no StarterPlayerScripts to run, a client
		has no ServerScriptService.
	]]
	function P.mount(root: string, service: (string) -> any, only: { [string]: boolean }?)
		local project = jsondecode(
			assert(readfile(root .. "/default.project.json"), "no default.project.json in " .. root)
		)
		local function fill(instance: any, node: any)
			for name, value in node["$properties"] or {} do
				set(instance, name, value)
			end
			for name, child in node do
				if string.sub(name, 1, 1) == "$" then
					continue
				end
				local made = I.findChild(instance, name)
				if not made and child["$path"] then
					made = read(root, child["$path"], name)
				elseif not made then
					made = I.make(child["$className"] or "Folder", nil, name)
				end
				if made then
					made._p.Name = name
					if not made._p.Parent then
						I.setParent(made, instance)
					end
					fill(made, child)
				end
			end
		end
		for name, node in project.tree do
			if string.sub(name, 1, 1) ~= "$" and (only == nil or only[name]) then
				fill(service(node["$className"] or name), node)
			end
		end
	end

	return P
end
