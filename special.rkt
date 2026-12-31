#lang racket/base

;;; special.rkt — UCUM's special units (its sections 21 to 23): units whose value is a function of an
;;; amount, not a multiple of one. `Cel` counts from the freezing point of water, `[pH]` is a logarithm.
;;;
;;; Which units are special, and the function and proper unit of each, are the table's (`degf(5 K/9)`).
;;; What a function's name MEANS is only in the specification's prose, so the functions are here, each
;;; with the section that defines it.
;;;
;;; Data definition
;;;   A Special is (special function factor text): a unit whose proper unit is `factor` times `text`.
;;;   A Scale is (cons from to), two functions inverse to each other:
;;;     from : value -> amount in the proper unit | #f        (the specification's f^-1)
;;;     to   : amount in the proper unit -> value | #f        (its f)
;;;   #f where there is none: the logarithm of an amount that is not positive. A value that can be
;;;   exact is (every temperature; `[pH]` 7 is 1/10000000 mol/L); any other is a float.

(require racket/math)
(provide (struct-out special) scale-of)

(struct special (function factor text) #:prefab)

;; scale-of : string -> Scale | #f   by the function's name in the table
(define (scale-of name) (hash-ref scales name #f))

(define (shifted zero) (cons (lambda (v) (+ v zero)) (lambda (x) (- x zero))))
;; logarithmic : base k -> Scale   value = k * log_base(amount)
(define (logarithmic base k)
  (define (from v)                     ; (an exact power of a huge value would fill the memory)
    (and (< (abs (/ v k)) 1000) (finite (expt base (/ v k)))))
  (cons from
        (lambda (x)
          (and (> x 0)
               (let* ([v (* k (/ (log-of x) (log-of base)))] [n (inexact->exact (round v))])
                 ;; the logarithm of a whole power is that whole number, not one near it
                 (if (and (< (abs (- v n)) 1e-9) (exact? x) (exact? base) (equal? (from n) x)) n (finite v)))))))
;; log-of : positive real -> float   also of an exact number too small or large for a float
(define (log-of x)
  (define f (exact->inexact x))
  (if (or (zero? f) (infinite? f))
      (- (log (numerator x)) (log (denominator x)))
      (log f)))
(define (finite x) (and (real? x) (or (exact? x) (rational? x)) x))

(define scales
  (hash "cel"    (shifted 27315/100)                       ; section 30.4
        "degf"   (shifted 45967/100)                       ; 43.4, over 5/9 K
        "degre"  (shifted 21852/100)                       ; 43.5, over 5/4 K
        "ph"     (logarithmic 10 -1)                       ; 45.3
        "ln"     (logarithmic (exp 1.0) 1)                 ; 46.3
        "lg"     (logarithmic 10 1)
        "2lg"    (logarithmic 10 2)
        "ld"     (logarithmic 2 1)                         ; 48
        "hpx"    (logarithmic 10 -1)                       ; 44.3: the retired homeopathic potencies
        "hpc"    (logarithmic 100 -1)
        "hpm"    (logarithmic 1000 -1)
        "hpq"    (logarithmic 50000 -1)
        "100tan" (cons (lambda (v) (atan (/ v 100)))       ; 44.4
                       (lambda (x) (finite (* 100 (tan x)))))
        "sqrt"   (cons (lambda (v) (and (>= v 0) (* v v))) ; 47.3
                       (lambda (x) (and (>= x 0) (sqrt x))))))

(module+ test
  (require rackunit)
  (define (from name v) ((car (scale-of name)) v))
  (define (to name x) ((cdr (scale-of name)) x))
  (check-equal? (from "cel" 37) 6203/20)
  (check-equal? (to "ph" 1/10000000) 7)
  (check-equal? (from "ph" 7) 1/10000000)
  (check-= (to "ph" 4/100000000) 7.39794 1e-5)
  (check-equal? (from "2lg" 6) 1000)
  (check-equal? (to "ld" 1024) 10)
  (check-false (to "lg" 0))
  (check-false (to "lg" -1))
  (check-equal? (to "sqrt" 9) 3)
  (check-= (to "100tan" (/ pi 4)) 100.0 1e-9)
  (check-equal? (to "lg" (expt 10 400)) 400)
  (check-false (from "ph" 1000000000))
  ;; the two directions undo each other
  (for* ([name (in-hash-keys scales)] [v (in-list '(1/2 1 3 7.4))])
    (check-= (to name (from name v)) v 1e-9 name)))
