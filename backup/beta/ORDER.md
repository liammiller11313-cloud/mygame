# The Beta plan: order for the sketches

The owner of a Roblox zombie shooter asked: "ok draw up the beta plan with sketches". The plan is decided (below). You draw one or two of its sketches. They are looked at
on a Mac and on a phone, one under the other, each with a few lines of text beside it that somebody else writes. The owner is young, loves pictures and detail, and picks
what gets built by looking at them. So a sketch has to make somebody WANT the thing, and it has to be what can really be built.

## The look: one set
Folder `/tmp/claude-0/s/685061719814/scratchpad/beta/kit`: `sheet.css`, `kit.js` (hand-drawn lines), `shot.js` (page to PNG), `example.html` and `example.png` (look at it first).
- Every sketch is one HTML page of 1600 x 1000 made with that kit, in your own folder `beta/s/<your name>/`, shot with `node ../../kit/shot.js page.html out.png` (scale 2: 3200 x 2000).
  From your folder the kit is `../../kit/`. The fonts are in it: Elite for the title, Oswald for tags, Hand (Caveat) for notes, RobotoC for small print.
- Dark drawing paper, one title, one line under it in Hand, the number in the corner (`SKETCH n`), one or two large pictures, and FEW notes: at most seven, each at most six words,
  in Hand at 34 px or larger, with hand-drawn arrows in amber that end exactly at the thing they mean. Nothing may cover a face, a word or another note. Nothing runs off the sheet.
- It is a drawing board, not an advertisement: no slogans, no exclamation marks, plain American English a twelve-year-old reads at once. All words on game screens in CAPITALS as in the game.
- Pictures in it: things of the world are rendered (Blender, below), pages of the game are the REAL ones from the game's own test engine with the new thing drawn into them in the
  same style, so that it looks like the game and not like a web page.

## Tools
- Blender as a Python module: `/tmp/claude-0/s/685061719814/scratchpad/blender/venv311/bin/python -I script.py` (bpy 5.0.1, Cycles on the processor). Queue for every render:
  put `/tmp/claude-0/s/685061719814/scratchpad/b80/guns/slot.sh` in front of the command. 1600 px wide with 48 to 96 samples and the denoiser is enough. Try with 400 px and 8 samples first.
- Models of ours to use: `/home/user/mygame/models/*.glb` (LivingRoom-1: 58 pieces of a home; Gunsmith-1: a workbench with tools; Cutscenes-1: house, street, cabin; Puzzle-1: fuse, gas can,
  key; Guns-1 to 7: every gun). `import_scene.gltf` reads them; list the names first and hide what you do not need. Build the rest from boxes with small bevels.
- Real pictures of the maps, taken in Roblox: `/tmp/claude-0/s/685061719814/scratchpad/beta/shots/` (contact sheets `sheet1.png`, `sheet2.png`, `rooms.png`; the single files beside them).
- Real pages of the game, drawn by its test engine: `/tmp/claude-0/s/685061719814/scratchpad/beta/ui/{menu,hud,touch}/`. More: from `/home/user/mygame`,
  `python3 -I tests/rig/screens.py . <scene> <device> draw=1 out=<absolute folder>` (devices pc1080, iphone14, ipad10; README in `tests/rig`). Read only: change nothing in `/home/user/mygame`.
- Colors and type of the game: `src/shared/Config/UITheme.lua`. Amber 238,170,74; paper cream; near-black brown; red only for danger.

## Must not
No picture of a made-up zombie: either none at all, or one cut out of the tester's real pictures (`shots/c79d7745/special-*.jpg`). No brand, no logo, no fast-food name (Clinton's door
model carries one: never repeat it). No red cross on light ground, no white cross on red; a white cross on green is fine. No real police department. Nothing not fit for a teenager: no
blood in these pictures. No people but the blocky Roblox kind, seen from behind or far away. No names of real players. Nothing about any AI or model.

## The plan the sketches belong to
STOP 1, THE LAST WEEK OF ALPHA: a test evening, a check against cheaters, the owner can remove somebody, new players reach the fight sooner, last call for the ALPHA SURVIVOR badge.
STOP 2, BETA 1, THE HOUSES ARE OPEN: rooms inside VOLT (Zombieville's power plant) and three buildings of Clinton, one reason to go into each; a WHAT'S NEW page with a present for alpha
players; SPRAYS; a RULE OF THE WEEKEND; TRY IT FOR ONE ROUND in the shop.
STOP 3, BETA 2, WITH YOUR FRIENDS: a host page for a server of one's own; a few simple rooms in Zombieville's houses; two buttons change places on a phone; a reward for bringing a friend.
STOP 4, BETA 3, FLY ON: after a win the helicopter can take the team to the next map; THE RANGE, a room to try every gun; emotes; the next season from February 22.

## Hand over
The page, the PNG, the renders. Look at your PNG with the Read tool at full size AND at 420 px width (a phone): is it clear within three seconds what it shows? Mend it until it is.
Say in your answer what in the picture is a guess about the owner's map.
