"""Генератор пиксель-арта для игры (изометрия).

Запуск из корня репозитория:
    python3 tools/gen_art.py

Рендерит комнаты всех уровней, предметы, коробки, курсоры и шрифт в
game/assets/, а геометрию (поверхности, якоря спрайтов, двери) пишет в
game/scripts/art_data.gd. Каждый спрайт проверяется на палитру.
"""
import os

from PIL import Image

import room_bathroom
import room_bedroom
import room_kitchen
import room_living
import room_kids
from common import FONT_DIR, ORIGIN, RD, RH, ROOT, RW, SCRIPTS, SPRITES, from_map, render_door, render_layer, render_room, save
from glyphs import CURSORS, GLYPHS
from iso import PX, render_sprite
from items import BOX_CLOSED, BOX_H, BOX_OPEN, BOX_X, BOX_Y, ITEM_SCALE, ITEM_SCALES, ITEMS, SMALL_ITEMS, SMALL_SCALE, rotated, WALL_FOOT, WALL_ITEMS, footprint, scaled
from palette import rgba

ROOMS = [room_kitchen, room_bathroom, room_bedroom, room_living, room_kids]
BODY_FOOT = {"pan", "pot", "kettle", "mug_yellow", "mug_blue", "hairbrush"}


# ---------------------------------------------------------------- font

def font():
    chars = list(GLYPHS.keys())
    total = sum(len(GLYPHS[ch][0]) for ch in chars)
    img = Image.new("RGBA", (total, 7), (0, 0, 0, 0))
    entries = []
    x = 0
    white = rgba("W")
    for ch in chars:
        g = GLYPHS[ch]
        w = len(g[0])
        assert all(len(r) == w for r in g), ch
        for y, row in enumerate(g):
            for i, p in enumerate(row):
                if p == "#":
                    img.putpixel((x + i, y), white)
        entries.append((ch, x, w))
        x += w
    save("font", img, FONT_DIR)
    lines = [
        "# Сгенерировано tools/gen_art.py — не редактировать вручную.",
        "extends RefCounted",
        "",
        "const HEIGHT := 7",
        "const GLYPHS := {",
    ]
    for ch, gx, w in entries:
        lines.append(f'\t"{ch}": Vector2i({gx}, {w}),')
    lines.append("}")
    with open(os.path.join(SCRIPTS, "font_data.gd"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


# ---------------------------------------------------------------- пар и иконка

# Пар над чайником/чайником для заварки: 4 кадра, облачка поднимаются и тают.
STEAM = [
    ["...WW....", "..WccW...", "...WW....", ".........", ".........", "....W....", "...WcW...", "....W....", "........."],
    [".........", "...WW....", "..WccW...", "...WW....", ".........", ".........", "....WW...", "...WccW..", "....WW..."],
    ["....W....", ".........", "...WW....", "..WccW...", "...WW....", "....W....", ".........", "....W....", "...WcW..."],
    ["...WcW...", "....W....", ".........", "....W....", "...WcW...", "....W....", ".........", ".........", "....W...."],
]

HEART = [
    ".oo.oo.",
    "oVroriO".replace("O", "o"),
    "orrrrro",
    ".orrro.",
    "..oro..",
    "...o...",
]


def make_icon():
    """Иконка игры и Unpack.exe: открытая коробка с сердечком, 256×256 + .ico."""
    box_img = Image.open(os.path.join(SPRITES, "box_open.png"))
    heart = from_map(HEART)
    base = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    base.alpha_composite(box_img, ((64 - box_img.width) // 2, 64 - box_img.height - 4))
    base.alpha_composite(heart, ((64 - heart.width) // 2, 6))
    big = base.resize((256, 256), Image.NEAREST)
    big.save(os.path.join(ROOT, "game", "icon.png"))
    big.save(os.path.join(ROOT, "game", "icon.ico"), sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])


# ---------------------------------------------------------------- main

def v2(p):
    return f"Vector2({p[0]}, {p[1]})"


def num(v):
    return f"{float(v):.2f}".rstrip("0").rstrip(".") if v != int(v) else str(int(v))


def gd_dict(d):
    return "{" + ", ".join(
        f'"{k}": "{v}"' if isinstance(v, str) else f'"{k}": {num(v)}' for k, v in d.items()
    ) + "}"


def main():
    for old in os.listdir(SPRITES) if os.path.isdir(SPRITES) else []:
        if old.endswith(".png") or old.endswith(".png.import"):
            os.remove(os.path.join(SPRITES, old))

    out = [
        "# Сгенерировано tools/gen_art.py — не редактировать вручную.",
        "# Мировые координаты: x — вдоль правой стены, y — вдоль левой, z — вверх.",
        "# Экран = ORIGIN + PX * (x - y, (x + y) / 2 - z).",
        "extends RefCounted",
        "",
        f"const ORIGIN := {v2(ORIGIN)}",
        f"const PX := {PX!r}  # пикселей на единицу мира",
        f"const ROOM := Vector3({RW}, {RD}, {RH})",
        "",
        "const ITEMS := {",
    ]
    # каждая вещь — в четырёх поворотах (правая кнопка мыши в игре)
    for name, prims in ITEMS.items():
        k = ITEM_SCALES.get(name, SMALL_SCALE if name in SMALL_ITEMS else ITEM_SCALE)
        prims = scaled(prims, k)
        rots = []
        h = 0
        for r in range(4):
            pr = rotated(prims, r)
            img, anchor = render_sprite(pr)
            save(f"item_{name}_{r}", img)
            x0, y0, x1, y1, h = footprint(pr)
            if name in BODY_FOOT:
                # ручки не занимают место на поверхности: след — только корпус
                x0, y0, x1, y1, _ = footprint(pr[:1])
            # след чуть меньше габарита: ручки и края могут нависать
            sh = 1.5
            x0, y0 = min(x0 + sh, -1.5), min(y0 + sh, -1.5)
            x1, y1 = max(x1 - sh, 1.5), max(y1 - sh, 1.5)
            rots.append(f'{{"anchor": {v2(anchor)}, "foot": Rect2({num(x0)}, {num(y0)}, {num(x1 - x0)}, {num(y1 - y0)})}}')
        out.append(f'\t"{name}": {{"rots": [{", ".join(rots)}], "h": {num(h)}}},')
    # вещи на стенах: два варианта спрайта — для левой (L) и правой (R) стены
    for name, make in WALL_ITEMS.items():
        anchors = {}
        for side in ("L", "R"):
            img, anchors[side] = render_sprite(scaled(make(side), ITEM_SCALE))
            save(f"item_{name}_{side.lower()}", img)
        u0, v0, u1, v1 = (c * ITEM_SCALE for c in WALL_FOOT[name])
        out.append(
            f'\t"{name}": {{"wall": true, "anchor_l": {v2(anchors["L"])}, "anchor_r": {v2(anchors["R"])}, '
            f'"foot": Rect2({num(u0)}, {num(v0)}, {num(u1 - u0)}, {num(v1 - v0)}), "h": 0}},'
        )
    out.append("}")

    img, a_closed = render_sprite(BOX_CLOSED, outline="N")
    save("box_closed", img)
    img, a_open = render_sprite(BOX_OPEN, outline="N")
    save("box_open", img)
    out += [
        "",
        "const BOX := {",
        f'\t"anchor_closed": {v2(a_closed)},',
        f'\t"anchor_open": {v2(a_open)},',
        f'\t"foot": Rect2({-BOX_X}, {-BOX_Y}, {2 * BOX_X}, {2 * BOX_Y}),',
        f'\t"h": {BOX_H},',
        "}",
        "",
        "# комнаты: фон, двери (левый верхний угол спрайта, глубина для сортировки),",
        "# поверхности: горизонтальные — прямоугольник x0..x1, y0..y1 на высоте z;",
        "# на стенах (wall = L: плоскость x=0, R: y=0) — u0..u1 вдоль стены, z0..z1 по высоте",
        "const ROOMS := {",
    ]
    for room in ROOMS:
        n = room.NAME
        anims = getattr(room, "ANIMS", [])
        room_prims = room.prims()
        still = [pr for a in anims for pr in a["frames"][0]]
        save(f"{n}_bg", render_room(room_prims, extra=still))
        out.append(f'\t"{n}": {{')
        out.append(f'\t\t"bg": "res://assets/sprites/{n}_bg.png",')
        out.append('\t\t"doors": {')
        for d in room.DOORS:
            room_prims = room.prims()
            img, pos_c = render_door(d["closed"], room_prims)
            save(f"{n}_{d['id']}_closed", img)
            img, pos_o = render_door(d["open"], room_prims)
            save(f"{n}_{d['id']}_open", img)
            out.append(
                f'\t\t\t"{d["id"]}": {{"closed": "res://assets/sprites/{n}_{d["id"]}_closed.png", '
                f'"open": "res://assets/sprites/{n}_{d["id"]}_open.png", '
                f'"closed_pos": {v2(pos_c)}, "open_pos": {v2(pos_o)}, '
                f'"closed_depth": {num(d["closed_depth"])}, "open_depth": {num(d["open_depth"])}}},'
            )
        out.append("\t\t},")
        out.append('\t\t"anims": [')
        for a in anims:
            others = room_prims + [pr for o in anims if o is not a for pr in o["frames"][0]]
            imgs = [render_layer(fr, others) for fr in a["frames"]]
            boxes = [im.getbbox() for im in imgs]
            x0 = min(b[0] for b in boxes) - 1
            y0 = min(b[1] for b in boxes) - 1
            x1 = max(b[2] for b in boxes) + 1
            y1 = max(b[3] for b in boxes) + 1
            paths = []
            for i, im in enumerate(imgs):
                save(f"{n}_{a['id']}_{i}", im.crop((x0, y0, x1, y1)))
                paths.append(f'"res://assets/sprites/{n}_{a["id"]}_{i}.png"')
            out.append(
                f'\t\t\t{{"frames": [{", ".join(paths)}], "pos": {v2((x0, y0))}, '
                f'"fps": {num(a["fps"])}, "depth": {num(a["depth"])}}},'
            )
        out.append("\t\t],")
        out.append('\t\t"zones": [')
        for z in room.ZONES:
            out.append(f"\t\t\t{gd_dict(z)},")
        out.append("\t\t],")
        out.append("\t},")
    out.append("}")
    with open(os.path.join(SCRIPTS, "art_data.gd"), "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")

    for name, rows in CURSORS.items():
        save(name, from_map(rows))
    for i, rows in enumerate(STEAM):
        save(f"steam_{i}", from_map(rows))
    make_icon()
    font()

    print("ok")


if __name__ == "__main__":
    main()
