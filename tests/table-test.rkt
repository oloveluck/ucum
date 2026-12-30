#lang racket/base

;;; table-test.rkt — the engine over UCUM's whole table, and the suite as a test.
;;;   - every definition in the table reads as a unit, and every unit has a canonical form or is, or
;;;     rests on, one defined by a function;
;;;   - every unit alone, prefixed, raised and divided means what its definition says;
;;;   - the functional tests pass, 573 of 573.

(require rackunit ucum
         (only-in "../tables.rkt" unit-codes prefix-codes prefix-factor definition-of)
         (only-in "harness.rkt" run-ucum-suite results-pass results-fail))

(define special
  (for/list ([code (in-list (unit-codes))] #:unless (ucum-canonical code)) code))
(for ([code (in-list (unit-codes))])
  (define d (definition-of code))
  (check-true (ucum-valid? code) code)
  (check-true (string? (ucum-display code)) code)
  (when (pair? d)
    (check-true (ucum-valid? (cdr d)) (format "~a is defined as ~a" code (cdr d)))
    (define c (ucum-canonical (cdr d)))
    (check-equal? (ucum-canonical code) (and c (cons (* (car d) (car c)) (cdr c))) code)))
(for ([code (in-list special)]) (check-true (eq? (definition-of code) 'special) code))

(for ([code (in-list (unit-codes))] #:when (ucum-canonical code))
  (define c (ucum-canonical code))
  (define squared (cons (* (car c) (car c)) (for/vector ([e (in-vector (cdr c))]) (* 2 e))))
  ;; (`10*` is ten already: its exponent 2 is 100, as the rule says of any unit)
  (check-equal? (ucum-canonical (string-append code "2")) squared code)
  (check-equal? (ucum-canonical (string-append code "." code)) squared code)
  (check-equal? (ucum-canonical (string-append "(" code ")." code)) squared code)
  (check-equal? (ucum-convert 7 (string-append code "/" code) "1") 7 code))
(for* ([prefix (in-list (prefix-codes))] [code (in-list '("g" "m" "L" "Pa" "mol"))])
  (define prefixed (string-append prefix code))
  ;; a prefixed text that is a unit of its own is that unit (`cd`, `Pa`)
  (unless (definition-of prefixed)
    (check-equal? (ucum-convert 1 prefixed code) (prefix-factor prefix) prefixed)))

(define rs (run-ucum-suite))
(check-equal? (for/sum ([r (in-list rs)]) (results-pass r)) 573)
(check-equal? (for/sum ([r (in-list rs)]) (results-fail r)) 0)
