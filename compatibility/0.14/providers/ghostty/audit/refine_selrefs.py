#!/usr/bin/env python3
import subprocess, json
from pathlib import Path

SDK = Path("/workspace/openmacos-work/sdk")
missing = json.loads(Path("/workspace/openmacos-work/parallel-ghostty/audit/truly-missing-selrefs.json").read_text())["truly_missing_selrefs"]

# Check ALL methnames in libFoundation.dylib, libCoreFoundation.dylib, AppKit, QuartzCore, Metal, SwiftUI, libobjc.A.dylib
# AND check actual implemented methods (including metaclasses) in AppKit & libFoundation.dylib!
def get_all_meta_methods(path: Path):
    r = subprocess.run(["llvm-objdump-19", "--macho", "--objc-meta-data", "--arch=x86_64", str(path)], text=True, capture_output=True)
    if r.returncode != 0 or not r.stdout:
        r = subprocess.run(["llvm-objdump-19", "--macho", "--objc-meta-data", str(path)], text=True, capture_output=True)
    sels = set()
    in_m = False
    for line in r.stdout.splitlines():
        s = line.strip()
        if any(k in s for k in ("baseMethods", "instanceMethods", "classMethods")):
            in_m = True
        elif s.startswith(("baseProtocols", "ivars", "baseProperties", "isa ", "superclass ", "Contents of ")):
            in_m = False
        elif in_m and s.startswith("name 0x"):
            sels.add(s.split()[-1])
    return sels

all_impl = set()
for p in [
    SDK / "System/Library/Frameworks/AppKit.framework/Versions/A/AppKit",
    SDK / "usr/lib/libFoundation.dylib",
    SDK / "usr/lib/libCoreFoundation.dylib",
    SDK / "System/Library/Frameworks/QuartzCore.framework/Versions/A/QuartzCore",
    SDK / "System/Library/Frameworks/Metal.framework/Versions/A/Metal",
    SDK / "System/Library/Frameworks/MetalKit.framework/Versions/A/MetalKit",
    SDK / "System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI",
    SDK / "usr/lib/libobjc.A.dylib",
]:
    if p.exists():
        all_impl |= get_all_meta_methods(p)

# Also filter out Ghostty's own internal ObjC action/notification selectors and Dear ImGui Metal renderer selectors (bufferCache, renderPipelineStateCache, metalTexture, etc.)
ghostty_own_prefixes = ("ghostty", "onClose", "onDid", "onFrame", "onGoto", "onMove", "onNew", "onReset", "onScreens", "onToggle", "onUpdate", "applicationDid", "applicationWill", "didChangeScreen", "didEnterFull", "didExitFull", "handleTerminal", "keyboardSelection", "quickTerminal", "terminalWindow", "windowDid", "windowWill")
imgui_sels = {"bufferCache", "setBufferCache:", "depthPixelFormat", "setDepthPixelFormat:", "depthStencilState", "dequeueReusableBufferOfLength:device:", "framebufferDescriptor", "setFramebufferDescriptor:", "initWithBuffer:", "initWithTexture:", "lastBufferCachePurge", "setLastBufferCachePurge:", "lastReuseTime", "setLastReuseTime:", "metalTexture", "setMetalTexture:", "renderPipelineStateCache", "setRenderPipelineStateCache:", "renderPipelineStateForFramebufferDescriptor:device:", "stencilPixelFormat", "setStencilPixelFormat:"}
ghostty_actions = {"changeTabTitle:", "changeTitle:", "closeSurface:", "closeTabsOnTheRight:", "closeWindow:", "findHide:", "floatOnTop:", "fullscreenDidExit:", "hasTitleBar", "newTab:", "newWindow:", "pasteSelection:", "renameTabFromContextMenu:", "resetTerminal:", "returnToDefaultSize:", "scriptWindows", "setAsDefaultTerminal:", "splitDown:", "splitLeft:", "splitRight:", "splitUp:", "splitZoom:", "toggleReadonly:", "toggleTerminalInspector:", "useAsDefault:"}

real_missing = []
for s in missing:
    if s in all_impl:
        continue
    if s.startswith(ghostty_own_prefixes) or s in imgui_sels or s in ghostty_actions:
        continue
    real_missing.append(s)

print(f"Total implemented across SDK (incl libFoundation/metaclasses): {len(all_impl)}")
print(f"GENUINE MISSING SYSTEM OBJC SELECTORS IN GHOSTTY ({len(real_missing)}):")
for s in real_missing:
    print(" ", s)

Path("/workspace/openmacos-work/parallel-ghostty/audit/genuine-missing-selectors.json").write_text(json.dumps(real_missing, indent=2))
