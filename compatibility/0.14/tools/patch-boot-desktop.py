#!/usr/bin/env python3
import subprocess, sys, tempfile
from pathlib import Path

img = Path(sys.argv[1])
MIB = 1024 * 1024
with img.open("r+b") as f:
    efi = bytearray(f.read(61 * MIB))
    efi = efi.replace(b"gopconsole=1", b"serial=3    ")
    f.seek(0)
    f.write(efi)

with tempfile.TemporaryDirectory() as td:
    td = Path(td)
    root = td / "root.ext4"
    with img.open("rb") as f, root.open("wb") as r:
        f.seek(61 * MIB)
        r.write(f.read(1921 * MIB))
    env_p = td / "neuswc.env"
    env_p.write_text(
        'NEUSWC_ENV="DYLD_LIBRARY_PATH=/usr/lib/pd-i915-mesa ARGON_GFX=gles SWC_WAIT_HW_FB=0"\n'
        'NEUSWC_LOG=/dev/console\n'
    )
    subprocess.run(["/sbin/debugfs", "-w", "-R", "rm /etc/neuswc.env", str(root)], check=False, capture_output=True)
    subprocess.run(["/sbin/debugfs", "-w", "-R", f'write "{env_p}" /etc/neuswc.env', str(root)], check=True, capture_output=True)
    subprocess.run(["/sbin/debugfs", "-w", "-R", "rm /var/db/dslocal/nodes/Default/users.passwd", str(root)], check=False, capture_output=True)
    with img.open("r+b") as f, root.open("rb") as r:
        f.seek(61 * MIB)
        f.write(r.read())
print("Patched serial=3, SWC_WAIT_HW_FB=0, and autologin desktop!")
