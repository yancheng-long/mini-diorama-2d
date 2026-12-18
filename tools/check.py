"""Local regression gates. Requires Python 3.10+ and a Godot 4.7 console executable."""
from pathlib import Path
import argparse
import array
import statistics
import wave
import csv
from collections import Counter
import os
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "audit"
QUIET = False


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
        if QUIET:
            if __package__:
                from . import quiet_windows
            else:
                import quiet_windows
            result = quiet_windows.run(cmd, ROOT, f, timeout)
        else:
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
        sys.exit(text[-1800:] + "\n" + "\n".join(errors[:5])
                 + f"\nFAILED {label} (exit code {result.returncode})")
    print("\n".join(line for line in text.splitlines() if line.startswith(("PASS", "10000", "5000"))))


def verify_av(exe, name):
    """Run with a real viewport and audio device. Each capture gets a new prefix."""
    if not re.fullmatch("[A-Za-z][A-Za-z0-9_]*", name):
        sys.exit("--av needs an identifier starting with a letter.")
    sky = name + "_sky"
    if any((OUT / (name + suffix)).exists()
           for suffix in ("_sky.csv", "_sky.log", "_lens.log", "_lens_street.png", "_field_mix.wav", "_devices.wav")):
        sys.exit("Use a new --av identifier to preserve previous captures.")
    lens = name + "_lens"
    run(exe, lens, ["--fixed-fps", "60", "--quit-after", "750",
                    "--script", "tools/bench_lens.gd", "--", lens, "verify"],
        "PASS street lens, focus, cache and transitions", 180)
    run(exe, sky, ["--fixed-fps", "60", "--quit-after", "650",
                   "--script", "tools/verify_sky.gd"], "PASS rain phase over 24h")
    run(exe, "bench_" + sky, ["--fixed-fps", "60", "--quit-after", "2600",
                              "--script", "tools/bench_sky.gd", "--", sky], "PASS interior", 300)
    with (OUT / (sky + ".csv")).open() as f:
        counts = Counter(row["scenario"] for row in csv.DictReader(f))
    scenes = ("sun", "rotation", "wide", "dusk", "night", "rain", "interior")
    if counts != Counter({scene: 240 for scene in scenes}):
        sys.exit("Incomplete lighting benchmark")
    for test, frames, expected in [
        ("field", "1100", "PASS mixer, shelter, duplicate suppression"),
        ("devices", "1300", "PASS automatic tape rewind, hold and device loss"),
    ]:
        run(exe, name + "_" + test, ["--max-fps", "60", "--quit-after", frames,
                                    "--script", "tools/verify_" + test + ".gd", "--", name], expected)


def verify_score(exe, name):
    if not re.fullmatch("[A-Za-z][A-Za-z0-9_]*", name) or any(
            (OUT / (name + suffix + ext)).exists()
            for suffix in ("_score", "_base", "_calm") for ext in (".log", ".wav")):
        sys.exit("Choose a fresh score capture name.")
    run(exe, name + "_score", ["--max-fps", "60", "--quit-after", "7200",
        "--script", "tools/verify_score.gd", "--", name], "PASS swap, pause and eject", 185)
    with wave.open(str(OUT / (name + "_score.wav")), "rb") as f:
        if f.getnchannels() != 2 or f.getsampwidth() != 2 or f.getnframes() < 84 * f.getframerate():
            sys.exit("Missing stereo score")
        # Inspect both channels in 100 ms windows, excluding startup and stop.
        step = f.getframerate() // 10
        for i in range(f.getnframes() // step - 1):
            pcm = array.array("h", f.readframes(step))
            if sys.byteorder == "big":
                pcm.byteswap()
            if len(pcm) != step * 2 or max(map(abs, pcm)) >= 32767:
                sys.exit(f"Clipped or truncated score at {i / 10}s")
            if i > 2 and any(max(map(abs, pcm[c::2])) < 32 for c in (0, 1)):
                sys.exit(f"Silent score at {i / 10}s")
    print("PASS stereo score continuity")
    run(exe, name + "_base", ["--max-fps", "60", "--quit-after", "6200",
        "--script", "tools/verify_base_music.gd", "--", name],
        "PASS base instruments, metal fill, tapes, eject and vinyl", 140)
    with wave.open(str(OUT / (name + "_calm.wav")), "rb") as f:
        rate = f.getframerate()
        if f.getnchannels() != 2 or f.getsampwidth() != 2 or f.getnframes() < 19 * rate:
            sys.exit("Missing empty-deck piano capture")
        pcm = array.array("h", f.readframes(f.getnframes()))
        if sys.byteorder == "big":
            pcm.byteswap()
        if max(map(abs, pcm)) >= 32767:
            sys.exit("Clipped empty-deck score")
        for c in (0, 1):
            peaks = [max(map(abs, pcm[2 * lo * rate + c:2 * hi * rate:2]))
                     for lo, hi in ((0, 2), (5, 8), (18, 19))]
            print("Piano, combat and return peaks", c, peaks)
            if min(peaks[0], peaks[2]) < 32 or peaks[1] > 4:
                sys.exit("Unexpected empty-deck piano or combat level")
    with wave.open(str(OUT / (name + "_base.wav")), "rb") as f:
        if (f.getnchannels(), f.getsampwidth()) != (2, 2) or f.getnframes() < 52 * f.getframerate():
            sys.exit("Missing base music capture")
        for _ in range(52):
            pcm = array.array("h", f.readframes(f.getframerate()))
            if sys.byteorder == "big":
                pcm.byteswap()
            if len(pcm) != f.getframerate() * 2 or not 32 < max(map(abs, pcm)) < 32767:
                sys.exit("Unexpected silence or clipping on base music")


def verify_lane_views(exe, name):
    """Visit the prototype in the real district, including the first stair entry."""
    route = name + "_lane"
    if (OUT / (route + ".csv")).exists() or any(OUT.glob(route + "_*.png")):
        sys.exit("Use a fresh --quality name to preserve the lane captures.")
    run(exe, "bench_" + route, ["--fixed-fps", "60", "--quit-after", "1500",
                                 "--script", "tools/bench_lane.gd", "--", route, "play"],
        "PASS terrace", 200)
    run(exe, name + "_stream", ["--fixed-fps", "60", "--quit-after", "160",
                                "--script", "tools/verify_stream_pixels.gd"],
        "PASS streamed facade pixels", 120)
    views = "survey turn gate wet stairs home lounge kitchen master desk balcony eastflat roof roofwet".split()
    run(exe, route, ["--fixed-fps", "60", "--quit-after", "520",
                     "--script", "tools/bench_lane.gd", "--", route, *views],
        "PASS roofwet", 180)
    for view in views:
        frame = OUT / f"{route}_{view}.png"
        if not frame.is_file() or frame.stat().st_size < 1024:
            sys.exit("Incomplete lane capture " + view)


def verify_hand_sources(exe):
    """Exercise the two optional entry scenes without touching the visitor's save."""
    subprocess.run([sys.executable, "-B", "tools/hand_index.py", "--check"], cwd=ROOT, check=True)
    subprocess.run([sys.executable, "-B", "tools/verify_hand_sources.py"], cwd=ROOT, check=True)
    for name, expected in [
        ("authored", "PASS authored blank"),
        ("briefs", "PASS authored dwellings"),
        ("library", "PASS library coverage"),
        ("hand_site", "PASS authored site"),
        ("court_plan", "PASS seeded parcels"),
        ("arcade", "PASS 24 occupied addresses"),
        ("courtyard", "PASS authored tour"),
        ("flat", "PASS flat interactions"),
        ("discovery", "PASS 101 discovery"),
        ("hand_save", "PASS authored unload"),
    ]:
        label = "verify_" + name
        extra = ["--east-court"] if name == "arcade" else []
        run(exe, label, ["--headless", "--fixed-fps", "60", "--quit-after", "640",
                         "--script", "tools/" + label + ".gd", "--", "--no-save", *extra], expected, 180)


def verify_hand_views(exe, name):
    views = {
        "hand": "entry clean yard camp supplies high door west east snow road bridge",
        "plate": ("default site east_house stove house plan shop compare bank home fridge counter empty "
                  "ambient device flat101 bounds101 arc103 arc_bed room_living room_master_bed room_second_bed room_kitchen room_bath room_balcony"),
        "flat": "entry living reverse master_bed wardrobe second_bed atelier kitchen bath rain balcony",
        "focus": "plain observe lit beam flight taken atelier",
        "house": ("street facade evening yard entrance back porch stairs1 stairs2 balcony master_bed "
                  "second_bed third_bed bath kitchen morning living later whole turn rain night deck1 deck2"),
    }
    report = OUT / (name + "_hand.csv")
    house = OUT / (name + "_house.csv")
    if report.exists() or house.exists() or (OUT / (name + "_focus.wav")).exists() or any(
            any(OUT.glob(f"{name}_{key}_*.png")) for key in views):
        sys.exit("Give the new hand-level captures a fresh identifier.")
    run(exe, name + "_hand", ["--fixed-fps", "60", "--quit-after", "1800",
        "--script", "tools/visit_hand.gd", "--", name, "--no-save", "--measure"],
        "PASS manual camera route", 210)
    run(exe, name + "_plate", ["--fixed-fps", "60", "--quit-after", "520",
        "--script", "tools/verify_plates.gd", "--", name, "--no-save"],
        "PASS all catalogue thumbnails", 150)
    run(exe, name + "_flat", ["--fixed-fps", "60", "--quit-after", "380",
        "--script", "tools/verify_flat.gd", "--", name, "--no-save", "--capture"],
        "PASS interior views", 150)
    run(exe, name + "_focus", ["--fixed-fps", "60", "--quit-after", "640",
        "--script", "tools/verify_discovery.gd", "--", name, "--no-save", "--capture"],
        "PASS 101 discovery", 180)
    run(exe, name + "_house", ["--fixed-fps", "60", "--quit-after", "1250",
        "--script", "tools/verify_arcade.gd", "--", name, "--no-save", "--capture", "--measure"],
        "PASS 24 occupied addresses", 235)
    for key, keys in views.items():
        for label in keys.split():
            path = OUT / f"{name}_{key}_{label}.png"
            if not path.is_file() or path.stat().st_size < 4096:
                sys.exit("Missing hand capture " + label)
    # Report stationary views independently of the existing moving route limits.
    for csv_path, route, count in [(report, "entry camp snow bridge road door", 180),
                                  (house, "facade entrance stairs1 living deck1", 120)]:
        with csv_path.open() as f:
            rows = list(csv.DictReader(f))
        if Counter(row["scenario"] for row in rows) != {k: count for k in route.split()}:
            sys.exit("Incomplete hand-level route " + csv_path.name)
        for label in route.split():
            samples = [int(row["us"])/1000 for row in rows if row["scenario"] == label]
            q = statistics.quantiles(samples, n=100, method="inclusive")
            print(f"{csv_path.stem} {label}: P50 {q[49]:.2f} P95 {q[94]:.2f} P99 {q[98]:.2f} "
                  f"max {max(samples):.2f} over16.67 {sum(x>16.67 for x in samples)}")
    print("PASS hand measurements and all", sum(len(v.split()) for v in views.values()), "captures")


def check_quality(name):
    """Evaluate real captures. Keep inspecting other routes after a failure."""
    failed = []
    for suffix, scenarios in [
        ("", "idle walk turn wide night inside bag search trade drive crowd sustain"),
        ("_sky", "sun rotation wide dusk night rain interior"),
        ("_lane", "courtyard entrance landing flat terrace"),
    ]:
        with (OUT / (name + suffix + ".csv")).open() as f:
            rows = list(csv.DictReader(f))
        expected = {s: (240 if suffix == "_sky" else 720 if s == "sustain" else 180)
                    for s in scenarios.split()}
        if Counter(row["scenario"] for row in rows) != expected:
            sys.exit("Incomplete route " + name + suffix)
        route = suffix.lstrip("_") or "regular"
        groups = {route: []}
        for row in rows:
            scene = row["scenario"]
            ms = int(row["us"]) / 1000
            if ms <= 0:
                sys.exit("Invalid frame interval")
            if scene not in ("crowd", "sustain"):
                groups[route].append(ms)
            groups.setdefault(scene, []).append(ms)
        for label, samples in groups.items():
            q = statistics.quantiles(samples, n=100, method="inclusive")
            print(f"{label}: P50 {q[49]:.2f} P95 {q[94]:.2f} P99 {q[98]:.2f} "
                  f"max {max(samples):.2f} over16.67 {sum(x > 16.67 for x in samples)}")
            if label not in ("crowd", "sustain") and (
                    q[98] >= 16.67 or max(samples) > 33.33 or
                    (label == route and q[94] >= 12)):
                failed.append(label)
    for suffix, seconds in [("_field_mix", 9), ("_devices", 14), ("_focus", .8)]:
        with wave.open(str(OUT / (name + suffix + ".wav")), "rb") as f:
            count = f.getnframes()
            if (f.getnchannels(), f.getsampwidth()) != (2, 2) or count <= seconds * f.getframerate():
                sys.exit("Invalid stereo capture " + suffix)
            pcm = array.array("h", f.readframes(count))
            if sys.byteorder == "big":
                pcm.byteswap()
            peaks = [max(map(abs, pcm[i::2]), default=0) for i in range(2)]
            print(suffix, "PCM peaks", peaks, f.getframerate(), "Hz")
            if len(pcm) != count * 2 or min(peaks) < 32 or max(peaks) >= 32767:
                failed.append(suffix)
    if failed:
        sys.exit("Quality gate failed: " + ", ".join(failed))
    print("PASS quality metrics. Compare matching views and listen to the mixes and room pickups.")


def main():
    global QUIET
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot")
    parser.add_argument("--quiet", action="store_true",
                        help="Windows only. Render on a private desktop with silent audio output.")
    parser.add_argument("--import-assets", action="store_true")
    parser.add_argument("--bench", help="New capture name. Never overwrites an existing CSV.")
    parser.add_argument("--soak", action="store_true")
    parser.add_argument("--av", help="Run lighting and audio checks under a new capture prefix.")
    parser.add_argument("--quality", help="Run full benchmark and AV quality gates with a fresh name.")
    parser.add_argument("--score", help="Verify synchronized cassettes and the automatic world score.")
    opt = parser.parse_args()
    QUIET = opt.quiet
    if QUIET:
        if sys.platform != "win32":
            parser.error("--quiet requires Windows desktop isolation")
        print("Private Windows desktop, GPU rendering, Dummy audio driver", flush=True)
    if opt.quality is not None:
        if opt.bench or opt.av or opt.score or not re.fullmatch("[A-Za-z][A-Za-z0-9_]*", opt.quality):
            parser.error("--quality takes a fresh identifier and replaces --bench, --av and --score")
        opt.bench = opt.av = opt.score = opt.quality
    exe = opt.godot or locate()
    OUT.mkdir(exist_ok=True)
    (OUT / ".gdignore").touch()
    if opt.import_assets:
        run(exe, "import", ["--headless", "--import", "--quit"], timeout=300)
    verify_hand_sources(exe)
    for name in ["verify", "verify_overpass", "verify_runtime"]:
        args = ["--headless", "--quit-after", "900", "--script", name+".gd"]
        if name == "verify_runtime":
            args += ["--fixed-fps", "60"]
        run(exe, name, args, "PASS ")
    run(exe, "verify_stream", ["--headless", "--fixed-fps", "60", "--quit-after", "160", "--script", "tools/verify_stream.gd"], "PASS city stream", 120)
    run(exe, "verify_rv_lanes", ["--headless", "--fixed-fps", "60", "--quit-after", "60", "--script", "tools/verify_rv_lanes.gd"], "PASS RV lane clearance", 120)
    run(exe, "verify_street_stock", ["--headless", "--quit-after", "4",
        "--script", "tools/verify_street_stock.gd"], "PASS street stock", 150)
    run(exe, "verify_town", ["--headless", "--quit-after", "4", "--script", "tools/verify_town.gd"], "PASS town cells", 120)
    run(exe, "verify_city", ["--headless", "--quit-after", "3", "--script", "tools/verify_city.gd"], "PASS city", 120)
    run(exe, "verify_lots", ["--headless", "--script", "tools/verify_lots.gd"], "PASS residential lots", 120)
    run(exe, "verify_lane", ["--headless", "--fixed-fps", "60", "--quit-after", "140",
                             "--script", "tools/verify_lane.gd"], "PASS residential routes", 150)
    for seed in ("230", "231", "232", "234", "235", "236", "242", "244"):
        run(exe, "verify_market_" + seed, ["--headless", "--fixed-fps", "60", "--quit-after", "160",
            "--script", "tools/verify_lane.gd", "--", seed, "--market"], "PASS market route", 90)
    for seed in ("237", "238", "230", "232", "234", "240", "247"):
        run(exe, "verify_lot_" + seed, ["--headless", "--fixed-fps", "60", "--quit-after", "140",
            "--script", "tools/verify_lane.gd", "--", seed, "--random-residence"], "PASS modular route", 90)
    if opt.quality:
        run(exe, "verify_lane_alt", ["--headless", "--fixed-fps", "60", "--quit-after", "140",
                                     "--script", "tools/verify_lane.gd", "--", "BLOOM"], "PASS residential routes", 150)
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
    if opt.quality:
        verify_lane_views(exe, opt.quality)
        verify_hand_views(exe, opt.quality)
    if opt.av:
        verify_av(exe, opt.av)
    if opt.score:
        verify_score(exe, opt.score)
    if opt.quality:
        check_quality(opt.quality)
    if opt.soak:
        run(exe, "soak_latest", ["--fixed-fps", "60", "--quit-after", "11000",
            "--script", "tools/soak.gd"], "PASS soak", 600)


if __name__ == "__main__":
    main()
