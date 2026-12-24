#!/usr/bin/env python3
"""Generate ABI-safe x86_64 Mach-O Swift shims + real descriptors & pass-throughs for Ghostty 1.4.0."""
import json
from pathlib import Path

# Defaults are relative to this file (repository layout); override with OPENMAC_GHOSTTY_AUDIT / OPENMAC_GHOSTTY_PROV.
import os
_HERE = Path(__file__).resolve().parent
AUDIT = Path(os.environ.get("OPENMAC_GHOSTTY_AUDIT", _HERE / "audit" / "ghostty-deep-audit.json"))
PROV = Path(os.environ.get("OPENMAC_GHOSTTY_PROV", _HERE))

data = json.loads(AUDIT.read_text())
sm = data["macho_audit"][0]["strong_missing_by_lib"]

DATA_SUFFIXES = ("Mn", "Mp", "Mc", "Tl", "Tb", "Tn", "Tq", "FWC", "QOMQ", "N", "Wv", "WV", "MI", "ML", "MF", "MR", "Md", "Mm")

CUSTOM_FOUNDATION = {
    "_$sSy10FoundationE13lengthOfBytes5usingSiSSAAE8EncodingV_tF",
    "_$sSS10FoundationE7cString8encodingSSSgSPys4Int8VG_SSAAE8EncodingVtcfC",
    "_$s10Foundation11MeasurementVMn",
    "_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVMn",
}

CUSTOM_APPINTENTS = {
    "_$s10AppIntents0A4EnumPAAE28defaultResolverSpecificationQrvpZQOMQ",
    "_$s10AppIntents10IntentFileVMn",
    "_$s10AppIntents15IntentParameterC18DoubleControlStyleOMn",
    "_$s10AppIntents26StaticDisplayRepresentableMp",
    "_$s10AppIntents26StaticDisplayRepresentablePAA04CasedE0Tb",
    "_$s10AppIntents26StaticDisplayRepresentablePAA04TypedE0Tb",
}

CUSTOM_CORETRANSFERABLE = {
    "_$s16CoreTransferable0B0Mp",
    "_$s14Representation16CoreTransferable0C0PTl",
    "_$s16CoreTransferable0B0P22transferRepresentation0D0QzvgZTq",
    "_$s16CoreTransferable22TransferRepresentationMp",
}

VIEW_PASSTHROUGH_1PARAM = {
    "_$s7SwiftUI4ViewPAAE10monospacedyQrSbF": ("rsi", "rdx"),
    "_$s7SwiftUI4ViewPAAE6onDrop2of8delegateQrSay22UniformTypeIdentifiers6UTTypeVG_AA0E8Delegate_ptF": ("rdx", "rcx"),
    "_$s7SwiftUI4ViewPAAE13onMoveCommand7performQryAA0eF9DirectionOcSg_tF": ("rdx", "rcx"),
    "_$s7SwiftUI4ViewPAAE12pointerStyleyQrAA07PointerE0VSgF": ("rsi", "rdx"),
}
VIEW_PASSTHROUGH_2PARAM = {
    "_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_AItlF": ("rdx", "rcx"),
    "_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_qd__tlF": ("rdx", "rcx"),
}
VIEW_QOMQ_1PARAM = {
    "_$s7SwiftUI4ViewPAAE10monospacedyQrSbFQOMQ",
    "_$s7SwiftUI4ViewPAAE6onDrop2of8delegateQrSay22UniformTypeIdentifiers6UTTypeVG_AA0E8Delegate_ptFQOMQ",
    "_$s7SwiftUI4ViewPAAE13onMoveCommand7performQryAA0eF9DirectionOcSg_tFQOMQ",
    "_$s7SwiftUI4ViewPAAE12pointerStyleyQrAA07PointerE0VSgFQOMQ",
}
VIEW_QOMQ_2PARAM = {
    "_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_AItlFQOMQ",
    "_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_qd__tlFQOMQ",
}
REAL_SWIFTUI_DESCS = {
    "_$s7SwiftUI13FocusedValuesVMn",
    "_$s7SwiftUI12FocusedValueVMn",
    "_$s7SwiftUI12FocusedValueVMa",
    "_$s7SwiftUI14RadialGradientVMn",
    "_$s7SwiftUI15AngularGradientVMn",
    "_$s7SwiftUI20MoveCommandDirectionOMn",
    "_$s7SwiftUI20MoveCommandDirectionOMa",
    "_$s7SwiftUI12DropDelegateMp",
    "_$s7SwiftUI12DropDelegateP07performC04infoSbAA0C4InfoV_tFTq",
    "_$s7SwiftUI12DropDelegateP08validateC04infoSbAA0C4InfoV_tFTq",
    "_$s7SwiftUI12DropDelegateP10dropExited4infoyAA0C4InfoV_tFTq",
    "_$s7SwiftUI12DropDelegateP11dropEntered4infoyAA0C4InfoV_tFTq",
    "_$s7SwiftUI12DropDelegateP11dropUpdated4infoAA0C8ProposalVSgAA0C4InfoV_tFTq",
    "_$s7SwiftUI15FocusedValueKeyMp",
    "_$s5Value7SwiftUI07FocusedA3KeyPTl",
}
CUSTOM_SWIFTUI = (
    set(VIEW_PASSTHROUGH_1PARAM)
    | set(VIEW_PASSTHROUGH_2PARAM)
    | VIEW_QOMQ_1PARAM
    | VIEW_QOMQ_2PARAM
    | REAL_SWIFTUI_DESCS
    | {
        "_$s7Combine16ObservableObjectP7SwiftUIE16environmentStores15WritableKeyPathCyAD17EnvironmentValuesVxSgGvgZ",
        "_$s7SwiftUI12FocusedValueVyACyxGs7KeyPathCyAA0C6ValuesVxSgGcfC",
        "_$s7SwiftUI12FocusedValueV7contentAC7ContentOyx_Gvg",
        "_$s7SwiftUI14RadialGradientV8gradient6center11startRadius03endH0AcA0D0V_AA9UnitPointV12CoreGraphics7CGFloatVANtcfC",
        "_$s7SwiftUI15AngularGradientV8gradient6center5angleAcA0D0V_AA9UnitPointVAA5AngleVtcfC",
        "_$s7SwiftUI14EventModifiersV8capsLockACvgZ",
        "_$s7SwiftUI13KeyEquivalentV13deleteForwardACvgZ",
        "_$s7SwiftUI13KeyEquivalentV3endACvgZ",
        "_$s7SwiftUI13KeyEquivalentV3tabACvgZ",
        "_$s7SwiftUI13KeyEquivalentV4homeACvgZ",
        "_$s7SwiftUI13KeyEquivalentV6pageUpACvgZ",
        "_$s7SwiftUI13KeyEquivalentV7upArrowACvgZ",
        "_$s7SwiftUI13KeyEquivalentV8pageDownACvgZ",
        "_$s7SwiftUI13KeyEquivalentV9downArrowACvgZ",
        "_$s7SwiftUI13KeyEquivalentV9characterSJvg",
    }
)

def is_ma(s): return s.endswith("Ma")
def is_data(s): return any(s.endswith(suf) for suf in DATA_SUFFIXES)

def emit_pod8_vwt():
    """Real 8-byte POD ValueWitnessTable (no NULL function pointers)."""
    return [
        ".section __TEXT,__text,regular,pure_instructions",
        ".p2align 4",
        "L_pd_vw_copy8:",
        "  movq (%rsi), %rax",
        "  movq %rax, (%rdi)",
        "  movq %rdi, %rax",
        "  retq",
        ".p2align 4",
        "L_pd_vw_destroy:",
        "  retq",
        ".p2align 4",
        "L_pd_vw_get_tag:",
        "  xorl %eax, %eax",
        "  testl %esi, %esi",
        "  je 1f",
        "  movzbl 8(%rdi), %eax",
        "1:",
        "  retq",
        ".p2align 4",
        "L_pd_vw_store_tag:",
        "  testl %edx, %edx",
        "  je 1f",
        "  movb %sil, 8(%rdi)",
        "1:",
        "  retq",
        "",
        ".section __DATA,__data",
        ".p2align 4",
        "L_pd_vw_stub:",
        "  .quad L_pd_vw_copy8, L_pd_vw_destroy, L_pd_vw_copy8, L_pd_vw_copy8",
        "  .quad L_pd_vw_copy8, L_pd_vw_copy8, L_pd_vw_get_tag, L_pd_vw_store_tag",
        "  .quad 8, 8, 0x00000007, 0",
        ".p2align 4",
        "L_pd_meta_stub:",
        "  .quad L_pd_vw_stub",
        "L_pd_meta_payload:",
        "  .quad 0x200, 0, 0, 0, 0, 0, 0, 0",
    ]

def emit_pod40_vwt():
    """Real 40-byte non-inline POD ValueWitnessTable (uses _swift_retain for boxed existential buffer copy)."""
    return [
        ".section __TEXT,__text,regular,pure_instructions",
        ".p2align 4",
        "L_pd_vw_copy40:",
        "  movq 0(%rsi), %rax",
        "  movq %rax, 0(%rdi)",
        "  movq 8(%rsi), %rax",
        "  movq %rax, 8(%rdi)",
        "  movq 16(%rsi), %rax",
        "  movq %rax, 16(%rdi)",
        "  movq 24(%rsi), %rax",
        "  movq %rax, 24(%rdi)",
        "  movq 32(%rsi), %rax",
        "  movq %rax, 32(%rdi)",
        "  movq %rdi, %rax",
        "  retq",
        ".p2align 4",
        "L_pd_vw_get_tag40:",
        "  xorl %eax, %eax",
        "  testl %esi, %esi",
        "  je 1f",
        "  movzbl 40(%rdi), %eax",
        "1:",
        "  retq",
        ".p2align 4",
        "L_pd_vw_store_tag40:",
        "  testl %edx, %edx",
        "  je 1f",
        "  movb %sil, 40(%rdi)",
        "1:",
        "  retq",
        ".p2align 4",
        "L_pd_vw_bufcopy_box:",
        "  pushq %rbp",
        "  movq %rsp, %rbp",
        "  pushq %rbx",
        "  pushq %rax",
        "  movq (%rsi), %rax",
        "  movq %rax, (%rdi)",
        "  leaq 16(%rax), %rbx",
        "  movq %rax, %rdi",
        "  callq _swift_retain",
        "  movq %rbx, %rax",
        "  addq $8, %rsp",
        "  popq %rbx",
        "  popq %rbp",
        "  retq",
        ".section __DATA,__data",
        ".p2align 4",
        "L_pd_vw_pod40:",
        "  .quad L_pd_vw_bufcopy_box, L_pd_vw_destroy, L_pd_vw_copy40, L_pd_vw_copy40",
        "  .quad L_pd_vw_copy40, L_pd_vw_copy40, L_pd_vw_get_tag40, L_pd_vw_store_tag40",
        "  .quad 40, 40, 0x00020007, 0",
        "",
    ]

def emit_real_descriptors(mod_name: str, mod_prefix: str, structs=(), enums=(), gen1_structs=(), protos=(), qomqs1=()):
    """Emit real Swift 5/6 TargetContextDescriptors + Metadata + Accessors."""
    lines = [
        f"// Real Swift TargetContextDescriptors for module {mod_name}",
        ".section __TEXT,__const",
        ".p2align 4",
        f"L_{mod_prefix}_mod_name:",
        f"  .asciz \"{mod_name}\"",
        f"L_{mod_prefix}_self_mangled:",
        "  .asciz \"x\"",
        ".p2align 2",
        f"L_{mod_prefix}_module_ctx:",
        "  .long 0x00000000",
        "  .long 0x00000000",
        f"  .long L_{mod_prefix}_mod_name - .",
        "",
    ]

    # Strings
    for entry in list(structs) + list(enums) + list(gen1_structs):
        sym, tname = entry[0], entry[1]
        lines += [f"L_{mod_prefix}_name_{tname}:", f"  .asciz \"{tname}\""]
    for pentry in protos:
        sym, pname = pentry[0], pentry[1]
        assoc_names = pentry[3] if len(pentry) > 3 else None
        lines += [f"L_{mod_prefix}_pname_{pname}:", f"  .asciz \"{pname}\""]
        if assoc_names:
            lines += [f"L_{mod_prefix}_passoc_{pname}:", f"  .asciz \"{assoc_names}\""]

    # Non-generic Structs (flags=0x00000051, MetadataKind::Struct=0x200)
    for sentry in structs:
        sym, tname, ma_sym = sentry[0], sentry[1], sentry[2]
        vwt_lbl = sentry[3] if len(sentry) > 3 else "L_pd_vw_stub"
        ma_lbl = ma_sym if ma_sym else f"L_{mod_prefix}_ma_{tname}"
        lines += [
            ".section __DATA,__data",
            ".p2align 4",
            f"L_{mod_prefix}_fmeta_{tname}:",
            f"  .quad {vwt_lbl}",
            f"L_{mod_prefix}_meta_{tname}:",
            "  .quad 0x200",
            f"  .quad {sym}",
            "  .quad 0, 0",
            ".section __TEXT,__text,regular,pure_instructions",
            ".p2align 4",
        ]
        if ma_sym:
            lines.append(f".globl {ma_sym}")
        lines += [
            f"{ma_lbl}:",
            f"  leaq L_{mod_prefix}_meta_{tname}(%rip), %rax",
            "  xorl %edx, %edx",
            "  retq",
            ".section __TEXT,__const",
            ".p2align 2",
            f".globl {sym}",
            f"{sym}:",
            "  .long 0x00000051",
            f"  .long L_{mod_prefix}_module_ctx - .",
            f"  .long L_{mod_prefix}_name_{tname} - .",
            f"  .long {ma_lbl} - .",
            "  .long 0",
            "  .long 0",
            "  .long 0",
            "",
        ]

    # Non-generic Enums (flags=0x00000052, MetadataKind::Enum=0x201)
    for sym, tname, ma_sym in enums:
        ma_lbl = ma_sym if ma_sym else f"L_{mod_prefix}_ma_{tname}"
        lines += [
            ".section __DATA,__data",
            ".p2align 4",
            f"L_{mod_prefix}_fmeta_{tname}:",
            "  .quad L_pd_vw_stub",
            f"L_{mod_prefix}_meta_{tname}:",
            "  .quad 0x201",
            f"  .quad {sym}",
            "  .quad 0, 0",
            ".section __TEXT,__text,regular,pure_instructions",
            ".p2align 4",
        ]
        if ma_sym:
            lines.append(f".globl {ma_sym}")
        lines += [
            f"{ma_lbl}:",
            f"  leaq L_{mod_prefix}_meta_{tname}(%rip), %rax",
            "  xorl %edx, %edx",
            "  retq",
            ".section __TEXT,__const",
            ".p2align 2",
            f".globl {sym}",
            f"{sym}:",
            "  .long 0x00000052",
            f"  .long L_{mod_prefix}_module_ctx - .",
            f"  .long L_{mod_prefix}_name_{tname} - .",
            f"  .long {ma_lbl} - .",
            "  .long 0",
            "  .long 0",
            "  .long 2",
            "",
        ]

    # 1-param Generic Structs (flags=0x000000d1, MetadataKind::Struct=0x200)
    for sym, tname, ma_sym in gen1_structs:
        ma_lbl = ma_sym if ma_sym else f"L_{mod_prefix}_ma_{tname}"
        lines += [
            ".section __DATA,__data",
            ".p2align 4",
            f"L_{mod_prefix}_fmeta_{tname}:",
            "  .quad L_pd_vw_stub",
            f"L_{mod_prefix}_meta_{tname}:",
            "  .quad 0x200",
            f"  .quad pd_concrete_{tname}_VMn",
            "  .quad 0, 0",
            ".section __TEXT,__const",
            ".p2align 2",
            f"pd_concrete_{tname}_VMn:",
            "  .long 0x00000051",
            f"  .long L_{mod_prefix}_module_ctx - .",
            f"  .long L_{mod_prefix}_name_{tname} - .",
            f"  .long {ma_lbl} - .",
            "  .long 0",
            "  .long 0",
            "  .long 0",
            ".section __TEXT,__text,regular,pure_instructions",
            ".p2align 4",
        ]
        if ma_sym:
            lines.append(f".globl {ma_sym}")
        lines += [
            f"{ma_lbl}:",
            f"  leaq L_{mod_prefix}_meta_{tname}(%rip), %rax",
            "  xorl %edx, %edx",
            "  retq",
            ".section __TEXT,__const",
            ".p2align 2",
            f".globl {sym}",
            f"{sym}:",
            "  .long 0x000000d1",
            f"  .long L_{mod_prefix}_module_ctx - .",
            f"  .long L_{mod_prefix}_name_{tname} - .",
            f"  .long {ma_lbl} - .",
            "  .long 0",
            "  .long 0",
            "  .long 0",
            "  .long 0",
            "  .long 0",
            "  .short 1, 0, 1, 0",
            "  .byte 0x80, 0, 0, 0",
            "",
        ]

    # Protocols (flags=0x00030043: Kind=3 Protocol, IsUnique=0x40, IsSwift=1, ClassConstraint=Any)
    # with inline trailing TargetProtocolRequirement[NumRequirements] so instantiateWitnessTable bounds checks pass!
    for pentry in protos:
        sym, pname = pentry[0], pentry[1]
        reqs = pentry[2] if len(pentry) > 2 else ()
        assoc_names = pentry[3] if len(pentry) > 3 else None
        assoc_expr = f"L_{mod_prefix}_passoc_{pname} - ." if assoc_names else "0"
        lines += [
            ".section __TEXT,__const",
            ".p2align 2",
            f".globl {sym}",
            f"{sym}:",
            "  .long 0x00030043",
            f"  .long L_{mod_prefix}_module_ctx - .",
            f"  .long L_{mod_prefix}_pname_{pname} - .",
            "  .long 0",
            f"  .long {len(reqs)}",
            f"  .long {assoc_expr}",
        ]
        for rsym, rflags in reqs:
            lines += [
                f".globl {rsym}",
                f"{rsym}:",
                f"  .long 0x{rflags:08x}",
                "  .long 0",
            ]
        lines.append("")

    # 1-param QOMQ (TargetOpaqueTypeDescriptor) with full Extension -> Anonymous -> OpaqueType chain
    if qomqs1:
        lines += [
            ".section __TEXT,__const",
            f"L_{mod_prefix}_qdd_mangled:",
            "  .asciz \"qd__\"",
            ".p2align 2",
            f"L_{mod_prefix}_ext_ctx:",
            "  .long 0x000000c1",
            f"  .long L_{mod_prefix}_module_ctx - .",
            f"  .long L_{mod_prefix}_self_mangled - .",
            "  .short 1, 0",
            "  .short 1, 0",
            "  .byte 0x80, 0, 0, 0",
            ".p2align 2",
            f"L_{mod_prefix}_fn1_ctx:",
            "  .long 0x000000c2",
            f"  .long L_{mod_prefix}_ext_ctx - .",
            "  .short 1, 0",
            "  .short 1, 0",
            "  .byte 0x80, 0, 0, 0",
            "",
        ]
    for sym in qomqs1:
        lines += [
            ".section __TEXT,__const",
            ".p2align 2",
            f".globl {sym}",
            f"{sym}:",
            "  .long 0x000100c4",
            f"  .long L_{mod_prefix}_fn1_ctx - .",
            "  .short 2, 0",
            "  .short 2, 0",
            "  .byte 0x80, 0x80, 0, 0",
            f"  .long L_{mod_prefix}_self_mangled - .",
            "",
        ]

    return "\n".join(lines)

def emit_asm(syms, out_path: Path, title: str, custom_set=None, extra_tail=""):
    custom_set = custom_set or set()
    lines = [f"// Auto-generated x86_64 Mach-O Swift ABI shim for {title}"] + emit_pod8_vwt()
    rem = [s for s in syms if s not in custom_set and not s.startswith("_OBJC_CLASS_")]
    data_syms = [s for s in rem if is_data(s)]
    ma_syms = [s for s in rem if is_ma(s)]
    fn_syms = [s for s in rem if s not in data_syms and s not in ma_syms]
    if data_syms:
        lines.append(".section __DATA,__data")
        lines.append(".p2align 4")
        for s in data_syms:
            lines.append(f".globl {s}")
            lines.append(f"{s}:")
            lines.append("  .quad 0, 0, 0, 0, 0, 0, 0, 0")
        lines.append("")
    if ma_syms or fn_syms:
        lines.append(".section __TEXT,__text,regular,pure_instructions")
        lines.append(".p2align 4")
        for s in ma_syms:
            lines.append(f".globl {s}")
            lines.append(f"{s}:")
            lines.append("  leaq L_pd_meta_payload(%rip), %rax")
            lines.append("  xorl %edx, %edx")
            lines.append("  retq")
        for s in fn_syms:
            lines.append(f".globl {s}")
            lines.append(f"{s}:")
            lines.append("  xorl %eax, %eax")
            lines.append("  xorl %edx, %edx")
            lines.append("  retq")
        lines.append("")
    if extra_tail:
        lines.append(extra_tail)
    out_path.write_text("\n".join(lines))
    print(f"Wrote {out_path.name}: {len(data_syms)} data, {len(ma_syms)} Ma, {len(fn_syms)} stub-fns, {len(custom_set)} real-impl")

foundation_tail = """
// Real Swift ABI wrappers calling GhosttyFoundationReal.c
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$sSy10FoundationE13lengthOfBytes5usingSiSSAAE8EncodingV_tF
_$sSy10FoundationE13lengthOfBytes5usingSiSSAAE8EncodingV_tF:
  movq %r13, %rdi
  jmp _pd_swift_string_utf8_len

.p2align 4
.globl _$sSS10FoundationE7cString8encodingSSSgSPys4Int8VG_SSAAE8EncodingVtcfC
_$sSS10FoundationE7cString8encodingSSSgSPys4Int8VG_SSAAE8EncodingVtcfC:
  jmp _pd_swift_string_from_cstr_opt

// macOS 26 weak-external Foundation symbols reached because PureDarwin reports macOS 26.5
.p2align 4
.globl _$sSo13NSUndoManagerC10FoundationE37_setActionNameLocalizedStringResourceyyAC0ghI0VSgF
_$sSo13NSUndoManagerC10FoundationE37_setActionNameLocalizedStringResourceyyAC0ghI0VSgF:
  retq

.p2align 4
.globl _$sSS10FoundationE11_charactersSSAA16AttributedStringV13CharacterViewV_tcfC
_$sSS10FoundationE11_charactersSSAA16AttributedStringV13CharacterViewV_tcfC:
  xorl %eax, %eax
  movabsq $0xE000000000000000, %rdx
  retq
""" + "\n" + emit_real_descriptors(
    "Foundation", "fnd",
    structs=[
        ("_$s10Foundation11MeasurementVMn", "Measurement", None),
        ("_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVMn", "Unit", None),
    ],
)

appintents_tail = emit_real_descriptors(
    "AppIntents", "ai",
    structs=[("_$s10AppIntents10IntentFileVMn", "IntentFile", None)],
    enums=[("_$s10AppIntents15IntentParameterC18DoubleControlStyleOMn", "DoubleControlStyle", None)],
    protos=[(
        "_$s10AppIntents26StaticDisplayRepresentableMp",
        "StaticDisplayRepresentable",
        [
            ("_$s10AppIntents26StaticDisplayRepresentablePAA04CasedE0Tb", 0x00000000),
            ("_$s10AppIntents26StaticDisplayRepresentablePAA04TypedE0Tb", 0x00000000),
        ],
    )],
    qomqs1=["_$s10AppIntents0A4EnumPAAE28defaultResolverSpecificationQrvpZQOMQ"],
)

coretransferable_tail = emit_real_descriptors(
    "CoreTransferable", "ct",
    protos=[
        (
            "_$s16CoreTransferable0B0Mp",
            "Transferable",
            [
                ("_$s14Representation16CoreTransferable0C0PTl", 0x00000007),
                ("_$s16CoreTransferable0B0P22transferRepresentation0D0QzvgZTq", 0x00000003),
            ],
            "Representation",
        ),
        ("_$s16CoreTransferable22TransferRepresentationMp", "TransferRepresentation", []),
    ],
)

sw_pod40 = emit_pod40_vwt()
sw_descs = emit_real_descriptors(
    "SwiftUI", "sw",
    structs=[
        ("_$s7SwiftUI13FocusedValuesVMn", "FocusedValues", None),
        ("_$s7SwiftUI14RadialGradientVMn", "RadialGradient", None, "L_pd_vw_pod40"),
        ("_$s7SwiftUI15AngularGradientVMn", "AngularGradient", None, "L_pd_vw_pod40"),
        ("_$s7SwiftUI12PointerStyleVMn", "PointerStyle", "_$s7SwiftUI12PointerStyleVMa"),
        ("_$s7SwiftUI13TextSelectionVMn", "TextSelection", "_$s7SwiftUI13TextSelectionVMa"),
        ("_$s7SwiftUI4EdgeOAAE6CornerO5StyleVMn", "Style", "_$s7SwiftUI4EdgeOAAE6CornerO5StyleVMa"),
        ("_$s7SwiftUI19ConcentricRectangleVMn", "ConcentricRectangle", "_$s7SwiftUI19ConcentricRectangleVMa"),
        ("_$s7SwiftUI13TextSelectionV7IndicesOMn", "Indices", "_$s7SwiftUI13TextSelectionV7IndicesOMa"),
    ],
    enums=[
        ("_$s7SwiftUI20MoveCommandDirectionOMn", "MoveCommandDirection", "_$s7SwiftUI20MoveCommandDirectionOMa"),
    ],
    gen1_structs=[
        ("_$s7SwiftUI12FocusedValueVMn", "FocusedValue", "_$s7SwiftUI12FocusedValueVMa"),
        ("_$s7SwiftUI19_TaskValueModifier2VMn", "_TaskValueModifier2", "_$s7SwiftUI19_TaskValueModifier2VMa"),
    ],
    protos=[
        (
            "_$s7SwiftUI12DropDelegateMp",
            "DropDelegate",
            [
                ("_$s7SwiftUI12DropDelegateP07performC04infoSbAA0C4InfoV_tFTq", 0x00000011),
                ("_$s7SwiftUI12DropDelegateP08validateC04infoSbAA0C4InfoV_tFTq", 0x00000011),
                ("_$s7SwiftUI12DropDelegateP10dropExited4infoyAA0C4InfoV_tFTq", 0x00000011),
                ("_$s7SwiftUI12DropDelegateP11dropEntered4infoyAA0C4InfoV_tFTq", 0x00000011),
                ("_$s7SwiftUI12DropDelegateP11dropUpdated4infoAA0C8ProposalVSgAA0C4InfoV_tFTq", 0x00000011),
            ],
        ),
        (
            "_$s7SwiftUI15FocusedValueKeyMp",
            "FocusedValueKey",
            [
                ("_$s5Value7SwiftUI07FocusedA3KeyPTl", 0x00000007),
            ],
            "Value",
        ),
    ],
)

sw_lines = [
    "// Real SwiftUI pass-through View modifiers + real Swift 6 TargetOpaqueTypeDescriptor (QOMQ) + FocusedValue/environmentStore",
    ".section __DATA,__data",
    ".p2align 4",
    ".section __TEXT,__text,regular,pure_instructions",
    ".p2align 4",
    "L_pd_kp_kind_writable:",
    "  movl $1, %eax",
    "  retq",
    "L_pd_kp_noop_assign:",
    "  movq %rdi, %rax",
    "  retq",
    "L_pd_kp_zero_init:",
    "  movq $0, (%rdi)",
    "  movq %rdi, %rax",
    "  retq",
    "L_pd_kp_noop_void:",
    "  retq",
    "L_pd_kp_get_tag:",
    "  xorl %eax, %eax",
    "  retq",
    ".section __DATA,__data",
    ".p2align 4",
    "L_pd_kp_noop_vwt:",
    "  .quad L_pd_kp_noop_assign",   # +0x00 initBufWithCopyOfBuf
    "  .quad L_pd_kp_noop_void",      # +0x08 destroy (noop)
    "  .quad L_pd_kp_zero_init",     # +0x10 initWithCopy -> nil
    "  .quad L_pd_kp_noop_assign",   # +0x18 assignWithCopy -> noop (don't corrupt root!)
    "  .quad L_pd_kp_zero_init",     # +0x20 initWithTake -> nil
    "  .quad L_pd_kp_noop_assign",   # +0x28 assignWithTake -> noop (don't corrupt root!)
    "  .quad L_pd_kp_get_tag",      # +0x30
    "  .quad L_pd_kp_noop_void",    # +0x38
    "  .quad 8, 8, 7, 0",            # +0x40 size, stride, flags, extraInhabitants
    ".p2align 4",
    "  .quad L_pd_kp_noop_vwt",
    "L_pd_kp_noop_meta:",
    "  .quad 0x200, 0, 0, 0",
    ".p2align 4",
    "L_pd_immortal_keypath_meta:",
    "  .quad L_pd_vw_stub",
    "L_pd_immortal_keypath_isa:",
    "  .quad 0, 0, 0, 0, 0, 0, 0, 0",   # +0x00..+0x3f
    "  .quad 0, 0, 0, 0, 0, 0, 0, 0",   # +0x40..+0x7f
    "  .quad 0, 0",                     # +0x80..+0x8f
    "  .quad L_pd_kp_kind_writable",    # +0x90: vtable -> WritableKeyPath (1)
    "  .quad 0",                        # +0x98: Root metadata
    "  .quad L_pd_kp_noop_meta",        # +0xa0: Value metadata (noop VWT!)
    "  .quad 0, 0",
    ".p2align 4",
    "L_pd_immortal_keypath_obj:",
    "  .quad L_pd_immortal_keypath_isa",
    "  .quad 0xFFFFFFFFFFFFFFFF",       # +0x08: immortal refcount
    "  .quad 0xFFFFFFFFFFFFFFFF",       # +0x10: inline offset = ~(-1) = 0!
    "  .quad 0, 0, 0, 0, 0",
    "",
    "\n".join(sw_pod40) + "\n" + sw_descs,
    ".section __TEXT,__const",
    ".p2align 2",
]

sw_lines += [
    ".section __TEXT,__text,regular,pure_instructions",
    ".p2align 4",
    "L_sw_get_wt_arg1:",
    "  movq 8(%rdi), %rax",
    "  retq",
    ".p2align 4",
    "L_sw_get_wt_arg2:",
    "  movq 16(%rdi), %rax",
    "  retq",
    ".section __DATA,__data",
    ".p2align 3",
    "L_sw_view_mp_ptr:",
    "  .quad _$s7SwiftUI4ViewMp",
    ".section __TEXT,__const",
    "L_sw_wt_arg1_mangled:",
    "  .byte 0xff, 0x09",
    "  .long L_sw_get_wt_arg1 - .",
    "  .byte 0",
    "L_sw_wt_arg2_mangled:",
    "  .byte 0xff, 0x09",
    "  .long L_sw_get_wt_arg2 - .",
    "  .byte 0",
    ".p2align 2",
]

sw_lines += [
    "L_sw_qdd_mangled:",
    "  .asciz \"qd__\"",
    "L_sw_qd0_mangled:",
    "  .asciz \"qd0__\"",
    ".p2align 2",
    "# Depth 0: extension SwiftUI.View (Kind=1 Extension, NumParams=1, NumReqs=1, NumKeyArgs=2)",
    "L_sw_view_ext_ctx:",
    "  .long 0x000000c1",
    "  .long L_sw_module_ctx - .",
    "  .long L_sw_self_mangled - .",
    "  .short 1, 1",
    "  .short 2, 0",
    "  .byte 0x80, 0, 0, 0",
    "  .long 0x00000080",
    "  .long L_sw_self_mangled - .",
    "  .long (L_sw_view_mp_ptr - .) + 1",
    ".p2align 2",
    "# Depth 1 for 1-param View methods (Kind=2 Anonymous, NumParams=1, NumReqs=1, NumKeyArgs=2)",
    "L_sw_view_fn1_ctx:",
    "  .long 0x000000c2",
    "  .long L_sw_view_ext_ctx - .",
    "  .short 1, 1",
    "  .short 2, 0",
    "  .byte 0x80, 0, 0, 0",
    "  .long 0x00000080",
    "  .long L_sw_self_mangled - .",
    "  .long (L_sw_view_mp_ptr - .) + 1",
    ".p2align 2",
    "# Depth 1 for 2-param View methods like focusedValue<Value> (Kind=2 Anonymous, NumParams=2, NumReqs=1, NumKeyArgs=3)",
    "L_sw_view_fn2_ctx:",
    "  .long 0x000000c2",
    "  .long L_sw_view_ext_ctx - .",
    "  .short 2, 1",
    "  .short 3, 0",
    "  .byte 0x80, 0x80, 0, 0",
    "  .long 0x00000080",
    "  .long L_sw_self_mangled - .",
    "  .long (L_sw_view_mp_ptr - .) + 1",
    ".p2align 2",
]

for sym in sorted(VIEW_QOMQ_1PARAM):
    sw_lines += [
        f".globl {sym}",
        f"{sym}:",
        "  .long 0x000200c4",
        "  .long L_sw_view_fn1_ctx - .",
        "  .short 2, 2",
        "  .short 4, 0",
        "  .byte 0x80, 0x80, 0, 0",
        "  .long 0x00000080",
        "  .long L_sw_self_mangled - .",
        "  .long (L_sw_view_mp_ptr - .) + 1",
        "  .long 0x00000080",
        "  .long L_sw_qdd_mangled - .",
        "  .long (L_sw_view_mp_ptr - .) + 1",
        "  .long L_sw_self_mangled - .",
        "  .long L_sw_wt_arg1_mangled - .",
    ]
for sym in sorted(VIEW_QOMQ_2PARAM):
    sw_lines += [
        f".globl {sym}",
        f"{sym}:",
        "  .long 0x000200c4",
        "  .long L_sw_view_fn2_ctx - .",
        "  .short 3, 2",
        "  .short 5, 0",
        "  .byte 0x80, 0x80, 0x80, 0",
        "  .long 0x00000080",
        "  .long L_sw_self_mangled - .",
        "  .long (L_sw_view_mp_ptr - .) + 1",
        "  .long 0x00000080",
        "  .long L_sw_qd0_mangled - .",
        "  .long (L_sw_view_mp_ptr - .) + 1",
        "  .long L_sw_self_mangled - .",
        "  .long L_sw_wt_arg2_mangled - .",
    ]

sw_lines += [
    "",
    ".section __TEXT,__text,regular,pure_instructions",
    ".p2align 4",
    ".globl _$s7Combine16ObservableObjectP7SwiftUIE16environmentStores15WritableKeyPathCyAD17EnvironmentValuesVxSgGvgZ",
    "_$s7Combine16ObservableObjectP7SwiftUIE16environmentStores15WritableKeyPathCyAD17EnvironmentValuesVxSgGvgZ:",
    "  jmp _pd_ghostty_env_store_kp",
    "",
    ".p2align 4",
    ".globl _$s7SwiftUI12FocusedValueVyACyxGs7KeyPathCyAA0C6ValuesVxSgGcfC",
    "_$s7SwiftUI12FocusedValueVyACyxGs7KeyPathCyAA0C6ValuesVxSgGcfC:",
    "  testq %rax, %rax",
    "  je 1f",
    "  movq %rdi, (%rax)",
    "1:",
    "  retq",
    "",
    ".p2align 4",
    ".globl _$s7SwiftUI12FocusedValueV7contentAC7ContentOyx_Gvg",
    "_$s7SwiftUI12FocusedValueV7contentAC7ContentOyx_Gvg:",
    "  testq %rax, %rax",
    "  je 1f",
    "  movq $0, 0(%rax)",
    "  movq $0, 8(%rax)",
    "  movw $0, 16(%rax)",
    "1:",
    "  xorl %eax, %eax",
    "  xorl %edx, %edx",
    "  retq",
    "",
]

all_pt = list(VIEW_PASSTHROUGH_1PARAM.items()) + list(VIEW_PASSTHROUGH_2PARAM.items())
for sym, (meta_reg, _wt_reg) in all_pt:
    sw_lines += [
        ".p2align 4",
        f".globl {sym}",
        f"{sym}:",
        f"  movq %{meta_reg}, %rdx",
        "  movq %rax, %rdi",
        "  movq %r13, %rsi",
        "  movq -8(%rdx), %r10",
        "  jmp *16(%r10)",
        "",
    ]

emit_asm(sm.get("/System/Library/Frameworks/CoreTransferable.framework/Versions/A/CoreTransferable", []), PROV / "CoreTransferableShims.s", "CoreTransferable.framework", CUSTOM_CORETRANSFERABLE, coretransferable_tail)
emit_asm(sm.get("/System/Library/Frameworks/AppIntents.framework/Versions/A/AppIntents", []), PROV / "GhosttyAppIntentsShims.s", "AppIntents.framework", CUSTOM_APPINTENTS, appintents_tail)
emit_asm(sm.get("/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation", []), PROV / "GhosttyFoundationSwiftShims.s", "Foundation.framework (Swift)", CUSTOM_FOUNDATION, foundation_tail)

# macOS 15/26 weak-external SwiftUI symbols reached because PureDarwin reports macOS 26.5
WEAK_SRET_ZERO_FNS = [
    "_$s7SwiftUI12PointerStyleV10grabActiveACvgZ",
    "_$s7SwiftUI12PointerStyleV12columnResize10directionsAcA19HorizontalDirectionO3SetV_tFZ",
    "_$s7SwiftUI12PointerStyleV12columnResizeACvgZ",
    "_$s7SwiftUI12PointerStyleV12verticalTextACvgZ",
    "_$s7SwiftUI12PointerStyleV14horizontalTextACvgZ",
    "_$s7SwiftUI12PointerStyleV4linkACvgZ",
    "_$s7SwiftUI12PointerStyleV7defaultACvgZ",
    "_$s7SwiftUI12PointerStyleV8grabIdleACvgZ",
    "_$s7SwiftUI12PointerStyleV9rowResize10directionsAcA17VerticalDirectionO3SetV_tFZ",
    "_$s7SwiftUI12PointerStyleV9rowResizeACvgZ",
    "_$s7SwiftUI5GlassV5clearACvgZ",
    "_$s7SwiftUI5GlassV8identityACvgZ",
    "_$s7SwiftUI19ConcentricRectangleV7corners9isUniformAcA4EdgeOAAE6CornerO5StyleV_SbtcfC",
    "_$s7SwiftUI4EdgeOAAE6CornerO5StyleV10concentric7minimumA2GSg_tFZ",
    "_$s7SwiftUI4EdgeOAAE6CornerO5StyleV14integerLiteralAGSi_tcfC",
    "_$s7SwiftUI13TextSelectionV5rangeACSnySS5IndexVG_tcfC",
    "_$s7SwiftUI13TextSelectionV7indicesAC7IndicesOvg",
    "_$s7SwiftUI9TextFieldVA2A0C0VRszrlE_4text9selection6prompt4axisACyAEGAA18LocalizedStringKeyV_AA7BindingVySSGANyAA0C9SelectionVSgGAESgAA4AxisOSgtcfC",
    "_$s7SwiftUI19_TaskValueModifier2V2id4name18executorPreference8priority6actionACyxGx_SSSch_pSgScPyyYaYAcntcfC",
]
WEAK_SCALAR_FNS = [
    "_$s7SwiftUI17VerticalDirectionO3SetV2upAEvgZ",
    "_$s7SwiftUI17VerticalDirectionO3SetV4downAEvgZ",
    "_$s7SwiftUI19HorizontalDirectionO3SetV7leadingAEvgZ",
    "_$s7SwiftUI19HorizontalDirectionO3SetV8trailingAEvgZ",
]
WEAK_DATA_STUBS = [
    "_$s7SwiftUI13TextSelectionV7IndicesO9selectionyAESnySS5IndexVGcAEmFWC",
]

# Real Swift 5/6 Protocol Conformance Descriptors (TargetProtocolConformanceDescriptor + WitnessTable + __TEXT,__swift5_proto)
# Fixes swift_conformsToProtocol / swift_getAssociatedTypeWitnessSlowImpl for:
#   - RadialGradient: ShapeStyle, View  (HighlightOverlay.Body = _ShapeView<Rectangle, RadialGradient>)
#   - AngularGradient: ShapeStyle, View (SecureInputOverlay.Body uses RadialGradient + AngularGradient)
#   - ConcentricRectangle: Shape, View  (macOS 26 weak-external Shape)
#   - _TaskValueModifier2<T>: ViewModifier (macOS 26 weak-external ViewModifier)
sw_lines += [
    "",
    "// --- Real KeyEquivalent static getters (16-byte small Swift.Character in sret %rax) + character.getter ---",
    ".section __TEXT,__text,regular,pure_instructions",
    ".p2align 4",
    ".globl _$s7SwiftUI13KeyEquivalentV3tabACvgZ",
    "_$s7SwiftUI13KeyEquivalentV3tabACvgZ:",
    "  movq $0x00000009, (%rax)",
    "  movabsq $0xE100000000000000, %rcx",
    "  movq %rcx, 8(%rax)",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI13KeyEquivalentV7upArrowACvgZ",
    "_$s7SwiftUI13KeyEquivalentV7upArrowACvgZ:",
    "  movq $0x00809CEF, (%rax)",
    "  movabsq $0xA300000000000000, %rcx",
    "  movq %rcx, 8(%rax)",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI13KeyEquivalentV9downArrowACvgZ",
    "_$s7SwiftUI13KeyEquivalentV9downArrowACvgZ:",
    "  movq $0x00819CEF, (%rax)",
    "  movabsq $0xA300000000000000, %rcx",
    "  movq %rcx, 8(%rax)",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI13KeyEquivalentV13deleteForwardACvgZ",
    "_$s7SwiftUI13KeyEquivalentV13deleteForwardACvgZ:",
    "  movq $0x00A89CEF, (%rax)",
    "  movabsq $0xA300000000000000, %rcx",
    "  movq %rcx, 8(%rax)",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI13KeyEquivalentV4homeACvgZ",
    "_$s7SwiftUI13KeyEquivalentV4homeACvgZ:",
    "  movq $0x00A99CEF, (%rax)",
    "  movabsq $0xA300000000000000, %rcx",
    "  movq %rcx, 8(%rax)",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI13KeyEquivalentV3endACvgZ",
    "_$s7SwiftUI13KeyEquivalentV3endACvgZ:",
    "  movq $0x00AB9CEF, (%rax)",
    "  movabsq $0xA300000000000000, %rcx",
    "  movq %rcx, 8(%rax)",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI13KeyEquivalentV6pageUpACvgZ",
    "_$s7SwiftUI13KeyEquivalentV6pageUpACvgZ:",
    "  movq $0x00AC9CEF, (%rax)",
    "  movabsq $0xA300000000000000, %rcx",
    "  movq %rcx, 8(%rax)",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI13KeyEquivalentV8pageDownACvgZ",
    "_$s7SwiftUI13KeyEquivalentV8pageDownACvgZ:",
    "  movq $0x00AD9CEF, (%rax)",
    "  movabsq $0xA300000000000000, %rcx",
    "  movq %rcx, 8(%rax)",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI13KeyEquivalentV9characterSJvg",
    "_$s7SwiftUI13KeyEquivalentV9characterSJvg:",
    "  pushq %rbp",
    "  movq %rsp, %rbp",
    "  pushq %r14",
    "  pushq %rbx",
    "  movq (%r13), %rbx",
    "  movq 8(%r13), %r14",
    "  movq %r14, %rdi",
    "  callq _swift_bridgeObjectRetain",
    "  movq %rbx, %rax",
    "  movq %r14, %rdx",
    "  popq %rbx",
    "  popq %r14",
    "  popq %rbp",
    "  retq",
    "",
    "// --- @frozen EventModifiers ABI wrappers (macOS SDK @frozen EventModifiers = 8-byte Int in %rax/%rdi/%rsi) ---",
    ".section __TEXT,__text,regular,pure_instructions",
    ".p2align 4",
    ".globl _$s7SwiftUI14EventModifiersV8rawValueACSi_tcfC",
    "_$s7SwiftUI14EventModifiersV8rawValueACSi_tcfC:",
    "  movq %rdi, %rax",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI14EventModifiersV8rawValueSivg",
    "_$s7SwiftUI14EventModifiersV8rawValueSivg:",
    "  movq %rdi, %rax",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI14EventModifiersV5shiftACvgZ",
    "_$s7SwiftUI14EventModifiersV5shiftACvgZ:",
    "  movl $1, %eax",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI14EventModifiersV7controlACvgZ",
    "_$s7SwiftUI14EventModifiersV7controlACvgZ:",
    "  movl $2, %eax",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI14EventModifiersV6optionACvgZ",
    "_$s7SwiftUI14EventModifiersV6optionACvgZ:",
    "  movl $4, %eax",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI14EventModifiersV7commandACvgZ",
    "_$s7SwiftUI14EventModifiersV7commandACvgZ:",
    "  movl $8, %eax",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI14EventModifiersV8capsLockACvgZ",
    "_$s7SwiftUI14EventModifiersV8capsLockACvgZ:",
    "  movl $16, %eax",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI16KeyboardShortcutV9modifiersAA14EventModifiersVvg",
    "_$s7SwiftUI16KeyboardShortcutV9modifiersAA14EventModifiersVvg:",
    "  movq 16(%r13), %rax",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI16KeyboardShortcutV_9modifiersAcA13KeyEquivalentV_AA14EventModifiersVtcfC",
    "_$s7SwiftUI16KeyboardShortcutV_9modifiersAcA13KeyEquivalentV_AA14EventModifiersVtcfC:",
    "  movups (%rdi), %xmm0",
    "  movups %xmm0, (%rax)",
    "  movq %rsi, 16(%rax)",
    "  retq",
    "",
    "// --- @frozen Gradient ABI wrappers (macOS SDK @frozen Gradient = 8-byte [Stop] passed/returned in %rax/%rdi) ---",
    ".section __TEXT,__text,regular,pure_instructions",
    ".p2align 4",
    ".globl _$s7SwiftUI8GradientV6colorsACSayAA5ColorVG_tcfC",
    "_$s7SwiftUI8GradientV6colorsACSayAA5ColorVG_tcfC:",
    "  pushq %rbp",
    "  movq %rsp, %rbp",
    "  callq _swift_bridgeObjectRelease",
    "  movq __swiftEmptyArrayStorage@GOTPCREL(%rip), %rax",
    "  popq %rbp",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI14LinearGradientV8gradient10startPoint03endG0AcA0D0V_AA04UnitG0VAJtcfC",
    "_$s7SwiftUI14LinearGradientV8gradient10startPoint03endG0AcA0D0V_AA04UnitG0VAJtcfC:",
    "  movq %rdi, (%rax)",
    "  movsd %xmm0, 8(%rax)",
    "  movsd %xmm1, 16(%rax)",
    "  movsd %xmm2, 24(%rax)",
    "  movsd %xmm3, 32(%rax)",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI14RadialGradientV8gradient6center11startRadius03endH0AcA0D0V_AA9UnitPointV12CoreGraphics7CGFloatVANtcfC",
    "_$s7SwiftUI14RadialGradientV8gradient6center11startRadius03endH0AcA0D0V_AA9UnitPointV12CoreGraphics7CGFloatVANtcfC:",
    "  pushq %rbp",
    "  movq %rsp, %rbp",
    "  pushq %rax",
    "  subq $8, %rsp",
    "  callq _swift_bridgeObjectRelease",
    "  addq $8, %rsp",
    "  popq %rax",
    "  testq %rax, %rax",
    "  je 1f",
    "  movq $0, 0(%rax)",
    "  movq $0, 8(%rax)",
    "  movq $0, 16(%rax)",
    "  movq $0, 24(%rax)",
    "  movq $0, 32(%rax)",
    "1:",
    "  xorl %eax, %eax",
    "  popq %rbp",
    "  retq",
    ".p2align 4",
    ".globl _$s7SwiftUI15AngularGradientV8gradient6center5angleAcA0D0V_AA9UnitPointVAA5AngleVtcfC",
    "_$s7SwiftUI15AngularGradientV8gradient6center5angleAcA0D0V_AA9UnitPointVAA5AngleVtcfC:",
    "  pushq %rbp",
    "  movq %rsp, %rbp",
    "  pushq %rax",
    "  subq $8, %rsp",
    "  callq _swift_bridgeObjectRelease",
    "  addq $8, %rsp",
    "  popq %rax",
    "  testq %rax, %rax",
    "  je 1f",
    "  movq $0, 0(%rax)",
    "  movq $0, 8(%rax)",
    "  movq $0, 16(%rax)",
    "  movq $0, 24(%rax)",
    "  movq $0, 32(%rax)",
    "1:",
    "  xorl %eax, %eax",
    "  popq %rbp",
    "  retq",
    "",
    "// --- Real SwiftUI Protocol Conformances (__TEXT,__swift5_proto) ---",
    ".section __DATA,__data",
    ".p2align 3",
    "L_sw_shapestyle_mp_ptr:",
    "  .quad _$s7SwiftUI10ShapeStyleMp",
    "L_sw_shape_mp_ptr:",
    "  .quad _$s7SwiftUI5ShapeMp",
    "L_sw_viewmodifier_mp_ptr:",
    "  .quad _$s7SwiftUI12ViewModifierMp",
    "",
    ".section __TEXT,__text,regular,pure_instructions",
    ".p2align 4",
    "# ShapeStyle witness thunks (exact ABI match to AnyShapeStyle/LinearGradient in SwiftUI)",
    "L_sw_shapestyle_makeview_tw:",
    "  movq %rdx, %r10",
    "  movq %r8, %rdx",
    "  movq %r9, %r8",
    "  movq %rcx, %r9",
    "  movq %r10, %rcx",
    "  jmp _$s7SwiftUI10ShapeStylePAAE9_makeView4view6inputsAA01_F7OutputsVAA11_GraphValueVyAA01_cF0Vyqd__xGG_AA01_F6InputsVtAA0C0Rd__lFZ",
    ".p2align 4",
    "L_sw_shapestyle_apply_shape_tw:",
    "  jmp _$s7SwiftUI10ShapeStylePAAE6_apply2toyAA01_cd1_C0Vz_tF",
    ".p2align 4",
    "L_sw_shapestyle_apply_type_tw:",
    "  jmp _$s7SwiftUI10ShapeStylePAAE6_apply2toyAA01_cd1_C4TypeVz_tFZ",
    ".p2align 4",
    "L_sw_shapestyle_resolve_tw:",
    "  jmp _$s7SwiftUI10ShapeStylePAA8ResolvedQzRszrlE7resolve2inxAA17EnvironmentValuesV_tF",
    "",
    "# View witness thunks delegating to SwiftUI.EmptyView: View",
    ".p2align 4",
    "L_sw_view_makeview_tw:",
    "  movq _$s7SwiftUI9EmptyViewVAA0D0AAWP@GOTPCREL(%rip), %r11",
    "  jmp *24(%r11)",
    ".p2align 4",
    "L_sw_view_makeviewlist_tw:",
    "  movq _$s7SwiftUI9EmptyViewVAA0D0AAWP@GOTPCREL(%rip), %r11",
    "  jmp *32(%r11)",
    ".p2align 4",
    "L_sw_view_viewlistcount_tw:",
    "  movq _$s7SwiftUI9EmptyViewVAA0D0AAWP@GOTPCREL(%rip), %r11",
    "  jmp *40(%r11)",
    ".p2align 4",
    ".p2align 4",
    "L_sw_emptyview_view_pwt:",
    "  movq _$s7SwiftUI9EmptyViewVAA0D0AAWP@GOTPCREL(%rip), %rax",
    "  retq",
    ".p2align 4",
    "L_sw_view_empty_body_tw:",
    "  xorl %eax, %eax",
    "  xorl %edx, %edx",
    "  retq",
    "",
    "# Shape witness thunks",
    ".p2align 4",
    "L_sw_shape_path_tw:",
    "  testq %rax, %rax",
    "  je 1f",
    "  movq $0, (%rax)",
    "1:",
    "  xorl %eax, %eax",
    "  xorl %edx, %edx",
    "  retq",
    ".p2align 4",
    "L_sw_shape_zero_tw:",
    "  xorl %eax, %eax",
    "  retq",
    ".p2align 4",
    "L_sw_shape_sizethatfits_tw:",
    "  jmp _$s7SwiftUI5ShapePAAE12sizeThatFitsySo6CGSizeVAA16ProposedViewSizeVF",
    "",
]

def emit_shapestyle_conformance(tname, mn_sym, mc_sym, wp_sym):
    return [
        ".section __TEXT,__text,regular,pure_instructions",
        ".p2align 4",
        f"L_sw_ss_{tname}_pwt:",
        f"  leaq {wp_sym}(%rip), %rax",
        "  retq",
        ".section __DATA,__data",
        ".p2align 3",
        f".globl {wp_sym}",
        f"{wp_sym}:",
        f"  .quad {mc_sym}",
        f"  .quad L_sw_ss_{tname}_pwt",
        f"  .quad L_sw_meta_{tname}",
        "  .quad L_sw_shapestyle_makeview_tw",
        "  .quad L_sw_shapestyle_apply_shape_tw",
        "  .quad L_sw_shapestyle_apply_type_tw",
        "  .quad L_sw_shapestyle_resolve_tw",
        ".section __TEXT,__const",
        ".p2align 2",
        f".globl {mc_sym}",
        f"{mc_sym}:",
        "  .long (L_sw_shapestyle_mp_ptr - .) + 1",
        f"  .long {mn_sym} - .",
        f"  .long {wp_sym} - .",
        "  .long 0",
        ".section __TEXT,__swift5_proto,regular,no_dead_strip",
        ".p2align 2",
        f"l_s5p_ss_{tname}:",
        f"  .long {mc_sym} - l_s5p_ss_{tname}",
        "",
    ]

def emit_view_conformance(mn_sym, mc_sym, wp_sym):
    return [
        ".section __DATA,__data",
        ".p2align 3",
        f".globl {wp_sym}",
        f"{wp_sym}:",
        f"  .quad {mc_sym}",
        "  .quad L_sw_emptyview_view_pwt",
        "  .quad _$s7SwiftUI9EmptyViewVN",
        "  .quad L_sw_view_makeview_tw",
        "  .quad L_sw_view_makeviewlist_tw",
        "  .quad L_sw_view_viewlistcount_tw",
        "  .quad L_sw_view_empty_body_tw",
        ".section __TEXT,__const",
        ".p2align 2",
        f".globl {mc_sym}",
        f"{mc_sym}:",
        "  .long (L_sw_view_mp_ptr - .) + 1",
        f"  .long {mn_sym} - .",
        f"  .long {wp_sym} - .",
        "  .long 0",
        ".section __TEXT,__swift5_proto,regular,no_dead_strip",
        ".p2align 2",
        f"l_s5p_v_{mc_sym}:",
        f"  .long {mc_sym} - l_s5p_v_{mc_sym}",
        "",
    ]

sw_lines += [
    ".section __DATA,__objc_imageinfo,regular,no_dead_strip",
    ".p2align 2",
    "L_sw_objc_imageinfo:",
    "  .long 0",
    "  .long 0x06030740",
    ".section __TEXT,__swift5_proto,regular,no_dead_strip",
    ".p2align 2",
    ".globl _pd_swift5_proto_begin",
    "_pd_swift5_proto_begin:",
    "",
]
# 1. RadialGradient: ShapeStyle & View
sw_lines += emit_shapestyle_conformance(
    "RadialGradient",
    "_$s7SwiftUI14RadialGradientVMn",
    "_$s7SwiftUI14RadialGradientVAA10ShapeStyleAAMc",
    "_$s7SwiftUI14RadialGradientVAA10ShapeStyleAAWP",
)
sw_lines += emit_view_conformance(
    "_$s7SwiftUI14RadialGradientVMn",
    "_$s7SwiftUI14RadialGradientVAA4ViewAAMc",
    "_$s7SwiftUI14RadialGradientVAA4ViewAAWP",
)

# 2. AngularGradient: ShapeStyle & View
sw_lines += emit_shapestyle_conformance(
    "AngularGradient",
    "_$s7SwiftUI15AngularGradientVMn",
    "_$s7SwiftUI15AngularGradientVAA10ShapeStyleAAMc",
    "_$s7SwiftUI15AngularGradientVAA10ShapeStyleAAWP",
)
sw_lines += emit_view_conformance(
    "_$s7SwiftUI15AngularGradientVMn",
    "_$s7SwiftUI15AngularGradientVAA4ViewAAMc",
    "_$s7SwiftUI15AngularGradientVAA4ViewAAWP",
)

# 3. ConcentricRectangle: View & Shape
sw_lines += emit_view_conformance(
    "_$s7SwiftUI19ConcentricRectangleVMn",
    "_$s7SwiftUI19ConcentricRectangleVAA4ViewAAMc",
    "_$s7SwiftUI19ConcentricRectangleVAA4ViewAAWP",
)
sw_lines += [
    ".section __DATA,__data",
    ".p2align 3",
    ".globl _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAWP",
    "_$s7SwiftUI19ConcentricRectangleVAA5ShapeAAWP:",
    "  .quad _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAMc",
    "  .quad 0",
    "  .quad _$s7SwiftUI19ConcentricRectangleVAA4ViewAAWP",
    "  .quad L_sw_shape_path_tw",
    "  .quad L_sw_shape_zero_tw",
    "  .quad L_sw_shape_zero_tw",
    "  .quad L_sw_shape_sizethatfits_tw",
    ".section __TEXT,__const",
    ".p2align 2",
    ".globl _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAMc",
    "_$s7SwiftUI19ConcentricRectangleVAA5ShapeAAMc:",
    "  .long (L_sw_shape_mp_ptr - .) + 1",
    "  .long _$s7SwiftUI19ConcentricRectangleVMn - .",
    "  .long _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAWP - .",
    "  .long 0",
    ".section __TEXT,__swift5_proto,regular,no_dead_strip",
    ".p2align 2",
    "l_s5p_concentric_shape:",
    "  .long _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAMc - l_s5p_concentric_shape",
    "",
]

# 4. _TaskValueModifier2<T>: ViewModifier
sw_lines += [
    ".section __DATA,__data",
    ".p2align 3",
    ".globl _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAWP",
    "_$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAWP:",
    "  .quad _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAMc",
    "  .quad L_sw_emptyview_view_pwt",
    "  .quad _$s7SwiftUI9EmptyViewVN",
    "  .quad L_sw_view_makeview_tw",
    "  .quad L_sw_view_makeviewlist_tw",
    "  .quad L_sw_view_viewlistcount_tw",
    "  .quad L_sw_view_empty_body_tw",
    ".section __TEXT,__const",
    ".p2align 2",
    ".globl _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAMc",
    "_$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAMc:",
    "  .long (L_sw_viewmodifier_mp_ptr - .) + 1",
    "  .long _$s7SwiftUI19_TaskValueModifier2VMn - .",
    "  .long _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAWP - .",
    "  .long 0",
    ".section __TEXT,__swift5_proto,regular,no_dead_strip",
    ".p2align 2",
    "l_s5p_taskval2_vm:",
    "  .long _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAMc - l_s5p_taskval2_vm",
    ".section __TEXT,__const",
    ".p2align 2",
    ".section __DATA,__data",
    ".p2align 3",
    "pd_concrete_TaskValueModifier2_ViewModifier_WP:",
    "  .quad pd_concrete_TaskValueModifier2_ViewModifier_Mc",
    "  .quad L_sw_emptyview_view_pwt",
    "  .quad _$s7SwiftUI9EmptyViewVN",
    "  .quad L_sw_view_makeview_tw",
    "  .quad L_sw_view_makeviewlist_tw",
    "  .quad L_sw_view_viewlistcount_tw",
    "  .quad L_sw_view_empty_body_tw",
    ".section __TEXT,__const",
    ".p2align 2",
    "pd_concrete_TaskValueModifier2_ViewModifier_Mc:",
    "  .long (L_sw_viewmodifier_mp_ptr - .) + 1",
    "  .long pd_concrete__TaskValueModifier2_VMn - .",
    "  .long pd_concrete_TaskValueModifier2_ViewModifier_WP - .",
    "  .long 0",
    ".section __TEXT,__swift5_proto,regular,no_dead_strip",
    ".p2align 2",
    "l_s5p_taskval2_concrete_vm:",
    "  .long pd_concrete_TaskValueModifier2_ViewModifier_Mc - l_s5p_taskval2_concrete_vm",
    ".globl _pd_swift5_proto_end",
    "_pd_swift5_proto_end:",
    "",
]
sw_lines += [".section __TEXT,__text,regular,pure_instructions"]
for sym in WEAK_SRET_ZERO_FNS:
    sw_lines += [
        ".p2align 4",
        f".globl {sym}",
        f"{sym}:",
        "  testq %rax, %rax",
        "  je 1f",
        "  movq $0, (%rax)",
        "1:",
        "  xorl %eax, %eax",
        "  xorl %edx, %edx",
        "  retq",
    ]
for sym in WEAK_SCALAR_FNS:
    sw_lines += [
        ".p2align 4",
        f".globl {sym}",
        f"{sym}:",
        "  movl $1, %eax",
        "  retq",
    ]
sw_lines += [".section __DATA,__data", ".p2align 4"]
for sym in WEAK_DATA_STUBS:
    sw_lines += [
        f".globl {sym}",
        f"{sym}:",
        "  .quad 0, 0, 0, 0, 0, 0, 0, 0",
    ]

emit_asm(sm.get("/System/Library/Frameworks/SwiftUI.framework/Versions/A/SwiftUI", []), PROV / "GhosttySwiftUIShims.s", "SwiftUI.framework", CUSTOM_SWIFTUI, "\n".join(sw_lines))
