// Auto-generated x86_64 Mach-O Swift ABI shim for AppIntents.framework
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_pd_vw_copy8:
  movq (%rsi), %rax
  movq %rax, (%rdi)
  movq %rdi, %rax
  retq
.p2align 4
L_pd_vw_destroy:
  retq
.p2align 4
L_pd_vw_get_tag:
  xorl %eax, %eax
  testl %esi, %esi
  je 1f
  movzbl 8(%rdi), %eax
1:
  retq
.p2align 4
L_pd_vw_store_tag:
  testl %edx, %edx
  je 1f
  movb %sil, 8(%rdi)
1:
  retq

.section __DATA,__data
.p2align 4
L_pd_vw_stub:
  .quad L_pd_vw_copy8, L_pd_vw_destroy, L_pd_vw_copy8, L_pd_vw_copy8
  .quad L_pd_vw_copy8, L_pd_vw_copy8, L_pd_vw_get_tag, L_pd_vw_store_tag
  .quad 8, 8, 0x00000007, 0
.p2align 4
L_pd_meta_stub:
  .quad L_pd_vw_stub
L_pd_meta_payload:
  .quad 0x200, 0, 0, 0, 0, 0, 0, 0
.section __DATA,__data
.p2align 4
.globl _$s10AppIntents0A4EnumP8RawValueSY_s25LosslessStringConvertibleTn
_$s10AppIntents0A4EnumP8RawValueSY_s25LosslessStringConvertibleTn:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$s10AppIntents0A4EnumPAA26StaticDisplayRepresentableTb
_$s10AppIntents0A4EnumPAA26StaticDisplayRepresentableTb:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$s10AppIntents15IntentParameterC18DoubleControlStyleO7stepperyAEyx_GAGmAA01_C5ValueRzs8SendableRzlFWC
_$s10AppIntents15IntentParameterC18DoubleControlStyleO7stepperyAEyx_GAGmAA01_C5ValueRzs8SendableRzlFWC:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$s10AppIntents24CaseDisplayRepresentableP10Foundation40CustomLocalizedStringResourceConvertibleTb
_$s10AppIntents24CaseDisplayRepresentableP10Foundation40CustomLocalizedStringResourceConvertibleTb:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$s10AppIntents24CaseDisplayRepresentablePs0C8IterableTb
_$s10AppIntents24CaseDisplayRepresentablePs0C8IterableTb:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$sSayxG10AppIntents12_IntentValueA2bCRzlMc
_$sSayxG10AppIntents12_IntentValueA2bCRzlMc:
  .quad 0, 0, 0, 0, 0, 0, 0, 0

.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s10AppIntents10IntentFileVMa
_$s10AppIntents10IntentFileVMa:
  leaq L_pd_meta_payload(%rip), %rax
  xorl %edx, %edx
  retq
.globl _$s10AppIntents0A4EnumPAAE28defaultResolverSpecificationQrvgZ
_$s10AppIntents0A4EnumPAAE28defaultResolverSpecificationQrvgZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s10AppIntents10IntentFileV7fileURL10Foundation0F0VSgvg
_$s10AppIntents10IntentFileV7fileURL10Foundation0F0VSgvg:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s10AppIntents14EntityPropertyCA2A0A4Enum9ValueTypeRpzrlE5titleACyxG10Foundation23LocalizedStringResourceV_tcfC
_$s10AppIntents14EntityPropertyCA2A0A4Enum9ValueTypeRpzrlE5titleACyxG10Foundation23LocalizedStringResourceV_tcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s10AppIntents15IntentParameterCA2A0A4Enum9ValueTypeRpzrlE5title11description7default07requestF6Dialog0k14DisambiguationL023inputConnectionBehavior15supportedValuesACyxG10Foundation23LocalizedStringResourceV_AQSg09UnwrappedG0QzSgYtAA0cL0VSgAxA05InputoP0OYtSayAFGtcfC
_$s10AppIntents15IntentParameterCA2A0A4Enum9ValueTypeRpzrlE5title11description7default07requestF6Dialog0k14DisambiguationL023inputConnectionBehavior15supportedValuesACyxG10Foundation23LocalizedStringResourceV_AQSg09UnwrappedG0QzSgYtAA0cL0VSgAxA05InputoP0OYtSayAFGtcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s10AppIntents15IntentParameterCA2A0A6Entity9ValueTypeRpzrlE5title11description07requestF6Dialog0j14DisambiguationK023inputConnectionBehavior15optionsProviderACyxG10Foundation23LocalizedStringResourceV_APSgAA0cK0VSgAtA05InputnO0OYtqd__tcAA014DynamicOptionsQ0Rd__07DefaultF0_AEQYd__AFRSlufC
_$s10AppIntents15IntentParameterCA2A0A6Entity9ValueTypeRpzrlE5title11description07requestF6Dialog0j14DisambiguationK023inputConnectionBehavior15optionsProviderACyxG10Foundation23LocalizedStringResourceV_APSgAA0cK0VSgAtA05InputnO0OYtqd__tcAA014DynamicOptionsQ0Rd__07DefaultF0_AEQYd__AFRSlufC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s10AppIntents15IntentParameterCA2A0A6Entity9ValueTypeRpzrlE5title11description7default07requestF6Dialog0k14DisambiguationL023inputConnectionBehaviorACyxG10Foundation23LocalizedStringResourceV_APSg09UnwrappedG0QzSgYtAA0cL0VSgAwA05InputoP0OYttcfC
_$s10AppIntents15IntentParameterCA2A0A6Entity9ValueTypeRpzrlE5title11description7default07requestF6Dialog0k14DisambiguationL023inputConnectionBehaviorACyxG10Foundation23LocalizedStringResourceV_APSg09UnwrappedG0QzSgYtAA0cL0VSgAwA05InputoP0OYttcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s10AppIntents15IntentParameterCAASd9ValueTypeRtzrlE5title11description7default12controlStyle14inclusiveRange07requestE6Dialog23inputConnectionBehaviorACyxG10Foundation23LocalizedStringResourceV_APSg09UnwrappedF0QzSgYtAC013DoubleControlK0Oyx_GYtSd10lowerBound_Sd10upperBoundtSgYtAA0cO0VSgAA05InputqR0OYttcfC
_$s10AppIntents15IntentParameterCAASd9ValueTypeRtzrlE5title11description7default12controlStyle14inclusiveRange07requestE6Dialog23inputConnectionBehaviorACyxG10Foundation23LocalizedStringResourceV_APSg09UnwrappedF0QzSgYtAC013DoubleControlK0Oyx_GYtSd10lowerBound_Sd10upperBoundtSgYtAA0cO0VSgAA05InputqR0OYttcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s10AppIntents24CaseDisplayRepresentablePAAE23localizedStringResource10Foundation09LocalizedgH0Vvg
_$s10AppIntents24CaseDisplayRepresentablePAAE23localizedStringResource10Foundation09LocalizedgH0Vvg:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$sSS10AppIntentsE18IntentInputOptionsV12keyboardType014capitalizationG09multiline11autocorrect11smartQuotes0K6DashesA2C08KeyboardG0OYt_AC014CapitalizationG0OYtSbYtSbYtSbYtSbYttcfC
_$sSS10AppIntentsE18IntentInputOptionsV12keyboardType014capitalizationG09multiline11autocorrect11smartQuotes0K6DashesA2C08KeyboardG0OYt_AC014CapitalizationG0OYtSbYtSbYtSbYtSbYttcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq

// Real Swift TargetContextDescriptors for module AppIntents
.section __TEXT,__const
.p2align 4
L_ai_mod_name:
  .asciz "AppIntents"
L_ai_self_mangled:
  .asciz "x"
.p2align 2
L_ai_module_ctx:
  .long 0x00000000
  .long 0x00000000
  .long L_ai_mod_name - .

L_ai_name_IntentFile:
  .asciz "IntentFile"
L_ai_name_DoubleControlStyle:
  .asciz "DoubleControlStyle"
L_ai_pname_StaticDisplayRepresentable:
  .asciz "StaticDisplayRepresentable"
.section __DATA,__data
.p2align 4
L_ai_fmeta_IntentFile:
  .quad L_pd_vw_stub
L_ai_meta_IntentFile:
  .quad 0x200
  .quad _$s10AppIntents10IntentFileVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_ai_ma_IntentFile:
  leaq L_ai_meta_IntentFile(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s10AppIntents10IntentFileVMn
_$s10AppIntents10IntentFileVMn:
  .long 0x00000051
  .long L_ai_module_ctx - .
  .long L_ai_name_IntentFile - .
  .long L_ai_ma_IntentFile - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_ai_fmeta_DoubleControlStyle:
  .quad L_pd_vw_stub
L_ai_meta_DoubleControlStyle:
  .quad 0x201
  .quad _$s10AppIntents15IntentParameterC18DoubleControlStyleOMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_ai_ma_DoubleControlStyle:
  leaq L_ai_meta_DoubleControlStyle(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s10AppIntents15IntentParameterC18DoubleControlStyleOMn
_$s10AppIntents15IntentParameterC18DoubleControlStyleOMn:
  .long 0x00000052
  .long L_ai_module_ctx - .
  .long L_ai_name_DoubleControlStyle - .
  .long L_ai_ma_DoubleControlStyle - .
  .long 0
  .long 0
  .long 2

.section __TEXT,__const
.p2align 2
.globl _$s10AppIntents26StaticDisplayRepresentableMp
_$s10AppIntents26StaticDisplayRepresentableMp:
  .long 0x00030043
  .long L_ai_module_ctx - .
  .long L_ai_pname_StaticDisplayRepresentable - .
  .long 0
  .long 2
  .long 0
.globl _$s10AppIntents26StaticDisplayRepresentablePAA04CasedE0Tb
_$s10AppIntents26StaticDisplayRepresentablePAA04CasedE0Tb:
  .long 0x00000000
  .long 0
.globl _$s10AppIntents26StaticDisplayRepresentablePAA04TypedE0Tb
_$s10AppIntents26StaticDisplayRepresentablePAA04TypedE0Tb:
  .long 0x00000000
  .long 0

.section __TEXT,__const
L_ai_qdd_mangled:
  .asciz "qd__"
.p2align 2
L_ai_ext_ctx:
  .long 0x000000c1
  .long L_ai_module_ctx - .
  .long L_ai_self_mangled - .
  .short 1, 0
  .short 1, 0
  .byte 0x80, 0, 0, 0
.p2align 2
L_ai_fn1_ctx:
  .long 0x000000c2
  .long L_ai_ext_ctx - .
  .short 1, 0
  .short 1, 0
  .byte 0x80, 0, 0, 0

.section __TEXT,__const
.p2align 2
.globl _$s10AppIntents0A4EnumPAAE28defaultResolverSpecificationQrvpZQOMQ
_$s10AppIntents0A4EnumPAAE28defaultResolverSpecificationQrvpZQOMQ:
  .long 0x000100c4
  .long L_ai_fn1_ctx - .
  .short 2, 0
  .short 2, 0
  .byte 0x80, 0x80, 0, 0
  .long L_ai_self_mangled - .
