; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## tests/harness.x -- what the spec harness adds to the dialect
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; The bundle kit's generator writes tests/lib/harness.gen.x: the dialect
; bundle.xon declares, the bundle's lib/ on the import path, then this file.
;
; spec-asmx assembles LINES (a list of strings, one a line) and answers
; each chunk as "ADDR: BB BB ...", in hex as an ASMX listing shows it, then
; each error as (WHERE . MESSAGE).  spec-asmx-files does the same with
; FILES, ((NAME LINE ...) ...), for INCLUDE to read.  spec-symbol answers
; one symbol's value.
(import x/type/list)
(import x/type/str)
(import asm/asmx asmx-assemble)

(def %spec-digits "0123456789ABCDEF")
(def %spec-hex2 (fn (_ b) (Str8 append (Str8 sub (>> b 4) 1 %spec-digits) (Str8 sub (& b 15) 1 %spec-digits))))
(def %spec-hex4 (fn (_ w) (Str8 append (%spec-hex2 (& (>> w 8) 255)) (%spec-hex2 (& w 255)))))

(def %spec-text (fn (_ lines) (Str join "" (List map (fn (_ l) (Str8 append l "\n")) lines))))

(def %spec-reader
  (fn (_ files)
    (fn (_ name)
      (let ((hit (List find (fn (_ f) (str=? (first f) name)) files)))
        (if (null? hit) () (%spec-text (rest hit)))))))

(def spec-asmx-files
  (fn (_ cpu lines files)
    (let ((r (asmx-assemble (%spec-text lines) cpu (%spec-reader files))))
      (List append
        (List map (fn (_ c) (Str8 append (%spec-hex4 (first c)) ": " (Str join " " (List map %spec-hex2 (rest c)))))
                  (first r))
        (r 2)))))

(def spec-asmx (fn (_ cpu lines) (spec-asmx-files cpu lines ())))

(def spec-symbol
  (fn (_ cpu lines name)
    (let ((hit (List find (fn (_ s) (str=? (first s) name)) ((asmx-assemble (%spec-text lines) cpu (%spec-reader ())) 1))))
      (if (null? hit) () (rest hit)))))

(import asm/hex asm-hex)

; HEX text as its records, a string each, the newlines left out.
(def spec-records
  (fn (_ text) (List reject (fn (_ s) (= (Str8 length s) 0)) (Str8 split "\n" text))))

; LINES assembled for CPU, as Intel HEX records.
(def spec-hex
  (fn (_ cpu lines)
    (let ((r (asmx-assemble (%spec-text lines) cpu (%spec-reader ()))))
      (spec-records (asm-hex (first r) (r 3))))))
