; rt/const_test.asm - inline 32-bit constant materialization acceptance test
; Link with rt/rt.asm: tools/rt_link.sh rt/const_test.asm
; Exit 10: pass; 60: materialized value differs from independent byte fixture.
; Output words: 0x7000 onward; expected little-endian bytes: 0x7100 onward.

    MV W6, #1

; Case 1: 0x00000000
    MV W7, #0x0000
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x0000
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7000
    MV W3, #0x7100
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7100
    LDD W4, #0x7000
    CMP W4, W5
    BEQ case_1_ok
    JUMP fail_60
case_1_ok:

; Case 2: 0x00000001
    MV W7, #0x0000
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x0001
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7004
    MV W3, #0x7104
    MV W4, #1
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7104
    LDD W4, #0x7004
    CMP W4, W5
    BEQ case_2_ok
    JUMP fail_60
case_2_ok:

; Case 3: 0x00007FFF
    MV W7, #0x0000
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x7FFF
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7008
    MV W3, #0x7108
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #127
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7108
    LDD W4, #0x7008
    CMP W4, W5
    BEQ case_3_ok
    JUMP fail_60
case_3_ok:

; Case 4: 0x00008000
    MV W7, #0x0000
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x8000
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x700C
    MV W3, #0x710C
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #128
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x710C
    LDD W4, #0x700C
    CMP W4, W5
    BEQ case_4_ok
    JUMP fail_60
case_4_ok:

; Case 5: 0x00010000
    MV W7, #0x0001
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x0000
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7010
    MV W3, #0x7110
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #1
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7110
    LDD W4, #0x7010
    CMP W4, W5
    BEQ case_5_ok
    JUMP fail_60
case_5_ok:

; Case 6: 0x7FFFFFFF
    MV W7, #0x7FFF
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0xFFFF
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7014
    MV W3, #0x7114
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #127
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7114
    LDD W4, #0x7014
    CMP W4, W5
    BEQ case_6_ok
    JUMP fail_60
case_6_ok:

; Case 7: 0x80000000
    MV W7, #0x8000
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x0000
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7018
    MV W3, #0x7118
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #128
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7118
    LDD W4, #0x7018
    CMP W4, W5
    BEQ case_7_ok
    JUMP fail_60
case_7_ok:

; Case 8: 0x12345678
    MV W7, #0x1234
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x5678
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x701C
    MV W3, #0x711C
    MV W4, #120
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #86
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #52
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #18
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x711C
    LDD W4, #0x701C
    CMP W4, W5
    BEQ case_8_ok
    JUMP fail_60
case_8_ok:

; Case 9: 0x0000FFFF
    MV W7, #0x0000
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0xFFFF
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7020
    MV W3, #0x7120
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7120
    LDD W4, #0x7020
    CMP W4, W5
    BEQ case_9_ok
    JUMP fail_60
case_9_ok:

; Case 10: 0x80000001
    MV W7, #0x8000
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x0001
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7024
    MV W3, #0x7124
    MV W4, #1
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #128
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7124
    LDD W4, #0x7024
    CMP W4, W5
    BEQ case_10_ok
    JUMP fail_60
case_10_ok:

; Case 11: 0xFFFF0000
    MV W7, #0xFFFF
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x0000
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7028
    MV W3, #0x7128
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #0
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7128
    LDD W4, #0x7028
    CMP W4, W5
    BEQ case_11_ok
    JUMP fail_60
case_11_ok:

; Case 12: 0xFFFFFFFF
    MV W7, #0xFFFF
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0xFFFF
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x702C
    MV W3, #0x712C
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #255
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x712C
    LDD W4, #0x702C
    CMP W4, W5
    BEQ case_12_ok
    JUMP fail_60
case_12_ok:

; Case 13: 0xDEADBEEF
    MV W7, #0xDEAD
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0xBEEF
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    STRD W7, #0x7030
    MV W3, #0x7130
    MV W4, #239
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #190
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #173
    STRB W4, W3
    ADD W3, W3, W6
    MV W4, #222
    STRB W4, W3
    ADD W3, W3, W6
    LDD W5, #0x7130
    LDD W4, #0x7030
    CMP W4, W5
    BEQ case_13_ok
    JUMP fail_60
case_13_ok:

pass:
    MV W8, #10
    SYSCALL #2
fail_60:
    MV W8, #60
    SYSCALL #2