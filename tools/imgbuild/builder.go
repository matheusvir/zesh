// Package imgbuild composes ZEPA assembly components into a fixed-slot 32 KiB
// image according to contracts.md sections 5.1, 5.3, and 5.5.
package imgbuild

import (
	"bufio"
	"bytes"
	"encoding/binary"
	"fmt"
	"strings"

	assembler "zepa-machine/cross-assembler"
)

const (
	// ComposedImageSize is the exact byte size of a composed Front 3 image (8 pages).
	ComposedImageSize = 32768

	// HeaderSize is the exact byte size of rt/rt_header.asm (54 words).
	HeaderSize = 216

	// StartByteOffset is the expected byte offset of _start in the composed image.
	StartByteOffset = 0x00D8

	// WordSize is the size in bytes of one ZEPA instruction word.
	WordSize = 4

	// UtilTableAddr is the virtual address of the utility jump table in the stubs slot.
	UtilTableAddr = 0x1800
)

// UtilTableUtilities lists the utilities in util_table order (contracts.md 5.6).
var UtilTableUtilities = []string{"true", "false", "pid", "echo", "wc"}

// ExpectedHeaderJump is the big-endian encoding of "JUMP _start" (+54 instructions).
var ExpectedHeaderJump = [4]byte{0x30, 0x00, 0x06, 0xC0}

// Slot defines a fixed virtual address range for a single image component.
type Slot struct {
	Name  string
	Start int // inclusive byte address
	End   int // exclusive byte address
}

// Size returns the maximum byte capacity of the slot.
func (s Slot) Size() int {
	return s.End - s.Start
}

// DefaultSlots lists the Front 3 image slots in composition order (contracts.md 5.1).
// Padding between shell (ends at 0x0FC4) and rt (starts at 0x1000) keeps VA 0x0FC4
// (low alias of kernel breakpoint b 4036) free of executable code.
var DefaultSlots = []Slot{
	{Name: "rt_header", Start: 0x0000, End: 0x00D8},
	{Name: "shell", Start: 0x00D8, End: 0x0FC4},
	{Name: "rt", Start: 0x1000, End: 0x1800},
	{Name: "stubs", Start: 0x1800, End: 0x2000},
	{Name: "true", Start: 0x2000, End: 0x2400},
	{Name: "false", Start: 0x2400, End: 0x2800},
	{Name: "pid", Start: 0x2800, End: 0x2C00},
	{Name: "echo", Start: 0x2C00, End: 0x3000},
	{Name: "wc", Start: 0x3000, End: 0x3400},
	{Name: "tokenizer", Start: 0x3400, End: 0x3800},
	{Name: "dispatch", Start: 0x3800, End: 0x3C00},
}

// AssembleSource assembles ZEPA assembly source text into raw big-endian words.
func AssembleSource(src string) ([]byte, error) {
	instrs, err := assembler.LoadAssemblyFromReader(strings.NewReader(src))
	if err != nil {
		return nil, err
	}
	return assembler.ConvertInstructionsToBinary(instrs)
}

// VerifyHeader validates the build-time assertions on rt_header.asm (contracts.md 5.3):
//   - Assembled alone, it is exactly 216 bytes.
//   - Word 0 encodes JUMP +54 (30 00 06 C0).
//   - Words 1..53 (0x004..0x0D7) are all zero.
func VerifyHeader(headerSrc string) error {
	bin, err := AssembleSource(headerSrc)
	if err != nil {
		return fmt.Errorf("assemble rt_header: %w", err)
	}
	if len(bin) != HeaderSize {
		return fmt.Errorf("rt_header size is %d bytes, want %d", len(bin), HeaderSize)
	}
	if !bytes.Equal(bin[:WordSize], ExpectedHeaderJump[:]) {
		return fmt.Errorf("rt_header word 0 is %02X %02X %02X %02X, want %02X %02X %02X %02X",
			bin[0], bin[1], bin[2], bin[3],
			ExpectedHeaderJump[0], ExpectedHeaderJump[1], ExpectedHeaderJump[2], ExpectedHeaderJump[3])
	}
	for i := WordSize; i < len(bin); i++ {
		if bin[i] != 0 {
			return fmt.Errorf("rt_header byte 0x%03X is 0x%02X, want 0x00", i, bin[i])
		}
	}
	return nil
}

// measureComponent parses src without resolving cross-slot labels, returning
// its assembled byte size (len(instrs) * WordSize) and the labels it defines.
func measureComponent(name, src string) (int, []string, error) {
	instrs, err := assembler.LoadAssemblyFromReader(strings.NewReader(src))
	if err != nil {
		return 0, nil, fmt.Errorf("parse component %q: %w", name, err)
	}
	var labels []string
	scanner := bufio.NewScanner(strings.NewReader(src))
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if idx := strings.Index(line, ";"); idx != -1 {
			line = strings.TrimSpace(line[:idx])
		}
		if strings.HasSuffix(line, ":") {
			labels = append(labels, line[:len(line)-1])
		}
	}
	if err := scanner.Err(); err != nil {
		return 0, nil, fmt.Errorf("scan component %q: %w", name, err)
	}
	return len(instrs) * WordSize, labels, nil
}

// Compose builds a single aggregate assembly source from the given slot sources,
// enforces slot boundaries, invokes the assembler once, and zero-pads the binary
// to ComposedImageSize (32768 bytes).
//
// Because all slots share one assembler invocation, local labels must be unique
// across the entire image (convention: prefix labels with the component name,
// e.g. echo_loop, wc_loop).
func Compose(components map[string]string) (string, []byte, error) {
	headerSrc, ok := components["rt_header"]
	if !ok {
		return "", nil, fmt.Errorf("missing required component %q", "rt_header")
	}
	if err := VerifyHeader(headerSrc); err != nil {
		return "", nil, err
	}

	var agg strings.Builder
	cursor := 0
	labelOwners := make(map[string]string)
	slotSizes := make(map[string]int, len(DefaultSlots))

	for _, slot := range DefaultSlots {
		if cursor > slot.Start {
			return "", nil, fmt.Errorf("internal layout error: cursor 0x%04X past slot %s start 0x%04X",
				cursor, slot.Name, slot.Start)
		}
		if cursor < slot.Start {
			padBytes := slot.Start - cursor
			if padBytes%WordSize != 0 {
				return "", nil, fmt.Errorf("unaligned gap %d bytes before slot %s", padBytes, slot.Name)
			}
			writeZeroWords(&agg, padBytes/WordSize, fmt.Sprintf("pad to %s (0x%04X)", slot.Name, slot.Start))
			cursor = slot.Start
		}

		src := components[slot.Name]
		if src == "" {
			continue
		}

		compSize, labels, err := measureComponent(slot.Name, src)
		if err != nil {
			return "", nil, err
		}
		for _, label := range labels {
			if prev, exists := labelOwners[label]; exists {
				return "", nil, fmt.Errorf("duplicate label %q collides between slots %q and %q (use a component prefix such as %s_%s)",
					label, prev, slot.Name, slot.Name, label)
			}
			labelOwners[label] = slot.Name
		}
		if compSize > slot.Size() {
			return "", nil, fmt.Errorf("component %q overflows slot by %d bytes (%d > %d)",
				slot.Name, compSize-slot.Size(), compSize, slot.Size())
		}
		if slot.Name == "stubs" {
			tableBytes := len(UtilTableUtilities) * WordSize
			if compSize < tableBytes {
				return "", nil, fmt.Errorf("stubs size %d bytes is smaller than %d-byte util_table", compSize, tableBytes)
			}
		}
		slotSizes[slot.Name] = compSize

		fmt.Fprintf(&agg, "; ---- slot: %s (0x%04X..0x%04X, %d/%d bytes) ----\n",
			slot.Name, slot.Start, slot.End, compSize, slot.Size())
		agg.WriteString(src)
		if !strings.HasSuffix(src, "\n") {
			agg.WriteByte('\n')
		}
		cursor += compSize
	}

	aggregateAsm := agg.String()
	bin, err := AssembleSource(aggregateAsm)
	if err != nil {
		return "", nil, fmt.Errorf("assemble aggregate image: %w", err)
	}
	if len(bin) > ComposedImageSize {
		return "", nil, fmt.Errorf("composed image %d bytes exceeds %d", len(bin), ComposedImageSize)
	}
	if !bytes.Equal(bin[:WordSize], ExpectedHeaderJump[:]) {
		return "", nil, fmt.Errorf("composed word 0 is %02X %02X %02X %02X, want JUMP _start (%02X %02X %02X %02X)",
			bin[0], bin[1], bin[2], bin[3],
			ExpectedHeaderJump[0], ExpectedHeaderJump[1], ExpectedHeaderJump[2], ExpectedHeaderJump[3])
	}

	padded := make([]byte, ComposedImageSize)
	copy(padded, bin)

	if stubsSize, ok := slotSizes["stubs"]; ok {
		if err := checkStubsTableReservation(padded[UtilTableAddr : UtilTableAddr+stubsSize]); err != nil {
			return "", nil, err
		}
	}
	if err := patchAndVerifyUtilTable(padded); err != nil {
		return "", nil, err
	}
	return aggregateAsm, padded, nil
}

// UtilTableEntries returns the expected slot start addresses for UtilTableUtilities.
func UtilTableEntries() ([]uint32, error) {
	byName := make(map[string]int, len(DefaultSlots))
	for _, s := range DefaultSlots {
		byName[s.Name] = s.Start
	}
	entries := make([]uint32, len(UtilTableUtilities))
	for i, name := range UtilTableUtilities {
		addr, ok := byName[name]
		if !ok {
			return nil, fmt.Errorf("util_table entry %q missing from DefaultSlots", name)
		}
		entries[i] = uint32(addr)
	}
	return entries, nil
}

func checkStubsTableReservation(stubsBin []byte) error {
	entries, err := UtilTableEntries()
	if err != nil {
		return err
	}
	tableBytes := len(entries) * WordSize
	if len(stubsBin) < tableBytes {
		return fmt.Errorf("stubs size %d bytes is smaller than %d-byte util_table", len(stubsBin), tableBytes)
	}
	for i, want := range entries {
		off := i * WordSize
		got := binary.LittleEndian.Uint32(stubsBin[off : off+WordSize])
		if got != 0 && got != want {
			return fmt.Errorf("stubs util_table[%d] (%s) = 0x%04X diverges from manifest 0x%04X",
				i, UtilTableUtilities[i], got, want)
		}
	}
	return nil
}

func patchAndVerifyUtilTable(image []byte) error {
	entries, err := UtilTableEntries()
	if err != nil {
		return err
	}
	for i, addr := range entries {
		off := UtilTableAddr + i*WordSize
		binary.LittleEndian.PutUint32(image[off:off+WordSize], addr)
	}
	return VerifyUtilTable(image)
}

// VerifyUtilTable checks that the little-endian util_table at 0x1800 matches DefaultSlots.
func VerifyUtilTable(image []byte) error {
	entries, err := UtilTableEntries()
	if err != nil {
		return err
	}
	need := UtilTableAddr + len(entries)*WordSize
	if len(image) < need {
		return fmt.Errorf("image size %d bytes too small for util_table", len(image))
	}
	for i, want := range entries {
		off := UtilTableAddr + i*WordSize
		got := binary.LittleEndian.Uint32(image[off : off+WordSize])
		if got != want {
			return fmt.Errorf("util_table[%d] (%s) at 0x%04X = 0x%08X, want 0x%08X",
				i, UtilTableUtilities[i], off, got, want)
		}
	}
	return nil
}

// ComposeStandalone wraps a standalone utility body with the build-time entry
// wrapper (SP init + W8 trampoline pointer) and exit trampoline, without
// modifying the utility source itself (contracts.md 4.4, 5.3, 7.3).
func ComposeStandalone(headerSrc, bodySrc string) (string, []byte, error) {
	if err := VerifyHeader(headerSrc); err != nil {
		return "", nil, err
	}
	_, headerLabels, err := measureComponent("rt_header", headerSrc)
	if err != nil {
		return "", nil, err
	}
	headerSet := make(map[string]struct{}, len(headerLabels))
	for _, l := range headerLabels {
		headerSet[l] = struct{}{}
	}
	bodySize, bodyLabels, err := measureComponent("standalone", bodySrc)
	if err != nil {
		return "", nil, err
	}
	for _, l := range bodyLabels {
		if _, exists := headerSet[l]; exists {
			return "", nil, fmt.Errorf("duplicate label %q collides between slots %q and %q", l, "rt_header", "standalone")
		}
	}
	const wrapperBytes = 2 * WordSize
	trampolineAddr := StartByteOffset + wrapperBytes + bodySize
	if trampolineAddr > 0x7FFF {
		return "", nil, fmt.Errorf("standalone trampoline address 0x%04X exceeds 16-bit MV immediate", trampolineAddr)
	}

	var agg strings.Builder
	agg.WriteString(headerSrc)
	if !strings.HasSuffix(headerSrc, "\n") {
		agg.WriteByte('\n')
	}
	agg.WriteString("; ---- build-time entry wrapper ----\n")
	agg.WriteString("    MV SP, #0x7FFC\n")
	fmt.Fprintf(&agg, "    MV W8, #0x%04X\n", trampolineAddr)
	agg.WriteString("; ---- utility body ----\n")
	agg.WriteString(bodySrc)
	if !strings.HasSuffix(bodySrc, "\n") {
		agg.WriteByte('\n')
	}
	agg.WriteString("; ---- build-time exit trampoline ----\n")
	agg.WriteString("    OR W8, W9, W9\n")
	agg.WriteString("    SYSCALL #2\n")

	aggregateAsm := agg.String()
	bin, err := AssembleSource(aggregateAsm)
	if err != nil {
		return "", nil, fmt.Errorf("assemble standalone image: %w", err)
	}
	if !bytes.Equal(bin[:WordSize], ExpectedHeaderJump[:]) {
		return "", nil, fmt.Errorf("standalone word 0 is %02X %02X %02X %02X, want JUMP _start (%02X %02X %02X %02X)",
			bin[0], bin[1], bin[2], bin[3],
			ExpectedHeaderJump[0], ExpectedHeaderJump[1], ExpectedHeaderJump[2], ExpectedHeaderJump[3])
	}
	return aggregateAsm, bin, nil
}

func writeZeroWords(b *strings.Builder, count int, comment string) {
	if count <= 0 {
		return
	}
	fmt.Fprintf(b, "; ---- %s (%d words) ----\n", comment, count)
	for i := 0; i < count; i++ {
		b.WriteString("    MV W0, #0\n")
	}
}
