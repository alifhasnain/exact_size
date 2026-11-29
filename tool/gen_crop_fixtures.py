"""FEAT-002-T02: synthetic crop/decoder fixtures.

Every image is drawn from patterns (quadrants, arrows, lines, zone plates,
strokes). No real photos, faces or signatures. Runs offline.

Setup (dev machine only, never shipped):
    python -m venv .venv-fixtures
    .venv-fixtures/Scripts/python -m pip install -r tool/crop_fixtures_requirements.txt
Small committed set (writes test_support/crop_fixtures/ and MANIFEST.md):
    .venv-fixtures/Scripts/python -I tool/gen_crop_fixtures.py
Large set, not committed (12/50/100/200 MP), then push to a device:
    .venv-fixtures/Scripts/python -I tool/gen_crop_fixtures.py --large <dir> [--mp 12,50]
    adb push <dir> /sdcard/Download/exactsize_large/
"""
import argparse
import hashlib
import io
import math
import struct
import sys
import zlib
from pathlib import Path

import PIL
import pillow_heif
from PIL import Image, ImageDraw, ImageOps, PngImagePlugin

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "test_support" / "crop_fixtures"

# EXIF orientation N: display = raw.transpose(TO_DISPLAY[N]); RAW_FROM_UPRIGHT is the inverse.
T = Image.Transpose
TO_DISPLAY = {2: T.FLIP_LEFT_RIGHT, 3: T.ROTATE_180, 4: T.FLIP_TOP_BOTTOM, 5: T.TRANSPOSE,
              6: T.ROTATE_270, 7: T.TRANSVERSE, 8: T.ROTATE_90}
RAW_FROM_UPRIGHT = {2: T.FLIP_LEFT_RIGHT, 3: T.ROTATE_180, 4: T.FLIP_TOP_BOTTOM, 5: T.TRANSPOSE,
                    6: T.ROTATE_90, 7: T.TRANSVERSE, 8: T.ROTATE_270}


def arrow_pattern(w=120, h=80):
    """Asymmetric: four coloured quadrants, an up arrow, a dot top-left.
    Any rotation or mirror changes which colour sits top-left and where the arrow points."""
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, w // 2 - 1, h // 2 - 1], fill=(220, 40, 40))       # top-left red
    d.rectangle([w // 2, 0, w - 1, h // 2 - 1], fill=(40, 180, 60))      # top-right green
    d.rectangle([0, h // 2, w // 2 - 1, h - 1], fill=(40, 70, 220))      # bottom-left blue
    d.rectangle([w // 2, h // 2, w - 1, h - 1], fill=(240, 210, 40))     # bottom-right yellow
    cx = w // 2
    d.polygon([(cx, 8), (cx - 14, 30), (cx + 14, 30)], fill=(255, 255, 255))  # arrow head (up)
    d.rectangle([cx - 5, 30, cx + 5, h - 10], fill=(255, 255, 255))           # arrow shaft
    d.ellipse([4, 4, 14, 14], fill=(0, 0, 0))                                 # top-left marker
    return im


def exif_bytes(orientation):
    ex = Image.Exif()
    ex[0x0112] = orientation
    return ex.tobytes()


def patch_exif_orientation(data: bytes, old: int, new: int) -> bytes:
    """Rewrites the one EXIF orientation entry (tag 0x0112, SHORT) in place."""
    for order, tag in ((b"II", struct.pack("<HHI", 0x0112, 3, 1)), (b"MM", struct.pack(">HHI", 0x0112, 3, 1))):
        i = data.find(tag)
        if i >= 0:
            fmt = "<H" if order == b"II" else ">H"
            assert struct.unpack(fmt, data[i + 8:i + 10])[0] == old, "unexpected orientation value"
            return data[:i + 8] + struct.pack(fmt, new) + data[i + 10:]
    raise ValueError("no EXIF orientation entry")


def jpeg(im, **kw):
    b = io.BytesIO()
    im.save(b, format="JPEG", quality=92, **kw)
    return b.getvalue()


def png(im, **kw):
    b = io.BytesIO()
    im.save(b, format="PNG", optimize=False, compress_level=9, **kw)
    return b.getvalue()


def heic(im, **kw):
    b = io.BytesIO()
    pillow_heif.from_pillow(im).save(b, format="HEIF", quality=90, **kw)
    return b.getvalue()


def same(a, b, tol=40):
    """Mean absolute difference per channel; lossy codecs allowed some error."""
    a, b = a.convert("RGB"), b.convert("RGB")
    if a.size != b.size:
        return False
    da, db = a.tobytes(), b.tobytes()
    return sum(abs(x - y) for x, y in zip(da, db)) / len(da) < tol


def zone_plate(n=256):
    im = Image.new("L", (n, n))
    px = im.load()
    for y in range(n):
        for x in range(n):
            r2 = (x - n / 2) ** 2 + (y - n / 2) ** 2
            px[x, y] = int(127.5 + 127.5 * math.cos(math.pi * r2 / n))
    return im.convert("RGB")


def diagonal_chart(w=400, h=300):
    im = Image.new("RGB", (w, h), (255, 255, 255))
    d = ImageDraw.Draw(im)
    for k in range(-h, w, 12):
        d.line([(k, 0), (k + h, h)], fill=(0, 0, 0), width=1)
    for x in range(0, w, 50):
        d.line([(x, 0), (x, h)], fill=(200, 0, 0), width=1)
    return im


def stroke_strip(w=600, h=120, seed=3):
    im = Image.new("RGB", (w, h), (255, 255, 255))
    d = ImageDraw.Draw(im)
    pts = [(x, h / 2 + (h / 3) * math.sin(x * 0.045 + seed) * math.cos(x * 0.011)) for x in range(20, w - 20, 2)]
    d.line(pts, fill=(20, 24, 60), width=2)
    return im


def p3_png(im):
    """PNG tagged with Display P3 primaries via cHRM + gAMA (no ICC file needed)."""
    def fixed(v):
        return struct.pack(">I", round(v * 100000))
    chrm = b"".join(fixed(v) for v in (0.3127, 0.3290, 0.680, 0.320, 0.265, 0.690, 0.150, 0.060))
    info = PngImagePlugin.PngInfo()
    info.add(b"cHRM", chrm)
    info.add(b"gAMA", struct.pack(">I", 45455))
    return png(im, pnginfo=info)


def png_header_only(width, height):
    """Valid signature and IHDR claiming width×height, then IEND: no pixel data."""
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IEND", b"")


# FEAT-018: seeded metadata sources. One ASCII canary per field; the Dart list in
# tool/metadata/check_output.dart must match (the host test checks each is present).
CANARIES = {
    "GPS_AREA": "[CANARY-GPS-AREA]", "GPS_METHOD": "[CANARY-GPS-METHOD]",
    "MAKE": "[CANARY-MAKE]", "MODEL": "[CANARY-MODEL]",
    "BODY_SERIAL": "[CANARY-BODY-SERIAL]", "LENS_SERIAL": "[CANARY-LENS-SERIAL]",
    "OWNER": "[CANARY-OWNER]", "ARTIST": "[CANARY-ARTIST]", "COPYRIGHT": "[CANARY-COPYRIGHT]",
    "MAKER_NOTE": "[CANARY-MAKER-NOTE]", "UNIQUE_ID": "[CANARY-UNIQUE-ID]",
    "CAPTURE_TIME": "1901:02:03 04:05:06",  # valid EXIF time format, so ExifInterface still parses
    "XMP": "[CANARY-XMP]", "IPTC": "[CANARY-IPTC]", "THUMB_COM": "[CANARY-THUMB-COM]",
    "TRAILER": "[CANARY-TRAILER]", "PNG_TEXT": "[CANARY-PNG-TEXT]", "PNG_ZTXT": "[CANARY-PNG-ZTXT]",
    "PNG_ITXT": "[CANARY-PNG-ITXT]", "PNG_EXIF_MAKE": "[CANARY-PNG-EXIF-MAKE]",
}
C = {k: v.encode("ascii") for k, v in CANARIES.items()}
JPEG_CANARIES = ["GPS_AREA", "GPS_METHOD", "MAKE", "MODEL", "BODY_SERIAL", "LENS_SERIAL", "OWNER",
                 "ARTIST", "COPYRIGHT", "MAKER_NOTE", "UNIQUE_ID", "CAPTURE_TIME", "XMP", "IPTC", "THUMB_COM"]
META_EXPECT = {  # fixture -> canary IDs it must carry (PNG_ZTXT is checked inflated)
    "meta_camera.jpg": JPEG_CANARIES,
    "meta_trailer.jpg": JPEG_CANARIES + ["TRAILER"],
    "meta_text.png": ["PNG_TEXT", "PNG_ZTXT", "PNG_ITXT", "PNG_EXIF_MAKE", "CAPTURE_TIME"],
    "meta_camera.heic": [k for k in JPEG_CANARIES if k != "IPTC"],
}
ASCII, SHORT, LONG, RATIONAL, UNDEFINED, BYTE = 2, 3, 4, 5, 7, 1


def tiff(ifds):
    """Big-endian TIFF from a list of IFDs, each a list of (tag, type, count, value bytes).
    A value of ("ifd", i) is a LONG pointer to IFD i; ("blob", data) appends data at the end
    and is a LONG pointer to it. IFD 0 links to the IFD named by "next" (index) if given."""
    def size(entries):
        out = 2 + 12 * len(entries) + 4
        return out + sum(len(v) + len(v) % 2 for _, _, _, v in entries if isinstance(v, bytes) and len(v) > 4)
    starts, at = [], 8
    for entries, _ in ifds:
        starts.append(at)
        at += size(entries)
    blobs, blob_at = [], at
    def ptr(v):
        nonlocal blob_at
        if v[0] == "ifd":
            return starts[v[1]]
        blobs.append(v[1]); off = blob_at; blob_at += len(v[1]) + len(v[1]) % 2
        return off
    out = b"MM\x00\x2a" + struct.pack(">I", 8)
    for (entries, nxt), start in zip(ifds, starts):
        head, data = struct.pack(">H", len(entries)), b""
        data_at = start + 2 + 12 * len(entries) + 4
        for tag, typ, count, v in sorted(entries, key=lambda e: e[0]):
            if isinstance(v, tuple):
                v = struct.pack(">I", ptr(v))
            if len(v) > 4:
                head += struct.pack(">HHII", tag, typ, count, data_at + len(data))
                data += v + b"\x00" * (len(v) % 2)
            else:
                head += struct.pack(">HHI", tag, typ, count) + v.ljust(4, b"\x00")
        out += head + struct.pack(">I", starts[nxt] if nxt is not None else 0) + data
    assert len(out) == at
    for b in blobs:
        out += b + b"\x00" * (len(b) % 2)
    return out


def asc(s):
    s = s if isinstance(s, bytes) else s.encode("ascii")
    return (ASCII, len(s) + 1, s + b"\x00")


def undef_text(token):
    v = b"ASCII\x00\x00\x00" + token
    return (UNDEFINED, len(v), v)


def e(tag, spec):
    return (tag,) + spec


def camera_exif(thumb):
    """APP1 payload: IFD0, Exif IFD, GPS IFD at [GPS-PLACEHOLDER] = 0/1, IFD1 with a thumbnail."""
    zero3 = struct.pack(">6I", 0, 1, 0, 1, 0, 1)
    ifd0 = [e(0x010F, asc(C["MAKE"])), e(0x0110, asc(C["MODEL"])), (0x0112, SHORT, 1, struct.pack(">H", 1)),
            e(0x0132, asc(C["CAPTURE_TIME"])), e(0x013B, asc(C["ARTIST"])), e(0x8298, asc(C["COPYRIGHT"])),
            (0x8769, LONG, 1, ("ifd", 1)), (0x8825, LONG, 1, ("ifd", 2))]
    exif = [e(0x9003, asc(C["CAPTURE_TIME"])), e(0x9011, asc("+00:00")),
            (0x927C, UNDEFINED, len(C["MAKER_NOTE"]), C["MAKER_NOTE"]),
            e(0xA420, asc(C["UNIQUE_ID"])), e(0xA430, asc(C["OWNER"])),
            e(0xA431, asc(C["BODY_SERIAL"])), e(0xA435, asc(C["LENS_SERIAL"]))]
    gps = [(0x0000, BYTE, 4, bytes([2, 3, 0, 0])), e(0x0001, asc("N")), (0x0002, RATIONAL, 3, zero3),
           e(0x0003, asc("E")), (0x0004, RATIONAL, 3, zero3),
           e(0x001B, undef_text(C["GPS_METHOD"])), e(0x001C, undef_text(C["GPS_AREA"]))]
    ifd1 = [(0x0103, SHORT, 1, struct.pack(">H", 6)), (0x0201, LONG, 1, ("blob", thumb)),
            (0x0202, LONG, 1, struct.pack(">I", len(thumb)))]
    return b"Exif\x00\x00" + tiff([(ifd0, 3), (exif, None), (gps, None), (ifd1, None)])


def xmp_packet(token):
    return (b'<?xpacket begin="" id="W5M0MpCehiHzreSzNTczkc9d"?><x:xmpmeta xmlns:x="adobe:ns:meta/">'
            b'<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"><rdf:Description '
            b'xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:creator>' + token +
            b'</dc:creator></rdf:Description></rdf:RDF></x:xmpmeta><?xpacket end="w"?>')


def srgb_icc():
    from PIL import ImageCms
    icc = bytearray(ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes())
    icc[24:36] = bytes(12)  # creation time: zeroed so the fixture is byte-stable
    return bytes(icc)


def jpeg_seg(marker, payload):
    return bytes([0xFF, marker]) + struct.pack(">H", len(payload) + 2) + payload


def after_app0(jpg, segments):
    assert jpg[:4] == b"\xff\xd8\xff\xe0"
    at = 4 + struct.unpack(">H", jpg[4:6])[0]
    return jpg[:at] + segments + jpg[at:]


def png_chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)


def meta_set(up):
    """FEAT-018 seeded sources (tech section 5). Returns name -> (bytes, purpose), XMP-in-HEIC note."""
    thumb_im = Image.new("RGB", (16, 16), (40, 70, 220))  # different pixels from the main image
    thumb = jpeg(thumb_im, comment=C["THUMB_COM"])
    exif = camera_exif(thumb)
    iptc = b"\x1c\x02\x50" + struct.pack(">H", len(C["IPTC"])) + C["IPTC"]  # 2:80 By-line
    irb = b"8BIM" + struct.pack(">H", 0x0404) + b"\x00\x00" + struct.pack(">I", len(iptc)) + iptc + b"\x00" * (len(iptc) % 2)
    icc = srgb_icc()
    segs = (jpeg_seg(0xE1, exif) + jpeg_seg(0xE1, b"http://ns.adobe.com/xap/1.0/\x00" + xmp_packet(C["XMP"]))
            + jpeg_seg(0xE2, b"ICC_PROFILE\x00\x01\x01" + icc) + jpeg_seg(0xED, b"Photoshop 3.0\x00" + irb))
    camera = after_app0(jpeg(up), segs)
    files = {"meta_camera.jpg": (camera, "FEAT-018: EXIF (IFD0, Exif, GPS at 0/1, IFD1 thumbnail), XMP, ICC, IPTC; one canary per field")}

    mpf = b"MPF\x00" + tiff([([(0xB000, UNDEFINED, 4, b"0100"), (0xB001, LONG, 1, struct.pack(">I", 1)),
                              (0xB002, UNDEFINED, 16, struct.pack(">IIIHH", 0x030000, 0, 0, 0, 0))], None)])
    trailer = after_app0(camera, jpeg_seg(0xE2, mpf)) + jpeg(thumb_im) + b"\x00" + C["TRAILER"]
    files["meta_trailer.jpg"] = (trailer, "FEAT-018: meta_camera plus APP2 MPF stub, then a second JPEG and a canary after EOI (motion-photo stand-in)")

    info = PngImagePlugin.PngInfo()
    info.add_text("Comment", CANARIES["PNG_TEXT"])
    info.add_text("Description", CANARIES["PNG_ZTXT"], zip=True)
    info.add_itxt("XML:com.adobe.xmp", xmp_packet(C["PNG_ITXT"]).decode("ascii"))
    png_exif = b"Exif\x00\x00" + tiff([([e(0x010F, asc(C["PNG_EXIF_MAKE"])), e(0x0132, asc(C["CAPTURE_TIME"]))], None)])
    raw = png(up, pnginfo=info, exif=png_exif, icc_profile=icc)
    time_chunk = png_chunk(b"tIME", struct.pack(">HBBBBB", 1901, 2, 3, 4, 5, 6))
    files["meta_text.png"] = (raw[:33] + time_chunk + raw[33:], "FEAT-018: PNG with tEXt, zTXt, iTXt (XMP), eXIf, iCCP, tIME; one canary per chunk")

    note = "Exif and XMP"
    try:
        heif = heic(up, exif=exif, xmp=xmp_packet(C["XMP"]))
    except (TypeError, ValueError):
        heif, note = heic(up, exif=exif), "Exif only (pillow-heif rejected xmp=; XMP-in-HEIC row N/A)"
        META_EXPECT["meta_camera.heic"].remove("XMP")
    files["meta_camera.heic"] = (heif, f"FEAT-018: HEIC with the meta_camera {note}")
    return files


def meta_self_check(files):
    """Every canary present in its fixture; Pillow (pillow-heif for HEIC) reads each back."""
    for name, ids in META_EXPECT.items():
        data = files[name][0]
        if name.endswith(".heic"):
            im = pillow_heif.open_heif(io.BytesIO(data)).to_pillow()
        else:
            im = Image.open(io.BytesIO(data))
            im.load()
        assert im.size == (120, 80), f"{name} size"
        for k in ids:
            found = C[k] in data or (k == "PNG_ZTXT" and im.text.get("Description") == CANARIES[k])
            assert found, f"{name} lacks canary {k}"


def small_set():
    files = {}  # name -> (bytes, purpose)
    up = arrow_pattern()
    files.update(meta_set(up))

    # Orientation 1–8: JPEG with EXIF; HEIC three ways.
    for n in range(1, 9):
        raw = up if n == 1 else up.transpose(RAW_FROM_UPRIGHT[n])
        files[f"orient_{n}_exif.jpg"] = (jpeg(raw, exif=exif_bytes(n)), f"EXIF orientation {n}; shows upright arrow, red top-left")
        if n == 1:
            files["orient_1.heic"] = (heic(raw), "HEIC, no transform")
            continue
        both = heic(raw, exif=exif_bytes(n))  # libheif writes irot/imir and keeps EXIF n
        files[f"orient_{n}_irot_and_exif.heic"] = (both, f"HEIC orientation {n} as irot/imir plus matching EXIF (phone style)")
        files[f"orient_{n}_irot_only.heic"] = (patch_exif_orientation(both, n, 1), f"HEIC orientation {n} as irot/imir only (EXIF says 1)")
        plain = heic(raw, exif=exif_bytes(1))
        files[f"orient_{n}_exif_only.heic"] = (patch_exif_orientation(plain, 1, n), f"HEIC orientation {n} in EXIF only (no irot/imir)")
    for n, label in ((0, "0 (invalid)"), (9, "9 (invalid)")):
        files[f"orient_{n}_exif.jpg"] = (jpeg(up, exif=exif_bytes(n)), f"EXIF orientation {label}; treat as 1")
    files["orient_missing.jpg"] = (jpeg(up), "No EXIF at all; upright")

    # Alpha, depth, colour.
    rgba = up.convert("RGBA")
    a = Image.linear_gradient("L").resize(up.size)
    partial = rgba.copy(); partial.putalpha(a)
    files["alpha_partial.png"] = (png(partial), "PNG with partial alpha (gradient)")
    files["alpha_opaque.png"] = (png(rgba), "PNG with an alpha channel, every pixel opaque")
    g16 = Image.linear_gradient("L").resize((256, 64)).convert("I").point(lambda v: v * 257).convert("I;16")
    files["depth16.png"] = (png(g16), "16-bit grayscale PNG")
    files["gray.png"] = (png(up.convert("L")), "8-bit grayscale PNG")
    files["display_p3.png"] = (p3_png(up), "PNG tagged Display P3 (cHRM/gAMA)")
    files["cmyk.jpg"] = (jpeg(up.convert("CMYK")), "CMYK JPEG (Adobe marker)")

    # Animation.
    frames = [up, up.transpose(T.ROTATE_180), up.transpose(T.FLIP_LEFT_RIGHT)]
    b = io.BytesIO(); frames[0].save(b, format="WEBP", save_all=True, append_images=frames[1:], duration=200, loop=0, lossless=True)
    files["animated.webp"] = (b.getvalue(), "Animated WebP, 3 frames; first frame upright")
    b = io.BytesIO(); frames[0].save(b, format="GIF", save_all=True, append_images=frames[1:], duration=200, loop=0)
    files["animated.gif"] = (b.getvalue(), "Animated GIF, 3 frames; first frame upright")

    # 10-bit HEIC (16-bit source, saved as 10-bit).
    pillow_heif.options.SAVE_HDR_TO_12_BIT = False
    hdr = pillow_heif.from_bytes(mode="RGB;16", size=up.size, data=b"".join(
        struct.pack("<HHH", r * 257, g * 257, bb * 257) for r, g, bb in up.getdata()))
    b = io.BytesIO(); hdr.save(b, format="HEIF", quality=90)
    files["depth10.heic"] = (b.getvalue(), "10-bit HEIC")

    # Broken input.
    good = jpeg(up)
    files["truncated.jpg"] = (good[: len(good) // 2], "JPEG cut in half")
    p = bytearray(png(up)); i = p.find(b"IDAT"); p[i + 10:i + 30] = bytes(20)
    files["corrupt.png"] = (bytes(p), "PNG with zeroed IDAT bytes (bad CRC and data)")
    files["zero_bytes.jpg"] = (b"", "Empty file named .jpg (0 bytes)")
    files["not_an_image.jpg"] = (b"This is a plain text file named .jpg, not an image.\n", "Text file with a .jpg name")
    files["claims_200000001px.png"] = (png_header_only(66666667, 3), "PNG header claiming 66,666,667 x 3 = 200,000,001 px, no pixel data")
    # FEAT-001-T15 (AC-3.5): a video reaching the app, and a 250 MP image.
    files["claims_250mp.png"] = (png_header_only(20000, 12500), "PNG header claiming 20,000 x 12,500 = 250 MP, no pixel data (FEAT-001-T15)")
    files["video_ftyp_only.mp4"] = (struct.pack(">I", 24) + b"ftypisom" + struct.pack(">I", 512) + b"isomiso2",
                                    "MP4 with only an ftyp box (brand isom), no media (FEAT-001-T15)")

    # Sizes and charts.
    for w, h in ((1, 1), (7, 7), (200, 200), (1000, 100)):
        files[f"size_{w}x{h}.png"] = (png(arrow_pattern().resize((w, h), Image.NEAREST)), f"{w}x{h} pattern")
    files["chart_diagonal.png"] = (png(diagonal_chart()), "Diagonal-line chart (aliasing check)")
    files["chart_zone_plate.png"] = (png(zone_plate()), "Zone plate (resampling check)")
    files["strip_strokes.png"] = (png(stroke_strip()), "Thin-stroke strip, signature-like, synthetic")
    return files


def self_check(files):
    """Each orientation fixture must display upright in Pillow's own reader."""
    up = arrow_pattern()
    for name, (data, _) in files.items():
        if name.startswith("orient_") and name.endswith(".jpg") and name[7] in "12345678":
            shown = ImageOps.exif_transpose(Image.open(io.BytesIO(data)))
            assert same(shown, up), f"{name} is not upright"
        if name.endswith(("_irot_and_exif.heic", "_irot_only.heic")) or name == "orient_1.heic":
            shown = pillow_heif.open_heif(io.BytesIO(data)).to_pillow()  # libheif applies irot/imir
            assert same(shown, up), f"{name} is not upright"
        if name.endswith("_exif_only.heic"):
            n = int(name.split("_")[1])
            shown = pillow_heif.open_heif(io.BytesIO(data)).to_pillow().transpose(TO_DISPLAY[n])
            assert same(shown, up), f"{name} EXIF orientation does not make it upright"


def write_small():
    files = small_set()
    self_check(files)
    meta_self_check(files)
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.iterdir():
        if old.name != "MANIFEST.md":
            old.unlink()
    rows = []
    for name in sorted(files):
        data, purpose = files[name]
        (OUT / name).write_bytes(data)
        rows.append(f"| `{name}` | {purpose} | {len(data)} | `{hashlib.sha256(data).hexdigest()}` |")
    gen = (f"Python {sys.version.split()[0]}, Pillow {PIL.__version__}, pillow-heif {pillow_heif.__version__} "
           f"(libheif {pillow_heif.libheif_version()}, {pillow_heif.libheif_info()['HEIF']})")
    (OUT / "MANIFEST.md").write_text(
        "# Crop fixtures (FEAT-002-T02)\n\n"
        "Synthetic, pattern-only images for the decoder, orientation and crop tests. No real photos,\n"
        "faces or signatures. Regenerate with `tool/gen_crop_fixtures.py` (setup in its header).\n\n"
        f"Generator: {gen}.\n\n"
        "Orientation convention: every `orient_*` file displays the same upright pattern (red quadrant\n"
        "top-left, white arrow pointing up, black dot top-left) once its orientation is applied.\n\n"
        "Byte-stable: two runs give identical files (checked 2026-11-21).\n\n"
        "Large set (not committed): `tool/gen_crop_fixtures.py --large <dir> [--mp 12,50,100,200]` writes a\n"
        "diagonal-line chart at each size as baseline JPEG, progressive JPEG, PNG, WebP (when no side\n"
        "exceeds 16,383 px) and HEIC; then `adb push <dir> /sdcard/Download/exactsize_large/`. No network\n"
        "is used. 12 MP takes about 10 s and 50 MP about 1 min on the dev PC.\n\n"
        "| File | Purpose | Bytes | SHA-256 |\n|---|---|---|---|\n" + "\n".join(rows) + "\n",
        encoding="utf-8", newline="\n")
    print(f"wrote {len(files)} fixtures to {OUT}")


def write_large(out_dir: Path, mps):
    """12/50/100/200 MP in baseline JPEG, progressive JPEG, PNG, WebP (≤ 16383 px a side) and HEIC."""
    out_dir.mkdir(parents=True, exist_ok=True)
    for mp in mps:
        w = int(math.sqrt(mp * 1e6 * 4 / 3)); h = int(mp * 1e6 / w)
        im = diagonal_chart(w, h)  # cheap to draw at any size, compresses well
        stem = f"large_{mp}mp_{w}x{h}"
        im.save(out_dir / f"{stem}_baseline.jpg", quality=90)
        im.save(out_dir / f"{stem}_progressive.jpg", quality=90, progressive=True)
        im.save(out_dir / f"{stem}.png", compress_level=6)
        if max(w, h) <= 16383:
            im.save(out_dir / f"{stem}.webp", quality=80)
        pillow_heif.from_pillow(im).save(out_dir / f"{stem}.heic", quality=80)
        print(f"wrote {stem}.*")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--large", type=Path, help="write the large set here instead of the small set")
    ap.add_argument("--mp", default="12,50,100,200", help="megapixel sizes for --large")
    args = ap.parse_args()
    if args.large:
        write_large(args.large, [int(v) for v in args.mp.split(",")])
    else:
        write_small()
