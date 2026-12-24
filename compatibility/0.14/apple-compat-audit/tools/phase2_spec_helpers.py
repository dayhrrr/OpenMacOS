import json, os, sys
BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPECS = os.path.join(BASE, 'specs')

def fwpath(n): return f"/System/Library/Frameworks/{n}.framework/Versions/A/{n}"
def ns(name, value=None):
    d = {"name": name, "type": "NSString *", "kind": "nsstring"}
    if value is not None: d["value"] = value
    return d
def scalar(name, typ, value): return {"name": name, "type": typ, "kind": "scalar", "value": value}
def m(sel, ret="void", args=None, body=None, cls=False, default=None):
    d = {"sel": sel, "ret": ret, "args": args or []}
    if body is not None: d["body"] = body
    if cls: d["cls"] = True
    if default is not None: d["default"] = default
    return d
def prop(name, typ, default=None, readonly=False, getter=None):
    d = {"name": name, "type": typ}
    if default is not None: d["default"] = default
    if readonly: d["readonly"] = True
    if getter: d["getter"] = getter
    return d
def cls(name, super_="NSObject", methods=None, properties=None, protocols=None):
    d = {"name": name, "super": super_}
    if protocols: d["protocols"] = protocols
    if methods: d["methods"] = methods
    if properties: d["properties"] = properties
    return d
def fn(name, ret="void", args=None, body=None, default=None):
    d = {"name": name, "ret": ret, "args": args or []}
    if body is not None: d["body"] = body
    if default is not None: d["default"] = default
    return d

def err_cb(domain, code, handler="h", result="nil"):
    # completion handler (result, NSError*) called asynchronously-style with an error; userInfo is @{} (nonnull param)
    return (f"(void)0;\nif ({handler}) {{ NSError *e = [NSError errorWithDomain:@\"{domain}\" code:{code} userInfo:@{{}}]; "
            f"(({handler}_t)0, ((void (^)(id, NSError *)){handler})({result}, e)); }}")

def write(spec, subdir=None):
    d = SPECS if not subdir else os.path.join(SPECS, subdir)
    os.makedirs(d, exist_ok=True)
    p = os.path.join(d, spec["framework"] + ".json")
    with open(p, "w") as fh:
        json.dump(spec, fh, indent=2); fh.write("\n")
    return p

def base(name, language="objc", notes="", appkit=False, install=None, extra_fw=None):
    s = {"framework": name, "install_name": install or fwpath(name), "language": language,
         "notes": ("Missing from PureDarwin 2026.12 and overlay-014. " + notes).strip()}
    if language == "objc":
        s["link_frameworks"] = ["Foundation"] + (["AppKit"] if appkit else []) + (extra_fw or [])
    elif extra_fw:
        s["link_frameworks"] = extra_fw
    return s
