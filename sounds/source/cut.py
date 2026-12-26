"""cut.py: every line of the film out of the take that was chosen for it (takes.json, `chosen`), into parts/<line>.wav, and whether it fits.

A line that is said to its end has to be 0.12 s shorter than its time in IntroConfig; one that is broken off has to be longer than that.
`pauses` is [after which word, how long the pause may be], or below 0: how long it has to be. `breath` is [from, to, how much louder]: a breath
of the same take, right behind the line. `gasps` are more of those, louder where they are: what somebody who is afraid does between two words is in
the takes, and too quiet for a TV across the room. Nothing else is done to a voice but its loudness.
"""
import json, os, numpy as np, soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
RATE = 24000
TIME = dict(advert=3.2, news=2.75, inside=5.15, sick=4.6, back=1.5, dana=0.75, danaAgain=0.65, outside=2.8, backWayOut=1.1)
BROKEN_OFF = ("back", "outside", "backWayOut", "outsideWayOut")


def db(x):
    return 10 ** (x / 20)


def loudness(a, window=0.02, hop=0.005):
    n, h = int(window * RATE), int(hop * RATE)
    p = np.pad(a, (n // 2, n))
    return np.sqrt(np.array([np.mean(p[i * h : i * h + n] ** 2) for i in range(len(a) // h + 1)]) + 1e-12)


def spoken(a):
    """how loud it is while somebody speaks, in dB"""
    e = loudness(a, 0.05, 0.01)
    return 20 * np.log10(np.sqrt(np.mean(e[e > e.max() * 0.1] ** 2)))


def quietest(a, start, end, long):
    """where the quietest `long` seconds between the two begin"""
    e = loudness(a)[int(start / 0.005) : int(end / 0.005)] ** 2
    each = np.convolve(e, np.ones(max(int(long / 0.005), 1)), "valid")
    return start + 0.005 * int(np.argmin(each)) if len(each) else start


def shorter(a, start, end, over=0.02):
    """from `start` to `end` is taken out, and the two sides are let into each other"""
    i, j, n = int(start * RATE), int(end * RATE), int(over * RATE)
    u = np.linspace(0, np.pi / 2, n)
    return np.concatenate([a[:i], a[i : i + n] * np.cos(u) + a[j - n : j] * np.sin(u), a[j:]])


def longer(a, at, by):
    """`by` seconds more of the quiet that is there"""
    b = a[int(at * RATE) : int((at + 0.02) * RATE)]
    b = np.concatenate([b, b[::-1]])
    i = int((at + 0.02) * RATE)
    return np.concatenate([a[:i], np.tile(b, int(by * RATE / len(b)) + 2)[: int(by * RATE)], a[i:]])


def line(path, at, words, pauses=(), breath=None, gasps=(), lead=0.02, tail=0.09, loud=-18.0):
    take, rate = sf.read(path)
    assert rate == RATE
    a = take.copy()
    for start, end, by in gasps:
        i, j, n = int(start * RATE), int(end * RATE), int(0.03 * RATE)
        a[i:j] *= db(by * np.interp(np.arange(j - i), [0, n, j - i - n, j - i], [0, 1, 1, 0]))
    a = a[max(int((at[0] - lead) * RATE), 0) : min(int((at[1] + tail) * RATE), len(a))].astype(float)
    words = [[w, f + lead, t + lead] for w, f, t in words]
    for n, most in sorted(pauses, reverse=True):
        start, end = words[n][2], words[n + 1][1]
        over = end - start - abs(most)
        if most < 0 and over < -0.01:
            a = longer(a, quietest(a, start + 0.02, end - 0.02, 0.04), -over)
        elif most > 0 and over > 0.01:
            s = quietest(a, start + 0.02, end - 0.02, over)
            a = shorter(a, s, s + over)
        else:
            continue
        words[n + 1 :] = [[w, f - over, t - over] for w, f, t in words[n + 1 :]]
    n = int(0.006 * RATE)
    a[:n] *= np.linspace(0, 1, n)
    n = int(0.05 * RATE)
    a[-n:] *= np.linspace(1, 0, n) ** 2
    a = a * db(loud - spoken(a))
    if breath:
        b = take[int(breath[0] * RATE) : int(breath[1] * RATE)] * db(breath[2])
        n = int(0.04 * RATE)
        b[:n] *= np.linspace(0, 1, n)
        b[-n:] *= np.linspace(1, 0, n)
        a = np.concatenate([a, b])
    return a, words


if __name__ == "__main__":
    plan, measured = json.load(open(HERE + "/takes.json"))["chosen"], json.load(open("measured.json"))
    os.makedirs("parts", exist_ok=True)
    for key, c in plan.items():
        m = measured[c["take"]]["lines"][c.get("line", key)]
        how = {k: v for k, v in c.items() if k in ("pauses", "breath", "gasps", "lead", "tail", "loud")}
        a, words = line("takes/%s.wav" % c["take"], m["at"], m["words"], **how)
        sf.write("parts/%s.wav" % key.replace(" ", "_"), a, RATE)
        name = key.split(" ")[0]
        time, long = TIME.get(name) or TIME[name.replace("WayOut", "")], len(a) / RATE
        if key in BROKEN_OFF:
            fits, note = long >= time + 0.15, "heard: " + " ".join(w for w, f, t in words if f < time)
        else:
            fits, note = long <= time - 0.12 + 1e-6, ""
        print("%-16s %.2f s, its time is %.2f  %s  %s" % (key, long, time, "fits" if fits else "DOES NOT FIT", note))
