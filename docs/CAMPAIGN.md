# Campaign — what to build, how it plays, how to test it

Campaign is the third mode, on the main menu beside CLASSIC and VERSUS since
alpha52. The team lights the **light towers** along the route, one after
another. Once every tower has been lit, power reaches the **radio mast**. Switch
it on, hold out for two and a half minutes, and the whole team leaves on a
helicopter. In the Backrooms, where there is no sky, the same round is
**[find the way out](#find-the-way-out-the-backrooms)**: lights, an exit door,
and out through it.

Nothing has to be built for it to work. The light tower and the helicopter are
built by the code, and a map with no radio mast sends the signal from its last
light tower instead. What makes it yours is one model per map, the
`Finale Beacon`: the radio mast, which players only ever see called RADIO MAST.

In this doc, in order:

1. How a round goes
2. What to put in a map
3. Testing it in Studio
4. What the Output warnings mean
5. Tuning
6. The Studio playtest checklist

---

## 1. How a round goes

There is no fifteen-minute clock. The waves keep coming, harder and harder,
until the team gets out or goes down. The numbers here are the committed ones,
most of them from `src/shared/Config/CampaignConfig.lua`; section 5 says which
ones you can change.

### The film before it: THE LAST QUIET NIGHT

The first Campaign round you play on a server opens with a film of about a minute: the team at home on the
couch, in the rain, in their own avatars, and you with the remote. You turn on the TV (any key, click, tap or
button; after 5 seconds your thumb does it by itself). An advert for Wally, two dead channels, the news, and then
it is in your own street. After it the round's READY gate is up as always.

- **Skipping it.** Hold SPACE, hold B on a controller, or tap SKIP. From its first second, and only for yourself.
- **Who sees it.** Everybody in the round as it opens who has not had it on this server. A friend who joins later
  gets it with their own first Campaign round, alone; the others are not shown it again.
- **Whoever skips it waits for whoever does not.** The round stands at READY until everybody has pressed it, and
  nobody can press it under a film. The gate's 45 seconds begin when the last film is over. So a film costs a
  team that has all skipped nothing, and at the most 70 seconds (`IntroConfig.Server.Longest`), also with
  somebody who has walked away from their screen: from there on the round goes on without them as it always did.
- **What the radio says as the round begins**, and what is different about tonight, is said again after the film.
- **The team's own way out comes first.** A film the test switch asked for ends as the escape begins.
- **In a first round** it can come with a large SKIP, or a round later: `IntroConfig.FirstRound`, see `FIRST_STEPS.md`.
- **Off.** CAMPAIGN INTRO in SETTINGS, GAMEPLAY, for one player; `IntroConfig.Enabled = false` for everybody.
- **The one in the street** is one of your own Common zombies, if `Assets/Infected/Common` has any. Otherwise a
  plain figure in a coat stands there. The people on the couch are the players' avatars, without their guns.
- **The newsreader** can be somebody of yours. Put the model straight into **ReplicatedStorage → Assets** and call it
  **News Reporter**. He sits at the desk, reads from his papers, looks over for Dana, listens with a hand at his ear and is
  afraid. Your model is only copied. R15 and R6 both do, in any size; one that has no joints stands behind the desk. Only he
  himself comes: a desk, a chair or a camera that stands loose in his model stays away, and so does a Tool in his hand. The
  Output of a player's own screen (F9) says `[Intro] ReplicatedStorage.Assets.News Reporter reads the news`, or why he cannot.
  A painted face opens no mouth, so he speaks with his head and one hand, and he keeps the face he has, a smile too. If he
  is to look afraid the second time he is on, put a second **Decal** into his Head and call it **Scared**.
- **Dana, the reporter,** can be somebody of yours too. Put the model straight into **ReplicatedStorage → Assets** and call it
  **Dana** (`Dana Reporter` will do, a folder in Assets or a place beside it as well). She stands before the barrier in the street,
  and on the Backrooms at the open closet door: speaks into the program's microphone, looks over her shoulder, turns round to
  whoever comes, holds her free hand out against them, and is afraid. Your model is only copied, and everybody comes out one size.
  R15 looks best. R6 does too, with an arm that has no elbow. One that has no joints stands still at a microphone on a stand. Hair,
  hats, a skirt, a **Shirt**, **Pants** and the newer clothes that are meshes over the body come along; what stands loose around
  her, a light, a script and a Tool in her hand do not, and the microphone is the film's own. The Output of a player's own screen
  (F9) says `[Intro] ReplicatedStorage.Assets.Dana reports from the street` (or `from the house`), or why she cannot; without her
  the plain Dana is there. If something of her was left out because nothing holds it, that is named there too: weld it to her.
  A second **Decal** in her Head called **Scared** is her face from the moment she has looked over her shoulder: at 0:24 in the
  street, at 0:22 on the Backrooms. Upload it from your own account.
- **The room and the street.** Without anything from you the film builds them out of Roblox's own parts. The better ones,
  modeled in Blender, are in two files: the living room in `models/LivingRoom-1.glb`, and the house's front with the street
  in `models/Cutscenes-2.glb`, which brings the helicopter of the escape as well. Import each once, as below, and the films
  use them from the next time you press Play. A piece you delete out of one, or that has lost its pictures, is built out of
  parts again.
- **Seeing it now.** In Studio, from the server's command bar: `workspace:SetAttribute("FL_DebugTest", "Intro")`.
  In any mode, and in the lobby too.
- **Changing it.** `src/shared/Config/IntroConfig.lua` is its script: every shot, line, flicker and place, with
  its time. On the Backrooms the news has lines of its own (`WayOutLines`).
- **The voices** are one recording with every line in it, acted and cut to the film's times: `sounds/FilmVoices-3.ogg`.
  Upload that one file as audio, let this experience use it, and put the sound into **ReplicatedStorage → Assets** under
  the name **News Voices** (the name it has as a file, `FilmVoices-3`, will do too). The next film speaks out of it. A
  folder in Assets or a place beside it is fine, and instead of a sound its number can stand in
  `src/shared/Config/IntroReel.lua`, behind `id`. That file also says where in the recording each line is, so the two belong
  together: a newer recording brings a newer `IntroReel`. The film knows its recording by its length. An older one beside it does no
  harm, and one that is there alone is not played with the wrong words in it: the Output says which file it wants. So do not cut the
  file, and do not make it louder or longer.
  The Output of a player's own screen (F9) says `[Intro] the people on the TV speak out of the recording News Voices`. Where
  Roblox does not give it out (not approved yet, or not allowed in this experience) it says that instead, and the film is
  spoken by Roblox's own voices, as it is without a recording.
- **Without the recording** `Voices` in `IntroConfig` says which of Roblox's voices the newsreader, Dana and the advert have.
  `workspace:SetAttribute("FL_DebugTest", "Voices")` plays them and the others, on the TV, one after another, with their
  numbers on the screen (`Voices:Newsreader`, `Voices:Dana`, `Voices:Advert` for one of the three). A recording of
  one line by itself comes before both of these (`AudioConfig.IntroVoice`, with the words in `docs/AUDIO_NEEDED.md`); one that
  does not load is named in the Output, and the line is said as if it had none. A line with a dash at its end is broken off there on
  purpose. In a round somebody plays alone the film uses six of the seven lines Roblox speaks in a minute, so a film
  in those voices that is started again within the minute may be silent in places. Every line is on the screen as well.
- **On the Backrooms** Dana says her lines low, in a quiet house, and she is gone in the middle of the last one
  (`WayOutHow`). No zombie is heard on that TV: nothing is seen in the closet, and that is the fright of it.

**Bringing the models in**, each file once:

1. In Studio, with the place open and not playing: **Import 3D** (on the Home tab, or under File), and pick
   `~/Documents/mygame/models/LivingRoom-1.glb`, or `Cutscenes-2.glb` in the same folder.
2. Leave every setting as it is, and press **Import**. It takes a minute: 58 meshes in the one, 41 in the other, and their
   pictures are in the file.
3. A model `LivingRoom-1` (or `Cutscenes-2`) stands in the **Workspace** now. Drag it into **ReplicatedStorage → Assets**
   (beside your guns in **Weapons** is fine too), and save the place.
4. Press Play. The Output says what came:

   ```
   [Fading Light] the living room of the Campaign's film is the one out of LivingRoom-1.glb: all 58 pieces.
   [Fading Light] the street of the Campaign's first film is the one out of Cutscenes-2.glb: all 25 pieces.
   [Fading Light] the helicopter of the escape is the one out of Cutscenes-2.glb: all 16 pieces.
   ```

   With fewer it names the ones that are missing. If it says nothing about one of them, that model is in neither Assets
   nor the Workspace.
5. Watch the films. What each player's screen had in time is in that screen's own Output (F9 in the live game):

   ```
   [Intro] 83 of 83 meshes of the house and its street are here
   [Cutscene] the helicopter out of Blender flies, all 16 meshes of it
   ```

   One that was not there in time is named, and is built out of parts in that film.

**If `Cutscenes-1` is in your Assets**, from before alpha 79: its helicopter has a red cross on each side and a red
first-aid box in its cabin. The red cross is a protected emblem and may not be in a game, so on that helicopter the game
covers all three, with a **life ring** on a white plate and with a green box, and the Output says so. `Cutscenes-2.glb` is
the same file with the life rings and the green box painted on. Import it as above. While both are there the new one is
used, whichever of them the game finds first, and then `Cutscenes-1` can be deleted from Assets. The house and the street
are the same in both. For a picture with no red cross in it, a thumbnail or an ad, take one from alpha 79 or later.

A screen asks for the house and the street while the lobby counts down to a Campaign round, and for the helicopter
twenty seconds into the round and again as its last wave ends. The first film waits up to three seconds in the black for
what is still on its way, the escape for nothing.

What they are painted with comes only when they are drawn, so they are drawn where nobody sees it: the house and the street
behind the menu and behind the film's black, which lasts about a second longer for that (up to three and a half for somebody
who saw no lobby before), and the helicopter in a corner of the glass, early in the round and again from the finale on.

They are never seen in a map: when the game starts they are taken out of wherever they lie, and kept ready for the films.
How big one came in, how it is turned and where it stands do not matter. Do not rename the meshes or join them. When a
newer file comes, delete the old model and import that one.

### Step by step

1. **Prep.** The ready gate (up to 45 s) and the 15-second prep are Classic's. The
   first time somebody plays Campaign, `TONIGHT'S JOB` is there in place of
   REQUISITIONS: light the towers, switch on the radio mast, hold out, in three
   pictures, with `READY` and `SHOP` under them.
   Every light tower is already standing down the route, dark and locked, so you
   can see the whole journey. The arrow points at `LIGHT TOWER 1`, usually 50 to
   160 studs from where you start. RADIO: *"Light towers are dark up the road.
   Get them burning and the radio mast gets power."*
2. **Wave 1 unlocks tower 1, sealed.** (Tower 1 asks for a fuse, fuel or a signal,
   another one every round; say it is the fuse.) A blue-grey ring appears on the ground
   round it, 14 studs out, a thin orange beam has stood over it since the prep, and an open junction
   box on its generator, beside its control panel, says what is wrong: `NO FUSE`,
   under a red lamp. RADIO: *"Light tower 1 is missing its fuse. There's a spare
   close by. Find it."* A sign reads `FUSE` and stands over an amber circle on
   the ground 20 to 50 studs away.
3. **Its puzzle.** Find the fuse, carry it back, fit it at the junction box and
   connect the wires behind it, a small board of its own (*Connect the fuse*,
   below; every tower has its own puzzle, each harder than the last: *Its puzzle first*). The box reads
   `READY` under a green lamp, the card stamps `LIGHT TOWER 1 READY`, the ring
   turns white, and RADIO says *"Light tower 1's got power. Stand in the
   white circle to light it."*
4. **Stand in the ring.** The first person in starts the bar. The generator
   cranks loud enough to hear 260 studs away, and the horde nearby comes for it.
   With the whole team in the ring, tower 1 takes 12 seconds.
5. **It lights.** The lamps blaze warm white, a thick beam goes 140 studs up, the
   generator hums, and supplies drop on the ground in front of its control panel.
   RADIO: *"Light tower 1 is lit. We can regroup there."* **Three seconds later
   the next tower unlocks, sealed with its own puzzle.** And it buys peace: for 18
   seconds nobody new comes, so the team can heal, share and walk.
6. **On to the last tower.** Each tower asks for its puzzle first, then its
   charge. Tower 2 and later towers call a second crowd when the bar is half
   full, and a panic horde for a team of three or more; for one or two players the
   wave's own wall comes for the noise. The waves keep coming the whole time.
7. **Every tower lit.** The radio mast's red lights come on dim and breathing
   (standby), a glowing power line runs from the last tower to the mast's switch
   for 6 seconds, and the sign reads `RADIO MAST`. RADIO: *"That's every light
   tower. Power's flowing to the radio mast. Get to it and switch it on."* From here on
   no other server sends anybody into the round; a friend who is on this one can
   still join it (below). The waves still come while you walk there.
8. **POWER ON.** Hold interact at the mast's `Power Switch`: 3 seconds alone, 3.5
   for two, 4 for three or more. A hit cancels the hold. The red lights blaze and
   flash like an airport mast, the breaker slams in, any random event that is
   running stops, the horde within 220 studs streams toward the mast, and a team
   of three or more gets a panic horde on top. RADIO: *"The mast is live!
   Chopper's two and a half minutes out. Hold them off!"*
9. **The finale.** 150 seconds, three waves back to back, no breathers (below).
10. **The escape.** If the team has not been wiped out when the third finale wave
    ends, the helicopter comes: 30 seconds of film, and everybody boards (below).
11. **ESCAPED, then the menu.** The results poster says ESCAPED for 20 seconds,
    with the whole team on it, then everybody goes back to the main menu, with no mode picked and no
    countdown running. A Campaign round never runs straight into another: the
    next round starts when somebody picks a mode (below).

A team wipe at any point loses the round, as in Classic. Nothing about a tower,
its puzzle, the mast or the helicopter can lose it.

### Lighting a tower

A tower that unlocks is **sealed** until its puzzle is done. Then its ring turns
white and the team charges it by standing in the ring.

#### Its puzzle first

A sealed tower's ring is blue-grey and takes nobody: nobody standing in it counts,
and its bar cannot start. A junction box bolted to the tower's generator, beside
its control panel, in the same paint and with its door folded open, says what is
wrong on its little screen, under a red lamp, and RADIO says it too. Below the
screen is what wants doing: an empty fuse socket, a filler neck, a lock, a keypad, a row
of named switches, torn wires, four lamps, a radio or a pull cord. Solve it and the box reads `READY` under a green
lamp (`LIT` once the tower is), the card stamps `LIGHT TOWER 1 READY`, RADIO says *"Light tower 1's got
power. Stand in the white circle to light it."*, the ring turns white, and the tower
charges exactly as below. A tower that goes out and is relit never asks again.
There is no XP for a puzzle.

**The ladder.** Every round deals the towers other puzzles, and every tower you light
makes the next one harder. Tower 1 is level 1, and each tower's level is one more than
the towers lit before it, up to 5; one that went out and is lit again does not count
twice. No puzzle comes twice in a round. Tower 1 has one of the three that explain
themselves (the fuse, the fuel or the signal), never the one the round before began
with. After it the towers take turns between something to **walk** for and a **board** at
the box, so every round has both. With `TowerPuzzles.Ladder.Enabled` off it is as it was
before: the fuse, the code, the switches and two wiring boards, none harder than the first.

| Puzzle | The box says | RADIO says (as at tower 1, 2, 3 …) | What you do |
|---|---|---|---|
| Fuse | `NO FUSE` | *"Light tower 1 is missing its fuse. There's a spare close by. Find it."* | **The fuse.** A spare fuse, a small glowing cartridge, lies in an open olive case marked SPARES. `TAKE FUSE`, carry it back, and `PUT IN THE FUSE` at the junction box (anybody without it reads `NEEDS A FUSE` there, and where the fuse is). It takes no slot and changes nothing else: you keep your guns, your items, Wally and your speed, teammates see it glowing at your hip, and their card says `COVER NAME TO THE TOWER`. Go down, get pinned, die or use LEAVE MATCH and it drops where you were, with a small amber circle on it and the stamp `THE FUSE IS DOWN`; hanging from a ledge keeps it. A respawn or a defib, or leaving the server, drops it where you were last seen. Over water, or with no floor under you, it goes straight back to its case, and so does a fuse left on the ground for 45 seconds. Stay within 3 studs of one spot for 45 seconds with it (jumping on the spot does not count as moving) and you put it down at your feet: `YOU PUT THE FUSE DOWN`. Putting it in ends all of that: the fuse stays in the box, and its wires come up on your screen (*Connect the fuse*, below). |
| Fuel | `CANS 0 / 2` | *"Light tower 1's generator is dry. There's fuel close by. Bring it back and pour it in."* | **The fuel.** Red cans with a glowing band stand nearby, each in an amber circle of its own. `TAKE FUEL` and carry it as you would the fuse (at the hip, in no slot, one to a player, dropped by everything that drops the fuse). At the box `HOLD  POUR IN THE FUEL` for 2.5 seconds. Let go, or be clawed, and what you poured stays poured: whoever has the can next goes on from there. The box and the card count them. With friends, everybody can fetch one at once. |
| Key | `NEEDS KEY` | *"Light tower 2's box is locked, and one of them has the key. Kill him and take it."* | **The key.** One plain zombie walks about in an amber circle near the tower with a key over his head, an outline round him and the sign on him wherever he goes. Kill him with anything: he drops the key, `TAKE KEY`, and `PUT IN THE KEY` at the box. He has more health than the others, counts as a kill and pays like one. He cannot be lost: he keeps to his circle, another one has the key if he falls off the map, and after three minutes alive the key simply lies in the circle. |
| Code | `LOCKED` | *"Light tower 2's box is locked. Somebody left the code on a note close by. Find it."* | **The code.** A note on a clipboard, nailed to a stake with a lantern on it, has the box's 3-digit code. `READ CODE NOTE` opens it on your screen (the world stays sharp behind it); the first to read it calls the code out (*"The code's 4 1 7."*), and every card shows it. Then `TYPE THE CODE AT LIGHT TOWER 2` at the box opens a keypad, `LIGHT TOWER 2 · PANEL`, with the code on it (`THE NOTE SAYS 4 1 7`, or where to find it until somebody has): type the code on it, or with your keyboard's number keys and Enter. A wrong code says `WRONG CODE` and makes you wait a second; five wrong in a row say `PANEL LOCKED` and lock the keypad for you, and only you, for 10 seconds. The right code from anybody opens it, read or not: `PANEL UNLOCKED`. |
| Switches | `SWITCH FAULT` | *"Light tower 3's switches go in a set order. It's on a tag close by. Find it."* | **The switches.** A tag on a stake with orange flagging lists four switch colours in the order to set them. `READ SWITCH TAG` (the first reader calls the order out, *"Switch order: BLUE, RED, YELLOW, GREEN."*, and every card shows it), then `SET THE SWITCHES AT LIGHT TOWER 3` at the box opens four switches, the order over them, each in its colour with its name on it: `LIGHT TOWER 3 · SWITCHES`. Set them in the tag's order (the number keys work too): `SWITCHES SET`, and the box's own handles go down. A wrong order says `WRONG ORDER. START AGAIN` and makes you wait 1.5 seconds, and never says which one was wrong; three wrong in a row lock them for you for 8 seconds. |
| Wiring | `WIRING FAULT` | *"Light tower 4's wires are shot. Fix them in the box on its side."* | **The wiring.** One generator panel at the box, as on Zombieville: `FIX THE WIRES AT LIGHT TOWER 4` opens `LIGHT TOWER 4 · LOOM SPLICE`, `BUS VOLTAGE` or `PHASE ALIGN`, three puzzles in one look. A wrong answer says `FAULT — TRY AGAIN` and brings the same panel back, to try again after 1.5 seconds; the right one says `WIRING FIXED`. There is nothing to find, so the sign stays on the box. |
| Signal | `NO SIGNAL` | *"Light tower 1 lost its signal. The box plays it for you. Play it back."* | **Repeat the signal.** Four lamps light up one after another; press them in the same order. The row gets longer. |
| Radio | `OFF THE AIR` | *"Light tower 2 is off the air. Tune it in at the box on its side."* | **Tune the signal.** Turn a knob until the wave is clean, and lock it. |
| Cord | `ENGINE OFF` | *"Light tower 2's generator won't start. Pull the cord at the box on its side."* | **Start the generator.** Hold the cord and let go while the needle is in the green. |

Tower 4 only comes on a route of 900 studs or more, or with four markers; tower 5 only
with five.

What a level does (level 1 of the ones that were there before is what it always was):

| Level | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Fuse: its board | 4 x 3, 8 to 14 turns | 4 x 3, 10 to 16 | 5 x 3, 12 to 18 | 5 x 4, 13 to 19 | 5 x 4, 16 to 23 |
| Fuel: cans (alone never more than 2) | 1 | 2 | 2 | 3 | 3 |
| Key: his health, and how many stay round him | 2 times, 0 | 2.5 times, 0 | 3 times, 2 | 4 times, 3 | 5 times, 4 |
| Code: digits | 3 | 4 | 4 | 5, on two halves | 5, on two halves |
| Switches | 4 | 5 | 5 | 6 | 6 |

The boards get longer the same way, each in its own (`Level/Generators`).

**The torn note.** From level 4 on the code's note is in two pieces, each in a circle of
its own, and each says its own digits and where they belong: `4 _ 7 _ _`. The first
one read, the card says `HALF THE CODE, FIND THE OTHER HALF` with `YOU HAVE 4 _ 7 _ _` under it.
The second one read, every card has the whole code. Two of you can take one each.

A wrong answer at the box also flashes its lamp and screen and buzzes. The waits
and lockouts are each player's own, so a teammate can try while you wait. A press
the game turns down says why: `STEP UP TO IT` (too far away, or not on your
feet), or `SOMEBODY ALREADY HAS THE FUSE` when two of you press TAKE together.
An open keypad or panel closes when somebody else solves its puzzle, and an
answer sent just after their solve comes back `ALREADY DONE`. What is right on a
board stays there when you close it and open it again, and when a phone turns with
it open: only a wrong try takes something away.

**Connect the fuse.** `PUT IN THE FUSE` leaves the fuse in the box for good and opens
`CONNECT THE FUSE` at once: twelve tiles, four across and three down, with the
fuse on their left and a lamp on their right. On each is a piece of wire, turned
some way. Turn a tile a quarter with a tap or a click (right click turns it back;
on a gamepad the stick or the D-pad moves, A turns and X turns back). You see the
current go: every wire it reaches is lit and moving, and it sparks where it stops.
When it gets to the lamp you are done, with nothing more to press: a surge runs
down the line, the lamp strikes on, and in the world the fuse in the box lights
up with a spark and hums from then on. It is about a dozen turns, ten to twenty
seconds for somebody new. Every round deals a new board, never solved as dealt and
never solved by a single turn.

The horde does not wait. Close the board, walk off or go down and you are back in
the fight at once, and what you turned stays turned. Nobody has to carry the fuse
again: the box reads `CONNECT IT` under an amber lamp, a small amber circle lies at
its foot, the card says `CONNECT THE FUSE` with the sign on the box, and anybody on the team
gets the board with `CONNECT THE FUSE` at the box, just as it was left. Two can
work at it at once, each on their own copy: the first lamp lit is the one that
counts. A fuse still not connected two minutes after it went in connects by itself.

**The clean job.** Do a tower's puzzle without a wrong try and the tower starts with 30%
of its bar full and everybody in the round gets $50: the card stamps
`CLEAN JOB! +$50 EACH, 30% CHARGED`. A wrong try is a wrong code, order or answer by
anybody, a wrong lamp, a LOCK on nothing or a pull that missed, and a can or the key
dropped on the way. For the fuse it is the turns: light the lamp in no more than four
over the fewest its board needs. The small
lights beside `BONUS $50` on the board are the turns you still have for it. Care
gets it about four times in five, hurry one time in three. (With the ladder off only the
fuse has a clean job.)

**The amber circle.** For the fuse, a can, the note and the tag, the sign reads `FUSE`,
`FUEL`, `CODE NOTE` or `SWITCH TAG` and stands over the middle of an amber circle on the
ground, 9 studs from its middle to its edge, with a 14-stud amber column of light
standing in it. The thing is inside the circle, 3 to 7 studs from its middle and
never on it, and glows a little. From 24 studs the sign leaves the circle's middle
for the thing itself, and stays on it until you can press for it: with the thing
behind you it stands beside the crosshair with an arrow the way to turn. From 60
studs the thing has an outline. Once the fuse is taken or the note or tag is read,
the circle goes and the sign stands over the box. The note or tag is then in
everybody's NOTES until that box is open, so nobody walks back for it. A dropped fuse gets a smaller
circle, 5 studs out, centred right on it, and the sign goes to that. So does the
junction box once the fuse is in it, until it is connected. Where there are two
or three things to find each has its own circle, and the sign stands at the one nearest
to you. The one with the key has a circle of 14 studs, and the sign is on him.

**Where the fuse, the cans, the note and the tag go.** The game picks the spot at prep and
puts the thing there when the tower unlocks: 20 to 50 studs from the middle of the
ring (about 32 where it can), on the side the team comes from (the control
panel's side), on floor within 6 studs of the ring's height, in the open where it
can, and with a clear walk to it from the edge of the ring: no step up of more
than 2.5 studs, no drop of more than 4, nothing in the way at knee or chest
height. Never on anything named `Roof`, `Wall` or `Ceiling`, in water, inside a
wall or a prop, within 22 studs of another tower, 14 of the radio mast, 10 of
Wally, 12 of the start or 10 of another tower's puzzle spot. An item pad under the
spot stays empty for the round, and so does one under the spare it moves to (from
the unlock on) and one on the floor beside the junction box (from prep). If the
spot is blocked by the time the tower unlocks (debris, a fallen wall, or an item
lying on it: a medkit, Wally, a dropped gun), the first clear spare among the up
to five chosen with it is used. Where nothing fits it goes just outside the ring
(16 to 18 studs out), and failing that right beside the junction box, with no
circle (the sign is on the thing itself). A tower is never sealed for good, and a
`Light Tower Puzzle Spot` marker (section 2) beats all of this.

At the box somebody new needs 10 to 25 seconds at level 1 and 25 to 45 at level 5, and
what has to be fetched adds its walk; a 3-tower round is about two minutes longer than
with none. A board nobody gets done lets the tower through four minutes after it was
first opened, with no bonus. Random events go on while you work one
(*Everything else in a Campaign round*, below). With `TowerPuzzles.Enabled` off, or
`Debug.SkipPuzzles` on, no tower asks for a puzzle: each one unlocks straight to
its white ring, and RADIO says *"Light tower 1's got power …"* at once.

#### In the ring

You are working a tower when you are on your feet (not down, hanging, pinned,
dead or watching) inside its white ring: within 14 studs of the middle across, and
10 studs up or down. Standing on the trailer counts.

| Tower | With the whole team in the ring (up to four) |
|---|---|
| 1 | 12 s |
| 2 | 16 s |
| 3 | 20 s |
| 4 | 24 s |
| 5 | 28 s |

Fewer people in the ring is slower. In a team of four, three in the ring take
1.25 times as long, two take 1.7 times and one takes 2.5 times. In a team of
two, one alone takes 1.5 times as long. Alone, you are the whole team. In a team
of five to eight, any four in the ring light it at full speed, so the rest can
guard.

- **The bar never goes back down.** A tower left half lit is still half lit when
  you come back to it.
- **Zombies in it stop it.** The bar stops while the horde in the ring is 2 or more ahead of
  the people in it. A Common or a special counts 1, a Tank, Metallic or Bacteria
  Monster counts 6, and a Witch or a sleeping Common never counts. Alone, 3
  zombies stop you; four of you are stopped by 6. One Tank stops a crew of four.
- **It is loud.** The moment the bar starts, live Commons within 150 studs come
  for it: up to 4 for a solo player, 6 for two, 8 for three, 10 for four or more.
  On towers 1 and 2 (not on a relight), RADIO says *"That thing's loud. They'll
  hear it!"*
- **Half way**, on tower 2 and later (the first time only), another crowd comes
  from 180 studs, and a panic horde starts: one wave for three to five players,
  two for six to eight. For one or two players it is the wave's own next wall that
  comes now, howl and all, and not one more.
- **A light buys peace.** The first time a tower comes on, nobody new is sent for 18
  seconds, neither horde nor special, and the next wall waits behind it. Not in the
  finale.
- **Supplies**, the first time each tower lights, on the ground 3 studs out from
  its control panel:

| Tower | Drops |
|---|---|
| 1 | Pain Pills |
| 2 | Medkit and Pipe Bomb |
| 3 | Medkit and Molotov |
| 4 and 5 | Medkit and Pain Pills |

#### How many, and where

Three towers, or four when the map's route is 900 studs or longer, or exactly
one per `Light Tower Spot` marker you place (up to five; section 2). Without
markers the game spreads them along the route, aiming at about a fifth, a half
and four fifths of the way (three towers): tower 1 50 to 160 studs from the
start, every tower at least 90 studs from every other, each further along the
route than the last, and no more than 300 studs of route between neighbours. It
always stands them on floor (never on anything named `Roof`, `Wall` or
`Ceiling`), never within 40 studs of the start or 20 of Wally, and it prefers
open, level ground with sky overhead and room for the trailer. A map with no
route is measured straight out from the start instead (aiming at 100, 220 and 340
studs), from its supply-drop parts, item pads and a ring of spots round the start
out to 250 studs (rings 60, 120, 180 and 240 studs out), plus infected spawn nodes
and the ground in front of ammo crates. A slot where nothing fits is skipped, and
the round has one tower fewer.

**Never under a tree.** Nothing solid may hang over where a tower's lamps will
be: a tree's canopy (leaves you can walk through count, since they still hide the
light), an awning, a balcony, a bridge, anything within 40 studs over the lamp
heads, 10 to 12 studs up. Invisible parts and anything thinner than a stud (a
power line, a guy wire, a lamp post's arm) do not count, and neither does a
building beside the trailer that its lamps never stand under. A spot with
something over it is moved to the nearest spot round it, up to 16 studs away,
that passes every other test with open sky over its lamps and that you can walk
to from it in a straight line (a fence, a hedge or a wall in between rules a spot
out; a kerb does not). Where nothing near it is clear, it is used only when no
clear spot fits that tower's place in the route at all, though still before a
spot where the trailer would hang over a ledge or stand in a wall, so a covered
spot never costs the round a tower, and the Output says so once the tower is up
(section 4). The covered spots nearest where the towers are aimed are moved
first, and on a heavily wooded map the rest are left where they are once about
190 spots round them have been tried, so the prep never stalls on the search. A
part with CanQuery off is invisible to this test, as it is to every ray in
Roblox.

### When a light goes out

A lit tower can be put out two ways:

- **Knocked out:** a Tank, Metallic or Bacteria Monster stands in its ring for
  2.5 seconds. The tower's pip on the card flashes red from the moment it steps
  in, the card reads `LIGHT TOWER 2 UNDER ATTACK`, and at 1.2 seconds RADIO warns
  (*"The Tank is on light tower 2!"*, at most once every 20 seconds per tower).
  Pull the boss away.
- **Overrun:** Commons crowd its ring with nobody standing in it, for 8 seconds:
  6 of them for a solo player, 7 for two, 8 for three, 9 for four, 10 for five
  or more. The pip flashes and the card reads `IS UNDER ATTACK` for this too.

When it goes out, the lamps, beam and hum stop, sparks fly, black smoke pours
from the built-in tower's exhaust, RADIO says *"We lost
light tower 2. The dark's spreading!"* and the card stamps `LIGHT TOWER 2 WENT OUT`.
Six seconds later the ring is white again and you can relight it in **half** the
time (6 seconds for tower 1 with the whole team). A relight never asks for the
puzzle again. It still draws a crowd, but never a panic horde, and drops no second
set of supplies.

**A tower that has been lit counts toward the finale for good.** Losing it never
locks the radio mast again. It only makes the night harder: for every tower that
is out, the horde is 10 % bigger and spawns 10 % faster (30 % at most), and the
sky goes a notch darker, until you relight it.

### Lit towers are your checkpoints

- **Respawns.** At each breather, dead teammates come back with 30 health and one
  fall against them, beside the lit tower nearest the team, or at the map's start
  when none is lit. Somebody a friend got up is better off than that.
- **Joining mid-round.** Before wave 1, and in any breather, a newcomer who picks
  CAMPAIGN is in at once, at full health. In a wave they watch, and drop in at
  the next breather beside the lit tower nearest the team (at the start if none
  is lit); their screen counts down to it, `YOU JOIN IN 0:42`, and the team is
  told they are coming. The finale has no breathers, so there they join as its
  next wave starts (`YOU JOIN AT THE NEXT WAVE`). In its last wave they only
  watch, and once the escape has started nobody new is let in: *"This Campaign
  round is too far in. Pick a mode again when it ends."* Nobody goes from a
  Campaign round straight into the next one (see *After*), so a watcher who is
  not going to drop in reads `PICK A MODE AGAIN WHEN THE ROUND ENDS`. All of this
  is for people on this server. The matchmaker stops sending strangers here from
  others as soon as every tower has been lit.
- **A dropped connection is not leaving.** Somebody whose connection drops, or who
  quits the game, and is back on the same server while the round is still
  running is put back in it as their game finishes loading, with nothing to pick:
  at the next breather, or at once if one is running (in the finale, as its next
  wave starts). They come back with the lives they had left and 30 health, and as
  many falls behind them as they had, so nothing is gained by it. Nothing they had
  done is lost by it either: their kills, how far their orders had got, and their
  pay for the round all go on from where they were. Dropping out
  and coming back in the same breather means waiting for the next one; whoever
  was out of lives stays out; and whoever died in the finale stays dead in it
  until the escape, as they would have. In the finale's last wave there is no way
  in left, so they watch it, and are stood up for the escape with the dead.
  (Whoever went while the map was loading, or in the prep with nothing spent, is
  in at once before wave 1 and at the next breather after it, at full health.)
- **LEAVE MATCH is final.** Somebody who uses it after wave 1 has started is not
  dropped back in, whether or not they leave the server as well; they can watch
  the rest of the round and pick a mode again once it ends. (In the prep, with
  nothing spent, they can change their mind: they are back in at once.)
- **No sleeper nest** is laid within 80 studs of a lit tower. The nests lie on the way instead: as
  near to the next tower as a crate or a shelf allows, and never within 25 studs of what opens it.
- **Light.** Lit towers and the radio mast stay lit through a Blackout or a Power
  Failure: islands of light. On a map with no `Events/Lights` the blackout takes
  the map's own lamps, found by the game, and never the towers, their puzzles or
  anything inside the mast (docs/RANDOM_EVENTS.md).

### The finale

| Finale wave | Announced as | Length | Boss |
|---|---|---|---|
| 1/3 | THEY HEARD THAT | 40 s | none |
| 2/3 | HOLD THE MAST (HOLD THE LINE on a map with no radio mast) | 50 s | a Tank |
| 3/3 | CHOPPER INBOUND | 60 s | Classic's last-wave roll: an Apex Tank or a Metallic (an even chance), and about one round in six a rare Harbinger boss instead |

- The waves scale with the size of the team, like every other wave.
- Every 15 seconds the horde within 180 studs is pulled toward the mast.
- At 60 seconds left RADIO says *"Chopper's a minute out!"* and the card stamps
  `CHOPPER ONE MINUTE OUT`; at 10 seconds, *"Chopper's here. Hold on!"*, and the
  wave box's clock turns red.
- No random event starts, and the sky stays close to full night.
- Finishing POWER ON during a breather ends the breather at once.
- A wipe in the finale loses the round: *THE DARK TOOK YOU AT THE MAST.* (on a map
  with no radio mast, *THE DARK TOOK YOU BEFORE THE CHOPPER CAME.*)

### The escape

When the third finale wave ends with the team alive, every screen in the round
fades to black in a fifth of a second, and under that black (the server waits up
to a second for every screen to say it has):

- the horde vanishes, anyone down or hanging is stood up, and every pin is let go;
- the dead are brought back first, even a teammate who was out of lives, and with
  them whoever's connection dropped out of the round and who is back, on the
  ground between the team and the helicopter;
- everybody is held still where they stand, and nobody can be hurt.

Then 30 seconds of film, on every screen at once, with the HUD hidden, black bars
top and bottom and calm music:

| Shot | What you see | The pilot says |
|---|---|---|
| Opening | the camera climbs the radio mast to its blazing red lights | |
| Sighting | far out over the map, the helicopter sees the signal and banks toward it, its searchlight sweeping the ground | I SEE YOUR SIGNAL — INBOUND! |
| Inbound | it comes in low over the rooftops, the searchlight still hunting, filling the picture as it flares | |
| Spotted | its searchlight hunts for the team, then settles on them, with you in the picture (below), the camera easing in a little as it does | THERE YOU ARE — COMING DOWN! |
| Touchdown | it sets down with its open door toward you | |
| Boarding | the whole team runs to it and climbs in | EVERYBODY IN! |
| Dust-off | it lifts off in its rotor wash, close enough to see who sits in the door, the whole helicopter (all but its blades) staying in the picture as it rises | HOLD ON TO SOMETHING. |
| Away | riding with it just outside the open door: you sit in the door, legs over the side, a teammate beside you, as it noses over to pick up speed and the ground falls away below, climbing away at a helicopter's speed, its nose easing back up a little once it has that speed, so the ground is still in sight under you as the picture fades. When it turns so far round to leave that cutting to the door would flip it from one side of the screen to the other, the camera stays on the ground watching it fly off instead, closing in on it with a long lens | |
| Fade | to black on that | |

The helicopter has six seats; a seventh and an eighth player stand in the aisle.
On your own screen you are the last aboard and sit in the open door. The
helicopter and the people running to it are drawn on each screen, each of them a
copy of that player's own avatar, whether Roblox built it on its older joints or
on the newer, upgraded ones (docs/ARCHITECTURE.md, Survivor poses); your real
character never moves. The stand-ins always sit in Roblox's default sit for their
rig (R15 or R6), whatever animation pack the player wears, because the seats are
fitted to it; their run and walk are their own. In the built-in helicopter each
door sitter's outer arm (Seat 1's right, Seat 2's left), which would reach
through the hull beside the door, folds in as they sit: an R15 arm turns in at
the shoulder, its upper arm into the body, until its hand rests on the thigh, and
an R6 arm, which its sit holds out level, is lowered to hang at its side behind
the door's post. That arm is hidden for the moment their hop back onto the seat
carries it in past the post, and comes back once they have landed. In the last
shot, riding beside the door, their legs swing over the side and their heads tip
down and out. A helicopter of your own leaves the arms as the sit holds them, and
its sitters sit still, unless it is a copy of the built-in that still carries
`FL_BuiltInFit` (see the helicopter, section 2).

**Trees and other things in the way.** The cameras stand where the landing zone
and the mast put them, and your map is what it is: a tree can stand over a lens,
or between it and the helicopter. So at each cut the film looks ahead through the
whole shot, and whatever covers the helicopter, the people or the mast's top light
is not drawn until the next cut, on that screen only: a whole tree with its trunk,
its shadow and its lights, a crate stack, a car. Nothing is moved, and it is all
back when the film ends, however it ends. The ground, walls, floors and buildings
stay (behind them there may be nothing), as do the mast, the pad, the light towers
and anything wider than 60 studs; there the camera stands in front of them, as
before. A tree made of loose parts goes whole too, by what touches its trunk; one
tree in one Model is still the surest (`CutsceneClear`).

Spotted is the shot where you see yourself found, by the helicopter that finds you.
Its camera belongs a few studs behind the team, looking up past them at the
helicopter. In the three seconds before the shot the game looks at what is really
round you, and at what you are all wearing: where the radio mast, its hut, a
building, a wall, low cover or a teammate would stand in front of somebody, or your
own big helmet in front of the helicopter, it moves the camera to the best place it
finds: round you, lower, higher, further back, over a shoulder, or on a wider lens.

Each screen chooses for its own player. You are in it first of all, with most of
your face. Then the most it can show: everyone within 30 studs of you, and the
helicopter with its searchlight. A teammate partly behind something is a better
picture than one with no helicopter in it; and where no place has them all and the
helicopter, as between the mast and its hut with a friend right beside you, it films
the survivors alone, close, from the side the light that found them falls on. It
never stands in a wall or in the mast, nor on the side that would have the
helicopter turn round between one shot and the next.

Only where a body hardly fits (a passage not two studs wide, walled on both sides)
can it find no view of you at all: then the shot plays from its usual place, and in
Studio the Output says so (section 4).

From the approach until the ride out the camera sways very slightly, as if
hand-held, and the rotor wash buffets it near the ground; both stop with SCREEN
SHAKE off. The rotor wash is a haze under the hover that thickens as it comes
down, settles to a light idle within a second of touchdown so the runs read, and
surges at lift-off; its colour follows the ground (grey off paving, brown off
grass and earth, pale off sand, white off snow, ice and water). Phones get no
dust, and build the built-in helicopter without its close-up detail (the modeled one
they get whole: it is a few meshes and not hundreds of parts). The rotor
follows MASTER VOLUME and SOUND EFFECTS. Each pilot line fades out when its moment
ends.

At night, which the real escape always is, the film lights its own helicopter so
its body reads against the sky: a cool moonlight on the side the camera sees and
a fainter, colder one behind and above it that catches its edges, from the
Sighting on, easing off as it comes down to you (the boarding keeps only a fifth
of it, so it is barely changed) and back up as it lifts; far out, where the fog
takes the hull, a faint cold sheen on its outline, never seen through a wall; and
the picture's darks lifted a little and cooled, the sky still black. In the
Sighting and the first second of Inbound the helicopter can be 400 studs off (over
a very tall mast), and there it is drawn more strongly: a brighter edge and a paler
body, its rotor solid so that it reads as a helicopter at a glance, a brighter
searchlight beam, and its navigation lights, its searchlight and its red strobe as
small points of light, the strobe reddening its edges as it flashes (under Reduce
Motion it glows steadily instead). That fades out as it comes in, and from there on
the film looks as it did. None of it is a light: nothing slides over the roofs or
the team as it passes. All of it belongs to the film and goes the moment the film
ends, however it ends; nothing in the round's own lighting is touched. Before dusk
(a preview early in a Classic round) none of it is there.

Each screen opens from its own black, so one that starts late fades up on the shot
under way instead of cutting straight into it, and the black bars are whole from
the first frame. On a screen narrower than 16:9 (a 4:3 tablet, a 16:10 laptop) the
lens widens and the bars thicken, so the picture between them is the same 16:9
one; wider screens keep the lens and see a little more at the sides.

With Reduce Motion on, the camera holds still through each shot on one fixed lens
(the helicopter still flies through it, the dust-off's lens wide enough to keep
all of it in the picture from the ground to the dip into the ride, or as it flies
off; the ride out holds still on the helicopter, with no float), each cut is a
short dip to black, the anti-collision lamps hold steady instead of blinking, and
the door sitters sit still.

### After

The film ends on black, and the results poster comes up out of it:

- `ESCAPED` for everyone who boarded (`SURVIVED` for a winner who did not, such
  as somebody who was only watching; `WIPED OUT` for a loss). It does not come up
  over the main menu: whoever has that open was not in the round;
- the verdict: `LIGHT TOWERS 3/3. THE CHOPPER GOT YOU OUT.`, or
  `LIGHT TOWERS 3/3. YOU AND WALLY GOT OUT.` when Wally made it too. Whoever only
  watched them go reads `LIGHT TOWERS 3/3. THE CHOPPER GOT THEM OUT.` A loss reads
  `THE DARK TOOK YOU ON WAVE 9. LIGHT TOWERS 2/3.`, or in the finale
  `THE DARK TOOK YOU AT THE MAST. LIGHT TOWERS 3/3.` (with no radio mast,
  `THE DARK TOOK YOU BEFORE THE CHOPPER CAME. LIGHT TOWERS 3/3.`);
- `REACHED   WAVE n` (the true number of waves fought) and the time, for somebody who
  played it alone.

**The team's screen** (`UI/TeamPoster`). With two or more on the board there is no table of
kills. Under the word and its line stand the team's five numbers (ZOMBIES KILLED, SAVES,
HEALTH GIVEN, FRIENDS COVERED, SURVIVED), added up from the cards, and then a card for
each player: their Roblox face, or the first letter of their name until it is there; their
name in the color they had; a title and the line that says why; and KILLS, SAVES and
HEALED. Your own has the bright line round it, and your money is small, at the foot.

The titles are BODYGUARD, FIELD MEDIC, LIFESAVER, BOSS KILLER, BIGGEST THREAT, SHARPSHOOTER,
HEADHUNTER, LIGHT KEEPER, IRON SKIN (never went down) and STILL STANDING, in that order.
Only whoever did the most of it wears one, each is given once, and nobody has two. Whoever
is left has MADE IT, or FELL FIGHTING after a loss, with the best that can be said of their
round. The table after Classic and Versus gives the same titles. All of it comes from the
server's scores, so every screen shows the same. The rules are `RULES` in `UI/ResultsReveal`.

**NOBODY LEFT BEHIND.** When two or more were in it and nobody was dead at the moment the
finale was survived, everybody gets 150 XP and $150 on top, and the award card names it.
Down, hanging or held is alive. It is read before the film, which stands the dead up
again (`onFinaleSurvived`), and goes out in the verdict as `together`, with the names of
whoever was dead in `fallen`. The poster stamps it over the top right
corner. Whoever was dead reads CARRIED OUT on their card, and nothing ever says who cost it. Somebody whose connection
dropped does not spoil it, and alone there is none.

Everybody who boarded earns 150 XP on top of the win (as Last Light and Wally
pay in Classic), and everybody standing in a light tower's ring when it first
lit earned 25 XP for it, win or lose (a relight pays nothing). The escape goes on
their service record too (CAREER): the map's badge and a title to wear the first
time, one more campaign won, and their fastest escape if they were there from the
first wave.

Win or lose, there is no map vote and no next round. Once the poster has had its
20 seconds (`GameModeConfig.Matchmaking.CampaignResultsDuration`), everybody goes back to the main menu, which says `CHOOSE A MODE`:
nothing is picked and no countdown runs, so nobody is put in another round
without choosing one. The line under the poster's buttons counts it down: `BACK TO
THE MENU IN 20`. (A Classic win is different: it goes on to the map vote, and the
lobby counts down to the next round on its own. Its poster says `BACK TO THE LOBBY
IN 30`, and can be closed before that.)

- **PLAY AGAIN** on the poster picks CAMPAIGN for you straight away, and the
  lobby counts down to another Campaign round. The rest of the team still goes to
  the menu at 20 seconds. Tonight's sheet shows them that countdown, and the map vote card
  comes up for them too, as for any round the server is starting: picking the
  mode puts them in that round, and so does voting on its map.
- **MAIN MENU** on the poster (RETURN TO LOBBY for somebody alone) goes to the menu at once.
- From the menu, picking a mode starts the lobby countdown, and the map vote runs
  alongside it, as on a fresh server. A Campaign vote offers all four maps.
- However early somebody picks, that countdown runs out no sooner than 42 seconds
  after the round ended (30 on a full server of eight).

### Overtime

Waves 1 to 14 are Classic's own, with the same bosses on waves 5, 8 and 11, and each
about an eighth longer: Classic is a clock and this is a job, and nobody is to be
hurried at a light tower. The special infected come a little later and one fewer at a
time (`CampaignConfig.Ladder`: `Longer`, `SpecialsLater`, `SpecialsFewer`). After wave 14 comes **overtime**: wave 14 again and again, a little
harder each time. Each overtime wave adds 6 % to the horde and 4 % to its spawn
rate (up to 60 % and 40 %), one more special every third wave (up to two more),
and a Tank every third wave. It is called `Overtime` and announced
`THE DARK IS WINNING` (`TANK INBOUND` on the Tank waves). Rewards that count
waves stop counting at 14, so stalling earns nothing.

### What the screen shows

**One next step, in one set of words.** In every moment of a Campaign round the game
knows the one thing to do now (`UI/CampaignGuide`), and everything that speaks of it
says the same: the card at the top, the sign over the thing itself, the outline on
it, the box's boards and prompt, and RADIO. The words are `CampaignConfig.Guide`.

**The Campaign card**, at the top of the screen, where Classic has its objective line
(which steps aside for it):

| Row | What it says |
|---|---|
| the sentence | what to do, an arrow that turns toward it and how far it is: `GO TO LIGHT TOWER 1  68m`. In a light tower's circle, how much of it is lit instead, and a dot for everybody in it out of the crew there could be: `STAY IN THE CIRCLE  63% ●●○○` |
| under it | where it is, or why: `IT'S IN THE ORANGE CIRCLE`. In red, `LIGHT TOWER n IS UNDER ATTACK` or `LIGHT TOWER n WENT OUT`, for as long as that is so |
| the route | `LIGHT TOWERS`, a numbered pip per tower, a road between two, the radio mast's diamond last, and `1/3` |
| the foot | how much of the circle is lit; in the finale a segment per finale wave, as long as it runs: done ones lit, the current one filling (red in the last 10 seconds), the rest empty, each striking on as its wave starts |

What it says, in the order a round goes:

| When | The sentence | Under it |
|---|---|---|
| on the way, and before wave 1 | `GO TO LIGHT TOWER 1` | `THE ORANGE TRAILER WITH THE LAMPS ON TOP` |
| there before it has power | `WAIT HERE` | `LIGHT TOWER 1 GETS POWER WITH WAVE 1` |
| the fuse | `FIND THE FUSE`; `PUT THE FUSE IN THE TOWER` (you carry it) or `COVER NAME TO THE TOWER` (they do); `CONNECT THE FUSE` or `COVER NAME AT THE TOWER` | `IT'S IN THE ORANGE CIRCLE`; `THE BOX THAT SAYS NO FUSE` or `THEY HAVE THE FUSE`; `TURN THE WIRES IN THE BOX` or `THEY ARE CONNECTING THE FUSE` |
| the code | `FIND THE NOTE WITH THE CODE`, then `TYPE 4 1 7 AT THE TOWER` once anybody has read it | `IT'S IN THE ORANGE CIRCLE`, `THE BOX THAT SAYS LOCKED` |
| the switches | `FIND THE TAG WITH THE COLORS`, then `SET THE SWITCHES IN THIS ORDER` | `IT'S IN THE ORANGE CIRCLE`, then the order, each colour in its colour |
| the fuel | `FIND THE FUEL`, `FIND THE NEXT CAN`; `POUR IT IN AT THE TOWER` (you carry one) or `COVER NAME TO THE TOWER` (nothing left to fetch) | `CANS 0 / 2. LOOK IN THE CIRCLE`; `THE BOX THAT SAYS CANS 0 / 2` or `THEY HAVE THE FUEL` |
| the key | `KILL THE ONE WITH THE KEY`, `PICK UP THE KEY`, `UNLOCK THE BOX AT THE TOWER` or `COVER NAME TO THE TOWER` | `HE HAS A KEY OVER HIS HEAD`, `IT'S IN THE ORANGE CIRCLE`, `THE BOX THAT SAYS NEEDS KEY` or `THEY HAVE THE KEY` |
| the boards of their own | `REPEAT THE SIGNAL`, `TUNE THE SIGNAL`, `START THE GENERATOR` | `THE BOX THAT SAYS NO SIGNAL`, `OFF THE AIR` or `ENGINE OFF` |
| the wiring | `FIX THE WIRES AT THE TOWER` | `THE BOX THAT SAYS WIRING FAULT` |
| its circle | `STAND IN THE WHITE CIRCLE`, `STAY IN THE CIRCLE`, or in red `KILL THE ZOMBIES IN THE CIRCLE` | `MORE PEOPLE IN IT, FASTER LIGHT`, `STAY IN IT UNTIL THE LAMPS COME ON`, `THEY STOP THE LIGHT` |
| away from it while it is being lit, or left half lit | `GO AND HELP AT THE TOWER`, `GO BACK TO THE CIRCLE` | `NAME IS IN THE CIRCLE`, `IT STAYS AT 40% UNTIL SOMEBODY IS IN IT` |
| every tower lit | `GO TO THE RADIO MAST`, then `SWITCH ON THE RADIO MAST` from 30 studs | `THE TALL ONE WITH THE RED LIGHTS`, `HOLD E ON THE SWITCH` (the key or the button you have; `USE` on a phone) |
| the finale | `HOLD THE RADIO MAST` | `STAY TOGETHER UNTIL THE CLOCK RUNS OUT` |
| the escape | the card is gone | |

It is never empty: a puzzle step it has no words for reads `FIX LIGHT TOWER n`, and
somebody who joined a second ago reads it all at once. Watching a teammate, it is
theirs: how far, and whose circle.

The pips carry their tower's number: grey (no power yet), the number and an outline
breathing amber (the one to light next, its puzzle done or not), amber rising behind
the number (being lit), a red outline pulsing over the stalled fill (too many
zombies in its circle), warm all over (lit), flashing red (a boss or a crowd is
putting it out), a red X (just went out), a red outline and number (out, ready
to relight). The road between two pips lights once both are lit, and the road into
the mast once every tower has been. After them a diamond stands for the radio mast:
hollow, then breathing with the red lights on standby, then flashing with them once
powered. The count is the towers that have ever been lit, the ones that count toward
the finale.

**Stamps** take the sentence's place for 2.4 seconds each, one after another, and
the sentence goes down a line meanwhile: `LIGHT TOWER 1 LIT, 2 TO GO`,
`EVERY LIGHT TOWER IS LIT` (a relight says `LIGHT TOWER 1 LIT`),
`LIGHT TOWER 1 WENT OUT`, `LIGHT TOWER 1 READY` (its puzzle solved),
`THE FUSE IS DOWN`, `THE FUSE IS IN`, `CLEAN JOB! +$50 EACH, 30% CHARGED` (the wires
behind it, connected with hardly a turn wasted), `THE RADIO MAST HAS POWER`,
`THE RADIO MAST IS ON` and `CHOPPER ONE MINUTE OUT`. One waits up to 4 seconds for a
wave's card to be out of the way, and is dropped if it is no longer true by then. A
chime plays as you step into a circle.

**The sign** stands over the next thing to do and names it, with how far it is:
`LIGHT TOWER 1 68m`, `FUSE 31m`, `FUSE GOES HERE`, `CONNECT IT HERE`, `TYPE IT HERE`,
`SET THEM HERE`, `FIX IT HERE`, `RADIO MAST`. Within a few steps of the thing it is a
small soft diamond on it, and once the prompt is up for it, nothing. With the thing
behind you or off the screen, however near, it stands beside the crosshair with an
arrow the way to turn. It keeps off the strip at the top, the countdown, a wave's
card, the crosshair, a phone's buttons and a tip; it is gone in a circle, under a
menu or a page, and while you are down.

**The outline.** Within 60 studs the thing itself has a soft amber outline (the fuse,
the note, the tag, the whole junction box), one of the few outlines a screen may have
at once.

**RADIO reminds a team that is getting nowhere.** With the same step still to do
after 45 seconds, and nothing moving on it, RADIO says it once more in other words,
then every minute, three times at most; the card and the sign swell twice as it does
(never under Reduce Motion). It waits while somebody is down or being helped, and for
8 seconds after anything else RADIO says, a new wave's line included. The lines and
the times are `CampaignConfig.Nudge`.

**The map's own side job** (Zombieville's generators, Clinton's clues) is Classic's: in a
Campaign round it is not there at all, so there is one job and not two. With
`CampaignConfig.SidePuzzles` on it is there, not on the screen until your team has done the
first of it, and in grey then.

**The wave box** reads `WAVE n`, the true count (never "of 15"), `WAVE n CLEARED`
in a breather, and `FINALE 1/3` to `FINALE 3/3` once the mast is on. Its row of
wave pips is hidden in Campaign. Its clock is hidden until POWER ON, then counts
down to the chopper, the finale's one clock, and turns red for the last 10 seconds
(`Finale.LastCallAt`), as RADIO says the chopper is here. Classic's LAST LIGHT and
its last-wave HOLD countdown in the middle of the screen never show. Each new wave
lands with its announcement and a line like `WAVE 6 — Aftermath` or
`FINALE 2/3 — Hold The Mast`.

**The objective** is the goal and nothing else. In a Campaign round the card has its
place on the screen, so it is only on the main menu's sheet: for each tower its job
while its puzzle waits (`Put the fuse in light tower 1`, then
`Connect the fuse in light tower 1`; `Type the code at light tower 2`,
`Set light tower 3's switches`, `Fix the wires at light tower 4`) and, once that is
done, `Stand in the white circle at light tower 1` through every wave and breather
until it is lit; then `Switch on the radio mast`,
`Hold the radio mast — chopper inbound`, and `Get to the chopper`.

**The arrow** on the ring round the crosshair is the Last Light flare's in Classic, whose
way to the loot room has a sign like this one (`docs/PUZZLE_CLUES.md`), and in a Campaign
round it is not drawn for anything the sign is on. When a side puzzle opens its loot room, that
arrow comes up for the loot room, in quiet grey, until the next breather, and the
sign stays on the towers.

**The prompt** at the switch reads `HOLD  SWITCH ON THE RADIO MAST`, with E in a box
on a keyboard, X on a gamepad, and the USE button on a phone. The puzzles' prompts
are presses, not holds: `PRESS  TAKE FUSE` on the fuse, `PRESS  READ CODE NOTE`
or `PRESS  READ SWITCH TAG` on the note or the tag, and at the junction box
`PRESS  PUT IN THE FUSE` (only for whoever carries the fuse),
`PRESS  CONNECT THE FUSE` (for anybody, once it is in),
`PRESS  TYPE THE CODE AT LIGHT TOWER 2`, `PRESS  SET THE SWITCHES AT LIGHT TOWER 3`
or `PRESS  FIX THE WIRES AT LIGHT TOWER 4`, with a small line under the code's and
the switches' that says the answer, or where to find it. Somebody without the fuse
reads `NEEDS A FUSE` at the box and where it is, with nothing to press. Each is E on
a keyboard and X on a gamepad; on a phone it reads `TAP TO` and takes the USE button.
The page a note or a tag opens goes with CLOSE, with the same key again, on going down,
and on walking about 12 studs from it.

**On a phone** the card is two lines: the sentence, and the route's pips at the head
of the line under it, with the bar along the foot. Whatever does not fit is set
smaller, then the pips give way to the words. With a boss bar over the card and an
event or a warning under it, a small phone has room for the sentence alone.
`scripts/touch_hud.py` lays all of it out on every phone, with the longest names.

**Nothing covers it.** The card is drawn over a wave's card, and goes down under a
boss's for the second and a half one is up.

**Tips**, for somebody who has not done a thing yet (docs/CONTROLS.md, *Tips, and HOW
TO PLAY*). Campaign has four of its own, in pictures, the first time each kind of
puzzle is met: `FIND`, `PUT IT IN`, `CONNECT`, `LIGHT IT` for the fuse; `READ`,
`TYPE IT`, `LIGHT IT` for the code; `READ`, `SET THEM`, `LIGHT IT` for the switches;
`FIX THEM`, `LIGHT IT` for the wiring. Never with anything near enough to hurt.

**Tonight's sheet on the main menu**, during a Campaign round, reads NOW SHOWING
over the map's picture and has the waves fought as its big number, with `WAVE · LIGHT TOWERS 2/3` under it while the round still
takes joiners, then `WAVE · THE FINALE` from every tower lit through the escape.
Before the round, with the lobby on Campaign, neither the sheet nor the map vote
mentions Crossroads' loot room, because it stays shut in Campaign.

On a map with no radio mast, the words change: `GO BACK TO LIGHT TOWER 3`, then
`SWITCH ON THE SIGNAL` there, on the card and on the prompt, the stamp
`THE SIGNAL IS ON`, and the sign on that tower (section 2, *When a piece is
missing*). With no room for a light tower either, the card reads
`HOLD OUT UNTIL WAVE 6`, then `GO BACK TO THE START`.

### Find the way out: the Backrooms

One map has no sky, no mast and nowhere for a helicopter. Its Campaign is the same round
with three things swapped (`wayOut = true` in its MapConfig row turns it on):

| everywhere else | in the Backrooms |
|---|---|
| light towers, `LIGHT TOWER 1` | three work lights that fit under the ceiling, `LIGHT 1` to `LIGHT 3` |
| the radio mast | the `EXIT DOOR`, with a red EXIT sign and a switch box beside it |
| the helicopter | the door: it opens, and the team walks out into the light |

1. **Prep.** RADIO: *"The lights are out, and there's a door that needs the power. Follow the
   orange cable."* A cable on the floor glows orange all the way to light 1. The card says
   `GO TO LIGHT 1`, `FOLLOW THE ORANGE CABLE`. `TONIGHT'S JOB` is this map's own page, and comes
   up once even for somebody who has read the other maps' page.
2. **The lights.** Each asks for its puzzle first, dealt and made harder by the same ladder as
   the light towers', on the same boards; what has to be found lies a corner or two away.
   Then the white circle. As a light comes on, the rooms round it do too, and the cable to the
   next one starts to glow. `LIGHT 1 IS ON, 2 TO GO`.
3. **The exit door.** With every light on it has power. `SWITCH ON THE EXIT DOOR`: hold the button
   at the box, and hold out for two and a half minutes. The three waves are `THEY HEARD THAT`,
   `HOLD THE DOOR` (the Bacteria Monster walks in) and `IT'S OPENING`.
4. **Out.** With 20 seconds left the door stands open and the card says `GET TO THE DOOR`, and
   `WAIT AT THE DOOR` once you are there. The moment everybody on their feet is at it, the team is
   out; if somebody never comes, the clock ends it 20 seconds later all the same. The downed and
   the dead are out with the team. Then white, and the poster: `LIGHTS 3/3. YOU FOUND THE WAY OUT.`

Nothing about a light or the door can lose the round: only everybody being down does.

Nothing has to be built or tagged. The server walks the maze on foot from where the team
starts and puts everything on floor it has reached. It takes the map's own `Exit Door 1` when that
walk reached it, and builds a door where it did not. It says where in one line of the Output as
the round starts.

Its words are in `CampaignConfig.WayOutWords`: a word with the same name there is said in place of
the one every other map has. They never say tower, mast or helicopter
(`scripts/campaign_puzzles.py` checks).

### Everything else in a Campaign round

- **Random events** happen, by Campaign's rules. The event clock stops at 725
  seconds, so a long round never runs out of them. The heavy ones (Blackout,
  Power Failure, Zombie Surge) wait while a tower is being lit: the tower you are
  lighting for the first time, from its first sliver of bar until it is lit, and
  a relight only while somebody is in its ring. A tower's puzzle does not hold
  them off: one can come while you hunt for the fuse. POWER ON stops any event
  that is running, and none start after it; a Blackout or Power Failure it stops
  does not wake the sleeper nests all at once (they wake on their own: gunfire, a
  touch, a hurt sleeper, or giving up). The Emergency Broadcast never plays
  its *"There is no transport"* script in Campaign, does not begin while RADIO has just
  spoken, and waits for RADIO between its lines. The frights keep to their part of a wave here as well
  (docs/RANDOM_EVENTS.md, *The frights*).
- **The bonus** is one of those events: put down 19 Infected in 90 seconds, or get
  6 headshot kills (the numbers for two players), for 75 XP each. It is met
  wherever the team happens to be fighting, a tower's ring included, and it is
  the banner's alone: the card and the sign go on as if it
  were not there. POWER ON stops it unpaid if it has not been met by then
  (docs/RANDOM_EVENTS.md, *The bonus*).
- **Which maps get blackouts.** None of the three Campaign maps has an
  `Events/Lights` folder, so Blackout and Power Failure need 8 of the map's own
  lamps (`EventConfig.Fallback.MinLamps`), not counting anything inside the mast.
  From the tester's measurements Clinton has about 36; Zombieville and
  Crossroads, whose only lights are on the mast, get no blackouts. MapAudit says
  which, per map. A supply drop never lands within
  about 21 studs of a light tower or another Campaign prop, because a tower can
  stand on the same pad. On a map with no pads it lands on open ground the game
  finds (docs/RANDOM_EVENTS.md). Wave 13's lights and the car alarms are in, too.
- **Wally** is in, exactly as in Classic. Find him and keep him in one piece to
  the end (carried or set down) and the poster says `YOU AND WALLY GOT OUT.`, with his
  150 XP under its own name on the card.
- **Side puzzles.** Zombieville's generators and Clinton's vault are Classic's. The loot
  room stays shut in Campaign, and its machines and papers are only scenery. With
  `CampaignConfig.SidePuzzles` on they are optional detours for their loot, and never mix
  with the towers' puzzles: each has its own prompts, screens and locks. Always off in
  Campaign, whatever that says, are Crossroads' beacon puzzle (its `Beacon 1` to `Beacon 4`
  are scenery there) and the Backrooms' fuse hunt, whose loot room door is the way out.
- **Last Light**, the EVAC flare, never happens in Campaign: the helicopter is
  the way out.
- **Round modifiers** are never rolled in Campaign.
- **Solo** is the same round with one person's horde: the same puzzles, the
  tower times in the table, 3 zombies to block you, smaller crowds, no panic
  hordes, a 3-second POWER ON, and a pause that really pauses (section 3).
- **Up to eight players.** Bigger teams get bigger hordes and bigger crowds at
  the towers, and everybody boards.

---

## 2. What to put in a map

Rules for everything in this section:

- **All of it is optional.**
- **You never tag anything.** The game tags what it finds when a Campaign round
  starts and takes the tags off when it ends. Never put the
  `FL_CampaignRedLight` tag on anything yourself: the highest light carrying it,
  anywhere, is taken as the top of the radio mast.
- **Names are forgiving.** Case, spaces, punctuation and one trailing "s" are
  ignored, so `power switch`, `PowerSwitch`, `Power_Switch`, `Red Beacon Lights`
  and `Finale Beacons` all work, in the round and in the cutscene preview alike.
  Only a single "s" comes off: `Power Switches` is not a Power Switch. Digits are
  not ignored: `Light Tower Spot 2` is a numbered marker, and `Finale Beacon 2` is
  not a Finale Beacon. An exact name always beats a loose one. The same goes for
  the `Objectives` folder and the `Light Tower` and `Helicopter` in it, in
  ReplicatedStorage and ServerStorage alike. Type the names exactly anyway, as two
  places forgive less: the parts inside your `Helicopter` never get the trailing
  "s" forgiven (a part called `Doors` is not the `Door`), and the `Assets` folder
  must be exactly `Assets`.
- **Group in Folders, never in a Model of the name.** A Model called
  `Red Beacon Lights`, `Light Tower Spots`, `Light Tower Puzzle Spots` or
  `Helicopter Pads` is itself one light, one marker or one pad to the game,
  whatever it holds. A Folder of any name is only a folder.
  `studio-scripts/MapAudit.lua` names any such Model.
- **Your map is put back.** Everything Campaign changes on your mast (anchoring,
  colours, lights, tags) is undone when the round ends, so a Classic round on the
  same map sees it exactly as you built it. The light towers and their puzzles'
  props are built outside your map, in `Workspace > FL_Campaign`, and removed
  after the round.

### Where everything goes

```
ServerStorage
└── Maps
    └── Clinton                      ← any map but the Backrooms, which has its own (below)
        ├── Finale Beacon            ← the radio mast: a Model (or a Folder of parts)
        │   ├── Red Beacon Light     ← one or more, up the mast
        │   ├── Red Beacon Light 2
        │   ├── Power Switch         ← at the hut door
        │   └── …                    the mast, the hut, guy wires: anything
        ├── Helicopter Pad           optional: open, level ground 30–120 studs from the mast
        ├── Light Tower Spot 1       optional: place the towers yourself, up to five
        ├── Light Tower Spot 2
        ├── Light Tower Spot 3
        ├── Light Tower Puzzle Spot 1  optional: where tower 1's fuse goes
        ├── Light Tower Puzzle Spot 2  … tower 2's note
        └── Light Tower Puzzle Spot 3  … and tower 3's tag

ReplicatedStorage
└── Assets
    └── Objectives
        ├── Light Tower              optional: replaces the built-in tower
        └── Helicopter               optional: replaces the built-in helicopter
```

The pad and the markers can sit anywhere inside the map model, in any folder, and
the pad inside the `Finale Beacon` too. Only the red lights and the switch have to
be inside it.

### The radio mast: `Finale Beacon`

A Model named `Finale Beacon`, anywhere inside the map model in
`ServerStorage > Maps > <Map>`. A Folder of that name holding the mast's parts
works just the same. One with no parts in it is not the mast: the round plays as
if the map had none (the last light tower sends the signal), and the Output says
so. Picture a very tall guyed radio mast with a small equipment hut at its base.
It is your geometry: the game never moves it or scales it. For the round it
anchors every part of it and keeps explosions and paint off it, then puts every
property back afterwards.

- **One per map.** With two, the first one found is used, every player's escape
  climbs that same one, and the Output says so (as does
  `studio-scripts/MapAudit.lua`, before you press Play).
- **Size:** any. The escape's opening is tuned for masts about 40 to 200 studs
  tall. A top light more than about 320 studs above where the helicopter lands
  can leave it no good way in, and the Output says so.
- **Put the highest `Red Beacon Light` at the very top, over the foot of the
  mast.** The ground straight below the highest red light is what the game calls
  the mast's foot: the opening shot climbs from there, the helicopter always lands
  at least 30 studs from it, and the boarding runs go round it.
- **Keep guy wires and cables thin**: under 1 stud across on both short sides.
  Thin parts and invisible parts are seen through by the camera and by the
  landing search; the hut, the legs, fences and the plinth count as solid.
- **Leave room round the foot.** The team fights the finale there, and the
  preview stands you about 10 studs from it.
- A single Part named `Finale Beacon` works too: it gets the stand-in red light on
  top and the stand-in switch box at its foot (below).

#### `Red Beacon Light`

The aviation warning lights up the mast. Any number, Models or Parts, anywhere
inside the `Finale Beacon`: `Red Beacon Light`, `Red Beacon Light 2`,
`Red Beacon Light 3` and on. A light inside another light counts once. Keep them
in a Folder if you like (any name, `Red Beacon Lights` included), never in a Model
called that: the game would light the group as one light and take its middle for
the top of the mast.

**Only the lens changes.** A light's lens is its visible Neon or Glass parts; with
none, its single largest visible part. A part at 0.95 transparency or more is
never touched. So build the lens from Neon or Glass and the housing, cage and
bracket from anything else, and only the lens glows.

| | Before the last tower is lit | Every tower lit (standby) | Powered on |
|---|---|---|---|
| The lens | exactly as you built it | red Neon, half see-through | bright red Neon, solid |
| A light inside | whatever you built | none added | one strong red light (range 40, brightness 6, no shadows) |
| How it moves | — | breathes slowly: one breath every 3 seconds | all of them flash together like an airport mast: about 40 flashes a minute, never fully dark |
| With Reduce Motion on | — | steady | steady |

The breathing and the flashing are drawn on each player's own screen, in step with
everyone else's. On a phone, at most 12 lens parts per light flash (the largest
first); the rest hold steady.

**Missing:** a red glass ball 1.2 studs across goes 1.5 studs above the top of the
mast, and the Output says so. It lights and flashes like a real one.

#### `Power Switch`

A Part or a Model inside the `Finale Beacon`. Put it at the hut door, where
somebody standing on the ground can reach it and aim at it: the hold only starts
within 14 studs of the switch's middle, or of its pivot when it is a Model,
measured from the player's waist (about 3 studs above their feet), so keep a
Model's pivot on the switch itself. When the round starts the game checks the
switch, and the Output says so (section 4) when a Model's pivot is more than 7
studs from its parts, or when nobody standing on a floor near the switch gets
within 14 studs of that point (any solid floor counts, the mast's own hut floor
and a roof the team stands on included). Either way the switch stays the switch.

A Folder named `Power Switch`, or a Model with no parts in it, cannot be the
switch: the switch box below stands in for it, and the Output says why. Select
the switch's parts and group them with Cmd+G, then name the Model
`Power Switch`.

- Until every tower is lit it is scenery.
- Then it is the POWER ON target. The arrow and the power line point at it, and
  the game makes sure it can be aimed at, even if you switched its CanQuery off.
- The prompt reads `HOLD  SWITCH ON THE RADIO MAST` (E on a keyboard, X on a gamepad,
  USE on a phone): 3 seconds alone, 3.5 for two, 4 for three or more. A hit
  cancels it, and Adrenaline shortens it, as with every hold. Two people finishing
  together start one finale.
- After POWER ON the prompt goes away. The game's own cabinet (below) is thrown: its
  lever goes up to `ON`, its screen turns from `POWER OFF` to `POWER ON` and its
  lamp from red to green, until the round is over. A switch of your own stays as
  you built it.

**Missing:** the game's own hazard-striped switch box stands on the ground by the
mast's foot, on the side the team comes from (toward the last light tower), facing
them: an amber breaker cabinet 2 studs wide and 3 tall on a concrete foot, with a
big red lever on the door, a lit sign and a screen over it, and a caged red lamp on
the roof. To a body it is a plain 2 x 3 x 1 box, and to a bullet too until the
finale unlocks; from then on every part of it stops one, as every part of your own
switch does. It tries 5, 8 and 11 studs out, round eight directions, for the first
spot with floor, room and a clear line to the foot; failing that, the first spot it
can stand on (the mast's plinth included); failing that, the foot itself. It never
floats. The Output says which.

**A plain one of your own** (a few blocks: a plinth, a box, a cap, a dark face, a
lever) can be swapped for that cabinet. Paste `studio-scripts/BuildPowerSwitch.lua`
into the command bar: it lists the Power Switch of every map and changes nothing.
With `SWAP = true` at its top it puts the cabinet where each plain one stood,
facing the same way, with its pivot at the same height, and parks the old ones in
ServerStorage > Parked Power Switches; `PUT_BACK = true` puts them back. It leaves
alone, and names, any switch it is not sure of.

#### `Helicopter Pad` (optional)

A Part (or a Model) named `Helicopter Pad`, anywhere in the map, inside the
`Finale Beacon` too. More than one is fine (`Helicopter Pad 2` …): of those that
pass, the one nearest the mast's foot wins.

Inside the mast's model, the pad itself is the only part of it the helicopter
stands on: the landing search looks straight through the rest of the mast, so
its hut, legs and plinth are never a landing spot. So a pad on a raised deck, a
platform or a roof that is part of the mast fails the tests below unless the pad
itself is wider than 28 studs: the four points 14 studs out look through the deck
to the ground under it, which is lower than the pad (the level test) and has the
deck over it (the open-sky test). Make the pad that wide, so those points land on
it, or move the deck out of the `Finale Beacon`. A pad on the ground, or on a low
slab lying on the ground, is fine.

The helicopter lands on a pad when all of these hold:

- its middle is **within 120 studs** of the mast's foot, measured flat (a pad
  further out is ignored, with one line in the Output);
- it is **at least 30 studs** from the mast's foot, measured flat;
- the **sky is open**: nothing for 150 studs straight up from its middle, nor from
  four points 14 studs out to each side;
- the **ground is level**: those four points are within 4 studs of the middle's
  height;
- it is within 12 studs, up or down, of the ground at the mast's foot (so not on
  a rooftop).

In short: a clear, level circle about 28 studs across with nothing overhead, 30
to 120 studs from the mast. The pad is never hidden or changed, so it can be a
real painted helipad, and only its middle counts, so its size and shape are up to
you. A pad within 120 studs that fails a test is passed over, and when the last
tower lights the Output names it, with every test it failed and what was
measured there (section 4). `Debug.DrawSites` (section 3) shows where the
helicopter will land.

Strictly, the 120-stud and 12-stud tests are measured from the middle of the
mast's upper half, dropped to the ground (what the Output calls the finale
site), and the 30-stud test from the ground under the highest red light. On a
straight mast with its top light over its base, as above, the two are the same
spot.

**Without a pad,** or when none passes, the game looks for itself, round the
mast's foot from 30 to 100 studs out and at the map's `Events/SupplyDrops` parts
within 120 studs of it, by the same tests, and takes the place that scores best:
nearest to 40 studs from the mast, with a supply-drop part preferred over a spot
it sampled itself (by 10 studs' worth). If nothing passes, the helicopter
**hovers** over the best spot it found, its skids 6 studs above the highest thing
within 20 studs, never more than 40 studs up. So a hover is never under 6 studs,
and one much over that looks wrong in the escape (the team climbs in from a floor
in the air). The Output says so as soon as the last tower lights, with the two
tests that failed most (section 4): when you see that line, add a pad.

### `Light Tower Spot` markers (optional)

Use them where an automatic tower lands somewhere odd, and on a map with no route
(Crossroads, unless you have run `studio-scripts/TagMap.lua` on it since).

- A small Part (or Model) named `Light Tower Spot`, or numbered
  `Light Tower Spot 1` to `Light Tower Spot 5`, anywhere in the map.
- **All or nothing.** With even one marker in the map, the game places one tower
  per marker and chooses no spots of its own: two markers mean two towers. More
  than five, and the first five are used.
- **Order.** Numbered markers come first, in number order; unnumbered ones
  follow, by how far along the route they are from the start (straight-line
  distance on a map with no route). The first is tower 1.
- **Facing.** The tower stands on the floor under its marker (up to 50 studs
  down), centred over it, with its control panel facing the way the marker's
  **front face** points. Point it back toward where the team comes from. A Decal
  on the marker's Front face shows you which way that is (the game hides it
  during a Campaign round; take it off once you are done, or a Classic round
  shows it).
- **You are trusted.** None of the automatic checks apply to a marker but one,
  so leave the tower room: the trailer is about 12 × 8 studs, and the ring is the
  ground 14 studs all round the marker, which the team has to be able to stand on.
  Never put a marker over a part named `Roof`, `Wall` or `Ceiling` (or a part
  inside a model of that name): to the game that is not a floor, and the tower
  floats where the marker is.
- **The one check: open sky over the lamps.** A marker under a tree, an awning or
  a balcony (anything solid within 40 studs over where its tower's lamps go, at
  the mast end of the trailer) has its tower moved to the nearest clear spot no
  more than 9 studs away, never across a fence or a wall, and the Output says
  where (section 4): move the marker there to keep the tower where you put it.
  With nowhere clear that near, the tower stands on the marker and the Output
  says its lamps are covered.
- **Hide them**: Transparency 1, CanCollide off. The game hides them during the
  round anyway, and puts them back as you left them afterwards.

### `Light Tower Puzzle Spot` markers (optional)

Use one where a tower's fuse, note or tag lands somewhere silly (behind a fence,
in a corner, up on top of something), or where the Output says it went just
outside the ring or onto the junction box (section 4). `Debug.DrawSites` shows
where each one went (section 3).

- A small Part (or Model) named `Light Tower Puzzle Spot 1`, `2`, `3` and so on, anywhere
  in the map. **The number is the tower's**: 1 is where whatever tower 1 has you find
  goes, the fuse one round and a can of fuel the next. In a round where that tower's
  puzzle is a board at its box, the marker is not used. Of two or three cans, or a torn
  note, the first goes to the marker and the game finds places for the rest.
- **The thing stands on the floor under the marker** (up to 50 studs down),
  facing the tower, and the amber circle is drawn round a point near it. With no
  floor under it (nothing solid, or only a part named `Roof`, `Wall` or `Ceiling`,
  or a part inside a model of that name) it goes on the junction box instead, and
  the Output says so.
- **You are trusted.** None of the automatic tests apply, and the spot is never
  second-guessed when the tower unlocks. So put it about 20 to 50 studs from its
  tower, on the side the team comes from, on ground the team can walk to.
- **One without a number** goes to the nearest tower, if that tower is within 60
  studs of it.
- **Only the towers you mark change.** A tower with no marker of its own gets the
  game's own spot, so one marker for the tower that needs it is enough.
- **Hide them**: Transparency 1, CanCollide off. The game hides them during a
  Campaign round anyway, and puts them back as you left them afterwards.

You build nothing else: the junction box, the fuse and its case, the cans, the key, the
note and the tag are all made by the game.

The gas can, the key, the fuse, its case and the junction box can look much better than what the game
lays out of parts: they are modeled in `models/Puzzle-1.glb`. Import that file once, as the living room
of the film (Import 3D, change nothing, drag `Puzzle-1` out of the Workspace into **ReplicatedStorage >
Assets**, save). The Output then says
`[Fading Light] what the light towers' puzzles ask for is the one out of Puzzle-1.glb: all 21 pieces.`
Without it everything looks as before. When a piece is missing, the thing it belongs to is laid out of
parts and the others are not. The can's orange band, the key's tag and the wire in the fuse glow in both,
and the faces of the box (the screen, the keypad, the switches, the lamps) are the game's own in both.

### The light tower: `Assets/Objectives/Light Tower` (optional)

The built-in tower is a portable work-light trailer: an amber generator with a
control panel, a telescoping mast, and four floodlights aimed out to the four
sides. About 13 studs to the top of the lights, a 12 × 7.5-stud footprint, 189
parts.

To make your own, paste `studio-scripts/BuildLightTower.lua` into the command bar
(Rojo must be connected and synced). It builds a copy about 30 studs in front of
your camera with its control panel toward you, and selects it (press F to frame
it). Set `LIT = true` at its top and run it again to see it lit, but keep a copy
built with `LIT = false`: the game takes your lenses and strobe exactly as saved
for the tower's dark look, so a copy saved lit glows even while the tower is dark.
Edit it however you like, then move it into `ReplicatedStorage > Assets >
Objectives` and name it `Light Tower`. `ServerStorage > Assets > Objectives`
works too. The folder `Assets` must be exact; `Objectives` and `Light Tower` are
matched forgivingly, like the helicopter's.

```
ReplicatedStorage
└── Assets
    └── Objectives
        └── Light Tower        ← one Model
            ├── Base           the invisible plate at the bottom
            ├── Lamp           a floodlight lens, its light inside
            ├── Lamp 2
            ├── Lamp 3
            ├── Lamp 4
            ├── Strobe         the amber dome on the roof
            └── Panel          the control panel, on the +Z side
```

| Part | Locked | Sealed (blue-grey ring) | Next to light (white ring) | Being lit | Lit | Out | If missing |
|---|---|---|---|---|---|---|---|
| `Lamp`, `Lamp 2` … (every part whose name starts with Lamp) | as built | as built | as built | flickers faintly, more as the bar fills (on your screen) | glowing Neon in warm white, and every light in the model on, brighter as the night gets darker; on the built-in tower, a soft shaft of light out of each lens, fading out where it meets the ground | as built, lights off, sparks; on the built-in tower, the shafts go out with the lights | an invisible lamp with a downward floodlight is added at the top |
| `Strobe` | as built | a slow amber breath | a slow amber breath | fast amber flashing | a steady amber glow | red flashes for 3 s, then as built | no strobe |
| `Panel` | | the junction box is bolted on beside it (it stays all round, reading READY once solved) | | | the supplies drop 3 studs out from it | | the middle of the model's +Z side is used |
| `Base` | | | | | | | nothing changes: the tower is seated by its bounding box anyway |
| everything else | decoration, colliding as you built it | | | | on the built-in tower, light grey puffs from the exhaust on the roof | on the built-in tower, heavy black smoke from the exhaust until the ring turns white again | |

- **Facing.** Build it with the control panel on the model's +Z side (its back;
  the front is −Z). The game turns every tower so the panel faces back down the
  route, toward the tower before it (the start, for tower 1), or the way a
  marker's front face points.
- **Size.** Anything 6 to 30 studs tall is used as it is. Outside that it is
  scaled to 13 studs tall, and the Output says so. Keep the footprint inside about
  13 × 9 studs, so the 28-stud ring surrounds it and the spot test (which looks for
  room that size) matches what stands there.
- **Lights.** Every light inside it (SpotLight, PointLight, SurfaceLight) is off
  until the tower is lit, then on, with shadows off, so do not put in a light you
  want on all the time. Nothing else may start with `Lamp`: a part called
  `Lamp Post` would turn into a lens.
- **Seated by its bounding box:** its lowest point stands on the floor and the
  middle of the box sits over the spot, wherever its pivot is.
- **Stripped:** scripts, sounds, ProximityPrompts, ClickDetectors, BodyMovers and
  Cameras are removed, and every part is anchored.
- **One model.** A folder of several versions uses only the first.
- **Not part of your model** (the game adds them beside it): the ring on the
  ground (blue-grey while sealed, white, amber while being lit, warm when lit, red
  when out), the thin orange beam while it is the tower to light next, the thick
  warm beam 140 studs up while it is lit, the sparks, and the junction box.
- **Built-in tower only.** The game dresses its own tower as well: a soft shaft
  of light out of each lens while it is lit, `LIGHT TOWER 2` (its own number)
  printed on the white strip over the control panel, a big stencilled number on
  the generator's −Z side (the side away from the panel), and smoke from the
  exhaust on the roof, light grey puffs while it is lit and heavy black smoke
  for the six seconds after it goes out, until its ring is white again. None of
  this goes on a tower you supply, or on a copy built
  with `BuildLightTower.lua`, which builds the bare model: a tower made from
  that copy has a blank label strip, no number and no shafts or smoke. A beam
  or smoke you put in your own model is left exactly as you saved it, in every
  state: the game only drives its lenses, its strobe and its lights.
- **The junction box** is the game's, 2 studs wide and 2.4 tall. When the tower
  unlocks it is bolted onto your model's side about 3.2 studs along from the
  `Panel`, its middle 3.55 studs over the ring's floor, on the first flat, visible
  face there that looks toward the team, and never over the `Panel` itself. The
  built-in tower's generator housing is that face. With no such face the box
  stands on two posts on the ground in front of the tower, and failing that it
  hangs in the air in front; the Output says which (section 4). Its door folds
  back 2 studs along your model on the side away from the `Panel`, so keep dials
  and lettering out of there (4 to 6 studs from the `Panel`). On a face, a cable
  pipe runs half a stud out of its other side and into the model. Only its front
  plate takes a player's aim, and none of it is solid.
- **Missing:** an empty model is ignored and the built-in tower is used, with a
  line in the Output.

### The helicopter: `Assets/Objectives/Helicopter` (optional)

There are three, and the first of them that is there flies: **your own**, a model of that name (below); **the
modeled one** out of `models/Cutscenes-2.glb`, once that is imported ([how](#the-film-before-it-the-last-quiet-night));
and **the built-in**, made of parts. The modeled one is the built-in again with rounded metal, a real cabin and worn
paint: the same size, the same door and seats, the same lamps, so the escape is the same film. It flies only whole. While
one of its 16 pieces is missing, or has not come to a player's screen in time, that screen sees the built-in.

The built-in is a utility helicopter in olive drab, its left door slid open onto
two seats in the doorway and four troop seats inside, both cockpit seats empty.
Its navigation, tail, cabin and door lights are on (the door's is a warm loading
light on the door sitters and the sill, reaching only just past the ground, so the
ground under the belly stays dark); the cockpit has no light, its panel glowing by
itself. The windows are glass at 0.6 see-through, with a little reflection. On the right
door and on the slid one is a life ring on a white plate, and the first-aid box in
the cabin is green with a white cross: no red cross, which no game may show. RESCUE
is lettered on both sides of the tail cone, and FL-205 on the fin's right face (on
the door side it would sit behind the tail rotor). 45.7 studs nose to tail, a
39.4-stud rotor, 404 parts; a phone builds it without the 76 that are only
close-up dressing (the
cockpit's and the cabin's fittings, the cargo hook, the lettering and their
like), with the same lights, size and named parts.

To make your own, paste `studio-scripts/BuildHelicopter.lua` into the command bar.
It builds a copy about 45 studs in front of your camera, its open door toward you.
`LIT = true` shows the searchlight on and both rotors' blur. Edit it, move it into
`ReplicatedStorage > Assets > Objectives` and name it `Helicopter`.

The copy carries the attribute `FL_BuiltInFit`, a promise that its door and seats
are the built-in's. While it has it, the escape fits it as the built-in: its door
sitters fold their outer arms in, and come alive in the last shot. Delete the
attribute if you move the door or the seats. A phone flies every part of a copy,
though it builds the built-in itself without its close-up dressing. A copy made
before alpha 76 has its rotors' pivots lying on their side, and its blades would
turn head over heels: while it carries the attribute, the escape stands them up in
its own copy, and leaves your model as it is.

Keep it in **ReplicatedStorage**: every player's screen builds its own copy from
there. One kept only in `ServerStorage > Assets > Objectives` is copied across
when a Campaign round starts, so until then the preview (section 3) shows the
built-in one.

```
ReplicatedStorage
└── Assets
    └── Objectives
        └── Helicopter                 ← one Model, nose toward −Z, door on the left
            ├── Base                   the invisible plate under the skids
            ├── Main Rotor             a Model, with Rotor Blur inside
            ├── Tail Rotor             a Model, with Tail Rotor Blur inside (optional)
            ├── Searchlight            the lens under the chin (Searchlight Housing optional)
            ├── Door                   an invisible plate outside the open door
            ├── Cabin                  an invisible box filling the cabin
            ├── Cabin Light            a lamp with its light directly inside (optional)
            ├── Seat 1 … Seat 6        invisible plates, one per seat
            └── Anti-Collision Light   a red lamp (more than one is fine)
```

| Part | What the escape does with it | If missing |
|---|---|---|
| `Base` | the invisible plate under the skids, and the model's PrimaryPart; the pivot sits on the ground under the main rotor | the model flies by its own pivot, PrimaryPart or not |
| `Main Rotor` (a Model), with `Rotor Blur` inside | spins 4 turns a second about its own pivot's up axis; `Rotor Blur` shown at 0.8 see-through, and over it the blades (every part reaching out further than 35% of the rotor's reach, so not the hub, grips or links) go 55% of the way to invisible and cast no shadow, so at a low frame rate they read more as a blur than as a strobing cross | no spin (you still hear it); a rotor without `Rotor Blur` keeps its blades as you built them |
| `Tail Rotor` (a Model), with `Tail Rotor Blur` inside (optional) | spins 8 turns a second about its own pivot's Y axis, which points across the tail; `Tail Rotor Blur` is its blur disc, built invisible like `Rotor Blur` and shown the same way, its blades going see-through like the main rotor's | no spin; without `Tail Rotor Blur`, its blades as you built them |
| `Searchlight` | the lens, with a SpotLight on its Right face, built off: on from the first shot; on the way in it sweeps the ground ahead and to either side, turned about the helicopter's own up axis, then turns onto the team for Spotted and Touchdown, and points where you built it (forward and down, a landing light) on the way out. `Searchlight Housing` turns with it. The film gives its SpotLight a Brightness of 2 at the most, and by day about a third of that | no searchlight |
| `Door` | an invisible plate just outside the open door, level with the cabin floor: where the runs end and the climb in starts; with `Seat 1` and `Seat 2` beside it, where the last shot rides | a point 4 studs out on the left, and the last shot stays on the ground |
| `Cabin` | an invisible box filling the cabin: keeps the sitters' turns off its walls, gives a seventh and eighth person their places in the aisle, and its middle is where the last shot's camera, beside the door, judges which way the helicopter faces on screen | no aisle places; somebody with no seat fades out as they climb in; and the last shot judges by the middle of the whole model, and stays on the ground if that is out of its view |
| `Seat 1` … `Seat 6` | the top of each plate is a seat, its front the way the sitter faces. 1 and 2 are in the open door, legs over the side; 3 to 6 inside. The inside fills first, the door last. The last shot rides beside 1 and 2 (each within 6 studs of the `Door`), outside the door, aft and a little above, looking forward across them | read in order up to the first gap; with none, two seats are made on the cabin floor by the door; with no `Cabin` either, everyone climbs in and fades. Without 1 and 2, or where that camera would stand inside one of your parts or a rotor's sweep, or over the main rotor, the last shot stays on the ground watching it fly off; and so it does in any escape where the helicopter turns so far round to leave that cutting to the door would flip it from one side of the screen to the other |
| `Cabin Light` (optional) | a lamp with its light directly inside it (not in an Attachment): over the lift, from a second into the dust-off, it and its light turn red, the light a little brighter, red before the cut to the door | the cabin light stays as you built it |
| `Anti-Collision Light` | a red lamp whose PointLight is built off: every lamp of that name blinks once a second, all together (the built-in has two: the cowling's, with the light, and an unlit one under the belly); under Reduce Motion they hold steady, lit, casting no light | no blinking |

- **The nose points down the model's −Z** (its front), and **the open door is on
  its left** (−X). The game turns the door toward the team when it lands.
- **The pivot sits on the ground under the main rotor.** A pivot off the ground
  flies the helicopter at the wrong height. Leave it with no PrimaryPart rather
  than the wrong one: setting one moves the pivot.
- **Size.** A longest side of 20 to 90 studs is used as it is; outside that it is
  scaled to 46 studs. The escape's lenses are fitted to the built-in's
  size: one much longer than about 50 studs can lose its top over the black bars
  in Touchdown and the lift.
- Nothing in it collides, can be shot or touched, and no script in it runs.
  Navigation and cockpit lights stay as you built them; a `Cabin Light` turns red
  over the lift.
- The boarding is fitted to the built-in's door and seats. A different cabin
  works, but watch it in the preview. A copy of the built-in keeps that fit while
  it carries `FL_BuiltInFit`.
- **An empty `Helicopter` is never flown.** A model with no parts anywhere in it
  is refused and the built-in flies instead, with a line in the Output (section
  4): from every player's screen for one in ReplicatedStorage, from the server for
  one in ServerStorage. Delete an empty one rather than leave it: while it sits in
  ReplicatedStorage, a `Helicopter` you keep in ServerStorage is not copied across.
- **It must be a Model.** A Folder of its parts, or a single MeshPart, named
  `Helicopter` is never flown either: the built-in flies, and every player's
  screen says so for one in ReplicatedStorage, the server for one in
  ServerStorage. Select its parts, group them with Cmd+G and name that Model
  `Helicopter`.

### Which maps host Campaign

- All four. The Backrooms plays it as [find the way out](#find-the-way-out-the-backrooms):
  its row in `src/shared/Config/MapConfig.lua` says `wayOut = true`.
- A new map hosts Campaign as soon as it has its MapConfig row (Claude adds it),
  unless that row says `campaign = false`.
- The map vote for a Campaign round (it runs with the lobby countdown once
  somebody picks CAMPAIGN) only offers maps that host it. If no map that hosts it
  is in `ServerStorage > Maps`, a Campaign round starts as Classic instead, with a
  line in the Output.

### When a piece is missing

| Missing | What happens |
|---|---|
| your `Light Tower` | the built-in work-light trailer |
| a tower's `Lamp`, `Strobe` or `Panel` | an invisible lamp at the top; no strobe; the middle of its +Z side |
| your `Helicopter`, one with no parts in it, or one that is not a Model | the built-in helicopter (an empty one also prints a line in the Output, and so does one in ReplicatedStorage that is not a Model) |
| the `Finale Beacon`, or one with no parts in it | **the last light tower sends the signal.** POWER ON moves to that tower's control panel (or an invisible plate on its +Z side), a red glass ball sits 1.5 studs above its lights, the screen says SEND THE SIGNAL instead of RADIO MAST, and the helicopter lands near that tower. A wipe in the finale reads THE DARK TOOK YOU BEFORE THE CHOPPER CAME on the poster. |
| a `Red Beacon Light` | a red ball 1.5 studs over the top of the mast |
| the `Power Switch`, or one that is a Folder or an empty Model | the hazard-striped switch box at the mast's foot |
| a `Helicopter Pad` | the game's own search, then the hover |
| room for any light tower | **the finale opens at wave 6 instead.** RADIO at prep: *"There's no room for light towers here. The radio mast gets power on wave 6."* (With no radio mast either: *"... The signal switch at the start gets power on wave 6."*) The card reads `HOLD OUT UNTIL WAVE 6` and `THEN THE RADIO MAST GETS POWER` (or the switch at the start), over `NO ROOM FOR LIGHT TOWERS`. POWER ON is at the radio mast if there is one, otherwise at a switch box 8 studs in front of the start with a red light on a 12-stud pole. The poster gives no tower count. |
| a route | towers aimed straight out from the start (100, 220 and 340 studs), on supply-drop parts, item pads or a ring of spots round it; markers do better |
| markers | the automatic picks |
| a `Light Tower Puzzle Spot` | the game's own spot 20 to 50 studs out, then just outside the ring, then right beside the junction box |

Nine of the sounds are stand-ins still: docs/AUDIO_NEEDED.md (Campaign).

---

## 3. Testing it in Studio

### Checking a map first

Paste `studio-scripts/MapAudit.lua` into the command bar in Edit mode (it changes
nothing). Each map's Campaign lines say whether it hosts Campaign, which
`Finale Beacon` a round takes (and any second one), its red lights and the top
one, its `Power Switch`, the `Light Tower Spot` markers, the
`Light Tower Puzzle Spot` markers (which tower's fuse, note or tag each one is,
one a round never uses, a gap in their numbers, one with no floor under it) and
`Helicopter Pad`s, and, once for every map, the light tower and the helicopter a
round uses. Each yellow
line names what to fix. What needs the map loaded (the switch's reach, the floor
under a `Light Tower Spot`, the landing tests) the round itself says in the Output
(section 4). The floor under a puzzle spot is worked out from the boxes of the
parts below it, which is close but not exact, and the round checks it again.

### Starting a round

- Press PLAY on the main menu and pick the **CAMPAIGN** card (it is in the Play
  panel's mode row too). **Solo works**: one player is enough to start a Campaign round.
- The map vote only offers maps that host Campaign.
- With more players: Test tab > Clients and Servers, 2 to 4 players.

### The debug switches

All five are in `CampaignConfig.Debug`, in `src/shared/Config/CampaignConfig.lua`
(change the word and let Rojo sync, or ask Claude).

| Switch | As committed | What it does |
|---|---|---|
| `QuickTest` | `false` | Towers light four times faster (tower 1 in 3 seconds with the whole team), and each finale wave lasts 20 seconds, so the finale is a minute (the wave box's clock starts at 1:00). The waves before it are unchanged, and so are the puzzles. |
| `DrawSites` | `false` | At prep, a 1-stud cube at every spot the game weighed for a tower, green where it put one and grey where it did not. For each tower's puzzle, glowing cubes named `Puzzle …`: orange where its fuse, note or tag will go, yellow at its spares, grey where a spot was refused (the reason is in the cube's name, such as `Puzzle no way` or `Puzzle near a tower`), and cyan at the junction box. When the last tower lights, a red disc 28 studs across on the landing spot. They are in `Workspace > FL_Campaign > Debug`, and go when the round ends. |
| `SkipPuzzles` | `false` | No light tower asks for its puzzle: each one unlocks straight to its white ring, as before the puzzles, to test something else quickly. The puzzle spots are still chosen at prep, drawn by `DrawSites` and warned about in the Output. |
| `PreviewCutscene` | `false` | Set to `true`, plays the escape by itself on your screen 1.5 seconds into a Classic or Versus round when you are alone in the server, holding the round still while it plays. It never starts by itself in a Campaign round, which flies the real one at its end. **Only in Studio:** a published game never plays it. |
| `PreviewReplayKey` | `F8` | Plays the escape's preview whenever you press it in Studio, in any round, Campaign included (but not during Campaign's own escape), whatever `PreviewCutscene` says. The modeled helicopter gets up to three seconds to come first, and the first time up to four more for its paint. Alone, the round holds still while it plays; with others in the server the round carries on around you and you cannot move until it ends. **Only in Studio.** |

**One puzzle to look at.** In a Play session (Studio only), in the Server view's command bar:

```lua
workspace:SetAttribute("FL_DebugTest", "Puzzle:Fuel:3")
```

The light tower that is sealed asks for that puzzle at once, and so does every one that
unlocks after it, until `Puzzle:off`. The names are `Fuse`, `Code`, `Switches`, `Fuel`,
`Key`, `WireMatch`, `VoltageMatch`, `PhaseAlign`, `Echo`, `Dial` and `Crank`; the number is the
level, 1 to 5, and without one it is as hard as it would have been. `Models:ladder` stands
the can, the key and the newer boxes in front of you (`docs/RANDOM_EVENTS.md`).

On a map with a Finale Beacon the preview first moves your character to about 10
studs from the mast's foot (everybody sees you move there). On a map without one
it plays where you are, climbs a stand-in mast, and says so in its caption. It
never plays for the infected side of Versus, and never outside Studio. Turn
`QuickTest`, `DrawSites` and `SkipPuzzles` off again when you are done (and
`PreviewCutscene`, if you turned it on: a published game never plays the preview
either way). `studio-scripts/Preflight.lua` reminds you of each one left on.

### Pausing

Alone in the server, the pause menu really pauses (docs/PAUSE_AND_LEAVING.md): the
horde, the Director and the round clock stop, and every Campaign timer with them:
the tower bars, a boss's knock, an overrun, the 3-second unlock, the 6-second
cooldown, a dropped fuse's 45 seconds and a still carrier's 45 seconds, a fitted
fuse's two minutes, the finale's pulls and its clock. The keypad's and the
switches' waits and lockouts are the exception: they run on the server's clock, as
anti-spam does. Not during the escape: the pause is refused for those 30 seconds.

### Getting a light knocked out or overrun

- **Knocked out:** wave 5 sends a Tank, and so does every third overtime wave.
  Wave 11 usually sends a Tank or a Metallic, but now and then a Witch, who never
  puts a light out. Wait for it inside a lit tower's ring.
- **Overrun:** during a wave, throw a Hazardous Waste into a lit tower's ring and
  step out of the ring. The drum holds the wave there; once 6 or more Commons are
  crowding the ring (more with more players), the tower goes out 8 seconds later.

### The countdown stands under the card

The big countdown in the middle of the screen, in the prep and every breather,
stands under the Campaign card on every screen. Where there is less room for it, a
phone (844 × 390 included) or a small window with a boss bar up, it moves down,
then shrinks. A small phone with a boss bar and an event's banner up at once has
none left, and there the wave's own line at the top reads NEXT WAVE IN 10 instead.
On a phone the Campaign card stays up through all of it.

### Seeing a warning again

Each Output warning prints once per play session (some once per map), so stop and
press Play again after you fix something.

---

## 4. What the Output warnings mean

Each line starts with the part of the game that printed it. In Studio every line
shows in the Output window; in a live game, open the console with F9. The
`[CutsceneController]` lines come from a player's own screen.

### Your models

| Output says | What it means | What to do |
|---|---|---|
| `[Campaign.Finale] Clinton has 2 models called "Finale Beacon"; the radio mast is the first one found, …` | two radio masts in one map | Delete or rename the spare. |
| `[Campaign.Finale] Workspace.CurrentMap.Clinton.Finale Beacon has no parts in it, so it is not the radio mast and the round plays as if Clinton had none (the last light tower sends the signal): put the mast's parts inside it` (on a map with no room for a light tower, `a switch box at the start sends the signal`) | your `Finale Beacon` is a Model or a Folder with nothing in it, so the map plays as if it had no mast | Put the mast's parts inside it, or delete it. |
| `[Campaign.Finale] the Finale Beacon in Clinton has no "Red Beacon Light" inside it; a red light is put up over its top instead` | no red lights were found inside the mast | Name them `Red Beacon Light`, `Red Beacon Light 2` … and put them inside the `Finale Beacon` model. |
| `[Campaign.Finale] the Finale Beacon in Clinton has no "Power Switch" inside it; a switch box is put at its foot, on the side the team comes from instead` | no switch inside the mast, so the stand-in box is used | Add a Part named `Power Switch` inside the mast, at the hut door. |
| the same, ending `right beside its foot (no clear room round it) instead` | as above, and there was no clear floor 5 to 11 studs from the foot | Add the switch, or clear some floor round the foot. |
| the same, with `has a "Power Switch" with no parts in it` in place of `has no "Power Switch" inside it` | your `Power Switch` is a Model with nothing in it, so the stand-in box is used | Put the switch's parts inside it, or delete it. |
| the same, with `has a "Power Switch" that is a Folder, not a Part or a Model (select its parts, group them with Cmd+G and name that Model "Power Switch")` | your `Power Switch` is a Folder, which can never be the switch, so the stand-in box is used | Select its parts, group them with Cmd+G, and name the Model `Power Switch` (it can stay inside the Folder). |
| `[Campaign.Finale] the Power Switch in Clinton is a Model whose pivot is 37.2 studs from its parts. The hold to POWER ON is measured from that pivot and only starts within 14 studs of it, so somebody at the switch may never get it to start: put the pivot back on the switch (right-click the model > Reset Pivot, or set its PrimaryPart to one of its parts)` | printed as the round starts: the switch model's pivot is more than 7 studs from its parts, so the prompt shows at the switch but holding it may do nothing | Right-click the `Power Switch` model and choose Reset Pivot, or set its PrimaryPart to one of its parts. |
| `[Campaign.Finale] the Power Switch in Clinton is out of reach: the hold to POWER ON only starts within 14 studs of its middle, measured from a player's waist, and nobody standing near it gets that close (the floor under it is 21.5 studs below its middle). Put it at the hut door, where somebody standing on the ground can reach it` (for a Model, `of its pivot` and `below its pivot`; over nothing, `(there is no floor under it to stand on)`) | printed as the round starts: the switch is too high, or over a drop, for anybody standing on a floor near it | Move it down to the hut door, about 3 to 5 studs above the ground. |
| `[Campaign.Landing] Workspace.CurrentMap.Clinton.Helicopter Pad 2 stands 143 studs from the finale site, more than 120, and is not used` | that pad is too far from the mast's foot (one line for each such pad) | Move it within 120 studs of the foot, and at least 30. |
| `[Campaign.Landing] Workspace.CurrentMap.Clinton.Helicopter Pad is passed over: …. The helicopter hovers instead` (or `lands on Workspace.CurrentMap.Clinton.Helicopter Pad 2 instead`, or `sets down where the game found room itself`) | printed when the last tower lights: that pad, within 120 studs, failed a landing test. The `…` is one or more of the reasons below, joined by `; and` | Do what the reason says. |
| `[Campaign.Sites] Workspace.CurrentMap.Crossroads.Light Tower Spot 2 has no floor a tower may stand on within 50 studs under it; the tower stands where it is` | that marker is over nothing solid, over a part you can walk through, or over something named Roof, Wall or Ceiling | Move it over walkable ground. |
| `[Campaign.Sites] Workspace.CurrentMap.Zombieville.Light Tower Spot 1 is under Workspace.CurrentMap.Zombieville.Trees.Pine.Leaves, which would hide the light tower's lamps and beam, so the tower stands 6 studs away at (x, y, z), where the sky over its lamps is open; move the marker there to keep it where you put it` | something solid hangs over where that marker's tower would have its lamps | Move the marker to the position it gives, or move what is over it. |
| `[Campaign.Towers] light tower 1's lamps at (x, y, z) are under Workspace.CurrentMap.Zombieville.Trees.Pine.Leaves (9 of 9 columns over them covered), which hides its light and beam: no clear spot was found near it. Put a Light Tower Spot where the sky is open, or move what is over it` | once the tower stood, something was still over its lamps: the game found no clear spot near enough (a canopy too wide, a fence or wall between it and the open, a marker it may only move 9 studs, or on a heavily wooded map a spot it had no time left to search round), or a tower of your own has its lamps somewhere the game did not expect | Put a `Light Tower Spot` in the open, or move or thin what it names. |
| `[Campaign.Towers] the supplied "Light Tower" is not 6 to 30 studs tall, so it was scaled to 13` | your tower is too small or too big | Resize it in Studio to 6–30 studs tall. |
| `[Campaign.Towers] the supplied "Light Tower" has no part named Lamp; it gets an invisible one` | no lenses were found in your tower | Name the lens parts `Lamp`, `Lamp 2` … (Parts, not Models). |
| `[ModelKit] the supplied "Light Tower" has no parts in it; using the built-in one instead` | an empty model in `Assets/Objectives` | Put the real model there, or delete the empty one. |
| `[ModelKit] could not scale "Light Tower": …` | your tower was the wrong size and could not be scaled | Resize it yourself, to 6–30 studs tall. |
| `[Campaign.Cutscene] ServerStorage > Assets > Objectives > Helicopter has no parts, so every screen flies the built-in helicopter` | an empty helicopter model | Put the real model in ReplicatedStorage. |
| `[CutsceneController] ReplicatedStorage.Assets.Objectives.Helicopter has no parts in it, so the escape flies the built-in helicopter instead: put your helicopter's parts inside that model, or delete it` | your helicopter model in ReplicatedStorage is empty, so that screen flies the built-in one (the line names the model as you spelled it) | Put your helicopter's parts inside that model, or delete it. |
| `[CutsceneController] ReplicatedStorage.Assets.Objectives.Helicopter is a Folder, not a Model, so the escape flies the built-in helicopter instead: select your helicopter's parts, group them with Cmd+G and name that Model Helicopter` (or `is a MeshPart`, `is a Part` …) | your `Helicopter` in ReplicatedStorage is not a Model, so that screen flies the built-in one | Select its parts, group them with Cmd+G, and name the Model `Helicopter`. |
| `[Campaign.Cutscene] ServerStorage.Assets.Objectives.Helicopter is a Folder, not a Model, so every screen flies the built-in helicopter instead: …` | the same, for one kept in ServerStorage, which is then not copied across | As above. |
| `[Campaign.Cutscene] the supplied Helicopter could not be copied for the clients: …` | the helicopter in ServerStorage could not be copied across | Move it to `ReplicatedStorage > Assets > Objectives` yourself. |
| `[Fading Light] a model of your own flies the escape: Assets > Objectives > Helicopter. Give it another name to see the game's.` | you have a helicopter of your own, and it wins over the modeled one out of `Cutscenes-2.glb` | Nothing, if that is what you want. |
| `[Fading Light] the imported helicopter is an older one with a red cross painted on it, which the game covers with a life ring. …` | the model from before alpha 79 is in Assets, and the one without the cross is not | Nothing is wrong on the screen. Import `models/Cutscenes-2.glb` when you have a minute, and delete `Cutscenes-1`. |
| `[Cutscene] the helicopter out of parts flies, for these meshes did not come in time: …` (or `… the place has 15 of the 16 meshes`) | the modeled helicopter flies only whole, and on this screen it was not | Once, on a slow line: nothing. Every time: import `Cutscenes-2.glb` again, and send Claude the line. |
| `[CutsceneController] the helicopter's meshes could not be put on, so the one out of parts flies: …` | something is wrong with the imported helicopter | Send Claude the line. |
| `[CutsceneController] the cutscene could not be built: …` | the escape could not start on that screen, most often because of a broken supplied helicopter | Take your `Helicopter` out of `Assets/Objectives` and try again, and send Claude the line. |
| `[BuildLightTower] ServerScriptService.Server.Assets.LightTowerModel is missing. Is Rojo connected and synced?` (or `[BuildHelicopter] ReplicatedStorage.Shared.Models.HelicopterModel is missing …`) | the studio-script could not find the game's code in your place | Connect Rojo and sync, then paste it again. |
| `[BuildLightTower] LightTowerModel failed to load: …` (or `[BuildHelicopter] HelicopterModel failed to load: …`, `[BuildPowerSwitch] PowerSwitchModel failed to load: …`) | the game's model code has an error | Send Claude the line. |

A passed-over pad's reasons, word for word (the numbers are what was measured):

- `something stands over it (Workspace.CurrentMap.Clinton.Finale Beacon.Hut.Roof), and nothing may, for 150 studs straight up from its middle and from four points 14 studs out to each side (move it into the open, clear of roofs, trees, wires and the mast)`:
  the bracket names the first thing found over it, or over one of the four points.
- `the ground 14 studs out from its middle is up to 6.5 studs higher or lower than its middle, and may be at most 4 (give it level ground 14 studs all round)`,
  or `one of the four points 14 studs out from its middle has no floor under it (an edge, a drop, or a part named Roof, Wall or Ceiling)`.
- `the ground there is 14.2 studs above the foot of the radio mast, and may be at most 12 above or below it (keep it about level with the foot, not up on a roof or down in a dip)` (or `below`).
- `its middle is 22.9 studs from the foot of the radio mast, and must be at least 30 (move it further out)`.
- `there is no floor under its middle the helicopter may land on (nothing with CanCollide on between 200 studs above and 12 studs below the foot of the radio mast, or only a part named Roof, Wall or Ceiling, or one inside a model of that name)`.

For a pad inside the mast's model, the level reason (or, when it passed that test,
a sky reason that names a part of the mast lower than the pad) goes on:
`; the landing search looks through the Finale Beacon's own parts round a pad inside it, as if they were not there, so on a deck, a platform or a roof that is part of the mast, make the pad itself wider than 28 studs, or move what it stands on out of the Finale Beacon`.
The same look-through is why a pad on a deck on legs under 4 studs high passes the
level test but fails the sky one, with the deck itself named as standing over it.

On a map with no `Finale Beacon`, `the radio mast` reads `the light tower that sends the
signal` (or `the signal pole at the start` with no tower either), here and in the hover
line below.

### The map

| Output says | What it means | What to do |
|---|---|---|
| `[RoundService] no map that allows Campaign is loaded; starting Classic` | no map that hosts Campaign is in `ServerStorage > Maps` | Check that Zombieville, Clinton, Crossroads or Backrooms is there, under its exact name. |
| `[RoundService] Campaign is switched off (CampaignConfig.Enabled); starting Classic` | Campaign was asked for while it is switched off | Set `CampaignConfig.Enabled = true`. |
| `[CampaignService] no map is loaded at prep, so this Campaign round has no light towers` | the map did not load | Read the map lines above it in the Output. |
| `[Campaign.Finale] no Finale Beacon, no light tower and no survivor spawn: nothing to send the signal from` | the map has no mast, no room for a tower and no start point | Add a `Finale Beacon`, or SpawnLocations and route markup (docs/MAPS_AND_CRATES.md). |
| `[Campaign.Finale] the finale unlocked with nothing to switch on; POWER ON cannot be pressed this round` | nothing to hold POWER ON at: follows the line above, or the switch was deleted mid-round | The round cannot be won. Fix the line above. |
| `[Campaign.Landing] no red light is tagged; the landing zone keeps its distance from the finale site instead` | there was no red light anywhere when the landing spot was chosen (only after the line above) | As above. |
| `[Campaign.Landing] the helicopter finds nowhere to land near the radio mast in Clinton, so it will hover 14 studs up and the team climbs in from the air. Of the 62 places it tried, 38 have something overhead (the sky must be clear 150 studs up, 14 studs all round), and 15 are on ground that is not level (it rises or falls more than 4 studs, or ends, within 14 studs). Put a Helicopter Pad on a flat, open spot 30 to 120 studs from the radio mast, about level with its foot: a level circle 28 studs across with nothing overhead` | printed when the last tower lights: no pad and no place the game tried round the mast passes the landing tests, so the escape's helicopter hovers. The two reasons it gives are the two that failed most places, out of the five below | Put a `Helicopter Pad` where the line says. |

The hover line's reasons, word for word (`has`, `is` and `it` when the count is 1):
`38 have something overhead (the sky must be clear 150 studs up, 14 studs all round)`,
`15 are on ground that is not level (it rises or falls more than 4 studs, or ends, within 14 studs)`,
`9 are more than 12 studs above or below the foot of the radio mast`,
`4 are closer than 30 studs to the foot of the radio mast`, and
`6 have no floor under them to land on (nothing with CanCollide on, or a part named Roof, Wall or Ceiling)`.

### The towers' puzzles

| Output says | What it means | What to do |
|---|---|---|
| `[Campaign.Puzzles] light tower 2 on Clinton has nowhere for its note 20 to 50 studs out, so it goes just outside the ring: put a Light Tower Puzzle Spot 2 where you want it` (`fuse`, `fuel can`, `note`, `switch tag` or `zombie with the key`) | printed at prep: no spot 20 to 50 studs out passed the tests (section 1, *Its puzzle first*), so the thing stands 16 to 18 studs from the tower's middle | Put a `Light Tower Puzzle Spot 2` where you want it (section 2), or leave it if that spot is fine. |
| `[Campaign.Puzzles] light tower 2 on Clinton has nowhere for its note, even just outside the ring (38 spots refused, 1500 rays), so it goes on the junction box itself: put a Light Tower Puzzle Spot 2 where you want it` | printed at prep: not even just outside the ring, so the thing stands right beside the junction box, with no amber circle | Put a `Light Tower Puzzle Spot 2` where you want it. `Debug.DrawSites`' grey cubes name why each spot was refused. |
| `[Campaign.Puzzles] Workspace.CurrentMap.Clinton.Light Tower Puzzle Spot 2 has no floor within 50 studs under it (nothing solid, or only a Roof, Wall or Ceiling), so light tower 2's note goes on its junction box instead: stand the marker on the floor` | that marker is over nothing solid, over a part you can walk through, or over something named Roof, Wall or Ceiling | Move it over walkable ground. |
| `[Campaign.Puzzles] light tower 3's puzzle spot and every spare were blocked by the time it unlocked, so its tag is at the junction box` | printed as the tower unlocks: something (debris, a fallen wall, a prop moved in, or an item lying there: a restocked medkit, Wally, a dropped gun) now stands on the spot chosen at prep and on every spare | Usually nothing: the puzzle still works, at the box. If it happens every round on one map, place a marker. |
| `[Campaign.Puzzles] light tower 3 on Clinton has no face beside its Panel the junction box fits on, so the box stands on the ground in front of it` | your supplied `Light Tower` has no flat, visible face beside its `Panel` looking toward the team | Fine to leave. To have it bolted on, give your tower a flat side there (section 2, the light tower). |
| `[Campaign.Puzzles] light tower 3 on Clinton has no face beside its Panel and no floor in front of it for the junction box, so the box hangs in the air in front of it` | as above, and the ground in front of the tower's control panel is not level or not clear either | Clear the ground in front of the control panel, or give your tower a flat side beside its `Panel`. |
| `[Campaign.Puzzles] no tower puzzle is called "Fuze"` | a row of `TowerPuzzles.Kinds` is not a puzzle the game knows, so that tower unlocks with no puzzle | Use `Fuse`, `Code`, `Switches`, `Fuel`, `Key` or `Panel` (section 5). |

### The escape's flight

| Output says | What it means | What to do |
|---|---|---|
| `[CutsceneController] no way in clear of the radio mast keeps the Sighting readable from its top light: the cutscene flies the most open of them` | the helicopter has no way in that reads well from the top of the mast: a very tall mast, or a crowded spot | Usually fine to leave. A lower top light, or a `Helicopter Pad` in the open, helps. |
| `[CutsceneController] every way in passes the radio mast: …` or `every way out passes the radio mast: …` | the mast is in the way of every path in or out | Put a `Helicopter Pad` in the open, 40 or more studs from the mast, on the side the team comes from. |
| `[CutsceneController] no standing room was found near the Finale Beacon, so the preview plays where you are` | preview only: no clear floor about 10 studs from the mast's foot to stand you on | Clear some ground round the foot. |
| `[CutsceneSpotted] Spotted films from the authored place: 1 of 1 survivors in it, you among them, the helicopter in the shot (places weighed: 1)` | Studio only, once per film, and as normal: where the shot that finds you is about to be filmed from, and who is in it. `the authored place` is six studs straight behind you; where that shows less than another it reads `from -80 degrees round, 6.0 studs off, 0 up` (degrees round you from there), with `, a 68-degree lens` where only a wider one holds them all. `the helicopter in the shot` is at least half of it, seen past everybody's own head; `only by its searchlight` is that and little more; and `without the helicopter … the helicopter not in the shot` films you alone. `half hidden` is somebody with a fifth of their head or more behind a teammate, the mast, cover or their own shoulders, or over the edge of the picture | Nothing. If it ever says `you not`, or the picture is not what it describes, send Claude the line and a screenshot. |
| `[CutsceneSpotted] found no place round you that shows anybody, so Spotted keeps its old place (places weighed: 532)` | Studio only: you ended the round somewhere too tight for any camera to see you, so that shot plays from where it always used to, whatever is in front of it | Send Claude the line and a screenshot of where you stood. |
| `[CutsceneController] Name's avatar could not be copied for the cutscene (…), so they board out of sight` or `… was ready too late for the cutscene …` | that player's avatar could not be copied for the escape | Nothing to do with your map. Send Claude the line. |
| `[CutsceneController] Name's avatar could not be copied for the cutscene (…), so a body built from it boards instead` or `…, so their real body boards instead` | the copy failed here too, and something else flies in its place: a fresh body made from that player's avatar, with no gun in its hands, or, for your own avatar on your own screen, your real body. The picture can look right, so this line is how you know | The same: send Claude the line. |

In the last two rows the brackets say why the copy failed, and then, where a fresh
body made from the avatar did not work either, why that one failed. With joints
missing they read
`the copy has only 2 working joints of the 4 a body needs: found 15
AnimationConstraint (2 working: Head, LeftFoot; 13 switched off: …); the avatar
itself has 15 AnimationConstraint (15 working)`: every joint found on the copy, by
the part it moves, then a count of the avatar's own. Every avatar should board, on
either kind of joint Roblox builds them on (`Motor6D`, and the newer
`AnimationConstraint`), so send the whole line, brackets and all.

### Something broke in the code

These mean a bug, not your map. The round carries on as best it can (a piece is
skipped, or the round is won on time). Copy the whole line and send it to Claude.

- `[CampaignService]` lines ending `threw: …`: `Finale.arm`, `Finale.unlock`,
  `Finale.step`, `Finale.powerOn`, `Finale.reset`, `Cutscene.prepare`,
  `Cutscene.start`, `Cutscene.step`, `Cutscene.reset`, `the Campaign tick`, and a
  call into another part of the game (`RoundService:…`, `RoundService:endRound`,
  `SurvivorService:…`, `InfectedService:…` and so on); also
  `Sites.gather threw, so this round has no light towers: …` (or `Sites.pick`)
  and `RoundService:beginCampaignFinale refused; the finale's waves did not start`.
- `[CampaignService] a light tower could not be built: …`. If you supplied a
  `Light Tower`, try once without it first.
- `[Campaign.Sites] the sky over the towers' spots could not be measured, so
  none is moved for it: …`. The towers still go up, chosen as if every sky were
  open (some may stand under a tree).
- The towers' puzzles: `[CampaignService] TowerPuzzles.prepare threw, so no
  light tower has a puzzle this round: …`, `[CampaignService] light tower 2
  unlocked without its puzzle, because TowerPuzzles.arm failed: …` (or
  `threw: …`), `[CampaignService] TowerPuzzles.step threw, so light tower 2 skips
  the rest of its puzzle: …` and `[Campaign.Puzzles] light tower 2's puzzle could
  not be placed, so it has none this round: …`. Each leaves that tower (or every
  tower) without its puzzle, going on to its white ring, so nobody is ever stuck
  at a sealed tower. Also `[CampaignService] TowerPuzzles.reset threw: …`, and
  `[Campaign.Puzzles]` lines ending `threw: …` (`TowerPuzzleProps.…`,
  `TowerPuzzleSpots.recheck`, `TowerPuzzleSpots.searchCentre` or
  `TowerPuzzleSpots.draw`), after which the puzzle carries on as best it can.
  Two more are the fuse's wires alone, and either way tower 1 goes on:
  `TowerFuse dealt no board, so a fuse connects by being fitted` and
  `TowerFuse.check threw, so the fuse counts as connected: …`.
- `[Campaign.Finale] could not choose the landing zone: …`,
  `could not explain the landing zone: …`, `could not check the Power Switch: …` and
  `could not throw the switch: …` (after any of the last three, the round plays on
  as normal).
- `[Campaign.Cutscene] SurvivorService has no _respawn, so the dead stay down and do
  not board`, `a dead player could not be brought back to board: …`,
  `the escape has no landing zone to fly to, so the round ends without it`,
  `the escape stopped on an error: …`, and any line ending `threw: …`.
- `[ModelKit] … has no property …; the journal left it alone`
- `[RoundService] CampaignService:onPrep threw: …` and
  `[RoundService] the Campaign cutscene never ended the round; ending it now`.
- `[StandInJoints] a stand-in's joints could not be turned, so it keeps its
  clips' own pose: …`. Whoever it is still runs, climbs in and sits, but without
  the moves the film makes itself: the arms up at a high door, and a door
  sitter's arm folding in and its legs swinging.
- `[CutsceneController] the film goes on with whatever stands in its way: …`: a
  tree may cover part of the escape. Everything hidden is back. Send Claude the line.
- `[CutsceneController]` lines with `could not be planned`, `could not be swept`,
  `stopped on an error`, `could not start`, `was not published`,
  `could not be fitted`, `close failed as the escape began`, `failed: …`, and
  `the radio mast's foot could not be read …`; and
  `the night light could not be built, so the film plays without it: …` or
  `the night light stopped, and the film goes on without it: …`, after which the
  film plays on as it did before the night light (dark at night); and
  `Spotted's camera keeps its usual place: …`, after which that one shot is filmed
  from straight behind the team, whatever stands there.

### Quiet on purpose

These print nothing. Look for them on screen instead:

- fewer towers than you expected (a slot where nothing fits is skipped):
  `Debug.DrawSites` shows what was weighed;
- a fuse, note or tag that found a spot 20 to 50 studs out, however odd the spot:
  `Debug.DrawSites` shows where each went;
- a `Light Tower Puzzle Spot` numbered 4 or 5, or past the towers the map has, is
  never used (`studio-scripts/MapAudit.lua` names it);
- no room for any tower at all: RADIO and the card say so;
- a map with no route (the `[LevelService] … flow nodes …` line as the map loads
  says 0): the towers are aimed straight out from the start;
- more than five markers (the first five are used).

---

## 5. Tuning

Every number is in `src/shared/Config/CampaignConfig.lua`, and Classic and Versus
never read it. Change a number, let Rojo sync, and play. After changing one, ask
Claude to run its checks: several of these numbers are held to limits there, the
escape's especially.

### Turning it off

| Setting | As committed | Set to `false` and … |
|---|---|---|
| `Enabled` | `true` | **Campaign is hidden again**: off the main menu and the Play panel, refused by matchmaking, and a Campaign round asked for anyway starts as Classic. Nothing else changes. |
| `SidePuzzles` | `false` | `true` brings Zombieville's generators and Clinton's vault into Campaign as well, as optional detours. Off, loot rooms are Classic's alone. |
| `Events.Enabled` | `true` | no random events in Campaign. |
| `Towers.KnockEnabled` | `true` | bosses never put a tower out. |
| `Towers.OverrunEnabled` | `true` | crowds never put a tower out. |
| `TowerPuzzles.Enabled` | `true` | no light tower asks for a puzzle: each unlocks straight to its white ring, and no puzzle spot is chosen or drawn. (`Debug.SkipPuzzles` does the same for a playtest, but still chooses and draws the spots.) |
| `TowerPuzzles.Ladder.Enabled` | `true` | the puzzles as they were before the ladder: `Kinds` in that order, none harder than the first, a clean job for the fuse alone, and nothing of the newer ones anywhere. |
| `Cutscene.Enabled` | `true` | no escape: the round is won 1 second after the finale, straight to the results. |
| `Cutscene.BringBackDead` | `true` | the dead stay down and do not board, and whoever is back after a dropped connection with no body yet only watches. |
| `WallyConfig.Enabled` (in `src/shared/Config/WallyConfig.lua`) | `true` | no Wally, in any mode. |

### The numbers worth trying

| Setting | As committed | What it changes |
|---|---|---|
| `Towers.Count`, `LongRouteCount`, `LongRoute` | 3, 4, 900 | towers on a map without markers: 3, or 4 when the route is 900 studs or longer |
| `Towers.MaxTowers` | 5 | the most markers used |
| `Towers.BaseSeconds` | {12, 16, 20, 24, 28} | seconds to light towers 1 to 5 with the whole team in the ring |
| `Towers.WorkerStep`, `MaxWorkers` | 0.5, 4 | how much each extra person in the ring speeds it up, and how many count |
| `Towers.ContestBase`, `BossContestWeight` | 2, 6 | how many more zombies than people block a ring, and what a boss counts as |
| `Towers.UnlockDelay` | 3 | seconds from a tower lighting to the next one unlocking |
| `Towers.KnockSeconds`, `KnockWarnAt` | 2.5, 1.2 | how long a boss must stand in a lit ring to put it out, and when RADIO warns |
| `Towers.OverrunCount`, `OverrunSeconds` | {6, 7, 8, 9, 10, 10, 10, 10}, 8 | Commons needed to overrun an empty lit ring, by team size from 1 to 8, and for how long |
| `Towers.BlownCooldown`, `RelightFactor` | 6, 0.5 | seconds before an out tower can be relit, and how much of the work a relight takes |
| `Towers.DarkPopulation`, `DarkSpawn`, `DarkCap` | 0.10, 0.10, 0.30 | how much bigger and quicker the horde gets per tower out, and the most it can grow |
| `Towers.DarkSky`, `DarkSkyCap` | 0.04, 0.12 | how much darker the sky goes per tower out, and the most |
| `Towers.Cache` | section 1 | what each tower drops the first time it lights |
| `Towers.LureLimit`, `HalfPanicWaves` | {4, 6, 8, 10, …}, {0, 0, 1, 1, 1, 2, 2, 2} | Commons a tower's noise draws, and the half-way panic horde, by team size (0 brings the wave's own wall forward) |
| `Towers.LitCalm` | 18 | seconds with nobody new when a tower comes on for the first time |
| `Towers.Radius` | 14 | the ring's size |
| `Towers.LocatorBeamWidth` | 2 | how wide the orange beam over the tower to light next is |
| `Towers.NestClearance` | 80 | how near a lit tower no sleeper nest is laid |
| `Towers.MobileLitLights`, `LightCullDistance` | 2, 260 | on phones, how many lit towers keep their floodlights on, and out to how far |
| `Sites.FirstBandMin`, `FirstBandMax` | 50, 160 | how far from the start tower 1 may stand |
| `Sites.MinSpacing`, `MaxHop` | 90, 300 | the least distance between towers, and the most route between neighbours |
| `Sites.Fractions`, `NoFlowTargets` | {0.20, 0.50, 0.80} for three …, {100, 220, 340, 460, 580} | where along the route the towers aim, or how far out on a map with no route |
| `Finale.PowerOnSeconds` | {3, 3.5, 4, 4, 4, 4, 4, 4} | the POWER ON hold, by team size |
| `Finale.PowerPanicWaves` | {0, 0, 1, 1, 1, 2, 2, 2} | the panic horde at POWER ON, by team size |
| `Finale.LureEvery` | 15 | seconds between the finale's pulls toward the mast |
| `Finale.ChopperCallAt`, `LastCallAt` | 60, 10 | seconds left when the two chopper lines play |
| `Finale.UnlockFallbackStage` | 6 | the wave the finale opens on when no tower fits |
| `Finale.RedColor`, `RedRange`, `RedBrightness` | (255, 34, 24), 40, 6 | the red lights' colour, and how far and how bright they shine |
| `Finale.PulsePeriod`, `PulseOn`, `PulseFloor` | 1.5, 0.5, 0.25 | the flash: one every 1.5 seconds, full for 0.5, never under a quarter |
| `FinaleWaves` | 40, 50 and 60 s | the three finale waves: their length, their horde and their bosses |
| `Landing.SearchRadius` | 120 | how far from the mast a `Helicopter Pad`, and the search, may be |
| `Landing.HoverMax` | 40 | the highest the helicopter will hover |
| `TowerPuzzles.Ladder.First` | {Fuse, Fuel, Echo} | what tower 1 may ask for |
| `TowerPuzzles.Ladder.FuseColumns` … `Switches`, `Cans`, `KeyHealth`, `KeyGuards` | (section 1, *The ladder*) | what each level does: five numbers in a row, for level 1 to 5 |
| `TowerPuzzles.Ladder.CansAlone`, `CodeHalvesFrom`, `BoardLetThrough` | 2, 4, 240 | the most cans for somebody alone, the level the note is torn from, and the seconds after which a board nobody gets done lets the tower through |
| `TowerPuzzles.PanelKinds` | {WireMatch, VoltageMatch, PhaseAlign, Echo, Dial, Crank} | the boards a tower may get. Take one out and it never comes |
| `TowerPuzzles.PourSeconds` | 2.5 | how long a can takes to pour |
| `TowerPuzzles.KeyRadius`, `KeyLeash`, `KeyAway` | 14, 46, 90 | the circle the one with the key walks about in, how far he may follow somebody out of it, and how many seconds before he is fetched back (twice that, and the key is laid in the circle) |
| `TowerPuzzles.Kinds`, `OldPanels` | {Fuse, Code, Switches, Panel, Panel}, {WireMatch, VoltageMatch, PhaseAlign} | with the ladder off: the puzzle for towers 1 to 5, the first three the ones you asked for, and what the Panel towers are dealt from |
| `TowerPuzzles.SpotMin`, `SpotMax`, `SpotTarget` | 20, 50, 32 | how far from a tower's middle its fuse, note or tag may go, and the distance it aims at |
| `TowerPuzzles.SearchRadius`, `SearchOffset`, `DroppedRadius` | 9, {3, 7}, 5 | the amber circle's size, how far its middle sits from the thing, and a dropped fuse's circle |
| `TowerPuzzles.FuseIdleSeconds`, `FuseReturnSeconds` | 45, 45 | how long a carrier may stand still before they put the fuse, the can or the key down, and how long a dropped one lies before it goes back to where it was |
| `TowerPuzzles.FuseColumns`, `FuseRows`, `FuseRoute`, `FuseTurns`, `FuseTee` | 4, 3, {6, 9}, {8, 14}, 0.2 | the board behind the fuse: its tiles, how many of them the way to the lamp takes, the fewest turns a board may need (the least and the most), and how often a tile on the way has a third arm |
| `TowerPuzzles.FuseSlack`, `FuseCharge` | 4, 0.3 | the clean job: the turns over the fewest that still earn it, and how full the tower's bar starts. The cash is `CleanFuseBonus` in `src/shared/Config/EconomyConfig.lua`, 50 |
| `TowerPuzzles.FuseCooldown`, `FuseLetThrough` | 0.5, 120 | the wait between two tries to say the lamp is lit, and how long after it was fitted a fuse nobody connects connects itself |
| `TowerPuzzles.CodeDigits`, `CodeCooldown`, `CodeLockAfter`, `CodeLockSeconds` | 3, 1, 5, 10 | the code's length, the wait after each try, and how many wrong codes in a row lock a player out, and for how long |
| `TowerPuzzles.SwitchCount`, `SwitchCooldown`, `SwitchLockAfter`, `SwitchLockSeconds` | 4, 1.5, 3, 8 | the same for the switches |
| `TowerPuzzles.PanelCooldown` | 1.5 | the wait after a generator panel's FAULT |
| `Nudge.First`, `Every`, `Most`, `Quiet` | 45, 60, 3, 8 | RADIO's reminder: seconds with nothing done before the first, and between two, how many, and how long after anything else RADIO says |
| `Guide.ThingAt`, `SwitchAt`, `HoldAt` | 24, 30, 40 | how near the sign leaves the circle's middle for the thing in it, how near the mast's switch the card says SWITCH ON, and how far from the mast the finale points back to it |
| `Hud.StampSeconds`, `StampWait` | 2.4, 4 | how long a stamp stands on the card, and how long it waits for a wave's card |
| `TowerPuzzles.MarkerReach`, `MarkerDrop` | 60, 50 | how near a tower an unnumbered `Light Tower Puzzle Spot` must be, and how far under a marker its floor may be |
| `TowerPuzzles.Note`, `Tag`, `Lines` | | what the note and the tag print, the pages a reader opens, and the odd line on them |
| `Ladder` | | overtime: how much harder each wave gets, and how often a Tank comes |
| `Copy` | | every word Campaign puts on screen. Keep the word "beacon" out of it, and out of `TowerPuzzles`' Note, Tag and Lines too: the Crossroads puzzle owns that word, and the mast is RADIO MAST on screen |

---

## 6. The Studio playtest checklist

Tick a box when it behaves. When one does not, note the screen size and what you
saw.

**Before you start**

- Sync with Rojo and press Play. The Output shows no errors.
- Use three sizes: a normal window; a short one, about 540 pixels tall; and a
  phone (Device Emulator, landscape, 844 × 390, and 640 × 360 for the menu).
- `Debug.QuickTest = true` makes the passes quick and `Debug.DrawSites = true`
  shows the sites; `Debug.SkipPuzzles = true` skips the towers' puzzles while you
  test something else. Turn all three off afterwards. `Debug.PreviewCutscene` is
  off as committed, so no preview interrupts a round; `F8` plays one whenever you
  ask.

### Menu and start

- [ ] PLAY on the main menu opens four cards, CLASSIC, VERSUS, CAMPAIGN ("Work
      together. Light the towers. Escape in a helicopter.") and EVERY MAN FOR
      THEMSELVES. Pick CAMPAIGN with the mouse, with a gamepad (A) and on a phone (640
      × 360): the cards stand side by side on a computer and two over two on a tablet
      and a phone, none overlap, and each is easy to tap. On a narrow card CAMPAIGN is
      set a little smaller, on the same line as the other two, and a JOIN IN PROGRESS
      tag wraps onto two lines.
- [ ] CAMPAIGN is in the Play panel's mode row too.
- [ ] Alone, a Campaign round starts.
- [ ] Its map vote shows all four maps, BACKROOMS too. (What follows is Zombieville,
      Clinton or Crossroads; the Backrooms has its own list, *Find the way out*.)
- [ ] In the prep the dark towers stand down the route, the card reads
      `LIGHT TOWERS 0/3`, the objective reads `Gear up — light tower 1 is up the
      road` once the ready gate lets go (`Requisition and ready up — wave 1
      waits for the team` before that), and the sign over the tower reads `LIGHT TOWER 1`
      and how far it is, under an orange beam, and turns you round with an arrow when
      your back is to it.
- [ ] No cutscene preview plays by itself in a solo Campaign, Classic or Versus
      round; F8 still plays one (but not during Campaign's own escape).
- [ ] The wave box reads `WAVE 1` (no "/ 15", no row of pips) and shows no clock:
      never `1440:00`.
- [ ] The card hides under the pause menu, the backpack and the settings, and never
      shows in Classic or Versus.
- [ ] Open the main menu during a Campaign round: under the wave number the lobby
      panel reads `WAVE · LIGHT TOWERS 1/3`, counting up as towers are lit, then
      `WAVE · THE FINALE` once every tower is lit.

### Towers

- [ ] Play three rounds in a row: tower 1 never begins two of them with the same
      puzzle, and no round has the same one twice.
- [ ] `Puzzle:Fuel:3` with a friend: two red cans in two circles, the box and the card
      `CANS 0 / 2`. You each take one; a second one says `YOU CAN CARRY ONE AT A TIME`. Hold
      USE at the box, let go half way, and hold again: it goes on from there. Go down with
      one: `THE FUEL IS DOWN`, and it lies where you were.
- [ ] `Puzzle:Key:3`: one zombie with a key over his head and an amber outline, two others
      near him, and nobody else marked. Walk away: he goes back to his circle. Kill him with
      a pipe bomb, a knife, a gun and fire: the key lies where he fell, once.
- [ ] `Puzzle:Code:5`: two torn notes in two circles, `HALF THE CODE, FIND THE OTHER HALF` after
      the first, the whole code on every card after the second, and a keypad with five slots.
- [ ] `Puzzle:Switches:5`: six switches on the box and on the board, every name readable.
- [ ] `Puzzle:Fuse:5`: a board of 5 by 4, and every tile easy to hit on a phone.
- [ ] The rest of this list goes by the puzzles in their old order: `Puzzle:Fuse:1` at tower 1,
      `Puzzle:Code:1` at tower 2, `Puzzle:Switches:1` at tower 3, `Puzzle:WireMatch:1` at tower 4.
- [ ] Wave 1 brings tower 1 sealed: a blue-grey ring under the thin orange beam, the
      junction box (in the generator's paint, beside its control panel, its door
      folded open away from it) reading `NO FUSE` under a red lamp over an empty
      fuse socket, a dashed line round the place and `70A` in it, RADIO's *"Light
      tower 1 is missing its fuse …"*,
      a sign reading `FUSE` over an amber circle and column 20 to 50 studs out, and
      the card reading `FIND THE FUSE` and `IT'S IN THE ORANGE CIRCLE`, in the ring too.
- [ ] Stand at the tower with your back to the fuse, 12 studs off and then 5: the sign
      stands beside the crosshair, reads `FUSE`, and its arrow turns you round.
- [ ] Press at the box without the fuse: `NEEDS A FUSE`, and where it is, and nothing
      to press.
- [ ] Do nothing for 45 seconds: RADIO says the step once more, and the card and the
      sign swell twice. Not while a friend is down, and three times at most.
- [ ] The tower's ring and the amber circle are truly round, with no corners and
      no flicker against the ground, and have a thinner line, short ticks and a
      faint glow inside the band that fades without bands of its own. (They lie
      flat, so from beyond about 150 studs they are a faint line; the beams are
      what shows from there.) Both beams have soft edges with no upright stripes,
      close up at night as well, and a lit tower's stands right on its lamps.
- [ ] The fuse lies in its olive SPARES case inside the circle, glowing, never in
      its middle. `PRESS  TAKE FUSE` (E, X, or TAP and USE on a phone): you keep
      your guns and can shoot, a friend sees it glowing at your hip, your
      character says *"Got the fuse."*, the circle goes, the sign moves to the box and
      reads `FUSE GOES HERE`, your card says `PUT THE FUSE IN THE TOWER` and a
      friend's says `COVER YOURNAME TO THE TOWER`. Until you take it the fuse lies
      straight in the case's middle slot, whichever way the case is turned, and
      once you have the case is empty. The words on the outside of its lid read
      the right way up from behind it.
- [ ] Only you, carrying it, are offered `PUT IN THE FUSE` at the box: a clunk, the fuse
      seated in the box, `CONNECT IT` under an amber lamp, your character says
      *"The fuse is in! Now connect it."*, the stamp `THE FUSE IS IN`, the
      card `CONNECT THE FUSE`, and the board
      `CONNECT THE FUSE` on your screen at once.
- [ ] The board: the first tile is lit and sparks where the current stops. A tap or
      a click turns a tile and the light follows; right click turns it back; on a
      gamepad a white ring shows the tile, the stick or the D-pad moves it, A turns
      and X turns back. Reach the lamp: a surge down the line, the lamp strikes on,
      `CONNECTED`, and the board closes by itself. Then `READY` under a green lamp,
      the fuse in the box glowing, sparking once and humming, the stamp
      `LIGHT TOWER 1 READY`, RADIO's *"Light tower 1's got power …"*, a white ring,
      the card `STAND IN THE WHITE CIRCLE`, and then the charge as before.
- [ ] Every tile is easy to hit with a thumb on a phone, nothing on the board is cut
      off or under the notch, and the next round's board is a different one.
- [ ] Close the board half done (or go down, or walk away): you can shoot at once.
      Anybody who presses `CONNECT THE FUSE` at the box finds the tiles as you left
      them, and the sign and the card say so until it is done. A friend's card
      reads `COVER YOURNAME AT THE TOWER` while you have it open.
- [ ] Waste no turns: `CLEAN JOB! +$50 EACH, 30% CHARGED`, $50 for everybody and the
      tower's bar already 30% full. Turn tiles round and round first: `CONNECTED`
      and no bonus.
- [ ] With a friend, go down carrying the fuse: `THE FUSE IS DOWN`, a small amber
      circle on it and the sign `FUSE`. Leave it 45 seconds: it is back in its
      case. Stand still holding it for 45 seconds: `YOU PUT THE FUSE DOWN`. Hop
      on the spot holding it, without stepping sideways, for 45 seconds: you
      still put it down, at your feet, and under an awning it lies on the
      ground, not on the awning.
- [ ] Tower 2: `PRESS  READ CODE NOTE` on the clipboard opens the page with the
      world still sharp, your character says *"The code's x y z."*, and every card
      reads `TYPE x y z AT THE TOWER`. `PRESS  TYPE THE CODE AT LIGHT TOWER 2` opens the
      keypad headed `LIGHT TOWER 2 · PANEL`, with three slots and
      `THE NOTE SAYS x y z`; the number keys, Enter and Backspace work, but
      not while you type in the chat; a wrong code says `WRONG CODE` and makes you
      wait a second; five in a row say `PANEL LOCKED` for 10 seconds, for you only;
      the right one says `PANEL UNLOCKED` and the keypad closes.
- [ ] Tower 3: `PRESS  READ SWITCH TAG` on the tag, then
      `PRESS  SET THE SWITCHES AT LIGHT TOWER 3` opens `LIGHT TOWER 3 · SWITCHES`:
      the tag's order over four switches, each in its colour with its name, with a small `[1]` to `[4]` in a
      corner on a keyboard only, and keys 1 to 4 throw them. On the box itself,
      each handle's coloured grip sits right over its own name, the four names
      are one size, and they read left to right in the same order as the switches
      on your screen. The tag's order says `SWITCHES SET` and the box's handles go
      down, every name still readable under them; a wrong order says
      `WRONG ORDER. START AGAIN`, waits 1.5 seconds and never says which was wrong; three wrong in a row lock you out for 8 seconds.
- [ ] Tower 4 (a route of 900 studs or more, or four `Light Tower Spot` markers):
      `PRESS  FIX THE WIRES AT LIGHT TOWER 4` opens `LIGHT TOWER 4 · LOOM SPLICE`,
      `BUS VOLTAGE` or `PHASE ALIGN`; a wrong answer says `FAULT — TRY AGAIN` and
      brings the same panel back; the right one says `WIRING FIXED`. With five
      markers, tower 5's panel is a different one.
- [ ] In all three window sizes, every tower board's title (the keypad, the
      switches, the wiring panels), and on Zombieville every generator board's,
      ends well short of CLOSE; a long one, like `LIGHT TOWER 4 · LOOM SPLICE`
      or `GENERATOR 4 · FUEL PRESSURE`, may be a size or two smaller instead.
- [ ] Two players: one has the keypad, the switches or the fuse's board open when the
      other solves it, and it closes (the solver's says `PANEL UNLOCKED`,
      `SWITCHES SET` or `CONNECTED` first). Both press TAKE on the fuse at once: one
      gets it, and the other is told `SOMEBODY ALREADY HAS THE FUSE`.
- [ ] A tower that goes out and is relit never asks for its puzzle again.
- [ ] `Debug.SkipPuzzles = true`: every tower unlocks straight to its white ring,
      with RADIO's *"Light tower n's got power …"*.
- [ ] From the first second of the prep to the escape the card is never empty, the
      sign, the prompt and RADIO never say anything else than it, and no other order
      stands on the screen (no `GENERATORS 0/5`, no objective line under it).
- [ ] The card's pips read 1, 2, 3; a road lights between two lit towers; the tower
      to light next breathes amber; a tower being lit with the
      horde in its ring shows a pulsing red outline; a tower that is out has a red
      number; under Reduce Motion the outlines hold steady.
- [ ] Alone in the ring: a chime, then `STAY IN THE CIRCLE  n%`; the bar fills in
      about 12 seconds (3 with QuickTest); the crank draws zombies, and RADIO says
      *"That thing's loud …"*.
- [ ] With a friend it fills faster, and the card shows a dot for each of you. Step out
      while they stay: `GO AND HELP AT THE TOWER`.
- [ ] Alone, with 3 or more zombies in the ring: `KILL THE ZOMBIES IN THE CIRCLE` in
      red, and the bar stops. It never goes back down.
- [ ] When it lights: the lamps blaze, the beam goes up, the hum starts (on the
      built-in tower four soft shafts of light fan out and down from the lenses
      to the ground, and its exhaust puffs light grey), Pain Pills
      appear in front of the control panel, RADIO speaks, the card stamps
      `LIGHT TOWER 1 LIT, 2 TO GO` over `GO TO LIGHT TOWER 2`, the box reads `LIT`, and
      3 seconds later tower 2 unlocks, sealed, with RADIO's *"Light tower 2's box is
      locked …"*. Its strobe breathes slow amber
      while it is next (sealed or not), flashes fast while being lit, and glows
      steady once lit.
- [ ] Walk round a built-in tower: `LIGHT TOWER n` in dark print on the white
      strip over its control panel, and a big dark n stencilled on the
      generator's other side (away from the panel), on the door nearer the
      hitch, clear of the handle, the seam and the reflector strip. A supplied
      tower has neither.
- [ ] No item ever spawns inside a trailer, and the item pads that were under
      towers, or under a fuse, a note or a tag, stay empty through the round.
- [ ] With a friend (alone, dying is a wipe), die in a wave: at the next breather
      you come back beside the lit tower, outside the trailer, not at the start.
- [ ] Let wave 5's Tank stand in a lit ring: the pip flashes red as it steps in,
      the card's second line reads `LIGHT TOWER n IS UNDER ATTACK` in red, *"The Tank is on light tower
      n!"* comes 1.2 seconds later, and 2.5 seconds after it stepped in the tower
      goes out (sparks, the `LIGHT TOWER n WENT OUT` stamp, the strobe flashing red for
      3 seconds, heavy black smoke from the built-in tower's exhaust until the
      ring is white again). The horde grows and the sky darkens. For 6 seconds the
      card's second line says `LIGHT TOWER n WENT OUT`; then the ring is white, the card
      in it says `STAY IN THE CIRCLE` and `LIGHT TOWER n WENT OUT. LIGHT IT AGAIN`, and
      it relights in half the time.
- [ ] During a wave, throw a Hazardous Waste into a lit ring and step out: 8 seconds
      after 6 or more Commons crowd the ring, the tower goes out.
- [ ] `Light Tower Spot` and `Light Tower Puzzle Spot` markers are invisible during
      the round.
- [ ] DrawSites: green cubes where towers stand, grey where they did not; tower 1
      is 50 to 160 studs from the start.
- [ ] No tower stands under a tree, an awning or a balcony: on Zombieville,
      Clinton and Crossroads, walk to each tower and look up from beside its mast
      (its lamps are the four lenses at the top): open sky over them, and its lit
      beam goes up clear. If one is still under something, the Output has a
      `[Campaign.Towers] light tower n's lamps at (x, y, z) are under …` line
      naming what: send that line. Play two or three rounds on Zombieville, since
      the spots change a little each round (tower 1 under a pine was the case
      that started this).
- [ ] A `Light Tower Spot` under a tree: its tower stands up to 9 studs off it in
      the open, with a `[Campaign.Sites] … is under …, so the tower stands N studs
      away at …` line; with the tree wider than that, it stands on the marker and
      the `[Campaign.Towers]` line says its lamps are covered.
- [ ] DrawSites on Zombieville, Clinton and Crossroads: an orange cube where each
      fuse, note and tag went, on the team's side, in the open, with a clear walk
      from the ring, and no `[Campaign.Puzzles]` line in the Output. Where one is
      somewhere silly, place a `Light Tower Puzzle Spot` (section 2).
- [ ] On a map with no route (Crossroads, unless tagged since): three towers still
      appear somewhere sensible round the start (with no other markup, on rings
      60 to 240 studs out). Where one lands somewhere odd, place markers.
- [ ] In the MicroProfiler, no big hitch at the prep, or when the last tower
      first lights.

### Mast and finale

- [ ] When the last tower lights: the red lights go dim and breathe, a glowing
      power line runs from that tower to the switch for 6 seconds, the sign reads
      `RADIO MAST`, the card stamps `EVERY LIGHT TOWER IS LIT` and
      `THE RADIO MAST HAS POWER` and reads `GO TO THE RADIO MAST`, then
      `SWITCH ON THE RADIO MAST` near it, and RADIO speaks.
- [ ] DrawSites: a red disc on open, level ground at least 30 studs from the mast's
      foot. A `Helicopter Pad` you placed within 120 studs of the mast is the one
      used, or the Output names it and says which test it failed.
- [ ] At the switch: `HOLD  SWITCH ON THE RADIO MAST` (E on a keyboard, X on a gamepad,
      USE on a phone). A hit cancels it. Alone it takes 3 seconds.
- [ ] POWER ON: every red light turns bright red and flashes about 40 times a
      minute, never fully off; the breaker and the hum play; zombies stream to the
      mast; *"The mast is live! …"*; the stamp `THE RADIO MAST IS ON`; the wave box reads
      `FINALE 1/3` and its clock appears now, counting down from 2:30, and turns
      red at 0:10; the card reads `HOLD THE RADIO MAST` with no clock, and its first
      finale segment strikes on and fills.
- [ ] Each finale wave's segment strikes on with a short tick as the wave starts
      (a silent fade under Reduce Motion); in the last 10 seconds the current
      segment turns red.
- [ ] `FINALE 2/3` brings a Tank and `FINALE 3/3` the big one; *"Chopper's a minute
      out!"* with the stamp `CHOPPER ONE MINUTE OUT`, then *"Chopper's here. Hold
      on!"*; no HOLD countdown in the middle of the screen in finale 3, and no
      random event starts.
- [ ] POWER ON late, during wave 14 or in overtime: the wave box still says
      `FINALE 1/3`, and the card's first segment is the one filling, through the
      first finale wave, as the poster does, then 2/3 and 3/3.
- [ ] Take the `Power Switch` out: the game's hazard-striped switch box (an amber
      cabinet with a big red lever) stands on the floor at the mast's foot, on the
      team's side, and the Output says so. POWER ON holds from every side of it. It
      reads `POWER OFF`, its lever down, under a red lamp; after POWER ON it reads
      `POWER ON`, its lever up, under a green one, and the next round it is off again.
- [ ] Take the whole `Finale Beacon` out: POWER ON moves to the last tower's control
      panel (aim at its bare face, not the gauges in front of it; the junction box
      beside it never takes the aim once its puzzle is done), a red light sits on
      top of that tower, and the card says `GO BACK TO LIGHT TOWER n`, then
      `SWITCH ON THE SIGNAL`, and stamps `THE SIGNAL IS ON`.
- [ ] Settings > REDUCE MOTION on: the red lights hold steady, the strobes glow
      steady amber, and a tower being lit does not flicker.

### Escape and after

- [ ] Survive the finale: black, the camera climbs the mast to its red lights, the
      helicopter sees the signal far out and banks in, its searchlight sweeping
      the ground side to side, then finds you, it lands with its door toward you,
      the whole team runs in and sits (you last, in the open door), it lifts off,
      and the last shot rides beside the open door: you with your legs over the
      side and a teammate beside you, the ground falling away below, until the
      fade. Where it turns so far round to leave that cutting to the door would
      flip it from one side of the screen to the other, the camera stays on the
      ground watching it fly off instead, on purpose. The screen goes black the
      moment the last wave ends: you never see the horde vanish or the dead
      stand up.
- [ ] Spotted (about 11.6 to 15.2 s in) has you in it with the helicopter that
      finds you, nothing in front of your head, and your head not in front of the
      helicopter: on every map with F8, on Crossroads above all (where the mast
      stands right behind you), in the biggest helmet, hat or hair you have, and in
      a real finale with the team wherever it ended. The one place to end a real
      finale on purpose is between the mast and its hut, in the two or three studs
      from one to the other: there your head is in it, a shoulder perhaps not, and
      with a friend right beside you the helicopter perhaps not either. Then
      stand with your back against a wall, with a wall or crates about chin-high
      behind you, in a corner, in a doorway and in a passage two or three studs
      wide, and press F8 on a map with no `Finale Beacon`, or with it taken out
      (with one, F8 moves you to it): your face is never behind any of them, nor cut
      off by the edge of the picture. The Output says where it films from, who is in
      it and whether the helicopter is (`[CutsceneSpotted] …`, section 4), and the
      picture is what it says. Where it says `without the helicopter`, no sheet or
      straight edge of light lies across the picture at night. Two to four players:
      each sees their own face on their own screen, a teammate's shoulder in front of
      its chin at the most, and the others within 30 studs in it as well, one of them
      perhaps partly behind another.
      The helicopter never seems to turn round at the cut into the shot or out of
      it. With Reduce Motion on the same, from one still camera.
- [ ] Among trees (Zombieville), F8 from a few places round the mast: the
      helicopter is in every shot from the fly-in to the fade, HOLD ON TO
      SOMETHING above all. A tree in the way is gone from the cut on, whole and
      with its shadow, and none comes or goes while a shot is on. Afterwards,
      and after F8 again, every tree is back.
- [ ] Nothing catches as Spotted begins. The game looks for that camera's place
      through the last three seconds of Inbound, a little each frame: with four
      players by the mast, on a tablet or a phone, Inbound runs as smoothly as the
      Sighting before it, and the cut at 11.6 s is on time.
- [ ] At night (every real escape): in the Sighting, Inbound and the dust-off the
      helicopter's body reads, not only its lights: a dark olive airframe with a
      cool moonlit side toward the camera and a faint cold edge along its roof,
      tail boom and rotor, and far out a faint cold outline round it (never
      showing through the mast or a building in front of it). The sky stays
      black and the mast's red lights still blaze; the Boarding is barely
      changed (a touch lighter and cooler). As the helicopter passes low over
      the roofs and the mast in Inbound, no cool patch of light slides across
      them and the team with it (if one does, bring FILL_RANGE and RIM_RANGE
      down toward 30). Once the film has faded and the poster is up, nothing
      of it is left: in the Explorer the helicopter is gone from the camera,
      and no FL_MoonFill, FL_MoonRim, FL_MoonSheen or FL_NightLamps is anywhere,
      and Lighting's ClockTime, Brightness and ExposureCompensation read what they
      did before the film. Too bright or too dark: the numbers are at the top
      of src/client/Effects/CutsceneNight.lua (FILL_BRIGHTNESS,
      RIM_BRIGHTNESS, SHEEN_FILL_MAX, SHEEN_EDGE_MAX, LIFT). A preview with F8
      before dusk looks exactly as it used to.
- [ ] At night by a very tall mast (Crossroads): in the Sighting (about 5 to 7.6 s)
      and the first second of Inbound the helicopter reads at a glance, 400 studs
      off: a pale body with a bright cold edge and its rotor turning, a white
      point at the searchlight and a brighter beam from it, red and green points at
      the tail's sides, a red flash about once a second that reddens its edges. As
      it passes behind the mast or a roof all of that is hidden with it, points
      included. By about 8.8 s it has faded into the look it had before, with no
      jump but at the cut, and Inbound from there on, Spotted and the dust-off look
      exactly as they did. The sky stays black, and no light moves over the roofs
      or the team. The numbers are the FAR_ and LAMP_ ones at the top of
      CutsceneNight.lua. Reduce Motion on: the red point is steady and the edges
      never redden.
- [ ] A film cut short leaves nothing behind. Press F8 at night, and in the Sighting,
      with the helicopter in view, run
      `workspace:SetAttribute("FL_RoundState", "Lobby")` in the client's command bar
      (it changes nothing on the server): the picture fades back up to your own
      camera, and in the Explorer nothing is left under the camera, neither the
      helicopter nor FL_NightLamps. Again during Spotted: the same. (Stop the
      playtest after: that client believes the round is over.)
- [ ] The ride out is steady (no shake, no blade across the picture, nobody cut
      off at the top), and with Reduce Motion on it holds still on the helicopter
      after a short dip to black.
- [ ] In the last shot the ground stays in view under the door sitters right up to
      the fade (the helicopter climbs away at about 140 studs a second), and its
      rotor is still heard.
- [ ] From the approach to the lift-off the camera sways very slightly and the
      rotor wash shakes it softly near the ground; with SCREEN SHAKE off or Reduce
      Motion on it is dead still.
- [ ] Touchdown and the dust-off keep the whole helicopter in the picture: only the
      blades cross the black bars. The dust-off opens with the helicopter low in
      the frame and the door sitters readable, and it rises into the room above
      it, the tail and the rotor head staying under the top bar. With Reduce
      Motion on too: there the dust-off is one wide still shot that holds all of
      it from the ground to the dip into the ride (with no ride, as it flies off).
- [ ] Everybody in the film is their own avatar: play it with a friend and find
      both of you in the run, the climb and the seats, on both screens, with your
      own clothes, hair and hats, nobody missing or grey, and no yellow
      `could not be copied` line in either Output (that line is what tells, alone
      with F8 as well: a copy that fails can leave the picture looking right). In
      the open door you face out, legs over the side, never with your back to the
      camera. The same for one player on R6, if you can (Studio's File > Avatar
      Settings). Where the door is high the arms swing up, hold and come down with
      the body, never a beat behind it: for the two who sit in the open door
      (everybody, when one or two play) that is a cabin floor more than 8 studs
      over the ground outside it, and for anybody going to a seat inside, more
      than 6.5. Once somebody sits, no arm or leg twitches, drifts or winds round.
      When the film is over, no `FL_StandIn` is left under the camera in the
      Explorer.
- [ ] The door sitters' outer arms (Seat 1's right, Seat 2's left; you sit in
      Seat 2, or in Seat 1 when the teammate beside you stood aft of you) fold in
      smoothly as they land on the sill. On R15 the arm turns in at the shoulder
      and the hand rests on the thigh in front of the belly (on a block avatar
      most of the forearm and half the upper arm are inside the body: judge that
      it reads, and that the chest does not flicker where the arm lies in it); on
      R6 it is lowered to hang at the side behind the door's post, without rising
      first. As the hop back carries them in past the door's post, that arm fades
      out, and back in once they have landed (about a third of a second in all),
      so none of it slides through the post, and at rest none of it pokes out
      through the hull. A watch or glove goes and comes back with the arm, and a
      layered sleeve follows the folded arm (through that moment of the hop it
      stays, without the arm: known); with Reduce Motion on they fold just the
      same. In the last shot their legs swing gently and their heads tip down and
      out (not under Reduce Motion). Two players with the same avatar side by
      side: their arms do not flicker where they overlap.
- [ ] In the last shot, about a second before the fade, the nose comes back up a
      little as the helicopter reaches its speed: the cabin and the sitters tip
      back a touch, the horizon stays level, and the sitters' feet stay clear of
      the bottom bar.
- [ ] A BuildHelicopter copy moved into ReplicatedStorage > Assets > Objectives as
      Helicopter: its door sitters fold their arms in as the built-in's do. Delete
      its `FL_BuiltInFit` attribute and they keep the sit's arms and sit still in
      the last shot.
- [ ] At 30 fps (or the phone emulator) both rotors read mostly as a blur (any
      backward strobe faint), with no shimmer where the blades cross their blur
      disc, and their blades cast no moving shadows on the sitters.
- [ ] At night (F8 late in a round, or a real finale): the cabin light turns red
      over the lift, before the cut to the door; the two anti-collision lamps blink
      together (steady under Reduce Motion); the door light makes a warm pool on
      the door sitters, heads to laps, and on the sill, with no glare in the last
      shot, and the ground under the belly stays dark; the glass reads as glass.
- [ ] The lettering, judged by daylight (at night it is as dark as the hull): RESCUE
      on both sides of the tail and FL-205 on the fin's right face stand upright and
      read left to right, in the escape and with BuildHelicopter, and the fin's left
      face, behind the tail rotor, is clean.
- [ ] Settings > SCREEN SHAKE reads "Kick from blasts and heavy hits; the escape's
      hand-held camera." on one line, clear of its ON/OFF, on desktop and a phone.
- [ ] The rotor wash: thin through the runs, a burst at the lift-off, its colour
      matching the ground. Pilot lines fade out, tagged PILOT.
- [ ] The HUD is hidden the whole time, and the music is calm, not drums.
- [ ] Black, then the poster `ESCAPED` and `LIGHT TOWERS 3/3. THE CHOPPER GOT YOU
      OUT.`, with no frame of gameplay in between.
- [ ] 20 seconds after the poster comes up, it goes and the main menu opens on
      `CHOOSE A MODE`: no map vote, no countdown. Wait a full minute on the menu:
      no round starts by itself. A lost Campaign round (a wipe) does the same
      after its poster. To reach a poster in seconds, end the round with the
      `EndRound` or `EndRound:wipe` test switch (docs/RANDOM_EVENTS.md, *Studio
      test switches*); it skips the finale and the film.
- [ ] PLAY AGAIN on the poster: the menu opens with a CAMPAIGN countdown, the map
      vote opens with it once the 22 seconds after the round are
      up, and the next Campaign round starts about 42 seconds after the last one
      ended.
- [ ] With two players, only one of them presses PLAY AGAIN: the other goes to the
      menu at 20 seconds. Tonight's sheet shows them that countdown (it always shows what
      the server is doing), and about 22 seconds after the end the map vote card
      comes up over it as well. They vote on it, and nothing else: they are in the
      round when it starts. If they neither vote nor pick CAMPAIGN, it starts
      without them.
- [ ] With two players or more the poster has a card for each, with their face, a title and
      why. The numbers over the cards are the cards' added up, on every screen the same.
      With nobody dead at the end NOBODY LEFT BEHIND comes down last, top right. With
      somebody dead there is no stamp, and their card says CARRIED OUT.
- [ ] The card with the XP comes up from below, between the buttons and the money, and is gone
      eight seconds in. The last twelve seconds have nothing over the poster.
- [ ] MAIN MENU on the poster: the menu at once, `CHOOSE A MODE`, no countdown at any
      point.
- [ ] From the menu, pick CAMPAIGN again: the countdown and the map vote,
      then a new Campaign round.
- [ ] The next round's camera is normal first person.

### Phone and accessibility

- [ ] Phone: the card is two lines, the sentence and, under it, the numbered pips and
      where to look; both read at arm's length, and nothing of the HUD is on them. A
      wave's card comes up behind it, a boss's puts it down under itself for a second.
- [ ] Phone: the sign is never on a button, and its arrow beside the crosshair never
      hides what you aim at.
- [ ] Phone: every puzzle prompt works with TAP and the USE button, and the keypad
      and the switch panel fit the screen. Gamepad: X opens them, the D-pad moves
      between their buttons, B closes them.
- [ ] Phone (844 × 390): in the prep and the breathers the card stays up, and the
      countdown is under it.
- [ ] Studio's docked game view (540 to 650 pixels tall): the card stays
      up through the prep and the breathers, clear of the countdown,
      and a boss bar pushes the countdown down rather than under anything.
- [ ] Phone: only the two nearest lit towers keep their floodlights on (every lit
      lens still glows).
- [ ] Phone: the escape runs smoothly, no thumbstick shows during the flight, and it
      comes back afterwards. The helicopter is the lean build: no cockpit or cabin
      fittings, lettering or cargo hook, and nothing structural missing.
- [ ] A 4:3 tablet (an iPad in the Device Emulator) and a 16:10 window: the escape
      shows the same picture between thicker bars, with nobody cut off in the last
      shot and no rotor showing at the top of it.
- [ ] MASTER VOLUME and SOUND EFFECTS each turn the rotor down with everything else.
- [ ] Gamepad: X holds the mast's switch, and the card says so by its sign.

### Classic and Versus after Campaign

With `Debug.PreviewCutscene` off (as committed):

- [ ] After a Campaign round, a Classic round on the same map: the mast looks
      exactly as you built it (test one lens built at Transparency 0 and one at
      0.3), the markers are as you left them, no towers remain, items are back on
      the pads that were under towers and puzzle spots, no arrow is left over,
      `Workspace > FL_Campaign` holds only its three empty folders (Towers, Props,
      Debug), so no junction box, fuse case, note, tag or amber circle is left and
      nobody has a fuse at the hip, there is no Campaign card, and the wave pips
      and the clock are back.
- [ ] Classic still shows `Wave 3 of 15 — …`, the 15:00 clock,
      `30 seconds! Hold on!` at 14:30, and the EVAC flare at 14:20.
- [ ] The Classic vote still offers BACKROOMS.
- [ ] A Classic win still goes on as it always has: the poster, the map vote 8
      seconds in, then the lobby counting down, and the next Classic round starts
      by itself about 50 seconds after the last one ended. A Classic wipe still
      sends everybody to the menu at 8 seconds, except whoever has pressed PLAY
      AGAIN on the poster by then: their round starts about 30 seconds after the
      last one ended.
- [ ] Classic takes a friend in as Campaign does: at once before wave 1 or in a
      breather, otherwise at the next breather, at any wave (`YOU JOIN IN 0:42`).
      In wave 15 they watch, and are in the next round.
- [ ] Versus with 4 players (Clients and Servers) still splits the teams and swaps
      halves.
- [ ] Versus with 4 players: at half time everybody presses RETURN TO LOBBY and
      picks CAMPAIGN. No Versus round starts when the half-time clock runs out,
      none starts once the Campaign round's poster is gone, and the next Versus
      match starts at half 1.

### Edge cases with several players

- [ ] A dead teammate, a downed one, a pinned one and one out of lives all board.
      The dead come back on the floor between the team and the helicopter (not on a
      car roof, not inside a teammate), and cannot walk off while they hold W.
- [ ] An acid pool under the team as the finale ends hurts nobody during the
      escape.
- [ ] A settings or vault panel left open as the escape starts closes cleanly.
- [ ] A friend leaves during the escape: it carries on.
- [ ] A friend joins mid-round: they watch (`YOU JOIN IN 0:42`, counting down to the
      end of the wave), then drop in at full health beside a lit tower at the next
      breather. You read that they are coming. Joining while a tower's puzzle is
      under way, their card shows its step, and the code or the order once
      somebody has read it.
- [ ] A friend joins before wave 1, or while a breather is running: they are in at
      once.
- [ ] A friend dies once, then closes the game mid-wave and joins you again: they
      never have to pick a mode. They watch, and drop in at the next breather at 50
      health with two lives left. If they close it in a breather and are back
      before the wave starts, they wait for the breather after.
- [ ] The same in the finale: they join as its next wave starts (`YOU JOIN AT THE
      NEXT WAVE`), unless they were dead when they went. In its last wave they
      watch, and are on their feet for the escape: they board, and their poster
      says `ESCAPED`.
- [ ] A friend closes the game while the round's map is loading, or in the prep, and
      joins you again: they never have to pick a mode. Before wave 1 they are in at
      once, after it at the next breather, at full health.
- [ ] A friend's connection drops and you are alone: open the pause menu, and the
      horde stands still until their game has loaded. While they load it reads
      `PAUSED WHILE (their name) LOADS IN.`
- [ ] (Live servers) A player the matchmaker sends from another server is let in
      only once their game has loaded, never while still on the loading screen.
- [ ] During the escape a newcomer is told the round is too far in and to pick a
      mode again when it ends (never that they are in the next one), and keeps the
      main menu through it and after it: the poster does not come up over the menu.
- [ ] A friend uses LEAVE MATCH after wave 1 starts: they are not dropped back in
      this round, not even after closing the game and joining again, and tonight's
      sheet on the main menu shows them the number of waves fought, which passes 14
      in overtime.
- [ ] Two of you finish POWER ON at the same moment: one finale.
- [ ] Eight players: everybody boards, the seventh and eighth standing in the
      aisle.
- [ ] Two `Red Beacon Light`s at exactly the same height at the top of the mast:
      with DrawSites on, the red disc is still 30 or more studs from the foot the
      opening climb starts at.
- [ ] Two players: one presses F8 while the mast is on standby, the other holds
      POWER ON while it plays. After the round the mast is as you built it.
- [ ] Optional: during the escape, with the Test tab's view switched to Server, run
      `workspace:SetAttribute("FL_CampaignCutsceneAt", nil)` in the command bar.
      Every camera comes back, and the round still ends about 31 seconds after the
      escape began.

### Find the way out

On the Backrooms, picked in a Campaign vote.

- [ ] `TONIGHT'S JOB` comes up at the ready gate: TURN ON THE LIGHTS, POWER THE EXIT DOOR,
      HOLD OUT, THEN GET OUT. Not a second time in the next round there.
- [ ] The card reads `GO TO LIGHT 1`, `FOLLOW THE ORANGE CABLE`, and the cable leads there.
- [ ] No fuse box, paper or door of the Classic hunt can be used.
- [ ] Light 1, 2 and 3 in turn. The boards are titled `LIGHT 2 · PANEL` and `LIGHT 3 · SWITCHES`,
      and the note and the tag say LIGHT too.
- [ ] A light knocked out says `LIGHT 1 WENT OUT`, and it can be turned on again.
- [ ] After light 3: `THE EXIT DOOR HAS POWER`, the last cable glows, the sign says EXIT DOOR.
- [ ] `SWITCH ON THE EXIT DOOR` starts the 2:30. At 0:20 the door is open and the card says
      `GET TO THE DOOR`; at the door, `WAIT AT THE DOOR`.
- [ ] Everybody there: out at once. One of you stays away: out as the clock ends.
- [ ] The poster: `ESCAPED`, `LIGHTS 3/3. YOU FOUND THE WAY OUT.`
- [ ] From the start to the poster nothing says tower, mast or chopper. No helicopter comes.
- [ ] Classic there afterwards: the fuse hunt, the papers and the loot room work as ever.

### Before you publish

- [ ] `Debug.QuickTest = false`, `Debug.DrawSites = false`,
      `Debug.SkipPuzzles = false` and `Debug.PreviewCutscene = false`
      (`studio-scripts/Preflight.lua` reminds you of each one left on).
