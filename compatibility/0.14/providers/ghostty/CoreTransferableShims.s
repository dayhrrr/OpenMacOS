// Auto-generated x86_64 Mach-O Swift ABI shim for CoreTransferable.framework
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
.globl _$s16CoreTransferable0B0P14RepresentationAC_AA08TransferC0Tn
_$s16CoreTransferable0B0P14RepresentationAC_AA08TransferC0Tn:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$s16CoreTransferable18DataRepresentationVMn
_$s16CoreTransferable18DataRepresentationVMn:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$s16CoreTransferable18DataRepresentationVyxGAA08TransferD0AAMc
_$s16CoreTransferable18DataRepresentationVyxGAA08TransferD0AAMc:
  .quad 0, 0, 0, 0, 0, 0, 0, 0

.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$s16CoreTransferable18DataRepresentationV11contentType9exporting9importingACyxG07UniformF11Identifiers6UTTypeV_10Foundation0C0VxYaYbKcxAMYaYbKctcfC
_$s16CoreTransferable18DataRepresentationV11contentType9exporting9importingACyxG07UniformF11Identifiers6UTTypeV_10Foundation0C0VxYaYbKcxAMYaYbKctcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$sSo14NSItemProviderC16CoreTransferableE04loadD04type17completionHandlerSo10NSProgressCxm_ys6ResultOyxs5Error_pGYbctAC0D0RzlF
_$sSo14NSItemProviderC16CoreTransferableE04loadD04type17completionHandlerSo10NSProgressCxm_ys6ResultOyxs5Error_pGYbctAC0D0RzlF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$sSo14NSItemProviderC16CoreTransferableE8registeryyxyYbXAAC0D0RzlF
_$sSo14NSItemProviderC16CoreTransferableE8registeryyxyYbXAAC0D0RzlF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq

// Real Swift TargetContextDescriptors for module CoreTransferable
.section __TEXT,__const
.p2align 4
L_ct_mod_name:
  .asciz "CoreTransferable"
L_ct_self_mangled:
  .asciz "x"
.p2align 2
L_ct_module_ctx:
  .long 0x00000000
  .long 0x00000000
  .long L_ct_mod_name - .

L_ct_pname_Transferable:
  .asciz "Transferable"
L_ct_passoc_Transferable:
  .asciz "Representation"
L_ct_pname_TransferRepresentation:
  .asciz "TransferRepresentation"
.section __TEXT,__const
.p2align 2
.globl _$s16CoreTransferable0B0Mp
_$s16CoreTransferable0B0Mp:
  .long 0x00030043
  .long L_ct_module_ctx - .
  .long L_ct_pname_Transferable - .
  .long 0
  .long 2
  .long L_ct_passoc_Transferable - .
.globl _$s14Representation16CoreTransferable0C0PTl
_$s14Representation16CoreTransferable0C0PTl:
  .long 0x00000007
  .long 0
.globl _$s16CoreTransferable0B0P22transferRepresentation0D0QzvgZTq
_$s16CoreTransferable0B0P22transferRepresentation0D0QzvgZTq:
  .long 0x00000003
  .long 0

.section __TEXT,__const
.p2align 2
.globl _$s16CoreTransferable22TransferRepresentationMp
_$s16CoreTransferable22TransferRepresentationMp:
  .long 0x00030043
  .long L_ct_module_ctx - .
  .long L_ct_pname_TransferRepresentation - .
  .long 0
  .long 0
  .long 0
