; shell/shell_tokenizer_empty_test.asm - F3-05 (#10)
; Build and run: evidence/f3-05/README.md, run `empty`.
; Pass: exit 10 (argc + 10). Fail: exit 60 (wrong return value), exit 61
; (wrong argv window).
;
; Script: "\n". An empty line gives argc 0 and a null argv; the next call is EOF
; (-1), so an empty line and EOF stay distinct.
    MV SP, #0x7FFC          ; entry wrapper stand-in
    MV W0, #0
    STRD W0, #0x7000        ; rewind the script
    ; generated: tools/gen_strd.py 0x7004 --prefixed --text '\n'
    MV W2, #0x0001
    STRD W2, #0x7004
    MV W2, #0x000A
    STRD W2, #0x7008
    MV W0, #0x5A5A
    STRD W0, #0x0C8         ; sentinel in the reserved word

    MV W8, shell_tokenizer_empty_ret0
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shell_tokenizer
shell_tokenizer_empty_ret0:
    MV W0, #0
    CMP W9, W0
    BEQ shell_tokenizer_empty_ret0_ok
    JUMP shell_tokenizer_empty_bad_count
shell_tokenizer_empty_ret0_ok:
    ; W4 collects the bits that differ from the expected window
    MV W4, #0
    MV W2, #0x004           ; argc, argv and strings untouched
    MV W3, #0x0C8
    MV W5, #4
shell_tokenizer_empty_window_zero:
    LOAD W0, W2
    OR W4, W4, W0
    ADD W2, W2, W5
    CMP W2, W3
    BLT shell_tokenizer_empty_window_zero
    LDD W0, #0x0C8          ; sentinel
    MV W2, #0x5A5A
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W0, #0
    CMP W4, W0
    BEQ shell_tokenizer_empty_window_ok
    JUMP shell_tokenizer_empty_bad_window
shell_tokenizer_empty_window_ok:

    MV W8, shell_tokenizer_empty_ret1
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shell_tokenizer
shell_tokenizer_empty_ret1:
    MV W0, #-1
    CMP W9, W0
    BEQ shell_tokenizer_empty_ret1_ok
    JUMP shell_tokenizer_empty_bad_count
shell_tokenizer_empty_ret1_ok:
    LDD W8, #0x004
    MV W0, #10
    ADD W8, W8, W0          ; argc + 10
    SYSCALL #2
shell_tokenizer_empty_bad_count:
    MV W8, #60
    SYSCALL #2
shell_tokenizer_empty_bad_window:
    MV W8, #61
    SYSCALL #2
