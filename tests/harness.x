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
; spec-asm answers the bytes of one instruction, found by its key.
; spec-page counts the one-byte opcodes a processor has: every first byte
; that is not one of the Z80's prefixes.
(import x/type/list)
(import x/type/dict)
(import asm/opcodes opcode-rows opcode-cpus opcode-spelling opcode-bytes opcode-key opcode-find opcode-encode)

(def spec-asm
  (fn (_ syntax cpu key . values)
    (let ((row (opcode-find syntax cpu key)))
      (if (null? row) 'none (opcode-encode syntax row values)))))

(def spec-page
  (fn (_ cpu)
    (let ((seen (Dict make)))
      (List for-each
        (fn (_ row)
          (let ((b (first (opcode-bytes row))))
            (match ((not (List includes? cpu (opcode-cpus row))) ())
                   ((pair? b) (List for-each (fn (_ k) (seen set! (| (first b) (<< k (b 2))) #t)) (List range 0 8)))
                   ((List includes? b (list 0xcb 0xdd 0xed 0xfd)) ())
                   (#t (seen set! b #t)))))
        (opcode-rows))
      (List length (seen keys)))))
