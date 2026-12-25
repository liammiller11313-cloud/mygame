"""record.py casting|same [set …]: the takes of takes.json, eight at a time, into takes/<set>_<n>.wav (24 kHz).

`casting` gives a direction in words to Qwen3-TTS-12Hz-1.7B-VoiceDesign; `same` lets Qwen3-TTS-12Hz-1.7B-Base say other words in the
voice and the mood of a take that is there. Both are open models (Apache 2.0): their folders go into model/design and model/base.

    python 3.12, torch (the build for the processor will do), pip install qwen-tts soundfile
"""
import json, os, sys, torch, soundfile as sf
from qwen_tts import Qwen3TTSModel

HERE = os.path.dirname(os.path.abspath(__file__))
PLAN = json.load(open(HERE + "/takes.json"))
what, only = sys.argv[1], sys.argv[2:]
model = Qwen3TTSModel.from_pretrained(HERE + "/model/" + {"casting": "design", "same": "base"}[what], device_map="cpu", dtype=torch.bfloat16, attn_implementation="sdpa")
os.makedirs("takes", exist_ok=True)
for name, job in PLAN[what].items():
    if only and name not in only:
        continue
    n = 8
    said = [" ".join(line[1] for line in job["lines"])] * n
    torch.manual_seed(job["seed"])
    if what == "casting":
        sounds, rate = model.generate_voice_design(text=said, language=["English"] * n, instruct=[PLAN["directions"][job["how"]]] * n, max_new_tokens=job["most"])
    else:
        # `from` is a take, and from which second to which of it: what is said there has to be known to the letter.
        take, start, end, words = job["from"]
        ref, rate = sf.read("takes/%s.wav" % take, dtype="float32")
        ref = ref[int(start * rate) : int(end * rate)]
        sounds, rate = model.generate_voice_clone(text=said, language=["English"] * n, ref_audio=[(ref, rate)] * n, ref_text=[words] * n, max_new_tokens=job["most"])
    for i, sound in enumerate(sounds):
        sf.write("takes/%s_%d.wav" % (name, i), sound, rate)
    print(name, ["%.1f s" % (len(sound) / rate) for sound in sounds], flush=True)
