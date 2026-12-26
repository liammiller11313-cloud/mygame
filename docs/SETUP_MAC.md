# Getting Fading Light running — macOS (Apple Silicon)

The Rojo Studio plugin is only half of Rojo. The plugin is a *client*; it needs a
Rojo **server** running on your Mac, serving this repo folder. Starting that
server is what "getting Rojo online" means.

## One-time setup

Open **Terminal** (Cmd+Space, type "Terminal").

### 1. Get the code

```bash
cd ~/Documents
git clone https://github.com/liammiller11313-cloud/mygame.git
cd mygame
git checkout claude/fading-light-roblox-game-flg5ig
```

The first `git` command may prompt you to install Apple's command line tools.
Accept it, wait for it to finish, then run the command again.

### 2. Get the Rojo CLI

Your Studio plugin is **7.6.1**, so get the matching CLI. On an M3 you want the
**macos-aarch64** build:

```bash
curl -L -o rojo.zip https://github.com/rojo-rbx/rojo/releases/download/v7.6.1/rojo-7.6.1-macos-aarch64.zip
unzip rojo.zip
chmod +x rojo
```

If that URL 404s, go to <https://github.com/rojo-rbx/rojo/releases>, find v7.6.1,
and download the asset with `macos-aarch64` in its name.

### 3. Get past Gatekeeper

macOS quarantines anything downloaded from the internet and will refuse to run it
with *"cannot be opened because the developer cannot be verified"*. Clear the flag:

```bash
xattr -d com.apple.quarantine rojo
```

(If that says "No such xattr", you're already fine — carry on.)

### 4. Check it works

```bash
./rojo --version
```

Should print `Rojo 7.6.1`.

## Fully automatic — set it up once, never think about it again

```bash
cd ~/Documents/mygame
./scripts/autostart.sh install
```

That installs a launchd LaunchAgent, which is macOS's own "run this for me"
mechanism. From then on, every time you log in: Rojo starts serving this folder,
and the branch fast-forwards itself as commits land. No Terminal window, nothing
to remember, and it restarts itself if it ever dies.

```bash
./scripts/autostart.sh status
./scripts/autostart.sh log
./scripts/autostart.sh uninstall
```

`status` says whether it is running, `log` follows what it is doing (Ctrl+C
stops watching, not the job), and `uninstall` removes it completely.

**The one thing that cannot be automatic** is Studio's end. Click **Rojo** →
**Connect** once per Studio session. A plugin button cannot be pressed from
outside Studio. Check the Rojo plugin's own settings for a reconnect option — if
your version has one, that closes the last gap.

## Or run it by hand

```bash
cd ~/Documents/mygame
./scripts/dev.sh
```

Same thing, in a Terminal window you can watch, stopping when you close it. Rojo
on its own, without the auto-pull:

```bash
./rojo serve
```

You'll see:

```
Rojo server listening:
  Address: localhost
  Port:    34872
```

**Leave that Terminal window open.** That is Rojo being online.

Now in Studio: open your place → click **Rojo** in the Plugins toolbar → **Connect**
(address `localhost`, port `34872`). The whole `src/` tree appears under
ReplicatedStorage, ServerScriptService and StarterPlayer, and stays live-synced
while the server runs.

Press **Stop** in Terminal with Ctrl+C when you're done.

## "Rojo is connected but I'm testing old code"

Rojo syncing and your checkout being current are **two different things**, and
only the first one is automatic. `rojo serve` live-syncs the files on disk
perfectly — if those files are eleven days old, it will put eleven-day-old code
into Studio every time, forever, with every version number checking out.

That is the confusing one, because it is indistinguishable from a bug that will
not die: you get a fix, you test it, the old behaviour is still there.

**One command tells you:**

```bash
./scripts/rojo-doctor.sh
```

It ends with how far behind origin this checkout is, what is blocking the
auto-pull if anything, and the build string this code will print. Compare that
against the line Studio prints on every server start:

```
FADING LIGHT — build 2026-09-04h — server up in 121 ms
```

**If those two do not match, Studio is not running this code** — and nothing
else is worth debugging until they do.

### Why the auto-pull stops

`dev.sh` only ever fast-forwards, and it refuses rather than throwing work away.
Both refusals are quiet by design, which is exactly what makes them easy to miss:

| | What happened | Fix |
|---|---|---|
| **Dirty tree** | You edited files a pull would touch | `git stash && git pull` |
| **Diverged** | You committed here as well as on the remote | sort out the merge by hand |

`./scripts/autostart.sh log` shows it saying so.

### One more thing that can make a tree dirty: Studio itself

If the tree keeps going dirty without you editing anything, and the log is
scrolling errors like these:

```
[ERROR librojo::change_processor] Failed to write file .../src/shared/Enums: Is a directory (os error 21)
[WARN  librojo::change_processor] Cannot remove instance Ref(...), it's from a project file
```

then **Two-Way Sync is on in the Rojo plugin**. Turn it off:

> Studio → Plugins → Rojo → the settings gear → **Two-Way Sync: off**

Sync is meant to go one way — files into Studio. With two-way on, Studio pushes
its own copy of the tree back onto the filesystem. Most of those writes fail
loudly (`src/shared/Enums` is a *folder* holding `init.lua`, and a file cannot be
written over a folder, so it retries forever), but the ones that succeed
overwrite source you just pulled — and then the dirty tree they leave behind
stops the next auto-pull. `rojo-doctor.sh` counts these errors and says so.

If you have already stashed changes you did not make, look before you keep them:

```bash
git stash show -p        # if this is Studio's writeback, not your work
git stash drop           # throw it away
```

## Getting updates

`./scripts/dev.sh` already does this — it checks the branch every 20 seconds and
fast-forwards when there is something new, printing what it pulled. Changes reach
Studio instantly and no reconnect is needed.

It only ever fast-forwards. If you have edited files, or made commits of your
own, it says so once and keeps serving rather than merging or discarding
anything — sort that out yourself and it resumes on the next check.

If you are running `./rojo serve` by hand instead, then it is manual: a second
Terminal tab, and

```bash
cd ~/Documents/mygame
git pull
```

each time. Or run `./scripts/dev.sh --pull-only` in that second tab, which is
the automatic half without starting a second Rojo.

## Updating Rojo

```bash
cd ~/Documents/mygame
./scripts/update-rojo.sh
```

That finds the newest release, replaces `./rojo`, updates the `rokit.toml` pin
to match, and installs the Studio plugin that belongs to the new CLI. To see
what is available without changing anything, add `--check`; to pin a specific
version, pass it: `./scripts/update-rojo.sh 7.7.0`.

**Already downloaded the zip yourself?** Then use it instead of fetching it
again:

```bash
./scripts/update-rojo.sh --from
```

That picks the newest `rojo-*` zip in `~/Downloads` that matches this Mac's
build, or takes a path if you point it at one:
`./scripts/update-rojo.sh --from ~/Desktop/rojo-7.7.0-macos-aarch64.zip`.
Everything after the download is the part that matters — clearing macOS
quarantine, stopping the autostart job so the swap actually takes, repinning
`rokit.toml`, installing the matching plugin — and it is identical either way.

If the new binary turns out not to run, which almost always means the zip was
for a different architecture, your previous Rojo is put back and nothing is
repinned. A Rojo that does not run where a working one used to be is worse than
not having updated.

**Then restart Roblox Studio.** A plugin that is already loaded stays the old
one until Studio closes and reopens, which looks exactly like the update not
having worked.

### Why it always does both halves

Rojo is two programs talking to each other: the CLI serving your files, and the
plugin receiving them. They speak a versioned protocol, so updating one and not
the other does not give you a newer Rojo — it gives you a Rojo that refuses to
connect, with *"protocol version mismatch"*. `rojo plugin install` installs the
plugin build belonging to the CLI that ran it, which is why the script runs it
for you rather than leaving it as a step to remember.

If it ever cannot install the plugin, it says so and exits non-zero rather than
reporting success — a CLI and plugin on different versions is precisely the
state that breaks Connect, and being told it worked is what would stop you
looking there.

### If you switch to Rokit

`rokit.toml` in this repo pins every tool version, and Rokit is the tidier way
to manage them. If your `rojo` comes from Rokit, the update script notices and
steps aside — do it there instead:

```bash
rokit install
rojo plugin install
```

after editing the version in `rokit.toml`.

## When Studio will not connect

```bash
./scripts/rojo-doctor.sh
```

It reports three versions that all have to agree, and says which one is wrong.

The third of them is the one that catches people out. Rojo is not two things,
it is three: the **binary on disk**, the **server process running**, and the
**Studio plugin**. The middle one is separate from the first because a running
process keeps executing the file it started with even after that file is
replaced — so a server started before an update quietly outlives it, and
nothing looks wrong from the outside.

### `rojo serve` versus `./rojo serve`

The `./` is not decoration. `rojo serve` runs whatever your shell finds on PATH;
`./rojo serve` runs the binary in this folder, which is the one
`update-rojo.sh` replaces and the one `rokit.toml` pins. If an older Rojo is
sitting in `/usr/local/bin`, `/opt/homebrew/bin` or a Rokit shim, it wins — so
the update succeeds, the doctor reports the new version, and `rojo serve` goes
on starting the old one. `./scripts/rojo-doctor.sh` lists every copy it can find
and flags the disagreement.

`./scripts/dev.sh` always uses the right one, which is the simplest way not to
have to think about it.

### `attempt to index number with 'protocolVersion'`

That is this exact situation, between 7.6.1 and 7.7.0 specifically.

The two versions disagree about the wire format: the 7.6.1 plugin decodes
`/api/rojo` as JSON, the 7.7.0 plugin decodes it as MessagePack. So a 7.7.0
plugin talking to a 7.6.1 server does not get the friendly "protocol version
mismatch" message that exists for this — it msgpack-decodes a JSON body, reads
the opening `{` as the number 123, and dies indexing it.

The fix is to restart the server so it is the new binary:

```bash
./scripts/restart-rojo.sh
```

There are two ways a server can be running here — the autostart LaunchAgent, or
`./scripts/dev.sh` in a Terminal window — and which you have decides how to
restart it. That is a silly thing to have to know, so that script works it out:
it stops whichever is running, starts it again, and then checks the version by
asking THE SERVER rather than the binary. That the file on disk is new was never
in doubt; whether the thing now listening is, is the whole question.

## Before you press Play

Two scripts, both paste-into-the-command-bar, both read-only:

```
studio-scripts/Preflight.lua        is the PLACE ready
studio-scripts/CheckAnimations.lua  do the animation ids actually work
```

Preflight checks everything the game needs from the place rather than from the
code — assets in the right folders, the map tagged, the rigs actually rigged,
API services on. It separates a **PROBLEM** (something is broken) from a
**warning** (the game works around it, but worse). Every check in it is there
because that exact thing has caused a real bug here at least once, and each time
the symptom looked like a code failure rather than a content one.

CheckAnimations is the other half: it needs the network and its own rig tests,
so it is separate. `studio-scripts/CheckPictures.lua` does the same for pictures: which
ones Roblox refuses to this game, and what wears them. `studio-scripts/CheckCrosses.lua`
says where a red cross is, or may be (docs/MAPS_AND_CRATES.md, "No red cross in a map").

And one for while you play, with the command bar on **Server**:

```
studio-scripts/BodyProbe.lua        what became of each dead zombie
```

Paste it, kill thirty, and it says of every body whether it stayed, flew off, sank,
fell out of the world or was taken away, and why. It only reads.

## Your models are safe

Rojo only manages what `default.project.json` declares — the `src/` tree plus a few
Lighting and Workspace properties. It will not touch `ReplicatedStorage.Assets`,
your Zombieville map, or anything else you have in the place.

## If Connect fails

| Symptom | Fix |
|---|---|
| "Protocol version mismatch" | Run `./rojo plugin install` — it installs the plugin version that exactly matches your CLI — then **restart Studio**. `./scripts/update-rojo.sh` does this as part of updating. |
| Connect button does nothing | The server isn't running. Check the Terminal window still shows "listening". |
| "Address already in use" | A Rojo server is already running. Close the other Terminal window, or use `./rojo serve --port 34873` and enter that port in Studio. |
| Studio can't reach localhost | Studio → Settings → Security → enable **Allow HTTP Requests** for the place. |
