"""Local regression gates. Requires Python 3.10+ and a Godot 4.7 console executable."""
from pathlib import Path
import argparse
import csv
import os
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "audit"


def locate():
    path = os.getenv("GODOT") or shutil.which("godot") or shutil.which("godot4")
    metadata = ROOT / ".godot/editor/project_metadata.cfg"
    if not path and metadata.exists():
        match = re.search(r'executable_path="([^"]+)"', metadata.read_text(encoding="utf8"))
        if match:
            path = match[1]
    if not path:
        sys.exit("Set GODOT to a Godot 4.7 executable or supply --godot.")
    exe = Path(path)
    console = exe.with_name(exe.stem + "_console.exe")
    return console if console.exists() else exe


def run(exe, label, args, expected=None, timeout=120):
    log = OUT / (label + ".log")
    cmd = [str(exe), "--path", str(ROOT), *args]
    with log.open("wb") as f:
        result = subprocess.run(cmd, cwd=ROOT, stdout=f, stderr=subprocess.STDOUT, timeout=timeout)
    text = log.read_text(encoding="utf8", errors="replace")
    print(label, log, flush=True)
    errors = [line for line in text.splitlines()
              if re.search(r"(?:SCRIPT ERROR:|ERROR:|Parse Error|Assertion failed|instances were leaked)", line)
              and line.strip() != "ERROR: Failed to read the root certificate store."]
    if "Failed to read the root certificate store." in text:
        print("Local OS certificate store unavailable, see log.")
    # On a clean checkout Godot reads the theme before importing its font.
    # A second full import must be clean. Preserve both logs.
    if (label == "import" and not result.returncode and errors
            and any("lxgw_wenkai_screen.ttf" in line for line in errors)
            and all("lxgw_wenkai_screen.ttf" in line or "game_theme.tres" in line for line in errors)):
        print("First import encountered an uncached theme font. Checking again.")
        run(exe, "import_recheck", args, timeout=timeout)
        return
    if result.returncode or errors or (expected and expected not in text):
        sys.exit(text[-1800:] + "\n" + "\n".join(errors[:5]) + "\nFAILED " + label)
    print("\n".join(line for line in text.splitlines() if line.startswith(("PASS", "10000", "5000"))))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot")
    parser.add_argument("--import-assets", action="store_true")
    parser.add_argument("--bench", help="New capture name. Never overwrites an existing CSV.")
    parser.add_argument("--soak", action="store_true")
    opt = parser.parse_args()
    exe = opt.godot or locate()
    OUT.mkdir(exist_ok=True)
    (OUT / ".gdignore").touch()
    if opt.import_assets:
        run(exe, "import", ["--headless", "--import", "--quit"], timeout=300)
    for name in ["verify", "verify_overpass", "verify_runtime"]:
        args = ["--headless", "--quit-after", "900", "--script", name+".gd"]
        if name == "verify_runtime":
            args += ["--fixed-fps", "60"]
        run(exe, name, args, "PASS ")
    if opt.bench:
        name = opt.bench
        if not re.fullmatch("[A-Za-z0-9_-]+", name) or (OUT / (name+".csv")).exists():
            sys.exit("Use a new capture name with letters, numbers, - or _.")
        run(exe, "bench_"+name, ["--fixed-fps", "60", "--quit-after", "4000",
            "--script", "tools/bench.gd", "--", name, "180"], "sustain us", 300)
        with (OUT / (name+".csv")).open() as f:
            rows = list(csv.DictReader(f))
        if len(rows) != 2700 or len({row["scenario"] for row in rows}) != 12:
            sys.exit("Incomplete benchmark")
    if opt.bench:
        run(exe, "viewport_"+name, ["--fixed-fps", "60", "--quit-after", "700",
            "--script", "tools/render_time.gd"], "crowd viewport", 180)
    if opt.soak:
        run(exe, "soak_latest", ["--fixed-fps", "60", "--quit-after", "11000",
            "--script", "tools/soak.gd"], "PASS soak", 600)


if __name__ == "__main__":
    main()
