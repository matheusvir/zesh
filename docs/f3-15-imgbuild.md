# F3-15 Image Build Pipeline and Headless Runner

Batch image composition and headless execution tooling for Front 3.

## Dependencies

Runs after the F3-02 assembler spike (#9) and F3-03 `rt_header` (#15), and unblocks the slot owners F3-05 through F3-11 (#1, #10, #12, #13, #3) as well as F3-13 (#5).

## Invocation

From the `zesh` repository root:

```sh
# Build and run all automated tests (slot boundaries, overflow, util_table,
# standalone wrapper, second RunAssembler comparison, and headless smoke runs)
go build ./...
go test ./...

# Compose a synthetic smoke image (aggregate .asm + 32768-byte .bin)
go run ./tools/cmd/imgbuild -smoke -out-asm build/smoke.asm -out-bin build/smoke.bin

# Run the composed image in the headless runner
go run ./tools/cmd/runner -image build/smoke.bin
```

To wrap a standalone utility with the build-time entry wrapper and exit trampoline:

```sh
go run ./tools/cmd/imgbuild -standalone path/to/util.asm -out-asm build/util.asm -out-bin build/util.bin
go run ./tools/cmd/runner -image build/util.bin
```
