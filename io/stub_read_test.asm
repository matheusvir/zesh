; io/stub_read_test.asm - F3-05 (#10): stub_read against a canned script
; Build and run from the zesh root (the test fills the shell slot):
;   go run ./tools/cmd/imgbuild -shell io/stub_read_test.asm \
;     -stubs io/stubs.asm -out-asm build/stub_read_test.asm \
;     -out-bin build/stub_read_test.bin
;   go run ./tools/cmd/runner -image build/stub_read_test.bin
; Pass: exit 10. Fail: exit 60 (wrong count), exit 61 (wrong bytes).
;
; Script: "hi there\n" "\n" "abcdefghij\n" "end" (last line without LF)
;   capacity 128 -> 9   "hi there\n", nothing written past the payload
;   capacity 0   -> 0   nothing consumed
;   capacity 128 -> 1   empty line is one LF
;   capacity 4   -> 4   "abcd"
;   capacity 4   -> 4   "efgh"
;   capacity 4   -> 3   "ij\n"
;   misaligned   -> -1  nothing consumed
;   capacity 600 -> 3   "end", above MAX_XFER is not an error
;   capacity 128 -> 0   EOF, and again on the next call
;
; Memory: read buffer 0x7240 (count) and 0x7244 (payload); 0x7300..0x7304 hold
; the link and expected count of stub_read_test_read.
    MV SP, #0x7FFC          ; entry wrapper stand-in
    MV W0, #0
    STRD W0, #0x7000        ; rewind the script
    MV W1, #16
    ; generated: tools/gen_strd.py 0x7004 --prefixed --text 'hi there\n\nabcdefghij\nend'
    MV W2, #0x0018
    STRD W2, #0x7004
    MV W2, #0x7420
    SHL W2, W2, W1
    MV W3, #0x6968
    OR W2, W2, W3
    STRD W2, #0x7008
    MV W2, #0x6572
    SHL W2, W2, W1
    MV W3, #0x6568
    OR W2, W2, W3
    STRD W2, #0x700C
    MV W2, #0x6261
    SHL W2, W2, W1
    MV W3, #0x0A0A
    OR W2, W2, W3
    STRD W2, #0x7010
    MV W2, #0x6665
    SHL W2, W2, W1
    MV W3, #0x6463
    OR W2, W2, W3
    STRD W2, #0x7014
    MV W2, #0x6A69
    SHL W2, W2, W1
    MV W3, #0x6867
    OR W2, W2, W3
    STRD W2, #0x7018
    MV W2, #0x646E
    SHL W2, W2, W1
    MV W3, #0x650A
    OR W2, W2, W3
    STRD W2, #0x701C
    ; fill the payload start so stray writes show
    MV W0, #0x5A5A
    STRD W0, #0x7244
    STRD W0, #0x7248
    STRD W0, #0x724C
    STRD W0, #0x7250

    ; whole line; the bytes after the LF keep the fill
    MV W6, #128
    MV W5, #9
    MV W8, stub_read_test_r1
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read_test_read
stub_read_test_r1:
    LDD W0, #0x7244
    MV W1, #16
    MV W2, #0x7420
    SHL W2, W2, W1
    MV W3, #0x6968
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r1_w0
    JUMP stub_read_test_bytes
stub_read_test_r1_w0:
    LDD W0, #0x7248
    MV W1, #16
    MV W2, #0x6572
    SHL W2, W2, W1
    MV W3, #0x6568
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r1_w1
    JUMP stub_read_test_bytes
stub_read_test_r1_w1:
    LDD W0, #0x724C
    MV W2, #0x5A0A
    CMP W0, W2
    BEQ stub_read_test_r1_w2
    JUMP stub_read_test_bytes
stub_read_test_r1_w2:
    LDD W0, #0x7250
    MV W2, #0x5A5A
    CMP W0, W2
    BEQ stub_read_test_r1_w3
    JUMP stub_read_test_bytes
stub_read_test_r1_w3:

    ; zero capacity consumes and copies nothing
    MV W6, #0
    MV W5, #0
    MV W8, stub_read_test_r2
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read_test_read
stub_read_test_r2:
    LDD W0, #0x7244
    MV W1, #16
    MV W2, #0x7420
    SHL W2, W2, W1
    MV W3, #0x6968
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r2_w0
    JUMP stub_read_test_bytes
stub_read_test_r2_w0:

    ; empty line
    MV W6, #128
    MV W5, #1
    MV W8, stub_read_test_r3
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read_test_read
stub_read_test_r3:
    LDD W0, #0x7244
    MV W1, #16
    MV W2, #0x7420
    SHL W2, W2, W1
    MV W3, #0x690A
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r3_w0
    JUMP stub_read_test_bytes
stub_read_test_r3_w0:

    ; long line, chunk 1; capacity is a hard bound
    MV W6, #4
    MV W5, #4
    MV W8, stub_read_test_r4
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read_test_read
stub_read_test_r4:
    LDD W0, #0x7244
    MV W1, #16
    MV W2, #0x6463
    SHL W2, W2, W1
    MV W3, #0x6261
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r4_w0
    JUMP stub_read_test_bytes
stub_read_test_r4_w0:
    LDD W0, #0x7248
    MV W1, #16
    MV W2, #0x6572
    SHL W2, W2, W1
    MV W3, #0x6568
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r4_w1
    JUMP stub_read_test_bytes
stub_read_test_r4_w1:

    ; chunk 2
    MV W6, #4
    MV W5, #4
    MV W8, stub_read_test_r5
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read_test_read
stub_read_test_r5:
    LDD W0, #0x7244
    MV W1, #16
    MV W2, #0x6867
    SHL W2, W2, W1
    MV W3, #0x6665
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r5_w0
    JUMP stub_read_test_bytes
stub_read_test_r5_w0:
    LDD W0, #0x7248
    MV W1, #16
    MV W2, #0x6572
    SHL W2, W2, W1
    MV W3, #0x6568
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r5_w1
    JUMP stub_read_test_bytes
stub_read_test_r5_w1:

    ; chunk 3 carries the LF
    MV W6, #4
    MV W5, #3
    MV W8, stub_read_test_r6
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read_test_read
stub_read_test_r6:
    LDD W0, #0x7244
    MV W1, #16
    MV W2, #0x680A
    SHL W2, W2, W1
    MV W3, #0x6A69
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r6_w0
    JUMP stub_read_test_bytes
stub_read_test_r6_w0:

    ; misaligned buffer
    MV W7, #0x7242
    MV W8, stub_read_test_mis
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read
stub_read_test_mis:
    MV W0, #-1
    CMP W9, W0
    BEQ stub_read_test_mis_ok
    JUMP stub_read_test_count
stub_read_test_mis_ok:

    ; last line without LF; capacity above MAX_XFER
    MV W6, #600
    MV W5, #3
    MV W8, stub_read_test_r7
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read_test_read
stub_read_test_r7:
    LDD W0, #0x7244
    MV W1, #16
    MV W2, #0x6864
    SHL W2, W2, W1
    MV W3, #0x6E65
    OR W2, W2, W3
    CMP W0, W2
    BEQ stub_read_test_r7_w0
    JUMP stub_read_test_bytes
stub_read_test_r7_w0:

    ; EOF
    MV W6, #128
    MV W5, #0
    MV W8, stub_read_test_r8
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read_test_read
stub_read_test_r8:

    ; EOF is sticky
    MV W6, #128
    MV W5, #0
    MV W8, stub_read_test_r9
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read_test_read
stub_read_test_r9:

    MV W8, #10
    SYSCALL #2
stub_read_test_count:
    MV W8, #60
    SYSCALL #2
stub_read_test_bytes:
    MV W8, #61
    SYSCALL #2

; stub_read_test_read - read with capacity W6, require W5 in W9 and in the
; count word; exits 60 on a mismatch
stub_read_test_read:
    STRD W8, #0x7300
    STRD W5, #0x7304
    STRD W6, #0x7240
    MV W7, #0x7240
    MV W8, stub_read_test_ret
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP stub_read
stub_read_test_ret:
    LDD W5, #0x7304
    CMP W9, W5
    BEQ stub_read_test_ret_ok
    JUMP stub_read_test_count
stub_read_test_ret_ok:
    LDD W0, #0x7240
    CMP W0, W5
    BEQ stub_read_test_word_ok
    JUMP stub_read_test_count
stub_read_test_word_ok:
    LDD W8, #0x7300
    JMPR W8
