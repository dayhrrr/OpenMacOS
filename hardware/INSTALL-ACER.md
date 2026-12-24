# Boot OpenMac / PureDarwin on Acer Aspire A315-24P

This is the real-hardware procedure for the Track 5 sources. Nothing here has
been booted on a physical A315-24P in this session; treat it as the install
checklist, not a claim of verified laptop support.

## Hardware identity (public probe 64dddef2fa)

| Function | ID |
| --- | --- |
| CPU | AMD Ryzen 3 7320U (Mendocino), x86_64 |
| GPU | PCI `1002:1506` Radeon 610M, subsystem `1025:1654` |
| HDMI audio | PCI `1002:1640` |
| HD audio | PCI `1022:15e3`, typically Realtek ALC256 |
| Wi-Fi | PCI `14c3:7902` MT7902, subsystem `1a3b:5524` |
| Bluetooth | USB `13d3:3594` |
| Storage | NVMe (probed unit: ADATA `1cc1:41c8`) |
| Keyboard | PS/2 AT translated set 2 |
| Touchpad | ELAN0524 (`04F3:3215`) reported as PS/2 on that probe |
| Panel | AUO 1366x768 |

## What you need

- PureDarwin 2026.12 x86_64 image from the official PureDarwin release, verified
  against its `SHA256SUMS`. Do not use pirated macOS media.
- A spare USB stick or external SSD (the write destroys the selected drive).
- Firmware from upstream `linux-firmware` (not redistributed here):

```sh
bash hardware/mt7902/fetch-firmware.sh firmware/mediatek
MT7902_FW_DIR=firmware/mediatek bash hardware/mt7902/driver-src/build-mt7902.sh
```

## Write boot media

Preferred method: raw-write the GPT `.img` (same as the earlier Acer preview).

```sh
zstd -d puredarwin-full-2026.12.*.img.zst -o puredarwin-2026.12.img
python3 hardware/boot/inspect_image.py puredarwin-2026.12.img
# Confirm the destination disk first. This overwrites it.
sudo dd if=puredarwin-2026.12.img of=/dev/sdX bs=4M status=progress conv=fsync
```

Optional ISO wrapper (contains `openmacos.img` for transport):

```sh
bash hardware/boot/make-boot-iso.sh puredarwin-2026.12.img openmacos.iso
```

Write the ISO only if your firmware boots hybrid ISOs; otherwise extract
`openmacos.img` and `dd` that.

## Firmware settings

1. UEFI boot, **Secure Boot off**.
2. Prefer the USB/SSD as a one-time boot device.
3. Keep an external USB keyboard/mouse for the first boot.

## After boot

```sh
sh /path/to/pd-hw-probe.sh
pd-radio-check          # if the Acer preview tools are installed
```

Copy Wi-Fi/BT firmware to `/Library/Firmware/mediatek/` on the ext4 root.
The MT7902 kext still needs to be built inside PureDarwin's kernel tree and
tested on the laptop (`wifiutil scan`, WPA2 join, DHCP). Bluetooth firmware
upload for USB `13d3:3594` is not implemented yet.

## Graphics

PureDarwin already includes amdgpu and Mendocino firmware. First boot may use
the UEFI GOP framebuffer (`SWC_WAIT_HW_FB`). Hardware GL/Metal-on-Vulkan on
Radeon 610M still needs a physical test. QEMU uses `llvmpipe`.

`hardware/graphics/` classifies the path and provides a damage-tracked software
present used when GPU composition is unavailable.

## Input, audio, storage

- Keyboard: PS/2 / USB HID via existing PureDarwin IOHIDFamily.
- Touchpad: the probed A315-24P reports ELAN0524 as PS/2. The archived I2C HID
  patches remain experimental and were written against a different discovery
  path; confirm the actual bus on the machine before applying them.
- Audio: HDA (`1022:15e3` + ALC256) and HDMI (`1002:1640`) need a PureDarwin
  audio stack test on hardware.
- Storage: NVMe is the expected internal disk; install to an external SSD first.

## Honest status

Host unit tests cover the MT7902 core, firmware parsers, graphics compositor,
GPT/ISO tooling, and touchpad gesture math. Physical Acer boot, amdgpu
acceleration, MT7902 association, Bluetooth, audio, and touchpad on the laptop
remain unverified.
