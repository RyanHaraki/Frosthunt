"""Check the microphone bus, then launch three local hunters with synthetic audio."""
import os
from pathlib import Path
import subprocess
import time

root = Path(__file__).resolve().parents[1]
command = [os.environ.get("GODOT", "godot"), "--headless", "--max-fps", "60",
           "--path", str(root / "Frosthunt"), "--script"]
for script in ("mic_settings.gd", "settings_menu.gd", "voice_cover.gd", "voice_audio.gd"):
    args = ["--", "solo", "map=4"] if script == "voice_cover.gd" else []
    subprocess.run(command + [str(root / "tests" / script)] + args, check=True, timeout=30)
games = []
try:
    for role in ("host", "join", "join"):
        games.append(subprocess.Popen(command + [str(root / "tests/voice.gd"), "--", role]))
        time.sleep(.5)
    for game in games:
        if game.wait(timeout=35):
            raise RuntimeError("Voice routing test failed")
finally:
    for game in games:
        if game.poll() is None:
            game.terminate()
        game.wait()
