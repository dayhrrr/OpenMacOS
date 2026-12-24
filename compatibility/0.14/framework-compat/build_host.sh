#!/usr/bin/env bash
# Host (Linux) compile + unit tests for the portable compatibility engines.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/host
CFLAGS="-std=c11 -O2 -Wall -Wextra -Iinclude -D_DEFAULT_SOURCE"
SRCS=(src/*.c)
OBJS=()
for s in src/*.c; do
  o="build/host/$(basename "$s" .c).o"
  gcc $CFLAGS -c "$s" -o "$o"
  OBJS+=("$o")
done
gcc $CFLAGS tests/test_all.c "${OBJS[@]}" -o build/host/test_all -lm -lz
./build/host/test_all

# GNUstep Foundation smoke tests
OBJCFLAGS="$(gnustep-config --objc-flags) -Iinclude -I/usr/lib/gcc/x86_64-linux-gnu/13/include"
gcc $OBJCFLAGS -c objc/OMWCompatTests.m -o build/host/OMWCompatTests.o
gcc build/host/OMWCompatTests.o "${OBJS[@]}" $(gnustep-config --base-libs) -lm -lz -o build/host/OMWCompatTests
./build/host/OMWCompatTests
echo "host tests ok"
