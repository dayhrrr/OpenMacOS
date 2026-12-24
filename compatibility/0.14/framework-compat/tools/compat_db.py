#!/usr/bin/env python3
"""Structured OpenMacOS compatibility database.

Status values (never mark a default-return stub as complete):
  missing, placeholder, partially implemented, functionally implemented, runtime verified
"""
from __future__ import annotations

import argparse
import json
import os
from datetime import datetime, timezone
from typing import Any

STATUSES = (
    "missing",
    "placeholder",
    "partially implemented",
    "functionally implemented",
    "runtime verified",
)

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DB_PATH = os.path.join(ROOT, "db", "compatibility.json")
AUDIT = os.path.normpath(os.path.join(ROOT, "..", "apple-compat-audit"))


def empty_db() -> dict[str, Any]:
    return {
        "schema_version": 1,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "status_legend": list(STATUSES),
        "frameworks": {},
        "symbols": {},
        "objc": {"classes": {}, "selectors": {}},
        "swift": {"modules": {}, "symbols": {}},
        "apps": {},
        "tests": [],
        "stats": {},
    }


def load(path: str = DB_PATH) -> dict[str, Any]:
    if not os.path.isfile(path):
        return empty_db()
    with open(path) as fh:
        return json.load(fh)


def save(db: dict[str, Any], path: str = DB_PATH) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    db["generated_at"] = datetime.now(timezone.utc).isoformat()
    db["stats"] = compute_stats(db)
    with open(path, "w") as fh:
        json.dump(db, fh, indent=2, sort_keys=False)
        fh.write("\n")


def compute_stats(db: dict[str, Any]) -> dict[str, Any]:
    counts = {s: 0 for s in STATUSES}
    for fw in db.get("frameworks", {}).values():
        st = fw.get("status", "missing")
        counts[st] = counts.get(st, 0) + 1
    return {
        "frameworks": len(db.get("frameworks", {})),
        "symbols": len(db.get("symbols", {})),
        "objc_classes": len(db.get("objc", {}).get("classes", {})),
        "swift_symbols": len(db.get("swift", {}).get("symbols", {})),
        "apps": len(db.get("apps", {})),
        "tests": len(db.get("tests", [])),
        "framework_status": counts,
    }


def seed_from_audit(db: dict[str, Any]) -> None:
    matrix_path = os.path.join(AUDIT, "framework_matrix.json")
    if os.path.isfile(matrix_path):
        matrix = json.load(open(matrix_path))
        rows = matrix.get("frameworks") or matrix.get("matrix") or matrix
        if isinstance(rows, dict) and "frameworks" not in matrix:
            # framework_matrix.json may be a list or dict keyed by name
            pass
        items = []
        if isinstance(rows, list):
            items = rows
        elif isinstance(rows, dict):
            for k, v in rows.items():
                if isinstance(v, dict):
                    rec = dict(v)
                    rec.setdefault("framework", k)
                    items.append(rec)
        for rec in items:
            name = rec.get("framework") or rec.get("name")
            if not name:
                continue
            status_raw = rec.get("status", "")
            if status_raw == "missing":
                status = "placeholder"
            elif "partial" in str(status_raw) or "shim" in str(status_raw):
                status = "partially implemented"
            elif "present" in str(status_raw) or "overlay" in str(status_raw):
                status = "partially implemented"
            else:
                status = "placeholder"
            db["frameworks"][name] = {
                "name": name,
                "audit_status": status_raw,
                "status": status,
                "tier": rec.get("tier"),
                "pd_exports": rec.get("pd_exports") or rec.get("exports"),
                "notes": rec.get("caveat") or rec.get("notes") or "",
                "affected_apps": [],
            }

    specs = os.path.join(AUDIT, "specs")
    if os.path.isdir(specs):
        for fn in os.listdir(specs):
            if not fn.endswith(".json") or fn.startswith("appkit_"):
                continue
            spec = json.load(open(os.path.join(specs, fn)))
            name = spec.get("framework")
            if not name:
                continue
            fw = db["frameworks"].setdefault(name, {"name": name, "status": "placeholder", "affected_apps": []})
            fw["status"] = "placeholder"
            fw["install_name"] = spec.get("install_name")
            classes = [c.get("name") for c in spec.get("classes", [])]
            fw["objc_classes"] = classes
            for c in spec.get("classes", []):
                db["objc"]["classes"][c["name"]] = {
                    "name": c["name"],
                    "framework": name,
                    "status": "placeholder",
                    "methods": [m.get("sel") for m in c.get("methods", [])],
                }
            for f in spec.get("functions", []):
                db["symbols"][f["name"]] = {
                    "name": f["name"],
                    "framework": name,
                    "kind": "c",
                    "status": "placeholder",
                }
            for k in spec.get("constants", []):
                db["symbols"][k["name"]] = {
                    "name": k["name"],
                    "framework": name,
                    "kind": "constant",
                    "status": "placeholder",
                }

    summary = os.path.join(AUDIT, "inventory", "app_imports_summary.json")
    if os.path.isfile(summary):
        info = json.load(open(summary))
        db["apps"]["word-chrome-ghostty-corpus"] = {
            "binaries": info.get("binaries"),
            "distinct_imported_symbols": info.get("distinct_imported_symbols"),
            "swift_imports_by_module": info.get("swift_imports_by_module", {}),
        }
        for mod, n in (info.get("swift_imports_by_module") or {}).items():
            db["swift"]["modules"][mod] = {
                "name": mod,
                "imported_symbols": n,
                "status": "placeholder" if mod in ("SwiftUI", "SwiftUICore", "Combine", "Observation") else "partially implemented",
            }
        for mod, syms in (info.get("swift_modules_of_interest") or {}).items():
            for s in syms:
                db["swift"]["symbols"][s] = {"name": s, "module": mod, "status": "placeholder"}


def mark_functional(db: dict[str, Any], framework: str, status: str, notes: str = "") -> None:
    if status not in STATUSES:
        raise ValueError(status)
    fw = db["frameworks"].setdefault(framework, {"name": framework, "affected_apps": []})
    fw["status"] = status
    if notes:
        fw["implementation_notes"] = notes


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", action="store_true")
    ap.add_argument("--stats", action="store_true")
    args = ap.parse_args()
    db = load()
    if args.seed or not db.get("frameworks"):
        db = empty_db()
        seed_from_audit(db)
        save(db)
    if args.stats:
        print(json.dumps(compute_stats(load()), indent=2))
    else:
        print(DB_PATH)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
