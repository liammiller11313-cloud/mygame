# Sounds made for this game

| file | what it is |
|---|---|
| `FilmVoices-2.ogg` | every line of the people on the TV in the first film (THE LAST QUIET NIGHT), one after another, with silence between them: 58 seconds, 48 kHz, one channel. Upload that one file; how, and what it is called then, is in [`docs/CAMPAIGN.md`](../docs/CAMPAIGN.md) under "The voices" |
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
   are who they are now: `newsA_4` and `danaD_2`.
2. **The choice.** `source/measure.py` says of every take whether the words are the right ones (a model that writes down what it hears), where
   each word begins and ends, how natural it is (UTMOS, 1 to 5, a meter taught by listeners), and how high and how lively the voice is.
   Pictures of the pitch decided the rest: a "Dana?" that goes up is a question, one that sinks is somebody who knows.
3. **The same people again.** The second model of the family takes a take and says other words, or the same ones once more, in its voice and
   its mood. Nearly every line in the film is from there, eight tries of each: the towns, the Backrooms, "Listen to me", Dana's part in the
   street. Only the line about the police and the advert are out of the casting itself. (`chosen` in `takes.json` says which take each line is.)
4. **The cut.** `source/cut.py` lays each line into its time in the film. The only thing it takes out is silence between two words. No voice is
   stretched, turned higher, or changed in any other way.
5. **The file.** `source/reel.py` puts the lines into one file and writes the times.

What was learned on the way:

- **Direct a person, not a feeling.** "Terrified and confused, close to panic", and "screaming", made Dana shriek like a cartoon: 2.5 on that
  meter on average, and 3.3 at best. "She is short of breath and confused, but she is a professional and tries to keep reporting" made
  her somebody one is afraid for: 3.3 on average, and 4.1 at best.
- **People do not talk in finished sentences.** "Okay, uh... this just came in", "and they... they just don't stop": the lines are written the
  way somebody says them who has not read them before.
- **Say how fast.** Without a word about it, a shaken voice takes twice the time the film has.
- The voices before these (alpha 77, Kokoro-82M) read well and could not act. The same meter gave their longer lines 4.0 to 4.2, and gives
  these 4.1 to 4.5. A shout and a single word get less from it, 3.8 to 3.9.

To make them again, all from one folder (the takes, the measurements and the lines are kept in it), with the models in `source/model/`:

    python source/record.py casting      the casting: 12 directions, eight takes each, into takes/
    python source/measure.py             what each take is like, into measured.json; then choose, and write `from` in takes.json
    python source/record.py same         the same people with the other lines
    python source/measure.py             and those; then choose, and write `chosen` in takes.json
    python source/cut.py                 every line into parts/, and whether it fits its time in the film
    python source/reel.py FilmVoices-3   the file, and FilmVoices-3.lua with what goes into IntroReel.lua

`record.py` and `measure.py` say which Python packages they need. The models are on huggingface.co: Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign as
`model/design`, Qwen/Qwen3-TTS-12Hz-1.7B-Base as `model/base`, openai/whisper-small.en as `model/whisper`, facebook/wav2vec2-base-960h as
`model/letters`, and the file of balacoon/utmos as `model/utmos.jit`. That last one was made for a graphics card: it is a zip, and in the
`.py` files inside it `"cuda:0"` has to become `"cpu"`. Then all of it runs on a computer without one, eight takes at once at about the speed
of speech.
