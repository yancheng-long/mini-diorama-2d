"""Regenerate out-of-scale world (1:1) and inventory HD item sprite stacks.

Anchors (from AI_CONTEXT.md Rules 1 & 18):
- World (1m ~= 12u, player 12x12x24): water=2x2x5, tape=2x2x1, cassette_player=3x2x2.
- Inventory HD (1cm ~= 1 texel, uniform hd_scale=2.45): water=10x20, tape=10x6x3, player=12x9x4.
Pure stdlib (no Pillow required).
"""

from pathlib import Path
import struct
import zlib

SPRITES = Path(__file__).resolve().parents[1] / "assets" / "sprites"


def write_png_rgba(path: Path, w: int, h: int, pixels: dict[tuple[int, int], tuple[int, int, int, int]]) -> None:
    def chunk(ctype: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)

    clear = (0, 0, 0, 0)
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        for x in range(w):
            raw.extend(pixels.get((x, y), clear))
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)


def make_sheet(name: str, fw: int, fh: int, slices: int, paint_fn) -> None:
    px: dict[tuple[int, int], tuple[int, int, int, int]] = {}
    for s in range(slices):
        ox = s * fw

        def put(x: int, y: int, c: tuple[int, int, int, int]) -> None:
            if 0 <= x < fw and 0 <= y < fh:
                px[(ox + x, y)] = c

        def rect(x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int, int]) -> None:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    put(x, y, c)

        paint_fn(s, put, rect)
    write_png_rgba(SPRITES / name, fw * slices, fh, px)
    print(f"WROTE {name:<30} {fw*slices:>3}x{fh:<2} slices={slices} frame={fw}x{fh}")


# Palette (FIELD GEAR weathered low-saturation)
BRASS = (186, 150, 82, 255)
BRASS_DK = (128, 98, 50, 255)
COPPER = (176, 106, 68, 255)
STEEL = (138, 150, 154, 255)
STEEL_HI = (188, 198, 200, 255)
STEEL_DK = (62, 70, 74, 255)
GUN_DARK = (46, 52, 58, 255)
WOOD = (122, 82, 52, 255)
WOOD_DK = (78, 50, 32, 255)
OLIVE = (82, 98, 68, 255)
OLIVE_DK = (52, 64, 42, 255)
RED_BOX = (146, 62, 52, 255)
RED_DK = (96, 38, 32, 255)
GOLD = (224, 184, 72, 255)
GOLD_HI = (248, 224, 128, 255)
GOLD_DK = (158, 122, 38, 255)
PCB_GRN = (52, 108, 72, 255)
PCB_DK = (32, 70, 48, 255)
PCB_TRC = (88, 156, 98, 255)
CHIP = (36, 40, 44, 255)
SPONGE = (190, 156, 78, 255)
SPONGE_DK = (136, 108, 48, 255)
SPONGE_HOLE = (104, 80, 36, 255)
BLUE_BP = (56, 96, 146, 255)
BLUE_DK = (36, 64, 102, 255)
BP_LINE = (172, 212, 236, 255)
PAPER = (212, 202, 174, 255)
LEATHER = (108, 86, 62, 255)
LEATHER_DK = (70, 54, 38, 255)
GLASS = (164, 206, 212, 255)
RUST = (126, 76, 52, 255)
BLK = (38, 42, 46, 255)


def build_world_sprites() -> None:
    # ammo: 4x4 frame, 2x1 body, 1 slice (tiny .38 cartridge)
    make_sheet("prop_ammo.png", 4, 4, 1, lambda s, put, rect: (
        put(1, 1, BRASS), put(2, 1, COPPER),
    ))

    # battery: 4x4 frame, 2x1 body, 2 slices
    def w_bat(s, put, rect):
        put(1, 1, BLK if s == 0 else COPPER)
        put(2, 1, BRASS_DK if s == 0 else BRASS)
    make_sheet("prop_battery.png", 4, 4, 2, w_bat)

    # ammo_box: 5x4 frame, 3x2 body, 2 slices
    def w_ammo_box(s, put, rect):
        rect(1, 1, 3, 2, RED_DK if s == 0 else RED_BOX)
        if s == 1:
            put(1, 1, BRASS)
            put(3, 1, BRASS)
            put(2, 2, PAPER)
    make_sheet("prop_ammo_box.png", 5, 4, 2, w_ammo_box)

    # gold_bar: 6x4 frame, 4x2 body, 2 slices
    def w_gold(s, put, rect):
        rect(1, 1, 4, 2, GOLD_DK if s == 0 else GOLD)
        if s == 1:
            put(1, 1, GOLD_HI)
            put(2, 1, GOLD_HI)
    make_sheet("prop_gold_bar.png", 6, 4, 2, w_gold)

    # flashlight: 6x4 frame, 4x2 body, 2 slices
    def w_fl(s, put, rect):
        rect(1, 1, 4, 2, OLIVE_DK if s == 0 else OLIVE)
        if s == 1:
            put(4, 1, GLASS)
            put(4, 2, STEEL_HI)
            put(1, 1, BLK)
    make_sheet("prop_flashlight.png", 6, 4, 2, w_fl)

    # revolver: 7x4 frame, 5x2 body, 2 slices
    def w_rev(s, put, rect):
        if s == 0:
            rect(1, 1, 2, 2, WOOD_DK)
            rect(3, 1, 5, 1, GUN_DARK)
        else:
            put(1, 2, WOOD)
            put(2, 1, WOOD)
            rect(3, 1, 5, 1, STEEL)
            put(3, 2, STEEL_DK)
            put(5, 1, STEEL_HI)
    make_sheet("prop_revolver.png", 7, 4, 2, w_rev)

    # scrap: 6x4 frame, 4x2 body, 2 slices
    def w_scrap(s, put, rect):
        rect(1, 1, 4, 2, STEEL_DK if s == 0 else STEEL)
        if s == 1:
            put(2, 1, RUST)
            put(3, 2, RUST)
            put(1, 1, STEEL_HI)
    make_sheet("prop_scrap.png", 6, 4, 2, w_scrap)

    # pcb: 5x4 frame, 3x2 body, 1 slice (flat board)
    def w_pcb(s, put, rect):
        rect(1, 1, 3, 2, PCB_GRN)
        put(2, 1, CHIP)
        put(1, 2, GOLD)
        put(3, 2, PCB_TRC)
    make_sheet("prop_pcb.png", 5, 4, 1, w_pcb)

    # sponge: 5x4 frame, 3x2 body, 2 slices
    def w_sponge(s, put, rect):
        rect(1, 1, 3, 2, SPONGE_DK if s == 0 else SPONGE)
        if s == 1:
            put(2, 1, SPONGE_HOLE)
            put(3, 2, SPONGE_HOLE)
    make_sheet("prop_sponge.png", 5, 4, 2, w_sponge)

    # blueprint_rain: 7x5 frame, 5x3 body, 1 slice (flat folded blueprint)
    def w_bp(s, put, rect):
        rect(1, 1, 5, 3, BLUE_BP)
        put(2, 2, BP_LINE)
        put(3, 2, BP_LINE)
        put(4, 2, BP_LINE)
        put(2, 1, PAPER)
    make_sheet("prop_blueprint.png", 7, 5, 1, w_bp)

    # manual_water: 6x5 frame, 4x3 body, 2 slices
    def w_manual(s, put, rect):
        rect(1, 1, 4, 3, LEATHER_DK if s == 0 else LEATHER)
        if s == 1:
            rect(2, 1, 3, 1, PAPER)
            put(4, 2, PAPER)
            put(1, 1, BRASS_DK)
    make_sheet("prop_manual.png", 6, 5, 2, w_manual)

    # lockpick: 6x4 frame, 4x1 body, 1 slice (thin pick)
    def w_pick(s, put, rect):
        put(1, 1, STEEL_DK)
        put(2, 1, STEEL)
        put(3, 1, STEEL_HI)
        put(4, 1, STEEL_HI)
    make_sheet("prop_lockpick.png", 6, 4, 1, w_pick)


def build_hd_sprites() -> None:
    # ammo: 6x10 frame, 4x8 body, 4 slices (.38 cartridge)
    def hd_ammo(s, put, rect):
        base = s in (0, 3)
        x0, x1 = (2, 3) if base else (1, 4)
        rect(x0, 4, x1, 8, BRASS_DK if s == 0 else BRASS)
        if s == 3:
            put(2, 5, GOLD_HI)
        rect(x0, 2, x1, 4, COPPER)
        put(2, 1, COPPER)
        put(3, 1, COPPER)
        if s == 2:
            put(2, 2, (214, 146, 98, 255))
    make_sheet("ui_item_ammo_hd.png", 6, 10, 4, hd_ammo)

    # battery: 7x11 frame, 5x9 body, 4 slices
    def hd_bat(s, put, rect):
        rect(2, 1, 4, 1, STEEL_HI if s >= 2 else STEEL)
        rect(1, 2, 5, 4, COPPER if s >= 2 else (130, 76, 48, 255))
        rect(1, 5, 5, 9, BLK if s < 3 else STEEL_DK)
        if s == 3:
            rect(2, 3, 2, 3, (218, 146, 96, 255))
            put(2, 6, GOLD)
            put(2, 7, GOLD)
            put(4, 6, STEEL_HI)
    make_sheet("ui_item_battery_hd.png", 7, 11, 4, hd_bat)

    # lockpick: 14x6 frame, 12x4 body, 3 slices
    def hd_pick(s, put, rect):
        c_handle = STEEL_DK if s == 0 else STEEL
        rect(1, 2, 5, 3, c_handle)
        rect(6, 2, 11, 2, STEEL if s < 2 else STEEL_HI)
        put(11, 1, STEEL_HI)
        put(12, 1, STEEL_HI)
        put(12, 2, STEEL_HI)
        if s == 2:
            rect(1, 2, 4, 2, STEEL_HI)
    make_sheet("ui_item_lockpick_hd.png", 14, 6, 3, hd_pick)

    # pcb: 14x11 frame, 12x9 body, 3 slices
    def hd_pcb(s, put, rect):
        rect(1, 1, 12, 9, PCB_DK if s == 0 else PCB_GRN)
        if s == 2:
            for x in (2, 4, 6, 8, 10):
                put(x, 9, GOLD)
            rect(4, 3, 7, 6, CHIP)
            put(3, 4, STEEL_HI)
            put(8, 4, STEEL_HI)
            put(3, 6, STEEL_HI)
            put(8, 6, STEEL_HI)
            rect(9, 2, 11, 3, COPPER)
            put(2, 2, PCB_TRC)
            put(3, 2, PCB_TRC)
            put(2, 7, BRASS)
            put(10, 6, STEEL_HI)
    make_sheet("ui_item_pcb_hd.png", 14, 11, 3, hd_pcb)

    # scrap: 14x12 frame, 12x10 body, 4 slices
    def hd_scrap(s, put, rect):
        c = STEEL_DK if s == 0 else STEEL
        rect(1, 2, 11, 9, c)
        rect(2, 1, 10, 10, c)
        if s >= 2:
            rect(3, 3, 6, 5, RUST)
            put(9, 7, RUST)
            put(10, 7, RUST)
        if s == 3:
            put(2, 2, STEEL_HI)
            put(10, 2, STEEL_HI)
            put(2, 9, STEEL_HI)
            put(10, 9, STEEL_HI)
            rect(4, 6, 8, 6, STEEL_HI)
    make_sheet("ui_item_scrap_hd.png", 14, 12, 4, hd_scrap)

    # sponge: 13x9 frame, 11x7 body, 4 slices
    def hd_sponge(s, put, rect):
        c = SPONGE_DK if s < 2 else SPONGE
        rect(1, 1, 11, 7, c)
        if s == 3:
            for hx, hy in ((3, 2), (6, 2), (9, 3), (4, 5), (7, 5), (10, 6)):
                put(hx, hy, SPONGE_HOLE)
            rect(1, 1, 10, 1, (216, 186, 104, 255))
    make_sheet("ui_item_sponge_hd.png", 13, 9, 4, hd_sponge)

    # ammo_box: 15x10 frame, 13x8 body, 4 slices
    def hd_ammo_box(s, put, rect):
        rect(1, 1, 13, 8, RED_DK if s == 0 else RED_BOX)
        if s == 3:
            rect(1, 1, 13, 2, BRASS)
            rect(2, 4, 12, 6, PAPER)
            for x in (4, 6, 8, 10):
                put(x, 5, GUN_DARK)
            put(1, 8, RED_DK)
            put(13, 8, RED_DK)
    make_sheet("ui_item_ammo_box_hd.png", 15, 10, 4, hd_ammo_box)

    # flashlight: 20x8 frame, 18x6 body, 5 slices
    def hd_fl(s, put, rect):
        mid = s in (1, 2, 3)
        y0, y1 = (1, 6) if mid else (2, 5)
        rect(1, y0, 13, y1, OLIVE_DK if s == 0 else OLIVE)
        rect(14, 1, 18, 6, STEEL_DK if s == 0 else STEEL)
        if s in (2, 3):
            put(18, 2, GLASS)
            put(18, 3, GLASS)
            put(18, 4, GLASS)
            put(18, 5, GLASS)
        if s == 4:
            rect(2, 2, 12, 2, (112, 130, 92, 255))
            put(5, 2, RED_BOX)
            put(6, 2, RED_BOX)
            put(14, 1, STEEL_HI)
            put(15, 1, STEEL_HI)
            put(16, 1, STEEL_HI)
            put(17, 1, STEEL_HI)
    make_sheet("ui_item_flashlight_hd.png", 20, 8, 5, hd_fl)

    # revolver: 26x15 frame, 24x13 body, 5 slices
    def hd_rev(s, put, rect):
        body_c = GUN_DARK if s == 0 else STEEL_DK if s < 3 else STEEL
        # Barrel
        rect(11, 2, 24, 4, body_c)
        if s == 4:
            rect(11, 2, 24, 2, STEEL_HI)
            put(23, 1, STEEL_HI)  # front sight
        # Frame & cylinder
        rect(6, 3, 13, 8, body_c)
        if s in (1, 2, 3):
            rect(9, 4, 13, 7, STEEL_DK if s == 1 else STEEL)
        # Trigger guard
        rect(7, 8, 10, 9, GUN_DARK)
        # Walnut grip
        for row_i in range(7):
            gx = 5 - (row_i // 2)
            rect(gx, 6 + row_i, gx + 3, 6 + row_i, WOOD_DK if s == 0 else WOOD)
        if s == 4:
            put(6, 6, WOOD_DK)
            put(10, 4, STEEL_HI)
            put(12, 4, STEEL_HI)
            put(5, 3, STEEL_HI)  # hammer
    make_sheet("ui_item_revolver_hd.png", 26, 15, 5, hd_rev)


if __name__ == "__main__":
    build_world_sprites()
    build_hd_sprites()
