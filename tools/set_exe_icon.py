"""Заменяет иконку в собранном Unpack.exe на нашу (game/icon.png).

Godot умеет ставить иконку только через rcedit (Windows-программа). Здесь мы
переписываем картинки иконки прямо в ресурсах exe: для каждого размера,
который уже лежит в файле, кладём свою картинку того же размера. BMP-картинки
занимают ровно столько же байт, PNG 256×256 — не больше исходной, поэтому
файл не меняет длину и встроенные данные игры (pck в конце файла) не сдвигаются.

Запуск: python3 tools/set_exe_icon.py build/Unpack.exe
Нужен pefile (pip install pefile).
"""
import io
import os
import struct
import sys

import pefile
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def dib(img, size):
    """Картинка иконки в формате BMP (DIB): 32 бита, снизу вверх, плюс маска AND."""
    im = img.resize((size, size), Image.NEAREST).convert("RGBA")
    header = struct.pack("<IiiHHIIiiII", 40, size, size * 2, 1, 32, 0, 0, 0, 0, 0, 0)
    px = bytearray()
    for y in range(size - 1, -1, -1):
        for x in range(size):
            r, g, b, a = im.getpixel((x, y))
            px += bytes((b, g, r, a))
    row = ((size + 31) // 32) * 4
    mask = bytearray()
    for y in range(size - 1, -1, -1):
        bits = bytearray(row)
        for x in range(size):
            if im.getpixel((x, y))[3] == 0:
                bits[x // 8] |= 0x80 >> (x % 8)
        mask += bits
    return header + bytes(px) + bytes(mask)


def png(img, size):
    buf = io.BytesIO()
    img.resize((size, size), Image.NEAREST).save(buf, "PNG", optimize=True)
    return buf.getvalue()


def main(path):
    icon = Image.open(os.path.join(ROOT, "game", "icon.png")).convert("RGBA")
    pe = pefile.PE(path)
    res = {e.struct.Id: e for e in pe.DIRECTORY_ENTRY_RESOURCE.entries}
    # группа иконок: список (ширина, высота, ..., размер, id картинки)
    grp = res[pefile.RESOURCE_TYPE["RT_GROUP_ICON"]].directory.entries[0].directory.entries[0].data.struct
    gdata = bytearray(pe.get_data(grp.OffsetToData, grp.Size))
    count = struct.unpack_from("<H", gdata, 4)[0]
    icons = {}
    for d in res[pefile.RESOURCE_TYPE["RT_ICON"]].directory.entries:
        icons[d.struct.Id] = d.directory.entries[0].data.struct
    changed = 0
    for i in range(count):
        off = 6 + i * 14
        w, h, _c, _r, _p, _bc, size, icon_id = struct.unpack_from("<BBBBHHIH", gdata, off)
        dim = w or 256
        entry = icons[icon_id]
        old = pe.get_data(entry.OffsetToData, entry.Size)
        new = png(icon, dim) if old[:4] == b"\x89PNG" else dib(icon, dim)
        if len(new) > entry.Size:
            print(f"  {dim}×{dim}: новая картинка больше слота ({len(new)} > {entry.Size}), пропуск")
            continue
        pe.set_bytes_at_rva(entry.OffsetToData, new + b"\0" * (entry.Size - len(new)))
        if len(new) != entry.Size:
            entry.Size = len(new)
            struct.pack_into("<I", gdata, off + 8, len(new))
        changed += 1
        print(f"  {dim}×{dim}: заменено ({len(new)} байт)")
    pe.set_bytes_at_rva(grp.OffsetToData, bytes(gdata))
    before = os.path.getsize(path)
    data = pe.write()
    pe.close()
    with open(path, "wb") as f:
        f.write(data)
    assert os.path.getsize(path) == before, "размер exe изменился"
    print(f"иконка обновлена: {changed} из {count} размеров")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "Unpack.exe"))
