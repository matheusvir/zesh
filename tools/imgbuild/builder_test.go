package imgbuild

import (
	"bytes"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"testing"

	assembler "zepa-machine/cross-assembler"
)

func readRepoFile(t *testing.T, relPath string) string {
	t.Helper()
	data, err := os.ReadFile(filepath.Join("..", "..", relPath))
	if err != nil {
		t.Fatalf("read %s: %v", relPath, err)
	}
	return string(data)
}

func repeatInstr(instr string, count int) string {
	var b strings.Builder
	for i := 0; i < count; i++ {
		b.WriteString(instr)
		b.WriteByte('\n')
	}
	return b.String()
}

func TestVerifyHeaderReal(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	if err := VerifyHeader(header); err != nil {
		t.Fatalf("VerifyHeader(rt/rt_header.asm) failed: %v", err)
	}
}

func TestVerifyHeaderErrors(t *testing.T) {
	if err := VerifyHeader("    MV W0, #0\n_start:\n"); err == nil {
		t.Fatal("expected size error for truncated header, got nil")
	}

	header := readRepoFile(t, "rt/rt_header.asm")
	bad := strings.Replace(header, "; 0x004: argc\n    MV W0, #0", "; 0x004: argc\n    MV W0, #1", 1)
	if err := VerifyHeader(bad); err == nil {
		t.Fatal("expected non-zero byte error for modified header, got nil")
	}
}

func TestComposeSmoke(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	rtSrc := readRepoFile(t, "rt/rt.asm")

	// Use real rt_header and rt, and fill every other slot up to its exact limit
	// with a distinct marker instruction at offset 0 followed by padding.
	components := map[string]string{
		"rt_header": header,
		"rt":        rtSrc,
	}

	markers := map[string][4]byte{}
	for idx, slot := range DefaultSlots {
		if slot.Name == "rt_header" || slot.Name == "rt" {
			continue
		}
		markerInstr := fmt.Sprintf("    MV W7, #%d", idx)
		markerBytes, err := AssembleSource(markerInstr)
		if err != nil {
			t.Fatalf("assemble marker for %s: %v", slot.Name, err)
		}
		var m [4]byte
		copy(m[:], markerBytes)
		markers[slot.Name] = m

		words := slot.Size() / WordSize
		if slot.Name == "stubs" {
			// Reserve the first 5 words at 0x1800 for util_table.
			reserved := len(UtilTableUtilities)
			components[slot.Name] = repeatInstr("    MV W0, #0", reserved) +
				markerInstr + "\n" +
				repeatInstr("    MV W0, #0", words-reserved-1)
		} else {
			components[slot.Name] = markerInstr + "\n" + repeatInstr("    MV W0, #0", words-1)
		}
	}

	aggAsm, bin, err := Compose(components)
	if err != nil {
		t.Fatalf("Compose failed: %v", err)
	}
	if len(bin) != ComposedImageSize {
		t.Fatalf("composed binary size = %d, want %d", len(bin), ComposedImageSize)
	}
	if !bytes.Equal(bin[:WordSize], ExpectedHeaderJump[:]) {
		t.Fatalf("word 0 = % X, want % X", bin[:WordSize], ExpectedHeaderJump[:])
	}
	if err := VerifyUtilTable(bin); err != nil {
		t.Fatalf("VerifyUtilTable failed: %v", err)
	}

	// Verify every synthetic slot starts at its exact frozen virtual address.
	for name, wantMarker := range markers {
		var slotStart int
		for _, s := range DefaultSlots {
			if s.Name == name {
				slotStart = s.Start
				break
			}
		}
		offset := slotStart
		if name == "stubs" {
			offset += len(UtilTableUtilities) * WordSize
		}
		got := bin[offset : offset+WordSize]
		if !bytes.Equal(got, wantMarker[:]) {
			t.Errorf("slot %s at 0x%04X = % X, want % X", name, offset, got, wantMarker[:])
		}
	}

	// Verify a second RunAssembler call over the emitted aggregate matches.
	aggPath := filepath.Join(t.TempDir(), "aggregate.asm")
	if err := os.WriteFile(aggPath, []byte(aggAsm), 0o644); err != nil {
		t.Fatalf("write temp aggregate: %v", err)
	}
	reAssembled, err := assembler.RunAssembler(aggPath)
	if err != nil {
		t.Fatalf("second RunAssembler failed: %v", err)
	}
	if len(reAssembled) > ComposedImageSize {
		t.Fatalf("reAssembled length %d exceeds %d", len(reAssembled), ComposedImageSize)
	}
	tableEnd := UtilTableAddr + len(UtilTableUtilities)*WordSize
	if !bytes.Equal(bin[:UtilTableAddr], reAssembled[:UtilTableAddr]) ||
		!bytes.Equal(bin[tableEnd:len(reAssembled)], reAssembled[tableEnd:]) {
		t.Fatalf("composed binary diverges from second RunAssembler output")
	}
	for i := len(reAssembled); i < ComposedImageSize; i++ {
		if bin[i] != 0 {
			t.Fatalf("tail padding byte at 0x%04X = 0x%02X, want 0x00", i, bin[i])
		}
	}

	// Verify the b 4036 guard region (0x0FC4..0x0FFF) contains only zero words.
	for addr := 0x0FC4; addr < 0x1000; addr++ {
		if bin[addr] != 0 {
			t.Fatalf("guard byte at 0x%04X = 0x%02X, want 0x00", addr, bin[addr])
		}
	}
}

func TestComposeOverflowAllSlots(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")

	for _, slot := range DefaultSlots {
		if slot.Name == "rt_header" {
			continue
		}
		tooBig := repeatInstr("    MV W0, #0", (slot.Size()/WordSize)+1)
		_, _, err := Compose(map[string]string{
			"rt_header": header,
			slot.Name:   tooBig,
		})
		if err == nil {
			t.Fatalf("slot %s: expected overflow error, got nil", slot.Name)
		}
		if !strings.Contains(err.Error(), slot.Name) || !strings.Contains(err.Error(), "4 bytes") {
			t.Fatalf("slot %s: unexpected overflow error: %v", slot.Name, err)
		}
	}
}

func TestComposeDivergentUtilTable(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	badStubs := "    MV W0, #1\n" + repeatInstr("    MV W0, #0", 5)
	_, _, err := Compose(map[string]string{
		"rt_header": header,
		"stubs":     badStubs,
	})
	if err == nil {
		t.Fatal("expected divergent util_table error, got nil")
	}
	if !strings.Contains(err.Error(), "util_table") {
		t.Fatalf("unexpected error: %v", err)
	}
}

func TestComposeStandalone(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	body := "    MV W9, #11\n    JMPR W8\n"
	asmSrc, bin, err := ComposeStandalone(header, body)
	if err != nil {
		t.Fatalf("ComposeStandalone failed: %v", err)
	}
	if !bytes.Equal(bin[:WordSize], ExpectedHeaderJump[:]) {
		t.Fatalf("word 0 = % X, want % X", bin[:WordSize], ExpectedHeaderJump[:])
	}
	// header (216) + wrapper (8) + body (8) + trampoline (8) = 240 bytes
	if len(bin) != 240 {
		t.Fatalf("standalone binary size = %d, want 240", len(bin))
	}
	if !strings.Contains(asmSrc, "MV SP, #0x7FFC") || !strings.Contains(asmSrc, "OR W8, W9, W9") {
		t.Fatalf("standalone source missing expected wrapper or trampoline")
	}
}

func TestComposeExactFitRT(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	var rtSlot Slot
	for _, s := range DefaultSlots {
		if s.Name == "rt" {
			rtSlot = s
			break
		}
	}
	markerInstr := "    MV W7, #42"
	markerBytes, err := AssembleSource(markerInstr)
	if err != nil {
		t.Fatalf("assemble marker: %v", err)
	}
	words := rtSlot.Size() / WordSize
	rtFull := markerInstr + "\n" + repeatInstr("    MV W0, #0", words-1)

	_, bin, err := Compose(map[string]string{
		"rt_header": header,
		"rt":        rtFull,
	})
	if err != nil {
		t.Fatalf("Compose with exact-fit rt failed: %v", err)
	}
	got := bin[rtSlot.Start : rtSlot.Start+WordSize]
	if !bytes.Equal(got, markerBytes) {
		t.Fatalf("rt marker at 0x%04X = % X, want % X", rtSlot.Start, got, markerBytes)
	}
}

func TestComposeCrossSlotLabel(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	// echo and stubs reference rt_strlen defined in the rt slot.
	components := map[string]string{
		"rt_header": header,
		"rt":        "rt_strlen:\n    MV W0, #0\n    JMPR W8\n",
		"stubs":     repeatInstr("    MV W0, #0", len(UtilTableUtilities)) + "    JUMP rt_strlen\n",
		"echo":      "    JUMP rt_strlen\n",
	}

	_, bin, err := Compose(components)
	if err != nil {
		t.Fatalf("Compose with cross-slot labels failed: %v", err)
	}
	if len(bin) != ComposedImageSize {
		t.Fatalf("composed binary size = %d, want %d", len(bin), ComposedImageSize)
	}
	if err := VerifyUtilTable(bin); err != nil {
		t.Fatalf("VerifyUtilTable failed: %v", err)
	}
}

func TestComposeStandaloneCrossSlotLabel(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	body := "    JUMP _start\n"
	if _, _, err := ComposeStandalone(header, body); err != nil {
		t.Fatalf("ComposeStandalone with header label reference failed: %v", err)
	}
}

func TestComposeStandaloneDuplicateLabel(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	body := "_start:\n    MV W9, #0\n    JMPR W8\n"
	_, _, err := ComposeStandalone(header, body)
	if err == nil {
		t.Fatal("expected duplicate label error, got nil")
	}
	msg := err.Error()
	for _, want := range []string{"_start", "rt_header", "standalone"} {
		if !strings.Contains(msg, want) {
			t.Fatalf("duplicate label error %q does not contain %q", msg, want)
		}
	}
}

func TestComposeDuplicateLabelAcrossSlots(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	_, _, err := Compose(map[string]string{
		"rt_header": header,
		"echo":      "loop:\n    JUMP loop\n",
		"wc":        "loop:\n    JUMP loop\n",
	})
	if err == nil {
		t.Fatal("expected duplicate label error, got nil")
	}
	msg := err.Error()
	for _, want := range []string{"loop", "echo", "wc"} {
		if !strings.Contains(msg, want) {
			t.Fatalf("duplicate label error %q does not contain %q", msg, want)
		}
	}
}
