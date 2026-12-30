#lang racket/base

;;; main.rkt — `(require ucum)`: UCUM, the Unified Code for Units of Measure, for programs.
;;;
;;; A unit is given as its text (`mg/dL`), the way data holds it. The parts:
;;;   tables.rkt        UCUM's published table, read when this package is built
;;;   parser/           the text as a tree (`parse-ucum`: the Unit, or the Diagnostic at the mistake)
;;;   engine.rkt        what a tree means: the canonical form, the name in words
;;;   suggestion.rkt    what to write for a unit that is not UCUM's
;;; The functions here take any text and never raise: a text that is no unit is #f (`ucum-valid?`
;;; says so); `parse-ucum` says why.

(require racket/contract
         "parser/ast.rkt"
         (only-in fhir/diagnostic diagnostic?)
         (only-in (submod "parser/parse.rkt" unchecked) parse-ucum parse-ucum/no-why)
         (only-in "engine.rkt" text-canonical unit-canonical canonical->text unit-display)
         (only-in "suggestion.rkt" ucum-suggestion))

(provide
 (contract-out #:unprotected-submodule unchecked
  ;; the unit as a tree (ucum/parser/ast), or what is wrong with the text and where
  [parse-ucum        (-> string? (or/c unit-expression? diagnostic?))]
  ;; a unit of UCUM's? Also true of a unit defined by a function (Cel, [degF], [pH]), which has no
  ;; canonical form
  [ucum-valid?       (-> string? boolean?)]
  ;; the unit as an exact magnitude and seven exponents, of m s g rad K C cd
  [ucum-canonical    (-> string? (or/c (cons/c rational? vector?) #f))]
  [ucum-commensurable? (-> string? string? boolean?)]
  ;; value first-unit second-unit -> the value in the second unit, exact; #f when they measure
  ;; different things, or one is no unit or is defined by a function
  [ucum-convert      (-> rational? string? string? (or/c rational? #f))]
  ;; the unit in words, as UCUM's functional tests write it: "(meter ^ 3) * (kilogram ^ -1)"
  [ucum-display      (-> string? (or/c string? #f))]
  ;; for a text that is no unit, what to write instead, as the end of a message:
  ;; " (did you mean `ms`?)", " (mercury is written mm[Hg])"
  [ucum-suggestion   (-> string? string?)]))
;; The family's own engines (FHIRPath's quantities) require (submod ucum unchecked): the same names
;; without their contracts.

(define (ucum-valid? unit) (and (parse-ucum/no-why unit) #t))
(define (ucum-canonical unit) (text-canonical unit))
(define (ucum-commensurable? a b)
  (define ca (text-canonical a))
  (define cb (text-canonical b))
  (and ca cb (equal? (cdr ca) (cdr cb))))
(define (ucum-convert value from to)
  (define a (text-canonical from))
  (define b (text-canonical to))
  (and a b (equal? (cdr a) (cdr b)) (not (eqv? (car b) 0)) (/ (* value (car a)) (car b))))
(define (ucum-display unit)
  (define u (parse-ucum/no-why unit))
  (and u (unit-display u)))

(module+ test
  (require rackunit)
  (check-true  (ucum-commensurable? "g" "mg"))
  (check-true  (ucum-commensurable? "wk" "d"))
  (check-false (ucum-commensurable? "g" "s"))
  (check-equal? (ucum-convert 4 "g" "mg") 4000)
  (check-equal? (ucum-convert 1 "wk" "d") 7)
  (check-equal? (ucum-convert 1 "min" "s") 60)
  (check-equal? (ucum-convert 1 "km" "m") 1000)
  (check-equal? (ucum-convert 20 "kPa" "mm[Hg]") (/ 20000000 133322))
  (check-equal? (ucum-convert 24 "mg/(kg.d)" "mg/kg/h") 1)
  (check-false  (ucum-convert 37 "Cel" "K"))
  (check-true   (ucum-valid? "Cel"))
  (check-false  (ucum-valid? "mmHg")))
