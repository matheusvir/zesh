// Package runner implements the headless ZEPA machine harness (contracts.md 9.6).
package runner

import (
	"bufio"
	"encoding/binary"
	"fmt"
	"os"
	"strings"

	assembler "zepa-machine/cross-assembler"
	"zepa-machine/machine"
)

const (
	// KernelMappingOffset is the virtual base of kernel space.
	KernelMappingOffset uint32 = machine.KernelVirtualOffset

	// DefaultMemoryBytes is the 2 GiB guest memory configuration used in main_kernel.go.
	DefaultMemoryBytes = 2 << 30

	// DefaultTimeSlice is the scheduler quantum written to KernelGlobalsStart + GlobalTimeSliceOffset.
	DefaultTimeSlice = 128

	// DefaultBootLimit is the maximum instructions allowed for kernel boot.
	DefaultBootLimit uint64 = 5_000_000

	// DefaultRunLimit is the maximum instructions allowed after program injection.
	DefaultRunLimit uint64 = 20_000_000

	pcReg              = machine.Register(10)
	transferBufferSize = uint32(machine.TransferBufferEnd - machine.TransferBufferStart)
	runningPidAt       = uint64(machine.KernelGlobalsStart) + uint64(machine.GlobalRunningPIDOffset)
	pcbBaseAt          = uint64(machine.PCBVectorStart)
	pcbStride          = uint64(machine.PCBStride)
)

// Config controls a headless machine run.
type Config struct {
	KernelPath      string
	MemoryBytes     int
	TimeSlice       uint32
	BootLimit       uint64
	MaxInstructions uint64
	MaxExits        int // stop after this many exit events (0 = default 1 when TargetPID < 0; < 0 = run to limit)
	TargetPID       int // if >= 0, stop once this PID exits
}

// ExitEvent records one process exit observed at exit's JUMP kill instruction.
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

// resolveKernelPCs derives the boot-complete and post-exit kernel virtual
// addresses from kernel.asm using the cross-assembler's line rules.
func resolveKernelPCs(src string) (bootCompletePC, postExitPC uint32, err error) {
	labels := make(map[string]uint32)
	var currentLabel string
	exitKillOff := uint32(0)
	foundExitKill := false
	instrIndex := uint32(0)

	scanner := bufio.NewScanner(strings.NewReader(src))
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if idx := strings.Index(line, ";"); idx != -1 {
			line = strings.TrimSpace(line[:idx])
		}
		if strings.HasSuffix(line, ":") {
			name := line[:len(line)-1]
			if _, exists := labels[name]; exists {
				return 0, 0, fmt.Errorf("duplicate kernel label %q", name)
			}
			labels[name] = instrIndex * 4
			currentLabel = name
			continue
		}
		line = strings.ReplaceAll(line, ",", "")
		parts := strings.Fields(line)
		if len(parts) == 0 {
			continue
		}
		if !foundExitKill && currentLabel == "exit" && len(parts) == 2 && parts[0] == "JUMP" && parts[1] == "kill" {
			exitKillOff = instrIndex * 4
			foundExitKill = true
		}
		instrIndex++
	}
	if err := scanner.Err(); err != nil {
		return 0, 0, fmt.Errorf("scan kernel source: %w", err)
	}

	supervisorOff, ok := labels["exception_supervisor"]
	if !ok {
		return 0, 0, fmt.Errorf("kernel label %q not found", "exception_supervisor")
	}
	if supervisorOff < 4 {
		return 0, 0, fmt.Errorf("unexpected exception_supervisor offset %d", supervisorOff)
	}
	if !foundExitKill {
		return 0, 0, fmt.Errorf("JUMP kill inside kernel %q handler not found", "exit")
	}

	return KernelMappingOffset + supervisorOff - 4, KernelMappingOffset + exitKillOff, nil
}

// Run boots the kernel, injects programBin via RequestInput, and collects exit events.
func Run(cfg Config, programBin []byte) (Result, error) {
	if cfg.KernelPath == "" {
		return Result{}, fmt.Errorf("KernelPath is required")
	}
	if cfg.MemoryBytes == 0 {
		cfg.MemoryBytes = DefaultMemoryBytes
	}
	if cfg.MemoryBytes < int(machine.RunnerMinimumBackingBytes) {
		return Result{}, fmt.Errorf("MemoryBytes %d is below minimum %d", cfg.MemoryBytes, machine.RunnerMinimumBackingBytes)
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

	kernelSrcBytes, err := os.ReadFile(cfg.KernelPath)
	if err != nil {
		return Result{}, fmt.Errorf("read kernel %s: %w", cfg.KernelPath, err)
	}
	kernelSrc := string(kernelSrcBytes)
	bootCompletePC, postExitPC, err := resolveKernelPCs(kernelSrc)
	if err != nil {
		return Result{}, fmt.Errorf("resolve kernel PCs in %s: %w", cfg.KernelPath, err)
	}
	kernelInstrs, err := assembler.LoadAssemblyFromReader(strings.NewReader(kernelSrc))
	if err != nil {
		return Result{}, fmt.Errorf("parse kernel %s: %w", cfg.KernelPath, err)
	}
	kernelBin, err := assembler.ConvertInstructionsToBinary(kernelInstrs)
	if err != nil {
		return Result{}, fmt.Errorf("assemble kernel %s: %w", cfg.KernelPath, err)
	}

	m := machine.NewMachine(cfg.MemoryBytes, true)
	m.LoadProgram(kernelBin)

	mem := m.GetMemory()
	binary.LittleEndian.PutUint32(mem[machine.GlobalAddress(machine.GlobalMaxProcessesOffset):], machine.PCBCount)
	binary.LittleEndian.PutUint32(mem[machine.GlobalAddress(machine.GlobalTimeSliceOffset):], cfg.TimeSlice)
	binary.LittleEndian.PutUint32(mem[machine.GlobalAddress(machine.GlobalBufferSizeOffset):], transferBufferSize)

	go m.Boot()

	var res Result
	booted := false
	for i := uint64(1); i <= cfg.BootLimit; i++ {
		m.StepChan <- struct{}{}
		<-m.DoneChan
		res.BootInstructions = i
		if m.GetRegisters()[pcReg] == bootCompletePC {
			booted = true
			break
		}
	}
	if !booted {
		res.TimedOut = true
		return res, fmt.Errorf("kernel boot timed out after %d instructions", res.BootInstructions)
	}

	if err := m.RequestInput(programBin); err != nil {
		return res, fmt.Errorf("RequestInput rejected %d-byte image: %w", len(programBin), err)
	}

	for i := uint64(1); i <= cfg.MaxInstructions; i++ {
		m.StepChan <- struct{}{}
		<-m.DoneChan
		res.RunInstructions = i

		if m.GetRegisters()[pcReg] == postExitPC {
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
	status := binary.LittleEndian.Uint32(mem[pcb+uint64(machine.PCBW9Offset) : pcb+uint64(machine.PCBW9Offset)+4])
	savedPC := binary.LittleEndian.Uint32(mem[pcb+uint64(machine.PCBProgramCounterOffset) : pcb+uint64(machine.PCBProgramCounterOffset)+4])
	return ExitEvent{
		PID:         pid,
		Status:      status,
		SavedPC:     savedPC,
		Instruction: instr,
	}
}
