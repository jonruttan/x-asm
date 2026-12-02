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
;   END [e]      the end: what follows is not read.  e is the start
;                address
;   IF e, ELSIF e, ELSE, ENDIF
;                the lines up to the next of these read only when chosen
;   ERROR text   an error that says the rest of the line
;   INCLUDE f    the lines of the file f read here; f may be quoted
;   N MACRO p,...  and  MACRO N p,...
;                the lines up to ENDM recorded as N, written later as an
;                instruction: N a,...  In them each parameter's name, \1
;                to \9, is its argument, \0 the count of them and \? a
;                number of five digits that is new at each use.  ## joins
;                what is either side of it.
;
; A word in the first column is a label, even IF or ENDIF.  An
; instruction of the processor comes before a macro of the same name.
;
; asmx-assemble answers (CHUNKS SYMBOLS ERRORS START), START the value
; END gives, nil when no END gives one.  A chunk is (ADDRESS
; BYTE ...), the bytes written at consecutive addresses, in the order the
; source writes them.  SYMBOLS is ((NAME . VALUE) ...) sorted by name, the
; names in upper case.  An error is (WHERE . MESSAGE), in the order of the
; lines: WHERE the line's number, or (FILE . NUMBER) for a line of an
; included file.  A line with an error writes what it can, its unknown
; values as 0.  An error in a macro's lines is its use's.

(module asm/asmx)
(import x/type/list)
(import x/type/str)
(import x/type/dict)
(import x/sys/gc)
(import x/core/doors char->int str-byte-ref)
(import lib-asm/opcodes opcode-rows opcode-cpus opcode-find opcode-encode opcode-spelling)
(import asm/source source-lines tokens-text line-number line-label line-op line-operands line-tokens line-rest-text
        token-tag token-text token-upper token-op?)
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
; A state is (PASS PC SYMBOLS SETS CHUNKS ERRORS WHERE MACROS SERIAL CALLS
; READ START).  SYMBOLS and SETS are Dicts both passes share; MACROS a Dict of
; the pass's own; READ answers a file's text, or nil; the others are cells.
; CHUNKS holds the chunks so far, newest first, each with its bytes newest
; first.  WHERE is (FILE . NUMBER) of the line being read, FILE nil for the
; text itself.  SERIAL counts the lines read, a macro's each time, so a
; line has the same serial in both passes; CALLS counts macro uses.

(def %state
  (fn (_ pass symbols sets read)
    (list pass (pair 0 ()) symbols sets (pair () ()) (pair () ()) (pair (pair () 0) ())
          (Dict make) (pair 0 ()) (pair 0 ()) read (pair () ()))))

(def %pass (fn (_ st) (first st)))
(def %pc (fn (_ st) (first (st 1))))
(def %pc! (fn (_ st v) (%set-first! (st 1) v)))
(def %symbols (fn (_ st) (st 2)))
(def %sets (fn (_ st) (st 3)))
(def %where! (fn (_ st file n) (%set-first! (st 6) (pair file n))))
(def %macros (fn (_ st) (st 7)))
(def %serial (fn (_ st) (first (st 8))))
(def %count! (fn (_ cell) (%set-first! cell (+ (first cell) 1))))

(def %error!
  (fn (_ st message)
    (when (= (%pass st) 2)
      (let ((w (first (st 6))))
        (%set-first! (st 5) (pair (pair (if (null? (first w)) (rest w) w) message) (first (st 5))))))))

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
      (let ((k name))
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

; SETS maps a SET name to #t and any other name to the serial of the line
; that first defined it: another line naming it is an error and leaves the
; value.  A label whose address differs in pass 2 keeps pass 1's.
(def %define!
  (fn (_ st name v kind)
    (let ((k name) (syms (%symbols st)) (sets (%sets st)) (serial (%serial st)))
      (match ((eq? kind 'set) (do (sets set! k #t) (syms set! k v)))
             ((not (sets has? k)) (do (sets set! k serial) (syms set! k v)))
             ((eq? (sets get k) #t) (syms set! k v))
             ((not (= (sets get k) serial))
              (%error! st (Str8 append "Symbol '" k "' multiply defined")))
             ((and (eq? kind 'label) (= (%pass st) 2) (not (= (syms get k) v)))
              (%error! st "Phase error"))
             (#t (syms set! k v))))))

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

; An empty item writes nothing, as ASMX does.
(def %data
  (fn (_ st items size)
    (when (null? items) (%error! st "Missing operand"))
    (List flat-map
      (fn (_ item)
        (match ((null? item) (do (%error! st "Missing operand") ()))
               ((%quoted? item)
                (let ((bs (%quoted-bytes item)))
                  (if (and (= size 2) (= (% (List length bs) 2) 1)) (List append bs (list 0)) bs)))
               (#t (let ((v (%value st item)))
                     (if (= size 1) (list (& v 255)) (list (& v 255) (& (>> v 8) 255)))))))
      items)))

(def %pseudo
  '(("ORG" . org) ("EQU" . equ) ("SET" . set) ("END" . end)
    ("DB" . db) ("BYTE" . db) ("DC.B" . db) ("FCB" . db)
    ("DW" . dw) ("WORD" . dw) ("DC.W" . dw) ("FDB" . dw)
    ("DS" . ds) ("RMB" . ds) ("BLKB" . ds)))

(def %pseudo-of
  (fn (_ op) (let ((hit (List find (fn (_ p) (str=? (first p) op)) %pseudo))) (if (null? hit) () (rest hit)))))

(def %label-here!
  (fn (_ st l) (unless (null? (line-label l)) (%define! st (line-label l) (%pc st) 'label))))

; The first operand's tokens; nil, which reads as "Missing operand", when
; there is none.
(def %first-operand
  (fn (_ l) (if (null? (line-operands l)) () (first (line-operands l)))))

; Answers #f at END.
(def %pseudo!
  (fn (_ st kind l)
    (match ((eq? kind 'end)
            (do (unless (null? (%first-operand l)) (%set-first! (st 11) (%value st (%first-operand l)))) #f))
           ((eq? kind 'org)
            (do (%pc! st (%value st (%first-operand l))) (%label-here! st l) #t))
           ((or (eq? kind 'equ) (eq? kind 'set))
            (do (if (null? (line-label l)) (%error! st "Missing label")
                  (let ((v (%value-or-nil st (%first-operand l))))
                    (%define! st (line-label l) (if (null? v) 0 v) kind)))
                #t))
           ((eq? kind 'ds)
            (do (%label-here! st l)
                (%pc! st (+ (%pc st) (%value st (%first-operand l))))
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
      (let ((w (token-upper (first ts)))) (if (%member? w words) w ()))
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
              (list (Str8 append "(" (token-upper (first inner)) "#)") (rest inner)))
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

; --- macros ---
;
; A macro is (PARAMETERS LINES), the names in upper case.  While one is
; being recorded the reader holds (NAME PARAMETERS LINES-NEWEST-FIRST).

(def %names
  (fn (_ l)
    (List map (fn (_ t) (token-upper t))
              (List filter (fn (_ t) (eq? (token-tag t) 'name)) (List flat-map (fn (_ i) i) (line-operands l))))))

(def %macro-head
  (fn (_ st l)
    (let ((names (%names l)))
      (match ((not (null? (line-label l))) (list (line-label l) names ()))
             ((null? names) (do (%error! st "Missing macro name") (list "" () ())))
             (#t (list (first names) (rest names) ()))))))

; TEXT, one line long, as a line; an empty one when TEXT is.
(def %one-line
  (fn (_ text) (let ((ls (source-lines text))) (if (null? ls) (list 0 () () () ()) (first ls)))))

(def %macro-end!
  (fn (_ st rec l)
    (let ((body (if (null? (line-label l)) (rec 2) (pair (%one-line (line-label l)) (rec 2)))))
      ((%macros st) set! (first rec)
                    (list (rec 1) (List reverse body))))))

(def %pad5
  (fn (self s) (if (< (Str8 length s) 5) (self (Str8 append "0" s)) s)))

(def %blank-token? (fn (_ t) (eq? (token-tag t) 'blank)))

; TOKENS with each ## and the blanks either side of it left out.
(def %joined
  (fn (self ts)
    (match ((null? ts) ())
           ((and (%blank-token? (first ts)) (pair? (rest ts)) (token-op? (first (rest ts)) "##")) (self (rest ts)))
           ((token-op? (first ts) "##")
            (self ((fn (drop xs) (if (and (pair? xs) (%blank-token? (first xs))) (drop (rest xs)) xs)) (rest ts))))
           (#t (pair (first ts) (self (rest ts)))))))

(def %nth-arg
  (fn (_ args i) (if (and (>= i 1) (<= i (List length args))) (args (- i 1)) "")))

(def %param-index
  (fn (_ params text)
    ((fn (self ps i) (match ((null? ps) 0) ((str=? (first ps) text) i) (#t (self (rest ps) (+ i 1)))))
     params 1)))

(def %backslash? (fn (_ t) (and (eq? (token-tag t) 'bad) (str=? (token-text t) "\\"))))

; The text of a macro line's TOKENS with its parameters filled in.
(def %fill
  (fn (self ts params args id)
    (match ((null? ts) ())
           ((and (eq? (token-tag (first ts)) 'name) (> (%param-index params (token-upper (first ts))) 0))
            (pair (%nth-arg args (%param-index params (token-upper (first ts)))) (self (rest ts) params args id)))
           ((and (%backslash? (first ts)) (pair? (rest ts)) (eq? (token-tag (first (rest ts))) 'num))
            (let ((s (token-text (first (rest ts)))))
              (pair (if (str=? (Str8 sub 0 1 s) "0") (Str8 str (List length args)) (%nth-arg args (- (char->int (str-byte-ref s 0)) 48)))
                    (pair (Str8 sub 1 (- (Str8 length s) 1) s) (self (rest (rest ts)) params args id)))))
           ((and (%backslash? (first ts)) (pair? (rest ts)) (str=? (token-text (first (rest ts))) "?"))
            (pair (%pad5 (Str8 str id)) (self (rest (rest ts)) params args id)))
           (#t (pair (token-text (first ts)) (self (rest ts) params args id))))))

(def %expand
  (fn (_ st m l)
    (let ((args (List map tokens-text (line-operands l))) (id (first (st 9))))
      (%count! (st 9))
      (when (> (List length args) (List length (first m))) (%error! st "Too many macro parameters"))
      (List map (fn (_ b) (%one-line (Str join "" (%fill (%joined (line-tokens b)) (first m) args id))))
                (m 1)))))

; --- instructions and macro uses ---

; SET is the Z80's instruction where its operands fit one, as SET 7,A,
; and the pseudo-op otherwise.
(def %instruction-set?
  (fn (_ ctx op l)
    (and (str=? op "SET")
         (let ((ops (%operands (first ctx) (ctx 1) op (line-operands l))))
           (not (null? (opcode-find (ctx 1) (first ctx) (%key op (List map first ops)))))))))

; Answers #f at an END in a macro's lines.
(def %instruction!
  (fn (_ st ctx l)
    (%label-here! st l)
    (let ((cpu (first ctx)) (syntax (ctx 1)) (op (line-op l)))
      (let ((ops (%operands cpu syntax op (line-operands l))))
        (let ((row (opcode-find syntax cpu (%key op (List map first ops)))) (m ((%macros st) get op)))
          (match ((not (null? row))
                  (let ((values (List map (fn (_ o) (%value st (first (rest o))))
                                          (List filter (fn (_ o) (pair? (first (rest o)))) ops)))
                        (slots (%slots (opcode-spelling syntax row))))
                    (let ((size (List length (opcode-encode syntax row (List map (fn (_ v) 0) values)))))
                      (%emit! st (guard (e (do (%error! st e) ()))
                                   (opcode-encode syntax row (%relative st slots values (+ (%pc st) size)))))
                      #t)))
                 ((not (null? m)) (%lines! st (%expand st m l) (list cpu syntax (ctx 2) #f) () ()))
                 (#t (do (%error! st (if (%mnemonic? cpu syntax op) "Illegal operand" (%illegal op))) #t))))))))

; --- conditions ---
;
; Each open IF is on (its lines read), seek (none chosen yet), done (one
; was chosen) or dead (inside lines not read), the innermost first.

(def %active? (fn (_ conds) (or (null? conds) (eq? (first conds) 'on))))

(def %true? (fn (_ st l) (not (= (%value st (%first-operand l)) 0))))

(def %condition
  (fn (_ st op l conds)
    (match ((str=? op "IF") (pair (if (%active? conds) (if (%true? st l) 'on 'seek) 'dead) conds))
           ((null? conds) (do (%error! st (Str8 append op " outside of IF block")) ()))
           ((str=? op "ENDIF") (rest conds))
           ((eq? (first conds) 'on) (pair 'done (rest conds)))
           ((not (eq? (first conds) 'seek)) conds)
           ((str=? op "ELSE") (pair 'on (rest conds)))
           (#t (pair (if (%true? st l) 'on 'seek) (rest conds))))))

(def %condition-ops (list "IF" "ELSIF" "ELSE" "ENDIF"))

; --- the passes ---
;
; CTX is (CPU SYNTAX FILE TRACK): TRACK #f for a macro's lines, which take
; their use's place.

(def %include!
  (fn (_ st ctx l)
    (%label-here! st l)
    (let ((item (%first-operand l)))
      (let ((name (if (and (pair? item) (null? (rest item))
                         (or (eq? (token-tag (first item)) 'str) (eq? (token-tag (first item)) 'chr)))
                    (let ((s (token-text (first item)))) (Str8 sub 1 (- (Str8 length s) 2) s))
                    (tokens-text item))))
        (let ((text ((st 10) name)))
          (if (null? text)
            (do (%error! st (Str8 append "Unable to open INCLUDE file '" name "'")) #t)
            (%lines! st (source-lines text) (list (first ctx) (ctx 1) name #t) () ())))))))

; Lines read between collections.
(def %collect-every 256)

; One line: (GO CONDS RECORDING), GO #f at END.
(def %step!
  (fn (_ st ctx l conds rec)
    (%count! (st 8))
    ; x collects only where asked: the garbage of a few hundred lines at a time
    (when (= (% (%serial st) %collect-every) 0) (Heap collect))
    (when (ctx 3) (%where! st (ctx 2) (line-number l)))
    (let ((op (if (null? (line-op l)) () (%word (line-op l)))))
      (match ((pair? rec)
              (if (and (not (null? op)) (str=? op "ENDM"))
                (do (%macro-end! st rec l) (list #t conds ()))
                (list #t conds (list (first rec) (rec 1) (pair l (rec 2))))))
             ((and (not (null? op)) (%member? op %condition-ops)) (list #t (%condition st op l conds) ()))
             ((not (%active? conds)) (list #t conds ()))
             ((and (null? op) (pair? (line-operands l)))
              (do (%label-here! st l)
                  (%error! st (%illegal (token-text (first (first (line-operands l))))))
                  (list #t conds ())))
             ((null? op) (do (%label-here! st l) (list #t conds ())))
             ((str=? op "MACRO") (list #t conds (%macro-head st l)))
             ((str=? op "ENDM") (do (%error! st "ENDM without MACRO") (list #t conds ())))
             ((str=? op "ERROR") (do (%label-here! st l) (%error! st (line-rest-text l)) (list #t conds ())))
             ((str=? op "INCLUDE") (list (%include! st ctx l) conds ()))
             ((and (not (null? (%pseudo-of op))) (not (%instruction-set? ctx op l))) (list (%pseudo! st (%pseudo-of op) l) conds ()))
             (#t (list (%instruction! st ctx l) conds ()))))))

; What is still open when the lines stop, reported on the line after the
; last one read.
(def %unclosed!
  (fn (_ st ctx last conds rec)
    (when (ctx 3) (%where! st (ctx 2) (+ last 1)))
    (when (pair? rec) (%error! st "Missing ENDM"))
    (when (pair? conds) (%error! st "IF block without ENDIF"))))

; Answers #f at END.
(def %lines!
  (fn (_ st lines ctx conds rec)
    ((fn (self ls conds rec last)
       (if (null? ls)
         (do (%unclosed! st ctx last conds rec) #t)
         (let ((r (%step! st ctx (first ls) conds rec)))
           (if (first r)
             (self (rest ls) (r 1) (r 2) (line-number (first ls)))
             (do (%unclosed! st ctx (line-number (first ls)) (r 1) (r 2)) #f)))))
     lines conds rec 0)))

(def %sorted
  (fn (_ syms)
    (List map (fn (_ k) (pair k (syms get k)))
              (List sort (fn (_ a b) (Str8 <? a b)) (syms keys)))))

; TEXT assembled for CPU: (CHUNKS SYMBOLS ERRORS).  READ answers the text
; of a file INCLUDE names, as written, or nil when there is none.
(def asmx-assemble
  (fn (_ text cpu-name read)
    (let ((cpu (List find (fn (_ c) (str=? (first c) (Str8 upcase cpu-name))) %cpus)))
      (when (null? cpu) (error (Str8 append "asmx: no processor " cpu-name)))
      (let ((lines (source-lines text)) (symbols (Dict make)) (sets (Dict make)) (ctx (list (cpu 1) (cpu 2) () #t)))
        (%lines! (%state 1 symbols sets read) lines ctx () ())
        (let ((two (%state 2 symbols sets read)))
          (%lines! two lines ctx () ())
          (list (%chunks two) (%sorted symbols) (List reverse (first (two 5))) (first (two 11))))))))

(provide asm/asmx asmx-assemble)
