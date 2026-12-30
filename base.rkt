#lang racket/base

;;; base.rkt — the module language of `#lang ucum`. The reader (lang/reader.rkt) hands over the
;;; expression with everything worked out; the built module keeps it as literals and loads neither the
;;; parser nor the table. It provides
;;;   source     the expression's text
;;;   unit       the Unit (ucum/parser/ast)
;;;   canonical  (cons magnitude exponents), or #f for a unit defined by a function
;;;   name       the unit in words
;;; and its `main` prints what `raco ucum` says of the unit.

(require (for-syntax racket/base) racket/lazy-require
         (only-in fhir/lang/kept define-reader-form))
(lazy-require [ucum/cli (unit-lines)])

(provide (except-out (all-from-out racket/base) #%module-begin)
         (rename-out [ucum-module-begin #%module-begin])
         ucum-module-form)

(define-reader-form ucum-module-form "ucum")

(define-syntax (ucum-module-begin stx)
  (syntax-case stx ()
    [(_ (form kept-text kept-unit kept-canonical kept-name))
     (eq? (syntax-e #'form) 'ucum-module-form)
     (with-syntax ([(source unit canonical name) (datum->syntax stx '(source unit canonical name))])
       #'(#%module-begin
          (define source 'kept-text)
          (define unit 'kept-unit)
          (define canonical 'kept-canonical)
          (define name 'kept-name)
          (provide source unit canonical name)
          (module+ main (for-each displayln (unit-lines source)))))]))
