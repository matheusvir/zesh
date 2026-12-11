; rt/stack_test.asm - F3-04 Subtask 2 frozen stack discipline test
; Link with rt/rt.asm: tools/rt_link.sh rt/stack_test.asm
; Exit 10: pass; exit 60: push/pop value or SP mismatch.
; Exit 61: nested-call, W8 preservation, result, or final-SP mismatch.
; SP initialization below is test scaffolding, not a production wrapper.

    MV SP, #0x7FFC
    MV W0, #0x7FFC
    CMP SP, W0
    BEQ init_ok
    JUMP fail_60

init_ok:
; First push pre-decrements SP and stores at 0x7FF8.
    MV W0, #0x1234
    MV W1, #4
    SUB SP, SP, W1
    STORE W0, SP
    MV W2, #0x7FF8
    CMP SP, W2
    BEQ first_push_sp_ok
    JUMP fail_60

first_push_sp_ok:
    LDD W3, #0x7FF8
    CMP W3, W0
    BEQ first_push_value_ok
    JUMP fail_60

first_push_value_ok:
; Pop loads the value before restoring SP.
    LOAD W4, SP
    ADD SP, SP, W1
    MV W2, #0x7FFC
    CMP SP, W2
    BEQ first_pop_sp_ok
    JUMP fail_60

first_pop_sp_ok:
    CMP W4, W0
    BEQ first_pop_value_ok
    JUMP fail_60

first_pop_value_ok:
; Exercise the last valid stack word without pushing below 0x7800.
    MV SP, #0x7804
    MV W0, #0x5678
    SUB SP, SP, W1
    STORE W0, SP
    MV W2, #0x7800
    CMP SP, W2
    BEQ lower_push_sp_ok
    JUMP fail_60

lower_push_sp_ok:
    LDD W3, #0x7800
    CMP W3, W0
    BEQ lower_push_value_ok
    JUMP fail_60

lower_push_value_ok:
    LOAD W4, SP
    ADD SP, SP, W1
    MV W2, #0x7804
    CMP SP, W2
    BEQ lower_pop_sp_ok
    JUMP fail_60

lower_pop_sp_ok:
    CMP W4, W0
    BEQ lower_pop_value_ok
    JUMP fail_60

lower_pop_value_ok:
    MV SP, #0x7FFC
    MV W2, #0x7FFC
    CMP SP, W2
    BEQ stack_boundary_checks_passed
    JUMP fail_60

stack_boundary_checks_passed:
; PC-relative caller link for outer; W6 retains the expected W8 for checking.
    MV W8, nested_return
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    OR W6, W8, W8
    JUMP outer

nested_return:
    CMP W8, W6
    BEQ nested_link_ok
    JUMP fail_61

nested_link_ok:
    MV W0, #7
    CMP W9, W0
    BEQ nested_result_ok
    JUMP fail_61

nested_result_ok:
    MV W0, #0x7FFC
    CMP SP, W0
    BEQ nested_sp_ok
    JUMP fail_61

nested_sp_ok:
    MV W8, #10
    SYSCALL #2

fail_60:
    MV W8, #60
    SYSCALL #2

fail_61:
    MV W8, #61
    SYSCALL #2

outer:
; Save the caller's W8 before constructing the nested call's link.
    OR W4, W8, W8
    MV W1, #4
    SUB SP, SP, W1
    STORE W8, SP
    LDD W3, #0x7FF8
    CMP W3, W4
    BEQ outer_spill_ok
    JUMP fail_61

outer_spill_ok:
    MV W8, ret_inner
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP inner

ret_inner:
    LOAD W8, SP
    MV W1, #4
    ADD SP, SP, W1
    JMPR W8

inner:
    MV W9, #7
    JMPR W8
