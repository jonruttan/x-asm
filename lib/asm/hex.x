; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## lib/asm/hex.x -- an assembly as Intel HEX
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; As ASMX writes it: records of up to 32 bytes, a new one at each gap, and
; an end record only when END gives a start address, that address in it.
; Each record ends in a newline.

(module asm/hex)
(import x/type/list)
(import x/type/str)
(import lib-asm/ihex ihex-records ihex-end)

(def %record-size 32)

; The HEX text of CHUNKS, with START's end record when START is not nil.
(def asm-hex
  (fn (_ chunks start)
    (let ((records (ihex-records chunks %record-size)))
      (Str join "" (List map (fn (_ r) (Str8 append r "\n"))
                             (if (null? start) records (List append records (list (ihex-end start)))))))))

(provide asm/hex asm-hex)
