#lang s-exp syntax/module-reader

;;; reader.rkt — the #lang ucum reader: a file is ONE unit expression, with blank space around it.
;;;
;;; The expression is read and worked out here, when the module is built, and handed to ucum/base as
;;; one form, so a built module holds the results and loads no parser (the family's rule for module
;;; languages: fhir/lang/kept). A text that is no unit is a build error at its line and column.

ucum/base

#:read        ucum-read
#:read-syntax ucum-read-syntax
#:whole-body-readers? #t

(require (only-in racket/port port->string)
         (only-in racket/string string-trim)
         (only-in ucum parse-ucum ucum-canonical ucum-display)
         (only-in ucum/cli explained)
         (only-in fhir/diagnostic diagnostic diagnostic? diagnostic-phase diagnostic-message diagnostic-loc
                  raise-diagnostic loc loc-column loc-span))

(define (ucum-read-syntax src in)
  (port-count-lines! in)
  (let skip () (when (and (char? (peek-char in)) (char-whitespace? (peek-char in))) (read-char in) (skip)))
  (define-values (line column position) (port-next-location in))
  (define text (string-trim (port->string in)))
  (define unit (parse-ucum text))
  (when (diagnostic? unit)
    (define d (explained unit text))
    (define l (diagnostic-loc d))
    (define offset (sub1 (loc-column l)))
    (raise-diagnostic
     (diagnostic 'ucum (diagnostic-phase d) 'error (diagnostic-message d)
                 (loc (if (path? src) (path->string src) src) line (and column (+ column offset 1))
                      (and position (+ position offset)) (loc-span l)))))
  (list (datum->syntax #f (list 'ucum-module-form text unit (ucum-canonical text) (ucum-display text)))))

(define (ucum-read in) (map syntax->datum (ucum-read-syntax #f in)))
