# Playtest: alpha 77, real sounds and real voices

Twenty-six recordings of the owner's are in, the people on the first film's TV speak like people, and four things the pictures of
alpha 76b showed are mended. **What is in `docs/PLAYTEST_ALPHA_72.md` to `docs/PLAYTEST_ALPHA_76.md` and has no tick yet is looked
at on this build as well.**

Tick a box when it behaves. When one does not, write down what you saw or heard, the map, the device, and the yellow or red lines of
the Output. For a sound: what it is, and whether it is too loud, too quiet, late, cut off or the wrong one.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha77b**, and the client's line says **92/92
      controllers loaded**.
- [ ] **The voices are one file to upload**: `sounds/FilmVoices-2.ogg`. In Studio: **View → Asset Manager → Import** (or
      create.roblox.com → Development Items → Audio → Upload), then allow it for this experience. Put a **Sound** with that id into
      **ReplicatedStorage → Assets** and name it **News Voices**. Roblox looks at a sound before it lets it play; until it has, the film
      speaks as it did in alpha 76 and says so in the Output.
- [ ] **The gold is one file to import**: `models/Gold-1.glb`, with **Import 3D**, every setting as it is. Drag the model `Gold-1` into
      **ReplicatedStorage → Assets**, beside `Paint-1` and `Paint-2`, and save. Without it a golden gun looks as it did.

## 1. Do the new sounds come? (two minutes)

`studio-scripts/CheckSounds.lua`: press Play, set the command bar to **Client**, change `NEW = false` to `NEW = true` in it, paste
it, Enter.

- [ ] It lists **26** recordings. Send the whole list: it says how long each one is, and how much of it the game uses.
- [ ] None says **FAILED**. One that does is not allowed in this place: the game plays the old sound for it, and it wants another id.
- [ ] While it plays them one after another: does each of them **begin at once**, or is there a silence or something else first? A shot, a
      bang or a tick with a silence before it comes too late in the game. Write down the names of those.

## 2. The people on the TV

`workspace:SetAttribute("FL_DebugTest", "Intro")` in the server's command bar plays the first film as often as you like.

- [ ] With **News Voices** in Assets the Output says `[Intro] the people on the TV speak out of the recording News Voices`.
- [ ] Do they sound like **people**? The advert is far too cheerful. The newsreader talks as somebody does who has just been handed bad
      news: "Okay, uh...", quick, and worried from "We've got Dana out there" on. Dana holds herself together, takes a breath, and then
      really shouts at somebody who is not us. "Dana?" is a question the first time, and not the second.
- [ ] Each line is over before the next begins, and its mouth goes with it. Two are broken off on purpose: Dana's last "Get", and his "do
      not open the".
- [ ] Is anybody too quiet or too loud beside the rain and the siren?
- [ ] On **Backrooms** she says it low: "So they opened this door, and... they were gone."
- [ ] Was `FilmVoices-1` in Assets already? It may stay or be deleted: the game looks at every voice file there and takes the right one.
      If the older one is the only one, the film speaks with Roblox's voices, and the Output says which file it wants.

## 3. The first film's own sounds

- [ ] The clock on the wall says tick, and tock.
- [ ] The **siren** comes nearer from 0:30 on, and breaks off as the car hits the pole (0:38).
- [ ] The **crash** is on the moment the car hits.
- [ ] The **hands on the window**: one big bang (0:43.3), and two weaker ones right after it. His hands are on the glass at each of them.
- [ ] **Three knocks** on the door (0:45.5): three hits, one for each time the door jumps.

## 4. In a round

- [ ] RPG-7, Flare Gun and M24 have sounds of their own.
- [ ] A gun with a **suppressor** has the suppressed shot, and an SMG sounds lighter than a rifle. Hold the trigger: it does not smear.
- [ ] **Metallic**: the floor cracks just before the pound lands, and the roar is a machine's.
- [ ] A teammate going down is a radio beep, SAVED a soft chime, a ping a ping, and a line off the wheel the key of a walkie-talkie. None of
      them is too loud over a fight.

## 5. The menus and the bench

- [ ] The tube **ticks** as LIGHT comes on, a **stamp** is a stamp (CLEARED, OWNED, LEVEL), the results' word is slammed down.
- [ ] The lobby's clock ticks from ten to four, and is heavier for three, two, one.
- [ ] Rolling numbers tick, without a smear, and go up with the number.
- [ ] LEVEL has its own sound. PLAY, the shop's lamp and the bench's lamp are a switch.
- [ ] **Gunsmith**: a drawer sounds like a drawer, out and in; the wrench turns when a part is fitted; the can sprays when a paint goes on; a
      name is typed, and each letter of it is punched.

## 6. What the pictures showed

- [ ] **GOLD** with `Gold-1` in Assets: light and dark run over it like over real gold, in the hands, on the bench, on the floor, on a
      teammate's back and in the small pictures. Send one of it in the hands. (To try it without level 20:
      `workspace:SetAttribute("FL_DebugTest", "Smith")` in the server's command bar, and buy it.)
- [ ] **The helicopter far out**, as it first comes past the mast: green, with its stripe, and not a gray cut-out. (F8, or win a real
      Campaign round.)
- [ ] **Its searchlight** has no stripes and no grid in it, and no hard edge. It is brightest at the lamp and gone before its end. The same
      for the **street lamp** in the first picture of the first film. Send a picture of each: how strong they are is worked out, not seen.
- [ ] On a **computer**, the gunsmith right after joining: is the wall behind the bench black at first? For how long?
