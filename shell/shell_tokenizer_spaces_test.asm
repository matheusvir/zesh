; shell/shell_tokenizer_spaces_test.asm - F3-05 (#10)
; Build and run: evidence/f3-05/README.md, run `spaces`.
; Pass: exit 12 (argc + 10). Fail: exit 60 (wrong return value), exit 61
; (wrong argv window).
;
; Script: "  wc   file.txt  \n". Leading, repeated and trailing spaces leave
; the window of "wc file.txt": the strings are packed with single NULs.
    MV SP, #0x7FFC          ; entry wrapper stand-in
    MV W0, #0
    STRD W0, #0x7000        ; rewind the script
    MV W1, #16              ; shift amount used by the generated block
    ; generated: tools/gen_strd.py 0x7004 --prefixed --text '  wc   file.txt  \n'
    MV W2, #0x0012
    STRD W2, #0x7004
    MV W2, #0x6377
    SHL W2, W2, W1
    MV W3, #0x2020
    OR W2, W2, W3
    STRD W2, #0x7008
    MV W2, #0x6620
    SHL W2, W2, W1
    MV W3, #0x2020
    OR W2, W2, W3
    STRD W2, #0x700C
    MV W2, #0x2E65
    SHL W2, W2, W1
    MV W3, #0x6C69
    OR W2, W2, W3
    STRD W2, #0x7010
    MV W2, #0x2074
    SHL W2, W2, W1
    MV W3, #0x7874
    OR W2, W2, W3
    STRD W2, #0x7014
    MV W2, #0x0A20
    STRD W2, #0x7018
    MV W1, #1
    MV W2, #0x048
    MV W3, #0x0C8
    MV W0, #0x5A            ; nonzero, so a missing NUL shows
shell_tokenizer_spaces_dirty:
    STRB W0, W2
    ADD W2, W2, W1
    CMP W2, W3
    BLT shell_tokenizer_spaces_dirty
    MV W0, #0x5A5A
    STRD W0, #0x0C8         ; sentinel in the reserved word

    MV W8, shell_tokenizer_spaces_ret0
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shell_tokenizer
shell_tokenizer_spaces_ret0:
    MV W0, #2
    CMP W9, W0
    BEQ shell_tokenizer_spaces_ret0_ok
    JUMP shell_tokenizer_spaces_bad_count
shell_tokenizer_spaces_ret0_ok:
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
    MV W2, #0x004B
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W2, #0x010           ; argv[2..15] are null
    MV W3, #0x048
    MV W5, #4
shell_tokenizer_spaces_argv_null:
    LOAD W0, W2
    OR W4, W4, W0
    ADD W2, W2, W5
    CMP W2, W3
    BLT shell_tokenizer_spaces_argv_null
    LDD W0, #0x048          ; 'wc\0f'
    MV W2, #0x6600
    SHL W2, W2, W1
    MV W3, #0x6377
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x04C          ; 'ile.'
    MV W2, #0x2E65
    SHL W2, W2, W1
    MV W3, #0x6C69
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x050          ; 'txt\0'
    MV W2, #0x0074
    SHL W2, W2, W1
    MV W3, #0x7874
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x0C8          ; sentinel
    MV W2, #0x5A5A
    XOR W0, W0, W2
    OR W4, W4, W0
    MV W0, #0
    CMP W4, W0
    BEQ shell_tokenizer_spaces_window_ok
    JUMP shell_tokenizer_spaces_bad_window
shell_tokenizer_spaces_window_ok:
    LDD W8, #0x004
    MV W0, #10
    ADD W8, W8, W0          ; argc + 10
    SYSCALL #2
shell_tokenizer_spaces_bad_count:
    MV W8, #60
    SYSCALL #2
shell_tokenizer_spaces_bad_window:
    MV W8, #61
    SYSCALL #2
