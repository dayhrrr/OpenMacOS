# OpenMacOS Liquid Glass Desktop UI

This directory is the OpenMacOS desktop shell. It is independent of the Word AppKit runtime fixes, MT7902/hardware work, and the Apple compatibility audit.

The shell is built with [UiUi](https://github.com/ktiays/UiUi) (MIT), a UIKit-style C++20 UI framework. UiUi uses [IPR](https://github.com/ktiays/IPR) for the layer tree. Desktop chrome uses the current Mac Liquid Glass material: UiUi `GlassEffect` Regular and Clear, plus `LiquidLensView` on the Dock and controls.

## What is here

- Official OpenMacOS Liquid Glass logo assets: PNG sizes 16–512 plus 1024, SVG, iconset, and `.icns`
- Logo placement on the menu bar, Dock, About panel, login screen, and lock screen
- Original OpenMacOS desktop layout from the GitHub VM screenshots: salmon wallpaper, light menu bar, classic Finder window, and original-style Dock icons, with Liquid Glass added to the chrome
- Dock with LiquidLens magnification, Control Center Display and Sound sliders, Notification Center, Spotlight, About, login, and lock scenes
- Spring pop-out for Control Center and Notification Center, and pointer dragging for the glass sliders
- Linux host that renders the UiUi scene with IPR's WebGPU backend, plus an SDL2 window when a display is available
- CMake FetchContent of pinned UiUi and IPR commits, with MIT attribution

The desktop is drawn by the UiUi renderer: IPR builds the frame from the UiUi layer tree, and the WebGPU backend executes Liquid Glass, Liquid Lens, blur, and portals. Glass views leave the material unfilled so refraction, edge lighting, and the system Liquid Glass tint stay visible. On Linux that backend runs through Dawn and Vulkan, including Mesa lavapipe when no GPU is present.

## Build

Debian/Ubuntu packages:

```sh
sudo apt-get install -y g++ cmake python3 python3-pil libpng-dev libfreetype-dev libsdl2-dev libvulkan1 mesa-vulkan-drivers
```

```sh
python3 desktop-ui/scripts/generate_logo_assets.py --root desktop-ui
bash desktop-ui/scripts/build.sh
```

Manual configure:

```sh
cmake -S desktop-ui -B desktop-ui/.build -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER=g++
cmake --build desktop-ui/.build -j
ctest --test-dir desktop-ui/.build --output-on-failure
desktop-ui/.build/openmacos-desktop --headless --scene desktop --screenshot /tmp/openmacos-desktop.png
desktop-ui/.build/openmacos-desktop --demo --record-dir /tmp/openmacos-demo
```

Interactive preview, when a display is available:

```sh
desktop-ui/.build/openmacos-desktop
```

## Branding map

| Surface | Asset |
| --- | --- |
| Menu bar system button | `assets/logo/png/openmacos-32.png` / 256 source |
| Dock launcher and About badge | `assets/logo/png/openmacos-256.png` |
| About OpenMacOS | `assets/logo/png/openmacos-256.png` |
| Login, boot, and lock screens | `assets/logo/png/openmacos-256.png` |
| App icon / iconset | `assets/logo/icns/OpenMacOS.icns` |

See `assets/manifest.json` for the full asset list.

## License

OpenMacOS desktop UI code in this directory is part of the OpenMacOS project. UiUi and IPR remain under the MIT License; see `THIRD_PARTY_NOTICES.md`.
