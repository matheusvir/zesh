# F3-04 Subtask 2 — Frozen stack model

This document freezes the Front 3 software-stack discipline and records its
boundary with F3-15. The executable proof is
[`rt/stack_test.asm`](../rt/stack_test.asm); its real legacy-TUI run is recorded
in [`evidence/f3-04/stack_test.transcript.txt`](../evidence/f3-04/stack_test.transcript.txt).

## Memory region and initial state

The stack occupies `0x7800..0x7FFB`, a 2044-byte region containing 511
four-byte words. Its initial stack pointer is:

```text
SP_INIT = 0x7FFC
```

`SP` points one word past the current top item. The word at
`0x7FFC..0x7FFF` is the exclusive top boundary and is never used for a push.
The first push therefore uses the word at `0x7FF8..0x7FFB`.

All stack operations are word-sized. `SP` must remain four-byte aligned.
There is no defined runtime overflow guard: pushing while `SP` is already
`0x7800` would address memory below the reserved stack region and violates this
model.

## Push and pop

A push pre-decrements `SP` by four, then stores the word at the resulting
address:

```asm
    MV   W1, #4
    SUB  SP, SP, W1
    STORE W0, SP
```

If `SP` was `0x7FFC`, the store is at `0x7FF8`. The first and subsequent pushes
must not store to the top-boundary word at `0x7FFC`.

A pop loads the current top word, then advances `SP` by four:

```asm
    LOAD W0, SP
    MV   W1, #4
    ADD  SP, SP, W1
```

After a matching push/pop pair, `SP` returns to its value before the push.
Only word pushes and pops preserve the four-byte alignment invariant.

## Lower bound and overflow

The last valid word is `0x7800..0x7803`. With `SP = 0x7804`, one push
pre-decrements to `0x7800`, which is valid; its matching pop returns `SP` to
`0x7804`. No further push is valid. The model does not specify a guard,
exception, or recoverable overflow behavior, so production code must keep stack
use within the region. The acceptance test reaches the last valid word but
does not attempt an out-of-range push.

## Calls, `W8`, and nesting

The internal call convention uses `W8` as the return byte address, and a
routine returns with `JMPR W8`. A single call may use `W8` directly. A routine
that makes a nested call must first spill its caller's return link to the
stack, then restore it before returning:

```asm
    MV   W1, #4
    SUB  SP, SP, W1
    STORE W8, SP
    ; prepare and make the nested call
    LOAD W8, SP
    MV   W1, #4
    ADD  SP, SP, W1
    JMPR W8
```

The `rt/stack_test.asm` acceptance test initializes `SP` locally, verifies the
spill at the first-push address, calls a local `inner` routine, and verifies
the result, restored `W8`, and final `SP`.

`W8` and `W9` are dead across a syscall under `contracts.md` §1.1. A routine
must not keep live return-link or result state in either register across a
syscall. If it must return to its caller after a syscall, it saves the caller's
`W8` on the stack before the syscall and restores it before `JMPR W8`. A syscall
result arrives in `W9`; code that needs it later must move it to other
caller-managed state. This stack model does not change the syscall convention.

## F3-04 / F3-15 responsibility boundary

F3-04 owns this frozen discipline, its local executable proof, and the
associated evidence. The entry wrapper is owned by F3-15
(`contracts.md` §5.3 and issue #47). F3-04 does not add
`MV SP, #0x7FFC` to `rt/rt.asm`, utilities, or production routines; no
per-utility stack prologue is introduced.

The instruction `MV SP, #0x7FFC` is permitted only inside
`rt/stack_test.asm` to initialize the standalone test environment. The linker
does not add a wrapper, so this test-local setup is scaffolding, not a
production entry point or a replacement for F3-15.

AC3 remains partially attended at the overall issue level until the reviewer
formally recognizes the documented F3-15 wrapper boundary. AC5 also remains
partial pending formal reviewer recognition. Test evidence is based on the
in-guest assertions and observed TUI process state; no mirror evidence is
claimed.
