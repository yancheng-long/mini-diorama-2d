"""Index original pixel sheets without importing images or changing their bytes."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct

ROOT = Path(__file__).resolve().parents[1] / "assets"
INDEX = ROOT / "sprite_index.json"

# World data, street stock, market plans, inventory and fittings are bound in
# catalog.gd. Rules here describe the remaining sheets, including legacy pieces.
# Unknown sheets always stay visible at their native size until registered.
SHEETS = """
24 15 outfit_.
24 23 zombie_.
24 4 prop_trapped_zombies_4f
40 6 traffic_sedan
52 6 traffic_suv
54 6 traffic_truck
11 12 traffic_wheels
48 1 rv_body_baked
18 1 rv_roof
40 1 rv_door
12 1 rv_mod_rain_roof
36 1 rv_mod_water_tank
32 1 rv_prop_.*
16 1 apt_base_wing_.
32 1 apt_unit_.*
24 1 apt_roof
24 1 apt_door
18 1 apt_roof_door
22 1 apt_room_door
24 1 apt_stairwell_(lower|upper|top)
28 1 apt_stairwell_ground
9 1 (apt_dining_table|lane_dining|lane_dining_bare)
8 1 lane_tea_bare
35 1 (barber|clinic|noodle|pharmacy)_shell
25 1 (barber|clinic)_door
26 1 barber_interior
5 1 (barber|noodle|pharmacy)_roof
54 1 clinic_roof
36 1 bldg_yj_.*_1f
32 1 bldg_yj_.*_mid
26 1 bldg_yj_shop_roof_gable
28 1 bldg_yj_villa_roof
18 1 bldg_yj_lobby_roof
28 1 bldg_yj_lobby_glass_front
36 1 building_mid
44 1 building_tall
40 1 building_warm
46 1 shop_corner
22 1 tree
32 1 shop_(2020_walls|wall_.*)
26 1 shop_2020_door.*
12 1 shop_2020_roof
32 1 shop_door
16 2 lane_(base.|plinth)
32 4 lane_(inset.*|shell.|module.|strip)
32 12 lane_(garden_)?flats
1 30 lane_(garden_)?caps
1 12 lane_(garden_)?sky
29 1 lane_(garden_)?roof
29 1 lane_loft_roof
25 1 lane_bulkhead
12 1 lane_.*porch
18 1 lane_(garden_)?court
14 2 lane_bikes
32 12 lane_households
1 5 lane_tiles
12 6 lane_desk
1 7 lane_landing
2 2 lane_turn.*
28 4 lane_stair.*
28 1 lane_lintel.*
1 9 lane_rug
25 1 lane_market_entry_.*
35 12 lane_market
35 3 lane_market_bay
6 9 lane_market_roof
6 3 lane_market_bay_roof
1 9 lane_market_floor
1 3 lane_market_bay_floor
22 3 lane_market_.*crown
21 1 lane_market_cash
1 8 lane_market_badges
20 1 lane_court_fence.*
32 1 lane_court_guard
7 1 lane_court_guard_roof
19 2 lane_court_bed
22 2 lane_court_bins
1 4 lane_court_drive
9 1 lane_hover_vanity
10 1 lane_hover_desk
15 1 lane_hover_cabinet
21 1 lane_hover_fridge
24 1 lane_hover_wardrobe
10 1 cassette_(body|player)
4 1 cassette_lid
6 1 cassette_tape_[a-z]+
16 1 turntable_body
10 1 turntable_lid
8 1 ui_hand_.*
6 1 ui_day_night_dial
8 1 ui_smartwatch_stack
"""
RULES = [(int(n), int(r), re.compile(exp)) for n, r, exp in
         (row.split() for row in SHEETS.strip().splitlines())]


def make():
    rows = {}
    arcade = json.loads((ROOT/"arcade_stock.json").read_text(encoding="utf8"))
    flat = json.loads((ROOT/"flat_stock.json").read_text(encoding="utf8"))
    for f in sorted((ROOT / "sprites").rglob("*.png")):
        b = f.read_bytes()
        w,h = struct.unpack(">II",b[16:24])
        n,r = next(((a,c) for a,c,pattern in RULES if pattern.fullmatch(f.stem)
                    and f.parent.name == "sprites"), (1,1))
        if f.stem in arcade: n,r = arcade[f.stem][:2]
        if f == ROOT/"sprites/lane_keepsakes.png":
            n, r = flat["slices"], len(flat["pieces"])
        if w % n or h % r:
            raise ValueError((f.stem,(w,h),n,r))
        rows[f.relative_to(ROOT / "sprites").as_posix()] = [
            w,h,n,r,len(b),hashlib.sha256(b).hexdigest()[:16]]
    return json.dumps(rows, separators=(",",":"), ensure_ascii=False, indent=None).replace("],", "],\n")+"\n"


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--check",action="store_true")
    args = ap.parse_args()
    data = make()
    if args.check:
        if not INDEX.exists() or data != INDEX.read_text(encoding="utf8"):
            raise SystemExit("Sprite content changed. Rebuild with python tools/hand_index.py")
    else:
        INDEX.write_text(data,encoding="utf8",newline="\n")
    print("PASS", len(json.loads(data)), "sprite sheets")
