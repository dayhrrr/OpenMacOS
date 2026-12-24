#!/usr/bin/env python3
"""
gen_framework_stub.py - clean-room macOS framework compatibility-stub generator.

Reads a declarative JSON API spec and emits compilable Objective-C / C source plus a
Makefile and build.sh that cross-compile an x86_64 Mach-O dylib with clang-19 and
ld64.lld-19 against the PureDarwin 2026.12 sysroot.

The generated code is written from the spec only (public API names, signatures and
documented default behaviour). It never reads, copies or disassembles Apple binaries.

Spec schema (JSON):
{
  "framework": "MapKit",
  "install_name": "/System/Library/Frameworks/MapKit.framework/Versions/A/MapKit",
  "current_version": "1.0.0", "compatibility_version": "1.0.0",
  "language": "objc" | "c",
  "imports": ["<MapKit/...>" optional extra headers],
  "link_frameworks": ["Foundation", "AppKit"],      # -framework args (sysroot frameworks)
  "link_dylibs": ["/usr/lib/libsqlite3.dylib"],     # absolute sysroot dylib paths
  "reexport": ["/System/Library/Frameworks/X.framework/Versions/A/X"],
  "allow_native_shadow": false,                      # must stay false for protected natives
  "functions": [
     {"name": "MKMapPointsPerMeterAtLatitude", "ret": "double",
      "args": [["double", "latitude"]], "body": "(void)latitude; return ...;",
      "weak": false}
  ],
  "constants": [
     {"name": "MKErrorDomain", "type": "NSString *", "kind": "nsstring"}   # value defaults to name
     {"name": "CNContactGivenNameKey", "type": "NSString *", "kind": "nsstring", "value": "givenName"}
     {"name": "kFooBar", "type": "int", "kind": "scalar", "value": "3"}
  ],
  "classes": [
     {"name": "MKMapView", "super": "NSView", "protocols": [],
      "ivars": [["double", "_x"]],
      "methods": [
        {"sel": "initWithFrame:", "ret": "instancetype", "args": [["NSRect", "frame"]],
         "body": "...", "cls": false},
        {"sel": "isZoomEnabled", "ret": "BOOL", "args": [], "default": "YES"}
      ],
      "properties": [ {"name": "zoomEnabled", "type": "BOOL", "default": "YES"} ]
     }
  ],
  "swift_metadata_placeholders": ["_$s6MapKit0A4ViewCMn"],   # optional ABI metadata symbols
  "notes": "..."
}

ABI rules enforced / documented:
 * install_name must be the canonical framework path (Versions/A or flat sub-framework path).
 * Protected native PureDarwin libraries are never emitted or overwritten.
 * x86_64 struct returns: generated methods return structs by value in ObjC source; clang emits
   the correct objc_msgSend_stret-compatible convention for callers. Stubs never call
   objc_msgSend manually, so no stret mismatch is introduced.
 * Swift symbols: only opaque metadata placeholders (descriptor/nominal type descriptors) can be
   emitted; witness tables, protocol conformances and resilient ABI thunks are NOT synthesised.
"""
import json, os, re, sys, argparse

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
DEFAULT_SDK = os.environ.get("OPENMAC_SDK") or os.environ.get("SDK") or os.path.join(
    os.environ.get("OPENMAC_WORK", "/workspace/openmacos-work"), "sdk"
)
DEFAULT_AVAIL = os.environ.get(
    "OPENMAC_AVAILABILITY_H",
    os.path.join(REPO, "compatibility", "0.9", "Source", "Sources", "availability-compat.h"),
)

PROTECTED = {
    "libSystem.B.dylib", "libSystem.dylib", "CoreMedia", "CoreML", "MetricKit",
    "SecurityInterface", "libobjc.A.dylib", "libFoundation.dylib", "libCoreFoundation.dylib",
}

IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
SWIFT_SYM = re.compile(r"^_\$[sS][A-Za-z0-9_$.]+$")


class SpecError(Exception):
    pass


def c_ident(name):
    if not IDENT.match(name):
        raise SpecError(f"invalid identifier: {name!r}")
    return name


def fmt_args(args, for_decl=True):
    if not args:
        return ""
    return "".join(f" ({t}){n}" for t, n in args)


def method_signature(m):
    sel = m["sel"]
    ret = m.get("ret", "void")
    args = m.get("args", [])
    sign = "+" if m.get("cls") else "-"
    if ":" not in sel:
        if args:
            raise SpecError(f"selector {sel} has no ':' but args given")
        return f"{sign} ({ret}){sel}"
    parts = sel.split(":")[:-1]
    if len(parts) != len(args):
        raise SpecError(f"selector {sel} colon count {len(parts)} != args {len(args)}")
    out = f"{sign} ({ret}){parts[0]}:({args[0][0]}){args[0][1]}"
    for i in range(1, len(parts)):
        label = parts[i].strip() or ""
        out += f" {label}:({args[i][0]}){args[i][1]}"
    return out


def default_body(ret, default):
    if ret == "void":
        return ""
    if default is not None:
        return f"return {default};"
    if ret in ("id", "instancetype", "Class") or ret.endswith("*"):
        return "return nil;" if ret != "Class" else "return Nil;"
    if ret == "BOOL":
        return "return NO;"
    if ret in ("SEL",):
        return "return (SEL)0;"
    return f"return ({ret}){{0}};" if ret not in ("float", "double", "CGFloat") else "return 0;"


def prop_accessors(p):
    name = c_ident(p["name"])
    typ = p["type"]
    ivar = "_" + name
    setter = "set" + name[0].upper() + name[1:] + ":"
    getter = {"sel": name, "ret": typ, "args": [], "body": f"return {ivar};"}
    if p.get("getter"):
        getter["sel"] = p["getter"]
    setter_m = {"sel": setter, "ret": "void", "args": [[typ, name]], "body": f"{ivar} = {name};"}
    return ivar, getter, setter_m


def generate(spec, outdir):
    fw = c_ident(spec["framework"])
    install = spec["install_name"]
    if not install.startswith("/"):
        raise SpecError("install_name must be absolute")
    base = os.path.basename(install)
    if base in PROTECTED and not spec.get("allow_native_shadow", False):
        raise SpecError(f"{base} is a protected native PureDarwin library; refusing to generate a shadow")
    for r in spec.get("reexport", []):
        if not r.startswith("/"):
            raise SpecError(f"reexport must be an absolute install name: {r}")
    lang = spec.get("language", "objc")
    ext = ".m" if lang == "objc" else ".c"
    lines = []
    lines.append(f"// Clean-room compatibility stub for {fw}. Generated by gen_framework_stub.py from specs.")
    lines.append("// Behaviour is intentionally minimal: link/dlopen resolution and safe defaults only.")
    if spec.get("notes"):
        for n in spec["notes"].splitlines():
            lines.append("// " + n)
    if lang == "objc":
        lines.append("#import <Foundation/Foundation.h>")
        if "AppKit" in spec.get("link_frameworks", []):
            lines.append("#import <AppKit/AppKit.h>")
    else:
        lines.append("#include <stddef.h>")
        lines.append("#include <stdint.h>")
    for h in spec.get("imports", []):
        lines.append(f"#import {h}" if lang == "objc" else f"#include {h}")
    for t in spec.get("typedefs", []):
        lines.append(t)
    lines.append("")
    exported = []

    # classes
    for c in spec.get("classes", []):
        if lang != "objc":
            raise SpecError("classes require language=objc")
        name = c_ident(c["name"])
        sup = c_ident(c.get("super", "NSObject"))
        protos = c.get("protocols", [])
        ivars = list(c.get("ivars", []))
        methods = list(c.get("methods", []))
        for p in c.get("properties", []):
            ivar, g, s = prop_accessors(p)
            if not any(iv[1] == ivar for iv in ivars):
                ivars.append([p["type"], ivar, p.get("default")])
            methods.append(g)
            if not p.get("readonly"):
                methods.append(s)
        proto_s = (" <" + ", ".join(protos) + ">") if protos else ""
        lines.append(f"@interface {name} : {sup}{proto_s} {{")
        for iv in ivars:
            lines.append(f"    {iv[0]} {iv[1]};")
        lines.append("}")
        lines.append("@end")
        lines.append(f"@implementation {name}")
        init_defaults = [(iv[1], iv[2]) for iv in ivars if len(iv) > 2 and iv[2] is not None]
        has_init = any(m["sel"] == "init" and not m.get("cls") for m in methods)
        if init_defaults and not has_init:
            lines.append("- (instancetype)init {")
            lines.append("    self = [super init];")
            for ivn, dv in init_defaults:
                lines.append(f"    if (self) {{ {ivn} = {dv}; }}")
            lines.append("    return self;")
            lines.append("}")
        for m in methods:
            lines.append(method_signature(m) + " {")
            body = m.get("body")
            if body is None:
                body = default_body(m.get("ret", "void"), m.get("default"))
                unused = " ".join(f"(void){a[1]};" for a in m.get("args", []))
                body = (unused + " " + body).strip()
            for bl in body.splitlines() or [""]:
                lines.append("    " + bl)
            lines.append("}")
        lines.append("@end")
        lines.append("")
        exported.append(f"_OBJC_CLASS_$_{name}")

    # constants
    for k in spec.get("constants", []):
        name = c_ident(k["name"])
        typ = k["type"]
        kind = k.get("kind", "nsstring")
        if kind == "nsstring":
            val = k.get("value", name)
            lines.append(f'{typ} const {name} = @"{val}";')
        elif kind == "cfstring":
            raise SpecError("cfstring constants need CoreFoundation; use kind=nsstring (NSString* is toll-free bridged)")
        else:
            lines.append(f"{typ} const {name} = {k.get('value', '0')};")
        exported.append("_" + name)
    lines.append("")

    # functions
    for f in spec.get("functions", []):
        name = c_ident(f["name"])
        ret = f.get("ret", "void")
        args = f.get("args", [])
        argl = ", ".join(f"{t} {n}" for t, n in args) if args else "void"
        weak = "__attribute__((weak)) " if f.get("weak") else ""
        lines.append(f"{weak}{ret} {name}({argl}) {{")
        body = f.get("body")
        if body is None:
            unused = " ".join(f"(void){a[1]};" for a in args)
            body = (unused + " " + default_body(ret, f.get("default"))).strip()
        for bl in body.splitlines() or [""]:
            lines.append("    " + bl)
        lines.append("}")
        exported.append("_" + name)
    lines.append("")

    # Swift metadata placeholders: opaque zeroed descriptors, exported under the mangled name.
    placeholders = spec.get("swift_metadata_placeholders", [])
    if placeholders:
        lines.append("// Swift ABI metadata placeholders (opaque, zero-initialised). These satisfy dyld binding")
        lines.append("// of nominal type descriptors only. They do NOT provide working Swift implementations,")
        lines.append("// witness tables or resilient metadata, and must not be dereferenced as real descriptors.")
        for i, s in enumerate(placeholders):
            if not SWIFT_SYM.match(s):
                raise SpecError(f"not a Swift mangled symbol: {s}")
            lines.append(f'__attribute__((visibility("default"))) void *om_swift_placeholder_{i}[8] __asm("{s}");')
            exported.append(s)
    lines.append("")

    os.makedirs(outdir, exist_ok=True)
    srcname = fw + ext
    with open(os.path.join(outdir, srcname), "w") as fh:
        fh.write("\n".join(lines))

    sdk = spec.get("sdk", DEFAULT_SDK)
    avail = spec.get("availability_header", DEFAULT_AVAIL)
    link_libs = [f"{sdk}/usr/lib/libSystem.B.dylib"]
    if lang == "objc":
        link_libs += [f"{sdk}/usr/lib/libobjc.A.dylib", f"{sdk}/usr/lib/libFoundation.dylib"]
    fw_flags = []
    for fr in spec.get("link_frameworks", []):
        if fr == "Foundation":
            continue
        fw_flags.append(f"-framework {fr}")
    for d in spec.get("link_dylibs", []):
        link_libs.append(sdk + d if d.startswith("/") else d)
    reexp = [f"-reexport_library {sdk}{r}" for r in spec.get("reexport", [])]
    # Optional: link-time stand-ins for re-exported libraries that are absent from the sysroot
    # (e.g. re-exporting another clean-room stub such as generated/MapKit/MapKit). The recorded
    # LC_REEXPORT_DYLIB name still comes from the stand-in library's own LC_ID_DYLIB.
    overrides = spec.get("reexport_link_paths", {})
    for r in overrides:
        if r not in spec.get("reexport", []):
            raise SpecError(f"reexport_link_paths key is not in reexport: {r}")
    def _reexp_arg(r, make):
        if r in overrides:
            return "-reexport_library " + overrides[r]
        rr = sdk + r
        return "-reexport_library " + (rr.replace(sdk, '$(SDK)') if make else rr.replace(sdk, '"$SDK"'))
    reexp_make_args = [_reexp_arg(r, True) for r in spec.get("reexport", [])]
    reexp_build_args = [_reexp_arg(r, False) for r in spec.get("reexport", [])]
    cur = spec.get("current_version", "1.0.0")
    compat = spec.get("compatibility_version", "1.0.0")
    mk = f"""# Generated by gen_framework_stub.py for {fw}
SDK ?= {sdk}
CC := clang-19
LD := ld64.lld-19
CFLAGS := -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks -isystem $(SDK)/usr/include \\
          -F $(SDK)/System/Library/Frameworks -include {avail} \\
          -D_DARWIN_C_SOURCE -Wno-nullability-completeness -Wno-objc-missing-super-calls
LDFLAGS := -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot $(SDK)

all: {fw}

{fw}.o: {srcname}
\t$(CC) $(CFLAGS) -c $< -o $@

{fw}: {fw}.o
\t$(LD) $(LDFLAGS) -dylib -install_name {install} -compatibility_version {compat} -current_version {cur} \\
\t    $< {' '.join(reexp_make_args)} {' '.join(fw_flags)} {' '.join(link_libs)} -o $@

verify: {fw}
\tllvm-objdump-19 --macho --private-headers {fw} | grep -A2 LC_ID_DYLIB | grep name
\tllvm-nm-19 -gU {fw}

clean:
\trm -f {fw}.o {fw}
"""
    with open(os.path.join(outdir, "Makefile"), "w") as fh:
        fh.write(mk)
    bs = f"""#!/usr/bin/env bash
# Generated by gen_framework_stub.py for {fw}. Does not require make.
set -euo pipefail
cd "$(dirname "$0")"
SDK="${{SDK:-${{OPENMAC_SDK:-{sdk}}}}}"
"clang-19" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks -isystem "$SDK/usr/include" \\
  -F "$SDK/System/Library/Frameworks" -include "${{OPENMAC_AVAILABILITY_H:-{avail}}}" \\
  -D_DARWIN_C_SOURCE -Wno-nullability-completeness -Wno-objc-missing-super-calls -c {srcname} -o {fw}.o
"ld64.lld-19" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK" \\
  -dylib -install_name {install} -compatibility_version {compat} -current_version {cur} \\
  {fw}.o {' '.join(reexp_build_args)} {' '.join(fw_flags)} {' '.join(x.replace(sdk, '"$SDK"') for x in link_libs)} -o {fw}
echo "built {fw}"
"""
    with open(os.path.join(outdir, "build.sh"), "w") as fh:
        fh.write(bs)
    os.chmod(os.path.join(outdir, "build.sh"), 0o755)
    with open(os.path.join(outdir, "expected_exports.txt"), "w") as fh:
        fh.write("\n".join(sorted(set(exported))) + "\n")
    return {"framework": fw, "source": srcname, "expected_exports": sorted(set(exported)), "install_name": install}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("specs", nargs="+", help="JSON spec files")
    ap.add_argument("-o", "--outdir", default="generated", help="output root (one subdir per framework)")
    a = ap.parse_args()
    results = []
    for sp in a.specs:
        with open(sp) as fh:
            spec = json.load(fh)
        out = os.path.join(a.outdir, spec["framework"])
        try:
            results.append(generate(spec, out))
            print(f"generated {spec['framework']} -> {out}")
        except SpecError as e:
            print(f"ERROR {sp}: {e}", file=sys.stderr)
            sys.exit(2)
    return results


if __name__ == "__main__":
    main()
