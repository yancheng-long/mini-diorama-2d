"""Build and smoke-test the stand-alone Windows visit, without changing project.godot."""
from pathlib import Path
import argparse
import re
import shutil
import sys
import tempfile

if __package__:
    from . import check
else:
    import check

PRESET = """[preset.0]

name="Windows Desktop"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
script_export_mode=2

[preset.0.options]

debug/export_console_wrapper=0
binary_format/embed_pck=true
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=false
application/export_angle=0
"""


def prepare(root: Path, stage: Path):
    for folder in ("assets", "scripts", "shaders"):
        shutil.copytree(root / folder, stage / folder)
    for path in ("main.tscn", "default_bus_layout.tres", "tools/visit_lane.gd",
                 "tools/visit_lane.gd.uid", "tools/visit_lane.tscn"):
        (stage / path).parent.mkdir(exist_ok=True)
        shutil.copy2(root / path, stage / path)
    cfg = (root / "project.godot").read_text(encoding="utf8")
    if 'run/main_scene="res://main.tscn"' not in cfg:
        sys.exit("Review the main scene before packaging.")
    cfg = cfg.replace('run/main_scene="res://main.tscn"', 'run/main_scene="res://tools/visit_lane.tscn"')
    cfg = cfg.replace('config/name="Mini Diorama 2D"', 'config/name="桂花里 6 号"')
    (stage / "project.godot").write_text(cfg, encoding="utf8")
    (stage / "export_presets.cfg").write_text(PRESET, encoding="utf8")


def smoke(app: Path, logs: Path):
    if __package__:
        from . import quiet_windows
    else:
        import quiet_windows
    shuffled = []
    for seed in ("C29NG", "BLOOM", "shuffle1", "shuffle2"):
        log = logs / f"release_{seed}.log"
        args = [str(app), "--fixed-fps", "60", "--quit-after", "420"]
        if seed == "BLOOM":
            args += ["--", seed]
        elif seed.startswith("shuffle"):
            args += ["--", "--shuffle"]
        with log.open("wb") as sink:
            result = quiet_windows.run(args, app.parent, sink, 120)
        text = log.read_text(encoding="utf8", errors="replace")
        arrival = re.search(r"PASS arrival ([0-9A-Z]+) ", text)
        if (result.returncode or not arrival or (not seed.startswith("shuffle") and arrival[1] != seed)
                or "PASS visit " not in text or "ERROR:" in text or "instances were leaked" in text):
            sys.exit(f"Failed {seed} exit {result.returncode}, see {log}\n{text[-1400:]}")
        if seed.startswith("shuffle"):
            shuffled.append(arrival[1])
        print(f"PASS release {seed} {arrival[1]} {app.name} {app.stat().st_size} B", flush=True)
    if shuffled[0] == shuffled[1]:
        sys.exit("Two shuffled visits returned the same code.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("name", help="New output folder name in audit. Example: Guihua6")
    args = parser.parse_args()
    if sys.platform != "win32" or not re.fullmatch(r"[A-Za-z][A-Za-z0-9_]*", args.name):
        parser.error("Use a fresh English identifier on Windows with Godot release templates installed.")
    root = check.ROOT
    engine = check.locate()
    out = check.OUT / args.name
    logs = check.OUT / (args.name + "_logs")
    app = out / "Guihua6.exe"
    if out.exists() or logs.exists():
        parser.error("Use a new output name to preserve previous builds.")
    out.mkdir(parents=True)
    logs.mkdir()
    (check.OUT / ".gdignore").touch()
    # Only a new, private staging directory can be cleaned up. Neither the
    # active project's import cache nor its export settings are ever touched.
    with tempfile.TemporaryDirectory(dir=logs, prefix="stage_") as tmp:
        stage = Path(tmp)
        prepare(root, stage)
        check.QUIET, check.ROOT, check.OUT = True, stage, logs
        check.run(engine, "import", ["--headless", "--import", "--quit"], timeout=300)
        check.run(engine, "export", ["--headless", "--export-release", "Windows Desktop", str(app)],
                  timeout=450)
    smoke(app, logs)


if __name__ == "__main__":
    main()
