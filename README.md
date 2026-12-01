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

## Files

File - What it is
- `bfloat16.v` - The adder/subtractor core
- `tbforbfloat16.v` - Testbench file with testcases
- `top_bfloat.v` - Connects the core file to FPGA Implementation (switches - input, LEDs - output)
- `Basys-3-Master.xdc` - Pin constraints for the Basys3

**In our design the order of select values (00 -> 01 -> 11-> 10 -> 11) matters. Why?**
`00 -> 01 -> 11 -> 10 -> 11` only changes one of the two selector switches at a time. If you jump from `01` straight to `10`, both switches flip, and for a moment the board can read `00` and overwrite `a`. Switches aren't perfectly simultaneous, so I avoid it.

### Tools Used

- Verilog HDL
- VS Code
- AMD Vivado
- Verification through an online converter - (https://flop.evanau.dev/float-converter)
