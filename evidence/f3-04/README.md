# F3-04 Subtask 1 evidence

These transcripts record the three Subtask 1 acceptance runs against
`zepa-machine` revision
`e8fd79859c5766c33664bf408f8a86982abdf126`. Each used a fresh legacy TUI
session. The headless runner and entry wrapper belong to F3-15 and are not
part of this subtask.

## Reproduction

From the ZESH root, link the test under evaluation:

```sh
tools/rt_link.sh rt/itoa_test.asm
# or rt/const_test.asm / rt/callret_test.asm
```

Then from `zepa-machine/`, launch the kernel in a fresh TUI session for each
image:

```text
go run -tags kernel . 2GB 128
b 300
input ../build/itoa_test.asm
b 4036
```

Replace the image name in `input` as needed. The transcript records the observed
stops, assembler byte count, PID, PCB W9, saved PC, breakpoint alias, result,
and mirror disposition.

## Runs

- [`itoa_test.transcript.txt`](itoa_test.transcript.txt): nine unsigned
  decimal vectors and in-guest string/pointer/register checks.
- [`const_test.transcript.txt`](const_test.transcript.txt): 13 constants,
  compared against independently written little-endian byte fixtures.
- [`callret_test.transcript.txt`](callret_test.transcript.txt): forward and
  backward PC-relative calls, repeated calls, `rt_strlen` interop, and
  return-label padding.

## AC3 / AC5 disposition

F3-04 does not add the entry wrapper; `contracts.md` §5.3 assigns it to F3-15.
No production utility initializes `SP`. The stack-model proof belongs to
Subtask 2 and is not included here.

The mirror was not used and no simulator or syscall implementation was added.
The in-guest assertions and exit status are the primary evidence under
`contracts.md` §9.1. At this pin syscall 7 is not dispatched, and the legacy
TUI has no arbitrary raw-memory dump. No mirror contents or length are
claimed. Explain this disposition in the PR.

AC3 and AC5 remain partially attended until formal reviewer recognition.
