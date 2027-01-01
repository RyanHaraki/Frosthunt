"""Exercise a full invite hunt across four game processes."""
import os
from pathlib import Path
import subprocess
import tempfile
import time

root = Path(__file__).resolve().parents[1]
command = [os.environ.get("GODOT", "godot"), "--headless", "--max-fps", "60",
           "--path", str(root / "Frosthunt"), "--script", str(root / "tests/invites.gd"), "--"]
with tempfile.TemporaryDirectory() as room:
    processes = []
    try:
        host = subprocess.Popen(command + ["create", room, "4"])
        processes.append(host)
        deadline = time.monotonic() + 55
        while not (Path(room) / "code").is_file():
            if host.poll() is not None or time.monotonic() > deadline:
                raise RuntimeError("Host failed to open the room")
            time.sleep(.1)
        for _ in range(3):
            processes.append(subprocess.Popen(command + ["guest", room, "4"]))
        for game in processes:
            if game.wait(timeout=60):
                raise RuntimeError("Invite test failed")
    finally:
        for game in processes:
            if game.poll() is None:
                game.terminate()
            game.wait()
