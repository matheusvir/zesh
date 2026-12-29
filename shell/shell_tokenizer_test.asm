; shell/shell_tokenizer_test.asm - F3-05 (#10): stub_read + tokenizer test
; Build and run from the zesh root (the test fills the shell slot):
;   go run ./tools/cmd/imgbuild -shell shell/shell_tokenizer_test.asm \
;     -stubs io/stubs.asm -tokenizer shell/shell_tokenizer.asm \
;     -out-asm build/shell_tokenizer_test.asm \
;     -out-bin build/shell_tokenizer_test.bin
;   go run ./tools/cmd/runner -image build/shell_tokenizer_test.bin
; Pass: exit 13 (3 tokens + 10). Fail: exit 60 (wrong return value),
; exit 61 (wrong argv window).
;
; Script: "echo hello world\n". The whole window 0x004..0x0CB is compared:
; argc, three pointers, thirteen null pointers, the packed strings and the
; reserved word.
    MV SP, #0x7FFC          ; entry wrapper stand-in
    MV W0, #0
    STRD W0, #0x7000        ; rewind the script
    MV W1, #16
    ; generated: tools/gen_strd.py 0x7004 --prefixed --text 'echo hello world\n'
    MV W2, #0x0011
    STRD W2, #0x7004
    MV W2, #0x6F68
    SHL W2, W2, W1
    MV W3, #0x6365
    OR W2, W2, W3
    STRD W2, #0x7008
    MV W2, #0x6C65
    SHL W2, W2, W1
    MV W3, #0x6820
    OR W2, W2, W3
    STRD W2, #0x700C
    MV W2, #0x7720
    SHL W2, W2, W1
    MV W3, #0x6F6C
    OR W2, W2, W3
    STRD W2, #0x7010
    MV W2, #0x646C
    SHL W2, W2, W1
    MV W3, #0x726F
    OR W2, W2, W3
    STRD W2, #0x7014
    MV W2, #0x000A
    STRD W2, #0x7018

    MV W8, shell_tokenizer_test_ret0
    MV W1, #-6
    ADD W8, W8, W1
    MV W1, #2
    SHL W8, W8, W1
    ADD W8, PC, W8
    JUMP shell_tokenizer
shell_tokenizer_test_ret0:
    MV W0, #3
    CMP W9, W0
    BEQ shell_tokenizer_test_count0
    JUMP shell_tokenizer_test_bad_count
shell_tokenizer_test_count0:

    MV W1, #16              ; shift amount
    MV W4, #0               ; window checks: W4 collects the mismatching bits
    LDD W0, #0x004
    MV W2, #0x0003
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x008
    MV W2, #0x0048
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x00C
    MV W2, #0x004D
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x010
    MV W2, #0x0053
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x014
    OR W4, W4, W0
    LDD W0, #0x018
    OR W4, W4, W0
    LDD W0, #0x01C
    OR W4, W4, W0
    LDD W0, #0x020
    OR W4, W4, W0
    LDD W0, #0x024
    OR W4, W4, W0
    LDD W0, #0x028
    OR W4, W4, W0
    LDD W0, #0x02C
    OR W4, W4, W0
    LDD W0, #0x030
    OR W4, W4, W0
    LDD W0, #0x034
    OR W4, W4, W0
    LDD W0, #0x038
    OR W4, W4, W0
    LDD W0, #0x03C
    OR W4, W4, W0
    LDD W0, #0x040
    OR W4, W4, W0
    LDD W0, #0x044
    OR W4, W4, W0
    LDD W0, #0x048
    MV W2, #0x6F68
    SHL W2, W2, W1
    MV W3, #0x6365
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x04C
    MV W2, #0x6C65
    SHL W2, W2, W1
    MV W3, #0x6800
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x050
    MV W2, #0x7700
    SHL W2, W2, W1
    MV W3, #0x6F6C
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x054
    MV W2, #0x646C
    SHL W2, W2, W1
    MV W3, #0x726F
    OR W2, W2, W3
    XOR W0, W0, W2
    OR W4, W4, W0
    LDD W0, #0x058
    OR W4, W4, W0
    LDD W0, #0x05C
    OR W4, W4, W0
    LDD W0, #0x060
    OR W4, W4, W0
    LDD W0, #0x064
    OR W4, W4, W0
    LDD W0, #0x068
    OR W4, W4, W0
    LDD W0, #0x06C
    OR W4, W4, W0
    LDD W0, #0x070
    OR W4, W4, W0
    LDD W0, #0x074
    OR W4, W4, W0
    LDD W0, #0x078
    OR W4, W4, W0
    LDD W0, #0x07C
    OR W4, W4, W0
    LDD W0, #0x080
    OR W4, W4, W0
    LDD W0, #0x084
    OR W4, W4, W0
    LDD W0, #0x088
    OR W4, W4, W0
    LDD W0, #0x08C
    OR W4, W4, W0
    LDD W0, #0x090
    OR W4, W4, W0
    LDD W0, #0x094
    OR W4, W4, W0
    LDD W0, #0x098
    OR W4, W4, W0
    LDD W0, #0x09C
    OR W4, W4, W0
    LDD W0, #0x0A0
    OR W4, W4, W0
    LDD W0, #0x0A4
    OR W4, W4, W0
    LDD W0, #0x0A8
    OR W4, W4, W0
    LDD W0, #0x0AC
    OR W4, W4, W0
    LDD W0, #0x0B0
    OR W4, W4, W0
    LDD W0, #0x0B4
    OR W4, W4, W0
    LDD W0, #0x0B8
    OR W4, W4, W0
    LDD W0, #0x0BC
    OR W4, W4, W0
    LDD W0, #0x0C0
    OR W4, W4, W0
    LDD W0, #0x0C4
    OR W4, W4, W0
    LDD W0, #0x0C8
    OR W4, W4, W0
    MV W0, #0
    CMP W4, W0
    BEQ shell_tokenizer_test_pass
    MV W8, #61
    SYSCALL #2
shell_tokenizer_test_pass:
    LDD W8, #0x004
    MV W0, #10
    ADD W8, W8, W0          ; 10 + argc
    SYSCALL #2
shell_tokenizer_test_bad_count:
    MV W8, #60
    SYSCALL #2
