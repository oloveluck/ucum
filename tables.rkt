#lang racket/base

;;; tables.rkt — UCUM's units and prefixes, as look-ups by code.
;;;
;;; The essence (ucum-essence.xml, the machine-readable table UCUM publishes) is read when this
;;; module is COMPILED (essence.rkt) and its lists kept as a literal, so no process parses XML; the
;;; look-up tables are made from the literal when the first unit is met. No unit, prefix or factor is
;;; written in this package's code.
;;;
;;; Data definitions
;;;   A Definition is one of:
;;;     - Dimension           a base unit, or an arbitrary one ([iU], [CFU]): a dimension of its own
;;;     - (cons factor text)  a unit defined as an exact factor of another unit expression
;;;     - Special             a unit defined by a function (Cel, [degF], [pH]; special.rkt)
;;;   A Dimension is (vector n0 … n6 arbitrary): seven exponents, one for each base unit, in
;;;     `base-codes`' order, and the arbitrary units with theirs, ((code . exponent) …) sorted by code,
;;;     none of them 0. UCUM: an arbitrary unit is commensurable with no other unit.

(require racket/promise
         (for-syntax racket/base compiler/cm-accomplice "essence.rkt"))

(provide definition-of metric? prefix-factor unit-name prefix-name unit-codes prefix-codes
         base-codes no-dimension)

(define-syntax (essence-literal stx)
  (define-values (dir _n _d) (split-path (syntax-source stx)))
  (define file (path->complete-path (build-path dir "ucum-essence.xml")))
  (register-external-file file)
  (datum->syntax stx (list 'quote (essence-of file))))

(define essence (essence-literal))
(define (table-of l) (delay/sync (make-immutable-hash l)))

;; base-codes : the base units, in the order of a Dimension's exponents. The order is the essence's
;; own dimensions L T M A C Q F: length, time, mass, plane angle, temperature, charge, luminosity
(define dimension-letters '("L" "T" "M" "A" "C" "Q" "F"))
(define base-codes
  (for/list ([letter (in-list dimension-letters)])
    (for/first ([b (in-list (list-ref essence 2))] #:when (equal? (cdr b) letter)) (car b))))

(define no-dimension (vector-immutable 0 0 0 0 0 0 0 '()))
(define (base-dimension code)
  (vector->immutable-vector
   (for/vector #:length 8 ([b (in-list (append base-codes '(#f)))]) (cond [(not b) '()] [(equal? b code) 1] [else 0]))))
(define (arbitrary-dimension code) (vector-immutable 0 0 0 0 0 0 0 (list (cons code 1))))

(define definitions
  (delay/sync
   (for/fold ([t (for/hash ([u (in-list (list-ref essence 4))])
                    (values (car u) (if (eq? (cdr u) 'arbitrary) (arbitrary-dimension (car u)) (cdr u))))]) ([b (in-list base-codes)])
     (hash-set t b (base-dimension b)))))
(define non-metric (table-of (map (lambda (code) (cons code #t)) (list-ref essence 5))))
(define prefixes (table-of (list-ref essence 0)))
(define prefix-names (table-of (list-ref essence 1)))
(define unit-names (table-of (list-ref essence 3)))

;; definition-of : string -> Definition | #f      prefix-factor : string -> exact rational | #f
;; metric? : string -> boolean   may this unit of the table take a prefix?
;; unit-name, prefix-name : string -> string | #f
(define (definition-of code) (hash-ref (force definitions) code #f))
(define (metric? code) (not (hash-ref (force non-metric) code #f)))
(define (prefix-factor code) (hash-ref (force prefixes) code #f))
(define (unit-name code) (hash-ref (force unit-names) code #f))
(define (prefix-name code) (hash-ref (force prefix-names) code #f))

;; unit-codes, prefix-codes : -> (listof string)   every code of the table, sorted
(define (unit-codes) (sort (hash-keys (force definitions)) string<?))
(define (prefix-codes) (sort (hash-keys (force prefixes)) string<?))

(module+ test
  (require rackunit (only-in "special.rkt" special))
  (check-equal? base-codes '("m" "s" "g" "rad" "K" "C" "cd"))
  (check-equal? (definition-of "s") (vector 0 1 0 0 0 0 0 '()))
  (check-equal? (definition-of "[CFU]") (vector 0 0 0 0 0 0 0 '(("[CFU]" . 1))))
  (check-equal? (map metric? '("g" "L" "[iU]" "[IU]" "min" "[in_i]" "[CFU]")) '(#t #t #t #t #f #f #f))
  (check-equal? (definition-of "min") '(60 . "s"))
  (check-equal? (definition-of "Cel") (special "cel" 1 "K"))
  (check-false (definition-of "mmHg"))
  (check-equal? (prefix-factor "m") 1/1000)
  (check-equal? (prefix-name "da") "deka")
  (check-equal? (unit-name "A") "ampère")
  (check-true (> (length (unit-codes)) 300)))
