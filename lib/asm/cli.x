; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## lib/asm/cli.x -- the command line
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; x -l asm -- -C CPU [-o FILE] [-c] SOURCE
;
; The options ASMX also takes are spelled as it spells them.  As in ASMX
; the processor has no default, and no object file is written unless
; asked for.  Each error is written to standard error as FILE:LINE:
; MESSAGE, and any error makes the status 1; the object file is written
; all the same.
;
; A file INCLUDE names is read as named, else from the source's
; directory.

(module asm/cli)
(import x/type/list)
(import x/type/str)
(import x/sys/opts)
(import x/sys/file)
(import x/sys/gc)
(import asm/asmx asmx-assemble)
(import asm/hex asm-hex)

(def asm-version "0.1.0")

(def asm-options
  (Opts declare "x -l asm --" "-C CPU [OPTIONS] SOURCE"
    "Assemble SOURCE, written for ASMX, for the Z80, the 8080 or the 8085."
    (list (Opts arg "-C" "--cpu" "CPU" "The processor: Z80, 8080 or 8085")
          (Opts arg "-o" "--output" "FILE" "Write the object code to FILE as Intel HEX")
          (Opts flag "-c" "--stdout" "Write the object code to standard output as Intel HEX")
          (Opts flag "-V" "--version" "Print the version and exit")
          (Opts flag "-h" "--help" "Print this help and exit"))
    (pair (lit help) #f)))

(def %say (fn (_ fd text) (Sys fd-write fd text)))

; The directory part of PATH, its last / kept; "" when it has none.
(def %directory
  (fn (_ path)
    ((fn (self i)
       (match ((< i 0) "")
              ((str=? (Str8 sub i 1 path) "/") (Str8 sub 0 (+ i 1) path))
              (#t (self (- i 1)))))
     (- (Str8 length path) 1))))

(def %read-file (fn (_ path) (if (File exists? path) (File read-all path) ())))

; INCLUDE's reader for a source in DIR.
(def %reader
  (fn (_ dir)
    (fn (_ name)
      (let ((text (%read-file name)))
        (if (and (null? text) (not (str=? dir ""))) (%read-file (Str8 append dir name)) text)))))

; A line number in decimal.
(def %decimal
  (fn (self n)
    (let ((d (Str8 sub (% n 10) 1 "0123456789")))
      (if (< n 10) d (Str8 append (self (/ n 10)) d)))))

(def %where-text
  (fn (_ source w)
    (if (pair? w)
      (Str8 append (first w) ":" (%decimal (rest w)))
      (Str8 append source ":" (%decimal w)))))

; The errors written out: the status.
(def %report
  (fn (_ source errors)
    (List for-each (fn (_ e) (%say 2 (Str8 append (%where-text source (first e)) ": " (rest e) "\n"))) errors)
    (if (null? errors) 0 1)))

; SOURCE assembled for CPU, the object code written where O asks.
(def %assemble
  (fn (_ o source cpu)
    (let ((text (%read-file source)))
      (if (null? text)
        (do (%say 2 (Str8 append "x-asm: cannot read " source "\n")) 1)
        (let ((r (asmx-assemble text cpu (%reader (%directory source)))))
          (Heap collect)
          (let ((hex (asm-hex (first r) (r 3))))
            (unless (null? (Opts value o "-o")) (File write-all (Opts value o "-o") hex))
            (when (Opts on? o "-c") (%say 1 hex))
            (%report source (r 2))))))))

(def %cpu-ok? (fn (_ c) (List any? (fn (_ n) (str=? (Str8 upcase c) n)) (list "Z80" "8080" "8085"))))

(def asm-main
  (fn (_ args)
    (def o (Opts parse asm-options args))
    (def words (Opts operands o))
    (def cpu (Opts value o "-C"))
    (def bad (fn (_ text) (do (%say 2 (Str8 append "x-asm: " text "\n")) 2)))
    (match
      ((not (null? (Opts unknown o)))
        (do (%say 2 (Str8 append "x-asm: no such option: " (Opts unknown o) "\n" (Opts usage asm-options))) 2))
      ((Opts on? o "-h") (do (%say 1 (Opts usage asm-options)) 0))
      ((Opts on? o "-V") (do (%say 1 (Str8 append "x-asm " asm-version "\n")) 0))
      ((null? words) (bad "a source file is needed"))
      ((not (null? (rest words))) (bad "takes one source file"))
      ((null? cpu) (bad "-C names the processor: Z80, 8080 or 8085"))
      ((not (%cpu-ok? cpu)) (bad (Str8 append "no processor " cpu ": Z80, 8080 or 8085")))
      (#t (%assemble o (first words) cpu)))))

(provide asm/cli asm-main asm-options asm-version)
