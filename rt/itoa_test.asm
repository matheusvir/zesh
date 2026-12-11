; rt/itoa_test.asm - unsigned rt_itoa integration test
; Link with rt/rt.asm: tools/rt_link.sh rt/itoa_test.asm
; Exit 10: pass; 60: string mismatch; 61: pointer, NUL, SP, or W6 mismatch.
; Buffer: 0x6E00..0x6E0A; expected strings: 0x6E20 onward.

    MV W1, #1
    MV W0, #0

    ; Write all expected NUL-terminated strings in guest memory.
    MV W2, #0x6E20
    MV W3, #48
    STRB W3, W2
    ADD W2, W2, W1
    STRB W0, W2

    MV W2, #0x6E30
    MV W3, #49
    STRB W3, W2
    ADD W2, W2, W1
    STRB W0, W2

    MV W2, #0x6E40
    MV W3, #52
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #50
    STRB W3, W2
    ADD W2, W2, W1
    STRB W0, W2

    MV W2, #0x6E50
    MV W3, #57
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #57
    STRB W3, W2
    ADD W2, W2, W1
    STRB W3, W2
    ADD W2, W2, W1
    STRB W0, W2

    MV W2, #0x6E60
    MV W3, #49
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #48
    STRB W3, W2
    ADD W2, W2, W1
    STRB W3, W2
    ADD W2, W2, W1
    STRB W3, W2
    ADD W2, W2, W1
    STRB W0, W2

    MV W2, #0x6E70
    MV W3, #54
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #53
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #53
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #51
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #53
    STRB W3, W2
    ADD W2, W2, W1
    STRB W0, W2

    MV W2, #0x6E80
    MV W3, #50
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #49
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #52
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #55
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #52
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #56
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #51
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #54
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #52
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #55
    STRB W3, W2
    ADD W2, W2, W1
    STRB W0, W2

    MV W2, #0x6E90
    MV W3, #50
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #49
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #52
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #55
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #52
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #56
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #51
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #54
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #52
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #56
    STRB W3, W2
    ADD W2, W2, W1
    MV W0, #0
    STRB W0, W2

    MV W2, #0x6EA0
    MV W3, #52
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #50
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #57
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #52
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #57
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #54
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #55
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #50
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #57
    STRB W3, W2
    ADD W2, W2, W1
    MV W3, #53
    STRB W3, W2
    ADD W2, W2, W1
    MV W0, #0
    STRB W0, W2

; Each case fills the destination with 0xAA, saves SP in memory, calls itoa,
; validates W6/SP/NUL/pointer/sentinel, then compares the complete string.
case_0:
    MV W0, #170
    MV W2, #0x6E00
    MV W1, #1
    MV W4, #11
    MV W3, #0
fill_0:
    STRB W0, W2
    ADD W2, W2, W1
    SUB W4, W4, W1
    CMP W4, W3
    BGT fill_0
    STRD SP, #0x6DF0
    MV W7, #0
    MV W6, #0x6E0B
    MV W8, ret_0
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_itoa
ret_0:
    OR W5, W9, W9
    MV W3, #0x6E0B
    CMP W6, W3
    BEQ w6_0_ok
    JUMP fail_61
w6_0_ok:
    MV W3, #0x6DF0
    LDD W3, #0x6DF0
    CMP SP, W3
    BEQ sp_0_ok
    JUMP fail_61
sp_0_ok:
    MV W3, #0x6E0A
    LDB W4, W3
    MV W3, #0
    CMP W4, W3
    BEQ nul_0_ok
    JUMP fail_61
nul_0_ok:
    MV W3, #0x6E09
    CMP W5, W3
    BEQ sentinel_0
    JUMP fail_61
sentinel_0:
    MV W3, #0x6E00
    CMP W5, W3
    BEQ cmp_0
    MV W3, #1
    SUB W3, W5, W3
    LDB W4, W3
    MV W3, #170
    CMP W4, W3
    BEQ cmp_0
    JUMP fail_61
cmp_0:
    OR W7, W5, W5
    MV W6, #0x6E20
    MV W8, ret_cmp_0
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strcmp
ret_cmp_0:
    MV W3, #0
    CMP W9, W3
    BEQ case_1
    JUMP fail_60

case_1:
    MV W0, #170
    MV W2, #0x6E00
    MV W1, #1
    MV W4, #11
    MV W3, #0
fill_1:
    STRB W0, W2
    ADD W2, W2, W1
    SUB W4, W4, W1
    CMP W4, W3
    BGT fill_1
    STRD SP, #0x6DF0
    MV W7, #1
    MV W6, #0x6E0B
    MV W8, ret_1
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_itoa
ret_1:
    OR W5, W9, W9
    MV W3, #0x6E0B
    CMP W6, W3
    BEQ w6_1_ok
    JUMP fail_61
w6_1_ok:
    LDD W3, #0x6DF0
    CMP SP, W3
    BEQ sp_1_ok
    JUMP fail_61
sp_1_ok:
    MV W3, #0x6E0A
    LDB W4, W3
    MV W3, #0
    CMP W4, W3
    BEQ nul_1_ok
    JUMP fail_61
nul_1_ok:
    MV W3, #0x6E09
    CMP W5, W3
    BEQ sentinel_1
    JUMP fail_61
sentinel_1:
    MV W3, #0x6E00
    CMP W5, W3
    BEQ cmp_1
    MV W3, #1
    SUB W3, W5, W3
    LDB W4, W3
    MV W3, #170
    CMP W4, W3
    BEQ cmp_1
    JUMP fail_61
cmp_1:
    OR W7, W5, W5
    MV W6, #0x6E30
    MV W8, ret_cmp_1
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strcmp
ret_cmp_1:
    MV W3, #0
    CMP W9, W3
    BEQ case_42
    JUMP fail_60

case_42:
    MV W0, #170
    MV W2, #0x6E00
    MV W1, #1
    MV W4, #11
    MV W3, #0
fill_42:
    STRB W0, W2
    ADD W2, W2, W1
    SUB W4, W4, W1
    CMP W4, W3
    BGT fill_42
    STRD SP, #0x6DF0
    MV W7, #42
    MV W6, #0x6E0B
    MV W8, ret_42
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_itoa
ret_42:
    OR W5, W9, W9
    MV W3, #0x6E0B
    CMP W6, W3
    BEQ w6_42_ok
    JUMP fail_61
w6_42_ok:
    LDD W3, #0x6DF0
    CMP SP, W3
    BEQ sp_42_ok
    JUMP fail_61
sp_42_ok:
    MV W3, #0x6E0A
    LDB W4, W3
    MV W3, #0
    CMP W4, W3
    BEQ nul_42_ok
    JUMP fail_61
nul_42_ok:
    MV W3, #0x6E08
    CMP W5, W3
    BEQ sentinel_42
    JUMP fail_61
sentinel_42:
    MV W3, #0x6E00
    CMP W5, W3
    BEQ cmp_42
    MV W3, #1
    SUB W3, W5, W3
    LDB W4, W3
    MV W3, #170
    CMP W4, W3
    BEQ cmp_42
    JUMP fail_61
cmp_42:
    OR W7, W5, W5
    MV W6, #0x6E40
    MV W8, ret_cmp_42
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strcmp
ret_cmp_42:
    MV W3, #0
    CMP W9, W3
    BEQ case_999
    JUMP fail_60

case_999:
    MV W0, #170
    MV W2, #0x6E00
    MV W1, #1
    MV W4, #11
    MV W3, #0
fill_999:
    STRB W0, W2
    ADD W2, W2, W1
    SUB W4, W4, W1
    CMP W4, W3
    BGT fill_999
    STRD SP, #0x6DF0
    MV W7, #999
    MV W6, #0x6E0B
    MV W8, ret_999
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_itoa
ret_999:
    OR W5, W9, W9
    MV W3, #0x6E0B
    CMP W6, W3
    BEQ w6_999_ok
    JUMP fail_61
w6_999_ok:
    LDD W3, #0x6DF0
    CMP SP, W3
    BEQ sp_999_ok
    JUMP fail_61
sp_999_ok:
    MV W3, #0x6E0A
    LDB W4, W3
    MV W3, #0
    CMP W4, W3
    BEQ nul_999_ok
    JUMP fail_61
nul_999_ok:
    MV W3, #0x6E07
    CMP W5, W3
    BEQ sentinel_999
    JUMP fail_61
sentinel_999:
    MV W3, #0x6E00
    CMP W5, W3
    BEQ cmp_999
    MV W3, #1
    SUB W3, W5, W3
    LDB W4, W3
    MV W3, #170
    CMP W4, W3
    BEQ cmp_999
    JUMP fail_61
cmp_999:
    OR W7, W5, W5
    MV W6, #0x6E50
    MV W8, ret_cmp_999
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strcmp
ret_cmp_999:
    MV W3, #0
    CMP W9, W3
    BEQ case_1000
    JUMP fail_60

case_1000:
    MV W0, #170
    MV W2, #0x6E00
    MV W1, #1
    MV W4, #11
    MV W3, #0
fill_1000:
    STRB W0, W2
    ADD W2, W2, W1
    SUB W4, W4, W1
    CMP W4, W3
    BGT fill_1000
    STRD SP, #0x6DF0
    MV W7, #1000
    MV W6, #0x6E0B
    MV W8, ret_1000
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_itoa
ret_1000:
    OR W5, W9, W9
    MV W3, #0x6E0B
    CMP W6, W3
    BEQ w6_1000_ok
    JUMP fail_61
w6_1000_ok:
    LDD W3, #0x6DF0
    CMP SP, W3
    BEQ sp_1000_ok
    JUMP fail_61
sp_1000_ok:
    MV W3, #0x6E0A
    LDB W4, W3
    MV W3, #0
    CMP W4, W3
    BEQ nul_1000_ok
    JUMP fail_61
nul_1000_ok:
    MV W3, #0x6E06
    CMP W5, W3
    BEQ sentinel_1000
    JUMP fail_61
sentinel_1000:
    MV W3, #0x6E00
    CMP W5, W3
    BEQ cmp_1000
    MV W3, #1
    SUB W3, W5, W3
    LDB W4, W3
    MV W3, #170
    CMP W4, W3
    BEQ cmp_1000
    JUMP fail_61
cmp_1000:
    OR W7, W5, W5
    MV W6, #0x6E60
    MV W8, ret_cmp_1000
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strcmp
ret_cmp_1000:
    MV W3, #0
    CMP W9, W3
    BEQ case_65535
    JUMP fail_60

case_65535:
    MV W0, #170
    MV W2, #0x6E00
    MV W1, #1
    MV W4, #11
    MV W3, #0
fill_65535:
    STRB W0, W2
    ADD W2, W2, W1
    SUB W4, W4, W1
    CMP W4, W3
    BGT fill_65535
    STRD SP, #0x6DF0
    ; 0x0000FFFF via the canonical eight-instruction sequence.
    MV W7, #0x0000
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0xFFFF
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    MV W6, #0x6E0B
    MV W8, ret_65535
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_itoa
ret_65535:
    OR W5, W9, W9
    MV W3, #0x6E0B
    CMP W6, W3
    BEQ w6_65535_ok
    JUMP fail_61
w6_65535_ok:
    LDD W3, #0x6DF0
    CMP SP, W3
    BEQ sp_65535_ok
    JUMP fail_61
sp_65535_ok:
    MV W3, #0x6E0A
    LDB W4, W3
    MV W3, #0
    CMP W4, W3
    BEQ nul_65535_ok
    JUMP fail_61
nul_65535_ok:
    MV W3, #0x6E05
    CMP W5, W3
    BEQ sentinel_65535
    JUMP fail_61
sentinel_65535:
    MV W3, #0x6E00
    CMP W5, W3
    BEQ cmp_65535
    MV W3, #1
    SUB W3, W5, W3
    LDB W4, W3
    MV W3, #170
    CMP W4, W3
    BEQ cmp_65535
    JUMP fail_61
cmp_65535:
    OR W7, W5, W5
    MV W6, #0x6E70
    MV W8, ret_cmp_65535
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strcmp
ret_cmp_65535:
    MV W3, #0
    CMP W9, W3
    BEQ case_2147483647
    JUMP fail_60

case_2147483647:
    MV W0, #170
    MV W2, #0x6E00
    MV W1, #1
    MV W4, #11
    MV W3, #0
fill_2147483647:
    STRB W0, W2
    ADD W2, W2, W1
    SUB W4, W4, W1
    CMP W4, W3
    BGT fill_2147483647
    STRD SP, #0x6DF0
    ; 0x7FFFFFFF via the canonical eight-instruction sequence.
    MV W7, #0x7FFF
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0xFFFF
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    MV W6, #0x6E0B
    MV W8, ret_2147483647
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_itoa
ret_2147483647:
    OR W5, W9, W9
    MV W3, #0x6E0B
    CMP W6, W3
    BEQ w6_2147483647_ok
    JUMP fail_61
w6_2147483647_ok:
    LDD W3, #0x6DF0
    CMP SP, W3
    BEQ sp_2147483647_ok
    JUMP fail_61
sp_2147483647_ok:
    MV W3, #0x6E0A
    LDB W4, W3
    MV W3, #0
    CMP W4, W3
    BEQ nul_2147483647_ok
    JUMP fail_61
nul_2147483647_ok:
    MV W3, #0x6E00
    CMP W5, W3
    BEQ cmp_2147483647
    JUMP fail_61
    MV W3, #1
    SUB W3, W5, W3
    LDB W4, W3
    MV W3, #170
    CMP W4, W3
    BEQ cmp_2147483647
    JUMP fail_61
cmp_2147483647:
    OR W7, W5, W5
    MV W6, #0x6E80
    MV W8, ret_cmp_2147483647
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strcmp
ret_cmp_2147483647:
    MV W3, #0
    CMP W9, W3
    BEQ case_2147483648
    JUMP fail_60

case_2147483648:
    MV W0, #170
    MV W2, #0x6E00
    MV W1, #1
    MV W4, #11
    MV W3, #0
fill_2147483648:
    STRB W0, W2
    ADD W2, W2, W1
    SUB W4, W4, W1
    CMP W4, W3
    BGT fill_2147483648
    STRD SP, #0x6DF0
    ; 0x80000000 via the canonical eight-instruction sequence.
    MV W7, #0x8000
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0x0000
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    MV W6, #0x6E0B
    MV W8, ret_2147483648
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_itoa
ret_2147483648:
    OR W5, W9, W9
    MV W3, #0x6E0B
    CMP W6, W3
    BEQ w6_2147483648_ok
    JUMP fail_61
w6_2147483648_ok:
    LDD W3, #0x6DF0
    CMP SP, W3
    BEQ sp_2147483648_ok
    JUMP fail_61
sp_2147483648_ok:
    MV W3, #0x6E0A
    LDB W4, W3
    MV W3, #0
    CMP W4, W3
    BEQ nul_2147483648_ok
    JUMP fail_61
nul_2147483648_ok:
    MV W3, #0x6E00
    CMP W5, W3
    BEQ cmp_2147483648
    JUMP fail_61
    MV W3, #1
    SUB W3, W5, W3
    LDB W4, W3
    MV W3, #170
    CMP W4, W3
    BEQ cmp_2147483648
    JUMP fail_61
cmp_2147483648:
    OR W7, W5, W5
    MV W6, #0x6E90
    MV W8, ret_cmp_2147483648
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strcmp
ret_cmp_2147483648:
    MV W3, #0
    CMP W9, W3
    BEQ case_4294967295
    JUMP fail_60

case_4294967295:
    MV W0, #170
    MV W2, #0x6E00
    MV W1, #1
    MV W4, #11
    MV W3, #0
fill_4294967295:
    STRB W0, W2
    ADD W2, W2, W1
    SUB W4, W4, W1
    CMP W4, W3
    BGT fill_4294967295
    STRD SP, #0x6DF0
    ; 0xFFFFFFFF via the canonical eight-instruction sequence.
    MV W7, #0xFFFF
    MV W1, #16
    SHL W7, W7, W1
    MV W2, #0xFFFF
    SHL W2, W2, W1
    MV W1, #-16
    SHL W2, W2, W1
    OR W7, W2, W7
    MV W6, #0x6E0B
    MV W8, ret_4294967295
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_itoa
ret_4294967295:
    OR W5, W9, W9
    MV W3, #0x6E0B
    CMP W6, W3
    BEQ w6_4294967295_ok
    JUMP fail_61
w6_4294967295_ok:
    LDD W3, #0x6DF0
    CMP SP, W3
    BEQ sp_4294967295_ok
    JUMP fail_61
sp_4294967295_ok:
    MV W3, #0x6E0A
    LDB W4, W3
    MV W3, #0
    CMP W4, W3
    BEQ nul_4294967295_ok
    JUMP fail_61
nul_4294967295_ok:
    MV W3, #0x6E00
    CMP W5, W3
    BEQ cmp_4294967295
    JUMP fail_61
    MV W3, #1
    SUB W3, W5, W3
    LDB W4, W3
    MV W3, #170
    CMP W4, W3
    BEQ cmp_4294967295
    JUMP fail_61
cmp_4294967295:
    OR W7, W5, W5
    MV W6, #0x6EA0
    MV W8, ret_cmp_4294967295
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP rt_strcmp
ret_cmp_4294967295:
    MV W3, #0
    CMP W9, W3
    BEQ pass
    JUMP fail_60

pass:
    MV W8, #10
    SYSCALL #2
fail_60:
    MV W8, #60
    SYSCALL #2
fail_61:
    MV W8, #61
    SYSCALL #2
