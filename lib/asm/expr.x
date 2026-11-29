; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## lib/asm/expr.x -- an operand's value
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; ASMX's expressions over a line's tokens, blanks already dropped.  From
; the loosest binding to the tightest:
;
;   & && | || ^ << >>        one level, left to right
;   < <= > >= = == !=        1 when true, else 0
;   + -
;   * / %
;   + - ~ ! < >              unary; < the low byte, > the high
;
; LOW and HIGH take the low and high byte of all that follows them:
; HIGH foo+1 is the high byte of foo+1, where >foo+1 is foo's plus 1.
;
; A number is decimal, 0xHEX, HEXh, BINb, %BIN, OCTo or DECd.  'c' is a
; character's code and 'cc' two, the first high.  $, . and * stand for the
; address of the line.
;
; ENV answers a name's value, or nil while it is not yet known; a value
; built from an unknown one is unknown, and expr-value answers nil for it.

(module asm/expr)
(import x/type/list)
(import x/type/str)
(import x/core/doors char->int str-byte-ref)
(import asm/source token-tag token-text token-upper token-op?)

(def %levels
  (list (list "&" "&&" "|" "||" "^" "<<" ">>")
        (list "<" "<=" ">" ">=" "=" "==" "!=")
        (list "+" "-")
        (list "*" "/" "%")))

(def %bool (fn (_ t) (if t 1 0)))

(def %apply
  (fn (_ op a b)
    (match ((or (null? a) (null? b)) ())
           ((str=? op "+") (+ a b))
           ((str=? op "-") (- a b))
           ((str=? op "*") (* a b))
           ((or (str=? op "/") (str=? op "%"))
            (match ((= b 0) (error "Divide by zero"))
                   ((str=? op "/") (/ a b))
                   (#t (% a b))))
           ((str=? op "&") (& a b))
           ((str=? op "|") (| a b))
           ((str=? op "^") (^ a b))
           ((str=? op "<<") (<< a b))
           ((str=? op ">>") (>> a b))
           ((str=? op "&&") (%bool (and (not (= a 0)) (not (= b 0)))))
           ((str=? op "||") (%bool (or (not (= a 0)) (not (= b 0)))))
           ((str=? op "<") (%bool (< a b)))
           ((str=? op "<=") (%bool (<= a b)))
           ((str=? op ">") (%bool (> a b)))
           ((str=? op ">=") (%bool (>= a b)))
           ((or (str=? op "=") (str=? op "==")) (%bool (= a b)))
           (#t (%bool (not (= a b)))))))

(def %unary
  (fn (_ op v)
    (match ((null? v) ())
           ((str=? op "+") v)
           ((str=? op "-") (- v))
           ((str=? op "~") (~ v))
           ((str=? op "!") (%bool (= v 0)))
           ((or (str=? op "<") (str=? op "LOW")) (& v 255))
           (#t (& (>> v 8) 255)))))

; --- numbers ---

(def %digit
  (fn (_ c)
    (let ((n (char->int c)))
      (match ((and (>= n 48) (<= n 57)) (- n 48))
             ((and (>= n 65) (<= n 70)) (- n 55))
             ((and (>= n 97) (<= n 102)) (- n 87))
             (#t 99)))))

(def %digits
  (fn (self s i end base acc)
    (if (>= i end) acc
      (let ((d (%digit (str-byte-ref s i))))
        (if (>= d base) (error "Invalid number") (self s (+ i 1) end base (+ (* acc base) d)))))))

; A byte as a lower-case letter's code, so one compare reads either case.
(def %lower (fn (_ c) (| (char->int c) 32)))
(def %last (fn (_ s) (%lower (str-byte-ref s (- (Str8 length s) 1)))))

(def expr-number
  (fn (_ text)
    (let ((s text) (n (Str8 length text)))
      (match ((and (> n 2) (= (%lower (str-byte-ref s 1)) (char->int #\x))) (%digits s 2 n 16 0))
             ((= (%last s) (char->int #\h)) (%digits s 0 (- n 1) 16 0))
             ((and (> n 1) (= (%last s) (char->int #\b))) (%digits s 0 (- n 1) 2 0))
             ((= (%last s) (char->int #\o)) (%digits s 0 (- n 1) 8 0))
             ((= (%last s) (char->int #\d)) (%digits s 0 (- n 1) 10 0))
             (#t (%digits s 0 n 10 0))))))

; --- quoted text ---

(def %escape
  (fn (_ c)
    (match ((= (char->int c) (char->int #\t)) 9)
           ((= (char->int c) (char->int #\n)) 10)
           ((= (char->int c) (char->int #\r)) 13)
           ((= (char->int c) (char->int #\0)) 0)
           (#t (char->int c)))))

; The bytes of a quoted token's text, its quotes left out.
(def text-bytes
  (fn (_ text)
    (let ((end (- (Str8 length text) 1)))
      ((fn (self i acc)
         (match ((>= i end) (List reverse acc))
                ((not (= (char->int (str-byte-ref text i)) (char->int #\\))) (self (+ i 1) (pair (char->int (str-byte-ref text i)) acc)))
                ((>= (+ i 1) end) (List reverse (pair 92 acc)))
                ((and (= (%lower (str-byte-ref text (+ i 1))) (char->int #\x)) (< (+ i 3) end))
                 (self (+ i 4) (pair (%digits text (+ i 2) (+ i 4) 16 0) acc)))
                (#t (self (+ i 2) (pair (%escape (str-byte-ref text (+ i 1))) acc)))))
       1 ()))))

(def %chars
  (fn (_ text)
    (let ((bs (text-bytes text)))
      (match ((null? bs) 0)
             ((null? (rest bs)) (first bs))
             ((null? (rest (rest bs))) (+ (* (first bs) 256) (first (rest bs))))
             (#t (error "Too many characters in a constant"))))))

; --- the parser: each step answers (VALUE . TOKENS LEFT) ---

(def %expect
  (fn (_ close r)
    (if (and (pair? (rest r)) (token-op? (first (rest r)) close))
      (pair (first r) (rest (rest r)))
      (error (Str8 append "Missing " close)))))

(def %unary-word?
  (fn (_ t)
    (and (eq? (token-tag t) 'name)
         (let ((w (token-upper t))) (or (str=? w "LOW") (str=? w "HIGH"))))))

(def %unary-op? (fn (_ t) (List any? (fn (_ s) (token-op? t s)) (list "+" "-" "~" "!" "<" ">"))))

(def %primary
  (fn (self ts env)
    (if (null? ts) (error "Missing operand")
      (let ((t (first ts)))
        (match ((%unary-op? t) (let ((r (self (rest ts) env))) (pair (%unary (token-text t) (first r)) (rest r))))
               ((%unary-word? t) (let ((r (%level %levels (rest ts) env))) (pair (%unary (token-upper t) (first r)) (rest r))))
               ((token-op? t "(") (%expect ")" (%level %levels (rest ts) env)))
               ((token-op? t "[") (%expect "]" (%level %levels (rest ts) env)))
               ((token-op? t "*") (pair (env "$") (rest ts)))
               ((token-op? t "%")
                (if (and (pair? (rest ts)) (eq? (token-tag (first (rest ts))) 'num))
                  (let ((s (token-text (first (rest ts))))) (pair (%digits s 0 (Str8 length s) 2 0) (rest (rest ts))))
                  (error "Invalid binary number")))
               ((eq? (token-tag t) 'num) (pair (expr-number (token-text t)) (rest ts)))
               ((or (eq? (token-tag t) 'chr) (eq? (token-tag t) 'str)) (pair (%chars (token-text t)) (rest ts)))
               ((eq? (token-tag t) 'name) (pair (env (token-upper t)) (rest ts)))
               (#t (error (Str8 append "Unexpected " (token-text t)))))))))

(def %binary-op
  (fn (_ ops t) (and (eq? (token-tag t) 'op) (List any? (fn (_ s) (str=? s (token-text t))) ops))))

(def %level
  (fn (self levels ts env)
    (if (null? levels) (%primary ts env)
      ((fn (loop r)
         (if (and (pair? (rest r)) (%binary-op (first levels) (first (rest r))))
           (let ((op (token-text (first (rest r))))
                 (b (self (rest levels) (rest (rest r)) env)))
             (loop (pair (%apply op (first r) (first b)) (rest b))))
           r))
       (self (rest levels) ts env)))))

; The value of TOKENS, nil while a name in it is unknown.
(def expr-value
  (fn (_ ts env)
    (let ((r (%level %levels ts env)))
      (if (null? (rest r)) (first r) (error (Str8 append "Unexpected " (token-text (first (rest r)))))))))

(provide asm/expr expr-value expr-number text-bytes)
