"""Creates comic.cbz and stored.cbr in test/fixtures (or the folder given).

The .cbr is a RAR 5 archive with uncompressed files, written by hand because
free tools cannot create RAR files. comic.cbr and locked.rar in test/fixtures
come from the koni_rar package (MIT licence, the koni_archive authors).
"""
import struct
import sys
import zipfile
import zlib
from pathlib import Path


def png(width, height, colour, number):
    """A plain page with `number` white bars, so pages can be told apart."""
    rows = b""
    for y in range(height):
        row = bytearray(bytes(colour) * width)
        for bar in range(number):
            top = height * (bar + 1) // 14
            if top <= y < top + height // 40:
                row[width // 4 * 3:width // 4 * 9] = b"\xff" * (width // 4 * 6)
        rows += b"\0" + bytes(row)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
            + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


def vint(n):
    out = b""
    while True:
        out += bytes([n & 0x7F | (0x80 if n > 0x7F else 0)])
        n >>= 7
        if not n:
            return out


def rar5(files):
    def block(fields, data=b""):
        size = vint(len(fields))
        return struct.pack("<I", zlib.crc32(size + fields)) + size + fields + data

    out = b"Rar!\x1a\x07\x01\x00" + block(vint(1) + vint(0) + vint(0))
    for name, data in files:
        encoded = name.encode()
        out += block(
            vint(2) + vint(2) + vint(len(data)) + vint(4) + vint(len(data))
            + vint(0o644) + struct.pack("<I", zlib.crc32(data)) + vint(0)
            + vint(1) + vint(len(encoded)) + encoded, data)
    return out + block(vint(5) + vint(0) + vint(0))


folder = Path(sys.argv[1] if len(sys.argv) > 1 else "test/fixtures")
colours = [(150, 60, 50), (60, 90, 140), (70, 120, 80), (170, 120, 40)]
pages = [(f"Comic/page {n}.png", png(300, 450, colours[n % 4], n)) for n in range(1, 12)]
pages[4] = (pages[4][0], png(900, 450, colours[1], 5))  # a double page

with zipfile.ZipFile(folder / "comic.cbz", "w") as z:
    z.writestr("__MACOSX/Comic/._page 1.png", b"not a picture")
    z.writestr("Comic/notes.txt", b"not a page")
    for name, data in reversed(pages):
        z.writestr(name, data)
(folder / "stored.cbr").write_bytes(rar5(list(reversed(pages))))
