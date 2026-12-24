#!/usr/bin/env python3
"""Run host unit tests, optional Darwin stub rebuild, and ABI/symbol checks."""
from __future__ import annotations

import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import compat_db  # noqa: E402
from macho_inspect import inspect_path  # noqa: E402


def run(cmd, cwd=None):
    print("+", " ".join(cmd))
    return subprocess.run(cmd, cwd=cwd, text=True, capture_output=True)


def main() -> int:
    results = []
    host = run(["bash", os.path.join(ROOT, "build_host.sh")], cwd=ROOT)
    sys.stdout.write(host.stdout)
    sys.stderr.write(host.stderr)
    results.append({"name": "host_unit_tests", "ok": host.returncode == 0, "output": host.stdout[-2000:]})

    sdk = os.environ.get("OPENMAC_SDK", "/workspace/openmacos-work/sdk")
    darwin_ok = False
    darwin_out = ""
    if os.path.isdir(sdk) and os.path.isfile(os.path.join(sdk, "usr/lib/libSystem.B.dylib")):
        d = run(["bash", os.path.join(ROOT, "build_darwin.sh")], cwd=ROOT)
        sys.stdout.write(d.stdout)
        sys.stderr.write(d.stderr)
        darwin_ok = d.returncode == 0
        darwin_out = d.stdout[-4000:]
        results.append({"name": "darwin_macho_build", "ok": darwin_ok, "output": darwin_out})
        built = os.path.join(ROOT, "build", "darwin")
        if os.path.isdir(built):
            for fn in sorted(os.listdir(built)):
                path = os.path.join(built, fn)
                if not os.path.isfile(path):
                    continue
                try:
                    info = inspect_path(path)
                    results.append({
                        "name": f"abi:{fn}",
                        "ok": info["cputype"] == 0x01000007 and info["n_exported"] > 0,
                        "exports": info["n_exported"],
                        "install_name": info["install_name"],
                    })
                except Exception as exc:
                    results.append({"name": f"abi:{fn}", "ok": False, "error": str(exc)})
    else:
        results.append({"name": "darwin_macho_build", "ok": False, "skipped": True, "reason": "OPENMAC_SDK missing"})

    db = compat_db.load()
    db["tests"] = results
    compat_db.save(db)
    report = os.path.join(ROOT, "db", "regression.json")
    with open(report, "w") as fh:
        json.dump(results, fh, indent=2)
        fh.write("\n")
    failed = [r for r in results if not r.get("ok") and not r.get("skipped")]
    print(f"regression: {len(results) - len(failed)}/{len(results)} ok, report {report}")
    return 1 if failed or host.returncode else 0


if __name__ == "__main__":
    raise SystemExit(main())
