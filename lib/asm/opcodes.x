; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## lib/asm/opcodes.x -- the family's instructions, one table
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; Every instruction of the 8080, the 8085 and the Z80, each written once
; with its Zilog spelling, its Intel spelling and its bytes.  The assembler
; finds a row by what a source line spells; the disassembler finds one by
; its bytes.  A dialect chooses a spelling and a processor and adds nothing
; here.
;
; A row is (CPUS ZILOG INTEL BYTES).
;
; CPUS    the processors that have it, of i8080, i8085 and z80.
; ZILOG   (MNEMONIC OPERAND...), or () where Zilog has no spelling.
; INTEL   the same in Intel's spelling, or ().
; BYTES   what is emitted, in order.
;
; An operand is one of
;   "B"          a word of the language: a register, a condition, "(HL)"
;   n nn e       an expression: a byte, a word, a relative jump's distance
;   b t v im     an expression that lands inside an opcode byte: a bit
;                number, a restart's address (Zilog), a restart's number
;                (Intel), an interrupt mode
;   (n) (nn)     an expression in parentheses: a port, an address
;   ("IX" d)     an index register and a distance
;
; A byte is one of
;   0x3e             itself
;   n d e            the operand of that name, one byte
;   nn               the operand of that name, low byte first
;   (BASE op SHIFT)  BASE with the b, t, v or im operand shifted into it
;
; The table below is written with classes: a row naming r stands for one
; row per register, and one naming r and r2 for every pairing.  A class
; member is (ZILOG INTEL CODE); in BYTES a bare class name is the member's
; code and (BASE CLASS SHIFT ...) is BASE with each code shifted in.  In an
; operand (i d) is the index register with a distance and (i) the register
; in parentheses.  Two rows may spell alike (LD HL,(nn) is 2a and ed 6b):
; the first in the table is the one the assembler uses.

(module asm/opcodes)
(import x/type/list)
(import x/type/str)
(import x/type/dict)

(def %classes
  '((r  (("B" "B" 0) ("C" "C" 1) ("D" "D" 2) ("E" "E" 3) ("H" "H" 4) ("L" "L" 5) ("A" "A" 7)))
    (r2 (("B" "B" 0) ("C" "C" 1) ("D" "D" 2) ("E" "E" 3) ("H" "H" 4) ("L" "L" 5) ("A" "A" 7)))
    (q  (("B" "B" 0) ("C" "C" 1) ("D" "D" 2) ("E" "E" 3) ("H" "H" 4) ("L" "L" 5) ("(HL)" "M" 6) ("A" "A" 7)))
    (dd (("BC" "B" 0) ("DE" "D" 1) ("HL" "H" 2) ("SP" "SP" 3)))
    (qq (("BC" "B" 0) ("DE" "D" 1) ("HL" "H" 2) ("AF" "PSW" 3)))
    (cc (("NZ" "NZ" 0) ("Z" "Z" 1) ("NC" "NC" 2) ("C" "C" 3) ("PO" "PO" 4) ("PE" "PE" 5) ("P" "P" 6) ("M" "M" 7)))
    (i  (("IX" () 0xdd) ("IY" () 0xfd)))))

(def %table
  '(; --- the 8080's, which all three have ---
    (all ("NOP") ("NOP") (0x00))
    (all ("LD" dd nn) ("LXI" dd nn) ((0x01 dd 4) nn))
    (all ("LD" "(BC)" "A") ("STAX" "B") (0x02))
    (all ("LD" "(DE)" "A") ("STAX" "D") (0x12))
    (all ("LD" "A" "(BC)") ("LDAX" "B") (0x0a))
    (all ("LD" "A" "(DE)") ("LDAX" "D") (0x1a))
    (all ("LD" (nn) "HL") ("SHLD" nn) (0x22 nn))
    (all ("LD" "HL" (nn)) ("LHLD" nn) (0x2a nn))
    (all ("LD" (nn) "A") ("STA" nn) (0x32 nn))
    (all ("LD" "A" (nn)) ("LDA" nn) (0x3a nn))
    (all ("INC" dd) ("INX" dd) ((0x03 dd 4)))
    (all ("DEC" dd) ("DCX" dd) ((0x0b dd 4)))
    (all ("ADD" "HL" dd) ("DAD" dd) ((0x09 dd 4)))
    (all ("INC" q) ("INR" q) ((0x04 q 3)))
    (all ("DEC" q) ("DCR" q) ((0x05 q 3)))
    (all ("LD" q n) ("MVI" q n) ((0x06 q 3) n))
    (all ("RLCA") ("RLC") (0x07))
    (all ("RRCA") ("RRC") (0x0f))
    (all ("RLA") ("RAL") (0x17))
    (all ("RRA") ("RAR") (0x1f))
    (all ("DAA") ("DAA") (0x27))
    (all ("CPL") ("CMA") (0x2f))
    (all ("SCF") ("STC") (0x37))
    (all ("CCF") ("CMC") (0x3f))
    (all ("HALT") ("HLT") (0x76))
    (all ("LD" r r2) ("MOV" r r2) ((0x40 r 3 r2 0)))
    (all ("LD" r "(HL)") ("MOV" r "M") ((0x46 r 3)))
    (all ("LD" "(HL)" r) ("MOV" "M" r) ((0x70 r 0)))
    (all ("ADD" "A" q) ("ADD" q) ((0x80 q 0)))
    (all ("ADC" "A" q) ("ADC" q) ((0x88 q 0)))
    (all ("SUB" q) ("SUB" q) ((0x90 q 0)))
    (all ("SBC" "A" q) ("SBB" q) ((0x98 q 0)))
    (all ("AND" q) ("ANA" q) ((0xa0 q 0)))
    (all ("XOR" q) ("XRA" q) ((0xa8 q 0)))
    (all ("OR" q) ("ORA" q) ((0xb0 q 0)))
    (all ("CP" q) ("CMP" q) ((0xb8 q 0)))
    (all ("ADD" "A" n) ("ADI" n) (0xc6 n))
    (all ("ADC" "A" n) ("ACI" n) (0xce n))
    (all ("SUB" n) ("SUI" n) (0xd6 n))
    (all ("SBC" "A" n) ("SBI" n) (0xde n))
    (all ("AND" n) ("ANI" n) (0xe6 n))
    (all ("XOR" n) ("XRI" n) (0xee n))
    (all ("OR" n) ("ORI" n) (0xf6 n))
    (all ("CP" n) ("CPI" n) (0xfe n))
    (all ("RET" cc) (("R" cc)) ((0xc0 cc 3)))
    (all ("POP" qq) ("POP" qq) ((0xc1 qq 4)))
    (all ("JP" cc nn) (("J" cc) nn) ((0xc2 cc 3) nn))
    (all ("JP" nn) ("JMP" nn) (0xc3 nn))
    (all ("CALL" cc nn) (("C" cc) nn) ((0xc4 cc 3) nn))
    (all ("PUSH" qq) ("PUSH" qq) ((0xc5 qq 4)))
    (all ("RST" t) ("RST" v) ((0xc7 op 3)))
    (all ("RET") ("RET") (0xc9))
    (all ("CALL" nn) ("CALL" nn) (0xcd nn))
    (all ("OUT" (n) "A") ("OUT" n) (0xd3 n))
    (all ("IN" "A" (n)) ("IN" n) (0xdb n))
    (all ("EX" "(SP)" "HL") ("XTHL") (0xe3))
    (all ("JP" "(HL)") ("PCHL") (0xe9))
    (all ("EX" "DE" "HL") ("XCHG") (0xeb))
    (all ("DI") ("DI") (0xf3))
    (all ("LD" "SP" "HL") ("SPHL") (0xf9))
    (all ("EI") ("EI") (0xfb))

    ; --- the 8085's two ---
    (i85 () ("RIM") (0x20))
    (i85 () ("SIM") (0x30))

    ; --- the Z80's own, unprefixed ---
    (z80 ("EX" "AF" "AF'") () (0x08))
    (z80 ("DJNZ" e) () (0x10 e))
    (z80 ("JR" e) () (0x18 e))
    (z80 ("JR" "NZ" e) () (0x20 e))
    (z80 ("JR" "Z" e) () (0x28 e))
    (z80 ("JR" "NC" e) () (0x30 e))
    (z80 ("JR" "C" e) () (0x38 e))
    (z80 ("EXX") () (0xd9))

    ; --- cb: rotates, shifts and bits ---
    (z80 ("RLC" q) () (0xcb (0x00 q 0)))
    (z80 ("RRC" q) () (0xcb (0x08 q 0)))
    (z80 ("RL" q) () (0xcb (0x10 q 0)))
    (z80 ("RR" q) () (0xcb (0x18 q 0)))
    (z80 ("SLA" q) () (0xcb (0x20 q 0)))
    (z80 ("SRA" q) () (0xcb (0x28 q 0)))
    (z80 ("SRL" q) () (0xcb (0x38 q 0)))
    (z80 ("BIT" b q) () (0xcb (0x40 op 3 q 0)))
    (z80 ("RES" b q) () (0xcb (0x80 op 3 q 0)))
    (z80 ("SET" b q) () (0xcb (0xc0 op 3 q 0)))

    ; --- ed ---
    (z80 ("IN" r "(C)") () (0xed (0x40 r 3)))
    (z80 ("OUT" "(C)" r) () (0xed (0x41 r 3)))
    (z80 ("SBC" "HL" dd) () (0xed (0x42 dd 4)))
    (z80 ("ADC" "HL" dd) () (0xed (0x4a dd 4)))
    (z80 ("LD" (nn) dd) () (0xed (0x43 dd 4) nn))
    (z80 ("LD" dd (nn)) () (0xed (0x4b dd 4) nn))
    (z80 ("NEG") () (0xed 0x44))
    (z80 ("RETN") () (0xed 0x45))
    (z80 ("IM" im) () (0xed (0x46 op 3)))
    (z80 ("LD" "I" "A") () (0xed 0x47))
    (z80 ("RETI") () (0xed 0x4d))
    (z80 ("LD" "R" "A") () (0xed 0x4f))
    (z80 ("LD" "A" "I") () (0xed 0x57))
    (z80 ("LD" "A" "R") () (0xed 0x5f))
    (z80 ("RRD") () (0xed 0x67))
    (z80 ("RLD") () (0xed 0x6f))
    (z80 ("LDI") () (0xed 0xa0))
    (z80 ("CPI") () (0xed 0xa1))
    (z80 ("INI") () (0xed 0xa2))
    (z80 ("OUTI") () (0xed 0xa3))
    (z80 ("LDD") () (0xed 0xa8))
    (z80 ("CPD") () (0xed 0xa9))
    (z80 ("IND") () (0xed 0xaa))
    (z80 ("OUTD") () (0xed 0xab))
    (z80 ("LDIR") () (0xed 0xb0))
    (z80 ("CPIR") () (0xed 0xb1))
    (z80 ("INIR") () (0xed 0xb2))
    (z80 ("OTIR") () (0xed 0xb3))
    (z80 ("LDDR") () (0xed 0xb8))
    (z80 ("CPDR") () (0xed 0xb9))
    (z80 ("INDR") () (0xed 0xba))
    (z80 ("OTDR") () (0xed 0xbb))

    ; --- dd and fd: the index registers ---
    (z80 ("ADD" i "BC") () (i 0x09))
    (z80 ("ADD" i "DE") () (i 0x19))
    (z80 ("ADD" i i) () (i 0x29))
    (z80 ("ADD" i "SP") () (i 0x39))
    (z80 ("LD" i nn) () (i 0x21 nn))
    (z80 ("LD" (nn) i) () (i 0x22 nn))
    (z80 ("LD" i (nn)) () (i 0x2a nn))
    (z80 ("INC" i) () (i 0x23))
    (z80 ("DEC" i) () (i 0x2b))
    (z80 ("INC" (i d)) () (i 0x34 d))
    (z80 ("DEC" (i d)) () (i 0x35 d))
    (z80 ("LD" (i d) n) () (i 0x36 d n))
    (z80 ("LD" r (i d)) () (i (0x46 r 3) d))
    (z80 ("LD" (i d) r) () (i (0x70 r 0) d))
    (z80 ("ADD" "A" (i d)) () (i 0x86 d))
    (z80 ("ADC" "A" (i d)) () (i 0x8e d))
    (z80 ("SUB" (i d)) () (i 0x96 d))
    (z80 ("SBC" "A" (i d)) () (i 0x9e d))
    (z80 ("AND" (i d)) () (i 0xa6 d))
    (z80 ("XOR" (i d)) () (i 0xae d))
    (z80 ("OR" (i d)) () (i 0xb6 d))
    (z80 ("CP" (i d)) () (i 0xbe d))
    (z80 ("POP" i) () (i 0xe1))
    (z80 ("EX" "(SP)" i) () (i 0xe3))
    (z80 ("PUSH" i) () (i 0xe5))
    (z80 ("JP" (i)) () (i 0xe9))
    (z80 ("LD" "SP" i) () (i 0xf9))
    (z80 ("RLC" (i d)) () (i 0xcb d 0x06))
    (z80 ("RRC" (i d)) () (i 0xcb d 0x0e))
    (z80 ("RL" (i d)) () (i 0xcb d 0x16))
    (z80 ("RR" (i d)) () (i 0xcb d 0x1e))
    (z80 ("SLA" (i d)) () (i 0xcb d 0x26))
    (z80 ("SRA" (i d)) () (i 0xcb d 0x2e))
    (z80 ("SRL" (i d)) () (i 0xcb d 0x3e))
    (z80 ("BIT" b (i d)) () (i 0xcb d (0x46 op 3)))
    (z80 ("RES" b (i d)) () (i 0xcb d (0x86 op 3)))
    (z80 ("SET" b (i d)) () (i 0xcb d (0xc6 op 3)))))

; --- From the table as written to rows ---

(def %class
  (fn (self name l)
    (match ((null? l) ())
           ((eq? (first (first l)) name) (first (rest (first l))))
           (#t (self name (rest l))))))

; The first class name anywhere in a row, or ().
(def %class-in
  (fn (self tree)
    (match ((symbol? tree) (if (null? (%class tree %classes)) () tree))
           ((pair? tree) (let ((hit (self (first tree)))) (if (null? hit) (self (rest tree)) hit)))
           (#t ()))))

(def %subst
  (fn (self name value tree)
    (match ((eq? tree name) value)
           ((pair? tree) (pair (self name value (first tree)) (self name value (rest tree))))
           (#t tree))))

; BASE with every field that is now a number shifted in.  A field still
; named (op) stays for the assembler.
(def %byte-fold
  (fn (self base fields kept)
    (match ((null? fields) (if (null? kept) base (pair base kept)))
           ((number? (first fields))
            (self (| base (<< (first fields) (first (rest fields)))) (rest (rest fields)) kept))
           (#t (self base (rest (rest fields)) (list (first fields) (first (rest fields))))))))

(def %byte (fn (_ b) (if (pair? b) (%byte-fold (first b) (rest b) ()) b)))

; ("IX") is the register in parentheses.
(def %operand
  (fn (_ o)
    (if (and (pair? o) (null? (rest o)) (str? (first o)))
      (Str8 append "(" (first o) ")")
      o)))

(def %spelling
  (fn (_ s)
    (if (null? s) ()
      (pair (if (str? (first s)) (first s) (Str join "" (first s)))
            (List map %operand (rest s))))))

(def %cpus
  (fn (_ tag)
    (match ((eq? tag 'all) '(i8080 i8085 z80))
           ((eq? tag 'i85) '(i8085))
           (#t '(z80)))))

(def %finish
  (fn (_ row)
    (list (%cpus (first row))
          (%spelling (row 1))
          (%spelling (row 2))
          (List map %byte (row 3)))))

(def %bind
  (fn (_ name member row)
    (list (first row)
          (%subst name (first member) (row 1))
          (%subst name (member 1) (row 2))
          (%subst name (member 2) (row 3)))))

(def %expand
  (fn (self row)
    (let ((name (%class-in (rest row))))
      (if (null? name) (list (%finish row))
        (List flat-map (fn (_ member) (self (%bind name member row))) (%class name %classes))))))

(def %rows (List flat-map %expand %table))

; --- A row's parts ---

(def opcode-rows (fn (_) %rows))
(def opcode-cpus (fn (_ row) (first row)))
(def opcode-spelling (fn (_ syntax row) (if (eq? syntax 'intel) (row 2) (row 1))))
(def opcode-bytes (fn (_ row) (row 3)))

; --- Finding a row by what a line spells ---

; A spelling with each expression left out: "LD A,(#)", "BIT #,(IX#)".
(def %key-part
  (fn (_ o)
    (match ((str? o) o)
           ((symbol? o) "#")
           ((str? (first o)) (Str8 append "(" (first o) "#)"))
           (#t "(#)"))))

(def opcode-key
  (fn (_ spelling)
    (if (null? (rest spelling)) (first spelling)
      (Str8 append (first spelling) " " (Str join "," (List map %key-part (rest spelling)))))))

(def %index
  (fn (_ syntax)
    (let ((d (Dict make)))
      (List for-each
        (fn (_ row)
          (let ((s (opcode-spelling syntax row)))
            (unless (null? s)
              (let ((k (opcode-key s))) (d set! k (pair row (d get-or () k)))))))
        (List reverse %rows))
      d)))

(def %zilog (%index 'zilog))
(def %intel (%index 'intel))

; The row CPU has under KEY in SYNTAX (zilog or intel), or ().
(def opcode-find
  (fn (_ syntax cpu key)
    (List find (fn (_ row) (List includes? cpu (opcode-cpus row)))
               ((if (eq? syntax 'intel) %intel %zilog) get-or () key))))

; --- A row's bytes, given its expressions' values ---

(def %slot
  (fn (_ o)
    (match ((str? o) ())
           ((symbol? o) o)
           ((str? (first o)) (first (rest o)))
           (#t (first o)))))

; What an in-opcode operand puts in its three bits.
(def %field
  (fn (_ kind v)
    (match ((eq? kind 't)
            (if (and (= (& v 7) 0) (>= v 0) (<= v 56)) (>> v 3) (error "RST: not a restart address")))
           ((eq? kind 'im)
            (match ((= v 0) 0) ((= v 1) 2) ((= v 2) 3) (#t (error "IM: not an interrupt mode"))))
           (#t (if (and (>= v 0) (<= v 7)) v (error "not a number from 0 to 7"))))))

(def %in-opcode? (fn (_ kind) (List includes? kind '(b t v im))))

; ((NAME . VALUE) ...) for a spelling's expressions, in the order written.
(def %values
  (fn (self operands values)
    (if (null? operands) ()
      (let ((name (%slot (first operands))))
        (match ((null? name) (self (rest operands) values))
               ((null? values) (error "opcode-encode: too few values"))
               ((%in-opcode? name)
                (pair (pair 'op (%field name (first values))) (self (rest operands) (rest values))))
               (#t (pair (pair name (first values)) (self (rest operands) (rest values)))))))))

(def %value
  (fn (self name env)
    (match ((null? env) (error "opcode-encode: a byte names no operand"))
           ((eq? (first (first env)) name) (rest (first env)))
           (#t (self name (rest env))))))

(def %emit
  (fn (_ item env)
    (match ((number? item) (list item))
           ((eq? item 'nn) (let ((v (%value 'nn env))) (list (& v 255) (& (>> v 8) 255))))
           ((symbol? item) (list (& (%value item env) 255)))
           (#t (list (| (first item) (<< (%value 'op env) (item 2))))))))

; ROW's bytes as a list.  VALUES are its expressions' values in the order
; SYNTAX writes them; e is the distance itself, which the caller works out.
; A byte or a word is cut to its size here: whether a value fits is the
; dialect's to say.
(def opcode-encode
  (fn (_ syntax row values)
    (let ((env (%values (rest (opcode-spelling syntax row)) values)))
      (List flat-map (fn (_ item) (%emit item env)) (opcode-bytes row)))))

(provide asm/opcodes opcode-rows opcode-cpus opcode-spelling opcode-bytes opcode-key opcode-find opcode-encode)
