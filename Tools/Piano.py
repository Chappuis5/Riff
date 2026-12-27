"""Build the offline piano from the extracted CC0 FreePats Upright Piano KW (2022-02-21)."""
import re
import struct
import subprocess
import sys
from pathlib import Path
import numpy as np

sfz = Path(sys.argv[1])
rate = 32000
with open("Riff/Assets/Upright.bin", "wb") as target:
    for region in sfz.read_text().split("<region>")[1:]:
        midi = int(re.search(r"\b(?:pitch_keycenter|key)=(\d+)", region)[1])
        source = sfz.parent / re.search(r"sample=(.+)", region)[1].strip()
        layer = "p" if "vL" in source.stem else "f"
        data = subprocess.check_output([
            "ffmpeg", "-v", "error", "-i", str(source), "-ar", str(rate),
            "-ac", "1", "-f", "f32le", "-"
        ])
        x = np.frombuffer(data, "<f4").astype(float)
        peak = np.max(np.abs(x))
        attack = np.argmax(np.abs(x) > peak * .021)
        x = x[max(0, attack-55):][:rate*4]
        x *= min(.87 / peak, .178 / np.sqrt(np.mean(x[:6400]**2)))
        x[:30] *= np.linspace(0,1,30)
        x[-4800:] *= np.linspace(1,0,4800)
        target.write(struct.pack("<16sI", f"{layer}{midi}".encode(), len(x)))
        target.write((x*32767).astype("<i2").tobytes())
