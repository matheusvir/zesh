package main

import (
	"flag"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"strings"

	"zesh/tools/imgbuild"
)

func main() {
	headerPath := flag.String("header", "rt/rt_header.asm", "path to rt_header.asm")
	rtPath := flag.String("rt", "rt/rt.asm", "path to rt.asm")
	shellPath := flag.String("shell", "", "path to shell_loop.asm")
	stubsPath := flag.String("stubs", "", "path to stubs.asm")
	truePath := flag.String("true", "", "path to true.asm")
	falsePath := flag.String("false", "", "path to false.asm")
	pidPath := flag.String("pid", "", "path to pid.asm")
	echoPath := flag.String("echo", "", "path to echo.asm")
	wcPath := flag.String("wc", "", "path to wc.asm")
	tokPath := flag.String("tokenizer", "", "path to shell_tokenizer.asm")
	dispPath := flag.String("dispatch", "", "path to shell_dispatch.asm")
	smoke := flag.Bool("smoke", false, "fill unprovided slots with synthetic boundary components")
	standalone := flag.String("standalone", "", "build standalone wrapped utility image from this .asm file")
	outAsm := flag.String("out-asm", "build/image.asm", "output path for aggregate assembly")
	outBin := flag.String("out-bin", "build/image.bin", "output path for assembled binary")
	flag.Parse()

	headerSrc := mustRead(*headerPath)

	var aggAsm string
	var bin []byte
	var err error

	if *standalone != "" {
		bodySrc := mustRead(*standalone)
		aggAsm, bin, err = imgbuild.ComposeStandalone(headerSrc, bodySrc)
		if err != nil {
			log.Fatalf("compose standalone: %v", err)
		}
	} else {
		components := map[string]string{
			"rt_header": headerSrc,
			"rt":        mustRead(*rtPath),
		}
		slotFlags := map[string]string{
			"shell":     *shellPath,
			"stubs":     *stubsPath,
			"true":      *truePath,
			"false":     *falsePath,
			"pid":       *pidPath,
			"echo":      *echoPath,
			"wc":        *wcPath,
			"tokenizer": *tokPath,
			"dispatch":  *dispPath,
		}
		for name, p := range slotFlags {
			if p != "" {
				components[name] = mustRead(p)
			}
		}
		if *smoke {
			fillSyntheticSlots(components)
		}
		aggAsm, bin, err = imgbuild.Compose(components)
		if err != nil {
			log.Fatalf("compose image: %v", err)
		}
	}

	mustWrite(*outAsm, []byte(aggAsm))
	mustWrite(*outBin, bin)
	fmt.Printf("wrote %s (%d bytes) and %s (%d bytes)\n", *outAsm, len(aggAsm), *outBin, len(bin))
}

func fillSyntheticSlots(components map[string]string) {
	for _, slot := range imgbuild.DefaultSlots {
		if _, ok := components[slot.Name]; ok {
			continue
		}
		words := slot.Size() / imgbuild.WordSize
		var b strings.Builder
		if slot.Name == "shell" {
			// Exit cleanly with status 10 so the smoke image can run in the headless runner.
			b.WriteString("    MV W8, #10\n")
			b.WriteString("    SYSCALL #2\n")
			words -= 2
		}
		for i := 0; i < words; i++ {
			b.WriteString("    MV W0, #0\n")
		}
		components[slot.Name] = b.String()
	}
}

func mustRead(path string) string {
	data, err := os.ReadFile(path)
	if err != nil {
		log.Fatalf("read %s: %v", path, err)
	}
	return string(data)
}

func mustWrite(path string, data []byte) {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		log.Fatalf("mkdir %s: %v", filepath.Dir(path), err)
	}
	if err := os.WriteFile(path, data, 0o644); err != nil {
		log.Fatalf("write %s: %v", path, err)
	}
}
