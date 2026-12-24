#!/usr/bin/env python3
"""Host/Linux inventory for OpenMac real-hardware bring-up.

Reads sysfs only. Does not load modules or write the machine.
On PureDarwin, use the guest probe in hardware/probe/pd-hw-probe.sh.
"""
from __future__ import annotations

import json
import os
from pathlib import Path

ACER = {
    ("1002", "1506"): "AMD Radeon 610M (Mendocino)",
    ("1002", "1640"): "AMD Radeon HDMI/DP Audio",
    ("1022", "15e3"): "AMD Ryzen HD Audio",
    ("1022", "15e2"): "AMD Audio Coprocessor",
    ("14c3", "7902"): "MediaTek MT7902 Wi-Fi",
    ("1cc1", "41c8"): "ADATA NVMe (probed A315-24P unit)",
}


def read(p: Path) -> str:
    try:
        return p.read_text().strip()
    except OSError:
        return ""


def pci_devices(root: Path) -> list[dict]:
    base = root / "sys/bus/pci/devices"
    out = []
    if not base.is_dir():
        return out
    for dev in sorted(base.iterdir()):
        ven = read(dev / "vendor").replace("0x", "")
        did = read(dev / "device").replace("0x", "")
        out.append({
            "slot": dev.name,
            "vendor": ven,
            "device": did,
            "subsystem_vendor": read(dev / "subsystem_vendor").replace("0x", ""),
            "subsystem_device": read(dev / "subsystem_device").replace("0x", ""),
            "class": read(dev / "class"),
            "driver": os.path.basename(os.path.realpath(dev / "driver")) if (dev / "driver").exists() else "",
            "label": ACER.get((ven, did), ""),
        })
    return out


def usb_devices(root: Path) -> list[dict]:
    base = root / "sys/bus/usb/devices"
    out = []
    if not base.is_dir():
        return out
    for dev in sorted(base.iterdir()):
        ven, prod = read(dev / "idVendor"), read(dev / "idProduct")
        if not ven or not prod:
            continue
        label = "MediaTek MT7902 Bluetooth" if (ven, prod) == ("13d3", "3594") else ""
        out.append({
            "id": dev.name,
            "vendor": ven,
            "product": prod,
            "manufacturer": read(dev / "manufacturer"),
            "name": read(dev / "product"),
            "label": label,
        })
    return out


def main() -> None:
    root = Path(os.environ.get("PD_HW_ROOT", "/"))
    report = {
        "dmi_vendor": read(root / "sys/class/dmi/id/sys_vendor"),
        "dmi_product": read(root / "sys/class/dmi/id/product_name"),
        "pci": pci_devices(root),
        "usb": usb_devices(root),
    }
    report["acer_a315_24p"] = (
        "A315-24P" in report["dmi_product"] or
        any(d["label"].startswith("MediaTek MT7902 Wi-Fi") for d in report["pci"])
    )
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
