#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
SDK_DIR="${PUREDARWIN_SDK:-/workspace/openmacos-work/sdk}"
PD_SRC="${PUREDARWIN_SRC:-}"

echo "=== 1. Compiling & running portable MT7902 host unit tests ==="
gcc -std=c11 -Wall -Wextra -Werror -O2 -I"$DIR" \
    "$DIR/mt7902_hw.c" "$DIR/test_mt7902.c" -o "$DIR/test_mt7902"
"$DIR/test_mt7902"

echo ""
echo "=== 2. Checking PureDarwin x86_64 kext cross-compile prerequisites ==="
MISSING=0

if command -v clang++ >/dev/null 2>&1; then
    echo "  [OK] clang++ found: $(command -v clang++)"
else
    echo "  [MISSING] clang++ (with x86_64-apple-darwin target support) not installed on this box"
    MISSING=1
fi

if [ -d "$SDK_DIR/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit" ]; then
    echo "  [OK] Kernel.framework core IOKit headers found in $SDK_DIR"
else
    echo "  [MISSING] Kernel.framework core IOKit headers"
    MISSING=1
fi

PCI_HDR=""
NET_HDR=""
if [ -n "$PD_SRC" ] && [ -f "$PD_SRC/src/Kernel/Extensions/IOPCIFamily/include/IOKit/pci/IOPCIDevice.h" ]; then
    PCI_HDR="$PD_SRC/src/Kernel/Extensions/IOPCIFamily/include"
    echo "  [OK] IOPCIFamily headers found in $PCI_HDR"
else
    echo "  [MISSING] IOKit/pci/IOPCIDevice.h (lives in PureDarwin source tree: src/Kernel/Extensions/IOPCIFamily/include)"
    MISSING=1
fi

if [ -n "$PD_SRC" ] && [ -d "$PD_SRC/src/Kernel/Extensions/IONetworkingFamily" ]; then
    NET_HDR="$PD_SRC/src/Kernel/Extensions/IONetworkingFamily"
    echo "  [OK] IONetworkingFamily headers found in $NET_HDR"
else
    echo "  [MISSING] IOKit/network/IOEthernetController.h (lives in PureDarwin source tree: src/Kernel/Extensions/IONetworkingFamily)"
    MISSING=1
fi

if [ "$MISSING" -eq 0 ]; then
    echo "  All kext prerequisites present! Compiling PDMT7902 object..."
    clang++ -target x86_64-apple-darwin25.5.0 -mkernel -fno-builtin -fno-exceptions -fno-rtti \
        -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT \
        -I"$DIR" \
        -I"$SDK_DIR/System/Library/Frameworks/Kernel.framework/Versions/A/Headers" \
        -I"$PCI_HDR" -I"$NET_HDR" \
        -c "$DIR/PDMT7902Controller.cpp" -o "$DIR/PDMT7902Controller.o"
    echo "  [OK] Built $DIR/PDMT7902Controller.o"
else
    echo "  Skipping Darwin .kext link on this host (see missing prerequisites above)."
    echo "  To build the full Wi-Fi kext, use PureDarwin's Nix/CMake tree (commit 4edd63a) with fbsdkpi-port/."
fi
