# x-asm

An assembler, disassembler and linker for the 8080 family (8080, 8085, Z80)
on [x-lang](https://github.com/jonruttan/x-lang), with a dialect for each
source assembler it reads.

It is being built. What is here now:
- **`asm/asmx`**: the dialect of ASMX (Bruce Tomlin's, as the 3.0 RC1 fork
  assembles it), two passes, for the Z80 in Zilog's spelling or the 8080
  and 8085 in Intel's. Labels, `ORG`, `EQU` and `=`, `SET` and `:=`, `DB`,
  `DW`, `DS`, `END`, `IF`/`ELSIF`/`ELSE`/`ENDIF`, `ERROR`, `INCLUDE`,
  `MACRO`/`ENDM` with parameters, and ASMX's expressions and numbers. It
  answers the bytes by address, the symbols and the errors; it writes no
  file yet. It assembles the Z80 Membership Card's v1.5 firmware
  (`ZMCV15.ASM` with `BASICZ80.ASM`) to the bytes of its 2017 `ZMCV15.HEX`.
- **`asm/source`**: a source text as lines of tokens.
- **`asm/expr`**: an operand's value.

The instructions come from the `lib-asm/opcodes` table in
[x-lib-asm](https://github.com/jonruttan/x-lib-asm).

What is planned, in order: Intel HEX output, a command line and a firmware
check that runs where the firmware source is, then the disassembler, then
dialects for Digital Research's `ASM.COM` and `MAC.COM`, then Microsoft's
`M80` with its relocatable objects and the linker.
## Tests

    make check

runs the specs in `tests/specs` against the release `bundle.xon` declares.

## Licence

MIT No Attribution (MIT-0). See [LICENSE](LICENSE).
