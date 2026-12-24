#!/usr/bin/env bash
# Populate shim-include/ with links to PureDarwin's own IONetworkingFamily headers.
#
# Usage:
#   ./setup_shim_includes.sh <path-to-PureDarwin-source> [--copy] [--force]
#
#   <path-to-PureDarwin-source>  Root of a PureDarwin source checkout (the directory
#                                that contains src/Kernel/Extensions/IONetworkingFamily).
#                                May also be given via PUREDARWIN_SRC.
#   --copy                       Copy the headers instead of creating relative symlinks.
#   --force                      Replace existing files/links in shim-include/.
#
# The list of headers is read from SHIM_INCLUDES.txt next to this script.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST="$HERE/SHIM_INCLUDES.txt"
PD_SRC="${PUREDARWIN_SRC:-}"
MODE=link
FORCE=0

for arg in "$@"; do
  case "$arg" in
    --copy) MODE=copy ;;
    --force) FORCE=1 ;;
    -h|--help) sed -n '2,15p' "$0"; exit 0 ;;
    -*) echo "Unknown option: $arg" >&2; exit 2 ;;
    *) PD_SRC="$arg" ;;
  esac
done

if [ -z "$PD_SRC" ]; then
  echo "Usage: $0 <path-to-PureDarwin-source> [--copy] [--force]" >&2
  exit 2
fi
PD_SRC="$(cd "$PD_SRC" 2>/dev/null && pwd)" || { echo "PureDarwin source directory not found: $PD_SRC" >&2; exit 1; }
if [ ! -d "$PD_SRC/src/Kernel/Extensions/IONetworkingFamily" ]; then
  echo "Not a PureDarwin source tree (missing src/Kernel/Extensions/IONetworkingFamily): $PD_SRC" >&2
  exit 1
fi
[ -f "$MANIFEST" ] || { echo "Missing manifest: $MANIFEST" >&2; exit 1; }

ok=0; missing=0
while IFS= read -r line || [ -n "$line" ]; do
  case "$line" in ''|'#'*) continue ;; esac
  dst_rel="${line%% <- *}"
  src_rel="${line##* <- }"
  src="$PD_SRC/$src_rel"
  dst="$HERE/$dst_rel"
  if [ ! -f "$src" ]; then
    echo "  [MISSING] $src_rel (not found in $PD_SRC)" >&2
    missing=$((missing + 1))
    continue
  fi
  mkdir -p "$(dirname "$dst")"
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    if [ "$FORCE" -eq 1 ] || { [ -L "$dst" ] && [ ! -e "$dst" ]; }; then
      rm -f "$dst"
    else
      echo "  [KEEP] $dst_rel already exists (use --force to replace)"
      ok=$((ok + 1))
      continue
    fi
  fi
  if [ "$MODE" = copy ]; then
    cp "$src" "$dst"
  else
    ln -s "$(realpath --relative-to="$(dirname "$dst")" "$src")" "$dst"
  fi
  ok=$((ok + 1))
done < "$MANIFEST"

echo "shim-include: $ok header(s) ready, $missing missing."
[ "$missing" -eq 0 ]
