#lang racket/base

;;; text.rkt — a `.ucum` file: one expression, perhaps after a `#lang ucum` line, with blank lines
;;; and spaces around it. UCUM itself allows no space in an expression.

(require racket/contract racket/string
         (only-in fhir/diagnostic diagnostic diagnostic? diagnostic-lang diagnostic-phase diagnostic-severity
                  diagnostic-message diagnostic-loc loc loc-column loc-span))

(provide (contract-out
          ;; file-expression : string -> string   the expression a file's text holds
          [file-expression (-> string? string?)]
          ;; in-file : diagnostic text path|#f -> diagnostic   a problem of the expression, at its line
          ;; and column of the file
          [in-file (-> diagnostic? string? (or/c path-string? #f) diagnostic?)]))

(define (expression-start text)
  (define after-lang (cond [(regexp-match-positions #px"^#lang[^\n]*" text) => cdar] [else 0]))
  (cond [(regexp-match-positions #px"\\S" text after-lang) => caar] [else (string-length text)]))
(define (file-expression text) (string-trim (substring text (expression-start text)) #:left? #f))

(define (in-file d text path)
  (define l (diagnostic-loc d))
  (define start (+ (expression-start text) (sub1 (or (and l (loc-column l)) 1))))
  (define before (substring text 0 (min start (string-length text))))
  (define lines (regexp-split #rx"\n" before))
  (diagnostic (diagnostic-lang d) (diagnostic-phase d) (diagnostic-severity d) (diagnostic-message d)
              (loc (if (path? path) (path->string path) path)
                   (length lines) (add1 (string-length (car (reverse lines))))
                   (add1 start) (or (and l (loc-span l)) 1))))

(module+ test
  (require rackunit (only-in ucum parse-ucum) (only-in fhir/diagnostic loc-line))
  (check-equal? (file-expression "#lang ucum\n\n  mg/dL\n") "mg/dL")
  (check-equal? (file-expression "mg/dL") "mg/dL")
  (check-equal? (file-expression "#lang ucum\n") "")
  (define (place text)
    (define l (diagnostic-loc (in-file (parse-ucum (file-expression text)) text "dose.ucum")))
    (list (loc-line l) (loc-column l) (loc-span l)))
  (check-equal? (place "#lang ucum\n\n  mg/foo\n") '(3 6 3))
  (check-equal? (place "mg/foo") '(1 4 3)))
