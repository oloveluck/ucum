#lang racket/base

;;; number.rkt — an exact number as decimal text, and back.

(require racket/contract racket/string)
(provide (contract-out
          ;; decimal->exact : string -> rational | #f   "0.1", "-4", "6.02e23": exactly what is written
          [decimal->exact (-> string? (or/c rational? #f))]
          ;; exact->decimal : rational -> string   every digit when the decimal ends within 15 of
          ;; them, else rounded to 15 significant digits
          [exact->decimal (-> rational? string?)]))

(define (decimal->exact text)
  (and (regexp-match? #px"^[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]{1,3})?$" text)
       (string->number text 10 'number-or-false 'decimal-as-exact)))

(define (exact->decimal n)
  (cond
    [(inexact? n) (exact->decimal (inexact->exact n))]
    [(integer? n) (number->string n)]
    [(negative? n) (string-append "-" (exact->decimal (- n)))]
    [else
     ;; places : how many decimals give 15 significant digits
     (define magnitude (let loop ([m 0]) (cond [(>= n (expt 10 (add1 m))) (loop (add1 m))] [(< n (expt 10 m)) (loop (sub1 m))] [else m])))
     (define places (max 0 (- 14 magnitude)))
     (define digits (number->string (round (* n (expt 10 places)))))
     (define padded (string-append (make-string (max 0 (- (add1 places) (string-length digits))) #\0) digits))
     (define cut (- (string-length padded) places))
     (define fraction (string-trim (substring padded cut) "0" #:left? #f #:repeat? #t))
     (if (string=? fraction "") (substring padded 0 cut) (string-append (substring padded 0 cut) "." fraction))]))

(module+ test
  (require rackunit)
  (check-equal? (exact->decimal 0.03981071705534969) "0.0398107170553497")
  (check-equal? (decimal->exact "0.1") 1/10)
  (check-equal? (decimal->exact "-6.02e3") -6020)
  (check-equal? (decimal->exact ".5") 1/2)
  (check-false (decimal->exact "1/2"))
  (check-false (decimal->exact "mg"))
  (check-equal? (exact->decimal 4000) "4000")
  (check-equal? (exact->decimal 1/8) "0.125")
  (check-equal? (exact->decimal -1/8) "-0.125")
  (check-equal? (exact->decimal 1/3) "0.333333333333333")
  (check-equal? (exact->decimal 20000000/133322) "150.012751083842")
  (check-equal? (exact->decimal 1/1000000) "0.000001"))
