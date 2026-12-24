#!/usr/bin/env bash
# Host (Linux) compile + unit tests for the portable compatibility engines.
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/host build/a64
CFLAGS="-std=c11 -O2 -Wall -Wextra -Iinclude -D_DEFAULT_SOURCE"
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

# ARM64 -> x86_64 translator
gcc -std=c11 -O2 -Wall -Wextra -Itranslate -c translate/macho_load.c -o build/host/macho_load.o
gcc -std=c11 -O2 -Wall -Wextra -Itranslate -c translate/a64_cpu.c -o build/host/a64_cpu.o
gcc -std=c11 -O2 -Wall -Wextra -Itranslate -c translate/a64_to_x64.c -o build/host/a64_to_x64.o
gcc -std=c11 -O2 -Wall -Wextra -Itranslate translate/omw-run.c \
  build/host/macho_load.o build/host/a64_cpu.o build/host/a64_to_x64.o -o build/host/omw-run
gcc -std=c11 -O2 -Wall -Wextra -Itranslate tests/test_translate.c \
  build/host/macho_load.o build/host/a64_cpu.o build/host/a64_to_x64.o -o build/host/test_translate

# Build ARM64 Darwin fixtures with the host clang cross target.
cat > build/a64/ret42.c <<'EOF'
int main(void) { return 42; }
EOF
cat > build/a64/hello.s <<'EOF'
.globl _main
.align 2
_main:
  mov x0, #1
  adr x1, msg
  mov x2, #12
  mov x16, #4
  svc #0x80
  mov x0, #0
  mov x16, #1
  svc #0x80
msg:
  .ascii "hello arm64\n"
EOF
clang-19 -target arm64-apple-macos26.5 -c build/a64/ret42.c -o build/a64/ret42.o
clang-19 -target arm64-apple-macos26.5 -c build/a64/hello.s -o build/a64/hello.o
cat > build/a64/sum.c <<'EOF'
int main(void) { int s = 0; for (int i = 1; i <= 10; i++) s += i; return s; }
EOF
clang-19 -target arm64-apple-macos26.5 -O0 -c build/a64/sum.c -o build/a64/sum.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main -o build/a64/ret42 build/a64/ret42.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main -o build/a64/hello build/a64/hello.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main -o build/a64/sum build/a64/sum.o
./build/host/test_translate build/a64/ret42 build/a64/hello
./build/host/omw-run build/a64/hello
set +e
./build/host/omw-run build/a64/sum | tee /tmp/omw-sum.out
sum_rc=${PIPESTATUS[0]}
set -e
grep -q 'exit=55' /tmp/omw-sum.out
[[ "$sum_rc" -eq 55 ]]
echo "host tests ok"
