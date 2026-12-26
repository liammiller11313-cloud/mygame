"""feel.py [set …]: what is felt in each line of the takes. Writes felt.json, and a line for each of them, the most afraid first.

Fear, distress, helplessness and anger, as LAION's Empathic-Insight-Voice-Small hears them (CC BY 4.0): small models taught by some
thousands of hours of voices, acted and real. They lie in model/feel (model_Fear_best.safetensors and so on), and the Whisper they
listen with, mkrausio/EmoWhisper-AnS-Small-v0.1, in model/listen. They go by the words as well: only takes of the same words
can be compared, and a line with nothing to be afraid of in its words gets next to nothing. A single word is too short for them.

    pip install transformers safetensors soundfile scipy
"""
import json, os, sys, torch, numpy as np, soundfile as sf
from math import gcd
from safetensors.torch import load_file
from scipy.signal import resample_poly
from transformers import WhisperFeatureExtractor, WhisperModel

HERE = os.path.dirname(os.path.abspath(__file__))
FELT = ("Fear", "Distress", "Helplessness", "Anger")
notes, listens = WhisperFeatureExtractor.from_pretrained(HERE + "/model/listen"), WhisperModel.from_pretrained(HERE + "/model/listen").encoder.eval()
heads = {name: {k.replace("_orig_mod.", ""): v.float() for k, v in load_file(HERE + "/model/feel/model_%s_best.safetensors" % name).items()} for name in FELT}


def felt(a, rate):
    x = resample_poly(a, 16000 // gcd(16000, rate), rate // gcd(16000, rate))
    f = notes(x / (np.abs(x).max() + 1e-9) * 0.8, sampling_rate=16000, return_tensors="pt").input_features
    out = {}
    with torch.no_grad():
        e = listens(f).last_hidden_state.flatten()
        for name, head in heads.items():
            v = head["proj.weight"] @ e + head["proj.bias"]
            for k in sorted({int(key.split(".")[1]) for key in head if key.startswith("mlp.")}):
                v = head["mlp.%d.weight" % k] @ torch.relu(v) + head["mlp.%d.bias" % k]
            out[name] = round(float(v[0]), 2)
    return out


def afraid(f):
    """somebody who is afraid suffers and is helpless. Somebody who only shouts is angry."""
    return f["Fear"] + (f["Distress"] + f["Helplessness"] - f["Anger"]) / 2


all_of_it = json.load(open("felt.json")) if os.path.exists("felt.json") else {}
found = {}
for take, m in json.load(open("measured.json")).items():
    if sys.argv[1:] and take.rsplit("_", 1)[0] not in sys.argv[1:]:
        continue
    a, rate = sf.read("takes/%s.wav" % take, dtype="float32")
    for key, line in m["lines"].items():
        start, end = line["at"]
        if end - start > 1.2:
            found["%s: %s" % (take, key)] = felt(a[max(int((start - 0.05) * rate), 0) : int((end + 0.1) * rate)], rate)
json.dump({**all_of_it, **found}, open("felt.json", "w"))
for name, f in sorted(found.items(), key=lambda each: -afraid(each[1])):
    print("%-34s %5.2f  " % (name, afraid(f)) + "  ".join("%s %.2f" % (k.lower(), v) for k, v in f.items()))
