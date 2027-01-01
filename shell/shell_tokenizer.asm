; shell/shell_tokenizer.asm - line buffer and tokenizer (F3-05, #10)
; Contract: contracts.md 1.2, 3.2, 3.3, 4.1 and 5.1.
;
; Output, the argv window (contracts.md 4.1)
;   0x004         argc, 0..16
;   0x008..0x047  argv[0..15], absolute pointers; unused entries are 0
;   0x048..0x0C7  NUL-terminated strings, packed in order
;   The word at 0x0C8 is never written. String bytes after the last token are
;   left over from earlier lines.
;
; Static memory
;   0x7240          line buffer count word (contracts.md 3.2)
;   0x7244..0x72C3  line buffer payload, 128 bytes (MAX_LINE)
;   0x72C4          return link
;   0x72C8          string write position, kept across reads
;   0x72CC          state, kept across reads
;   0x72D0          1 once the current line has delivered any byte
;
; States: 0 between tokens, 1 inside a token, 2 dropping the rest of the line.
;
; Placement: tokenizer slot 0x3400..0x37FF (contracts.md 5.1). The code is
; position independent and never reached by fall-through.

; shell_tokenizer - read one line through stub_read and split it into argv
;   in:  nothing; SP valid, because the real stub_read uses the stack
;   out: W9 = argc; 0 for an empty or blank line
;        W9 = -1 at EOF or on a read error, with argc = 0
;   Only ASCII space separates tokens. The line is read in 128-byte chunks up
;   to its LF; a last line without LF ends at EOF.
;   Truncation: a 17th token is dropped. When the strings reach 0x0C7, a NUL
;   is forced there. In both cases the rest of the line is read and dropped,
;   so the next call starts at the next line. Every pass of the read loop
;   consumes at least one byte or returns.
;   Clobbers W0-W8. Calls stub_read.
shell_tokenizer:
    STRD W8, #0x72C4
    ; argc = 0 and argv[0..15] = 0
    MV W0, #0
    MV W1, #4
    MV W2, #0x48
    MV W3, #4
shell_tokenizer_clear:
    STORE W0, W3
    ADD W3, W3, W1
    CMP W3, W2
    BLT shell_tokenizer_clear
    STRD W0, #0x72CC        ; state = between tokens
    STRD W0, #0x72D0        ; no byte seen
    STRD W2, #0x72C8        ; strings start at 0x048

shell_tokenizer_read:
    MV W0, #128
    STRD W0, #0x7240        ; capacity
    MV W7, #0x7240
    MV W8, shell_tokenizer_chunk
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read
shell_tokenizer_chunk:
    LDD W4, #0x72C8         ; W4 = string write position
    LDD W5, #0x72CC         ; W5 = state
    MV W0, #0
    CMP W9, W0
    BEQ shell_tokenizer_eof
    MV W0, #128
    CMP W9, W0
    BGT shell_tokenizer_fail ; negative: CMP is unsigned
    MV W1, #1
    STRD W1, #0x72D0
    MV W2, #0x7244          ; W2 = next input byte
    ADD W3, W2, W9          ; W3 = chunk end, exclusive

shell_tokenizer_byte:
    CMP W2, W3
    BEQ shell_tokenizer_more
    LDB W0, W2
    MV W1, #1
    ADD W2, W2, W1
    MV W6, #10
    CMP W0, W6
    BEQ shell_tokenizer_line_end
    MV W6, #2
    CMP W5, W6
    BEQ shell_tokenizer_byte ; dropping
    MV W6, #32
    CMP W0, W6
    BEQ shell_tokenizer_space
    CMP W5, W1
    BEQ shell_tokenizer_store
    ; first byte of a token: needs an argv entry and room for byte + NUL
    LDD W6, #0x004
    MV W7, #16              ; MAX_ARGS
    CMP W6, W7
    BEQ shell_tokenizer_drop
    MV W7, #0xC7
    CMP W4, W7
    BLT shell_tokenizer_start
    JUMP shell_tokenizer_drop
shell_tokenizer_start:
    MV W5, #2
    SHL W7, W6, W5
    MV W5, #8
    ADD W7, W7, W5
    STORE W4, W7            ; argv[argc] = write position
    ADD W6, W6, W1
    STRD W6, #0x004
    MV W5, #1
shell_tokenizer_store:
    MV W7, #0xC7
    CMP W4, W7
    BEQ shell_tokenizer_full
    STRB W0, W4
    ADD W4, W4, W1
    JUMP shell_tokenizer_byte
shell_tokenizer_full:
    MV W0, #0
    STRB W0, W4             ; forced NUL at 0x0C7
shell_tokenizer_drop:
    MV W5, #2
    JUMP shell_tokenizer_byte

shell_tokenizer_space:
    CMP W5, W1
    BEQ shell_tokenizer_token_end
    JUMP shell_tokenizer_byte
shell_tokenizer_token_end:
    MV W0, #0
    STRB W0, W4
    ADD W4, W4, W1
    MV W5, #0
    JUMP shell_tokenizer_byte

shell_tokenizer_more:       ; chunk ended before the LF
    STRD W4, #0x72C8
    STRD W5, #0x72CC
    JUMP shell_tokenizer_read

shell_tokenizer_eof:
    LDD W1, #0x72D0
    CMP W1, W0
    BEQ shell_tokenizer_fail ; nothing before EOF
shell_tokenizer_line_end:
    MV W1, #1
    CMP W5, W1
    BEQ shell_tokenizer_close
    JUMP shell_tokenizer_return
shell_tokenizer_close:
    MV W0, #0
    STRB W0, W4
shell_tokenizer_return:
    LDD W9, #0x004
    LDD W8, #0x72C4
    JMPR W8
shell_tokenizer_fail:
    MV W0, #0
    STRD W0, #0x004
    MV W9, #-1
    LDD W8, #0x72C4
    JMPR W8
