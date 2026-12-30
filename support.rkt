#lang racket/base

;;; support.rkt — what UCUM offers an editor (fhir/lang/support): a document's problem at its place, and
;;; the unit in words on hover. A document is one expression and declares nothing.

(require racket/contract racket/string
         fhir/lang/support
         ucum (only-in fhir/diagnostic diagnostic?)
         (only-in "cli.rkt" explained unit-lines)
         (only-in "text.rkt" file-expression in-file))

(provide (contract-out [support lang-support?]))

(define (diagnose text path)
  (define unit (file-expression text))
  (define read (parse-ucum unit))
  (if (diagnostic? read) (list (in-file (explained read unit) text path)) '()))

;; hover : project text position -> markdown | #f
(define (hover project text position)
  (define unit (file-expression text))
  (and (not (string=? unit "")) (ucum-valid? unit)
       (string-append "`" unit "`\n\n" (string-join (unit-lines unit) "  \n"))))

(define support
  (lang-support "ucum" diagnose (lambda (path) '()) (lambda (text file) '())
                hover (lambda (project text position) #f) (lambda (project text position) '())))

(module+ test
  (require rackunit (only-in fhir/diagnostic diagnostic-loc diagnostic-message loc-line loc-column))
  (check-equal? (diagnose "#lang ucum\nmg/dL\n" "/tmp/dose.ucum") '())
  (define d (car (diagnose "#lang ucum\n\nmg/msec\n" "/tmp/dose.ucum")))
  (check-equal? (list (loc-line (diagnostic-loc d)) (loc-column (diagnostic-loc d))) '(3 4))
  (check-regexp-match #rx"did you mean `ms`" (diagnostic-message d))
  (check-regexp-match #rx"milligram" (hover #f "mg/dL\n" '(0 . 1)))
  (check-false (hover #f "mg/" '(0 . 1))))
