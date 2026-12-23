# WatchX – Made by Rikerud
# Makes WatchX's own sound files (Media/Sounds/*.ogg) from plain tones, so no sound of anyone else's is shipped.
# The game's aura sounds (C_UnitAuras.AddAuraSound) need a file, not one of its sound kits.
#   ~/Developer/WatchX-venv/bin/python Media/make_sounds.py   (needs: pip install soundfile)
import math
import os
import numpy as np
import soundfile as sf

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))


def tone(freq, secs, vol=0.5, decay=6.0):
    """A bell-like tone: the note and a softer octave over it, dying away."""
    t = np.arange(int(RATE * secs)) / RATE
    env = np.exp(-decay * t) * np.minimum(1.0, t / 0.004)   # (a 4 ms start, no click)
    wave = np.sin(2 * math.pi * freq * t) + 0.35 * np.sin(2 * math.pi * freq * 2 * t) + 0.12 * np.sin(2 * math.pi * freq * 3 * t)
    return vol * env * wave / 1.47


def silence(secs):
    return np.zeros(int(RATE * secs))


def write(name, data):
    os.makedirs(os.path.join(HERE, "Sounds"), exist_ok=True)
    data = np.clip(data, -1, 1).astype(np.float32)
    path = os.path.join(HERE, "Sounds", name)
    sf.write(path, data, RATE, format="OGG", subtype="VORBIS")
    print(path, round(len(data) / RATE, 2), "s")


# an enemy near you got a big defensive (Divine Shield, Ice Block …): two quick rising notes, a shield going up
shield = np.concatenate([tone(988, 0.12, 0.55, 14), tone(1480, 0.45, 0.6, 7)])
write("defensive.ogg", np.concatenate([shield, silence(0.05)]))
# an enemy near you drank an important potion (Free Action …): high-low twice, then high – an alarm, not the shield's rise
alarm = np.concatenate([tone(1319, 0.11, 0.7, 9), tone(880, 0.11, 0.7, 9)] * 2 + [tone(1319, 0.4, 0.75, 7)])
write("potion.ogg", np.concatenate([alarm, silence(0.05)]))
