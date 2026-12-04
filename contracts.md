# Front 3 shell contracts

Status: **frozen v1 candidate** for the Front 3 shell, utility, and harness arc. Pending user approval and the Front-1/Front-2 review in task 4.2.

Ground truth: `zepa-machine` submodule, commit `e8fd798` (`sackOS-paginated`). Every kernel citation below is a line in `zepa-machine/sackOS/kernel.asm` at that revision unless another file is named. Breakpoint addresses and kernel line numbers are revision-pinned; see section 9.3 for the re-derive rule.

This document is normative for Front 3 code. It does not redefine Front 1 or Front 2 surfaces; those appear as change requests in section 10.

## 1. Register discipline

### 1.1 Syscall registers

| Role | Register | Rule |
|---|---|---|
| Syscall id | W9 | The `SYSCALL #n` instruction writes `n` into W9 before trapping. Do not preload W9. The kernel dispatcher reads W9. |
| Argument | W8 | At most one argument, in W8. It is read by the kernel from the saved PCB copy. |
| Return | W9 | The kernel writes the result into PCB W9 and restores it to the CPU on resume. |
| Dead state | W8, W9 | Neither register may hold live state across a syscall. Treat both as destroyed. |

Ground truth: the `SYSCALL` operation stores the instruction immediate in W9 (`machine/zepa.go`, `func (m *Machine) syscall`), the exception path saves W8 and W9 into the PCB (`kernel.asm:186-189`), and `syscall_int` dispatches on W9 (`kernel.asm:747-771`). Returning through `schedule` restores the saved registers.

The current kernel also saves and restores W0 through W7 around a syscall, but the ABI gives no `W0–W7` preservation guarantee: they are caller-saved, and Front 3 code SHALL NOT rely on their survival across a syscall. Only W9 carries a defined return value; W8 and W9 are never live across a call.

### 1.2 Internal call convention

Internal calls, including every `stub_*` call and every `rt.asm` helper, use the same convention:

| Role | Register |
|---|---|
| Return link | W8 |
| Argument 1 | W7 |
| Argument 2 | W6 |
| Argument 3 | W5 |
| Return value | W9 |

No register is callee-saved. A callee may clobber W0 through W7 and W9. The callee returns with `JMPR W8`. The caller must not expect W8 or W9 to survive the call.

Utilities are functions under this convention. A utility returns its status in W9 and executes `JMPR W8`. The spawn path or the harness owns the actual `exit`; a utility does not issue `SYSCALL #2` unless its task says otherwise.

## 2. Syscall invocation

A syscall is written as:

```asm
MV W8, #arg          ; omit for a syscall with no argument
SYSCALL #id
; W9 now holds the return value
```

Rules:

1. The id is the immediate operand of `SYSCALL`. `MV W9, #id` before the instruction is pointless because the instruction overwrites W9.
2. A syscall has zero or one argument. Multi-argument syscalls are not part of this contract (F1-CR-2).
3. W8 and W9 are dead after the instruction. Do not branch on W8 and do not keep a loop counter in W9.
4. A syscall may reschedule the process. W0 through W7 are preserved by the current kernel, but they are caller-saved by contract.

## 3. Frozen syscall table and buffer encoding

### 3.1 Syscall table

| Id | Name | Argument | Return | Owner | State at `e8fd798` |
|---|---|---|---|---|---|
| 0 | `fork` | none | Parent: child PID in W9. Child: `-2` in W9. No free PCB: `-1` in W9. | Kernel | Implemented (`kernel.asm:969-1379`) |
| 1 | `wait` | W8 = 4-aligned status slot address | Child PID in W9; child status word written to the slot. No child: `-1` in W9. Bad slot: fault, PCB W9 = 1. | Kernel | Implemented (`kernel.asm:1381-1602`) |
| 2 | `exit` | W8 = status word | Does not return | Kernel | Implemented (`kernel.asm:1605-1635`) |
| 3 | `getPID` | none | Running PID in W9 | Kernel | Implemented (`kernel.asm:1638-1661`) |
| 4 | `rele` | none | No defined value | Kernel | Implemented as a reschedule (`kernel.asm:1664-1665`) |
| 5 | `exec` | Front 2 defined | Front 2 defined | Front 2 | Not dispatched at `e8fd798`; Front 3 must not redefine it |
| 6 | `read` | W8 = buffer pointer, length-prefixed | W9 = byte count; 0 at EOF; negative on error | Front 1 implementation, Front 3 contract | Not dispatched at `e8fd798`; F1-CR-1 |
| 7 | `write` | W8 = buffer pointer, length-prefixed | W9 = byte count; negative on error | Front 1 implementation, Front 3 contract | Not dispatched at `e8fd798`; F1-CR-1 |
| 8 | `readfile` | **RESERVED**, one argument in W8 | None defined; not an agreed Front 2 ABI; no agreement planned | Front 2 | Not dispatched at `e8fd798`; F2-CR-1 optional |

Verification at `e8fd798`: `syscall_int` compares W9 against 0, 1, 2, 3, and 4 in that order (`kernel.asm:753-771`). Any other id takes the invalid-syscall path that stores `-1` in PCB W9 and reschedules (`kernel.asm:773-796`). Therefore ids 5, 6, 7, and 8 are free in the current dispatcher; id 5 belongs to Front 2, and ids 6 and 7 are frozen here for Front 1 to implement under F1-CR-1. Id 8 is not an agreed Front 2 ABI; no agreement planned.

`exec` (5) is owned by Front 2 as `ImageID`-based execution. Front 3 code SHALL NOT issue `SYSCALL #5` directly. Only the real `stub_exec` supplied for F3-13 may do so.

### 3.2 Length-prefixed buffer encoding

A read or write buffer is a word count followed by payload bytes:

| Offset | Read | Write |
|---|---|---|
| `+0` | Capacity in bytes, supplied by the caller | Length in bytes, supplied by the caller |
| `+4` | Payload area | Payload area |

Rules:

1. The count word is a 32-bit value.
2. A single `read` or `write` call transfers at most 512 payload bytes (`MAX_XFER = 512`). Larger transfers are loops at the caller.
3. `write` is all-or-nothing for lengths up to 512 bytes. It returns the length on success and a negative value on failure; it never partially writes a short count. A length of 0 returns 0 and copies nothing.
4. `read` is a byte-stream read. It copies at most `min(capacity, pending)` bytes into `+4`, stores that count at `+0`, and returns it. It stops after the first LF is consumed; the LF is included, and a single read never returns more than one line. It does not append a NUL terminator; the caller terminates strings.
5. An empty line is delivered as a 1-byte LF and returns 1, never 0.
6. `read` returns 0 only at EOF, which means the ring is empty and the EOF flag is set; the zero-capacity call (rule 9) is the one non-EOF case that returns 0. Pending bytes are always delivered before EOF.
7. An overlong line is retained as a remainder and delivered through deterministic chunking; bytes are never silently discarded. A caller that wants a whole line loops until it observes the LF.
8. The shell-level overlong-line rule is: truncate at the buffer boundary and drain the remainder to the terminating LF in a bounded loop.
9. A capacity of 0 returns 0, writes 0 to `+0`, and consumes nothing. It MUST NOT be interpreted as EOF.
10. The buffer header and payload must be 4-byte aligned.
11. `readfile` is not a read/write variant. Its one-argument form is not an agreed Front 2 ABI; no agreement planned. F2-CR-1 is optional future work. Front 3 uses the three-argument `stub_readfile` described in section 7.

The console read model in rules 4 through 9 is imported by reference from INT-06 (#48) amendments 1-4 (signed in [`docs/int-console-io-contract.md`](docs/int-console-io-contract.md); the closed draft PR #51 is superseded) and F1-06 (#58); this document does not restate the ring mechanics.

Ground truth for the 512-byte bound: the current kernel has no read/write implementation, so 512 is a Front 3 design limit chosen to fit one page and to keep a single-word count safe (design decision D4). The console bridge default is two 1024-byte rings per INT-06 (#48) amendments 1-4; F1-03/F1-05 consume the signed layout. The per-call cap stays `MAX_XFER = 512`.

### 3.3 Static buffer sizes

| Name | Value | Meaning |
|---|---|---|
| `MAX_LINE` | 128 bytes | Maximum input line payload, excluding terminator |
| `MAX_ARGS` | 16 | Maximum argv entries, including `argv[0]` |
| `ARGV_STR_CAP` | 128 bytes | Total inline string area in the argv window |
| `MAX_XFER` | 512 bytes | Maximum payload per read or write call |
| `MIRROR_CAP` | 3068 bytes | Output mirror payload capacity |
| `READFILE_CAP` | 1024 bytes | Recommended maximum `stub_readfile` destination |

`ARGV_STR_CAP` is a hard boundary: argv staging never writes the reserved word at `0x0C8` or any byte beyond it. A string longer than the 128-byte area is truncated with a NUL forced at `0x0C7`. An overlong token is truncated and its remainder is drained to the terminating LF in a bounded loop, matching the shell overlong-line rule in section 3.2.

### 3.4 Negative error values (ids 6 and 7)

These values apply only to `read` (6) and `write` (7). They do not redefine existing conventions: `fork` returns `-1` for no free PCB, `wait` returns `-1` when the process has no children, and the invalid-syscall path stores `-1`. The values were chosen in the #53 decision record and are defined in this section.

| Error | Name | Meaning |
|---|---|---|
| `-1` | `EINVAL` | Generic invalid argument: misaligned buffer header or payload (section 3.2 rule 10), a length above `MAX_XFER = 512` (section 3.2 rule 2), or an invalid count word. |
| `-2` | `EFAULT` | Invalid user address or unmapped buffer: the buffer header or payload is not in mapped user memory. |
| `-3` | `ENOSPC` | Insufficient output-ring space: `write` only; the output ring has fewer free bytes than the requested length, nothing is copied (all-or-nothing, section 3.2 rule 3). |
| `-4` | — | Reserved: console-not-attached. Held for a future decision that chooses a return value over blocking; no current syscall returns it. |
| `-5` | — | Reserved: internal transport error. |

`read` returns a positive count on success, `0` only at EOF — the zero-capacity call returns `0` without consuming and is not EOF (section 3.2 rule 9) — and a negative value from the table above on failure; `write` returns the length on success and a negative value on failure, never a short count (section 3.2 rule 3).

## 4. Argv transport

### 4.1 Fixed in-image window

Every utility image carries a fixed argv window inside its own image extent:

| Address | Size | Field |
|---|---|---|
| `0x004` | 4 | `argc`, a 32-bit count, `0 <= argc <= 16` |
| `0x008` | 64 | `argv[0]` through `argv[15]`, 16 absolute pointers, 4 bytes each |
| `0x048` | 128 | Inline NUL-terminated argument strings |
| `0x0C8` | 4 | Reserved, must be zero |
| `0x0CC` | 0 | Window end, exclusive |

The last valid byte of the window is `0x0CB`. The window is exactly 50 words: one `argc` word, 16 pointer words, 32 string words, and one reserved word. It is part of the 216-byte header described in section 5.

Rules:

1. `argv[i]` is an absolute virtual address. The utility image is loaded at virtual address 0, so the pointer value is also the image offset.
2. Each string is NUL-terminated and lies in `0x048..0x0C7`. A string may not cross the end of the string area.
3. `argc` counts `argv[0]` as the command name. `argc = 0` means an empty argument list.
4. Unused pointer slots contain 0.
5. The window is data. It is never executed; the header's first word jumps over it to `_start`.
6. All window addresses are literals. The assembler resolves labels to relative instruction offsets, so a label may not be used as an absolute address in `MV`, `LDD`, or `STRD`.
7. Staging never writes the reserved word at `0x0C8` or any byte beyond it. A string that would exceed the 128-byte area is truncated with a NUL forced at `0x0C7`. An overlong token is truncated and its remainder is drained to the terminating LF in a bounded loop, matching the shell overlong-line rule in section 3.2.

### 4.2 Staging rule: before `SYSCALL #0`

The shell stages the argv window in its own image **before** it executes `SYSCALL #0` (`fork`). The fork page copy delivers the staged bytes to the child.

```asm
; 1. write argc, pointers, and strings into 0x004..0x0CB
; 2. then fork
SYSCALL #0
```

The parent must not attempt to write the child's memory after the fork. Fork copies the parent's mapped pages at the syscall (`kernel.asm:1251-1271`); the parent has no mapping to the child's pages afterward. The child reads the window from its own copy.

Ground truth for the copy: `fork` scans all 786432 page-table entries (`kernel.asm:1137-1150`), and for each valid PTE it maps a frame in the child and copies the 4 KB page (`kernel.asm:1232-1271`). The child's W9 is set to `-2` and the parent's W9 to the child PID (`kernel.asm:1298-1307`).

### 4.3 Child entry and the utility table

The child reaches the utility through the in-image utility table. The table is part of the same fat image, so the argv window is already present in the child's copy. A table entry is a code address; the child jumps to it with `JMPR`.

The spawn path sets W8 to a return trampoline before jumping to the utility. The utility returns its status in W9 and executes `JMPR W8`. The trampoline copies W9 into W8 with `OR W8, W9, W9` and issues `SYSCALL #2`. This keeps `exit` ownership in the spawn path (design decision D7).

### 4.4 Real `exec` limitation

Real `exec` (5, `ImageID`) loads a new image. It does **not** carry dynamic argv in the current design. A utility entered through real `exec` may rely only on argv that was assembled statically into its image at `0x004..0x0CB`. Dynamic argv delivery through `exec` is out of scope and is tracked as F2-CR-1. F3-13 uses a static-argv echo variant for the host-loaded demo.

Every standalone flat image carries a build-time entry wrapper that establishes a valid W8 before the utility body. At `_start` the wrapper loads W8 with the absolute address of the exit trampoline and then enters the utility body; the trampoline (`OR W8, W9, W9` / `SYSCALL #2`) sits after the body and is reached only via the utility's `JMPR W8`. The utility source stays shared. Front 2 supplies no link. F3-15 (#47) owns the build, and F3-13 (#5) owns the wiring.

## 5. Image layout, header, and composition

### 5.1 Address map

| Range | Size | Use |
|---|---|---|
| `0x0000..0x00D7` | 216 bytes | `rt/rt_header.asm`: jump word, argv window, padding, `_start` label (section 5.3) |
| `0x00D8..0x0FC3` | 3820 bytes | Shell code slot (F3-11, `shell/shell_loop.asm`) |
| `0x0FC4..0x0FFF` | 188 bytes | Padding. VA `0x0FC4` is the low alias of kernel breakpoint `b 4036` (`0xC0000FC4`); no executable code may land there |
| `0x1000..0x17FF` | 2048 bytes | Runtime library slot (`rt/rt.asm`, F3-03/F3-04) |
| `0x1800..0x1FFF` | 2048 bytes | Stub layer slot (`io/stubs.asm`) and the utility table (section 5.6) |
| `0x2000..0x23FF` | 1024 bytes | `true` slot |
| `0x2400..0x27FF` | 1024 bytes | `false` slot |
| `0x2800..0x2BFF` | 1024 bytes | `pid` slot |
| `0x2C00..0x2FFF` | 1024 bytes | `echo` slot |
| `0x3000..0x33FF` | 1024 bytes | `wc` slot |
| `0x3400..0x37FF` | 1024 bytes | Tokenizer slot (F3-05, `shell/shell_tokenizer.asm`) |
| `0x3800..0x3BFF` | 1024 bytes | Dispatch slot (F3-06, `shell/shell_dispatch.asm`) |
| `0x3C00..0x5FFF` | 9216 bytes | Reserved for future slots; any new slot is a versioned layout change (section 10.3) |
| `0x6000..0x6BFF` | 3072 bytes | Output mirror; runtime I/O only (section 5.2). Static data is forbidden here |
| `0x6C00..0x6DFF` | 512 bytes | `help_block` static text (F3-06) |
| `0x6E00..0x77FF` | 2560 bytes | Static data: fixtures, embedded samples, generated-at-runtime bases |
| `0x7230` | 4 bytes | Frozen wait status slot |
| `0x7800..0x7FFB` | 2044 bytes | Software stack region; `SP_INIT = 0x7FFC`, push pre-decrements SP, first push at `0x7FF8` |
| `0x7FFC..0x7FFF` | 4 bytes | Stack top word; never pushed into |
| `0x8000..0xFFFF` | 32768 bytes | Outside the Front 3 data split; do not use |

Slots have fixed boundaries. Editing a component's content never moves any address; a component that exceeds its slot fails the build with the component name and overflow size, and widening a slot is a versioned layout change (section 10.3).

The image is loaded at virtual address 0 and pages inside the loaded image length are mapped by the loader (`kernel.asm:603-631`); a full 32 KiB image maps 8 pages, VA `0x0000..0x7FFF`. Code above `0x5FFF` is forbidden even though the loader accepts a larger image. The kernel starts the user SP at `0xC0000000`, so the entry wrapper materializes `MV SP, #0x7FFC` before any stack use.

VA `0x15A0`, inside the runtime library slot, is the low alias of kernel breakpoint `b 5536` (`0xC00015A0`). The TUI matches both the low and the high address (`tui.go:213-216`), so legacy TUI runs may stop on rt library code by mistake; the headless runner (section 9.6) recognizes only the high addresses, and legacy TUI evidence must record which address fired.

Loader limits: `LoadBuffer` rejects an image longer than `65536 - 4 = 65532` bytes (`machine/zepa.go`, `bufferSize` and `LoadBuffer`). The cross-assembler emits 4-byte words, so every image length is a multiple of 4. An image may be shorter than `0x8000`; pages inside the loaded image length are mapped by the loader, and pages beyond it are demand-mapped on first touch by the page-fault handler (`kernel.asm:831-964`).

### 5.2 Mirror format

The fake `stub_write` writes to the output mirror:

| Address | Field |
|---|---|
| `0x6000` | First payload byte |
| `0x6BFC` | Total payload length, 32-bit, little-endian |
| `0x6C00` | End of mirror |

Payload capacity is `0x6BFC - 0x6000 = 3068` bytes. A fake write that would exceed capacity fails with a negative return and copies nothing. The mirror is secondary evidence (section 9); the primary evidence is an in-guest comparison and `exit 10`.

### 5.3 `rt_header.asm` and the runtime library

Every image begins with the same 216-byte header, delivered by `rt/rt_header.asm` (F3-03):

| Offset | Content |
|---|---|
| `0x000` | One `JUMP _start` word. At instruction 0 the label resolves to a relative offset of 54 instructions, so the CPU lands on `0x0D8`. |
| `0x004..0x0CB` | The 200-byte argv window from section 4.1. Placeholder words; the shell overwrites them with runtime data before fork. |
| `0x0CC..0x0D7` | Three reserved padding words. Never executed. |
| after word 54 | The label `_start:`, with no additional instruction, so the isolated header assembles to exactly 216 bytes and `JUMP _start` resolves to offset 54. When the aggregate source is composed (section 5.5), `_start` binds to the first instruction of the next component. |

`rt/rt.asm` is the runtime library (`memcpy`, `strcmp`, `strlen`, `itoa`, `do_wait`, and the rest from F3-03/F3-04). It is composed after the header inside the runtime library slot; it is not the header and carries no size constraint of its own beyond that slot. F3-03 delivers both `rt_header.asm` and the first library batch.

Build-time assertions:

1. The assembled `rt_header.asm` object, taken alone, is exactly 216 bytes.
2. The symbol `_start` resolves to byte address `0x0D8` in the composed image, which is instruction index 54.
3. The first instruction is a jump whose relative immediate is `54`.

Every standalone flat image carries a build-time entry wrapper, before the utility body, that establishes a valid W8. At `_start` the wrapper loads W8 with the absolute address of the exit trampoline and then enters the utility body; the trampoline (`OR W8, W9, W9` / `SYSCALL #2`) sits after the body and is reached only via the utility's `JMPR W8`. Utility source stays shared. Front 2 supplies no link. F3-15 (#47) owns the build; F3-13 (#5) owns the wiring.

The header and layout asserts belong to the image build pipeline (F3-15). A per-utility prologue is forbidden because it would move the frozen window and code addresses; the entry wrapper is prepended by the build at composition time, not written into utility sources.

### 5.4 Assembler constraints

The cross-assembler has no data-section directive. Every line is an instruction or a label; a label is resolved to a relative instruction offset, not to an absolute address. Consequences:

1. Put data in the image with instructions (`STRD`, `STRB`) or generate it at runtime. Large fixtures are generated at runtime; small byte strings may be materialized with `STRD`/`STRB`.
2. Use literal addresses in `MV`, `LDD`, and `STRD`. Never write `MV W0, #some_label`.
3. `MV` takes a 16-bit signed immediate. Every frozen Front 3 address is at or below `0x7FFF`, so every frozen address is directly loadable. Addresses at or above `0x8000` require construction with shifts and adds.
4. `MV` does not copy a register. Copy with `OR Wd, Ws, Ws`; this is the idiom used to move a `stub_*` argument from W7 into the syscall argument register W8.
5. Labels are resolved only within the single assembler call (one source file, `cross-assembler.go:258-295`). There is no linkage between separately assembled objects, which is why composition is defined at source level in section 5.5.

### 5.5 Composition model

The image is composed at source level, never by concatenating independently assembled objects. The build pipeline (F3-15) generates one aggregate `.asm` in slot order — `rt_header`, shell, runtime library, stubs, `true`, `false`, `pid`, `echo`, `wc`, tokenizer, dispatch — with each component padded to its slot boundary, invokes `RunAssembler` exactly once on that aggregate, and pads the emitted binary with zero words to 32768 bytes.

Ground truth: `RunAssembler` returns a flat binary of 4-byte words and resolves labels to relative instruction offsets within one call only (`cross-assembler.go:217-295`); `Machine.LoadBuffer` accepts up to `65532` bytes and maps `ceil(size/4096)` pages (`machine/zepa.go:89-91`, `kernel.asm:519-631`), so a 32768-byte image maps 8 pages with no partial-page padding.

The build fails the composition if any component exceeds its slot. F3-15 proves the pipeline on synthetic smoke components sized to every slot boundary; each later task (F3-05, F3-06, F3-07, F3-08, F3-09, F3-10, F3-11) then drops its real component into its slot and re-runs the same pipeline.

### 5.6 Utility table

The utility table is data in the stub slot. Entry `i` lives at `0x1800 + 4*i`, 32-bit little-endian, and holds the absolute code address of slot `i`:

| Index | Utility | Slot address |
|---|---|---|
| 0 | `true` | `0x2000` |
| 1 | `false` | `0x2400` |
| 2 | `pid` | `0x2800` |
| 3 | `echo` | `0x2C00` |
| 4 | `wc` | `0x3000` |

The build generates the table words from the same slot manifest that drives composition, patches them little-endian at `0x1800`, and asserts the emitted values against the manifest. A hand-typed entry that diverges from the manifest is a build error, not a runtime bug. `stub_exec` loads entry `i` with `LDD` from `0x1800 + 4*i` and never hard-codes a utility address.

## 6. Exit codes and wait status

### 6.1 Exit-code table

`exit` takes the status from PCB W8 (`kernel.asm:1627-1633`). The kernel stores that value into PCB W9 and kills the process (`kernel.asm:1635`). The status is observable in the PCB until cleanup.

| Code | Meaning | Test use |
|---|---|---|
| 0 | Success | Clean exit |
| 1 | General fault, including a bad wait slot | Never a test result |
| 2 | External kill (`kill <pid>`) | Never a test result |
| 3 | Page fault or out of frames | Never a test result |
| 4 | Exec invalid (Front 2) | Never a test result |
| 5 through 9 | Reserved | Do not use |
| 10 | Test pass, base code | Primary pass |
| 11 through 59 | Test pass with value `10 + N`, `1 <= N <= 49` | Primary pass with a small payload |
| 60 | Test failure, base code | Primary failure |
| 61 | Test failure, alternate code | Primary failure |
| 127 | Command not found | Shell only |

Codes 1 through 4 are reserved for kernel or Front 2 outcomes and SHALL NOT be used as test results. A test that needs to report a value uses `10 + N` with `N <= 49`.

The `false` utility keeps Unix semantics and exits with 1. Because 1 is also the general-fault code, `false` SHALL NOT be validated by its standalone status. It is validated on the clean-exit path at breakpoint `b 4036`:

1. Stop at `b 4036` (`0x0FC4`), the instruction after `exit` stores the status in PCB W9 and before cleanup.
2. Read PCB W9. It must be 1.
3. Confirm the saved PC is one word past the `SYSCALL #2` instruction.
4. Confirm the fault handler was not taken. PC 4036 is reached only through the `exit` path; the fault path jumps directly to `kill`.

For a positive wait-collection proof, use a child that exits with 11. The parent waits, adds 10, and exits with 21. Both statuses are permitted test codes; status 21 cannot be confused with a fault, a kill, or a pass base code.

### 6.2 Wait touch idiom

`wait` requires a status slot that is 4-byte aligned, in user space, and mapped (`kernel.asm:1405-1434`). An unmapped, misaligned, or kernel-space slot faults the parent with PCB W9 = 1 (`kernel.asm:800-827`). The kernel then writes the child status to the slot and returns the child PID in W9 (`kernel.asm:1511-1519`).

Every wait SHALL use this sequence:

```asm
STORE W0, W1        ; W1 = 0x7230, exact frozen slot; this touch maps the page
OR W8, W1, W1       ; W8 = status slot address; MV cannot copy a register
SYSCALL #1          ; W9 = child PID; memory[0x7230] = child status
```

Rules:

1. The slot is `0x7230`, 4-byte aligned, and lies in the data region.
2. The `STORE` must target the exact slot and must appear immediately before the W8 load and `SYSCALL #1`. It is the page-touch that makes the slot mapped.
3. The value stored by the touch is irrelevant; it is overwritten by the kernel when the child is collected.
4. Wait returns the child PID in W9 on success. A return of `-1` means the process has no children (`kernel.asm:1437-1451`).
5. Never reuse the slot for anything else while a wait is outstanding.
6. Do not busy-wait on the slot. `wait` blocks and reschedules.
7. If this sequence is inside a function, the caller spills the W8 link to a 4-byte stack slot (or equivalent owned memory word) before overwriting W8, reloads it after the trap, and returns with `JMPR W8`. A register-only save is non-conforming. `SYSCALL` restores the argument that was in W8, not the link (section 1.1).

## 7. Stub layer

### 7.1 Public labels and signatures

All public labels use the internal call convention from section 1.2. `stub_exec` has two paths: an in-image spawn path and a host-load exec path.

| Label and path | Arguments | Return | Fake behavior (`stubs.asm`) | Real behavior (`syscalls.asm`) |
|---|---|---|---|---|
| `stub_read` | W7 = buffer pointer (`[0]` = capacity) | W9 = count, 0 at EOF, negative on error | Byte-stream read per section 3.2: copy at most `min(capacity, pending)`, stop after the first LF consumed (LF included, at most one line per read), empty line is a 1-byte LF, EOF only when the ring is empty and the EOF flag is set, pending bytes before EOF, overlong remainder retained through deterministic chunking; capacity 0 returns 0, writes 0 to `+0`, and consumes nothing | Spill the W8 link to a 4-byte stack slot, `OR W8, W7, W7`, `SYSCALL #6`, reload the link, `JMPR W8` |
| `stub_write` | W7 = buffer pointer (`[0]` = length) | W9 = length, negative on error | Append payload to the mirror at `0x6000`; update `0x6BFC`; all-or-nothing at capacity; length 0 returns 0 and copies nothing | Spill the W8 link to a 4-byte stack slot, `OR W8, W7, W7`, `SYSCALL #7`, reload the link, `JMPR W8` |
| `stub_exec` (in-image spawn path) | W7 = utility table index; W6 = argv window address (`0x004`); W5 = argc | Parent: W9 = child PID, or `-1` on fork failure. Child: never returns to the caller. | `SYSCALL #0`; parent returns the child PID; child loads the table entry, sets its own W8 to the exit trampoline, and jumps | Same spawn path; F3-13 does not swap this row |
| `stub_exec` (host-load exec path) | W7 = Front-2-issued opaque ImageID | Never returns | Not provided by the fake layer | `OR W8, W7, W7`; `SYSCALL #5` (Front 2 `exec`); never returns; no dynamic argv; call-site-visible |
| `stub_readfile` | W7 = path pointer; W6 = destination; W5 = maximum bytes | W9 = bytes copied (truncated to W5), or negative if not found | Resolve the name against an embedded name-to-blob table; copy whole file; truncate to W5 | Front 2 filesystem read (F2-CR-1); id 8 is not an agreed Front 2 ABI |

The real `stub_read` and `stub_write` spill the W8 link to a 4-byte stack slot before they overwrite W8 with the syscall argument, reload it after the trap, and return with `JMPR W8`. A register-only save is non-conforming. The stack slot lives in the frozen stack region (`0x7800..0x7FFB`); push pre-decrements `SP`, whose initial value is `SP_INIT = 0x7FFC`, materialized by the entry wrapper with `MV SP, #0x7FFC` because the kernel starts the user SP at `0xC0000000`. This is required because `SYSCALL` saves and restores the W8 value at the trap, which is the syscall argument, not the stub's return link (section 1.1). Fake stubs leave W8 untouched and return with `JMPR W8`. The ABI gives no `W0–W7` preservation guarantee (section 1.1); the spill rule above is the frozen link-preservation choice of #53.

### 7.2 Swap rule

`stubs.asm` is the fake implementation. `syscalls.asm` is the real implementation. Both provide the same public labels with the same signatures and the same W9 return shape.

- F3-12 swaps `stub_read` and `stub_write` to their real forms after F1-CR-1 lands. This swap is file-only and never changes call sites.
- F3-13 wires the host-load exec path. That wiring is call-site-visible, because the caller selects the exec path and must not place code after a real-exec call.
- Utilities and the shell call the public labels. They never call syscall ids 5, 6, 7, or 8 directly.

### 7.3 `stub_exec` divergence

The fake `stub_exec` returns in the parent and never returns to the caller in the child. The child path jumps to a utility and the utility returns to a trampoline that exits with the utility's W9. The real host-load `exec` diverges: it replaces the calling image and never returns in any process. A table index is never a valid ImageID; ImageID provenance and failure semantics are Front 2's (§10.1). Parent code after a real-exec call is dead; call sites must not place post-exec cleanup after the call.

Every standalone flat image carries a build-time entry wrapper that establishes a valid W8 before the utility body. At `_start` the wrapper loads W8 with the absolute address of the exit trampoline and then enters the utility body; the trampoline (`OR W8, W9, W9` / `SYSCALL #2`) sits after the body and is reached only via the utility's `JMPR W8`. The utility source stays shared. Front 2 supplies no link. F3-15 (#47) owns the build; F3-13 (#5) owns the wiring.

## 8. Console dependency

Front 3 does not define the TUI console mechanism. The requirements are frozen in the INT-06 bridge:

- INT-06 (#48) amendments 1-4, requirements R1 through R6 (signed in [`docs/int-console-io-contract.md`](docs/int-console-io-contract.md); the closed draft PR #51 is superseded). Those amendments are normative for console mechanics; this document stays normative for the syscall ABI.
- R1: a TUI mechanism delivers a typed line to `read` (6).
- R2: `write` (7) output is displayed on a readable console surface.
- R3: newline semantics are explicit; one line terminator byte.
- R4: an EOF syntax makes a blocked `read` return 0.
- R5: blocking does not freeze the TUI.
- R6: a reproducible command sequence for F3-12.
- F1-07 (#59) implements all-or-nothing `write` for lengths up to `MAX_XFER = 512`.
- F1-08 (#60) owns the TUI console: `console on` / `console off`, the Console pane, input routing, and output drain.
- The R6 demo is owned by F1-12 (#64, evidence) and F3-12 (#4, byte-for-byte assertions). It runs against a console-capable revision, not `e8fd798`.

At `e8fd798`, ids 6 and 7 are not implemented; the kernel dispatcher handles only 0 through 4 (`kernel.asm:753-771`) and returns `-1` for any other id (`kernel.asm:773-796`). Until F1-CR-1 lands, the stub layer is the only implementation. F3-12 is the only Front 3 task blocked by F1-CR-1; the rest of the arc runs on stubs.

The earlier INT-06 draft proposed a console frame at physical `0x00303000`; that address falls inside PCB 1's 3 MiB page table and is not usable. The replacement frame is owned by INT-06 (#48 amendment 1) and F1-03 (#55): physical `0x3012A000`, range `[0x3012A000, 0x3012B000)`, kernel VA `0xF012A000`. Selection, reservation, and verification against all F2-01 regions are F1-03's. This document does not bless the address.

## 9. Test evidence conventions

### 9.1 Primary and secondary evidence

Primary evidence is in-guest:

1. Compare the observed bytes against an expected byte string in guest memory.
2. Exit with 10 on success, 60 or 61 on failure.
3. Keep codes 1 through 4 out of test results.

Secondary evidence is the output mirror at `0x6000` plus its length at `0x6BFC`. It is useful for humans but is not the assertion. At `e8fd798` the TUI Memory pane is PC-centered and does not provide an arbitrary raw byte dump; a `mem <addr> <len>` command is requested as F1-CR-3. When that command lands, the mirror becomes easier to inspect, but it remains secondary.

### 9.2 Breakpoints

The following PC breakpoints are frozen for `e8fd798`:

| Command | Decimal | Meaning |
|---|---|---|
| `b 0` | 0 | Loaded program entry, before its first instruction |
| `b 4036` | 4036 (`0x0FC4`) | Immediately after `exit` stores the status in PCB W9, before cleanup (`kernel.asm:1633`) |
| `b 5536` | 5536 (`0x15A0`) | Kernel idle loop after process cleanup |

Observed offsets from the F3-00 recon: `b 300` stops at kernel boot complete; `b 4036` is `0xC0000FC4`; `b 5536` is `0xC00015A0`.

Rules:

1. Capture PCB W9 at `b 4036`, before the process is removed. Do not wait for `b 5536` to read a status.
2. Reading the live CPU W9 is not the same as reading the saved PCB W9. Use the PCB Vector pane or the saved-register view.
3. `b` has no timeout. A breakpoint that is never hit spins forever. Quit the TUI to recover.
4. Breakpoints use decimal addresses in the TUI. The hex values above are documentation only.

### 9.3 Revision pinning and re-derive rule

The breakpoint addresses and kernel line numbers apply only to `e8fd798`. After any kernel change:

1. Re-run the three F3-00 samples (`small`, `syscall`, `fork`) on the new revision.
2. Re-derive the entry, post-exit, and idle PCs.
3. Update this document in the same PR as the kernel bump.
4. Re-run one end-to-end probe before any shell evidence is recorded.

An unreviewed breakpoint address is not evidence.

### 9.4 Fork tests use breakpoints, not `play`

`fork` scans 786432 page-table entries (`kernel.asm:1137-1150`) and copies every mapped page (`kernel.asm:1251-1271`). A one-page parent takes roughly 11 million instructions. At `play`'s 100 ms per instruction, that is about 13 days per fork. Fork tests SHALL use breakpoints only. `play` is acceptable only for non-fork demos that are short enough to finish.

### 9.5 Evidence transcript format

A recorded run names, in order:

1. The revision (`git -C zepa-machine rev-parse HEAD`).
2. The harness used: headless runner (section 9.6) or legacy TUI. TUI runs record the exact commands (`b`, `input`, `d`, `reg`, `pcb`, `refresh`) and which address fired for aliased breakpoints (`0x0FC4`/`0x15A0` low, `0xC0000FC4`/`0xC00015A0` high).
3. Each observed stop with its instruction count.
4. The PCB W9 value before cleanup, with the PID, plus the saved PC where the runner reports it.
5. The in-guest result (exit code 10 or 60/61) and the mirror length.
6. Any skipped check, with the reason.

Do not paste reconstructed output. If a run was not executed, label the artifact as unexecuted.

### 9.6 Headless runner (primary harness)

The primary evidence harness is the headless runner owned by F3-15 (#47): a `go` command in `zesh` that boots the machine, runs a composed image, and reports exit events without the TUI and without `play`'s 100 ms per instruction. The runner module uses the submodule directly:

```text
require zepa-machine v0.0.0
replace zepa-machine => ../zepa-machine
```

The `machine` package imports no TUI toolkit (`machine/zepa.go:3-8`), so the runner needs no build tags. It reproduces the kernel boot of `main_kernel.go:26-65`: mount the kernel image, set `0x2000`, `0x2004`, `0x2008`, start `Boot`, wait for boot completion, and only then inject the program (`RunAssembler` output through `LoadBuffer`, checking the returned boolean the TUI currently ignores).

Exit capture rules:

1. Stop only at the high post-exit address `0xC0000FC4`, never at the low alias.
2. Read `running_pid = LE32(memory[0x2010:])`, `pcb = 0x2024 + pid*0x300050`, `status = LE32(memory[pcb+56:])`, `saved_pc = LE32(memory[pcb+60:])` (offsets per `machine/debug.go:1321-1348`).
3. Register every exit event. Fork harnesses hit the child's exit first; the runner either lists all events or takes a root-PID selector, so a parent's collected-status proof is never read off the child's exit.
4. Report the saved PC: it distinguishes a clean `false` exit (1) from a fault (also 1) by the one-past-`SYSCALL` return address.
5. Enforce a configurable instruction limit. `Boot` never completes and a lost stop spins forever; the runner aborts at the limit and labels the run as timed out.

The runner does not translate VA to PA for host-side dumps (`GetMemory` returns physical memory, `machine/zepa.go:638-640`). Assertions stay in-guest per section 9.1; the mirror remains secondary until F1-CR-3 lands. The runner replaces `play`-based waiting in all future evidence; legacy TUI transcripts recorded before the runner remain valid for their revisions.

## 10. Boundaries and change requests

### 10.1 What this contract does not define

- The TUI console mechanism, console surfaces, newline and EOF rules, or blocking states. Owned by Front 1 through INT-06.
- Multi-argument syscalls. Optional Front 1 extension.
- The raw-memory dump command. Requested from Front 1.
- Filesystem path resolution, file identity, or persistent storage. Owned by Front 2.
- `exec` internals, `ImageID` layout, or exec failure semantics. Owned by Front 2.
- The console frame address. Proposed by INT-06; corrected by F1-CR-4.

### 10.2 Change-request table

| ID | Owner | Request | Blocks | Status |
|---|---|---|---|---|
| F1-CR-1 | Front 1 | Console input/output channel satisfying INT-06 (#48) amendments 1-4 R1 through R6 (signed in [`docs/int-console-io-contract.md`](docs/int-console-io-contract.md); the closed draft PR #51 is superseded), plus kernel `read` (6) and `write` (7) | F3-12 only | Open, non-blocking for F3-03 through F3-11 |
| F1-CR-2 | Front 1 | Optional multi-argument syscalls using W7 and W6 as argument 2 and 3 | Nothing | Optional, non-blocking |
| F1-CR-3 | Front 1 | `mem <addr> <len>` raw memory dump in the TUI | Mirror-primary acceptance criteria only | Open, non-blocking; in-guest asserts are normative (see #60) |
| F1-CR-4 | Front 1 | Move the proposed console frame off PCB 1's page table; frame selection and reservation are owned by INT-06 (#48 amendment 1) and F1-03 (#55) | INT-06 | Open, non-blocking for F3-01 |
| F2-CR-1 | Front 2 | Real `exec` argv transport and `readfile` (8) read-only in-memory filesystem semantics | F3-13 only | Optional future work; blocks nothing (F3-13 uses static argv + embedded fixtures per #5). |

### 10.3 Review and revision

This is version 1 of the `shell-contracts` capability. Any change to a frozen value requires:

1. A written reason in the change request or issue.
2. A re-read of the affected kernel path at the pinned revision.
3. A review from the owning front when the change crosses a front boundary.
4. An update to this document in the same PR as the code or issue change.

Silent address drift is a contract violation.
