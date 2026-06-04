# Hardware notes (DE1-SoC)

Synthesizing and programming the combination lock on a Terasic **DE1-SoC**
(Intel Cyclone V `5CSEMA5F31C6`).

## Files

- `combo.qsf` — Quartus settings + pin assignments. Top-level entity is
  `combo_selftest_top`; it compiles `../rtl/combo.sv` and
  `../rtl/combo_selftest_top.sv`. The pin list is trimmed to the I/O this design
  actually uses (clock, switches, keys, seven-segment displays, LEDs).

## Build with Quartus

1. Create a project (or reuse one) targeting device `5CSEMA5F31C6`.
2. Add the two RTL files from `../rtl/` and apply the assignments in
   `combo.qsf` (or point the project's `.qsf` at these pins).
3. Set the top-level entity to `combo_selftest_top`.
4. **Compile** (Processing → Start Compilation).
5. **Program** the board over USB-Blaster II (Tools → Programmer, load the
   generated `.sof`).

## Single-board operation

| Board input | Role                                                       |
|-------------|------------------------------------------------------------|
| `SW[3:0]`   | key code: `0x0–0x9` = digits, `0xE` = `#`, `0xF` = `*`      |
| `KEY[1]`    | key-press strobe (active-low pushbutton)                    |
| `KEY[0]`    | reset                                                       |

Enter a digit by setting `SW[3:0]` and pressing `KEY[1]`. After six digits,
commit with `#` (`SW = 0xE`, press `KEY[1]`). `LEDR[3:0]` show the last key
code, `LEDR[8]` the internal sample pulse, and `LEDR[9]` the synchronized valid
level; `LEDR[7:4]` mirror `SW[3:0]`.

## Two-board operation (full lab)

In the full lab the `key_code[3:0]` / `key_validn` inputs come from a separate
*keyboard* FPGA over the `GPIO_1` header. If you wire that up:

- Connect **ground** between the two boards; do **not** connect `+5V`/`+3.3V`.
- Add a **weak pull-up** on the `key_validn` GPIO pin (DE1-SoC: `GPIO_1[1]`) via
  Assignment Editor, so the input reads logic 1 when no keyboard is attached.

These match the reliability rules in the lab handout (independent clocks →
synchronizers in the RTL, stable-for-3-cycles transmit, sample one cycle after
the valid edge).
