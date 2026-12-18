#!/usr/bin/env python3
"""Replace the PNG payloads of an iconutil-built .icns with the (oxipng-optimized)
PNG files from its .iconset, byte-for-byte.

iconutil decodes and re-encodes every PNG it packs, which throws away lossless
recompression. This keeps iconutil's container, ARGB small sizes and 'info'
record, and swaps in the smaller PNGs.

Usage: repack_icns.py <file.icns> <dir.iconset>
"""
import os
import struct
import sys

TYPE_TO_FILE = {
    b"ic11": "icon_16x16@2x.png",
    b"ic12": "icon_32x32@2x.png",
    b"ic07": "icon_128x128.png",
    b"ic13": "icon_128x128@2x.png",
    b"ic08": "icon_256x256.png",
    b"ic14": "icon_256x256@2x.png",
    b"ic09": "icon_512x512.png",
    b"ic10": "icon_512x512@2x.png",
}
PNG_SIG = b"\x89PNG\r\n\x1a\n"


def main(icns_path, iconset_dir):
    data = open(icns_path, "rb").read()
    if data[:4] != b"icns":
        sys.exit(f"{icns_path}: not an icns file")
    out = []
    i = 8
    while i < len(data):
        typ, length = struct.unpack(">4sI", data[i:i + 8])
        payload = data[i + 8:i + length]
        name = TYPE_TO_FILE.get(typ)
        if name and payload.startswith(PNG_SIG):
            path = os.path.join(iconset_dir, name)
            if os.path.exists(path):
                png = open(path, "rb").read()
                if len(png) < len(payload):
                    payload = png
        out.append(typ + struct.pack(">I", len(payload) + 8) + payload)
        i += length
    body = b"".join(out)
    with open(icns_path, "wb") as f:
        f.write(b"icns" + struct.pack(">I", len(body) + 8) + body)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
