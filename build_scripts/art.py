#!/usr/bin/env python3
"""Draws the wallpapers and themes in packages/icewm. Only needed to change them; the results
are in the repository. Needs numpy and Pillow:

    python3 build_scripts/art.py [wallpapers] [themes] [icons]
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "packages", "icewm", "usr", "share")
W, H = 2560, 1440
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)


def color(text):
    return np.array([int(text[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def gradient(*stops, along=None):
    """A picture that goes from color to color; `along` has values from 0 to 1"""
    along = Y / H if along is None else np.clip(along, 0, 1)
    at = np.linspace(0, 1, len(stops))
    colors = np.array([color(s) for s in stops])
    return np.stack([np.interp(along, at, colors[:, c]) for c in range(3)], -1).astype(np.float32)


def blend(under, over, amount):
    amount = np.asarray(amount, np.float32)
    return under + (over - under) * (amount[..., None] if amount.ndim == 2 else amount)


def noise(rng, cells, octaves=5):
    """Soft clouds from 0 to 1"""
    total, weight = np.zeros((H, W), np.float32), 1.0
    for octave in range(octaves):
        n = cells * 2 ** octave
        small = Image.fromarray(rng.random((max(2, n * H // W + 2), n + 2)).astype(np.float32))
        total += np.asarray(small.resize((W, H), Image.BICUBIC)) * weight
        weight /= 2
    return (total - total.min()) / (total.max() - total.min())


def ridge(rng, base, height, rough):
    """The skyline of a mountain: a height for each column"""
    line, x = np.zeros(W), np.arange(W)
    for octave in range(8):
        n = 3 * 2 ** octave
        line += np.interp(x, np.linspace(0, W, n + 1), rng.random(n + 1) - 0.5) * rough ** octave
    return base - line * height


def save(name, picture, rng):
    # A little noise, or there would be stripes in the gradients
    picture = np.clip(picture + rng.random((H, W, 1)) * 2 - 1, 0, 255).astype(np.uint8)
    path = os.path.join(ROOT, "wallpapers", name + ".jpg")
    Image.fromarray(picture).save(path, quality=88, optimize=True, progressive=False)
    print(name, os.path.getsize(path) // 1024, "KB")


def bubbles(rng, picture, tints, count, light):
    """Round cells with a bright edge and a core"""
    for _ in range(count):
        r = 30 * 14 ** (rng.random() ** 1.6)
        x, y = rng.random() * W, H * (0.1 + rng.random() * 0.9)
        x0, x1, y0, y1 = int(max(0, x - r * 1.2)), int(min(W, x + r * 1.2)), int(max(0, y - r * 1.2)), int(min(H, y + r * 1.2))
        if x1 - x0 < 4 or y1 - y0 < 4:
            continue
        gx, gy = X[y0:y1, x0:x1] - x, Y[y0:y1, x0:x1] - y
        d = np.hypot(gx, gy) / r
        edge = 2.5 / r
        inside = np.clip((1 - d) / edge, 0, 1)
        tint = color(tints[rng.integers(len(tints))])
        area = picture[y0:y1, x0:x1]
        strength = (0.10 + 0.30 * np.clip(d, 0, 1) ** 4) * inside * light
        area[:] = blend(area, tint, strength)
        core = np.clip(1 - np.hypot(gx + r * 0.2, gy + r * 0.15) / (r * 0.35), 0, 1) ** 0.6
        area[:] = blend(area, tint, core * 0.30 * light)


def cells():
    rng = np.random.default_rng(7)
    p = gradient("0c1320", "10283a", "0f3f4a", along=(X / W * 0.45 + Y / H * 0.75))
    p = blend(p, color("0a1018"), noise(rng, 3) * 0.45)
    bubbles(rng, p, ["3fc1b0", "2f8fb8", "5bd6a8", "3a6ea8"], 46, 0.75)
    save("cells", p, rng)


def dawn():
    rng = np.random.default_rng(11)
    p = gradient("dfe9f2", "eef1f3", "f7e9dd", "f3d9c6")
    p = blend(p, color("ffffff"), noise(rng, 2) * 0.35)
    for i, (tint, base) in enumerate([("cfdbe6", 850), ("b4c8d8", 980), ("93b0c4", 1110), ("7197ae", 1250)]):
        line = base + 60 * np.sin(np.arange(W) / (420 + 60 * i) + i * 1.9) + 28 * np.sin(np.arange(W) / 170 + i)
        p = blend(p, color(tint), np.clip(Y - line, 0, 1) * np.clip(1 - (Y - line) / 900, 0.6, 1))
    save("dawn", p, rng)


def mountains():
    rng = np.random.default_rng(5)
    p = gradient("142a63", "2d56a5", "7da4d8", "d8e2ee", along=Y / H * 1.35)
    sun = np.hypot(X - W * 0.68, Y - H * 0.40)
    p = blend(p, color("fff6e0"), np.exp(-(sun / 420) ** 1.4) * 0.8)
    for i, tint in enumerate(["8fb0d8", "6a90c6", "466fb0", "2b5192", "173568", "0b1c40"]):
        line = ridge(rng, H * (0.52 + 0.085 * i), 270 - 14 * i, 0.55)
        mist = np.clip((Y - line) / 330, 0, 1) * (0.42 - 0.06 * i)
        p = blend(p, blend(np.broadcast_to(color(tint), p.shape), color("d4e0ee"), mist), np.clip(Y - line, 0, 1))
    save("mountains", p, rng)


def dunes():
    rng = np.random.default_rng(21)
    p = gradient("5d5a86", "b98f9c", "f0c39c", "fbe3bd", along=Y / H * 1.7)
    p = blend(p, color("fff3d6"), np.exp(-(np.hypot(X - W * 0.27, Y - H * 0.42) / 330) ** 1.5) * 0.85)
    shades = [("e6b98c", "b98063"), ("dba274", "9d6551"), ("cb8a5c", "7f4c44"), ("b06f48", "5c3438"), ("7e4a3a", "3a222c")]
    x = np.arange(W)
    for i, (light, dark) in enumerate(shades):
        phase = rng.random() * 6
        crest = H * (0.53 + 0.095 * i) + (46 + 16 * i) * np.sin(x / (380 + 70 * i) + phase) + 26 * np.sin(x / 210 + phase * 2)
        slope = np.gradient(crest)
        shade = np.clip(0.5 + slope * 2.4, 0, 1) * np.ones((H, 1)) * np.clip(1 - (Y - crest) / 420, 0, 1)
        ripples = np.sin((Y - crest) / (5 + 2 * i) + x / 60 + 2 * np.sin(x / 130)) * 0.03 * np.clip((Y - crest) / 60, 0, 1)
        side = blend(np.broadcast_to(color(light), p.shape), color(dark), np.clip(0.15 + shade * 0.75 + ripples, 0, 1))
        p = blend(p, side, np.clip(Y - crest, 0, 1))
    save("dunes", p, rng)


def aurora():
    rng = np.random.default_rng(3)
    p = gradient("05070f", "0a1424", "12283a", "1f3f4c")
    stars = rng.random((H, W)) > 0.99965
    glow = np.asarray(Image.fromarray((stars * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0))).astype(np.float32)
    p += (glow * 4.0 * (1 - Y / H) * (0.4 + 0.6 * noise(rng, 40, 1)))[..., None]
    x = np.arange(W)
    for tint, base, width, seed in [("3df0a0", 0.50, 1.0, 1), ("39b9d8", 0.41, 1.5, 4), ("8a63e8", 0.32, 1.9, 9)]:
        line = H * base + 110 * np.sin(x / 390 + seed) + 60 * np.sin(x / 173 + seed * 2) + 20 * np.sin(x / 61 + seed)
        rays = 0.55 + 0.45 * np.interp(x, np.linspace(0, W, 260), rng.random(260))
        up = (line - Y) / (270 * width)
        amount = np.where(up > 0, np.exp(-up * 2.6), np.exp(up * 26)) * rays * 0.62
        p = blend(p, color(tint), np.clip(amount, 0, 1))
    line = ridge(rng, H * 0.86, 150, 0.6)
    p = blend(p, color("04070c"), np.clip(Y - line, 0, 1))
    save("aurora", p, rng)


def silk():
    rng = np.random.default_rng(13)
    p = gradient("2b2147", "4b3a78", "7a64a8", "b9a6d8", along=(X / W * 0.6 + Y / H * 0.5))
    x = X / W
    for i in range(9):
        line = H * (0.05 + 0.12 * i) + 170 * np.sin(x * 5.2 + i * 0.55) + 60 * np.sin(x * 11 + i)
        d = (Y - line) / 230
        light = np.where(d > 0, np.exp(-d * 3.0), np.exp(np.minimum(d, 0) * 60)) * 0.30
        p = blend(p, color("dccff2" if i % 2 else "ab93dc"), light)
        p = blend(p, color("1c1433"), np.where(d < 0, np.exp(d * 5.5), 0) * 0.22)
    save("silk", p, rng)


def lagoon():
    rng = np.random.default_rng(17)
    p = gradient("024f50", "007a78", "0c9a92", "5cc0ae", along=(Y / H * 0.8 + X / W * 0.3))
    for i in range(16):
        r = 260 + i * 118
        d = np.hypot(X - W * 0.86, (Y - H * 1.05)) - r - 18 * np.sin(np.arctan2(Y - H * 1.05, X - W * 0.86) * 9 + i)
        p = blend(p, color("d6fff2"), np.exp(-(d / 34) ** 2) * 0.10 * (1 - i / 17))
        p = blend(p, color("013233"), np.exp(-((d - 60) / 46) ** 2) * 0.13 * (1 - i / 17))
    p = blend(p, color("013a3b"), noise(rng, 2, 3) * 0.28)
    save("lagoon", p, rng)


def facets():
    rng = np.random.default_rng(29)
    size, points = 190, {}
    base = gradient("202733", "34414f", "566676", "8a97a0", along=(X / W * 0.55 + (1 - Y / H) * 0.55))
    big = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(big)
    for j in range(-1, H // size + 3):
        for i in range(-1, W // size + 3):
            points[i, j] = ((i + (j % 2) / 2 + (rng.random() - 0.5) * 0.7) * size, (j + (rng.random() - 0.5) * 0.7) * size)
    for (i, j), a in points.items():
        right, low = points.get((i + 1, j)), j + 1
        below, next_below = points.get((i + j % 2, low)), points.get((i + j % 2 - 1, low))
        for triangle in ((a, right, below), (a, below, next_below)):
            if None in triangle:
                continue
            cx, cy = (int(np.clip(sum(p[k] for p in triangle) / 3, 0, (W, H)[k] - 1)) for k in (0, 1))
            tint = np.clip(base[cy, cx] * (0.86 + rng.random() * 0.28), 0, 255)
            draw.polygon(triangle, fill=tuple(int(v) for v in tint))
    p = np.asarray(big.resize((W * 2, H * 2)).filter(ImageFilter.GaussianBlur(1)).resize((W, H))).astype(np.float32)
    save("facets", p, rng)


# Themes ----------------------------------------------------------------------------------------

BAR, TITLE, SCALE = 32, 28, 8

THEMES = {
    "Cytosol": dict(
        about="Dark and flat", wallpaper="cells", panel="171b22", panel_text="aab3c0", raised="262d38", hover="323b49",
        text="e8ecf2", dim="7f8a99", active="262d38", normal="1b2028", accent="3fc1b0", close="d9534f", field="10141a",
        graph="10141a", select_text="0b1115"),
    "Cytosol-Light": dict(
        about="Light and flat", wallpaper="dawn", panel="e9edf1", panel_text="3b4552", raised="ffffff", hover="d5dde5",
        text="1d2530", dim="77828f", active="ffffff", normal="e3e8ed", accent="1f8a8f", close="d9534f", field="ffffff",
        graph="d5dde5", select_text="ffffff"),
}


def icon(width, height, back, shapes):
    """Lines and boxes in pixels, drawn larger and scaled down"""
    picture = Image.new("RGB", (width * SCALE, height * SCALE), "#" + back)
    draw = ImageDraw.Draw(picture)
    for kind, points, tint, line in shapes:
        points = [v * SCALE for v in points]
        if kind == "line":
            draw.line(points, fill="#" + tint, width=int(line * SCALE), joint="curve")
        elif kind == "box":
            draw.rectangle(points, outline="#" + tint, width=int(line * SCALE))
        elif kind == "fill":
            draw.rounded_rectangle(points, radius=line * SCALE, fill="#" + tint)
        elif kind == "circle":
            draw.ellipse(points, fill="#" + tint if line == 0 else None, outline="#" + tint, width=int((line or 1) * SCALE))
    return picture.resize((width, height), Image.LANCZOS)


def write_xpm(picture, path):
    """IceWM looks for this format first, and compresses well in a package"""
    picture = picture.convert("RGB").quantize(64, dither=Image.Dither.NONE)
    width, height = picture.size
    data, palette = np.asarray(picture), picture.getpalette()
    used = sorted(set(data.flatten().tolist()))
    signs = {value: chr(48 + i) if i < 44 else chr(93 + i - 44) for i, value in enumerate(used)}
    with open(path, "w") as file:
        file.write(f'/* XPM */\nstatic char *image[] = {{\n"{width} {height} {len(used)} 1"')
        for value in used:
            file.write(',\n"%s c #%02x%02x%02x"' % ((signs[value],) + tuple(palette[value * 3:value * 3 + 3])))
        for row in data:
            file.write(',\n"' + "".join(signs[v] for v in row.tolist()) + '"')
        file.write("\n};\n")


def title_button(kind, back, tint, width=38):
    x, y, r = width / 2, TITLE / 2, 4.5
    shapes = {
        "close": [("line", (x - r, y - r, x + r, y + r), tint, 1.3), ("line", (x - r, y + r, x + r, y - r), tint, 1.3)],
        "maximize": [("box", (x - r, y - r, x + r, y + r), tint, 1.2)],
        "minimize": [("line", (x - r, y + r - 1, x + r, y + r - 1), tint, 1.4)],
        "restore": [("box", (x - r + 2.5, y - r, x + r, y + r - 2.5), tint, 1.2),
                    ("fill", (x - r, y - r + 2.5, x + r - 2.5, y + r), back, 0),
                    ("box", (x - r, y - r + 2.5, x + r - 2.5, y + r), tint, 1.2)],
    }[kind]
    return icon(width, TITLE, back, shapes)


def themes():
    for name, c in THEMES.items():
        folder = os.path.join(ROOT, "icewm", "themes", name)
        os.makedirs(os.path.join(folder, "taskbar"), exist_ok=True)

        # Each has two pictures, one above the other: normal and pressed
        for kind in ("close", "maximize", "minimize", "restore"):
            for state, back, tint in (("A", c["active"], c["text"]), ("I", c["normal"], c["dim"]),
                                      ("O", c["close"] if kind == "close" else c["hover"], "ffffff" if kind == "close" else c["text"])):
                pressed = c["accent"] if kind != "close" else "a8332f"
                both = Image.new("RGB", (38, TITLE * 2))
                both.paste(title_button(kind, back, tint), (0, 0))
                both.paste(title_button(kind, pressed, "ffffff"), (0, TITLE))
                write_xpm(both, os.path.join(folder, f"{kind}{state}.xpm"))

        def bar(file, back, line=None, width=16):
            shapes = [("fill", (0, BAR - 2, width, BAR), line, 0)] if line else []
            write_xpm(icon(width, BAR, back, shapes), os.path.join(folder, "taskbar", file + ".xpm"))

        bar("taskbarbg", c["panel"])
        bar("taskbuttonbg", c["panel"])
        bar("taskbuttonminimized", c["panel"])
        bar("taskbuttonactive", c["raised"], c["accent"])
        bar("toolbuttonbg", c["panel"])
        bar("workspacebuttonbg", c["panel"])
        bar("workspacebuttonactive", c["raised"], c["accent"])

        # The start button is a cell
        a, m = c["accent"], BAR / 2
        start = [("circle", (22 - 9.5, m - 9.5, 22 + 9.5, m + 9.5), a, 1.8), ("circle", (22 - 5, m - 4, 22 + 2.5, m + 3.5), a, 0),
                 ("circle", (22 + 3, m + 2, 22 + 5.6, m + 4.6), a, 0), ("circle", (22 + 2.6, m - 5.6, 22 + 4.6, m - 3.6), a, 0)]
        write_xpm(icon(44, BAR, c["panel"], start), os.path.join(folder, "taskbar", "icewm.xpm"))
        t = c["panel_text"]
        windows = [("box", (9, 10, 19, 18), t, 1.3), ("fill", (13, 14, 23, 22), c["panel"], 0), ("box", (13, 14, 23, 22), t, 1.3)]
        write_xpm(icon(BAR, BAR, c["panel"], windows), os.path.join(folder, "taskbar", "windows.xpm"))
        desktop = [("box", (8, 9, 24, 20), t, 1.3), ("line", (12, 23, 20, 23), t, 1.4)]
        write_xpm(icon(BAR, BAR, c["panel"], desktop), os.path.join(folder, "taskbar", "desktop.xpm"))
        for file, d in (("collapse", 1), ("expand", -1)):
            arrow = [("line", (14, m - 5, 14 + 4 * d + 2, m, 14, m + 5), t, 1.5)]
            write_xpm(icon(BAR, BAR, c["panel"], arrow), os.path.join(folder, "taskbar", file + ".xpm"))

        fonts = "".join(f'{kind}FontNameXft="DejaVu Sans:size={size}{style}"\n' for kind, size, style in [
            ("Title", 10, ":bold"), ("Menu", 10, ""), ("NormalTaskBar", 10, ""), ("ActiveTaskBar", 10, ""), ("ToolButton", 10, ""),
            ("NormalWorkspace", 10, ""), ("ActiveWorkspace", 10, ""), ("Clock", 10, ""), ("Apm", 10, ""), ("Status", 10, ""),
            ("QuickSwitch", 11, ""), ("ToolTip", 9, ""), ("NormalButton", 10, ""), ("ActiveButton", 10, ""), ("ListBox", 10, ""),
            ("Label", 10, ""), ("Input", 10, ""), ("MinimizedWindow", 10, "")])
        rgb = lambda text: "rgb:" + "/".join(text[i:i + 2] for i in (0, 2, 4))
        colors = "".join(f'Color{key}="{rgb(c.get(value, value))}"\n' for key, value in [
            ("ActiveBorder", "active"), ("NormalBorder", "normal"), ("ActiveTitleBar", "active"), ("NormalTitleBar", "normal"),
            ("ActiveTitleBarText", "text"), ("NormalTitleBarText", "dim"), ("NormalTitleButton", "active"), ("NormalTitleButtonText", "text"),
            ("NormalMenu", "panel"), ("NormalMenuItemText", "text"), ("ActiveMenuItem", "accent"), ("ActiveMenuItemText", "select_text"),
            ("DisabledMenuItemText", "dim"), ("DefaultTaskBar", "panel"), ("NormalTaskBarApp", "panel"),
            ("NormalTaskBarAppText", "panel_text"), ("ActiveTaskBarApp", "raised"), ("ActiveTaskBarAppText", "text"),
            ("MinimizedTaskBarApp", "panel"), ("MinimizedTaskBarAppText", "dim"), ("InvisibleTaskBarApp", "panel"),
            ("InvisibleTaskBarAppText", "dim"), ("ToolButton", "panel"), ("ToolButtonText", "panel_text"), ("Clock", "panel"),
            ("ClockText", "text"), ("Apm", "panel"), ("ApmText", "text"), ("NormalWorkspaceButton", "panel"),
            ("NormalWorkspaceButtonText", "panel_text"), ("ActiveWorkspaceButton", "raised"), ("ActiveWorkspaceButtonText", "text"),
            ("CPUStatusUser", "accent"), ("CPUStatusSystem", "dim"), ("CPUStatusNice", "accent"), ("CPUStatusIoWait", "dim"),
            ("CPUStatusSoftIrq", "dim"), ("CPUStatusIdle", "graph"), ("MEMStatusUser", "accent"), ("MEMStatusBuffers", "dim"),
            ("MEMStatusCached", "dim"), ("MEMStatusFree", "graph"), ("NetSend", "dim"), ("NetReceive", "accent"), ("NetIdle", "graph"),
            ("QuickSwitch", "panel"), ("QuickSwitchText", "text"), ("QuickSwitchActive", "accent"), ("ToolTip", "panel"), ("ToolTipText", "text"),
            ("Dialog", "panel"), ("Label", "panel"), ("LabelText", "text"), ("NormalButton", "raised"), ("NormalButtonText", "text"),
            ("ActiveButton", "accent"), ("ActiveButtonText", "select_text"), ("ListBox", "field"), ("ListBoxText", "text"),
            ("ListBoxSelection", "accent"), ("ListBoxSelectionText", "select_text"), ("Input", "field"), ("InputText", "text"),
            ("InputSelection", "accent"), ("InputSelectionText", "select_text"), ("ScrollBar", "field"), ("ScrollBarSlider", "hover"),
            ("ScrollBarButton", "raised"), ("ScrollBarButtonArrow", "text"), ("ScrollBarArrow", "text"), ("ScrollBarInactiveArrow", "dim"),
            ("MoveSizeStatus", "panel"), ("MoveSizeStatusText", "text"), ("NormalMinimizedWindow", "normal"),
            ("NormalMinimizedWindowText", "text"), ("ActiveMinimizedWindow", "active"), ("ActiveMinimizedWindowText", "text")])
        with open(os.path.join(folder, "default.theme"), "w") as file:
            file.write(f'''# {c["about"]}. Made by build_scripts/art.py in the sources of Cytosol.
ThemeAuthor="Cytosol"
ThemeDescription="{c["about"]}"
Look=flat
BorderSizeX=3
BorderSizeY=3
DlgBorderSizeX=3
DlgBorderSizeY=3
CornerSizeX=24
CornerSizeY=24
TitleBarHeight={TITLE}
TitleBarJustify=0
TitleBarHorzOffset=6
TitleButtonsLeft="s"
TitleButtonsRight="xmi"
TitleButtonsSupported="xmis"
RolloverButtonsSupported=1
ShowMenuButtonIcon=1
MenuIconSize=20
TaskBarClockLeds=0
TaskBarGraphHeight=20
TaskBarCPUSamples=32
TaskBarMEMSamples=20
TaskBarNetSamples=32
QuickSwitchHorzMargin=12
QuickSwitchVertMargin=10
QuickSwitchIconMargin=6
QuickSwitchIconBorder=2
ScrollBarX=14
ScrollBarY=14
{fonts}{colors}DesktopBackgroundImage="/usr/share/wallpapers/{c["wallpaper"]}.jpg"
DesktopBackgroundColor="{rgb(c["panel"])}"
DesktopBackgroundScaled=1
''')


# Icons for the menu, on a field of 32 x 32
ICONS = {
    "cy-terminal": [("fill", (2, 4, 30, 28), "2b3240", 4), ("line", (8, 11, 13, 16, 8, 21), "3fc1b0", 2.6), ("line", (16, 21.5, 23, 21.5), "e8ecf2", 2.6)],
    "cy-files": [("fill", (2, 5, 15, 14), "c98f2c", 3), ("fill", (2, 8, 30, 27), "e8b04a", 3), ("fill", (2, 13, 30, 27), "f3c566", 3)],
    "cy-editor": [("fill", (5, 2, 27, 30), "eef1f5", 3), ("line", (10, 9, 22, 9), "7f8a99", 2), ("line", (10, 14, 22, 14), "7f8a99", 2),
                  ("line", (10, 19, 17, 19), "7f8a99", 2), ("line", (16, 27, 28, 15), "d9534f", 4)],
    "cy-monitor": [("fill", (2, 3, 30, 29), "24425a", 4), ("line", (5, 18, 10, 18, 13, 9, 17, 24, 20, 14, 22, 18, 27, 18), "5bd6a8", 2.4)],
    "cy-disk": [("circle", (3, 3, 29, 29), "4d86c4", 0), ("circle", (11, 11, 21, 21), "e8ecf2", 0), ("line", (16, 16, 16, 3), "e8ecf2", 2),
                ("line", (16, 16, 27, 22), "e8ecf2", 2)],
    "cy-picture": [("fill", (2, 4, 30, 28), "4a90c2", 4), ("circle", (20, 8, 26, 14), "ffe9a8", 0), ("line", (5, 25, 12, 15, 18, 22, 22, 18, 27, 25), "2b6b58", 4)],
    "cy-book": [("fill", (4, 3, 28, 29), "8a63c8", 3), ("fill", (9, 3, 28, 25), "a583db", 2), ("line", (14, 10, 23, 10), "f2edfa", 2),
                ("line", (14, 15, 23, 15), "f2edfa", 2)],
}


def icons():
    folder = os.path.join(ROOT, "icewm", "icons")
    os.makedirs(folder, exist_ok=True)
    for name, shapes in ICONS.items():
        big = Image.new("RGBA", (32 * SCALE * 2, 32 * SCALE * 2))
        draw = ImageDraw.Draw(big)
        scale = SCALE * 2
        for kind, points, tint, size in shapes:
            points = [v * scale for v in points]
            if kind == "fill":
                draw.rounded_rectangle(points, radius=size * scale, fill="#" + tint)
            elif kind == "circle":
                draw.ellipse(points, fill="#" + tint)
            else:
                draw.line(points, fill="#" + tint, width=int(size * scale), joint="curve")
        for size in (16, 20, 32, 48):
            big.resize((size, size), Image.LANCZOS).save(os.path.join(folder, f"{name}_{size}x{size}.png"), optimize=True)


if __name__ == "__main__":
    what = sys.argv[1:] or ["wallpapers", "themes", "icons"]
    if "wallpapers" in what:
        for draw_it in (cells, dawn, mountains, dunes, aurora, silk, lagoon, facets):
            draw_it()
    if "themes" in what:
        themes()
    if "icons" in what:
        icons()
