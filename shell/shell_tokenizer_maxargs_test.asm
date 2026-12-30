; shell/shell_tokenizer_maxargs_test.asm - F3-05 (#10)
; Build and run: evidence/f3-05/README.md, run `maxargs`.
; Pass: exit 26 (argc + 10). Fail: exit 60 (wrong return value), exit 61
; (wrong argv window).
;
; Script: "a b c d e f g h i j k l m n o p q r\n", 18 tokens. Only the first 16
; are kept: argv[15] is "p", and nothing is stored for "q" and "r".
    MV SP, #0x7FFC          ; entry wrapper stand-in
    MV W0, #0
    STRD W0, #0x7000        ; rewind the script
    MV W1, #16              ; shift amount used by the generated block
    ; generated: tools/gen_strd.py 0x7004 --prefixed --text 'a b c d e f g h i j k l m n o p q r\n'
    MV W2, #0x0024
    STRD W2, #0x7004
    MV W2, #0x2062
    SHL W2, W2, W1
    MV W3, #0x2061
    OR W2, W2, W3
    STRD W2, #0x7008
    MV W2, #0x2064
    SHL W2, W2, W1
    MV W3, #0x2063
    OR W2, W2, W3
    STRD W2, #0x700C
    MV W2, #0x2066
    SHL W2, W2, W1
    MV W3, #0x2065
    OR W2, W2, W3
    STRD W2, #0x7010
    MV W2, #0x2068
    SHL W2, W2, W1
    MV W3, #0x2067
    OR W2, W2, W3
    STRD W2, #0x7014
    MV W2, #0x206A
    SHL W2, W2, W1
    MV W3, #0x2069
    OR W2, W2, W3
    STRD W2, #0x7018
    MV W2, #0x206C
    SHL W2, W2, W1
    MV W3, #0x206B
    OR W2, W2, W3
    STRD W2, #0x701C
    MV W2, #0x206E
    SHL W2, W2, W1
    MV W3, #0x206D
    OR W2, W2, W3
    STRD W2, #0x7020
    MV W2, #0x2070
    SHL W2, W2, W1
    MV W3, #0x206F
    OR W2, W2, W3
    STRD W2, #0x7024
    MV W2, #0x0A72
    SHL W2, W2, W1
    MV W3, #0x2071
    OR W2, W2, W3
    STRD W2, #0x7028
    MV W0, #0x5A5A
    STRD W0, #0x0C8         ; sentinel in the reserved word

    MV W8, shell_tokenizer_maxargs_ret0
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shell_tokenizer
shell_tokenizer_maxargs_ret0:
    MV W0, #16
    CMP W9, W0
    BEQ shell_tokenizer_maxargs_ret0_ok
    JUMP shell_tokenizer_maxargs_bad_count
shell_tokenizer_maxargs_ret0_ok:
    ; W4 collects the bits that differ from the expected window
    MV W4, #0
    MV W1, #16
    LDD W0, #0x004          ; argc
    MV W2, #0x0010
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W2, #0x008           ; argv[i] = 0x048 + 2*i
    MV W3, #0x048
    MV W5, #4
    MV W6, #2
    OR W7, W3, W3
shell_tokenizer_maxargs_ptr:
    LOAD W0, W2
    XOR W0, W0, W7
    OR W4, W4, W0
    ADD W2, W2, W5
    ADD W7, W7, W6
    CMP W2, W3
    BLT shell_tokenizer_maxargs_ptr
    LDD W0, #0x048          ; 'a\0b\0'
    MV W2, #0x0062
    SHL W2, W2, W1
    MV W3, #0x0061
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x04C          ; 'c\0d\0'
    MV W2, #0x0064
    SHL W2, W2, W1
    MV W3, #0x0063
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x050          ; 'e\0f\0'
    MV W2, #0x0066
    SHL W2, W2, W1
    MV W3, #0x0065
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x054          ; 'g\0h\0'
    MV W2, #0x0068
    SHL W2, W2, W1
    MV W3, #0x0067
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x058          ; 'i\0j\0'
    MV W2, #0x006A
    SHL W2, W2, W1
    MV W3, #0x0069
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x05C          ; 'k\0l\0'
    MV W2, #0x006C
    SHL W2, W2, W1
    MV W3, #0x006B
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x060          ; 'm\0n\0'
    MV W2, #0x006E
    SHL W2, W2, W1
    MV W3, #0x006D
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x064          ; 'o\0p\0'
    MV W2, #0x0070
    SHL W2, W2, W1
    MV W3, #0x006F
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W2, #0x068           ; no string after 'p'
    MV W3, #0x0C8
    MV W5, #4
shell_tokenizer_maxargs_rest_zero:
    LOAD W0, W2
    OR W4, W4, W0
    ADD W2, W2, W5
    CMP W2, W3
    BLT shell_tokenizer_maxargs_rest_zero
    LDD W0, #0x0C8          ; sentinel
    MV W2, #0x5A5A
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W0, #0
    CMP W4, W0
    BEQ shell_tokenizer_maxargs_window_ok
    JUMP shell_tokenizer_maxargs_bad_window
shell_tokenizer_maxargs_window_ok:
    LDD W8, #0x004
    MV W0, #10
    ADD W8, W8, W0          ; argc + 10
    SYSCALL #2
shell_tokenizer_maxargs_bad_count:
    MV W8, #60
    SYSCALL #2
shell_tokenizer_maxargs_bad_window:
    MV W8, #61
    SYSCALL #2
