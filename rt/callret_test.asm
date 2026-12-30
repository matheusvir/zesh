; rt/callret_test.asm - PC-relative call/return acceptance test
; Link with rt/rt.asm: tools/rt_link.sh rt/callret_test.asm
; Exit 10: all call, return-address, result, and strlen checks pass.
; Exit 60: a controlled result or return-address check failed.

; This first jump skips the earlier leaf so execution enters the main body.
    JUMP main

; Earlier leaf for the backward-call case.
backward_leaf:
    MV W1, #42
    ADD W9, W7, W1
    JMPR W8

main:
; Case 1: call a forward leaf from this nonzero image position.
    MV W7, #5
    MV W8, ret_forward
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP forward_leaf
ret_forward:
    MV W1, #8
    SUB W1, PC, W1
    CMP W8, W1
    BEQ forward_link_ok
    JUMP fail_60
forward_link_ok:
    MV W3, #47
    CMP W9, W3
    BEQ backward_case
    JUMP fail_60

; Case 2: call backward to the leaf preceding main.
backward_case:
    MV W7, #8
    MV W8, ret_backward
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP backward_leaf
ret_backward:
    MV W1, #8
    SUB W1, PC, W1
    CMP W8, W1
    BEQ backward_link_ok
    JUMP fail_60
backward_link_ok:
    MV W3, #50
    CMP W9, W3
    BEQ repeated_call_1
    JUMP fail_60

; Case 3: two consecutive calls to the same leaf.
repeated_call_1:
    MV W7, #100
    MV W8, ret_repeated_1
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shared_leaf
ret_repeated_1:
    MV W1, #8
    SUB W1, PC, W1
    CMP W8, W1
    BEQ repeated_link_1_ok
    JUMP fail_60
repeated_link_1_ok:
    MV W3, #142
    CMP W9, W3
    BEQ repeated_call_2
    JUMP fail_60

repeated_call_2:
    MV W7, #1
    MV W8, ret_repeated_2
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shared_leaf
ret_repeated_2:
    MV W1, #8
    SUB W1, PC, W1
    CMP W8, W1
    BEQ repeated_link_2_ok
    JUMP fail_60
repeated_link_2_ok:
    MV W3, #43
    CMP W9, W3
    BEQ strlen_case
    JUMP fail_60

; Case 4: interoperate with the runtime's NUL-terminated rt_strlen.
strlen_case:
    MV W2, #0x7000
    MV W3, #97
    STRB W3, W2
    MV W1, #1
    ADD W2, W2, W1
    MV W3, #98
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #99
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #0
    STRB W3, W2
    MV W7, #0x7000
    MV W8, ret_strlen
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strlen
ret_strlen:
    MV W1, #8
    SUB W1, PC, W1
    CMP W8, W1
    BEQ strlen_link_ok
    JUMP fail_60
strlen_link_ok:
    MV W3, #3
    CMP W9, W3
    BEQ padding_case
    JUMP fail_60

; Case 5: two harmless instructions separate the call JUMP and return label.
; Return-link validation at ret_padding proves the callee resumed at the label.
padding_case:
    MV W7, #1
    MV W8, ret_padding
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP forward_leaf
    MV W0, #0
    OR W0, W0, W0
ret_padding:
    MV W1, #8
    SUB W1, PC, W1
    CMP W8, W1
    BEQ padding_link_ok
    JUMP fail_60
padding_link_ok:
    MV W3, #43
    CMP W9, W3
    BEQ pass
    JUMP fail_60

; Forward-call leaf for cases 1 and 5.
forward_leaf:
    MV W1, #42
    ADD W9, W7, W1
    JMPR W8

; Shared leaf for the consecutive-call case.
shared_leaf:
    MV W1, #42
    ADD W9, W7, W1
    JMPR W8

pass:
    MV W8, #10
    SYSCALL #2
fail_60:
    MV W8, #60
    SYSCALL #2
