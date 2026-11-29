# Intel HEX
@weight 1

asm/hex: an assembly written as ASMX writes it.  Each expectation was read
from the object file ASMX 3.0 RC1 writes for the same lines (`asmx -o -C
Z80`).  spec-hex answers the records, a string each.

## records

### a new record at each gap

```asm
(write (spec-hex "Z80"
  (list "\torg\t0x10" "\tdb\t1" "\torg\t0x20" "\tdb\t2" "here\tds\t2" "\tdb\t3, here")))
```
---
    (":0100100001EE" ":0100200002DD" ":020023000321B7")

### 32 bytes a record, from where the bytes begin

```asm
(write (spec-hex "Z80"
  (list "\torg 0x10" "\tds 0x30"
        "\tdb 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35"
        "\tend 0x1234")))
```
---
    (":200040000102030405060708090A0B0C0D0E0F101112131415161718191A1B1C1D1E1F2090" ":0300600021222337" ":00123401B9")

## the end record

### none without END, nor for an END with no address

```asm
(write (list (spec-hex "Z80" (list "\tdb\t1")) (spec-hex "Z80" (list "\tdb\t1" "\tend" "\tdb\t2"))))
```
---
    ((":0100000001FE") (":0100000001FE"))

### END's address in it

```asm
(write (list (spec-hex "Z80" (list "\tdb\t1" "\tend\t0"))
             (spec-hex "Z80" (list "\torg\t0x100" "start\tnop" "\tend\tstart"))))
```
---
    ((":0100000001FE" ":00000001FF") (":0101000000FE" ":00010001FE"))
