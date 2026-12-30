# F3-05 evidence

Runs of `stub_read` and the tokenizer for
[#10](https://github.com/matheusvir/zesh/issues/10). Sources live in `io/` and
`shell/`; the transcript format follows `contracts.md` section 9.5.

## Results

zepa-machine @ `fd552f6`. Each run was made in the headless runner and in a
fresh TUI session; both gave the same status and saved PC.

| Run | Source | Script line | Exit | Saved PC | TUI instructions to `b 4248` |
|---|---|---|---|---|---|
| `base` | `shell/shell_tokenizer_test.asm` | `echo hello world` | 13 | 928 | see transcript |
| `spaces` | `shell/shell_tokenizer_spaces_test.asm` | `  wc   file.txt  ` | 12 | 632 | 537627 |
| `empty` | `shell/shell_tokenizer_empty_test.asm` | empty line, then EOF | 10 | 424 | 536557 |
| `line128` | `shell/shell_tokenizer_line128_test.asm` | `echo ` + 123 characters | 12 | 624 | 543981 |
| `token128` | `shell/shell_tokenizer_token128_test.asm` | one 128-character token | 11 | 524 | 544030 |
| `line200` | `shell/shell_tokenizer_line200_test.asm` | 200 bytes, then `ls` | 12 | 788 | 546221 |
| `maxargs` | `shell/shell_tokenizer_maxargs_test.asm` | 18 tokens | 26 | 848 | 538271 |

The exit code is the token count + 10. Every test also compares the argv window
in-guest and exits 61 on a mismatch, or 60 on a wrong return value. The tests
other than `base` keep a sentinel in the reserved word `0x0C8` to show it is
never written.

`spaces`, `line128` and `token128` fill the string area with `0x5A` before the
call. Memory starts at zero, so without the fill a missing NUL would go
unnoticed.

`io/stub_read_test.asm` tests `stub_read` alone: exit 10, saved PC 1160,
headless runner only.

## Reproducing the runs

From the `zesh` root, with `zepa-machine` at the pinned revision:

```bash
build_run() {
  go run ./tools/cmd/imgbuild -shell "$2" -stubs io/stubs.asm \
    -tokenizer shell/shell_tokenizer.asm \
    -out-asm "build/$1.asm" -out-bin "build/$1.bin"
  go run ./tools/cmd/runner -image "build/$1.bin"
}
build_run base shell/shell_tokenizer_test.asm
for t in spaces empty line128 token128 line200 maxargs; do
  build_run "$t" "shell/shell_tokenizer_${t}_test.asm"
done
build_run stub_read io/stub_read_test.asm
```

In the TUI, using the `build/<run>.asm` files written above:

```bash
cd zepa-machine
go run -tags kernel . 2GB 128
```

```text
b 480
input ../build/line128.asm
b 4248
```

`b 480` stops when boot completes and `b 4248` right after `exit` stores the
status; then read W9 and PC for PID 0 in the process table. These addresses
belong to `fd552f6`; the ones in `contracts.md` section 9.2 are for `e8fd798`.
Use a fresh session for each run.

The issue text says `input shell_tokenizer.asm`. That file is a routine without
an entry point, so the composed image is used instead.

## Files

- `base.transcript.txt`: the `echo hello world` run with the argv dump.
- `cases.transcript.txt`: the other six runs.
