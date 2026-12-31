#lang racket/base

;;; table-test.rkt — the engine over UCUM's whole table, and the suite as a test.
;;;   - every definition in the table reads as a unit, and every unit has a canonical form or is, or
;;;     rests on, one defined by a function;
;;;   - every unit alone, prefixed, raised and divided means what its definition says;
;;;   - the functional tests pass, 573 of 573.

(require rackunit ucum
         (only-in "../tables.rkt" unit-codes prefix-codes prefix-factor definition-of metric? base-codes)
         (only-in "../special.rkt" special? special-text)
         (only-in "harness.rkt" run-ucum-suite results-pass results-fail))

(define specials
  (for/list ([code (in-list (unit-codes))] #:unless (ucum-canonical code)) code))
(for ([code (in-list (unit-codes))])
  (define d (definition-of code))
  (check-true (ucum-valid? code) code)
  (check-true (string? (ucum-display code)) code)
  (when (pair? d)
    (check-true (ucum-valid? (cdr d)) (format "~a is defined as ~a" code (cdr d)))
    (define c (ucum-canonical (cdr d)))
    (check-equal? (ucum-canonical code) (and c (cons (* (car d) (car c)) (cdr c))) code)))
;; those are the special ones, and each converts into its proper unit and back
(check-equal? (length specials) 21)
(for ([code (in-list specials)])
  (define d (definition-of code))
  (check-true (special? d) code)
  (check-true (ucum-commensurable? code (special-text d)) code)
  (check-= (ucum-convert (ucum-convert 3 code (special-text d)) (special-text d) code) 3 1e-9 code))

(for ([code (in-list (unit-codes))] #:when (ucum-canonical code))
  (define c (ucum-canonical code))
  (define squared (cons (* (car c) (car c)) (for/vector ([e (in-vector (cdr c))])
                                              (if (list? e) (for/list ([p e]) (cons (car p) (* 2 (cdr p)))) (* 2 e)))))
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

;; every prefix before every unit: a unit exactly where UCUM's table calls the unit metric (or the
;; text is also something else), and then the prefix's multiple of it
(for* ([prefix (in-list (prefix-codes))] [code (in-list (unit-codes))])
  (define prefixed (string-append prefix code))
  (define read-otherwise?
    (or (definition-of prefixed)
        (for/or ([p (in-list (prefix-codes))])
          (define n (string-length p))
          (and (not (equal? p prefix)) (< n (string-length prefixed)) (equal? p (substring prefixed 0 n))
               (definition-of (substring prefixed n)) (metric? (substring prefixed n))))
        (memv (string-ref code 0) '(#\1))))
  (unless read-otherwise?
    (check-equal? (ucum-valid? prefixed) (metric? code) prefixed)
    (when (and (metric? code) (ucum-canonical code))
      (check-equal? (ucum-convert 1 prefixed code) (prefix-factor prefix) prefixed))))
;; no arbitrary unit is commensurable with a base unit, with 1, or with another arbitrary unit
(define arbitrary (for/list ([c (in-list (unit-codes))] #:when (let ([d (definition-of c)]) (and (vector? d) (pair? (vector-ref d 7))))) c))
(check-equal? (length arbitrary) 40)
(for* ([a (in-list arbitrary)] [b (in-list (append '("1" "mol" "%") base-codes arbitrary))])
  (check-equal? (ucum-commensurable? a b) (equal? a b) (format "~a ~a" a b)))

(define rs (run-ucum-suite))
(check-equal? (for/sum ([r (in-list rs)]) (results-pass r)) 573)
(check-equal? (for/sum ([r (in-list rs)]) (results-fail r)) 0)
