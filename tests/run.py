"""Run the perception tests in a disposable copy of the Godot project."""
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
    for mode in ("herd_only", "mixed"):
        subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/species.gd"), "--", mode], check=True, timeout=45)
    for mode in ("spino_only", "mixed"):
        subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/spinosaurus.gd"), "--", mode], check=True, timeout=45)
    for test in ("raptor_observe.gd", "para_observe.gd", "spino_voice.gd", "spino_land.gd", "spino_ambush.gd", "spino_fishing.gd", "drag.gd", "spino_predation.gd"):
        subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests" / test)], check=True, timeout=45)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/grass_sight.gd")], check=True, timeout=45)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/peek.gd")], check=True, timeout=45)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/obstacles.gd")], check=True, timeout=45)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/animal_water.gd")], check=True, timeout=45)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/dense.gd")], check=True, timeout=120)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/para_tracks.gd")], check=True, timeout=45)
    script = project / "hunt.gd"
    source = script.read_text()
    for test in ("herd.gd", "peripheral.gd", "hearing.gd", "tracking.gd", "flight.gd", "visibility.gd", "survey.gd", "stalking.gd", "lidar.gd", "arsenal.gd", "contact.gd", "caller.gd", "crouch.gd", "shot_direction.gd", "trigger.gd", "range.gd", "equipment.gd", "hunters.gd", "friendly_fire.gd"):
        script.write_text(source + "\n" + (root / "tests" / test).read_text())
        subprocess.run(args + ["--fixed-fps", "60", "--", "range" if test == "range.gd" else "solo"], check=True, timeout=45)
    for test in ("frontier.gd", "tundra.gd"):
        script.write_text(source + "\n" + (root / "tests" / test).read_text())
        subprocess.run(args + ["--fixed-fps", "60", "--", "solo", "map=6"], check=True, timeout=45)
    script.write_text(source + "\n" + (root / "tests/ashlands.gd").read_text())
    subprocess.run(args + ["--fixed-fps", "60", "--", "solo", "map=5"], check=True, timeout=45)
    for test in ("reserves.gd", "rocks.gd", "rock_jump.gd", "perimeter.gd"):
        script.write_text(source + "\n" + (root / "tests" / test).read_text())
        for reserve in (0, 4, 5, 6):
            subprocess.run(args + ["--fixed-fps", "60", "--", "solo", f"map={reserve}"], check=True, timeout=45)
    for test in ("menus.gd", "exits.gd"):
        script.write_text(source + "\n" + (root / "tests" / test).read_text())
        subprocess.run(args + ["--fixed-fps", "60"], check=True, timeout=45)
    for test in ("raptor_pin.gd", "basin.gd", "water_steps.gd", "hunter_swim.gd", "bamboo.gd", "replay.gd", "structures.gd", "fauna_fall.gd"):
        script.write_text(source + "\n" + (root / "tests" / test).read_text())
        subprocess.run(args + ["--fixed-fps", "60", "--", "solo", "map=4"], check=True, timeout=45)
    script.write_text(source)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/raptor_fall.gd")], check=True, timeout=45)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/para_fall.gd")], check=True, timeout=45)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/spino_fall.gd")], check=True, timeout=45)
    subprocess.run(args + ["--fixed-fps", "60", "--script", str(root / "tests/limb_clearance.gd")], check=True, timeout=45)
