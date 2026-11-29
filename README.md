# x-asm

An assembler, disassembler and linker for the 8080 family (8080, 8085, Z80)
on [x-lang](https://github.com/jonruttan/x-lang), with a dialect for each
source assembler it reads.

It is being built. What is here now:

- **`asm/opcodes`**: every documented instruction of the three processors in
  one table. A row holds the instruction's Zilog spelling (`LD A,n`), its
  Intel spelling (`MVI A,n`), its bytes and the processors that have it. The
  assembler and the disassembler both read this table, and a dialect picks a
  spelling and a processor from it.

What is planned, in order: the `asmx` dialect (Bruce Tomlin's ASMX 2.0) on
the Z80, then the disassembler, then dialects for Digital Research's
`ASM.COM` and `MAC.COM`, then Microsoft's `M80` with its relocatable
objects and the linker.

## Tests

    make check

runs the specs in `tests/specs` against the release `bundle.xon` declares.

## Licence

MIT No Attribution (MIT-0). See [LICENSE](LICENSE).
