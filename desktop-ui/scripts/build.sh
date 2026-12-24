#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="${ROOT}/.build"
cmake -S "${ROOT}" -B "${BUILD}" -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_COMPILER="${CXX:-g++}"
cmake --build "${BUILD}" -j"$(nproc)"
ctest --test-dir "${BUILD}" --output-on-failure
mkdir -p "${ROOT}/preview"
"${BUILD}/openmacos-desktop" --headless --scene login --screenshot "${ROOT}/preview/login.png"
"${BUILD}/openmacos-desktop" --headless --scene desktop --screenshot "${ROOT}/preview/desktop.png"
"${BUILD}/openmacos-desktop" --headless --scene about --screenshot "${ROOT}/preview/about.png"
"${BUILD}/openmacos-desktop" --headless --scene control --screenshot "${ROOT}/preview/control-center.png"
"${BUILD}/openmacos-desktop" --headless --scene spotlight --screenshot "${ROOT}/preview/spotlight.png"
"${BUILD}/openmacos-desktop" --headless --scene notifications --screenshot "${ROOT}/preview/notifications.png"
"${BUILD}/openmacos-desktop" --headless --scene lock --screenshot "${ROOT}/preview/lock.png"
echo "OpenMacOS Liquid Glass desktop build and preview capture complete."
