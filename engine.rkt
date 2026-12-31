#lang racket/base

;;; engine.rkt — what a Unit means: its canonical form, its value in another unit, its name.
;;;
;;; Data definitions
;;;   A Canonical is (cons magnitude Dimension): the unit as an exact rational times a product of the
;;;     seven base units, and of the arbitrary units it holds (tables.rkt). `mg/dL` is 10 times m-3.g;
;;;     `[IU]/mL` is 1000000 times m-3.[iU], which no amount of anything else is.
;;;   A unit defined by a function (Cel, [degF], [pH]) has no Canonical, and neither has an
;;;     expression that holds one: #f. It is a valid unit all the same.
;;;   An Amount is (cons number Dimension): so much of a dimension, whatever unit it was given in.
;;;     37 Cel is 310.15 of K. Special units (Cel) have amounts, and no canonical form.
;;; Everything but the value of a logarithm or a tangent is exact, so two units are commensurable, and
;;; a conversion right, without a tolerance.

(require racket/match racket/string (only-in racket/list remove-duplicates)
         "tables.rkt" "special.rkt" "parser/ast.rkt"
         (only-in (submod "parser/parse.rkt" unchecked) parse-ucum/no-why))

(provide unit-canonical canonical-of text-canonical canonical->text unit-display
         amount-of value-in text-dimension)

;; text-canonical : string -> Canonical | #f   of an expression's text; #f for one that is no unit.
;; (`quantity <= quantity` asks this of the same few units again and again, and a canonical form
;; depends on its text alone: the last ones are kept)
(define (text-canonical text)
  (define kept-one (hash-ref kept text none))
  (cond
    [(eq? kept-one none)
     (define unit (parse-ucum/no-why text))
     (define c (and unit (unit-canonical unit)))
     (set! kept (hash-set (if (< (hash-count kept) kept-limit) kept (hash)) (string->immutable-string text) c))
     c]
    [else kept-one]))
(define none (string->uninterned-symbol "none"))
(define kept-limit 512)
(define kept (hash))                    ; replaced whole: a reader never waits for a writer

;; unit-canonical : Unit -> Canonical | #f
(define (unit-canonical u)
  (match u
    [(unit-one) one]
    [(unit-factor n) (cons n no-dimension)]
    [(unit-atom #f code) (canonical-of code)]
    [(unit-atom prefix code) (scaled (prefix-factor prefix) (canonical-of code))]
    [(unit-power a n) (raised (unit-canonical a) n)]
    [(unit-annotated a _) (unit-canonical a)]
    [(unit-group a) (unit-canonical a)]
    [(unit-product a b) (times (unit-canonical a) (unit-canonical b))]
    [(unit-quotient a b) (times (unit-canonical a) (raised (unit-canonical b) -1))]
    [(unit-per a) (raised (unit-canonical a) -1)]))

;; canonical-of : string -> Canonical | #f   of a code of the table, through its definition
(define (canonical-of code)
  (match (definition-of code)
    [(? vector? dimension) (cons 1 dimension)]
    [(cons factor text) (scaled factor (text-canonical text))]
    [_ #f]))

;; A Special unit's meaning is a (scaling scale factor canonical): its Scale, the prefix or number it
;; is multiplied by, and what its proper unit is
(struct scaling (scale factor canonical))

;; unit-scaling : Unit -> scaling | #f   of a special unit alone, or under a prefix or numbers: the
;; one thing the specification lets be done to one (22.3); `J/Cel` means nothing
(define (unit-scaling u)
  (match u
    [(unit-atom prefix code)
     (match (definition-of code)
       [(special name factor text)
        (scaling (scale-of name) (if prefix (prefix-factor prefix) 1) (scaled factor (text-canonical text)))]
       [_ #f])]
    [(unit-annotated a _) (unit-scaling a)]
    [(unit-group a) (unit-scaling a)]
    [(unit-product (? number-of n) a) (times-scaling (unit-scaling a) (number-of n))]
    [(unit-product a (? number-of n)) (times-scaling (unit-scaling a) (number-of n))]
    [_ #f]))
(define (number-of u)
  (match u [(unit-factor n) n] [(unit-annotated a _) (number-of a)] [(unit-group a) (number-of a)] [_ #f]))
(define (times-scaling s n) (and s (scaling (scaling-scale s) (* n (scaling-factor s)) (scaling-canonical s))))
(define (text-scaling text)
  (define unit (parse-ucum/no-why text))
  (and unit (unit-scaling unit)))

;; amount-of : rational string -> Amount | #f   a value in a unit: so much of its dimension
(define (amount-of value text)
  (define c (text-canonical text))
  (cond [c (cons (* value (car c)) (cdr c))]
        [(text-scaling text)
         => (lambda (s)
              (define x ((car (scaling-scale s)) (* (scaling-factor s) value)))
              (and x (cons (* x (car (scaling-canonical s))) (cdr (scaling-canonical s)))))]
        [else #f]))
;; value-in : Amount string -> rational | #f   an amount in a unit; #f when it measures something else
(define (value-in amount text)
  (define c (text-canonical text))
  (cond [c (and (equal? (cdr amount) (cdr c)) (/ (car amount) (car c)))]
        [(text-scaling text)
         => (lambda (s)
              (define proper (scaling-canonical s))
              (define v (and (equal? (cdr amount) (cdr proper)) ((cdr (scaling-scale s)) (/ (car amount) (car proper)))))
              (and v (/ v (scaling-factor s))))]
        [else #f]))
;; text-dimension : string -> Dimension | #f   what a unit measures, a special one too
(define (text-dimension text)
  (cond [(text-canonical text) => cdr]
        [(text-scaling text) => (lambda (s) (cdr (scaling-canonical s)))]
        [else #f]))

(define one (cons 1 no-dimension))
(define (scaled k c) (and c (cons (* k (car c)) (cdr c))))
(define (times a b) (and a b (cons (* (car a) (car b)) (exponents + (cdr a) (cdr b)))))
(define (raised c n)
  (and c
       (cons (expt (car c) n) (exponents (lambda (e _) (* e n)) (cdr c) (cdr c)))))
(define (exponents f a b)
  (for/vector #:length 8 ([x (in-vector a)] [y (in-vector b)])
    (if (exact-integer? x) (f x y) (arbitrary-exponents f x y))))
;; arbitrary-exponents : the same of two sorted ((code . exponent) …), what comes to 0 left out
(define (arbitrary-exponents f a b)
  (cond [(and (null? a) (null? b)) '()]
        [else
         (define (of l code) (cond [(assoc code l) => cdr] [else 0]))
         (for*/list ([code (in-list (sort (remove-duplicates (append (map car a) (map car b))) string<?))]
                     [n (in-value (f (of a code) (of b code)))] #:unless (eqv? n 0))
           (cons code n))]))

;; canonical->text : Canonical -> string   the base units (then the arbitrary ones) as UCUM writes
;; them: "m-3.g", "m-3.[iU]", "1" for none
(define (canonical->text c)
  (define terms
    (for/list ([p (in-list (append (map cons base-codes (reverse (cdr (reverse (vector->list (cdr c))))))
                                   (vector-ref (cdr c) 7)))]
               #:unless (eqv? (cdr p) 0))
      (if (eqv? (cdr p) 1) (car p) (format "~a~a" (car p) (cdr p)))))
  (if (null? terms) "1" (string-join terms ".")))

;; unit-display : Unit -> string | #f   the unit in words, as UCUM's functional tests write it:
;; "(meter ^ 3) * (kilogram ^ -1)", " / (minute)", "(unity)". Annotations mean nothing and are left
;; out, with the operator before them. #f when the table names no name for an atom
(define (unit-display u)
  (define text (words u))
  (and text (if (string=? text "") "(unity)" text)))

;; words : Unit -> string | #f   "" for what only an annotation (or nothing) stands for
(define (words u)
  (match u
    [(unit-one) ""]
    [(unit-factor n) (number->string n)]
    [(unit-atom _ _) (let ([name (atom-name u)]) (and name (string-append "(" name ")")))]
    [(unit-power a n) (let ([name (atom-name a)])
                        (and name (if (eqv? n 1) (string-append "(" name ")") (format "(~a ^ ~a)" name n))))]
    [(unit-annotated a _) (words a)]
    [(unit-group a) (let ([w (words a)]) (and w (if (string=? w "") "" (string-append "(" w ")"))))]
    [(unit-product a b) (joined (words a) " * " (words b))]
    [(unit-quotient a b) (joined (words a) " / " (words b))]
    [(unit-per a) (joined "" " / " (words a))]))
(define (joined a operator b)
  (cond [(not (and a b)) #f]
        [(string=? b "") a]
        [(and (string=? a "") (string=? operator " * ")) b]
        [else (string-append a operator b)]))

(define (atom-name a)
  (define name (unit-name (unit-atom-code a)))
  (define prefix (unit-atom-prefix a))
  (cond [(not name) #f]
        [prefix (let ([p (prefix-name prefix)]) (and p (string-append p name)))]
        [else name]))

(module+ test
  (require rackunit (only-in "parser/parse.rkt" parse-ucum))
  (define (canonical s) (define c (text-canonical s)) (and c (list (car c) (canonical->text c))))
  (check-equal? (canonical "mg/dL") '(10 "m-3.g"))
  (check-equal? (canonical "N") '(1000 "m.s-2.g"))
  (check-equal? (canonical "") '(1 "1"))
  (check-equal? (canonical "m/m") '(1 "1"))
  ;; brackets: a dose per kilogram and day
  (check-equal? (canonical "mg/(kg.d)") (canonical "mg/kg/d"))
  (check-equal? (canonical "/(m.s)") '(1 "m-1.s-1"))
  ;; an arbitrary unit is a dimension of its own, and cancels against itself alone
  (check-equal? (canonical "m[IU]/L") '(1 "m-3.[iU]"))
  (check-equal? (canonical "[IU]") (canonical "[iU]"))
  (check-equal? (canonical "[CFU].[iU]") '(1 "[CFU].[iU]"))
  (check-equal? (canonical "[CFU].[iU]") (canonical "[iU].[CFU]"))
  (check-equal? (canonical "[iU]/[iU]") '(1 "1"))
  (check-equal? (canonical "[iU]-2") '(1 "[iU]-2"))
  ;; valid units with no linear form, alone and inside an expression; no unit at all
  (check-false (canonical "Cel"))
  (check-false (canonical "J/Cel"))
  (check-false (canonical "m/"))
  (check-false (canonical "m/0"))
  (define (display s) (unit-display (parse-ucum s)))
  (check-equal? (display "m3.kg-1") "(meter ^ 3) * (kilogram ^ -1)")
  (check-equal? (display "/min") " / (minute)")
  (check-equal? (display "mL{total}/{day}") "(milliliter)")
  (check-equal? (display "{beats}") "(unity)")
  (check-equal? (display "mg/(kg.d)") "(milligram) / ((kilogram) * (day))")
  (check-equal? (display "10*3") "(the number ten for arbitrary powers ^ 3)")
  ;; more units than are kept: the answers stay right
  (for ([i (in-range 1 1200)]) (check-equal? (canonical (format "m~a" i)) (list 1 (if (= i 1) "m" (format "m~a" i))))))
