#!/usr/bin/env bash
# Compile every 0.14 missing-framework stub plus the real remaining-framework companion.
set -euo pipefail
cd "$(dirname "$0")"
SDK="${OPENMAC_SDK:-/workspace/openmacos-work/sdk}"
REPO="$(cd ../../.. && pwd)"
AVAIL="$REPO/compatibility/0.9/Source/Sources/availability-compat.h"
AUDIT="$REPO/compatibility/0.14/apple-compat-audit"
OUT=build/missing
mkdir -p "$OUT"
ok=0
fail=0
for spec in "$AUDIT"/specs/[A-Z_]*.json; do
  fw=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['framework'])" "$spec")
  lang=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1])).get('language','objc'))" "$spec")
  srcdir="$AUDIT/generated/$fw"
  src="$srcdir/$fw.m"
  [[ "$lang" == "c" ]] && src="$srcdir/$fw.c"
  [[ -f "$src" ]] || continue
  install=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['install_name'])" "$spec")
  obj="$OUT/$fw.o"
  if [[ "$lang" == "c" ]]; then
    clang-19 -target x86_64-apple-macos26.5 -O2 -fPIC -isysroot "$SDK" -include "$AVAIL" -D_DARWIN_C_SOURCE -c "$src" -o "$obj"
    ld64.lld-19 -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK" \
      -dylib -install_name "$install" "$obj" "$SDK/usr/lib/libSystem.B.dylib" -o "$OUT/$fw" || { echo "FAIL $fw"; fail=$((fail+1)); continue; }
  else
    clang-19 -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks -fobjc-arc -isysroot "$SDK" \
      -F "$SDK/System/Library/Frameworks" -include "$AVAIL" -D_DARWIN_C_SOURCE \
      -Wno-nullability-completeness -c "$src" -o "$obj"
    extra=()
    if python3 -c "import json,sys; s=json.load(open(sys.argv[1])); raise SystemExit(0 if 'AppKit' in s.get('link_frameworks',[]) else 1)" "$spec"; then
      extra+=(-framework AppKit)
    fi
    ld64.lld-19 -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK" \
      -dylib -install_name "$install" "$obj" "${extra[@]}" \
      "$SDK/usr/lib/libobjc.A.dylib" "$SDK/usr/lib/libFoundation.dylib" "$SDK/usr/lib/libSystem.B.dylib" \
      -o "$OUT/$fw" || { echo "FAIL $fw"; fail=$((fail+1)); continue; }
  fi
  echo "PASS $fw"
  ok=$((ok+1))
done
echo "$ok built, $fail failed"
[[ "$fail" -eq 0 ]]
