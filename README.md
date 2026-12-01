# Project-Bfloat

A BFloat16 adder/subtractor written in Verilog, with a testbench and a small wrapper so you can run it on a Basys3 board using the switches and LEDs.

I started this project knowing almost nothing about floating point. I'm writing this README the way I wish someone had explained it to me, so if you're also starting from zero, hopefully this helps.

---

## What is BFloat16?

It's a 16-bit way of storing decimal numbers (like 5.0 or -0.25) that was made for machine learning. It's basically a normal 32-bit float with the last 16 bits chopped off.

```
 15   14 ........ 7   6 ........ 0
+----+--------------+-------------+
| s  |   exponent   |  fraction   |
+----+--------------+-------------+
 1 bit    8 bits         7 bits
```

- **s** is the sign (0 positive, 1 negative)
- **exponent** is 8 bits, stored with a bias of 127
- **fraction** is 7 bits, and there is a hidden `1.` in front of it that isn't stored

Value of a normal number: `(-1)^s x 1.fraction x 2^(exponent - 127)`

Example: 5.0 = `1.01` x 2^2, so the exponent is 2 + 127 = 129, the fraction is `0100000`, and the 16 bits are `0 10000001 0100000` = **0x40A0**.

Why people use it: it has the same range as float32 (about 1e-38 to 3e38) but takes half the memory and needs a much smaller multiplier. The price is precision, you only get about 2 to 3 decimal digits.

---

## How my adder works

The module takes two BFloat16 numbers `a` and `b`, plus a bit `oprnd` (0 means add, 1 means subtract), and gives back a BFloat16 `result`. It is purely combinational, no clock inside.

It does the same thing you do when adding numbers in scientific notation by hand:

1. **Unpack** the sign, exponent and fraction. Put the hidden 1 back in front of the fraction and add two extra guard bits at the end (10 bits total).
2. **Flip the sign of b if subtracting.** That way subtraction is just addition of a negative number. Then I check if the two signs match to decide whether to add or subtract the magnitudes.
3. **Compare and swap.** Find which number is bigger (comparing the lower 15 bits is enough, because the exponent sits above the fraction). The bigger one goes first, so the subtraction never gives a negative answer.
4. **Align.** Shift the smaller number's fraction right by the exponent difference, so both have the same exponent.
5. **Add or subtract** the fractions (11 bits so the carry doesn't get lost).
6. **Normalise.** If there was a carry, shift right once and add 1 to the exponent. If leading zeros appeared (like in 5 - 3), count them with a priority encoder, shift left that many places and reduce the exponent.
7. **Pack** sign, exponent and the 7 fraction bits back into 16 bits. Overflow becomes infinity, and anything too small becomes zero.

---

## Files

| File | What it is |
|---|---|
| `bfloat16.v` | The adder/subtractor core |
| `tbforbfloat16.v` | Testbench with 16 test cases |
| `top_bfloat.v` | Wrapper for the Basys3 (switches in, LEDs out) |
| `Basys-3-Master.xdc` | Pin constraints for the Basys3 |
| `verify/` | Script that tests the core on 200,000 random inputs |

### Ports of `bfloat16`

| Port | Direction | Width | Meaning |
|---|---|---|---|
| `result` | output | 16 | the answer |
| `a` | input | 16 | first number |
| `b` | input | 16 | second number |
| `oprnd` | input | 1 | 0 = a + b, 1 = a - b |

---

## Running the simulation

You need [Icarus Verilog](https://bleyer.org/icarus/) (and GTKWave if you want to see waveforms).

```
iverilog -o sim bfloat16.v tbforbfloat16.v
vvp sim
gtkwave bfloat16.vcd
```

What you should see:

| a | b | oprnd | What it means | result |
|---|---|---|---|---|
| 40a0 | 4040 | 0 | 5.0 + 3.0 = 8.0 | 4100 |
| 40a0 | 4040 | 1 | 5.0 - 3.0 = 2.0 | 4000 |
| 4040 | 40a0 | 1 | 3.0 - 5.0 = -2.0 | c000 |
| 3fc0 | 4010 | 0 | 1.5 + 2.25 = 3.75 | 4070 |
| 42c8 | 3c23 | 0 | 100.0 + 0.01 (0.01 is too small to matter) | 42c8 |
| 40a0 | 40a0 | 1 | 5.0 - 5.0 = 0 | 0000 |
| 40a0 | c0a0 | 0 | 5.0 + (-5.0) = 0 | 0000 |
| 0000 | 4040 | 0 | 0 + 3.0 = 3.0 | 4040 |
| 4040 | 0000 | 1 | 3.0 - 0 = 3.0 | 4040 |
| c080 | 4040 | 0 | -4.0 + 3.0 = -1.0 | bf80 |
| c080 | c040 | 0 | -4.0 + (-3.0) = -7.0 | c0e0 |
| c080 | 4040 | 1 | -4.0 - 3.0 = -7.0 | c0e0 |
| 3f80 | 3f81 | 1 | 1.0 - 1.0078125 = -0.0078125 | bc00 |
| 4000 | 3f80 | 1 | 2.0 - 1.0 = 1.0 | 3f80 |
| 7f61 | 7f61 | 0 | huge + huge, overflows to +infinity | 7f80 |
| ff61 | ff61 | 0 | -huge + -huge, overflows to -infinity | ff80 |

---

## Running it on the Basys3

`top_bfloat.v` lets you type numbers in using the switches.

- `sw[15:14]` chooses what the switches do
- `sw[13:0]` is the data (sign, 8 exponent bits, top 5 fraction bits)
- the two lowest fraction bits are always 0, because there aren't enough switches for all 16 bits
- `led[15:0]` always shows the current result
- the centre button (`btnC`) is reset, and it is **active high**

| `sw[15:14]` | What happens |
|---|---|
| `00` | `a` is loaded from `sw[13:0]` |
| `01` | `b` is loaded from `sw[13:0]` |
| `10` | `oprnd` is taken from `sw[0]` (0 = add, 1 = subtract) |
| `11` | hold, nothing changes |

Heads up: while the selector is on `00`, `a` keeps following the switches on every clock (same for `b` on `01`). There is no "load" button, so what you see is whatever is on the switches when you move away.

### Example: 5.0 + 3.0

| Step | `sw[15:0]` (left = sw15) | What happens |
|---|---|---|
| 1 | `0001000000101000` | loads a = 5.0 |
| 2 | `0101000000010000` | loads b = 3.0 |
| 3 | `11xxxxxxxxxxxxxx` | hold (x means don't care) |
| 4 | `10xxxxxxxxxxxxx0` | sets oprnd = 0 (add) |
| 5 | `11xxxxxxxxxxxxxx` | hold, LEDs show `0100 0001 0000 0000` = 0x4100 = 8.0 |

For 5.0 - 3.0, do step 4 with `sw[0] = 1` and the LEDs show 0x4000 = 2.0.

**Why that order of selector values?** `00 -> 01 -> 11 -> 10 -> 11` only changes one of the two selector switches at a time. If you jump from `01` straight to `10`, both switches flip, and for a moment the board can read `00` and overwrite `a`. Switches aren't perfectly simultaneous, so I avoid it.

### Vivado notes

- `top_bfloat.v` already has `` `include "bfloat16.v" `` at the top. If Vivado complains that `bfloat16` is defined twice, either remove that line and add both files, or don't add `bfloat16.v` as a separate source.
- Only add `top_bfloat.v` (and `bfloat16.v`) as design sources. The testbench is for simulation only.
- Use `Basys-3-Master.xdc` as the constraints file. The clock is 100 MHz on pin W5.

---

## How I checked it

1. **The 16 test cases above**, worked out by hand first and then compared with the simulator output.
2. **200,000 random inputs** compared against a separate Python model that does the same steps with plain integers. I got 0 mismatches.
3. **The same random inputs compared against exact maths**, to see how wrong the hardware answer is in the worst case. The worst error was 0.996 ulp (less than one unit in the last place) over about 192,000 cases.

To run the second and third checks yourself (needs Python 3 and Icarus Verilog):

```
cd verify
python3 check.py
```

Checks 2 and 3 only use normal numbers and zeros. They don't include subnormals, infinity or NaN.

---

## Credits


K. Raghava, ECE, IIT Bhubaneswar
