import json
p='gen_framework_stub.py'
s=open(p).read()
old_bs = "  {fw}.o {' '.join(x.replace(sdk, '\"$SDK\"') for x in reexp)} {' '.join(fw_flags)}"
assert s.count(old_bs)==1, s.count(old_bs)
s=s.replace(old_bs, "  {fw}.o {' '.join(reexp_build_args)} {' '.join(fw_flags)}")
old_mk = "\\t    $< {' '.join(reexp)} {' '.join(fw_flags)} {' '.join(link_libs)} -o $@"
assert s.count(old_mk)==1
s=s.replace(old_mk, "\\t    $< {' '.join(reexp_make_args)} {' '.join(fw_flags)} {' '.join(link_libs)} -o $@")
anchor = '    cur = spec.get("current_version", "1.0.0")'
assert s.count(anchor)==1
helper = '''    # Optional: link-time stand-ins for re-exported libraries that are absent from the sysroot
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
'''
s=s.replace(anchor, helper+anchor)
open(p,'w').write(s)

MK = "/System/Library/Frameworks/MapKit.framework/Versions/A/MapKit"
for fw, ov in [('MapKitCoreLocation', {MK: "../MapKit/MapKit"}),
               ('_MapKit_SwiftUI', {MK: "../MapKit/MapKit"}),
               ('_PhotosUI_SwiftUI', {"/System/Library/Frameworks/PhotosUI.framework/Versions/A/PhotosUI": "../../inventory/overlay-bins/PhotosUI"})]:
    p=f'specs/{fw}.json'; d=json.load(open(p)); d['reexport_link_paths']=ov
    json.dump(d,open(p,'w'),indent=2); open(p,'a').write('\n')
p='specs/AdSupport.json'; d=json.load(open(p)); d['imports']=['<dispatch/dispatch.h>']; json.dump(d,open(p,'w'),indent=2); open(p,'a').write('\n')
print('patched')
