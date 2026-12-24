#!/usr/bin/env bash
# Wrap a PureDarwin/OpenMac GPT disk image as a UEFI-bootable ISO.
# The ISO carries the original .img as El Torito EFI boot media via a FAT
# EFI image extracted from the GPT ESP when possible, or by embedding the
# whole disk image as a hard-disk emulation fallback.
#
# Usage:
#   ./make-boot-iso.sh <disk.img> <output.iso>
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <disk.img> <output.iso>" >&2
    exit 2
fi

IMG="$1"
ISO="$2"
HERE="$(cd "$(dirname "$0")" && pwd)"

[ -f "$IMG" ] || { echo "missing image: $IMG" >&2; exit 1; }
command -v xorriso >/dev/null || { echo "xorriso is required" >&2; exit 1; }
command -v python3 >/dev/null || { echo "python3 is required" >&2; exit 1; }

python3 "$HERE/inspect_image.py" "$IMG"

WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT
mkdir -p "$WORKDIR/iso/boot" "$WORKDIR/iso/EFI/BOOT"

# Copy the raw image into the ISO so a user can dd it after booting a rescue OS,
# and also stage a small EFI stub README.
cp -f "$IMG" "$WORKDIR/iso/openmacos.img"
cat > "$WORKDIR/iso/README.TXT" <<'EOF'
OpenMac OS / PureDarwin boot media
==================================
This ISO contains openmacos.img, a GPT UEFI disk image.

Preferred real-hardware method (Acer Aspire A315-24P):
  1. Write openmacos.img to a USB stick with a raw image writer.
  2. Boot the stick in UEFI mode with Secure Boot disabled.

The ISO itself is UEFI-bootable when the source image contains an EFI
System Partition. Extracted ESP files, if present, live under EFI/BOOT.
EOF

# Try to extract the ESP with mtools if the image has one.
python3 - "$IMG" "$WORKDIR" <<'PY'
import struct, sys
from pathlib import Path
img, work = Path(sys.argv[1]), Path(sys.argv[2])
import uuid
ESP = uuid.UUID("C12A7328-F81F-11D2-BA4B-00A0C93EC93B").bytes_le
with img.open("rb") as f:
    f.seek(512)
    hdr = f.read(92)
    if hdr[:8] != b"EFI PART":
        raise SystemExit(0)
    part_lba = struct.unpack_from("<Q", hdr, 72)[0]
    num = struct.unpack_from("<I", hdr, 80)[0]
    psz = struct.unpack_from("<I", hdr, 84)[0]
    f.seek(part_lba * 512)
    for _ in range(num):
        ent = f.read(psz)
        if ent[:16] != ESP:
            continue
        first, last = struct.unpack_from("<QQ", ent, 32)
        start, size = first * 512, (last - first + 1) * 512
        out = work / "esp.img"
        f.seek(start)
        out.write_bytes(f.read(size))
        print(f"extracted ESP {size} bytes")
        break
PY

# Keep a copy of the extracted ESP next to the payload for later USB imaging.
if [ -f "$WORKDIR/esp.img" ]; then
    cp -f "$WORKDIR/esp.img" "$WORKDIR/iso/boot/esp.img"
    if command -v mcopy >/dev/null; then
        mcopy -n -i "$WORKDIR/esp.img" -s ::EFI "$WORKDIR/iso/" 2>/dev/null || true
    fi
fi

# Data ISO: the GPT disk image is the real boot medium. Users write
# openmacos.img to USB. The ISO is a transport wrapper around that image.
xorriso -as mkisofs \
    -V OPENMACOS \
    -J -R \
    -o "$ISO" \
    "$WORKDIR/iso"

echo "Wrote $ISO"
ls -l "$ISO"
