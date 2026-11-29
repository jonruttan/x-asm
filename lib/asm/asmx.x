; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## lib/asm/asmx.x -- the ASMX dialect
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; Source written for ASMX, assembled in two passes: the first gives every
; label its address, the second makes the bytes.  An instruction's size
; does not depend on its values, so the two agree.
;
; The processor is "Z80" (Zilog's spelling), "8080" or "8085" (Intel's).
; Names are the same in either case.  The pseudo-ops, each also written
; with a leading dot:
;
;   ORG e        the address of what follows
;   L EQU e      L stands for e; also L = e
;   L SET e      the same, and L may be set again; also L := e
;   DB e,...     bytes; a quoted string is its bytes.  Also BYTE, DC.B, FCB
;   DW e,...     words, low byte first; a string is its bytes, made even.
;                Also WORD, DC.W, FDB
;   DS e         e bytes skipped, none written.  Also RMB, BLKB
;   END          the end: what follows is not read
;
; asmx-assemble answers (CHUNKS SYMBOLS ERRORS).  A chunk is (ADDRESS
; BYTE ...), the bytes written at consecutive addresses, in the order the
; source writes them.  SYMBOLS is ((NAME . VALUE) ...) sorted by name, the
; names in upper case.  An error is (LINE . MESSAGE); a line with one
; writes what it can, its unknown values as 0.

(module asm/asmx)
(import x/type/list)
(import x/type/str)
(import x/type/dict)
(import lib-asm/opcodes opcode-rows opcode-cpus opcode-find opcode-encode opcode-spelling)
(import asm/source source-lines line-number line-label line-op line-operands token-tag token-text token-op?)
(import asm/expr expr-value text-bytes)

(def %cpus
  '(("Z80" z80 zilog) ("8080" i8080 intel) ("8085" i8085 intel)))

(def %zilog-words
  (list "A" "B" "C" "D" "E" "H" "L" "I" "R" "AF" "AF'" "BC" "DE" "HL" "SP" "IX" "IY"
        "NZ" "Z" "NC" "PO" "PE" "P" "M"))
(def %zilog-indirect (list "BC" "DE" "HL" "SP" "C" "IX" "IY"))
(def %intel-words (list "A" "B" "C" "D" "E" "H" "L" "M" "SP" "PSW"))

(def %member? (fn (_ s l) (List any? (fn (_ x) (str=? x s)) l)))

; --- the state of one assembly ---
;
; A state is (PASS PC SYMBOLS SETS CHUNKS ERRORS LINE), each but SYMBOLS
; and SETS (Dicts) a cell.  CHUNKS holds the chunks so far, newest first,
; each with its bytes newest first.

(def %state
  (fn (_ pass symbols sets)
    (list pass (pair 0 ()) symbols sets (pair () ()) (pair () ()) (pair 0 ()))))

(def %pass (fn (_ st) (first st)))
(def %pc (fn (_ st) (first (st 1))))
(def %pc! (fn (_ st v) (%set-first! (st 1) v)))
(def %symbols (fn (_ st) (st 2)))
(def %sets (fn (_ st) (st 3)))

(def %error!
  (fn (_ st message)
    (when (= (%pass st) 2)
      (%set-first! (st 5) (pair (pair (first (st 6)) message) (first (st 5)))))))

(def %emit!
  (fn (_ st bytes)
    (when (and (= (%pass st) 2) (pair? bytes))
      (let ((cs (first (st 4))) (pc (%pc st)) (end (+ (%pc st) (List length bytes))))
        (%set-first! (st 4)
          (if (and (pair? cs) (= (first (first cs)) pc))
            (pair (pair end (List append (List reverse bytes) (rest (first cs)))) (rest cs))
            (pair (pair end (List reverse bytes)) cs)))))
    (%pc! st (+ (%pc st) (List length bytes)))))

; Chunks record the address after their last byte while assembling.
(def %chunks
  (fn (_ st)
    (List reverse
      (List map (fn (_ c) (let ((bytes (List reverse (rest c))))
                            (pair (- (first c) (List length bytes)) bytes)))
                (first (st 4))))))

; --- names ---

(def %env
  (fn (_ st)
    (fn (_ name)
      (let ((k (Str8 upcase name)))
        (match ((or (str=? k "$") (str=? k ".")) (%pc st))
               (((%symbols st) has? k) ((%symbols st) get k))
               (#t (do (%error! st (Str8 append "Symbol '" k "' undefined")) ())))))))

; The value of TOKENS: 0 for one not known, an error recorded.
(def %value
  (fn (_ st ts)
    (let ((v (guard (e (do (%error! st e) 0)) (expr-value ts (%env st)))))
      (if (null? v) 0 v))))

; The value, or nil while it is not known.  Pass 1 asks this of EQU.
(def %value-or-nil
  (fn (_ st ts) (guard (e (do (%error! st e) ())) (expr-value ts (%env st)))))

; SETS maps a SET name to #t and any other name to the line that first
; defined it: a later line naming it again is an error and leaves the value.
(def %define!
  (fn (_ st name v set?)
    (let ((k (Str8 upcase name)) (syms (%symbols st)) (sets (%sets st)) (line (first (st 6))))
      (match (set? (do (sets set! k #t) (syms set! k v)))
             ((not (sets has? k)) (do (sets set! k line) (syms set! k v)))
             ((eq? (sets get k) #t) (syms set! k v))
             ((= (sets get k) line) (syms set! k v))
             ((= (%pass st) 1)
              (%set-first! (st 5) (pair (pair line (Str8 append "Symbol '" k "' multiply defined")) (first (st 5)))))
             (#t ())))))

; --- pseudo-ops ---

(def %word (fn (_ op) (if (and (> (Str8 length op) 1) (str=? (Str8 sub 0 1 op) ".")) (Str8 sub 1 (- (Str8 length op) 1) op) op)))

; An item of quoted text alone: one string, or strings written end to end,
; "q""r", which is one string holding its quote.
(def %quoted?
  (fn (_ item)
    (and (pair? item)
         (let ((tag (token-tag (first item))))
           (and (or (eq? tag 'str) (eq? tag 'chr))
                (List all? (fn (_ t) (eq? (token-tag t) tag)) item))))))

(def %quoted-bytes
  (fn (_ item)
    (let ((q (if (eq? (token-tag (first item)) 'str) 34 39)))
      (List fold (fn (_ acc t) (List append acc (pair q (text-bytes (token-text t)))))
                 (text-bytes (token-text (first item)))
                 (rest item)))))

(def %data
  (fn (_ st items size)
    (List flat-map
      (fn (_ item)
        (if (%quoted? item)
          (let ((bs (%quoted-bytes item)))
            (if (and (= size 2) (= (% (List length bs) 2) 1)) (List append bs (list 0)) bs))
          (let ((v (%value st item)))
            (if (= size 1) (list (& v 255)) (list (& v 255) (& (>> v 8) 255))))))
      items)))

(def %pseudo
  '(("ORG" . org) ("EQU" . equ) ("SET" . set) ("END" . end)
    ("DB" . db) ("BYTE" . db) ("DC.B" . db) ("FCB" . db)
    ("DW" . dw) ("WORD" . dw) ("DC.W" . dw) ("FDB" . dw)
    ("DS" . ds) ("RMB" . ds) ("BLKB" . ds)))

(def %pseudo-of
  (fn (_ op) (let ((hit (List find (fn (_ p) (str=? (first p) (%word op))) %pseudo))) (if (null? hit) () (rest hit)))))

(def %label-here!
  (fn (_ st l) (unless (null? (line-label l)) (%define! st (line-label l) (%pc st) #f))))

(def %first-operand
  (fn (_ st l) (if (null? (line-operands l)) (do (%error! st "Missing operand") ()) (first (line-operands l)))))

; Answers #f at END.
(def %pseudo!
  (fn (_ st kind l)
    (match ((eq? kind 'end) #f)
           ((eq? kind 'org)
            (do (%pc! st (%value st (%first-operand st l))) (%label-here! st l) #t))
           ((or (eq? kind 'equ) (eq? kind 'set))
            (do (if (null? (line-label l)) (%error! st "Missing label")
                  (let ((v (%value-or-nil st (%first-operand st l))))
                    (%define! st (line-label l) (if (null? v) 0 v) (eq? kind 'set))))
                #t))
           ((eq? kind 'ds)
            (do (%label-here! st l)
                (%pc! st (+ (%pc st) (%value st (%first-operand st l))))
                #t))
           (#t (do (%label-here! st l)
                   (%emit! st (%data st (line-operands l) (if (eq? kind 'db) 1 2)))
                   #t)))))

; --- instructions ---

(def %paren-inner
  (fn (_ ts)
    (if (and (pair? ts) (token-op? (first ts) "(") (token-op? (List reduce (fn (_ a b) b) ts) ")"))
      (let ((inner (List take (- (List length ts) 2) (rest ts))))
        ; the ( at the front must be the one the last ) closes
        (if ((fn (self xs depth)
               (match ((null? xs) #t)
                      ((token-op? (first xs) "(") (self (rest xs) (+ depth 1)))
                      ((token-op? (first xs) ")") (if (= depth 0) #f (self (rest xs) (- depth 1))))
                      (#t (self (rest xs) depth))))
             inner 0)
          inner ()))
      ())))

(def %name-word
  (fn (_ ts words)
    (if (and (pair? ts) (null? (rest ts)) (eq? (token-tag (first ts)) 'name))
      (let ((w (Str8 upcase (token-text (first ts))))) (if (%member? w words) w ()))
      ())))

; An operand as (PART VALUE-TOKENS): PART how the table spells it, the
; tokens nil where it carries no value.
(def %zilog-operand
  (fn (_ ts)
    (let ((w (%name-word ts %zilog-words)) (inner (%paren-inner ts)))
      (match ((not (null? w)) (list w ()))
             ((null? inner) (list "#" ts))
             ((not (null? (%name-word inner %zilog-indirect))) (list (Str8 append "(" (%name-word inner %zilog-indirect) ")") ()))
             ((and (not (null? (%name-word (list (first inner)) (list "IX" "IY"))))
                   (pair? (rest inner))
                   (or (token-op? (first (rest inner)) "+") (token-op? (first (rest inner)) "-")))
              (list (Str8 append "(" (Str8 upcase (token-text (first inner))) "#)") (rest inner)))
             (#t (list "(#)" inner))))))

(def %intel-operand
  (fn (_ ts) (let ((w (%name-word ts %intel-words))) (if (null? w) (list "#" ts) (list w ())))))

(def %key
  (fn (_ op parts) (if (null? parts) op (Str8 append op " " (Str join "," parts)))))

; Each expression slot of a spelling, in order: a symbol naming its kind.
(def %slots
  (fn (_ spelling)
    (List flat-map
      (fn (_ o) (match ((str? o) ()) ((symbol? o) (list o)) ((str? (first o)) (list (first (rest o)))) (#t (list (first o)))))
      (rest spelling))))

(def %relative
  (fn (_ st slots values end)
    (List map
      (fn (_ sv)
        (if (eq? (first sv) 'e)
          (let ((d (- (rest sv) end)))
            (when (or (< d -128) (> d 127)) (%error! st "Short branch out of range"))
            d)
          (rest sv)))
      (List zip slots values))))

; (IX) is (IX+0) where the table has no (IX) of its own, as in LD A,(IX).
(def %index-zero
  (fn (_ o)
    (match ((str=? (first o) "(IX)") (list "(IX#)" (list (list 'op "+") (list 'num "0"))))
           ((str=? (first o) "(IY)") (list "(IY#)" (list (list 'op "+") (list 'num "0"))))
           (#t o))))

(def %operands
  (fn (_ cpu syntax op items)
    (if (eq? syntax 'intel) (List map %intel-operand items)
      (let ((ops (List map %zilog-operand items)))
        (if (null? (opcode-find syntax cpu (%key op (List map first ops))))
          (List map %index-zero ops)
          ops)))))

(def %illegal (fn (_ op) (Str8 append "Illegal opcode '" op "'")))

; Whether CPU has an instruction spelt OP in SYNTAX; asked only of a line
; no row matches.
(def %mnemonic?
  (fn (_ cpu syntax op)
    (List any? (fn (_ row)
                 (let ((s (opcode-spelling syntax row)))
                   (and (pair? s) (str=? (first s) op) (List any? (fn (_ c) (eq? c cpu)) (opcode-cpus row)))))
               (opcode-rows))))

(def %instruction!
  (fn (_ st cpu syntax l)
    (%label-here! st l)
    (let ((ops (%operands cpu syntax (line-op l) (line-operands l))))
      (let ((row (opcode-find syntax cpu (%key (line-op l) (List map first ops)))))
        (if (null? row)
          (%error! st (if (%mnemonic? cpu syntax (line-op l)) "Illegal operand" (%illegal (line-op l))))
          (let ((values (List map (fn (_ o) (%value st (first (rest o))))
                                  (List filter (fn (_ o) (pair? (first (rest o)))) ops)))
                (slots (%slots (opcode-spelling syntax row))))
            (let ((size (List length (opcode-encode syntax row (List map (fn (_ v) 0) values)))))
              (%emit! st (guard (e (do (%error! st e) ()))
                           (opcode-encode syntax row (%relative st slots values (+ (%pc st) size))))))))))))

; --- the passes ---

(def %line!
  (fn (_ st cpu syntax l)
    (%set-first! (st 6) (line-number l))
    (let ((op (line-op l)))
      (match ((and (null? op) (pair? (line-operands l)))
              (do (%label-here! st l)
                  (%error! st (%illegal (token-text (first (first (line-operands l))))))
                  #t))
             ((null? op) (do (%label-here! st l) #t))
             ((not (null? (%pseudo-of op))) (%pseudo! st (%pseudo-of op) l))
             (#t (do (%instruction! st cpu syntax l) #t))))))

(def %run
  (fn (self st cpu syntax lines)
    (when (and (pair? lines) (%line! st cpu syntax (first lines)))
      (self st cpu syntax (rest lines)))))

(def %sorted
  (fn (_ syms)
    (List map (fn (_ k) (pair k (syms get k)))
              (List sort (fn (_ a b) (Str8 <? a b)) (syms keys)))))

; Errors in line order, a line's own in the order found.
(def %by-line (fn (_ errors) (List sort-by first errors)))

; TEXT assembled for CPU: (CHUNKS SYMBOLS ERRORS).
(def asmx-assemble
  (fn (_ text cpu-name)
    (let ((cpu (List find (fn (_ c) (str=? (first c) (Str8 upcase cpu-name))) %cpus)))
      (when (null? cpu) (error (Str8 append "asmx: no processor " cpu-name)))
      (let ((lines (source-lines text)) (symbols (Dict make)) (sets (Dict make)))
        (let ((one (%state 1 symbols sets)))
          (%run one (cpu 1) (cpu 2) lines)
          (let ((two (%state 2 symbols sets)))
            (%run two (cpu 1) (cpu 2) lines)
            (list (%chunks two)
                  (%sorted symbols)
                  (%by-line (List append (List reverse (first (one 5))) (List reverse (first (two 5))))))))))))

(provide asm/asmx asmx-assemble)
