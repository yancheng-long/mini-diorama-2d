"""Original pixel stacks for one Shanghai lane barbershop."""
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from gen_yongjia_pavement import hash2

OUT = Path(__file__).resolve().parents[1] / "assets" / "sprites"
W, H = 108, 86
WALLS = ((2, 4, 4, 82), (103, 4, 105, 82), (2, 80, 105, 82))
FRONT = ((2, 4, 77, 6), (96, 4, 105, 6))


def atlas(name, width, height, slices, paint):
    image = Image.new("RGBA", (width * slices, height))
    for z in range(slices):
        layer = Image.new("RGBA", (width, height))
        paint(ImageDraw.Draw(layer), z)
        image.paste(layer, (width * z, 0))
    image.save(OUT / f"barber_{name}.png")


def shade(rgb, delta):
    return tuple(max(0, min(255, int(c + delta))) for c in rgb)


def floor_and_occ():
    floor = Image.new("RGBA", (W, H))
    for y in range(2, H - 3):
        for x in range(2, W - 2):
            tile = (x // 5 + y // 5) % 2
            rgb = (153, 145, 121) if tile else (105, 113, 103)
            grain = (hash2(x, y) - 0.5) * 16
            if x % 5 == 0 or y % 5 == 0:
                grain -= 19
            floor.putpixel((x, y), shade(rgb, grain) + (255,))
    floor.save(OUT / "barber_floor.png")
    for opened in (False, True):
        occ = Image.new("L", (W, H), 0)
        draw = ImageDraw.Draw(occ)
        draw.rectangle((2, 4, 105, 82), fill=64)
        for wall in WALLS + FRONT:
            draw.rectangle(wall, fill=255)
        draw.rectangle((8, 4, 74, 6), fill=135)
        draw.rectangle((78, 4, 95, 6), fill=135 if opened else 255)
        with Image.open(OUT / "district_occ.png") as original:
            district = original.convert("L").resize((960, 960), Image.Resampling.NEAREST)
        district.paste(occ, (58, 556))
        district.save(OUT / ("barber_occ_open.png" if opened else "barber_occ.png"))


def exterior():
    signage = Image.new("L", (34, 10))
    font_path = Path(os.environ.get("WINDIR", r"C:\Windows")) / "Fonts" / "msyh.ttc"
    font = ImageFont.truetype(str(font_path), 10)
    ImageDraw.Draw(signage).text((1, -2), "理发店", font=font, fill=255)

    def shell(draw, z):
        for x0, y0, x1, y1 in WALLS:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    base = (117, 117, 101) if z < 6 else (174, 164, 139)
                    draw.point((x, y), shade(base, (hash2(x // 2, z + y) - .5) * 19))
        for x in range(2, W - 2):
            if 78 <= x <= 95 and z < 25:
                continue
            n = (hash2(x, z) - 0.5) * 16
            if 8 <= x <= 74 and 6 <= z <= 23:
                if x in (8, 24, 41, 58, 74) or z in (6, 23):
                    color = shade((77, 103, 89), n)
                elif (x + z * 2) % 21 < 2:
                    color = (148, 169, 155, 112)
                else:
                    color = (103, 137, 129, 74)
            else:
                color = shade((171, 158, 132) if z > 5 else (109, 108, 95), n)
            draw.line((x, 4, x, 6), fill=color)
        if z in range(25, 35):
            draw.rectangle((17, 1, 73, 3), fill=(71, 97, 79))
            for x in range(34):
                if signage.getpixel((x, 34 - z)) > 110:
                    draw.point((61 - x, 1), fill=(231, 208, 157))
        if z in (24, 25):
            draw.rectangle((4, 0, 102, 4), fill=(77, 94, 78))
        if 9 <= z <= 24:
            colors = ((153, 58, 47), (211, 197, 162), (65, 97, 108))
            for y in range(4):
                for x in range(4):
                    if (x, y) not in ((0, 0), (3, 0), (0, 3), (3, 3)):
                        color = (121, 125, 111) if z in (9, 24) else colors[((z + x + y) // 2) % 3]
                        draw.point((98 + x, y), color)
    atlas("shell", W, H, 35, shell)

    def roof(draw, z):
        inset = 0 if z <= 1 else 1
        for y in range(inset, H - inset):
            for x in range(inset, W - inset):
                if z > 2 and not (x in (1, 2, W - 3, W - 2) or y in (1, 2, H - 3, H - 2)):
                    continue
                n = (hash2(x // 3, y // 5) - 0.5) * 15
                seam = 9 if (y % 6 == 0 or (x + y // 6 * 7) % 17 == 0) else 0
                draw.point((x, y), shade((112, 105, 90), n - seam + z * 2))
        if z >= 1:
            draw.rectangle((77, 58, 90, 68), fill=(89, 91, 81), outline=(144, 138, 114))
            draw.line((79, 60, 88, 60), fill=(117, 116, 101))
    atlas("roof", W, H, 5, roof)

    def door(draw, z):
        if z < 5 or z > 20:
            draw.rectangle((0, 0, 17, 2), fill=(72, 100, 82))
        else:
            for x in range(18):
                color = (73, 98, 79) if x < 2 or x > 15 else (118, 153, 138, 104)
                draw.line((x, 0, x, 2), fill=color)
        if 11 <= z <= 13:
            draw.point((14, 0), (184, 154, 96))
    atlas("door", 18, 3, 25, door)


def interior():
    def fixtures(draw, z):
        for center in (31, 60):
            # Mirrors and hardwood worktops against the back wall.
            if z <= 10:
                draw.rectangle((center - 8, 73, center + 8, 79), fill=(101, 69, 49) if z < 10 else (151, 120, 79))
            if 11 <= z <= 12:
                for off, color in ((-6, (169, 150, 117)), (5, (77, 107, 85)), (7, (134, 78, 55))):
                    draw.rectangle((center + off, 75, center + off + 1, 76), fill=color)
            if 11 <= z <= 25:
                draw.line((center - 6, 78, center + 6, 78), fill=(123, 95, 64))
                if z not in (11, 25):
                    draw.line((center - 5, 78, center + 5, 78), fill=(161 + z % 4 * 5, 181 + z % 4 * 5, 169 + z % 4 * 5))
            # Red leather rotating chair, hydraulic stem and footplate.
            if z < 2:
                draw.ellipse((center - 5, 56, center + 5, 66), fill=(127, 132, 119))
            elif z < 7:
                draw.rectangle((center - 1, 60, center + 1, 62), fill=(153, 153, 139))
            if 6 <= z <= 9:
                draw.rounded_rectangle((center - 5, 56, center + 5, 64), radius=2, fill=(119 + z * 3, 47, 38))
                draw.rectangle((center - 3, 65, center + 3, 66), fill=(140, 135, 119))
            if 8 <= z <= 16:
                draw.rounded_rectangle((center - 5, 55, center + 5, 58), radius=1, fill=(129 + z * 2, 52, 40))
            if 9 <= z < 12:
                for side in (-5, 5):
                    draw.line((center + side, 58, center + side, 63), fill=(170, 161, 141))
        # Waiting bench against the left wall.
        if z < 8:
            draw.rounded_rectangle((6, 23, 12, 43), radius=2, fill=(111 + z * 4, 62, 48))
        if 7 <= z <= 13:
            draw.rectangle((6, 24, 8, 42), fill=(134 + z, 68, 49))
        # Porcelain wash basin, drain and tap.
        if z < 9:
            draw.rectangle((94, 68, 98, 77), fill=(128, 130, 115))
        if 8 <= z <= 12:
            draw.ellipse((91, 67, 101, 78), fill=(196, 194, 174))
            if z > 9:
                draw.ellipse((93, 69, 99, 75), fill=(82, 106, 103))
        if 10 <= z <= 15:
            draw.rectangle((96, 76, 97, 77), fill=(174, 174, 153))
    atlas("interior", W, H, 26, fixtures)


def display_cabinet():
    walnut = (101, 69, 48)
    edge = (146, 106, 70)
    dark = (65, 53, 44)
    glass = (119, 156, 142, 67)
    brass = (174, 151, 95)
    cabinet_width, height_slices = 28, 27
    bottom_shelf, middle_shelf, top_shelf = 8, 17, 25

    def world(draw, level, opened):
        # Match the fridge atlas centering. The open leaf extends into the aisle.
        y0 = 4 if opened else 1
        back = y0 + 8
        if level in (0, 1, bottom_shelf, middle_shelf, top_shelf, height_slices - 1):
            draw.rectangle((1, y0, 26, back), fill=dark if level < 2 else walnut)
            draw.line((1, y0, 26, y0), fill=edge)
        else:
            draw.line((2, back, 25, back), fill=dark)
            for x in (1, 26):
                draw.line((x, y0, x, back), fill=walnut)
            if level <= 7:
                draw.line((2, y0, 25, y0), fill=walnut)
                if level == 6:
                    draw.line((12, y0, 15, y0), fill=brass)
            elif opened:
                draw.line((26, 0, 26, y0), fill=glass if level not in (9, 24) else edge)
                draw.point((26, 0), edge)
                if 14 <= level <= 16:
                    draw.point((26, 1), brass)
            else:
                draw.line((2, y0, 25, y0), fill=glass)
                draw.point((13, y0), edge)
                if level in (11, 19):
                    draw.line((5, y0, 9, y0), fill=(161, 186, 168, 118))
                if 14 <= level <= 16:
                    draw.line((12, y0 - 1, 14, y0 - 1), fill=brass)
    atlas("cabinet", cabinet_width, 10, height_slices, lambda draw, z: world(draw, z, False))
    atlas("cabinet_open", cabinet_width, 16, height_slices, lambda draw, z: world(draw, z, True))

    # Reproject the map model head-on at 3 px per world unit. Its height uses
    # the same 0.85 world-unit spacing between sprite slices as the world view.
    ui_width = cabinet_width * 3
    ui_height = round(height_slices * 0.85 * 3)

    def face_y(z):
        return ui_height - 1 - round(z * 0.85 * 3)

    left, right, mullion = 3, 80, 40
    top = face_y(height_slices - 1)
    sill = face_y(bottom_shelf)
    floor = face_y(1)

    def close_up(draw, layer):
        if layer <= 2:
            draw.rectangle((left, top, right, ui_height - 1), fill=dark)
            draw.rectangle((left + 3, top + 2, right - 3, sill), fill=(62, 78, 69))
            for y in range(top + 3, sill, 3):
                draw.line((left + 4, y, right - 4, y), fill=shade((62, 78, 69), (hash2(1, y) - .5) * 10))
        if 2 <= layer <= 11:
            draw.rectangle((left, top, left + 3, floor), fill=walnut)
            draw.rectangle((right - 3, top, right, floor), fill=walnut)
            for level in (top_shelf, middle_shelf, bottom_shelf):
                y = face_y(level)
                draw.rectangle((left, y, right, y + 1), fill=walnut)
                draw.line((left + 2, y, right - 2, y), fill=edge)
            draw.line((mullion, top + 4, mullion, sill), fill=dark, width=2)
        if layer >= 12:
            draw.rectangle((left, top, right, floor), outline=walnut, width=2)
            draw.rectangle((left, top, right, top + 3), fill=walnut)
            draw.rectangle((left + 1, sill + 1, right - 1, floor), fill=walnut)
            draw.rectangle((left, floor, right, ui_height - 1), fill=dark)
            draw.line((mullion, top + 4, mullion, sill), fill=walnut, width=2)
            if layer == 17:
                for y in (top, face_y(middle_shelf), sill):
                    draw.line((left, y, right, y), fill=edge)
                draw.line((left + 4, sill + 3, right - 4, sill + 3), fill=dark)
                drawer_pull_y = face_y(5)
                draw.rectangle((36, drawer_pull_y, 47, drawer_pull_y + 1), fill=brass)
    atlas("cabinet_ui", ui_width, ui_height, 18, close_up)


if __name__ == "__main__":
    floor_and_occ()
    exterior()
    interior()
    display_cabinet()
