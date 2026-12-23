package runner

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"zesh/tools/imgbuild"
)

func kernelAbsPath(t *testing.T) string {
	t.Helper()
	return filepath.Join("..", "..", "zepa-machine", "sackOS", "kernel.asm")
}

func readRepoFile(t *testing.T, relPath string) string {
	t.Helper()
	data, err := os.ReadFile(filepath.Join("..", "..", relPath))
	if err != nil {
		t.Fatalf("read %s: %v", relPath, err)
	}
	return string(data)
}

func TestRunnerSmokeComposed(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	rtSrc := readRepoFile(t, "rt/rt.asm")

	components := map[string]string{
		"rt_header": header,
		"rt":        rtSrc,
	}
	for _, slot := range imgbuild.DefaultSlots {
		if _, ok := components[slot.Name]; ok {
			continue
		}
		words := slot.Size() / imgbuild.WordSize
		var b strings.Builder
		if slot.Name == "shell" {
			b.WriteString("    MV W8, #10\n")
			b.WriteString("    SYSCALL #2\n")
			words -= 2
		}
		for i := 0; i < words; i++ {
			b.WriteString("    MV W0, #0\n")
		}
		components[slot.Name] = b.String()
	}

	_, bin, err := imgbuild.Compose(components)
	if err != nil {
		t.Fatalf("Compose failed: %v", err)
	}

	res, err := Run(Config{KernelPath: kernelAbsPath(t), TargetPID: -1}, bin)
	if err != nil {
		t.Fatalf("Run failed: %v", err)
	}
	if res.TimedOut {
		t.Fatalf("expected clean exit, got timeout")
	}
	if len(res.Events) != 1 {
		t.Fatalf("expected 1 exit event, got %d", len(res.Events))
	}
	if res.Events[0].Status != 10 {
		t.Fatalf("exit status = %d, want 10", res.Events[0].Status)
	}
	if res.Events[0].SavedPC == 0 {
		t.Fatalf("expected non-zero saved PC")
	}
}

func TestRunnerStandaloneWrapper(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	body := "    MV W9, #11\n    JMPR W8\n"

	_, bin, err := imgbuild.ComposeStandalone(header, body)
	if err != nil {
		t.Fatalf("ComposeStandalone failed: %v", err)
	}

	res, err := Run(Config{KernelPath: kernelAbsPath(t), TargetPID: 0}, bin)
	if err != nil {
		t.Fatalf("Run failed: %v", err)
	}
	if res.TimedOut || len(res.Events) != 1 {
		t.Fatalf("unexpected run result: %+v", res)
	}
	if res.Events[0].Status != 11 {
		t.Fatalf("standalone exit status = %d, want 11", res.Events[0].Status)
	}
}

func TestRunnerTimeout(t *testing.T) {
	header := readRepoFile(t, "rt/rt_header.asm")
	_, bin, err := imgbuild.Compose(map[string]string{
		"rt_header": header,
		"shell":     "spin:\n    JUMP spin\n",
	})
	if err != nil {
		t.Fatalf("Compose failed: %v", err)
	}

	res, err := Run(Config{
		KernelPath:      kernelAbsPath(t),
		MaxInstructions: 2000,
		TargetPID:       -1,
	}, bin)
	if err != nil {
		t.Fatalf("Run failed: %v", err)
	}
	if !res.TimedOut {
		t.Fatalf("expected timeout, got %+v", res)
	}
	if len(res.Events) != 0 {
		t.Fatalf("expected 0 exit events on timeout, got %+v", res.Events)
	}
}
