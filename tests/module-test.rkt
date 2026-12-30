#lang racket/base

;;; module-test.rkt — a `#lang ucum` file as a built module: it holds what the functions give for the
;;; same text, loads neither the parser nor the table, and a text that is no unit fails the build at
;;; its line and column.

(require rackunit racket/file
         (submod fhir/lang/kept testing)
         ucum)

(define dir (make-temporary-directory "ucum-module-~a"))
(define (write! name text)
  (define file (build-path dir name))
  (display-to-file text file #:exists 'truncate)
  file)

(for ([text (in-list '("mg/(kg.d)" "Cel" "{beats}/min" "10*3/uL"))] [i (in-naturals)])
  (define file (write! (format "u~a.ucum" i) (string-append "#lang ucum\n\n  " text "\n")))
  (build! file)
  (define-values (source unit canonical name parser? table?)
    (in-new-namespace
     (lambda ()
       (define (the n) (dynamic-require file n))
       (values (the 'source) (the 'unit) (the 'canonical) (the 'name)
               (declared? "ucum/parser/parse.rkt") (declared? "ucum/tables.rkt")))))
  (check-equal? source text)
  (check-equal? unit (parse-ucum text))
  (check-equal? canonical (ucum-canonical text))
  (check-equal? name (ucum-display text))
  (check-false parser? "a built module loads without the parser")
  (check-false table? "a built module loads without the table"))

;; mistake : file text -> (list line column message)   of the build's error (the diagnostic struct is
;; prefab, but the exception is another namespace's: its message is what can be read)
(define (mistake text)
  (define file (write! "bad.ucum" text))
  (with-handlers ([exn:fail? exn-message]) (build! file) "built"))
(check-regexp-match #rx"bad[.]ucum:3:6: ucum compile error: `msec` is not a unit of UCUM .did you mean `ms`"
                    (mistake "#lang ucum\n\n  mg/msec\n"))
(check-regexp-match #rx"bad[.]ucum:2:3: ucum parse error: a unit is missing after `/`" (mistake "#lang ucum\nmg/\n"))

(delete-directory/files dir)
