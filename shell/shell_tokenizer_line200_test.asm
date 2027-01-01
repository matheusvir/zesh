; shell/shell_tokenizer_line200_test.asm - F3-05 (#10)
; Build and run: evidence/f3-05/README.md, run `line200`.
; Pass: exit 12 (argc + 10). Fail: exit 60 (wrong return value), exit 61
; (wrong argv window).
;
; Script: "echo " + 195 'q' + "\n", 200 bytes, then "ls\n". The first line takes
; two reads and is truncated like line128. Its remainder is drained: the second
; call must return "ls", not the leftover 'q'.
; The exit code is the first line's count + 10.
    MV SP, #0x7FFC          ; entry wrapper stand-in
    MV W0, #0
    STRD W0, #0x7000        ; rewind the script
    MV W1, #16              ; shift amount used by the generated block
    ; generated: tools/gen_strd.py 0x7004 --prefixed --text 'echo '
    MV W2, #0x0005
    STRD W2, #0x7004
    MV W2, #0x6F68
    SHL W2, W2, W1
    MV W3, #0x6365
    OR W2, W2, W3
    STRD W2, #0x7008
    MV W2, #0x0020
    STRD W2, #0x700C
    MV W1, #1
    MV W2, #0x700D
    MV W3, #0x70D0
    MV W0, #113             ; 'q'
shell_tokenizer_line200_fill:
    STRB W0, W2
    ADD W2, W2, W1
    CMP W2, W3
    BLT shell_tokenizer_line200_fill
    MV W1, #16
    ; generated: tools/gen_strd.py 0x70D0 --text '\nls\n'
    MV W2, #0x0A73
    SHL W2, W2, W1
    MV W3, #0x6C0A
    OR W2, W2, W3
    STRD W2, #0x70D0
    MV W0, #204
    STRD W0, #0x7004        ; script length
    MV W0, #0x5A5A
    STRD W0, #0x0C8         ; sentinel in the reserved word

    MV W8, shell_tokenizer_line200_ret0
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shell_tokenizer
shell_tokenizer_line200_ret0:
    MV W0, #2
    CMP W9, W0
    BEQ shell_tokenizer_line200_ret0_ok
    JUMP shell_tokenizer_line200_bad_count
shell_tokenizer_line200_ret0_ok:
    ; W4 collects the bits that differ from the expected window
    MV W4, #0
    MV W1, #16
    LDD W0, #0x004          ; argc
    MV W2, #0x0002
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x008          ; argv[0]
    MV W2, #0x0048
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x00C          ; argv[1]
    MV W2, #0x004D
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W2, #0x010           ; argv[2..15] are null
    MV W3, #0x048
    MV W5, #4
shell_tokenizer_line200_line1_argv_null:
    LOAD W0, W2
    OR W4, W4, W0
    ADD W2, W2, W5
    CMP W2, W3
    BLT shell_tokenizer_line200_line1_argv_null
    LDD W0, #0x048          ; 'echo'
    MV W2, #0x6F68
    SHL W2, W2, W1
    MV W3, #0x6365
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W2, #0x04C           ; NUL after echo
    LDB W0, W2
    OR W4, W4, W0
    MV W2, #0x04D           ; 0x04D..0x0C6 all 'q'
    MV W3, #0x0C7
    MV W5, #1
    MV W6, #113
shell_tokenizer_line200_run:
    LDB W0, W2
    XOR W0, W0, W6
    OR W4, W4, W0
    ADD W2, W2, W5
    CMP W2, W3
    BLT shell_tokenizer_line200_run
    MV W2, #0x0C7           ; forced NUL
    LDB W0, W2
    OR W4, W4, W0
    LDD W0, #0x0C8          ; sentinel
    MV W2, #0x5A5A
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W0, #0
    CMP W4, W0
    BEQ shell_tokenizer_line200_line1_ok
    JUMP shell_tokenizer_line200_bad_window
shell_tokenizer_line200_line1_ok:

    MV W8, shell_tokenizer_line200_ret1
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shell_tokenizer
shell_tokenizer_line200_ret1:
    MV W0, #1
    CMP W9, W0
    BEQ shell_tokenizer_line200_ret1_ok
    JUMP shell_tokenizer_line200_bad_count
shell_tokenizer_line200_ret1_ok:
    ; W4 collects the bits that differ from the expected window
    MV W4, #0
    MV W1, #16
    LDD W0, #0x004          ; argc
    MV W2, #0x0001
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x008          ; argv[0]
    MV W2, #0x0048
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W2, #0x00C           ; argv[1..15] are null
    MV W3, #0x048
    MV W5, #4
shell_tokenizer_line200_line2_argv_null:
    LOAD W0, W2
    OR W4, W4, W0
    ADD W2, W2, W5
    CMP W2, W3
    BLT shell_tokenizer_line200_line2_argv_null
    LDD W0, #0x048          ; 'ls' and its NUL; byte 3 is left over
    MV W2, #8
    SHL W0, W0, W2
    MV W2, #0x0073
    SHL W2, W2, W1
    MV W3, #0x6C00
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x0C8          ; sentinel
    MV W2, #0x5A5A
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W0, #0
    CMP W4, W0
    BEQ shell_tokenizer_line200_line2_ok
    JUMP shell_tokenizer_line200_bad_window
shell_tokenizer_line200_line2_ok:
    MV W8, #12
    SYSCALL #2
shell_tokenizer_line200_bad_count:
    MV W8, #60
    SYSCALL #2
shell_tokenizer_line200_bad_window:
    MV W8, #61
    SYSCALL #2
