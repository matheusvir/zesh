# F3-15 evidence

Headless runner and image composition checks for
[#47](https://github.com/matheusvir/zesh/issues/47). Tooling lives in
`tools/imgbuild/`, `tools/runner/`, and `tools/cmd/`; transcript format follows
`contracts.md` section 9.5 and 9.6.

## Results

`zepa-machine` @ `fd552f6`, headless runner (`tools/cmd/runner`).

| Run | Image | Stop at `0xC0001098` (`exit`'s `JUMP kill`) | PID | PCB W9 | Saved PC |
|---|---|---|---|---|---|
| `smoke` | 32768 bytes | 858667 instructions | 0 | 10 | `0x000000E0` |

Boot completes at `0xC00001E0` (`exception_supervisor - 4`) after 1613937 instructions. The runner resolves both PCs dynamically from `kernel.asm`.

## Reproducing a run

From the `zesh` root:

```bash
go build ./...
go test -count=1 ./...
go run ./tools/cmd/imgbuild -smoke -out-asm build/smoke.asm -out-bin build/smoke.bin
go run ./tools/cmd/runner -image build/smoke.bin
```

## Files

`smoke.transcript.txt` records the composed synthetic smoke run: revision,
harness, commands, observed runner output, and skipped checks.
