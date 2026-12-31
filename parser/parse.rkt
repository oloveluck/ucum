#lang racket/base

;;; parser/parse.rkt — UCUM's syntax: text -> Unit (parser/ast.rkt), or where it stops being one.
;;;
;;; A recursive descent over the characters, a function to a rule of the grammar The Unified Code for
;;; Units of Measure states (https://ucum.org/ucum, its section on syntax):
;;;   main-term  := '/' term | term | nothing
;;;   term       := component (('.' | '/') component)*
;;;   component  := '(' term ')' | annotation | annotatable annotation?
;;;   annotatable:= factor | atom exponent?
;;;   atom       := a code of the table, alone or, when the table calls it metric, after a prefix
;;;   exponent   := ('+' | '-')? digits     factor := digits (not 0)     annotation := '{' ASCII* '}'
;;; There is no separate tokenizer: which characters make one atom depends on what stands around
;;; them (`10*3` is the atom `10*` and an exponent, `10` a number; `[in_i]2` a bracketed atom and
;;; an exponent), and codes hold `*`, `^`, `%`, `'` and digits inside square brackets.
;;;
;;; A problem is a Diagnostic (fhir/diagnostic) at its character: phase 'parse for a mistake of
;;; syntax, 'compile for a unit the table does not have.

(require racket/contract
         (only-in fhir/diagnostic diagnostic diagnostic? loc)
         (only-in "../tables.rkt" definition-of metric? prefix-factor)
         "ast.rkt")

(provide (contract-out #:unprotected-submodule unchecked
          ;; parse-ucum : string -> Unit | Diagnostic
          [parse-ucum  (-> string? (or/c unit-expression? diagnostic?))]
          ;; parse-ucum/no-why : string -> Unit | #f   the same, for a caller that needs no reason
          [parse-ucum/no-why (-> string? (or/c unit-expression? #f))]))

(define (parse-ucum s)
  (parse s (lambda (phase message start end)
             (diagnostic 'ucum phase 'error message (loc #f 1 (add1 start) (add1 start) (max 1 (- end start)))))))
(define (parse-ucum/no-why s) (parse s (lambda _ #f)))

;; parse : string (phase message start end -> a) -> Unit | a
;; Each rule takes an index and gives the Unit it read and the index after it. `fail` leaves by the
;; escape continuation with what `problem` makes; its message is made only then (a thunk)
(define (parse s problem)
  (define n (string-length s))
  (define (at i) (if (< i n) (string-ref s i) #\nul))
  (let/ec leave
    (define (fail i message #:phase [phase 'parse] #:end [end (add1 i)])
      (leave (problem phase message i end)))

    (define (main-term)
      (define-values (unit end)
        (cond [(= n 0) (values (unit-one) 0)]
              [(char=? (at 0) #\/) (let-values ([(u e) (term 1 #t)]) (values (per-first u) e))]
              [else (term 0 #f)]))
      (when (< end n)
        (fail end (if (char=? (at end) #\)) "unexpected `)`: no bracket is open"
                      (format "unexpected `~a`: units are joined by `.` or `/`" (at end)))))
      unit)

    ;; term : index what-came-before-it? -> Unit index
    (define (term i after-operator?)
      (let-values ([(first next) (component i after-operator?)])
        (let loop ([left first] [i next])
          (case (at i)
            [(#\.) (let-values ([(right next) (component (add1 i) #t)]) (loop (unit-product left right) next))]
            [(#\/) (let-values ([(right next) (component (add1 i) #t)]) (loop (unit-quotient left right) next))]
            [else (values left i)]))))

    (define (component i after-operator?)
      (define c (at i))
      (cond
        [(>= i n) (if after-operator?
                      (fail (max 0 (sub1 i)) (format "a unit is missing after `~a`" (at (sub1 i))) #:end i)
                      (fail i "a unit is missing"))]
        [(char=? c #\()
         (define-values (inner next) (term (add1 i) #t))
         (unless (char=? (at next) #\))
           (fail i (if (< next n) (format "unexpected `~a` inside the bracket" (at next)) "this bracket is not closed")
                 #:end (add1 i)))
         (values (unit-group inner) (add1 next))]
        [(char=? c #\{) (annotation (unit-one) i)]
        [(memv c '(#\. #\/ #\)))
         (fail i (format "a unit is missing before `~a`" c))]
        [else
         (define-values (unit next) (annotatable i))
         (if (char=? (at next) #\{) (annotation unit next) (values unit next))]))

    (define (annotatable i)
      (cond
        [(digit? (at i))
         (define end (digits-end i))
         (define power-atom (and (memv (at end) '(#\* #\^)) (substring s i (add1 end))))
         (if (and power-atom (definition-of power-atom))
             (exponent (unit-atom #f power-atom) (add1 end))      ; 10*3, 10^3: ten to a power
             (let ([number (string->number (substring s i end))])
               (when (eqv? number 0) (fail i "a number in a unit is positive" #:end end))
               (values (unit-factor number) end)))]
        [else
         (define end (atom-end i))
         (define code (substring s i end))
         (exponent (or (atom-of code)
                       (fail i (unknown code) #:phase 'compile #:end (max end (add1 i))))
                   end)]))

    ;; exponent : Unit index -> Unit index   the unit, raised when an exponent follows
    (define (exponent unit i)
      (define signed? (memv (at i) '(#\+ #\-)))
      (define start (if signed? (add1 i) i))
      (define end (digits-end start))
      (cond [(> end start) (values (unit-power unit (* (if (eqv? (at i) #\-) -1 1) (string->number (substring s start end)))) end)]
            [signed? (fail i (format "an exponent's digits are missing after `~a`" (at i)))]
            [else (values unit i)]))

    (define (annotation unit i)
      (let loop ([k (add1 i)])
        (cond [(>= k n) (fail i "this annotation is not closed: `}` is missing")]
              [(char=? (at k) #\}) (values (unit-annotated unit (substring s (add1 i) k)) (add1 k))]
              [(char<=? #\space (at k) #\~) (loop (add1 k))]
              [else (fail k "an annotation holds ASCII characters only")])))

    ;; atom-end : index -> index   an atom runs to an operator, a bracket, or its exponent; square
    ;; brackets and what they hold are part of it
    (define (atom-end i)
      (let loop ([k i])
        (define c (at k))
        (cond [(>= k n) k]
              [(char=? c #\[)
               (define close (for/first ([j (in-range (add1 k) n)] #:when (char=? (at j) #\])) j))
               (unless close (fail k "this square bracket is not closed: `]` is missing"))
               (loop (add1 close))]
              [(memv c '(#\. #\/ #\( #\) #\{ #\} #\])) k]
              [(and (> k i) (or (digit? c) (memv c '(#\+ #\-)))) k]
              [else (loop (add1 k))])))
    (define (digits-end i) (if (digit? (at i)) (digits-end (add1 i)) i))
    (main-term)))

(define (digit? c) (char<=? #\0 c #\9))

;; per-first : Unit -> Unit   a leading slash divides by the FIRST component: `/m.s` is (1/m).s
(define (per-first u)
  (cond [(unit-product? u) (unit-product (per-first (unit-product-a u)) (unit-product-b u))]
        [(unit-quotient? u) (unit-quotient (per-first (unit-quotient-a u)) (unit-quotient-b u))]
        [else (unit-per u)]))

;; atom-of : string -> (unit-atom prefix code) | #f   the code itself when the table has it (`min` is
;; the minute, not a milli-inch), else the longest prefix that leaves a code of the
;; table UCUM calls metric (`k[in_i]` is no unit: an inch takes no prefix)
(define (atom-of code)
  (if (definition-of code) (unit-atom #f code) (prefixed code metric?)))
(define (prefixed code takes?)
  (for/or ([k (in-range (sub1 (string-length code)) 0 -1)])
    (define rest (substring code k))
    (define prefix (substring code 0 k))
    (and (definition-of rest) (takes? rest) (prefix-factor prefix) (unit-atom prefix rest))))

(define (unknown code)
  (define not-metric (prefixed code (lambda (rest) (not (metric? rest)))))
  (cond [(equal? code "") "a unit is missing"]
        [not-metric (format "`~a` is not a unit of UCUM: `~a` takes no prefix" code (unit-atom-code not-metric))]
        [else (format "`~a` is not a unit of UCUM" code)]))

(module+ test
  (require rackunit (only-in fhir/diagnostic diagnostic-message diagnostic-loc diagnostic-phase loc-column loc-span))
  (define (m) (unit-atom #f "m"))
  (check-equal? (parse-ucum "") (unit-one))
  (check-equal? (parse-ucum "mg/dL") (unit-quotient (unit-atom "m" "g") (unit-atom "d" "L")))
  (check-equal? (parse-ucum "min") (unit-atom #f "min"))
  (check-equal? (parse-ucum "m.s-2") (unit-product (m) (unit-power (unit-atom #f "s") -2)))
  (check-equal? (parse-ucum "m+2") (unit-power (m) 2))
  (check-equal? (parse-ucum "[in_i]2") (unit-power (unit-atom #f "[in_i]") 2))
  (check-equal? (parse-ucum "10*3/uL") (unit-quotient (unit-power (unit-atom #f "10*") 3) (unit-atom "u" "L")))
  (check-equal? (parse-ucum "4.s") (unit-product (unit-factor 4) (unit-atom #f "s")))
  (check-equal? (parse-ucum "{beats}/min") (unit-quotient (unit-annotated (unit-one) "beats") (unit-atom #f "min")))
  (check-equal? (parse-ucum "mg/(kg.d)")
                (unit-quotient (unit-atom "m" "g") (unit-group (unit-product (unit-atom "k" "g") (unit-atom #f "d")))))
  ;; one precedence, grouped to the left; a leading slash divides by the first component
  (check-equal? (parse-ucum "m/m.m") (unit-product (unit-quotient (m) (m)) (m)))
  (check-equal? (parse-ucum "/m.m") (unit-product (unit-per (m)) (m)))

  ;; a problem: its words, the column it starts at, how many characters it covers
  (define (why s) (define d (parse-ucum s))
    (list (diagnostic-message d) (loc-column (diagnostic-loc d)) (loc-span (diagnostic-loc d))))
  (check-equal? (why "mg/dl/foo") '("`foo` is not a unit of UCUM" 7 3))
  (check-equal? (why "k[in_i]/s") '("`k[in_i]` is not a unit of UCUM: `[in_i]` takes no prefix" 1 7))
  (check-equal? (parse-ucum "m[iU]") (unit-atom "m" "[iU]"))
  (check-equal? (diagnostic-phase (parse-ucum "foo")) 'compile)
  (check-equal? (diagnostic-phase (parse-ucum "m/")) 'parse)
  (check-equal? (why "m/") '("a unit is missing after `/`" 2 1))
  (check-equal? (why "/") '("a unit is missing after `/`" 1 1))
  (check-equal? (why "m..s") '("a unit is missing before `.`" 3 1))
  (check-equal? (why "()") '("a unit is missing before `)`" 2 1))
  (check-equal? (why "m)") '("unexpected `)`: no bracket is open" 2 1))
  (check-equal? (why "mg/(kg.d") '("this bracket is not closed" 4 1))
  (check-equal? (why "m/00.s") '("a number in a unit is positive" 3 2))
  (check-equal? (why "m-") '("an exponent's digits are missing after `-`" 2 1))
  (check-equal? (why "10+3") '("unexpected `+`: units are joined by `.` or `/`" 3 1))
  (check-equal? (why "m{x") '("this annotation is not closed: `}` is missing" 2 1))
  (check-equal? (why "m{é}") '("an annotation holds ASCII characters only" 3 1))
  (check-equal? (why "[in_i") '("this square bracket is not closed: `]` is missing" 1 1))
  (check-false (parse-ucum/no-why "m/")))
