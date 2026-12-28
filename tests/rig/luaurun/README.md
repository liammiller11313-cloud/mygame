# luaurun

A small program that runs one Luau file, with a few functions to read and write files. It is what the test engine in `tests/rig` runs in.

    cd tests/rig/luaurun && cargo build --release && cp target/release/luaurun /usr/local/bin/

| Function | What it does |
|---|---|
| `readfile(path)` | the text of a file, or nil |
| `listdir(path)` | the names in a folder, folders with a "/" at the end, or nil |
| `writefile(path, text)` | writes it |
| `loadchunk(source, name?, env?)` | the compiled function, or nil and the message; `env` is what its globals are looked up in |
| `loadgame(source, name, env, globals)` | the same for the game's own code, faster: `env` is the script's own small table (its `__index` is `globals`), and neither may change any more for names the code uses. `typeof` and `type` are taken from them |
| `fastglobals()` | the promise that no global that exists already is written again; what is loaded afterwards runs faster |
| `clock()` | seconds since the start, real ones |
| `jsonencode(value)`, `jsondecode(text)` | |
| `setvectormeta(table)` | the metatable of Luau's own `vector`, which is used as Vector3 |
| `setlimit(seconds?)` | what runs longer than that without a new call of it is stopped with an error; without a number there is no limit |
| `eprint(...)`, `exit(code?)`, `ARGS` | |
