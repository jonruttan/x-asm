# The assembly grammar
@weight 1

asm/syntax: the grammar x/tool/syntax colours assembly with.  bundle.xon's
`(grammar asm ...)` form names it, and it registers the grammar as it
loads.  A line is one token, read by asm/source as the assembler reads it.

The cases share one process, and a registered grammar stays registered, so
the catalogue's case comes first: it finds the grammar through bundle.xon,
before anything has imported the module.

## finding the grammar

### the catalogue finds asm by suffix and by modeline

```asm
(do (import x/sys/posix) (import x/sys/file) (import x/tool/syntax)
    (def root (Str8 replace "/lib/asm/syntax.x" "" (%module-resolve-file "asm/syntax.x")))
    (def tmp (File temp "/tmp/x-asm-spec-langs-"))
    (File close (first tmp))
    (def d (rest tmp))
    (File unlink d)
    (File mkdir d)
    (File symlink root (Str8 append d "/asm"))
    (def was (Sys getenv "X_BUNDLE_DIR"))
    (Sys setenv "X_BUNDLE_DIR" d)
    (Syntax forget!)
    (def row (List find (fn (_ r) (eq? (first r) (lit asm))) (Syntax catalogue)))
    (def name (fn (_ path . text)
      (let ((g (apply Syntax (pair (lit for-file) (pair path text))))) (if (null? g) () (g name)))))
    (def seen
      (list (List ref 1 row)
            (name "ZMCV15.ASM")
            (name "boot.z80")
            (name "run" "\tnop\n; vi: set ft=asm:\n")
            (name "x.s")
            ((Syntax named (lit asm)) files)))
    (File unlink (Str8 append d "/asm"))
    (File rmdir d)
    (Sys setenv "X_BUNDLE_DIR" (if (null? was) "" was))
    (Syntax forget!)
    (write seen))
```
---
    ('asm/syntax 'asm 'asm 'asm () (".asm" ".ASM" ".z80" ".Z80" ".a80" ".A80" ".mac" ".MAC"))

### its mnemonics are the instruction table's, in both spellings

```asm
(do (import lib-asm/opcodes opcode-rows opcode-spelling)
    (import asm/syntax asm-syntax-zilog asm-syntax-intel)
    (def names (fn (_ syntax)
      (List fold (fn (_ acc row)
                   (let ((s (opcode-spelling syntax row)))
                     (if (null? s) acc (if (List includes? (first s) acc) acc (pair (first s) acc)))))
                 () (opcode-rows))))
    (def same? (fn (_ a b) (if (List all? (fn (_ x) (List includes? x b)) a) (List all? (fn (_ x) (List includes? x a)) b) #f)))
    (write (list (same? (names 'zilog) asm-syntax-zilog) (same? (names 'intel) asm-syntax-intel))))
```
---
    (#t #t)

## a source's spans

### labels, operations, registers, numbers, strings, macros and comments

A name in the first column is a label, a name.  A mnemonic or a directive
is a keyword, a leading `.` allowed, and a macro's name plain.  After a
mnemonic a register is a class; after a directive (`=` too) a name is
plain.  `$` is a constant and `LOW` an operator.  `%101`'s `%` is an
operator, as asm/source reads it.

```asm
(do (import x/tool/syntax) (import asm/syntax)
    (write ((Syntax named (lit asm)) spans
      "; c\nSTART:\tld\ta,(ix+5)\t; x\n\tex\taf,af'\nfoo\tequ\t0FFh+%101\n\tMOV\tA,M\n\tdb\t\"hi\",'c',LOW $\n\t.org 100h\nm\tmacro\n\tld a,\\1\n\tendm\n\tm\tb\nlp: djnz lp\nX = A\n")))
```
---
    ((0 3 'comment) (4 5 'name) (9 1 'punct) (11 2 'keyword) (14 1 'class) (15 1 'punct) (16 1 'punct) (17 2 'class) (19 1 'operator) (20 1 'number) (21 1 'punct) (23 3 'comment) (28 2 'keyword) (31 2 'class) (33 1 'punct) (34 3 'class) (38 3 'name) (42 3 'keyword) (46 4 'number) (50 1 'operator) (51 1 'operator) (52 3 'number) (57 3 'keyword) (61 1 'class) (62 1 'punct) (63 1 'class) (66 2 'keyword) (69 4 'string) (73 1 'punct) (74 3 'char) (77 1 'punct) (78 3 'operator) (82 1 'constant) (85 4 'keyword) (90 4 'number) (95 1 'name) (97 5 'keyword) (104 2 'keyword) (107 1 'class) (108 1 'punct) (109 2 'escape) (113 4 'keyword) (123 2 'name) (125 1 'punct) (127 4 'keyword) (135 1 'name) (137 1 'operator))

### a word in mixed case is plain

```asm
(do (import x/tool/syntax) (import asm/syntax)
    (write ((Syntax named (lit asm)) spans "\tLd\tA,B\n\tLD\ta,b\n")))
```
---
    ((5 1 'punct) (9 2 'keyword) (12 1 'class) (13 1 'punct) (14 1 'class))
