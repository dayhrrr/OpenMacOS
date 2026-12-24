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
gcc -std=c11 -O2 -Wall -Wextra -Itranslate -c translate/dyld_bind.c -o build/host/dyld_bind.o
gcc -std=c11 -O2 -Wall -Wextra -Itranslate translate/omw-run.c \
  build/host/macho_load.o build/host/a64_cpu.o build/host/a64_to_x64.o build/host/dyld_bind.o -o build/host/omw-run
gcc -std=c11 -O2 -Wall -Wextra -Itranslate tests/test_translate.c \
  build/host/macho_load.o build/host/a64_cpu.o build/host/a64_to_x64.o build/host/dyld_bind.o -o build/host/test_translate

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
cat > build/a64/more.c <<'EOF'
int helper(int x) { return x * 3 + 1; }
int main(void) {
  int a[4] = {1,2,3,4};
  int s = 0;
  for (int i = 0; i < 4; i++) s += helper(a[i]);
  return s;
}
EOF
cat > build/a64/isa.c <<'EOF'
volatile int threshold = 3;
static int sel(int x) { return x > threshold ? x * 2 : x + 7; }
int main(void) {
  int s = 0;
  for (int i = 0; i < 8; i++) s += sel(i);
  unsigned u = 0xF0F0u;
  u = (u >> 4) | ((u & 0xFu) << 12);
  double d = 1.5;
  for (int i = 0; i < 4; i++) d = d * 2.0 + 0.5;
  return s + (int)d + (int)(u & 0xFF);
}
EOF
cat > build/a64/heap.c <<'EOF'
extern void *malloc(unsigned long);
extern void *memcpy(void *, const void *, unsigned long);
int main(void) {
  char *p = malloc(8);
  memcpy(p, "abcd", 5);
  return p[0] + p[3];
}
EOF
clang-19 -target arm64-apple-macos26.5 -O0 -fno-stack-protector -c build/a64/more.c -o build/a64/more.o
clang-19 -target arm64-apple-macos26.5 -O2 -fno-stack-protector -ffreestanding -c build/a64/isa.c -o build/a64/isa.o
clang-19 -target arm64-apple-macos26.5 -O0 -fno-stack-protector -ffreestanding -c build/a64/heap.c -o build/a64/heap.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main -o build/a64/ret42 build/a64/ret42.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main -o build/a64/hello build/a64/hello.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main -o build/a64/sum build/a64/sum.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main -o build/a64/more build/a64/more.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main -o build/a64/isa build/a64/isa.o
# dyld-linked ARM64 binary that needs chained fixups + libSystem
clang-19 -target arm64-apple-macos26.5 -O2 -fPIC -ffreestanding -c translate/libsystem_arm64.c -o build/a64/libsystem_arm64.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -dylib -install_name /usr/lib/libSystem.B.dylib \
  build/a64/libsystem_arm64.o -o build/a64/libSystem.B.dylib
clang-19 -target arm64-apple-macos26.5 -O0 -c build/a64/more.c -o build/a64/more_dyld.o
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main \
  build/a64/more_dyld.o build/a64/libSystem.B.dylib -o build/a64/more_dyld
ld64.lld-19 -arch arm64 -platform_version macos 26.5 26.5 -e _main \
  build/a64/heap.o build/a64/libSystem.B.dylib -o build/a64/heap
set +e
./build/host/omw-run build/a64/more_dyld | tee /tmp/omw-dyld.out
dyld_rc=${PIPESTATUS[0]}
set -e
grep -q 'exit=34' /tmp/omw-dyld.out
[[ "$dyld_rc" -eq 34 ]]
./build/host/test_translate build/a64/ret42 build/a64/hello build/a64/sum
./build/host/omw-run build/a64/hello
set +e
./build/host/omw-run build/a64/sum | tee /tmp/omw-sum.out
sum_rc=${PIPESTATUS[0]}
./build/host/omw-run build/a64/more | tee /tmp/omw-more.out
more_rc=${PIPESTATUS[0]}
set -e
grep -q 'exit=55' /tmp/omw-sum.out
[[ "$sum_rc" -eq 55 ]]
grep -q 'exit=34' /tmp/omw-more.out
[[ "$more_rc" -eq 34 ]]
set +e
./build/host/omw-run build/a64/isa | tee /tmp/omw-isa.out
isa_rc=${PIPESTATUS[0]}
./build/host/omw-run build/a64/heap | tee /tmp/omw-heap.out
heap_rc=${PIPESTATUS[0]}
set -e
grep -q 'exit=124' /tmp/omw-isa.out
[[ "$isa_rc" -eq 124 ]]
grep -q 'exit=197' /tmp/omw-heap.out
[[ "$heap_rc" -eq 197 ]]

# Swift ABI exports for the 1,979 imported SwiftUI symbols
python3 tools/gen_swift_abi.py \
  --summary ../apple-compat-audit/inventory/app_imports_summary.json \
  --out-dir build/swift-abi \
  --sdk "${OPENMAC_SDK:-/workspace/openmacos-work/sdk}"
llvm-nm-19 -gU build/swift-abi/SwiftUI | wc -l

echo "host tests ok"
