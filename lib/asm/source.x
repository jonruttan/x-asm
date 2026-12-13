; # x-asm -- an assembler, disassembler and linker for the 8080 family, on x-lang
;
; ## lib/asm/source.x -- a source text as lines of tokens
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; The text cut at each newline, and each line read on its own with a
; Lexer.  x collects only where asked, so the reader collects every few
; hundred lines: what it holds at once is the lines so far, not the
; garbage of reading the whole text.  A token is (TAG TEXT): name, num,
; str (double-quoted), chr (single-quoted), op, blank, comment (from ; to
; the end of the line), or bad for a byte no rule reads.  A name is
; (name TEXT UPPER), its text in upper case beside it.  AF' is one name.
;
; A line is (NUMBER LABEL OP OPERANDS TOKENS): TOKENS all the line's
; tokens as read, the others read with its comment left out.  LABEL is the
; name in the first column, in upper case, a following : dropped; OP the
; next word, upper case, with = read as EQU and := as SET; OPERANDS the
; tokens after it with blanks dropped,
; cut at each comma outside parentheses and brackets.  A line with no word
; to be its OP keeps its tokens as OPERANDS, for the dialect to refuse.

(module asm/source)
(import x/type/list)
(import x/type/str)
(import x/type/dict)
(import x/sys/gc)
(import x/reader/lexer)

(def %name-first (list (pair 65 90) (pair 97 122) "_@.$"))
(def %name-rest (list (pair 65 90) (pair 97 122) (pair 48 57) "_@.$"))
(def %alnum (list (pair 65 90) (pair 97 122) (pair 48 57)))

(def %ops
  (list "<<" ">>" "<=" ">=" "==" "!=" "&&" "||" ":="
        "+" "-" "*" "/" "%" "&" "|" "^" "~" "!" "<" ">" "=" "(" ")" "[" "]" "," ":" "#" "##"))

(def %lexer
  (Lexer make
    (list (Lexer until 'comment ";" "\n" 'to-end)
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

; A name's text in upper case, which it carries; any other token's text.
(def token-upper (fn (_ t) (if (eq? (first t) 'name) (t 2) (token-text t))))

; Each name with its upper case added, worked out once for each spelling
; in SEEN, a Dict the lines share: Str8 upcase walks a string as a list.
(def %uppers
  (fn (_ ts seen)
    (List map (fn (_ t)
                (if (eq? (first t) 'name)
                  (let ((u (seen get (token-text t))))
                    (list 'name (token-text t)
                          (if (null? u) (let ((u (Str8 upcase (token-text t)))) (seen set! (token-text t) u) u) u)))
                  t))
              ts)))

(def %blank? (fn (_ t) (eq? (first t) 'blank)))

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
    (match ((eq? (first t) 'name) (token-upper t))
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

(def %parse
  (fn (_ n ts)
    (match ((null? ts) (list n () () ()))
           ((eq? (first (first ts)) 'name)
            (let ((after (rest ts)))
              (%body n (token-upper (first ts))
                     (if (and (pair? after) (token-op? (first after) ":")) (rest after) after))))
           (#t (%body n () ts)))))

(def %line
  (fn (_ n ts)
    (List append (%parse n (List reject (fn (_ t) (eq? (first t) 'comment)) ts)) (list ts))))

; Lines read between collections.
(def %collect-every 256)

; The lines of TEXT, numbered from 1, the empty one after a final newline
; left out.
(def source-lines
  (fn (_ text)
    (let ((seen (Dict make)))
      ((fn (self texts n lines)
         (if (null? texts)
           (List reverse lines)
           (let ((ts (%uppers (%lexer read-str (first texts)) seen)))
             (when (= (% n %collect-every) 0) (Heap collect))
             (if (and (null? ts) (null? (rest texts)))
               (List reverse lines)
               (self (rest texts) (+ n 1) (pair (%line n ts) lines))))))
       (Str8 split "\n" text) 1 ()))))

; The tokens of TEXT, one line, as source-lines reads them: names without
; their upper case.
(def source-tokens (fn (_ text) (%lexer read-str text)))

; TOKENS as the text they were read from.
(def tokens-text (fn (_ ts) (Str join "" (List map token-text ts))))

(def line-number (fn (_ l) (first l)))
(def line-label (fn (_ l) (l 1)))
(def line-op (fn (_ l) (l 2)))
(def line-operands (fn (_ l) (l 3)))
(def line-tokens (fn (_ l) (l 4)))

; The text after the line's OP, blanks at either end left out.
(def %after-op
  (fn (self ts op)
    (match ((null? ts) ())
           ((and (eq? (first (first ts)) 'name) (str=? (token-upper (first ts)) op)) (rest ts))
           (#t (self (rest ts) op)))))

(def line-rest-text
  (fn (_ l)
    (let ((after (%after-op (if (null? (line-label l)) (line-tokens l) (rest (line-tokens l))) (line-op l))))
      (tokens-text (List reverse (%drop-blanks (List reverse (%drop-blanks after))))))))

(provide asm/source source-lines source-tokens tokens-text line-number line-label line-op line-operands line-tokens line-rest-text
         token-tag token-text token-upper token-op?)
