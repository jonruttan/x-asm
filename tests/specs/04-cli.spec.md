# The command line
@weight 1

asm/cli: `x -l asm -- -C CPU [-o FILE] [-c] SOURCE`.  asm-main takes the
words after `--` and answers the exit status.  The HEX file below is
asmx's for the same source (`asmx -o -C Z80`).

## a source assembled

### -o writes the object file

```asm
(import x/sys/file)
(import x/sys/posix)
(import asm/cli asm-main)
(def sp-dir ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")))
(def sp-src (Str8 append sp-dir "/x-asm-cli-spec.asm"))
(def sp-hex (Str8 append sp-dir "/x-asm-cli-spec.hex"))
(File write-all sp-src "\torg\t0x100\nstart\tld\ta,5\n\tend\tstart\n")
(def sp-status (asm-main (list "-C" "z80" "-o" sp-hex sp-src)))
(def sp-records (spec-records (File read-all sp-hex)))
(File unlink sp-src)
(File unlink sp-hex)
(write (list sp-status sp-records))
```
---
    (0 (":020100003E05BA" ":00010001FE"))

## refused

### no processor, no source, two sources

```asm
(import asm/cli asm-main)
(write (List map asm-main (list (list "a.asm") (list "-C" "Z80") (list "-C" "Z80" "a.asm" "b.asm") (list "-C" "6502" "a.asm"))))
```
---
    (2 2 2 2)
