; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## lib/asm/run.x -- the entry
;
; @description An assembler for the 8080, the 8085 and the Z80:
;   `x -l asm -- -C Z80 -o out.hex source.asm`.
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; x.sh boots the dialect bundle.xon declares, arms this bundle's lib/ with
; import-path!, imports this module and calls its main.

(module asm/run)
(import x/type/list)
(import asm/cli asm-main)

(set! %lang-name "asm")

(def %engine-flag?
  (fn (_ a) (List any? (fn (_ f) (str=? a f)) (list "--batch" "--quiet" "--no-color"))))
(def %operands
  (fn (self l) (if (if (null? l) #f (%engine-flag? (first l))) (self (rest l)) l)))

(def main
  (fn (_)
    (Sys exit (asm-main (%operands (rest (Sys args (lit program))))))))

(provide asm/run main)
