; shell/shell_tokenizer_token128_test.asm - F3-05 (#10)
; Build and run: evidence/f3-05/README.md, run `token128`.
; Pass: exit 11 (argc + 10). Fail: exit 60 (wrong return value), exit 61
; (wrong argv window).
;
; Script: 128 'y' + "\n", one token as long as the line. It keeps 127 bytes and
; the NUL forced at 0x0C7. The word at 0x0C8 must keep its sentinel.
    MV SP, #0x7FFC          ; entry wrapper stand-in
    MV W0, #0
    STRD W0, #0x7000        ; rewind the script
    MV W1, #1
    MV W2, #0x7008
    MV W3, #0x7088
    MV W0, #121             ; 'y'
shell_tokenizer_token128_fill:
    STRB W0, W2
    ADD W2, W2, W1
    CMP W2, W3
    BLT shell_tokenizer_token128_fill
    MV W0, #10
    STRB W0, W2             ; LF
    MV W0, #129
    STRD W0, #0x7004        ; script length
    MV W2, #0x048
    MV W3, #0x0C8
    MV W0, #0x5A            ; nonzero, so a missing NUL shows
shell_tokenizer_token128_dirty:
    STRB W0, W2
    ADD W2, W2, W1
    CMP W2, W3
    BLT shell_tokenizer_token128_dirty
    MV W0, #0x5A5A
    STRD W0, #0x0C8         ; sentinel in the reserved word

    MV W8, shell_tokenizer_token128_ret0
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shell_tokenizer
shell_tokenizer_token128_ret0:
    MV W0, #1
    CMP W9, W0
    BEQ shell_tokenizer_token128_ret0_ok
    JUMP shell_tokenizer_token128_bad_count
shell_tokenizer_token128_ret0_ok:
    ; W4 collects the bits that differ from the expected window
    MV W4, #0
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
shell_tokenizer_token128_argv_null:
    LOAD W0, W2
    OR W4, W4, W0
    ADD W2, W2, W5
    CMP W2, W3
    BLT shell_tokenizer_token128_argv_null
    MV W2, #0x048           ; 0x048..0x0C6 all 'y'
    MV W3, #0x0C7
    MV W5, #1
    MV W6, #121
shell_tokenizer_token128_run:
    LDB W0, W2
    XOR W0, W0, W6
    OR W4, W4, W0
    ADD W2, W2, W5
    CMP W2, W3
    BLT shell_tokenizer_token128_run
    MV W2, #0x0C7           ; forced NUL
    LDB W0, W2
    OR W4, W4, W0
    LDD W0, #0x0C8          ; sentinel
    MV W2, #0x5A5A
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W0, #0
    CMP W4, W0
    BEQ shell_tokenizer_token128_window_ok
    JUMP shell_tokenizer_token128_bad_window
shell_tokenizer_token128_window_ok:
    LDD W8, #0x004
    MV W0, #10
    ADD W8, W8, W0          ; argc + 10
    SYSCALL #2
shell_tokenizer_token128_bad_count:
    MV W8, #60
    SYSCALL #2
shell_tokenizer_token128_bad_window:
    MV W8, #61
    SYSCALL #2
