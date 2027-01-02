"""Run two replays via the invite relay (npm run dev in relay/) or --lan."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile
import time

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--lan", action="store_true", help="Use local ENet instead of the invite relay")
parser.add_argument("--quarry", choices=("basin","mixed","herd"), default="basin")
options = parser.parse_args()
transport = "lan" if options.lan else "invite"
root = Path(__file__).resolve().parents[1]
command = [os.environ.get("GODOT", "godot"), "--headless", "--max-fps", "60",
           "--path", str(root / "Frosthunt"), "--script", str(root / "tests/restart.gd"), "--"]
os.environ.setdefault("FROSTHUNT_RELAY", "ws://127.0.0.1:8787")
with tempfile.TemporaryDirectory() as room:
    games = {}
    try:
        for role in ("create", "guest"):
            with (Path(room) / role).open("w") as log:
                games[role] = subprocess.Popen(command + [role, room, transport, options.quarry], stdout=log, stderr=subprocess.STDOUT)
        deadline = time.monotonic() + 75
        while time.monotonic() < deadline:
            results = [game.poll() for game in games.values()]
            if any(results) or None not in results:
                break
            time.sleep(.1)
    finally:
        for game in games.values():
            if game.poll() is None:
                game.terminate()
            game.wait()
    failed = []
    for role, game in games.items():
        log = (Path(room) / role).read_text()
        print(log)
        if game.returncode or "ERROR:" in log or "Replay passed both click orders" not in log:
            failed.append(role)
    if failed:
        raise RuntimeError(f"Multiplayer replay failed for {failed}")
