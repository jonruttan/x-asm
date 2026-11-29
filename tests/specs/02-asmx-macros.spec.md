# ASMX macros, conditions and included files
@weight 1

asm/asmx: MACRO and ENDM, IF, ELSIF, ELSE and ENDIF, ERROR and INCLUDE.
Each expectation was read from ASMX 3.0 RC1's listing and HEX output of
the same lines (`asmx -l -o -C Z80`).

## macros

### both forms, parameters, \0 \1 \? and ##

The macro named NOP is never used: the instruction comes first.

```asm
(def sp-lines
  (list "TWOBYTES\tMACRO\tparm1, parm2" "\tDB\tparm1, parm2" "\tENDM"
        "\tMACRO plusfive parm" "\tDB\t(parm)+5" "\tENDM"
        "\tMACRO\tnoargs" "\tnop" "\tENDM"
        "TEST\tMACRO\tlabl" "labl ## 1\tDB\t1" "labl ## 2\tDB\t2" "\tENDM"
        "BS\tMACRO\ta, b" "\tDB\t\\0, \\1, \\2" "L\\?\tDB\t\\2" "\tENDM"
        "\tTWOBYTES\t1, 2" "\tplusfive\t3" "\tnoargs" "\tTEST\tHERE" "\tDW\tHERE1, HERE2"
        "\tBS\t7, 8" "\tBS\t9" "\tTWOBYTES\t1, 2, 3" "start\tnoargs"
        "\tMACRO\tnop" "\tDB\t0x55" "\tENDM" "\tnop"))
(write (list (spec-asmx "Z80" sp-lines)
             (List map (fn (_ n) (spec-symbol "Z80" sp-lines n)) (list "HERE1" "HERE2" "L00004" "L00005" "START"))))
```
---
    (("0000: 01 02 08 00 01 02 04 00 05 00 02 07 08 08 01 09 01 02 00 00" (24 . "Missing operand") (24 . "Missing operand") (25 . "Too many macro parameters")) (4 5 13 16 18))

### an ENDM alone, a MACRO left open

```asm
(write (list (spec-asmx "Z80" (list "\tendm")) (spec-asmx "Z80" (list "\tmacro foo" "\tdb 1"))))
```
---
    (((1 . "ENDM without MACRO")) ((3 . "Missing ENDM")))

## conditions

### IF, ELSIF, ELSE, nested; ERROR; INCLUDE; IF and ENDIF as labels

The IF at line 25 is false in pass 1, where FWD is not yet known, so the
labels after it move: a phase error, and each keeps its first address.

```asm
(write (spec-asmx-files "Z80"
  (list "\tif 1" "\tdb\t1" "\telse" "\tdb\t2" "\tendif"
        "\tif 0" "\tdb\t3" "\telsif 1" "\tdb\t4" "\telsif 1" "\tdb\t5" "\telse" "\tdb\t6" "\tendif"
        "\tif 0" "\tif 1" "\tdb\t7" "\telse" "\tdb\t8" "\tendif" "\terror\tnot here" "\telse" "\tdb\t9" "\tendif"
        "\tif fwd = 3" "\tdb\t10" "\tendif" "fwd\tequ\t3"
        "\terror\t\"quoted, message\"" "\terror\tRAM OVERLAP AT 0xFB80 ; note"
        "\tinclude\tinc2.inc" "\tinclude\t\"inc1.inc\""
        "IF\tnop" "\tdb\tIF" "\tif 1" "\tdb\t11" "endif" "\tdb\t12" "\tendif"
        "\tinclude\tmissing.inc")
  (list (list "inc1.inc" "\tdb\t0x42") (list "inc2.inc" "\tdb\t0x43" "\tinclude\tinc1.inc"))))
```
---
    ("0000: 01 04 09 0A 43 42 42 00 06 0B 0C" (29 . "\"quoted, message\"") (30 . "RAM OVERLAP AT 0xFB80 ; note") (33 . "Phase error") (37 . "Phase error") (40 . "Unable to open INCLUDE file 'missing.inc'"))

### out of place, and left open

```asm
(write (list (spec-asmx "Z80" (list "\tendif" "\telse" "\tendm" "\tif 1" "\tdb 1"))
             (spec-asmx "Z80" (list "\tif 1" "\tdb 1" "\tend"))))
```
---
    (("0000: 01" (1 . "ENDIF outside of IF block") (2 . "ELSE outside of IF block") (3 . "ENDM without MACRO") (6 . "IF block without ENDIF")) ("0000: 01" (4 . "IF block without ENDIF")))

## included files

### an error in one names the file

```asm
(write (spec-asmx-files "Z80" (list "\tinclude\tbad.inc" "\tdb\t2")
                        (list (list "bad.inc" "\tdb\t1" "\tfrob"))))
```
---
    ("0000: 01 02" (("bad.inc" . 2) . "Illegal opcode 'FROB'"))
