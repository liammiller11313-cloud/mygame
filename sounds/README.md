# Sounds made for this game

| file | what it is |
|---|---|
| `FilmVoices-3.ogg` | every line of the people on the TV in the first film (THE LAST QUIET NIGHT), one after another, with silence between them: 61 seconds, 48 kHz, one channel. Upload that one file; how, and what it is called then, is in [`docs/CAMPAIGN.md`](../docs/CAMPAIGN.md) under "The voices" |
| `source/` | what made it |

Where each line begins and ends in the file is in `src/shared/Config/IntroReel.lua`, and how long the whole file is: by that the
game knows it from an older one. The two belong together: a new file is a new number behind its name, a new length and new times.

## How the voices were made

Nobody was recorded, and nobody's voice was copied. The speech is made by **Qwen3-TTS** (1.7B, by the Qwen team), an open model whose
license, Apache 2.0, allows this. It takes two things: what is said, and in plain words who says it and in what state. So the
newsreader, Dana and the man of the advert are people who were described, not people who exist. Nothing of the model is in this repository.

It was done as one does it with actors:

1. **A casting.** `source/takes.json` has the directions. Each was given eight times, and every time somebody a little different answered:
   72 takes of the newsreader's and Dana's parts, each whole from the first word to the last, so that the fear grows by itself. Two of them
   are who they are: `newsA_4` and `danaD_2`. They were in the file before this one, and the owner said: good, only more fear.
2. **Afraid.** The newsreader got a new direction (`newsD`): not how he feels, but what it does to him. A voice gone thin, short of breath, he has
   to swallow, he pleads and never commands. It is the same man all the same: a meter that knows voices gives him 0.93 to 0.96, where 1 is the
   very same voice and another person gets less than 0.86.
   Dana was given something to be afraid of first, as actors do it: "Oh my God, they're right behind us! Keep going!" (`behind`).
3. **The same people again.** The second model of the family takes a take and says other words in its voice and its mood. What Dana says after
   those words is still full of them. Every line in the film but the advert is from there, eight tries of each. The eleven sets that the film
   comes from are in `takes.json`; with the ones that led nowhere it was 224 takes for this file.
4. **The choice.** `source/measure.py` says of every take whether the words are the right ones (a model that writes down what it hears), where
   each word begins and ends, how natural it is (UTMOS, 1 to 5, a meter taught by listeners), and how high and how lively the voice is.
   `source/feel.py` says how afraid somebody sounds. (`chosen` in `takes.json` says which take each line is.)
5. **The cut.** `source/cut.py` lays each line into its time in the film. It takes out silence between two words, or leaves a little more of it, and it
   makes the breaths louder that are in the takes: the gasp before "Dana?", the one between two cries. No voice is stretched, turned higher, or
   changed in any other way.
6. **The file.** `source/reel.py` puts the lines into one file and writes the times.

What the two meters say of the lines the owner heard first, and of these:

| line | fear | distress | anger | natural |
|---|---|---|---|---|
| "Police say stay inside ... Dana?" | 0.1 → 1.8 | 0.0 → 1.7 | 0.8 → 1.6 | 4.4 → 4.4 |
| "I don't know what this is ..." | 1.1 → 1.8 | 2.0 → 2.5 | 0.9 → 0.9 | 4.3 → 4.4 |
| her cry | 0.0 → 1.8 | 0.0 → 2.9 | 1.6 → 1.2 | 4.0 → 4.3 |
| "Listen to me ..." | 0.5 → 1.2 | 0.0 → 1.8 | 1.1 → 0.8 | 4.5 → 4.4 |
| "People are just gone ..." | 0.0 → 0.8 | 0.8 → 1.9 | 1.2 → 0.9 | 4.5 → 4.3 |
| "So they opened this door ..." | 0.0 → 1.0 | 0.0 → 1.2 | 0.0 → 0.8 | 4.5 → 4.5 |
| "Listen to me ...", on the Backrooms | 0.5 → 1.6 | 0.4 → 1.8 | 1.2 → 1.1 | 4.4 → 4.1 |

What was learned on the way:

- **Direct a person, not a feeling.** "Terrified and confused, close to panic", and "screaming", made Dana shriek like a cartoon: 2.5 on that
  meter on average, and 3.3 at best. "She is short of breath and confused, but she is a professional and tries to keep reporting" made
  her somebody one is afraid for: 3.3 on average, and 4.1 at best.
- **A shout is angry.** "Hey! Hey, get back!" was heard as anger, however it was said, and so was "No! Get back!". Somebody who is afraid begs:
  "No! No, please! Get back!"
- **What somebody has said just before is still in the voice.** That did more for Dana than any direction. For the newsreader it did less: after
  something terrible to say he was in a hurry, and not afraid.
- **People do not talk in finished sentences.** "Okay, uh... this just came in", "and they... they just don't stop": the lines are written the
  way somebody says them who has not read them before.
- **Say how fast.** Without a word about it, a shaken voice takes twice the time the film has.
- **The meter for fear goes by the words as well.** It hears nothing in "this just came in", whoever says it. Such a line was chosen by what fear
  does to any voice: higher, less steady, and more breath in it.

To make them again, all from one folder (the takes, the measurements and the lines are kept in it), with the models in `source/model/`:

    python source/record.py casting      the casting: 13 directions, eight takes each, into takes/
    python source/measure.py             what each take is like, into measured.json; then choose, and write `from` in takes.json
    python source/record.py same         the same people with the other lines (one set can be made from another before it)
    python source/measure.py             and those
    python source/feel.py                how afraid they are, into felt.json; then choose, and write `chosen` in takes.json
    python source/cut.py                 every line into parts/, and whether it fits its time in the film
    python source/reel.py FilmVoices-4   the file, and FilmVoices-4.lua with what goes into IntroReel.lua

`record.py`, `measure.py` and `feel.py` say which Python packages they need. The models are on huggingface.co:

| folder | what |
|---|---|
| `model/design`, `model/base` | Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign and -Base |
| `model/whisper`, `model/letters` | openai/whisper-small.en, facebook/wav2vec2-base-960h |
| `model/feel`, `model/listen` | the heads of laion/Empathic-Insight-Voice-Small, mkrausio/EmoWhisper-AnS-Small-v0.1 |
| `model/utmos.jit` | the file of balacoon/utmos. It was made for a graphics card: it is a zip, and in the `.py` files inside it `"cuda:0"` has to become `"cpu"` |

Then all of it runs on a computer without a graphics card, eight takes at once at about the speed of speech.
