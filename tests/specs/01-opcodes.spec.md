# The family's instructions
@weight 1

asm/opcodes: one table for the 8080, the 8085 and the Z80, read by what a
line spells.  A key is the spelling with each expression left out.

## one row, two spellings

### LD A,n and MVI A,n are 3e n

```asm
(write (list (spec-asm 'zilog 'z80 "LD A,#" 5) (spec-asm 'intel 'i8080 "MVI A,#" 5)))
```
---
    ((62 5) (62 5))

### LD B,C and MOV B,C are 41

```asm
(write (list (spec-asm 'zilog 'z80 "LD B,C") (spec-asm 'intel 'i8085 "MOV B,C")))
```
---
    ((65) (65))

### a word goes low byte first: JP 0x1234 and JMP 0x1234

```asm
(write (list (spec-asm 'zilog 'z80 "JP #" 0x1234) (spec-asm 'intel 'i8080 "JMP #" 0x1234)))
```
---
    ((195 52 18) (195 52 18))

### Intel puts the condition in the mnemonic: JP NZ,nn is JNZ nn

```asm
(write (list (spec-asm 'zilog 'z80 "JP NZ,#" 0x0100) (spec-asm 'intel 'i8080 "JNZ #" 0x0100)))
```
---
    ((194 0 1) (194 0 1))

### Intel's JP is jump if positive, f2

```asm
(write (spec-asm 'intel 'i8080 "JP #" 0))
```
---
    (242 0 0)

### a restart is an address to Zilog and a number to Intel

```asm
(write (list (spec-asm 'zilog 'z80 "RST #" 0x38) (spec-asm 'intel 'i8080 "RST #" 7)))
```
---
    ((255) (255))

### RST 5 is no restart address

```asm
(write (guard (e e) (spec-asm 'zilog 'z80 "RST #" 5)))
```
---
    "RST: not a restart address"

## which processor

### HALT is 76, and LD (HL),(HL) is nothing

```asm
(write (list (spec-asm 'zilog 'z80 "HALT") (spec-asm 'zilog 'z80 "LD (HL),(HL)")))
```
---
    ((118) 'none)

### RIM is the 8085's alone

```asm
(write (list (spec-asm 'intel 'i8085 "RIM") (spec-asm 'intel 'i8080 "RIM")))
```
---
    ((32) 'none)

### the Z80's own have no Intel spelling, and the 8080 does not have them

```asm
(write (list (spec-asm 'zilog 'z80 "DJNZ #" -2) (spec-asm 'zilog 'i8080 "DJNZ #" -2) (spec-asm 'intel 'z80 "DJNZ #" -2)))
```
---
    ((16 254) 'none 'none)

### the 8080 has 244 opcodes, the 8085 two more, and the Z80 fills the page but for its four prefixes

```asm
(write (list (spec-page 'i8080) (spec-page 'i8085) (spec-page 'z80)))
```
---
    (244 246 252)

## the Z80's prefixes

### BIT 7,H is cb 7c

```asm
(write (spec-asm 'zilog 'z80 "BIT #,H" 7))
```
---
    (203 124)

### IM 2 is ed 5e

```asm
(write (spec-asm 'zilog 'z80 "IM #" 2))
```
---
    (237 94)

### LD (IX+5),0x12 is dd 36 05 12

```asm
(write (spec-asm 'zilog 'z80 "LD (IX#),#" 5 0x12))
```
---
    (221 54 5 18)

### a bit of an indexed byte puts the distance before the opcode: SET 0,(IY-1)

```asm
(write (spec-asm 'zilog 'z80 "SET #,(IY#)" 0 -1))
```
---
    (253 203 255 198)

### JP (IX) is dd e9

```asm
(write (spec-asm 'zilog 'z80 "JP (IX)"))
```
---
    (221 233)

### LD HL,(nn) is the 8080's 2a, not ed 6b; LD BC,(nn) is ed 4b

```asm
(write (list (spec-asm 'zilog 'z80 "LD HL,(#)" 0x8000) (spec-asm 'zilog 'z80 "LD BC,(#)" 0x8000)))
```
---
    ((42 0 128) (237 75 0 128))
