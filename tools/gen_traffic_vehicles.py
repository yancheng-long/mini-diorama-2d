"""Original 1:1 sprite stacks for Yongjia Road traffic and its rolling wheels."""
from math import atan2, cos, pi, sin, sqrt
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[1] / "assets" / "sprites"
PAINTS = [(195, 199, 188), (100, 132, 150), (128, 62, 58),
          (104, 123, 106), (173, 161, 138), (68, 73, 77)]
TRIM = (45, 47, 47)


def tone(color, amount):
    return tuple(max(0, min(255, c + amount)) for c in color)


def bevel(x0, y0, x1, y1, c):
    return [(x0, y0+c), (x0+c, y0), (x1-c, y0), (x1, y0+c),
            (x1, y1-c), (x1-c, y1), (x0+c, y1), (x0, y1-c)]


class DetailSlice:
    def __init__(self, draw):
        self.draw = draw

    @staticmethod
    def pixels(values):
        return tuple(round(value * 2) for value in values)

    def line(self, points, color, width=1):
        self.draw.line([self.pixels(point) for point in points], fill=color, width=width)

    def box(self, bounds, color, radius=0):
        coords = self.pixels(bounds)
        if radius:
            self.draw.rounded_rectangle(coords, radius=radius, fill=color)
        else:
            self.draw.rectangle(coords, fill=color)

    def polygon(self, bounds, corner, color):
        self.draw.polygon([self.pixels(point) for point in bevel(*bounds, corner)], fill=color)

    def ellipse(self, bounds, color):
        self.draw.ellipse(self.pixels(bounds), fill=color)


def cut_wheel_arches(tile, axles, edges, z, center_z, radius, depth):
    relative_z = (z - center_z) / radius
    if abs(relative_z) >= 1.0:
        return
    span = radius * sqrt(1.0 - relative_z ** 2)
    for axle in axles:
        tile.box((axle - span, edges[0], axle + span, edges[0] + depth), (0, 0, 0, 0))
        tile.box((axle - span, edges[1] - depth, axle + span, edges[1]), (0, 0, 0, 0))


def cabin_frame(tile, bounds, z, sill, roof, paint, pillars):
    x0, y0, x1, y1 = bounds
    outline = bevel(*bounds, 1.5)
    if z >= roof:
        tile.polygon(bounds, 2.0, tone(paint, 13))
        tile.polygon((x0 + 1.1, y0 + 1.1, x1 - 1.1, y1 - 1.1), 1.5, tone(paint, 19))
        return
    for i in (0, 2, 4, 6):
        tile.line((outline[i], outline[(i + 1) % len(outline)]), tone(paint, -10), 2)
    if z <= sill + 0.7 or z >= roof - 0.5:
        for i in (1, 3, 5, 7):
            tile.line((outline[i], outline[(i + 1) % len(outline)]), (52, 59, 59), 2)
    for y in (y0, y1):
        for x in pillars:
            if x0 + 1.5 < x < x1 - 1.5:
                tile.line(((x, y), (x + 0.6, y)), tone(paint, -22), 2)


def cabin_furnishings(tile, z, base, front, rear, center, dash_x, fabric):
    h = z - base
    if h < 2.0:
        tile.box((front - 3, center - 1, dash_x - 1, center + 1), (68, 70, 65), 2)
    for y in (center - 4, center + 4):
        if 0.5 <= h <= 3:
            tile.box((front - 2.9, y - 2.5, front + 2.4, y + 2.5), fabric, 3)
            if h > 2:
                tile.line(((front, y - 1.8), (front, y + 1.8)), tone(fabric, 11), 2)
        if 2.5 <= h <= 6:
            x = front - 2.8 - max(0.0, h - 3) * 0.24
            tile.box((x, y - 2.4, x + 1.6, y + 2.4), tone(fabric, 8), 2)
        if 6 <= h <= 7:
            tile.box((front - 3.4, y - 1.4, front - 2.1, y + 1.4), tone(fabric, 4), 2)
    if rear is not None:
        if 0.5 <= h <= 2.5:
            tile.box((rear - 2.6, center - 6.1, rear + 2, center + 6.1), fabric, 2)
        if 2.5 <= h <= 5.5:
            tile.box((rear - 2.8, center - 5.9, rear - 1.5, center + 5.9), tone(fabric, 13), 2)
    if 0.5 <= h <= 4.2:
        tile.box((dash_x - 1.0, center - 6.6, dash_x + 1, center + 6.6), (59, 66, 63), 2)
        if h >= 3.5:
            tile.line(((dash_x - 1, center - 5), (dash_x - 1, center - 3)), (131, 151, 134))
    if 2.5 <= h <= 5.5:
        span = 1.0 if h < 3 or h > 5 else 1.7
        shaft = dash_x - 2.4 - h * 0.16
        for y in (center - 4 - span, center - 4 + span):
            tile.box((shaft, y, shaft + 0.6, y + 0.4), (47, 52, 51), 1)


def sedan(draw, layer, paint):
    # 1983 Shanghai museum Santana. Draw at twice the display pixel density so
    # the hood falloff, wheel openings and pinched roof can shift by half a unit.
    z = layer * 0.5
    rubber = (37, 42, 44)
    bright_trim = (151, 154, 145)

    def line(points, color, width=1):
        draw.line([(round(x * 2), round(y * 2)) for x, y in points], fill=color, width=width)

    def box(bounds, color, radius=0):
        coords = tuple(round(v * 2) for v in bounds)
        draw.rounded_rectangle(coords, radius=radius, fill=color) if radius else draw.rectangle(coords, fill=color)

    if 3.0 <= z <= 11.0:
        for sy in range(1, 43):
            y = sy * 0.5
            side = abs(y - 10.75)
            for sx in range(2, 108):
                x = sx * 0.5
                # Rounded bumper corners, wider hips and a rolled shoulder.
                nose = min(x - 1, 53.5 - x)
                corner = max(0.0, side - 7.7)
                if nose < corner * corner * 0.44:
                    continue
                width = 10.05 - max(0.0, z - 8.0) * 0.18
                if side > width:
                    continue
                bonnet = 9.0 + 1.30 * min(1.0, max(0.0, 53.5 - x) / 12.0)
                deck = 9.4 + 0.95 * min(1.0, (x - 1.0) / 11.0)
                top = (deck if x < 12 else bonnet if x > 40 else 11.0) - max(0.0, side - 7.3) * 0.23
                if z > top:
                    continue
                if side >= 5.7 and z < 9.0 and any(
                    ((x - axle) / 4.5) ** 2 + ((z - 4.6) / 4.6) ** 2 <= 1.0 for axle in (12, 42)
                ):
                    continue
                highlight = round((z - 6) * 1.8 + max(0, 7 - side) * 0.9 + 1.8 * cos(x * 0.17 + z * 0.18))
                draw.point((sx, sy), fill=tone(paint, highlight))
        if 5 <= z <= 7.5:
            for y in (3.1, 14.2):
                box((52.5, y, 53.6, y + 4), (214, 211, 181))
                box((0.9, y, 2.2, y + 4), (153, 54, 44))
            line(((53.5, 7.4), (53.5, 14)), rubber, 2)
        if 4 <= z <= 5:
            for x in (1.1, 53.5):
                line(((x, 3), (x, 18.5)), bright_trim, 2)
        if z == 8.5:
            for y in (1.1, 20.4):
                line(((5.5, y), (48, y)), tone(paint, -28))
                for x in (23.0, 34.0):
                    line(((x, y), (x + 2, y)), bright_trim)
        if z == 10.5:
            for y in (0.4, 20.9):
                box((35, y, 37, y + 0.7), tone(paint, -13), 1)

    if not 10.5 <= z <= 19.5:
        return
    height = z - 10.5
    rear = 10.5 + height * 0.64
    front = 41.5 - height * 0.89
    side = 8.8 - max(0.0, height - 2.0) * 0.32
    lo, hi = 10.75 - side, 10.75 + side
    chamfer = 1.55
    corners = bevel(rear, lo, front, hi, chamfer)
    if z >= 18.5:
        inset = 0.55 if z >= 19 else 0.0
        roof = bevel(rear + inset, lo + inset, front - inset, hi - inset, 2.4)
        draw.polygon([(round(x * 2), round(y * 2)) for x, y in roof], fill=tone(paint, 8 + int(z)))
        return

    # Insulate the translucent glass from the opposite frame by placing actual
    # fabric seats, parcel shelf and dash within the same volume.
    if z <= 12.0:
        box((rear + 0.4, lo + 0.5, front - 0.6, hi - 0.5), (64, 65, 60), 2)
        box((rear + 0.6, lo + 1.3, 18.5, hi - 1.3), (101, 95, 83), 2)
        for y in (lo + 0.5, hi - 1.1):
            box((rear + 1.5, y, front - 1.2, y + 0.6), (102, 93, 79))
    if 12.0 <= z <= 13.0:
        box((rear + 1.0, lo + 1.3, 17.2, hi - 1.3), (109, 103, 89), 2)
    if 11.5 <= z <= 13.5:
        box((18, lo + 1.3, 22, hi - 1.3), (145, 134, 111), 2)
    if 13 <= z <= 15.5:
        box((18, lo + 1.5, 19.4, hi - 1.5), (157, 143, 120), 2)
    for cy in (6.0, 15.5):
        if 11.5 <= z <= 13.5:
            box((26, cy - 2.7, 31, cy + 2.7), (144, 133, 110), 3)
        if 13 <= z <= 16.5:
            seat_x = 26.5 - (z - 13) * 0.24
            box((seat_x, cy - 2.5, seat_x + 1.3, cy + 2.5), (158, 146, 124), 2)
        if 16.5 <= z <= 17.5:
            box((25.8, cy - 1.2, 27, cy + 1.2), (145, 135, 114), 1)
    if 11.5 <= z <= 14:
        dash = min(front - 0.9, 37.2)
        box((dash - 2.1, lo + 1, dash, hi - 1), (60, 65, 62), 2)
        if z == 14:
            line(((dash - 2, 4.5), (dash - 2, 7.5)), (137, 150, 138))
    if 13 <= z <= 15.5:
        span = 1.5 if z in (13, 15.5) else 2.0
        wheel_x = 34.6 - (z - 13) * 0.5
        for y in (6 - span, 6 + span):
            box((wheel_x, y, wheel_x + 0.7, y + 0.5), rubber, 1)

    # The glass is rendered as sloped panes by the vehicle renderer. Only
    # solid pillars and weather seals remain in these horizontal slices.
    for i in (0, 2, 4, 6):
        line((corners[i], corners[(i + 1) % len(corners)]), tone(paint, -8), 2)
    if z <= 11.5 or z >= 18:
        for i in (1, 3, 5, 7):
            line((corners[i], corners[(i + 1) % len(corners)]), rubber)
    for y in (lo, hi):
        for pillar in (23.0, 33.4 - height * 0.19):
            line(((pillar, y), (pillar + 0.6, y)), tone(paint, -16), 2)


def suv(draw, layer, paint):
    # 2002 Prado J90 GX five-door: painted upper shell, graphite cladding,
    # wraparound lamps, tall greenhouse and a rear-mounted spare.
    tile = DetailSlice(draw)
    z = layer * 0.5
    if 3 <= z <= 12.5:
        nose = 53.6 - max(0.0, z - 10) * 0.62
        y_in = 0.9 + max(0.0, z - 10) * 0.16
        shoulder = tone(paint, round((z - 6.0) * 1.65))
        lower = (75, 83, 80)
        tile.polygon((2, y_in, nose, 23.0 - y_in), 2.3, lower if z < 7 else shoulder)
        if z <= 9.2:
            cut_wheel_arches(tile, (11, 43), (y_in, 23.0 - y_in), z, 4.5, 5.25, 2.6)
        if 6.5 <= z <= 7.5:
            for y in (y_in, 23.0 - y_in):
                tile.line(((17, y), (37.5, y)), (58, 64, 63), 2)
        if z == 10:
            for y in (2, 21):
                for x in (23, 34):
                    tile.line(((x, y), (x + 2, y)), tone(paint, 15))
        if z >= 11.5:
            # A continuous solid hood covers the entire nose between the fenders.
            tile.polygon((40.2, 3.0, nose - 0.8, 20.0), 1.4, tone(paint, 5 + int(z)))
            for y in (4, 19):
                tile.line(((43, y), (nose - 2.0, y)), tone(paint, 6))
        if 8 <= z <= 10.5:
            tile.box((52.2, 7.5, 53.4, 15.6), (53, 60, 59))
            if z in (8.5, 9.5):
                tile.line(((53.3, 8), (53.3, 15.1)), (117, 126, 121))
            for y in (3.2, 16.6):
                tile.box((51.7, y, 53.5, y + 3.1), (201, 204, 181), 2)
                tile.box((2.0, y, 3.0, y + 2), (157, 57, 44), 1)
    if 8.5 <= z <= 17.5:
        span = sqrt(max(0.0, 21.2 - (z - 13.0) ** 2))
        if span > 0:
            tile.box((0, 11.5 - span, 2.6, 11.5 + span), (57, 63, 62), 2)
            if span > 2.5:
                tile.box((0.2, 9.5, 0.6, 13.4), (117, 125, 118))
    if 12.0 <= z <= 24.5:
        h = (z - 12) / 12.5
        bounds = (3.3 + h * 1.45, 1.85 + h * 1.55, 43.0 - h * 6.0, 21.15 - h * 1.55)
        if z <= 13.5:
            tile.polygon((4.5, 3.0, 41.5, 20.0), 1.5, (69, 76, 69))
            tile.box((5.3, 4.2, 14.5, 18.8), (96, 101, 92), 2)
        cabin_furnishings(tile, z, 12.0, 30.5, 18.5, 11.5, 39.0, (127, 133, 117))
        cabin_frame(tile, bounds, z, 12.0, 23.6, paint, (15, 26, 34))
    if z == 25.0:
        for y in (5.7, 17.3):
            tile.line(((9.0, y), (32.4, y)), (70, 80, 79), 2)


def truck(draw, layer, paint):
    # Isuzu ELF 1993 forward-control cab and low, ribbed drop-side bed.
    tile = DetailSlice(draw)
    z = layer * 0.5
    tray = tone(paint, -15)
    if 3 <= z <= 7.5:
        tile.box((2.0, 7.2, 53.5, 14.3), (57, 63, 64), 1)
        if 4.5 <= z <= 6.5:
            tile.box((21.4, 5.1, 29.3, 7.9), (92, 99, 95), 1)
            tile.box((22.0, 14.0, 27.5, 16.0), (79, 86, 83), 1)
    if 8.0 <= z <= 10.5:
        tile.polygon((1, 1.1, 35.1, 20.4), 0.8, tray)
        if z >= 10:
            tile.box((3, 3, 33.4, 18.6), (113, 107, 94), 1)
            for y in (5.0, 8, 11, 14, 17):
                tile.line(((3.5, y), (33, y)), (89, 90, 83))
            for x in (7, 18, 28):
                tile.line(((x, 4.1), (x, 17.9)), (119, 117, 102))
    if 10.5 <= z <= 14.0:
        for y in (1.1, 20.4):
            tile.line(((1.4, y), (35, y)), tone(tray, 15 if z >= 13.5 else 2), 2)
            if z in (11.0, 12.5, 13.5):
                for x in (4, 15, 25, 33):
                    tile.line(((x, y), (x + 0.8, y)), (132, 142, 135), 2)
        tile.line(((1.4, 1.1), (1.4, 20.4)), tone(tray, 9), 2)
    if 8 <= z <= 10:
        for y in (3, 16):
            tile.box((0.4, y, 1.3, y + 2.2), (161, 55, 46), 1)
    if 4.5 <= z <= 14.8:
        cab = tone(paint, round(z * 1.75) - 14)
        tile.polygon((35.5, 1.0, 54.9, 20.5), 1.7, cab)
        if z < 9.0:
            cut_wheel_arches(tile, (44,), (1.0, 20.5), z, 4.6, 4.9, 2.9)
        if 8.5 <= z <= 11.0:
            tile.box((53.8, 7.3, 55.0, 14.2), (53, 59, 57))
            if z in (9.0, 10.0):
                tile.line(((54.9, 8), (54.9, 13.5)), (137, 145, 140))
            for y in (3.1, 15.4):
                tile.box((53.5, y, 55.0, y + 3.0), (206, 208, 186), 2)
        if z == 12.0:
            for y in (1.0, 20.5):
                tile.line(((39.2, y), (41.5, y)), tone(paint, -27), 2)
    if 14.0 <= z <= 26.5:
        h = (z - 14.0) / 12.5
        bounds = (35.9 + h * 1.3, 1.5 + h * 1.5, 54.9 - h * 3.8, 20.0 - h * 1.5)
        if z <= 15.0:
            tile.polygon((37.0, 2.0, 53.5, 19.5), 1.2, (69, 74, 70))
        cabin_furnishings(tile, z, 14.0, 43.0, None, 10.75, 50.8, (132, 136, 119))
        cabin_frame(tile, bounds, z, 14.1, 25.3, paint, (40,))
        if 16.0 <= z <= 19.0:
            for y in (0.4, 21.2):
                tile.line(((49.5, y), (52.3, y)), (58, 66, 66), 2)
                if z == 19.0:
                    tile.box((50.8, y, 52.1, y + 0.6), (155, 166, 156), 1)


def coarsen_surface(tile):
    """Group neighboring half-unit color samples without touching the silhouette."""
    pixels = tile.load()
    for y in range(0, tile.height - 1, 2):
        for x in range(0, tile.width - 1, 2):
            points = ((x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1))
            colors = [pixels[point] for point in points]
            if any(color[3] != 255 for color in colors):
                continue
            channels = list(zip(*colors))
            if any(max(channel) - min(channel) > 48 for channel in channels[:3]):
                continue
            paint = tuple(round(sum(channel) / 4) for channel in channels)
            for point in points:
                pixels[point] = paint


def vehicle(name, size, layers, render):
    width, depth = size
    world_size = (width // 2, depth // 2)
    world_w, world_d = world_size
    atlas = Image.new("RGBA", (world_w * layers, world_d * len(PAINTS)))
    for row, paint in enumerate(PAINTS):
        for z in range(layers):
            tile = Image.new("RGBA", size)
            render(ImageDraw.Draw(tile), z, paint)
            coarsen_surface(tile)
            atlas.paste(tile.resize(world_size, Image.Resampling.NEAREST), (world_w * z, world_d * row))
    atlas.save(OUT / f"traffic_{name}.png")


def vehicle_glass():
    pane = Image.new("RGBA", (16, 16), (82, 108, 114, 86))
    draw = ImageDraw.Draw(pane)
    draw.line((0, 5, 15, 2), fill=(107, 133, 135, 102))
    draw.line((0, 6, 15, 3), fill=(96, 120, 126, 94))
    pane.save(OUT / "traffic_vehicle_glass.png")


def wheels():
    # Axle runs across Y; each row is one tread/hub clock position.
    width, depth, slices, frames = 11, 5, 11, 12
    atlas = Image.new("RGBA", (width * slices, depth * frames))
    for frame in range(frames):
        phase = frame * 2 * pi / frames
        for z in range(slices):
            tile = Image.new("RGBA", (width, depth))
            for x in range(width):
                dx, dz = x - 5, z - 5
                radial = sqrt(dx * dx + dz * dz)
                if radial > 5.08:
                    continue
                theta = atan2(dz, dx) - phase
                tread = 9 if cos(theta * 8) > 0.34 else 0
                for y in range(depth):
                    if y in (0, 4) and radial > 4.85:
                        continue
                    if y in (0, 4) and radial <= 2.9:
                        color = (139, 143, 134) if radial < 1.1 or cos(theta * 3) > 0.55 else (73, 78, 77)
                    else:
                        color = (25 + tread, 28 + tread, 28 + tread)
                    tile.putpixel((x, y), color + (255,))
            atlas.paste(tile, (z * width, frame * depth))
    atlas.save(OUT / "traffic_wheels.png")


if __name__ == "__main__":
    vehicle("sedan", (110, 44), 40, sedan)
    vehicle("suv", (112, 48), 52, suv)
    vehicle("truck", (112, 44), 54, truck)
    wheels()
    vehicle_glass()
