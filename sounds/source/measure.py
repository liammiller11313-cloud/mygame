"""measure.py [set …]: what can be known of a take without listening. Writes measured.json, and a line for each take, the most natural first.

Whether the right words were said (Whisper, small.en), where each word begins and ends (wav2vec2, its letters laid along the sound), how
natural it is and how clean (UTMOS and DNSMOS, 1 to 5), how high the voice is and how far it moves. The three models lie in
model/whisper, model/letters (both as Hugging Face has them) and model/utmos.jit.

    pip install transformers soundfile scipy praat-parselmouth speechmos
"""
import difflib, glob, json, os, re, sys, numpy as np, torch, soundfile as sf
from math import gcd
from scipy.signal import resample_poly
import parselmouth
from speechmos import dnsmos
from transformers import Wav2Vec2ForCTC, WhisperForConditionalGeneration, WhisperProcessor

HERE = os.path.dirname(os.path.abspath(__file__))
PLAN = json.load(open(HERE + "/takes.json"))
hears, notes = WhisperForConditionalGeneration.from_pretrained(HERE + "/model/whisper").eval(), WhisperProcessor.from_pretrained(HERE + "/model/whisper")
spells, LETTERS = Wav2Vec2ForCTC.from_pretrained(HERE + "/model/letters").eval(), json.load(open(HERE + "/model/letters/vocab.json"))
utmos = torch.jit.load(HERE + "/model/utmos.jit", map_location="cpu").eval()


def at16(a, rate):
    return resample_poly(a, 16000 // gcd(16000, rate), rate // gcd(16000, rate)).astype("float32")


def plain(text):
    return [w for w in re.sub(r"[^a-z' ]", " ", text.lower().replace("-", " ")).split() if w]


def heard(x):
    f = notes(x, sampling_rate=16000, return_tensors="pt", return_attention_mask=True)
    with torch.no_grad():
        r = hears.generate(f.input_features, attention_mask=f.attention_mask, max_new_tokens=90)
    return plain(notes.batch_decode(r, skip_special_tokens=True)[0])


def places(x, words):
    """[(word, from, to)]: the best way through the sound with these letters in this order, silence allowed between any two"""
    x = (x - x.mean()) / (x.std() + 1e-7)
    with torch.no_grad():
        p = torch.log_softmax(spells(torch.tensor(x)[None]).logits[0], -1).numpy()
    tokens, owner = [], []
    for i, w in enumerate(words):
        if i:
            tokens.append(LETTERS["|"]), owner.append(-1)
        for c in w.upper():
            tokens.append(LETTERS[c]), owner.append(i)
    T, S = len(p), 2 * len(tokens) + 1
    state = [LETTERS["<pad>"] if s % 2 == 0 else tokens[s // 2] for s in range(S)]
    best, back = np.full((T, S), -1e9), np.zeros((T, S), int)
    best[0, 0], best[0, 1] = p[0, state[0]], p[0, state[1]]
    for t in range(1, T):
        for s in range(S):
            ways = [(best[t - 1, s], s)] + ([(best[t - 1, s - 1], s - 1)] if s else [])
            if s > 1 and s % 2 and state[s] != state[s - 2]:
                ways.append((best[t - 1, s - 2], s - 2))
            top = max(ways)
            here = p[t, state[s]] if s % 2 else max(p[t, state[s]], p[t, LETTERS["|"]])
            best[t, s], back[t, s] = top[0] + here, top[1]
    s = S - 1 if best[T - 1, S - 1] > best[T - 1, S - 2] else S - 2
    path = [s]
    for t in range(T - 1, 0, -1):
        s = back[t, s]
        path.append(s)
    path, hop = path[::-1], len(x) / T / 16000
    out = []
    for i, w in enumerate(words):
        on = [t for t, s in enumerate(path) if s % 2 and owner[s // 2] == i]
        out.append((w, on[0] * hop, (on[-1] + 1) * hop))
    return out


def edges(a, rate, start, end, quiet=-38, most=0.35):
    """let out to where the voice really starts and dies away"""
    n = rate // 100
    e = 20 * np.log10(np.sqrt((a[: len(a) // n * n].reshape(-1, n) ** 2).mean(1)) + 1e-7)
    on, i, j = e > np.percentile(e, 99) + quiet, int(start * 100), min(int(end * 100), len(e) - 1)
    lo, hi = max(0, i - int(most * 100)), min(len(e) - 1, j + int(most * 100))
    while i > lo and on[i - 1]:
        i -= 1
    while j < hi and on[j]:
        j += 1
    return i / 100, j / 100


def pitch(a, rate):
    f = parselmouth.Sound(a.astype("float64"), rate).to_pitch(0.01, 60, 500).selected_array["frequency"]
    f = f[f > 0]
    st = 12 * np.log2(f / np.median(f)) if len(f) else np.zeros(1)
    return (round(float(np.median(f))) if len(f) else 0), round(float(np.percentile(st, 95) - np.percentile(st, 5)), 1)


found = {}
for name, job in {**PLAN["casting"], **PLAN["same"]}.items():
    if sys.argv[1:] and name not in sys.argv[1:]:
        continue
    want = plain(" ".join(line[1] for line in job["lines"]))
    for path in sorted(glob.glob("takes/%s_*.wav" % name)):
        a, rate = sf.read(path, dtype="float32")
        x = at16(a, rate)
        x = x / (np.abs(x).max() + 1e-6)
        where, i, lines = places(x, want), 0, {}
        for key, text in job["lines"]:
            k = len(plain(text))
            words = where[i : i + k]
            i += k
            start, end = edges(a, rate, words[0][1], words[-1][2])
            hz, moves = pitch(a[int(start * rate) : int(end * rate)], rate)
            lines[key] = dict(at=[start, end], hz=hz, moves=moves, words=[[w, round(f - start, 2), round(t - start, 2)] for w, f, t in words])
        with torch.no_grad():
            natural = float(utmos((torch.tensor(x) * 0.9 * 32767).to(torch.int16)[None]))
        same = difflib.SequenceMatcher(None, want, heard(x)).ratio()
        found[os.path.basename(path)[:-4]] = dict(natural=round(natural, 2), clean=round(float(dnsmos.run(x * 0.7, 16000)["ovrl_mos"]), 2), same=round(same, 2), lines=lines)
known = json.load(open("measured.json")) if os.path.exists("measured.json") else {}
json.dump({**known, **found}, open("measured.json", "w"))
for name, m in sorted(found.items(), key=lambda each: -each[1]["natural"]):
    print("%-18s natural %.2f clean %.2f words %.2f  " % (name, m["natural"], m["clean"], m["same"]) + "  ".join("%s %.2f s %d Hz" % (k, v["at"][1] - v["at"][0], v["hz"]) for k, v in m["lines"].items()))
