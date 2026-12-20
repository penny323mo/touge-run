"""Inspect the two channels captured from the browser game, without normalising."""
import array
import json
import math
import pathlib
import subprocess
import sys

for folder in map(pathlib.Path, sys.argv[1:]):
    results = {}
    for file in sorted(folder.glob("*.webm")):
        name = file.stem
        pcm = subprocess.check_output([
            "ffmpeg", "-loglevel", "error", "-i", str(file),
            "-vn", "-ac", "2", "-ar", "48000", "-f", "f32le", "-"
        ])
        samples = array.array("f", pcm)
        if sys.byteorder == "big":
            samples.byteswap()
        peak = max(map(abs, samples))
        level = math.sqrt(sum(a*a for a in samples)/len(samples))
        meta = json.loads(file.with_suffix(".json").read_text())
        frames = meta['samples']
        assert frames and not meta['errors'] and meta['state'] == 'running'
        switches = []
        for sample in frames:
            fx = sample["fx"]
            state = (sample["weather"]["sheltered"], fx.get("exit_sounds"), sample["hits"])
            if not switches or switches[-1]["state"] != state:
                switches.append(dict(ms=sample["ms"], wall=sample["wall"], state=state, exit=sample["exit"]))
        stats = {
            "build": meta["build"]["built_utc"], "duration": round(len(samples)/96000, 3),
            "peak": round(peak, 4), "rms_dbfs": round(20*math.log10(level), 2),
            "samples_at_full_scale": sum(abs(a) >= 1 for a in samples),
            "surface": frames[-1]["fx"].get("surface"), "events": switches,
            "tunnel_send_max": max(s["fx"].get("tunnel_send", 0) for s in frames),
            "tunnel_send_end": frames[-1]["fx"].get("tunnel_send"),
            "exits": frames[-1]["exit"]
        }
        results[name] = stats
        print(folder.parent.name, name, stats["duration"], stats["peak"], stats["rms_dbfs"], stats["samples_at_full_scale"], stats["tunnel_send_max"], stats["tunnel_send_end"])
    if results:
        (folder / "mix-report.json").write_text(json.dumps(results, indent=2))
