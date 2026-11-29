; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## lib/asm/source.x -- a source text as lines of tokens
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; One read of the whole text with a Lexer, then the tokens cut at each
; newline.  A token is (TAG TEXT): name, num, str (double-quoted), chr
; (single-quoted), op, blank, or bad for a byte no rule reads.  A comment
; runs from ; to the end of its line and is dropped.  AF' is one name.
;
; A line is (NUMBER LABEL OP OPERANDS).  LABEL is the name in the first
; column, a following : dropped; OP the next word, upper case, with = read
; as EQU and := as SET; OPERANDS the tokens after it with blanks dropped,
; cut at each comma outside parentheses and brackets.  A line with no word
; to be its OP keeps its tokens as OPERANDS, for the dialect to refuse.

(module asm/source)
(import x/type/list)
(import x/type/str)
(import x/reader/lexer)

(def %name-first (list (pair 65 90) (pair 97 122) "_@.$"))
(def %name-rest (list (pair 65 90) (pair 97 122) (pair 48 57) "_@.$"))
(def %alnum (list (pair 65 90) (pair 97 122) (pair 48 57)))

(def %ops
  (list "<<" ">>" "<=" ">=" "==" "!=" "&&" "||" ":="
        "+" "-" "*" "/" "%" "&" "|" "^" "~" "!" "<" ">" "=" "(" ")" "[" "]" "," ":" "#"))

(def %lexer
  (Lexer make
    (list (Lexer until () ";" "\n" 'to-end)
          (Lexer table 'nl (list "\n"))
          (Lexer skip "\r")
          (Lexer quoted 'str 34 34 92)
          (Lexer quoted 'chr 39 39 92)
          (Lexer run 'blank " \t" " \t")
          (Lexer table 'name (list "AF'" "af'" "Af'" "aF'"))
          (Lexer run 'name %name-first %name-rest)
          (Lexer run 'num (list (pair 48 57)) %alnum)
          (Lexer table 'op %ops)
          (Lexer any 'bad))))

(def token-tag (fn (_ t) (first t)))
(def token-text (fn (_ t) (first (rest t))))
(def token-op? (fn (_ t text) (and (eq? (first t) 'op) (str=? (token-text t) text))))

(def %blank? (fn (_ t) (eq? (first t) 'blank)))

; The tokens of each line, newest line first while reading.
(def %cut
  (fn (self ts line lines)
    (match ((null? ts) (List reverse (pair (List reverse line) lines)))
           ((eq? (first (first ts)) 'nl) (self (rest ts) () (pair (List reverse line) lines)))
           (#t (self (rest ts) (pair (first ts) line) lines)))))

(def %drop-blanks (fn (self ts) (if (and (pair? ts) (%blank? (first ts))) (self (rest ts)) ts)))

; Operand tokens cut at each comma at depth 0.
(def %split
  (fn (self ts depth item items)
    (match ((null? ts) (if (and (null? item) (null? items)) () (List reverse (pair (List reverse item) items))))
           ((or (token-op? (first ts) "(") (token-op? (first ts) "["))
            (self (rest ts) (+ depth 1) (pair (first ts) item) items))
           ((or (token-op? (first ts) ")") (token-op? (first ts) "]"))
            (self (rest ts) (- depth 1) (pair (first ts) item) items))
           ((and (= depth 0) (token-op? (first ts) ","))
            (self (rest ts) depth () (pair (List reverse item) items)))
           (#t (self (rest ts) depth (pair (first ts) item) items)))))

(def %op-word
  (fn (_ t)
    (match ((eq? (first t) 'name) (Str8 upcase (token-text t)))
           ((token-op? t "=") "EQU")
           ((token-op? t ":=") "SET")
           (#t ()))))

(def %body
  (fn (_ n label ts)
    (let ((ts (%drop-blanks ts)))
      (match ((null? ts) (list n label () ()))
             (#t (let ((op (%op-word (first ts))))
                   (if (null? op)
                     (list n label () (%split ts 0 () ()))
                     (list n label op (%split (List reject %blank? (rest ts)) 0 () ())))))))))

(def %line
  (fn (_ n ts)
    (match ((null? ts) (list n () () ()))
           ((eq? (first (first ts)) 'name)
            (let ((after (rest ts)))
              (%body n (token-text (first ts))
                     (if (and (pair? after) (token-op? (first after) ":")) (rest after) after))))
           (#t (%body n () ts)))))

(def %number
  (fn (self lines n)
    (if (null? lines) () (pair (%line n (first lines)) (self (rest lines) (+ n 1))))))

; The lines of TEXT, numbered from 1.
(def source-lines (fn (_ text) (%number (%cut (%lexer read-str text) () ()) 1)))

(def line-number (fn (_ l) (first l)))
(def line-label (fn (_ l) (l 1)))
(def line-op (fn (_ l) (l 2)))
(def line-operands (fn (_ l) (l 3)))

(provide asm/source source-lines line-number line-label line-op line-operands token-tag token-text token-op?)
