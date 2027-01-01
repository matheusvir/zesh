; io/stubs.asm - fake stub layer (contracts.md section 7)
;
; Fake implementations of the public stub labels. The real forms live in
; syscalls.asm (F3-12) with the same labels and signatures (swap rule,
; contracts.md 7.2).
;
; Labels here: stub_read (F3-05, #10).
; stub_write is delivered by F3-06 (#11), util_table by F3-07 (#12) and
; stub_exec by F3-11 (#3); each extends this file.
;
; Calling convention (contracts.md 1.2): W8 link, W7/W6/W5 arguments, W9
; return, no callee-saved registers, return with JMPR W8. Fake stubs are
; leaves: they leave W8 untouched and use no stack.
;
; Placement: stub slot 0x1800..0x1FFF (contracts.md 5.1). The code is
; position independent and never reached by fall-through.

    ; 0x1800..0x1813: reserved for the 5-entry utility table (contracts.md
    ; 5.6). imgbuild patches these words, so they must stay first and zero.
    MV W0, #0
    MV W0, #0
    MV W0, #0
    MV W0, #0
    MV W0, #0

; stub_read - fake console read from a canned script
;   in:  W7 = 4-aligned length-prefixed buffer: [W7] = capacity, payload at W7+4
;   out: W9 = bytes copied, also stored at [W7]; 0 at EOF or for capacity 0
;        W9 = -1 (EINVAL) when W7 is misaligned; nothing is touched
;   Copies at most min(capacity, 512, pending) bytes and stops after the first
;   LF, which is included. The rest of a long line stays pending for the next
;   call. No NUL is appended (contracts.md 3.2).
;   Clobbers W0-W6, W9. Leaf, no syscall, no stack.
;
;   Script, staged by the test program. Change the scenario by editing it:
;     0x7000          cursor: bytes already consumed; 0 rewinds the script
;     0x7004          script length in bytes, at most 552
;     0x7008..0x722F  script bytes, lines separated by LF
;   tools/gen_strd.py 0x7004 --prefixed --text '...' generates length and bytes.
;   The end of the script is EOF. An unstaged script is all zero, so EOF.
stub_read:
    MV W0, #3
    AND W0, W7, W0
    MV W1, #0
    CMP W0, W1
    BEQ stub_read_aligned
    MV W9, #-1
    JMPR W8
stub_read_aligned:
    LOAD W5, W7             ; W5 = capacity
    MV W0, #512
    CMP W5, W0
    BGT stub_read_clamp
    JUMP stub_read_setup
stub_read_clamp:
    MV W5, #512             ; MAX_XFER
stub_read_setup:
    MV W0, #0x7008
    LDD W6, #0x7000
    ADD W6, W6, W0          ; W6 = next script byte
    LDD W3, #0x7004
    ADD W3, W3, W0          ; W3 = script end, exclusive
    MV W0, #4
    ADD W2, W7, W0          ; W2 = payload write position
    MV W1, #1
    MV W4, #10              ; LF
    MV W9, #0
stub_read_loop:
    CMP W9, W5
    BEQ stub_read_done      ; capacity reached
    CMP W6, W3
    BEQ stub_read_done      ; script exhausted
    LDB W0, W6
    STRB W0, W2
    ADD W6, W6, W1
    ADD W2, W2, W1
    ADD W9, W9, W1
    CMP W0, W4
    BEQ stub_read_done      ; LF consumed
    JUMP stub_read_loop
stub_read_done:
    STORE W9, W7            ; count word
    MV W0, #0x7008
    SUB W6, W6, W0
    STRD W6, #0x7000        ; advance the cursor
    JMPR W8
