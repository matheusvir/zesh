// Package runner implements the headless ZEPA machine harness (contracts.md 9.6).
package runner

import (
	"encoding/binary"
	"fmt"

	assembler "zepa-machine/cross-assembler"
	"zepa-machine/machine"
)

const (
	// KernelMappingOffset is the virtual base of kernel space.
	KernelMappingOffset uint32 = 0xC0000000

	// BootCompletePC is the high kernel VA reached when kernel boot finishes (b 300).
	BootCompletePC uint32 = KernelMappingOffset + 300

	// PostExitPC is the high kernel VA immediately after exit stores PCB W9 (b 4036).
	PostExitPC uint32 = KernelMappingOffset + 4036

	// DefaultMemoryBytes is the 2 GiB guest memory configuration used in main_kernel.go.
	DefaultMemoryBytes = 2 << 30

	// DefaultTimeSlice is the scheduler quantum written to 0x2004.
	DefaultTimeSlice = 128

	// DefaultBootLimit is the maximum instructions allowed for kernel boot.
	DefaultBootLimit uint64 = 5_000_000

	// DefaultRunLimit is the maximum instructions allowed after program injection.
	DefaultRunLimit uint64 = 20_000_000

	pcReg        = machine.Register(10)
	runningPidAt = 0x2010
	pcbBaseAt    = uint64(0x2024)
	pcbStride    = uint64(0x300050)
)

// Config controls a headless machine run.
type Config struct {
	KernelPath      string
	MemoryBytes     int
	TimeSlice       uint32
	BootLimit       uint64
	MaxInstructions uint64
	MaxExits        int // stop after this many exit events (default 1 when TargetPID < 0)
	TargetPID       int // if >= 0, stop once this PID exits
}

// ExitEvent records one process exit observed at PostExitPC (0xC0000FC4).
type ExitEvent struct {
	PID         uint32
	Status      uint32
	SavedPC     uint32
	Instruction uint64
}

// Result holds the outcome of a headless machine run.
type Result struct {
	BootInstructions uint64
	RunInstructions  uint64
	Events           []ExitEvent
	TimedOut         bool
}

// Run boots the kernel, injects programBin via LoadBuffer, and collects exit events.
func Run(cfg Config, programBin []byte) (Result, error) {
	if cfg.KernelPath == "" {
		return Result{}, fmt.Errorf("KernelPath is required")
	}
	if cfg.MemoryBytes == 0 {
		cfg.MemoryBytes = DefaultMemoryBytes
	}
	if cfg.TimeSlice == 0 {
		cfg.TimeSlice = DefaultTimeSlice
	}
	if cfg.BootLimit == 0 {
		cfg.BootLimit = DefaultBootLimit
	}
	if cfg.MaxInstructions == 0 {
		cfg.MaxInstructions = DefaultRunLimit
	}
	if cfg.MaxExits == 0 && cfg.TargetPID < 0 {
		cfg.MaxExits = 1
	}

	kernelBin, err := assembler.RunAssembler(cfg.KernelPath)
	if err != nil {
		return Result{}, fmt.Errorf("assemble kernel %s: %w", cfg.KernelPath, err)
	}

	m := machine.NewMachine(cfg.MemoryBytes, true)
	m.LoadProgram(kernelBin)

	mem := m.GetMemory()
	binary.LittleEndian.PutUint32(mem[0x2000:0x2004], 256)
	binary.LittleEndian.PutUint32(mem[0x2004:0x2008], cfg.TimeSlice)
	binary.LittleEndian.PutUint32(mem[0x2008:0x200C], 0x10000)

	go m.Boot()

	var res Result
	booted := false
	for i := uint64(1); i <= cfg.BootLimit; i++ {
		m.StepChan <- struct{}{}
		<-m.DoneChan
		res.BootInstructions = i
		if m.GetRegisters()[pcReg] == BootCompletePC {
			booted = true
			break
		}
	}
	if !booted {
		res.TimedOut = true
		return res, fmt.Errorf("kernel boot timed out after %d instructions", res.BootInstructions)
	}

	if !m.LoadBuffer(programBin) {
		return res, fmt.Errorf("LoadBuffer rejected %d-byte image", len(programBin))
	}
	m.SetInputFlag()

	for i := uint64(1); i <= cfg.MaxInstructions; i++ {
		m.StepChan <- struct{}{}
		<-m.DoneChan
		res.RunInstructions = i

		if m.GetRegisters()[pcReg] == PostExitPC {
			ev := readExitEvent(mem, i)
			res.Events = append(res.Events, ev)

			if cfg.TargetPID >= 0 && int(ev.PID) == cfg.TargetPID {
				return res, nil
			}
			if cfg.MaxExits > 0 && len(res.Events) >= cfg.MaxExits {
				return res, nil
			}
		}
	}

	res.TimedOut = true
	return res, nil
}

func readExitEvent(mem []byte, instr uint64) ExitEvent {
	pid := binary.LittleEndian.Uint32(mem[runningPidAt : runningPidAt+4])
	pcb := pcbBaseAt + uint64(pid)*pcbStride
	status := binary.LittleEndian.Uint32(mem[pcb+56 : pcb+60])
	savedPC := binary.LittleEndian.Uint32(mem[pcb+60 : pcb+64])
	return ExitEvent{
		PID:         pid,
		Status:      status,
		SavedPC:     savedPC,
		Instruction: instr,
	}
}
