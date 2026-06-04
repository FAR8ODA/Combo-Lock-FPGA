# Combo-Lock-FPGA

[![CI](https://github.com/FAR8ODA/Combo-Lock-FPGA/actions/workflows/ci.yml/badge.svg)](https://github.com/FAR8ODA/Combo-Lock-FPGA/actions/workflows/ci.yml)
[![Sim: Icarus Verilog](https://img.shields.io/badge/sim-Icarus%20Verilog-blue)](https://steveicarus.github.io/iverilog/)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

A keypad-driven **digital combination lock** in SystemVerilog for the Terasic
**DE1-SoC** (Cyclone V) FPGA. Type a 6-digit code on a numeric keypad and press
`#` to lock a "safe"; type the same code and press `#` to unlock it. Press `*`
to cancel a partial entry. The seven-segment displays show `_OPEn_` / `LOCHED`
when idle and echo each digit as you type.

> Rebuilt from scratch as a solo portfolio project (originally UBC CPEN 211
> Lab 6), with a self-checking testbench and continuous integration added on top.

## Running on real hardware

The full two-board build, with the DE1-SoC (combo) showing `_OPEn_` on its
seven-segment displays — the lock is unlocked and ready to accept a code:

<p align="center">
  <img src="docs/img/hw-de1soc-open.jpg" alt="DE1-SoC showing OPEn on the seven-segment display" width="460">
</p>

The keyboard FPGA (DE10-Lite) and combo FPGA (DE1-SoC) wired together over GPIO,
with the keypad on the left:

<p align="center">
  <img src="docs/img/hw-two-boards.jpg" alt="DE10-Lite and DE1-SoC wired together with the keypad" width="460">
</p>

---

## The keypad

A 16-key 4×4 matrix. Each key is just a switch connecting one row wire to one
column wire; the keyboard FPGA scans the matrix and reports which key is down as
a 4-bit `key_code`. Digits `0–9` map to `0x0–0x9`. The two control keys are what
the lock cares about: **`#` = `0xE`** commits a code, **`*` = `0xF`** cancels.

<p align="center">
  <img src="docs/img/keypad.svg" alt="4x4 matrix keypad with key_code hex values" width="420">
</p>

## How the whole thing fits together

In the full lab this is a **two-board** system. A *keyboard* FPGA scans and
debounces the keypad, then transmits each press over GPIO. This repo is the
**combo** (receiver) board: it cleans up the incoming signals, runs the lock
FSM, and drives the display.

<p align="center">
  <img src="docs/img/system.svg" alt="Two-board system block diagram" width="760">
</p>

The two boards run on **independent 50 MHz clocks**, so the incoming signals are
asynchronous to this design — which is the most interesting engineering problem
here (see below). A single-board self-test wrapper is included so you can drive
everything from on-board switches and a button, with **no keypad or second board
required**.

---

## What's interesting here

**Clock-domain crossing done right.** `key_code` and `key_validn` arrive from
another FPGA on a different clock. They pass through a two-flop synchronizer to
resolve metastability, and the digit is sampled *one cycle after* the valid
edge — so if a bit slips a cycle, the captured code is still correct.

**One press = one event.** A rising-edge detector turns the synchronized valid
level into a single-cycle pulse, so holding a key never registers twice.

**Compact two-state FSM** (`SHOW` ↔ `ENTER`) with clear program / unlock /
reject behaviour on commit.

**Verified in CI.** A self-checking testbench drives the full lifecycle and
fails the build on any regression.

## The state machine

<p align="center">
  <img src="docs/img/fsm.svg" alt="Combination-lock FSM bubble diagram: S_SHOW and S_ENTER states" width="760">
</p>

On `#` with a full 6-digit entry:

| State of the lock        | What `#` does                 |
|--------------------------|-------------------------------|
| not yet programmed       | store the code as the secret, **lock** |
| locked, entry == secret  | **unlock**                    |
| locked, entry != secret  | stay locked                   |

A `#` with fewer than 6 digits is ignored. Any commit or `*` clears the entry.

---

## Simulate it

Requires [Icarus Verilog](https://steveicarus.github.io/iverilog/) (v12+).

```bash
make test    # compile + run the self-checking testbench
make lint    # elaborate the core + board wrapper (syntax check)
make clean   # remove build artifacts
```

```
== combo lock self-checking testbench ==
  [PASS] after reset: unlocked
  [PASS] after reset: in SHOW state
  [PASS] six digits registered
  [PASS] locked after first submit
  [PASS] secret stored as 0x123456
  [PASS] returned to SHOW after submit
  [PASS] stays locked after wrong code
  [PASS] two digits before clear
  [PASS] '*' cleared entry
  [PASS] unlocked with correct code
  [PASS] short (<6) submit ignored
------------------------------------------
ALL 11 CHECKS PASSED
```

The testbench walks the whole flow: reset → program a secret → reject a wrong
code → `*` clear → unlock with the correct code → ignore a too-short submit. It
exits non-zero on any mismatch, so [CI](.github/workflows/ci.yml) turns red on a
regression.

## Run it on hardware (DE1-SoC, single board)

No keypad or second board needed — use the on-board I/O:

| Board input | Role                                                       |
|-------------|------------------------------------------------------------|
| `SW[3:0]`   | key code: `0x0–0x9` = digits, `0xE` = `#`, `0xF` = `*`      |
| `KEY[1]`    | "key press" button (active-low)                            |
| `KEY[0]`    | reset                                                       |

**To enter a digit:** set `SW[3:0]`, then press `KEY[1]`. After six digits,
commit with `#` (`SW = 0xE`, press `KEY[1]`). Example — program/unlock with
`123456`: press `1,2,3,4,5,6` then `#`. The lower LEDs echo the last key code
and the internal sample/valid signals.

Build with Quartus using `hardware/combo.qsf` (top-level entity
`combo_selftest_top`). See [`hardware/README.md`](hardware/README.md).

---

## Repository layout

```
rtl/
  combo.sv                 lock FSM core (synchronizer, FSM, display)
  combo_selftest_top.sv    DE1-SoC wrapper for single-board testing
tb/
  combo_tb.sv              self-checking testbench
hardware/
  combo.qsf                Quartus pin assignments (DE1-SoC)
  README.md                synthesis / programming notes
docs/
  ARCHITECTURE.md          design walkthrough
  img/                     diagrams (keypad, system, fsm) + hardware photos
Makefile                   sim build (Icarus Verilog)
.github/workflows/ci.yml   CI: lint + run testbench on every push
```

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for the full design
walkthrough.

## License

[MIT](LICENSE) · Diagrams are original to this repo.
