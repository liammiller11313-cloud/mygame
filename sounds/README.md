# Sounds made for this game

| file | what it is |
|---|---|
| `FilmVoices-1.ogg` | every line of the people on the TV in the first film (THE LAST QUIET NIGHT), one after another, with silence between them: 55 seconds, 48 kHz, one channel. Upload that one file; how, and what it is called then, is in [`docs/CAMPAIGN.md`](../docs/CAMPAIGN.md) under "The voices" |
| `source/` | what made it |

Where each line begins and ends in the file is in `src/shared/Config/IntroReel.lua`. The two belong together: a new file is a
new number behind its name and new times.

## How the voices were made

Nobody was recorded. The speech is made by **Kokoro-82M** (version 1.0, by hexgrad), an open model whose license, Apache 2.0, allows
this. Nothing of the model is in this repository, and nothing in it is the voice of somebody who could be named.

`source/make.py` has every line as it is acted. A voice of that model is two things in one: whose voice it is, and how that person
speaks. The two can be mixed. So the newsreader is one man throughout, and where he stops reading he has somebody else's calm
(`LOWER`), and where he asks for Dana somebody's who really asks (`ASKING`). Dana worries like one and shouts like another,
and in the Backrooms she has the whisper of a third.

    python -m venv env && env/bin/pip install kokoro-onnx onnxruntime soundfile scipy pyworld praat-parselmouth pocketsphinx
    (the model as model/kokoro.onnx, and its voices as model/voices.npz, beside the three scripts)
    env/bin/python make.py              every line into parts/, and whether it fits its time in the film
    env/bin/python reel.py              all of them into FilmVoices-1.ogg, and FilmVoices-1.json with the times for IntroReel.lua

What was learned on the way, with a meter that was taught by what listeners said of recordings (DNSMOS, 1 to 5; the model by itself
gets 3.2 to 3.5, and every line here 3.0 or more but the two that are one word):

- Pitch turned up by three semitones or more, speech stretched, a whisper laid under a voice, a voice pushed until it breaks: each of
  these costs half a point, and all of them together made Dana a machine again (2.3 to 2.7).
- A voice that does it by itself costs nothing. Look for one that whispers before you make one whisper.
- Breaths between the sentences cost nothing either, and are half of what makes somebody sound out of breath.
