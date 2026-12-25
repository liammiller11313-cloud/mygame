"""reel.py <name>: the lines of parts/ in one file, each with silence round it. Writes <name>.ogg, and <name>.lua: what IntroReel.lua has to say of it."""
import os, sys, numpy as np, soundfile as sf
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import resample_poly
from cut import RATE, db, loudness, spoken

ORDER = ["advert", "news Zombieville", "news Clinton", "news Crossroads", "news", "inside", "sick", "back", "dana", "danaAgain", "outside"]
ORDER += ["newsWayOut", "insideWayOut", "sickWayOut", "backWayOut", "outsideWayOut"]
# (The silences also make the file longer or shorter than the one before it: by its length the game knows which it has.)
LEAD, GAP, name = 0.4, 0.8, sys.argv[1]

tape, at, times = [np.zeros(int(LEAD * RATE))], LEAD, {}
for key in ORDER:
    a, rate = sf.read("parts/%s.wav" % key.replace(" ", "_"))
    on = np.where(loudness(a) > db(-52))[0]
    a = a[: min(int((on[-1] * 0.005 + 0.05) * RATE), len(a))]
    n = int(0.03 * RATE)
    a[-n:] *= np.linspace(1, 0, n)
    times[key] = (at - 0.02, at + len(a) / RATE + 0.03)
    tape += [a, np.zeros(int(GAP * RATE))]
    at += len(a) / RATE + GAP
x = np.concatenate(tape)
# The highest peak just under -1 dB, by a gentle limiter that looks ahead.
gain, n = np.minimum(1, db(-1.2) / np.maximum(np.abs(x), 1e-6)), int(0.004 * RATE)
x = x * uniform_filter1d(minimum_filter1d(gain, 2 * n + 1), n)
y = np.clip(resample_poly(x, 2, 1), -0.98, 0.98)  # 48 kHz is what Roblox keeps
with sf.SoundFile(name + ".ogg", "w", 48000, 1, format="OGG", subtype="VORBIS") as f:
    for i in range(0, len(y), 4096):  # (all at once, the encoder falls over)
        f.write(y[i : i + 4096])
long = sf.info(name + ".ogg").duration
with open(name + ".lua", "w") as f:
    f.write('\tfile = "%s",\n\tlength = %.2f,\n\tlines = table.freeze({\n' % (name, long))
    for key, (start, end) in times.items():
        f.write("\t\t%s = { %g, %g },\n" % ('["%s"]' % key if " " in key else key, round(start, 2), round(end, 2)))
    f.write("\t}),\n")
print("%s.ogg: %.2f s, %d KB, the limiter takes %.1f dB at most" % (name, long, os.path.getsize(name + ".ogg") // 1000, -20 * np.log10(gain.min())))
z = resample_poly(sf.read(name + ".ogg")[0], 1, 2)
for key, (start, end) in times.items():
    i, j, k = int(start * RATE), int(end * RATE), int(0.3 * RATE)
    print("%-16s %6.2f %6.2f  %5.1f dB, round it %4.0f dB" % (key, start, end, spoken(z[i:j]), 20 * np.log10(max(np.abs(z[i - k : i]).max(), np.abs(z[j : j + k]).max()) + 1e-6)))
