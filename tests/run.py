"""Run the peripheral vision test in a disposable copy of the Godot project."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
godot = os.environ.get("GODOT", "godot")
with tempfile.TemporaryDirectory() as tmp:
    project = Path(tmp) / "Frosthunt"
    shutil.copytree(root / "Frosthunt", project, ignore=shutil.ignore_patterns(".godot"))
    args = [godot, "--headless", "--path", str(project)]
    subprocess.run(args + ["--import"], check=True, timeout=180)
    with (project / "hunt.gd").open("a") as script:
        script.write("\n" + (root / "tests/peripheral.gd").read_text())
    subprocess.run(args + ["--fixed-fps", "60", "--", "solo"], check=True, timeout=45)
