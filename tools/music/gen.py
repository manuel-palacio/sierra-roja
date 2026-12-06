"""Generate music takes with a local ACE-Step 1.5 API server.

    python3 tools/music/gen.py music-title --takes 3 [--server http://127.0.0.1:8011]

Takes land in music-out/<cue>-take<N>.wav (gitignored). Approve one with
tools/music/approve.sh, which makes it loop and encodes it for the game. The server is ACE-Step
1.5's own API server, run on this machine.
Standard library only, so it runs with any Python 3.
"""

from __future__ import annotations

import argparse
import json
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "music-out"
CUES = json.loads(Path(__file__).with_name("cues.json").read_text())


def post(server: str, path: str, body: dict) -> dict:
    req = urllib.request.Request(server + path, json.dumps(body).encode(), {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.load(r)


def generate(server: str, cue: str, take: int) -> Path | None:
    c = CUES[cue]
    req = {
        "prompt": c["prompt"],
        "lyrics": "[Instrumental]",
        "thinking": False,
        "use_cot_caption": False,
        "use_cot_language": False,
        "audio_duration": c["seconds"],
        "bpm": c["bpm"],
        "key_scale": c["key"],
        "time_signature": "4",
        "inference_steps": 8,
        "batch_size": 1,
        "use_random_seed": False,
        "seed": 1000 * take + sum(map(ord, cue)),
        "audio_format": "wav",
        "model": "acestep-v15-turbo",
        "vocal_language": "unknown",
    }
    task = post(server, "/release_task", req)["data"]["task_id"]
    while True:
        time.sleep(3)
        d = post(server, "/query_result", {"task_id_list": [task]})["data"][0]
        if d["status"] != 0:
            break
    if d["status"] != 1:
        print(cue, take, "failed", str(d)[:300])
        return None
    url = json.loads(d["result"])[0]["file"]
    OUT.mkdir(exist_ok=True)
    (OUT / ".gdignore").touch()  # raw takes are not part of the game
    path = OUT / f"{cue}-take{take}.wav"
    with urllib.request.urlopen(server + url, timeout=120) as r:
        path.write_bytes(r.read())
    return path


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("cues", nargs="+", choices=sorted(CUES))
    ap.add_argument("--takes", type=int, default=3)
    ap.add_argument("--server", default="http://127.0.0.1:8011")
    args = ap.parse_args()
    for cue in args.cues:
        for take in range(1, args.takes + 1):
            t = time.time()
            path = generate(args.server, cue, take)
            if path:
                print(f"{path.relative_to(ROOT)}  ({time.time() - t:.0f} s)", flush=True)


if __name__ == "__main__":
    main()
