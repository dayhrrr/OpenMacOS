#!/usr/bin/env bash
# Cross-compile real SQLite, libxml2, and the HTTP libcurl subset for PureDarwin.
set -euo pipefail
cd "$(dirname "$0")/.."
SDK="${OPENMAC_SDK:-/workspace/openmacos-work/sdk}"
OUT=build/darwin
OBJ=build/darwin-obj
THIRD="${OMW_THIRDPARTY:-/tmp/omw-third}"
mkdir -p "$OUT" "$OBJ" "$THIRD"

if [[ ! -f "$THIRD/sqlite-amalgamation-3490100/sqlite3.c" ]]; then
  curl -L --fail --retry 3 -o "$THIRD/sqlite.zip" https://www.sqlite.org/2025/sqlite-amalgamation-3490100.zip
  unzip -o "$THIRD/sqlite.zip" -d "$THIRD"
fi
if [[ ! -d "$THIRD/libxml2-2.13.5" ]]; then
  curl -L --fail --retry 3 -o "$THIRD/libxml2.tgz" https://download.gnome.org/sources/libxml2/2.13/libxml2-2.13.5.tar.xz
  tar xf "$THIRD/libxml2.tgz" -C "$THIRD"
fi

clang-19 -target x86_64-apple-macos10.13 -isysroot "$SDK" -O2 -fPIC \
  -DSQLITE_ENABLE_FTS3 -DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_FTS5 \
  -DSQLITE_ENABLE_RTREE -DSQLITE_ENABLE_COLUMN_METADATA \
  -DSQLITE_THREADSAFE=1 -DSQLITE_OMIT_LOAD_EXTENSION \
  -c "$THIRD/sqlite-amalgamation-3490100/sqlite3.c" -o "$OBJ/sqlite3.o"
python3 tools/unix2003_link.py --sdk "$SDK" --out "$OUT/libsqlite3.dylib" \
  --install-name /usr/lib/libsqlite3.dylib "$OBJ/sqlite3.o"

# Real libxml2: reuse a native config.h, then compile the library sources for Darwin.
if [[ ! -f "$THIRD/xml-native/config.h" ]]; then
  cmake -S "$THIRD/libxml2-2.13.5" -B "$THIRD/xml-native" \
    -DCMAKE_BUILD_TYPE=Release -DBUILD_SHARED_LIBS=OFF \
    -DLIBXML2_WITH_PYTHON=OFF -DLIBXML2_WITH_LZMA=OFF -DLIBXML2_WITH_ZLIB=ON \
    -DLIBXML2_WITH_HTTP=OFF -DLIBXML2_WITH_PROGRAMS=OFF -DLIBXML2_WITH_TESTS=OFF
  cmake --build "$THIRD/xml-native" -j"$(nproc)"
fi
XML="$THIRD/libxml2-2.13.5"
# Darwin SDK lacks Linux sys/random.h; keep the rest of the native config.
cp "$THIRD/xml-native/config.h" "$THIRD/xml-native/config.darwin.h"
sed -i 's/#define HAVE_SYS_RANDOM_H 1/\/* #undef HAVE_SYS_RANDOM_H *\//' "$THIRD/xml-native/config.darwin.h"
XMLINC=(-I"$THIRD/xml-native" -I"$THIRD/xml-native/libxml" -I"$XML/include" -I"$XML" -I"$SDK/usr/include/libkern")
XMLSRC=(
  buf.c catalog.c chvalid.c debugXML.c dict.c encoding.c entities.c error.c
  globals.c hash.c HTMLparser.c HTMLtree.c list.c nanohttp.c parser.c
  parserInternals.c pattern.c relaxng.c SAX2.c SAX.c threads.c tree.c
  uri.c valid.c xinclude.c xlink.c xmlIO.c xmlmemory.c xmlmodule.c
  xmlreader.c xmlregexp.c xmlsave.c xmlschemas.c xmlschemastypes.c
  xmlstring.c xmlunicode.c xmlwriter.c xpath.c xpointer.c c14n.c schematron.c
)
XML_OBJS=()
for s in "${XMLSRC[@]}"; do
  if [[ -f "$XML/$s" ]]; then
    o="$OBJ/xml_${s%.c}.o"
    clang-19 -target x86_64-apple-macos10.13 -isysroot "$SDK" -O2 -fPIC \
      -DHAVE_CONFIG_H -include "$THIRD/xml-native/config.darwin.h" "${XMLINC[@]}" -c "$XML/$s" -o "$o"
    XML_OBJS+=("$o")
  fi
done
python3 tools/unix2003_link.py --sdk "$SDK" --out "$OUT/libxml2.2.dylib" \
  --install-name /usr/lib/libxml2.2.dylib \
  --lib "$SDK/usr/lib/libiconv.dylib" --lib "$SDK/usr/lib/libz.dylib" \
  "${XML_OBJS[@]}"

clang-19 -target x86_64-apple-macos10.13 -isysroot "$SDK" -O2 -fPIC \
  -c darwin/libcurl_http.c -o "$OBJ/libcurl_http.o"
python3 tools/unix2003_link.py --sdk "$SDK" --out "$OUT/libcurl.4.dylib" \
  --install-name /usr/lib/libcurl.4.dylib "$OBJ/libcurl_http.o"

echo "posix dylibs:"
ls -l "$OUT"/libsqlite3.dylib "$OUT"/libxml2.2.dylib "$OUT"/libcurl.4.dylib
llvm-nm-19 -gU "$OUT/libsqlite3.dylib" | wc -l
llvm-nm-19 -gU "$OUT/libxml2.2.dylib" | wc -l
llvm-nm-19 -gU "$OUT/libcurl.4.dylib" | wc -l
