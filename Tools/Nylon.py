"""Build the offline guitar bank from an extracted FreePats Spanish Classical Guitar SFZ (CC0, 2019-06-18)."""
import math
import re
import struct
import subprocess
import sys
from pathlib import Path
import numpy as np

sfz = Path(sys.argv[1])
rate = 32000
notes = {}
for region in sfz.read_text().split("<region>")[1:]:
    center = int(re.search(r"\b(?:pitch_keycenter|key)=(\d+)", region)[1])
    path = sfz.parent / re.search(r"sample=(.+)", region)[1].strip()
    if not 31 <= center <= 76:
        continue
    raw = subprocess.check_output(["ffmpeg","-v","error","-i",str(path),"-ar",str(rate),"-ac","1","-f","f32le","-"])
    x = np.frombuffer(raw,"<f4").astype(float)
    x = x[max(0,np.argmax(np.abs(x)>0.025*np.max(np.abs(x))) - 48):]
    seg = x[640:23040]
    spec = np.abs(np.fft.rfft(seg*np.hanning(len(seg)),n=rate*10))
    base = 440 * 2**((center - 69) / 12)
    peaks = []
    for h in range(1,5):
        hz = base*h*10
        a,b = int(hz*.97),int(hz*1.03)
        peak = a + np.argmax(spec[a:b])
        peaks.append((spec[peak], peak/hz))
    correction = max(peaks)[1]
    notes[center] = (x, correction)

with open("Riff/Assets/Nylon.bin","wb") as file:
    for midi in range(31,77):
        center = min(notes, key=lambda a:abs(midi-a))
        x, correction = notes[center]
        step = correction * 2**((midi-center)/12)
        y = np.interp(np.arange(0,len(x)-1,step), np.arange(len(x)), x)[:86400]
        y *= min(.96 / abs(y).max(), .195 / np.std(y[:5120]))
        y[:24] *= np.linspace(0,1,24)
        y[-2000:] *= np.linspace(1,0,2000)
        print(midi,center,len(y),round(1200*math.log2(correction),1),round(np.std(y[:5120]),3))
        file.write(struct.pack("<16sI",f"n{midi}".encode(),len(y)))
        file.write((32760*y).astype("<i2").tobytes())
