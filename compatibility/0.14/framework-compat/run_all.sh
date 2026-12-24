#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python3 tools/compat_db.py --seed
python3 tools/run_regression.py
python3 tools/compat_db.py --stats
