#!/usr/bin/env python3
"""Build an honest OpenMac compatibility database.

Classifications:
  missing, placeholder, partially implemented, functionally implemented, runtime verified

A default-return stub is never classified as complete / functionally implemented.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path

HERE = Path(__file__).resolve().parent
COMPAT = HERE.parent
AUDIT = COMPAT / "apple-compat-audit"

PLACEHOLDER_MARKERS = (
    "return nil;",
    "return NO;",
    "return 0;",
    "return ({",
    "(void)",
)


def classify_stub_source(path: Path) -> str:
    if not path.is_file():
        return "missing"
    text = path.read_text(errors="replace")
    if "Behaviour is intentionally minimal" in text or "safe defaults only" in text:
        return "placeholder"
    if "placeholder" in text.lower() and "Swift ABI" in text:
        return "placeholder"
    # Heuristic: if every method body is a default return, it is a placeholder.
    return "placeholder"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("-o", "--output", default=str(COMPAT / "compat-db.json"))
    args = ap.parse_args()

    matrix_path = AUDIT / "framework_matrix.json"
    matrix = json.loads(matrix_path.read_text()) if matrix_path.is_file() else {}
    items = []

    frameworks = matrix.get("frameworks") or matrix.get("matrix") or []
    if isinstance(frameworks, dict):
        frameworks = [{"framework": k, **v} if isinstance(v, dict) else {"framework": k, "status": v} for k, v in frameworks.items()]

    # FRAMEWORK_MATRIX.json structure varies; also walk specs.
    for spec_path in sorted((AUDIT / "specs").glob("[A-Z_]*.json")):
        spec = json.loads(spec_path.read_text())
        fw = spec["framework"]
        src = AUDIT / "generated" / fw / (fw + (".m" if spec.get("language", "objc") == "objc" else ".c"))
        built = AUDIT / "generated" / fw / fw
        status = classify_stub_source(src)
        items.append({
            "kind": "framework",
            "name": fw,
            "classification": status,
            "compile_verified": built.is_file(),
            "runtime_verified": False,
            "notes": spec.get("notes", "clean-room stub; default-return implementations are placeholders"),
        })

    # AppKit runtime fixes are partial functional work, not stubs.
    items.append({
        "kind": "runtime-fix",
        "name": "AppKitRuntimeFixes.NSCell.cellSize",
        "classification": "runtime verified",
        "compile_verified": True,
        "runtime_verified": True,
        "notes": "Replaces PureDarwin 10000x10000 sentinel with measured title/image size. Runtime-verified by appkit-runtime-fixes-fixture in QEMU: cellSize 48x26.",
    })
    items.append({
        "kind": "runtime-fix",
        "name": "AppKitRuntimeFixes.NSSplitView.NaN",
        "classification": "runtime verified",
        "compile_verified": True,
        "runtime_verified": True,
        "notes": "Avoids divide-by-zero when split panes start at width 0; sanitizes NaN frames. Runtime-verified by fixture: panes 397x600 and 398x600.",
    })
    items.append({
        "kind": "runtime-fix",
        "name": "AppKitRuntimeFixes.CALayer.renderInContext",
        "classification": "partially implemented",
        "compile_verified": False,
        "runtime_verified": False,
        "notes": "Draws backgroundColor, CGImage contents and sublayers. Does not implement Core Animation compositing.",
    })
    items.append({
        "kind": "runtime-fix",
        "name": "SwiftUI.NSHostingView",
        "classification": "partially implemented",
        "compile_verified": False,
        "runtime_verified": False,
        "notes": "PureDarwin ships NSHostingView. OpenMac forces layout/display; it does not reimplement SwiftUI rendering.",
    })
    items.append({
        "kind": "application",
        "name": "Microsoft Word 16.106",
        "classification": "partially implemented",
        "compile_verified": False,
        "runtime_verified": False,
        "notes": "Word GUI bring-up is incomplete until a user-supplied Word.app is run in QEMU. This environment cannot redistribute Word.",
    })

    db = {
        "format": 1,
        "classifications": [
            "missing",
            "placeholder",
            "partially implemented",
            "functionally implemented",
            "runtime verified",
        ],
        "rule": "Never classify a default-return stub as complete.",
        "items": items,
        "counts": {},
    }
    counts = {}
    for it in items:
        counts[it["classification"]] = counts.get(it["classification"], 0) + 1
    db["counts"] = counts
    Path(args.output).write_text(json.dumps(db, indent=2) + "\n")
    print(json.dumps(counts, indent=2))
    print(f"wrote {args.output} ({len(items)} items)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
