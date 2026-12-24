// Auto-generated x86_64 Mach-O Swift ABI shim for SwiftUI.framework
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
.globl _$s7SwiftUI13DropOperationO4moveyA2CmFWC
_$s7SwiftUI13DropOperationO4moveyA2CmFWC:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$s7SwiftUI13DropOperationO9forbiddenyA2CmFWC
_$s7SwiftUI13DropOperationO9forbiddenyA2CmFWC:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$s7SwiftUI20MoveCommandDirectionO2upyA2CmFWC
_$s7SwiftUI20MoveCommandDirectionO2upyA2CmFWC:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$s7SwiftUI20MoveCommandDirectionO4downyA2CmFWC
_$s7SwiftUI20MoveCommandDirectionO4downyA2CmFWC:
  .quad 0, 0, 0, 0, 0, 0, 0, 0

.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI12DropProposalVMa
_$s7SwiftUI12DropProposalVMa:
  leaq L_pd_meta_payload(%rip), %rax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI13DropOperationOMa
_$s7SwiftUI13DropOperationOMa:
  leaq L_pd_meta_payload(%rip), %rax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI11DragGestureV15minimumDistance15coordinateSpaceAC12CoreGraphics7CGFloatV_AA010CoordinateH0OtcfC
_$s7SwiftUI11DragGestureV15minimumDistance15coordinateSpaceAC12CoreGraphics7CGFloatV_AA010CoordinateH0OtcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI12DropProposalV9operationAcA0C9OperationO_tcfC
_$s7SwiftUI12DropProposalV9operationAcA0C9OperationO_tcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI12ProgressViewV5value5totalACyAA05EmptyD0VAGGqd__Sg_qd__tcAGRszAGRs_SBRd__lufC
_$s7SwiftUI12ProgressViewV5value5totalACyAA05EmptyD0VAGGqd__Sg_qd__tcAGRszAGRs_SBRd__lufC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI13FocusedValuesVy5ValueQzSgxmcAA0cE3KeyRzluig
_$s7SwiftUI13FocusedValuesVy5ValueQzSgxmcAA0cE3KeyRzluig:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI13FocusedValuesVy5ValueQzSgxmcAA0cE3KeyRzluis
_$s7SwiftUI13FocusedValuesVy5ValueQzSgxmcAA0cE3KeyRzluis:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE17accessibilityHintyACyxAEGAA18LocalizedStringKeyVF
_$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE17accessibilityHintyACyxAEGAA18LocalizedStringKeyVF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE18accessibilityValueyACyxAEGAA18LocalizedStringKeyVF
_$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE18accessibilityValueyACyxAEGAA18LocalizedStringKeyVF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE29accessibilityAdjustableActionyACyxAEGyAA0E19AdjustmentDirectionOcF
_$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE29accessibilityAdjustableActionyACyxAEGyAA0E19AdjustmentDirectionOcF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI17EnvironmentObjectV5errors5NeverOyF
_$s7SwiftUI17EnvironmentObjectV5errors5NeverOyF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI6AnchorV6SourceVAASo6CGRectVRszlE6boundsAEyAG_GvgZ
_$s7SwiftUI6AnchorV6SourceVAASo6CGRectVRszlE6boundsAEyAG_GvgZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s7SwiftUI9TextFieldVA2A0C0VRszrlE_4text16onEditingChanged0F6CommitACyAEGAA18LocalizedStringKeyV_AA7BindingVySSGySbcyyctcfC
_$s7SwiftUI9TextFieldVA2A0C0VRszrlE_4text16onEditingChanged0F6CommitACyAEGAA18LocalizedStringKeyV_AA7BindingVySSGySbcyyctcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq

// Real SwiftUI pass-through View modifiers + real Swift 6 TargetOpaqueTypeDescriptor (QOMQ) + FocusedValue/environmentStore
.section __DATA,__data
.p2align 4
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_pd_kp_kind_writable:
  movl $1, %eax
  retq
L_pd_kp_noop_assign:
  movq %rdi, %rax
  retq
L_pd_kp_zero_init:
  movq $0, (%rdi)
  movq %rdi, %rax
  retq
L_pd_kp_noop_void:
  retq
L_pd_kp_get_tag:
  xorl %eax, %eax
  retq
.section __DATA,__data
.p2align 4
L_pd_kp_noop_vwt:
  .quad L_pd_kp_noop_assign
  .quad L_pd_kp_noop_void
  .quad L_pd_kp_zero_init
  .quad L_pd_kp_noop_assign
  .quad L_pd_kp_zero_init
  .quad L_pd_kp_noop_assign
  .quad L_pd_kp_get_tag
  .quad L_pd_kp_noop_void
  .quad 8, 8, 7, 0
.p2align 4
  .quad L_pd_kp_noop_vwt
L_pd_kp_noop_meta:
  .quad 0x200, 0, 0, 0
.p2align 4
L_pd_immortal_keypath_meta:
  .quad L_pd_vw_stub
L_pd_immortal_keypath_isa:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
  .quad 0, 0, 0, 0, 0, 0, 0, 0
  .quad 0, 0
  .quad L_pd_kp_kind_writable
  .quad 0
  .quad L_pd_kp_noop_meta
  .quad 0, 0
.p2align 4
L_pd_immortal_keypath_obj:
  .quad L_pd_immortal_keypath_isa
  .quad 0xFFFFFFFFFFFFFFFF
  .quad 0xFFFFFFFFFFFFFFFF
  .quad 0, 0, 0, 0, 0

.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_pd_vw_copy40:
  movq 0(%rsi), %rax
  movq %rax, 0(%rdi)
  movq 8(%rsi), %rax
  movq %rax, 8(%rdi)
  movq 16(%rsi), %rax
  movq %rax, 16(%rdi)
  movq 24(%rsi), %rax
  movq %rax, 24(%rdi)
  movq 32(%rsi), %rax
  movq %rax, 32(%rdi)
  movq %rdi, %rax
  retq
.p2align 4
L_pd_vw_get_tag40:
  xorl %eax, %eax
  testl %esi, %esi
  je 1f
  movzbl 40(%rdi), %eax
1:
  retq
.p2align 4
L_pd_vw_store_tag40:
  testl %edx, %edx
  je 1f
  movb %sil, 40(%rdi)
1:
  retq
.p2align 4
L_pd_vw_bufcopy_box:
  pushq %rbp
  movq %rsp, %rbp
  pushq %rbx
  pushq %rax
  movq (%rsi), %rax
  movq %rax, (%rdi)
  leaq 16(%rax), %rbx
  movq %rax, %rdi
  callq _swift_retain
  movq %rbx, %rax
  addq $8, %rsp
  popq %rbx
  popq %rbp
  retq
.section __DATA,__data
.p2align 4
L_pd_vw_pod40:
  .quad L_pd_vw_bufcopy_box, L_pd_vw_destroy, L_pd_vw_copy40, L_pd_vw_copy40
  .quad L_pd_vw_copy40, L_pd_vw_copy40, L_pd_vw_get_tag40, L_pd_vw_store_tag40
  .quad 40, 40, 0x00020007, 0

// Real Swift TargetContextDescriptors for module SwiftUI
.section __TEXT,__const
.p2align 4
L_sw_mod_name:
  .asciz "SwiftUI"
L_sw_self_mangled:
  .asciz "x"
.p2align 2
L_sw_module_ctx:
  .long 0x00000000
  .long 0x00000000
  .long L_sw_mod_name - .

L_sw_name_FocusedValues:
  .asciz "FocusedValues"
L_sw_name_RadialGradient:
  .asciz "RadialGradient"
L_sw_name_AngularGradient:
  .asciz "AngularGradient"
L_sw_name_PointerStyle:
  .asciz "PointerStyle"
L_sw_name_TextSelection:
  .asciz "TextSelection"
L_sw_name_Style:
  .asciz "Style"
L_sw_name_ConcentricRectangle:
  .asciz "ConcentricRectangle"
L_sw_name_Indices:
  .asciz "Indices"
L_sw_name_MoveCommandDirection:
  .asciz "MoveCommandDirection"
L_sw_name_FocusedValue:
  .asciz "FocusedValue"
L_sw_name__TaskValueModifier2:
  .asciz "_TaskValueModifier2"
L_sw_pname_DropDelegate:
  .asciz "DropDelegate"
L_sw_pname_FocusedValueKey:
  .asciz "FocusedValueKey"
L_sw_passoc_FocusedValueKey:
  .asciz "Value"
.section __DATA,__data
.p2align 4
L_sw_fmeta_FocusedValues:
  .quad L_pd_vw_stub
L_sw_meta_FocusedValues:
  .quad 0x200
  .quad _$s7SwiftUI13FocusedValuesVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_sw_ma_FocusedValues:
  leaq L_sw_meta_FocusedValues(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI13FocusedValuesVMn
_$s7SwiftUI13FocusedValuesVMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name_FocusedValues - .
  .long L_sw_ma_FocusedValues - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_sw_fmeta_RadialGradient:
  .quad L_pd_vw_pod40
L_sw_meta_RadialGradient:
  .quad 0x200
  .quad _$s7SwiftUI14RadialGradientVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_sw_ma_RadialGradient:
  leaq L_sw_meta_RadialGradient(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI14RadialGradientVMn
_$s7SwiftUI14RadialGradientVMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name_RadialGradient - .
  .long L_sw_ma_RadialGradient - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_sw_fmeta_AngularGradient:
  .quad L_pd_vw_pod40
L_sw_meta_AngularGradient:
  .quad 0x200
  .quad _$s7SwiftUI15AngularGradientVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_sw_ma_AngularGradient:
  leaq L_sw_meta_AngularGradient(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI15AngularGradientVMn
_$s7SwiftUI15AngularGradientVMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name_AngularGradient - .
  .long L_sw_ma_AngularGradient - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_sw_fmeta_PointerStyle:
  .quad L_pd_vw_stub
L_sw_meta_PointerStyle:
  .quad 0x200
  .quad _$s7SwiftUI12PointerStyleVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI12PointerStyleVMa
_$s7SwiftUI12PointerStyleVMa:
  leaq L_sw_meta_PointerStyle(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI12PointerStyleVMn
_$s7SwiftUI12PointerStyleVMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name_PointerStyle - .
  .long _$s7SwiftUI12PointerStyleVMa - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_sw_fmeta_TextSelection:
  .quad L_pd_vw_stub
L_sw_meta_TextSelection:
  .quad 0x200
  .quad _$s7SwiftUI13TextSelectionVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI13TextSelectionVMa
_$s7SwiftUI13TextSelectionVMa:
  leaq L_sw_meta_TextSelection(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI13TextSelectionVMn
_$s7SwiftUI13TextSelectionVMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name_TextSelection - .
  .long _$s7SwiftUI13TextSelectionVMa - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_sw_fmeta_Style:
  .quad L_pd_vw_stub
L_sw_meta_Style:
  .quad 0x200
  .quad _$s7SwiftUI4EdgeOAAE6CornerO5StyleVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI4EdgeOAAE6CornerO5StyleVMa
_$s7SwiftUI4EdgeOAAE6CornerO5StyleVMa:
  leaq L_sw_meta_Style(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI4EdgeOAAE6CornerO5StyleVMn
_$s7SwiftUI4EdgeOAAE6CornerO5StyleVMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name_Style - .
  .long _$s7SwiftUI4EdgeOAAE6CornerO5StyleVMa - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_sw_fmeta_ConcentricRectangle:
  .quad L_pd_vw_stub
L_sw_meta_ConcentricRectangle:
  .quad 0x200
  .quad _$s7SwiftUI19ConcentricRectangleVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI19ConcentricRectangleVMa
_$s7SwiftUI19ConcentricRectangleVMa:
  leaq L_sw_meta_ConcentricRectangle(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI19ConcentricRectangleVMn
_$s7SwiftUI19ConcentricRectangleVMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name_ConcentricRectangle - .
  .long _$s7SwiftUI19ConcentricRectangleVMa - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_sw_fmeta_Indices:
  .quad L_pd_vw_stub
L_sw_meta_Indices:
  .quad 0x200
  .quad _$s7SwiftUI13TextSelectionV7IndicesOMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI13TextSelectionV7IndicesOMa
_$s7SwiftUI13TextSelectionV7IndicesOMa:
  leaq L_sw_meta_Indices(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI13TextSelectionV7IndicesOMn
_$s7SwiftUI13TextSelectionV7IndicesOMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name_Indices - .
  .long _$s7SwiftUI13TextSelectionV7IndicesOMa - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_sw_fmeta_MoveCommandDirection:
  .quad L_pd_vw_stub
L_sw_meta_MoveCommandDirection:
  .quad 0x201
  .quad _$s7SwiftUI20MoveCommandDirectionOMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI20MoveCommandDirectionOMa
_$s7SwiftUI20MoveCommandDirectionOMa:
  leaq L_sw_meta_MoveCommandDirection(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI20MoveCommandDirectionOMn
_$s7SwiftUI20MoveCommandDirectionOMn:
  .long 0x00000052
  .long L_sw_module_ctx - .
  .long L_sw_name_MoveCommandDirection - .
  .long _$s7SwiftUI20MoveCommandDirectionOMa - .
  .long 0
  .long 0
  .long 2

.section __DATA,__data
.p2align 4
L_sw_fmeta_FocusedValue:
  .quad L_pd_vw_stub
L_sw_meta_FocusedValue:
  .quad 0x200
  .quad pd_concrete_FocusedValue_VMn
  .quad 0, 0
.section __TEXT,__const
.p2align 2
pd_concrete_FocusedValue_VMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name_FocusedValue - .
  .long _$s7SwiftUI12FocusedValueVMa - .
  .long 0
  .long 0
  .long 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI12FocusedValueVMa
_$s7SwiftUI12FocusedValueVMa:
  leaq L_sw_meta_FocusedValue(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI12FocusedValueVMn
_$s7SwiftUI12FocusedValueVMn:
  .long 0x000000d1
  .long L_sw_module_ctx - .
  .long L_sw_name_FocusedValue - .
  .long _$s7SwiftUI12FocusedValueVMa - .
  .long 0
  .long 0
  .long 0
  .long 0
  .long 0
  .short 1, 0, 1, 0
  .byte 0x80, 0, 0, 0

.section __DATA,__data
.p2align 4
L_sw_fmeta__TaskValueModifier2:
  .quad L_pd_vw_stub
L_sw_meta__TaskValueModifier2:
  .quad 0x200
  .quad pd_concrete__TaskValueModifier2_VMn
  .quad 0, 0
.section __TEXT,__const
.p2align 2
pd_concrete__TaskValueModifier2_VMn:
  .long 0x00000051
  .long L_sw_module_ctx - .
  .long L_sw_name__TaskValueModifier2 - .
  .long _$s7SwiftUI19_TaskValueModifier2VMa - .
  .long 0
  .long 0
  .long 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI19_TaskValueModifier2VMa
_$s7SwiftUI19_TaskValueModifier2VMa:
  leaq L_sw_meta__TaskValueModifier2(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI19_TaskValueModifier2VMn
_$s7SwiftUI19_TaskValueModifier2VMn:
  .long 0x000000d1
  .long L_sw_module_ctx - .
  .long L_sw_name__TaskValueModifier2 - .
  .long _$s7SwiftUI19_TaskValueModifier2VMa - .
  .long 0
  .long 0
  .long 0
  .long 0
  .long 0
  .short 1, 0, 1, 0
  .byte 0x80, 0, 0, 0

.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI12DropDelegateMp
_$s7SwiftUI12DropDelegateMp:
  .long 0x00030043
  .long L_sw_module_ctx - .
  .long L_sw_pname_DropDelegate - .
  .long 0
  .long 5
  .long 0
.globl _$s7SwiftUI12DropDelegateP07performC04infoSbAA0C4InfoV_tFTq
_$s7SwiftUI12DropDelegateP07performC04infoSbAA0C4InfoV_tFTq:
  .long 0x00000011
  .long 0
.globl _$s7SwiftUI12DropDelegateP08validateC04infoSbAA0C4InfoV_tFTq
_$s7SwiftUI12DropDelegateP08validateC04infoSbAA0C4InfoV_tFTq:
  .long 0x00000011
  .long 0
.globl _$s7SwiftUI12DropDelegateP10dropExited4infoyAA0C4InfoV_tFTq
_$s7SwiftUI12DropDelegateP10dropExited4infoyAA0C4InfoV_tFTq:
  .long 0x00000011
  .long 0
.globl _$s7SwiftUI12DropDelegateP11dropEntered4infoyAA0C4InfoV_tFTq
_$s7SwiftUI12DropDelegateP11dropEntered4infoyAA0C4InfoV_tFTq:
  .long 0x00000011
  .long 0
.globl _$s7SwiftUI12DropDelegateP11dropUpdated4infoAA0C8ProposalVSgAA0C4InfoV_tFTq
_$s7SwiftUI12DropDelegateP11dropUpdated4infoAA0C8ProposalVSgAA0C4InfoV_tFTq:
  .long 0x00000011
  .long 0

.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI15FocusedValueKeyMp
_$s7SwiftUI15FocusedValueKeyMp:
  .long 0x00030043
  .long L_sw_module_ctx - .
  .long L_sw_pname_FocusedValueKey - .
  .long 0
  .long 1
  .long L_sw_passoc_FocusedValueKey - .
.globl _$s5Value7SwiftUI07FocusedA3KeyPTl
_$s5Value7SwiftUI07FocusedA3KeyPTl:
  .long 0x00000007
  .long 0

.section __TEXT,__const
.p2align 2
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_sw_get_wt_arg1:
  movq 8(%rdi), %rax
  retq
.p2align 4
L_sw_get_wt_arg2:
  movq 16(%rdi), %rax
  retq
.section __DATA,__data
.p2align 3
L_sw_view_mp_ptr:
  .quad _$s7SwiftUI4ViewMp
.section __TEXT,__const
L_sw_wt_arg1_mangled:
  .byte 0xff, 0x09
  .long L_sw_get_wt_arg1 - .
  .byte 0
L_sw_wt_arg2_mangled:
  .byte 0xff, 0x09
  .long L_sw_get_wt_arg2 - .
  .byte 0
.p2align 2
L_sw_qdd_mangled:
  .asciz "qd__"
L_sw_qd0_mangled:
  .asciz "qd0__"
.p2align 2
# Depth 0: extension SwiftUI.View (Kind=1 Extension, NumParams=1, NumReqs=1, NumKeyArgs=2)
L_sw_view_ext_ctx:
  .long 0x000000c1
  .long L_sw_module_ctx - .
  .long L_sw_self_mangled - .
  .short 1, 1
  .short 2, 0
  .byte 0x80, 0, 0, 0
  .long 0x00000080
  .long L_sw_self_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
.p2align 2
# Depth 1 for 1-param View methods (Kind=2 Anonymous, NumParams=1, NumReqs=1, NumKeyArgs=2)
L_sw_view_fn1_ctx:
  .long 0x000000c2
  .long L_sw_view_ext_ctx - .
  .short 1, 1
  .short 2, 0
  .byte 0x80, 0, 0, 0
  .long 0x00000080
  .long L_sw_self_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
.p2align 2
# Depth 1 for 2-param View methods like focusedValue<Value> (Kind=2 Anonymous, NumParams=2, NumReqs=1, NumKeyArgs=3)
L_sw_view_fn2_ctx:
  .long 0x000000c2
  .long L_sw_view_ext_ctx - .
  .short 2, 1
  .short 3, 0
  .byte 0x80, 0x80, 0, 0
  .long 0x00000080
  .long L_sw_self_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
.p2align 2
.globl _$s7SwiftUI4ViewPAAE10monospacedyQrSbFQOMQ
_$s7SwiftUI4ViewPAAE10monospacedyQrSbFQOMQ:
  .long 0x000200c4
  .long L_sw_view_fn1_ctx - .
  .short 2, 2
  .short 4, 0
  .byte 0x80, 0x80, 0, 0
  .long 0x00000080
  .long L_sw_self_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long 0x00000080
  .long L_sw_qdd_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long L_sw_self_mangled - .
  .long L_sw_wt_arg1_mangled - .
.globl _$s7SwiftUI4ViewPAAE12pointerStyleyQrAA07PointerE0VSgFQOMQ
_$s7SwiftUI4ViewPAAE12pointerStyleyQrAA07PointerE0VSgFQOMQ:
  .long 0x000200c4
  .long L_sw_view_fn1_ctx - .
  .short 2, 2
  .short 4, 0
  .byte 0x80, 0x80, 0, 0
  .long 0x00000080
  .long L_sw_self_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long 0x00000080
  .long L_sw_qdd_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long L_sw_self_mangled - .
  .long L_sw_wt_arg1_mangled - .
.globl _$s7SwiftUI4ViewPAAE13onMoveCommand7performQryAA0eF9DirectionOcSg_tFQOMQ
_$s7SwiftUI4ViewPAAE13onMoveCommand7performQryAA0eF9DirectionOcSg_tFQOMQ:
  .long 0x000200c4
  .long L_sw_view_fn1_ctx - .
  .short 2, 2
  .short 4, 0
  .byte 0x80, 0x80, 0, 0
  .long 0x00000080
  .long L_sw_self_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long 0x00000080
  .long L_sw_qdd_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long L_sw_self_mangled - .
  .long L_sw_wt_arg1_mangled - .
.globl _$s7SwiftUI4ViewPAAE6onDrop2of8delegateQrSay22UniformTypeIdentifiers6UTTypeVG_AA0E8Delegate_ptFQOMQ
_$s7SwiftUI4ViewPAAE6onDrop2of8delegateQrSay22UniformTypeIdentifiers6UTTypeVG_AA0E8Delegate_ptFQOMQ:
  .long 0x000200c4
  .long L_sw_view_fn1_ctx - .
  .short 2, 2
  .short 4, 0
  .byte 0x80, 0x80, 0, 0
  .long 0x00000080
  .long L_sw_self_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long 0x00000080
  .long L_sw_qdd_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long L_sw_self_mangled - .
  .long L_sw_wt_arg1_mangled - .
.globl _$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_AItlFQOMQ
_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_AItlFQOMQ:
  .long 0x000200c4
  .long L_sw_view_fn2_ctx - .
  .short 3, 2
  .short 5, 0
  .byte 0x80, 0x80, 0x80, 0
  .long 0x00000080
  .long L_sw_self_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long 0x00000080
  .long L_sw_qd0_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long L_sw_self_mangled - .
  .long L_sw_wt_arg2_mangled - .
.globl _$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_qd__tlFQOMQ
_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_qd__tlFQOMQ:
  .long 0x000200c4
  .long L_sw_view_fn2_ctx - .
  .short 3, 2
  .short 5, 0
  .byte 0x80, 0x80, 0x80, 0
  .long 0x00000080
  .long L_sw_self_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long 0x00000080
  .long L_sw_qd0_mangled - .
  .long (L_sw_view_mp_ptr - .) + 1
  .long L_sw_self_mangled - .
  .long L_sw_wt_arg2_mangled - .

.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7Combine16ObservableObjectP7SwiftUIE16environmentStores15WritableKeyPathCyAD17EnvironmentValuesVxSgGvgZ
_$s7Combine16ObservableObjectP7SwiftUIE16environmentStores15WritableKeyPathCyAD17EnvironmentValuesVxSgGvgZ:
  jmp _pd_ghostty_env_store_kp

.p2align 4
.globl _$s7SwiftUI12FocusedValueVyACyxGs7KeyPathCyAA0C6ValuesVxSgGcfC
_$s7SwiftUI12FocusedValueVyACyxGs7KeyPathCyAA0C6ValuesVxSgGcfC:
  testq %rax, %rax
  je 1f
  movq %rdi, (%rax)
1:
  retq

.p2align 4
.globl _$s7SwiftUI12FocusedValueV7contentAC7ContentOyx_Gvg
_$s7SwiftUI12FocusedValueV7contentAC7ContentOyx_Gvg:
  testq %rax, %rax
  je 1f
  movq $0, 0(%rax)
  movq $0, 8(%rax)
  movw $0, 16(%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq

.p2align 4
.globl _$s7SwiftUI4ViewPAAE10monospacedyQrSbF
_$s7SwiftUI4ViewPAAE10monospacedyQrSbF:
  movq %rsi, %rdx
  movq %rax, %rdi
  movq %r13, %rsi
  movq -8(%rdx), %r10
  jmp *16(%r10)

.p2align 4
.globl _$s7SwiftUI4ViewPAAE6onDrop2of8delegateQrSay22UniformTypeIdentifiers6UTTypeVG_AA0E8Delegate_ptF
_$s7SwiftUI4ViewPAAE6onDrop2of8delegateQrSay22UniformTypeIdentifiers6UTTypeVG_AA0E8Delegate_ptF:
  movq %rdx, %rdx
  movq %rax, %rdi
  movq %r13, %rsi
  movq -8(%rdx), %r10
  jmp *16(%r10)

.p2align 4
.globl _$s7SwiftUI4ViewPAAE13onMoveCommand7performQryAA0eF9DirectionOcSg_tF
_$s7SwiftUI4ViewPAAE13onMoveCommand7performQryAA0eF9DirectionOcSg_tF:
  movq %rdx, %rdx
  movq %rax, %rdi
  movq %r13, %rsi
  movq -8(%rdx), %r10
  jmp *16(%r10)

.p2align 4
.globl _$s7SwiftUI4ViewPAAE12pointerStyleyQrAA07PointerE0VSgF
_$s7SwiftUI4ViewPAAE12pointerStyleyQrAA07PointerE0VSgF:
  movq %rsi, %rdx
  movq %rax, %rdi
  movq %r13, %rsi
  movq -8(%rdx), %r10
  jmp *16(%r10)

.p2align 4
.globl _$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_AItlF
_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_AItlF:
  movq %rdx, %rdx
  movq %rax, %rdi
  movq %r13, %rsi
  movq -8(%rdx), %r10
  jmp *16(%r10)

.p2align 4
.globl _$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_qd__tlF
_$s7SwiftUI4ViewPAAE12focusedValueyQrs15WritableKeyPathCyAA13FocusedValuesVqd__SgG_qd__tlF:
  movq %rdx, %rdx
  movq %rax, %rdi
  movq %r13, %rsi
  movq -8(%rdx), %r10
  jmp *16(%r10)


// --- Real KeyEquivalent static getters (16-byte small Swift.Character in sret %rax) + character.getter ---
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI13KeyEquivalentV3tabACvgZ
_$s7SwiftUI13KeyEquivalentV3tabACvgZ:
  movq $0x00000009, (%rax)
  movabsq $0xE100000000000000, %rcx
  movq %rcx, 8(%rax)
  retq
.p2align 4
.globl _$s7SwiftUI13KeyEquivalentV7upArrowACvgZ
_$s7SwiftUI13KeyEquivalentV7upArrowACvgZ:
  movq $0x00809CEF, (%rax)
  movabsq $0xA300000000000000, %rcx
  movq %rcx, 8(%rax)
  retq
.p2align 4
.globl _$s7SwiftUI13KeyEquivalentV9downArrowACvgZ
_$s7SwiftUI13KeyEquivalentV9downArrowACvgZ:
  movq $0x00819CEF, (%rax)
  movabsq $0xA300000000000000, %rcx
  movq %rcx, 8(%rax)
  retq
.p2align 4
.globl _$s7SwiftUI13KeyEquivalentV13deleteForwardACvgZ
_$s7SwiftUI13KeyEquivalentV13deleteForwardACvgZ:
  movq $0x00A89CEF, (%rax)
  movabsq $0xA300000000000000, %rcx
  movq %rcx, 8(%rax)
  retq
.p2align 4
.globl _$s7SwiftUI13KeyEquivalentV4homeACvgZ
_$s7SwiftUI13KeyEquivalentV4homeACvgZ:
  movq $0x00A99CEF, (%rax)
  movabsq $0xA300000000000000, %rcx
  movq %rcx, 8(%rax)
  retq
.p2align 4
.globl _$s7SwiftUI13KeyEquivalentV3endACvgZ
_$s7SwiftUI13KeyEquivalentV3endACvgZ:
  movq $0x00AB9CEF, (%rax)
  movabsq $0xA300000000000000, %rcx
  movq %rcx, 8(%rax)
  retq
.p2align 4
.globl _$s7SwiftUI13KeyEquivalentV6pageUpACvgZ
_$s7SwiftUI13KeyEquivalentV6pageUpACvgZ:
  movq $0x00AC9CEF, (%rax)
  movabsq $0xA300000000000000, %rcx
  movq %rcx, 8(%rax)
  retq
.p2align 4
.globl _$s7SwiftUI13KeyEquivalentV8pageDownACvgZ
_$s7SwiftUI13KeyEquivalentV8pageDownACvgZ:
  movq $0x00AD9CEF, (%rax)
  movabsq $0xA300000000000000, %rcx
  movq %rcx, 8(%rax)
  retq
.p2align 4
.globl _$s7SwiftUI13KeyEquivalentV9characterSJvg
_$s7SwiftUI13KeyEquivalentV9characterSJvg:
  pushq %rbp
  movq %rsp, %rbp
  pushq %r14
  pushq %rbx
  movq (%r13), %rbx
  movq 8(%r13), %r14
  movq %r14, %rdi
  callq _swift_bridgeObjectRetain
  movq %rbx, %rax
  movq %r14, %rdx
  popq %rbx
  popq %r14
  popq %rbp
  retq

// --- @frozen EventModifiers ABI wrappers (macOS SDK @frozen EventModifiers = 8-byte Int in %rax/%rdi/%rsi) ---
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI14EventModifiersV8rawValueACSi_tcfC
_$s7SwiftUI14EventModifiersV8rawValueACSi_tcfC:
  movq %rdi, %rax
  retq
.p2align 4
.globl _$s7SwiftUI14EventModifiersV8rawValueSivg
_$s7SwiftUI14EventModifiersV8rawValueSivg:
  movq %rdi, %rax
  retq
.p2align 4
.globl _$s7SwiftUI14EventModifiersV5shiftACvgZ
_$s7SwiftUI14EventModifiersV5shiftACvgZ:
  movl $1, %eax
  retq
.p2align 4
.globl _$s7SwiftUI14EventModifiersV7controlACvgZ
_$s7SwiftUI14EventModifiersV7controlACvgZ:
  movl $2, %eax
  retq
.p2align 4
.globl _$s7SwiftUI14EventModifiersV6optionACvgZ
_$s7SwiftUI14EventModifiersV6optionACvgZ:
  movl $4, %eax
  retq
.p2align 4
.globl _$s7SwiftUI14EventModifiersV7commandACvgZ
_$s7SwiftUI14EventModifiersV7commandACvgZ:
  movl $8, %eax
  retq
.p2align 4
.globl _$s7SwiftUI14EventModifiersV8capsLockACvgZ
_$s7SwiftUI14EventModifiersV8capsLockACvgZ:
  movl $16, %eax
  retq
.p2align 4
.globl _$s7SwiftUI16KeyboardShortcutV9modifiersAA14EventModifiersVvg
_$s7SwiftUI16KeyboardShortcutV9modifiersAA14EventModifiersVvg:
  movq 16(%r13), %rax
  retq
.p2align 4
.globl _$s7SwiftUI16KeyboardShortcutV_9modifiersAcA13KeyEquivalentV_AA14EventModifiersVtcfC
_$s7SwiftUI16KeyboardShortcutV_9modifiersAcA13KeyEquivalentV_AA14EventModifiersVtcfC:
  movups (%rdi), %xmm0
  movups %xmm0, (%rax)
  movq %rsi, 16(%rax)
  retq

// --- @frozen Gradient ABI wrappers (macOS SDK @frozen Gradient = 8-byte [Stop] passed/returned in %rax/%rdi) ---
.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI8GradientV6colorsACSayAA5ColorVG_tcfC
_$s7SwiftUI8GradientV6colorsACSayAA5ColorVG_tcfC:
  pushq %rbp
  movq %rsp, %rbp
  callq _swift_bridgeObjectRelease
  movq __swiftEmptyArrayStorage@GOTPCREL(%rip), %rax
  popq %rbp
  retq
.p2align 4
.globl _$s7SwiftUI14LinearGradientV8gradient10startPoint03endG0AcA0D0V_AA04UnitG0VAJtcfC
_$s7SwiftUI14LinearGradientV8gradient10startPoint03endG0AcA0D0V_AA04UnitG0VAJtcfC:
  movq %rdi, (%rax)
  movsd %xmm0, 8(%rax)
  movsd %xmm1, 16(%rax)
  movsd %xmm2, 24(%rax)
  movsd %xmm3, 32(%rax)
  retq
.p2align 4
.globl _$s7SwiftUI14RadialGradientV8gradient6center11startRadius03endH0AcA0D0V_AA9UnitPointV12CoreGraphics7CGFloatVANtcfC
_$s7SwiftUI14RadialGradientV8gradient6center11startRadius03endH0AcA0D0V_AA9UnitPointV12CoreGraphics7CGFloatVANtcfC:
  pushq %rbp
  movq %rsp, %rbp
  pushq %rax
  subq $8, %rsp
  callq _swift_bridgeObjectRelease
  addq $8, %rsp
  popq %rax
  testq %rax, %rax
  je 1f
  movq $0, 0(%rax)
  movq $0, 8(%rax)
  movq $0, 16(%rax)
  movq $0, 24(%rax)
  movq $0, 32(%rax)
1:
  xorl %eax, %eax
  popq %rbp
  retq
.p2align 4
.globl _$s7SwiftUI15AngularGradientV8gradient6center5angleAcA0D0V_AA9UnitPointVAA5AngleVtcfC
_$s7SwiftUI15AngularGradientV8gradient6center5angleAcA0D0V_AA9UnitPointVAA5AngleVtcfC:
  pushq %rbp
  movq %rsp, %rbp
  pushq %rax
  subq $8, %rsp
  callq _swift_bridgeObjectRelease
  addq $8, %rsp
  popq %rax
  testq %rax, %rax
  je 1f
  movq $0, 0(%rax)
  movq $0, 8(%rax)
  movq $0, 16(%rax)
  movq $0, 24(%rax)
  movq $0, 32(%rax)
1:
  xorl %eax, %eax
  popq %rbp
  retq

// --- Real SwiftUI Protocol Conformances (__TEXT,__swift5_proto) ---
.section __DATA,__data
.p2align 3
L_sw_shapestyle_mp_ptr:
  .quad _$s7SwiftUI10ShapeStyleMp
L_sw_shape_mp_ptr:
  .quad _$s7SwiftUI5ShapeMp
L_sw_viewmodifier_mp_ptr:
  .quad _$s7SwiftUI12ViewModifierMp

.section __TEXT,__text,regular,pure_instructions
.p2align 4
# ShapeStyle witness thunks (exact ABI match to AnyShapeStyle/LinearGradient in SwiftUI)
L_sw_shapestyle_makeview_tw:
  movq %rdx, %r10
  movq %r8, %rdx
  movq %r9, %r8
  movq %rcx, %r9
  movq %r10, %rcx
  jmp _$s7SwiftUI10ShapeStylePAAE9_makeView4view6inputsAA01_F7OutputsVAA11_GraphValueVyAA01_cF0Vyqd__xGG_AA01_F6InputsVtAA0C0Rd__lFZ
.p2align 4
L_sw_shapestyle_apply_shape_tw:
  jmp _$s7SwiftUI10ShapeStylePAAE6_apply2toyAA01_cd1_C0Vz_tF
.p2align 4
L_sw_shapestyle_apply_type_tw:
  jmp _$s7SwiftUI10ShapeStylePAAE6_apply2toyAA01_cd1_C4TypeVz_tFZ
.p2align 4
L_sw_shapestyle_resolve_tw:
  jmp _$s7SwiftUI10ShapeStylePAA8ResolvedQzRszrlE7resolve2inxAA17EnvironmentValuesV_tF

# View witness thunks delegating to SwiftUI.EmptyView: View
.p2align 4
L_sw_view_makeview_tw:
  movq _$s7SwiftUI9EmptyViewVAA0D0AAWP@GOTPCREL(%rip), %r11
  jmp *24(%r11)
.p2align 4
L_sw_view_makeviewlist_tw:
  movq _$s7SwiftUI9EmptyViewVAA0D0AAWP@GOTPCREL(%rip), %r11
  jmp *32(%r11)
.p2align 4
L_sw_view_viewlistcount_tw:
  movq _$s7SwiftUI9EmptyViewVAA0D0AAWP@GOTPCREL(%rip), %r11
  jmp *40(%r11)
.p2align 4
.p2align 4
L_sw_emptyview_view_pwt:
  movq _$s7SwiftUI9EmptyViewVAA0D0AAWP@GOTPCREL(%rip), %rax
  retq
.p2align 4
L_sw_view_empty_body_tw:
  xorl %eax, %eax
  xorl %edx, %edx
  retq

# Shape witness thunks
.p2align 4
L_sw_shape_path_tw:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
L_sw_shape_zero_tw:
  xorl %eax, %eax
  retq
.p2align 4
L_sw_shape_sizethatfits_tw:
  jmp _$s7SwiftUI5ShapePAAE12sizeThatFitsySo6CGSizeVAA16ProposedViewSizeVF

.section __DATA,__objc_imageinfo,regular,no_dead_strip
.p2align 2
L_sw_objc_imageinfo:
  .long 0
  .long 0x06030740
.section __TEXT,__swift5_proto,regular,no_dead_strip
.p2align 2
.globl _pd_swift5_proto_begin
_pd_swift5_proto_begin:

.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_sw_ss_RadialGradient_pwt:
  leaq _$s7SwiftUI14RadialGradientVAA10ShapeStyleAAWP(%rip), %rax
  retq
.section __DATA,__data
.p2align 3
.globl _$s7SwiftUI14RadialGradientVAA10ShapeStyleAAWP
_$s7SwiftUI14RadialGradientVAA10ShapeStyleAAWP:
  .quad _$s7SwiftUI14RadialGradientVAA10ShapeStyleAAMc
  .quad L_sw_ss_RadialGradient_pwt
  .quad L_sw_meta_RadialGradient
  .quad L_sw_shapestyle_makeview_tw
  .quad L_sw_shapestyle_apply_shape_tw
  .quad L_sw_shapestyle_apply_type_tw
  .quad L_sw_shapestyle_resolve_tw
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI14RadialGradientVAA10ShapeStyleAAMc
_$s7SwiftUI14RadialGradientVAA10ShapeStyleAAMc:
  .long (L_sw_shapestyle_mp_ptr - .) + 1
  .long _$s7SwiftUI14RadialGradientVMn - .
  .long _$s7SwiftUI14RadialGradientVAA10ShapeStyleAAWP - .
  .long 0
.section __TEXT,__swift5_proto,regular,no_dead_strip
.p2align 2
l_s5p_ss_RadialGradient:
  .long _$s7SwiftUI14RadialGradientVAA10ShapeStyleAAMc - l_s5p_ss_RadialGradient

.section __DATA,__data
.p2align 3
.globl _$s7SwiftUI14RadialGradientVAA4ViewAAWP
_$s7SwiftUI14RadialGradientVAA4ViewAAWP:
  .quad _$s7SwiftUI14RadialGradientVAA4ViewAAMc
  .quad L_sw_emptyview_view_pwt
  .quad _$s7SwiftUI9EmptyViewVN
  .quad L_sw_view_makeview_tw
  .quad L_sw_view_makeviewlist_tw
  .quad L_sw_view_viewlistcount_tw
  .quad L_sw_view_empty_body_tw
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI14RadialGradientVAA4ViewAAMc
_$s7SwiftUI14RadialGradientVAA4ViewAAMc:
  .long (L_sw_view_mp_ptr - .) + 1
  .long _$s7SwiftUI14RadialGradientVMn - .
  .long _$s7SwiftUI14RadialGradientVAA4ViewAAWP - .
  .long 0
.section __TEXT,__swift5_proto,regular,no_dead_strip
.p2align 2
l_s5p_v__$s7SwiftUI14RadialGradientVAA4ViewAAMc:
  .long _$s7SwiftUI14RadialGradientVAA4ViewAAMc - l_s5p_v__$s7SwiftUI14RadialGradientVAA4ViewAAMc

.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_sw_ss_AngularGradient_pwt:
  leaq _$s7SwiftUI15AngularGradientVAA10ShapeStyleAAWP(%rip), %rax
  retq
.section __DATA,__data
.p2align 3
.globl _$s7SwiftUI15AngularGradientVAA10ShapeStyleAAWP
_$s7SwiftUI15AngularGradientVAA10ShapeStyleAAWP:
  .quad _$s7SwiftUI15AngularGradientVAA10ShapeStyleAAMc
  .quad L_sw_ss_AngularGradient_pwt
  .quad L_sw_meta_AngularGradient
  .quad L_sw_shapestyle_makeview_tw
  .quad L_sw_shapestyle_apply_shape_tw
  .quad L_sw_shapestyle_apply_type_tw
  .quad L_sw_shapestyle_resolve_tw
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI15AngularGradientVAA10ShapeStyleAAMc
_$s7SwiftUI15AngularGradientVAA10ShapeStyleAAMc:
  .long (L_sw_shapestyle_mp_ptr - .) + 1
  .long _$s7SwiftUI15AngularGradientVMn - .
  .long _$s7SwiftUI15AngularGradientVAA10ShapeStyleAAWP - .
  .long 0
.section __TEXT,__swift5_proto,regular,no_dead_strip
.p2align 2
l_s5p_ss_AngularGradient:
  .long _$s7SwiftUI15AngularGradientVAA10ShapeStyleAAMc - l_s5p_ss_AngularGradient

.section __DATA,__data
.p2align 3
.globl _$s7SwiftUI15AngularGradientVAA4ViewAAWP
_$s7SwiftUI15AngularGradientVAA4ViewAAWP:
  .quad _$s7SwiftUI15AngularGradientVAA4ViewAAMc
  .quad L_sw_emptyview_view_pwt
  .quad _$s7SwiftUI9EmptyViewVN
  .quad L_sw_view_makeview_tw
  .quad L_sw_view_makeviewlist_tw
  .quad L_sw_view_viewlistcount_tw
  .quad L_sw_view_empty_body_tw
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI15AngularGradientVAA4ViewAAMc
_$s7SwiftUI15AngularGradientVAA4ViewAAMc:
  .long (L_sw_view_mp_ptr - .) + 1
  .long _$s7SwiftUI15AngularGradientVMn - .
  .long _$s7SwiftUI15AngularGradientVAA4ViewAAWP - .
  .long 0
.section __TEXT,__swift5_proto,regular,no_dead_strip
.p2align 2
l_s5p_v__$s7SwiftUI15AngularGradientVAA4ViewAAMc:
  .long _$s7SwiftUI15AngularGradientVAA4ViewAAMc - l_s5p_v__$s7SwiftUI15AngularGradientVAA4ViewAAMc

.section __DATA,__data
.p2align 3
.globl _$s7SwiftUI19ConcentricRectangleVAA4ViewAAWP
_$s7SwiftUI19ConcentricRectangleVAA4ViewAAWP:
  .quad _$s7SwiftUI19ConcentricRectangleVAA4ViewAAMc
  .quad L_sw_emptyview_view_pwt
  .quad _$s7SwiftUI9EmptyViewVN
  .quad L_sw_view_makeview_tw
  .quad L_sw_view_makeviewlist_tw
  .quad L_sw_view_viewlistcount_tw
  .quad L_sw_view_empty_body_tw
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI19ConcentricRectangleVAA4ViewAAMc
_$s7SwiftUI19ConcentricRectangleVAA4ViewAAMc:
  .long (L_sw_view_mp_ptr - .) + 1
  .long _$s7SwiftUI19ConcentricRectangleVMn - .
  .long _$s7SwiftUI19ConcentricRectangleVAA4ViewAAWP - .
  .long 0
.section __TEXT,__swift5_proto,regular,no_dead_strip
.p2align 2
l_s5p_v__$s7SwiftUI19ConcentricRectangleVAA4ViewAAMc:
  .long _$s7SwiftUI19ConcentricRectangleVAA4ViewAAMc - l_s5p_v__$s7SwiftUI19ConcentricRectangleVAA4ViewAAMc

.section __DATA,__data
.p2align 3
.globl _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAWP
_$s7SwiftUI19ConcentricRectangleVAA5ShapeAAWP:
  .quad _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAMc
  .quad 0
  .quad _$s7SwiftUI19ConcentricRectangleVAA4ViewAAWP
  .quad L_sw_shape_path_tw
  .quad L_sw_shape_zero_tw
  .quad L_sw_shape_zero_tw
  .quad L_sw_shape_sizethatfits_tw
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAMc
_$s7SwiftUI19ConcentricRectangleVAA5ShapeAAMc:
  .long (L_sw_shape_mp_ptr - .) + 1
  .long _$s7SwiftUI19ConcentricRectangleVMn - .
  .long _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAWP - .
  .long 0
.section __TEXT,__swift5_proto,regular,no_dead_strip
.p2align 2
l_s5p_concentric_shape:
  .long _$s7SwiftUI19ConcentricRectangleVAA5ShapeAAMc - l_s5p_concentric_shape

.section __DATA,__data
.p2align 3
.globl _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAWP
_$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAWP:
  .quad _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAMc
  .quad L_sw_emptyview_view_pwt
  .quad _$s7SwiftUI9EmptyViewVN
  .quad L_sw_view_makeview_tw
  .quad L_sw_view_makeviewlist_tw
  .quad L_sw_view_viewlistcount_tw
  .quad L_sw_view_empty_body_tw
.section __TEXT,__const
.p2align 2
.globl _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAMc
_$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAMc:
  .long (L_sw_viewmodifier_mp_ptr - .) + 1
  .long _$s7SwiftUI19_TaskValueModifier2VMn - .
  .long _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAWP - .
  .long 0
.section __TEXT,__swift5_proto,regular,no_dead_strip
.p2align 2
l_s5p_taskval2_vm:
  .long _$s7SwiftUI19_TaskValueModifier2VyxGAA12ViewModifierAAMc - l_s5p_taskval2_vm
.section __TEXT,__const
.p2align 2
.section __DATA,__data
.p2align 3
pd_concrete_TaskValueModifier2_ViewModifier_WP:
  .quad pd_concrete_TaskValueModifier2_ViewModifier_Mc
  .quad L_sw_emptyview_view_pwt
  .quad _$s7SwiftUI9EmptyViewVN
  .quad L_sw_view_makeview_tw
  .quad L_sw_view_makeviewlist_tw
  .quad L_sw_view_viewlistcount_tw
  .quad L_sw_view_empty_body_tw
.section __TEXT,__const
.p2align 2
pd_concrete_TaskValueModifier2_ViewModifier_Mc:
  .long (L_sw_viewmodifier_mp_ptr - .) + 1
  .long pd_concrete__TaskValueModifier2_VMn - .
  .long pd_concrete_TaskValueModifier2_ViewModifier_WP - .
  .long 0
.section __TEXT,__swift5_proto,regular,no_dead_strip
.p2align 2
l_s5p_taskval2_concrete_vm:
  .long pd_concrete_TaskValueModifier2_ViewModifier_Mc - l_s5p_taskval2_concrete_vm
.globl _pd_swift5_proto_end
_pd_swift5_proto_end:

.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s7SwiftUI12PointerStyleV10grabActiveACvgZ
_$s7SwiftUI12PointerStyleV10grabActiveACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI12PointerStyleV12columnResize10directionsAcA19HorizontalDirectionO3SetV_tFZ
_$s7SwiftUI12PointerStyleV12columnResize10directionsAcA19HorizontalDirectionO3SetV_tFZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI12PointerStyleV12columnResizeACvgZ
_$s7SwiftUI12PointerStyleV12columnResizeACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI12PointerStyleV12verticalTextACvgZ
_$s7SwiftUI12PointerStyleV12verticalTextACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI12PointerStyleV14horizontalTextACvgZ
_$s7SwiftUI12PointerStyleV14horizontalTextACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI12PointerStyleV4linkACvgZ
_$s7SwiftUI12PointerStyleV4linkACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI12PointerStyleV7defaultACvgZ
_$s7SwiftUI12PointerStyleV7defaultACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI12PointerStyleV8grabIdleACvgZ
_$s7SwiftUI12PointerStyleV8grabIdleACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI12PointerStyleV9rowResize10directionsAcA17VerticalDirectionO3SetV_tFZ
_$s7SwiftUI12PointerStyleV9rowResize10directionsAcA17VerticalDirectionO3SetV_tFZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI12PointerStyleV9rowResizeACvgZ
_$s7SwiftUI12PointerStyleV9rowResizeACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI5GlassV5clearACvgZ
_$s7SwiftUI5GlassV5clearACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI5GlassV8identityACvgZ
_$s7SwiftUI5GlassV8identityACvgZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI19ConcentricRectangleV7corners9isUniformAcA4EdgeOAAE6CornerO5StyleV_SbtcfC
_$s7SwiftUI19ConcentricRectangleV7corners9isUniformAcA4EdgeOAAE6CornerO5StyleV_SbtcfC:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI4EdgeOAAE6CornerO5StyleV10concentric7minimumA2GSg_tFZ
_$s7SwiftUI4EdgeOAAE6CornerO5StyleV10concentric7minimumA2GSg_tFZ:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI4EdgeOAAE6CornerO5StyleV14integerLiteralAGSi_tcfC
_$s7SwiftUI4EdgeOAAE6CornerO5StyleV14integerLiteralAGSi_tcfC:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI13TextSelectionV5rangeACSnySS5IndexVG_tcfC
_$s7SwiftUI13TextSelectionV5rangeACSnySS5IndexVG_tcfC:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI13TextSelectionV7indicesAC7IndicesOvg
_$s7SwiftUI13TextSelectionV7indicesAC7IndicesOvg:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI9TextFieldVA2A0C0VRszrlE_4text9selection6prompt4axisACyAEGAA18LocalizedStringKeyV_AA7BindingVySSGANyAA0C9SelectionVSgGAESgAA4AxisOSgtcfC
_$s7SwiftUI9TextFieldVA2A0C0VRszrlE_4text9selection6prompt4axisACyAEGAA18LocalizedStringKeyV_AA7BindingVySSGANyAA0C9SelectionVSgGAESgAA4AxisOSgtcfC:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI19_TaskValueModifier2V2id4name18executorPreference8priority6actionACyxGx_SSSch_pSgScPyyYaYAcntcfC
_$s7SwiftUI19_TaskValueModifier2V2id4name18executorPreference8priority6actionACyxGx_SSSch_pSgScPyyYaYAcntcfC:
  testq %rax, %rax
  je 1f
  movq $0, (%rax)
1:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.p2align 4
.globl _$s7SwiftUI17VerticalDirectionO3SetV2upAEvgZ
_$s7SwiftUI17VerticalDirectionO3SetV2upAEvgZ:
  movl $1, %eax
  retq
.p2align 4
.globl _$s7SwiftUI17VerticalDirectionO3SetV4downAEvgZ
_$s7SwiftUI17VerticalDirectionO3SetV4downAEvgZ:
  movl $1, %eax
  retq
.p2align 4
.globl _$s7SwiftUI19HorizontalDirectionO3SetV7leadingAEvgZ
_$s7SwiftUI19HorizontalDirectionO3SetV7leadingAEvgZ:
  movl $1, %eax
  retq
.p2align 4
.globl _$s7SwiftUI19HorizontalDirectionO3SetV8trailingAEvgZ
_$s7SwiftUI19HorizontalDirectionO3SetV8trailingAEvgZ:
  movl $1, %eax
  retq
.section __DATA,__data
.p2align 4
.globl _$s7SwiftUI13TextSelectionV7IndicesO9selectionyAESnySS5IndexVGcAEmFWC
_$s7SwiftUI13TextSelectionV7IndicesO9selectionyAESnySS5IndexVGcAEmFWC:
  .quad 0, 0, 0, 0, 0, 0, 0, 0