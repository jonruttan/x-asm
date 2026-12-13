# x-asm

An assembler, disassembler and linker for the 8080 family (8080, 8085, Z80)
on [x-lang](https://github.com/jonruttan/x-lang), with a dialect for each
source assembler it reads.

    x -l asm -- -C Z80 -o ZMCV15.HEX ZMCV15.ASM

`-C` names the processor (Z80, 8080 or 8085), `-o` the Intel HEX file to
write, and `-c` writes the HEX to standard output. Each error goes to
standard error as `FILE:LINE: MESSAGE`, and any error makes the status 1.

It is being built. What is here now:
- **`asm/asmx`**: the dialect of ASMX (Bruce Tomlin's, as the 3.0 RC1 fork
  assembles it), two passes, for the Z80 in Zilog's spelling or the 8080
  and 8085 in Intel's. Labels, `ORG`, `EQU` and `=`, `SET` and `:=`, `DB`,
  `DW`, `DS`, `END`, `IF`/`ELSIF`/`ELSE`/`ENDIF`, `ERROR`, `INCLUDE`,
  `MACRO`/`ENDM` with parameters, and ASMX's expressions and numbers. It
  assembles the Z80 Membership Card's v1.5 firmware (`ZMCV15.ASM` with
  `BASICZ80.ASM`) to its 2017 `ZMCV15.HEX`, record for record.
- **`asm/hex`**: an assembly as Intel HEX, as ASMX writes it: 32 bytes a
  record, and an end record only when `END` gives an address.
- **`asm/cli`**: the command line.
- **`asm/source`**: a source text as lines of tokens.
- **`asm/expr`**: an operand's value.
- **`asm/syntax`**: the highlighting grammar, for `.asm`, `.z80`, `.a80`
  and `.mac` files: labels, mnemonics of both spellings, directives,
  registers, numbers, strings and comments.

The instructions and the HEX records come from `lib-asm/opcodes` and
`lib-asm/ihex` in [x-lib-asm](https://github.com/jonruttan/x-lib-asm).

What is planned, in order: the disassembler, then dialects for Digital
Research's `ASM.COM` and `MAC.COM`, then Microsoft's `M80` with its
relocatable objects and the linker.

## Tests

    make check

runs the specs in `tests/specs` against the release `bundle.xon` declares.

The firmware check is in the applicative lane, run only when named. The
firmware is not in this repository: `ASM_ZMC_V15` names the directory
holding `ZMCV15.ASM`, `BASICZ80.ASM` and `ZMCV15.HEX` as published.

    ASM_ZMC_V15=DIR sh tests/spec-runner.sh tests/specs/applicative/01-firmware.spec.md

## Licence

MIT No Attribution (MIT-0). See [LICENSE](LICENSE).
