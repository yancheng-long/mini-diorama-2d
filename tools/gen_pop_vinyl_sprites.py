"""Generate bespoke colored-label 12-inch vinyl sprites (4 assets each x 7 Pop Vinyl Records)."""
from math import sqrt
from pathlib import Path
from gen_turntable_assets import (
    SPRITES, BLK_DEEP, BLK_SOFT, make_sheet, smooth_vinyl_pixel,
)

POP_VINYLS = [
    ("soda",   (238, 148, 62, 255),  (178, 92, 34, 255),  (252, 206, 140, 255)),  # 橘白彩胶
    ("jade",   (74, 168, 126, 255),  (42, 112, 82, 255),  (148, 224, 186, 255)),  # 翡翠绿心
    ("disco",  (164, 78, 214, 255),  (102, 42, 146, 255), (222, 148, 248, 255)),  # 暗紫镭射
    ("coffee", (196, 152, 108, 255), (134, 96, 62, 255),  (236, 214, 184, 255)),  # 焦糖奶白
    ("sunset", (228, 94, 74, 255),   (162, 52, 42, 255),  (252, 162, 128, 255)),  # 晚霞红橙
    ("kpop",   (234, 104, 166, 255), (168, 58, 118, 255), (132, 206, 248, 255)),  # 樱粉电光蓝
    ("rap",    (216, 174, 68, 255),  (142, 108, 34, 255), (248, 224, 134, 255)),  # 黑金涂鸦
]


def main() -> None:
    for key, lbl, lbl_dk, lbl_hi in POP_VINYLS:
        # 1. World 1:1 prop (8x8x1)
        def w_v(s, put, rect, _l=lbl):
            for y in range(8):
                for x in range(8):
                    d = sqrt((x - 3.5) ** 2 + (y - 3.5) ** 2)
                    if 0.6 <= d <= 3.7:
                        put(x, y, _l if d <= 1.6 else BLK_DEEP)
        make_sheet(f"prop_vinyl_{key}.png", 8, 8, 1, w_v)

        # 2. Inventory 3x (30x30x3)
        sz = 30
        c = (sz - 1) * 0.5

        def inv_v(s, put, rect, _l=lbl, _d=lbl_dk, _h=lbl_hi):
            for y in range(sz):
                for x in range(sz):
                    if s < 2:
                        d = sqrt((x - c) ** 2 + (y - c) ** 2)
                        if 1.0 <= d <= 13.6:
                            put(x, y, BLK_DEEP if d > 12.0 else BLK_SOFT)
                    else:
                        col = smooth_vinyl_pixel(x - c, y - c, 13.6, 5.0, _l, _d, _h)
                        if col:
                            put(x, y, col)
        make_sheet(f"vinyl_{key}_inventory.png", sz, sz, 3, inv_v)

        # 3. Turntable platter disc (68x68x5)
        dsize = 68
        dc = (dsize - 1) * 0.5

        def disc_v(s, put, rect, _l=lbl, _d=lbl_dk, _h=lbl_hi):
            for y in range(dsize):
                for x in range(dsize):
                    if s < 4:
                        d = sqrt((x - dc) ** 2 + (y - dc) ** 2)
                        if 1.6 <= d <= 31.8:
                            put(x, y, BLK_DEEP if d > 29.5 else BLK_SOFT)
                    else:
                        col = smooth_vinyl_pixel(x - dc, y - dc, 31.8, 11.4, _l, _d, _h)
                        if col:
                            put(x, y, col)
        make_sheet(f"vinyl_{key}.png", dsize, dsize, 5, disc_v)

        # 4. 3D Inspect (68x68x5)
        (SPRITES / f"ui_inspect_vinyl_{key}.png").write_bytes((SPRITES / f"vinyl_{key}.png").read_bytes())
    print("ALL 28 POP VINYL SPRITES GENERATED.", flush=True)


if __name__ == "__main__":
    main()
