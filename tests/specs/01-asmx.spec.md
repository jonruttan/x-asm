# The ASMX dialect
@weight 1

asm/asmx: source written for ASMX, two passes.  Each expectation was read
from ASMX 3.0 RC1's listing of the same lines (`asmx -l -C Z80`, or
`-C 8080` and `-C 8085`).  A chunk is written "ADDR: BB ...", an error
(LINE . MESSAGE).

## instructions

### one instruction

```asm
(write (spec-asmx "Z80" (list "\tld\ta,5")))
```
---
    ("0000: 3E 05")

### Zilog operands

```asm
(write (spec-asmx "Z80"
  (list "\tld\t(ix-2),5" "\tld\ta,(ix)" "\tld\ta,(ix+3)" "\tld\t(0x1234),a"
        "\tld\thl,(0x1234)" "\tld\tbc,(0x1234)" "\tin\ta,(0x10)" "\tout\t(c),a"
        "\tex\taf,af'" "\tex\t(sp),hl" "\tjp\t(hl)" "\tjp\t(iy)" "\tbit\t7,(iy+1)"
        "\trst\t0x38" "\tim\t2" "\tdjnz\t$" "\tjr\tnz,$+5" "\tLD\tA , B")))
```
---
    ("0000: DD 36 FE 05 DD 7E 00 DD 7E 03 32 34 12 2A 34 12 ED 4B 34 12 DB 10 ED 79 08 E3 E9 FD E9 FD CB 01 7E FF ED 5E 10 FE 20 03 78")

### Intel operands on the 8080

```asm
(write (spec-asmx "8080"
  (list "\tmvi\ta,5" "\tmov\tm,a" "\tlxi\th,0x1234" "\tjnz\t0x100"
        "\trst\t7" "\tpush\tpsw" "\tdad\tsp" "\tjp\t0")))
```
---
    ("0000: 3E 05 77 21 34 12 C2 00 01 FF F5 39 F2 00 00")

### the 8085's own

```asm
(write (spec-asmx "8085" (list "\trim" "\tsim" "\tmov\ta,b")))
```
---
    ("0000: 20 30 78")

## expressions

### numbers

```asm
(write (spec-asmx "Z80" (list "\tdb\t10, 0x1f, 1fh, 0ffh, 101b, %101, 017o, 10d, 0")))
```
---
    ("0000: 0A 1F 1F FF 05 05 0F 0A 00")

### operators and their order

```asm
(write (spec-asmx "Z80"
  (list "\tdb\t2+3*4, 1|2=2, (1|2)=3, 7&3<<1, -1, ~0, !0, !5"
        "\tdb\t7/2, 7%3, 1<<4, 0x80>>3, 1&&2, 0||3, 2!=3, 2<=2, 2>=3, [1+2]*2")))
```
---
    ("0000: 0E 01 01 06 FF FF 01 00 03 01 10 10 01 01 01 01 00 06")

### low and high bytes

```asm
(write (spec-asmx "Z80"
  (list "foo\tequ\t0x1234"
        "\tdb\tLOW foo, HIGH foo, <foo, >foo, LOW(foo+1), HIGH foo+1")))
```
---
    ("0000: 34 12 34 12 35 12")

### LOW and HIGH reach to the end, < and > do not

```asm
(write (spec-asmx "Z80"
  (list "foo\tequ\t0x1234"
        "\tdb\tHIGH foo*2, HIGH foo|0x100, HIGH foo=0x12, LOW foo+1, >foo+1, <foo+1, HIGH 0x1234&0xff00")))
```
---
    ("0000: 24 13 00 35 13 35 12")

### strings and characters

```asm
(write (spec-asmx "Z80"
  (list "\tdb\t\"a\\tb\\n\\r\\x41\\\"\", 'xy', \"q\"\"r\", 'A', 'A'+1"
        "\tdw\t'ab', \"abc\", 0x1234")))
```
---
    ("0000: 61 09 62 0A 0D 41 22 78 79 71 22 72 41 42 61 62 61 62 63 00 34 12")

## symbols

### labels and the address of a line

```asm
(write (spec-asmx "Z80"
  (list "\torg\t0x100" "start:\tjp\tfwd" "fwd\tld\ta,0" "\tjr\tstart" "\tdw\tfwd, $, ., *")))
```
---
    ("0100: C3 03 01 3E 00 18 F9 03 01 07 01 07 01 07 01")

### EQU, =, SET and :=, in either case

```asm
(def sp-lines
  (list "X\tequ\t5" "Y\t=\tX+1" "Z\tset\t1" "Z\tset\tZ+1" "\tdb\tX, Y, Z"
        "Z\t:=\t7" "\tdb\tZ" "Foo\tequ\t3" "\tdb\tFOO, foo"))
(write (list (spec-asmx "Z80" sp-lines) (spec-symbol "Z80" sp-lines "Z")))
```
---
    (("0000: 05 06 02 07 03 03") 7)

### SET, the instruction and the pseudo-op

```asm
(def sp-lines (list "\tset\t7,a" "lbl\tset\t7,(hl)" "X\tset\t5" "\tdb\tX, lbl" "Y\tset\t3,a" "\tdb\tY"))
(write (list (spec-asmx "Z80" sp-lines) (spec-symbol "Z80" sp-lines "Y")))
```
---
    (("0000: CB FF CB FE 05 02 CB DF 06") 6)

### a label alone, and comments

```asm
(write (spec-asmx "Z80" (list "; a semicolon comment" "alone" "\tdb\talone ; after")))
```
---
    ("0000: 00")

## layout

### ORG and DS leave gaps

```asm
(write (spec-asmx "Z80"
  (list "\torg\t0x10" "\tdb\t1" "\torg\t0x20" "\tdb\t2" "here\tds\t2" "\tdb\t3, here")))
```
---
    ("0010: 01" "0020: 02" "0023: 03 21")

### nothing after END

```asm
(write (spec-asmx "Z80" (list "\tdb\t1" "\tend" "\tdb\t2")))
```
---
    ("0000: 01")

## errors

### each where ASMX reports it

A line in error writes what it can.  The second TWICE keeps the first
value.

```asm
(def sp-lines
  (list "\tld\ta,nowhere" "\tfrob\ta" "\tjr\tfar" "\tds\t200"
        "far\tnop" "twice\tnop" "twice\tnop" "\tdb\t1"))
(write (list (spec-asmx "Z80" sp-lines) (spec-symbol "Z80" sp-lines "TWICE")))
```
---
    (("0000: 3E 00 18 C8" "00CC: 00 00 00 01" (1 . "Symbol 'NOWHERE' undefined") (2 . "Illegal opcode 'FROB'") (3 . "Short branch out of range") (7 . "Symbol 'TWICE' multiply defined")) 205)

### a star in the first column is not a comment

```asm
(write (spec-asmx "Z80" (list "* a star")))
```
---
    ((1 . "Illegal opcode '*'"))

### operands no instruction takes

```asm
(write (spec-asmx "Z80" (list "\tld\t(hl),(hl)")))
```
---
    ((1 . "Illegal operand"))
