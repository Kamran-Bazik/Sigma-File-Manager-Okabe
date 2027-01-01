"""Recolour the upstream icons to the Okabe teal (#33D5CA). Python standard library only.
Usage: python -I okabe/look.py <src> <keep>
The upstream images in <src> are overwritten; their originals go to <keep>, so check_exe.py can prove that the built
program holds the new ones and none of the old. Shapes, sizes and frame formats stay as upstream drew them."""
import pathlib
import struct
import sys
import zlib

TEAL = (0x33, 0xD5, 0xCA)
PNG = b"\x89PNG\r\n\x1a\n"


def png_read(data):
    pos, idat, w, h = 8, b"", 0, 0
    while pos < len(data):
        n, kind = struct.unpack_from(">I4s", data, pos)
        body = data[pos + 8:pos + 8 + n]
        if kind == b"IHDR":
            w, h, *rest = struct.unpack(">IIBBBBB", body)
            if rest != [8, 6, 0, 0, 0]:
                sys.exit(f"PNG type not handled: {rest}")
        elif kind == b"IDAT":
            idat += body
        pos += 12 + n
    raw, stride, out, prev = zlib.decompress(idat), w * 4, bytearray(), bytearray(w * 4)
    for y in range(h):
        start = y * (stride + 1)
        f, row = raw[start], bytearray(raw[start + 1:start + 1 + stride])
        for i in range(stride):
            a, b, c = (row[i - 4] if i > 3 else 0), prev[i], (prev[i - 4] if i > 3 else 0)
            if f == 1:
                p = a
            elif f == 2:
                p = b
            elif f == 3:
                p = (a + b) // 2
            elif f == 4:
                q = a + b - c
                da, db, dc = abs(q - a), abs(q - b), abs(q - c)
                p = a if da <= db and da <= dc else b if db <= dc else c
            else:
                p = 0
            row[i] = (row[i] + p) & 255
        out += row
        prev = row
    return w, h, out


def png_write(w, h, px):
    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    rows, prev = bytearray(), bytes(w * 4)
    for y in range(h):  # filter 2 (up) keeps the files small enough
        row = px[y * w * 4:(y + 1) * w * 4]
        rows.append(2)
        rows += bytes((a - b) & 255 for a, b in zip(row, prev))
        prev = row
    return (PNG + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))


def map_png(data, fn, keep=None):
    w, h, px = png_read(data)
    memo = {}
    for i in range(0, len(px), 4):
        if px[i + 3] == 0 or (keep and keep((i // 4 % w) / w, (i // 4 // w) / h)):
            continue
        c = (px[i], px[i + 1], px[i + 2])
        if c not in memo:
            memo[c] = bytes(fn(c))
        px[i:i + 3] = memo[c]
    return png_write(w, h, px)


def map_dib(data, fn, keep=None):
    d = bytearray(data)
    size, w, h2, _, bits, comp = struct.unpack_from("<IiiHHI", d, 0)
    h = h2 // 2
    if size != 40 or comp or bits not in (4, 8, 32):
        sys.exit("icon frame type not handled")
    count = w * h if bits == 32 else 1 << bits  # 32-bit: the pixels; else: the palette
    memo = {}
    for n in range(count):
        i = 40 + n * 4
        if bits == 32 and (d[i + 3] == 0 or (keep and keep((n % w) / w, (h - 1 - n // w) / h))):
            continue
        c = (d[i + 2], d[i + 1], d[i])
        if c not in memo:
            memo[c] = bytes(fn(c))[::-1]
        d[i:i + 3] = memo[c]
    return bytes(d)


def ico_frames(data):
    n = struct.unpack_from("<H", data, 4)[0]
    for i in range(n):
        size, off = struct.unpack_from("<II", data, 6 + 16 * i + 8)
        yield data[6 + 16 * i:6 + 16 * i + 8], data[off:off + size]


def map_ico(data, fn, keep=None):
    frames = [(e, map_png(f, fn, keep) if f[:8] == PNG else map_dib(f, fn, keep)) for e, f in ico_frames(data)]
    off, head, body = 6 + 16 * len(frames), struct.pack("<HHH", 0, 1, len(frames)), b""
    for entry, f in frames:
        head += entry + struct.pack("<II", len(f), off + len(body))
        body += f
    return head + body


def mix(a, b, t):
    return tuple(max(0, min(255, round(x + (y - x) * t))) for x, y in zip(a, b))


SLATE = (0x60, 0x7D, 0x8B)  # upstream's folder


def slate_to_teal(c):
    """The folder becomes teal; the white sigma stays white and the shadows stay darker than the folder."""
    light = (c[1] - SLATE[1]) / (255 - SLATE[1])
    return mix(TEAL, (255, 255, 255), light) if light > 0 else mix((0, 0, 0), TEAL, c[1] / SLATE[1])


def map_palette_png(data, fn):
    """PNG with a colour table: only the table changes."""
    i = data.index(b"PLTE")
    n = struct.unpack_from(">I", data, i - 4)[0]
    body = b"".join(bytes(fn(tuple(data[i + 4 + k:i + 7 + k]))) for k in range(0, n, 3))
    return data[:i + 4] + body + struct.pack(">I", zlib.crc32(b"PLTE" + body)) + data[i + 8 + n:]


I = "src-tauri/icons/"
A = "src/assets/icons/"
FILES = {I + "icon.ico": lambda d: map_ico(d, slate_to_teal)}
for size in ("32x32", "64x64", "128x128", "128x128@2x", "icon"):
    FILES[f"{I}{size}.png"] = lambda d: map_png(d, slate_to_teal)
for name in ("logo-1024x1024", "logo-32x32", "logo-copying-32x32"):
    FILES[f"{A}{name}.png"] = lambda d: map_palette_png(d, slate_to_teal)

if __name__ == "__main__":
    src, keep_dir = map(pathlib.Path, sys.argv[1:3])
    keep_dir.mkdir(parents=True)
    for name, change in FILES.items():
        p = src / name
        old = p.read_bytes()
        new = change(old)
        if new == old:
            sys.exit(f"LOOK FAILED: {name} did not change")
        (keep_dir / name.replace("/", "__")).write_bytes(old)
        p.write_bytes(new)
        print("recoloured", name, len(old), "->", len(new))
