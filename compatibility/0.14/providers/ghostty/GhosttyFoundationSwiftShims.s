// Auto-generated x86_64 Mach-O Swift ABI shim for Foundation.framework (Swift)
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
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVSHACMc
_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVSHACMc:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVSQACMc
_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVSQACMc:
  .quad 0, 0, 0, 0, 0, 0, 0, 0
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleVAC0dE0ACMc
_$ss8DurationV10FoundationE16UnitsFormatStyleVAC0dE0ACMc:
  .quad 0, 0, 0, 0, 0, 0, 0, 0

.section __TEXT,__text,regular,pure_instructions
.p2align 4
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV09ZeroValueC15DisplayStrategyVMa
_$ss8DurationV10FoundationE16UnitsFormatStyleV09ZeroValueC15DisplayStrategyVMa:
  leaq L_pd_meta_payload(%rip), %rax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV29FractionalPartDisplayStrategyVMa
_$ss8DurationV10FoundationE16UnitsFormatStyleV29FractionalPartDisplayStrategyVMa:
  leaq L_pd_meta_payload(%rip), %rax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVMa
_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVMa:
  leaq L_pd_meta_payload(%rip), %rax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV9UnitWidthVMa
_$ss8DurationV10FoundationE16UnitsFormatStyleV9UnitWidthVMa:
  leaq L_pd_meta_payload(%rip), %rax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleVMa
_$ss8DurationV10FoundationE16UnitsFormatStyleVMa:
  leaq L_pd_meta_payload(%rip), %rax
  xorl %edx, %edx
  retq
.globl _$s10Foundation11FormatStylePAAs8DurationVAAE05UnitsbC0VRszrlE5units7allowed5width16maximumUnitCount09zeroValueE011valueLength14fractionalPartAGShyAG0J0VG_AG0J5WidthVSiSgAG04ZeromE15DisplayStrategyVAtG010FractionalqtU0VtFZ
_$s10Foundation11FormatStylePAAs8DurationVAAE05UnitsbC0VRszrlE5units7allowed5width16maximumUnitCount09zeroValueE011valueLength14fractionalPartAGShyAG0J0VG_AG0J5WidthVSiSgAG04ZeromE15DisplayStrategyVAtG010FractionalqtU0VtFZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s10Foundation11MeasurementV5value4unitACyxGSd_xtcfC
_$s10Foundation11MeasurementV5value4unitACyxGSd_xtcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$s10Foundation16AttributedStringV9localizedAcA09LocalizedC8ResourceV_tcfC
_$s10Foundation16AttributedStringV9localizedAcA09LocalizedC8ResourceV_tcfC:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$sSo13NSUndoManagerC10FoundationE12registerUndo10withTarget7handleryx_yxctRlzClF
_$sSo13NSUndoManagerC10FoundationE12registerUndo10withTarget7handleryx_yxctRlzClF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$sSo15NSKeyedArchiverC10FoundationE15encodeEncodable_6forKeyyx_SStKSERzlF
_$sSo15NSKeyedArchiverC10FoundationE15encodeEncodable_6forKeyyx_SStKSERzlF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$sSo17NSKeyedUnarchiverC10FoundationE15decodeDecodable_6forKeyxSgxm_SStSeRzlF
_$sSo17NSKeyedUnarchiverC10FoundationE15decodeDecodable_6forKeyxSgxm_SStSeRzlF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$sSo22NSMeasurementFormatterC10FoundationE6string4fromSSAC11MeasurementVyxG_tSo6NSUnitCRbzlF
_$sSo22NSMeasurementFormatterC10FoundationE6string4fromSSAC11MeasurementVyxG_tSo6NSUnitCRbzlF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$sSo7NSCoderC10FoundationE12decodeObject2of6forKeyxSgxm_SStSo8NSObjectCRbzSo8NSCodingRzlF
_$sSo7NSCoderC10FoundationE12decodeObject2of6forKeyxSgxm_SStSo8NSObjectCRbzSo8NSCodingRzlF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV09ZeroValueC15DisplayStrategyV4hideAGvgZ
_$ss8DurationV10FoundationE16UnitsFormatStyleV09ZeroValueC15DisplayStrategyV4hideAGvgZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV29FractionalPartDisplayStrategyV4hideAGvgZ
_$ss8DurationV10FoundationE16UnitsFormatStyleV29FractionalPartDisplayStrategyV4hideAGvgZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitV12millisecondsAGvgZ
_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitV12millisecondsAGvgZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitV5hoursAGvgZ
_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitV5hoursAGvgZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitV7minutesAGvgZ
_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitV7minutesAGvgZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitV7secondsAGvgZ
_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitV7secondsAGvgZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV9UnitWidthV11abbreviatedAGvgZ
_$ss8DurationV10FoundationE16UnitsFormatStyleV9UnitWidthV11abbreviatedAGvgZ:
  xorl %eax, %eax
  xorl %edx, %edx
  retq
.globl _$ss8DurationV10FoundationE9formattedy12FormatOutputQzxAC0D5StyleRzAB0D5InputRtzlF
_$ss8DurationV10FoundationE9formattedy12FormatOutputQzxAC0D5StyleRzAB0D5InputRtzlF:
  xorl %eax, %eax
  xorl %edx, %edx
  retq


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

// Real Swift TargetContextDescriptors for module Foundation
.section __TEXT,__const
.p2align 4
L_fnd_mod_name:
  .asciz "Foundation"
L_fnd_self_mangled:
  .asciz "x"
.p2align 2
L_fnd_module_ctx:
  .long 0x00000000
  .long 0x00000000
  .long L_fnd_mod_name - .

L_fnd_name_Measurement:
  .asciz "Measurement"
L_fnd_name_Unit:
  .asciz "Unit"
.section __DATA,__data
.p2align 4
L_fnd_fmeta_Measurement:
  .quad L_pd_vw_stub
L_fnd_meta_Measurement:
  .quad 0x200
  .quad _$s10Foundation11MeasurementVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_fnd_ma_Measurement:
  leaq L_fnd_meta_Measurement(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$s10Foundation11MeasurementVMn
_$s10Foundation11MeasurementVMn:
  .long 0x00000051
  .long L_fnd_module_ctx - .
  .long L_fnd_name_Measurement - .
  .long L_fnd_ma_Measurement - .
  .long 0
  .long 0
  .long 0

.section __DATA,__data
.p2align 4
L_fnd_fmeta_Unit:
  .quad L_pd_vw_stub
L_fnd_meta_Unit:
  .quad 0x200
  .quad _$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVMn
  .quad 0, 0
.section __TEXT,__text,regular,pure_instructions
.p2align 4
L_fnd_ma_Unit:
  leaq L_fnd_meta_Unit(%rip), %rax
  xorl %edx, %edx
  retq
.section __TEXT,__const
.p2align 2
.globl _$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVMn
_$ss8DurationV10FoundationE16UnitsFormatStyleV4UnitVMn:
  .long 0x00000051
  .long L_fnd_module_ctx - .
  .long L_fnd_name_Unit - .
  .long L_fnd_ma_Unit - .
  .long 0
  .long 0
  .long 0
