# OpenMac hardware track

Sources for real x86_64 hardware bring-up, targeting the Acer Aspire A315-24P
(Ryzen 3 7320U, Radeon 610M, MediaTek MT7902) while remaining usable on generic
x86_64 machines and QEMU.

| Directory | Purpose |
| --- | --- |
| `mt7902/` | MediaTek MT7902 Wi-Fi/BT driver core, IOKit binding, firmware fetch/verify |
| `graphics/` | Radeon 610M PCI match, display-path classifier, damage-tracked compositor |
| `input/` | Recovered Acer touchpad gesture host tests |
| `boot/` | GPT image inspector, synthetic test image, ISO wrapper |
| `probe/` | Host Linux and PureDarwin guest hardware probes |
| `platform/` | Acer A315-24P PCI/USB ID table from public hardware probes |

Host tests:

```sh
bash hardware/run-host-tests.sh
```

Firmware blobs and PureDarwin disk images are **not** in this repository.
See [INSTALL-ACER.md](INSTALL-ACER.md).
