; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## lib/asm/syntax.x -- the assembly highlighting grammar
;
; @description The grammar x/tool/syntax colours 8080, 8085 and Z80
;   assembly with: labels, mnemonics, directives, registers, numbers,
;   strings and comments.
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; bundle.xon's (grammar asm ...) form names this module, and x/tool/syntax
; imports it the first time a file needs the grammar, in whatever process
; is colouring.  So it imports x-lang libraries and asm/source only, never
; the dialect or the instruction table: its mnemonics are written here, and
; the suite holds them to the table's.
;
; A token is a line, read by asm/source as the assembler reads it.  A name
; in the first column is a label, a name.  The next word is the line's
; operation: a mnemonic of the Zilog or the Intel spelling or one of
; ASMX's directives (ORG, EQU, DB, MACRO, IF...), a leading . allowed, is
; a keyword; any other (a macro's name) is plain.  After a mnemonic, a
; register or a condition (A, HL, IX, AF', NZ, PSW...) is a class.  $ and
; . for the location are constants, LOW and HIGH operators.  A word is
; known in upper or lower case, as all upper or all lower: Ld is plain.
; A number is a number, but a %101's % an operator, as asm/source reads it;
; a "string" is a string and a 'c' character a character.  A bracket, a comma and a label's colon are punctuation,
; every other operator an operator, and a macro's \1 or \? an escape.  A
; comment runs from ; to the line's end.
;
; Every line is read alone and starts outside anything else, so every
; line is a sync point.

(module asm/syntax)
(import x/type/list)
(import x/type/str)
(import x/type/dict)
(import x/reader/lexer)
(import x/tool/syntax)
(import x/core/doors int+ int- str-byte-len)
(import asm/source source-tokens token-tag token-text)

; The Z80's mnemonics in Zilog's spelling
(def asm-syntax-zilog
  (list "ADC" "ADD" "AND" "BIT" "CALL" "CCF" "CP" "CPD" "CPDR" "CPI" "CPIR"
        "CPL" "DAA" "DEC" "DI" "DJNZ" "EI" "EX" "EXX" "HALT" "IM" "IN" "INC"
        "IND" "INDR" "INI" "INIR" "JP" "JR" "LD" "LDD" "LDDR" "LDI" "LDIR"
        "NEG" "NOP" "OR" "OTDR" "OTIR" "OUT" "OUTD" "OUTI" "POP" "PUSH" "RES"
        "RET" "RETI" "RETN" "RL" "RLA" "RLC" "RLCA" "RLD" "RR" "RRA" "RRC"
        "RRCA" "RRD" "RST" "SBC" "SCF" "SET" "SLA" "SRA" "SRL" "SUB" "XOR"))

; The 8080's and the 8085's mnemonics in Intel's spelling
(def asm-syntax-intel
  (list "ACI" "ADC" "ADD" "ADI" "ANA" "ANI" "CALL" "CC" "CM" "CMA" "CMC"
        "CMP" "CNC" "CNZ" "CP" "CPE" "CPI" "CPO" "CZ" "DAA" "DAD" "DCR" "DCX"
        "DI" "EI" "HLT" "IN" "INR" "INX" "JC" "JM" "JMP" "JNC" "JNZ" "JP"
        "JPE" "JPO" "JZ" "LDA" "LDAX" "LHLD" "LXI" "MOV" "MVI" "NOP" "ORA"
        "ORI" "OUT" "PCHL" "POP" "PUSH" "RAL" "RAR" "RC" "RET" "RIM" "RLC"
        "RM" "RNC" "RNZ" "RP" "RPE" "RPO" "RRC" "RST" "RZ" "SBB" "SBI" "SHLD"
        "SIM" "SPHL" "STA" "STAX" "STC" "SUB" "SUI" "XCHG" "XRA" "XRI" "XTHL"))

; ASMX's directives, as asm/asmx reads them
(def asm-syntax-directives
  (list "ORG" "EQU" "SET" "END" "DB" "BYTE" "DC.B" "FCB" "DW" "WORD" "DC.W"
        "FDB" "DS" "RMB" "BLKB" "MACRO" "ENDM" "IF" "ELSIF" "ELSE" "ENDIF"
        "ERROR" "INCLUDE"))

; The registers and the conditions of both spellings
(def asm-syntax-registers
  (list "A" "B" "C" "D" "E" "H" "L" "I" "R" "AF" "AF'" "BC" "DE" "HL" "SP"
        "IX" "IY" "NZ" "Z" "NC" "PO" "PE" "P" "M" "PSW"))

; A Dict of each word of LISTS, in upper and in lower case, to its kind:
; LISTS is ((KIND WORD ...) ...), a later kind over an earlier.
(def %asx-dict
  (fn (_ lists)
    (let ((d (Dict make)))
      (List for-each
        (fn (_ l)
          (List for-each (fn (_ w) (d set! w (first l)) (d set! (Str8 downcase w) (first l))) (rest l)))
        lists)
      d)))

(def %asx-operations
  (%asx-dict (list (pair (lit directive) asm-syntax-directives)
                   (pair (lit mnemonic) asm-syntax-intel)
                   (pair (lit mnemonic) asm-syntax-zilog))))

(def %asx-operands
  (%asx-dict (list (pair (lit register) asm-syntax-registers)
                   (list (lit operator) "LOW" "HIGH")
                   (list (lit location) "$" "."))))

(def %asx-line-bytes (list (pair 0 9) (pair 11 255) (pair -128 -1)))

(def %asx-rules
  (fn (_)
    (list (Lexer table (lit nl) (list "\n"))
          (Lexer run (lit line) %asx-line-bytes %asx-line-bytes)
          (Lexer any (lit other)))))

; An operation's kind, its leading . left out: mnemonic, directive, else ().
(def %asx-operation
  (fn (_ text)
    (let ((k (%asx-operations get-or () text)))
      (if (if (null? k) (if (> (str-byte-len text) 1) (Str8 =? (Str8 sub 0 1 text) ".") #f) #f)
        (%asx-operations get-or () (Str8 sub 1 (int- (str-byte-len text) 1) text))
        k))))

; An operand name's class on a line whose operation is OP.
(def %asx-operand
  (fn (_ text op)
    (let ((k (%asx-operands get-or () text)))
      (match ((eq? k (lit location)) (lit constant))
             ((eq? k (lit operator)) (lit operator))
             ((if (eq? k (lit register)) (eq? op (lit mnemonic)) #f) (lit class))
             (#t ())))))

(def %asx-op-class
  (fn (_ text)
    (if (List includes? text (list "(" ")" "[" "]" "," ":")) (lit punct) (lit operator))))

(def %asx-piece (fn (_ o n cls acc) (if (null? cls) acc (pair (list o n cls) acc))))

; Whether TS starts with a macro parameter: a \ and a digit or a ?.
(def %asx-param?
  (fn (_ ts)
    (if (if (eq? (token-tag (first ts)) (lit bad)) (Str8 =? (token-text (first ts)) "\\") #f)
      (if (pair? (rest ts))
        (let ((t (first (rest ts))))
          (if (eq? (token-tag t) (lit num)) #t
            (if (eq? (token-tag t) (lit bad)) (Str8 =? (token-text t) "?") #f)))
        #f)
      #f)))

; The pieces of tokens TS from offset O, onto ACC in reverse.  OP is the
; line's operation so far: () before it, else its kind, or other.
(def %asx-walk
  (fn (self ts o op acc)
    (if (null? ts) acc
      (let ((tag (token-tag (first ts))) (text (token-text (first ts))))
        (let ((n (str-byte-len text)))
          (let ((next (int+ o n)))
            (match ((eq? tag (lit comment)) (self (rest ts) next op (%asx-piece o n (lit comment) acc)))
                   ((eq? tag (lit str)) (self (rest ts) next op (%asx-piece o n (lit string) acc)))
                   ((eq? tag (lit chr)) (self (rest ts) next op (%asx-piece o n (lit char) acc)))
                   ((eq? tag (lit num)) (self (rest ts) next op (%asx-piece o n (lit number) acc)))
                   ((if (eq? tag (lit name)) (= o 0) #f) (self (rest ts) next op (%asx-piece o n (lit name) acc)))
                   ((if (eq? tag (lit name)) (null? op) #f)
                     (let ((k (%asx-operation text)))
                       (self (rest ts) next (if (null? k) (lit other) k)
                             (%asx-piece o n (if (null? k) () (lit keyword)) acc))))
                   ((eq? tag (lit name)) (self (rest ts) next op (%asx-piece o n (%asx-operand text op) acc)))
                   ((eq? tag (lit op))
                     (self (rest ts) next
                           (if (if (null? op) (List includes? text (list "=" ":=")) #f) (lit directive) op)
                           (%asx-piece o n (%asx-op-class text) acc)))
                   ((%asx-param? ts)
                     (let ((m (int+ 1 (str-byte-len (token-text (first (rest ts)))))))
                       (self (rest (rest ts)) (int+ o m) op (%asx-piece o m (lit escape) acc))))
                   (#t (self (rest ts) next op acc)))))))))

(def %asx-line
  (fn (_ t) (List reverse (%asx-walk (source-tokens t) 0 () ()))))

(Syntax register!
  (let ((g (Syntax make (lit asm) (%asx-rules) (list (pair (lit line) %asx-line)))))
    (g sync (fn (_ _ _) #t))
    (g files (list ".asm" ".ASM" ".z80" ".Z80" ".a80" ".A80" ".mac" ".MAC"))
    g))

(provide asm/syntax asm-syntax-zilog asm-syntax-intel asm-syntax-directives asm-syntax-registers)
