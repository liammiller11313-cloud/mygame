# Playtest: alpha 78, afraid

The owner heard the voices of alpha 77b and wrote: "good just add more fear in their voices and its good". So the people on the first
film's TV are afraid now, Dana can be the owner's own model, and the pill bottles are ready for a new label. **What is in
`docs/PLAYTEST_ALPHA_72.md` to `docs/PLAYTEST_ALPHA_77.md` and has no tick yet is looked at on this build as well.**

Tick a box when it behaves. When one does not, write down what you saw or heard, the map, the device, and the yellow or red lines of
the Output. The times are the film's own clock, which waits up to five seconds for somebody to turn on the TV: on a watch or in a
recording it may all be that much later.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha78**, and the client's line says **92/92
      controllers loaded**.
- [ ] **The voices are one file to upload**: `sounds/FilmVoices-3.ogg`. In Studio: **View → Asset Manager → Import** (or
      create.roblox.com → Development Items → Audio → Upload), then allow it for this experience. Put a **Sound** with that id into
      **ReplicatedStorage → Assets** and name it **News Voices**. Roblox looks at a sound before it lets it play; until it has, the film
      is spoken by Roblox's own voices and says so in the Output. `FilmVoices-1` and `FilmVoices-2` are not needed any more. They may
      stay: the game looks at every voice file there and takes the right one.
- [ ] **Dana**: put your model straight into **ReplicatedStorage → Assets**, beside `News Reporter`, under the name **Dana**.

`workspace:SetAttribute("FL_DebugTest", "Intro")` in the server's command bar plays the first film as often as you like.

## 1. The voices

- [ ] With **News Voices** in Assets the Output says `[Intro] the people on the TV speak out of the recording News Voices`.
- [ ] **Are they afraid?** The advert is as cheerful as ever. The newsreader is shaken from his first word, short of breath, and says "Listen
      to me, please" to you alone. Dana's voice shakes and is close to breaking, and then she cries out: "No! No, please! Get back!"
- [ ] And are they still **people**, and not somebody acting it? Say which line, if one is too much or too little.
- [ ] Each line is over before the next begins, and its mouth goes with it. Two are broken off on purpose: Dana's "Get", and his "do
      not open the".
- [ ] Is anybody too quiet or too loud beside the rain and the siren?
- [ ] On **Backrooms** she says it low, and looks at it, not at us: "So they opened this door, and... they were gone."

## 2. Your own Dana

Play the film twice: on a town, and on **Backrooms**.

- [ ] The Output of your own screen says `[Intro] ReplicatedStorage.Assets.Dana reports from the street`, and on Backrooms `from the
      house`. If it says why she cannot, send that line.
- [ ] **She is whole**: hair on her head, jacket, collar and tie, skirt, legs and shoes. Nothing of her hangs in the air, is stretched, is
      left behind when she turns, or is missing. The skirt and the jacket are the ones to look at if they are the newer kind of clothes
      (a mesh over the body): how Roblox draws those inside a TV picture cannot be tried here.
- [ ] **The street, 0:21 to 0:28**: she speaks into the microphone in her right hand, and her eyes and mouth can be seen past it. At 0:24
      she looks over her shoulder. At 0:26 she turns round, lets the microphone down and holds her other hand out at the one who comes.
      Then she is pulled out of the picture. She can be made out before the dark street, black clothes and all.
- [ ] The headline is not over her microphone: its red block can be seen while she speaks.
- [ ] **Backrooms**: at 0:22 she looks over her shoulder at the door. At 0:26 she leans in to it, and then she is not there.
- [ ] Is she afraid enough? She breathes quicker, shivers and keeps glancing aside, more and more. With a **Scared** picture in her head
      (see `docs/CAMPAIGN.md`) she has that face from her look over the shoulder on, in both places.
- [ ] If the Output says `[Intro] left out of Dana, for nothing holds it`, weld what it names to her.
- [ ] Send four pictures: speaking, looking round, her hand out, and one of Backrooms.
- [ ] Does the film stop for a moment as it begins, now that she is in it? On the iPad most of all.

## 3. The pill bottles

- [ ] The **pill bottles have a label**, on every map, on the floor, in the hand and on the hotbar tile. (Only once the new picture's id is in
      `src/shared/Config/PictureConfig.lua`; until then they are blank.) The Output says how many pictures were changed as the server starts:
      `[Fading Light] N picture(s) that Roblox refuses have their stand-in`. Look once on a published server with a second account as well.

## 4. Pictures that Roblox refuses

- [ ] Not playing, paste `studio-scripts/CheckPictures.lua` into the command bar and press Enter. A minute or two later it has a line for
      every picture in the place that Roblox does not give to this game, with the full name of what wears it, and it says where the
      nine flagged ones are. It changes nothing. Send all of it.
