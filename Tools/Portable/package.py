"""Bundle the same catalog and a subset of our CC0 samples into a standalone HTML file."""
import base64, json, struct
from pathlib import Path
import os
os.chdir(Path(__file__).resolve().parents[2])

def read(name):
    bank = {}
    with open("Riff/Assets/"+name+".bin","rb") as f:
        while header := f.read(20):
            key, size = struct.unpack("<16sI",header)
            bank[key.rstrip(b"\0").decode()] = f.read(size*2)
    return bank

electric = read("SpiritKit") | read("Electric")
piano = read('Upright')
nylon = read("Nylon")
def encode(raw):
    return base64.b64encode(raw[:96000]).decode()
sounds = {"piano":{str(n):encode(piano[f"p{n}"]) for n in range(24,97,3)},
          "electric":{str(n):encode(electric[f"g{n}_0"]) for n in range(40,77,3)},
          "acoustic":{str(n):encode(nylon[f"n{n}"]) for n in range(34,77,3)}}
web = Path("Web")
catalog = Path("Web/catalog.json").read_text(encoding="utf-8")
assert json.loads(catalog)["schema"] == "riff.catalog.v2"
html = (web/"template.html").read_text(encoding="utf-8")
html = html.replace("/*THEME*/",(web/"theme.css").read_text(encoding="utf-8"))
html = html.replace("/*CATALOG*/",catalog.replace("<",r"\u003c")).replace("/*SOUNDS*/",json.dumps(sounds))
html = html.replace("/*PLAYER*/",(web/"app.js").read_text(encoding="utf-8")+"\n"+(web/"studio.js").read_text(encoding="utf-8")+"\n"+(web/"instruments.js").read_text(encoding="utf-8"))
Path("dist").mkdir(exist_ok=True)
Path("dist/index.html").write_bytes(html.encode("utf-8"))
