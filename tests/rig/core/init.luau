--[[
	core — everything the server engine and the client engine have in common, in one table:

	  T types      Vector3, CFrame, ... , typeof            (types.luau)
	  A api        classes, enums, A.define                 (api.luau)
	  S scheduler  time, threads, signals, errors, step()   (scheduler.luau)
	  I instance   I.make, I.newGame, the tree              (instance.luau)
	  P project    src/ as the tree of a place              (project.luau)
	  E env        the globals of a script, require, run    (env.luau)
	  V services   what both sides' services do alike       (services.luau)

	    local core = loadchunk(readfile(rig .. "/core/init.luau"), "=tests/rig/core/init.luau")()(rig)

	There is one of it in a run. A second game in the same run is I.newGame() after S.reset().
]]

return function(rig: string)
	fastglobals()
	gcstop()
	local function part(name: string)
		local f, message = loadchunk(
			assert(readfile(rig .. "/core/" .. name .. ".luau"), name),
			"=tests/rig/core/" .. name .. ".luau"
		)
		assert(f, message)
		return f()
	end
	local core = {}
	core.T = part("types")
	core.A = part("api")(core.T, rig .. "/core/api.json")
	core.S = part("scheduler")(core.T)
	core.I = part("instance")(core.T, core.A, core.S)
	core.P = part("project")(core.T, core.A, core.S, core.I)
	core.E = part("env")(core.T, core.A, core.S, core.I)
	core.V = part("services")(core)
	return core
end
