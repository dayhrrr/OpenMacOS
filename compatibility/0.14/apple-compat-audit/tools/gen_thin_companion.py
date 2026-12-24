#!/usr/bin/env python3
"""
gen_thin_companion.py - clean-room companion-library generator for THIN native PureDarwin frameworks.

Unlike gen_framework_stub.py (which creates a missing framework under its canonical install name),
this generator creates a SEPARATE companion dylib (e.g. /usr/lib/libOMWThin_WebKit.dylib) that:
  * defines ObjC classes that the thin native framework does NOT export, and
  * adds missing methods to EXISTING native classes by installing them at load time with
    class_addMethod, and only if the native class does not already respond to the selector.
    (A category cannot be declared for a class whose @interface is unavailable: the sysroot ships
    empty WebKit/PDFKit/... headers, and re-declaring the class would emit a duplicate class symbol.)

It refuses to use a native framework path as install_name, and never modifies native binaries.
Linking the companion into a process requires chaining it with LC_REEXPORT_DYLIB onto the native
framework; that integration step is intentionally NOT performed here.

Spec schema:
{
  "companion": "OMWThin_WebKit",
  "target_framework": "WebKit",
  "install_name": "/usr/lib/libOMWThin_WebKit.dylib",
  "language": "objc",
  "link_frameworks": ["WebKit", "AppKit"],
  "classes": [...same as gen_framework_stub.py...],
  "constants": [...], "functions": [...],
  "runtime_additions": [
     {"class": "WKWebView", "methods": [ {"sel": "canGoBack", "ret": "BOOL", "args": [], "body": "return NO;"} ]}
  ]
}
"""
import json, os, sys, argparse
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import gen_framework_stub as g

SDK = os.environ.get("OPENMAC_SDK") or os.environ.get("SDK") or os.path.join(
    os.environ.get("OPENMAC_WORK", "/workspace/openmacos-work"), "sdk"
)
AVAIL = os.environ.get(
    "OPENMAC_AVAILABILITY_H",
    os.path.abspath(os.path.join(HERE, "..", "..", "..", "..", "compatibility", "0.9", "Source", "Sources", "availability-compat.h")),
)

TYPE_ENC = {
    "void": "v", "id": "@", "instancetype": "@", "Class": "#", "SEL": ":", "BOOL": "c",
    "char": "c", "short": "s", "int": "i", "long": "q", "long long": "q",
    "unsigned char": "C", "unsigned short": "S", "unsigned int": "I", "unsigned long": "Q",
    "unsigned long long": "Q", "NSInteger": "q", "NSUInteger": "Q", "float": "f", "double": "d",
    "CGFloat": "d", "NSTimeInterval": "d", "NSRect": "{CGRect={CGPoint=dd}{CGSize=dd}}",
    "CGRect": "{CGRect={CGPoint=dd}{CGSize=dd}}", "NSPoint": "{CGPoint=dd}", "NSSize": "{CGSize=dd}",
    "NSRange": "{_NSRange=QQ}",
}

def enc(t):
    t = t.strip()
    if t in TYPE_ENC: return TYPE_ENC[t]
    if t.endswith("**"): return "^@"
    if t.endswith("*"): return "@"
    raise g.SpecError("no ObjC type encoding known for %r" % t)

def signature_encoding(m):
    return "".join([enc(m.get("ret", "void")), "@", ":"] + [enc(t) for t, _ in m.get("args", [])])

def generate(spec, outdir):
    name = g.c_ident(spec["companion"])
    install = spec["install_name"]
    target = spec["target_framework"]
    if not install.startswith("/usr/lib/") or "/System/Library/" in install:
        raise g.SpecError("companion install_name must live under /usr/lib/ and never be a framework path")
    if os.path.basename(install) in g.PROTECTED or target in g.PROTECTED:
        raise g.SpecError("refusing to build a companion for a protected native library")
    lang = spec.get("language", "objc")
    ext = ".m" if lang == "objc" else ".c"
    os.makedirs(outdir, exist_ok=True)
    sub = dict(spec)
    sub["framework"] = name
    sub["install_name"] = install
    if lang == "objc":
        sub["imports"] = ["<objc/runtime.h>"] + list(spec.get("imports", []))
    tmp = os.path.join(outdir, "_sub")
    g.generate(sub, tmp)
    exported = [l.strip() for l in open(os.path.join(tmp, "expected_exports.txt")) if l.strip()]
    L = open(os.path.join(tmp, name + ext)).read().splitlines()
    for f in os.listdir(tmp): os.remove(os.path.join(tmp, f))
    os.rmdir(tmp)
    L.insert(1, "// Thin-framework companion for native %s: separate dylib, never shadows the native binary." % target)

    adds = spec.get("runtime_additions", [])
    if adds:
        L.append("")
        L.append("// ---- runtime method additions for existing native classes (installed only if absent) ----")
        installs = []
        k = 0
        for a in adds:
            cname = g.c_ident(a["class"])
            for m in a.get("methods", []):
                k += 1
                fn = "omw_thin_%d" % k
                ret = m.get("ret", "void"); args = m.get("args", [])
                params = ["id self", "SEL _cmd"] + ["%s %s" % (a[0], a[1]) for a in args]
                L.append("static %s %s(%s) {" % (ret, fn, ", ".join(params)))
                body = m.get("body")
                if body is None:
                    body = g.default_body(ret, m.get("default"))
                    unused = " ".join("(void)%s;" % a[1] for a in args)
                    body = (unused + " " + body).strip()
                L.append("    (void)self; (void)_cmd;")
                for bl in body.splitlines() or [""]:
                    L.append("    " + bl)
                L.append("}")
                installs.append((cname, m["sel"], fn, signature_encoding(m), bool(m.get("cls"))))
        L.append("")
        L.append("__attribute__((constructor)) static void omw_thin_install(void) {")
        L.append("    Class c;")
        for cname, sel, fn, sig, is_cls in installs:
            L.append('    c = objc_getClass("%s");' % cname)
            if is_cls:
                L.append("    if (c) { Class mc = object_getClass(c);")
                L.append('        if (![c respondsToSelector:@selector(%s)]) class_addMethod(mc, @selector(%s), (IMP)%s, "%s"); }' % (sel, sel, fn, sig))
            else:
                L.append('    if (c && ![c instancesRespondToSelector:@selector(%s)]) class_addMethod(c, @selector(%s), (IMP)%s, "%s");' % (sel, sel, fn, sig))
        L.append("}")
    with open(os.path.join(outdir, name + ext), "w") as fh:
        fh.write("\n".join(L) + "\n")

    fw_flags = ["-framework " + f for f in spec.get("link_frameworks", []) if f != "Foundation"]
    link_libs = ['"$SDK"/usr/lib/libSystem.B.dylib']
    if lang == "objc":
        link_libs += ['"$SDK"/usr/lib/libobjc.A.dylib', '"$SDK"/usr/lib/libFoundation.dylib']
    for d in spec.get("link_dylibs", []):
        link_libs.append('"$SDK"' + d)
    sdkvar = "${SDK:-" + SDK + "}"
    bs = """#!/usr/bin/env bash
# Generated by gen_thin_companion.py for %(name)s (companion for native %(target)s).
set -euo pipefail
cd "$(dirname "$0")"
SDK="%(sdkv)s"
"clang-19" -target x86_64-apple-macos26.5 -O2 -fPIC -fblocks -isystem "$SDK/usr/include" \\
  -F "$SDK/System/Library/Frameworks" -include %(avail)s \\
  -D_DARWIN_C_SOURCE -Wno-nullability-completeness -Wno-objc-missing-super-calls -Wno-unused-parameter -c %(name)s%(ext)s -o %(name)s.o
"ld64.lld-19" -arch x86_64 -platform_version macos 26.5 26.5 -no_fixup_chains -syslibroot "$SDK" \\
  -dylib -install_name %(install)s -compatibility_version 1.0.0 -current_version 1.0.0 \\
  %(name)s.o %(fw)s %(libs)s -o %(name)s
echo "built %(name)s"
""" % dict(name=name, target=target, sdkv=sdkvar, avail=AVAIL, ext=ext, install=install, fw=" ".join(fw_flags), libs=" ".join(link_libs))
    with open(os.path.join(outdir, "build.sh"), "w") as fh: fh.write(bs)
    os.chmod(os.path.join(outdir, "build.sh"), 0o755)
    with open(os.path.join(outdir, "expected_exports.txt"), "w") as fh:
        fh.write("\n".join(sorted(set(exported))) + "\n")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("specs", nargs="+")
    ap.add_argument("-o", "--outdir", default="generated/thin-companions")
    a = ap.parse_args()
    for sp in a.specs:
        spec = json.load(open(sp))
        out = os.path.join(a.outdir, spec["companion"])
        try:
            generate(spec, out); print("generated %s -> %s" % (spec["companion"], out))
        except g.SpecError as e:
            print("ERROR %s: %s" % (sp, e), file=sys.stderr); sys.exit(2)

if __name__ == "__main__":
    main()
