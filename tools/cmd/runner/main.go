package main

import (
	"flag"
	"fmt"
	"log"
	"os"

	"zesh/tools/imgbuild"
	"zesh/tools/runner"
)

func main() {
	kernelPath := flag.String("kernel", "zepa-machine/sackOS/kernel.asm", "path to kernel.asm")
	imagePath := flag.String("image", "", "path to assembled .bin image")
	asmPath := flag.String("asm", "", "path to .asm source to assemble and run")
	maxInstr := flag.Uint64("max-instructions", runner.DefaultRunLimit, "instruction limit after boot")
	bootLimit := flag.Uint64("boot-limit", runner.DefaultBootLimit, "instruction limit for kernel boot")
	maxExits := flag.Int("exits", 1, "number of exit events to capture (0 = run to limit; defaults to 0 when -root-pid >= 0)")
	targetPID := flag.Int("root-pid", -1, "stop when this PID exits (-1 = any)")
	timeSlice := flag.Uint("time-slice", runner.DefaultTimeSlice, "scheduler time slice")
	flag.Parse()

	exitsExplicit := false
	flag.Visit(func(f *flag.Flag) {
		if f.Name == "exits" {
			exitsExplicit = true
		}
	})
	effectiveMaxExits := *maxExits
	if *targetPID >= 0 && !exitsExplicit {
		effectiveMaxExits = 0
	} else if exitsExplicit && *maxExits == 0 {
		effectiveMaxExits = -1
	}

	var programBin []byte
	var err error
	switch {
	case *imagePath != "":
		programBin, err = os.ReadFile(*imagePath)
		if err != nil {
			log.Fatalf("read image %s: %v", *imagePath, err)
		}
	case *asmPath != "":
		src, err := os.ReadFile(*asmPath)
		if err != nil {
			log.Fatalf("read asm %s: %v", *asmPath, err)
		}
		programBin, err = imgbuild.AssembleSource(string(src))
		if err != nil {
			log.Fatalf("assemble %s: %v", *asmPath, err)
		}
	default:
		log.Fatal("either -image or -asm is required")
	}

	res, err := runner.Run(runner.Config{
		KernelPath:      *kernelPath,
		TimeSlice:       uint32(*timeSlice),
		BootLimit:       *bootLimit,
		MaxInstructions: *maxInstr,
		MaxExits:        effectiveMaxExits,
		TargetPID:       *targetPID,
	}, programBin)

	fmt.Printf("boot_instructions=%d run_instructions=%d timed_out=%t\n",
		res.BootInstructions, res.RunInstructions, res.TimedOut)
	for _, ev := range res.Events {
		fmt.Printf("exit pid=%d status=%d saved_pc=0x%08X instruction=%d\n",
			ev.PID, ev.Status, ev.SavedPC, ev.Instruction)
	}
	if err != nil {
		log.Fatalf("runner failed: %v", err)
	}
	if res.TimedOut {
		log.Fatalf("runner timed out after %d instructions", res.RunInstructions)
	}
}
