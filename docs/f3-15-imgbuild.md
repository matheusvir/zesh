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

### Real component build (per-slot flags)

`imgbuild` defaults `-header` to `rt/rt_header.asm` and `-rt` to `rt/rt.asm`. Supply individual slot sources with the per-slot flags (`-shell`, `-stubs`, `-true`, `-false`, `-pid`, `-echo`, `-wc`, `-tokenizer`, `-dispatch`). Any omitted slot stays zero-padded (unless `-smoke` is passed):

```sh
go run ./tools/cmd/imgbuild \
  -header rt/rt_header.asm \
  -rt rt/rt.asm \
  -shell shell/shell_loop.asm \
  -stubs stubs/stubs.asm \
  -true utils/true.asm \
  -false utils/false.asm \
  -pid utils/pid.asm \
  -echo utils/echo.asm \
  -wc utils/wc.asm \
  -tokenizer shell/shell_tokenizer.asm \
  -dispatch shell/shell_dispatch.asm \
  -out-asm build/zesh.asm \
  -out-bin build/zesh.bin

# Run until PID 0 exits (defaults -exits to 0 when -root-pid >= 0;
# exits non-zero if -max-instructions times out)
go run ./tools/cmd/runner -image build/zesh.bin -root-pid 0
```

### Local label naming convention

All slots are concatenated into a single aggregate `.asm` and assembled in one `RunAssembler` pass so cross-slot calls (for example, `echo` calling `JUMP rt_strlen`) resolve directly. To avoid collisions, prefix every local label with its component name (for example, `echo_loop`, `wc_loop`, `shell_main`). If two slots define the same label, `imgbuild` fails naming both colliding slots.

### Standalone utility wrapper

To wrap a standalone utility with the build-time entry wrapper and exit trampoline:

```sh
go run ./tools/cmd/imgbuild -standalone path/to/util.asm -out-asm build/util.asm -out-bin build/util.bin
go run ./tools/cmd/runner -image build/util.bin
```
