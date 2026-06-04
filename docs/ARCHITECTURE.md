# Architecture

A keypad-style **digital combination lock** implemented as a synchronous FSM in
SystemVerilog for the Terasic **DE1-SoC** (Cyclone V). You program a secret
code once, and from then on the lock only opens for the matching code.

## Block diagram

```mermaid
flowchart LR
    SW["SW[3:0]\n(digit / * / #)"] --> CORE
    KEY1["KEY1 press"] --> SYNC["2-flop synchronizer\n+ rising-edge detect"] --> CORE
    KEY0["KEY0"] --> CORE
    CLK["CLOCK_50"] --> CORE
    subgraph CORE["combo (FSM core)"]
        FSM["state: SHOW / ENTER"]
        REG["entry / secret / countn / locked"]
    end
    CORE --> HEX["HEX5..HEX0\ndigits or OPEN / LOCKED"]
    CORE --> LEDR["LEDR\nkey code, sample, press"]
```

## Input conditioning

The button is asynchronous and bouncy, so the active-low press strobe is run
through a **two-flop synchronizer** and then a **rising-edge detector**. Each
physical press therefore produces exactly one single-cycle `sample_now` pulse.
The key value is delayed through a matching two-stage pipeline (`kc2`) so the
data is aligned with the edge when it is sampled. This is the standard fix for
metastability + double-counting on a mechanical input.

## State machine

```mermaid
stateDiagram-v2
    [*] --> SHOW
    SHOW --> ENTER: first digit pressed\n(not * or #)
    ENTER --> ENTER: digit -> shift into entry (up to 6)\n* -> clear entry
    ENTER --> SHOW: # pressed (submit)
    SHOW --> SHOW: * or # ignored while idle
```

Two states keep it simple:

* **SHOW** — idle; the displays show `OPEN` or `LOCKED`. The first real digit
  starts an entry (and counts as digit 1), moving to ENTER.
* **ENTER** — digits shift into `entry` (4 bits each, up to 6 digits). `*`
  clears the entry; `#` submits.

## Submit semantics

On `#` with a full 6-digit entry:

| Condition            | Action                          |
|----------------------|---------------------------------|
| not yet locked       | store `secret = entry`, lock    |
| locked, entry == secret | unlock                       |
| locked, entry != secret | stay locked                  |

A `#` with fewer than 6 digits does nothing. The entry always clears after a
submit or a `*`.

## Display encoding

`entry` holds the digits packed 4 bits each; the most recently typed digit is on
`HEX0`. Seven-segment fonts are active-low (`0` = segment lit). Idle status uses
letter glyphs to spell `OPEN` / `LOCKED` (the `K` is approximated by an `H`,
which is why the source shows `LOCHED`).

## Reset

Reset is **synchronous**. In this design the reset path is taken while `resetn`
is high; the testbench drives it that way (assert high to reset, drop low to
run). On crash-free reset everything clears: state to SHOW, `locked = 0`, and
`secret`/`entry`/`countn` to zero.

## Verification

`tb/combo_tb.sv` drives the core with realistic press timing and self-checks the
full lifecycle: reset → program secret → reject wrong code → `*` clear → unlock
with correct code → ignore short submit. It fails with a non-zero exit code on
any mismatch, so the GitHub Actions workflow turns red on a regression — the RTL
is continuously verified with the open-source Icarus Verilog simulator, no
license or board required.
