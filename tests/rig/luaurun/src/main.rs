// luaurun <script.luau> [args...] : runs one Luau file with a few functions to read and write files.
use mlua::{Compiler, Lua, LuaSerdeExt, MultiValue, Value, Variadic, VmState};
use std::{cell::Cell, fs, process::exit, rc::Rc, time::Instant};

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.is_empty() { eprintln!("luaurun <script> [args]"); exit(2); }
    let lua = unsafe { Lua::unsafe_new_with(mlua::StdLib::ALL, mlua::LuaOptions::new()) };
    lua.enable_jit(std::env::var("LUAURUN_JIT").map(|v| v != "0").unwrap_or(true));
    let compiler = Compiler::new().set_optimization_level(1).set_debug_level(2);
    lua.set_compiler(compiler.clone());
    let g = lua.globals();
    let start = Instant::now();
    let r = (|| -> mlua::Result<()> {
        g.set("readfile", lua.create_function(|lua, p: String| {
            match fs::read(&p) { Ok(b) => Ok(Value::String(lua.create_string(&b)?)), Err(_) => Ok(Value::Nil) }
        })?)?;
        g.set("writefile", lua.create_function(|_, (p, t): (String, mlua::String)| {
            fs::write(&p, &*t.as_bytes()).map_err(mlua::Error::external)
        })?)?;
        // The names in a folder in order, the folders among them with a "/" at the end; nil if it is not one.
        g.set("listdir", lua.create_function(|_, p: String| {
            let Ok(dir) = fs::read_dir(&p) else { return Ok(None) };
            let mut names: Vec<String> = dir.flatten().map(|e| {
                let n = e.file_name().to_string_lossy().into_owned();
                if e.path().is_dir() { n + "/" } else { n }
            }).collect();
            names.sort(); Ok(Some(names))
        })?)?;
        g.set("clock", lua.create_function(move |_, ()| Ok(start.elapsed().as_secs_f64()))?)?;
        // (chunk, nil) or (nil, message)
        g.set("loadchunk", lua.create_function(|lua, (src, name, env): (mlua::String, Option<String>, Option<mlua::Table>)| {
            let bytes = src.as_bytes().to_vec();
            let mut c = lua.load(bytes).set_name(name.unwrap_or_else(|| "=chunk".into()));
            if let Some(e) = env { c = c.set_environment(e); }
            match c.into_function() {
                Ok(f) => Ok((Value::Function(f), Value::Nil)),
                Err(e) => Ok((Value::Nil, Value::String(lua.create_string(e.to_string())?))),
            }
        })?)?;
        // Like loadchunk, for the game's own code. The table env must not be changed for names the code already uses:
        // with that promise Luau looks every global up once and calls math, table and Vector3.new directly (safeenv).
        // typeof and type are left out of it, because the engine has its own.
        let quick = Compiler::new().set_optimization_level(1).set_debug_level(2).set_type_info_level(1)
            .set_vector_ctor("Vector3.new").set_vector_type("Vector3")
            .add_disabled_builtin("typeof").add_disabled_builtin("type");
        g.set("loadgame", lua.create_function(move |lua, (src, name, env, globals): (mlua::String, String, mlua::Table, mlua::Table)| {
            env.set_safeenv(true); globals.set_safeenv(true);
            // Luau looks names up in the thread's globals while it loads, whatever the env: so those are ours meanwhile.
            unsafe {
                lua.exec_raw::<()>(globals.clone(), |l| {
                    mlua::ffi::lua_pushvalue(l, mlua::ffi::LUA_GLOBALSINDEX);
                    mlua::ffi::lua_setfield(l, mlua::ffi::LUA_REGISTRYINDEX, c"luaurun.globals".as_ptr());
                    mlua::ffi::lua_replace(l, mlua::ffi::LUA_GLOBALSINDEX);
                })?;
            }
            let c = lua.load(src.as_bytes().to_vec()).set_name(name).set_compiler(quick.clone()).set_environment(env);
            let made = c.into_function();
            unsafe {
                lua.exec_raw::<()>((), |l| {
                    mlua::ffi::lua_getfield(l, mlua::ffi::LUA_REGISTRYINDEX, c"luaurun.globals".as_ptr());
                    mlua::ffi::lua_replace(l, mlua::ffi::LUA_GLOBALSINDEX);
                })?;
            }
            match made {
                Ok(f) => Ok((Value::Function(f), Value::Nil)),
                Err(e) => Ok((Value::Nil, Value::String(lua.create_string(e.to_string())?))),
            }
        })?)?;
        // From now on the runner's own globals are looked up once too: call it before the engine's own files are loaded.
        g.set("fastglobals", lua.create_function(|lua, ()| { lua.globals().set_safeenv(true); Ok(()) })?)?;
        g.set("jsonencode", lua.create_function(|lua, v: Value| {
            let j: serde_json::Value = lua.from_value(v)?; serde_json::to_string(&j).map_err(mlua::Error::external)
        })?)?;
        g.set("jsondecode", lua.create_function(|lua, s: String| {
            let j: serde_json::Value = serde_json::from_str(&s).map_err(mlua::Error::external)?; lua.to_value(&j)
        })?)?;
        // The table is what Vector3's members and operators are looked up in: a Vector3 is Luau's own vector here.
        g.set("setvectormeta", lua.create_function(|lua, t: mlua::Table| { lua.set_type_metatable::<mlua::Vector>(Some(t)); Ok(()) })?)?;
        // setlimit(seconds?) : whatever runs longer than that from now on without a new call of it is stopped with an error.
        let until = Rc::new(Cell::new(f64::INFINITY)); let seen = until.clone(); let count = Cell::new(0u32);
        lua.set_interrupt(move |_| {
            count.set(count.get().wrapping_add(1));
            if count.get() % 256 == 0 && start.elapsed().as_secs_f64() > seen.get() { seen.set(f64::INFINITY); return Err(mlua::Error::runtime("TIME LIMIT: this has been running for too long without a pause")); }
            Ok(VmState::Continue)
        });
        g.set("setlimit", lua.create_function(move |_, s: Option<f64>| { until.set(s.map(|v| start.elapsed().as_secs_f64() + v).unwrap_or(f64::INFINITY)); Ok(()) })?)?;
        g.set("eprint", lua.create_function(|_, v: Variadic<Value>| {
            let t: Vec<String> = v.iter().map(|x| x.to_string().unwrap_or_default()).collect(); eprintln!("{}", t.join("\t")); Ok(())
        })?)?;
        g.set("exit", lua.create_function(|_, c: Option<i32>| -> mlua::Result<()> { use std::io::Write; let _ = std::io::stdout().flush(); exit(c.unwrap_or(0)) })?)?;
        let a = lua.create_table()?;
        for (i, x) in args.iter().skip(1).enumerate() { a.set(i + 1, x.clone())?; }
        g.set("ARGS", a)?;
        let src = fs::read(&args[0]).map_err(mlua::Error::external)?;
        lua.load(src).set_name(format!("@{}", args[0])).call::<MultiValue>(())?;
        Ok(())
    })();
    if let Err(e) = r { eprintln!("luaurun: {e}"); exit(1); }
}
