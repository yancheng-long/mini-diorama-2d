"""Compare pooled runs: python tools/compare_perf.py base,base_repeat repeat,releasecheck"""
import csv
from pathlib import Path
from statistics import median
import sys

ROOT = Path(__file__).resolve().parents[1] / "audit"
MODES = "idle walk turn wide night inside bag search trade drive crowd sustain".split()
NAMES = "静止 步行 旋转 最远视野 夜间手电 进店 背包 搜索 交易 驾驶 98人 98人远景".split()


def read(labels):
    data = {mode: [] for mode in MODES}
    for label in labels.split(","):
        with (ROOT / (label+".csv")).open() as fp:
            rows = list(csv.DictReader(fp))
        for mode in MODES:
            sample = [r for r in rows if r["scenario"] == mode]
            if len(sample) != (720 if mode == "sustain" else 180):
                raise ValueError("Unexpected sample size for " + mode)
            data[mode].extend(sample)
    data["normal"] = [r for k in MODES[:10] for r in data[k]]
    return data


def metrics(rows):
    times = sorted(int(r["us"]) / 1000 for r in rows)
    values = [times[int(len(times)*p)] for p in (0.5,0.95,0.99)]
    return values + [sum(x > 33 for x in times), median(float(r["draw_calls"]) for r in rows)]


def report(old, new):
    print("| 场景 | 原 P50 | 新 P50 | 中位耗时下降 | 原 P95 | 新 P95 | 原 P99 | 新 P99 | 超 33 ms 帧数 | 绘制调用中位数 |")
    print("|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
    for mode, name in zip(MODES+["normal"], NAMES+["前十场景合并"]):
        a, b = metrics(old[mode]), metrics(new[mode])
        print(f"| {name} | {a[0]:.2f} | {b[0]:.2f} | {100*(1-b[0]/a[0]):.1f}% | {a[1]:.2f} | {b[1]:.2f} | {a[2]:.2f} | {b[2]:.2f} | {a[3]} → {b[3]} | {a[4]:g} → {b[4]:g} |")


if __name__ == "__main__":
    report(read(sys.argv[1]),read(sys.argv[2]))
