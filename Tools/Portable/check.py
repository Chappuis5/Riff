"""Cross-check the exported instrument plans and the contents of the offline player."""
from pathlib import Path
import os
os.chdir(Path(__file__).resolve().parents[2])
import json

root = Path(__file__).resolve().parents[2]
catalog = (root / "Web/catalog.json").read_text(encoding="utf-8")
data = json.loads(catalog)
html = (root / "dist/index.html").read_text(encoding="utf-8")
assert data["schema"] == "riff.catalog.v2" and catalog.replace("<", r"\u003c") in html
assert all((root / "Web" / src).read_text(encoding="utf-8") in html for src in ("studio.js", "app.js", "instruments.js", "theme.css"))
sounds = json.loads(html.split("const samples = ", 1)[1].split(";\n", 1)[0])
assert set(data["plans"]) == set(sounds) == {"acoustic", "electric", "piano"}
songs = {s["id"]: s for s in data["songs"]}
assert len(songs) == len(data["songs"])
for name, plan in data["plans"].items():
    order = plan["path"]
    assert len(set(order)) == len(order) == len(plan["chapters"]) * 4
    previous = None
    ids = set()
    for position,k in enumerate(order + [plan["workshop"]]):
        lesson = plan["lessons"][k]
        assert lesson["id"] == k and len(lesson["drills"]) == len(lesson["ids"]) == 4
        assert lesson.get("requires") == (None if k == plan["workshop"] or position == 0 or position >= data["levelStarts"][1] else previous)
        previous = k
        if "song" in lesson:
            assert 0 <= lesson["bar"] < songs[lesson["song"]]["bars"]
        for n, q in zip(lesson["ids"], lesson["drills"]):
            assert n not in ids and n // 10 == k
            ids.add(n)
            pitches = q.get("keys") if name == "piano" else q["notes"]
            assert pitches or len(set(q["answers"])) == 3
            if pitches and name == "piano":
                assert all(48 <= key <= 72 for key in pitches)
                assert not q.get("together") or len(set(pitches)) == len(pitches)
            if pitches and name != "piano":
                assert all(0 <= t["string"] <= 5 and 0 <= t["fret"] <= 12 for t in pitches)
            variants = q.get("alternatives", [])
            if data["levelStarts"][1] <= position < len(order) and n % 10 in (1, 3):
                assert variants
            for alt in variants:
                if name == "piano":
                    assert all(48 <= key <= 72 for key in alt["keys"])
                else:
                    assert alt["notes"] and all(0 <= t["string"] <= 5 and 0 <= t["fret"] <= 12 for t in alt["notes"])
                assert len(set(alt["answers"])) == len(q["answers"])
    assert len(sounds[name]) > 10
    print(name, len(order), "lessons + workshop,", len(ids), "drills")
assert len(data["levels"]) == len(data["levelStarts"]) == 4
for pattern in data["patterns"]:
    assert all(0 <= slot < pattern["divisions"] * pattern["beats"] for slot in pattern["slots"])
    assert len(set(pattern["slots"])) == len(pattern["slots"])
for song in songs.values():
    assert len(song["bpm"]) == song["bars"]
    for hit in song["hits"]:
        assert 0 <= hit["tick"] < 4 * song["beat"] * song["bars"]
        for tone in hit["tones"]:
            pitch = song["tuning"][tone["string"]] + tone["fret"]
            assert 36 <= pitch <= 84, (song["id"], pitch)
print(len(songs), "arrangements in piano range")
