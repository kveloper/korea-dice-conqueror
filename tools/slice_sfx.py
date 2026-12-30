"""Trim the three isolated Sound cues and apply short fades."""
import wave, glob
import numpy as np
with wave.open(glob.glob(".sound/*.wav")[0]) as w:
    rate = w.getframerate()
    data = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1,2).mean(axis=1)
for name, start, end in [('click',.185,.38),('roll',.98,2.14),('capture',3.44,4.89)]:
    clip = data[int(rate*start):int(rate*end)].copy()
    clip[:144] *= np.linspace(0,1,144)
    clip[-1200:] *= np.linspace(1,0,1200)
    clip *= 24000 / max(abs(clip))
    with wave.open(name+".wav","wb") as out:
        out.setparams((1,2,rate,0,'NONE',''))
        out.writeframes(clip.astype("<i2").tobytes())
